-- Remotes du jeu et limiteur de fréquence (secondes minimum entre deux appels d'un même joueur).

return {
	-- Client -> serveur (RemoteFunction, réponse { ok, reason?, ... })
	Requests = {
		BuyEgg = 0.3,
		BuyFeatured = 0.5,
		PlaceEgg = 0.3,
		SellFish = 0.2,
		MoveFish = 0.2,
		LockFish = 0.2,
		CollectChest = 0.5,
		GoHome = 2,
		-- Phase 2
		Cast = 1,
		Reel = 0.5,
		BuyRod = 0.5,
		SpinWheel = 1,
		ClaimDaily = 1,
		ClaimPlaytime = 1,
		RedeemCode = 2,
		-- Phase 3
		ClaimIndex = 0.5,
		Dive = 2,
		Surface = 1,
		BuyOxygen = 0.5,
	},
	-- Serveur -> client (RemoteEvent)
	Events = { "Sync", "Notify", "Hatched", "Welcome", "Collected", "DiveState" },
}
