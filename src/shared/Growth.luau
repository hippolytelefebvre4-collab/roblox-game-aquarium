-- Croissance et revenu des poissons, calculés à partir d'horodatages (os.time()). Aucune boucle par poisson.
-- Partagé : le serveur décide, le client affiche avec exactement les mêmes formules.
--
-- Un poisson stocke { Species, Grown, GrowingSince, Speed?, FeedFrom?, FeedUntil? } :
--   Grown        = secondes de croissance déjà acquises
--   GrowingSince = horodatage depuis lequel il grandit (dans l'aquarium), nil s'il est rangé (inventaire)
--   Speed        = vitesse depuis GrowingSince (filtre) ; FeedFrom/FeedUntil = fenêtre de nourrissage (×2)
-- Quand la vitesse change, le serveur « fige » l'âge acquis (Growth.settle) puis repart de maintenant.

local RunService = game:GetService("RunService")

local Config = script.Parent.Config
local Dev = require(Config.Dev)
local Eggs = require(Config.Eggs)
local FishConfig = require(Config.Fish)
local Mutations = require(Config.Mutations)
local Upgrades = require(Config.Upgrades)

local Growth = {}

-- Accélérateur de test : seulement dans Studio.
Growth.TimeScale = if RunService:IsStudio() then Dev.TimeScale else 1

-- Secondes de croissance acquises à l'instant now.
function Growth.age(fish, now: number): number
	local age = fish.Grown
	local since = fish.GrowingSince
	if since and now > since then
		local seconds = now - since
		-- nourrissage : le temps passé dans la fenêtre compte double
		if fish.FeedUntil then
			local overlap = math.min(now, fish.FeedUntil) - math.max(since, fish.FeedFrom)
			if overlap > 0 then
				seconds += overlap * (Upgrades.Feed.multiplier - 1)
			end
		end
		age += seconds * Growth.TimeScale * (fish.Speed or 1)
	end
	return age
end

-- Fige l'âge acquis : à appeler avant de changer Speed ou la fenêtre de nourrissage.
function Growth.settle(fish, now: number)
	fish.Grown = Growth.age(fish, now)
	fish.GrowingSince = now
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

-- Secondes réelles avant l'âge adulte (si le poisson grandit), à la vitesse actuelle.
function Growth.remaining(fish, now: number): number
	local species = FishConfig.ById[fish.Species]
	local fed = fish.FeedUntil and now < fish.FeedUntil
	local speed = Growth.TimeScale * (fish.Speed or 1) * (if fed then Upgrades.Feed.multiplier else 1)
	return math.max(0, species.growSeconds - Growth.age(fish, now)) / speed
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
	-- l'intervalle est mesuré en âge : on le ramène en secondes réelles (vitesse moyenne sur l'intervalle)
	return total * species.income * Growth.multiplier(fish) * (t1 - t0) / (a1 - a0)
end

-- Horodatage d'éclosion d'un œuf mis à couver à startTime (speed = couveuse chauffante).
function Growth.hatchTime(eggType: string, startTime: number, speed: number?): number
	return startTime + math.ceil(Eggs.ById[eggType].incubateSeconds / (Growth.TimeScale * (speed or 1)))
end

return Growth
