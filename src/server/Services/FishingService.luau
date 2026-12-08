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

-- Modèle de la canne (8 pièces) : poignée en liège (Handle, tenue en main), scion effilé à la couleur de la canne,
-- moulinet, anneaux, fil et flotteur qui pend au bout. L'attachement RodTip sert au fil pendant un lancer.
local function rodPart(tool: Tool, handle: BasePart, name: string, size: Vector3, offset: CFrame, color: Color3, shape: Enum.PartType?)
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Shape = shape or Enum.PartType.Block
	p.Material = Enum.Material.SmoothPlastic
	p.CanCollide, p.CanQuery, p.CanTouch, p.Massless = false, false, false, true
	p.CastShadow = false
	p.CFrame = handle.CFrame * offset
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = handle
	weld.Part1 = p
	weld.Parent = p
	p.Parent = tool
	return p
end

local function buildRod(tool: Tool, color: Color3)
	local handle = Instance.new("Part")
	handle.Name = "Handle"
	handle.Shape = Enum.PartType.Cylinder
	handle.Size = Vector3.new(1.6, 0.38, 0.38) -- axe X = longueur du cylindre
	handle.Color = Color3.fromRGB(176, 130, 82) -- liège
	handle.Material = Enum.Material.Wood
	handle.CanCollide, handle.CanQuery, handle.Massless = false, false, true
	handle.CFrame = CFrame.new() * CFrame.Angles(0, 0, math.rad(90)) -- couché sur l'axe Y du Tool
	handle.Parent = tool
	-- le cylindre de la poignée est couché : son axe X local suit l'axe Y de la prise
	local up = function(y: number)
		return CFrame.new(y, 0, 0)
	end
	rodPart(tool, handle, "Butt", Vector3.new(0.3, 0.46, 0.46), up(-0.9), Color3.fromRGB(40, 40, 50), Enum.PartType.Cylinder)
	rodPart(tool, handle, "Blank", Vector3.new(3.2, 0.2, 0.2), up(2.4), color, Enum.PartType.Cylinder)
	rodPart(tool, handle, "Tip", Vector3.new(2.4, 0.11, 0.11), up(5.2), color:Lerp(Color3.new(1, 1, 1), 0.25), Enum.PartType.Cylinder)
	rodPart(tool, handle, "Reel", Vector3.new(0.35, 0.6, 0.6), up(0.55) * CFrame.new(0, 0, 0.42) * CFrame.Angles(0, math.rad(90), 0),
		Color3.fromRGB(200, 205, 215), Enum.PartType.Cylinder)
	for i, y in { 1.8, 3.6 } do
		rodPart(tool, handle, "Guide" .. i, Vector3.new(0.08, 0.3, 0.3), up(y), Color3.fromRGB(220, 220, 230), Enum.PartType.Cylinder)
	end
	-- fil qui pend du bout de la canne, et son flotteur rouge. DOWN = la verticale vers le bas dans le repère de la
	-- poignée quand la canne est tenue (mesurée en jeu avec cette prise).
	local TIP = Vector3.new(6.35, 0, 0)
	local DOWN = Vector3.new(-0.63, 0, -0.78).Unit
	local hang = CFrame.lookAt(Vector3.zero, DOWN).Rotation * CFrame.Angles(math.rad(90), 0, 0)
	local line = rodPart(tool, handle, "Line", Vector3.new(0.04, 1.8, 0.04), CFrame.new(TIP + DOWN * 0.9) * hang,
		Color3.fromRGB(240, 240, 240))
	line.Transparency = 0.2
	local float = rodPart(tool, handle, "Float", Vector3.new(0.4, 0.4, 0.4), CFrame.new(TIP + DOWN * 1.9),
		Color3.fromRGB(230, 60, 60), Enum.PartType.Ball)
	float.Material = Enum.Material.SmoothPlastic
	local tip = Instance.new("Attachment")
	tip.Name = "RodTip"
	tip.Position = Vector3.new(6.4, 0, 0)
	tip.Parent = handle
end

-- Canne dans le sac du joueur (outil sans script : le client gère le lancer et le mini-jeu).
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
	-- tenue dans la main, la canne pointe vers l'avant et le haut
	-- (la poignée est un cylindre : sa longueur suit son axe X, ramené sur l'axe Y de la prise)
	tool.Grip = CFrame.Angles(0, 0, math.rad(-90)) * CFrame.Angles(math.rad(50), 0, 0)
	buildRod(tool, rod.color)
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
