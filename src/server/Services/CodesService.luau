-- Codes promotionnels : une fois par joueur, avec date de fin éventuelle.
-- Le texte saisi n'est jamais affiché aux autres joueurs (pas besoin de filtrage TextService).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Codes = require(Shared.Config.Codes)
local Net = require(Shared.Net)
local DataService = require(script.Parent.DataService)
local RewardService = require(script.Parent.RewardService)

Net.handle("RedeemCode", function(player, text)
	local data = DataService.get(player)
	if not data or type(text) ~= "string" or #text > 32 then
		return { ok = false, reason = "Code invalide." }
	end
	local code = text:upper():gsub("%s", "")
	local entry = Codes[code]
	if not entry then
		return { ok = false, reason = "Ce code n'existe pas." }
	end
	if entry.expires and os.time() > entry.expires then
		return { ok = false, reason = "Ce code a expiré." }
	end
	if data.Codes[code] then
		return { ok = false, reason = "Tu as déjà utilisé ce code." }
	end
	data.Codes[code] = os.time()
	return { ok = true, text = RewardService.grantAll(player, entry.rewards, "Code") }
end)

return {}
