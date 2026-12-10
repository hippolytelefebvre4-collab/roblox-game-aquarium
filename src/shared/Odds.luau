-- Calculs partagés serveur / client à partir de GameConfig : chances par canne, tirage, valeur d'un poisson.
-- Le serveur s'en sert pour tirer et payer ; le client seulement pour afficher (« 1 sur X », prix, revenu).

local GameConfig = require(script.Parent.GameConfig)

local Odds = {}

local Rarities = GameConfig.Rarities

-- Probabilité de chaque rareté avec une canne. On teste de la plus rare à la plus commune :
-- chance = luck / X (plafonnée à 1) parmi ce qui reste. Les raretés hautes gardent exactement « 1 sur X / luck » ;
-- avec une très bonne canne, les communs disparaissent (tout le reste devient au moins Peu commun).
local cache = {}
function Odds.rarityChances(rod): { [string]: number }
	if cache[rod] then
		return cache[rod]
	end
	local chances, remaining = {}, 1
	for i = #Rarities, 2, -1 do
		local rarity = Rarities[i]
		local p = remaining * math.min(1, rod.luck / rarity.oneIn)
		chances[rarity.id] = p
		remaining -= p
	end
	chances[Rarities[1].id] = math.max(0, remaining)
	cache[rod] = chances
	return chances
end

-- 0.0002 -> 5000 (« 1 sur 5 000 »). math.huge si impossible.
function Odds.oneIn(p: number): number
	return if p > 0 then 1 / p else math.huge
end

-- Espèces d'une rareté par lieu de pêche (ordre de GameConfig.Fish) : "Lake" ou species.pool (bassin de lave).
-- Dans un bassin, une rareté sans espèce propre retombe sur celles du lac.
local byPool = {}
for _, species in GameConfig.Fish do
	local pool = species.pool or "Lake"
	byPool[pool] = byPool[pool] or {}
	byPool[pool][species.rarity] = byPool[pool][species.rarity] or {}
	table.insert(byPool[pool][species.rarity], species)
end
function Odds.speciesOf(rarityId: string, pool: string?)
	local list = byPool[pool or "Lake"]
	return list and list[rarityId] or byPool.Lake[rarityId] or {}
end

-- « 1 sur X » d'une espèce précise avec une canne (les espèces d'une rareté sont équiprobables).
function Odds.speciesOneIn(species, rod): number
	local p = Odds.rarityChances(rod)[species.rarity] / #Odds.speciesOf(species.rarity, species.pool)
	return Odds.oneIn(p)
end

function Odds.rollRarity(rod, rng: Random): string
	local roll = rng:NextNumber()
	local chances = Odds.rarityChances(rod)
	for i = #Rarities, 1, -1 do
		local id = Rarities[i].id
		roll -= chances[id]
		if roll < 0 then
			return id
		end
	end
	return Rarities[1].id
end

-- Tire un poisson : espèce et poids (kg, 2 décimales). forced : rareté imposée (test en Studio). pool : "Lava" au bassin de lave.
function Odds.rollFish(rod, rng: Random, forced: string?, pool: string?)
	local rarity = forced or Odds.rollRarity(rod, rng)
	local list = Odds.speciesOf(rarity, pool)
	local species = list[rng:NextInteger(1, #list)]
	local t = rng:NextNumber() ^ GameConfig.WeightSkew
	local weight = species.weight[1] + (species.weight[2] - species.weight[1]) * t
	return species, math.floor(weight * 100 + 0.5) / 100
end

-- Multiplicateur dû au poids : de WeightFactor[1] (plus léger) à WeightFactor[2] (plus lourd).
function Odds.factor(species, weight: number): number
	local span = species.weight[2] - species.weight[1]
	local t = if span > 0 then math.clamp((weight - species.weight[1]) / span, 0, 1) else 0.5
	local f = GameConfig.WeightFactor
	return f[1] + (f[2] - f[1]) * t
end

-- fish = { Species, Weight } (format de la sauvegarde)
function Odds.value(fish): number
	local species = GameConfig.FishById[fish.Species]
	return if species then math.floor(species.value * Odds.factor(species, fish.Weight)) else 0
end

-- Revenu par seconde d'un poisson (hors multiplicateur de l'aquarium).
function Odds.income(fish): number
	local species = GameConfig.FishById[fish.Species]
	return if species then species.income * Odds.factor(species, fish.Weight) else 0
end

-- Revenu total par seconde de l'aquarium d'un profil (poissons placés × multiplicateur du niveau).
function Odds.aquariumIncome(data): number
	local total = 0
	for _, uid in data.Aquarium.Fish do
		local fish = data.Inventory[uid]
		if fish then
			total += Odds.income(fish)
		end
	end
	local level = GameConfig.Aquarium.Levels[data.Aquarium.Level] or GameConfig.Aquarium.Levels[1]
	return total * level.income
end

-- Places occupées et places totales de l'aquarium d'un profil.
function Odds.slots(data): (number, number)
	local used = 0
	for _, uid in data.Aquarium.Fish do
		local fish = data.Inventory[uid]
		if fish and GameConfig.FishById[fish.Species] then
			used += GameConfig.slotsOf(fish.Species)
		end
	end
	local level = GameConfig.Aquarium.Levels[data.Aquarium.Level] or GameConfig.Aquarium.Levels[1]
	return used, level.capacity
end

return Odds
