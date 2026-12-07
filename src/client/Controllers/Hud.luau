-- HUD permanent : pièces, perles, et rangée de boutons en bas (mobile d'abord : rien d'important dans les coins hauts).
-- Les autres contrôleurs ajoutent leurs boutons avec Hud.addButton.

local State = require(script.Parent.State)
local UI = require(script.Parent.UI)

local Hud = {}

-- Monnaies : deux pastilles en haut au centre, icône qui dépasse à gauche.
local top = UI.make("Frame", {
	AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 7, 0, 52), Size = UDim2.fromOffset(406, 50),
	BackgroundTransparency = 1,
}, UI.gui)
UI.make("UIListLayout", {
	FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 26), SortOrder = Enum.SortOrder.LayoutOrder,
}, top)

local function currency(icon: string, emoji: string, order: number)
	local pill = UI.make("Frame", {
		Size = UDim2.fromOffset(190, 50), BackgroundColor3 = UI.Dark, BackgroundTransparency = 0.1, LayoutOrder = order,
	}, top)
	pill.UICorner.CornerRadius = UDim.new(0.5, 0)
	UI.make("UIStroke", { Color = UI.Ink, Thickness = 3 }, pill)
	UI.icon(icon, { Position = UDim2.fromOffset(-14, -5), Size = UDim2.fromOffset(60, 60) }, pill, emoji)
	return UI.make("TextLabel", {
		Position = UDim2.fromOffset(54, 0), Size = UDim2.new(1, -62, 1, 0), BackgroundTransparency = 1,
		TextXAlignment = Enum.TextXAlignment.Left, TextSize = 26, Text = "…",
	}, pill)
end
local coins = currency("coin", "🪙", 1)
local pearls = currency("pearl", "⚪", 2)

-- Rangée de tuiles en bas, défilable au doigt quand l'écran est trop étroit (mobile).
local bar = UI.make("ScrollingFrame", {
	AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -6), Size = UDim2.new(1, -24, 0, 96),
	BackgroundTransparency = 1, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.X,
	ScrollingDirection = Enum.ScrollingDirection.X, ScrollBarThickness = 4, ElasticBehavior = Enum.ElasticBehavior.Always,
}, UI.gui)
UI.make("UIListLayout", {
	FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder,
	HorizontalAlignment = Enum.HorizontalAlignment.Center, VerticalAlignment = Enum.VerticalAlignment.Top,
}, bar)

-- Tuile : icône en haut, nom en bas. Le texte reçu commence par un emoji (« 🏠 Maison ») :
-- l'emoji sert si l'icône n'a pas encore d'image dans UI.Icons. Le bouton n'affiche que le nom.
function Hud.addButton(text: string, order: number, onClick, icon: string?)
	local emoji, label = string.match(text, "^(%S+)%s+(.+)$")
	local button = UI.button({
		Size = UDim2.fromOffset(84, 84), BackgroundColor3 = UI.Tile, TextSize = 14, Text = label or "",
		TextYAlignment = Enum.TextYAlignment.Bottom, LayoutOrder = order,
	}, bar, onClick)
	button.UICorner.CornerRadius = UDim.new(0, 16)
	UI.icon(icon, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 6), Size = UDim2.fromOffset(48, 48) },
		button, emoji or text)
	return button
end

-- Nombres lisibles : 1 250 000
local function thousands(n: number): string
	local s = tostring(math.floor(n))
	return (s:reverse():gsub("(%d%d%d)", "%1 "):reverse():gsub("^ ", ""))
end
Hud.thousands = thousands

State.watch(function()
	coins.Text = thousands(State.data.Coins)
	pearls.Text = thousands(State.data.Pearls)
end)

-- Colonne d'informations à gauche (réassort, marée, cadeaux de temps de jeu...).
local infos = UI.make("Frame", {
	AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 12, 0.45, 0), Size = UDim2.fromOffset(230, 0),
	AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1,
}, UI.gui)
UI.make("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, infos)

function Hud.addInfo(text: string, order: number?)
	local label = UI.make("TextLabel", {
		Size = UDim2.fromOffset(230, 36), BackgroundColor3 = UI.Dark, BackgroundTransparency = 0.15, TextSize = 17,
		TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Text = text, LayoutOrder = order or 0,
	}, infos)
	UI.make("UICorner", { CornerRadius = UDim.new(0, 18) }, label)
	UI.make("UIStroke", { Color = UI.Stroke, Transparency = 0.4, Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, label)
	UI.make("UIPadding", { PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 8) }, label)
	return label
end

-- Bouton dans la colonne d'informations (ex. : cadeau prêt).
function Hud.addInfoButton(text: string, order: number?, onClick)
	return UI.button({
		Size = UDim2.fromOffset(230, 40), BackgroundColor3 = UI.Green, TextSize = 17, Text = text, LayoutOrder = order or 0,
	}, infos, onClick)
end

return Hud
