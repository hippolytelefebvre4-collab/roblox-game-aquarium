-- Espèces de poissons (section 4.3) et stades de croissance (section 4.4).
-- Valeurs indicatives, à équilibrer en phase 7.
--   growSeconds : temps pour passer d'alevin à adulte (dans l'aquarium)
--   income      : pièces par seconde à l'âge adulte
--   sellPrice   : prix de revente d'un adulte
--   size        : longueur en studs à l'âge adulte (modèle placeholder)

local Fish = {}

-- Stades. from = part du temps de croissance écoulée. income = part du revenu adulte.
Fish.Stages = {
	{ id = "Fry", name = "Alevin", from = 0, size = 0.3, income = 0 },
	{ id = "Juvenile", name = "Juvénile", from = 0.3, size = 0.6, income = 0.3 },
	{ id = "Adult", name = "Adulte", from = 1, size = 1, income = 1 },
}

-- Habitats (section 4.2)
Fish.Habitats = { "Lagoon", "Reef", "OpenSea", "Abyss", "Wreck", "Night", "Event" }
Fish.HabitatNames = {
	Lagoon = "Lagon", Reef = "Récif", OpenSea = "Grand Large", Abyss = "Abysses",
	Wreck = "Épave", Night = "Nuit", Event = "Événement",
}

local function c(r, g, b)
	return Color3.fromRGB(r, g, b)
end

Fish.List = {
	-- Commun
	{ id = "Clownfish", name = "Poisson-Clown", rarity = "Common", habitat = "Reef", growSeconds = 60, income = 1, sellPrice = 40, size = 1.6, color = c(255, 120, 30), description = "Orange à bandes blanches, il ne quitte jamais son anémone." },
	{ id = "Guppy", name = "Guppy", rarity = "Common", habitat = "Lagoon", growSeconds = 90, income = 1, sellPrice = 50, size = 1.2, color = c(120, 220, 255), description = "Petit, vif et toujours de bonne humeur." },
	{ id = "Neon", name = "Néon", rarity = "Common", habitat = "Lagoon", growSeconds = 120, income = 2, sellPrice = 70, size = 1.1, color = c(60, 140, 255), description = "Sa bande bleue brille même en plein jour." },
	{ id = "Goby", name = "Petit Gobie", rarity = "Common", habitat = "Lagoon", growSeconds = 150, income = 2, sellPrice = 80, size = 1.3, color = c(210, 190, 140), description = "Il creuse des terriers dans le sable." },
	{ id = "PinkShrimp", name = "Crevette Rose", rarity = "Common", habitat = "Lagoon", growSeconds = 180, income = 3, sellPrice = 100, size = 1.2, color = c(255, 150, 180), description = "Elle nettoie l'aquarium sans qu'on lui demande." },
	-- Peu commun
	{ id = "Angelfish", name = "Poisson-Ange", rarity = "Uncommon", habitat = "Reef", growSeconds = 300, income = 5, sellPrice = 400, size = 2.2, color = c(250, 220, 90), description = "Élégant, il nage comme s'il dansait." },
	{ id = "Seahorse", name = "Hippocampe", rarity = "Uncommon", habitat = "Lagoon", growSeconds = 360, income = 6, sellPrice = 480, size = 1.8, color = c(255, 180, 80), description = "C'est le papa qui porte les œufs !" },
	{ id = "BlueTang", name = "Poisson-Chirurgien Bleu", rarity = "Uncommon", habitat = "Reef", growSeconds = 420, income = 7, sellPrice = 560, size = 2.2, color = c(40, 90, 230), description = "Bleu roi avec une queue jaune soleil." },
	{ id = "HermitCrab", name = "Crabe Ermite", rarity = "Uncommon", habitat = "Lagoon", growSeconds = 480, income = 8, sellPrice = 640, size = 1.6, color = c(220, 90, 60), description = "Il change de coquillage quand il grandit." },
	{ id = "Butterflyfish", name = "Poisson-Papillon", rarity = "Uncommon", habitat = "Reef", growSeconds = 600, income = 10, sellPrice = 800, size = 2, color = c(255, 240, 120), description = "Un faux œil sur la queue trompe ses prédateurs." },
	-- Rare
	{ id = "Sunfish", name = "Poisson-Lune", rarity = "Rare", habitat = "OpenSea", growSeconds = 1200, income = 20, sellPrice = 3000, size = 3.2, color = c(200, 200, 220), description = "Le plus lourd des poissons osseux." },
	{ id = "Stingray", name = "Raie Pastenague", rarity = "Rare", habitat = "OpenSea", growSeconds = 1500, income = 25, sellPrice = 3800, size = 3, color = c(150, 130, 110), description = "Elle glisse sur le sable comme un tapis volant." },
	{ id = "Lanternfish", name = "Poisson-Lanterne", rarity = "Rare", habitat = "Night", growSeconds = 1800, income = 30, sellPrice = 4500, size = 2, color = c(90, 255, 200), description = "Il n'éclot que la nuit et s'éclaire tout seul." },
	{ id = "RubyJelly", name = "Méduse Rubis", rarity = "Rare", habitat = "OpenSea", growSeconds = 2100, income = 35, sellPrice = 5200, size = 2.4, color = c(230, 40, 80), description = "Elle pulse doucement comme un cœur." },
	{ id = "MandarinOctopus", name = "Pieuvre Mandarine", rarity = "Rare", habitat = "Reef", growSeconds = 2700, income = 40, sellPrice = 6000, size = 2.6, color = c(255, 140, 40), description = "Huit bras et beaucoup d'astuce." },
	-- Épique
	{ id = "CoralTurtle", name = "Tortue de Corail", rarity = "Epic", habitat = "Reef", growSeconds = 3600, income = 80, sellPrice = 25000, size = 3.6, color = c(80, 180, 120), description = "Des coraux poussent sur sa carapace." },
	{ id = "MiniWhaleShark", name = "Requin-Baleine Miniature", rarity = "Epic", habitat = "OpenSea", growSeconds = 5400, income = 100, sellPrice = 32000, size = 4.2, color = c(70, 100, 140), description = "Un géant gentil, en format aquarium." },
	{ id = "GhostFish", name = "Poisson-Fantôme", rarity = "Epic", habitat = "Wreck", growSeconds = 7200, income = 120, sellPrice = 40000, size = 2.8, color = c(220, 235, 255), description = "On dit qu'il hante l'épave du Nautilus Doré." },
	{ id = "LeafySeadragon", name = "Dragon de Mer Feuillu", rarity = "Epic", habitat = "Reef", growSeconds = 10800, income = 150, sellPrice = 50000, size = 3, color = c(170, 200, 80), description = "Camouflé en algue, il est presque invisible." },
	-- Légendaire
	{ id = "BabyKraken", name = "Kraken Bébé", rarity = "Legendary", habitat = "Abyss", growSeconds = 21600, income = 400, sellPrice = 250000, size = 4.5, color = c(140, 40, 90), description = "Il deviendra la terreur des mers… un jour." },
	{ id = "CelestialManta", name = "Raie Manta Céleste", rarity = "Legendary", habitat = "OpenSea", growSeconds = 32400, income = 600, sellPrice = 350000, size = 5, color = c(60, 60, 140), description = "Des étoiles brillent sur son dos." },
	{ id = "AncientCoelacanth", name = "Coelacanthe Ancien", rarity = "Legendary", habitat = "Abyss", growSeconds = 43200, income = 800, sellPrice = 450000, size = 4.2, color = c(60, 80, 110), description = "Un fossile vivant venu des abysses." },
	-- Mythique
	{ id = "PearlLeviathan", name = "Léviathan de Nacre", rarity = "Mythic", habitat = "Abyss", growSeconds = 86400, income = 2000, sellPrice = 2000000, size = 6, color = c(240, 230, 255), description = "Ses écailles sont faites de nacre pure." },
	{ id = "AbyssSiren", name = "Sirène des Abysses", rarity = "Mythic", habitat = "Abyss", growSeconds = 86400, income = 2500, sellPrice = 2500000, size = 4.5, color = c(80, 220, 210), description = "Son chant attire les poissons rares." },
	-- Secret
	{ id = "EternalRainbow", name = "Poisson Arc-en-Ciel Éternel", rarity = "Secret", habitat = "Event", growSeconds = 172800, income = 10000, sellPrice = 12000000, size = 3.5, color = c(255, 255, 255), description = "Personne ne sait d'où il vient." },
}

Fish.ById = {}
for _, species in Fish.List do
	Fish.ById[species.id] = species
end

return Fish
