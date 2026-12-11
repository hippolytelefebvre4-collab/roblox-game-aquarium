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
	LeaderboardStore = "AquaFishing_BestCatch_v1", -- OrderedDataStore du classement mondial (record « 1 sur X »)
	SchemaVersion = 2, -- à augmenter avec une migration dans DataService à chaque changement de format
}

---------------------------------------------------------------- Raretés

-- oneIn = chance de base « 1 sur X » avec la canne de départ. Commun = tout le reste (pas de oneIn).
-- color = couleur d'affichage (Mythique : arc-en-ciel animé côté client, color sert de repli).
GameConfig.Rarities = {
	{ id = "Common", name = "Commun", color = c(0xB8, 0xC2, 0xCC) },
	{ id = "Uncommon", name = "Peu commun", color = c(0x5B, 0xE3, 0x6B), oneIn = 4 },
	{ id = "Rare", name = "Rare", color = c(0x3F, 0xA2, 0xFF), oneIn = 15 },
	{ id = "Epic", name = "Épique", color = c(0xB4, 0x5C, 0xFF), oneIn = 75 },
	{ id = "Legendary", name = "Légendaire", color = c(0xFF, 0xC9, 0x3C), oneIn = 500 },
	{ id = "Mythic", name = "Mythique", color = c(0xFF, 0x4D, 0x6D), oneIn = 5000, rainbow = true },
}
-- Arc-en-ciel du Mythique (UIGradient qui tourne)
GameConfig.Rainbow = { c(0xFF, 0x4D, 0x6D), c(0xFF, 0xB2, 0x2E), c(0xFF, 0xF0, 0x4D), c(0x4D, 0xFF, 0x88), c(0x4D, 0xC9, 0xFF), c(0xB0, 0x4D, 0xFF) }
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
	{ id = "Guppy", name = "Guppy", rarity = "Common", value = 10, income = 0.125, weight = { 0.05, 0.2 }, size = 1.3, color = c(120, 220, 255), description = "Petit, vif et toujours de bonne humeur." },
	{ id = "Neon", name = "Néon", rarity = "Common", value = 14, income = 0.15, weight = { 0.05, 0.15 }, size = 1.2, color = c(60, 140, 255), description = "Sa bande bleue brille même la nuit." },
	{ id = "Goby", name = "Petit Gobie", rarity = "Common", value = 18, income = 0.2, weight = { 0.1, 0.4 }, size = 1.4, color = c(210, 190, 140), description = "Il creuse des terriers dans le sable." },
	{ id = "Clownfish", name = "Poisson-Clown", rarity = "Common", value = 22, income = 0.25, weight = { 0.1, 0.3 }, size = 1.6, color = c(255, 120, 30), description = "Orange à bandes blanches." },
	{ id = "PinkShrimp", name = "Crevette Rose", rarity = "Common", value = 26, income = 0.3, weight = { 0.05, 0.15 }, size = 1.3, color = c(255, 150, 180), description = "Elle nettoie l'aquarium sans qu'on lui demande." },
	-- Peu commun
	{ id = "Angelfish", name = "Poisson-Ange", rarity = "Uncommon", value = 70, income = 1, weight = { 0.2, 0.8 }, size = 2.2, color = c(250, 220, 90), description = "Élégant, il nage comme s'il dansait." },
	{ id = "Seahorse", name = "Hippocampe", rarity = "Uncommon", value = 85, income = 1.2, weight = { 0.1, 0.3 }, size = 1.9, color = c(255, 180, 80), description = "C'est le papa qui porte les œufs !" },
	{ id = "BlueTang", name = "Poisson-Chirurgien Bleu", rarity = "Uncommon", value = 100, income = 1.4, weight = { 0.3, 1 }, size = 2.2, color = c(40, 90, 230), description = "Bleu roi avec une queue jaune soleil." },
	{ id = "Butterflyfish", name = "Poisson-Papillon", rarity = "Uncommon", value = 120, income = 1.6, weight = { 0.2, 0.7 }, size = 2, color = c(255, 240, 120), description = "Un faux œil sur la queue trompe ses prédateurs." },
	-- Rare
	{ id = "Lanternfish", name = "Poisson-Lanterne", rarity = "Rare", value = 450, income = 3.125, weight = { 0.5, 2 }, size = 2.2, color = c(90, 255, 200), description = "Il s'éclaire tout seul dans le lac de nuit." },
	{ id = "RubyJelly", name = "Méduse Rubis", rarity = "Rare", value = 550, income = 3.75, weight = { 0.3, 1.5 }, size = 2.4, color = c(230, 40, 80), description = "Elle pulse doucement comme un cœur." },
	{ id = "Stingray", name = "Raie Pastenague", rarity = "Rare", value = 650, income = 4.375, weight = { 3, 12 }, size = 3, color = c(150, 130, 110), description = "Elle glisse sur le sable comme un tapis volant." },
	-- Épique
	{ id = "GhostFish", name = "Poisson-Fantôme", rarity = "Epic", value = 3000, income = 8, weight = { 1, 4 }, size = 2.8, color = c(220, 235, 255), description = "On ne le voit qu'au clair de lune." },
	{ id = "CoralTurtle", name = "Tortue de Corail", rarity = "Epic", value = 3800, income = 10, weight = { 8, 30 }, size = 3.4, color = c(80, 180, 120), description = "Des coraux poussent sur sa carapace." },
	{ id = "LeafySeadragon", name = "Dragon de Mer Feuillu", rarity = "Epic", value = 4500, income = 12, weight = { 0.5, 2 }, size = 3, color = c(170, 200, 80), description = "Camouflé en algue, il est presque invisible." },
	-- Légendaire
	{ id = "BabyKraken", name = "Kraken Bébé", rarity = "Legendary", value = 30000, income = 36, weight = { 20, 80 }, size = 4.2, color = c(140, 40, 90), description = "Il deviendra la terreur des lacs… un jour." },
	{ id = "CelestialManta", name = "Raie Manta Céleste", rarity = "Legendary", value = 40000, income = 48, weight = { 50, 200 }, size = 4.8, color = c(60, 60, 140), description = "Des étoiles brillent sur son dos." },
	-- Bassin de lave (pool = "Lava") : ne se pêchent que là, et remplacent les espèces du lac de leur rareté
	{ id = "EmberFish", name = "Poisson-Braise", rarity = "Rare", value = 800, income = 5, weight = { 0.5, 2 }, size = 2.2, color = c(255, 110, 30), pool = "Lava", description = "Ses écailles rougeoient comme des charbons." },
	{ id = "MagmaSalamander", name = "Salamandre de Magma", rarity = "Epic", value = 5500, income = 14, weight = { 2, 8 }, size = 3, color = c(230, 60, 20), pool = "Lava", description = "Elle nage dans la lave comme dans un bain tiède." },
	{ id = "LavaDragon", name = "Dragon de Lave", rarity = "Legendary", value = 50000, income = 60, weight = { 40, 160 }, size = 4.6, color = c(200, 40, 10), pool = "Lava", description = "Il dort sous la croûte du bassin depuis mille ans." },
	-- Mythique
	{ id = "PearlLeviathan", name = "Léviathan de Nacre", rarity = "Mythic", value = 200000, income = 125, weight = { 300, 1200 }, size = 6, color = c(240, 230, 255), description = "Ses écailles sont faites de nacre pure." },
}
GameConfig.FishById = {}
for _, species in GameConfig.Fish do
	GameConfig.FishById[species.id] = species
end

---------------------------------------------------------------- Cannes

-- luck   : divise le X des raretés non communes (« 1 sur 15 » devient « 1 sur 15 / luck »).
-- speed  : multiplie le délai avant la touche (1 = 100 %, 0.4 = 40 %).
-- color : couleur principale du scion ; color2 : secondaire (anneaux, poignée, ornement) ; glow : lueur (socle, faisceau, particules).
-- Couleurs des maquettes (references/figma/01-systeme-composants.png).
GameConfig.Rods = {
	{ id = "Bamboo", name = "Canne en Bambou", short = "Bambou", price = 0, luck = 1, speed = 1, color = c(0xE9, 0xC4, 0x6A), color2 = c(0x8A, 0x5A, 0x2B), glow = c(255, 255, 255) },
	{ id = "Willow", name = "Canne de Saule", short = "Saule", price = 500, luck = 1.3, speed = 0.9, color = c(0xB9, 0xE0, 0x7A), color2 = c(0x5F, 0xAE, 0x3A), glow = c(0xB8, 0xFF, 0x7A) },
	{ id = "Ocean", name = "Canne Océan", short = "Océan", price = 6000, luck = 1.8, speed = 0.8, color = c(0x2F, 0xE0, 0xD0), color2 = c(0xFF, 0x9E, 0xC4), glow = c(0x39, 0xF2, 0xE5) },
	{ id = "Neon", name = "Canne Néon", short = "Néon", price = 60000, luck = 2.5, speed = 0.7, color = c(0x7A, 0x2B, 0xE0), color2 = c(0x2F, 0xF3, 0xFF), glow = c(0xC8, 0x6B, 0xFF) },
	{ id = "Lava", name = "Canne de Lave", short = "Lave", price = 600000, luck = 3.5, speed = 0.6, color = c(0x2B, 0x1A, 0x1A), color2 = c(0xFF, 0x7A, 0x1A), glow = c(0xFF, 0x9A, 0x20) },
	{ id = "Aurora", name = "Canne Aurore", short = "Aurore", price = 6000000, luck = 5, speed = 0.5, color = c(0xBF, 0xF7, 0xFF), color2 = c(0x6C, 0xFF, 0xB0), glow = c(0x7C, 0xFF, 0xE0) },
	{ id = "Celestial", name = "Canne Céleste", short = "Céleste", price = 60000000, luck = 8, speed = 0.4, color = c(255, 255, 255), color2 = c(0xFF, 0x9A, 0xD5), glow = c(0xFF, 0x8F, 0xD8) },
}
GameConfig.RodsById = {}
for order, rod in GameConfig.Rods do
	rod.order = order
	GameConfig.RodsById[rod.id] = rod
end

-- Les cannes possédées (profil.Rods, ensemble d'ids) comptent-elles celle-ci ou une meilleure ? (portail du volcan)
function GameConfig.hasRodAtLeast(rods, rodId: string): boolean
	local min = GameConfig.RodsById[rodId].order
	for id in rods or {} do
		local rod = GameConfig.RodsById[id]
		if rod and rod.order >= min then
			return true
		end
	end
	return false
end

---------------------------------------------------------------- Pêche

GameConfig.Fishing = {
	BiteDelay = { 3, 8 }, -- secondes avant la touche avec la canne de départ (× speed de la canne)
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
--   drift  : le poisson tire — la zone MAX descend et remonte (part de la jauge parcourue, absent = zone fixe)
GameConfig.Minigame = {
	Common = { zone = 0.32, speed = 0.55, shots = 1, react = 2.5 },
	Uncommon = { zone = 0.27, speed = 0.65, shots = 1, react = 2.2 },
	Rare = { zone = 0.22, speed = 0.8, shots = 2, react = 2 },
	Epic = { zone = 0.18, speed = 0.95, shots = 2, react = 1.8, drift = 0.15 },
	Legendary = { zone = 0.15, speed = 1.1, shots = 3, react = 1.6, drift = 0.3 },
	Mythic = { zone = 0.12, speed = 1.25, shots = 3, react = 1.5, drift = 0.45 },
}

---------------------------------------------------------------- Événement

-- Pluie d'étoiles filantes : Duration secondes toutes les Every secondes (heure du serveur : le même rendez-vous sur tous les serveurs),
-- la chance de la canne est multipliée par Luck. En Studio : attribut DevEvent = true sur workspace pour la forcer.
GameConfig.Event = { Name = "Pluie d'étoiles filantes", Every = 3600, Duration = 300, Luck = 2 }

---------------------------------------------------------------- Aquarium

-- Un niveau par ligne. capacity : places ; income : multiplicateur du revenu ; price : prix pour atteindre ce niveau ;
-- tank : taille du bassin (largeur, hauteur, profondeur en studs) ; decor : éléments ajoutés à ce niveau (AquariumDecor).
GameConfig.Aquarium = {
	PlotCount = 8, -- une parcelle par joueur : régler aussi 8 joueurs max dans Game Settings
	-- Places occupées par un poisson selon sa rareté ; SlotScale : taille du modèle 3D (× species.size) selon la rareté.
	Slots = { Common = 1, Uncommon = 1, Rare = 2, Epic = 2, Legendary = 3, Mythic = 4 },
	SlotScale = { Common = 1, Uncommon = 1.1, Rare = 1.35, Epic = 1.5, Legendary = 1.8, Mythic = 2.2 },
	Levels = {
		{ capacity = 10, income = 1, price = 0, tank = Vector3.new(14, 8, 8), decor = { "Sand", "Rocks", "Weeds" } },
		{ capacity = 15, income = 1.25, price = 300, tank = Vector3.new(17, 8.5, 9), decor = { "Pebbles", "MoreWeeds" } },
		{ capacity = 20, income = 1.5, price = 3000, tank = Vector3.new(20, 9, 10), decor = { "Corals" } },
		{ capacity = 26, income = 2, price = 25000, tank = Vector3.new(23, 9.5, 11), decor = { "Arch" } },
		{ capacity = 34, income = 2.5, price = 200000, tank = Vector3.new(26, 10, 12), decor = { "Wreck" } },
		{ capacity = 44, income = 3, price = 1500000, tank = Vector3.new(29, 11, 13), decor = { "GlowCorals" } },
		{ capacity = 56, income = 4, price = 10000000, tank = Vector3.new(32, 12, 14), decor = { "Crystals" } },
		{ capacity = 70, income = 5, price = 50000000, tank = Vector3.new(35, 13, 15), decor = { "Treasure" } },
	},
}

-- Noms affichés des éléments de décor (fenêtre AVANT > APRÈS).
GameConfig.DecorNames = {
	Sand = "Sable", Rocks = "Rochers", Weeds = "Algues", Pebbles = "Cailloux", MoreWeeds = "Grandes algues", Corals = "Coraux",
	Arch = "Arche", Wreck = "Épave", GlowCorals = "Coraux lumineux", Crystals = "Cristaux", Treasure = "Trésor",
}

-- Places occupées par un poisson (espèce ou id d'espèce).
function GameConfig.slotsOf(species): number
	if type(species) == "string" then
		species = GameConfig.FishById[species]
	end
	return GameConfig.Aquarium.Slots[species.rarity] or 1
end

---------------------------------------------------------------- Économie

-- Les 3 premières minutes (une seule fois, sauvegardé, passable). Étapes (profil.Tutorial) :
--   1 survol + titre · 2 va au lac · 3 1re prise (Peu commun garanti, mini-jeu facile) · 4 2e prise (Rare garanti)
--   5 retour au village et placement · 6 achat de la 2e canne · 7 terminé.
-- Les coups de pouce sont décidés par le serveur, seulement aux étapes 3 et 4.
GameConfig.Tutorial = {
	Done = 7,
	Rarity = { [3] = "Uncommon", [4] = "Rare" },
	Minigame = {
		[3] = { zone = 0.4, speed = 0.55, shots = 1, react = 4 },
		[4] = { zone = 0.3, speed = 0.7, shots = 2, react = 3 },
	},
	BiteDelay = 1.5, -- secondes avant la touche pendant le tutoriel
	-- étapes que le client peut faire avancer lui-même (les autres avancent à la prise, côté serveur)
	ClientSteps = { [1] = true, [2] = true, [5] = true, [6] = true },
}

GameConfig.Economy = {
	StartCoins = 0, -- la canne en bambou est gratuite : on commence par pêcher
	InventoryMax = 100, -- poissons hors aquarium
	OfflineRate = 0.5, -- part du revenu gagnée hors ligne
	OfflineCapHours = 8,
}

---------------------------------------------------------------- Carte

-- Trois zones dans la même place, reliées par des portails (téléportation par le serveur) :
--   - Village (hub compact) : place ronde, point d'apparition, portail au nord, boutique de cannes au nord-ouest,
--     8 aquariums en anneau autour de la place. Tout est visible depuis l'apparition, à moins de 10 s de marche.
--   - Lac de nuit, loin à l'est : ponton, lanternes, sapins, brume, lune, portail de retour sur la rive.
--   - Volcan, loin à l'ouest : caverne et lac de magma, portail de retour ; on y entre avec la Canne de Lave.
local HUB_RING = 74 -- rayon de l'anneau (portail, boutique, aquariums)
local function onRing(degrees: number, radius: number?): Vector3
	local a = math.rad(degrees)
	return Vector3.new(math.sin(a) * (radius or HUB_RING), 2, -math.cos(a) * (radius or HUB_RING))
end
GameConfig.Map = {
	GroundY = 2, -- surface réelle du Terrain (mesurée) : volume rempli jusqu'à 0, l'herbe affleure 2 studs plus haut
	-- Village
	HubCenter = Vector3.new(0, 2, 0),
	HubRadius = 130, -- bord du village (ceinture de sapins au-delà)
	PlazaRadius = 50,
	RingRadius = HUB_RING,
	Spawn = Vector3.new(0, 2, 22), -- regard vers le portail (nord)
	HubPortal = onRing(0, HUB_RING + 4),
	ShopCenter = onRing(-38, HUB_RING + 2),
	ShopRadius = 13,
	PlotAngles = { 36, 72, 108, 144, 180, 216, 252, 288 }, -- degrés, 0 = nord ; portail à 0°, boutique à -38°
	PlotSize = 44, -- diamètre du socle rond d'une parcelle
	-- Lac de nuit
	LakeCenter = Vector3.new(800, 2, -70),
	LakeRadius = 95,
	WaterY = 0, -- surface réelle de l'eau (mesurée), 2 studs sous le sol
	DockStart = Vector3.new(800, 2, 25), -- sur la rive sud ; le ponton part vers le nord
	DockLength = 46,
	DockWidth = 10,
	DockSpots = 4, -- lanternes de chaque côté
	LakePortal = Vector3.new(800, 2, 62), -- portail de retour, derrière le ponton
	LakeZone = { min = Vector3.new(640, 0, -230), max = Vector3.new(960, 0, 130) }, -- terrain et bordure du lac
	-- Volcan, loin à l'ouest : caverne de basalte (rayon au sol VolcanoRadius), cratère ouvert sur le ciel, lac de magma au centre.
	-- On y entre par le portail HubVolcano (en retrait derrière l'anneau du village, entre le portail du lac et la 1re parcelle),
	-- réservé à la Canne de Lave ou mieux (vérifié par le serveur). Les poissons de lave (pool = "Lava") ne se pêchent que là.
	HubVolcanoPortal = onRing(22, HUB_RING + 50), -- en retrait, loin du portail du lac (la flèche du tutoriel tombait entre les deux)
	VolcanoCenter = Vector3.new(-800, 2, 0),
	VolcanoRadius = 99,
	VolcanoPortal = Vector3.new(-800, 2, 74), -- portail de retour, au sud du lac
	-- lac de magma (clé historique LavaPool : Layout.onLava / inLava, FishingService et les effets de lave la lisent)
	LavaPool = { Center = Vector3.new(-800, 2, 0), Radius = 30, Rod = "Lava" },
	-- Portails
	PortalRadius = 7, -- rayon intérieur de l'anneau
	PortalCooldown = 3, -- secondes minimum entre deux traversées (anti-spam, vérifié par le serveur)
	PortalReach = 16, -- distance maximale au centre du portail pour le traverser
}

---------------------------------------------------------------- Effets par rareté (client)

-- Prise d'un poisson (Controllers/RarityReveal).
-- shots : durée des plans en secondes (absent = plan sauté), dans l'ordre : tension (plan 1), effort (plan 2),
--         burst (plan 3, jaillissement), present (plan 4, la carte y apparaît), back (retour à la caméra du joueur).
--         Sans shots (Commun, Peu commun) : pas de changement de caméra, la carte finit son pop à pop secondes.
-- light : couleur de l'unique lumière de la scène ; iridescent : blanc irisé (Mythique) ; dark : assombrissement 0-1 ;
-- spray : taille de la gerbe ; doubleSpray : deuxième gerbe ; waves : ondes de choc ; fovKick : FOV au jaillissement ;
-- shake : secousse ; volume : puissance des sons ; skip : passable d'un clic ou d'une touche ; title : titre au plan 4 ;
-- orbit : la caméra fait le tour du poisson au plan 4 ; rays : rayons de lumière ; tremble : l'eau tremble au plan 1 ;
-- halo / sparkles : léger halo et bulles brillantes (Peu commun).
GameConfig.Effects = {
	Common = { pop = 0.8, spray = 0.7, volume = 0.6 },
	Uncommon = { pop = 1, spray = 0.9, volume = 0.7, halo = true, sparkles = 10 },
	Rare = { shots = { burst = 0.6, back = 0.6 }, light = c(80, 160, 255), dark = 0.3, spray = 1.4, waves = 1, fovKick = 85, shake = 0.25, volume = 0.75,
		skip = true },
	Epic = { shots = { effort = 0.8, burst = 0.5, present = 1, back = 0.6 }, light = c(180, 90, 255), dark = 0.45, spray = 1.8, waves = 2, fovKick = 90,
		shake = 0.35, volume = 0.85, skip = true, title = "ÉPIQUE !" },
	Legendary = { shots = { tension = 1.2, effort = 0.8, burst = 0.4, present = 1.5, back = 0.6 }, light = c(255, 205, 60), dark = 0.65, spray = 2.4, waves = 3,
		fovKick = 95, shake = 0.8, volume = 0.95, skip = true, title = "LÉGENDAIRE !" },
	Mythic = { shots = { tension = 1.8, effort = 0.9, burst = 0.5, present = 2.2, back = 0.6 }, light = c(255, 255, 255), iridescent = true, dark = 0.9,
		spray = 3, doubleSpray = true, waves = 5, fovKick = 100, shake = 1.1, volume = 1.1, skip = true, title = "MYTHIQUE !", orbit = true, rays = true,
		tremble = true },
	ShakeDecay = 0.6, -- secondes pour que la secousse s'éteigne
	BaseFov = 70,
}

-- Durée d'une prise sans le temps de choix du joueur (secondes) : somme des plans (au plan 4, la carte finit son pop
-- à la fin du plan), + le pop de la carte (0,28 s) quand elle apparaît après le retour. Vérifiée par SelfCheck.
function GameConfig.revealLength(rarityId: string): number
	local fx = GameConfig.Effects[rarityId]
	if not fx.shots then
		return fx.pop
	end
	local total = if fx.shots.present then 0 else 0.28
	for _, seconds in fx.shots do
		total += seconds
	end
	return total
end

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
	Caustics = { file = "assets/vfx/caustics.png", id = "rbxassetid://103890142866810", backup = "" },
	Fire = { id = "", backup = "rbxasset://textures/particles/fire_main.dds" },
	Vortex = { file = "assets/vfx/vortex.png", id = "rbxassetid://111694116286621", backup = "rbxasset://textures/particles/sparkles_main.dds" },
	-- Icônes de l'interface : maquettes Figma (references/figma/00-ressources.png)
	IconShop = { file = "assets/ui/icons-figma/boutique.png", id = "rbxassetid://107321307893991", backup = "" },
	IconBag = { file = "assets/ui/icons-figma/inventaire.png", id = "rbxassetid://94462431531941", backup = "" },
	IconAquarium = { file = "assets/ui/icons-figma/aquarium.png", id = "rbxassetid://137379459774627", backup = "" },
	IconRod = { file = "assets/ui/icons-figma/canne.png", id = "rbxassetid://128753051870067", backup = "" },
	IconCoin = { file = "assets/ui/icons-figma/piece.png", id = "rbxassetid://104117568101192", backup = "" },
	IconFish = { file = "assets/ui/icons-figma/poisson.png", id = "rbxassetid://78265721904265", backup = "" },
	-- Fonds (écran de chargement, fond des fenêtres)
	BgLake = { file = "assets/ui/bg-lac-nuit.png", id = "rbxassetid://124954923818865", backup = "" },
	BgAquarium = { file = "assets/ui/bg-aquarium-nuit.png", id = "rbxassetid://110746139082151", backup = "" },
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
