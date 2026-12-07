-- Calendrier des Marées (série de 7 jours) et cadeaux de temps de jeu.
-- Jours comptés en UTC à partir de os.time() : impossible à avancer côté client.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Daily = require(Shared.Config.Daily)
local Net = require(Shared.Net)
local Util = require(Shared.Util)
local DataService = require(script.Parent.DataService)
local ProgressService = require(script.Parent.ProgressService)
local RewardService = require(script.Parent.RewardService)

local DailyService = {}

-- Jour de série qu'on obtiendrait en réclamant aujourd'hui (1 si la série est cassée).
function DailyService.nextStreak(data, today: number): number
	if data.Daily.LastClaimDay == today - 1 then
		return data.Daily.Streak + 1
	end
	return 1
end

Net.handle("ClaimDaily", function(player)
	local data = DataService.get(player)
	if not data then
		return { ok = false, reason = "Patiente un instant." }
	end
	local today = Util.day(os.time())
	if data.Daily.LastClaimDay == today then
		return { ok = false, reason = "Déjà réclamé aujourd'hui. Reviens demain !" }
	end
	local streak = DailyService.nextStreak(data, today)
	data.Daily.Streak = streak
	data.Daily.LastClaimDay = today
	local rewards = table.clone(Daily.Calendar[(streak - 1) % #Daily.Calendar + 1])
	for _, reward in Daily.Streaks[streak] or {} do
		table.insert(rewards, reward)
	end
	local text = RewardService.grantAll(player, rewards, "Daily")
	DataService.saveNow(player)
	ProgressService.add(player, "DailyClaim")
	return { ok = true, text = text, streak = streak }
end)

---------------------------------------------------------------- Temps de jeu

-- Début de session et nombre de cadeaux pris : attributs du joueur (lus par le client pour l'affichage).
Players.PlayerAdded:Connect(function(player)
	player:SetAttribute("SessionStart", os.time())
	player:SetAttribute("PlaytimeClaimed", 0)
end)

Net.handle("ClaimPlaytime", function(player)
	local claimed = player:GetAttribute("PlaytimeClaimed") or 0
	local gift = Daily.PlayTime[claimed + 1]
	if not gift or not DataService.get(player) then
		return { ok = false, reason = "Tous les cadeaux de la session sont pris !" }
	end
	if os.time() - player:GetAttribute("SessionStart") < gift.seconds then
		return { ok = false, reason = "Ce cadeau n'est pas encore prêt." }
	end
	player:SetAttribute("PlaytimeClaimed", claimed + 1)
	return { ok = true, text = RewardService.grantAll(player, gift.rewards, "PlayTime") }
end)

return DailyService
