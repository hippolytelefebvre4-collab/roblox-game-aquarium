-- Socles de présentation des cannes (4 couches) : la canne tourne (360° en 6 s, linéaire) et flotte (±0,3 stud, 2 s),
-- anneau Neon au sol qui pulse (transparence 0,2 <-> 0,5), faisceau vertical en cône (~14 studs, dégradé),
-- deux émetteurs de particules qui montent (petites et grosses, LightEmission 1). Tout dans la couleur de la canne.
-- Aussi : animations propres à chaque canne (tags de RodModel) et séquence d'achat (caméra, flash, la canne
-- s'allume de bas en haut).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage.Shared
local GameConfig = require(Shared.GameConfig)
local Layout = require(Shared.Layout)
local RodModel = require(Shared.RodModel)
local Tween = require(script.Parent.Tween)
local UIKit = require(script.Parent.UIKit)
local VFX = require(script.Parent.VFX)

local RodShowcase = {}

local player = Players.LocalPlayer
local make = UIKit.make

local folder = Instance.new("Folder")
folder.Name = "RodShowcases"
folder.Parent = workspace

local function newPart(props)
	local p = make("Part", { Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false,
		TopSurface = Enum.SurfaceType.Smooth, BottomSurface = Enum.SurfaceType.Smooth })
	for k, v in props do
		p[k] = v
	end
	return p
end

-- Construit les couches animées au-dessus d'un point au sol. Renvoie { model, root, rod, destroy }.
function RodShowcase.build(rodId: string, base: CFrame, parent: Instance)
	local rod = GameConfig.RodsById[rodId]
	local model = Instance.new("Model")
	model.Name = "Showcase_" .. rodId
	-- anneau Neon au sol (tube fin) + disque de lumière
	local ring = newPart({ Name = "Ring", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.12, 6.6, 6.6), Material = Enum.Material.Neon, Color = rod.color,
		CFrame = base * CFrame.new(0, 0.06, 0) * CFrame.Angles(0, 0, math.rad(90)), Transparency = 0.2 })
	ring.Parent = model
	local inner = newPart({ Name = "RingInner", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.14, 5.8, 5.8), Color = Color3.fromRGB(15, 15, 25),
		Material = Enum.Material.SmoothPlastic, CFrame = base * CFrame.new(0, 0.07, 0) * CFrame.Angles(0, 0, math.rad(90)) })
	inner.Parent = model
	make("PointLight", { Color = rod.color, Range = 14, Brightness = 2.5, Shadows = false }, ring)
	-- faisceau en cône : Beam entre le sol et 14 studs, plus large en haut, dégradé qui s'efface
	local a0 = make("Attachment", { Name = "BeamBottom", Position = Vector3.new(0, 0, 0) }, ring)
	local a1 = make("Attachment", { Name = "BeamTop" }, ring)
	a1.WorldPosition = (base * CFrame.new(0, 14, 0)).Position
	a0.WorldPosition = (base * CFrame.new(0, 0.1, 0)).Position
	make("Beam", { Attachment0 = a0, Attachment1 = a1, Width0 = 6.4, Width1 = 9, FaceCamera = true, LightEmission = 1, LightInfluence = 0,
		Color = ColorSequence.new(rod.color), Texture = GameConfig.Textures.BeamGradient.id, TextureMode = Enum.TextureMode.Stretch,
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.55), NumberSequenceKeypoint.new(0.6, 0.85), NumberSequenceKeypoint.new(1, 1) }),
		Segments = 1 }, ring)
	-- particules qui montent : petites et nombreuses, grosses et lentes
	local emitAt = make("Attachment", { Name = "Emit" }, ring)
	emitAt.WorldPosition = (base * CFrame.new(0, 0.3, 0)).Position
	for i, def in { { size = 0.16, rate = 22, speed = { 2, 4 } }, { size = 0.45, rate = 5, speed = { 1, 2 } } } do
		make("ParticleEmitter", {
			Name = "Motes" .. i, Texture = GameConfig.texture(if i == 1 then "Sparkle" else "Glow"),
			Color = ColorSequence.new(rod.color:Lerp(Color3.new(1, 1, 1), 0.35), rod.color2), LightEmission = 1, LightInfluence = 0,
			Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, def.size), NumberSequenceKeypoint.new(1, 0) }),
			Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(1, 1) }),
			Lifetime = NumberRange.new(2, 3.5), Speed = NumberRange.new(def.speed[1], def.speed[2]), Rate = def.rate,
			SpreadAngle = Vector2.new(4, 4), EmissionDirection = Enum.NormalId.Top,
			Shape = Enum.ParticleEmitterShape.Cylinder, ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume,
		}, emitAt)
	end
	model.Parent = parent
	local rodModel = RodModel.build(rodId)
	rodModel.Parent = model
	-- le talon (1,05 sous la poignée) affleure l'anneau : la canne se tient debout dessus
	local root = base * CFrame.new(0, 1.4, 0)
	local self = { model = model, rod = rodModel, ring = ring, base = base, spin = true }
	Tween.every(ring, function(t)
		ring.Transparency = 0.35 + 0.15 * math.sin(t * 3)
		if self.spin then
			-- 360° en 6 s (linéaire) et ±0,3 stud en 2 s
			rodModel:PivotTo(root * CFrame.new(0, math.sin(t * math.pi) * 0.3, 0) * CFrame.Angles(0, t * math.pi * 2 / 6, 0))
		end
	end)
	return self
end

---------------------------------------------------------------- Socles de la boutique

task.spawn(function()
	local shop = workspace:WaitForChild("Map"):WaitForChild("Shop")
	for i, rod in GameConfig.Rods do
		local pedestal = shop:WaitForChild("Pedestal" .. i)
		RodShowcase.build(rod.id, Layout.pedestal(i) * CFrame.new(0, 1.8, 0), folder)
		local prompt = pedestal:WaitForChild("ShopPrompt")
		prompt.Triggered:Connect(function()
			require(script.Parent.Shop).open("Rods", rod.id)
		end)
	end
end)

---------------------------------------------------------------- Animations des cannes (tags RodModel)

local pulse, aurora, orbit = {}, {}, {}
local function track(tag: string, set)
	local function add(inst)
		if inst:IsA("BasePart") then
			set[inst] = { color = inst.Color, phase = inst:GetAttribute("Phase") or 0 }
		end
	end
	for _, inst in CollectionService:GetTagged(tag) do
		add(inst)
	end
	CollectionService:GetInstanceAddedSignal(tag):Connect(add)
	CollectionService:GetInstanceRemovedSignal(tag):Connect(function(inst)
		set[inst] = nil
	end)
end
track("RodPulse", pulse)
track("RodAurora", aurora)
track("RodOrbit", orbit)

local WHITE = Color3.new(1, 1, 1)
RunService.RenderStepped:Connect(function()
	local t = os.clock()
	for part, info in pulse do
		local k = 0.5 + 0.5 * math.sin(t * 3 + info.phase)
		part.Color = info.color:Lerp(WHITE, k * 0.35)
		local light = part:FindFirstChildOfClass("PointLight")
		if light then
			light.Brightness = 0.6 + k * 1.6
		end
	end
	for part, info in aurora do
		part.Color = Color3.fromHSV((0.42 + 0.18 * math.sin(t * 0.8 + part.Position.Y * 0.3 + info.phase)) % 1, 0.55, 1)
	end
	for part, info in orbit do
		-- étoiles qui gravitent autour du blank (repère : la poignée de la canne)
		local handle = part.Parent and part.Parent:FindFirstChild("Handle")
		if handle then
			local a = t * 2.2 + info.phase
			local y = part:GetAttribute("OrbitY") or 3
			part.CFrame = handle:GetPivot() * CFrame.new(math.cos(a) * 0.75, y, math.sin(a) * 0.75)
		end
	end
end)

---------------------------------------------------------------- Séquence d'achat

local busy = false

-- Caméra qui s'approche du socle, flash, la canne « s'allume » de bas en haut, titre et confettis.
-- equipOnly : séquence courte (simple équipement).
function RodShowcase.present(rodId: string, equipOnly: boolean?)
	if busy then
		return
	end
	local character = player.Character
	local hrp = character and character:FindFirstChild("HumanoidRootPart")
	if not hrp then
		return
	end
	busy = true
	local rod = GameConfig.RodsById[rodId]
	local flat = CFrame.lookAt(hrp.Position, hrp.Position + Vector3.new(hrp.CFrame.LookVector.X, 0, hrp.CFrame.LookVector.Z))
	local ground = flat.Position - Vector3.new(0, 3, 0)
	local base = CFrame.new(ground) * flat.Rotation * CFrame.new(0, 0, -10)
	-- socle temporaire
	local pedestal = newPart({ Name = "TempPedestal", Shape = Enum.PartType.Cylinder, Size = Vector3.new(1.6, 6, 6), Color = Color3.fromRGB(40, 42, 55),
		Material = Enum.Material.Slate, CFrame = base * CFrame.new(0, 0.8, 0) * CFrame.Angles(0, 0, math.rad(90)) })
	pedestal.Parent = folder
	local show = RodShowcase.build(rodId, base * CFrame.new(0, 1.6, 0), folder)

	-- la canne commence éteinte (noire, lumières coupées)
	local parts = {}
	for _, p in show.rod:GetDescendants() do
		if p:IsA("BasePart") then
			table.insert(parts, { part = p, color = p.Color, material = p.Material })
			p.Color = Color3.fromRGB(10, 10, 14)
			p.Material = Enum.Material.SmoothPlastic
		elseif p:IsA("Light") or p:IsA("ParticleEmitter") then
			p.Enabled = false
		end
	end
	table.sort(parts, function(a, b)
		return a.part.Position.Y < b.part.Position.Y
	end)

	local camera = workspace.CurrentCamera
	local oldType = camera.CameraType
	camera.CameraType = Enum.CameraType.Scriptable
	-- la caméra passe devant le joueur : on le masque (lui et sa canne) le temps de la présentation
	local hidden = {}
	local hideConn = RunService.RenderStepped:Connect(function()
		for _, p in character:GetDescendants() do
			if p:IsA("BasePart") or p:IsA("Decal") then
				hidden[p] = true
				p.LocalTransparencyModifier = 1
			end
		end
	end)
	-- milieu de la canne : socle (1,6) + poignée (1,4) + demi-longueur
	local focus = (base * CFrame.new(0, 2.4 + RodModel.Length / 2, 0)).Position
	-- vue de trois quarts, côté joueur, socle compris
	local shot = CFrame.lookAt((base * CFrame.new(2, 2.4 + RodModel.Length / 2 + 0.8, 7.6)).Position, focus)
	-- le HUD du bas cacherait le socle
	local hud = player.PlayerGui:FindFirstChild("Hud")
	if hud then
		hud.Enabled = false
	end
	Tween.play(camera, if equipOnly then 0.6 else 1, { CFrame = shot }, Tween.Quad, Tween.InOut)
	UIKit.sound("whoosh")

	local skip = false
	local conn = UserInputService.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch
			or input.KeyCode == Enum.KeyCode.Space then
			skip = true
		end
	end)

	local function wait_(s: number)
		local t0 = os.clock()
		while os.clock() - t0 < s and not skip do
			task.wait()
		end
	end

	wait_(if equipOnly then 0.6 else 1)
	VFX.flash(rod.color:Lerp(Color3.new(1, 1, 1), 0.5), 0.4)
	UIKit.sound("reveal")
	-- allumage de bas en haut
	local step = (if equipOnly then 0.5 else 0.9) / math.max(#parts, 1)
	for _, entry in parts do
		entry.part.Color = entry.color
		entry.part.Material = entry.material
		if not skip then
			task.wait(step)
		end
	end
	for _, p in show.rod:GetDescendants() do
		if p:IsA("Light") or p:IsA("ParticleEmitter") then
			p.Enabled = true
		end
	end
	VFX.burst(focus, { color = rod.color, color2 = rod.color2, count = 60, speed = 14, size = 0.6, lifetime = 1.2 })
	VFX.lightPulse(focus, rod.color, 30, 1)
	UIKit.sound("reward")
	-- titre
	local title = UIKit.text(UIKit.fx, (if equipOnly then "Équipée : " else "Nouvelle canne : ") .. rod.name .. " !", 52, {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.2), Size = UDim2.fromOffset(1000, 70), FontFace = UIKit.TitleFont,
		TextColor3 = rod.color:Lerp(Color3.new(1, 1, 1), 0.3), ZIndex = 30 })
	Tween.pop(title, 0, 1.2)
	local sub = UIKit.text(UIKit.fx, string.format("Chance ×%s · touche %d %% plus rapide", tostring(rod.luck):gsub("%.", ","), math.floor((1 - rod.speed) * 100 + 0.5)), 28, {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.29), Size = UDim2.fromOffset(900, 40), ZIndex = 30 })
	Tween.pop(sub, 0.15)
	if not equipOnly then
		UIKit.confetti(UIKit.fx, 70)
	end
	skip = false
	wait_(if equipOnly then 1.2 else 2.4)

	conn:Disconnect()
	Tween.play(title, 0.25, { TextTransparency = 1 })
	Tween.play(sub, 0.25, { TextTransparency = 1 })
	task.delay(0.3, function()
		title:Destroy()
		sub:Destroy()
	end)
	camera.CameraType = oldType == Enum.CameraType.Scriptable and Enum.CameraType.Custom or oldType
	hideConn:Disconnect()
	if hud then
		hud.Enabled = true
	end
	for p in hidden do
		if p.Parent then
			p.LocalTransparencyModifier = 0
		end
	end
	show.model:Destroy()
	pedestal:Destroy()
	busy = false
end

return RodShowcase
