-- XP et niveau (section 7.4). Écoute les actions du joueur via ProgressService.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Levels = require(Shared.Config.Levels)
local EventClock = require(Shared.EventClock)
local Net = require(Shared.Net)
local Rewards = require(Shared.Rewards)
local AquariumService = require(script.Parent.AquariumService)
local DataService = require(script.Parent.DataService)
local ProgressService = require(script.Parent.ProgressService)

local LevelService = {}

function LevelService.addXP(player: Player, amount: number)
	local data = DataService.get(player)
	if not data or amount <= 0 then
		return
	end
	local weekend = EventClock.weekend(os.time())
	if weekend and weekend.id == "XP" then
		amount *= 2
	end
	data.XP += math.floor(amount)
	while data.Level < Levels.Max and data.XP >= Levels.xpToNext(data.Level) do
		data.XP -= Levels.xpToNext(data.Level)
		data.Level += 1
		local reward = Levels.reward(data.Level)
		data.Pearls += reward.amount
		Net.fire("LevelUp", player, data.Level, Rewards.describe(reward))
		AquariumService.refreshSign(player)
	end
	DataService.changed(player)
end

ProgressService.listen(function(player, stat, amount, extra)
	local xp = Levels.XP[stat]
	if type(xp) == "table" then
		LevelService.addXP(player, (xp[extra] or 0) * amount)
	elseif xp then
		LevelService.addXP(player, xp * amount)
	end
end)

return LevelService
