-- Point d'entrée serveur : démarre les services et gère l'arrivée des joueurs.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Services = script.Services
local AquariumService = require(Services.AquariumService)
local DataService = require(Services.DataService)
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
	if not AquariumService.assign(player) then
		-- ne devrait pas arriver si Game Settings limite le serveur à 8 joueurs
		Net.notify(player, "Plus de parcelle libre sur ce serveur.", "warning")
	end
	DataService.sync(player)
end

Players.PlayerAdded:Connect(onPlayerAdded)
for _, player in Players:GetPlayers() do
	task.spawn(onPlayerAdded, player)
end
