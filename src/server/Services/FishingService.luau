-- Pêche (section 5.2). Déroulé :
--   1. Cast(power)   : le joueur est près d'une bouée ; le serveur tire le résultat et l'heure de la touche.
--                      Le client ne reçoit que le délai et la difficulté du mini-jeu, jamais le résultat.
--   2. Reel(token, réussi) : le serveur vérifie que le mini-jeu a duré assez longtemps (impossible de
--                      « gagner » instantanément) et pas trop (touche ratée), puis donne la récompense.
-- Le joueur reçoit une canne (Tool) à chaque apparition ; Papy Ancre vend les meilleures.

local Players = game:GetService("Players")
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local EventClock = require(Shared.EventClock)
local FishConfig = require(Shared.Config.Fish)
local Fishing = require(Shared.Config.Fishing)
local WorldConfig = require(Shared.Config.World)
local Layout = require(Shared.Layout)
local Net = require(Shared.Net)
local Util = require(Shared.Util)
local Weighted = require(Shared.Weighted)
local World = require(Shared.World)
local DataService = require(script.Parent.DataService)
local ProgressService = require(script.Parent.ProgressService)
local RewardService = require(script.Parent.RewardService)

local FishingService = {}

local rng = Random.new()
local sessions = {} -- [Player] = { token, biteAt, tier, loot }

-- Bouées de pêche (lues une fois la carte construite).
local spots = nil
local function nearSpot(player: Player): boolean
	if not spots then
		spots = {}
		for _, child in workspace.Map.Pier:GetChildren() do
			if child.Name:match("^FishingSpot") then
				table.insert(spots, child)
			end
		end
	end
	for _, spot in spots do
		if Util.near(player, spot.Position, Fishing.SpotDistance) then
			return true
		end
	end
	return false
end

local function rodOf(data)
	return Fishing.RodsById[data.Fishing.Rod] or Fishing.Rods[1]
end

-- Poids multipliés par la chance de la canne (sauf les entrées « communes » listées dans plain).
local function lucky(weights, luck: number, plain: { string }?)
	local result = {}
	for id, weight in weights do
		result[id] = if plain and table.find(plain, id) then weight else weight * luck
	end
	return result
end

-- Ajoute les entrées de extra à une copie de weights.
local function merged(weights, extra)
	local result = table.clone(weights)
	for id, weight in extra do
		result[id] = weight
	end
	return result
end

-- Tire le résultat d'un lancer : liste de récompenses + niveau de difficulté.
-- La nuit ajoute les espèces et œufs nocturnes ; la pluie augmente la chance d'œuf.
function FishingService.roll(data, now: number)
	local luck = rodOf(data).luck
	local night = World.isNight(now)
	local kinds = { Key = Fishing.KeyWeight * luck }
	for id, entry in Fishing.Loot do
		kinds[id] = if entry.lucky then entry.weight * luck else entry.weight
	end
	if World.weather() == "Rain" then
		kinds.Egg *= WorldConfig.RainFishingBonus
	end
	local wildFish = if night then merged(Fishing.WildFish, Fishing.NightWildFish) else Fishing.WildFish
	local eggs = if night then merged(Fishing.Eggs, Fishing.NightEggs) else Fishing.Eggs
	local kind = Weighted.pick(kinds, rng)
	if kind == "Coins" then
		return { { kind = "Coins", amount = rng:NextInteger(Fishing.Coins[1], Fishing.Coins[2]) } }, "Common"
	elseif kind == "Pearls" then
		return { { kind = "Pearls", amount = rng:NextInteger(Fishing.Pearls[1], Fishing.Pearls[2]) } }, "Uncommon"
	elseif kind == "WildFish" then
		local common = {}
		for id in wildFish do
			if FishConfig.ById[id].rarity == "Common" then
				table.insert(common, id)
			end
		end
		local species = Weighted.pick(lucky(wildFish, luck, common), rng)
		return { { kind = "Fish", species = species } }, FishConfig.ById[species].rarity
	elseif kind == "Egg" then
		local egg = Weighted.pick(lucky(eggs, luck, { "LagoonEgg" }), rng)
		return { { kind = "Egg", id = egg } }, Fishing.EggTier[egg]
	elseif kind == "Key" then
		return { { kind = "Key", amount = 1 } }, "Legendary"
	else -- Chest
		local egg = Weighted.pick(Fishing.Chest.eggs, rng)
		return {
			{ kind = "Coins", amount = rng:NextInteger(Fishing.Chest.coins[1], Fishing.Chest.coins[2]) },
			{ kind = "Egg", id = egg },
		}, "Epic"
	end
end

Net.handle("Cast", function(player, power)
	local data = DataService.get(player)
	if not data or type(power) ~= "number" or power ~= power then
		return { ok = false, reason = "Lancer invalide." }
	end
	if not nearSpot(player) then
		return { ok = false, reason = "Pêche depuis le Ponton, près d'une bouée." }
	end
	local loot, tier = FishingService.roll(data, os.time())
	local difficulty = Fishing.Difficulty[tier]
	local session = {
		token = HttpService:GenerateGUID(false),
		biteAt = os.clock() + rng:NextNumber(Fishing.BiteDelay[1], Fishing.BiteDelay[2]),
		tier = tier,
		loot = loot,
	}
	sessions[player] = session -- un nouveau lancer annule le précédent
	return {
		ok = true,
		token = session.token,
		biteIn = session.biteAt - os.clock(),
		duration = difficulty.duration,
		zone = math.min(0.6, difficulty.zone + rodOf(data).ease),
		speed = difficulty.speed,
	}
end)

Net.handle("Reel", function(player, token, success)
	local session = sessions[player]
	if not session or session.token ~= token then
		return { ok = false, reason = "Aucune ligne à l'eau." }
	end
	sessions[player] = nil
	local duration = Fishing.Difficulty[session.tier].duration
	local elapsed = os.clock() - session.biteAt
	if success ~= true then
		return { ok = true, caught = false }
	end
	if elapsed < duration * 0.9 then
		return { ok = false, reason = "Trop rapide !" } -- mini-jeu impossible à finir si vite
	end
	if elapsed > Fishing.ReactWindow + duration * Fishing.TimeoutFactor + 2 then
		return { ok = true, caught = false }
	end
	local data = DataService.get(player)
	data.Stats.Fished += 1
	local loot = session.loot
	local weekend = EventClock.weekend(os.time())
	if weekend and weekend.id == "Fishing" then
		loot = table.clone(loot)
		table.move(session.loot, 1, #session.loot, #loot + 1, loot) -- week-end : prise ×2
	end
	local text = RewardService.grantAll(player, loot, "Fishing")
	ProgressService.add(player, "Fish")
	return { ok = true, caught = true, text = text, tier = session.tier }
end)

---------------------------------------------------------------- Cannes

Net.handle("BuyRod", function(player, rodId)
	local data = DataService.get(player)
	local rod = type(rodId) == "string" and Fishing.RodsById[rodId]
	if not data or not rod then
		return { ok = false, reason = "Canne inconnue." }
	end
	if not Util.near(player, Layout.zone("Pier").Position, 120) then
		return { ok = false, reason = "Va voir Papy Ancre au Ponton." }
	end
	if data.Level < rod.level then
		return { ok = false, reason = "Débloquée au niveau " .. rod.level .. "." }
	end
	if rod.order <= rodOf(data).order then
		return { ok = false, reason = "Tu as déjà une canne aussi bonne." }
	end
	if not DataService.spendCoins(player, rod.price) then
		return { ok = false, reason = "Pas assez de pièces." }
	end
	data.Fishing.Rod = rod.id
	FishingService.giveRod(player)
	return { ok = true }
end)

-- Canne dans le sac du joueur (outil vide : le client gère le lancer et le mini-jeu).
function FishingService.giveRod(player: Player)
	local data = DataService.get(player)
	local backpack = player:FindFirstChildOfClass("Backpack")
	if not data or not backpack then
		return
	end
	for _, container in { backpack, player.Character } do
		local old = container and container:FindFirstChild("FishingRod")
		if old then
			old:Destroy()
		end
	end
	local rod = rodOf(data)
	local tool = Instance.new("Tool")
	tool.Name = "FishingRod"
	tool.ToolTip = rod.name
	tool.CanBeDropped = false
	tool.Grip = CFrame.new(0, -2, 0) * CFrame.Angles(math.rad(-60), 0, 0)
	local handle = Instance.new("Part")
	handle.Name = "Handle"
	handle.Size = Vector3.new(0.3, 6, 0.3)
	handle.Color = rod.color
	handle.CanCollide = false
	handle.Massless = true
	handle.Parent = tool
	tool:SetAttribute("Rod", rod.id)
	tool.Parent = backpack
end

Players.PlayerAdded:Connect(function(player)
	player.CharacterAdded:Connect(function()
		task.wait(0.5) -- le sac est recréé après le personnage
		FishingService.giveRod(player)
	end)
end)

Players.PlayerRemoving:Connect(function(player)
	sessions[player] = nil
end)

return FishingService
