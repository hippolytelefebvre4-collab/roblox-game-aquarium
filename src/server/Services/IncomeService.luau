-- Revenu passif (section 7.2) : les poissons juvéniles et adultes de l'aquarium remplissent le coffre collecteur.
-- Hors ligne (section 7.3) : revenu à 50 %, plafonné à 8 h, crédité dans le coffre au retour.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local AquariumConfig = require(Shared.Config.Aquarium)
local Economy = require(Shared.Config.Economy)
local Upgrades = require(Shared.Config.Upgrades)
local Bonuses = require(Shared.Bonuses)
local Growth = require(Shared.Growth)
local Layout = require(Shared.Layout)
local Net = require(Shared.Net)
local Util = require(Shared.Util)
local AquariumService = require(script.Parent.AquariumService)
local ClockService = require(script.Parent.ClockService)
local DataService = require(script.Parent.DataService)
local ProgressService = require(script.Parent.ProgressService)

local IncomeService = {}

local lastTick = {} -- [Player] = os.time() du dernier passage de la boucle

-- Pièces produites par tous les poissons de l'aquarium entre t0 et t1 (lampe, beauté, renaissances compris).
function IncomeService.produced(data, t0: number, t1: number): number
	local total = 0
	for _, fish in data.Fish do
		total += Growth.incomeBetween(fish, t0, t1)
	end
	return total * Bonuses.incomeMultiplier(data)
end

ClockService.onTick(function(player, data, now)
	local from = lastTick[player] or now
	lastTick[player] = now
	if now > from then
		data.Aquarium.ChestCoins += IncomeService.produced(data, from, now)
		AquariumService.publishChest(player, data.Aquarium.ChestCoins)
	end
	-- collecteur automatique : vide le coffre dans la bourse toutes les 30 s
	if Bonuses.level(data, "AutoCollect") > 0 and now % Upgrades.AutoCollectEvery == 0 and data.Aquarium.ChestCoins >= 1 then
		local amount = math.floor(data.Aquarium.ChestCoins)
		data.Aquarium.ChestCoins -= amount
		DataService.addCoins(player, amount)
		AquariumService.publishChest(player, data.Aquarium.ChestCoins)
		ProgressService.add(player, "Collect", amount)
	end
end)

-- À l'arrivée : revenu hors ligne dans le coffre. Renvoie les pièces gagnées pendant l'absence.
function IncomeService.catchUp(player: Player, data): number
	local now = os.time()
	local earned = 0
	if data.LastOnline > 0 and now > data.LastOnline then
		local until_ = math.min(now, data.LastOnline + Bonuses.offlineCap(data))
		earned = IncomeService.produced(data, data.LastOnline, until_) * Economy.OfflineIncomeRate
		data.Aquarium.ChestCoins += earned
	end
	lastTick[player] = now
	AquariumService.publishChest(player, data.Aquarium.ChestCoins)
	return earned
end

local function collect(player: Player)
	local data = DataService.get(player)
	local plot = AquariumService.get(player)
	if not data or not plot then
		return { ok = false, reason = "Tu n'as pas de parcelle." }
	end
	if not Util.near(player, Layout.chest(plot.index).Position, AquariumConfig.InteractDistance) then
		return { ok = false, reason = "Approche-toi de ton coffre." }
	end
	local amount = math.floor(data.Aquarium.ChestCoins)
	if amount <= 0 then
		return { ok = false, reason = "Le coffre est vide pour l'instant." }
	end
	data.Aquarium.ChestCoins -= amount
	DataService.addCoins(player, amount)
	AquariumService.publishChest(player, data.Aquarium.ChestCoins)
	Net.fire("Collected", player, amount)
	ProgressService.add(player, "Collect", amount)
	return { ok = true, amount = amount }
end

Net.handle("CollectChest", collect)

-- Marcher sur son coffre le collecte aussi (seulement le propriétaire de la parcelle).
local lastTouch = {}
function IncomeService.init()
	for _, plot in AquariumService.all() do
		plot.model.Chest.Touched:Connect(function(hit)
			local player = Players:GetPlayerFromCharacter(hit.Parent)
			if player and AquariumService.get(player) == plot and os.clock() - (lastTouch[player] or 0) > 3 then
				lastTouch[player] = os.clock()
				collect(player)
			end
		end)
	end
end

Players.PlayerRemoving:Connect(function(player)
	lastTick[player] = nil
	lastTouch[player] = nil
end)

return IncomeService
