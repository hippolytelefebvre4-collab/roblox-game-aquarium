-- Améliorations de l'aquarium (section 6.2) et nourrissage (section 6.4).
-- Acheter une amélioration n'implique aucun objet du monde : possible depuis le menu, n'importe où.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local AquariumConfig = require(Shared.Config.Aquarium)
local Upgrades = require(Shared.Config.Upgrades)
local Bonuses = require(Shared.Bonuses)
local Growth = require(Shared.Growth)
local Layout = require(Shared.Layout)
local Net = require(Shared.Net)
local Util = require(Shared.Util)
local AquariumService = require(script.Parent.AquariumService)
local DataService = require(script.Parent.DataService)
local ProgressService = require(script.Parent.ProgressService)

local UpgradeService = {}

-- Applique un nouveau réglage de croissance à tous les poissons de l'aquarium (âge acquis figé d'abord).
function UpgradeService.regrow(player: Player, data, now: number, change)
	for uid, fish in data.Fish do
		if fish.Location == "Aquarium" and fish.GrowingSince then
			Growth.settle(fish, now)
			change(fish)
			AquariumService.publishFish(player, uid, fish)
		end
	end
end

Net.handle("BuyUpgrade", function(player, id)
	local data = DataService.get(player)
	local upgrade = type(id) == "string" and Upgrades.ById[id]
	if not data or not upgrade then
		return { ok = false, reason = "Amélioration inconnue." }
	end
	local level = Bonuses.level(data, id)
	if level >= upgrade.max then
		return { ok = false, reason = "Déjà au niveau maximum." }
	end
	if data.Level < upgrade.level then
		return { ok = false, reason = "Débloqué au niveau " .. upgrade.level .. "." }
	end
	if not DataService.spendCoins(player, Upgrades.price(upgrade, level)) then
		return { ok = false, reason = "Pas assez de pièces." }
	end
	data.Aquarium.Upgrades[id] = level + 1
	if id == "Filter" then
		local speed = Bonuses.growthSpeed(data)
		UpgradeService.regrow(player, data, os.time(), function(fish)
			fish.Speed = speed
		end)
	end
	AquariumService.refreshSign(player)
	ProgressService.add(player, "Upgrade")
	return { ok = true }
end)

Net.handle("FeedAll", function(player)
	local data = DataService.get(player)
	local plot = AquariumService.get(player)
	if not data or not plot then
		return { ok = false, reason = "Tu n'as pas de parcelle." }
	end
	if not Util.near(player, Layout.tank(plot.index).Position, AquariumConfig.InteractDistance * 1.5) then
		return { ok = false, reason = "Approche-toi de ton bassin." }
	end
	local now = os.time()
	local ready = (data.Aquarium.FedAt or 0) + Upgrades.Feed.cooldown
	if now < ready then
		return { ok = false, reason = "Ils n'ont plus faim. Reviens dans " .. math.ceil((ready - now) / 60) .. " min." }
	end
	data.Aquarium.FedAt = now
	UpgradeService.regrow(player, data, now, function(fish)
		fish.FeedFrom, fish.FeedUntil = now, now + Upgrades.Feed.seconds
	end)
	DataService.changed(player)
	ProgressService.add(player, "Feed")
	return { ok = true }
end)

return UpgradeService
