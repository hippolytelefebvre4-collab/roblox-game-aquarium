-- Annonces (section 8.3) : bandeau sur le serveur pour les grosses éclosions,
-- et sur tous les serveurs (MessagingService) pour les Mythiques et Secrets.

local MessagingService = game:GetService("MessagingService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local FishConfig = require(Shared.Config.Fish)
local Mutations = require(Shared.Config.Mutations)
local Rarities = require(Shared.Config.Rarities)
local Social = require(Shared.Config.Social)
local Net = require(Shared.Net)

local AnnounceService = {}

local TOPIC = "Announce"

local function hatchText(playerName: string, speciesId: string, mutationId: string?): string
	local species = FishConfig.ById[speciesId]
	local mutation = mutationId and Mutations.ById[mutationId]
	return string.format("%s a fait éclore %s%s (%s) !", playerName, species.name,
		if mutation then " " .. mutation.name else "", Rarities.ById[species.rarity].name)
end

-- Appelée à chaque éclosion : n'annonce que ce qui est rare.
function AnnounceService.hatch(player: Player, speciesId: string, mutationId: string?)
	local rarity = FishConfig.ById[speciesId].rarity
	if not table.find(Social.AnnounceRarities, rarity) and not table.find(Social.AnnounceMutations, mutationId) then
		return
	end
	local text = hatchText(player.DisplayName, speciesId, mutationId)
	Net.fireAll("Announce", "✨ " .. text, rarity)
	if table.find(Social.GlobalRarities, rarity) then
		task.spawn(pcall, MessagingService.PublishAsync, MessagingService, TOPIC, { text = text, rarity = rarity, job = game.JobId })
	end
end

task.spawn(function()
	pcall(MessagingService.SubscribeAsync, MessagingService, TOPIC, function(message)
		local data = message.Data
		if type(data) == "table" and data.job ~= game.JobId and type(data.text) == "string" then
			Net.fireAll("Announce", "🌍 " .. data.text, data.rarity)
		end
	end)
end)

return AnnounceService
