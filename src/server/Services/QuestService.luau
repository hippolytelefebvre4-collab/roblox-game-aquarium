-- Quêtes (section 5.7) : quotidiennes, hebdomadaires, histoire (tutoriel) et succès.
-- Écoute ProgressService ; les récompenses se réclament au Tableau des Quêtes (ou par le bouton 📜).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Quests = require(Shared.Config.Quests)
local Layout = require(Shared.Layout)
local Net = require(Shared.Net)
local Util = require(Shared.Util)
local ClockService = require(script.Parent.ClockService)
local DataService = require(script.Parent.DataService)
local ProgressService = require(script.Parent.ProgressService)
local RewardService = require(script.Parent.RewardService)
local ShopService = require(script.Parent.ShopService)

local QuestService = {}

-- Tire count quêtes différentes de pool, même tirage pour tous (graine = numéro du jour ou de la semaine).
local function pick(pool, count: number, seed: number)
	local ids = {}
	for _, quest in pool do
		table.insert(ids, quest.id)
	end
	local rng = Random.new(seed)
	local chosen = {}
	for _ = 1, math.min(count, #ids) do
		local id = table.remove(ids, rng:NextInteger(1, #ids))
		table.insert(chosen, { Id = id, Progress = 0, Claimed = false })
	end
	return chosen
end

-- Renouvelle les quêtes du jour et de la semaine si besoin (minuit UTC / lundi UTC).
function QuestService.refresh(data, now: number): boolean
	local q = data.Quests
	local day = Util.day(now)
	local week = (day + 3) // 7 -- le 1er janvier 1970 était un jeudi : les semaines commencent le lundi
	local changed = false
	if q.Day ~= day then
		q.Day = day
		q.Daily = pick(Quests.Daily, Quests.DailyCount, day)
		changed = true
	end
	if q.Week ~= week then
		q.Week = week
		q.Weekly = pick(Quests.Weekly, Quests.WeeklyCount, week * 7919)
		changed = true
	end
	return changed
end

local function matches(quest, stat: string, extra): boolean
	return quest.stat == stat and (quest.extra == nil or quest.extra == extra)
end

ProgressService.listen(function(player, stat, amount, extra)
	local data = DataService.get(player)
	if not data then
		return
	end
	QuestService.refresh(data, os.time())
	local q = data.Quests
	for _, entry in q.Daily do
		local quest = Quests.ById[entry.Id]
		if quest and matches(quest, stat, extra) then
			entry.Progress = math.min(quest.goal, entry.Progress + amount)
		end
	end
	for _, entry in q.Weekly do
		local quest = Quests.ById[entry.Id]
		if quest and matches(quest, stat, extra) then
			entry.Progress = math.min(quest.goal, entry.Progress + amount)
		end
	end
	local step = Quests.Story[q.Story]
	if step and matches(step, stat, extra) then
		q.StoryProgress = math.min(step.goal, q.StoryProgress + amount)
	end
	DataService.changed(player)
end)

-- Étapes « Va à… » : vérifiées chaque seconde, seulement pour l'étape en cours.
ClockService.onTick(function(player, data, now)
	local q = data.Quests
	local step = Quests.Story[q.Story]
	if step and step.stat == "Visit" and q.StoryProgress < step.goal
		and Util.near(player, Layout.zone(step.extra).Position, Quests.VisitRadius) then
		ProgressService.add(player, "Visit", 1, step.extra)
	end
	if QuestService.refresh(data, now) then
		DataService.changed(player)
	end
end)

-- Nouveau joueur : œuf de bienvenue (éclosion accélérée, voir EggService).
function QuestService.onLoaded(player: Player, data)
	QuestService.refresh(data, os.time())
	if data.Quests.Story == 1 and data.Stats.Hatched == 0 and next(data.Eggs) == nil and next(data.Incubators) == nil then
		ShopService.giveEgg(player, Quests.StarterEgg, "Starter", true)
	end
end

local function claim(player: Player, rewards, source: string)
	local text = RewardService.grantAll(player, rewards, source)
	DataService.changed(player)
	ProgressService.add(player, "Quest")
	return { ok = true, text = text }
end

-- kind = "Daily" | "Weekly" (key = 1..3) | "Story" | "Achievement" (key = id)
Net.handle("ClaimQuest", function(player, kind, key)
	local data = DataService.get(player)
	if not data then
		return { ok = false, reason = "Patiente un instant." }
	end
	local q = data.Quests
	QuestService.refresh(data, os.time())
	if kind == "Daily" or kind == "Weekly" then
		local entry = type(key) == "number" and q[kind][key]
		local quest = entry and Quests.ById[entry.Id]
		if not quest or entry.Claimed or entry.Progress < quest.goal then
			return { ok = false, reason = "Quête pas encore terminée." }
		end
		entry.Claimed = true
		return claim(player, quest.rewards, "Quest")
	elseif kind == "Story" then
		local step = Quests.Story[q.Story]
		if not step or q.StoryProgress < step.goal then
			return { ok = false, reason = "Étape pas encore terminée." }
		end
		ProgressService.add(player, "StoryStep", q.Story, step.text) -- entonnoir du tutoriel (AnalyticsService)
		q.Story += 1
		q.StoryProgress = 0
		return claim(player, step.rewards, "Story")
	elseif kind == "Achievement" then
		local achievement = type(key) == "string" and Quests.AchievementById[key]
		if not achievement or q.Achievements[key] or Quests.achievementValue(data, achievement) < achievement.goal then
			return { ok = false, reason = "Succès pas encore obtenu." }
		end
		q.Achievements[key] = true
		return claim(player, achievement.rewards, "Achievement")
	end
	return { ok = false, reason = "Quête inconnue." }
end)

return QuestService
