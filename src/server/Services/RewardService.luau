-- Donne une récompense (format de Shared/Rewards) : un seul endroit pour toutes les sources
-- (pêche, bassins, roue, calendrier, temps de jeu, codes, et plus tard quêtes, épave, événements).
-- Une récompense n'est jamais perdue : sac d'œufs ou inventaire pleins sont dépassés plutôt que vidés.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local FishConfig = require(Shared.Config.Fish)
local Growth = require(Shared.Growth)
local Rewards = require(Shared.Rewards)
local AnalyticsService = require(script.Parent.AnalyticsService)
local AquariumService = require(script.Parent.AquariumService)
local DataService = require(script.Parent.DataService)
local LevelService = require(script.Parent.LevelService)
local FishService = require(script.Parent.FishService)
local ShopService = require(script.Parent.ShopService)

local RewardService = {}

-- Donne reward et renvoie son texte. source sert aux statistiques et au suivi des œufs.
function RewardService.grant(player: Player, reward, source: string): string
	local data = DataService.get(player)
	if not data then
		return ""
	end
	local kind = reward.kind
	if kind == "Coins" then
		DataService.addCoins(player, reward.amount)
	elseif kind == "Pearls" then
		data.Pearls += reward.amount
		AnalyticsService.economy(player, "Source", "Pearls", reward.amount, data.Pearls, "Gameplay", source)
	elseif kind == "Shells" then
		data.Shells += reward.amount
		AnalyticsService.economy(player, "Source", "Shells", reward.amount, data.Shells, "Gameplay", source)
	elseif kind == "Egg" then
		for _ = 1, reward.count or 1 do
			ShopService.giveEgg(player, reward.id, source, true)
		end
	elseif kind == "Fish" then
		-- poisson sauvage : déjà juvénile (section 5.2)
		local species = FishConfig.ById[reward.species]
		local grown = FishConfig.Stages[2].from * species.growSeconds
		local location = FishService.freeLocation(data) or "Inventory"
		FishService.add(player, reward.species, location, os.time(), grown)
	elseif kind == "Spins" then
		data.Daily.ExtraSpins += reward.amount
	elseif kind == "Decoration" then
		data.DecorationsOwned[reward.id] = (data.DecorationsOwned[reward.id] or 0) + 1
	elseif kind == "XP" then
		LevelService.addXP(player, reward.amount)
	elseif kind == "Key" then
		data.Wreck.Keys += reward.amount
	elseif kind == "LuckBoost" then
		local now = os.time()
		data.Boosts.LuckUntil = math.max(data.Boosts.LuckUntil, now) + reward.seconds
	elseif kind == "GrowthBoost" then
		-- tous les poissons de l'aquarium gagnent ce temps de croissance d'un coup
		for uid, fish in data.Fish do
			if fish.GrowingSince then
				fish.Grown += reward.seconds * Growth.TimeScale
				AquariumService.publishFish(player, uid, fish)
			end
		end
	else
		warn("[RewardService] récompense inconnue : " .. tostring(kind))
		return ""
	end
	DataService.changed(player)
	return Rewards.describe(reward)
end

function RewardService.grantAll(player: Player, list, source: string): string
	for _, reward in list do
		RewardService.grant(player, reward, source)
	end
	return Rewards.describeAll(list)
end

return RewardService
