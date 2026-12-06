-- Types d'œufs (section 5). Chaque type a sa table de probabilités d'espèces (poids relatifs),
-- son temps d'incubation et son prix en boutique (nil = pas vendu en boutique).
-- Phase 1 : trois œufs de boutique. Les espèces de nuit, d'épave et d'événement n'y sont pas.

local Eggs = {}

-- Répartit le poids d'une rareté à parts égales entre plusieurs espèces.
local function spread(weights, total: number, species: { string })
	for _, id in species do
		weights[id] = total / #species
	end
	return weights
end

local COMMONS = { "Clownfish", "Guppy", "Neon", "Goby", "PinkShrimp" }
local UNCOMMONS = { "Angelfish", "Seahorse", "BlueTang", "HermitCrab", "Butterflyfish" }
local RARES = { "Sunfish", "Stingray", "RubyJelly", "MandarinOctopus" } -- sans le Poisson-Lanterne (nuit)
local EPICS = { "CoralTurtle", "MiniWhaleShark", "LeafySeadragon" } -- sans le Poisson-Fantôme (épave)

local function weights(parts)
	local w = {}
	for _, part in parts do
		spread(w, part[1], part[2])
	end
	return w
end

Eggs.List = {
	{
		id = "LagoonEgg", name = "Œuf de Lagon", price = 50, incubateSeconds = 30,
		color = Color3.fromRGB(120, 220, 230),
		weights = weights({ { 85, COMMONS }, { 15, UNCOMMONS } }),
	},
	{
		id = "ReefEgg", name = "Œuf de Récif", price = 400, incubateSeconds = 180,
		color = Color3.fromRGB(255, 150, 120),
		weights = weights({ { 40, COMMONS }, { 50, UNCOMMONS }, { 10, RARES } }),
	},
	{
		id = "OpenSeaEgg", name = "Œuf du Large", price = 2500, incubateSeconds = 600,
		color = Color3.fromRGB(60, 110, 200),
		weights = weights({ { 60, UNCOMMONS }, { 37, RARES }, { 3, EPICS } }),
	},
}

Eggs.ById = {}
for _, egg in Eggs.List do
	Eggs.ById[egg.id] = egg
end

return Eggs
