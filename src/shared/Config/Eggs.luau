-- Types d'œufs (section 5). Chaque type a sa table de probabilités d'espèces (poids relatifs),
-- son temps d'incubation, et s'il est vendu à la Couveuse : son prix et son stock au réassort (section 5.1).
--   stock = { chance d'être en stock à un réassort, quantité par joueur }
--   announce = message à tout le serveur quand il arrive en stock
--   level    = niveau de joueur requis pour l'acheter

local Eggs = {}

Eggs.RestockSeconds = 300 -- réassort commun à tout le serveur toutes les 5 min

-- Répartit le poids d'une rareté à parts égales entre plusieurs espèces.
local function spread(weights, total: number, species: { string })
	for _, id in species do
		weights[id] = (weights[id] or 0) + total / #species
	end
	return weights
end

local COMMONS = { "Clownfish", "Guppy", "Neon", "Goby", "PinkShrimp" }
local UNCOMMONS = { "Angelfish", "Seahorse", "BlueTang", "HermitCrab", "Butterflyfish" }
local RARES = { "Sunfish", "Stingray", "RubyJelly", "MandarinOctopus" } -- sans le Poisson-Lanterne (nuit)
local EPICS = { "CoralTurtle", "MiniWhaleShark", "LeafySeadragon" } -- sans le Poisson-Fantôme (épave)
local LEGENDARIES = { "BabyKraken", "CelestialManta", "AncientCoelacanth" }
local MYTHICS = { "PearlLeviathan", "AbyssSiren" }

local function weights(parts)
	local w = {}
	for _, part in parts do
		spread(w, part[1], part[2])
	end
	return w
end

Eggs.List = {
	-- Boutique de Perla
	{
		id = "LagoonEgg", name = "Œuf de Lagon", price = 50, incubateSeconds = 30, tier = "Common",
		stock = { chance = 1, perPlayer = 5 },
		color = Color3.fromRGB(120, 220, 230),
		weights = weights({ { 85, COMMONS }, { 15, UNCOMMONS } }),
	},
	{
		id = "ReefEgg", name = "Œuf de Récif", price = 400, incubateSeconds = 180, tier = "Uncommon",
		stock = { chance = 0.6, perPlayer = 3 },
		color = Color3.fromRGB(255, 150, 120),
		weights = weights({ { 40, COMMONS }, { 50, UNCOMMONS }, { 10, RARES } }),
	},
	{
		id = "OpenSeaEgg", name = "Œuf du Large", price = 2500, incubateSeconds = 600, tier = "Rare",
		stock = { chance = 0.25, perPlayer = 2 },
		color = Color3.fromRGB(60, 110, 200),
		weights = weights({ { 60, UNCOMMONS }, { 37, RARES }, { 3, EPICS } }),
	},
	{
		id = "AbyssEgg", name = "Œuf Abyssal", price = 25000, level = 10, incubateSeconds = 1800, tier = "Epic", announce = true,
		stock = { chance = 0.05, perPlayer = 1 },
		color = Color3.fromRGB(40, 30, 90),
		weights = weights({ { 50, RARES }, { 40, EPICS }, { 9.5, LEGENDARIES }, { 0.5, MYTHICS } }),
	},
	{
		id = "GoldenEgg", name = "Œuf Doré", price = 100000, level = 20, incubateSeconds = 3600, tier = "Legendary", announce = true,
		stock = { chance = 0.01, perPlayer = 1 },
		color = Color3.fromRGB(255, 200, 60),
		weights = weights({ { 70, EPICS }, { 28, LEGENDARIES }, { 2, MYTHICS } }),
	},

	-- Obtenus ailleurs (pêche, bassins, roue, calendrier, épave, événements)
	{
		id = "NightEgg", name = "Œuf Nocturne", incubateSeconds = 300, tier = "Rare",
		color = Color3.fromRGB(30, 50, 110),
		weights = weights({ { 40, { "Lanternfish" } }, { 40, UNCOMMONS }, { 20, RARES } }),
	},
	{
		id = "WreckEgg", name = "Œuf de l'Épave", incubateSeconds = 900, tier = "Epic",
		color = Color3.fromRGB(150, 120, 80),
		weights = weights({ { 45, RARES }, { 40, EPICS }, { 15, { "GhostFish" } } }),
	},
	{
		id = "LegendaryEgg", name = "Œuf Légendaire", incubateSeconds = 3600, tier = "Legendary",
		color = Color3.fromRGB(255, 170, 40),
		weights = weights({ { 100, LEGENDARIES } }),
	},
	{
		id = "MythicEgg", name = "Œuf Mythique", incubateSeconds = 7200, tier = "Mythic",
		color = Color3.fromRGB(255, 80, 140),
		weights = weights({ { 100, MYTHICS } }),
	},
	{
		id = "EventEgg", name = "Œuf d'Événement", incubateSeconds = 1200, tier = "Epic",
		color = Color3.fromRGB(255, 120, 220),
		weights = weights({ { 50, RARES }, { 38, EPICS }, { 10, LEGENDARIES }, { 1.9, MYTHICS }, { 0.1, { "EternalRainbow" } } }),
	},
	-- Œuf vedette du jour : l'espèce est choisie chaque jour (Eggs.Featured) et stockée dans l'œuf.
	{
		id = "FeaturedEgg", name = "Œuf Vedette", incubateSeconds = 600, tier = "Rare",
		color = Color3.fromRGB(255, 240, 150),
		weights = {}, -- remplacé par l'espèce de l'œuf
	},
	-- Œuf du Bassin de Reproduction : espèce et bonus de mutation stockés dans l'œuf.
	{
		id = "BreedEgg", name = "Œuf du Bassin", incubateSeconds = 300, tier = "Rare",
		color = Color3.fromRGB(150, 230, 200),
		weights = {}, -- remplacé par l'espèce de l'œuf
	},
}

-- Espèce vedette : tirée chaque jour parmi ces raretés, une fois par joueur et par jour, prix selon la rareté.
Eggs.Featured = {
	rarities = { "Uncommon", "Rare", "Epic" },
	price = { Uncommon = 800, Rare = 6000, Epic = 40000 },
}

Eggs.ById = {}
for order, egg in Eggs.List do
	egg.order = order
	Eggs.ById[egg.id] = egg
end

return Eggs
