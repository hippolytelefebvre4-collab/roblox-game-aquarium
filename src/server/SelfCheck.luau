-- Vérifications lancées en Studio au démarrage : cohérence de la configuration et calculs partagés.
-- Une erreur ici apparaît en rouge dans Output et signale un réglage cassé avant de jouer.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Eggs = require(Shared.Config.Eggs)
local FishConfig = require(Shared.Config.Fish)
local Codes = require(Shared.Config.Codes)
local Daily = require(Shared.Config.Daily)
local Decorations = require(Shared.Config.Decorations)
local Breeding = require(Shared.Config.Breeding)
local MapConfig = require(Shared.Config.Map)
local Quests = require(Shared.Config.Quests)
local Events = require(Shared.Config.Events)
local Monetization = require(Shared.Config.Monetization)
local Fishing = require(Shared.Config.Fishing)
local Rarities = require(Shared.Config.Rarities)
local TidePools = require(Shared.Config.TidePools)
local Wheel = require(Shared.Config.Wheel)
local Mutations = require(Shared.Config.Mutations)
local NetConfig = require(Shared.Config.Net)
local Format = require(Shared.Format)
local Growth = require(Shared.Growth)
local Weighted = require(Shared.Weighted)
local DataService = require(script.Parent.Services.DataService)
local FishService = require(script.Parent.Services.FishService)

return function()
	-- Espèces
	assert(#FishConfig.List == 25, "25 espèces prévues")
	for _, s in FishConfig.List do
		assert(Rarities.ById[s.rarity], s.id .. " : rareté inconnue")
		assert(table.find(FishConfig.Habitats, s.habitat), s.id .. " : habitat inconnu")
		assert(s.growSeconds > 0 and s.income > 0 and s.sellPrice > 0 and s.size > 0, s.id .. " : valeurs > 0")
	end
	local stages = FishConfig.Stages
	assert(stages[1].from == 0 and stages[#stages].from == 1, "stades de 0 à 1")

	-- Œufs : chaque espèce citée existe
	for _, egg in Eggs.List do
		assert(egg.incubateSeconds > 0, egg.id .. " : incubation > 0")
		assert(egg.id == "FeaturedEgg" or egg.id == "BreedEgg" or next(egg.weights), egg.id .. " : table de probabilités vide")
		for speciesId in egg.weights do
			assert(FishConfig.ById[speciesId], egg.id .. " : espèce inconnue " .. speciesId)
		end
	end

	-- Récompenses : chaque œuf / espèce cité dans les configurations existe
	local function checkReward(reward, where: string)
		if reward.kind == "Egg" then
			assert(Eggs.ById[reward.id], where .. " : œuf inconnu " .. tostring(reward.id))
		elseif reward.kind == "Fish" then
			assert(FishConfig.ById[reward.species], where .. " : espèce inconnue")
		elseif reward.kind == "Decoration" then
			assert(Decorations.ById[reward.id], where .. " : décoration inconnue")
		elseif reward.kind == "LuckBoost" or reward.kind == "GrowthBoost" then
			assert(reward.seconds > 0, where .. " : durée")
		else
			assert(type(reward.amount) == "number" and reward.amount > 0, where .. " : montant")
		end
	end
	for i, segment in Wheel.Segments do
		checkReward(segment.reward, "Roue " .. i)
	end
	for i, day in Daily.Calendar do
		for _, reward in day do
			checkReward(reward, "Calendrier " .. i)
		end
	end
	for streak, rewards in Daily.Streaks do
		for _, reward in rewards do
			checkReward(reward, "Série " .. streak)
		end
	end
	-- Quêtes : récompenses, zones des étapes « Va à… », tirages possibles
	for _, list in { Quests.Daily, Quests.Weekly, Quests.Story, Quests.Achievements } do
		for i, quest in list do
			assert(quest.goal > 0, "quête " .. (quest.id or i) .. " : objectif")
			for _, reward in quest.rewards do
				checkReward(reward, "Quête " .. (quest.id or i))
			end
		end
	end
	for i, step in Quests.Story do
		for _, zone in { step.target, if step.stat == "Visit" then step.extra else nil } do
			assert(zone == "Home" or MapConfig.Zones[zone], "Histoire " .. i .. " : zone inconnue " .. tostring(zone))
		end
	end
	assert(#Quests.Daily >= Quests.DailyCount and #Quests.Weekly >= Quests.WeeklyCount, "assez de quêtes à tirer")
	for _, cross in Breeding.Secrets do
		assert(FishConfig.ById[cross.a] and FishConfig.ById[cross.b] and FishConfig.ById[cross.result], "croisement secret inconnu")
	end
	for _, rarity in Rarities.List do
		assert(Breeding.Seconds[rarity.id], "délai de reproduction manquant : " .. rarity.id)
	end
	-- Événements et boutique de coquillages
	for _, item in Events.Shop do
		checkReward(item.reward, "Boutique coquillages")
	end
	for _, season in Events.Seasons do
		assert(season.from < season.to, season.id .. " : dates")
		for _, item in season.shop do
			checkReward(item.reward, "Saison " .. season.id)
			assert(item.price > 0, season.id .. " : prix")
		end
	end
	for _, event in Events.List do
		for _, reward in event.rewards or {} do
			checkReward(reward, "Événement " .. event.id)
		end
		assert(not event.egg or Eggs.ById[event.egg], event.id .. " : œuf inconnu")
	end
	-- Robux : chaque produit a un effet connu, chaque œuf premium existe, ids Roblox uniques
	local robloxIds = {}
	for _, product in Monetization.Products do
		assert(table.find({ "Pearls", "Egg", "Gift", "ServerLuck", "Restock", "InstantHatch", "Spins" }, product.kind), product.id .. " : type inconnu")
		assert(not product.egg or Eggs.ById[product.egg], product.id .. " : œuf inconnu")
		assert(product.productId == 0 or not robloxIds[product.productId], product.id .. " : id Roblox en double")
		robloxIds[product.productId] = true
	end
	for _, gift in Daily.PlayTime do
		for _, reward in gift.rewards do
			checkReward(reward, "Temps de jeu")
		end
	end
	for code, entry in Codes do
		assert(code == code:upper(), "code en majuscules : " .. code)
		for _, reward in entry.rewards do
			checkReward(reward, "Code " .. code)
		end
	end
	for _, table_ in { Fishing.Eggs, Fishing.Chest.eggs, TidePools.Eggs, TidePools.LowTideEggs } do
		for id in table_ do
			assert(Eggs.ById[id], "œuf inconnu : " .. id)
		end
	end
	for id in Fishing.WildFish do
		assert(FishConfig.ById[id], "poisson sauvage inconnu : " .. id)
	end
	for id in Fishing.Eggs do
		assert(Fishing.EggTier[id], "difficulté manquante pour " .. id)
	end

	-- Croissance (calculée en temps réel : on neutralise l'accélérateur de Studio le temps du test)
	local scale = Growth.TimeScale
	Growth.TimeScale = 1
	local fish = { Species = "Clownfish", Grown = 0, GrowingSince = 1000 } -- 60 s, 1 pièce/s adulte
	assert(Growth.stage(fish, 1000).id == "Fry", "alevin au départ")
	assert(Growth.stage(fish, 1018).id == "Juvenile", "juvénile à 30 %")
	assert(Growth.stage(fish, 1060).id == "Adult", "adulte à 100 %")
	assert(Growth.remaining(fish, 1030) == 30, "temps restant")
	-- revenu : 0 de 0 à 18 s, 0,3/s de 18 à 60 s (12,6), 1/s ensuite
	assert(math.abs(Growth.incomeBetween(fish, 1000, 1060) - 12.6) < 1e-6, "revenu jusqu'à l'âge adulte")
	assert(math.abs(Growth.incomeBetween(fish, 1060, 1160) - 100) < 1e-6, "revenu adulte")
	assert(Growth.incomeBetween(fish, 900, 1000) == 0, "rien avant la naissance")
	-- pause : rangé après 30 s, il ne grandit plus et ne produit plus
	local stored = { Species = "Clownfish", Grown = 30, GrowingSince = nil }
	assert(Growth.age(stored, 99999) == 30 and Growth.incomeBetween(stored, 0, 99999) == 0, "pause dans l'inventaire")
	Growth.TimeScale = scale

	-- Tirage pondéré : 20 000 tirages proches des probabilités
	local rng = Random.new(42)
	local counts = { a = 0, b = 0 }
	for _ = 1, 20000 do
		local key = Weighted.pick({ a = 75, b = 25 }, rng)
		counts[key] += 1
	end
	assert(math.abs(counts.a / 20000 - 0.75) < 0.02, "tirage pondéré proche de 75 %")

	-- Migration d'un vieux profil
	local old = { SchemaVersion = 0 }
	DataService.migrate(old)
	assert(old.SchemaVersion == DataService.Template.SchemaVersion, "migration jusqu'à la version actuelle")

	assert(Format.duration(75) == "1 min 15 s" and Format.duration(3600) == "1 h", "format des durées")

	-- Remotes : une demande et un événement ne peuvent pas porter le même nom
	for _, name in NetConfig.Events do
		assert(not NetConfig.Requests[name], "remote en double : " .. name)
	end

	-- Validation Phase 3 : 10 000 tirages simulés par œuf, comparés à la configuration.
	-- Écart toléré : 4 écarts-types (une vraie erreur de tirage le dépasse largement).
	local N = 10000
	local simRng = Random.new(2026)
	for _, egg in Eggs.List do
		if next(egg.weights) then
			local observed = {}
			for _ = 1, N do
				local id = Weighted.pick(egg.weights, simRng)
				observed[id] = (observed[id] or 0) + 1
			end
			for id, p in Weighted.chances(egg.weights) do
				local q = (observed[id] or 0) / N
				local tolerance = 4 * math.sqrt(p * (1 - p) / N) + 0.001
				assert(math.abs(q - p) <= tolerance,
					string.format("%s / %s : %.4f observé pour %.4f attendu", egg.id, id, q, p))
			end
		end
	end
	-- Mutations : 200 000 éclosions simulées de jour, sans bonus
	local M = 200000
	local counts = {}
	local day = 0 -- t = 0 : début du jour du cycle
	for _ = 1, M do
		local mutation = FishService.rollTraits(day, 1)
		if mutation then
			counts[mutation] = (counts[mutation] or 0) + 1
		end
	end
	for _, m in Mutations.List do
		local p = if m.night then 0 else m.chance
		local q = (counts[m.id] or 0) / M
		assert(math.abs(q - p) <= 4 * math.sqrt(p * (1 - p) / M) + 0.0002,
			string.format("mutation %s : %.4f observé pour %.4f attendu", m.id, q, p))
	end
	print(string.format("[SelfCheck] Tirages simulés conformes (%d œufs × %d, %d mutations)", #Eggs.List - 1, N, M))

	print("[SelfCheck] OK")
end
