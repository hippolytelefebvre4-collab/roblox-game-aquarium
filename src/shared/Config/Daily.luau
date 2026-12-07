-- Récompense quotidienne (Calendrier des Marées, section 5.6) et cadeaux de temps de jeu (section 5.10).

return {
	-- Cycle de 7 jours ; un jour manqué ramène au jour 1.
	Calendar = {
		{ { kind = "Coins", amount = 300 } },
		{ { kind = "Egg", id = "LagoonEgg", count = 2 } },
		{ { kind = "Pearls", amount = 5 } },
		{ { kind = "Egg", id = "ReefEgg" }, { kind = "Spins", amount = 1 } },
		{ { kind = "Coins", amount = 2500 }, { kind = "Pearls", amount = 10 } },
		{ { kind = "Egg", id = "OpenSeaEgg" } },
		{ { kind = "Egg", id = "LegendaryEgg" } }, -- jour 7 : œuf légendaire garanti
	},
	-- Séries longues : bonus en plus du jour du cycle (décoration exclusive, titres en Phase 5).
	Streaks = {
		[14] = { { kind = "Pearls", amount = 50 }, { kind = "Egg", id = "AbyssEgg" }, { kind = "Decoration", id = "TideBanner" } },
		[30] = { { kind = "Pearls", amount = 150 }, { kind = "Egg", id = "GoldenEgg" } },
		[60] = { { kind = "Pearls", amount = 400 }, { kind = "Egg", id = "MythicEgg" } },
	},

	-- Cadeaux après X secondes de jeu continu dans la session.
	PlayTime = {
		{ seconds = 600, rewards = { { kind = "Coins", amount = 500 } } },
		{ seconds = 1200, rewards = { { kind = "Egg", id = "ReefEgg" } } },
		{ seconds = 1800, rewards = { { kind = "Pearls", amount = 10 } } },
		{ seconds = 2700, rewards = { { kind = "Coins", amount = 5000 }, { kind = "Spins", amount = 1 } } },
		{ seconds = 3600, rewards = { { kind = "Egg", id = "AbyssEgg" } } }, -- œuf rare à 60 min
	},
}
