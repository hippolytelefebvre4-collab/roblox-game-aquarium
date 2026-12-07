-- Game passes et produits Robux (section 10). Aucune fenêtre d'achat n'est ouverte par le serveur :
-- c'est toujours le joueur qui clique dans la Boutique. ProcessReceipt est idempotent : chaque reçu traité
-- est noté dans le profil, et sauvegardé tout de suite.

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Monetization = require(Shared.Config.Monetization)
local Bonuses = require(Shared.Bonuses)
local Net = require(Shared.Net)
local AnalyticsService = require(script.Parent.AnalyticsService)
local AquariumService = require(script.Parent.AquariumService)
local DataService = require(script.Parent.DataService)
local ShopService = require(script.Parent.ShopService)
local UpgradeService = require(script.Parent.UpgradeService)

local MonetizationService = {}

local RECEIPT_DAYS = 30 -- les reçus plus vieux sont oubliés (Roblox ne les renvoie plus)
local giftTargets = {} -- [acheteur] = joueur qui recevra le cadeau

---------------------------------------------------------------- Game passes

local function applyPass(player: Player, data, id: string)
	if id == "DoubleGrowth" then
		local speed = Bonuses.growthSpeed(data)
		UpgradeService.regrow(player, data, os.time(), function(fish)
			fish.Speed = speed
		end)
	end
	player:SetAttribute("VIP", data.Passes.VIP == true)
	AquariumService.refreshSign(player)
	DataService.changed(player)
end

local function grantPass(player: Player, id: string)
	local data = DataService.get(player)
	if not data or data.Passes[id] then
		return
	end
	data.Passes[id] = true
	applyPass(player, data, id)
	if id == "VIP" then
		ShopService.sendPreview(player)
	end
	Net.notify(player, "Merci ! " .. Monetization.PassById[id].name .. " est activé. 💖", "reward")
	DataService.saveNow(player)
end

-- À l'arrivée : passes achetés ailleurs (site, autre serveur) ou avant que l'id soit dans la config.
function MonetizationService.onLoaded(player: Player, data)
	player:SetAttribute("VIP", data.Passes.VIP == true)
	ShopService.sendPreview(player)
	for _, pass in Monetization.Passes do
		if pass.passId ~= 0 and not data.Passes[pass.id] then
			local ok, owns = pcall(MarketplaceService.UserOwnsGamePassAsync, MarketplaceService, player.UserId, pass.passId)
			if ok and owns then
				grantPass(player, pass.id)
			end
		end
	end
end

MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, passId, purchased)
	if not purchased then
		return
	end
	for _, pass in Monetization.Passes do
		if pass.passId == passId then
			grantPass(player, pass.id)
		end
	end
end)

---------------------------------------------------------------- Produits

local effects = {}

function effects.Pearls(player, data, product)
	data.Pearls += product.amount
	AnalyticsService.economy(player, "Source", "Pearls", product.amount, data.Pearls, "IAP", product.id)
end

function effects.Egg(player, _data, product)
	ShopService.giveEgg(player, product.egg, "Robux", true)
end

function effects.Gift(player, _data, product)
	local target = giftTargets[player]
	if target and target.Parent == Players and DataService.get(target) then
		ShopService.giveEgg(target, product.egg, "Gift", true)
		Net.notify(target, "🎁 " .. player.DisplayName .. " t'a offert un œuf !", "reward")
		Net.notify(player, "🎁 Cadeau envoyé à " .. target.DisplayName .. " !", "success")
	else
		ShopService.giveEgg(player, product.egg, "Gift", true) -- le destinataire est parti : l'œuf revient à l'acheteur
		Net.notify(player, "Le joueur est parti : l'œuf est dans ton sac.", "info")
	end
end

function effects.ServerLuck(player)
	local now = os.time()
	local current = ReplicatedStorage:GetAttribute("ServerLuckUntil") or 0
	ReplicatedStorage:SetAttribute("ServerLuckUntil", math.max(now, current) + Monetization.ServerLuckSeconds)
	Net.fireAll("Announce", "🍀 Merci " .. player.DisplayName .. " ! Chance ×2 pour tout le serveur pendant 15 min !", "Legendary")
end

function effects.Restock(_player, data)
	data.Shop.Bought = {}
end

function effects.InstantHatch(player, data)
	local bestKey, bestTime = nil, os.time()
	for key, incubator in data.Incubators do
		if incubator.HatchTime > bestTime then
			bestKey, bestTime = key, incubator.HatchTime
		end
	end
	if bestKey then
		data.Incubators[bestKey].HatchTime = os.time() -- éclot au prochain tic
		AquariumService.publishIncubator(player, bestKey, data.Incubators[bestKey])
	else
		data.Pearls += 40 -- aucun œuf en couveuse : jamais d'achat perdu
		Net.notify(player, "Aucun œuf en couveuse : tu reçois 40 perles à la place.", "info")
	end
end

function effects.Spins(_player, data, product)
	data.Daily.ExtraSpins += product.amount
end

MarketplaceService.ProcessReceipt = function(receipt)
	local player = Players:GetPlayerByUserId(receipt.PlayerId)
	local data = player and DataService.get(player)
	if not data then
		return Enum.ProductPurchaseDecision.NotProcessedYet -- Roblox réessaiera au prochain passage du joueur
	end
	local key = tostring(receipt.PurchaseId)
	if data.ProcessedReceipts[key] then
		return Enum.ProductPurchaseDecision.PurchaseGranted -- déjà donné
	end
	local product = Monetization.ProductByRobloxId[receipt.ProductId]
	if not product then
		warn("[Robux] produit inconnu", receipt.ProductId)
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	local ok, err = pcall(effects[product.kind], player, data, product)
	if not ok then
		warn("[Robux] erreur", product.id, err)
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	local now = os.time()
	data.ProcessedReceipts[key] = now
	for id, at in data.ProcessedReceipts do
		if type(at) ~= "number" or now - at > RECEIPT_DAYS * 86400 then
			data.ProcessedReceipts[id] = nil
		end
	end
	DataService.changed(player)
	DataService.saveNow(player)
	print(string.format("[Robux] %d a acheté %s (reçu %s)", player.UserId, product.id, key))
	return Enum.ProductPurchaseDecision.PurchaseGranted
end

Net.handle("SetGiftTarget", function(player, userId)
	local target = type(userId) == "number" and Players:GetPlayerByUserId(userId)
	if not target or target == player then
		return { ok = false, reason = "Choisis un autre joueur du serveur." }
	end
	giftTargets[player] = target
	return { ok = true }
end)

Players.PlayerRemoving:Connect(function(player)
	giftTargets[player] = nil
end)

-- Test Studio (Config.Dev.ReceiptTest) : le même reçu envoyé deux fois ne donne les perles qu'une fois.
function MonetizationService.receiptTest(player: Player)
	local data = DataService.get(player)
	local fakeId = -1
	Monetization.ProductByRobloxId[fakeId] = Monetization.ProductById.Pearls100
	local before = data.Pearls
	local receipt = { PlayerId = player.UserId, ProductId = fakeId, PurchaseId = "studio-test-" .. os.clock() }
	local first = MarketplaceService.ProcessReceipt(receipt)
	local second = MarketplaceService.ProcessReceipt(receipt)
	Monetization.ProductByRobloxId[fakeId] = nil
	assert(first == Enum.ProductPurchaseDecision.PurchaseGranted and second == Enum.ProductPurchaseDecision.PurchaseGranted, "reçus acceptés")
	assert(data.Pearls == before + 100, "un reçu rejoué ne doit être donné qu'une fois")
	print("[Robux] Test des reçus : OK (+100 perles une seule fois)")
end

return MonetizationService
