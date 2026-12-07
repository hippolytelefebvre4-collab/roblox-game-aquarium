-- Bassins à Marée (section 5.3).

return {
	SpawnEvery = 180, -- une vague d'œufs toutes les 3 min
	SpawnCount = 3, -- bassins remplis à chaque vague
	LowTideEvery = 900, -- marée basse toutes les 15 min…
	LowTideDuration = 120, -- …pendant 2 min : tous les bassins se remplissent
	HoldDuration = 1.5, -- maintenir E
	PickDistance = 14,
	PerPlayerPerWave = 2, -- limite par joueur et par vague
	PerPlayerLowTide = 4, -- limite par joueur pendant une marée basse

	Eggs = { LagoonEgg = 70, ReefEgg = 25, OpenSeaEgg = 5 },
	NightEggs = { NightEgg = 15 }, -- ajoutés la nuit
	LowTideEggs = { LagoonEgg = 30, ReefEgg = 40, OpenSeaEgg = 24, AbyssEgg = 5, GoldenEgg = 1 },
}
