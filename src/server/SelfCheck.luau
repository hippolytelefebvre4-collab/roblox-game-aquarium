-- Vérifications lancées en Studio au démarrage : cohérence de GameConfig et tirage simulé.
-- Une erreur ici apparaît en rouge dans Output et signale un réglage cassé avant de jouer.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local AssetIds = require(Shared.AssetIds)
local Creatures = require(Shared.Creatures)
local FishSpacing = require(Shared.FishSpacing)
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

	-- Poissons du lac (sans pool) : 18 espèces, répartition 5/4/3/3/2/1, valeurs positives
	local expected = { Common = 5, Uncommon = 4, Rare = 3, Epic = 3, Legendary = 2, Mythic = 1 }
	local counts = {}
	local lake = 0
	for _, s in GameConfig.Fish do
		assert(GameConfig.RaritiesById[s.rarity], s.id .. " : rareté inconnue")
		assert(s.value > 0 and s.income > 0 and s.size > 0, s.id .. " : valeurs > 0")
		assert(s.weight[1] > 0 and s.weight[2] >= s.weight[1], s.id .. " : poids min <= max")
		-- économie : un poisson placé met au moins une minute à rapporter son prix de vente (sinon vendre n'a plus de sens
		-- et la progression s'emballe, cf. simulation de l'audit : toutes les cannes en 40 min)
		assert(s.value / s.income >= 60, s.id .. " : revenu trop fort par rapport à la valeur")
		if not s.pool then
			lake += 1
			counts[s.rarity] = (counts[s.rarity] or 0) + 1
		end
	end
	assert(lake == 18, "18 espèces du lac prévues")
	for id, n in expected do
		assert(counts[id] == n, `{id} : {n} espèces prévues, {counts[id] or 0} trouvées`)
	end

	-- Créatures 3D : espèce connue et modèle téléversé
	for species, name in Creatures.MODELS do
		assert(GameConfig.FishById[species], species .. " : créature 3D sans espèce")
		assert(AssetIds.Models[name], name .. " : modèle absent d'AssetIds")
	end

	-- Espacement : un petit et un gros au même endroit finissent côte à côte, dans l'eau
	local big, small = FishSpacing.body(Vector3.new(7, 6.5, 7)), FishSpacing.body(Vector3.new(1, 1.2, 2))
	for _ = 1, 120 do
		FishSpacing.separate({ big, small }, {}, Vector3.new(7, 4, 4), 0.1)
	end
	local flat, tall = FishSpacing.overlap(big, small)
	assert(flat < 0.05 or tall < 0.05, "deux poissons superposés doivent s'écarter")
	assert(math.abs(small.pos.X) <= 6.5 and math.abs(small.pos.Z) <= 3.5, "un poisson écarté reste dans le bassin")
	local coral = FishSpacing.obstacle(CFrame.new(0, -1, 3), Vector3.new(4, 6, 1.5)) -- contre la vitre du fond
	small.pos = Vector3.new(0, -1, 3.4)
	for _ = 1, 120 do
		FishSpacing.separate({ small }, { coral }, Vector3.new(7, 4, 4), 0.1)
	end
	flat, tall = FishSpacing.overlap(small, coral)
	assert(flat < 0.05 or tall < 0.05, "un poisson dans le décor doit en sortir")
	local half = Vector3.new(5, 5, 5) -- 1 000 studs³ d'eau
	assert(FishSpacing.fit({ 10, 20, 100 }, half, {}) == math.huge, "bassin peu rempli : personne ne rétrécit")
	local largest = FishSpacing.fit({ 10, 600, 600 }, half, {})
	assert(largest > 10 and largest < 600, "bassin trop plein : seuls les gros rétrécissent")
	local first, last = GameConfig.Aquarium.Levels[1].tank, GameConfig.Aquarium.Levels[8].tank
	local giant = Vector3.new(3.8, 4, 12.4)
	assert(giant.Z * FishSpacing.cap(giant, first) < first.Z, "un géant doit pouvoir se retourner dans le plus petit bassin")
	assert(FishSpacing.cap(giant, last) > FishSpacing.cap(giant, first), "un géant grandit avec l'aquarium")
	assert(FishSpacing.cap(Vector3.new(1, 1.2, 2), first) == 1, "un petit poisson garde sa taille")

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
		-- le bassin (décalé de 4 vers l'arrière) tient sur le socle rond de la parcelle
		assert(Vector2.new(b.tank.X / 2, 4 + b.tank.Z / 2).Magnitude <= GameConfig.Map.PlotSize / 2 - 1, `aquarium niv. {i} : bassin trop grand pour la parcelle`)
	end
	assert(levels[#levels].capacity <= GameConfig.Economy.InventoryMax, "capacité max <= inventaire max")

	-- Village compact : tout à moins de 10 s de marche (16 studs/s) de l'apparition, sans chevauchement sur l'anneau
	local Layout = require(game:GetService("ReplicatedStorage").Shared.Layout)
	local Map = GameConfig.Map
	local spots = { { Map.HubPortal, Map.PortalRadius * 1.7 }, { Map.HubVolcanoPortal, Map.PortalRadius * 1.7 }, { Map.ShopCenter, Map.ShopRadius + 4 } }
	for i = 1, #Map.PlotAngles do
		table.insert(spots, { Layout.plot(i).Position, Map.PlotSize / 2 })
	end
	for i, a in spots do
		assert(((a[1] - Map.Spawn) * Vector3.new(1, 0, 1)).Magnitude / 16 < 10, `village : élément {i} à plus de 10 s de marche`)
		for j = i + 1, #spots do
			local b = spots[j]
			assert(((a[1] - b[1]) * Vector3.new(1, 0, 1)).Magnitude >= a[2] + b[2], `village : éléments {i} et {j} se chevauchent`)
		end
	end

	-- Portails : chacun est dans sa zone, mène à un portail qui ramène vers lui ; volcan : on pêche au bord du magma,
	-- pas devant le portail de retour, et le flotteur tombe dans le magma
	for id, info in Layout.Portals do
		assert(Layout.zoneAt(Layout.portal(id).Position) == info.zone, `portail {id} hors de sa zone`)
		assert(Layout.Portals[info.link].link == id, `portail {id} : le retour ne ramène pas ici`)
		assert(Layout.zoneAt(Layout.arrival(info.link).Position) == info.dest, `portail {id} : arrivée hors de {info.dest}`)
	end
	local pool = Map.LavaPool
	local rim = pool.Center + Vector3.new(0, 1, pool.Radius + 2)
	assert(Layout.onLava(rim) and Layout.zoneAt(rim) == "Volcano", "volcan : le bord du lac de magma n'est pas un coin de pêche")
	assert(not Layout.onLava(Layout.arrival("Volcano").Position), "volcan : l'arrivée du portail est dans le coin de pêche")
	assert(Layout.inLava(Vector3.new(pool.Center.X, Map.WaterY, pool.Center.Z + pool.Radius * 0.6)), "volcan : le flotteur doit tomber dans le magma")

	-- Prise d'un poisson : durées voulues (± 0,2 s), chaque rareté plus longue que la précédente,
	-- plans de plus en plus courts vers le jaillissement, séquence passable dès Rare
	local revealTargets = { Common = 0.8, Uncommon = 1, Rare = 1.5, Epic = 3, Legendary = 4.5, Mythic = 6 }
	local lastLength = 0
	for _, rarity in GameConfig.Rarities do
		local fx = GameConfig.Effects[rarity.id]
		local length = GameConfig.revealLength(rarity.id)
		assert(math.abs(length - revealTargets[rarity.id]) <= 0.2, `{rarity.id} : prise de {length} s, {revealTargets[rarity.id]} s prévues`)
		assert(length > lastLength, rarity.id .. " : la prise doit durer plus longtemps que la rareté précédente")
		lastLength = length
		if fx.shots then
			local s = fx.shots
			assert(s.burst and s.back, rarity.id .. " : plans burst et back obligatoires")
			assert((s.tension or math.huge) >= (s.effort or 0) and (s.effort or math.huge) >= s.burst, rarity.id .. " : plans de plus en plus courts")
			assert(fx.skip, rarity.id .. " : séquence passable dès Rare")
		end
	end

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
