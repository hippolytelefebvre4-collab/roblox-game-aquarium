-- Décorations : boutique (coin de la Couveuse) et pose sur les 12 emplacements de sa parcelle (bouton 🐚 Déco, dans « Plus »).

local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Decorations = require(Shared.Config.Decorations)
local Bonuses = require(Shared.Bonuses)
local Net = require(Shared.Net)
local FX = require(script.Parent.FX)
local Hud = require(script.Parent.Hud)
local State = require(script.Parent.State)
local UI = require(script.Parent.UI)

local function scrolling(parent, top)
	local list = UI.make("ScrollingFrame", {
		Position = UDim2.fromOffset(12, top), Size = UDim2.new(1, -24, 1, -top - 12), BackgroundTransparency = 1,
		CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollBarThickness = 6,
	}, parent)
	UI.make("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, list)
	return list
end

local function row(list, order, onClick)
	local frame = UI.make("Frame", { Size = UDim2.new(1, -8, 0, 50), BackgroundColor3 = UI.Panel, LayoutOrder = order }, list)
	local title = UI.make("TextLabel", {
		Position = UDim2.fromOffset(12, 0), Size = UDim2.new(1, -170, 1, 0), BackgroundTransparency = 1,
		TextXAlignment = Enum.TextXAlignment.Left, TextSize = 17,
	}, frame)
	local button = UI.button({
		AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -8, 0.5, 0), Size = UDim2.fromOffset(140, 38), TextSize = 16,
	}, frame, onClick)
	return frame, title, button
end

---------------------------------------------------------------- Boutique

local shop = UI.window("Boutique de décorations", UDim2.fromOffset(560, 480))
local shopList = scrolling(shop, 50)
local shopRows = {}
for _, deco in Decorations.List do
	if deco.price then
		local _, title, button = row(shopList, deco.order, function()
			if UI.feedback(Net.request("BuyDecoration", deco.id), deco.name .. " achetée ! Pose-la depuis Plus › Déco.") then
				FX.sound("pop")
			end
		end)
		title.Text = string.format("%s  · ✨ %d beauté", deco.name, deco.beauty)
		shopRows[deco.id] = button
	end
end

---------------------------------------------------------------- Ma parcelle

local mine = UI.window("Mes décorations", UDim2.fromOffset(560, 520))
local summary = UI.make("TextLabel", {
	Position = UDim2.fromOffset(16, 46), Size = UDim2.new(1, -32, 0, 28), BackgroundTransparency = 1,
	TextXAlignment = Enum.TextXAlignment.Left, TextSize = 15, TextColor3 = Color3.fromRGB(200, 225, 245),
}, mine)
local mineList = scrolling(mine, 80)

local function firstFreeSlot(data): number?
	for slot = 1, Decorations.Slots do
		if not data.Aquarium.Decorations[tostring(slot)] then
			return slot
		end
	end
	return nil
end

local function refresh()
	local data = State.data
	for id, button in shopRows do
		local deco = Decorations.ById[id]
		local wallet = if deco.currency == "Pearls" then data.Pearls else data.Coins
		button.Text = Hud.thousands(deco.price) .. (if deco.currency == "Pearls" then " 🦪" else " 💰")
		button.BackgroundColor3 = if wallet >= deco.price then UI.Green else UI.Grey
	end

	summary.Text = string.format("Beauté %d → revenu +%d %% (max %d %%)", Bonuses.beauty(data),
		Bonuses.beautyBonus(data) * 100, Decorations.MaxBonus * 100)
	if not mine.Visible then
		return -- la liste n'est reconstruite que fenêtre ouverte
	end
	for _, child in mineList:GetChildren() do
		if child:IsA("Frame") then
			child:Destroy()
		end
	end
	-- Emplacements posés : retirer remet la décoration en réserve.
	for slot = 1, Decorations.Slots do
		local id = data.Aquarium.Decorations[tostring(slot)]
		local _, title, button = row(mineList, slot, function()
			if id then
				UI.feedback(Net.request("RemoveDecoration", slot))
			end
		end)
		title.Text = "Emplacement " .. slot .. " : " .. (if id then Decorations.ById[id].name else "libre")
		button.Text = if id then "Retirer" else "—"
		button.BackgroundColor3 = if id then UI.Grey else UI.Panel
	end
	-- Réserve : poser va au premier emplacement libre.
	for id, count in data.DecorationsOwned do
		local deco = Decorations.ById[id]
		if deco then
			local _, title, button = row(mineList, 100 + deco.order, function()
				local slot = firstFreeSlot(State.data)
				if not slot then
					UI.toast("Tous les emplacements sont pris.", "warning")
				elseif UI.feedback(Net.request("PlaceDecoration", slot, id)) then
					FX.sound("pop")
				end
			end)
			title.Text = string.format("📦 %s ×%d", deco.name, count)
			button.Text = "Poser"
			button.BackgroundColor3 = UI.Green
		end
	end
end
State.watch(refresh)

Hud.addButton("🐚 Déco", 7, function()
	UI.toggle(mine)
	refresh()
end, "coral")
ProximityPromptService.PromptTriggered:Connect(function(prompt)
	if prompt.Name == "DecoShopPrompt" then
		UI.open(shop)
	end
end)

return {}
