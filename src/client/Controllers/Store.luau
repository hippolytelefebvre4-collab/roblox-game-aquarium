-- Boutique Robux (🛒) : game passes, perles, œufs premium (probabilités affichées AVANT l'achat), boosts.
-- Une fenêtre d'achat Roblox ne s'ouvre que sur un clic du joueur. Aussi : porte du salon VIP, aperçu VIP.

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Eggs = require(Shared.Config.Eggs)
local FishConfig = require(Shared.Config.Fish)
local Monetization = require(Shared.Config.Monetization)
local Weighted = require(Shared.Weighted)
local Net = require(Shared.Net)
local Hud = require(script.Parent.Hud)
local State = require(script.Parent.State)
local UI = require(script.Parent.UI)

local player = Players.LocalPlayer

local window = UI.window("Boutique", UDim2.fromOffset(640, 540))
local list = UI.make("ScrollingFrame", {
	Position = UDim2.fromOffset(12, 50), Size = UDim2.new(1, -24, 1, -62), BackgroundTransparency = 1,
	CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollBarThickness = 6,
}, window)
UI.make("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, list)

-- Texte des probabilités d'un œuf, de la plus rare à la plus commune.
local function chancesText(eggId: string): string
	local entries = {}
	for species, p in Weighted.chances(Eggs.ById[eggId].weights) do
		table.insert(entries, { name = FishConfig.ById[species].name, p = p })
	end
	table.sort(entries, function(a, b)
		return a.p < b.p
	end)
	local parts = {}
	for _, e in entries do
		table.insert(parts, string.format("%s %s %%", e.name, if e.p < 0.01 then string.format("%.2f", e.p * 100) else string.format("%.1f", e.p * 100)))
	end
	return "Probabilités : " .. table.concat(parts, " · ")
end

local order = 0
local passButtons = {}

local function header(text: string)
	order += 1
	UI.make("TextLabel", { Size = UDim2.new(1, -8, 0, 30), BackgroundTransparency = 1, TextSize = 20, Text = text, LayoutOrder = order }, list)
end

local function item(name: string, text: string, price: number, robloxId: number, onBuy): TextButton
	order += 1
	local frame = UI.make("Frame", { Size = UDim2.new(1, -8, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundColor3 = UI.Panel, LayoutOrder = order }, list)
	UI.make("UIPadding", { PaddingTop = UDim.new(0, 6), PaddingBottom = UDim.new(0, 6), PaddingLeft = UDim.new(0, 12) }, frame)
	UI.make("TextLabel", {
		Size = UDim2.new(1, -170, 0, 26), BackgroundTransparency = 1, TextXAlignment = Enum.TextXAlignment.Left, TextSize = 18, Text = name,
	}, frame)
	UI.make("TextLabel", {
		Position = UDim2.fromOffset(0, 26), Size = UDim2.new(1, -170, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1,
		TextXAlignment = Enum.TextXAlignment.Left, TextSize = 13, TextWrapped = true, TextColor3 = Color3.fromRGB(200, 225, 245), Text = text,
	}, frame)
	return UI.button({
		AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -8, 0, 4), Size = UDim2.fromOffset(140, 42), TextSize = 17,
		Text = if robloxId == 0 then "Bientôt" else "R$ " .. price, BackgroundColor3 = if robloxId == 0 then UI.Grey else UI.Green,
	}, frame, function()
		if robloxId ~= 0 then
			onBuy()
		end
	end)
end

-- Choix du destinataire d'un cadeau, puis achat.
local giftWindow = UI.window("Offrir à…", UDim2.fromOffset(400, 380))
local giftList = UI.make("ScrollingFrame", {
	Position = UDim2.fromOffset(12, 50), Size = UDim2.new(1, -24, 1, -62), BackgroundTransparency = 1,
	CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollBarThickness = 6,
}, giftWindow)
UI.make("UIListLayout", { Padding = UDim.new(0, 6) }, giftList)

local function openGift(product)
	for _, child in giftList:GetChildren() do
		if child:IsA("TextButton") then
			child:Destroy()
		end
	end
	for _, other in Players:GetPlayers() do
		if other ~= player then
			UI.button({ Size = UDim2.new(1, -8, 0, 44), BackgroundColor3 = UI.Green, TextSize = 18, Text = "🎁 " .. other.DisplayName }, giftList, function()
				if UI.feedback(Net.request("SetGiftTarget", other.UserId)) then
					UI.close(giftWindow)
					MarketplaceService:PromptProductPurchase(player, product.productId)
				end
			end)
		end
	end
	UI.open(giftWindow)
end

header("🎟️ Game passes (achat unique)")
for _, pass in Monetization.Passes do
	passButtons[pass.id] = item(pass.name, pass.text, pass.price, pass.passId, function()
		MarketplaceService:PromptGamePassPurchase(player, pass.passId)
	end)
end
header("🦪 Perles et boosts")
for _, product in Monetization.Products do
	if product.kind ~= "Egg" and product.kind ~= "Gift" then
		item(product.name, product.text, product.price, product.productId, function()
			MarketplaceService:PromptProductPurchase(player, product.productId)
		end)
	end
end
header("🥚 Œufs premium")
for _, product in Monetization.Products do
	if product.kind == "Egg" or product.kind == "Gift" then
		item(product.name .. (if product.text then " · " .. product.text else ""), chancesText(product.egg), product.price, product.productId, function()
			if product.kind == "Gift" then
				openGift(product)
			else
				MarketplaceService:PromptProductPurchase(player, product.productId)
			end
		end)
	end
end

State.watch(function()
	for id, button in passButtons do
		if State.data.Passes[id] then
			button.Text = "✔ Possédé"
			button.BackgroundColor3 = UI.Grey
		end
	end
end)

Hud.addButton("🛒 Boutique", 10, function()
	UI.toggle(window)
end, "shop")

---------------------------------------------------------------- VIP

-- Porte du salon VIP : on coupe la collision seulement chez les VIP (chacun voit son propre monde).
local function refreshDoors()
	local lagoon = workspace:FindFirstChild("Map") and workspace.Map:FindFirstChild("Lagoon")
	for _, door in if lagoon then lagoon:GetChildren() else {} do
		if door.Name:match("^VIPDoor") then
			door.CanCollide = player:GetAttribute("VIP") ~= true
		end
	end
end
player:GetAttributeChangedSignal("VIP"):Connect(refreshDoors)
task.delay(3, refreshDoors)

local previewLabel = Hud.addInfo("", 30)
previewLabel.Visible = false
previewLabel.TextWrapped = true
previewLabel.TextSize = 13
previewLabel.Size = UDim2.fromOffset(230, 48)
Net.on("ShopPreview", function(stock)
	local names = {}
	for _, egg in Eggs.List do
		if (stock[egg.id] or 0) > 0 and egg.id ~= "LagoonEgg" then
			table.insert(names, egg.name)
		end
	end
	previewLabel.Text = "👑 Prochain réassort : " .. (if #names > 0 then table.concat(names, ", ") else "œufs de Lagon")
	previewLabel.Visible = true
end)

return {}
