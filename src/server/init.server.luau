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
local Util = require(Shared.Util)

if RunService:IsStudio() then
	require(script.SelfCheck)()
	-- Studio : workspace:SetAttribute("DevGiveFish", n) range n poissons (une espèce chacun, dans l'ordre) dans le sac de chaque joueur.
	workspace:GetAttributeChangedSignal("DevGiveFish"):Connect(function()
		local n = workspace:GetAttribute("DevGiveFish")
		if type(n) ~= "number" then
			return
		end
		workspace:SetAttribute("DevGiveFish", nil)
		for player in DataService.players() do
			local data = DataService.get(player)
			for i = 1, n do
				local species = GameConfig.Fish[(i - 1) % #GameConfig.Fish + 1]
				data.Inventory[DataService.newUid()] = { Species = species.id, Weight = species.weight and species.weight[1] or 1 }
			end
			DataService.changed(player)
		end
	end)
end

MapService.build()
AquariumService.build()
IncomeService.start()

-- Portails : le client lance l'effet de traversée et demande la téléportation ; le serveur vérifie que le joueur
-- est bien devant le portail de sa zone et respecte le délai entre deux traversées.
local lastPortal = {}
Net.handle("Portal", function(player, zone)
	if zone ~= "Hub" and zone ~= "Lake" then
		return { ok = false, reason = "Portail inconnu." }
	end
	local character = player.Character
	if not character or not character:FindFirstChild("HumanoidRootPart") then
		return { ok = false, reason = "Personnage introuvable." }
	end
	if not Util.near(player, Layout.portalCenter(zone).Position, GameConfig.Map.PortalReach) then
		return { ok = false, reason = "Approche-toi du portail." }
	end
	local now = os.clock()
	if lastPortal[player] and now - lastPortal[player] < GameConfig.Map.PortalCooldown then
		return { ok = false, reason = "Le portail se recharge…" }
	end
	lastPortal[player] = now
	local dest = if zone == "Hub" then "Lake" else "Hub"
	character:PivotTo(Layout.arrival(dest))
	return { ok = true, zone = dest }
end)
Players.PlayerRemoving:Connect(function(player)
	lastPortal[player] = nil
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
