-- HUD permanent : pièces, perles, et rangée de boutons en bas (mobile d'abord : rien d'important dans les coins hauts).
-- Les autres contrôleurs ajoutent leurs boutons avec Hud.addButton.

local State = require(script.Parent.State)
local UI = require(script.Parent.UI)

local Hud = {}

local top = UI.make("Frame", {
	AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 52), Size = UDim2.fromOffset(300, 46),
	BackgroundColor3 = UI.Dark, BackgroundTransparency = 0.2,
}, UI.gui)
local coins = UI.make("TextLabel", {
	Size = UDim2.fromScale(0.55, 1), BackgroundTransparency = 1, TextSize = 26, Text = "🪙 …",
}, top)
local pearls = UI.make("TextLabel", {
	Position = UDim2.fromScale(0.55, 0), Size = UDim2.fromScale(0.45, 1), BackgroundTransparency = 1,
	TextSize = 26, Text = "⚪ …",
}, top)

-- Rangée de boutons en bas au centre
local bar = UI.make("Frame", {
	AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -16), Size = UDim2.fromOffset(0, 64),
	AutomaticSize = Enum.AutomaticSize.X, BackgroundTransparency = 1,
}, UI.gui)
UI.make("UIListLayout", {
	FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder,
}, bar)

function Hud.addButton(text: string, order: number, onClick)
	return UI.button({
		Size = UDim2.fromOffset(130, 64), BackgroundColor3 = UI.Panel, TextSize = 22, Text = text, LayoutOrder = order,
	}, bar, onClick)
end

-- Nombres lisibles : 1 250 000
local function thousands(n: number): string
	local s = tostring(math.floor(n))
	return (s:reverse():gsub("(%d%d%d)", "%1 "):reverse():gsub("^ ", ""))
end
Hud.thousands = thousands

State.watch(function()
	coins.Text = "🪙 " .. thousands(State.data.Coins)
	pearls.Text = "⚪ " .. thousands(State.data.Pearls)
end)

-- Colonne d'informations à gauche (réassort, marée, cadeaux de temps de jeu...).
local infos = UI.make("Frame", {
	AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 12, 0.45, 0), Size = UDim2.fromOffset(210, 0),
	AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1,
}, UI.gui)
UI.make("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, infos)

function Hud.addInfo(text: string, order: number?)
	return UI.make("TextLabel", {
		Size = UDim2.fromOffset(210, 34), BackgroundColor3 = UI.Dark, BackgroundTransparency = 0.25, TextSize = 17,
		Text = text, LayoutOrder = order or 0,
	}, infos)
end

-- Bouton dans la colonne d'informations (ex. : cadeau prêt).
function Hud.addInfoButton(text: string, order: number?, onClick)
	return UI.button({
		Size = UDim2.fromOffset(210, 40), BackgroundColor3 = UI.Green, TextSize = 18, Text = text, LayoutOrder = order or 0,
	}, infos, onClick)
end

return Hud
