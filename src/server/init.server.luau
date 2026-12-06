-- Point d'entrée serveur : démarre les services et gère l'arrivée des joueurs.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Services = script.Services
local AquariumService = require(Services.AquariumService)
local ClockService = require(Services.ClockService)
local DataService = require(Services.DataService)
local EggService = require(Services.EggService)
local FishService = require(Services.FishService)
local MapService = require(Services.MapService)
require(Services.ShopService)
local Net = require(game:GetService("ReplicatedStorage").Shared.Net)

if RunService:IsStudio() then
	require(script.SelfCheck)()
end

MapService.build()
AquariumService.build()

local function onPlayerAdded(player: Player)
	local data = DataService.load(player)
	if not data then
		return
	end
	if AquariumService.assign(player) then
		FishService.publishAll(player, data)
		EggService.catchUp(player, data)
	else
		-- ne devrait pas arriver si Game Settings limite le serveur à 8 joueurs
		Net.notify(player, "Plus de parcelle libre sur ce serveur.", "warning")
	end
	DataService.sync(player)
end

ClockService.start()
Players.PlayerAdded:Connect(onPlayerAdded)
for _, player in Players:GetPlayers() do
	task.spawn(onPlayerAdded, player)
end
