-- Outils d'interface partagés par les contrôleurs : création d'éléments, style, messages.
-- Style : arrondi, couleurs vives et douces, gros boutons (mobile d'abord).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Net = require(ReplicatedStorage.Shared.Net)

local UI = {}

-- Palette : voir le fichier Figma « Port Corail — UI » (planche Palette).
UI.Font = Enum.Font.FredokaOne
UI.Ink = Color3.fromRGB(7, 26, 46) -- contours et contour du texte
UI.Dark = Color3.fromRGB(26, 76, 126) -- fenêtres, pastilles
UI.Panel = Color3.fromRGB(31, 90, 143) -- cartes, boutons neutres
UI.Tile = Color3.fromRGB(44, 109, 168) -- tuiles de la barre du bas
UI.Header = Color3.fromRGB(60, 192, 240) -- bandeau de titre
UI.Stroke = Color3.fromRGB(95, 212, 244) -- liseré des infos, toast neutre
UI.Soft = Color3.fromRGB(191, 227, 255) -- texte secondaire
UI.Green = Color3.fromRGB(107, 226, 124)
UI.Blue = Color3.fromRGB(88, 184, 255)
UI.Grey = Color3.fromRGB(169, 180, 194)
UI.Coral = Color3.fromRGB(255, 127, 114)
UI.Gold = Color3.fromRGB(255, 210, 74)
UI.Purple = Color3.fromRGB(180, 140, 255)
UI.White = Color3.new(1, 1, 1)

-- Icônes envoyées sur Roblox (assets/ui/icons/*.png), ex. "rbxassetid://123456".
-- Vide : l'emoji est affiché à la place.
UI.Icons = {
	home = "", bag = "", gift = "", book = "", upgrade = "", food = "", coral = "", scroll = "", visit = "", shop = "",
	gear = "", coin = "rbxassetid://106642038315174", pearl = "rbxassetid://135507818589142",
}
-- Dans le texte, Roblox n'affiche pas 🪙 : les pièces s'écrivent 💰 et les perles 🦪.

-- Relief des boutons (multiplie BackgroundColor3) : haut = couleur, corps ×0.82, rebord bas ×0.6.
local function grey(k: number): Color3
	return Color3.new(k, k, k)
end
local BUTTON_RELIEF = ColorSequence.new({
	ColorSequenceKeypoint.new(0, grey(1)),
	ColorSequenceKeypoint.new(0.78, grey(0.82)),
	ColorSequenceKeypoint.new(0.8, grey(0.6)),
	ColorSequenceKeypoint.new(1, grey(0.6)),
})

-- Crée une instance avec ses propriétés. Cadres et boutons sont arrondis.
function UI.make(class: string, props, parent: Instance?)
	local obj = Instance.new(class)
	local isText = obj:IsA("TextLabel") or obj:IsA("TextButton")
	if isText then
		obj.Font = UI.Font
		obj.TextColor3 = UI.White
		obj.TextScaled = false
		obj.TextStrokeColor3 = UI.Ink
		obj.TextStrokeTransparency = 0
	end
	for key, value in props do
		obj[key] = value
	end
	if obj:IsA("Frame") or obj:IsA("TextButton") or obj:IsA("ImageButton") then
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0, 12)
		corner.Parent = obj
	end
	if obj:IsA("TextLabel") and obj.BackgroundTransparency >= 1 then
		-- contour épais du texte (un fond non transparent garde le contour fin intégré)
		obj.TextStrokeTransparency = 1
		local stroke = Instance.new("UIStroke")
		stroke.Color = UI.Ink
		stroke.Thickness = math.clamp(obj.TextSize / 12, 1, 3)
		stroke.Parent = obj
	end
	if obj:IsA("TextButton") and obj.BackgroundTransparency < 1 then
		local gradient = Instance.new("UIGradient")
		gradient.Color = BUTTON_RELIEF
		gradient.Rotation = 90
		gradient.Parent = obj
		local stroke = Instance.new("UIStroke")
		stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		stroke.Color = UI.Ink
		stroke.Thickness = 3
		stroke.Parent = obj
		local padding = Instance.new("UIPadding")
		padding.PaddingBottom = UDim.new(0.12, 0) -- texte au-dessus du rebord
		padding.Parent = obj
	end
	obj.Parent = parent
	return obj
end

-- Icône : image si son id est rempli dans UI.Icons, sinon l'emoji donné.
function UI.icon(name: string?, props, parent: Instance?, emoji: string?)
	local id = name and UI.Icons[name]
	if id and id ~= "" then
		props.Image = id
		props.BackgroundTransparency = 1
		props.ScaleType = Enum.ScaleType.Fit
		return UI.make("ImageLabel", props, parent)
	end
	props.BackgroundTransparency = 1
	props.TextScaled = true
	props.Text = emoji or ""
	local label = UI.make("TextLabel", props, parent)
	label:FindFirstChildOfClass("UIStroke"):Destroy() -- pas de contour autour d'un emoji
	return label
end

-- Son d'interface (FX dépend de UI : chargé au moment de jouer).
local function sfx(name: string, volume: number?, pitch: number?)
	require(script.Parent.FX).sound(name, volume, pitch)
end

-- Bouton qui rebondit légèrement au clic, avec un petit clic sonore (retour sur chaque clic).
function UI.button(props, parent: Instance?, onClick)
	local button = UI.make("TextButton", props, parent)
	local scale = Instance.new("UIScale")
	scale.Parent = button
	button.Activated:Connect(function()
		sfx("click", 0.35)
		scale.Scale = 0.9
		TweenService:Create(scale, TweenInfo.new(0.25, Enum.EasingStyle.Back), { Scale = 1 }):Play()
		if onClick then
			onClick()
		end
	end)
	return button
end

UI.gui = UI.make("ScreenGui", { Name = "Hud", ResetOnSpawn = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling },
	Players.LocalPlayer:WaitForChild("PlayerGui"))

-- Mise à l'échelle mobile : l'interface est dessinée pour 1280×720 et réduite sur les petits écrans.
local uiScale = UI.make("UIScale", {}, UI.gui)
local function rescale()
	local size = workspace.CurrentCamera.ViewportSize
	uiScale.Scale = math.clamp(math.min(size.X / 1280, size.Y / 720), 0.5, 1)
end
workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(rescale)
rescale()

-- Fenêtre centrale avec titre et bouton fermer. Une seule fenêtre ouverte à la fois.
local openWindow: Frame? = nil

function UI.window(title: string, size: UDim2)
	local frame = UI.make("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = size,
		BackgroundColor3 = UI.Dark, Visible = false, ZIndex = 10, -- au-dessus du HUD (barre d'XP, tiroir)
	}, UI.gui)
	frame.UICorner.CornerRadius = UDim.new(0, 18)
	UI.make("UIStroke", { Color = UI.Ink, Thickness = 4 }, frame)
	UI.make("UIGradient", { Color = ColorSequence.new(UI.White, grey(0.62)), Rotation = 90 }, frame)
	UI.make("UIScale", { Name = "Pop" }, frame)
	-- bandeau de titre (ZIndex 0 : sous le contenu de la fenêtre)
	local band = UI.make("Frame", {
		Name = "Band", Position = UDim2.fromOffset(6, 6), Size = UDim2.new(1, -12, 0, 46), BackgroundColor3 = UI.Header, ZIndex = 0,
	}, frame)
	band.UICorner.CornerRadius = UDim.new(0, 13)
	UI.make("UIStroke", { Color = UI.Ink, Thickness = 3 }, band)
	UI.make("UIGradient", { Color = ColorSequence.new(UI.White, grey(0.72)), Rotation = 90 }, band)
	UI.make("TextLabel", {
		Size = UDim2.new(1, -70, 0, 46), Position = UDim2.fromOffset(18, 6), BackgroundTransparency = 1,
		TextXAlignment = Enum.TextXAlignment.Left, TextSize = 26, Text = title, Name = "Title",
	}, frame)
	UI.button({
		AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -9, 0, 9), Size = UDim2.fromOffset(40, 40),
		BackgroundColor3 = UI.Coral, TextSize = 22, Text = "X",
	}, frame, function()
		UI.close(frame)
	end)
	return frame
end

function UI.open(frame: Frame)
	if openWindow and openWindow ~= frame then
		openWindow.Visible = false
	end
	openWindow = frame
	local pop = frame:FindFirstChild("Pop")
	if pop and not frame.Visible then
		sfx("swoosh", 0.25, 1.3)
		pop.Scale = 0.85
		TweenService:Create(pop, TweenInfo.new(0.25, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	end
	frame.Visible = true
end

function UI.close(frame: Frame)
	if frame.Visible and frame:FindFirstChild("Pop") then
		sfx("swoosh", 0.2, 1.6) -- fermeture : même souffle, plus aigu et plus doux
	end
	frame.Visible = false
	if openWindow == frame then
		openWindow = nil
	end
end

function UI.toggle(frame: Frame)
	if frame.Visible then
		UI.close(frame)
	else
		UI.open(frame)
	end
end

---------------------------------------------------------------- Notifications

-- Pile de 3 messages au plus sous le HUD central, le plus récent en haut. Une couleur et une icône par type.
local KINDS = {
	reward = { color = Color3.fromRGB(255, 216, 77), icon = "⭐" },
	warning = { color = Color3.fromRGB(255, 160, 70), icon = "⚠️" },
	success = { color = Color3.fromRGB(124, 242, 154), icon = "✅" },
	info = { color = UI.Stroke, icon = "💬" },
}
local MAX_TOASTS = 3
local TOAST_SECONDS = 3.5
local TOAST_SIZE = UDim2.fromOffset(460, 54)

local stack = UI.make("Frame", {
	Name = "Toasts", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 148), Size = UDim2.fromOffset(460, 0),
	AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, ZIndex = 20,
}, UI.gui)
UI.make("UIListLayout", {
	Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder, HorizontalAlignment = Enum.HorizontalAlignment.Center,
}, stack)
local toasts = {} -- du plus ancien au plus récent
local toastCount = 0

-- Hauteur de la pile de messages : abaissée quand un élément occupe la place (jauge d'oxygène en plongée).
function UI.setToastTop(y: number?)
	stack.Position = UDim2.new(0.5, 0, 0, y or 148)
end

-- Emoji en tête du message (« 📅 Jour 2 : … ») : il devient l'icône du toast. Les mots français ne sont jamais
-- entièrement hors ASCII sur 3 octets ou plus, les emoji si.
local function splitIcon(text: string): (string?, string)
	local head, rest = string.match(text, "^(%S+)%s+(.+)$")
	if head and #head >= 3 and not string.find(head, "[%w%p]") then
		return head, rest
	end
	return nil, text
end

local function dismiss(entry)
	if entry.gone then
		return
	end
	entry.gone = true
	table.remove(toasts, table.find(toasts, entry))
	local tween = TweenService:Create(entry.group, TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
		GroupTransparency = 1, Size = UDim2.fromOffset(TOAST_SIZE.X.Offset, 0),
	})
	tween.Completed:Connect(function()
		entry.group:Destroy()
	end)
	tween:Play()
end

-- Notification plein centre pour les gros gains : grand cadre doré, étincelles, confettis et son.
local big = UI.make("CanvasGroup", {
	AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.42), Size = UDim2.fromOffset(540, 170),
	BackgroundTransparency = 1, Visible = false, ZIndex = 40,
}, UI.gui)
local bigScale = UI.make("UIScale", {}, big)
local bigCard = UI.make("Frame", {
	Position = UDim2.fromOffset(5, 5), Size = UDim2.new(1, -10, 1, -10), BackgroundColor3 = UI.Dark, ZIndex = 40,
}, big)
bigCard.UICorner.CornerRadius = UDim.new(0, 24)
UI.make("UIStroke", { Color = UI.Gold, Thickness = 4 }, bigCard)
UI.make("UIGradient", { Color = ColorSequence.new(UI.White, grey(0.62)), Rotation = 90 }, bigCard)
local bigIcon = UI.icon(nil, {
	AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 10), Size = UDim2.fromOffset(64, 64), ZIndex = 41,
}, bigCard, "🌟")
local bigText = UI.make("TextLabel", {
	Position = UDim2.fromOffset(16, 78), Size = UDim2.new(1, -32, 1, -86), BackgroundTransparency = 1, TextSize = 28,
	TextWrapped = true, TextColor3 = UI.Gold, ZIndex = 41,
}, bigCard)
local bigId = 0

local function sparkles()
	for i = 1, 16 do
		local angle = i / 16 * math.pi * 2
		local star = UI.make("TextLabel", {
			AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.42), Size = UDim2.fromOffset(34, 34),
			BackgroundTransparency = 1, TextScaled = true, Text = if i % 2 == 0 then "✨" else "⭐", ZIndex = 39,
		}, UI.gui)
		star:FindFirstChildOfClass("UIStroke"):Destroy()
		local distance = 230 + math.random(0, 80)
		TweenService:Create(star, TweenInfo.new(0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Position = UDim2.new(0.5, math.cos(angle) * distance, 0.42, math.sin(angle) * distance * 0.6),
			TextTransparency = 1, Rotation = math.random(-180, 180),
		}):Play()
		task.delay(0.9, star.Destroy, star)
	end
end

local function bigToast(text: string)
	local FX = require(script.Parent.FX) -- chargé ici : FX dépend de UI
	bigId += 1
	local id = bigId
	local icon, body = splitIcon(text)
	bigIcon.Text = icon or "🌟"
	bigText.Text = body
	big.GroupTransparency = 0
	big.Visible = true
	bigScale.Scale = 0.3
	TweenService:Create(bigScale, TweenInfo.new(0.5, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	sparkles()
	FX.confetti(80)
	FX.sound("reward", 0.8, 0.9)
	task.delay(3.2, function()
		if bigId == id then
			TweenService:Create(big, TweenInfo.new(0.4), { GroupTransparency = 1 }):Play()
			TweenService:Create(bigScale, TweenInfo.new(0.4), { Scale = 0.85 }):Play()
			task.wait(0.4)
			if bigId == id then
				big.Visible = false
			end
		end
	end)
end

-- Message temporaire. kind : "reward" (doré), "warning" (orange), "success" (vert), "info"/rien (cyan),
-- "big" (plein centre, pour les gros gains).
function UI.toast(text: string, kind: string?)
	if kind == "big" then
		bigToast(text)
		return
	end
	local style = KINDS[kind or ""] or KINDS.info
	local icon, body = splitIcon(text)
	toastCount += 1
	sfx("pop", 0.25, if kind == "warning" then 0.8 elseif kind == "reward" then 1.5 else 1.25)

	local group = UI.make("CanvasGroup", {
		Size = UDim2.fromOffset(TOAST_SIZE.X.Offset, 0), BackgroundTransparency = 1, GroupTransparency = 1,
		LayoutOrder = -toastCount, ZIndex = 20,
	}, stack)
	local pill = UI.make("Frame", {
		Position = UDim2.fromOffset(40, 3), Size = UDim2.new(1, -6, 1, -6), BackgroundColor3 = UI.Ink, BackgroundTransparency = 0.12,
		ZIndex = 20,
	}, group)
	pill.UICorner.CornerRadius = UDim.new(0.5, 0)
	UI.make("UIStroke", { Color = style.color, Thickness = 3 }, pill)
	local round = UI.make("Frame", {
		AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 6, 0.5, 0), Size = UDim2.fromOffset(38, 38),
		BackgroundColor3 = style.color, ZIndex = 21,
	}, pill)
	round.UICorner.CornerRadius = UDim.new(0.5, 0)
	UI.make("UIStroke", { Color = UI.Ink, Thickness = 2 }, round)
	UI.icon(nil, { Position = UDim2.fromOffset(6, 6), Size = UDim2.fromOffset(26, 26), ZIndex = 22 }, round, icon or style.icon)
	UI.make("TextLabel", {
		Position = UDim2.fromOffset(52, 0), Size = UDim2.new(1, -64, 1, 0), BackgroundTransparency = 1, TextSize = 18,
		TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, Text = body, ZIndex = 22,
	}, pill)

	local entry = { group = group }
	table.insert(toasts, entry)
	while #toasts > MAX_TOASTS do
		dismiss(toasts[1])
	end
	local info = TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
	TweenService:Create(group, info, { Size = TOAST_SIZE, GroupTransparency = 0 }):Play()
	TweenService:Create(pill, info, { Position = UDim2.fromOffset(3, 3) }):Play()
	task.delay(TOAST_SECONDS, dismiss, entry)
end

-- Réponse du serveur à une demande : affiche la raison d'un refus.
function UI.feedback(response, successText: string?)
	if response.ok then
		if successText then
			UI.toast(successText, "success")
		end
	else
		UI.toast(response.reason or "Action impossible.", "warning")
	end
	return response.ok
end

Net.on("Notify", function(text, kind)
	UI.toast(text, kind)
end)

return UI
