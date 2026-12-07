-- Format commun des récompenses (pêche, bassins, roue, calendrier, codes, quêtes...) et leur texte d'affichage.
--   { kind = "Coins", amount = 500 }        { kind = "Pearls", amount = 5 }     { kind = "Shells", amount = 3 }
--   { kind = "Egg", id = "ReefEgg", count = 1 }                                   { kind = "Fish", species = "Guppy" }
--   { kind = "Spins", amount = 1 }          { kind = "Key", amount = 1 }
--   { kind = "Decoration", id = "Coral" }  { kind = "XP", amount = 50 }
--   { kind = "LuckBoost", seconds = 600 }   { kind = "GrowthBoost", seconds = 600 } (avance la croissance de l'aquarium)
-- Le serveur les donne avec RewardService.grant ; le client les décrit avec Rewards.describe.

local Config = script.Parent.Config
local Eggs = require(Config.Eggs)
local Decorations = require(Config.Decorations)
local FishConfig = require(Config.Fish)

local Rewards = {}

local function thousands(n: number): string
	local s = tostring(math.floor(n))
	return (s:reverse():gsub("(%d%d%d)", "%1 "):reverse():gsub("^ ", ""))
end

function Rewards.describe(reward): string
	local kind = reward.kind
	if kind == "Coins" then
		return thousands(reward.amount) .. " 🪙"
	elseif kind == "Pearls" then
		return reward.amount .. " ⚪ perle" .. (if reward.amount > 1 then "s" else "")
	elseif kind == "Shells" then
		return reward.amount .. " 🐚 coquillage" .. (if reward.amount > 1 then "s" else "")
	elseif kind == "Egg" then
		local count = reward.count or 1
		return (if count > 1 then count .. " × " else "") .. Eggs.ById[reward.id].name
	elseif kind == "Fish" then
		return FishConfig.ById[reward.species].name
	elseif kind == "Spins" then
		return reward.amount .. " tour" .. (if reward.amount > 1 then "s" else "") .. " de roue"
	elseif kind == "Key" then
		return reward.amount .. " clé" .. (if reward.amount > 1 then "s" else "") .. " du capitaine"
	elseif kind == "Decoration" then
		return "Décoration : " .. Decorations.ById[reward.id].name
	elseif kind == "XP" then
		return reward.amount .. " XP"
	elseif kind == "LuckBoost" then
		return "Chance ×2 pendant " .. reward.seconds // 60 .. " min"
	elseif kind == "GrowthBoost" then
		return "Croissance +" .. reward.seconds // 60 .. " min"
	end
	return "?"
end

function Rewards.describeAll(list): string
	local parts = {}
	for _, reward in list do
		table.insert(parts, Rewards.describe(reward))
	end
	return table.concat(parts, " + ")
end

return Rewards
