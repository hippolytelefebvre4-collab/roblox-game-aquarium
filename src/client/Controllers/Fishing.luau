-- Pêche côté client : lancer (animations KeyframeSequence, canne qui plie), flotteur en parabole, attente, touche, mini-jeu CHARGE / MAX,
-- prise (le poisson sort de l'eau en arc, effet propre à la canne), puis révélation (RarityReveal).
-- Le serveur a déjà tiré le poisson au lancer : on ne reçoit que le délai et la difficulté du mini-jeu.
-- Studio : Maj + 1…6 force la rareté du prochain poisson (1 = Commun … 6 = Mythique).

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage.Shared
local Format = require(Shared.Format)
local GameConfig = require(Shared.GameConfig)
local Layout = require(Shared.Layout)
local Net = require(Shared.Net)
local AssetIds = require(Shared.AssetIds)
local FishModel = require(Shared.FishModel)
local RodModel = require(Shared.RodModel)
local Hud = require(script.Parent.Hud)
local RarityReveal = require(script.Parent.RarityReveal)
local RodFx = require(script.Parent.RodFx)
local State = require(script.Parent.State)
local Tween = require(script.Parent.Tween)
local UIKit = require(script.Parent.UIKit)
local VFX = require(script.Parent.VFX)

local Fishing = {}

local player = Players.LocalPlayer
local make = UIKit.make
local Map = GameConfig.Map

local state = "idle" -- idle | casting | waiting | bite | game | reveal
local session = nil -- réponse de Cast + objets du lancer
local cleanup = {} -- fonctions de nettoyage du lancer en cours

local function addCleanup(fn)
	table.insert(cleanup, fn)
end

local function clearCast()
	for _, fn in cleanup do
		pcall(fn)
	end
	table.clear(cleanup)
	session = nil
end

---------------------------------------------------------------- Bras

-- Épaule droite : Motor6D (R15 / R6) ou AnimationConstraint (nouveaux rigs), dont C0 est en lecture seule.
-- On écrit donc Transform après les animations (Stepped), ce qui marche pour les deux.
local function shoulder(): Instance?
	local character = player.Character
	if not character then
		return nil
	end
	local arm = character:FindFirstChild("RightUpperArm")
	local joint = if arm then arm:FindFirstChild("RightShoulder") else nil
	if not joint then
		local torso = character:FindFirstChild("Torso")
		joint = torso and torso:FindFirstChild("Right Shoulder")
	end
	return joint
end

-- radians autour de l'axe latéral, mesuré en jeu : 0 = bras le long du corps, 90° = tendu devant, 180° = levé.
-- Départ à 80° : proche de la pose « tenir un outil » de l'animation, pour éviter un saut.
local armAngle = math.rad(80)
local armActive = false
local stopArm: (() -> ())? = nil
RunService.Stepped:Connect(function()
	if not armActive then
		return
	end
	local joint = shoulder()
	if joint then
		joint.Transform = if joint.Name == "Right Shoulder" then CFrame.Angles(0, 0, armAngle) else CFrame.Angles(armAngle, 0, 0)
	end
end)

local function armPose(angle: number, time: number, style: Enum.EasingStyle?)
	if stopArm then
		stopArm()
	end
	if not armActive then
		armAngle = math.rad(80)
	end
	armActive = true
	stopArm = Tween.value(armAngle, angle, time, function(v)
		armAngle = v
	end, style)
end

-- Animations du personnage : vrais KeyframeSequence (assets/animations, ids dans AssetIds.Animations), priorité Action2.
-- Sans id ou sans Animator, les appelants retombent sur le bras procédural (armPose).
local tracks = {} -- [nom] = { animator, track } du personnage actuel
local function playAnim(name: string, fade: number?): boolean
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	local animator = humanoid and humanoid:FindFirstChildOfClass("Animator")
	local id = AssetIds.Animations and AssetIds.Animations[name]
	if not animator or not id then
		return false
	end
	for other, t in tracks do
		if other ~= name and t.track.IsPlaying then
			t.track:Stop(fade or 0.2)
		end
	end
	local entry = tracks[name]
	if not entry or entry.animator ~= animator then
		local animation = Instance.new("Animation")
		animation.AnimationId = "rbxassetid://" .. id
		local ok, track = pcall(animator.LoadAnimation, animator, animation)
		if not ok then
			return false
		end
		entry = { animator = animator, track = track }
		tracks[name] = entry
	end
	entry.track:Play(fade or 0.15)
	return true
end

local function stopAnims(fade: number?)
	for _, t in tracks do
		t.track:Stop(fade or 0.3)
	end
end

local function armReset(time: number?)
	stopAnims(time)
	if stopArm then
		stopArm()
	end
	local rest = math.rad(80)
	stopArm = Tween.value(armAngle, rest, time or 0.3, function(v)
		armAngle = v
		-- tolérance : a + (b - a) * 1 n'est pas toujours b au bit près, et le bras restait figé (canne à l'horizontale au village)
		if math.abs(v - rest) < 1e-4 then
			armActive = false -- l'animation par défaut reprend la main
		end
	end)
end

---------------------------------------------------------------- Outils

local function rodTool(): Tool?
	local character = player.Character
	return character and character:FindFirstChild("FishingRod")
end

local function rodTip(): Vector3?
	local tool = rodTool()
	local handle = tool and tool:FindFirstChild("Handle")
	local tip = handle and handle:FindFirstChild("Tip")
	return tip and tip.WorldPosition
end

local function currentRod()
	local tool = rodTool()
	return GameConfig.RodsById[tool and tool:GetAttribute("Rod") or "Bamboo"] or GameConfig.Rods[1]
end

-- Point d'eau visé : devant le personnage (le joueur par défaut), ramené dans le lac.
local function castTarget(character: Model?): Vector3
	local hrp = (character or player.Character).HumanoidRootPart
	local look = Vector3.new(hrp.CFrame.LookVector.X, 0, hrp.CFrame.LookVector.Z).Unit
	local p = hrp.Position + look * GameConfig.Fishing.CastDistance
	local lava = Layout.onLava(hrp.Position)
	local lake = if lava then Map.LavaPool.Center else Map.LakeCenter
	local radius = if lava then Map.LavaPool.Radius * 0.6 else Map.LakeRadius - 6
	local flat = Vector3.new(p.X - lake.X, 0, p.Z - lake.Z)
	if flat.Magnitude > radius then
		flat = flat.Unit * radius
	end
	return Vector3.new(lake.X + flat.X, Map.WaterY, lake.Z + flat.Z)
end

-- Rareté correspondant à la difficulté reçue (sert seulement à la couleur du halo).
local function rarityOfDifficulty(zone: number): string
	for id, def in GameConfig.Minigame do
		if math.abs(def.zone - zone) < 1e-6 then
			return id
		end
	end
	return "Common"
end

---------------------------------------------------------------- Flotteur et ligne

local BOBBER = 1.6 -- échelle du flotteur : bien visible de loin, comme dans references/ref2-cannes

local function makeBobber(rod)
	local model = Instance.new("Model")
	model.Name = "Bobber"
	local top = make("Part", { Shape = Enum.PartType.Ball, Size = Vector3.one * 0.7 * BOBBER, Color = Color3.fromRGB(235, 45, 45), Material = Enum.Material.SmoothPlastic,
		Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false }, model)
	local bottom = make("Part", { Shape = Enum.PartType.Ball, Size = Vector3.new(0.68, 0.55, 0.68) * BOBBER, Color = Color3.new(1, 1, 1), Anchored = true,
		CanCollide = false, CanQuery = false, CanTouch = false }, model)
	local stick = make("Part", { Size = Vector3.new(0.07, 0.5, 0.07) * BOBBER, Color = Color3.new(1, 1, 1), Anchored = true, CanCollide = false, CanQuery = false,
		CanTouch = false }, model)
	model.PrimaryPart = top
	make("PointLight", { Color = rod.glow, Range = 10, Brightness = 2, Shadows = false }, top) -- le flotteur éclaire l'eau autour de lui
	-- traînée de la couleur de la canne
	local a0 = make("Attachment", { Position = Vector3.new(0, 0.2, 0) }, top)
	local a1 = make("Attachment", { Position = Vector3.new(0, -0.2, 0) }, top)
	local trail = make("Trail", { Attachment0 = a0, Attachment1 = a1, Color = ColorSequence.new(rod.glow, rod.color2), LightEmission = 1, Lifetime = 0.5,
		Transparency = NumberSequence.new(0.2, 1), WidthScale = NumberSequence.new(1, 0.2), FaceCamera = true }, top)
	model.Parent = workspace
	local function place(cf: CFrame)
		top.CFrame = cf * CFrame.new(0, 0.12 * BOBBER, 0)
		bottom.CFrame = cf * CFrame.new(0, -0.15 * BOBBER, 0)
		stick.CFrame = cf * CFrame.new(0, 0.55 * BOBBER, 0)
	end
	return { model = model, place = place, trail = trail, top = top }
end

-- Ligne : Beam entre deux attachements du Terrain mis à jour à chaque image (bout de canne -> flotteur).
local function makeLine(rod)
	local a0 = make("Attachment", { Name = "LineStart" }, workspace.Terrain)
	local a1 = make("Attachment", { Name = "LineEnd" }, workspace.Terrain)
	local beam = make("Beam", { Attachment0 = a0, Attachment1 = a1, Width0 = 0.09, Width1 = 0.09, FaceCamera = true, LightEmission = 1, Brightness = 3,
		Color = ColorSequence.new(rod.glow, Color3.fromRGB(235, 240, 255)), Segments = 16, CurveSize0 = 0, CurveSize1 = 0 }, a0)
	return { a0 = a0, a1 = a1, beam = beam }
end

---------------------------------------------------------------- Caméra du lancer

-- Plan scripté qui suit focus() depuis eye() (lissé), rejoint depuis la caméra du joueur en blend secondes.
-- Renvoie une fonction qui rend la main à la caméra Roblox en fondu.
local function cameraShot(eye: () -> Vector3, focus: () -> Vector3, blend: number): (number?) -> ()
	local camera = workspace.CurrentCamera
	local from = camera.CFrame
	camera.CameraType = Enum.CameraType.Scriptable
	local t0 = os.clock()
	local pos, look = eye(), focus()
	local conn = RunService.RenderStepped:Connect(function(dt)
		local a = 1 - math.exp(-dt * 8) -- lissage : pas d'à-coups quand le flotteur part
		pos = pos:Lerp(eye(), a)
		look = look:Lerp(focus(), a)
		local k = math.min((os.clock() - t0) / blend, 1)
		camera.CFrame = from:Lerp(CFrame.lookAt(pos, look), k * k * (3 - 2 * k))
	end)
	local released = false
	return function(time: number?)
		if released then
			return
		end
		released = true
		conn:Disconnect()
		if camera.CameraType == Enum.CameraType.Scriptable then
			VFX.releaseCamera(time or 0.6, true)
		end
	end
end

---------------------------------------------------------------- Interface du mini-jeu

-- Écran 2 (references/figma/ecran-2-mini-jeu.png). Calque plein écran, base 1920 × 1080.
local hex = UIKit.hex
local pressed = Instance.new("BindableEvent") -- tir (clic, toucher, Espace)

local gameRoot = make("Frame", { Name = "Minigame", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Visible = false }, UIKit.hud)

-- titre « FERRE-LE ! » 96, dégradé #FFF08A -> #FF8A1F
local title = UIKit.text(gameRoot, "FERRE-LE !", 96, { title = true, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, 80),
	Size = UDim2.fromOffset(900, 110), gradient = { hex(0xFFF08A), hex(0xFF8A1F) } })
Tween.every(title, function(t)
	title.Rotation = math.sin(t * 3) * 2
end)

-- pastilles de tirs + « 2 / 3 TIRS »
local shotsRow = make("Frame", { Name = "Shots", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, 190), Size = UDim2.fromOffset(500, 56),
	BackgroundTransparency = 1 }, gameRoot)
make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center,
	VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 16), SortOrder = Enum.SortOrder.LayoutOrder }, shotsRow)
local shotDots = {}
for i = 1, 3 do
	local dot = make("Frame", { Name = "Dot" .. i, Size = UDim2.fromOffset(44, 44), BackgroundColor3 = UIKit.White, LayoutOrder = i }, shotsRow)
	UIKit.corner(dot, 22)
	make("UIStroke", { Thickness = 5, Color = UIKit.Ink }, dot)
	make("UIGradient", { Rotation = 90, Color = ColorSequence.new(hex(0xFFE36B), hex(0xFF9F1C)) }, dot)
	shotDots[i] = dot
end
local shotsLabel = UIKit.text(shotsRow, "", 40, { title = true, Size = UDim2.fromOffset(0, 46), AutomaticSize = Enum.AutomaticSize.X, LayoutOrder = 10 })

local function setShots(done: number, total: number)
	for i, dot in shotDots do
		dot.Visible = i <= total
		local filled = i <= done
		dot.UIGradient.Enabled = filled
		dot.BackgroundColor3 = if filled then UIKit.White else hex(0x0A1D5C)
		dot.BackgroundTransparency = if filled then 0 else 0.4
		dot.UIStroke.Color = if filled then UIKit.Ink else Color3.fromRGB(190, 200, 225)
	end
	shotsLabel.Text = string.format("%d / %d TIRS", done, total)
end

-- jauge 180 × 640 à droite : fond encre (coins 56), barre en dégradé haut -> bas, graduations
local GAUGE_H, BAR_PAD = 640, 22
local gaugeHolder = make("Frame", { Name = "Gauge", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -176, 0.5, -20), Size = UDim2.fromOffset(180, GAUGE_H),
	BackgroundColor3 = UIKit.Ink }, gameRoot)
UIKit.corner(gaugeHolder, 56)
local gaugeStroke = make("UIStroke", { Thickness = 6, Color = hex(0x24398A) }, gaugeHolder)
local bar = make("Frame", { Name = "Bar", Position = UDim2.fromOffset(BAR_PAD, BAR_PAD), Size = UDim2.new(1, -BAR_PAD * 2, 1, -BAR_PAD * 2), BackgroundColor3 = UIKit.White }, gaugeHolder)
UIKit.corner(bar, 40)
local barGradient = make("UIGradient", { Rotation = 90, Color = ColorSequence.new({
	ColorSequenceKeypoint.new(0, hex(0xFF3B5C)), ColorSequenceKeypoint.new(0.3, hex(0xFFC93C)),
	ColorSequenceKeypoint.new(0.68, hex(0x7CF04A)), ColorSequenceKeypoint.new(1, hex(0x1FA84A)),
}) }, bar)
local barShine = make("Frame", { Position = UDim2.fromOffset(10, 0), Size = UDim2.new(0.35, 0, 1, 0), BackgroundColor3 = UIKit.White }, bar)
make("UIGradient", { Transparency = NumberSequence.new(0.65, 1) }, barShine)
for i = 1, 7 do
	make("Frame", { Name = "Tick", Position = UDim2.new(0, -4, i / 8, 0), Size = UDim2.fromOffset(28, 4), BackgroundColor3 = UIKit.Ink,
		BackgroundTransparency = 0.25, BorderSizePixel = 0 }, bar)
end
-- zone MAX blanche lumineuse
local zone = make("Frame", { Name = "Max", Size = UDim2.new(1, 16, 0.2, 0), Position = UDim2.fromOffset(-8, 0), BackgroundColor3 = UIKit.White, ZIndex = 3 }, bar)
UIKit.corner(zone, 26)
local zoneStroke = make("UIStroke", { Thickness = 6, Color = Color3.fromRGB(255, 255, 255) }, zone)
local zoneGlow = make("ImageLabel", { Name = "Glow", BackgroundTransparency = 1, Image = GameConfig.texture("Glow"), AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(1.8, 0, 1, 120), ZIndex = 2 }, zone)
UIKit.text(gaugeHolder, "MAX", 64, { title = true, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 0, -8), Size = UDim2.fromOffset(240, 70),
	gradient = { hex(0xFFF08A), hex(0xFF8A1F) } })
UIKit.text(gaugeHolder, "CHARGE", 44, { title = true, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 1, 14), Size = UDim2.fromOffset(240, 50) })
-- curseur : triangle blanc à gauche + ligne blanche lumineuse
local cursor = make("Frame", { Name = "Cursor", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, 0),
	BackgroundTransparency = 1, ZIndex = 6 }, bar)
local line = make("Frame", { Name = "Line", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromScale(0, 0.5), Size = UDim2.new(1, 0, 0, 8),
	BackgroundColor3 = UIKit.White, ZIndex = 6 }, cursor)
UIKit.corner(line, 4)
make("UIStroke", { Thickness = 3, Color = UIKit.Ink }, line)
make("ImageLabel", { Name = "Glow", BackgroundTransparency = 1, Image = GameConfig.texture("Glow"), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.new(1.6, 0, 0, 70), ZIndex = 5 }, line)
local triangle = make("Frame", { Name = "Triangle", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(0, -BAR_PAD - 10, 0.5, 0), Size = UDim2.fromOffset(44, 64),
	BackgroundTransparency = 1, ClipsDescendants = true, ZIndex = 6 }, cursor)
local diamond = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0, 0.5), Size = UDim2.fromOffset(45, 45), Rotation = 45,
	BackgroundColor3 = UIKit.White, ZIndex = 6 }, triangle)
UIKit.corner(diamond, 6)
make("UIStroke", { Thickness = 5, Color = UIKit.Ink }, diamond)

-- bouton rond TIRER ! de 250 (#FFB15A -> #E5292F, contour 9) avec anneau qui pulse
local fireRing = make("Frame", { Name = "FireRing", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(1, -590, 1, -230), Size = UDim2.fromOffset(300, 300),
	BackgroundTransparency = 1 }, gameRoot)
UIKit.corner(fireRing, 150)
local fireRingStroke = make("UIStroke", { Thickness = 7, Color = hex(0xFFB15A) }, fireRing)
local fire = UIKit.button(gameRoot, { color = "fire", size = UDim2.fromOffset(250, 250), radius = 125, stroke = 9, lip = 12, text = "TIRER !", textSize = 72,
	anchor = Vector2.new(0.5, 0.5), position = UDim2.new(1, -590, 1, -236), name = "Fire", onClick = function()
		pressed:Fire()
	end })
Tween.every(fireRing, function(t)
	local k = (t % 0.9) / 0.9
	fireRing.Size = UDim2.fromOffset(270 + k * 90, 270 + k * 90)
	fireRingStroke.Transparency = k
end)

-- consigne en bas dans une pilule sombre
local hintBody, hintHolder = UIKit.pill(gameRoot, { size = UDim2.fromOffset(760, 64), anchor = Vector2.new(0.5, 1), position = UDim2.new(0.5, 0, 1, -40), lip = 0, stroke = 4 })
local hint = UIKit.text(hintBody, "", 32, { Size = UDim2.fromScale(1, 1) })

local function showGauge(on: boolean)
	if on then
		gaugeHolder.Visible = true
		gaugeHolder.Position = UDim2.new(1, 300, 0.5, -20)
		Tween.play(gaugeHolder, 0.35, { Position = UDim2.new(1, -176, 0.5, -20) }, Tween.Back, Tween.Out)
	else
		gaugeHolder.Visible = false
	end
	shotsRow.Visible = on
end

local function showGameUI(on: boolean)
	if on then
		gameRoot.Visible = true
		Hud.setVisible(false)
		Tween.pop(title, 0, 1.25)
		Tween.pop(fire.holder, 0.08, 1.15)
		Tween.pop(hintHolder, 0.12)
	else
		gameRoot.Visible = false
		Hud.setVisible(true)
	end
end

---------------------------------------------------------------- Bouton LANCER (Écran 1)

-- Gros bouton rond vert de 220 en bas à droite : icône canne + « LANCER », onde qui pulse, bulle « APPUIE POUR LANCER ! ».
local castRoot = make("Frame", { Name = "Cast", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(1, -180, 1, -210), Size = UDim2.fromOffset(220, 220),
	BackgroundTransparency = 1, Visible = false }, UIKit.hud)
local castOuter = make("Frame", { Name = "Outer", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(266, 266),
	BackgroundColor3 = UIKit.Ink, BackgroundTransparency = 0.45 }, castRoot)
UIKit.corner(castOuter, 133)
make("UIStroke", { Thickness = 5, Color = hex(0x25AE2C), Transparency = 0.3 }, castOuter)
local wave = make("Frame", { Name = "Wave", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(220, 220),
	BackgroundTransparency = 1 }, castRoot)
UIKit.corner(wave, 200)
local waveStroke = make("UIStroke", { Thickness = 8, Color = hex(0x8CF55A) }, wave)
local castBtn = UIKit.button(castRoot, { color = "green", size = UDim2.fromOffset(220, 220), radius = 110, stroke = 7, lip = 10, name = "Button", onClick = function()
	Fishing.castFromButton()
end })
local castIcon = UIKit.icon(castBtn.body, "Rod", 112, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, 72) })
UIKit.text(castBtn.body, "LANCER", 52, { title = true, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, 150), Size = UDim2.fromOffset(220, 60) })
Tween.every(wave, function(t)
	local k = (t % 1.3) / 1.3
	wave.Size = UDim2.fromOffset(220 + k * 120, 220 + k * 120)
	waveStroke.Transparency = k
	castIcon.Rotation = math.sin(t * 2.5) * 8
end)
-- bulle blanche « APPUIE POUR LANCER ! »
local bubble = make("Frame", { Name = "Bubble", AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, 40, 0, -40), Size = UDim2.fromOffset(330, 64),
	BackgroundColor3 = UIKit.White, Rotation = -4 }, castRoot)
UIKit.corner(bubble, 22)
make("UIStroke", { Thickness = 5, Color = UIKit.Ink }, bubble)
local bubbleText = make("TextLabel", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Text = "APPUIE POUR LANCER !", TextSize = 30, FontFace = UIKit.TitleFont,
	TextColor3 = UIKit.Ink }, bubble)
make("UIPadding", { PaddingBottom = UDim.new(0, -4) }, bubbleText)
Tween.every(bubble, function(t)
	bubble.Position = UDim2.new(1, 40, 0, -40 + math.sin(t * 3.2) * 6)
end)

function Fishing.showBubble(on: boolean)
	bubble.Visible = on
end

---------------------------------------------------------------- Déroulé

local function waitFor(seconds: number, interrupt: () -> boolean?)
	local t0 = os.clock()
	while os.clock() - t0 < seconds do
		if interrupt and interrupt() then
			return false
		end
		task.wait()
	end
	return true
end

-- Attend un tir avant timeout secondes. Renvoie vrai si tir.
-- Test automatique (Studio uniquement) : workspace:SetAttribute("DevAutoFish", true) ferre et tire tout seul ;
-- "loop" lance aussi en boucle et garde chaque poisson (test de fuites sur 50 lancers).
-- Le serveur valide toujours les durées, comme pour un joueur.
local function autoFish(): boolean
	local v = workspace:GetAttribute("DevAutoFish")
	return RunService:IsStudio() and (v == true or v == "loop")
end

local function waitPress(timeout: number): boolean
	local got = false
	local conn = pressed.Event:Connect(function()
		got = true
	end)
	if autoFish() and state == "bite" then
		task.delay(0.3, function()
			pressed:Fire()
		end)
	end
	waitFor(timeout, function()
		return got or state == "idle"
	end)
	conn:Disconnect()
	return got
end

local function reel(success: boolean)
	local s = session
	if not s then
		return { ok = false }
	end
	return Net.request("Reel", s.token, success)
end

-- Le poisson s'enfuit : le flotteur remonte, texte triste, nettoyage.
local function escape(text: string)
	UIKit.sound("fail")
	if session and session.bobber then
		VFX.splash(session.bobber.top.Position, Color3.fromRGB(200, 220, 255), 0.6)
	end
	UIKit.notify(text, "warning")
	showGameUI(false)
	armReset()
	clearCast()
	state = "idle"
end

-- Mini-jeu CHARGE / MAX. Renvoie vrai si tous les tirs sont réussis.
-- « PARFAIT ! » vert incliné qui pop avec deux étincelles, puis s'envole.
local function perfectPop(shot: number)
	local perfect = UIKit.text(gameRoot, "PARFAIT !", 84, { title = true, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(1, -660 + shot * 30, 0.5, -130),
		Size = UDim2.fromOffset(560, 100), Rotation = -9, gradient = { hex(0xB6FF7A), hex(0x2DC93A) } })
	Tween.pop(perfect, 0, 1.35)
	local s1 = VFX.sparkle(gameRoot, UIKit.White, 60, UDim2.new(1, -930 + shot * 30, 0.5, -110))
	local s2 = VFX.sparkle(gameRoot, UIKit.White, 44, UDim2.new(1, -400 + shot * 30, 0.5, -160))
	Tween.play(s1, 0.6, { Rotation = 90 })
	Tween.play(s2, 0.6, { Rotation = -90 })
	Tween.play(perfect, 0.7, { Position = perfect.Position - UDim2.fromOffset(0, 70), Rotation = -4 }, Tween.Quad, Tween.Out, 0.35)
	Tween.play(perfect, 0.35, { TextTransparency = 1 }, Tween.Quad, Tween.In, 0.7)
	task.delay(1.1, function()
		perfect:Destroy()
		s1:Destroy()
		s2:Destroy()
	end)
end

-- Mini-jeu CHARGE / MAX. Renvoie vrai si tous les tirs sont réussis.
-- La zone MAX est en haut de la jauge ; le curseur monte et redescend (aller-retour).
local function minigame(def): boolean
	showGauge(true)
	hint.Text = "Appuie quand le curseur est dans la zone MAX"
	barGradient.Enabled = true
	local zoneSize = def.zone
	local zoneTop = 0.96 -- haut de la zone MAX (part de la jauge, depuis le bas)
	local zoneBottom = zoneTop - zoneSize
	local drift = def.drift or 0 -- le poisson tire : la zone descend et remonte
	if drift > 0 then
		hint.Text = "Le poisson tire ! Suis la zone MAX"
	end
	local t0 = os.clock()
	zone.Size = UDim2.new(1, 16, zoneSize, 0)
	zone.Position = UDim2.new(0, -8, 1 - zoneTop, 0)
	local lastAuto = os.clock()
	local position = 0 -- curseur de 0 (bas) à 1 (haut)
	local direction = 1
	local moving = true
	local conn = RunService.RenderStepped:Connect(function(dt)
		if moving then
			-- un peu plus lent en bas, plus vif en haut : la « charge » monte
			position += direction * def.speed * 2 * dt * (0.75 + 0.5 * position)
			if position >= 1 then
				position, direction = 1, -1
			elseif position <= 0 then
				position, direction = 0, 1
			end
		end
		cursor.Position = UDim2.fromScale(0, 1 - position)
		if drift > 0 then
			zoneTop = 0.96 - drift * (0.5 - 0.5 * math.cos((os.clock() - t0) * 2.4))
			zoneBottom = zoneTop - zoneSize
			zone.Position = UDim2.new(0, -8, 1 - zoneTop, 0)
		end
		if autoFish() and moving and os.clock() - lastAuto > GameConfig.Fishing.MinShotTime + 0.15
			and math.abs(position - (zoneBottom + zoneSize / 2)) < zoneSize * 0.3 then
			lastAuto = os.clock()
			pressed:Fire()
		end
		local t = os.clock()
		local inZone = position >= zoneBottom and position <= zoneTop
		zone.BackgroundTransparency = (if inZone then 0 else 0.15) + 0.1 * math.sin(t * 12)
		zoneGlow.ImageTransparency = if inZone then 0 else 0.4 + 0.2 * math.sin(t * 12)
	end)
	local ok = true
	setShots(0, def.shots)
	for shot = 1, def.shots do
		if not waitPress(GameConfig.Fishing.MaxShotTime - 0.5) then
			ok = false
			break
		end
		if position >= zoneBottom and position <= zoneTop then
			-- tir réussi : pastille remplie, la jauge tremble, flash bref, « PARFAIT ! », son qui monte
			setShots(shot, def.shots)
			Tween.punch(shotDots[shot], 1.5, 0.3)
			Tween.shake(gaugeHolder, 8, 0.25)
			VFX.flash(Color3.new(1, 1, 1), 0.12, 0.7)
			UIKit.sound("perfect", 1 + shot * 0.15)
			perfectPop(shot)
			Fishing.onShot(true)
		else
			-- raté : la jauge devient rouge et secoue
			ok = false
			moving = false
			barGradient.Enabled = false
			bar.BackgroundColor3 = hex(0xFF3B5C)
			Tween.shake(gaugeHolder, 16, 0.5)
			gaugeStroke.Color = hex(0xFF3B5C)
			hint.Text = "Raté…"
			waitFor(0.6)
			gaugeStroke.Color = hex(0x24398A)
			bar.BackgroundColor3 = UIKit.White
			break
		end
	end
	conn:Disconnect()
	return ok
end

-- Rappelé à chaque tir réussi (tension de la canne).
function Fishing.onShot(_success: boolean) end

-- Effet de prise propre à la canne, autour du point d'eau.
local function rodCatchFX(rod, at: Vector3)
	local water = Vector3.new(at.X, Map.WaterY + 0.05, at.Z)
	local function disc(color: Color3, radius: number, life: number, material: Enum.Material?)
		local d = make("Part", { Shape = Enum.PartType.Cylinder, Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false,
			Material = material or Enum.Material.Neon, Color = color, Transparency = 1, Size = Vector3.new(0.08, radius * 2, radius * 2),
			CFrame = CFrame.new(water) * CFrame.Angles(0, 0, math.rad(90)) }, workspace)
		Tween.play(d, 0.3, { Transparency = 0.35 })
		task.delay(life, function()
			Tween.play(d, 0.6, { Transparency = 1 })
		end)
		task.delay(life + 0.7, function()
			d:Destroy()
		end)
		return d
	end
	if rod.id == "Ocean" then
		VFX.burst(water, { color = rod.glow, color2 = rod.color2, count = 50, speed = 10, size = 0.8, lifetime = 1.6, texture = "Bubble", gravity = -6, spread = 40 })
		VFX.ripple(water, rod.glow, 18, 1.2, 14)
	elseif rod.id == "Lava" then
		-- l'eau devient orange et lumineuse
		local d = disc(Color3.fromRGB(255, 110, 20), 9, 1.6)
		make("PointLight", { Color = Color3.fromRGB(255, 140, 40), Range = 26, Brightness = 4 }, d)
		VFX.burst(water, { color = rod.color2, color2 = rod.glow, count = 60, speed = 16, size = 0.5, lifetime = 1.2, gravity = 25, spread = 50 })
	elseif rod.id == "Celestial" then
		-- disque d'eau qui devient un ciel étoilé violet, anneau doré
		local d = disc(Color3.fromRGB(70, 20, 120), 11, 2.2, Enum.Material.Glass)
		d.Material = Enum.Material.Neon
		VFX.burst(water + Vector3.new(0, 0.3, 0), { color = Color3.new(1, 1, 1), color2 = rod.color2, count = 80, speed = 3, size = 0.4, lifetime = 2.2, spread = 90 })
		VFX.ripple(water + Vector3.new(0, 0.1, 0), rod.color2, 24, 1.4, 16)
		task.delay(0.3, VFX.ripple, water + Vector3.new(0, 0.1, 0), rod.color2, 16, 1.2, 10)
	elseif rod.id == "Neon" then
		VFX.ripple(water, rod.glow, 16, 0.9, 16)
		task.delay(0.12, VFX.ripple, water, rod.color2, 12, 0.9, 12)
		VFX.burst(water, { color = rod.glow, color2 = rod.color2, count = 40, speed = 14, size = 0.4, lifetime = 1, spread = 40 })
	elseif rod.id == "Aurora" then
		local d = disc(rod.glow, 9, 1.4)
		Tween.every(d, function(t)
			d.Color = Color3.fromHSV((0.4 + 0.2 * math.sin(t * 3)) % 1, 0.6, 1)
		end)
		VFX.burst(water, { color = rod.glow, color2 = rod.color2, count = 50, speed = 12, size = 0.5, lifetime = 1.4, spread = 60 })
	elseif rod.id == "Willow" then
		VFX.burst(water, { color = rod.glow, color2 = Color3.fromRGB(60, 160, 70), count = 30, speed = 10, size = 0.6, lifetime = 1.4, gravity = 8, spread = 60 })
	end
end

-- Plie la canne en main (0 = droite) : la ligne tire sur le bout (RodModel.bend).
local function bendRod(amount: number)
	local tool = rodTool()
	local handle = tool and tool:FindFirstChild("Handle")
	if handle then
		RodModel.bend(handle, amount)
	end
end

-- Le poisson jaillit de l'eau (colonne d'eau, ondes) et file en arc vers le joueur (0,6 s) : le nez suit la trajectoire,
-- un tonneau, la queue qui bat fort, des gouttes qui tombent derrière lui.
local function fishJump(speciesId: string, from: Vector3)
	local species = GameConfig.FishById[speciesId]
	local rig = FishModel.build(species, math.clamp(species.size, 1.5, 4))
	rig.model.Parent = workspace
	local hrp = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	local to = if hrp then hrp.Position + Vector3.new(0, 2.5, 0) + hrp.CFrame.LookVector * 3 else from + Vector3.new(0, 6, 0)
	local function at(k: number): Vector3
		return from:Lerp(to, k) + Vector3.new(0, math.sin(k * math.pi) * 7, 0)
	end
	local drops = Instance.new("ParticleEmitter")
	drops.Texture = GameConfig.texture("Bubble")
	drops.Color = ColorSequence.new(Color3.fromRGB(200, 235, 255))
	drops.Size = NumberSequence.new(0.18, 0.05)
	drops.Lifetime = NumberRange.new(0.35, 0.6)
	drops.Speed = NumberRange.new(1, 3)
	drops.SpreadAngle = Vector2.new(180, 180)
	drops.Acceleration = Vector3.new(0, -45, 0)
	drops.Rate = 60
	drops.LightEmission = 0.3
	drops.Parent = rig.parts[1]
	local t0 = os.clock()
	local done = false
	local conn
	conn = RunService.RenderStepped:Connect(function()
		local k = math.min((os.clock() - t0) / 0.6, 1)
		local p = at(k)
		local dir = if k < 0.97 then at(k + 0.03) - p else p - at(k - 0.03)
		FishModel.pose(rig, CFrame.lookAt(p, p + dir) * CFrame.Angles(0, 0, k * math.pi * 2), os.clock(), 3)
		if k >= 1 then
			conn:Disconnect()
			done = true
		end
	end)
	VFX.burst(from, { color = Color3.new(1, 1, 1), color2 = Color3.fromRGB(150, 210, 255), count = 30, speed = 12, size = 0.35, lifetime = 0.9, gravity = 30, spread = 20,
		texture = "Splash" })
	for n = 0, 2 do
		task.delay(n * 0.15, VFX.ripple, from, Color3.fromRGB(210, 235, 255), 5 + n * 3, 1, 8)
	end
	task.delay(0.6, function()
		VFX.burst(to, { color = GameConfig.RaritiesById[species.rarity].color, count = 20, speed = 6, size = 0.5, lifetime = 0.6 })
		task.delay(0.15, function()
			if not done then
				conn:Disconnect()
			end
			rig.model:Destroy()
		end)
	end)
end

-- Sac plein (le serveur refuse le lancer, rien n'est vendu tout seul) : notification qui secoue, avec les deux sorties.
local function inventoryFull()
	local note = UIKit.notify("Inventaire plein !", "warning", { icon = "Bag", time = 6, buttons = {
		{ text = "Vendre les communs", color = "orange", onClick = function()
			local response = Net.request("SellCommons")
			if UIKit.check(response) then
				UIKit.notify(Format.sold(response.count, response.coins), "reward")
			end
		end },
		{ text = "Ouvrir l'inventaire", color = "blue", onClick = function()
			require(script.Parent.Inventory).open()
		end },
	} })
	-- frétille (rotation : la position est déjà animée par la pile de notifications)
	local base = note.Rotation
	Tween.value(1, 0, 0.7, function(k)
		note.Rotation = base + math.sin(k * 40) * 7 * k
	end)
end

local function cast()
	if state ~= "idle" or RarityReveal.busy() then
		return
	end
	local character = player.Character
	local hrp = character and character:FindFirstChild("HumanoidRootPart")
	if not hrp or not rodTool() then
		return
	end
	if not (Layout.onDock(hrp.Position) or Layout.onLava(hrp.Position)) then
		UIKit.notify("Va au bout du ponton pour pêcher ! (Boutique > Aquarium > Ponton)", "warning")
		return
	end
	state = "casting"
	local response = Net.request("Cast")
	if not response.ok then
		if response.full then
			inventoryFull()
		else
			UIKit.check(response)
		end
		state = "idle"
		return
	end
	local receivedAt = os.clock()
	local rod = currentRod()
	session = response
	-- caméra de 3/4 côté pendant l'armé et le lancer, puis elle suit le flotteur (references/ref2-cannes s03-s05)
	local target = castTarget()
	local bobberPos: Vector3? = nil
	local base = hrp.CFrame
	local release = cameraShot(function()
		-- en vol : recule au-dessus de l'épaule pour voir le flotteur tomber dans le lac
		return (base * (if bobberPos then CFrame.new(4, 6, 10) else CFrame.new(9, 3.5, 2))).Position
	end, function()
		local body = hrp.Position + Vector3.new(0, 1.5, 0) + base.LookVector * 2
		return if bobberPos then body:Lerp(bobberPos, 0.75) else body
	end, 0.35)
	addCleanup(release)
	-- armer en arrière en tournant le torse (0,35 s), pause, fouetter (FishCast : le flotteur part vers 0,57 s)
	local animated = playAnim("FishCast", 0.1)
	if not animated then
		armPose(math.rad(200), 0.35, Tween.Quad)
	end
	task.wait(0.45)
	if state ~= "casting" then
		return
	end
	if not animated then
		armPose(math.rad(60), 0.25, Tween.Back)
	end
	UIKit.sound("cast")
	task.wait(0.12)

	-- flotteur en parabole (0,7 s) depuis le bout de la canne
	local bobber = makeBobber(rod)
	local line = makeLine(rod)
	session.bobber = bobber
	addCleanup(function()
		bobber.model:Destroy()
		line.a0:Destroy()
		line.a1:Destroy()
	end)
	-- le flotteur est dans l'eau : celui posé sur la canne (RodModel) disparaît jusqu'à la fin du lancer
	-- (sinon, pendant la prise, la lumière par en dessous le fait briller dans les mains du joueur)
	local tool = rodTool()
	if tool then
		for _, part in tool:GetDescendants() do
			if part:IsA("BasePart") and string.find(part.Name, "^Bobber") then
				local was = part.Transparency
				part.Transparency = 1
				addCleanup(function()
					part.Transparency = was
				end)
			end
		end
	end
	local start = rodTip() or hrp.Position + Vector3.new(0, 4, 0)
	bobberPos = start
	local lineConn = RunService.RenderStepped:Connect(function()
		local tip = rodTip()
		if tip then
			line.a0.WorldCFrame = CFrame.lookAt(tip, tip + Vector3.new(0, -1, 0))
		end
		local b = bobberPos :: Vector3
		line.a1.WorldCFrame = CFrame.lookAt(b, b + Vector3.new(0, 1, 0))
	end)
	addCleanup(function()
		lineConn:Disconnect()
	end)
	local flight = 0.7
	local t0 = os.clock()
	while os.clock() - t0 < flight do
		local k = (os.clock() - t0) / flight
		bobberPos = start:Lerp(target, k) + Vector3.new(0, math.sin(k * math.pi) * 9, 0)
		line.beam.CurveSize0 = math.sin(k * math.pi) * 3
		bobber.place(CFrame.new(bobberPos))
		task.wait()
	end
	bobberPos = target
	bobber.place(CFrame.new(target))
	line.beam.CurveSize0 = 1.5
	bobber.trail.Enabled = false
	-- impact (flash, gouttes, ondes, lueur, signature de la canne) ; la caméra reste un instant sur le flotteur
	RodFx.impact(rod, target)
	local landedAt = os.clock()
	task.delay(1, release, 0.8)
	if not playAnim("FishWait", 0.3) then
		armPose(math.rad(45), 0.3)
	end
	if state ~= "casting" then
		return
	end

	-- attente : le flotteur s'enfonce puis remonte avec de petits rebonds (≈ 1 s), puis tangue (±0,15 stud, 1,5 s) ;
	-- une onde toutes les 1,2 s
	state = "waiting"
	local biteAt = receivedAt + response.biteIn
	local lastRipple = os.clock()
	while os.clock() < biteAt do
		if state ~= "waiting" then
			return
		end
		local t = os.clock()
		local since = t - landedAt
		-- enfoncé à l'impact, puis 3 rebonds qui s'amortissent (une période = 0,4 s)
		local settle = -0.9 * math.exp(-3 * since) * math.cos(since * math.pi * 2 * 2.5)
		bobberPos = target + Vector3.new(0, settle + math.sin(t * math.pi * 2 / 1.5) * 0.15 * math.min(since, 1), 0)
		bobber.place(CFrame.new(bobberPos) * CFrame.Angles(math.sin(t * 2) * 0.12, 0, math.cos(t * 1.7) * 0.12))
		if t - lastRipple > 1.2 then
			lastRipple = t
			VFX.ripple(target, rod.glow, 5, 1.4, 8)
		end
		task.wait()
	end

	-- touche : le flotteur plonge 2 fois, gros « ! », halo de la couleur de la rareté sous l'eau, bulles
	state = "bite"
	local rarity = GameConfig.RaritiesById[rarityOfDifficulty(response.zone)]
	local halo = VFX.halo(target - Vector3.new(0, 1.2, 0), rarity.color)
	addCleanup(function()
		halo:Destroy()
	end)
	VFX.burst(target - Vector3.new(0, 1, 0), { color = Color3.new(1, 1, 1), color2 = rarity.color, count = 14, speed = 3, size = 0.35, lifetime = 1,
		texture = "Bubble", gravity = -4, spread = 25 })
	-- « ! » jaune géant au-dessus du flotteur, qui rebondit et penche
	local mark = make("BillboardGui", { Size = UDim2.fromOffset(170, 200), StudsOffsetWorldSpace = Vector3.new(0, 4, 0), AlwaysOnTop = true, LightInfluence = 0 }, bobber.top)
	local markLabel = UIKit.text(mark, "!", 170, { title = true, Size = UDim2.fromScale(1, 1), color = hex(0xFFE14D) })
	Tween.pop(markLabel, 0, 1.5)
	Tween.every(markLabel, function(t)
		markLabel.Position = UDim2.fromOffset(0, -math.abs(math.sin(t * 9)) * 18)
		markLabel.Rotation = 8 + math.sin(t * 9) * 6
	end)
	UIKit.sound("bite")
	UIKit.sound("bubbles", 1.1)
	VFX.sound3D("splash", target, 1.4)
	-- écran « FERRE-LE ! » : titre, bouton TIRER, consigne (la jauge arrive après le ferrage)
	showGauge(false)
	hint.Text = if UIKit.touch then "Touche TIRER ! pour ferrer" else "TIRER ! (clic ou Espace) pour ferrer"
	showGameUI(true)
	castRoot.Visible = false
	task.spawn(function()
		for _ = 1, 2 do
			if state ~= "bite" then
				return
			end
			for k = 0, 1, 0.1 do
				bobberPos = target - Vector3.new(0, math.sin(k * math.pi) * 0.9, 0)
				bobber.place(CFrame.new(bobberPos))
				bendRod(math.sin(k * math.pi) * 0.3) -- le bout de la canne pique avec le flotteur
				task.wait(0.025)
			end
			VFX.ripple(target, rarity.color, 6, 0.7, 8)
		end
	end)
	local struck = waitPress(response.react)
	mark:Destroy()
	if not struck or state ~= "bite" then
		reel(false)
		escape("Trop tard… le poisson est parti !")
		return
	end
	-- mini-jeu
	state = "game"
	if not playAnim("FishFight", 0.2) then
		armPose(math.rad(70), 0.2)
	end
	local tension = RunService.RenderStepped:Connect(function()
		local t = os.clock()
		bobberPos = target + Vector3.new(math.sin(t * 13) * 0.3, -0.4 + math.sin(t * 7) * 0.2, math.cos(t * 11) * 0.3)
		bobber.place(CFrame.new(bobberPos))
		-- la canne plie par à-coups quand le poisson tire
		bendRod(0.55 + 0.3 * math.abs(math.sin(t * 4.3)) + 0.08 * math.sin(t * 17))
	end)
	addCleanup(function()
		tension:Disconnect()
		bendRod(0)
	end)
	local won = minigame(response)
	tension:Disconnect()
	if won then
		showGameUI(false)
	end
	if not won then
		Tween.value(0.7, 0, 0.4, bendRod, Tween.Back, Tween.Out) -- la canne se redresse en vibrant
		reel(false)
		escape("Raté ! Le poisson s'est enfui…")
		return
	end
	local result = reel(true)
	if not result.ok or not result.caught then
		if not result.ok then
			UIKit.check(result)
		end
		escape("Le poisson s'est décroché…")
		return
	end

	-- prise : RarityReveal met en scène (plans de caméra selon la rareté) et appelle leap() au jaillissement.
	-- Jusque-là, le joueur tire : ligne tendue, canne pliée, flotteur qui s'agite.
	state = "reveal"
	local pull = RunService.RenderStepped:Connect(function()
		local t = os.clock()
		local p = target + Vector3.new(math.sin(t * 17) * 0.35, -0.6 + math.sin(t * 9) * 0.25, math.cos(t * 13) * 0.35)
		bobberPos = p
		bobber.place(CFrame.new(p))
		bendRod(0.6 + 0.35 * math.abs(math.sin(t * 5.1)))
	end)
	addCleanup(function()
		pull:Disconnect()
	end)
	RarityReveal.play(result, {
		target = target,
		leap = function()
			pull:Disconnect()
			Tween.value(0.7, 0, 0.4, bendRod, Tween.Back, Tween.Out) -- la canne se redresse en vibrant
			rodCatchFX(rod, target)
			fishJump(result.species, target)
			if not playAnim("FishCatch", 0.1) then
				armPose(math.rad(160), 0.3, Tween.Back)
			end
			clearCast()
			task.delay(0.6, armReset, 0.4)
		end,
	})
	state = "idle"
end

-- Prise d'un autre joueur : seulement la gerbe et le flash, au moment où son poisson jaillit (sans toucher à la caméra).
Net.on("CatchFx", function(fisher: Player, rarityId: string)
	local rarity = GameConfig.RaritiesById[rarityId]
	local character = fisher.Character
	local me = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if fisher == player or not rarity or not me or not (character and character:FindFirstChild("HumanoidRootPart")) then
		return
	end
	local at = castTarget(character)
	if (me.Position - at).Magnitude > 250 then
		return
	end
	task.delay(RarityReveal.leapDelay(rarityId), function()
		local color = GameConfig.Effects[rarityId].light or rarity.color
		VFX.splash(at, color, 0.7 + rarity.order * 0.35)
		VFX.burst(at + Vector3.new(0, 1, 0), { texture = "Glow", color = Color3.new(1, 1, 1), color2 = color, count = 1, speed = 0, size = 4 + rarity.order,
			lifetime = 0.25, spread = 0 })
		VFX.lightPulse(at + Vector3.new(0, 1.5, 0), color, 14 + rarity.order * 4, 0.8)
		VFX.sound3D("bigSplash", at)
	end)
end)

-- Clic avec la canne en main : lancer ; pendant la touche ou le mini-jeu : tirer.
local function onActivate()
	-- pendant une cinématique (caméra scriptée), un clic ne lance rien et n'affiche rien
	if state == "idle" and workspace.CurrentCamera.CameraType ~= Enum.CameraType.Scriptable then
		task.spawn(cast)
	elseif state == "bite" or state == "game" then
		pressed:Fire()
	end
end

local function hookTool(tool: Instance)
	if tool:IsA("Tool") and tool.Name == "FishingRod" then
		tool.Activated:Connect(onActivate)
		tool.Unequipped:Connect(function()
			if state ~= "idle" and state ~= "reveal" then
				if session and session.token then
					task.spawn(reel, false)
				end
				showGameUI(false)
				armReset()
				clearCast()
				state = "idle"
			end
		end)
	end
end

local function onCharacter(character: Model)
	state = "idle"
	table.clear(tracks) -- nouvel Animator : les pistes seront rechargées
	clearCast()
	character.ChildAdded:Connect(hookTool)
end
if player.Character then
	onCharacter(player.Character)
end
player.CharacterAdded:Connect(onCharacter)

-- Espace / bouton A pendant la touche et le mini-jeu (le saut est bloqué à ce moment-là).
ContextActionService:BindActionAtPriority("FishingShoot", function(_, inputState)
	if inputState ~= Enum.UserInputState.Begin then
		return Enum.ContextActionResult.Pass
	end
	if state == "bite" or state == "game" then
		pressed:Fire()
		return Enum.ContextActionResult.Sink
	end
	return Enum.ContextActionResult.Pass
end, false, Enum.ContextActionPriority.High.Value, Enum.KeyCode.Space, Enum.KeyCode.ButtonA)

-- Studio : Maj + 1…6 force la rareté du prochain poisson.
if RunService:IsStudio() then
	local keys = { Enum.KeyCode.One, Enum.KeyCode.Two, Enum.KeyCode.Three, Enum.KeyCode.Four, Enum.KeyCode.Five, Enum.KeyCode.Six }
	UserInputService.InputBegan:Connect(function(input, processed)
		if processed or not UserInputService:IsKeyDown(Enum.KeyCode.LeftShift) then
			return
		end
		local index = table.find(keys, input.KeyCode)
		if index then
			local rarity = GameConfig.Rarities[index]
			if UIKit.check(Net.request("DevForceRarity", rarity.id)) then
				UIKit.notify("Test : prochain poisson " .. rarity.name, "info")
			end
		end
	end)
	task.spawn(function()
		while true do
			task.wait(1)
			if workspace:GetAttribute("DevAutoFish") == "loop" and state == "idle" and not RarityReveal.busy() then
				task.spawn(cast)
			end
		end
	end)
end

---------------------------------------------------------------- Bouton LANCER

-- Lance depuis le gros bouton : sort la canne si elle est dans le sac.
function Fishing.castFromButton()
	if state ~= "idle" then
		return
	end
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid and not rodTool() then
		local tool = player.Backpack:FindFirstChild("FishingRod")
		if tool then
			humanoid:EquipTool(tool)
			task.wait(0.1)
		end
	end
	task.spawn(cast)
end

-- Panneaux des coins de pêche : masqués quand on y pêche (ils passaient devant la canne) ;
-- « Canne de Lave requise » disparaît quand on a la canne de Lave ou mieux.
local spotLabels: { BillboardGui } = {}
local lavaText: TextLabel? = nil
task.spawn(function()
	local map = workspace:WaitForChild("Map")
	local zone = map:WaitForChild("Dock"):WaitForChild("FishingZone")
	local sign = map:WaitForChild("Lake"):WaitForChild("LavaPool"):WaitForChild("Sign")
	spotLabels = { zone:WaitForChild("Label"), sign:WaitForChild("Label") }
	lavaText = spotLabels[2]:FindFirstChildOfClass("TextLabel")
end)
local lavaOrder = GameConfig.RodsById[Map.LavaPool.Rod].order
local function hasLavaRod(): boolean
	local data = State.data
	for id in if data then data.Rods else {} do
		local rod = GameConfig.RodsById[id]
		if rod and rod.order >= lavaOrder then
			return true
		end
	end
	return false
end

-- Visible au repos, près du ponton, sans fenêtre ouverte ni révélation.
local castShown = false
RunService.Heartbeat:Connect(function()
	local hrp = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	local near = hrp ~= nil and (Layout.onDock(hrp.Position) or Layout.onLava(hrp.Position))
	for _, label in spotLabels do
		label.Enabled = not near
	end
	if lavaText then
		lavaText.Text = if hasLavaRod() then "Bassin de lave" else "Bassin de lave\nCanne de Lave requise"
	end
	local show = near and state == "idle" and not UIKit.isOpen() and not RarityReveal.busy()
	if show ~= castShown then
		castShown = show
		if show then
			castRoot.Visible = true
			Tween.pop(castRoot, 0, 1.15)
			local data = State.data
			bubble.Visible = data ~= nil and (data.Stats.Caught or 0) < 3
		else
			Tween.play(Tween.scaleOf(castRoot), 0.15, { Scale = 0 }, Tween.Back, Tween.In)
			task.delay(0.15, function()
				if not castShown then
					castRoot.Visible = false
				end
			end)
		end
	end
end)

return Fishing
