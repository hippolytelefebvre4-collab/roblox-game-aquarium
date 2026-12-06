-- Point d'entrée serveur : démarre les services et gère l'arrivée des joueurs.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Services = script.Services
local DataService = require(Services.DataService)

if RunService:IsStudio() then
	require(script.SelfCheck)()
end

local function onPlayerAdded(player: Player)
	local data = DataService.load(player)
	if not data then
		return
	end
	DataService.sync(player)
end

Players.PlayerAdded:Connect(onPlayerAdded)
for _, player in Players:GetPlayers() do
	task.spawn(onPlayerAdded, player)
end
