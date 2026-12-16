-- Kit d'interface : reproduction en Roblox du système visuel des maquettes Figma (references/figma/01-systeme-composants.png).
-- Base de conception 1920 × 1080 : toutes les tailles sont celles des maquettes, en pixels.
-- Encre #0B1533 pour contours et ombres ; LuckiestGuy (titres, impact, boutons) ; FredokaOne (valeurs, textes).
-- Texte : blanc, contour encre (taille / 11), ombre dure décalée vers le bas (taille / 14).
-- Relief : dégradé vertical, contour encre, rebord inférieur dur, reflet blanc 50 % en haut, ombre interne noire 22 % en bas.

local GuiService = game:GetService("GuiService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage.Shared
local Audio = require(Shared.Config.Audio)
local Format = require(Shared.Format)
local GameConfig = require(Shared.GameConfig)
local Net = require(Shared.Net)
local Tween = require(script.Parent.Tween)

local UIKit = {}

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local function hex(h: number)
	return Color3.fromRGB(bit32.rshift(h, 16), bit32.band(bit32.rshift(h, 8), 255), bit32.band(h, 255))
end
UIKit.hex = hex

UIKit.Font = Font.fromEnum(Enum.Font.FredokaOne)
UIKit.TitleFont = Font.fromEnum(Enum.Font.LuckiestGuy)
UIKit.Ink = hex(0x0B1533)
UIKit.White = Color3.new(1, 1, 1)
UIKit.Gold = hex(0xFFD84A) -- prix
UIKit.IncomeGreen = hex(0x9BFF6E)

-- Dégradés { haut, bas } des maquettes.
UIKit.Colors = {
	green = { hex(0x8CF55A), hex(0x25AE2C) },
	blue = { hex(0x62CEFF), hex(0x1C6BE0) },
	red = { hex(0xFF7070), hex(0xD2283A) },
	orange = { hex(0xFFC64D), hex(0xFF7417) },
	purple = { hex(0xCC8EFF), hex(0x7630EE) },
	pink = { hex(0xFF92D4), hex(0xDE3297) },
	gray = { hex(0xC3CAD6), hex(0x7D889A) }, -- désactivé
	window = { hex(0x3C82FF), hex(0x1D4CC8) },
	header = { hex(0x6BE8FF), hex(0x1FA2F0) },
	pill = { hex(0x24398A), hex(0x121F52) },
	coin = { hex(0xFFE27A), hex(0xFFAA1F) },
	aqua = { hex(0x7FD8FF), hex(0x1C6BE0) },
	income = { hex(0x9BFF6E), hex(0x25AE2C) },
	badge = { hex(0xFF5A5A), hex(0xD9182A) },
	tabOn = { hex(0xFFE36B), hex(0xFF9F1C) },
	tabOff = { hex(0x4A6AD0), hex(0x2B3F94) },
	card = { hex(0x26408F), hex(0x141F55) },
	fire = { hex(0xFFB15A), hex(0xE5292F) }, -- bouton TIRER !
	gold = { hex(0xFFE36B), hex(0xFF9F1C) },
	yellow = { hex(0xFFF08A), hex(0xFFB22E) },
	cyan = { hex(0x6BE8FF), hex(0x1FA2F0) },
	dark = { hex(0x24398A), hex(0x121F52) },
}

-- Dégradé à partir d'une couleur quelconque (raretés, cannes).
function UIKit.tint(color: Color3)
	local h, s, v = color:ToHSV()
	return { Color3.fromHSV(h, s * 0.7, math.min(1, v * 1.12)), Color3.fromHSV(h, math.min(1, s * 1.1), v * 0.78) }
end

local function colorsOf(color): { Color3 }
	if type(color) == "string" then
		return UIKit.Colors[color] or UIKit.Colors.blue
	elseif typeof(color) == "Color3" then
		return UIKit.tint(color)
	end
	return color
end
UIKit.colorsOf = colorsOf

function UIKit.make(className: string, props, parent: Instance?)
	local inst = Instance.new(className)
	for k, v in props or {} do
		inst[k] = v
	end
	if parent then
		inst.Parent = parent
	end
	return inst
end
local make = UIKit.make

function UIKit.corner(parent: Instance, radius: number?)
	return make("UICorner", { CornerRadius = UDim.new(0, radius or 22) }, parent)
end

function UIKit.stroke(parent: Instance, thickness: number?, color: Color3?)
	return make("UIStroke", { Thickness = thickness or 4, Color = color or UIKit.Ink, ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		LineJoinMode = Enum.LineJoinMode.Round }, parent)
end

function UIKit.gradient(parent: Instance, colors, rotation: number?)
	colors = colorsOf(colors)
	return make("UIGradient", { Rotation = rotation or 90, Color = ColorSequence.new(colors[1], colors[2]) }, parent)
end

-- Arc-en-ciel du Mythique : UIGradient qui tourne en continu.
function UIKit.rainbow(parent: Instance, speed: number?)
	local keys = {}
	for i, color in GameConfig.Rainbow do
		table.insert(keys, ColorSequenceKeypoint.new((i - 1) / (#GameConfig.Rainbow - 1), color))
	end
	local gradient = make("UIGradient", { Color = ColorSequence.new(keys) }, parent)
	Tween.every(parent, function(t)
		gradient.Rotation = (t * (speed or 60)) % 360
	end)
	return gradient
end

---------------------------------------------------------------- Sons

local soundCache = {}
function UIKit.sound(name: string, pitch: number?, volume: number?)
	local def = Audio.Sounds[name]
	if not def then
		return
	end
	local sound = soundCache[name]
	if not sound then
		sound = make("Sound", { SoundId = def.id, Volume = def.volume or 0.5 }, SoundService)
		soundCache[name] = sound
	end
	if pitch or def.pitch then
		-- une copie par lecture quand la hauteur change (sons superposés)
		local copy = sound:Clone()
		copy.PlaybackSpeed = (def.pitch or 1) * (pitch or 1)
		copy.Volume = volume or def.volume or 0.5
		copy.Parent = SoundService
		copy:Play()
		copy.Ended:Once(function()
			copy:Destroy()
		end)
		task.delay(6, function()
			if copy.Parent then
				copy:Destroy()
			end
		end)
		return copy
	end
	sound.Volume = volume or def.volume or 0.5
	sound.TimePosition = 0
	sound:Play()
	return sound
end

---------------------------------------------------------------- Calques et échelle

-- Chaque calque = un ScreenGui plein écran + un cadre « Root » mis à l'échelle (UIScale) qui couvre tout l'écran.
UIKit.Base = Vector2.new(1920, 1080)
UIKit.scale = 1
local roots = {}

local function computeScale(): number
	local size = workspace.CurrentCamera.ViewportSize
	return math.clamp(math.min(size.X / UIKit.Base.X, size.Y / UIKit.Base.Y), 0.36, 1.2)
end

local function applyScale(root: Frame)
	local s = UIKit.scale
	root.Size = UDim2.fromScale(1 / s, 1 / s)
	root.UIScale.Scale = s
end

function UIKit.layer(name: string, order: number): Frame
	local gui = make("ScreenGui", { Name = name, IgnoreGuiInset = true, ResetOnSpawn = false, DisplayOrder = order,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling }, playerGui)
	local root = make("Frame", { Name = "Root", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
		BackgroundTransparency = 1 }, gui)
	make("UIScale", {}, root)
	table.insert(roots, root)
	applyScale(root)
	return root
end

local function rescale()
	UIKit.scale = computeScale()
	for _, root in roots do
		applyScale(root)
	end
end
UIKit.scale = computeScale()
workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(rescale)

UIKit.hud = UIKit.layer("Hud", 1)
UIKit.windows = UIKit.layer("Windows", 5)
UIKit.fx = UIKit.layer("Fx", 10)
UIKit.top = UIKit.layer("Top", 20) -- notifications

UIKit.touch = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled

---------------------------------------------------------------- Textes

-- Texte à ombre dure : le libellé renvoyé est l'ombre (copie encre) ; le texte blanc (« Face ») est son enfant,
-- décalé vers le haut de taille / 14. Ainsi l'ombre reste derrière, suit les échelles, rotations et listes.
-- Le libellé se manipule comme un TextLabel normal : Text, TextColor3 (redirigé vers la face), TextTransparency…
local FACE_SYNC = { "Text", "TextSize", "FontFace", "TextXAlignment", "TextYAlignment", "TextScaled", "TextWrapped", "RichText", "LineHeight",
	"MaxVisibleGraphemes", "TextTruncate" }

-- Texte blanc, contour encre (taille / 11) et ombre dure. props passés tels quels, plus :
--   title = true (LuckiestGuy), shadow = false, gradient = { haut, bas } ou "rainbow", color = Color3.
-- label.Face = le texte visible (y mettre un UIGradient).
function UIKit.text(parent: Instance, text: string, size: number, props)
	props = props or {}
	local thickness = math.max(1.5, size / 11)
	local offset = if props.shadow == false then 0 else math.max(1, math.floor(size / 14 + 0.5))
	local label = make("TextLabel", {
		Name = "Text", BackgroundTransparency = 1, Text = text, TextSize = size, FontFace = if props.title then UIKit.TitleFont else UIKit.Font,
		TextColor3 = UIKit.Ink, Size = UDim2.new(1, 0, 0, size + 8), RichText = true,
	})
	local labelStroke = make("UIStroke", { Thickness = thickness, Color = UIKit.Ink, LineJoinMode = Enum.LineJoinMode.Round }, label)
	local face = make("TextLabel", { Name = "Face", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Position = UDim2.fromOffset(0, -offset),
		TextColor3 = props.color or UIKit.White }, label)
	local faceStroke = make("UIStroke", { Thickness = thickness, Color = UIKit.Ink, LineJoinMode = Enum.LineJoinMode.Round }, face)
	if props.shadow == false then
		label.TextTransparency = 1
		labelStroke.Enabled = false
	end
	local shadowOn = props.shadow ~= false
	label.Changed:Connect(function(prop)
		if prop == "TextColor3" then
			if label.TextColor3 ~= UIKit.Ink then
				face.TextColor3 = label.TextColor3
				label.TextColor3 = UIKit.Ink
			end
		elseif prop == "TextTransparency" then
			if shadowOn or label.TextTransparency < 1 then
				face.TextTransparency = label.TextTransparency
				faceStroke.Transparency = label.TextTransparency
				labelStroke.Transparency = label.TextTransparency
			end
		elseif prop == "ZIndex" then
			face.ZIndex = label.ZIndex
		elseif table.find(FACE_SYNC, prop) then
			face[prop] = label[prop]
		end
	end)
	for k, v in props do
		if k ~= "title" and k ~= "shadow" and k ~= "gradient" and k ~= "color" then
			label[k] = v
		end
	end
	for _, prop in FACE_SYNC do
		face[prop] = label[prop]
	end
	face.ZIndex = label.ZIndex
	if props.gradient == "rainbow" then
		UIKit.rainbow(face)
	elseif props.gradient then
		UIKit.gradient(face, props.gradient)
	end
	label.Parent = parent
	return label
end

-- Icône des maquettes (GameConfig.Textures.Icon*). Noms : Shop, Bag, Aquarium, Rod, Coin, Fish.
local ICONS = { Shop = "🛒", Bag = "🎒", Aquarium = "🐠", Rod = "🎣", Coin = "$", Fish = "🐟" }
function UIKit.icon(parent: Instance, name: string, size: number, props)
	local tex = GameConfig.Textures["Icon" .. name]
	local icon
	if tex and tex.id ~= "" then
		icon = make("ImageLabel", { Name = "Icon", BackgroundTransparency = 1, Image = tex.id, Size = UDim2.fromOffset(size, size), ScaleType = Enum.ScaleType.Fit }, parent)
	else
		icon = make("TextLabel", { Name = "Icon", BackgroundTransparency = 1, Text = ICONS[name] or name, TextSize = size * 0.85, FontFace = UIKit.Font,
			Size = UDim2.fromOffset(size, size), TextColor3 = UIKit.White }, parent)
	end
	for k, v in props or {} do
		icon[k] = v
	end
	return icon
end

function UIKit.coin(parent: Instance, size: number, props)
	return UIKit.icon(parent, "Coin", size, props)
end

---------------------------------------------------------------- Panneaux

-- Panneau en relief. Renvoie corps, conteneur, contour, dégradé.
-- opts : color, radius, stroke, lip (rebord inférieur), shine, inner (ombre interne), size, position, anchor, name, zIndex, rotation
function UIKit.panel(parent: Instance, opts)
	opts = opts or {}
	local radius = opts.radius or 22
	local strokeW = opts.stroke or 4
	local lip = opts.lip or 7
	local z = opts.zIndex or 1
	local holder = make("Frame", { Name = opts.name or "Panel", BackgroundTransparency = 1, Size = opts.size or UDim2.fromOffset(200, 100),
		Position = opts.position or UDim2.new(), AnchorPoint = opts.anchor or Vector2.zero, ZIndex = z, Rotation = opts.rotation or 0 }, parent)
	if lip > 0 then
		local lipFrame = make("Frame", { Name = "Lip", Size = UDim2.fromScale(1, 1), Position = UDim2.fromOffset(0, lip), BackgroundColor3 = UIKit.Ink, ZIndex = z }, holder)
		UIKit.corner(lipFrame, radius)
		UIKit.stroke(lipFrame, strokeW)
	end
	local body = make("Frame", { Name = "Body", Size = UDim2.fromScale(1, 1), BackgroundColor3 = UIKit.White, ZIndex = z }, holder)
	UIKit.corner(body, radius)
	local stroke = UIKit.stroke(body, strokeW)
	local gradient = UIKit.gradient(body, opts.color or "blue")
	if opts.inner ~= false then
		-- ombre interne : noir 22 % qui monte du bas
		local inner = make("Frame", { Name = "Inner", AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.fromScale(1, 0.4),
			BackgroundColor3 = Color3.new(), ZIndex = z }, body)
		UIKit.corner(inner, radius)
		make("UIGradient", { Rotation = 90, Transparency = NumberSequence.new(1, 0.78) }, inner)
	end
	if opts.shine ~= false then
		-- reflet : blanc 50 % en haut, s'efface vers le milieu
		local inset = math.max(4, radius * 0.25)
		local shine = make("Frame", { Name = "Shine", Position = UDim2.fromOffset(inset, 3), Size = UDim2.new(1, -inset * 2, 0.42, 0),
			BackgroundColor3 = UIKit.White, ZIndex = z }, body)
		UIKit.corner(shine, math.max(2, radius - 4))
		make("UIGradient", { Rotation = 90, Transparency = NumberSequence.new(0.5, 1) }, shine)
	end
	return body, holder, stroke, gradient
end

function UIKit.recolor(body: Frame, color)
	local colors = colorsOf(color)
	local gradient = body:FindFirstChildOfClass("UIGradient")
	if gradient then
		gradient.Color = ColorSequence.new(colors[1], colors[2])
	end
end

-- Reflet qui balaie un élément.
function UIKit.sweep(body: GuiObject, period: number?, phase: number?)
	local radius = body:FindFirstChildOfClass("UICorner")
	local layer = make("Frame", { Name = "Sweep", Size = UDim2.fromScale(1, 1), BackgroundColor3 = UIKit.White, BackgroundTransparency = 0.35,
		ZIndex = body.ZIndex }, body)
	if radius then
		UIKit.corner(layer, radius.CornerRadius.Offset)
	end
	local gradient = make("UIGradient", { Rotation = 20, Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.42, 1), NumberSequenceKeypoint.new(0.5, 0.25),
		NumberSequenceKeypoint.new(0.58, 1), NumberSequenceKeypoint.new(1, 1),
	}) }, layer)
	period = period or 4
	Tween.every(layer, function(t)
		local k = ((t + (phase or 0)) % period) / period
		-- le balayage dure le premier tiers de la période, puis repos
		gradient.Offset = Vector2.new(-1.2 + math.min(k * 3, 1) * 2.4, 0)
	end)
	return layer
end

-- Animation au survol (×1,06 et ±2°) et au clic (0,9 -> 1) d'un conteneur.
function UIKit.pressable(holder: GuiObject, hit: GuiButton, onActivated: () -> ())
	local scale = make("UIScale", { Name = "PressScale" }, holder)
	local baseRotation = holder.Rotation
	hit.MouseEnter:Connect(function()
		Tween.play(scale, 0.12, { Scale = 1.06 }, Tween.Back, Tween.Out)
		Tween.play(holder, 0.12, { Rotation = baseRotation + (if math.random() < 0.5 then -2 else 2) }, Tween.Back, Tween.Out)
		UIKit.sound("hover")
	end)
	hit.MouseLeave:Connect(function()
		Tween.play(scale, 0.15, { Scale = 1 }, Tween.Back, Tween.Out)
		Tween.play(holder, 0.15, { Rotation = baseRotation }, Tween.Back, Tween.Out)
	end)
	hit.MouseButton1Down:Connect(function()
		Tween.play(scale, 0.06, { Scale = 0.9 })
	end)
	hit.Activated:Connect(function()
		Tween.play(scale, 0.22, { Scale = 1 }, Tween.Back, Tween.Out)
		onActivated()
	end)
	return scale
end

---------------------------------------------------------------- Boutons

-- Bouton : coins 22, contour 4, rebord 7, LuckiestGuy. Désactivé : gris, tremble au clic.
-- opts : text, textSize, color, size, position, anchor, radius, stroke, lip, price (icône pièce à gauche), icon, onClick, onDisabled, shine, name, zIndex
function UIKit.button(parent: Instance, opts)
	local body, holder = UIKit.panel(parent, {
		color = opts.color or "green", size = opts.size or UDim2.fromOffset(200, 64), position = opts.position, anchor = opts.anchor,
		radius = opts.radius or 22, stroke = opts.stroke or 4, lip = opts.lip or 7, name = opts.name or "Button", zIndex = opts.zIndex, rotation = opts.rotation,
	})
	local size = opts.textSize or 30
	local row = make("Frame", { Name = "Row", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = body.ZIndex }, body)
	make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center,
		VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, row)
	local iconName = if opts.price then "Coin" else opts.icon
	local icon
	if iconName then
		icon = UIKit.icon(row, iconName, math.floor(size * 1.25), { LayoutOrder = 1 })
	end
	local label
	if opts.text or opts.price then
		label = UIKit.text(row, opts.text or Format.thousands(opts.price), size, { title = true, Size = UDim2.new(0, 0, 0, size + 6), AutomaticSize = Enum.AutomaticSize.X,
			LayoutOrder = 2, shadow = opts.textShadow })
	end
	local hit = make("TextButton", { Name = "Hit", Text = "", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 1, opts.lip or 7),
		ZIndex = (opts.zIndex or 1) + 50, AutoButtonColor = false }, holder)
	local self = { holder = holder, body = body, label = label, icon = icon, enabled = true, color = opts.color or "green" }
	local sweepLayer = if opts.shine then UIKit.sweep(body, 2.5) else nil

	function self:setEnabled(enabled: boolean)
		self.enabled = enabled
		UIKit.recolor(body, if enabled then self.color else "gray")
		if sweepLayer then
			sweepLayer.Visible = enabled
		end
	end
	function self:setText(text: string)
		if label then
			label.Text = text
		end
	end
	function self:setPrice(price: number)
		if label then
			label.Text = Format.thousands(price)
		end
		if self.icon then
			self.icon.Visible = true
		end
	end
	function self:showIcon(on: boolean)
		if self.icon then
			self.icon.Visible = on
		end
	end
	function self:setColor(color)
		self.color = color
		if self.enabled then
			UIKit.recolor(body, color)
		end
	end
	UIKit.pressable(holder, hit, function()
		if not self.enabled then
			UIKit.sound("error")
			Tween.shake(holder, 7)
			if opts.onDisabled then
				opts.onDisabled()
			end
			return
		end
		UIKit.sound("click")
		if opts.onClick then
			task.spawn(opts.onClick, self)
		end
	end)
	return self
end

-- Confirmation en deux temps sur le même bouton (vente d'un poisson précieux) : le 1er clic le passe en rouge avec
-- text pendant 3 s et renvoie faux ; un 2e clic sur la même cible (key) renvoie vrai. Ailleurs : vrai tout de suite.
function UIKit.confirm(btn, key: string, text: string): boolean
	local function restore()
		local saved = btn.armed
		btn.armed = nil
		if saved then
			btn:setColor(saved.color)
			btn:setText(saved.text)
			btn:showIcon(saved.icon)
		end
	end
	if btn.armed and btn.armed.key == key then
		restore()
		return true
	end
	restore()
	btn.armed = { key = key, color = btn.color, text = if btn.label then btn.label.Text else "", icon = btn.icon ~= nil and btn.icon.Visible }
	btn:setColor("red")
	btn:setText(text)
	btn:showIcon(false)
	Tween.shake(btn.holder, 6)
	local armed = btn.armed
	task.delay(3, function()
		if btn.armed == armed then
			restore()
		end
	end)
	return false
end

-- Bouton fermer : cercle de 72, dégradé rouge, contour 5, « X » LuckiestGuy 40. Le X tourne au survol.
function UIKit.closeButton(parent: Instance, onClick)
	local btn = UIKit.button(parent, { color = "red", size = UDim2.fromOffset(72, 72), radius = 36, stroke = 5, lip = 6, text = "X", textSize = 40,
		anchor = Vector2.new(0.5, 0.5), position = UDim2.new(1, -14, 0, 14), onClick = onClick, name = "Close", zIndex = 20 })
	btn.holder.Hit.MouseEnter:Connect(function()
		Tween.play(btn.label, 0.18, { Rotation = 90 }, Tween.Back, Tween.Out)
	end)
	btn.holder.Hit.MouseLeave:Connect(function()
		Tween.play(btn.label, 0.18, { Rotation = 0 }, Tween.Back, Tween.Out)
	end)
	return btn
end

---------------------------------------------------------------- Pastille « ! »

-- Cercle de 40, #FF5A5A -> #D9182A, contour 4. Pulse en continu.
function UIKit.badge(parent: Instance, size: number?)
	size = size or 40
	local badge = make("Frame", { Name = "Badge", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(1, -8, 0, 8), Size = UDim2.fromOffset(size, size),
		BackgroundColor3 = UIKit.White, Visible = false, ZIndex = 40 }, parent)
	UIKit.corner(badge, size)
	UIKit.stroke(badge, 4)
	UIKit.gradient(badge, "badge")
	UIKit.text(badge, "!", size * 0.75, { title = true, Size = UDim2.fromScale(1, 1), Position = UDim2.fromOffset(0, 2), ZIndex = 41 })
	local scale = make("UIScale", {}, badge)
	Tween.every(badge, function(t)
		-- 1 -> 1,18 -> 1 en 0,7 s, avec léger balancement ; attribut Urgent (sac plein) : plus fort et plus vite
		local urgent = badge:GetAttribute("Urgent") == true
		local period = if urgent then 0.45 else 0.7
		local k = math.abs(math.sin(t * math.pi / period))
		scale.Scale = 1 + (if urgent then 0.35 else 0.18) * k * k
		badge.Rotation = math.sin(t * (if urgent then 9 else 5)) * (if urgent then 12 else 6)
	end)
	return badge
end

---------------------------------------------------------------- Raretés

-- Étiquette de rareté (pilule à la couleur de la rareté, contour encre ; arc-en-ciel qui tourne pour le Mythique).
function UIKit.rarityTag(parent: Instance, rarityId: string, height: number?, props)
	local rarity = GameConfig.RaritiesById[rarityId]
	height = height or 34
	local text = Format.upper(rarity.name)
	local width = math.floor(#text * height * 0.42 + height * 0.9)
	local body, holder = UIKit.panel(parent, { color = rarity.color, size = UDim2.fromOffset(width, height), radius = math.floor(height * 0.3),
		stroke = math.max(2.5, height / 10), lip = math.floor(height / 8), name = "RarityTag" })
	if rarity.rainbow then
		body.UIGradient:Destroy()
		UIKit.rainbow(body, 40)
	end
	UIKit.text(body, text, math.floor(height * 0.62), { title = true, Size = UDim2.fromScale(1, 1), Position = UDim2.fromOffset(0, 2) })
	for k, v in props or {} do
		holder[k] = v
	end
	return holder, body
end

-- Carrés de places (1 / 1 / 2 / 2 / 3 / 4) suivis de « N place(s) ».
function UIKit.slots(parent: Instance, count: number, size: number?, props)
	size = size or 16
	local row = make("Frame", { Name = "Slots", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, size + 4) }, parent)
	make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center,
		VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }, row)
	for i = 1, count do
		local sq = make("Frame", { Size = UDim2.fromOffset(size * 0.7, size * 0.7), BackgroundColor3 = UIKit.White, LayoutOrder = i }, row)
		UIKit.corner(sq, 3)
		UIKit.stroke(sq, 2)
	end
	UIKit.text(row, string.format("%d place%s", count, if count > 1 then "s" else ""), size, { Size = UDim2.new(0, 0, 0, size + 4),
		AutomaticSize = Enum.AutomaticSize.X, LayoutOrder = 99 })
	for k, v in props or {} do
		row[k] = v
	end
	return row
end

-- Carte poisson : 220 × 290, fond #26408F -> #141F55, bordure 6 de la couleur de la rareté (lueur à partir de Rare),
-- halo flou derrière le poisson, étiquette de rareté qui déborde en haut, nom, poids, places, prix en or.
-- opts : species (GameConfig.Fish), weight, value, slots, view(frame) pour dessiner le poisson, size, onClick
function UIKit.fishCard(parent: Instance, opts)
	local species = opts.species
	local rarity = GameConfig.RaritiesById[species.rarity]
	local W, H = 220, 290
	local holder = make("Frame", { Name = "FishCard", BackgroundTransparency = 1, Size = opts.size or UDim2.fromOffset(W, H) }, parent)
	if rarity.order >= 3 then
		-- lueur extérieure
		local glow = make("ImageLabel", { Name = "Glow", BackgroundTransparency = 1, Image = GameConfig.texture("Glow"), ImageColor3 = rarity.color,
			AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(1, 90, 1, 90), ImageTransparency = 0.35 }, holder)
		Tween.every(glow, function(t)
			glow.ImageTransparency = 0.3 + 0.15 * math.sin(t * 3)
		end)
	end
	local body = UIKit.panel(holder, { color = "card", size = UDim2.fromScale(1, 1), radius = 26, stroke = 6, lip = 8, shine = false })
	local border = body.UIStroke
	if rarity.rainbow then
		border.Color = UIKit.White
		UIKit.rainbow(border, 90)
	else
		border.Color = rarity.color
	end
	-- halo derrière le poisson
	local halo = make("ImageLabel", { Name = "Halo", BackgroundTransparency = 1, Image = GameConfig.texture("Glow"), ImageColor3 = rarity.color,
		ImageTransparency = 0.25, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, 98), Size = UDim2.fromOffset(190, 150) }, body)
	local view = make("Frame", { Name = "View", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, 96),
		Size = UDim2.fromOffset(180, 120) }, body)
	if opts.view then
		opts.view(view)
	else
		UIKit.icon(view, "Fish", 110, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), ImageColor3 = species.color })
	end
	-- textes de la carte (lisibles sur téléphone : peu de lignes, assez grosses) : nom, poids · places, revenu, prix
	local nameLabel = UIKit.text(body, species.name, 24, { Position = UDim2.fromOffset(6, 160), Size = UDim2.new(1, -12, 0, 28), TextScaled = true })
	make("UITextSizeConstraint", { MaxTextSize = 24 }, nameLabel)
	local slots = opts.slots or 1
	local sizeLabel = UIKit.text(body, string.format("%s · %d place%s", Format.kg(opts.weight), slots, if slots > 1 then "s" else ""), 24,
		{ Position = UDim2.fromOffset(6, 187), Size = UDim2.new(1, -12, 0, 28), color = Color3.fromRGB(205, 220, 255), TextScaled = true })
	make("UITextSizeConstraint", { MaxTextSize = 24 }, sizeLabel)
	if opts.income then
		UIKit.text(body, "+" .. Format.rate(opts.income) .. " /s", 24, { Position = UDim2.fromOffset(0, 214), Size = UDim2.new(1, 0, 0, 28),
			color = UIKit.IncomeGreen })
	end
	local price = make("Frame", { Name = "Price", BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 244), Size = UDim2.new(1, 0, 0, 34) }, body)
	make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center,
		VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, price)
	UIKit.coin(price, 30, { LayoutOrder = 1 })
	UIKit.text(price, Format.thousands(opts.value), 26, { Size = UDim2.new(0, 0, 0, 32), AutomaticSize = Enum.AutomaticSize.X, color = UIKit.Gold, LayoutOrder = 2 })
	UIKit.rarityTag(holder, species.rarity, 30, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, 2), ZIndex = 5 })
	local self = { holder = holder, body = body, halo = halo, view = view, border = border, selected = false }
	if opts.onClick then
		local hit = make("TextButton", { Name = "Hit", Text = "", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 60 }, holder)
		UIKit.pressable(holder, hit, function()
			UIKit.sound("click")
			opts.onClick(self)
		end)
	end
	-- sélection : coche verte + contour blanc épais
	local check = make("Frame", { Name = "Check", Visible = false, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(1, -10, 0, 10),
		Size = UDim2.fromOffset(44, 44), BackgroundColor3 = UIKit.White, ZIndex = 50 }, holder)
	UIKit.corner(check, 22)
	UIKit.stroke(check, 4)
	UIKit.gradient(check, "green")
	UIKit.text(check, "✓", 30, { Size = UDim2.fromScale(1, 1) })
	function self:setSelected(on: boolean)
		self.selected = on
		check.Visible = on
		if on then
			Tween.punch(check, 1.4, 0.25)
		end
	end
	return self
end

---------------------------------------------------------------- Barres

-- Barre à rayures qui défilent. :set(fraction, texte). opts : size, position, anchor, color, radius, textSize, name, track (couleur du fond)
function UIKit.bar(parent: Instance, opts)
	local radius = opts.radius or 10
	local holder = make("Frame", { Name = opts.name or "Bar", Size = opts.size, Position = opts.position or UDim2.new(), AnchorPoint = opts.anchor or Vector2.zero,
		BackgroundColor3 = opts.track or hex(0x0A1D5C) }, parent)
	UIKit.corner(holder, radius)
	UIKit.stroke(holder, opts.stroke or 3)
	local fill = make("Frame", { Name = "Fill", Size = UDim2.fromScale(0, 1), BackgroundColor3 = UIKit.White, ClipsDescendants = true }, holder)
	UIKit.corner(fill, radius)
	UIKit.gradient(fill, opts.color or "green")
	local stripes = make("Frame", { Name = "Stripes", Size = UDim2.new(1, 80, 1, 0), BackgroundTransparency = 1 }, fill)
	local stripesTex = GameConfig.texture("Stripes")
	if stripesTex ~= "" then
		make("ImageLabel", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Image = stripesTex, ImageTransparency = 0.72,
			ScaleType = Enum.ScaleType.Tile, TileSize = UDim2.fromOffset(40, 40) }, stripes)
	end
	Tween.every(stripes, function(t)
		stripes.Position = UDim2.fromOffset(-((t * 30) % 40) - 40, 0)
	end)
	-- reflet sur le remplissage
	local shine = make("Frame", { Name = "Shine", Size = UDim2.new(1, 0, 0.45, 0), BackgroundColor3 = UIKit.White }, fill)
	make("UIGradient", { Rotation = 90, Transparency = NumberSequence.new(0.55, 1) }, shine)
	local label = UIKit.text(holder, "", opts.textSize or 18, { Size = UDim2.fromScale(1, 1) })
	local self = { holder = holder, body = holder, fill = fill, label = label }
	function self:set(fraction: number, text: string?, instant: boolean?)
		local size = UDim2.fromScale(math.clamp(fraction, 0, 1), 1)
		-- un remplissage presque vide laisse déborder les rayures (coins arrondis plus larges que lui)
		fill.Visible = fraction > 0.03
		if instant then
			fill.Size = size
		else
			Tween.play(fill, 0.5, { Size = size }, Tween.Back, Tween.Out)
		end
		if text then
			label.Text = text
		end
	end
	return self
end

-- Compteur qui défile : label.Text = format(valeur) pendant 0,5 s à chaque changement.
function UIKit.counter(label: TextLabel, format: (number) -> string, time: number?)
	local self = { value = 0, shown = 0 }
	local cancel
	function self:set(value: number, instant: boolean?)
		self.value = value
		if cancel then
			cancel()
		end
		if instant then
			self.shown = value
			label.Text = format(value)
			return
		end
		cancel = Tween.value(self.shown, value, time or 0.5, function(v)
			self.shown = v
			label.Text = format(v)
		end)
	end
	return self
end

---------------------------------------------------------------- Fenêtres

local dim = make("Frame", { Name = "Dim", Size = UDim2.fromScale(1, 1), BackgroundColor3 = UIKit.Ink, BackgroundTransparency = 1, Visible = false, Active = true, ZIndex = 0 },
	UIKit.windows.Parent)
local blur = make("BlurEffect", { Name = "UIBlur", Size = 0, Enabled = true }, Lighting)
local current = nil
UIKit.windowChanged = Instance.new("BindableEvent")

function UIKit.isOpen(): boolean
	return current ~= nil
end

-- Fenêtre : corps #3C82FF -> #1D4CC8 (coins 42, contour 7, rebord 14), en-tête cyan de 104 et ligne encre de 6,
-- contenu #0A1D5C à 60 % (coins 28), icône de 180 qui déborde en haut à gauche inclinée de 10°, titre LuckiestGuy 68,
-- bouton fermer en haut à droite, inclinaison −1,5°, onglets verticaux qui débordent à droite.
-- opts : title, icon, size, header (dégradé de l'en-tête), tabs = { { id, text } }, onTab(id), onOpen, onClose
function UIKit.window(opts)
	local size = opts.size or Vector2.new(1400, 820)
	-- La fenêtre est dessinée dans un CanvasGroup : Roblox ne découpe pas (ClipsDescendants) le contenu d'un cadre incliné,
	-- alors qu'un CanvasGroup découpe à plat puis s'incline en entier. Marges : icône, onglets et bouton fermer qui débordent.
	local M = { l = 140, t = 120, r = if opts.tabs then 240 else 70, b = 40 }
	local group = make("CanvasGroup", { Name = opts.title, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, (M.r - M.l) / 2, 0.53, (M.b - M.t) / 2),
		Size = UDim2.fromOffset(size.X + M.l + M.r, size.Y + M.t + M.b), BackgroundTransparency = 1, Visible = false }, UIKit.windows)
	local body, inner = UIKit.panel(group, {
		color = "window", size = UDim2.fromOffset(size.X, size.Y), position = UDim2.fromOffset(M.l, M.t),
		radius = 42, stroke = 7, lip = 14, name = "Panel", zIndex = 2, shine = false,
	})
	local holder = group
	local scale = make("UIScale", { Scale = 0 }, holder)
	-- écrans étroits (tablette 4:3) : la fenêtre et ses onglets débordaient à droite ; on la réduit pour qu'elle tienne
	local function fit(): number
		local width = workspace.CurrentCamera.ViewportSize.X / UIKit.scale
		return math.min(1, (width - math.abs(M.r - M.l) - 20) / group.Size.X.Offset)
	end
	-- en-tête : haut arrondi, bas droit (complément au même dégradé), ligne encre dessous
	local headerColors = colorsOf(opts.header or "header")
	-- un seul cadre arrondi plus haut que l'en-tête, découpé à 104 : haut arrondi, bas droit, sans jointure
	local header = make("Frame", { Name = "Header", Size = UDim2.new(1, 0, 0, 104), BackgroundTransparency = 1, ZIndex = 3 }, body)
	local headerClip = make("Frame", { Name = "Clip", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ClipsDescendants = true, ZIndex = 0 }, header)
	local headerFill = make("Frame", { Name = "Fill", Size = UDim2.new(1, 0, 0, 150), BackgroundColor3 = UIKit.White, ZIndex = 0 }, headerClip)
	UIKit.corner(headerFill, 36)
	local function headerGradient(cs)
		return ColorSequence.new({ ColorSequenceKeypoint.new(0, cs[1]), ColorSequenceKeypoint.new(104 / 150, cs[2]), ColorSequenceKeypoint.new(1, cs[2]) })
	end
	make("UIGradient", { Rotation = 90, Color = headerGradient(headerColors) }, headerFill)
	local headerShine = make("Frame", { Name = "Shine", Position = UDim2.fromOffset(30, 4), Size = UDim2.new(1, -60, 0, 40), BackgroundColor3 = UIKit.White, ZIndex = 0 }, header)
	UIKit.corner(headerShine, 20)
	make("UIGradient", { Rotation = 90, Transparency = NumberSequence.new(0.5, 1) }, headerShine)
	make("Frame", { Name = "Line", Position = UDim2.fromOffset(0, 104), Size = UDim2.new(1, 0, 0, 6), BackgroundColor3 = UIKit.Ink, BorderSizePixel = 0, ZIndex = 3 }, body)
	local icon = UIKit.icon(inner, opts.icon or "Shop", 180, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(60, 22), Rotation = -10, ZIndex = 30 })
	local shift = 0
	local layoutTitle
	Tween.every(icon, function(t)
		icon.Rotation = -10 + math.sin(t * 1.8) * 4
		icon.Position = UDim2.fromOffset(60 + shift, 22 + math.sin(t * 2.4) * 4)
	end)
	local title = UIKit.text(header, opts.title, 68, { title = true, Position = UDim2.fromOffset(165, 14), Size = UDim2.new(1, -380, 0, 80),
		TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 4 })
	local self = { holder = holder, body = body, scale = scale, header = header, title = title, icon = icon }
	-- petits écrans : les boutons Roblox (en haut à gauche) recouvrent l'en-tête ; icône et titre passent à leur droite
	function layoutTitle()
		local free = GuiService.TopbarInset
		local s = UIKit.scale * fit()
		local at = holder.Position
		local corner = UIKit.windows.AbsoluteSize * Vector2.new(at.X.Scale, at.Y.Scale) + Vector2.new(at.X.Offset, at.Y.Offset) * UIKit.scale
			+ (Vector2.new(M.l, M.t) - Vector2.new(holder.Size.X.Offset, holder.Size.Y.Offset) / 2) * s
		shift = if corner.Y < free.Max.Y and corner.X < free.Min.X then (free.Min.X - corner.X) / s + 40 else 0
		title.Position = UDim2.fromOffset(165 + shift, 14)
	end
	-- change l'en-tête (couleur, titre, icône) : un onglet peut avoir sa propre couleur
	function self:setHeader(color, text: string?, iconName: string?)
		local cs = colorsOf(color)
		headerFill.UIGradient.Color = headerGradient(cs)
		if text then
			title.Text = text
		end
		local tex = iconName and GameConfig.Textures["Icon" .. iconName]
		if tex and icon:IsA("ImageLabel") then
			icon.Image = tex.id
		end
	end
	UIKit.closeButton(inner, function()
		self:close()
	end)
	-- contenu
	local content = make("Frame", { Name = "Content", Position = UDim2.fromOffset(28, 132), Size = UDim2.new(1, -56, 1, -158),
		BackgroundColor3 = hex(0x0A1D5C), BackgroundTransparency = 0.4, ZIndex = 3 }, body)
	UIKit.corner(content, 28)
	self.content = content

	-- onglets verticaux qui débordent à droite : actif 210 × 86 or, inactif 190 × 74 bleu
	if opts.tabs then
		local column = make("Frame", { Name = "Tabs", Position = UDim2.new(1, -40, 0, 150), Size = UDim2.new(0, 220, 1, -170),
			BackgroundTransparency = 1, ZIndex = 3 }, inner)
		self.tabs = {}
		for i, tab in opts.tabs do
			local y = (i - 1) * 100
			local btn = UIKit.button(column, { text = tab.text, textSize = 28, color = "tabOff", size = UDim2.fromOffset(190, 74),
				position = UDim2.fromOffset(0, y), radius = 22, stroke = 5, lip = 7, zIndex = 1, name = tab.id, onClick = function()
					self:selectTab(tab.id)
				end })
			self.tabs[tab.id] = { button = btn, y = y }
		end
		function self:selectTab(id: string)
			self.tab = id
			for tabId, tab in self.tabs do
				local active = tabId == id
				tab.button:setColor(if active then "tabOn" else "tabOff")
				Tween.play(tab.button.holder, 0.22, { Size = if active then UDim2.fromOffset(210, 86) else UDim2.fromOffset(190, 74),
					Position = UDim2.fromOffset(if active then 10 else 0, tab.y - (if active then 6 else 0)) }, Tween.Back, Tween.Out)
			end
			if opts.onTab then
				opts.onTab(id)
			end
		end
	end

	local openId = 0
	function self:open()
		if self.open_ then
			return
		end
		if current and current ~= self then
			current:close(true)
		end
		current = self
		self.open_ = true
		openId += 1
		local myId = openId
		UIKit.sound("open")
		-- 1) fond flouté et assombri en 0,2 s ; 2) échelle 0 -> 1,1 -> 1 avec inclinaison −6° -> 0°
		-- (à plat une fois ouverte : Roblox ignore ClipsDescendants sous un ancêtre tourné, la grille débordait)
		dim.Visible = true
		Tween.play(dim, 0.2, { BackgroundTransparency = 0.45 })
		Tween.play(blur, 0.2, { Size = 16 })
		holder.Visible = true
		layoutTitle()
		holder.Rotation = -6
		scale.Scale = 0
		task.delay(if dim.BackgroundTransparency < 0.6 then 0 else 0.2, function()
			if not self.open_ or openId ~= myId then
				return
			end
			Tween.play(scale, 0.22, { Scale = 1.1 * fit() }, Tween.Back, Tween.Out)
			Tween.play(holder, 0.34, { Rotation = 0 }, Tween.Back, Tween.Out)
			task.delay(0.22, function()
				if self.open_ and openId == myId then
					Tween.play(scale, 0.12, { Scale = fit() })
				end
			end)
		end)
		if opts.onOpen then
			opts.onOpen()
		end
		UIKit.windowChanged:Fire()
	end

	function self:close(switching: boolean?)
		if not self.open_ then
			return
		end
		self.open_ = false
		if current == self then
			current = nil
		end
		UIKit.sound("close")
		Tween.play(scale, 0.15, { Scale = 0 }, Tween.Back, Tween.In)
		Tween.play(holder, 0.15, { Rotation = 4 })
		task.delay(0.15, function()
			if not self.open_ then
				holder.Visible = false
			end
		end)
		if not switching then
			Tween.play(dim, 0.15, { BackgroundTransparency = 1 })
			Tween.play(blur, 0.15, { Size = 0 })
			task.delay(0.16, function()
				if not current then
					dim.Visible = false
				end
			end)
		end
		if opts.onClose then
			opts.onClose()
		end
		UIKit.windowChanged:Fire()
	end

	function self:toggle()
		if self.open_ then
			self:close()
		else
			self:open()
		end
	end
	function self:isOpen()
		return self.open_
	end
	return self
end

-- Fait apparaître une liste d'éléments en cascade (un toutes les 0,04 s, chacun en pop).
function UIKit.cascade(items: { GuiObject }, step: number?)
	for i, item in items do
		Tween.pop(item, math.min(i - 1, 15) * (step or 0.04)) -- plafonné : la 100e carte arrivait 4 s après
	end
end

-- Échap / clic sur le fond : ferme la fenêtre ouverte.
dim.InputBegan:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		if current then
			current:close()
		end
	end
end)
UserInputService.InputBegan:Connect(function(input, processed)
	if not processed and input.KeyCode == Enum.KeyCode.Escape and current then
		current:close()
	end
end)

-- Pilule sombre (porte-monnaie, consignes, stats) : #24398A -> #121F52, contour 5.
function UIKit.pill(parent: Instance, opts)
	local body, holder = UIKit.panel(parent, { color = opts.color or "pill", size = opts.size, position = opts.position, anchor = opts.anchor,
		radius = opts.radius or 34, stroke = opts.stroke or 5, lip = opts.lip or 6, name = opts.name or "Pill", rotation = opts.rotation })
	return body, holder
end

---------------------------------------------------------------- AVANT > APRÈS

-- Deux cases : AVANT (sombre) et APRÈS (lumineuse, verte), grosse flèche « > » jaune qui pulse.
-- Une case = { title = "Niveau 2", lines = { { "Capacité", "10" }, { "Revenu", "x1" } }, scene = fonction(frame) facultative }
function UIKit.beforeAfter(parent: Instance, opts)
	local frame = make("Frame", { Name = "BeforeAfter", Size = opts.size or UDim2.new(1, -40, 0, 380), Position = opts.position or UDim2.fromOffset(20, 20),
		BackgroundTransparency = 1 }, parent)
	local W = opts.boxWidth or 440
	local function box(color, x: number, bright: boolean)
		local body, holder = UIKit.panel(frame, { color = color, size = UDim2.new(0, W, 1, 0), position = UDim2.new(0.5, x, 0, 0), anchor = Vector2.new(0.5, 0),
			radius = 32, stroke = 6, lip = 10 })
		local head = UIKit.text(body, "", 40, { title = true, Position = UDim2.fromOffset(0, 8), Size = UDim2.new(1, 0, 0, 46) })
		local scene = make("Frame", { Name = "Scene", BackgroundColor3 = hex(0x0A1D5C), BackgroundTransparency = 0.35, Position = UDim2.fromOffset(24, 56),
			Size = UDim2.new(1, -48, 0, 166), ClipsDescendants = true }, body)
		UIKit.corner(scene, 20)
		local list = make("Frame", { Name = "Lines", BackgroundTransparency = 1, Position = UDim2.fromOffset(24, 232), Size = UDim2.new(1, -48, 1, -240) }, body)
		make("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, list)
		return { holder = holder, body = body, head = head, scene = scene, list = list, x = x, bright = bright }
	end
	local before = box("pill", -W / 2 - 70, false)
	local after = box("green", W / 2 + 70, true)
	local glow = make("ImageLabel", { Name = "Glow", BackgroundTransparency = 1, Image = GameConfig.texture("Glow"), ImageColor3 = hex(0x9BFF6E),
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(1, 160, 1, 160), ZIndex = 0 }, after.holder)
	after.holder.Body.ZIndex = 1
	Tween.every(glow, function(t)
		glow.ImageTransparency = 0.25 + 0.2 * math.sin(t * 4)
	end)
	local arrow = UIKit.text(frame, ">", 130, { title = true, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(120, 140),
		gradient = { hex(0xFFF08A), hex(0xFFB22E) } })
	local arrowScale = make("UIScale", {}, arrow)
	Tween.every(arrow, function(t)
		arrowScale.Scale = 1 + 0.16 * math.abs(math.sin(t * 3))
		arrow.Position = UDim2.new(0.5, math.sin(t * 6) * 6, 0.5, 0)
	end)
	local self = { frame = frame, before = before, after = after, arrow = arrow }

	local function fill(b, data)
		b.head.Text = data.title or ""
		for _, child in b.list:GetChildren() do
			if child:IsA("GuiObject") then
				child:Destroy()
			end
		end
		for i, line in data.lines or {} do
			local row = make("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, if line.wide then 64 else 40), LayoutOrder = i }, b.list)
			if line.wide then
				-- ligne pleine largeur (nouveaux éléments)
				UIKit.text(row, line[2], 28, { title = true, Size = UDim2.fromScale(1, 1), TextWrapped = true, color = UIKit.hex(0xFFF08A) })
				continue
			end
			UIKit.text(row, line[1], 26, { Size = UDim2.fromScale(0.6, 1), TextXAlignment = Enum.TextXAlignment.Left })
			UIKit.text(row, line[2], 34, { title = true, Position = UDim2.fromScale(0.4, 0), Size = UDim2.fromScale(0.6, 1), TextXAlignment = Enum.TextXAlignment.Right,
				color = if b.bright and line[3] then UIKit.IncomeGreen else UIKit.White })
		end
		for _, child in b.scene:GetChildren() do
			if child:IsA("GuiObject") then
				child:Destroy()
			end
		end
		if data.scene then
			data.scene(b.scene)
		end
	end
	function self:set(beforeData, afterData)
		fill(before, beforeData)
		if afterData then
			fill(after, afterData)
			after.holder.Visible = true
			arrow.Visible = true
		else
			after.holder.Visible = false
			arrow.Visible = false
		end
	end

	-- À l'achat : AVANT glisse à gauche et s'efface, APRÈS prend sa place, confettis, puis les valeurs suivantes arrivent.
	function self:play(nextBefore, nextAfter)
		Tween.play(before.holder, 0.3, { Position = UDim2.new(0.5, before.x - 500, 0, 0) }, Tween.Back, Tween.In)
		Tween.play(after.holder, 0.35, { Position = UDim2.new(0.5, before.x, 0, 0) }, Tween.Back, Tween.Out, 0.15)
		UIKit.sound("upgrade")
		task.delay(0.35, function()
			UIKit.confetti(frame, 50)
			UIKit.sound("reward")
		end)
		task.delay(0.7, function()
			before.holder.Position = UDim2.new(0.5, before.x, 0, 0)
			fill(before, nextBefore)
			after.holder.Position = UDim2.new(0.5, after.x + 500, 0, 0)
			if nextAfter then
				fill(after, nextAfter)
				Tween.play(after.holder, 0.35, { Position = UDim2.new(0.5, after.x, 0, 0) }, Tween.Back, Tween.Out)
			else
				after.holder.Visible = false
				arrow.Visible = false
				after.holder.Position = UDim2.new(0.5, after.x, 0, 0)
			end
			Tween.punch(before.holder, 1.12)
		end)
	end
	return self
end

---------------------------------------------------------------- Confettis

local CONFETTI = { hex(0xFF4D6D), hex(0xFFB22E), hex(0xFFF04D), hex(0x4DFF88), hex(0x4DC9FF), hex(0xB04DFF) }
function UIKit.confetti(parent: GuiObject, count: number)
	for _ = 1, count do
		local piece = make("Frame", { Size = UDim2.fromOffset(math.random(12, 20), math.random(7, 12)), AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.45), BackgroundColor3 = CONFETTI[math.random(#CONFETTI)], BorderSizePixel = 0, ZIndex = 30,
			Rotation = math.random(0, 360) }, parent)
		local angle = math.rad(math.random(-160, -20))
		local speed = math.random(280, 640)
		local vx, vy = math.cos(angle) * speed, math.sin(angle) * speed
		local x, y = 0, 0
		local life = 0
		local spin = math.random(-500, 500)
		Tween.every(piece, function(_, dt)
			life += dt
			vy += 1300 * dt
			vx *= 0.99
			x += vx * dt
			y += vy * dt
			piece.Position = UDim2.new(0.5, x, 0.45, y)
			piece.Rotation += spin * dt
			piece.BackgroundTransparency = math.max(0, (life - 0.9) / 0.4)
			if life > 1.3 then
				piece:Destroy()
			end
		end)
	end
end

---------------------------------------------------------------- Notifications

-- Notification bleue inclinée en haut au centre, sous l'objectif (icône + texte LuckiestGuy), empilées.
-- (en haut à droite elle couvrait le X des fenêtres et, sur téléphone, le bouton LANCER)
-- opts facultatif : { icon = "Rod", time = 3, buttons = { { text, color, onClick } } }
local stack = make("Frame", { Name = "Notifications", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 160), Size = UDim2.fromOffset(520, 600),
	BackgroundTransparency = 1 }, UIKit.top)
-- sous le bandeau d'événement s'il est là ; fenêtre ouverte : dans la partie libre de son en-tête
local bannerOn = false
local function placeStack()
	stack.Position = UDim2.new(0.5, 0, 0, if current then 138 elseif bannerOn then 232 else 160)
end
UIKit.windowChanged.Event:Connect(placeStack)
function UIKit.setBanner(on: boolean)
	if on ~= bannerOn then
		bannerOn = on
		placeStack()
	end
end
local notes = {}
local KINDS = { info = "blue", success = "green", warning = "orange", reward = "orange", error = "red" }

local function layoutNotes()
	local y = 0
	for _, note in notes do
		Tween.play(note, 0.25, { Position = UDim2.new(0.5, 0, 0, y) }, Tween.Back, Tween.Out)
		y += note.Size.Y.Offset + 22
	end
end

function UIKit.notify(text: string, kind: string?, opts)
	opts = opts or {}
	local height = if opts.buttons then 170 else 92
	local body, holder = UIKit.panel(stack, { color = KINDS[kind or "info"] or "blue", size = UDim2.fromOffset(500, height), anchor = Vector2.new(0.5, 0),
		position = UDim2.new(0.5, 0, 0, -260), radius = 26, stroke = 5, lip = 8, rotation = 2 })
	local iconName = opts.icon or (if kind == "reward" then "Coin" elseif kind == "error" or kind == "warning" then nil else "Fish")
	if iconName then
		UIKit.icon(body, iconName, 76, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(50, 46), Rotation = -12 })
	end
	UIKit.text(body, text, 30, { title = true, Position = UDim2.fromOffset(if iconName then 96 else 20, 10), Size = UDim2.new(1, if iconName then -128 else -48, 0, 72),
		TextWrapped = true, TextScaled = true, TextXAlignment = Enum.TextXAlignment.Left })
	if opts.buttons then
		for i, b in opts.buttons do
			UIKit.button(body, { text = b.text, color = b.color or "green", textSize = 20, size = UDim2.fromOffset(224, 56),
				position = UDim2.fromOffset(16 + (i - 1) * 238, 96), onClick = function()
					b.onClick()
				end })
		end
	end
	table.insert(notes, 1, holder)
	while #notes > 3 do
		local old = table.remove(notes)
		old:Destroy()
	end
	layoutNotes()
	UIKit.sound(if kind == "error" or kind == "warning" then "error" else "tick")
	task.delay(opts.time or 3, function()
		if holder.Parent then
			Tween.play(holder, 0.3, { Position = UDim2.new(0.5, 0, 0, -260) }, Tween.Back, Tween.In)
			task.delay(0.3, function()
				local index = table.find(notes, holder)
				if index then
					table.remove(notes, index)
				end
				holder:Destroy()
				layoutNotes()
			end)
		end
	end)
	return holder
end

Net.on("Notify", function(text, kind)
	UIKit.notify(text, kind)
end)

-- Réponse d'une demande au serveur : notification si refus. Renvoie vrai si ok.
function UIKit.check(response): boolean
	if not response.ok then
		UIKit.notify(response.reason or "Impossible.", "error")
		return false
	end
	return true
end

return UIKit
