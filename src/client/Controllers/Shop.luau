-- Boutique d'œufs de la Couveuse : s'ouvre avec le prompt du comptoir. Probabilités affichées pour chaque œuf.

local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Eggs = require(Shared.Config.Eggs)
local FishConfig = require(Shared.Config.Fish)
local Rarities = require(Shared.Config.Rarities)
local Format = require(Shared.Format)
local Growth = require(Shared.Growth)
local Net = require(Shared.Net)
local Weighted = require(Shared.Weighted)
local Hud = require(script.Parent.Hud)
local State = require(script.Parent.State)
local UI = require(script.Parent.UI)

local window = UI.window("Couveuse de Perla", UDim2.fromOffset(560, 440))
local list = UI.make("ScrollingFrame", {
	Position = UDim2.fromOffset(12, 56), Size = UDim2.new(1, -24, 1, -68), BackgroundTransparency = 1,
	CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollBarThickness = 6,
}, window)
UI.make("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, list)

-- Résumé des chances par rareté : « Commun 85 % · Peu commun 15 % »
local function chancesText(egg): string
	local byRarity = {}
	for speciesId, chance in Weighted.chances(egg.weights) do
		local rarity = FishConfig.ById[speciesId].rarity
		byRarity[rarity] = (byRarity[rarity] or 0) + chance
	end
	local parts = {}
	for _, rarity in Rarities.List do
		if byRarity[rarity.id] then
			table.insert(parts, string.format('<font color="#%s">%s %s %%</font>', rarity.color:ToHex(), rarity.name,
				string.format("%.4g", byRarity[rarity.id] * 100)))
		end
	end
	return table.concat(parts, " · ")
end

local buyButtons = {}

for order, egg in Eggs.List do
	if egg.price then
		local row = UI.make("Frame", { Size = UDim2.new(1, -8, 0, 96), BackgroundColor3 = UI.Panel, LayoutOrder = order }, list)
		UI.make("Frame", { Position = UDim2.fromOffset(10, 18), Size = UDim2.fromOffset(46, 60), BackgroundColor3 = egg.color }, row)
		UI.make("TextLabel", {
			Position = UDim2.fromOffset(68, 6), Size = UDim2.new(1, -210, 0, 30), BackgroundTransparency = 1,
			TextXAlignment = Enum.TextXAlignment.Left, TextSize = 24, Text = egg.name,
		}, row)
		UI.make("TextLabel", {
			Position = UDim2.fromOffset(68, 36), Size = UDim2.new(1, -210, 0, 22), BackgroundTransparency = 1,
			TextXAlignment = Enum.TextXAlignment.Left, TextSize = 16, TextColor3 = Color3.fromRGB(200, 225, 245),
			Text = "Éclosion en " .. Format.duration(egg.incubateSeconds / Growth.TimeScale),
		}, row)
		UI.make("TextLabel", {
			Position = UDim2.fromOffset(68, 60), Size = UDim2.new(1, -210, 0, 30), BackgroundTransparency = 1,
			TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, TextSize = 14,
			TextWrapped = true, RichText = true, Text = chancesText(egg),
		}, row)
		buyButtons[egg.id] = UI.button({
			AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0), Size = UDim2.fromOffset(130, 56),
			BackgroundColor3 = UI.Green, TextSize = 22, Text = Hud.thousands(egg.price) .. " 🪙",
		}, row, function()
			UI.feedback(Net.request("BuyEgg", egg.id), egg.name .. " ajouté à ton sac !")
		end)
	end
end

-- Vert = assez de pièces, gris = pas encore (le serveur revérifie de toute façon).
State.watch(function()
	for id, button in buyButtons do
		button.BackgroundColor3 = if State.data.Coins >= Eggs.ById[id].price then UI.Green else UI.Grey
	end
end)

ProximityPromptService.PromptTriggered:Connect(function(prompt)
	if prompt.Name == "ShopPrompt" then
		UI.open(window)
	end
end)

return {}
