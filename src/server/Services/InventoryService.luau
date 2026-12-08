-- Vente des poissons de l'inventaire (un par un, ou tous les communs hors aquarium). Prix lu dans la config.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local GameConfig = require(Shared.GameConfig)
local Net = require(Shared.Net)
local Odds = require(Shared.Odds)
local AquariumService = require(script.Parent.AquariumService)
local DataService = require(script.Parent.DataService)

Net.handle("SellFish", function(player, uid)
	local data = DataService.get(player)
	local fish = data and type(uid) == "string" and data.Inventory[uid]
	if not fish then
		return { ok = false, reason = "Poisson introuvable." }
	end
	local index = table.find(data.Aquarium.Fish, uid)
	if index then
		table.remove(data.Aquarium.Fish, index)
		AquariumService.publish(player)
	end
	local value = Odds.value(fish)
	data.Inventory[uid] = nil
	data.Stats.Sold += 1
	DataService.addCoins(player, value)
	return { ok = true, coins = value }
end)

-- Tous les communs qui ne sont pas dans l'aquarium.
Net.handle("SellCommons", function(player)
	local data = DataService.get(player)
	if not data then
		return { ok = false, reason = "Données introuvables." }
	end
	local placed = {}
	for _, uid in data.Aquarium.Fish do
		placed[uid] = true
	end
	local total, count = 0, 0
	for uid, fish in data.Inventory do
		if not placed[uid] and GameConfig.FishById[fish.Species].rarity == "Common" then
			total += Odds.value(fish)
			count += 1
			data.Inventory[uid] = nil
		end
	end
	if count == 0 then
		return { ok = false, reason = "Aucun poisson commun à vendre." }
	end
	data.Stats.Sold += count
	DataService.addCoins(player, total)
	return { ok = true, coins = total, count = count }
end)

return {}
