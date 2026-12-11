-- Sons. id = asset audio (Creator Store, licence OK) ; pitch / volume par défaut.
-- Plusieurs sons réutilisent le même asset à une autre hauteur.

local CLICK = "rbxassetid://88442833509532"
local SWOOSH = "rbxassetid://9126229255"
local REWARD = "rbxassetid://8630860073"
local COINS = "rbxassetid://93529351909119"
local SPLASH = "rbxasset://sounds/impact_water.mp3"
local PLOP = "rbxassetid://9114175929" -- Pro Sound Effects « Drip Plop »
local BUBBLES = "rbxassetid://9120310416" -- Pro Sound Effects « Underwater Bubbles »

return {
	-- Fond sonore continu (Controllers/Ambience), 0 = aucun. Creator Store, gratuits (DistroKid, Pro Sound Effects).
	-- une musique par zone, en fondu enchaîné au passage des portails (Controllers/Ambience) ; DistroKid officiel
	Music = {
		Hub = 111095289287774, -- « Whispering Stars », musique douce de nuit
		Lake = 87216533435532, -- « Dreamy Starlight (Calm Night Piano) »
		Volcano = 124064284287798, -- « Hollowtide », plus sombre (sous les grondements du volcan)
	},
	MusicVolume = 0.18, -- doublé pendant une prise Rare et plus
	Crickets = 9112764573, -- grillons de nuit, boucle
	CricketsVolume = { 0.15, 0.3 }, -- village, lac
	Water = 9120570701, -- clapotis sous le ponton, boucle
	WaterVolume = 0.35, -- au lac seulement
	-- Volcan (Controllers/Volcano), en boucle et en fondu dans la zone : grondement (Pro Sound Effects « Energy Presence »),
	-- bulles de magma (bulles sous l'eau, plus graves), crépitements (DistroKid « Fire Crackle Ambient »).
	Volcano = {
		{ id = 9112777364, pitch = 0.6, volume = 0.5 },
		{ id = 9120310416, pitch = 0.45, volume = 0.35 },
		{ id = 131047015635480, pitch = 1, volume = 0.3 },
	},
	Sounds = {
		click = { id = CLICK, volume = 0.5 },
		hover = { id = CLICK, pitch = 1.6, volume = 0.15 },
		open = { id = SWOOSH, pitch = 1.2, volume = 0.35 },
		close = { id = SWOOSH, pitch = 0.9, volume = 0.25 },
		coin = { id = COINS, pitch = 1.3, volume = 0.25 },
		coins = { id = COINS, volume = 0.5 },
		reward = { id = REWARD, volume = 0.6 },
		purchase = { id = "rbxassetid://9046296613", volume = 0.6 }, -- APM « Today Is Your Day - Hit » : achat d'une canne
		error = { id = CLICK, pitch = 0.5, volume = 0.5 },
		tick = { id = CLICK, pitch = 2, volume = 0.3 },
		cast = { id = SWOOSH, pitch = 1.5, volume = 0.5 },
		splash = { id = SPLASH, volume = 0.6 },
		bigSplash = { id = SPLASH, pitch = 0.7, volume = 1 },
		bite = { id = PLOP, volume = 1 }, -- le poisson mord : plop + bulles
		bubbles = { id = BUBBLES, volume = 0.8 },
		-- dans la lave (VFX.lavaSound) : mêmes sons, plus graves, pour un « bloup » épais
		lavaSplash = { id = PLOP, pitch = 0.45, volume = 1 },
		lavaBig = { id = BUBBLES, pitch = 0.5, volume = 1 },
		perfect = { id = REWARD, pitch = 1.4, volume = 0.6 },
		fail = { id = SWOOSH, pitch = 0.5, volume = 0.6 },
		reveal = { id = REWARD, pitch = 1, volume = 0.7 },
		boom = { id = SPLASH, pitch = 0.45, volume = 1 },
		whoosh = { id = SWOOSH, pitch = 0.8, volume = 0.7 },
		upgrade = { id = REWARD, pitch = 0.8, volume = 0.8 },
		mythic = { id = REWARD, pitch = 0.6, volume = 1 }, -- présentation d'un Mythique, plus grave et plus fort que reveal
		portalHum = { id = SWOOSH, pitch = 0.28, volume = 0.35 }, -- en boucle autour du portail
		portal = { id = SWOOSH, pitch = 0.55, volume = 1 }, -- traversée
		arrive = { id = SPLASH, pitch = 0.75, volume = 0.8 },
	},
}
