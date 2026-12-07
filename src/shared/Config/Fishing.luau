-- Pêche au Ponton des Pêcheurs (section 5.2).
-- Le serveur tire le résultat au lancer ; le client joue le mini-jeu ; le serveur vérifie les délais.

local Fishing = {}

Fishing.SpotDistance = 16 -- distance max entre le joueur et une bouée de pêche
Fishing.BiteDelay = { 2, 6 } -- secondes avant la touche
Fishing.ReactWindow = 3 -- secondes pour ferrer après la touche
Fishing.TimeoutFactor = 3 -- le mini-jeu échoue après durée × ce facteur

-- Mini-jeu par niveau de difficulté (rareté du résultat) : durée à tenir dans la zone, largeur de la zone (0-1),
-- vitesse de déplacement de la zone.
Fishing.Difficulty = {
	Common = { duration = 3, zone = 0.34, speed = 0.25 },
	Uncommon = { duration = 3.5, zone = 0.3, speed = 0.32 },
	Rare = { duration = 4.5, zone = 0.26, speed = 0.4 },
	Epic = { duration = 5, zone = 0.22, speed = 0.5 },
	Legendary = { duration = 6, zone = 0.18, speed = 0.6 },
	Mythic = { duration = 6, zone = 0.16, speed = 0.7 },
}

-- Cannes (Papy Ancre). luck multiplie les chances des résultats rares ; ease élargit la zone du mini-jeu.
Fishing.Rods = {
	{ id = "Bamboo", level = 1, name = "Canne en Bambou", price = 0, luck = 1, ease = 0, color = Color3.fromRGB(200, 170, 100) },
	{ id = "Fiber", level = 3, name = "Canne en Fibre", price = 5000, luck = 1.3, ease = 0.04, color = Color3.fromRGB(80, 160, 220) },
	{ id = "Coral", level = 8, name = "Canne de Corail", price = 50000, luck = 1.7, ease = 0.08, color = Color3.fromRGB(255, 120, 100) },
	{ id = "Golden", level = 15, name = "Canne Dorée", price = 400000, luck = 2.3, ease = 0.12, color = Color3.fromRGB(255, 200, 60) },
	{ id = "Legendary", level = 25, name = "Canne Légendaire", price = 3000000, luck = 3, ease = 0.16, color = Color3.fromRGB(170, 90, 255) },
}
Fishing.RodsById = {}
for order, rod in Fishing.Rods do
	rod.order = order
	Fishing.RodsById[rod.id] = rod
end

-- Type de résultat. lucky = poids multiplié par la chance de la canne.
Fishing.Loot = {
	Coins = { weight = 45, tier = "Common" },
	WildFish = { weight = 25 },
	Egg = { weight = 18, lucky = true },
	Pearls = { weight = 8, tier = "Uncommon" },
	Chest = { weight = 3, lucky = true, tier = "Epic" },
}

Fishing.Coins = { 20, 120 }
Fishing.Pearls = { 1, 3 }

-- Poissons sauvages (arrivent juvéniles). Les poids rares sont multipliés par la chance.
Fishing.WildFish = {
	Guppy = 20, Neon = 20, Goby = 15, PinkShrimp = 15, Clownfish = 15,
	Seahorse = 5, HermitCrab = 5, Butterflyfish = 4, Angelfish = 4,
	Stingray = 1, Sunfish = 1,
}

-- Œufs pêchés. Tous sauf l'Œuf de Lagon sont multipliés par la chance.
Fishing.Eggs = { LagoonEgg = 60, ReefEgg = 30, OpenSeaEgg = 9, AbyssEgg = 1 }

-- La nuit, ces entrées s'ajoutent (espèces nocturnes).
Fishing.NightWildFish = { Lanternfish = 6 }
Fishing.NightEggs = { NightEgg = 10 }

-- Clé du capitaine (épave) : rare, multipliée par la chance.
Fishing.KeyWeight = 1

-- Coffre : beaucoup de pièces + un œuf.
Fishing.Chest = { coins = { 300, 1500 }, eggs = { ReefEgg = 70, OpenSeaEgg = 28, AbyssEgg = 2 } }

-- Difficulté des œufs pêchés.
Fishing.EggTier = { LagoonEgg = "Common", ReefEgg = "Uncommon", OpenSeaEgg = "Rare", AbyssEgg = "Epic", NightEgg = "Rare" }

return Fishing
