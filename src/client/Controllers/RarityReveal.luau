-- Révélations par rareté (réglages : GameConfig.Effects), avec les composants de references/figma/01-systeme-composants.png
-- et les séquences de references/ref3-rarete :
--   Commun     : carte poisson agrandie qui pop.
--   Peu commun : + halo vert et étincelles.
--   Rare       : + « 1 sur X » géant (≈ 80 % de la largeur) qui défile, sauts d'échelle, glitch rouge / cyan franc, anneau plein écran.
--   Épique     : + rayons plein écran, secousse, aura autour du joueur.
--   Légendaire : + rayons dorés, zoom, ralenti, « LÉGENDAIRE ! » géant (copies rouge et cyan décalées).
--   Mythique   : mini-cinématique sur fond étoilé et nébuleuse sombre, tout en arc-en-ciel vif qui tourne, couleurs saturées,
--                flashs blancs de 0,15 s au plus.
-- La carte propose GARDER et VENDRE. Tout se passe d'un clic, sauf la première seconde (l'impact).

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

-- Appelée à la fin d'une révélation (choix : "keep" ou "sell").
RarityReveal.finished = Instance.new("BindableEvent")

-- Calque plein écran de la séquence (sous les notifications).
local stage = make("Frame", { Name = "Reveal", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Visible = false }, UIKit.fx)
local skipButton = make("TextButton", { Text = "", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1) }, stage)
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

---------------------------------------------------------------- Textes géants

-- Texte géant avec glitch franc : copies rouge (#FF2D55) et cyan (#2DF5FF) décalées de 16 à 28 px (plus que le contour de 10 px
-- du texte, sinon on ne les voit pas) qui sautent toutes les 0,04 s,
-- tremblement du texte. width : largeur du cadre (le texte s'y ajuste).
local function glitchText(parent: GuiObject, text: string, width: number, height: number, color, y: number)
	local holder = make("Frame", { Name = "Glitch", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, y), Size = UDim2.fromOffset(width, height),
		BackgroundTransparency = 1 }, parent)
	local copies = {}
	for i, col in { UIKit.hex(0xFF2D55), UIKit.hex(0x2DF5FF) } do
		-- UIKit.text comme le texte principal (un TextLabel TextScaled seul plafonne à 100 px), sans contour,
		-- par-dessus le texte : son contour sombre les cachait
		local copy = UIKit.text(holder, text, height, { title = true, shadow = false, color = col, Size = UDim2.fromScale(1, 1), TextScaled = true, ZIndex = 3 })
		copy.Face.UIStroke.Enabled = false
		copy.Face.TextTransparency = 0.5
		copies[i] = copy
	end
	local props = { title = true, Size = UDim2.fromScale(1, 1), TextScaled = true }
	if color == "rainbow" then
		props.gradient = "rainbow"
	elseif typeof(color) == "Color3" then
		props.gradient = { color:Lerp(UIKit.White, 0.55), color }
	end
	local main = UIKit.text(holder, text, height, props)
	main.UIStroke.Thickness = 10
	main.Face.UIStroke.Thickness = 10
	local self = { holder = holder, main = main, copies = copies, glitch = true }
	local last = 0
	Tween.every(holder, function(t)
		if self.glitch then
			if t - last > 0.04 then
				last = t
				local a = math.random(16, 28)
				copies[1].Position = UDim2.fromOffset(-a, math.random(-8, 8))
				copies[2].Position = UDim2.fromOffset(a, math.random(-8, 8))
				main.Position = UDim2.fromOffset(math.random(-4, 4), math.random(-4, 4))
			end
		else
			-- au repos : texte net, les copies s'effacent
			main.Position = UDim2.new()
			copies[1].Face.TextTransparency, copies[2].Face.TextTransparency = 1, 1
		end
	end)
	function self:setText(s: string)
		main.Text = s
		copies[1].Text = s
		copies[2].Text = s
	end
	return self
end

-- Compteur « 1 sur X » : environ 80 % de la largeur de l'écran, défile en montant avec sauts d'échelle et « tic »,
-- s'arrête sur la vraie valeur avec un gros saut (1,45 -> 1), un flash bref et un anneau.
local function oneInCounter(oneIn: number, rarity, duration: number, backdrop: GuiObject, y: number)
	local width = UIKit.Base.X * 0.8
	-- 480 de haut : un nombre court grandit jusqu'à remplir la largeur (TextScaled garde les proportions)
	local glitch = glitchText(stage, "1 SUR 1", width, 480, if rarity.rainbow then "rainbow" else rarity.color, y)
	glitch.holder.Size = UDim2.new(0.8, 0, 0, 480) -- 80 % de l'écran réel (la base 1920 est réduite sur les écrans très larges)
	local scale = Tween.scaleOf(glitch.holder)
	Tween.pop(glitch.holder, 0, 1.3)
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
			glitch:setText("1 SUR " .. Format.thousands(value))
			scale.Scale = 1.12
			Tween.play(scale, 0.08, { Scale = 1 }, Tween.Back, Tween.Out)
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
	glitch:setText("1 SUR " .. Format.thousands(target))
	glitch.glitch = false
	scale.Scale = 1.45
	Tween.play(scale, 0.4, { Scale = 1 }, Tween.Back, Tween.Out)
	VFX.flash(Color3.new(1, 1, 1), 0.15, 0.45)
	VFX.ring2D(backdrop, if rarity.rainbow then UIKit.White else rarity.color, 200, 2600, 0.8)
	UIKit.sound("boom", 1.2, 0.5 + rarity.order * 0.08)
	return glitch
end

---------------------------------------------------------------- Carte poisson

-- Carte agrandie (×1,5) + GARDER (bleu) et VENDRE (vert, prix). Renvoie le choix ("keep" / "sell").
local function fishCard(result, autoKeep: number?, y: number)
	if RunService:IsStudio() and workspace:GetAttribute("DevAutoFish") == "loop" then
		autoKeep = 1 -- test en boucle : garde tout
	end
	local species = GameConfig.FishById[result.species]
	local holder = make("Frame", { Name = "Card", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, y), Size = UDim2.fromOffset(220, 290),
		BackgroundTransparency = 1 }, stage)
	make("UIScale", { Scale = 1.5 }, holder)
	local card = UIKit.fishCard(holder, { species = species, weight = result.weight, value = result.value, slots = GameConfig.slotsOf(species),
		view = function(frame)
			Preview.fish(frame, result.species, if GameConfig.RaritiesById[species.rarity].order >= 3 then "turn" else true)
		end })
	Tween.pop(holder, 0, 1.15)
	UIKit.sound("reveal", 1, 0.7)
	-- revenu sous la carte
	local income = UIKit.text(stage, string.format("+%s /s dans l'aquarium", Format.rate(result.income)), 36, { AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, y, 232), Size = UDim2.fromOffset(700, 44), color = UIKit.IncomeGreen })
	Tween.pop(income, 0.1)

	local choice = nil
	local buttons = make("Frame", { Name = "Buttons", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, y, 286), Size = UDim2.fromOffset(640, 96),
		BackgroundTransparency = 1 }, stage)
	UIKit.button(buttons, { text = "GARDER", textSize = 40, color = "blue", size = UDim2.fromOffset(300, 88), icon = "Bag", onClick = function()
		choice = "keep"
	end })
	UIKit.button(buttons, { price = result.value, textSize = 40, color = "green", size = UDim2.fromOffset(310, 88), anchor = Vector2.new(1, 0), position = UDim2.fromScale(1, 0),
		shine = true, onClick = function(btn)
			local response = Net.request("SellFish", result.uid)
			if UIKit.check(response) then
				local h = btn.holder
				require(script.Parent.Hud).coinBurst(h.AbsolutePosition + h.AbsoluteSize / 2, response.coins)
				choice = "sell"
			end
		end })
	Tween.pop(buttons, 0.2)
	local t0 = os.clock()
	while not choice do
		if autoKeep and os.clock() - t0 > autoKeep then
			choice = "keep"
		end
		task.wait()
	end
	for _, gui in { holder, buttons, income } do
		Tween.play(Tween.scaleOf(gui), 0.15, { Scale = 0 }, Tween.Back, Tween.In)
	end
	task.delay(0.16, function()
		holder:Destroy()
		buttons:Destroy()
		income:Destroy()
	end)
	if choice == "keep" then
		UIKit.notify(species.name .. " rangé dans le sac !", "success", { icon = "Bag" })
	end
	return choice
end

---------------------------------------------------------------- Gros plan

-- Gros plan de face sur le personnage, qui avance doucement de 7 à 5 studs (references/ref3-rarete s13-s14).
-- Le personnage est cadré dans le tiers gauche de l'écran : la carte du poisson, au centre, ne le cache pas.
-- Renvoie la fonction qui rend la main à la caméra du joueur.
local function closeUp(hrp: BasePart): () -> ()
	local camera = workspace.CurrentCamera
	local from = camera.CFrame
	camera.CameraType = Enum.CameraType.Scriptable
	local base = hrp.CFrame
	local focus = (base * CFrame.new(-3, 1.3, 0)).Position -- vu de face, -X est à droite du personnage : il passe à gauche
	local t0 = os.clock()
	local conn = RunService.RenderStepped:Connect(function()
		local t = os.clock() - t0
		local eye = (base * CFrame.new(1.4, 1.6, -(7 - math.min(t / 3, 1) * 2))).Position -- -Z : devant le personnage
		local k = math.min(t / 0.3, 1)
		camera.CFrame = from:Lerp(CFrame.lookAt(eye, focus), k * k * (3 - 2 * k))
	end)
	return function()
		conn:Disconnect()
		if camera.CameraType == Enum.CameraType.Scriptable then
			VFX.releaseCamera(0.6, true)
		end
	end
end

---------------------------------------------------------------- Mythique

-- Fond étoilé sombre (étoiles + nébuleuse) qui scintille et tourne doucement.
local function starfield(parent: GuiObject)
	local sky = make("Frame", { Name = "Starfield", Size = UDim2.fromScale(1, 1), BackgroundColor3 = UIKit.hex(0x070B24), BackgroundTransparency = 0.12 }, parent)
	local nebula = make("ImageLabel", { BackgroundTransparency = 1, Image = GameConfig.texture("Nebula"), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(1.6, 1.6), ImageColor3 = UIKit.hex(0xB04DFF), ImageTransparency = 0.35 }, sky)
	local nebula2 = make("ImageLabel", { BackgroundTransparency = 1, Image = GameConfig.texture("Nebula"), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.35, 0.6),
		Size = UDim2.fromScale(1.2, 1.2), ImageColor3 = UIKit.hex(0x4DC9FF), ImageTransparency = 0.45 }, sky)
	local stars = make("ImageLabel", { BackgroundTransparency = 1, Image = GameConfig.texture("Starfield"), Size = UDim2.fromScale(1, 1), ScaleType = Enum.ScaleType.Tile,
		TileSize = UDim2.fromOffset(512, 512) }, sky)
	Tween.every(sky, function(t)
		nebula.Rotation = t * 6
		nebula2.Rotation = -t * 4
		stars.ImageTransparency = 0.1 + 0.15 * math.sin(t * 5)
	end)
	sky.BackgroundTransparency = 1
	Tween.play(sky, 0.3, { BackgroundTransparency = 0.12 })
	return sky
end

-- Mini-cinématique (≈ 4,5 s) : fond étoilé, caméra qui tourne autour du joueur, aura arc-en-ciel, arcs électriques,
-- explosion de couleurs, « MYTHIQUE ! » arc-en-ciel en glitch. Couleurs saturées, aucun voile blanc.
local function mythicCinematic(cleanups)
	local character = player.Character
	local hrp = character and character:FindFirstChild("HumanoidRootPart")
	if not hrp then
		return
	end
	UIKit.sound("whoosh", 0.6)
	local sky = starfield(stage)
	table.insert(cleanups, sky)
	-- monde assombri et saturé (ColorCorrection : saturation 0,5, contraste 0,3)
	local saved = { ExposureCompensation = Lighting.ExposureCompensation }
	Lighting.ExposureCompensation = saved.ExposureCompensation - 0.4
	-- tenu jusqu'à la fermeture de la révélation (sinon le monde redevient terne avant la carte)
	table.insert(cleanups, VFX.grade(0.3, 0.5))
	local center = hrp.Position
	local cosmos = make("Part", { Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, Transparency = 1, Size = Vector3.new(50, 24, 50),
		CFrame = CFrame.new(center) }, workspace)
	local att = make("Attachment", {}, cosmos)
	local stars = make("ParticleEmitter", { Texture = GameConfig.texture("Star"), LightEmission = 1, LightInfluence = 0, Color = ColorSequence.new(Color3.new(1, 1, 1),
		Color3.fromRGB(200, 220, 255)), Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(0.5, 0.5), NumberSequenceKeypoint.new(1, 0) }),
		Lifetime = NumberRange.new(4, 5), Speed = NumberRange.new(0, 0.3), Rate = 0, Shape = Enum.ParticleEmitterShape.Sphere,
		ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume }, att)
	stars:Emit(300)

	local stopAura = VFX.aura(character, Color3.fromRGB(255, 120, 220), true)
	local arcs = {}
	for i = 1, 5 do
		local a0 = make("Attachment", {}, workspace.Terrain)
		local a1 = make("Attachment", {}, workspace.Terrain)
		local beam = make("Beam", { Attachment0 = a0, Attachment1 = a1, Width0 = 0.25, Width1 = 0.1, LightEmission = 1, LightInfluence = 0, FaceCamera = true,
			Segments = 12, Color = ColorSequence.new(GameConfig.Rainbow[i]) }, a0)
		arcs[i] = { a0 = a0, a1 = a1, beam = beam }
	end
	local arcConn = RunService.Heartbeat:Connect(function()
		for _, arc in arcs do
			local dir = Vector3.new(math.random() - 0.5, math.random() - 0.3, math.random() - 0.5).Unit
			arc.a0.WorldPosition = hrp.Position + Vector3.new(0, math.random() * 2 - 0.5, 0)
			arc.a1.WorldPosition = hrp.Position + dir * (3 + math.random() * 3)
			arc.beam.CurveSize0 = math.random(-4, 4)
			arc.beam.CurveSize1 = math.random(-4, 4)
			arc.beam.Color = ColorSequence.new(GameConfig.Rainbow[math.random(#GameConfig.Rainbow)])
		end
	end)

	-- caméra qui fait le tour du personnage (rayon 8, 3 s)
	local camera = workspace.CurrentCamera
	camera.CameraType = Enum.CameraType.Scriptable
	-- on arrive du plan de la prise, tourné vers le lac : demi-tour impossible à fondre proprement, coupe masquée par un flash
	VFX.flash(Color3.new(1, 1, 1), 0.3)
	local t0 = os.clock()
	local startAngle = math.atan2(camera.CFrame.Position.X - center.X, camera.CFrame.Position.Z - center.Z)
	local camConn = RunService.RenderStepped:Connect(function()
		local k = math.min((os.clock() - t0) / 3, 1)
		local eased = 1 - (1 - k) ^ 2
		local a = startAngle + eased * math.pi * 2
		local focus = hrp.Position + Vector3.new(0, 1.5, 0)
		local orbit = CFrame.lookAt(focus + Vector3.new(math.sin(a) * 8, 2.5 - k * 1.2, math.cos(a) * 8), focus)
		camera.CFrame = orbit
	end)
	UIKit.sound("boom", 0.6, 1)
	VFX.shake(Effects.Mythic.shake)
	local rays = VFX.rays(stage, UIKit.White, 2600, true)
	table.insert(cleanups, rays)
	local title = glitchText(stage, "MYTHIQUE !", 1500, 230, "rainbow", 0.45)
	Tween.pop(title.holder, 0, 1.35)
	task.wait(0.9)
	-- explosion de couleurs
	for i = 1, 4 do
		VFX.burst(hrp.Position, { color = GameConfig.Rainbow[i], color2 = GameConfig.Rainbow[i + 2], count = 50, speed = 26, size = 1, lifetime = 1.6, spread = 180 })
	end
	VFX.flash(Color3.new(1, 1, 1), 0.12, 0.5)
	UIKit.sound("reward", 0.8, 1)
	local remaining = (Effects.Mythic.cinematic or 4.5) - 1.1
	local tw = os.clock()
	while os.clock() - tw < remaining - 0.2 do
		task.wait()
	end
	VFX.flash(Color3.new(1, 1, 1), 0.15, 0.4)
	UIKit.sound("boom", 1.4, 1)
	camConn:Disconnect()
	arcConn:Disconnect()
	for _, arc in arcs do
		arc.a0:Destroy()
		arc.a1:Destroy()
	end
	Tween.play(title.holder, 0.3, { Position = UDim2.fromScale(0.5, 0.1) }, Tween.Back, Tween.Out)
	Tween.play(Tween.scaleOf(title.holder), 0.3, { Scale = 0.5 })
	table.insert(cleanups, title.holder)
	if camera.CameraType == Enum.CameraType.Scriptable then
		VFX.releaseCamera(0.6, true) -- la caméra du joueur repart au-dessus de l'épaule, pas face au personnage
	end
	table.insert(cleanups, function()
		Lighting.ExposureCompensation = saved.ExposureCompensation
	end)
	stars.Enabled = false
	task.delay(2, function()
		cosmos:Destroy()
	end)
	task.delay(2.5, stopAura)
end

---------------------------------------------------------------- Séquence

-- result : réponse de Reel (species, weight, value, income, oneIn, uid).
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
	require(script.Parent.Hud).setVisible(false)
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
		mythicCinematic(cleanups)
	end

	-- Rare et plus : aura, gros plan sur le personnage, puis impact (silhouette noire sur blanc) juste avant la teinte (fx.flash)
	local character = player.Character
	local hrp = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local stopAura = nil
	if fx.aura and not fx.cinematic and character then
		stopAura = VFX.aura(character, rarity.color, rarity.rainbow)
	end
	if fx.closeup and not fx.cinematic and character and hrp then
		table.insert(cleanups, closeUp(hrp))
		wait_(0.35)
		VFX.silhouette(character, 0.16)
		UIKit.sound("boom", 1, 0.6 + rarity.order * 0.06)
		wait_(0.16)
	end

	-- couches de fond plein écran : voile, halo, rayons, étincelles
	local backdrop = make("Frame", { Name = "Backdrop", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 }, stage)
	table.insert(cleanups, backdrop)
	if rarity.order >= 3 and not fx.cinematic then
		local veil = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = UIKit.Ink, BackgroundTransparency = 1 }, backdrop)
		Tween.play(veil, 0.25, { BackgroundTransparency = 0.35 })
	end
	if fx.halo then
		local glow = make("ImageLabel", { BackgroundTransparency = 1, Image = GameConfig.texture("Glow"), ImageColor3 = rarity.color, AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.55), Size = UDim2.fromOffset(1100, 1100), ImageTransparency = 0.2 }, backdrop)
		Tween.pop(glow)
		if rarity.rainbow then
			Tween.every(glow, function(t)
				glow.ImageColor3 = GameConfig.Rainbow[math.floor(t * 4) % #GameConfig.Rainbow + 1]
			end)
		end
	end
	if fx.rays then
		VFX.rays(backdrop, rarity.color, 2600, rarity.rainbow)
	end
	if fx.flash then
		VFX.flash(fx.flash, 0.15, 0.35)
		VFX.colorPulse(fx.flash:Lerp(UIKit.White, 0.6), 0.25, 0.35, 0.8)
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
	if fx.sparkles then
		VFX.sparkles2D(backdrop, rarity.color:Lerp(Color3.new(1, 1, 1), 0.3), fx.sparkles, 520, math.max(fx.counter, 1))
	end
	local title = nil
	if fx.title and not fx.cinematic then
		VFX.flash(Color3.fromRGB(255, 215, 80), 0.15, 0.3)
		title = glitchText(stage, fx.title, 1500, 210, rarity.color, 0.15)
		title.glitch = false
		Tween.pop(title.holder, 0, 1.4)
		table.insert(cleanups, title.holder)
		UIKit.sound("boom", 0.9, 0.9)
		wait_(0.5)
	end

	-- compteur « 1 sur X » au centre, puis il remonte sous le titre
	if fx.counter > 0 then
		VFX.ring2D(backdrop, if rarity.rainbow then UIKit.White else rarity.color, 120, 2200, 0.9)
		if title then
			Tween.play(title.holder, 0.3, { Position = UDim2.fromScale(0.5, 0.08) }, Tween.Back, Tween.Out)
			Tween.play(Tween.scaleOf(title.holder), 0.3, { Scale = 0.55 })
		end
		-- avec un titre (LÉGENDAIRE !, MYTHIQUE !) en haut, le compteur descend : ses sauts d'échelle (×1,45) le chevauchaient
		local counter = oneInCounter(result.oneIn, rarity, fx.counter, backdrop, if title or fx.cinematic then 0.52 else 0.42)
		table.insert(cleanups, counter.holder)
		VFX.sparkles2D(backdrop, Color3.new(1, 1, 1), 12, 700, 0.6)
		wait_(0.6)
		Tween.play(counter.holder, 0.35, { Position = UDim2.fromScale(0.5, if title or fx.cinematic then 0.27 else 0.15) }, Tween.Back, Tween.Out)
		Tween.play(Tween.scaleOf(counter.holder), 0.35, { Scale = 0.42 }, Tween.Back, Tween.Out)
	end

	-- carte du poisson (Commun / Peu commun : rangé tout seul au bout de 3 s)
	local choice = fishCard(result, if rarity.order <= 2 then 3 else nil, if fx.counter > 0 then 0.55 else 0.45)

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
	require(script.Parent.Hud).setVisible(true)
	running = false
	RarityReveal.finished:Fire(choice, result)
end

return RarityReveal
