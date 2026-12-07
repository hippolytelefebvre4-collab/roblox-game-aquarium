-- Événements (section 9). Ajouter un événement saisonnier = ajouter une entrée dans Seasons (dates en
-- secondes UTC), rien d'autre : boutique, œuf et décoration se règlent ici.

local Events = {}

-- Événements serveur automatiques (Lagon des Événements)
Events.Auto = {
	every = { 1200, 1800 }, -- un événement toutes les 20 à 30 min
	duration = 180, -- 3 min
	warning = 30, -- annoncé 30 s avant
}

Events.List = {
	{ id = "StarfishRain", name = "Pluie d'étoiles de mer", text = "Ramasse les étoiles de mer qui tombent sur le lagon !",
		starfish = 30, shells = { 1, 3 }, eggChance = 0.05, egg = "EventEgg" },
	{ id = "GoldenSchool", name = "Banc doré", text = "Chance de mutation Dorée ×5 pendant 3 min !", goldenMultiplier = 5 },
	{ id = "MagicTide", name = "Marée magique", text = "Toutes les couveuses incubent 2× plus vite !", speed = 2 },
	{ id = "Whale", name = "Baleine géante", text = "Cliquez tous ensemble sur la baleine pour remplir la jauge !",
		clicksPerPlayer = 60, minClicks = 5, rewards = { { kind = "Egg", id = "EventEgg" }, { kind = "Shells", amount = 20 } } },
}
Events.ById = {}
for _, event in Events.List do
	Events.ById[event.id] = event
end

-- Week-end (samedi et dimanche UTC) : une mécanique ×2, tour à tour d'une semaine à l'autre.
Events.Weekend = {
	{ id = "XP", text = "XP ×2 ce week-end !" },
	{ id = "Mutations", text = "Mutations ×2 ce week-end !" },
	{ id = "Fishing", text = "Prises de pêche ×2 ce week-end !" },
}

-- Boutique de coquillages, toujours ouverte (îlot du lagon). Les saisons y ajoutent leurs articles.
Events.Shop = {
	{ reward = { kind = "Egg", id = "EventEgg" }, price = 60 },
	{ reward = { kind = "Spins", amount = 1 }, price = 25 },
	{ reward = { kind = "LuckBoost", seconds = 600 }, price = 40 },
}

-- Saisons : dates UTC (début inclus, fin exclue).
Events.Seasons = {
	{
		id = "Winter2026", name = "Noël à Port Corail", from = 1797292800, to = 1799193600, -- 15 déc. 2026 → 6 janv. 2027
		shop = {
			{ reward = { kind = "Decoration", id = "SnowGlobe" }, price = 120 },
			{ reward = { kind = "Egg", id = "GoldenEgg" }, price = 400 },
		},
	},
	{
		id = "Summer2027", name = "Été au lagon", from = 1813536000, to = 1819756800, -- 21 juin → 1er sept. 2027
		shop = {
			{ reward = { kind = "Decoration", id = "BeachUmbrella" }, price = 120 },
			{ reward = { kind = "Egg", id = "LegendaryEgg" }, price = 300 },
		},
	},
}

return Events
