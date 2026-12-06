-- Tous les réglages du jeu. Pour rééquilibrer, on ne touche qu'à ce fichier.
-- Partagé : le serveur s'en sert pour décider, le client pour afficher.

local Config = {}

-- Sauvegarde
Config.DataStoreName = "GrowAnAquarium_v1"
Config.SaveKeyPrefix = "player_"
Config.AutosaveInterval = 90 -- secondes

-- Économie
Config.StartCoins = 100

-- Carte
Config.TankCount = 6 -- un aquarium par joueur : régler aussi 6 joueurs max dans Game Settings
Config.TankCapacity = 6 -- poissons (œufs compris) par aquarium

-- Raretés (ordre = du plus commun au plus rare)
Config.Rarities = {
	{ id = "common", name = "Commun", color = Color3.fromRGB(200, 200, 200) },
	{ id = "uncommon", name = "Peu commun", color = Color3.fromRGB(90, 200, 110) },
	{ id = "rare", name = "Rare", color = Color3.fromRGB(80, 150, 255) },
}

-- Stades de croissance. from = part du temps de croissance écoulée (0 à 1).
-- size = facteur de taille du modèle placeholder.
Config.Stages = {
	{ id = "egg", name = "Œuf", from = 0, size = 0.6 },
	{ id = "baby", name = "Bébé", from = 0.1, size = 0.5 },
	{ id = "young", name = "Jeune", from = 0.4, size = 0.8 },
	{ id = "adult", name = "Adulte", from = 1, size = 1.2 },
}

-- Espèces. Temps courts pour tester : on équilibrera plus tard.
-- eggPrice = prix de l'œuf, growSeconds = temps jusqu'à adulte, sellPrice = revente adulte.
Config.Species = {
	{ id = "goldfish", name = "Poisson rouge", rarity = "common", eggPrice = 10, growSeconds = 60, sellPrice = 15, color = Color3.fromRGB(255, 140, 40) },
	{ id = "guppy", name = "Guppy", rarity = "common", eggPrice = 25, growSeconds = 120, sellPrice = 40, color = Color3.fromRGB(120, 220, 255) },
	{ id = "clownfish", name = "Poisson-clown", rarity = "uncommon", eggPrice = 60, growSeconds = 240, sellPrice = 100, color = Color3.fromRGB(255, 100, 30) },
	{ id = "angelfish", name = "Scalaire", rarity = "uncommon", eggPrice = 150, growSeconds = 420, sellPrice = 260, color = Color3.fromRGB(240, 230, 120) },
	{ id = "sunfish", name = "Poisson-lune", rarity = "rare", eggPrice = 400, growSeconds = 600, sellPrice = 750, color = Color3.fromRGB(170, 120, 255) },
}

-- Prévus pour la suite, pas encore utilisés.
Config.DailyRare = { enabled = false } -- espèce rare du jour
Config.Decorations = {}
Config.GamePasses = {} -- { key, name, id }

-- Index par id, calculés une fois.
local function index(list)
	local byId = {}
	for _, entry in list do
		byId[entry.id] = entry
	end
	return byId
end
Config.SpeciesById = index(Config.Species)
Config.RaritiesById = index(Config.Rarities)

return Config
