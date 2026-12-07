-- Suivi (section 13) via l'AnalyticsService de Roblox : entonnoir du tutoriel, économie, événements de jeu.
-- Ne dépend que de ProgressService : les autres services peuvent l'appeler sans boucle de require.

local Roblox = game:GetService("AnalyticsService")

local ProgressService = require(script.Parent.ProgressService)

local AnalyticsService = {}

local FIELD = Enum.AnalyticsCustomFieldKeys.CustomField01.Name

-- Une erreur d'analytics ne doit jamais casser le jeu.
local function safe(fn, ...)
	local ok, err = pcall(fn, Roblox, ...)
	if not ok then
		warn("[Analytics]", err)
	end
end

-- flow = "Source" | "Sink" ; currency = "Coins" | "Pearls" | "Shells" ; kind = Gameplay, Shop, IAP...
function AnalyticsService.economy(player: Player, flow: string, currency: string, amount: number, balance: number, kind: string, sku: string?)
	if amount <= 0 then
		return
	end
	safe(Roblox.LogEconomyEvent, player, Enum.AnalyticsEconomyFlowType[flow], currency, math.floor(amount), math.floor(balance),
		Enum.AnalyticsEconomyTransactionType[kind].Name, sku)
end

function AnalyticsService.funnel(player: Player, step: number, name: string)
	safe(Roblox.LogOnboardingFunnelStepEvent, player, step, name)
end

-- Événements de jeu suivis (avec un champ de détail, ex. la rareté).
local TRACKED = { Hatch = true, Fish = true, Dive = true, DiveChest = true, Trade = true, Spin = true, Breed = true, Rebirth = true, EventPick = true }

ProgressService.listen(function(player, stat, amount, extra)
	if stat == "StoryStep" then
		AnalyticsService.funnel(player, amount, tostring(extra))
	elseif TRACKED[stat] then
		safe(Roblox.LogCustomEvent, player, stat, amount, if extra then { [FIELD] = tostring(extra) } else nil)
	end
end)

return AnalyticsService
