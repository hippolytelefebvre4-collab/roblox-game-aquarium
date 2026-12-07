-- Croissance et revenu des poissons, calculés à partir d'horodatages (os.time()). Aucune boucle par poisson.
-- Partagé : le serveur décide, le client affiche avec exactement les mêmes formules.
--
-- Un poisson stocke { Species, Grown, GrowingSince } :
--   Grown        = secondes de croissance déjà acquises
--   GrowingSince = horodatage depuis lequel il grandit (dans l'aquarium), nil s'il est rangé (inventaire)
-- Ce format permet de mettre la croissance en pause (section 6.1) et d'ajouter plus tard des boosts.

local RunService = game:GetService("RunService")

local Config = script.Parent.Config
local Dev = require(Config.Dev)
local Eggs = require(Config.Eggs)
local FishConfig = require(Config.Fish)
local Mutations = require(Config.Mutations)

local Growth = {}

-- Accélérateur de test : seulement dans Studio.
Growth.TimeScale = if RunService:IsStudio() then Dev.TimeScale else 1

-- Secondes de croissance acquises à l'instant now.
function Growth.age(fish, now: number): number
	local age = fish.Grown
	if fish.GrowingSince then
		age += math.max(0, now - fish.GrowingSince) * Growth.TimeScale
	end
	return age
end

function Growth.progress(fish, now: number): number
	return math.clamp(Growth.age(fish, now) / FishConfig.ById[fish.Species].growSeconds, 0, 1)
end

-- Stade actuel (entrée de Config.Fish.Stages).
function Growth.stage(fish, now: number)
	local progress = Growth.progress(fish, now)
	local current = FishConfig.Stages[1]
	for _, stage in FishConfig.Stages do
		if progress >= stage.from then
			current = stage
		end
	end
	return current
end

function Growth.isAdult(fish, now: number): boolean
	return Growth.progress(fish, now) >= 1
end

-- Secondes réelles avant l'âge adulte (si le poisson grandit).
function Growth.remaining(fish, now: number): number
	local species = FishConfig.ById[fish.Species]
	return math.max(0, species.growSeconds - Growth.age(fish, now)) / Growth.TimeScale
end

-- Multiplicateur de la mutation (revenu et valeur).
function Growth.multiplier(fish): number
	local mutation = fish.Mutation and Mutations.ById[fish.Mutation]
	return if mutation then mutation.multiplier else 1
end

-- Prix de revente d'un adulte : prix de l'espèce × mutation × poids.
function Growth.value(fish): number
	return math.floor(FishConfig.ById[fish.Species].sellPrice * Growth.multiplier(fish) * (fish.Weight or 1))
end

-- Pièces par seconde à l'instant now. Un poisson rangé ne produit rien.
function Growth.incomeRate(fish, now: number): number
	if not fish.GrowingSince then
		return 0
	end
	return FishConfig.ById[fish.Species].income * Growth.stage(fish, now).income * Growth.multiplier(fish)
end

-- Pièces produites entre t0 et t1, en tenant compte des changements de stade entre les deux.
function Growth.incomeBetween(fish, t0: number, t1: number): number
	if not fish.GrowingSince then
		return 0
	end
	t0 = math.max(t0, fish.GrowingSince)
	if t1 <= t0 then
		return 0
	end
	local species = FishConfig.ById[fish.Species]
	local a0, a1 = Growth.age(fish, t0), Growth.age(fish, t1)
	local stages = FishConfig.Stages
	local total = 0
	for i, stage in stages do
		local from = stage.from * species.growSeconds
		local to = if stages[i + 1] then stages[i + 1].from * species.growSeconds else math.huge
		local overlap = math.min(a1, to) - math.max(a0, from)
		if overlap > 0 then
			total += overlap * stage.income
		end
	end
	-- l'intervalle est mesuré en âge : on le ramène en secondes réelles
	return total * species.income * Growth.multiplier(fish) / Growth.TimeScale
end

-- Horodatage d'éclosion d'un œuf mis à couver à startTime.
function Growth.hatchTime(eggType: string, startTime: number): number
	return startTime + math.ceil(Eggs.ById[eggType].incubateSeconds / Growth.TimeScale)
end

return Growth
