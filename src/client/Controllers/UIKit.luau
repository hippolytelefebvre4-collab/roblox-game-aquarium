-- Kit d'interface « Simulator » : panneaux à dégradé vif, contour foncé épais, reflet clair et ombre portée ;
-- textes blancs à gros contour ; boutons qui réagissent (survol, clic, refus) ; fenêtres en pop avec fond flouté ;
-- onglets verticaux ; cartes en cascade ; pastilles « ! » ; barres à rayures ; compteurs qui défilent ;
-- fenêtres AVANT > APRÈS ; notifications empilées. Rien n'est statique : tout passe par Tween.

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage.Shared
local Audio = require(Shared.Config.Audio)
local GameConfig = require(Shared.GameConfig)
local Net = require(Shared.Net)
local Tween = require(script.Parent.Tween)

local UIKit = {}

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

UIKit.Font = Font.fromEnum(Enum.Font.FredokaOne)
UIKit.TitleFont = Font.fromEnum(Enum.Font.LuckiestGuy)
UIKit.Ink = Color3.fromRGB(16, 20, 38) -- contours
UIKit.White = Color3.new(1, 1, 1)

local function c(r, g, b)
	return Color3.fromRGB(r, g, b)
end

-- Dégradés : { haut, bas }
UIKit.Colors = {
	green = { c(130, 240, 80), c(40, 165, 50) },
	blue = { c(95, 205, 255), c(30, 110, 235) },
	purple = { c(205, 130, 255), c(120, 50, 225) },
	orange = { c(255, 200, 70), c(245, 115, 20) },
	pink = { c(255, 140, 205), c(225, 60, 150) },
	red = { c(255, 100, 95), c(205, 30, 45) },
	yellow = { c(255, 235, 90), c(250, 175, 20) },
	cyan = { c(110, 245, 235), c(20, 170, 200) },
	dark = { c(60, 70, 110), c(30, 34, 62) },
	gray = { c(170, 175, 190), c(105, 110, 125) },
	gold = { c(255, 225, 110), c(220, 150, 30) },
}

-- Dégradé à partir d'une couleur quelconque (cartes de rareté, cannes).
function UIKit.tint(color: Color3)
	local h, s, v = color:ToHSV()
	return { Color3.fromHSV(h, s * 0.75, math.min(1, v * 1.15)), Color3.fromHSV(h, math.min(1, s * 1.1), v * 0.7) }
end

local function colorsOf(color): { Color3 }
	if type(color) == "string" then
		return UIKit.Colors[color] or UIKit.Colors.blue
	elseif typeof(color) == "Color3" then
		return UIKit.tint(color)
	end
	return color
end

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
	return make("UICorner", { CornerRadius = UDim.new(0, radius or 14) }, parent)
end

function UIKit.stroke(parent: Instance, thickness: number?, color: Color3?)
	return make("UIStroke", { Thickness = thickness or 3.5, Color = color or UIKit.Ink, ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		LineJoinMode = Enum.LineJoinMode.Round }, parent)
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
-- Base de conception : 1280 × 720. Échelle bornée pour rester lisible sur mobile.
UIKit.scale = 1
local roots = {}

local function computeScale(): number
	local size = workspace.CurrentCamera.ViewportSize
	return math.clamp(math.min(size.X / 1280, size.Y / 720), 0.62, 1.25)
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

-- Texte blanc à gros contour noir. props facultatifs passés tels quels.
function UIKit.text(parent: Instance, text: string, size: number, props)
	local label = make("TextLabel", {
		BackgroundTransparency = 1, Text = text, TextSize = size, FontFace = UIKit.Font, TextColor3 = UIKit.White,
		Size = UDim2.new(1, 0, 0, size + 6), RichText = true,
	}, parent)
	for k, v in props or {} do
		label[k] = v
	end
	make("UIStroke", { Thickness = if size >= 30 then 3 else 2, Color = UIKit.Ink, LineJoinMode = Enum.LineJoinMode.Round }, label)
	return label
end

-- Icône : image importée si son id existe (GameConfig.Textures), sinon emoji.
local ICONS = { Shop = "🛒", Bag = "🎒", Aquarium = "🐠", Rod = "🎣", Coin = "💰" }
function UIKit.icon(parent: Instance, name: string, size: number, props)
	local id = GameConfig.Textures["Icon" .. name] and GameConfig.Textures["Icon" .. name].id or ""
	local icon
	if id ~= "" then
		icon = make("ImageLabel", { BackgroundTransparency = 1, Image = id, Size = UDim2.fromOffset(size, size), ScaleType = Enum.ScaleType.Fit }, parent)
	else
		icon = make("TextLabel", { BackgroundTransparency = 1, Text = ICONS[name] or name, TextSize = size * 0.85, FontFace = UIKit.Font,
			Size = UDim2.fromOffset(size, size), TextColor3 = UIKit.White }, parent)
	end
	for k, v in props or {} do
		icon[k] = v
	end
	return icon
end

-- Pièce dessinée (repli sans texture) : disque doré, liseré, « $ ».
function UIKit.coin(parent: Instance, size: number, props)
	local id = GameConfig.Textures.IconCoin.id
	local coin
	if id ~= "" then
		coin = make("ImageLabel", { BackgroundTransparency = 1, Image = id, Size = UDim2.fromOffset(size, size) }, parent)
	else
		coin = make("Frame", { Size = UDim2.fromOffset(size, size), BackgroundColor3 = c(255, 200, 40) }, parent)
		UIKit.corner(coin, size)
		make("UIStroke", { Thickness = math.max(1.5, size / 14), Color = c(120, 70, 10) }, coin)
		make("UIGradient", { Rotation = 90, Color = ColorSequence.new(c(255, 240, 120), c(240, 160, 20)) }, coin)
		local inner = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.66, 0.66),
			BackgroundTransparency = 1 }, coin)
		UIKit.corner(inner, size)
		make("UIStroke", { Thickness = math.max(1, size / 20), Color = c(200, 120, 10), Transparency = 0.2 }, inner)
		make("TextLabel", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Text = "$", TextScaled = true, FontFace = UIKit.Font,
			TextColor3 = c(190, 110, 10) }, inner)
	end
	for k, v in props or {} do
		coin[k] = v
	end
	return coin
end

---------------------------------------------------------------- Panneaux

-- Panneau : conteneur (avec ombre) + corps (dégradé, contour, reflet). Renvoie corps, conteneur.
-- opts : color, radius, stroke, shadow (défaut vrai), shine (reflet haut, défaut vrai)
function UIKit.panel(parent: Instance, opts)
	opts = opts or {}
	local radius = opts.radius or 14
	local holder = make("Frame", { Name = opts.name or "Panel", BackgroundTransparency = 1, Size = opts.size or UDim2.fromOffset(200, 100),
		Position = opts.position or UDim2.new(), AnchorPoint = opts.anchor or Vector2.zero, ZIndex = opts.zIndex or 1 }, parent)
	if opts.shadow ~= false then
		local shadow = make("Frame", { Name = "Shadow", Size = UDim2.fromScale(1, 1), Position = UDim2.fromOffset(0, 4), BackgroundColor3 = c(0, 0, 0),
			BackgroundTransparency = 0.45, ZIndex = holder.ZIndex }, holder)
		UIKit.corner(shadow, radius)
	end
	local body = make("Frame", { Name = "Body", Size = UDim2.fromScale(1, 1), BackgroundColor3 = UIKit.White, ZIndex = holder.ZIndex, ClipsDescendants = false }, holder)
	UIKit.corner(body, radius)
	local stroke = UIKit.stroke(body, opts.stroke or 3.5)
	local colors = colorsOf(opts.color or "blue")
	local gradient = make("UIGradient", { Rotation = 90, Color = ColorSequence.new(colors[1], colors[2]) }, body)
	if opts.shine ~= false then
		-- bande blanche à 25 % de transparence sur le tiers supérieur
		local shine = make("Frame", { Name = "Shine", Size = UDim2.new(1, -radius, 0.33, -4), Position = UDim2.new(0, radius / 2, 0, 4),
			BackgroundColor3 = UIKit.White, BackgroundTransparency = 0.75, ZIndex = holder.ZIndex }, body)
		UIKit.corner(shine, radius - 4)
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

-- Reflet qui balaie un élément (décalage d'un UIGradient de transparence sur un calque blanc).
function UIKit.sweep(body: GuiObject, period: number?, phase: number?)
	local radius = body:FindFirstChildOfClass("UICorner")
	local layer = make("Frame", { Name = "Sweep", Size = UDim2.fromScale(1, 1), BackgroundColor3 = UIKit.White, BackgroundTransparency = 0.35,
		ZIndex = body.ZIndex + 1 }, body)
	if radius then
		UIKit.corner(layer, radius.CornerRadius.Offset)
	end
	local gradient = make("UIGradient", { Rotation = 20, Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.42, 1), NumberSequenceKeypoint.new(0.5, 0.2),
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

---------------------------------------------------------------- Boutons

-- Bouton : panneau + zone cliquable. Survol : ×1,06 en 0,1 s, rotation ±2°, contour plus clair.
-- Clic : ×0,9 en 0,06 s puis ×1 en 0,2 s (Back Out) + son. Désactivé : grisé, tremble au clic.
-- opts : text, textSize, color, size, position, anchor, radius, icon, onClick, shine (balayage quand actif)
function UIKit.button(parent: Instance, opts)
	local body, holder, stroke = UIKit.panel(parent, {
		color = opts.color or "green", size = opts.size or UDim2.fromOffset(160, 54), position = opts.position, anchor = opts.anchor,
		radius = opts.radius or 12, stroke = opts.stroke or 3, name = opts.name or "Button", zIndex = opts.zIndex,
	})
	local scale = make("UIScale", {}, holder)
	local label
	if opts.text then
		label = UIKit.text(body, opts.text, opts.textSize or 24, { Size = UDim2.fromScale(1, 1), ZIndex = holder.ZIndex + 2, TextWrapped = true })
		make("UIPadding", { PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 6) }, label)
	end
	local hit = make("TextButton", { Name = "Hit", Text = "", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = holder.ZIndex + 5,
		AutoButtonColor = false }, holder)
	local self = { holder = holder, body = body, label = label, enabled = true, color = opts.color or "green" }
	local sweepLayer = nil
	local baseRotation = 0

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
	function self:setColor(color)
		self.color = color
		if self.enabled then
			UIKit.recolor(body, color)
		end
	end
	if opts.shine then
		sweepLayer = UIKit.sweep(body, 2.5)
	end

	local function setHover(on: boolean)
		Tween.play(scale, 0.1, { Scale = if on then 1.06 else 1 })
		Tween.play(holder, 0.1, { Rotation = if on then baseRotation + (if math.random() < 0.5 then -2 else 2) else baseRotation })
		Tween.play(stroke, 0.1, { Color = if on then c(70, 80, 120) else UIKit.Ink })
		if on then
			UIKit.sound("hover")
		end
	end
	hit.MouseEnter:Connect(function()
		setHover(true)
	end)
	hit.MouseLeave:Connect(function()
		setHover(false)
	end)
	hit.MouseButton1Down:Connect(function()
		Tween.play(scale, 0.06, { Scale = 0.9 })
	end)
	hit.Activated:Connect(function()
		Tween.play(scale, 0.2, { Scale = 1 }, Tween.Back, Tween.Out)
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

-- Bouton rond rouge « X » : tourne de 90° au survol.
function UIKit.closeButton(parent: Instance, onClick)
	local btn = UIKit.button(parent, { color = "red", size = UDim2.fromOffset(46, 46), radius = 23, text = "✕", textSize = 26,
		anchor = Vector2.new(0.5, 0.5), position = UDim2.new(1, -8, 0, 8), onClick = onClick, name = "Close", zIndex = 8 })
	btn.holder.Hit.MouseEnter:Connect(function()
		Tween.play(btn.label, 0.15, { Rotation = 90 })
	end)
	btn.holder.Hit.MouseLeave:Connect(function()
		Tween.play(btn.label, 0.15, { Rotation = 0 })
	end)
	return btn
end

---------------------------------------------------------------- Pastille « ! »

function UIKit.badge(parent: Instance)
	local badge = make("Frame", { Name = "Badge", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(1, -6, 0, 6), Size = UDim2.fromOffset(28, 28),
		BackgroundColor3 = c(240, 40, 50), Visible = false, ZIndex = 20 }, parent)
	UIKit.corner(badge, 14)
	UIKit.stroke(badge, 2.5)
	UIKit.text(badge, "!", 20, { Size = UDim2.fromScale(1, 1), ZIndex = 21 })
	local scale = make("UIScale", {}, badge)
	Tween.every(badge, function(t)
		-- 1 -> 1,15 -> 1 en 0,6 s
		scale.Scale = 1 + 0.15 * math.abs(math.sin(t * math.pi / 0.6))
	end)
	return badge
end

---------------------------------------------------------------- Barres

-- Barre de progression à rayures qui défilent. Renvoie un objet :set(fraction, texte).
function UIKit.bar(parent: Instance, opts)
	local body, holder = UIKit.panel(parent, { color = "dark", size = opts.size, position = opts.position, anchor = opts.anchor, radius = opts.radius or 10,
		stroke = 3, shine = false, name = opts.name or "Bar" })
	local fill = make("Frame", { Name = "Fill", Size = UDim2.fromScale(0, 1), BackgroundColor3 = UIKit.White, ClipsDescendants = true, ZIndex = holder.ZIndex + 1 }, body)
	UIKit.corner(fill, opts.radius or 10)
	local colors = colorsOf(opts.color or "green")
	make("UIGradient", { Rotation = 90, Color = ColorSequence.new(colors[1], colors[2]) }, fill)
	-- rayures : bandes blanches inclinées qui glissent
	local stripes = make("Frame", { Name = "Stripes", Size = UDim2.new(1, 80, 1, 0), BackgroundTransparency = 1, ZIndex = holder.ZIndex + 2 }, fill)
	local stripesTex = GameConfig.texture("Stripes")
	if stripesTex ~= "" then
		make("ImageLabel", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Image = stripesTex, ImageTransparency = 0.75,
			ScaleType = Enum.ScaleType.Tile, TileSize = UDim2.fromOffset(40, 40), ZIndex = holder.ZIndex + 2 }, stripes)
	else
		for i = 0, 40 do
			make("Frame", { Size = UDim2.new(0, 10, 2, 0), Position = UDim2.new(0, i * 24, -0.5, 0), Rotation = 30, BorderSizePixel = 0,
				BackgroundColor3 = UIKit.White, BackgroundTransparency = 0.78, ZIndex = holder.ZIndex + 2 }, stripes)
		end
	end
	Tween.every(stripes, function(t)
		stripes.Position = UDim2.fromOffset(-((t * 30) % 24) - 24, 0)
	end)
	local label = UIKit.text(body, "", opts.textSize or 18, { Size = UDim2.fromScale(1, 1), ZIndex = holder.ZIndex + 4 })
	local self = { holder = holder, body = body, fill = fill, label = label }
	function self:set(fraction: number, text: string?, instant: boolean?)
		local size = UDim2.fromScale(math.clamp(fraction, 0, 1), 1)
		if instant then
			fill.Size = size
		else
			Tween.play(fill, 0.5, { Size = size })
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

local dim = make("Frame", { Name = "Dim", Size = UDim2.fromScale(1, 1), BackgroundColor3 = c(5, 8, 20), BackgroundTransparency = 1, Visible = false, Active = true, ZIndex = 0 },
	UIKit.windows.Parent)
local blur = make("BlurEffect", { Name = "UIBlur", Size = 0, Enabled = true }, Lighting)
local current = nil
UIKit.windowChanged = Instance.new("BindableEvent")

function UIKit.isOpen(): boolean
	return current ~= nil
end

-- Fenêtre : en-tête (grosse icône qui déborde et se balance, titre, X), contenu, onglets verticaux facultatifs.
-- opts : title, icon (nom pour UIKit.icon), color, size, tabs = { { id, text, color } }, onTab(id)
function UIKit.window(opts)
	local size = opts.size or Vector2.new(820, 520)
	local body, holder = UIKit.panel(UIKit.windows, {
		color = opts.color or "blue", size = UDim2.fromOffset(size.X, size.Y), position = UDim2.fromScale(0.5, 0.52),
		anchor = Vector2.new(0.5, 0.5), radius = 18, stroke = 4, name = opts.title,
	})
	holder.Visible = false
	holder.ZIndex = 2
	local scale = make("UIScale", { Scale = 0 }, holder)
	-- en-tête
	local header = make("Frame", { Name = "Header", Size = UDim2.new(1, 0, 0, 64), BackgroundTransparency = 1, ZIndex = 4 }, body)
	local icon = UIKit.icon(header, opts.icon or "Shop", 84, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(20, 10), ZIndex = 6 })
	Tween.every(icon, function(t)
		icon.Rotation = math.sin(t * 1.6) * 8
	end)
	UIKit.text(header, opts.title, 42, { FontFace = UIKit.TitleFont, Position = UDim2.fromOffset(72, 8), Size = UDim2.new(1, -150, 0, 48),
		TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 5 })
	local self = { holder = holder, body = body, scale = scale }
	UIKit.closeButton(holder, function()
		self:close()
	end)
	-- contenu (fond sombre arrondi)
	local tabsWidth = if opts.tabs then 150 else 0
	local content = make("Frame", { Name = "Content", Position = UDim2.fromOffset(14, 66), Size = UDim2.new(1, -28 - tabsWidth, 1, -80),
		BackgroundColor3 = c(10, 20, 50), BackgroundTransparency = 0.55, ZIndex = 3 }, body)
	UIKit.corner(content, 12)
	self.content = content

	-- onglets verticaux à droite : l'actif est plus grand et lumineux, un indicateur glisse jusqu'à lui
	if opts.tabs then
		local column = make("Frame", { Name = "Tabs", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -10, 0, 70), Size = UDim2.new(0, 140, 1, -90),
			BackgroundTransparency = 1, ZIndex = 3 }, body)
		local indicator = make("Frame", { Name = "Indicator", Size = UDim2.fromOffset(8, 44), Position = UDim2.fromOffset(-8, 6), BackgroundColor3 = UIKit.White,
			ZIndex = 9 }, column)
		UIKit.corner(indicator, 4)
		self.tabs = {}
		for i, tab in opts.tabs do
			local y = (i - 1) * 62
			local btn = UIKit.button(column, { text = tab.text, textSize = 20, color = tab.color or "orange", size = UDim2.fromOffset(128, 52),
				position = UDim2.fromOffset(6, y), zIndex = 4, onClick = function()
					self:selectTab(tab.id)
				end })
			self.tabs[tab.id] = { button = btn, y = y }
		end
		function self:selectTab(id: string)
			self.tab = id
			for tabId, tab in self.tabs do
				local active = tabId == id
				Tween.play(tab.button.holder, 0.15, { Size = UDim2.fromOffset(if active then 136 else 120, if active then 56 else 50),
					Position = UDim2.fromOffset(if active then 0 else 8, tab.y) })
				tab.button.body.BackgroundTransparency = 0
				tab.button.body.Parent.Shadow.BackgroundTransparency = if active then 0.2 else 0.5
				Tween.play(tab.button.body, 0.15, { BackgroundColor3 = if active then UIKit.White else c(170, 170, 185) })
			end
			Tween.play(indicator, 0.15, { Position = UDim2.fromOffset(-8, self.tabs[id].y + 6) }, Tween.Back, Tween.Out)
			if opts.onTab then
				opts.onTab(id)
			end
		end
	end

	function self:open()
		if self.open_ then
			return
		end
		if current and current ~= self then
			current:close(true)
		end
		current = self
		self.open_ = true
		UIKit.sound("open")
		dim.Visible = true
		Tween.play(dim, 0.2, { BackgroundTransparency = 0.55 })
		Tween.play(blur, 0.2, { Size = 12 })
		holder.Visible = true
		holder.Rotation = -6
		scale.Scale = 0
		Tween.back(scale, 0.22, { Scale = 1.1 })
		Tween.play(holder, 0.34, { Rotation = 0 }, Tween.Back, Tween.Out)
		task.delay(0.22, function()
			if self.open_ then
				Tween.play(scale, 0.12, { Scale = 1 })
			end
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
		Tween.backIn(scale, 0.15, { Scale = 0 })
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
		Tween.pop(item, (i - 1) * (step or 0.04))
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

---------------------------------------------------------------- AVANT > APRÈS

-- Deux cases (AVANT grise, APRÈS brillante dans la couleur de l'amélioration) et une flèche « > » qui pulse.
-- set(avant, après, couleur) ; play(nouvelAvant, nouvelAprès) joue l'animation d'achat.
-- Une case = { title = "Capacité", lines = { "10 poissons", "×1 revenu" } }
function UIKit.beforeAfter(parent: Instance, opts)
	local frame = make("Frame", { Name = "BeforeAfter", Size = opts.size or UDim2.new(1, -20, 0, 210), Position = opts.position or UDim2.fromOffset(10, 10),
		BackgroundTransparency = 1, ClipsDescendants = false }, parent)
	local W = opts.boxWidth or 230
	local function box(color, x: number)
		local body, holder = UIKit.panel(frame, { color = color, size = UDim2.new(0, W, 1, 0), position = UDim2.new(0.5, x, 0, 0), anchor = Vector2.new(0.5, 0), radius = 16 })
		local head = UIKit.text(body, "", 26, { Position = UDim2.fromOffset(0, 8), Size = UDim2.new(1, 0, 0, 30), FontFace = UIKit.TitleFont })
		local lines = UIKit.text(body, "", 22, { Position = UDim2.fromOffset(8, 44), Size = UDim2.new(1, -16, 1, -52), TextWrapped = true,
			TextYAlignment = Enum.TextYAlignment.Top, LineHeight = 1.15 })
		return { holder = holder, body = body, head = head, lines = lines, x = x }
	end
	local before = box("gray", -W / 2 - 40)
	local after = box(opts.color or "green", W / 2 + 40)
	-- halo derrière APRÈS
	local glow = make("Frame", { Name = "Glow", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(1, 30, 1, 30),
		BackgroundColor3 = UIKit.White, BackgroundTransparency = 0.6, ZIndex = 0 }, after.holder)
	UIKit.corner(glow, 26)
	Tween.every(glow, function(t)
		glow.BackgroundTransparency = 0.55 + 0.25 * math.sin(t * 4)
	end)
	local arrow = UIKit.text(frame, ">", 64, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(60, 70),
		FontFace = UIKit.TitleFont, TextColor3 = c(255, 235, 90) })
	local arrowScale = make("UIScale", {}, arrow)
	Tween.every(arrow, function(t)
		arrowScale.Scale = 1 + 0.18 * math.abs(math.sin(t * 3))
	end)
	local self = { frame = frame, before = before, after = after, color = opts.color }

	local function fill(b, data)
		b.head.Text = data.title or ""
		b.lines.Text = table.concat(data.lines or {}, "\n")
	end
	function self:set(beforeData, afterData, color)
		fill(before, beforeData)
		if afterData then
			fill(after, afterData)
			after.holder.Visible = true
			arrow.Visible = true
		else
			after.holder.Visible = false
			arrow.Visible = false
		end
		if color then
			UIKit.recolor(after.body, color)
			glow.BackgroundColor3 = colorsOf(color)[1]
		end
	end

	-- À l'achat : AVANT glisse à gauche et s'efface, APRÈS prend sa place (et devient grise), confettis,
	-- puis les valeurs suivantes arrivent dans une nouvelle case APRÈS.
	function self:play(nextBefore, nextAfter)
		Tween.play(before.holder, 0.3, { Position = UDim2.new(0.5, before.x - 260, 0, 0) }, Tween.Back, Tween.In)
		Tween.play(before.body, 0.3, { BackgroundTransparency = 1 })
		Tween.play(after.holder, 0.35, { Position = UDim2.new(0.5, before.x, 0, 0) }, Tween.Back, Tween.Out, 0.15)
		UIKit.sound("upgrade")
		task.delay(0.35, function()
			UIKit.confetti(frame, 40)
			UIKit.sound("reward")
		end)
		task.delay(0.6, function()
			-- remise en place sans saut : on réécrit les cases puis on refait entrer APRÈS par la droite
			before.holder.Position = UDim2.new(0.5, before.x, 0, 0)
			before.body.BackgroundTransparency = 0
			fill(before, nextBefore)
			after.holder.Position = UDim2.new(0.5, after.x + 260, 0, 0)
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

local CONFETTI = { c(255, 90, 90), c(255, 210, 60), c(90, 220, 110), c(80, 170, 255), c(200, 110, 255), c(255, 140, 210) }
function UIKit.confetti(parent: GuiObject, count: number)
	for i = 1, count do
		local piece = make("Frame", { Size = UDim2.fromOffset(math.random(8, 14), math.random(5, 9)), AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.45), BackgroundColor3 = CONFETTI[math.random(#CONFETTI)], BorderSizePixel = 0, ZIndex = 30,
			Rotation = math.random(0, 360) }, parent)
		local angle = math.rad(math.random(-160, -20))
		local speed = math.random(180, 420)
		local vx, vy = math.cos(angle) * speed, math.sin(angle) * speed
		local x, y = 0, 0
		local life = 0
		local spin = math.random(-500, 500)
		Tween.every(piece, function(_, dt)
			life += dt
			vy += 900 * dt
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

local stack = make("Frame", { Name = "Notifications", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 70), Size = UDim2.fromOffset(520, 400),
	BackgroundTransparency = 1 }, UIKit.top)
local notes = {}
local KINDS = { info = "blue", success = "green", warning = "orange", reward = "yellow", error = "red" }

local function layoutNotes()
	for i, note in notes do
		Tween.play(note, 0.25, { Position = UDim2.new(0.5, 0, 0, (i - 1) * 62) }, Tween.Back, Tween.Out)
	end
end

function UIKit.notify(text: string, kind: string?)
	local body, holder = UIKit.panel(stack, { color = KINDS[kind or "info"] or "blue", size = UDim2.fromOffset(480, 52), anchor = Vector2.new(0.5, 0),
		position = UDim2.new(0.5, 0, 0, -80), radius = 14, stroke = 3 })
	UIKit.text(body, text, 22, { Size = UDim2.new(1, -16, 1, 0), Position = UDim2.fromOffset(8, 0), TextWrapped = true })
	table.insert(notes, 1, holder)
	while #notes > 4 do
		local old = table.remove(notes)
		old:Destroy()
	end
	Tween.pop(holder)
	layoutNotes()
	UIKit.sound(if kind == "error" or kind == "warning" then "error" else "tick")
	task.delay(3, function()
		if holder.Parent then
			Tween.play(holder, 0.3, { Position = holder.Position + UDim2.fromOffset(600, 0) }, Tween.Back, Tween.In)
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
