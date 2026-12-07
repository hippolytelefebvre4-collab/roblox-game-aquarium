-- Quêtes du Capitaine Marlin (section 5.7) et premier contact (section 11.4).
--   stat  : action signalée par ProgressService (Hatch, Fish, Collect...) ; extra = filtre (rareté, zone)
--   goal  : quantité à atteindre
--   target: zone (Layout.zone) ou "Home" vers laquelle pointe la flèche du tutoriel

local Quests = {}

Quests.DailyCount = 3
Quests.WeeklyCount = 3

-- Tirées chaque jour (minuit UTC) parmi cette liste, mêmes quêtes pour tout le monde.
Quests.Daily = {
	{ id = "DailyFish", text = "Pêche %d fois", stat = "Fish", goal = 10, rewards = { { kind = "Coins", amount = 1500 } } },
	{ id = "DailyHatch", text = "Fais éclore %d œufs", stat = "Hatch", goal = 5, rewards = { { kind = "Egg", id = "ReefEgg" } } },
	{ id = "DailyCollect", text = "Collecte %d pièces", stat = "Collect", goal = 5000, rewards = { { kind = "Pearls", amount = 5 } } },
	{ id = "DailyVisit", text = "Visite %d aquariums", stat = "VisitPlot", goal = 2, rewards = { { kind = "Coins", amount = 1000 } } },
	{ id = "DailyTide", text = "Ramasse %d trésors dans les bassins", stat = "TidePick", goal = 5, rewards = { { kind = "Coins", amount = 1200 } } },
	{ id = "DailySell", text = "Vends %d poissons", stat = "Sell", goal = 5, rewards = { { kind = "Pearls", amount = 3 } } },
	{ id = "DailyDive", text = "Ouvre %d coffres de l'épave", stat = "DiveChest", goal = 3, rewards = { { kind = "Key", amount = 1 } } },
	{ id = "DailyFeed", text = "Nourris tes poissons %d fois", stat = "Feed", goal = 2, rewards = { { kind = "Spins", amount = 1 } } },
}

-- Tirées chaque semaine (lundi 00:00 UTC), plus longues, avec un gros œuf.
Quests.Weekly = {
	{ id = "WeeklyHatch", text = "Fais éclore %d œufs", stat = "Hatch", goal = 60, rewards = { { kind = "Egg", id = "AbyssEgg" } } },
	{ id = "WeeklyFish", text = "Pêche %d fois", stat = "Fish", goal = 100, rewards = { { kind = "Egg", id = "LegendaryEgg" } } },
	{ id = "WeeklyCollect", text = "Collecte %d pièces", stat = "Collect", goal = 250000, rewards = { { kind = "Egg", id = "AbyssEgg" }, { kind = "Pearls", amount = 20 } } },
	{ id = "WeeklyRare", text = "Fais éclore %d poissons rares", stat = "Hatch", extra = "Rare", goal = 10, rewards = { { kind = "Egg", id = "LegendaryEgg" } } },
	{ id = "WeeklyBreed", text = "Fais reproduire %d couples", stat = "Breed", goal = 5, rewards = { { kind = "Egg", id = "AbyssEgg" }, { kind = "Spins", amount = 2 } } },
	{ id = "WeeklyDive", text = "Ouvre %d coffres de l'épave", stat = "DiveChest", goal = 25, rewards = { { kind = "Egg", id = "WreckEgg" }, { kind = "Key", amount = 2 } } },
}

-- Histoire : 20 étapes dans l'ordre, une seule à la fois, un œuf à chaque étape clé.
Quests.Story = {
	{ text = "Pose ton œuf de bienvenue dans une couveuse", stat = "PlaceEgg", goal = 1, target = "Home", rewards = { { kind = "Coins", amount = 50 } } },
	{ text = "Fais éclore ton premier poisson", stat = "Hatch", goal = 1, target = "Home", rewards = { { kind = "Coins", amount = 100 } } },
	{ text = "Collecte %d pièces dans ton coffre", stat = "Collect", goal = 20, target = "Home", rewards = { { kind = "Coins", amount = 100 } } },
	{ text = "Va à la Couveuse de Perla", stat = "Visit", extra = "Hatchery", goal = 1, target = "Hatchery", rewards = { { kind = "Coins", amount = 50 } } },
	{ text = "Achète un œuf", stat = "BuyEgg", goal = 1, target = "Hatchery", rewards = { { kind = "Egg", id = "LagoonEgg" } } },
	{ text = "Va au Ponton des Pêcheurs", stat = "Visit", extra = "Pier", goal = 1, target = "Pier", rewards = { { kind = "Coins", amount = 100 } } },
	{ text = "Pêche une prise", stat = "Fish", goal = 1, target = "Pier", rewards = { { kind = "Coins", amount = 200 } } },
	{ text = "Vends un poisson adulte", stat = "Sell", goal = 1, target = "Home", rewards = { { kind = "Egg", id = "ReefEgg" } } },
	{ text = "Va aux Bassins à Marée", stat = "Visit", extra = "TidePools", goal = 1, target = "TidePools", rewards = { { kind = "Coins", amount = 150 } } },
	{ text = "Ramasse %d trésors dans les bassins", stat = "TidePick", goal = 3, target = "TidePools", rewards = { { kind = "Coins", amount = 300 } } },
	{ text = "Tourne la Roue du Phare", stat = "Spin", goal = 1, target = "Lighthouse", rewards = { { kind = "Pearls", amount = 5 } } },
	{ text = "Réclame ta récompense du Calendrier des Marées", stat = "DailyClaim", goal = 1, target = "Lighthouse", rewards = { { kind = "Egg", id = "ReefEgg" } } },
	{ text = "Achète une amélioration d'aquarium", stat = "Upgrade", goal = 1, target = "Hatchery", rewards = { { kind = "Coins", amount = 500 } } },
	{ text = "Nourris tes poissons", stat = "Feed", goal = 1, target = "Home", rewards = { { kind = "Coins", amount = 300 } } },
	{ text = "Va au Quai de Plongée", stat = "Visit", extra = "DiveDock", goal = 1, target = "DiveDock", rewards = { { kind = "Coins", amount = 200 } } },
	{ text = "Plonge dans l'épave", stat = "Dive", goal = 1, target = "DiveDock", rewards = { { kind = "Coins", amount = 300 } } },
	{ text = "Ouvre %d coffres de l'épave", stat = "DiveChest", goal = 2, target = "Wreck", rewards = { { kind = "Egg", id = "OpenSeaEgg" } } },
	{ text = "Pose une décoration sur ta parcelle", stat = "Decorate", goal = 1, target = "Home", rewards = { { kind = "Pearls", amount = 10 } } },
	{ text = "Va au Grand Aquarium Public", stat = "Visit", extra = "PublicAquarium", goal = 1, target = "PublicAquarium", rewards = { { kind = "Coins", amount = 500 } } },
	{ text = "Fais reproduire deux poissons", stat = "Breed", goal = 1, target = "PublicAquarium", rewards = { { kind = "Egg", id = "AbyssEgg" }, { kind = "Pearls", amount = 25 } } },
}

-- Succès permanents. value = champ de data.Stats, champ de data, ou "IndexSpecies" (espèces découvertes).
Quests.Achievements = {
	{ id = "Hatch100", text = "Fais éclore 100 œufs", value = "Hatched", goal = 100, rewards = { { kind = "Pearls", amount = 30 } } },
	{ id = "Hatch1000", text = "Fais éclore 1 000 œufs", value = "Hatched", goal = 1000, rewards = { { kind = "Egg", id = "MythicEgg" } } },
	{ id = "FirstLegend", text = "Obtiens ton premier légendaire", value = "Legendary", goal = 1, rewards = { { kind = "Pearls", amount = 50 } } },
	{ id = "Fisher", text = "Pêche 500 fois", value = "Fished", goal = 500, rewards = { { kind = "Egg", id = "GoldenEgg" } } },
	{ id = "Index15", text = "Découvre 15 espèces", value = "IndexSpecies", goal = 15, rewards = { { kind = "Egg", id = "AbyssEgg" } } },
	{ id = "Level25", text = "Atteins le niveau 25", value = "Level", goal = 25, rewards = { { kind = "Pearls", amount = 100 } } },
	{ id = "Breeder", text = "Fais reproduire 25 couples", value = "Bred", goal = 25, rewards = { { kind = "Egg", id = "LegendaryEgg" } } },
	{ id = "Reborn", text = "Fais ta première renaissance", value = "Rebirths", goal = 1, rewards = { { kind = "Pearls", amount = 200 } } },
}

Quests.AchievementById = {}
for _, achievement in Quests.Achievements do
	Quests.AchievementById[achievement.id] = achievement
end
Quests.ById = {}
for _, quest in Quests.Daily do
	Quests.ById[quest.id] = quest
end
for _, quest in Quests.Weekly do
	Quests.ById[quest.id] = quest
end

-- Valeur actuelle d'un succès.
function Quests.achievementValue(data, achievement): number
	if achievement.value == "IndexSpecies" then
		local n = 0
		for _ in data.Index do
			n += 1
		end
		return n
	end
	return data.Stats[achievement.value] or data[achievement.value] or 0
end

-- Texte d'une quête (le %d prend l'objectif).
function Quests.text(quest): string
	return string.format(quest.text, quest.goal)
end

Quests.VisitRadius = 45 -- distance au centre d'une zone pour valider « Va à… »
Quests.StarterEgg = "LagoonEgg" -- œuf de bienvenue (éclosion accélérée)
Quests.StarterHatchSeconds = 10

return Quests
