-- Monétisation équitable (section 10) : on paie du temps, du confort ou du style.
-- IDs à remplir après création dans le Creator Hub (Monetization > Passes / Developer Products).
-- Un id à 0 = pas encore créé : le bouton s'affiche grisé « Bientôt ».

local Monetization = {}

-- Game passes (achat unique). L'effet est lu dans data.Passes[id] (voir Shared/Bonuses).
Monetization.Passes = {
	{ id = "VIPIncubators", passId = 0, name = "Couveuses VIP", text = "+3 couveuses", price = 199 },
	{ id = "DoubleGrowth", passId = 0, name = "Croissance ×2", text = "Tes poissons grandissent 2× plus vite, pour toujours", price = 399 },
	{ id = "DoubleLuck", passId = 0, name = "Chance ×2", text = "Mutations 2× plus fréquentes", price = 349 },
	{ id = "AutoCollect", passId = 0, name = "Collecteur automatique", text = "Ton coffre se vide tout seul, dès maintenant", price = 149 },
	{ id = "VIP", passId = 0, name = "VIP", text = "Tag VIP, salon VIP sur l'îlot, +20 % de pièces, aperçu du prochain réassort", price = 499 },
	{ id = "GiantInventory", passId = 0, name = "Inventaire géant", text = "+100 places dans le sac à poissons", price = 99 },
}

-- Effets des passes (constantes d'équilibrage)
Monetization.VIPIncubators = 3
Monetization.VIPIncome = 1.2
Monetization.GiantInventorySlots = 100
Monetization.ServerLuckSeconds = 900 -- boost de chance pour tout le serveur
Monetization.ServerLuckMultiplier = 2

-- Produits (achats répétables). kind décide de l'effet (MonetizationService).
Monetization.Products = {
	{ id = "Pearls100", productId = 0, kind = "Pearls", amount = 100, name = "Poignée de perles", text = "100 perles", price = 49 },
	{ id = "Pearls550", productId = 0, kind = "Pearls", amount = 550, name = "Coffret de perles", text = "550 perles (+10 %)", price = 249 },
	{ id = "Pearls1200", productId = 0, kind = "Pearls", amount = 1200, name = "Trésor de perles", text = "1 200 perles (+20 %)", price = 499 },
	-- Œufs premium : probabilités de l'œuf affichées avant l'achat (règle Roblox)
	{ id = "PremiumAbyss", productId = 0, kind = "Egg", egg = "AbyssEgg", name = "Œuf Abyssal", price = 99 },
	{ id = "PremiumGolden", productId = 0, kind = "Egg", egg = "GoldenEgg", name = "Œuf Doré", price = 299 },
	{ id = "PremiumMythic", productId = 0, kind = "Egg", egg = "MythicEgg", name = "Œuf Mythique", price = 799 },
	{ id = "GiftGolden", productId = 0, kind = "Gift", egg = "GoldenEgg", name = "Offrir un Œuf Doré", text = "À un joueur du serveur", price = 299 },
	{ id = "ServerLuck", productId = 0, kind = "ServerLuck", name = "Chance pour tout le serveur", text = "Mutations ×2 pour tous pendant 15 min", price = 199 },
	{ id = "Restock", productId = 0, kind = "Restock", name = "Réassort perso", text = "Ton stock de la Couveuse est remis à neuf", price = 29 },
	{ id = "InstantHatch", productId = 0, kind = "InstantHatch", name = "Éclosion instantanée", text = "L'œuf le plus long éclot tout de suite", price = 39 },
	{ id = "Spins3", productId = 0, kind = "Spins", amount = 3, name = "3 tours de roue", text = "Probabilités affichées à la roue", price = 59 },
}

Monetization.PassById, Monetization.ProductById, Monetization.ProductByRobloxId = {}, {}, {}
for order, pass in Monetization.Passes do
	pass.order = order
	Monetization.PassById[pass.id] = pass
end
for order, product in Monetization.Products do
	product.order = order
	Monetization.ProductById[product.id] = product
	if product.productId ~= 0 then
		Monetization.ProductByRobloxId[product.productId] = product
	end
end

return Monetization
