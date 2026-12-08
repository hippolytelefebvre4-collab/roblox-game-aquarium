-- Séquences de révélation par rareté (réglages : GameConfig.Effects) :
--   Commun     : carte du poisson qui pop, rien de plus.
--   Peu commun : + halo vert et petites étincelles.
--   Rare       : + « 1 sur X » qui défile (glitch rouge / cyan, tremblement), flash bleu, anneau, étincelles en croix.
--   Épique     : + rayons tournants, secousse, aura violette autour du joueur (particules + Highlight).
--   Légendaire : + zoom (FOV 70 -> 50), ralenti simulé, flash doré, « LÉGENDAIRE ! » dont les lettres arrivent une à une.
--   Mythique   : mini-cinématique (noir, étoiles et nébuleuse, caméra qui tourne, arcs électriques, explosion de
--                couleurs, « MYTHIQUE ! » arc-en-ciel en glitch), flash blanc, puis « 1 sur X » et carte.
-- Tout se passe d'un clic, sauf la première seconde (l'impact).

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage.Shared
local Format = require(Shared.Format)
local GameConfig = require(Shared.GameConfig)
local Net = require(Shared.Net)
local Preview = require(script.Parent.Preview)
local Tween = require(script.Parent.Tween)
local UIKit = require(script.Parent.UIKit)
local VFX = require(script.Parent.VFX)

local RarityReveal = {}

local player = Players.LocalPlayer
local make = UIKit.make
local Effects = GameConfig.Effects

local running = false
local skip = false
local canSkip = false

function RarityReveal.busy(): boolean
	return running
end

-- Calque plein écran de la séquence (sous les notifications).
local stage = make("Frame", { Name = "Reveal", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Visible = false, ZIndex = 1 }, UIKit.fx)
local skipButton = make("TextButton", { Text = "", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 1 }, stage)
skipButton.Activated:Connect(function()
	if canSkip then
		skip = true
	end
end)

-- Attente qui se raccourcit avec skip et s'allonge avec le ralenti (VFX.timeScale).
local function wait_(seconds: number)
	local t = 0
	while t < seconds and not skip do
		t += task.wait() * VFX.timeScale
	end
end

local RAINBOW = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 70, 70)), ColorSequenceKeypoint.new(0.2, Color3.fromRGB(255, 200, 50)),
	ColorSequenceKeypoint.new(0.4, Color3.fromRGB(90, 240, 90)), ColorSequenceKeypoint.new(0.6, Color3.fromRGB(70, 200, 255)),
	ColorSequenceKeypoint.new(0.8, Color3.fromRGB(170, 90, 255)), ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 80, 200)),
})

local function rainbowText(label: TextLabel)
	label.TextColor3 = Color3.new(1, 1, 1)
	local g = make("UIGradient", { Color = RAINBOW }, label)
	Tween.every(g, function(t)
		g.Rotation = (t * 120) % 360
		g.Offset = Vector2.new(math.sin(t * 2) * 0.3, 0)
	end)
	return g
end

-- Texte géant avec effet glitch : 2 copies rouge et cyan décalées de ±6 px qui sautent toutes les 0,03 s + tremblement.
local function glitchText(parent: GuiObject, text: string, size: number, color: Color3, rainbow: boolean?, y: number?)
	local holder = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, y or 0.4), Size = UDim2.fromOffset(1400, size + 20),
		BackgroundTransparency = 1, ZIndex = 10 }, parent)
	local copies = {}
	for i, col in { Color3.fromRGB(255, 40, 70), Color3.fromRGB(40, 230, 255) } do
		copies[i] = make("TextLabel", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Text = text, TextSize = size, FontFace = UIKit.TitleFont,
			TextColor3 = col, TextTransparency = 0.25, ZIndex = 10 }, holder)
	end
	local main = UIKit.text(holder, text, size, { Size = UDim2.fromScale(1, 1), FontFace = UIKit.TitleFont, TextColor3 = color, ZIndex = 12 })
	main.UIStroke.Thickness = 5
	if rainbow then
		rainbowText(main)
	end
	-- cadre à la largeur du texte, sinon le dégradé arc-en-ciel s'étale dans le vide
	local function fit()
		holder.Size = UDim2.fromOffset(main.TextBounds.X + 40, size + 20)
	end
	main:GetPropertyChangedSignal("TextBounds"):Connect(fit)
	fit()
	local self = { holder = holder, main = main, copies = copies, glitch = true }
	local last = 0
	Tween.every(holder, function(t)
		if self.glitch then
			if t - last > 0.03 then
				last = t
				copies[1].Position = UDim2.fromOffset(math.random(-6, 6), math.random(-3, 3))
				copies[2].Position = UDim2.fromOffset(math.random(-6, 6), math.random(-3, 3))
				main.Position = UDim2.fromOffset(math.random(-3, 3), math.random(-3, 3))
			end
		else
			copies[1].Position, copies[2].Position, main.Position = UDim2.new(), UDim2.new(), UDim2.new()
			copies[1].TextTransparency, copies[2].TextTransparency = 1, 1
		end
	end)
	function self:setText(s: string)
		main.Text = s
		copies[1].Text = s
		copies[2].Text = s
	end
	return self
end

-- Compteur « 1 sur X » qui défile en montant : petit coup d'échelle et « tic » à chaque changement,
-- arrêt sur la vraie valeur avec un gros coup d'échelle (1,4 -> 1) et un flash.
local function oneInCounter(oneIn: number, rarity, duration: number)
	local glitch = glitchText(stage, "1 sur 1", if UIKit.touch then 96 else 116, rarity.color, rarity.rainbow, 0.34)
	local scale = Tween.scaleOf(glitch.holder)
	Tween.pop(glitch.holder)
	local target = math.max(1, math.floor(oneIn + 0.5))
	local t0 = os.clock()
	local shown = 0
	local lastTick = 0
	while true do
		local k = math.min((os.clock() - t0) * VFX.timeScale / duration, 1)
		if skip then
			k = 1
		end
		-- croissance exponentielle : les chiffres défilent vite puis ralentissent
		local eased = 1 - (1 - k) ^ 3
		local value = math.max(1, math.floor(target ^ eased))
		if value ~= shown then
			shown = value
			glitch:setText("1 sur " .. Format.thousands(value))
			scale.Scale = 1.06
			Tween.play(scale, 0.06, { Scale = 1 })
			if os.clock() - lastTick > 0.045 then
				lastTick = os.clock()
				UIKit.sound("tick", 0.8 + k * 0.8)
			end
		end
		if k >= 1 then
			break
		end
		task.wait()
	end
	glitch:setText("1 sur " .. Format.thousands(target))
	glitch.glitch = false
	scale.Scale = 1.4
	Tween.play(scale, 0.35, { Scale = 1 }, Tween.Back, Tween.Out)
	VFX.flash(rarity.color:Lerp(Color3.new(1, 1, 1), 0.4), 0.3, 0.3)
	UIKit.sound("boom", 1.2, 0.5 + rarity.order * 0.08)
	return glitch
end

-- « LÉGENDAIRE ! » / « MYTHIQUE ! » : lettres qui arrivent une par une.
local function bigTitle(text: string, color: Color3, rainbow: boolean?, y: number)
	local holder = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, y), Size = UDim2.fromOffset(1200, 150), BackgroundTransparency = 1,
		ZIndex = 14 }, stage)
	make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center,
		VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 2) }, holder)
	local letters = {}
	for _, ch in utf8.codes(text) do
		table.insert(letters, utf8.char(ch))
	end
	for i, ch in letters do
		local size = if UIKit.touch then 100 else 128
		local label = UIKit.text(holder, ch, size, { Size = UDim2.fromOffset(if ch == " " then 30 else size * 0.72, size + 10), FontFace = UIKit.TitleFont,
			TextColor3 = color, LayoutOrder = i, ZIndex = 14, TextTransparency = 1 })
		label.UIStroke.Thickness = 6
		label.UIStroke.Transparency = 1
		if rainbow then
			local g = rainbowText(label)
			g.Offset = Vector2.new(i * 0.1, 0)
		end
		task.delay((i - 1) * 0.07 / VFX.timeScale, function()
			label.TextTransparency = 0
			label.UIStroke.Transparency = 0
			Tween.pop(label, 0, 1.5)
			UIKit.sound("tick", 0.7 + i * 0.05)
		end)
		Tween.every(label, function(t)
			label.Rotation = math.sin(t * 6 + i) * 4
		end)
	end
	return holder
end

-- Carte du poisson : aperçu 3D qui tourne, nom, bandeau de rareté, poids, valeur, revenu, « 1 sur X »,
-- boutons Garder et Vendre. Renvoie quand le joueur a choisi (ou après autoKeep secondes).
local function fishCard(result, rarity, autoKeep: number?)
	local species = GameConfig.FishById[result.species]
	local body, holder, stroke = UIKit.panel(stage, { color = "dark", size = UDim2.fromOffset(430, 500), anchor = Vector2.new(0.5, 0.5),
		position = UDim2.fromScale(0.5, 0.53), radius = 20, stroke = 5, zIndex = 20 })
	stroke.Color = rarity.color
	if rarity.rainbow then
		Tween.every(stroke, function(t)
			stroke.Color = Color3.fromHSV(t * 0.5 % 1, 0.8, 1)
		end)
	end
	-- bandeau de rareté
	local banner = make("Frame", { Position = UDim2.fromOffset(0, 0), Size = UDim2.new(1, 0, 0, 56), BackgroundColor3 = rarity.color, ZIndex = 21 }, body)
	UIKit.corner(banner, 18)
	UIKit.text(banner, rarity.name:upper(), 34, { Size = UDim2.fromScale(1, 1), FontFace = UIKit.TitleFont, ZIndex = 22 })
	if rarity.rainbow then
		local g = make("UIGradient", { Color = RAINBOW }, banner)
		Tween.every(g, function(t)
			g.Offset = Vector2.new(math.sin(t * 1.5) * 0.4, 0)
		end)
	end
	local view = make("Frame", { Position = UDim2.fromOffset(16, 66), Size = UDim2.new(1, -32, 0, 200), BackgroundColor3 = Color3.fromRGB(10, 25, 70),
		BackgroundTransparency = 0.2, ZIndex = 21 }, body)
	UIKit.corner(view, 14)
	Preview.fish(view, result.species, true, { ZIndex = 22 })
	UIKit.text(body, species.name, 34, { Position = UDim2.fromOffset(10, 272), Size = UDim2.new(1, -20, 0, 40), TextScaled = true, ZIndex = 22, FontFace = UIKit.TitleFont })
	local info = string.format('%s  ·  Valeur %s\n<font color="#7dff8a">+%s/s dans l\'aquarium</font>\n<font color="#%s">%s</font>',
		Format.kg(result.weight), Format.thousands(result.value), Format.rate(result.income), rarity.color:ToHex(), Format.oneIn(result.oneIn))
	UIKit.text(body, info, 24, { Position = UDim2.fromOffset(10, 314), Size = UDim2.new(1, -20, 0, 86), TextWrapped = true, LineHeight = 1.2, ZIndex = 22 })
	Tween.pop(holder, 0, 1.12)
	UIKit.sound("reveal", 1, 0.4 + rarity.order * 0.1)

	local choice = nil
	if result.sold then
		UIKit.text(body, "Inventaire plein : vendu automatiquement !", 20, { Position = UDim2.fromOffset(10, 400), Size = UDim2.new(1, -20, 0, 26), ZIndex = 22,
			TextColor3 = Color3.fromRGB(255, 200, 120) })
		UIKit.button(body, { text = "OK", color = "blue", size = UDim2.fromOffset(180, 56), anchor = Vector2.new(0.5, 1), position = UDim2.new(0.5, 0, 1, -14),
			zIndex = 23, onClick = function()
				choice = "keep"
			end })
	else
		UIKit.button(body, { text = "Garder", color = "blue", size = UDim2.fromOffset(180, 60), anchor = Vector2.new(0, 1), position = UDim2.new(0, 22, 1, -16),
			zIndex = 23, onClick = function()
				choice = "keep"
			end })
		UIKit.button(body, { text = "Vendre " .. Format.number(result.value), color = "green", size = UDim2.fromOffset(190, 60), anchor = Vector2.new(1, 1),
			position = UDim2.new(1, -22, 1, -16), zIndex = 23, shine = true, onClick = function(btn)
				local response = Net.request("SellFish", result.uid)
				if UIKit.check(response) then
					local h = btn.holder
					require(script.Parent.Hud).coinBurst(h.AbsolutePosition + h.AbsoluteSize / 2, response.coins)
					choice = "sell"
				end
			end })
	end
	local t0 = os.clock()
	while not choice do
		if autoKeep and os.clock() - t0 > autoKeep then
			choice = "keep"
		end
		task.wait()
	end
	Tween.backIn(Tween.scaleOf(holder), 0.15, { Scale = 0 })
	task.delay(0.16, function()
		holder:Destroy()
	end)
	if choice == "keep" and not result.sold then
		UIKit.notify(species.name .. " rangé dans l'inventaire !", "success")
	end
end

-- Cinématique Mythique (≈ 4,5 s) : noir, ciel étoilé et nébuleuse autour du joueur, caméra qui tourne (rayon 8, 3 s),
-- aura arc-en-ciel, arcs électriques, explosion de couleurs (200 particules), « MYTHIQUE ! » arc-en-ciel en glitch.
local function mythicCinematic(rarity)
	local character = player.Character
	local hrp = character and character:FindFirstChild("HumanoidRootPart")
	if not hrp then
		return
	end
	local black = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), ZIndex = 60 }, stage)
	UIKit.sound("whoosh", 0.6)
	task.wait(0.1)
	-- assombrir le monde, ciel étoilé et nébuleuse en particules autour du joueur
	local saved = { Brightness = Lighting.Brightness, ExposureCompensation = Lighting.ExposureCompensation, OutdoorAmbient = Lighting.OutdoorAmbient }
	Lighting.Brightness = 0
	Lighting.ExposureCompensation = -0.6
	Lighting.OutdoorAmbient = Color3.fromRGB(40, 20, 70)
	local center = hrp.Position
	local cosmos = make("Part", { Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, Transparency = 1, Size = Vector3.new(60, 30, 60),
		CFrame = CFrame.new(center) }, workspace)
	local att = make("Attachment", {}, cosmos)
	local stars = make("ParticleEmitter", { Texture = GameConfig.texture("Star"), LightEmission = 1, LightInfluence = 0, Color = ColorSequence.new(Color3.new(1, 1, 1),
		Color3.fromRGB(200, 220, 255)), Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(0.5, 0.5), NumberSequenceKeypoint.new(1, 0) }),
		Lifetime = NumberRange.new(4, 5), Speed = NumberRange.new(0, 0.3), Rate = 0, Shape = Enum.ParticleEmitterShape.Sphere,
		ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume }, att)
	stars:Emit(350)
	local nebula = make("ParticleEmitter", { Texture = GameConfig.texture("Nebula"), LightEmission = 0.8, LightInfluence = 0,
		Color = ColorSequence.new(Color3.fromRGB(180, 60, 255), Color3.fromRGB(60, 120, 255)),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0.6), NumberSequenceKeypoint.new(1, 1) }),
		Size = NumberSequence.new(14, 22), Lifetime = NumberRange.new(4, 5), Speed = NumberRange.new(0.5, 1.5), Rate = 0, Rotation = NumberRange.new(0, 360),
		RotSpeed = NumberRange.new(-15, 15), Shape = Enum.ParticleEmitterShape.Sphere, ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume }, att)
	nebula:Emit(26)
	Tween.play(black, 0.4, { BackgroundTransparency = 1 })
	task.delay(0.45, function()
		black:Destroy()
	end)

	-- aura arc-en-ciel et arcs électriques
	local stopAura = VFX.aura(character, Color3.fromRGB(255, 120, 220), true)
	local arcs = {}
	for i = 1, 5 do
		local a0 = make("Attachment", {}, workspace.Terrain)
		local a1 = make("Attachment", {}, workspace.Terrain)
		local beam = make("Beam", { Attachment0 = a0, Attachment1 = a1, Width0 = 0.25, Width1 = 0.1, LightEmission = 1, LightInfluence = 0, FaceCamera = true,
			Segments = 12, Color = ColorSequence.new(Color3.fromHSV(i / 5, 0.5, 1)) }, a0)
		arcs[i] = { a0 = a0, a1 = a1, beam = beam }
	end
	local arcConn = RunService.Heartbeat:Connect(function()
		for _, arc in arcs do
			local dir = Vector3.new(math.random() - 0.5, math.random() - 0.3, math.random() - 0.5).Unit
			arc.a0.WorldPosition = hrp.Position + Vector3.new(0, math.random() * 2 - 0.5, 0)
			arc.a1.WorldPosition = hrp.Position + dir * (3 + math.random() * 3)
			arc.beam.CurveSize0 = math.random(-4, 4)
			arc.beam.CurveSize1 = math.random(-4, 4)
			arc.beam.Color = ColorSequence.new(Color3.fromHSV(math.random(), 0.6, 1))
		end
	end)

	-- caméra qui fait le tour du personnage (rayon 8, 3 s)
	local camera = workspace.CurrentCamera
	local oldType = camera.CameraType
	camera.CameraType = Enum.CameraType.Scriptable
	local t0 = os.clock()
	local startAngle = math.atan2(camera.CFrame.Position.X - center.X, camera.CFrame.Position.Z - center.Z)
	local camConn = RunService.RenderStepped:Connect(function()
		local k = math.min((os.clock() - t0) / 3, 1)
		local a = startAngle + k * math.pi * 2
		local focus = hrp.Position + Vector3.new(0, 1.5, 0)
		camera.CFrame = CFrame.lookAt(focus + Vector3.new(math.sin(a) * 8, 2.5 - k * 1.2, math.cos(a) * 8), focus)
	end)
	UIKit.sound("boom", 0.6, 1)
	VFX.shake(Effects.Mythic.shake)
	local title = glitchText(stage, "MYTHIQUE !", if UIKit.touch then 110 else 150, Color3.new(1, 1, 1), true, 0.22)
	Tween.pop(title.holder, 0, 1.3)
	task.wait(0.9)
	-- explosion de couleurs (200 particules)
	for i = 1, 4 do
		VFX.burst(hrp.Position, { color = Color3.fromHSV(i / 4, 0.8, 1), color2 = Color3.fromHSV((i / 4 + 0.3) % 1, 0.8, 1), count = 50, speed = 26, size = 1, lifetime = 1.6,
			spread = 180 })
	end
	VFX.colorPulse(Color3.fromRGB(255, 200, 255), 0.4, 0.6, 1.5)
	UIKit.sound("reward", 0.8, 1)
	local remaining = (Effects.Mythic.cinematic or 4.5) - 1.1
	local tw = os.clock()
	while os.clock() - tw < remaining - 0.2 do
		task.wait()
	end
	-- flash blanc final
	VFX.flash(Color3.new(1, 1, 1), 0.6)
	UIKit.sound("boom", 1.4, 1)
	camConn:Disconnect()
	arcConn:Disconnect()
	for _, arc in arcs do
		arc.a0:Destroy()
		arc.a1:Destroy()
	end
	title.holder:Destroy()
	camera.CameraType = if oldType == Enum.CameraType.Scriptable then Enum.CameraType.Custom else oldType
	for k, v in saved do
		Lighting[k] = v
	end
	stars.Enabled = false
	task.delay(2, function()
		cosmos:Destroy()
	end)
	task.delay(2.5, stopAura)
end

-- result : réponse de Reel (species, weight, value, income, oneIn, uid, sold).
function RarityReveal.play(result)
	if running then
		return
	end
	running = true
	skip = false
	canSkip = false
	local species = GameConfig.FishById[result.species]
	local rarity = GameConfig.RaritiesById[species.rarity]
	local fx = Effects[rarity.id]
	stage.Visible = true
	task.delay(1, function()
		canSkip = true -- la seconde d'impact ne se passe pas
	end)
	local spaceConn = UserInputService.InputBegan:Connect(function(input)
		if canSkip and (input.KeyCode == Enum.KeyCode.Space or input.KeyCode == Enum.KeyCode.Return) then
			skip = true
		end
	end)
	local cleanups = {}

	if fx.cinematic then
		mythicCinematic(rarity)
	end

	-- couches de fond : halo, rayons, anneau, étincelles
	local backdrop = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.42), Size = UDim2.fromOffset(10, 10), BackgroundTransparency = 1,
		ZIndex = 2 }, stage)
	table.insert(cleanups, backdrop)
	if fx.halo then
		local glow = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(520, 520),
			BackgroundColor3 = rarity.color, BackgroundTransparency = 0.6, ZIndex = 1 }, backdrop)
		UIKit.corner(glow, 999)
		make("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0.2), NumberSequenceKeypoint.new(1, 1) }) }, glow)
		Tween.pop(glow)
		Tween.every(glow, function(t)
			glow.Rotation = t * 40
		end)
	end
	if fx.rays then
		VFX.rays(backdrop, rarity.color, 980, rarity.rainbow)
	end
	if fx.flash then
		VFX.flash(fx.flash, 0.35, 0.2)
		VFX.colorPulse(fx.flash, 0.25, 0.3, 0.6)
	end
	if fx.shake > 0 and not fx.cinematic then
		VFX.shake(fx.shake)
	end
	if fx.fov > 0 then
		VFX.fov(fx.fov, 0.35)
		table.insert(cleanups, function()
			VFX.fov(Effects.BaseFov, 0.5)
		end)
	end
	if fx.slowmo > 0 then
		VFX.timeScale = 0.3
		task.delay(fx.slowmo, function()
			VFX.timeScale = 1
		end)
	end
	local stopAura = nil
	if fx.aura and not fx.cinematic and player.Character then
		stopAura = VFX.aura(player.Character, rarity.color, rarity.rainbow)
	end
	if fx.sparkles then
		VFX.sparkles2D(backdrop, rarity.color:Lerp(Color3.new(1, 1, 1), 0.3), fx.sparkles, 300, math.max(fx.counter, 1))
	end
	if fx.title and not fx.cinematic then
		VFX.flash(Color3.fromRGB(255, 215, 80), 0.4, 0.1)
		local title = bigTitle(fx.title, rarity.color, rarity.rainbow, 0.16)
		table.insert(cleanups, title)
		UIKit.sound("boom", 0.9, 0.9)
	end

	-- compteur « 1 sur X »
	if fx.counter > 0 then
		local counterTime = fx.counter
		VFX.ring2D(backdrop, rarity.color, 80, 900, 0.9)
		local counter = oneInCounter(result.oneIn, rarity, counterTime)
		table.insert(cleanups, counter.holder)
		VFX.ring2D(backdrop, Color3.new(1, 1, 1), 120, 1100, 0.7)
		VFX.sparkles2D(backdrop, Color3.new(1, 1, 1), 10, 420, 0.6)
		wait_(0.5)
		Tween.play(counter.holder, 0.3, { Position = UDim2.fromScale(0.5, 0.1) }, Tween.Back, Tween.Out)
		Tween.play(Tween.scaleOf(counter.holder), 0.3, { Scale = 0.55 })
	end

	-- carte du poisson (Commun / Peu commun : rangé tout seul au bout de 3 s)
	fishCard(result, rarity, if rarity.order <= 2 then 3 else nil)

	-- nettoyage
	spaceConn:Disconnect()
	VFX.timeScale = 1
	if stopAura then
		stopAura()
	end
	for _, item in cleanups do
		if typeof(item) == "Instance" then
			item:Destroy()
		else
			item()
		end
	end
	stage.Visible = false
	running = false
end

return RarityReveal
