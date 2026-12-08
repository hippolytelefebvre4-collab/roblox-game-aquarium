-- Remotes du jeu et limiteur de fréquence (secondes minimum entre deux appels d'un même joueur).

return {
	-- Client -> serveur (RemoteFunction, réponse { ok, reason?, ... })
	Requests = {
		Cast = 0.5, -- lancer : le serveur tire le poisson, renvoie délai et difficulté
		Reel = 0.3, -- fin du mini-jeu (réussi ou raté)
		SellFish = 0.1,
		SellCommons = 1,
		PlaceFish = 0.15,
		RemoveFish = 0.15,
		UpgradeAquarium = 0.5,
		BuyRod = 0.5,
		EquipRod = 0.3,
		Teleport = 1.5, -- « Dock » ou « Aquarium » ou « Shop »
		DevForceRarity = 0.2, -- Studio seulement
	},
	-- Serveur -> client (RemoteEvent)
	Events = { "Sync", "Notify", "Away" },
}
