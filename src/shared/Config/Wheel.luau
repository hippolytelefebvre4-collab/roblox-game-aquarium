-- Roue du Phare (section 5.4) : 1 tour gratuit par jour + tours gagnés (quêtes, séries, événements).
-- Probabilités affichées à côté de la roue.

return {
	Distance = 30, -- distance max à la roue pour tourner
	Segments = {
		{ weight = 26, color = Color3.fromRGB(120, 200, 255), reward = { kind = "Coins", amount = 250 } },
		{ weight = 16, color = Color3.fromRGB(90, 220, 150), reward = { kind = "Coins", amount = 1500 } },
		{ weight = 18, color = Color3.fromRGB(245, 235, 240), reward = { kind = "Pearls", amount = 5 } },
		{ weight = 12, color = Color3.fromRGB(120, 220, 230), reward = { kind = "Egg", id = "LagoonEgg", count = 3 } },
		{ weight = 10, color = Color3.fromRGB(255, 150, 120), reward = { kind = "Egg", id = "ReefEgg" } },
		{ weight = 7, color = Color3.fromRGB(60, 110, 200), reward = { kind = "Egg", id = "OpenSeaEgg" } },
		{ weight = 6, color = Color3.fromRGB(255, 220, 90), reward = { kind = "Spins", amount = 1 } },
		{ weight = 6, color = Color3.fromRGB(150, 230, 120), reward = { kind = "GrowthBoost", seconds = 600 } },
		{ weight = 4, color = Color3.fromRGB(200, 140, 255), reward = { kind = "LuckBoost", seconds = 900 } },
		{ weight = 2, color = Color3.fromRGB(180, 140, 90), reward = { kind = "Key", amount = 1 } },
		{ weight = 1, color = Color3.fromRGB(255, 150, 220), reward = { kind = "Decoration", id = "RainbowShell" } },
		{ weight = 4.5, color = Color3.fromRGB(40, 30, 90), reward = { kind = "Egg", id = "AbyssEgg" } },
		{ weight = 0.4, color = Color3.fromRGB(255, 170, 40), reward = { kind = "Egg", id = "LegendaryEgg" } },
		{ weight = 0.1, color = Color3.fromRGB(255, 80, 140), reward = { kind = "Egg", id = "MythicEgg" } },
	},
}
