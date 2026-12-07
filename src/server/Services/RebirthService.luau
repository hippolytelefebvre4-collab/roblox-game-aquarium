-- Renaissance (section 7.5) : on perd pièces et améliorations, on garde poissons, index, décorations et perles,
-- et on gagne +25 % de revenu permanent (Bonuses.incomeMultiplier).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Economy = require(Shared.Config.Economy)
local Bonuses = require(Shared.Bonuses)
local Growth = require(Shared.Growth)
local Layout = require(Shared.Layout)
local Net = require(Shared.Net)
local Util = require(Shared.Util)
local AquariumService = require(script.Parent.AquariumService)
local DataService = require(script.Parent.DataService)
local ProgressService = require(script.Parent.ProgressService)

local RebirthService = {}

-- Total de pièces gagnées à atteindre pour la prochaine renaissance.
function RebirthService.requirement(data): number
	return Economy.RebirthCost * (data.Rebirths + 1)
end

Net.handle("Rebirth", function(player)
	local data = DataService.get(player)
	if not data then
		return { ok = false, reason = "Patiente un instant." }
	end
	if not Util.near(player, (Layout.zone("PublicAquarium") * CFrame.new(16, 0, 0)).Position, 20) then
		return { ok = false, reason = "Va au Bureau de Renaissance du Grand Aquarium." }
	end
	if data.TotalCoinsEarned < RebirthService.requirement(data) then
		return { ok = false, reason = "Gagne d'abord " .. RebirthService.requirement(data) .. " pièces au total." }
	end
	data.Rebirths += 1
	data.Coins = 0
	data.Aquarium.ChestCoins = 0
	data.Aquarium.Upgrades = {}
	-- La vitesse de croissance retombe sans Filtre : âge acquis figé d'abord.
	local now, speed = os.time(), Bonuses.growthSpeed(data)
	for uid, fish in data.Fish do
		if fish.Location == "Aquarium" and fish.GrowingSince then
			Growth.settle(fish, now)
			fish.Speed = speed
			AquariumService.publishFish(player, uid, fish)
		end
	end
	AquariumService.publishChest(player, 0)
	AquariumService.refreshSign(player)
	DataService.saveNow(player)
	DataService.changed(player)
	ProgressService.add(player, "Rebirth")
	Net.fireAll("Notify", "🌟 " .. player.DisplayName .. " vient de renaître (×" .. data.Rebirths .. ") !", "reward")
	return { ok = true, rebirths = data.Rebirths }
end)

return RebirthService
