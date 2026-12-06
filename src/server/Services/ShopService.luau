-- Boutique simple de la Couveuse (Phase 1). Le réassort serveur toutes les 5 min arrive en Phase 2.
-- L'œuf acheté va dans le sac d'œufs du joueur ; il le pose ensuite dans une couveuse.

local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local AquariumConfig = require(Shared.Config.Aquarium)
local Eggs = require(Shared.Config.Eggs)
local MapConfig = require(Shared.Config.Map)
local Layout = require(Shared.Layout)
local Net = require(Shared.Net)
local Util = require(Shared.Util)
local DataService = require(script.Parent.DataService)

local ShopService = {}

-- Ajoute un œuf au sac du joueur (boutique aujourd'hui ; pêche, roue, quêtes... plus tard).
function ShopService.giveEgg(player: Player, eggType: string, source: string): string?
	local data = DataService.get(player)
	if not data or Util.count(data.Eggs) >= AquariumConfig.EggSlots then
		return nil
	end
	local uid = HttpService:GenerateGUID(false)
	data.Eggs[uid] = { EggType = eggType, Source = source }
	DataService.changed(player)
	return uid
end

Net.handle("BuyEgg", function(player, eggType)
	local data = DataService.get(player)
	local egg = type(eggType) == "string" and Eggs.ById[eggType]
	if not data or not egg or not egg.price then
		return { ok = false, reason = "Œuf inconnu." }
	end
	if not Util.near(player, Layout.zone("Hatchery").Position, MapConfig.ShopRadius) then
		return { ok = false, reason = "Va à la Couveuse pour acheter des œufs." }
	end
	if Util.count(data.Eggs) >= AquariumConfig.EggSlots then
		return { ok = false, reason = "Ton sac d'œufs est plein. Pose-les dans tes couveuses." }
	end
	if not DataService.spendCoins(player, egg.price) then
		return { ok = false, reason = "Pas assez de pièces." }
	end
	ShopService.giveEgg(player, egg.id, "Shop")
	data.Stats.EggsBought += 1
	return { ok = true }
end)

return ShopService
