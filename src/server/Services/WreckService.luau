-- Plongées dans l'Épave (section 5.5) :
--   - Marina fait plonger le joueur près de l'épave ; la jauge d'oxygène est tenue par le serveur ;
--   - oxygène à zéro : remontée automatique, le joueur garde tout ce qu'il a ramassé ;
--   - coffres de cale propres à chaque joueur (reviennent après 10 min) ;
--   - salle du capitaine : une clé = un coffre garanti épique ou mieux.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local MapConfig = require(Shared.Config.Map)
local Wreck = require(Shared.Config.Wreck)
local Layout = require(Shared.Layout)
local Net = require(Shared.Net)
local Util = require(Shared.Util)
local Weighted = require(Shared.Weighted)
local ClockService = require(script.Parent.ClockService)
local DataService = require(script.Parent.DataService)
local ProgressService = require(script.Parent.ProgressService)
local RewardService = require(script.Parent.RewardService)

local WreckService = {}

local rng = Random.new()
local diving = {} -- [Player] = horodatage de fin d'oxygène

local function oxygenSeconds(data): number
	return (Wreck.Oxygen[data.Wreck.OxygenLevel] or Wreck.Oxygen[1]).seconds
end

local function teleport(player: Player, cf: CFrame)
	local character = player.Character
	if character and character.PrimaryPart then
		character:PivotTo(cf)
	end
end

local function surface(player: Player, text: string?)
	if not diving[player] then
		return
	end
	diving[player] = nil
	teleport(player, Layout.zone("DiveDock") * CFrame.new(0, 4, -8))
	Net.fire("DiveState", player, nil)
	if text then
		Net.notify(player, text, "info")
	end
end

Net.handle("Dive", function(player)
	local data = DataService.get(player)
	if not data then
		return { ok = false, reason = "Patiente un instant." }
	end
	if diving[player] then
		return { ok = false, reason = "Tu es déjà en plongée." }
	end
	if not Util.near(player, Layout.zone("DiveDock").Position, Wreck.DockDistance) then
		return { ok = false, reason = "Va voir Marina au Quai de Plongée." }
	end
	local endsAt = os.time() + oxygenSeconds(data)
	diving[player] = endsAt
	local wreck = Layout.zone("Wreck").Position
	teleport(player, CFrame.new(wreck.X + 10, MapConfig.SeaLevel - 8, wreck.Z))
	Net.fire("DiveState", player, endsAt)
	ProgressService.add(player, "Dive")
	return { ok = true }
end)

Net.handle("Surface", function(player)
	surface(player)
	return { ok = true }
end)

Net.handle("BuyOxygen", function(player)
	local data = DataService.get(player)
	local nextLevel = data and Wreck.Oxygen[data.Wreck.OxygenLevel + 1]
	if not nextLevel then
		return { ok = false, reason = "Ta bouteille est déjà au maximum." }
	end
	if not Util.near(player, Layout.zone("DiveDock").Position, Wreck.DockDistance) then
		return { ok = false, reason = "Va voir Marina au Quai de Plongée." }
	end
	if not DataService.spendCoins(player, nextLevel.price) then
		return { ok = false, reason = "Pas assez de pièces." }
	end
	data.Wreck.OxygenLevel += 1
	return { ok = true }
end)

-- Fin d'oxygène, ou joueur sorti de l'eau loin de l'épave.
ClockService.onGlobalTick(function(now)
	local wreck = Layout.zone("Wreck").Position
	for player, endsAt in diving do
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if now >= endsAt then
			surface(player, "Plus d'oxygène ! Tu remontes avec tout ton butin.")
		elseif root and root.Position.Y > MapConfig.SeaLevel + 2 and (root.Position - wreck).Magnitude > Wreck.WreckRadius then
			surface(player)
		end
	end
end)

---------------------------------------------------------------- Coffres

local function openChest(player: Player, index: number, part: BasePart)
	local data = DataService.get(player)
	local now = os.time()
	if not data or not diving[player] or not Util.near(player, part.Position, Wreck.ChestDistance) then
		return
	end
	local key = tostring(index)
	if (data.Wreck.ChestCooldowns[key] or 0) > now then
		Net.notify(player, "Ce coffre est vide pour l'instant.", "warning")
		return
	end
	data.Wreck.ChestCooldowns[key] = now + Wreck.ChestCooldown
	local rewards = { { kind = "Coins", amount = rng:NextInteger(Wreck.ChestCoins[1], Wreck.ChestCoins[2]) } }
	local kind = Weighted.pick(Wreck.ChestLoot, rng)
	if kind == "Shells" then
		table.insert(rewards, { kind = "Shells", amount = rng:NextInteger(Wreck.ChestShells[1], Wreck.ChestShells[2]) })
	elseif kind == "Pearls" then
		table.insert(rewards, { kind = "Pearls", amount = rng:NextInteger(Wreck.ChestPearls[1], Wreck.ChestPearls[2]) })
	else
		table.insert(rewards, { kind = "Egg", id = Weighted.pick(Wreck.ChestEggs, rng) })
	end
	ProgressService.add(player, "DiveChest")
	Net.notify(player, "🧰 Coffre : " .. RewardService.grantAll(player, rewards, "Wreck") .. " !", "reward")
end

local function openCaptain(player: Player, door: BasePart)
	local data = DataService.get(player)
	if not data or not diving[player] or not Util.near(player, door.Position, Wreck.ChestDistance) then
		return
	end
	if data.Wreck.Keys <= 0 then
		Net.notify(player, "Il te faut une clé du capitaine (pêche, roue, quêtes).", "warning")
		return
	end
	data.Wreck.Keys -= 1
	local rewards = {
		{ kind = "Coins", amount = rng:NextInteger(Wreck.CaptainCoins[1], Wreck.CaptainCoins[2]) },
		{ kind = "Egg", id = Weighted.pick(Wreck.CaptainEggs, rng) },
	}
	Net.notify(player, "👑 Coffre du capitaine : " .. RewardService.grantAll(player, rewards, "Captain") .. " !", "reward")
	DataService.saveNow(player)
end

function WreckService.init()
	local map = workspace.Map.Wreck
	for i = 1, Wreck.ChestCount do
		local part = map.Chests:FindFirstChild("Chest" .. i)
		local prompt = Instance.new("ProximityPrompt")
		prompt.Name = "WreckChestPrompt"
		prompt.ActionText = "Ouvrir"
		prompt.ObjectText = "Coffre"
		prompt.HoldDuration = 0.5
		prompt.MaxActivationDistance = 10
		prompt.RequiresLineOfSight = false
		prompt:SetAttribute("Chest", i)
		prompt.Parent = part
		prompt.Triggered:Connect(function(player)
			openChest(player, i, part)
		end)
	end
	local door = map.Hull.CaptainDoor
	door.CaptainPrompt.Triggered:Connect(function(player)
		openCaptain(player, door)
	end)
end

Players.PlayerRemoving:Connect(function(player)
	diving[player] = nil
end)

return WreckService
