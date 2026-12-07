-- Couveuses : poser un œuf, éclosion à l'heure prévue (même hors ligne), tirage de l'espèce côté serveur.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local AquariumConfig = require(Shared.Config.Aquarium)
local Eggs = require(Shared.Config.Eggs)
local FishConfig = require(Shared.Config.Fish)
local Quests = require(Shared.Config.Quests)
local Bonuses = require(Shared.Bonuses)
local Growth = require(Shared.Growth)
local Layout = require(Shared.Layout)
local Net = require(Shared.Net)
local Util = require(Shared.Util)
local Weighted = require(Shared.Weighted)
local AnnounceService = require(script.Parent.AnnounceService)
local AquariumService = require(script.Parent.AquariumService)
local ClockService = require(script.Parent.ClockService)
local DataService = require(script.Parent.DataService)
local ProgressService = require(script.Parent.ProgressService)
local FishService = require(script.Parent.FishService)

local EggService = {}

local rng = Random.new() -- aléatoire uniquement côté serveur

Net.handle("PlaceEgg", function(player, slot, eggUid)
	local data = DataService.get(player)
	local plot = AquariumService.get(player)
	if not data or not plot then
		return { ok = false, reason = "Tu n'as pas de parcelle." }
	end
	if type(slot) ~= "number" or slot % 1 ~= 0 or slot < 1 or slot > AquariumService.incubatorCount(data) then
		return { ok = false, reason = "Couveuse indisponible." }
	end
	local key = tostring(slot)
	if data.Incubators[key] then
		return { ok = false, reason = "Cette couveuse est déjà occupée." }
	end
	local egg = type(eggUid) == "string" and data.Eggs[eggUid]
	if not egg then
		return { ok = false, reason = "Œuf introuvable." }
	end
	if not Util.near(player, Layout.incubator(plot.index, slot).Position, AquariumConfig.InteractDistance) then
		return { ok = false, reason = "Approche-toi de la couveuse." }
	end
	data.Eggs[eggUid] = nil
	local now = os.time()
	local hatchTime = if egg.Source == "Starter" then now + Quests.StarterHatchSeconds else Growth.hatchTime(egg.EggType, now, Bonuses.incubateSpeed(data))
	local incubator = { EggType = egg.EggType, Species = egg.Species, Bonus = egg.Bonus, StartTime = now, HatchTime = hatchTime }
	data.Incubators[key] = incubator
	AquariumService.publishIncubator(player, key, incubator)
	DataService.changed(player)
	ProgressService.add(player, "PlaceEgg")
	return { ok = true }
end)

-- Fait éclore l'œuf de la couveuse key. Renvoie l'espèce obtenue, ou nil s'il n'y a plus de place nulle part
-- (l'œuf attend alors dans la couveuse, rien n'est perdu).
local function hatch(player: Player, data, key: string, silent: boolean)
	local incubator = data.Incubators[key]
	local location = FishService.freeLocation(data)
	if not location then
		if not incubator.Waiting then
			incubator.Waiting = true
			Net.notify(player, "Aquarium et inventaire pleins : un œuf attend dans sa couveuse.", "warning")
		end
		return nil
	end
	local speciesId = incubator.Species or Weighted.pick(Eggs.ById[incubator.EggType].weights, rng)
	-- Œuf de reproduction : chance d'hériter de la mutation des parents (sinon tirage normal).
	local traits = nil
	local bonus = incubator.Bonus
	if bonus and rng:NextNumber() < bonus.Chance then
		local _, weight = FishService.rollTraits(incubator.HatchTime, 1)
		traits = { Mutation = bonus.Mutation, Weight = weight }
	end
	local uid, isNew = FishService.add(player, speciesId, location, incubator.HatchTime, nil, traits)
	data.Incubators[key] = nil
	data.Stats.Hatched += 1
	AquariumService.publishIncubator(player, key, nil)
	DataService.changed(player)
	local rarity = FishConfig.ById[speciesId].rarity
	if table.find({ "Legendary", "Mythic", "Secret" }, rarity) then
		data.Stats.Legendary += 1
	end
	ProgressService.add(player, "Hatch", 1, rarity)
	AnnounceService.hatch(player, speciesId, data.Fish[uid].Mutation)
	if not silent then
		Net.fire("Hatched", player, {
			Species = speciesId, Slot = tonumber(key), IsNew = isNew, Location = location, Mutation = data.Fish[uid].Mutation,
		})
	end
	return speciesId
end

local function hatchReady(player: Player, data, now: number, silent: boolean)
	local hatched = {}
	for key, incubator in data.Incubators do
		if now >= incubator.HatchTime then
			local speciesId = hatch(player, data, key, silent)
			if speciesId then
				table.insert(hatched, speciesId)
			end
		end
	end
	return hatched
end

-- À l'arrivée : affiche les couveuses et fait éclore les œufs prêts pendant l'absence.
-- Renvoie la liste des espèces écloses (pour l'écran « Pendant ton absence… »).
function EggService.catchUp(player: Player, data): { string }
	for key, incubator in data.Incubators do
		incubator.Waiting = nil
		AquariumService.publishIncubator(player, key, incubator)
	end
	return hatchReady(player, data, os.time(), true)
end

ClockService.onTick(function(player, data, now)
	hatchReady(player, data, now, false)
end)

return EggService
