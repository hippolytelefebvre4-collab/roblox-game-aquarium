-- Tout l'équilibrage du jeu, en un seul endroit.
-- Boucle : PÊCHER des poissons -> les mettre dans son AQUARIUM -> GAGNER des pièces -> acheter une meilleure CANNE.
-- Les calculs qui utilisent ces valeurs (chances, valeur d'un poisson) sont dans Shared/Odds.

local GameConfig = {}

local function c(r, g, b)
	return Color3.fromRGB(r, g, b)
end

---------------------------------------------------------------- Sauvegarde

GameConfig.Data = {
	-- Nouveau DataStore pour la refonte : les anciennes parties ne sont pas reprises.
	StoreName = "AquaFishing_Profiles_v1",
	KeyPrefix = "Player_",
	SchemaVersion = 1, -- à augmenter avec une migration dans DataService à chaque changement de format
}

---------------------------------------------------------------- Raretés

-- oneIn = chance de base « 1 sur X » avec la canne de départ. Commun = tout le reste (pas de oneIn).
-- color = couleur d'affichage (Mythique : arc-en-ciel animé côté client, color sert de repli).
GameConfig.Rarities = {
	{ id = "Common", name = "Commun", color = c(190, 196, 205) },
	{ id = "Uncommon", name = "Peu commun", color = c(80, 220, 100), oneIn = 4 },
	{ id = "Rare", name = "Rare", color = c(70, 150, 255), oneIn = 15 },
	{ id = "Epic", name = "Épique", color = c(175, 85, 255), oneIn = 75 },
	{ id = "Legendary", name = "Légendaire", color = c(255, 200, 40), oneIn = 500 },
	{ id = "Mythic", name = "Mythique", color = c(255, 90, 200), oneIn = 5000, rainbow = true },
}
GameConfig.RaritiesById = {}
for order, rarity in GameConfig.Rarities do
	rarity.order = order
	GameConfig.RaritiesById[rarity.id] = rarity
end

---------------------------------------------------------------- Poissons

-- value  : prix de vente de base (pièces)          income : revenu de base (pièces / seconde dans l'aquarium)
-- weight : poids min et max en kg (tiré au hasard)  size   : longueur du modèle 3D en studs
-- Le poids multiplie valeur et revenu de WeightFactor[1] (poids min) à WeightFactor[2] (poids max).
GameConfig.WeightFactor = { 0.6, 1.8 }
GameConfig.WeightSkew = 1.6 -- > 1 : les gros spécimens sont plus rares

GameConfig.Fish = {
	-- Commun
	{ id = "Guppy", name = "Guppy", rarity = "Common", value = 10, income = 0.5, weight = { 0.05, 0.2 }, size = 1.3, color = c(120, 220, 255), description = "Petit, vif et toujours de bonne humeur." },
	{ id = "Neon", name = "Néon", rarity = "Common", value = 14, income = 0.6, weight = { 0.05, 0.15 }, size = 1.2, color = c(60, 140, 255), description = "Sa bande bleue brille même la nuit." },
	{ id = "Goby", name = "Petit Gobie", rarity = "Common", value = 18, income = 0.8, weight = { 0.1, 0.4 }, size = 1.4, color = c(210, 190, 140), description = "Il creuse des terriers dans le sable." },
	{ id = "Clownfish", name = "Poisson-Clown", rarity = "Common", value = 22, income = 1, weight = { 0.1, 0.3 }, size = 1.6, color = c(255, 120, 30), description = "Orange à bandes blanches." },
	{ id = "PinkShrimp", name = "Crevette Rose", rarity = "Common", value = 26, income = 1.2, weight = { 0.05, 0.15 }, size = 1.3, color = c(255, 150, 180), description = "Elle nettoie l'aquarium sans qu'on lui demande." },
	-- Peu commun
	{ id = "Angelfish", name = "Poisson-Ange", rarity = "Uncommon", value = 70, income = 5, weight = { 0.2, 0.8 }, size = 2.2, color = c(250, 220, 90), description = "Élégant, il nage comme s'il dansait." },
	{ id = "Seahorse", name = "Hippocampe", rarity = "Uncommon", value = 85, income = 6, weight = { 0.1, 0.3 }, size = 1.9, color = c(255, 180, 80), description = "C'est le papa qui porte les œufs !" },
	{ id = "BlueTang", name = "Poisson-Chirurgien Bleu", rarity = "Uncommon", value = 100, income = 7, weight = { 0.3, 1 }, size = 2.2, color = c(40, 90, 230), description = "Bleu roi avec une queue jaune soleil." },
	{ id = "Butterflyfish", name = "Poisson-Papillon", rarity = "Uncommon", value = 120, income = 8, weight = { 0.2, 0.7 }, size = 2, color = c(255, 240, 120), description = "Un faux œil sur la queue trompe ses prédateurs." },
	-- Rare
	{ id = "Lanternfish", name = "Poisson-Lanterne", rarity = "Rare", value = 450, income = 25, weight = { 0.5, 2 }, size = 2.2, color = c(90, 255, 200), description = "Il s'éclaire tout seul dans le lac de nuit." },
	{ id = "RubyJelly", name = "Méduse Rubis", rarity = "Rare", value = 550, income = 30, weight = { 0.3, 1.5 }, size = 2.4, color = c(230, 40, 80), description = "Elle pulse doucement comme un cœur." },
	{ id = "Stingray", name = "Raie Pastenague", rarity = "Rare", value = 650, income = 35, weight = { 3, 12 }, size = 3, color = c(150, 130, 110), description = "Elle glisse sur le sable comme un tapis volant." },
	-- Épique
	{ id = "GhostFish", name = "Poisson-Fantôme", rarity = "Epic", value = 3000, income = 120, weight = { 1, 4 }, size = 2.8, color = c(220, 235, 255), description = "On ne le voit qu'au clair de lune." },
	{ id = "CoralTurtle", name = "Tortue de Corail", rarity = "Epic", value = 3800, income = 150, weight = { 8, 30 }, size = 3.4, color = c(80, 180, 120), description = "Des coraux poussent sur sa carapace." },
	{ id = "LeafySeadragon", name = "Dragon de Mer Feuillu", rarity = "Epic", value = 4500, income = 180, weight = { 0.5, 2 }, size = 3, color = c(170, 200, 80), description = "Camouflé en algue, il est presque invisible." },
	-- Légendaire
	{ id = "BabyKraken", name = "Kraken Bébé", rarity = "Legendary", value = 30000, income = 900, weight = { 20, 80 }, size = 4.2, color = c(140, 40, 90), description = "Il deviendra la terreur des lacs… un jour." },
	{ id = "CelestialManta", name = "Raie Manta Céleste", rarity = "Legendary", value = 40000, income = 1200, weight = { 50, 200 }, size = 4.8, color = c(60, 60, 140), description = "Des étoiles brillent sur son dos." },
	-- Mythique
	{ id = "PearlLeviathan", name = "Léviathan de Nacre", rarity = "Mythic", value = 400000, income = 10000, weight = { 300, 1200 }, size = 6, color = c(240, 230, 255), description = "Ses écailles sont faites de nacre pure." },
}
GameConfig.FishById = {}
for _, species in GameConfig.Fish do
	GameConfig.FishById[species.id] = species
end

---------------------------------------------------------------- Cannes

-- luck   : divise le X des raretés non communes (« 1 sur 15 » devient « 1 sur 15 / luck »).
-- speed  : multiplie le délai avant la touche (1 = 100 %, 0.4 = 40 %).
-- color  : couleur principale (socle, faisceau, traînée) ; color2 : secondaire (particules, ornement).
GameConfig.Rods = {
	{ id = "Bamboo", name = "Canne en Bambou", price = 0, luck = 1, speed = 1, color = c(222, 196, 120), color2 = c(240, 70, 70) },
	{ id = "Willow", name = "Canne de Saule", price = 750, luck = 1.3, speed = 0.9, color = c(120, 220, 110), color2 = c(240, 225, 180) },
	{ id = "Ocean", name = "Canne Océan", price = 6000, luck = 1.8, speed = 0.8, color = c(40, 230, 210), color2 = c(150, 255, 245) },
	{ id = "Neon", name = "Canne Néon", price = 40000, luck = 2.5, speed = 0.7, color = c(190, 80, 255), color2 = c(60, 240, 255) },
	{ id = "Lava", name = "Canne de Lave", price = 250000, luck = 3.5, speed = 0.6, color = c(255, 130, 20), color2 = c(255, 215, 60) },
	{ id = "Aurora", name = "Canne Aurore", price = 1500000, luck = 5, speed = 0.5, color = c(90, 255, 200), color2 = c(120, 160, 255) },
	{ id = "Celestial", name = "Canne Céleste", price = 10000000, luck = 8, speed = 0.4, color = c(255, 170, 230), color2 = c(255, 215, 90) },
}
GameConfig.RodsById = {}
for order, rod in GameConfig.Rods do
	rod.order = order
	GameConfig.RodsById[rod.id] = rod
end

---------------------------------------------------------------- Pêche

GameConfig.Fishing = {
	BiteDelay = { 3, 8 }, -- secondes avant la touche avec la canne de départ (× speed de la canne)
	DockDistance = 14, -- distance max entre le joueur et le bout du ponton pour lancer et ferrer
	CastDistance = 26, -- le flotteur tombe à cette distance devant le joueur (studs)
	-- Le serveur refuse un mini-jeu fini plus vite que shots × MinShotTime (impossible pour un humain)
	-- ou après react + shots × MaxShotTime + Slack (le poisson est parti).
	MinShotTime = 0.25,
	MaxShotTime = 6,
	Slack = 2,
}

-- Mini-jeu CHARGE / MAX par rareté du poisson ferré.
--   zone   : hauteur de la zone MAX (part de la jauge, 0-1)
--   speed  : allers-retours du curseur par seconde
--   shots  : nombre de tirs réussis à enchaîner
--   react  : secondes pour réagir à la touche (« ! ») avant que le poisson parte
GameConfig.Minigame = {
	Common = { zone = 0.32, speed = 0.55, shots = 1, react = 2.5 },
	Uncommon = { zone = 0.27, speed = 0.65, shots = 1, react = 2.2 },
	Rare = { zone = 0.22, speed = 0.8, shots = 2, react = 2 },
	Epic = { zone = 0.18, speed = 0.95, shots = 2, react = 1.8 },
	Legendary = { zone = 0.15, speed = 1.1, shots = 3, react = 1.6 },
	Mythic = { zone = 0.12, speed = 1.25, shots = 3, react = 1.5 },
}

---------------------------------------------------------------- Aquarium

-- Un niveau par ligne. capacity : poissons placés max ; income : multiplicateur du revenu ;
-- price : prix pour atteindre ce niveau ; tank : taille du bassin (largeur, hauteur, profondeur en studs).
GameConfig.Aquarium = {
	PlotCount = 8, -- une parcelle par joueur : régler aussi 8 joueurs max dans Game Settings
	Levels = {
		{ capacity = 5, income = 1, price = 0, tank = Vector3.new(14, 8, 8) },
		{ capacity = 8, income = 1.25, price = 500, tank = Vector3.new(17, 8.5, 9) },
		{ capacity = 12, income = 1.5, price = 3000, tank = Vector3.new(20, 9, 10) },
		{ capacity = 16, income = 2, price = 15000, tank = Vector3.new(23, 9.5, 11) },
		{ capacity = 22, income = 2.5, price = 75000, tank = Vector3.new(26, 10, 12) },
		{ capacity = 30, income = 3, price = 300000, tank = Vector3.new(29, 11, 13) },
		{ capacity = 40, income = 4, price = 1500000, tank = Vector3.new(32, 12, 14) },
		{ capacity = 50, income = 5, price = 6000000, tank = Vector3.new(35, 13, 15) },
	},
}

---------------------------------------------------------------- Économie

GameConfig.Economy = {
	StartCoins = 0, -- la canne en bambou est gratuite : on commence par pêcher
	InventoryMax = 100, -- poissons hors aquarium
	OfflineRate = 0.5, -- part du revenu gagnée hors ligne
	OfflineCapHours = 8,
}

---------------------------------------------------------------- Carte

-- Sol plat à GroundY. Trois zones : accueil (boutique de cannes), lac de nuit (ponton), parcelles d'aquarium.
GameConfig.Map = {
	GroundY = 2, -- surface réelle du Terrain (mesurée) : volume rempli jusqu'à 0, l'herbe affleure 2 studs plus haut
	Spawn = Vector3.new(0, 2, 0),
	-- Boutique de cannes : 7 socles en arc de cercle au nord de l'accueil
	ShopCenter = Vector3.new(0, 2, -46),
	ShopRadius = 26,
	-- Lac de nuit à l'ouest ; le ponton part du rivage vers le centre du lac
	LakeCenter = Vector3.new(-190, 2, 0),
	LakeRadius = 95,
	WaterY = 0, -- surface réelle de l'eau (mesurée), 2 studs sous le sol
	DockStart = Vector3.new(-100, 2, 0), -- sur le rivage
	DockLength = 46,
	DockWidth = 10,
	DockSpots = 4, -- postes de pêche (lanternes) de chaque côté
	-- Parcelles à l'est : 2 rangées de 4 de part et d'autre d'une allée (axe X)
	PlotOrigin = Vector3.new(110, 2, 0),
	PlotSpacing = 62,
	PlotRowOffset = 48, -- distance du centre d'une parcelle à l'allée
	PlotSize = 54,
}

---------------------------------------------------------------- Effets par rareté (client)

-- popTime : durée du pop de la carte ; counter : durée du défilement « 1 sur X » (0 = pas de compteur) ;
-- shake : amplitude de la secousse caméra ; fov : zoom (0 = aucun) ; slowmo : ralenti simulé (secondes) ;
-- flash : couleur du flash plein écran (nil = aucun) ; rays : rayons tournants ; aura : aura autour du joueur.
GameConfig.Effects = {
	Common = { popTime = 0.35, counter = 0, shake = 0, fov = 0, slowmo = 0 },
	Uncommon = { popTime = 0.4, counter = 0, shake = 0, fov = 0, slowmo = 0, halo = true, sparkles = 8 },
	Rare = { popTime = 0.45, counter = 1.2, shake = 0, fov = 0, slowmo = 0, halo = true, sparkles = 14, flash = c(80, 160, 255) },
	Epic = { popTime = 0.5, counter = 1.6, shake = 0.3, fov = 0, slowmo = 0, halo = true, sparkles = 20, flash = c(180, 90, 255), rays = true, aura = true },
	Legendary = { popTime = 0.55, counter = 2.2, shake = 0.6, fov = 50, slowmo = 1, halo = true, sparkles = 30, flash = c(255, 205, 60), rays = true, aura = true, title = "LÉGENDAIRE !" },
	Mythic = { popTime = 0.6, counter = 3, shake = 1, fov = 50, slowmo = 1, halo = true, sparkles = 40, flash = c(255, 255, 255), rays = true, aura = true, title = "MYTHIQUE !", cinematic = 4.5 },
	ShakeDecay = 0.6, -- secondes pour que la secousse s'éteigne
	BaseFov = 70,
}

---------------------------------------------------------------- Textures

-- Images générées par assets/vfx/make_vfx.js (file = PNG à importer sur Roblox).
-- id    : rbxassetid à remplir après import sur Roblox ("" = pas encore importée).
-- backup: texture intégrée à Roblox utilisée tant que id est vide (le jeu marche sans import).
GameConfig.Textures = {
	SunRays = { file = "assets/vfx/sun_rays.png", id = "rbxassetid://91459899385539", backup = "rbxasset://textures/particles/sparkles_main.dds" },
	Ring = { file = "assets/vfx/ring.png", id = "rbxassetid://82033517339004", backup = "rbxasset://textures/particles/explosion01_shockwave_main.dds" },
	Glow = { file = "assets/vfx/glow.png", id = "rbxassetid://82059133287616", backup = "rbxasset://textures/particles/explosion01_core_main.dds" },
	Sparkle = { file = "assets/vfx/sparkle.png", id = "rbxassetid://112047684260320", backup = "rbxasset://textures/particles/sparkles_main.dds" },
	Star = { file = "assets/vfx/star.png", id = "rbxassetid://96054968267819", backup = "rbxasset://textures/particles/sparkles_main.dds" },
	Starfield = { file = "assets/vfx/starfield.png", id = "rbxassetid://110292698854726", backup = "" },
	Nebula = { file = "assets/vfx/nebula.png", id = "rbxassetid://111295676493727", backup = "rbxasset://textures/particles/smoke_main.dds" },
	LavaCracks = { file = "assets/vfx/lava_cracks.png", id = "rbxassetid://125575701068681", backup = "" },
	BeamGradient = { file = "assets/vfx/beam_gradient.png", id = "rbxassetid://100988916411689", backup = "rbxasset://textures/particles/explosion01_core_main.dds" },
	Splash = { file = "assets/vfx/splash.png", id = "rbxassetid://127030439901339", backup = "rbxasset://textures/particles/explosion01_implosion_main.dds" },
	Ripple = { file = "assets/vfx/ripple.png", id = "rbxassetid://94420276424996", backup = "rbxasset://textures/particles/explosion01_shockwave_main.dds" },
	Bubble = { file = "assets/vfx/bubble.png", id = "rbxassetid://124320701878816", backup = "rbxasset://textures/particles/explosion01_core_main.dds" },
	Shine = { file = "assets/vfx/shine.png", id = "rbxassetid://117834806800448", backup = "" },
	Stripes = { file = "assets/vfx/stripes.png", id = "rbxassetid://80300358665369", backup = "" },
	Fire = { id = "", backup = "rbxasset://textures/particles/fire_main.dds" },
	-- Icônes de l'interface (repli : emoji dans un texte, voir UIKit.icon)
	IconShop = { file = "assets/vfx/icons/shop.png", id = "rbxassetid://114128491713224", backup = "" },
	IconBag = { file = "assets/vfx/icons/bag.png", id = "rbxassetid://116907154127975", backup = "" },
	IconAquarium = { file = "assets/vfx/icons/aquarium.png", id = "rbxassetid://125115715039819", backup = "" },
	IconRod = { file = "assets/vfx/icons/rod.png", id = "rbxassetid://114787446590715", backup = "" },
	IconCoin = { file = "assets/vfx/icons/coin.png", id = "rbxassetid://126643848329187", backup = "" },
}

-- Texture à utiliser (id importé, sinon le repli). Chaîne vide si aucune.
function GameConfig.texture(name: string): string
	local t = GameConfig.Textures[name]
	if not t then
		return ""
	end
	return if t.id ~= "" then t.id else t.backup
end

return GameConfig
