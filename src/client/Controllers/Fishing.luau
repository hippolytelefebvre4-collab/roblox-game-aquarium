-- Pêche côté client : lancer (animation par Motor6D), flotteur en parabole, attente, touche, mini-jeu CHARGE / MAX,
-- prise (le poisson sort de l'eau en arc, effet propre à la canne), puis révélation (RarityReveal).
-- Le serveur a déjà tiré le poisson au lancer : on ne reçoit que le délai et la difficulté du mini-jeu.
-- Studio : Maj + 1…6 force la rareté du prochain poisson (1 = Commun … 6 = Mythique).

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage.Shared
local GameConfig = require(Shared.GameConfig)
local Layout = require(Shared.Layout)
local Net = require(Shared.Net)
local FishModel = require(Shared.FishModel)
local RarityReveal = require(script.Parent.RarityReveal)
local Tween = require(script.Parent.Tween)
local UIKit = require(script.Parent.UIKit)
local VFX = require(script.Parent.VFX)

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

local function armReset(time: number?)
	if stopArm then
		stopArm()
	end
	local rest = math.rad(80)
	stopArm = Tween.value(armAngle, rest, time or 0.3, function(v)
		armAngle = v
		if v == rest then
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

-- Point d'eau visé : devant le joueur, ramené dans le lac.
local function castTarget(): Vector3
	local hrp = player.Character.HumanoidRootPart
	local look = Vector3.new(hrp.CFrame.LookVector.X, 0, hrp.CFrame.LookVector.Z).Unit
	local p = hrp.Position + look * GameConfig.Fishing.CastDistance
	local lake = Map.LakeCenter
	local flat = Vector3.new(p.X - lake.X, 0, p.Z - lake.Z)
	if flat.Magnitude > Map.LakeRadius - 6 then
		flat = flat.Unit * (Map.LakeRadius - 6)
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

local function makeBobber(rod)
	local model = Instance.new("Model")
	model.Name = "Bobber"
	local top = make("Part", { Shape = Enum.PartType.Ball, Size = Vector3.one * 0.7, Color = Color3.fromRGB(235, 45, 45), Material = Enum.Material.SmoothPlastic,
		Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false }, model)
	local bottom = make("Part", { Shape = Enum.PartType.Ball, Size = Vector3.new(0.68, 0.55, 0.68), Color = Color3.new(1, 1, 1), Anchored = true,
		CanCollide = false, CanQuery = false, CanTouch = false }, model)
	local stick = make("Part", { Size = Vector3.new(0.07, 0.5, 0.07), Color = Color3.new(1, 1, 1), Anchored = true, CanCollide = false, CanQuery = false,
		CanTouch = false }, model)
	model.PrimaryPart = top
	-- traînée de la couleur de la canne
	local a0 = make("Attachment", { Position = Vector3.new(0, 0.2, 0) }, top)
	local a1 = make("Attachment", { Position = Vector3.new(0, -0.2, 0) }, top)
	local trail = make("Trail", { Attachment0 = a0, Attachment1 = a1, Color = ColorSequence.new(rod.color, rod.color2), LightEmission = 1, Lifetime = 0.35,
		Transparency = NumberSequence.new(0.2, 1), WidthScale = NumberSequence.new(1, 0.2), FaceCamera = true }, top)
	model.Parent = workspace
	local function place(cf: CFrame)
		top.CFrame = cf * CFrame.new(0, 0.12, 0)
		bottom.CFrame = cf * CFrame.new(0, -0.15, 0)
		stick.CFrame = cf * CFrame.new(0, 0.55, 0)
	end
	return { model = model, place = place, trail = trail, top = top }
end

-- Ligne : Beam entre deux attachements du Terrain mis à jour à chaque image (bout de canne -> flotteur).
local function makeLine(rod)
	local a0 = make("Attachment", { Name = "LineStart" }, workspace.Terrain)
	local a1 = make("Attachment", { Name = "LineEnd" }, workspace.Terrain)
	local beam = make("Beam", { Attachment0 = a0, Attachment1 = a1, Width0 = 0.05, Width1 = 0.05, FaceCamera = true, LightEmission = 0.6,
		Color = ColorSequence.new(Color3.fromRGB(235, 240, 255), rod.color), Segments = 16, CurveSize0 = 0, CurveSize1 = 0 }, a0)
	return { a0 = a0, a1 = a1, beam = beam }
end

---------------------------------------------------------------- Interface du mini-jeu

local gameRoot = make("Frame", { Name = "Minigame", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 300, 0.5, -20), Size = UDim2.fromOffset(330, 470),
	BackgroundTransparency = 1, Visible = false }, UIKit.hud)
-- jauge verticale (dégradé vert -> rouge)
local gaugeBody, gaugeHolder, gaugeStroke = UIKit.panel(gameRoot, { color = { Color3.fromRGB(255, 70, 60), Color3.fromRGB(80, 230, 90) }, size = UDim2.fromOffset(80, 400),
	position = UDim2.fromOffset(20, 30), radius = 20, stroke = 4, name = "Gauge" })
gaugeBody.ClipsDescendants = true
local gaugeInner = make("Frame", { Size = UDim2.new(1, -16, 1, -16), Position = UDim2.fromOffset(8, 8), BackgroundTransparency = 1, ZIndex = 3 }, gaugeBody)
local zone = make("Frame", { Name = "Max", Size = UDim2.new(1, 0, 0.3, 0), BackgroundColor3 = Color3.fromRGB(255, 255, 160), ZIndex = 4 }, gaugeInner)
UIKit.corner(zone, 10)
local zoneStroke = make("UIStroke", { Color = Color3.new(1, 1, 1), Thickness = 3 }, zone)
UIKit.text(zone, "MAX", 22, { Size = UDim2.fromScale(1, 1), ZIndex = 5, FontFace = UIKit.TitleFont })
local cursor = make("Frame", { Name = "Cursor", AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.new(1, 26, 0, 12), Position = UDim2.fromScale(0.5, 1),
	BackgroundColor3 = Color3.new(1, 1, 1), ZIndex = 7 }, gaugeInner)
UIKit.corner(cursor, 6)
UIKit.stroke(cursor, 3)
local chargeLabel = UIKit.text(gameRoot, "CHARGE", 30, { Position = UDim2.fromOffset(0, -8), Size = UDim2.fromOffset(120, 36), FontFace = UIKit.TitleFont })
local shotsLabel = UIKit.text(gameRoot, "", 26, { Position = UDim2.fromOffset(110, 30), Size = UDim2.fromOffset(200, 34) })
-- gros bouton rond « TIRER »
local fireBody, fireHolder = UIKit.panel(gameRoot, { color = "red", size = UDim2.fromOffset(170, 170), position = UDim2.fromOffset(130, 200), radius = 85, stroke = 5, name = "Fire" })
UIKit.text(fireBody, "TIRER", 40, { Size = UDim2.fromScale(1, 1), ZIndex = 5, FontFace = UIKit.TitleFont })
local fireScale = make("UIScale", {}, fireHolder)
local fireHit = make("TextButton", { Text = "", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 9 }, fireHolder)
Tween.every(fireHolder, function(t)
	if not fireHolder:GetAttribute("Pressed") then
		fireScale.Scale = 1 + 0.06 * math.sin(t * 8)
	end
end)
local hint = UIKit.text(gameRoot, if UIKit.touch then "Touche TIRER dans la zone MAX" else "Clic ou Espace dans la zone MAX", 18,
	{ Position = UDim2.fromOffset(110, 380), Size = UDim2.fromOffset(220, 40), TextWrapped = true })

-- « FERRER ! » pendant la touche
local strike = make("Frame", { Name = "Strike", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.62), Size = UDim2.fromOffset(280, 90),
	BackgroundTransparency = 1, Visible = false }, UIKit.hud)
local strikeBody = UIKit.panel(strike, { color = "orange", size = UDim2.fromScale(1, 1), radius = 24, stroke = 4 })
UIKit.text(strikeBody, "FERRER !", 46, { Size = UDim2.fromScale(1, 1), ZIndex = 5, FontFace = UIKit.TitleFont })
UIKit.sweep(strikeBody, 1)
local strikeHit = make("TextButton", { Text = "", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 9 }, strike)

local pressed = Instance.new("BindableEvent") -- tir (clic, toucher, Espace)

fireHit.Activated:Connect(function()
	pressed:Fire()
end)
strikeHit.Activated:Connect(function()
	pressed:Fire()
end)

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
-- Test automatique (Studio uniquement) : workspace:SetAttribute("DevAutoFish", true) ferre et tire tout seul.
-- Le serveur valide toujours les durées, comme pour un joueur.
local function autoFish(): boolean
	return RunService:IsStudio() and workspace:GetAttribute("DevAutoFish") == true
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
	armReset()
	clearCast()
	state = "idle"
end

-- Mini-jeu CHARGE / MAX. Renvoie vrai si tous les tirs sont réussis.
local function minigame(def): boolean
	gameRoot.Visible = true
	Tween.pop(gameRoot)
	UIKit.recolor(gaugeBody, { Color3.fromRGB(255, 70, 60), Color3.fromRGB(80, 230, 90) })
	local zoneSize = def.zone
	local lastAuto = os.clock()
	local position = 0 -- curseur de 0 (bas) à 1 (haut)
	local direction = 1
	local zoneBottom = 0
	local function newZone()
		zoneBottom = 0.35 + math.random() * (0.65 - zoneSize)
		Tween.play(zone, 0.2, { Position = UDim2.fromScale(0, 1 - zoneBottom - zoneSize), Size = UDim2.fromScale(1, zoneSize) }, Tween.Back, Tween.Out)
	end
	newZone()
	local moving = true
	local conn = RunService.RenderStepped:Connect(function(dt)
		if moving then
			position += direction * def.speed * 2 * dt
			if position >= 1 then
				position, direction = 1, -1
			elseif position <= 0 then
				position, direction = 0, 1
			end
		end
		cursor.Position = UDim2.fromScale(0.5, 1 - position)
		if autoFish() and moving and os.clock() - lastAuto > GameConfig.Fishing.MinShotTime + 0.15
			and math.abs(position - (zoneBottom + zoneSize / 2)) < zoneSize * 0.3 then
			lastAuto = os.clock()
			pressed:Fire()
		end
		local t = os.clock()
		zone.BackgroundTransparency = 0.15 + 0.15 * math.sin(t * 10)
		zoneStroke.Transparency = 0.3 * math.sin(t * 10)
	end)
	local ok = true
	for shot = 1, def.shots do
		shotsLabel.Text = string.format("Tir %d / %d", shot, def.shots)
		Tween.punch(shotsLabel, 1.2)
		if not waitPress(GameConfig.Fishing.MaxShotTime - 0.5) then
			ok = false
			break
		end
		fireHolder:SetAttribute("Pressed", true)
		fireScale.Scale = 0.88
		Tween.play(fireScale, 0.2, { Scale = 1 }, Tween.Back, Tween.Out)
		task.delay(0.2, function()
			fireHolder:SetAttribute("Pressed", nil)
		end)
		if position >= zoneBottom and position <= zoneBottom + zoneSize then
			-- tir réussi : la jauge tremble, flash, « PARFAIT ! », son qui monte
			Tween.shake(gaugeHolder, 6, 0.25)
			VFX.flash(Color3.new(1, 1, 1), 0.2, 0.6)
			UIKit.sound("perfect", 1 + shot * 0.15)
			local perfect = UIKit.text(gameRoot, "PARFAIT !", 44, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(60, 30 + (1 - position) * 400),
				Size = UDim2.fromOffset(260, 50), FontFace = UIKit.TitleFont, TextColor3 = Color3.fromRGB(255, 240, 90), ZIndex = 20 })
			Tween.pop(perfect, 0, 1.3)
			Tween.play(perfect, 0.8, { Position = perfect.Position - UDim2.fromOffset(0, 50), TextTransparency = 1 }, Tween.Quad, Tween.Out, 0.3)
			Tween.play(perfect.UIStroke, 0.8, { Transparency = 1 }, Tween.Quad, Tween.Out, 0.3)
			task.delay(1.2, function()
				perfect:Destroy()
			end)
			if shot < def.shots then
				newZone()
			end
		else
			-- raté : la jauge devient rouge et secoue
			ok = false
			moving = false
			UIKit.recolor(gaugeBody, "red")
			Tween.shake(gaugeHolder, 14, 0.5)
			gaugeStroke.Color = Color3.fromRGB(120, 0, 0)
			task.delay(0.5, function()
				gaugeStroke.Color = UIKit.Ink
			end)
			waitFor(0.5)
			break
		end
	end
	conn:Disconnect()
	Tween.backIn(Tween.scaleOf(gameRoot), 0.15, { Scale = 0 })
	task.delay(0.16, function()
		gameRoot.Visible = false
	end)
	return ok
end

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
		VFX.burst(water, { color = rod.color, color2 = rod.color2, count = 50, speed = 10, size = 0.8, lifetime = 1.6, texture = "Bubble", gravity = -6, spread = 40 })
		VFX.ripple(water, rod.color, 18, 1.2, 14)
	elseif rod.id == "Lava" then
		-- l'eau devient orange et lumineuse
		local d = disc(Color3.fromRGB(255, 110, 20), 9, 1.6)
		make("PointLight", { Color = Color3.fromRGB(255, 140, 40), Range = 26, Brightness = 4 }, d)
		VFX.burst(water, { color = rod.color2, color2 = rod.color, count = 60, speed = 16, size = 0.5, lifetime = 1.2, gravity = 25, spread = 50 })
	elseif rod.id == "Celestial" then
		-- disque d'eau qui devient un ciel étoilé violet, anneau doré
		local d = disc(Color3.fromRGB(70, 20, 120), 11, 2.2, Enum.Material.Glass)
		d.Material = Enum.Material.Neon
		VFX.burst(water + Vector3.new(0, 0.3, 0), { color = Color3.new(1, 1, 1), color2 = rod.color2, count = 80, speed = 3, size = 0.4, lifetime = 2.2, spread = 90 })
		VFX.ripple(water + Vector3.new(0, 0.1, 0), rod.color2, 24, 1.4, 16)
		task.delay(0.3, VFX.ripple, water + Vector3.new(0, 0.1, 0), rod.color2, 16, 1.2, 10)
	elseif rod.id == "Neon" then
		VFX.ripple(water, rod.color, 16, 0.9, 16)
		task.delay(0.12, VFX.ripple, water, rod.color2, 12, 0.9, 12)
		VFX.burst(water, { color = rod.color, color2 = rod.color2, count = 40, speed = 14, size = 0.4, lifetime = 1, spread = 40 })
	elseif rod.id == "Aurora" then
		local d = disc(rod.color, 9, 1.4)
		Tween.every(d, function(t)
			d.Color = Color3.fromHSV((0.4 + 0.2 * math.sin(t * 3)) % 1, 0.6, 1)
		end)
		VFX.burst(water, { color = rod.color, color2 = rod.color2, count = 50, speed = 12, size = 0.5, lifetime = 1.4, spread = 60 })
	elseif rod.id == "Willow" then
		VFX.burst(water, { color = rod.color, color2 = Color3.fromRGB(60, 160, 70), count = 30, speed = 10, size = 0.6, lifetime = 1.4, gravity = 8, spread = 60 })
	end
end

-- Le poisson sort de l'eau en arc vers le joueur en tournant (0,6 s), avec des gouttelettes.
local function fishJump(speciesId: string, from: Vector3)
	local species = GameConfig.FishById[speciesId]
	local rig = FishModel.build(species, math.clamp(species.size, 1.5, 4))
	rig.model.Parent = workspace
	local hrp = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	local to = if hrp then hrp.Position + Vector3.new(0, 2.5, 0) + hrp.CFrame.LookVector * 3 else from + Vector3.new(0, 6, 0)
	local t0 = os.clock()
	local done = false
	local conn
	conn = RunService.RenderStepped:Connect(function()
		local k = math.min((os.clock() - t0) / 0.6, 1)
		local p = from:Lerp(to, k) + Vector3.new(0, math.sin(k * math.pi) * 7, 0)
		FishModel.pose(rig, CFrame.new(p) * CFrame.Angles(k * math.pi * 3, k * math.pi * 2, 0), os.clock(), 2)
		if k >= 1 then
			conn:Disconnect()
			done = true
		end
	end)
	VFX.burst(from, { color = Color3.new(1, 1, 1), color2 = Color3.fromRGB(150, 210, 255), count = 24, speed = 9, size = 0.3, lifetime = 0.9, gravity = 30, spread = 30,
		texture = "Splash" })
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

local function cast()
	if state ~= "idle" or RarityReveal.busy() then
		return
	end
	local character = player.Character
	local hrp = character and character:FindFirstChild("HumanoidRootPart")
	if not hrp or not rodTool() then
		return
	end
	if (hrp.Position - Layout.dockEnd()).Magnitude > GameConfig.Fishing.DockDistance + 6 then
		UIKit.notify("Va au bout du ponton pour pêcher ! (Boutique > Aquarium > Ponton)", "warning")
		return
	end
	state = "casting"
	local response = Net.request("Cast")
	if not response.ok then
		UIKit.check(response)
		state = "idle"
		return
	end
	local receivedAt = os.clock()
	local rod = currentRod()
	session = response
	-- armer le bras en arrière (0,35 s), pause, lancer (0,25 s)
	armPose(math.rad(200), 0.35, Tween.Quad)
	task.wait(0.45)
	if state ~= "casting" then
		return
	end
	armPose(math.rad(60), 0.25, Tween.Back)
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
	local target = castTarget()
	local start = rodTip() or hrp.Position + Vector3.new(0, 4, 0)
	local bobberPos = start
	local lineConn = RunService.RenderStepped:Connect(function()
		local tip = rodTip()
		if tip then
			line.a0.WorldCFrame = CFrame.lookAt(tip, tip + Vector3.new(0, -1, 0))
		end
		line.a1.WorldCFrame = CFrame.lookAt(bobberPos, bobberPos + Vector3.new(0, 1, 0))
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
	-- impact : éclaboussure, 2 ondes, son
	VFX.splash(target, rod.color, 1)
	VFX.sound3D("splash", target)
	armPose(math.rad(45), 0.3)
	if state ~= "casting" then
		return
	end

	-- attente : le flotteur tangue (±0,15 stud, 1,5 s), une onde toutes les 1,2 s
	state = "waiting"
	local biteAt = receivedAt + response.biteIn
	local lastRipple = os.clock()
	while os.clock() < biteAt do
		if state ~= "waiting" then
			return
		end
		local t = os.clock()
		bobberPos = target + Vector3.new(0, math.sin(t * math.pi * 2 / 1.5) * 0.15, 0)
		bobber.place(CFrame.new(bobberPos) * CFrame.Angles(math.sin(t * 2) * 0.12, 0, math.cos(t * 1.7) * 0.12))
		if t - lastRipple > 1.2 then
			lastRipple = t
			VFX.ripple(target, Color3.fromRGB(200, 225, 255), 4, 1.2, 6)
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
	local mark = make("BillboardGui", { Size = UDim2.fromOffset(120, 140), StudsOffsetWorldSpace = Vector3.new(0, 3.5, 0), AlwaysOnTop = true, LightInfluence = 0 }, bobber.top)
	local markLabel = UIKit.text(mark, "!", 110, { Size = UDim2.fromScale(1, 1), FontFace = UIKit.TitleFont, TextColor3 = Color3.fromRGB(255, 225, 60) })
	Tween.pop(markLabel, 0, 1.4)
	Tween.every(markLabel, function(t)
		markLabel.Position = UDim2.fromOffset(0, -math.abs(math.sin(t * 9)) * 14)
	end)
	UIKit.sound("bite")
	VFX.sound3D("splash", target, 1.4)
	strike.Visible = true
	Tween.pop(strike)
	task.spawn(function()
		for _ = 1, 2 do
			if state ~= "bite" then
				return
			end
			for k = 0, 1, 0.1 do
				bobberPos = target - Vector3.new(0, math.sin(k * math.pi) * 0.9, 0)
				bobber.place(CFrame.new(bobberPos))
				task.wait(0.025)
			end
			VFX.ripple(target, rarity.color, 6, 0.7, 8)
		end
	end)
	local struck = waitPress(response.react)
	strike.Visible = false
	mark:Destroy()
	if not struck or state ~= "bite" then
		reel(false)
		escape("Trop tard… le poisson est parti !")
		return
	end
	-- mini-jeu
	state = "game"
	armPose(math.rad(70), 0.2)
	local tension = RunService.RenderStepped:Connect(function()
		local t = os.clock()
		bobberPos = target + Vector3.new(math.sin(t * 13) * 0.3, -0.4 + math.sin(t * 7) * 0.2, math.cos(t * 11) * 0.3)
		bobber.place(CFrame.new(bobberPos))
	end)
	addCleanup(function()
		tension:Disconnect()
	end)
	local won = minigame(response)
	tension:Disconnect()
	if not won then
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

	-- prise : grosse éclaboussure, le poisson saute vers le joueur, effet de la canne
	state = "reveal"
	VFX.splash(target, rod.color, 1.8)
	VFX.sound3D("bigSplash", target)
	rodCatchFX(rod, target)
	fishJump(result.species, target)
	armPose(math.rad(160), 0.3, Tween.Back)
	clearCast()
	task.wait(0.55)
	armReset(0.4)
	RarityReveal.play(result)
	state = "idle"
end

-- Clic avec la canne en main : lancer ; pendant la touche ou le mini-jeu : tirer.
local function onActivate()
	if state == "idle" then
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
				gameRoot.Visible = false
				strike.Visible = false
				armReset()
				clearCast()
				state = "idle"
			end
		end)
	end
end

local function onCharacter(character: Model)
	state = "idle"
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
end

return {}
