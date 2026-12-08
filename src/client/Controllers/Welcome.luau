-- Écran « Pendant ton absence… » (section 7.3) : ce qui a éclos, grandi et été gagné.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local FishConfig = require(Shared.Config.Fish)
local Format = require(Shared.Format)
local Net = require(Shared.Net)
local Hud = require(script.Parent.Hud)
local UI = require(script.Parent.UI)

local window = UI.window("Pendant ton absence…", UDim2.fromOffset(460, 330))
local body = UI.make("TextLabel", {
	Position = UDim2.fromOffset(16, 60), Size = UDim2.new(1, -32, 1, -140), BackgroundTransparency = 1,
	TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, TextSize = 20,
	TextWrapped = true, RichText = true,
}, window)
UI.button({
	AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -14), Size = UDim2.fromOffset(200, 56),
	BackgroundColor3 = UI.Green, TextSize = 24, Text = "Super !",
}, window, function()
	UI.close(window)
end)

local function plural(n: number, word: string): string
	return n .. " " .. word .. (if n > 1 then "s" else "")
end

Net.on("Welcome", function(summary)
	local lines = { "Tu es parti " .. Format.duration(summary.Away) .. "." }
	if #summary.Hatched > 0 then
		local names = {}
		for _, id in summary.Hatched do
			table.insert(names, FishConfig.ById[id].name)
		end
		table.insert(lines, "🥚 " .. plural(#summary.Hatched, "œuf") .. " éclos : " .. table.concat(names, ", "))
	end
	if summary.Grown > 0 then
		table.insert(lines, "🐟 " .. plural(summary.Grown, "poisson") .. (if summary.Grown > 1 then " sont devenus adultes" else " est devenu adulte"))
	end
	if summary.Coins > 0 then
		table.insert(lines, "💰 " .. Hud.thousands(summary.Coins) .. " pièces t'attendent dans ton coffre")
	end
	body.Text = table.concat(lines, "<br/><br/>")
	UI.open(window)
end)

return {}
