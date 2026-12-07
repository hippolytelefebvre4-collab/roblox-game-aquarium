-- Sons et musiques. Les musiques sont des ids d'assets audio à remplir (Creator Store, licence OK) :
-- 0 = pas de musique pour cette zone. Les sons courts utilisent les sons intégrés en attendant mieux.

return {
	-- Musique d'ambiance selon la zone la plus proche (Config/Map.Zones) ; "Default" ailleurs.
	Music = {
		Default = 0,
		Spawn = 0,
		Hatchery = 0,
		Pier = 0,
		TidePools = 0,
		Wreck = 0, -- plus mystérieuse
		PublicAquarium = 0,
		Night = 0, -- remplace les autres la nuit
	},
	MusicVolume = 0.3,
	ZoneRadius = 90, -- distance à une zone pour basculer sur sa musique

	Sounds = {
		click = "rbxasset://sounds/clickfast.wav",
		pop = "rbxasset://sounds/electronicpingshort.wav",
		swoosh = "rbxasset://sounds/swoosh.wav",
		splash = "rbxasset://sounds/impact_water.mp3",
		reward = "rbxasset://sounds/electronicpingshort.wav",
		coins = "rbxasset://sounds/electronicpingshort.wav",
		bell = "rbxasset://sounds/electronicpingshort.wav",
	},
}
