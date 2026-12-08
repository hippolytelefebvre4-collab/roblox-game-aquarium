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

	-- Sons courts (Creator Store, gratuits). Les anciens rbxasset://sounds/clickfast.wav, swoosh.wav et
	-- electronicpingshort.wav n'existent pas dans Roblox : ils ne jouaient rien.
	Sounds = {
		click = "rbxassetid://88442833509532", -- clic de bouton
		pop = "rbxassetid://88442833509532", -- même clic, joué plus aigu
		swoosh = "rbxassetid://9126229255", -- ouverture de panneau (Pro Sound Effects)
		splash = "rbxasset://sounds/impact_water.mp3",
		reward = "rbxassetid://8630860073", -- gain
		coins = "rbxassetid://93529351909119", -- pièces
		bell = "rbxassetid://8630860073",
	},
}
