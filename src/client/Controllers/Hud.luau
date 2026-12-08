-- HUD permanent : pièces, perles, et rangée de boutons en bas (mobile d'abord : rien d'important dans les coins hauts).
-- Les autres contrôleurs ajoutent leurs boutons avec Hud.addButton.

local TweenService = game:GetService("TweenService")

local State = require(script.Parent.State)
local UI = require(script.Parent.UI)

local Hud = {}

-- Monnaies : deux pastilles en haut au centre, icône qui dépasse à gauche (écart assez grand pour
-- que l'icône des perles ne morde pas sur la pastille des pièces). Barre d'XP en dessous (Upgrades).
local top = UI.make("Frame", {
	AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 7, 0, 52), Size = UDim2.fromOffset(424, 50),
	BackgroundTransparency = 1,
}, UI.gui)
UI.make("UIListLayout", {
	FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 44), SortOrder = Enum.SortOrder.LayoutOrder,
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
local coins = currency("coin", "💰", 1)
local pearls = currency("pearl", "🦪", 2)

---------------------------------------------------------------- Barre du bas

-- Boutons gardés dans la barre ; les autres vont dans le tiroir « Plus ».
local MAIN = { Inventaire = true, ["Améliorer"] = true, Nourrir = true, Index = true, ["Quêtes"] = true, Boutique = true }

-- Rangée de tuiles en bas, défilable au doigt quand l'écran est trop étroit (mobile).
local bar = UI.make("ScrollingFrame", {
	AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -6), Size = UDim2.new(1, -24, 0, 104),
	BackgroundTransparency = 1, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.X,
	ScrollingDirection = Enum.ScrollingDirection.X, ScrollBarThickness = 4, ElasticBehavior = Enum.ElasticBehavior.Always,
}, UI.gui)
UI.make("UIListLayout", {
	FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder,
	HorizontalAlignment = Enum.HorizontalAlignment.Center, VerticalAlignment = Enum.VerticalAlignment.Bottom,
}, bar)

-- Tiroir « Plus » : panneau au-dessus de la barre, fermé par défaut.
local drawer = UI.make("Frame", {
	AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -112), Size = UDim2.fromOffset(0, 104),
	AutomaticSize = Enum.AutomaticSize.X, BackgroundColor3 = UI.Dark, BackgroundTransparency = 0.1, Visible = false, ZIndex = 5,
}, UI.gui)
drawer.UICorner.CornerRadius = UDim.new(0, 18)
UI.make("UIStroke", { Color = UI.Stroke, Thickness = 3 }, drawer)
UI.make("UIPadding", {
	PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10), PaddingTop = UDim.new(0, 10), PaddingBottom = UDim.new(0, 10),
}, drawer)
UI.make("UIListLayout", {
	FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder,
	VerticalAlignment = Enum.VerticalAlignment.Center,
}, drawer)

local function tile(text: string, order: number, parent: Instance, onClick, icon: string?)
	local emoji, label = string.match(text, "^(%S+)%s+(.+)$")
	local button = UI.button({
		Size = UDim2.fromOffset(84, 84), BackgroundColor3 = UI.Tile, TextSize = 14, Text = label or "",
		TextYAlignment = Enum.TextYAlignment.Bottom, LayoutOrder = order,
	}, parent, onClick)
	button.UICorner.CornerRadius = UDim.new(0, 16)
	UI.icon(icon, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 6), Size = UDim2.fromOffset(48, 48) },
		button, emoji or text)
	return button
end

local plusButton = tile("➕ Plus", 99, bar, function()
	drawer.Visible = not drawer.Visible
end)

-- Pastille animée posée sur une tuile (ex. « Cadeau dispo ! »). Les tuiles du tiroir la recopient sur « Plus ».
local badges: { [GuiObject]: Frame } = {}
local inDrawer: { [GuiObject]: boolean } = {}

local function makeBadge(button: GuiObject): Frame
	local badge = UI.make("Frame", {
		Name = "Badge", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, -4), Size = UDim2.fromOffset(0, 22),
		AutomaticSize = Enum.AutomaticSize.X, BackgroundColor3 = UI.Coral, ZIndex = 6, Visible = false,
	}, button)
	badge.UICorner.CornerRadius = UDim.new(0.5, 0)
	UI.make("UIStroke", { Color = UI.Ink, Thickness = 2 }, badge)
	UI.make("UIPadding", { PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8) }, badge)
	UI.make("TextLabel", {
		Name = "Text", Size = UDim2.fromScale(0, 1), AutomaticSize = Enum.AutomaticSize.X, BackgroundTransparency = 1,
		TextSize = 13, ZIndex = 6,
	}, badge)
	local scale = UI.make("UIScale", {}, badge)
	TweenService:Create(scale, TweenInfo.new(0.6, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { Scale = 1.15 }):Play()
	return badge
end

local function setBadge(button: GuiObject, text: string?)
	local badge = badges[button] or makeBadge(button)
	badges[button] = badge
	badge.Visible = text ~= nil
	badge.Text.Text = text or ""
end

local function refreshPlusBadge()
	local any = false
	for button, badge in badges do
		any = any or (inDrawer[button] == true and badge.Visible)
	end
	setBadge(plusButton, if any then "!" else nil)
end

-- Affiche (texte) ou retire (nil) une pastille sur un bouton de la barre.
function Hud.setBadge(button: GuiObject, text: string?)
	setBadge(button, text)
	refreshPlusBadge()
end

-- Tuile : icône en haut, nom en bas. Le texte reçu commence par un emoji (« 🏠 Maison ») :
-- l'emoji sert si l'icône n'a pas encore d'image dans UI.Icons. Le bouton n'affiche que le nom.
Hud.buttons = {} -- [nom affiché] = tuile (ex. Hud.buttons.Nourrir), pour les pastilles du tutoriel

function Hud.addButton(text: string, order: number, onClick, icon: string?)
	local label = string.match(text, "^%S+%s+(.+)$") or text
	if MAIN[label] then
		Hud.buttons[label] = tile(text, order, bar, onClick, icon)
		return Hud.buttons[label]
	end
	local button = tile(text, order, drawer, function()
		drawer.Visible = false
		if onClick then
			onClick()
		end
	end, icon)
	inDrawer[button] = true
	Hud.buttons[label] = button
	return button
end

-- Nombres lisibles : 1 250 000
local function thousands(n: number): string
	local s = tostring(math.floor(n))
	return (s:reverse():gsub("(%d%d%d)", "%1 "):reverse():gsub("^ ", ""))
end
Hud.thousands = thousands

-- Gain de pièces : « +X » (icône pièce) qui s'élève sous le compteur, le compteur rebondit, et des pièces
-- volent vers lui si l'action ne l'a pas déjà fait (FX.coins).
local coinPill = coins.Parent :: Frame
local coinPop = UI.make("UIScale", {}, coinPill)
local lastCoins: number? = nil

local function floatGain(amount: number)
	local float = UI.make("Frame", {
		AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 1, 2), Size = UDim2.fromOffset(0, 34),
		AutomaticSize = Enum.AutomaticSize.X, BackgroundTransparency = 1, ZIndex = 8,
	}, coinPill)
	UI.make("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal, VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 4),
	}, float)
	local label = UI.make("TextLabel", {
		Size = UDim2.fromOffset(0, 34), AutomaticSize = Enum.AutomaticSize.X, BackgroundTransparency = 1, TextSize = 26,
		Text = "+" .. thousands(amount), TextColor3 = UI.Gold, ZIndex = 8,
	}, float)
	local icon = UI.icon("coin", { Size = UDim2.fromOffset(30, 30), ZIndex = 8 }, float, "💰")
	local info = TweenInfo.new(1.1, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(float, info, { Position = UDim2.new(0.5, 0, 1, 40) }):Play()
	task.delay(0.6, function()
		local fade = TweenInfo.new(0.5)
		TweenService:Create(label, fade, { TextTransparency = 1 }):Play()
		local stroke = label:FindFirstChildOfClass("UIStroke")
		if stroke then
			TweenService:Create(stroke, fade, { Transparency = 1 }):Play()
		end
		if icon:IsA("ImageLabel") then
			TweenService:Create(icon, fade, { ImageTransparency = 1 }):Play()
		elseif icon:IsA("TextLabel") then
			TweenService:Create(icon, fade, { TextTransparency = 1 }):Play()
		end
	end)
	task.delay(1.2, float.Destroy, float)
	coinPop.Scale = 1.15
	TweenService:Create(coinPop, TweenInfo.new(0.35, Enum.EasingStyle.Back), { Scale = 1 }):Play()
end

State.watch(function()
	coins.Text = thousands(State.data.Coins)
	pearls.Text = thousands(State.data.Pearls)
	local now = State.data.Coins
	if lastCoins and now > lastCoins then
		floatGain(now - lastCoins)
		local FX = require(script.Parent.FX)
		local count = math.clamp(math.ceil(math.log10(now - lastCoins + 1)) * 2, 3, 10)
		task.delay(0.4, function() -- la réponse de l'action (qui lance parfois FX.coins) peut arriver juste après
			if os.clock() - FX.lastCoins > 1.4 then
				FX.coins(count)
			end
		end)
	end
	lastCoins = now
end)

---------------------------------------------------------------- Colonne de gauche

-- Colonne d'informations à gauche : étape de quête, minuteurs (repliés), boutons de cadeau.
local infos = UI.make("Frame", {
	AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 12, 0.45, 0), Size = UDim2.fromOffset(230, 0),
	AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1,
}, UI.gui)
UI.make("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, infos)
Hud.infos = infos -- la carte du tutoriel s'y range, sous les minuteurs

-- Minuteurs : repliés, une petite pastille ronde par minuteur (icône + chrono) ; un toucher déplie la liste complète.
local timers = UI.make("Frame", {
	Size = UDim2.fromOffset(230, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, LayoutOrder = 1,
}, infos)
UI.make("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }, timers)

local expanded = false
local header = UI.button({
	Size = UDim2.fromOffset(108, 30), BackgroundColor3 = UI.Panel, TextSize = 15, Text = "⏱ Minuteurs +", LayoutOrder = 0,
}, timers)
local chips = UI.make("TextButton", {
	Size = UDim2.fromOffset(230, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, Text = "", LayoutOrder = 1,
}, timers)
UI.make("UIGridLayout", {
	CellSize = UDim2.fromOffset(108, 48), CellPadding = UDim2.fromOffset(6, 4), SortOrder = Enum.SortOrder.LayoutOrder,
}, chips)
local full = UI.make("TextButton", {
	Size = UDim2.fromOffset(230, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, Text = "",
	LayoutOrder = 2, Visible = false,
}, timers)
UI.make("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, full)

local function setExpanded(value: boolean)
	expanded = value
	chips.Visible = not value
	full.Visible = value
	header.Text = if value then "⏱ Minuteurs –" else "⏱ Minuteurs +"
end
header.Activated:Connect(function()
	setExpanded(not expanded)
end)
chips.Activated:Connect(function()
	setExpanded(true)
end)
full.Activated:Connect(function()
	setExpanded(false)
end)

-- Version courte d'un texte de minuteur : son emoji, son chrono (ou « ! » quand c'est prêt) et un libellé très
-- court qui dit de quoi il s'agit (« 🔔 Marée basse 6:34 » → « Marée basse », « ☀️ Jour · nuit dans 4:00 » → « Nuit »).
local function short(text: string): (string, string, string)
	local line = string.match(text, "^[^\n]*") or ""
	local emoji = string.match(line, "^(%S+)") or "•"
	local clock = nil
	for c in string.gmatch(line, "%d+:%d%d[:%d]*") do
		clock = c
	end
	local words = string.gsub(line, "^%S+%s*", "") -- sans l'emoji
	words = string.match(words, "^(.-)%s*%d+:%d%d") or words -- ce qui précède le chrono
	local caption = ""
	for part in string.gmatch(words, "[^·]+") do -- dernier morceau non vide entre les « · »
		part = string.gsub(part, "[!…]", "")
		part = string.gsub(part, "%s*dans%s*$", "")
		part = string.match(part, "^%s*(.-)%s*$") or ""
		if part ~= "" then
			caption = part
		end
	end
	caption = string.upper(string.sub(caption, 1, 1)) .. string.sub(caption, 2)
	return emoji, clock or (if string.find(line, "!") then "!" else "…"), caption
end

-- Minuteur : le contrôleur écrit dans le libellé complet renvoyé ; la pastille compacte le recopie.
function Hud.addInfo(text: string, order: number?)
	local label = UI.make("TextLabel", {
		Size = UDim2.fromOffset(230, 36), BackgroundColor3 = UI.Dark, BackgroundTransparency = 0.15, TextSize = 17,
		TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Text = text, LayoutOrder = order or 0,
	}, full)
	UI.make("UICorner", { CornerRadius = UDim.new(0, 18) }, label)
	UI.make("UIStroke", { Color = UI.Stroke, Transparency = 0.4, Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, label)
	UI.make("UIPadding", { PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 8) }, label)

	local chip = UI.make("Frame", { BackgroundColor3 = UI.Dark, BackgroundTransparency = 0.15, LayoutOrder = order or 0 }, chips)
	chip.UICorner.CornerRadius = UDim.new(0, 16)
	UI.make("UIStroke", { Color = UI.Stroke, Transparency = 0.4, Thickness = 2 }, chip)
	local round = UI.make("Frame", {
		Position = UDim2.fromOffset(3, 2), Size = UDim2.fromOffset(28, 28), BackgroundColor3 = UI.Panel,
	}, chip)
	round.UICorner.CornerRadius = UDim.new(0.5, 0)
	local icon = UI.icon(nil, { Position = UDim2.fromOffset(4, 4), Size = UDim2.fromOffset(20, 20) }, round, "")
	local clock = UI.make("TextLabel", {
		Position = UDim2.fromOffset(34, 1), Size = UDim2.new(1, -40, 0, 28), BackgroundTransparency = 1, TextSize = 16,
		TextXAlignment = Enum.TextXAlignment.Center,
	}, chip)
	-- libellé très court sous le chrono (« Marée basse », « Cadeau »…)
	local caption = UI.make("TextLabel", {
		Position = UDim2.fromOffset(6, 29), Size = UDim2.new(1, -12, 0, 16), BackgroundTransparency = 1, TextSize = 14,
		TextColor3 = UI.Soft, TextTruncate = Enum.TextTruncate.AtEnd,
	}, chip)

	local function mirror()
		icon.Text, clock.Text, caption.Text = short(label.Text)
		chip.Visible = label.Visible and label.Text ~= ""
	end
	label:GetPropertyChangedSignal("Text"):Connect(mirror)
	label:GetPropertyChangedSignal("Visible"):Connect(mirror)
	mirror()
	return label
end

-- Bouton dans la colonne d'informations (ex. : cadeau prêt), toujours visible même minuteurs repliés.
function Hud.addInfoButton(text: string, order: number?, onClick)
	return UI.button({
		Size = UDim2.fromOffset(230, 40), BackgroundColor3 = UI.Green, TextSize = 17, Text = text, LayoutOrder = order or 0,
	}, infos, onClick)
end

return Hud
