-- Ambiance (section 3.3) : cycle jour/nuit et météo.

return {
	CycleSeconds = 1200, -- 20 min réelles par jour de jeu…
	NightSeconds = 360, -- …dont 6 min de nuit

	WeatherCheckEvery = 600, -- toutes les 10 min, on tire la météo
	RainChance = 0.3,
	RainSeconds = 180,
	RainbowSeconds = 120, -- arc-en-ciel après la pluie : bonus de mutation Arc-en-ciel
	RainFishingBonus = 1.25, -- pluie : +25 % de chance d'œuf à la pêche
}
