-- Décorations (section 6.1 et 6.3) : posées sur les 12 emplacements de la parcelle, elles donnent de la beauté.
-- La beauté (décorations + poissons rares de l'aquarium) donne jusqu'à +25 % de revenu.

local Decorations = {}

local function c(r, g, b)
	return Color3.fromRGB(r, g, b)
end

Decorations.List = {
	{ id = "Rock", name = "Rocher", price = 300, currency = "Coins", beauty = 1, color = c(120, 120, 110), size = Vector3.new(4, 3, 4), shape = "Ball" },
	{ id = "Seaweed", name = "Algues", price = 500, currency = "Coins", beauty = 1, color = c(60, 160, 80), size = Vector3.new(1.5, 6, 1.5), shape = "Block" },
	{ id = "Shell", name = "Grand coquillage", price = 1200, currency = "Coins", beauty = 2, color = c(250, 220, 210), size = Vector3.new(3, 2, 3), shape = "Ball" },
	{ id = "Coral", name = "Corail", price = 2500, currency = "Coins", beauty = 3, color = c(255, 120, 100), size = Vector3.new(3, 5, 3), shape = "Cylinder" },
	{ id = "Starfish", name = "Étoile de mer géante", price = 6000, currency = "Coins", beauty = 4, color = c(255, 170, 60), size = Vector3.new(4, 0.6, 4), shape = "Block" },
	{ id = "TreasureChest", name = "Coffre au trésor", price = 15000, currency = "Coins", beauty = 6, color = c(160, 110, 50), size = Vector3.new(4, 3, 3), shape = "Block" },
	{ id = "Lantern", name = "Lanterne", price = 30000, currency = "Coins", beauty = 7, color = c(255, 220, 120), size = Vector3.new(1.5, 5, 1.5), shape = "Cylinder", light = true },
	{ id = "Anchor", name = "Ancre", price = 60000, currency = "Coins", beauty = 9, color = c(90, 95, 110), size = Vector3.new(3, 6, 1), shape = "Block" },
	{ id = "Castle", name = "Château de sable", price = 150000, currency = "Coins", beauty = 12, color = c(230, 200, 140), size = Vector3.new(6, 7, 6), shape = "Block" },
	{ id = "Arch", name = "Arche de corail", price = 400000, currency = "Coins", beauty = 15, color = c(255, 140, 160), size = Vector3.new(8, 7, 2), shape = "Block" },
	-- Premium (perles)
	{ id = "PearlFountain", name = "Fontaine de nacre", price = 60, currency = "Pearls", beauty = 14, color = c(245, 235, 250), size = Vector3.new(5, 6, 5), shape = "Cylinder", light = true },
	{ id = "GoldenStatue", name = "Statue dorée", price = 150, currency = "Pearls", beauty = 20, color = c(255, 205, 60), size = Vector3.new(3, 8, 3), shape = "Block", light = true },
	-- Exclusives (calendrier, roue, événements) : pas en boutique
	{ id = "TideBanner", name = "Bannière des Marées", beauty = 10, color = c(60, 200, 200), size = Vector3.new(4, 8, 0.5), shape = "Block" },
	{ id = "RainbowShell", name = "Coquillage arc-en-ciel", beauty = 18, color = c(255, 150, 220), size = Vector3.new(4, 3, 4), shape = "Ball", light = true },
	-- Saisonnières (boutique de coquillages, voir Config/Events)
	{ id = "SnowGlobe", name = "Boule à neige", beauty = 12, color = c(220, 240, 255), size = Vector3.new(4, 4, 4), shape = "Ball", light = true },
	{ id = "BeachUmbrella", name = "Parasol de plage", beauty = 12, color = c(255, 110, 90), size = Vector3.new(1, 7, 1), shape = "Cylinder" },
}

Decorations.ById = {}
for order, deco in Decorations.List do
	deco.order = order
	Decorations.ById[deco.id] = deco
end

Decorations.Slots = 12
Decorations.MaxBonus = 0.25 -- +25 % de revenu au maximum
Decorations.BonusPerBeauty = 0.005 -- 50 points de beauté = +25 %
-- Beauté apportée par chaque poisson de l'aquarium, selon sa rareté.
Decorations.FishBeauty = { Common = 0, Uncommon = 0, Rare = 1, Epic = 2, Legendary = 4, Mythic = 8, Secret = 15 }

return Decorations
