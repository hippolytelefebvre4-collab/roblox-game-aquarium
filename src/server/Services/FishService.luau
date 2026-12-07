-- Poissons du joueur : création à l'éclosion, publication dans l'aquarium, déplacement, vente, verrou.

local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local AquariumConfig = require(Shared.Config.Aquarium)
local Events = require(Shared.Config.Events)
local Monetization = require(Shared.Config.Monetization)
local Mutations = require(Shared.Config.Mutations)
local Upgrades = require(Shared.Config.Upgrades)
local Bonuses = require(Shared.Bonuses)
local EventClock = require(Shared.EventClock)
local Growth = require(Shared.Growth)
local Net = require(Shared.Net)
local World = require(Shared.World)
local AquariumService = require(script.Parent.AquariumService)
local DataService = require(script.Parent.DataService)
local ProgressService = require(script.Parent.ProgressService)

local FishService = {}

local rng = Random.new()

-- Chance de mutation du joueur à l'instant now : boost de la roue, pass Chance ×2,
-- boost acheté pour tout le serveur, week-end « Mutations ».
function FishService.luck(data, now: number): number
	local luck = if data.Boosts.LuckUntil > now then Mutations.LuckBoost else 1
	if Bonuses.hasPass(data, "DoubleLuck") then
		luck *= 2
	end
	if (ReplicatedStorage:GetAttribute("ServerLuckUntil") or 0) > now then
		luck *= Monetization.ServerLuckMultiplier
	end
	local weekend = EventClock.weekend(now)
	if weekend and weekend.id == "Mutations" then
		luck *= 2
	end
	return luck
end

-- Le poisson commence (ou recommence) à grandir à l'instant now : vitesse du filtre et nourrissage en cours.
function FishService.startGrowing(data, fish, now: number)
	fish.GrowingSince = now
	fish.Speed = Bonuses.growthSpeed(data)
	local fedUntil = (data.Aquarium.FedAt or 0) + Upgrades.Feed.seconds
	if fedUntil > now then
		fish.FeedFrom, fish.FeedUntil = now, fedUntil
	else
		fish.FeedFrom, fish.FeedUntil = nil, nil
	end
end

-- Tire la mutation (une au plus) et le poids d'un poisson né à l'instant at.
function FishService.rollTraits(at: number, luck: number): (string?, number)
	local rainbow = World.weather() == "Rainbow"
	local roll = rng:NextNumber()
	local mutation = nil
	for _, m in Mutations.List do
		if not m.night or World.isNight(at) then
			local chance = m.chance * luck * (if rainbow and m.rainbowBonus then m.rainbowBonus else 1)
			if m.id == "Golden" and ReplicatedStorage:GetAttribute("Event") == "GoldenSchool" then
				chance *= Events.ById.GoldenSchool.goldenMultiplier -- événement « Banc doré »
			end
			if roll < chance then
				mutation = m.id
				break
			end
			roll -= chance
		end
	end
	local weight = math.floor(rng:NextNumber(Mutations.Weight[1], Mutations.Weight[2]) * 100 + 0.5) / 100
	return mutation, weight
end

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
	elseif inventory < Bonuses.inventorySlots(data) then
		return "Inventory"
	end
	return nil
end

-- Crée un poisson. Dans l'aquarium, il grandit à partir de bornAt (qui peut être dans le passé : éclosion hors ligne).
-- grown = secondes de croissance déjà acquises (poisson sauvage pêché déjà juvénile).
-- traits = { Mutation, Weight } imposés (reproduction) ; sinon tirés ici.
-- Renvoie son uid et vrai si l'espèce est nouvelle dans l'Index.
function FishService.add(player: Player, speciesId: string, location: string, bornAt: number, grown: number?, traits): (string, boolean)
	local data = DataService.get(player)
	local uid = HttpService:GenerateGUID(false)
	local mutation, weight
	if traits then
		mutation, weight = traits.Mutation, traits.Weight
	else
		mutation, weight = FishService.rollTraits(bornAt, FishService.luck(data, bornAt))
	end
	local fish = {
		Species = speciesId,
		Mutation = mutation,
		Weight = weight,
		Grown = grown or 0,
		Location = location,
		Locked = false,
		Nickname = nil,
	}
	if location == "Aquarium" then
		FishService.startGrowing(data, fish, bornAt)
	end
	data.Fish[uid] = fish
	local isNew = data.Index[speciesId] == nil
	if isNew then
		data.Index[speciesId] = { Discovered = true, Mutations = {} }
	end
	if mutation then
		data.Index[speciesId].Mutations[mutation] = true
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
	local price = Growth.value(fish)
	data.Fish[uid] = nil
	data.Stats.Sold += 1
	AquariumService.publishFish(player, uid, nil)
	DataService.addCoins(player, price)
	ProgressService.add(player, "Sell")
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
		FishService.startGrowing(data, fish, now)
	else
		if inventory >= Bonuses.inventorySlots(data) then
			return { ok = false, reason = "Ton inventaire est plein." }
		end
		fish.Grown = Growth.age(fish, now)
		fish.GrowingSince, fish.Speed, fish.FeedFrom, fish.FeedUntil = nil, nil, nil, nil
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
