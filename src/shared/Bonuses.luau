-- Bonus calculés depuis les données du joueur (améliorations, beauté, renaissances, game passes).
-- Partagé : le serveur les applique, le client les affiche avec les mêmes formules.

local Config = script.Parent.Config
local AquariumConfig = require(Config.Aquarium)
local Decorations = require(Config.Decorations)
local Economy = require(Config.Economy)
local FishConfig = require(Config.Fish)
local Monetization = require(Config.Monetization)
local Upgrades = require(Config.Upgrades)

local Bonuses = {}

function Bonuses.level(data, id: string): number
	return data.Aquarium.Upgrades[id] or 0
end

-- Game pass possédé (enregistré dans le profil par MonetizationService).
function Bonuses.hasPass(data, id: string): boolean
	return data.Passes[id] == true
end

-- Vitesse de croissance des poissons de l'aquarium (filtre). Le nourrissage s'ajoute par poisson.
function Bonuses.growthSpeed(data): number
	return (1 + Upgrades.FilterBonus * Bonuses.level(data, "Filter")) * (if Bonuses.hasPass(data, "DoubleGrowth") then 2 else 1)
end

function Bonuses.incubateSpeed(data): number
	return 1 + Upgrades.HeaterBonus * Bonuses.level(data, "Heater")
end

function Bonuses.fishSlots(data): number
	return AquariumConfig.StartFishSlots + Upgrades.ExpansionSlots * Bonuses.level(data, "Expansion")
end

function Bonuses.incubators(data): number
	local vip = if Bonuses.hasPass(data, "VIPIncubators") then Monetization.VIPIncubators else 0
	return math.min(AquariumConfig.MaxIncubators, AquariumConfig.StartIncubators + Bonuses.level(data, "Incubators") + vip)
end

function Bonuses.inventorySlots(data): number
	return AquariumConfig.InventorySlots + (if Bonuses.hasPass(data, "GiantInventory") then Monetization.GiantInventorySlots else 0)
end

function Bonuses.autoCollect(data): boolean
	return Bonuses.level(data, "AutoCollect") > 0 or Bonuses.hasPass(data, "AutoCollect")
end

function Bonuses.offlineCap(data): number
	return Upgrades.OfflineHours[Bonuses.level(data, "OfflineCap") + 1] * 3600
end

-- Points de beauté : décorations posées + poissons rares dans l'aquarium.
function Bonuses.beauty(data): number
	local total = 0
	for _, decoId in data.Aquarium.Decorations do
		local deco = Decorations.ById[decoId]
		total += if deco then deco.beauty else 0
	end
	for _, fish in data.Fish do
		if fish.Location == "Aquarium" then
			total += Decorations.FishBeauty[FishConfig.ById[fish.Species].rarity] or 0
		end
	end
	return total
end

function Bonuses.beautyBonus(data): number
	return math.min(Decorations.MaxBonus, Bonuses.beauty(data) * Decorations.BonusPerBeauty)
end

-- Multiplicateur du revenu passif : lampe × beauté × renaissances × VIP.
function Bonuses.incomeMultiplier(data): number
	local lamp = 1 + Upgrades.LampBonus * Bonuses.level(data, "Lamp")
	local rebirth = 1 + Economy.RebirthIncomeBonus * data.Rebirths
	local pass = if Bonuses.hasPass(data, "VIP") then Monetization.VIPIncome else 1
	return lamp * (1 + Bonuses.beautyBonus(data)) * rebirth * pass
end

return Bonuses
