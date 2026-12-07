-- Améliorations de l'aquarium (section 6.2), achetées en pièces, prix croissants.
--   price(n) = basePrice × priceGrowth^n pour passer du niveau n au niveau n+1
--   level    = niveau de joueur requis

local Upgrades = {}

Upgrades.List = {
	{ id = "Filter", name = "Filtre", text = "Croissance +5 % par niveau", max = 20, basePrice = 500, priceGrowth = 1.6, level = 1 },
	{ id = "Lamp", name = "Lampe", text = "Revenu +5 % par niveau", max = 20, basePrice = 800, priceGrowth = 1.6, level = 1 },
	{ id = "Heater", name = "Couveuse chauffante", text = "Incubation 10 % plus rapide par niveau", max = 10, basePrice = 1000, priceGrowth = 1.8, level = 3 },
	{ id = "Expansion", name = "Agrandissement", text = "+5 places de poissons", max = 18, basePrice = 1500, priceGrowth = 1.7, level = 2 },
	{ id = "Incubators", name = "Couveuse supplémentaire", text = "+1 couveuse (12 au maximum, 15 avec le pass VIP)", max = 9, basePrice = 2000, priceGrowth = 2, level = 2 },
	{ id = "OfflineCap", name = "Coffre au long cours", text = "Revenu hors ligne : 8 h → 12 h → 24 h", max = 2, basePrice = 50000, priceGrowth = 10, level = 8 },
	{ id = "AutoCollect", name = "Collecteur automatique", text = "Ton coffre se vide tout seul dans ta bourse", max = 1, basePrice = 250000, priceGrowth = 1, level = 15 },
}

Upgrades.ById = {}
for order, upgrade in Upgrades.List do
	upgrade.order = order
	Upgrades.ById[upgrade.id] = upgrade
end

Upgrades.FilterBonus = 0.05
Upgrades.LampBonus = 0.05
Upgrades.HeaterBonus = 0.1
Upgrades.ExpansionSlots = 5
Upgrades.OfflineHours = { 8, 12, 24 }
Upgrades.AutoCollectEvery = 30 -- secondes

function Upgrades.price(upgrade, currentLevel: number): number
	return math.floor(upgrade.basePrice * upgrade.priceGrowth ^ currentLevel)
end

-- Nourrir (section 6.4) : croissance ×2 pendant 10 min, toutes les 30 min. Jamais de punition.
Upgrades.Feed = { multiplier = 2, seconds = 600, cooldown = 1800 }

return Upgrades
