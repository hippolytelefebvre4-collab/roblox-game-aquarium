-- Bassin de Reproduction (section 5.8) : une reproduction à la fois par joueur.
-- Les parents restent dans l'aquarium, ils sont seulement « fatigués » (TiredUntil) pendant un moment.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Breeding = require(Shared.Config.Breeding)
local FishConfig = require(Shared.Config.Fish)
local Growth = require(Shared.Growth)
local Layout = require(Shared.Layout)
local Net = require(Shared.Net)
local Util = require(Shared.Util)
local DataService = require(script.Parent.DataService)
local ProgressService = require(script.Parent.ProgressService)
local ShopService = require(script.Parent.ShopService)

local BreedingService = {}

local rng = Random.new()

local function nearPool(player: Player): boolean
	return Util.near(player, (Layout.zone("PublicAquarium") * CFrame.new(-16, 0, 0)).Position, 22)
end

-- Croisement secret entre deux espèces différentes, s'il existe.
local function secretCross(a: string, b: string)
	for _, cross in Breeding.Secrets do
		if (cross.a == a and cross.b == b) or (cross.a == b and cross.b == a) then
			return cross
		end
	end
	return nil
end

-- Chance d'hériter d'une mutation des parents : { Mutation, Chance } ou nil.
function BreedingService.bonus(mutationA: string?, mutationB: string?)
	if mutationA and mutationA == mutationB then
		return { Mutation = mutationA, Chance = Breeding.BothParentsChance }
	end
	local one = mutationA or mutationB
	if one then
		return { Mutation = one, Chance = Breeding.OneParentChance }
	end
	return nil
end

Net.handle("StartBreeding", function(player, uidA, uidB)
	local data = DataService.get(player)
	if not data or type(uidA) ~= "string" or type(uidB) ~= "string" or uidA == uidB then
		return { ok = false, reason = "Choisis deux poissons." }
	end
	if data.Breeding.ReadyAt then
		return { ok = false, reason = "Le bassin est déjà occupé." }
	end
	if not nearPool(player) then
		return { ok = false, reason = "Va au Bassin de Reproduction du Grand Aquarium." }
	end
	local now = os.time()
	local a, b = data.Fish[uidA], data.Fish[uidB]
	if not a or not b then
		return { ok = false, reason = "Poisson introuvable." }
	end
	for _, fish in { a, b } do
		if not Growth.isAdult(fish, now) then
			return { ok = false, reason = "Les deux poissons doivent être adultes." }
		end
		if (fish.TiredUntil or 0) > now then
			return { ok = false, reason = "Un des poissons est fatigué. Reviens plus tard." }
		end
	end
	local species = a.Species
	if a.Species ~= b.Species then
		local cross = secretCross(a.Species, b.Species)
		if not cross then
			return { ok = false, reason = "Il faut deux poissons de la même espèce." }
		end
		species = if rng:NextNumber() < cross.chance then cross.result elseif rng:NextNumber() < 0.5 then a.Species else b.Species
	end
	a.TiredUntil = now + Breeding.TiredSeconds
	b.TiredUntil = now + Breeding.TiredSeconds
	data.Breeding = {
		Species = species,
		ReadyAt = now + Breeding.Seconds[FishConfig.ById[species].rarity],
		Bonus = BreedingService.bonus(a.Mutation, b.Mutation),
	}
	DataService.changed(player)
	return { ok = true, readyAt = data.Breeding.ReadyAt }
end)

Net.handle("CollectBreeding", function(player)
	local data = DataService.get(player)
	local breeding = data and data.Breeding
	if not breeding or not breeding.ReadyAt then
		return { ok = false, reason = "Aucune reproduction en cours." }
	end
	if os.time() < breeding.ReadyAt then
		return { ok = false, reason = "L'œuf n'est pas encore prêt." }
	end
	local uid = ShopService.giveEgg(player, "BreedEgg", "Breeding", true, breeding.Species)
	data.Eggs[uid].Bonus = breeding.Bonus
	data.Breeding = {}
	data.Stats.Bred += 1
	DataService.changed(player)
	ProgressService.add(player, "Breed")
	return { ok = true, species = FishConfig.ById[breeding.Species].name }
end)

return BreedingService
