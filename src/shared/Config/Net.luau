-- Remotes du jeu et limiteur de fréquence (secondes minimum entre deux appels d'un même joueur).

return {
	-- Client -> serveur (RemoteFunction, réponse { ok, reason?, ... })
	Requests = {
		BuyEgg = 0.3,
		PlaceEgg = 0.3,
		SellFish = 0.2,
		MoveFish = 0.2,
		LockFish = 0.2,
		CollectChest = 0.5,
		GoHome = 2,
	},
	-- Serveur -> client (RemoteEvent)
	Events = { "Sync", "Notify", "Hatched", "Welcome", "Collected" },
}
