-- Poissons du joueur : création à l'éclosion, publication dans l'aquarium, déplacement, vente, verrou.

local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local AquariumConfig = require(Shared.Config.Aquarium)
local FishConfig = require(Shared.Config.Fish)
local Growth = require(Shared.Growth)
local Net = require(Shared.Net)
local AquariumService = require(script.Parent.AquariumService)
local DataService = require(script.Parent.DataService)

local FishService = {}

-- Nombre de poissons dans l'aquarium et dans l'inventaire.
function FishService.counts(data): (number, number)
	local aquarium, inventory = 0, 0
	for _, fish in data.Fish do
		if fish.Location == "Aquarium" then
			aquarium += 1
		else
			inventory += 1
		end
	end
	return aquarium, inventory
end

-- Où ranger un nouveau poisson : l'aquarium s'il reste de la place, sinon l'inventaire, sinon nil.
function FishService.freeLocation(data): string?
	local aquarium, inventory = FishService.counts(data)
	if aquarium < AquariumService.fishSlots(data) then
		return "Aquarium"
	elseif inventory < AquariumConfig.InventorySlots then
		return "Inventory"
	end
	return nil
end

-- Crée un poisson. Dans l'aquarium, il grandit à partir de bornAt (qui peut être dans le passé : éclosion hors ligne).
-- grown = secondes de croissance déjà acquises (poisson sauvage pêché déjà juvénile).
-- Renvoie son uid et vrai si l'espèce est nouvelle dans l'Index.
function FishService.add(player: Player, speciesId: string, location: string, bornAt: number, grown: number?): (string, boolean)
	local data = DataService.get(player)
	local uid = HttpService:GenerateGUID(false)
	local fish = {
		Species = speciesId,
		Mutation = nil, -- phase 3
		Weight = 1, -- phase 3
		Grown = grown or 0,
		GrowingSince = if location == "Aquarium" then bornAt else nil,
		Location = location,
		Locked = false,
		Nickname = nil,
	}
	data.Fish[uid] = fish
	local isNew = data.Index[speciesId] == nil
	if isNew then
		data.Index[speciesId] = { Discovered = true, Mutations = {} }
	end
	AquariumService.publishFish(player, uid, fish)
	DataService.changed(player)
	return uid, isNew
end

-- Publie tous les poissons de l'aquarium (à l'arrivée du joueur).
function FishService.publishAll(player: Player, data)
	for uid, fish in data.Fish do
		AquariumService.publishFish(player, uid, fish)
	end
end

-- Poisson du joueur, ou nil si l'uid ne lui appartient pas (ou n'est pas du texte).
local function owned(data, uid)
	return type(uid) == "string" and data.Fish[uid] or nil
end

Net.handle("SellFish", function(player, uid)
	local data = DataService.get(player)
	local fish = data and owned(data, uid)
	if not fish then
		return { ok = false, reason = "Ce poisson ne t'appartient pas." }
	elseif fish.Locked then
		return { ok = false, reason = "Ce poisson est verrouillé." }
	elseif not Growth.isAdult(fish, os.time()) then
		return { ok = false, reason = "Seul un poisson adulte peut être vendu." }
	end
	local price = FishConfig.ById[fish.Species].sellPrice
	data.Fish[uid] = nil
	data.Stats.Sold += 1
	AquariumService.publishFish(player, uid, nil)
	DataService.addCoins(player, price)
	return { ok = true, amount = price }
end)

-- Ranger dans l'inventaire (la croissance se met en pause) ou remettre dans l'aquarium (elle reprend).
Net.handle("MoveFish", function(player, uid, location)
	local data = DataService.get(player)
	local fish = data and owned(data, uid)
	if not fish then
		return { ok = false, reason = "Ce poisson ne t'appartient pas." }
	elseif location ~= "Aquarium" and location ~= "Inventory" then
		return { ok = false, reason = "Destination inconnue." }
	elseif fish.Location == location then
		return { ok = true }
	end
	local aquarium, inventory = FishService.counts(data)
	local now = os.time()
	if location == "Aquarium" then
		if aquarium >= AquariumService.fishSlots(data) then
			return { ok = false, reason = "Ton aquarium est plein." }
		end
		fish.GrowingSince = now
	else
		if inventory >= AquariumConfig.InventorySlots then
			return { ok = false, reason = "Ton inventaire est plein." }
		end
		fish.Grown = Growth.age(fish, now)
		fish.GrowingSince = nil
	end
	fish.Location = location
	AquariumService.publishFish(player, uid, fish)
	DataService.changed(player)
	return { ok = true }
end)

-- Verrou (favori) : un poisson verrouillé ne peut pas être vendu par erreur.
Net.handle("LockFish", function(player, uid, locked)
	local data = DataService.get(player)
	local fish = data and owned(data, uid)
	if not fish or type(locked) ~= "boolean" then
		return { ok = false, reason = "Ce poisson ne t'appartient pas." }
	end
	fish.Locked = locked
	DataService.changed(player)
	return { ok = true }
end)

return FishService
