-- Boutique d'œufs de la Couveuse : stock du réassort en cours, compte à rebours, œuf vedette du jour.
-- Probabilités affichées pour chaque œuf. Le compte à rebours du réassort est aussi visible dans le HUD
-- et sur l'horloge au-dessus du comptoir.

local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Eggs = require(Shared.Config.Eggs)
local FishConfig = require(Shared.Config.Fish)
local Rarities = require(Shared.Config.Rarities)
local Format = require(Shared.Format)
local Growth = require(Shared.Growth)
local Net = require(Shared.Net)
local Util = require(Shared.Util)
local Weighted = require(Shared.Weighted)
local Hud = require(script.Parent.Hud)
local State = require(script.Parent.State)
local UI = require(script.Parent.UI)

local shop = ReplicatedStorage:WaitForChild("Shop")

local window = UI.window("Couveuse de Perla", UDim2.fromOffset(580, 470))
local restockLabel = UI.make("TextLabel", {
	AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -56, 0, 12), Size = UDim2.fromOffset(240, 34),
	BackgroundTransparency = 1, TextXAlignment = Enum.TextXAlignment.Right, TextSize = 18,
	TextColor3 = Color3.fromRGB(255, 230, 140),
}, window)
local list = UI.make("ScrollingFrame", {
	Position = UDim2.fromOffset(12, 56), Size = UDim2.new(1, -24, 1, -68), BackgroundTransparency = 1,
	CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollBarThickness = 6,
}, window)
UI.make("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, list)

-- Résumé des chances par rareté : « Commun 85 % · Peu commun 15 % »
local function chancesText(weights): string
	local byRarity = {}
	for speciesId, chance in Weighted.chances(weights) do
		local rarity = FishConfig.ById[speciesId].rarity
		byRarity[rarity] = (byRarity[rarity] or 0) + chance
	end
	local parts = {}
	for _, rarity in Rarities.List do
		if byRarity[rarity.id] then
			table.insert(parts, string.format('<font color="#%s">%s %s %%</font>', rarity.color:ToHex(), rarity.name,
				string.format("%.3g", byRarity[rarity.id] * 100)))
		end
	end
	return table.concat(parts, " · ")
end

-- Une ligne de la boutique. Renvoie ses éléments à mettre à jour.
local function row(order: number, color: Color3, title: string, subtitle: string, chances: string, onBuy)
	local frame = UI.make("Frame", { Size = UDim2.new(1, -8, 0, 100), BackgroundColor3 = UI.Panel, LayoutOrder = order }, list)
	local egg = UI.make("Frame", { Position = UDim2.fromOffset(12, 20), Size = UDim2.fromOffset(46, 60), BackgroundColor3 = color }, frame)
	egg.UICorner.CornerRadius = UDim.new(0.5, 0) -- forme d'œuf
	UI.make("UIStroke", { Color = UI.Ink, Thickness = 3 }, egg)
	UI.make("UIGradient", { Color = ColorSequence.new(UI.White, Color3.new(0.62, 0.62, 0.62)), Rotation = 90 }, egg)
	local r = {}
	r.title = UI.make("TextLabel", {
		Position = UDim2.fromOffset(68, 6), Size = UDim2.new(1, -210, 0, 30), BackgroundTransparency = 1,
		TextXAlignment = Enum.TextXAlignment.Left, TextSize = 22, Text = title, RichText = true,
	}, frame)
	r.subtitle = UI.make("TextLabel", {
		Position = UDim2.fromOffset(68, 36), Size = UDim2.new(1, -210, 0, 22), BackgroundTransparency = 1,
		TextXAlignment = Enum.TextXAlignment.Left, TextSize = 15, TextColor3 = UI.Soft, Text = subtitle,
	}, frame)
	r.chances = UI.make("TextLabel", {
		Position = UDim2.fromOffset(68, 60), Size = UDim2.new(1, -210, 0, 34), BackgroundTransparency = 1,
		TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, TextSize = 14,
		TextWrapped = true, RichText = true, Text = chances,
	}, frame)
	r.button = UI.button({
		AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -10, 0, 14), Size = UDim2.fromOffset(130, 50),
		BackgroundColor3 = UI.Green, TextSize = 20,
	}, frame, onBuy)
	r.stock = UI.make("TextLabel", {
		AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -10, 0, 68), Size = UDim2.fromOffset(130, 24),
		BackgroundTransparency = 1, TextSize = 15,
	}, frame)
	return r
end

local rows = {} -- [eggId] = éléments de la ligne
for _, egg in Eggs.List do
	if egg.stock then
		local r = row(egg.order + 1, egg.color, egg.name,
			"Éclosion en " .. Format.duration(egg.incubateSeconds / Growth.TimeScale), chancesText(egg.weights), function()
				UI.feedback(Net.request("BuyEgg", egg.id), egg.name .. " ajouté à ton sac !")
			end)
		r.button.Text = Hud.thousands(egg.price) .. " 💰"
		rows[egg.id] = r
	end
end

-- Œuf vedette du jour (en tête de liste)
local featuredEgg = Eggs.ById.FeaturedEgg
local featured = row(0, featuredEgg.color, "", "", "", function()
	UI.feedback(Net.request("BuyFeatured"), "Œuf vedette ajouté à ton sac !")
end)

local function featuredPrice(): (string?, number?)
	local species = shop:GetAttribute("Featured")
	local info = species and FishConfig.ById[species]
	return species, info and Eggs.Featured.price[info.rarity]
end

local function refresh()
	if not State.data then
		return
	end
	local coins = State.data.Coins
	local sameCycle = State.data.Shop.Cycle == shop:GetAttribute("Cycle")
	for id, r in rows do
		local left = (shop:GetAttribute(id) or 0) - (if sameCycle then State.data.Shop.Bought[id] or 0 else 0)
		r.stock.Text = if left > 0 then "En stock : ×" .. left else "Rupture"
		r.stock.TextColor3 = if left > 0 then Color3.fromRGB(160, 255, 170) else Color3.fromRGB(255, 160, 140)
		local egg = Eggs.ById[id]
		local locked = State.data.Level < (egg.level or 1)
		r.button.Text = if locked then "🔒 Niveau " .. egg.level else Hud.thousands(egg.price) .. " 💰"
		r.button.BackgroundColor3 = if not locked and left > 0 and coins >= egg.price then UI.Green else UI.Grey
	end

	local species, price = featuredPrice()
	if species then
		local info = FishConfig.ById[species]
		local rarity = Rarities.ById[info.rarity]
		featured.title.Text = string.format('⭐ Œuf Vedette : <font color="#%s">%s</font>', rarity.color:ToHex(), info.name)
		featured.subtitle.Text = "Espèce garantie · 1 par jour · éclosion en " .. Format.duration(featuredEgg.incubateSeconds / Growth.TimeScale)
		featured.chances.Text = string.format('<font color="#%s">%s 100 %%</font>', rarity.color:ToHex(), info.name)
		local done = State.data.Daily.FeaturedDay == Util.day(State.now())
		featured.button.Text = Hud.thousands(price) .. " 💰"
		featured.stock.Text = if done then "Déjà pris aujourd'hui" else "Disponible"
		featured.button.BackgroundColor3 = if not done and coins >= price then UI.Green else UI.Grey
	end
end

State.watch(refresh)
shop.AttributeChanged:Connect(refresh)

-- Comptes à rebours : fenêtre, HUD et horloge du comptoir.
local hudTimer = Hud.addInfo("🥚 Réassort …")
task.spawn(function()
	local map = workspace:WaitForChild("Map")
	local clockText
	while true do
		local text = Format.clock((shop:GetAttribute("EndsAt") or 0) - State.now())
		restockLabel.Text = "Réassort dans " .. text
		hudTimer.Text = "🥚 Réassort " .. text
		-- horloge du comptoir (créée dès que la Couveuse est chargée par le streaming)
		if not clockText or not clockText.Parent then
			local hatchery = map:FindFirstChild("Hatchery")
			local clock = hatchery and hatchery:FindFirstChild("RestockClock")
			if clock then
				local gui = Instance.new("SurfaceGui")
				gui.Face = Enum.NormalId.Front
				gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
				gui.PixelsPerStud = 40
				clockText = UI.make("TextLabel", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, TextScaled = true,
					TextColor3 = Color3.fromRGB(80, 50, 10) }, gui)
				gui.Parent = clock
			end
		end
		if clockText then
			clockText.Text = text
		end
		task.wait(1)
	end
end)

ProximityPromptService.PromptTriggered:Connect(function(prompt)
	if prompt.Name == "ShopPrompt" then
		refresh()
		UI.open(window)
	end
end)

return {}
