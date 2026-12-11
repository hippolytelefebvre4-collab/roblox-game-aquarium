-- Pêche. Déroulé :
--   1. Cast()             : le joueur est au bout du ponton et son sac n'est pas plein ; le serveur tire le poisson (selon la canne équipée)
--                           et l'heure de la touche. Le client ne reçoit que le délai et la difficulté, jamais le poisson.
--   2. Strike(jeton)     : le joueur ferre ; le serveur date le ferrage, qui doit tomber dans la fenêtre de la touche.
--   3. Reel(jeton, réussi): le serveur vérifie le jeton, le ferrage, la distance au ponton et la durée du mini-jeu
--                           (ni trop rapide pour un humain, ni trop lente), puis ajoute le poisson à l'inventaire.
--                           Un échec fait fuir le poisson.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local Dev = require(Shared.Config.Dev)
local Event = require(Shared.Event)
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

-- Lieu de pêche du joueur : "Lake" (ponton), "Lava" (rebord du bassin de lave) ou nil.
local function spotOf(player: Player): string?
	local hrp = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not hrp then
		return nil
	end
	return if Layout.onDock(hrp.Position) then "Lake" elseif Layout.onLava(hrp.Position) then "Lava" else nil
end

Net.handle("Cast", function(player)
	local data = DataService.get(player)
	if not data then
		return { ok = false, reason = "Données introuvables." }
	end
	local spot = spotOf(player)
	if not spot then
		return { ok = false, reason = "Va sur le ponton pour pêcher !" }
	end
	local lava = GameConfig.RodsById[GameConfig.Map.LavaPool.Rod]
	if spot == "Lava" and GameConfig.RodsById[data.Rod].order < lava.order then
		return { ok = false, reason = "Seule une " .. lava.name .. " (ou mieux) résiste à la lave !" }
	end
	-- pas de vente automatique : sac plein, pas de lancer (le client propose de vendre ou d'ouvrir l'inventaire)
	if DataService.looseCount(data) >= GameConfig.Economy.InventoryMax then
		return { ok = false, full = true, reason = "Inventaire plein !" }
	end
	local rod = Event.rod(GameConfig.RodsById[data.Rod]) -- pluie d'étoiles filantes : chance ×2
	local studio = RunService:IsStudio()
	local force = if studio then (forced[player] or Dev.ForceRarity) else nil
	forced[player] = nil
	-- tutoriel (étapes 3 et 4) : rareté garantie, mini-jeu facile, touche rapide
	local tutorial = if GameConfig.Tutorial.Rarity[data.Tutorial] then data.Tutorial else nil
	if tutorial and not force then
		force = GameConfig.Tutorial.Rarity[tutorial]
	end
	local species, weight = Odds.rollFish(rod, rng, force, spot)
	local game_ = if tutorial then GameConfig.Tutorial.Minigame[tutorial] else GameConfig.Minigame[species.rarity]
	local delay = if tutorial then GameConfig.Tutorial.BiteDelay else rng:NextNumber(Fishing.BiteDelay[1], Fishing.BiteDelay[2]) * rod.speed
	if studio and Dev.FastBite then
		delay = 1
	end
	local session = {
		token = HttpService:GenerateGUID(false),
		biteAt = os.clock() + delay,
		species = species,
		weight = weight,
		game = game_,
		tutorial = tutorial,
		rod = rod,
		spot = spot,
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
		drift = game_.drift,
	}
end)

-- Ferrage : le client le signale dès que le joueur tire. Le serveur le date lui-même et refuse un ferrage avant la touche
-- ou après la fenêtre de réaction (un script qui « réussit » sans jamais ferrer ne prend plus rien).
-- shortcut: un script qui imite les temps humains passe encore ; un mini-jeu joué côté client ne se sécurise pas en entier.
Net.handle("Strike", function(player, token)
	local session = sessions[player]
	if not session or type(token) ~= "string" or session.token ~= token or session.struckAt then
		return { ok = false }
	end
	local now = os.clock()
	if now < session.biteAt or now > session.biteAt + session.game.react + Fishing.Slack then
		session.struckAt = -1 -- trop tôt ou trop tard : la prise sera refusée
		return { ok = false }
	end
	session.struckAt = now
	return { ok = true }
end)

Net.handle("Reel", function(player, token, success)
	local session = sessions[player]
	if not session or type(token) ~= "string" or session.token ~= token then
		return { ok = false, reason = "Aucune ligne à l'eau." }
	end
	sessions[player] = nil
	local data = DataService.get(player)
	local game_ = session.game
	local elapsed = os.clock() - session.biteAt
	if success ~= true then
		return { ok = true, caught = false }
	end
	if elapsed < game_.shots * Fishing.MinShotTime then
		return { ok = false, reason = "Trop rapide !" } -- mini-jeu impossible à finir si vite (ou avant la touche)
	end
	if elapsed > game_.react + game_.shots * Fishing.MaxShotTime + Fishing.Slack or spotOf(player) ~= session.spot then
		return { ok = true, caught = false }
	end
	-- ferrage reçu dans la fenêtre, puis mini-jeu d'une durée humaine (le ferrage part en même temps que le mini-jeu démarre)
	local struckAt = session.struckAt
	if not struckAt or struckAt < 0 or os.clock() - struckAt < game_.shots * Fishing.MinShotTime * 0.8 then
		return { ok = true, caught = false }
	end
	local fish = { Species = session.species.id, Weight = session.weight }
	local value = Odds.value(fish)
	local oneIn = Odds.speciesOneIn(session.species, session.rod)
	data.Stats.Caught += 1
	data.Stats.BestOneIn = math.max(data.Stats.BestOneIn, math.floor(oneIn))
	-- le sac a été vérifié au lancer ; s'il s'est rempli depuis (poisson retiré de l'aquarium), on garde quand même la prise
	local uid = DataService.newUid()
	data.Inventory[uid] = fish
	if session.tutorial and data.Tutorial == session.tutorial then
		data.Tutorial += 1 -- 1re prise -> 2e prise garantie -> retour au village
	end
	local discovered = not data.Species[fish.Species]
	data.Species[fish.Species] = true
	DataService.changed(player)
	-- les autres joueurs voient la gerbe et le flash (chacun calcule le point d'eau depuis le personnage du pêcheur)
	Net.fireAll("CatchFx", player, session.species.rarity)
	-- après la séquence de prise : nouvelle espèce pour le pêcheur, annonce des belles prises (Épique et plus) aux autres
	local rarity = GameConfig.RaritiesById[session.species.rarity]
	task.delay(GameConfig.revealLength(rarity.id) + 0.5, function()
		if discovered and player.Parent then
			Net.notify(player, string.format("Nouvelle espèce : %s ! (%d / %d)", session.species.name, Util.count(data.Species), #GameConfig.Fish), "success")
		end
		if rarity.order >= GameConfig.RaritiesById.Epic.order then
			for _, other in Players:GetPlayers() do
				if other ~= player then
					Net.notify(other, string.format("%s a pêché un poisson %s : %s !", player.DisplayName, rarity.name, session.species.name), "reward")
				end
			end
		end
	end)
	return {
		ok = true,
		caught = true,
		uid = uid,
		species = fish.Species,
		weight = fish.Weight,
		value = value,
		-- ce que le poisson rapporterait une fois placé (multiplicateur du niveau d'aquarium compris)
		income = Odds.income(fish) * (GameConfig.Aquarium.Levels[data.Aquarium.Level] or GameConfig.Aquarium.Levels[1]).income,
		oneIn = oneIn,
	}
end)

-- Tutoriel : action "next" (étape from terminée côté client) ou "skip" (passer). Les étapes de pêche n'avancent
-- qu'à la prise (Reel), et l'achat de la 2e canne est vérifié ici.
Net.handle("Tutorial", function(player, action, from)
	local data = DataService.get(player)
	if not data then
		return { ok = false, reason = "Données introuvables." }
	end
	local T = GameConfig.Tutorial
	if action == "skip" then
		data.Tutorial = T.Done
	elseif action == "next" and type(from) == "number" and from == data.Tutorial and T.ClientSteps[from] then
		if from == 6 and Util.count(data.Rods) < 2 then
			return { ok = false, reason = "Achète d'abord une nouvelle canne." }
		end
		data.Tutorial += 1
	else
		return { ok = false, reason = "Étape invalide." }
	end
	DataService.changed(player)
	return { ok = true, step = data.Tutorial }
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
