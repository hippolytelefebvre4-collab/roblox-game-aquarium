-- Paliers de l'Index : le joueur réclame la récompense d'un palier atteint, une seule fois.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local FishConfig = require(Shared.Config.Fish)
local IndexConfig = require(Shared.Config.Index)
local IndexProgress = require(Shared.IndexProgress)
local Net = require(Shared.Net)
local DataService = require(script.Parent.DataService)
local ProgressService = require(script.Parent.ProgressService)
local RewardService = require(script.Parent.RewardService)

Net.handle("ClaimIndex", function(player, group, milestone)
	local data = DataService.get(player)
	if not data or type(group) ~= "string" or not table.find(IndexConfig.Milestones, milestone) then
		return { ok = false, reason = "Palier inconnu." }
	end
	if group ~= "All" and not table.find(FishConfig.Habitats, group) then
		return { ok = false, reason = "Habitat inconnu." }
	end
	local key = group .. ":" .. milestone
	if data.IndexClaims[key] then
		return { ok = false, reason = "Déjà réclamé." }
	end
	if IndexProgress.percent(data.Index, group) < milestone then
		return { ok = false, reason = "Palier pas encore atteint." }
	end
	data.IndexClaims[key] = true
	ProgressService.add(player, "IndexClaim")
	local rewards = if group == "All" then IndexConfig.All[milestone] else IndexConfig.Habitat[milestone]
	return { ok = true, text = RewardService.grantAll(player, rewards, "Index") }
end)

return {}
