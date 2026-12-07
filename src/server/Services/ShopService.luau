-- Couveuse de Perla (section 5.1) : stock commun au serveur, renouvelé toutes les 5 min.
-- À chaque réassort, chaque œuf a une chance d'être en stock, avec une quantité limitée PAR JOUEUR.
-- L'état du stock est publié dans ReplicatedStorage.Shop (attributs) : le client affiche, le serveur décide.
-- L'œuf vedette du jour garantit une espèce, achetable une fois par jour.

local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local AquariumConfig = require(Shared.Config.Aquarium)
local Eggs = require(Shared.Config.Eggs)
local FishConfig = require(Shared.Config.Fish)
local MapConfig = require(Shared.Config.Map)
local Layout = require(Shared.Layout)
local Net = require(Shared.Net)
local Util = require(Shared.Util)
local ClockService = require(script.Parent.ClockService)
local DataService = require(script.Parent.DataService)
local ProgressService = require(script.Parent.ProgressService)

local ShopService = {}

local rng = Random.new()

-- Ajoute un œuf au sac du joueur. force = récompense : on dépasse la limite du sac plutôt que de la perdre.
-- species = espèce imposée (œuf vedette).
function ShopService.giveEgg(player: Player, eggType: string, source: string, force: boolean?, species: string?): string?
	local data = DataService.get(player)
	if not data or (not force and Util.count(data.Eggs) >= AquariumConfig.EggSlots) then
		return nil
	end
	local uid = HttpService:GenerateGUID(false)
	data.Eggs[uid] = { EggType = eggType, Source = source, Species = species }
	DataService.changed(player)
	return uid
end

---------------------------------------------------------------- Réassort

local state = Instance.new("Folder")
state.Name = "Shop"
state.Parent = ReplicatedStorage

local function cycleOf(t: number): number
	return t // Eggs.RestockSeconds
end

-- Espèce vedette d'un jour : même résultat sur tous les serveurs (graine = numéro du jour).
function ShopService.featured(day: number): string
	local pool = {}
	for _, species in FishConfig.List do
		if table.find(Eggs.Featured.rarities, species.rarity) and species.habitat ~= "Night" and species.habitat ~= "Wreck" then
			table.insert(pool, species.id)
		end
	end
	table.sort(pool)
	return pool[Random.new(day):NextInteger(1, #pool)]
end

-- Stock d'un réassort, tiré un cycle à l'avance (les VIP voient le prochain).
local function roll()
	local stock = {}
	for _, egg in Eggs.List do
		if egg.stock then
			stock[egg.id] = if rng:NextNumber() < egg.stock.chance then egg.stock.perPlayer else 0
		end
	end
	return stock
end
local nextStock = roll()

-- Prochain réassort (pour les VIP) : [EggType] = quantité par joueur.
function ShopService.preview()
	return nextStock
end

-- Envoie l'aperçu du prochain réassort aux joueurs VIP.
function ShopService.sendPreview(player: Player)
	local data = DataService.get(player)
	if data and data.Passes.VIP then
		Net.fire("ShopPreview", player, nextStock, (state:GetAttribute("EndsAt") or 0))
	end
end

local function restock(cycle: number)
	state:SetAttribute("Cycle", cycle)
	state:SetAttribute("EndsAt", (cycle + 1) * Eggs.RestockSeconds)
	state:SetAttribute("Featured", ShopService.featured(Util.day(cycle * Eggs.RestockSeconds)))
	local stock = nextStock
	nextStock = roll()
	for _, egg in Eggs.List do
		if egg.stock then
			state:SetAttribute(egg.id, stock[egg.id])
			if stock[egg.id] > 0 and egg.announce then
				Net.fireAll("Notify", "✨ Un " .. egg.name .. " vient d'arriver à la Couveuse !", "reward")
			end
		end
	end
	for player in DataService.players() do
		ShopService.sendPreview(player)
	end
end

restock(cycleOf(os.time()))
ClockService.onGlobalTick(function(now)
	local cycle = cycleOf(now)
	if cycle ~= state:GetAttribute("Cycle") then
		restock(cycle)
	end
end)

-- Achats du joueur pendant le réassort en cours (remis à zéro à chaque réassort).
local function bought(data)
	local cycle = state:GetAttribute("Cycle")
	if data.Shop.Cycle ~= cycle then
		data.Shop.Cycle = cycle
		data.Shop.Bought = {}
	end
	return data.Shop.Bought
end

local function check(player: Player, data)
	if not Util.near(player, Layout.zone("Hatchery").Position, MapConfig.ShopRadius) then
		return "Va à la Couveuse pour acheter des œufs."
	end
	if Util.count(data.Eggs) >= AquariumConfig.EggSlots then
		return "Ton sac d'œufs est plein. Pose-les dans tes couveuses."
	end
	return nil
end

Net.handle("BuyEgg", function(player, eggType)
	local data = DataService.get(player)
	local egg = type(eggType) == "string" and Eggs.ById[eggType]
	if not data or not egg or not egg.stock then
		return { ok = false, reason = "Œuf inconnu." }
	end
	local problem = check(player, data)
	if problem then
		return { ok = false, reason = problem }
	end
	if data.Level < (egg.level or 1) then
		return { ok = false, reason = "Débloqué au niveau " .. egg.level .. "." }
	end
	local counts = bought(data)
	if (counts[egg.id] or 0) >= (state:GetAttribute(egg.id) or 0) then
		return { ok = false, reason = "Plus en stock pour toi : attends le prochain réassort." }
	end
	if not DataService.spendCoins(player, egg.price) then
		return { ok = false, reason = "Pas assez de pièces." }
	end
	counts[egg.id] = (counts[egg.id] or 0) + 1
	ShopService.giveEgg(player, egg.id, "Shop")
	data.Stats.EggsBought += 1
	ProgressService.add(player, "BuyEgg")
	return { ok = true }
end)

Net.handle("BuyFeatured", function(player)
	local data = DataService.get(player)
	if not data then
		return { ok = false, reason = "Patiente un instant." }
	end
	local problem = check(player, data)
	if problem then
		return { ok = false, reason = problem }
	end
	local today = Util.day(os.time())
	if data.Daily.FeaturedDay == today then
		return { ok = false, reason = "Tu as déjà pris l'œuf vedette aujourd'hui. Reviens demain !" }
	end
	local species = ShopService.featured(today)
	local price = Eggs.Featured.price[FishConfig.ById[species].rarity]
	if not DataService.spendCoins(player, price) then
		return { ok = false, reason = "Pas assez de pièces." }
	end
	data.Daily.FeaturedDay = today
	ShopService.giveEgg(player, "FeaturedEgg", "Featured", false, species)
	data.Stats.EggsBought += 1
	return { ok = true }
end)

return ShopService
