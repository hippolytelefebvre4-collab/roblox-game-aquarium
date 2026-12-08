-- Carte de Port Corail (section 3). Angles en degrés : 0 = nord, 90 = est, 180 = sud, -90 = ouest.
-- radius = distance au centre du lagon, en studs.
--
-- Écart assumé avec le cahier : l'île fait environ 680 studs de large au lieu de 900, pour tenir la règle
-- « 15 à 25 secondes de marche de la place à n'importe quel lieu ». Tout se règle ici.

return {
	SeaLevel = 0,
	-- Hauteur réelle du sol de l'île (surface du Terrain mesurée en jeu). Le Terrain affleure par tranches :
	-- 6 est atteignable aussi bien par les blocs que par les cylindres de Terrain (4 ne l'est pas).
	GroundY = 6,
	IslandRadius = 340,
	BorderDistance = 150, -- bordure invisible au large du rivage
	LagoonRadius = 110,
	IsletRadius = 14,
	PathRadius = 145, -- chemin de bois flotté autour du lagon
	PathWidth = 12,

	Zones = {
		Spawn = { name = "Place du Phare", angle = 180, radius = 215 },
		Lighthouse = { name = "Le Phare", angle = 180, radius = 272 },
		Hatchery = { name = "La Couveuse", angle = -95, radius = 215 },
		Pier = { name = "Ponton des Pêcheurs", angle = -140, radius = 330 }, -- début du ponton, sur le rivage
		TidePools = { name = "Bassins à Marée", angle = 145, radius = 265 },
		DiveDock = { name = "Quai de Plongée", angle = 105, radius = 325 },
		Wreck = { name = "Épave du Nautilus Doré", angle = 100, radius = 420 },
		PublicAquarium = { name = "Grand Aquarium Public", angle = 0, radius = 300 },
		TradeDock = { name = "Quai des Échanges", angle = 88, radius = 215 },
	},

	-- Quartier des Aquariums : 8 parcelles en arc au nord, face au lagon
	PlotRadius = 230,
	PlotAngles = { -67, -49, -31, -13, 13, 31, 49, 67 },

	ShopRadius = 35, -- distance max à la Couveuse pour acheter un œuf

	-- Textures de sol (assets/ground/<Matériau>_color.png et _normal.png, envoyées sur Roblox).
	-- Ex. color = "rbxassetid://123". Vide : matériau Roblox normal. studs = taille d'une répétition de l'image.
	Ground = {
		Pavement = { color = "", normal = "", studs = 16 }, -- places pavées
		Sandstone = { color = "", normal = "", studs = 20 }, -- chemins dallés
		Sand = { color = "", normal = "", studs = 24 },
		Grass = { color = "", normal = "", studs = 20 },
	},
}
