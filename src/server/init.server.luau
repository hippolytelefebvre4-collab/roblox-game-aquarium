-- Point d'entrée serveur : démarre les services et gère l'arrivée des joueurs.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Services = script.Services
local AquariumService = require(Services.AquariumService)
local DataService = require(Services.DataService)
local IncomeService = require(Services.IncomeService)
local MapService = require(Services.MapService)
local RodService = require(Services.RodService)
require(Services.FishingService)
require(Services.InventoryService)
local Shared = ReplicatedStorage.Shared
local Dev = require(Shared.Config.Dev)
local GameConfig = require(Shared.GameConfig)
local Layout = require(Shared.Layout)
local Net = require(Shared.Net)

if RunService:IsStudio() then
	require(script.SelfCheck)()
end

MapService.build()
AquariumService.build()
IncomeService.start()

-- Téléportation rapide depuis l'interface : bout du ponton, son aquarium, boutique de cannes.
Net.handle("Teleport", function(player, place)
	local character = player.Character
	if not character then
		return { ok = false, reason = "Personnage introuvable." }
	end
	if place == "Dock" then
		local dock = Layout.dock()
		character:PivotTo(dock * CFrame.new(0, 3.5, -GameConfig.Map.DockLength - 2))
	elseif place == "Aquarium" then
		if not AquariumService.get(player) then
			return { ok = false, reason = "Tu n'as pas de parcelle." }
		end
		AquariumService.sendHome(player)
	elseif place == "Shop" then
		local center = GameConfig.Map.ShopCenter
		character:PivotTo(CFrame.lookAt(center + Vector3.new(0, 3, 12), center + Vector3.new(0, 3, -10)))
	else
		return { ok = false, reason = "Lieu inconnu." }
	end
	return { ok = true }
end)

local function onPlayerAdded(player: Player)
	local data = DataService.load(player)
	if not data then
		return
	end
	if RunService:IsStudio() and Dev.StartCoins > 0 and data.Coins < Dev.StartCoins then
		data.Coins = Dev.StartCoins
	end
	if not AquariumService.assign(player) then
		-- ne devrait pas arriver si Game Settings limite le serveur à 8 joueurs
		Net.notify(player, "Plus de parcelle libre sur ce serveur.", "warning")
	end
	IncomeService.catchUp(player, data)
	RodService.giveRod(player)
	DataService.sync(player)
end

Players.PlayerAdded:Connect(onPlayerAdded)
for _, player in Players:GetPlayers() do
	task.spawn(onPlayerAdded, player)
end
