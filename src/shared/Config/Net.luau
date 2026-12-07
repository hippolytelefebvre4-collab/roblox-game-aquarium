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
		-- Phase 4
		BuyUpgrade = 0.3,
		FeedAll = 1,
		BuyDecoration = 0.3,
		PlaceDecoration = 0.3,
		RemoveDecoration = 0.3,
		StartBreeding = 1,
		CollectBreeding = 1,
		Rebirth = 3,
		ClaimQuest = 0.5,
		-- Phase 5
		VisitPlot = 2,
		RenameFish = 2,
		EquipPet = 0.5,
		TradeInvite = 2,
		TradeAccept = 1,
		TradeOffer = 0.2,
		TradeReady = 0.5,
		TradeConfirm = 0.5,
		TradeCancel = 0.5,
		-- Phase 6
		SetGiftTarget = 0.5,
		BuyEventItem = 0.3,
		-- Phase 7
		SaveSetting = 0.5,
	},
	-- Serveur -> client (RemoteEvent)
	Events = { "Sync", "Notify", "Hatched", "Welcome", "Collected", "DiveState", "LevelUp", "Announce", "TradeInvited", "TradeState", "ShopPreview" },
}
