-- Vérifications lancées en Studio au démarrage : cohérence de GameConfig et tirage simulé.
-- Une erreur ici apparaît en rouge dans Output et signale un réglage cassé avant de jouer.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local GameConfig = require(Shared.GameConfig)
local NetConfig = require(Shared.Config.Net)
local Format = require(Shared.Format)
local Odds = require(Shared.Odds)

local SIMULATED_CASTS = 100000

return function()
	-- Raretés : ordre croissant des X
	local previous = 1
	for i, rarity in GameConfig.Rarities do
		if i > 1 then
			assert(rarity.oneIn and rarity.oneIn > previous, rarity.id .. " : oneIn doit croître avec la rareté")
			previous = rarity.oneIn
		end
		assert(GameConfig.Minigame[rarity.id], rarity.id .. " : réglage du mini-jeu manquant")
		assert(GameConfig.Effects[rarity.id], rarity.id .. " : réglage des effets manquant")
	end

	-- Poissons : 18 espèces, répartition 5/4/3/3/2/1, valeurs positives
	local expected = { Common = 5, Uncommon = 4, Rare = 3, Epic = 3, Legendary = 2, Mythic = 1 }
	local counts = {}
	for _, s in GameConfig.Fish do
		assert(GameConfig.RaritiesById[s.rarity], s.id .. " : rareté inconnue")
		assert(s.value > 0 and s.income > 0 and s.size > 0, s.id .. " : valeurs > 0")
		assert(s.weight[1] > 0 and s.weight[2] >= s.weight[1], s.id .. " : poids min <= max")
		counts[s.rarity] = (counts[s.rarity] or 0) + 1
	end
	assert(#GameConfig.Fish == 18, "18 espèces prévues")
	for id, n in expected do
		assert(counts[id] == n, `{id} : {n} espèces prévues, {counts[id] or 0} trouvées`)
	end

	-- Cannes : prix, chance et vitesse croissants
	for i = 2, #GameConfig.Rods do
		local a, b = GameConfig.Rods[i - 1], GameConfig.Rods[i]
		assert(b.price > a.price, b.id .. " : prix croissants")
		assert(b.luck > a.luck, b.id .. " : chance croissante")
		assert(b.speed <= a.speed, b.id .. " : délai décroissant")
	end
	assert(GameConfig.Rods[1].price == 0, "la première canne est gratuite")

	-- Aquarium : capacités, multiplicateurs, prix et tailles croissants
	local levels = GameConfig.Aquarium.Levels
	for i = 2, #levels do
		local a, b = levels[i - 1], levels[i]
		assert(b.capacity > a.capacity, `aquarium niv. {i} : capacité croissante`)
		assert(b.income > a.income, `aquarium niv. {i} : revenu croissant`)
		assert(b.price > a.price, `aquarium niv. {i} : prix croissant`)
		assert(b.tank.X >= a.tank.X and b.tank.Y >= a.tank.Y and b.tank.Z >= a.tank.Z, `aquarium niv. {i} : bassin qui grandit`)
		assert(b.tank.X <= GameConfig.Map.PlotSize - 8, `aquarium niv. {i} : bassin trop grand pour la parcelle`)
	end
	assert(levels[#levels].capacity <= GameConfig.Economy.InventoryMax, "capacité max <= inventaire max")

	-- Remotes : chaque requête a une limite de fréquence positive
	for name, gap in NetConfig.Requests do
		assert(type(gap) == "number" and gap > 0, name .. " : limite de fréquence invalide")
	end

	-- Valeur d'un poisson : poids min et max donnent les facteurs prévus
	local guppy = GameConfig.Fish[1]
	assert(math.abs(Odds.factor(guppy, guppy.weight[1]) - GameConfig.WeightFactor[1]) < 1e-6, "facteur au poids min")
	assert(math.abs(Odds.factor(guppy, guppy.weight[2]) - GameConfig.WeightFactor[2]) < 1e-6, "facteur au poids max")

	-- Tirage simulé : SIMULATED_CASTS lancers par canne, comparés aux chances affichées
	local rng = Random.new(1)
	local lines = { `[SelfCheck] Tirage simulé ({Format.thousands(SIMULATED_CASTS)} lancers par canne) :` }
	for _, rod in GameConfig.Rods do
		local chances = Odds.rarityChances(rod)
		local sum = 0
		for _, p in chances do
			sum += p
		end
		assert(math.abs(sum - 1) < 1e-9, rod.id .. " : les chances doivent faire 100 %")
		local hits = {}
		for _ = 1, SIMULATED_CASTS do
			local species = Odds.rollFish(rod, rng)
			hits[species.rarity] = (hits[species.rarity] or 0) + 1
		end
		local parts = {}
		for _, rarity in GameConfig.Rarities do
			local expectedHits = chances[rarity.id] * SIMULATED_CASTS
			local got = hits[rarity.id] or 0
			-- écart toléré : 5 écarts-types (+3 pour les très petites valeurs)
			local tolerance = 5 * math.sqrt(expectedHits * (1 - chances[rarity.id])) + 3
			assert(math.abs(got - expectedHits) <= tolerance,
				`{rod.id} / {rarity.id} : {got} tirés pour {math.floor(expectedHits)} attendus`)
			table.insert(parts, `{rarity.name} {Format.oneIn(Odds.oneIn(chances[rarity.id]))} ({got})`)
		end
		table.insert(lines, `  {rod.name} (×{rod.luck}) : ` .. table.concat(parts, " · "))
	end
	print(table.concat(lines, "\n"))
	print("[SelfCheck] GameConfig cohérent.")
end
