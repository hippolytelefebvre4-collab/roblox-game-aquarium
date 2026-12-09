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
local Format = require(Shared.Format)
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
	local ring = newPart({ Name = "Ring", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.12, 6.6, 6.6), Material = Enum.Material.Neon, Color = rod.glow,
		CFrame = base * CFrame.new(0, 0.06, 0) * CFrame.Angles(0, 0, math.rad(90)), Transparency = 0.2 })
	ring.Parent = model
	local inner = newPart({ Name = "RingInner", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.14, 5.8, 5.8), Color = Color3.fromRGB(15, 15, 25),
		Material = Enum.Material.SmoothPlastic, CFrame = base * CFrame.new(0, 0.07, 0) * CFrame.Angles(0, 0, math.rad(90)) })
	inner.Parent = model
	make("PointLight", { Color = rod.glow, Range = 14, Brightness = 2.5, Shadows = false }, ring)
	-- faisceau en cône : Beam entre le sol et 14 studs, plus large en haut, dégradé qui s'efface
	local a0 = make("Attachment", { Name = "BeamBottom", Position = Vector3.new(0, 0, 0) }, ring)
	local a1 = make("Attachment", { Name = "BeamTop" }, ring)
	a1.WorldPosition = (base * CFrame.new(0, 14, 0)).Position
	a0.WorldPosition = (base * CFrame.new(0, 0.1, 0)).Position
	make("Beam", { Attachment0 = a0, Attachment1 = a1, Width0 = 6.4, Width1 = 9, FaceCamera = true, LightEmission = 1, LightInfluence = 0,
		Color = ColorSequence.new(rod.glow), Texture = GameConfig.Textures.BeamGradient.id, TextureMode = Enum.TextureMode.Stretch,
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.55), NumberSequenceKeypoint.new(0.6, 0.85), NumberSequenceKeypoint.new(1, 1) }),
		Segments = 1 }, ring)
	-- particules qui montent : petites et nombreuses, grosses et lentes
	local emitAt = make("Attachment", { Name = "Emit" }, ring)
	emitAt.WorldPosition = (base * CFrame.new(0, 0.3, 0)).Position
	for i, def in { { size = 0.16, rate = 22, speed = { 2, 4 } }, { size = 0.45, rate = 5, speed = { 1, 2 } } } do
		make("ParticleEmitter", {
			Name = "Motes" .. i, Texture = GameConfig.texture(if i == 1 then "Sparkle" else "Glow"),
			Color = ColorSequence.new(rod.glow:Lerp(Color3.new(1, 1, 1), 0.35), rod.color2), LightEmission = 1, LightInfluence = 0,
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

---------------------------------------------------------------- Écran d'achat

-- Écran d'achat (references/ref2-cannes s01, s08, s14-s15, s21, s27-s28) : fond noir, la canne seule et en grand
-- sur son socle (anneau, faisceau, particules dans sa couleur). Entrée : fondu au noir 0,3 s, la canne monte en tournant,
-- puis l'anneau, le faisceau et les particules s'allument. « NOUVELLE CANNE ! », nom en dégradé, pastilles de stats,
-- bouton ÉQUIPER (met la canne en main). equipOnly : simple changement de canne (titre « ÉQUIPÉE ! »).
local busy = false
local Preview = require(script.Parent.Preview)

function RodShowcase.present(rodId: string, equipOnly: boolean?)
	if busy then
		return
	end
	busy = true
	local rod = GameConfig.RodsById[rodId]
	local hex = UIKit.hex
	local Hud = require(script.Parent.Hud)
	Hud.setVisible(false)

	local screen = make("Frame", { Name = "RodPresent", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 1 }, UIKit.fx)
	local blocker = make("TextButton", { Text = "", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), AutoButtonColor = false }, screen)
	Tween.play(screen, 0.3, { BackgroundTransparency = 0 })
	UIKit.sound("whoosh")
	task.wait(0.3)

	-- halo de fond dans la couleur de la canne
	local aura = make("ImageLabel", { BackgroundTransparency = 1, Image = GameConfig.texture("Glow"), ImageColor3 = rod.glow, ImageTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(1300, 1300) }, screen)
	local rays = VFX.rays(screen, rod.glow, 2200, false)
	rays.Position = UDim2.fromScale(0.5, 0.5)
	for _, d in rays:GetDescendants() do
		if d:IsA("ImageLabel") then
			d.ImageTransparency = 0.8
		end
	end

	-- la canne monte en tournant, socle éteint
	local stage = make("Frame", { Name = "Stage", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(700, 640),
		BackgroundTransparency = 1 }, screen)
	local show = Preview.pedestal(stage, rod, 460)
	show.setLit(0)
	show.vp.Position = UDim2.fromOffset(0, 420)
	Tween.play(show.vp, 0.8, { Position = UDim2.new() }, Tween.Back, Tween.Out)
	-- deux tours rapides qui ralentissent jusqu'à la rotation lente du socle
	Tween.value(-2, 0, 0.9, function(v)
		show.vp:SetAttribute("Spin", v)
	end, Tween.Quad, Tween.Out)
	UIKit.sound("cast", 0.7)
	task.wait(0.75)

	-- allumage : anneau, faisceau, particules, flash bref
	Tween.value(0, 1, 0.45, show.setLit, Tween.Quad, Tween.Out)
	Tween.play(aura, 0.45, { ImageTransparency = 0.3 })
	VFX.flash(rod.glow:Lerp(Color3.new(1, 1, 1), 0.5), 0.15, 0.5)
	VFX.ring2D(screen, rod.glow, 200, 1800, 0.8)
	VFX.sparkles2D(stage, UIKit.White, 14, 320, 1)
	UIKit.sound("reveal")

	-- textes
	local title = UIKit.text(screen, if equipOnly then "ÉQUIPÉE !" else "NOUVELLE CANNE !", 104, { title = true, AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.09), Size = UDim2.fromOffset(1400, 120), gradient = { hex(0xFFF08A), hex(0xFF8A1F) } })
	Tween.pop(title, 0, 1.3)
	Tween.every(title, function(t)
		title.Rotation = math.sin(t * 2.5) * 1.5
	end)
	local name = UIKit.text(screen, Format.upper(rod.name), 78, { title = true, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.2),
		Size = UDim2.fromOffset(1400, 90), gradient = { rod.glow:Lerp(UIKit.White, 0.55), rod.glow } })
	Tween.pop(name, 0.12, 1.2)
	local stats = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.82), Size = UDim2.fromOffset(560, 70), BackgroundTransparency = 1 }, screen)
	local luck = UIKit.panel(stats, { color = "orange", size = UDim2.fromOffset(270, 66), radius = 24, stroke = 5, lip = 7, rotation = -2 })
	UIKit.text(luck, "CHANCE ×" .. tostring(rod.luck):gsub("%.", ","), 32, { title = true, Size = UDim2.fromScale(1, 1) })
	local speed = UIKit.panel(stats, { color = "blue", size = UDim2.fromOffset(270, 66), position = UDim2.fromOffset(290, 0), radius = 24, stroke = 5, lip = 7, rotation = 2 })
	UIKit.text(speed, string.format("TOUCHE -%d %%", math.floor((1 - rod.speed) * 100 + 0.5)), 32, { title = true, Size = UDim2.fromScale(1, 1) })
	Tween.pop(stats, 0.25)
	if not equipOnly then
		UIKit.confetti(screen, 80)
		UIKit.sound("reward")
	end

	local done = false
	local button = UIKit.button(screen, { text = if equipOnly then "SUPER !" else "ÉQUIPER", textSize = 48, color = if equipOnly then "blue" else "purple",
		size = UDim2.fromOffset(420, 100), anchor = Vector2.new(0.5, 0.5), position = UDim2.fromScale(0.5, 0.93), shine = true, onClick = function()
			done = true
		end })
	Tween.pop(button.holder, 0.35, 1.15)
	local t0 = os.clock()
	while not done and os.clock() - t0 < 12 do
		task.wait()
	end

	-- met la canne en main
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local tool = player.Backpack:FindFirstChild("FishingRod")
	if humanoid and tool then
		humanoid:EquipTool(tool)
	end
	Tween.play(screen, 0.3, { BackgroundTransparency = 1 })
	for _, gui in { stage, title, name, stats, button.holder, aura, rays } do
		Tween.play(Tween.scaleOf(gui), 0.25, { Scale = 0 }, Tween.Back, Tween.In)
	end
	task.wait(0.3)
	screen:Destroy()
	blocker = nil
	Hud.setVisible(true)
	busy = false
end

function RodShowcase.busy(): boolean
	return busy
end

return RodShowcase
