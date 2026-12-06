-- Poissons du joueur : création à l'éclosion, publication dans l'aquarium, déplacement, vente, verrou.

local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local AquariumConfig = require(Shared.Config.Aquarium)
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
-- Renvoie son uid et vrai si l'espèce est nouvelle dans l'Index.
function FishService.add(player: Player, speciesId: string, location: string, bornAt: number): (string, boolean)
	local data = DataService.get(player)
	local uid = HttpService:GenerateGUID(false)
	local fish = {
		Species = speciesId,
		Mutation = nil, -- phase 3
		Weight = 1, -- phase 3
		Grown = 0,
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

return FishService
