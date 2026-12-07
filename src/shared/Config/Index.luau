-- Récompenses de l'Index (section 7.6) : paliers en % des espèces découvertes, par habitat et au total.

return {
	Milestones = { 10, 25, 50, 75, 100 },
	Habitat = {
		[10] = { { kind = "Pearls", amount = 5 } },
		[25] = { { kind = "Pearls", amount = 10 }, { kind = "Egg", id = "ReefEgg" } },
		[50] = { { kind = "Pearls", amount = 25 }, { kind = "Egg", id = "OpenSeaEgg" } },
		[75] = { { kind = "Pearls", amount = 50 }, { kind = "Egg", id = "AbyssEgg" } },
		[100] = { { kind = "Pearls", amount = 100 }, { kind = "Egg", id = "LegendaryEgg" } }, -- habitat complet : œuf spécial
	},
	All = {
		[10] = { { kind = "Coins", amount = 2000 } },
		[25] = { { kind = "Spins", amount = 3 } },
		[50] = { { kind = "Egg", id = "GoldenEgg" } },
		[75] = { { kind = "Egg", id = "LegendaryEgg" }, { kind = "Pearls", amount = 200 } },
		[100] = { { kind = "Egg", id = "MythicEgg" }, { kind = "Pearls", amount = 500 } },
	},
}
