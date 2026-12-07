-- Roue du Phare (section 5.4) : le serveur tire la case et donne la récompense tout de suite ;
-- le client joue seulement l'animation jusqu'à la case reçue.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Wheel = require(Shared.Config.Wheel)
local Layout = require(Shared.Layout)
local Net = require(Shared.Net)
local Util = require(Shared.Util)
local Weighted = require(Shared.Weighted)
local DataService = require(script.Parent.DataService)
local ProgressService = require(script.Parent.ProgressService)
local RewardService = require(script.Parent.RewardService)

local rng = Random.new()

local weights = {}
for index, segment in Wheel.Segments do
	weights[tostring(index)] = segment.weight
end

Net.handle("SpinWheel", function(player)
	local data = DataService.get(player)
	if not data then
		return { ok = false, reason = "Patiente un instant." }
	end
	if not Util.near(player, Layout.zone("Lighthouse").Position, Wheel.Distance) then
		return { ok = false, reason = "Va à la Roue, au pied du Phare." }
	end
	local today = Util.day(os.time())
	if data.Daily.WheelFreeDay ~= today then
		data.Daily.WheelFreeDay = today
	elseif data.Daily.ExtraSpins > 0 then
		data.Daily.ExtraSpins -= 1
	else
		return { ok = false, reason = "Plus de tour aujourd'hui : reviens demain !" }
	end
	data.Stats.Spins += 1
	ProgressService.add(player, "Spin")
	local index = tonumber(Weighted.pick(weights, rng))
	local text = RewardService.grant(player, Wheel.Segments[index].reward, "Wheel")
	return { ok = true, index = index, text = text }
end)

return {}
