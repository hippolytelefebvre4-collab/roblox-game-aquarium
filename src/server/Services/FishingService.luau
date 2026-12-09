-- Pêche. Déroulé :
--   1. Cast()             : le joueur est au bout du ponton et son sac n'est pas plein ; le serveur tire le poisson (selon la canne équipée)
--                           et l'heure de la touche. Le client ne reçoit que le délai et la difficulté, jamais le poisson.
--   2. Reel(jeton, réussi): le serveur vérifie le jeton, la distance au ponton et la durée du mini-jeu
--                           (ni trop rapide pour un humain, ni trop lente), puis ajoute le poisson à l'inventaire.
--                           Un échec fait fuir le poisson.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local Dev = require(Shared.Config.Dev)
local GameConfig = require(Shared.GameConfig)
local Layout = require(Shared.Layout)
local Net = require(Shared.Net)
local Odds = require(Shared.Odds)
local Util = require(Shared.Util)
local DataService = require(script.Parent.DataService)

local FishingService = {}

local Fishing = GameConfig.Fishing
local rng = Random.new()
local sessions = {} -- [Player] = { token, biteAt, species, weight, rarity }
local forced = {} -- [Player] = rareté imposée au prochain lancer (Studio seulement)

local function nearDock(player: Player): boolean
	return Util.near(player, Layout.dockEnd(), Fishing.DockDistance + 6)
end

Net.handle("Cast", function(player)
	local data = DataService.get(player)
	if not data then
		return { ok = false, reason = "Données introuvables." }
	end
	if not nearDock(player) then
		return { ok = false, reason = "Va au bout du ponton pour pêcher !" }
	end
	-- pas de vente automatique : sac plein, pas de lancer (le client propose de vendre ou d'ouvrir l'inventaire)
	if DataService.looseCount(data) >= GameConfig.Economy.InventoryMax then
		return { ok = false, full = true, reason = "Inventaire plein !" }
	end
	local rod = GameConfig.RodsById[data.Rod]
	local studio = RunService:IsStudio()
	local force = if studio then (forced[player] or Dev.ForceRarity) else nil
	forced[player] = nil
	local species, weight = Odds.rollFish(rod, rng, force)
	local game_ = GameConfig.Minigame[species.rarity]
	local delay = rng:NextNumber(Fishing.BiteDelay[1], Fishing.BiteDelay[2]) * rod.speed
	if studio and Dev.FastBite then
		delay = 1
	end
	local session = {
		token = HttpService:GenerateGUID(false),
		biteAt = os.clock() + delay,
		species = species,
		weight = weight,
	}
	sessions[player] = session -- un nouveau lancer annule le précédent
	return {
		ok = true,
		token = session.token,
		biteIn = delay,
		zone = game_.zone,
		speed = game_.speed,
		shots = game_.shots,
		react = game_.react,
	}
end)

Net.handle("Reel", function(player, token, success)
	local session = sessions[player]
	if not session or type(token) ~= "string" or session.token ~= token then
		return { ok = false, reason = "Aucune ligne à l'eau." }
	end
	sessions[player] = nil
	local data = DataService.get(player)
	local game_ = GameConfig.Minigame[session.species.rarity]
	local elapsed = os.clock() - session.biteAt
	if success ~= true then
		return { ok = true, caught = false }
	end
	if elapsed < game_.shots * Fishing.MinShotTime then
		return { ok = false, reason = "Trop rapide !" } -- mini-jeu impossible à finir si vite (ou avant la touche)
	end
	if elapsed > game_.react + game_.shots * Fishing.MaxShotTime + Fishing.Slack or not nearDock(player) then
		return { ok = true, caught = false }
	end
	local fish = { Species = session.species.id, Weight = session.weight }
	local value = Odds.value(fish)
	local oneIn = Odds.speciesOneIn(session.species, GameConfig.RodsById[data.Rod])
	data.Stats.Caught += 1
	data.Stats.BestOneIn = math.max(data.Stats.BestOneIn, math.floor(oneIn))
	-- le sac a été vérifié au lancer ; s'il s'est rempli depuis (poisson retiré de l'aquarium), on garde quand même la prise
	local uid = DataService.newUid()
	data.Inventory[uid] = fish
	DataService.changed(player)
	return {
		ok = true,
		caught = true,
		uid = uid,
		species = fish.Species,
		weight = fish.Weight,
		value = value,
		income = Odds.income(fish),
		oneIn = oneIn,
	}
end)

-- Studio : force la rareté du prochain poisson (Config/Dev et raccourcis Maj+1…6 côté client).
Net.handle("DevForceRarity", function(player, rarity)
	if not RunService:IsStudio() then
		return { ok = false, reason = "Réservé à Studio." }
	end
	if type(rarity) ~= "string" or not GameConfig.RaritiesById[rarity] then
		return { ok = false, reason = "Rareté inconnue." }
	end
	forced[player] = rarity
	return { ok = true }
end)

Players.PlayerRemoving:Connect(function(player)
	sessions[player] = nil
	forced[player] = nil
end)

return FishingService
