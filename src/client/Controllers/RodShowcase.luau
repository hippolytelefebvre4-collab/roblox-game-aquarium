-- Socles de présentation des cannes, comme un objet précieux dans un aquarium :
--   la canne flotte et tourne lentement (360° en 10 s), monte et descend comme portée par l'eau (±0,35 stud en 4 s, léger roulis) ;
--   anneau Neon qui pulse, faisceau, reflets de lumière ondulants (image caustics) au sol et, dès la 3e canne, dans une colonne d'eau ;
--   bulles qui montent ; signature de la canne (RodFx : feuilles, poissons, anneaux, braises, rubans, constellations).
--   Tout dans la couleur de la canne, et plus la canne est rare, plus la présentation est riche (anneau extérieur, étoiles).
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
local RodFx = require(script.Parent.RodFx)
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

-- Reflets de lumière ondulants (image caustics) sur une face de part : deux couches qui bougent en sens contraires.
-- round : disque (les couches tournent) ; fadeUp : dégradé vers le haut (les couches glissent à l'horizontale) ;
-- sinon les couches glissent en diagonale dans un cadre qui les découpe.
-- Pas de CanvasGroup : dans une SurfaceGui, Roblox peut l'afficher sans sa couleur, sa transparence ni sa découpe
-- (constaté en Studio : murs blancs opaques deux fois plus grands que les socles). Tout est donc réglé sur chaque image.
local CAUSTICS_TILE = 128
local function caustics(part: BasePart, face: Enum.NormalId, color: Color3, transparency: number, round: boolean?, fadeUp: boolean?)
	local gui = make("SurfaceGui", { Face = face, LightInfluence = 0, Brightness = 2, SizingMode = Enum.SurfaceGuiSizingMode.FixedSize,
		CanvasSize = Vector2.new(256, 256) }, part)
	local clip = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ClipsDescendants = true }, gui)
	local layers = {}
	for i = 1, 2 do
		local tile = CAUSTICS_TILE * (1 + i * 0.3)
		local layer = make("ImageLabel", { BackgroundTransparency = 1, Image = GameConfig.texture("Caustics"), ScaleType = Enum.ScaleType.Tile,
			TileSize = UDim2.fromOffset(tile, tile), ImageColor3 = color, ImageTransparency = 1 - (1 - transparency) * (1 - 0.25 * (i - 1)),
			Size = if round then UDim2.fromScale(1, 1) elseif fadeUp then UDim2.new(1, tile, 1, 0) else UDim2.new(1, tile, 1, tile) }, clip)
		if round then
			UIKit.corner(layer, 128)
		elseif fadeUp then
			make("UIGradient", { Rotation = -90, Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 1) }) },
				layer)
		end
		layers[i] = layer
	end
	Tween.every(part, function(t)
		local a, b = CAUSTICS_TILE * 1.3, CAUSTICS_TILE * 1.6
		if round then
			layers[1].Rotation = t * 6
			layers[2].Rotation = -t * 4
		elseif fadeUp then
			layers[1].Position = UDim2.fromOffset(-(t * 14 % a), 0)
			layers[2].Position = UDim2.fromOffset(-((-t * 11) % b), 0)
		else
			layers[1].Position = UDim2.fromOffset(-(t * 14 % a), -(t * 9 % a))
			layers[2].Position = UDim2.fromOffset(-((-t * 11) % b), -(t * 16 % b))
		end
	end)
end

-- Construit la présentation au-dessus d'un point au sol. Renvoie { model, rod, ring, base, spin, stop }.
function RodShowcase.build(rodId: string, base: CFrame, parent: Instance)
	local rod = GameConfig.RodsById[rodId]
	local tier = rod.order -- 1 (Bambou) à 7 (Céleste) : plus la canne est rare, plus c'est riche
	local model = Instance.new("Model")
	model.Name = "Showcase_" .. rodId
	-- anneau Neon au sol (tube fin) + disque sombre teinté de la couleur de la canne
	local ring = newPart({ Name = "Ring", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.12, 6.6, 6.6), Material = Enum.Material.Neon, Color = rod.glow,
		CFrame = base * CFrame.new(0, 0.06, 0) * CFrame.Angles(0, 0, math.rad(90)), Transparency = 0.2 })
	ring.Parent = model
	local inner = newPart({ Name = "RingInner", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.14, 5.8, 5.8), Color = Color3.fromRGB(12, 16, 28):Lerp(rod.glow, 0.12),
		Material = Enum.Material.SmoothPlastic, CFrame = base * CFrame.new(0, 0.07, 0) * CFrame.Angles(0, 0, math.rad(90)) })
	inner.Parent = model
	make("PointLight", { Color = rod.glow, Range = 12 + tier * 1.5, Brightness = 2 + tier * 0.2, Shadows = false }, ring)
	-- canne sombre (Lave : blank presque noir) : lumière d'appoint à mi-hauteur, sinon on ne la distingue pas du fond
	local c = rod.color
	if 0.3 * c.R + 0.59 * c.G + 0.11 * c.B < 0.3 then
		local fill = make("Attachment", { Name = "FillLight" }, ring)
		fill.WorldPosition = (base * CFrame.new(0, 4, 0)).Position
		make("PointLight", { Color = rod.glow:Lerp(Color3.new(1, 1, 1), 0.5), Range = 9, Brightness = 3, Shadows = false }, fill)
	end
	-- reflets ondulants sur le socle, comme la lumière vue à travers l'eau
	local floor = newPart({ Name = "Caustics", Size = Vector3.new(5.8, 0.05, 5.8), Transparency = 1, CFrame = base * CFrame.new(0, 0.16, 0) })
	floor.Parent = model
	caustics(floor, Enum.NormalId.Top, rod.glow:Lerp(Color3.new(1, 1, 1), 0.35), 0.15, true)
	-- dès la 3e canne : colonne d'eau (vitrine d'aquarium) avec des reflets qui s'effacent vers le haut
	if tier >= 3 then
		local column = newPart({ Name = "WaterColumn", Size = Vector3.new(5.2, 9 + tier * 0.5, 5.2), Transparency = 1,
			CFrame = base * CFrame.new(0, (9 + tier * 0.5) / 2 + 0.1, 0) })
		column.Parent = model
		for _, face in { Enum.NormalId.Front, Enum.NormalId.Back, Enum.NormalId.Left, Enum.NormalId.Right } do
			caustics(column, face, rod.glow, 0.82 - tier * 0.04, false, true)
		end
	end
	-- dès la 5e canne : anneau extérieur qui pulse à contretemps
	local outer = nil
	if tier >= 5 then
		outer = newPart({ Name = "RingOuter", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.08, 8.2, 8.2), Material = Enum.Material.Neon, Color = rod.color2,
			CFrame = base * CFrame.new(0, 0.05, 0) * CFrame.Angles(0, 0, math.rad(90)), Transparency = 0.4 })
		outer.Parent = model
	end
	-- faisceau en cône : Beam entre le sol et le haut, plus large en haut, dégradé qui s'efface
	local a0 = make("Attachment", { Name = "BeamBottom" }, ring)
	local a1 = make("Attachment", { Name = "BeamTop" }, ring)
	a1.WorldPosition = (base * CFrame.new(0, 12 + tier, 0)).Position
	a0.WorldPosition = (base * CFrame.new(0, 0.1, 0)).Position
	make("Beam", { Attachment0 = a0, Attachment1 = a1, Width0 = 6.4, Width1 = 8 + tier * 0.3, FaceCamera = true, LightEmission = 1, LightInfluence = 0,
		Color = ColorSequence.new(rod.glow), Texture = GameConfig.Textures.BeamGradient.id, TextureMode = Enum.TextureMode.Stretch,
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6 - tier * 0.02), NumberSequenceKeypoint.new(0.6, 0.86), NumberSequenceKeypoint.new(1, 1) }),
		Segments = 1 }, ring)
	-- émetteurs : attachement à l'endroit (l'anneau est couché à 90°), pour que tout monte
	local emitAt = make("Attachment", { Name = "Emit" }, ring)
	emitAt.WorldCFrame = base * CFrame.new(0, 0.3, 0)
	-- lumières de la couleur de la canne : petites et nombreuses, grosses et lentes
	for i, def in { { size = 0.16, rate = 10 + tier * 3, speed = { 2, 4 } }, { size = 0.45, rate = 2 + tier, speed = { 1, 2 } } } do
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
	-- bulles qui montent en oscillant (de plus en plus nombreuses avec la rareté)
	make("ParticleEmitter", {
		Name = "Bubbles", Texture = GameConfig.texture("Bubble"), Color = ColorSequence.new(Color3.new(1, 1, 1), rod.glow), LightEmission = 0.5, LightInfluence = 0,
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.12), NumberSequenceKeypoint.new(0.8, 0.3), NumberSequenceKeypoint.new(1, 0.4) }),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(0.85, 0.3), NumberSequenceKeypoint.new(1, 1) }),
		Lifetime = NumberRange.new(3, 4.5), Speed = NumberRange.new(1.5, 2.6), Rate = 3 + tier * 2, SpreadAngle = Vector2.new(6, 6),
		Acceleration = Vector3.new(0, 0.3, 0), RotSpeed = NumberRange.new(-60, 60), EmissionDirection = Enum.NormalId.Top,
		Shape = Enum.ParticleEmitterShape.Cylinder, ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume,
	}, emitAt)
	model.Parent = parent
	local rodModel = RodModel.build(rodId)
	rodModel.Parent = model
	-- dès la 6e canne : étoiles qui scintillent autour du bout de la canne
	if tier >= 6 then
		local tipAt = make("Attachment", { Name = "TipSparkle" }, ring)
		tipAt.WorldCFrame = base * CFrame.new(0, 1.4 + RodModel.Length * 0.8, 0)
		make("ParticleEmitter", { Texture = GameConfig.texture("Star"), Color = ColorSequence.new(Color3.new(1, 1, 1), rod.glow), LightEmission = 1, LightInfluence = 0,
			Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.5, 0.35), NumberSequenceKeypoint.new(1, 0) }),
			Lifetime = NumberRange.new(0.8, 1.4), Speed = NumberRange.new(0.2, 0.6), Rate = 4 + (tier - 6) * 6, SpreadAngle = Vector2.new(180, 180),
			Shape = Enum.ParticleEmitterShape.Sphere, ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume }, tipAt)
	end
	-- le talon (1,05 sous la poignée) affleure l'anneau : la canne se tient au-dessus, portée par l'eau
	local root = base * CFrame.new(0, 1.6, 0)
	local self = { model = model, rod = rodModel, ring = ring, base = base, spin = true }
	Tween.every(ring, function(t)
		ring.Transparency = 0.35 + 0.15 * math.sin(t * 3)
		if outer then
			outer.Transparency = 0.5 - 0.2 * math.sin(t * 3)
		end
		if self.spin then
			-- 360° en 10 s, ±0,35 stud en 4 s, roulis de ±3° comme sur une houle lente
			local bob = math.sin(t * math.pi / 2) * 0.35
			local sway = CFrame.Angles(math.rad(3) * math.sin(t * 0.9), 0, math.rad(3) * math.sin(t * 0.7 + 1))
			rodModel:PivotTo(root * CFrame.new(0, bob, 0) * sway * CFrame.Angles(0, t * math.pi * 2 / 10, 0))
		end
	end)
	self.stop = RodFx.ambient(rod, base)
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

-- Écran d'achat (references/ref2-cannes s01, s08, s14-s15, s21, s27-s28) : fond noir, la canne seule, en diagonale et en grand
-- sur son socle (anneau, colonne de lumière, rayons, particules à son thème). Entrée : fondu au noir, flash, la canne tombe du haut,
-- se pose avec un rebond, puis l'anneau, la colonne et les particules s'allument. « NOUVELLE CANNE ! », nom, badges de stats un par un,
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
	-- reflets de lumière ondulants, comme vus à travers l'eau d'un aquarium
	local water = make("ImageLabel", { BackgroundTransparency = 1, Image = GameConfig.texture("Caustics"), ScaleType = Enum.ScaleType.Tile,
		TileSize = UDim2.fromOffset(256, 256), Size = UDim2.new(1, 512, 1, 512), ImageColor3 = rod.glow, ImageTransparency = 1 }, screen)
	Tween.every(water, function(t)
		water.Position = UDim2.fromOffset(-(t * 20 % 256), -(t * 12 % 256))
	end)
	Tween.play(water, 0.8, { ImageTransparency = 0.8 })
	-- Mise en page en zones séparées (sur 1080) : titre 37-157, nom 171-261, canne et socle 280-830, badges 850-920,
	-- bouton 954-1054. La canne est cadrée sur sa taille dans sa zone : rien ne la recouvre.
	local STAGE_Y = 0.514
	-- rayons qui tournent lentement derrière la canne, halo rond qui pulse
	local rays = VFX.rays(screen, rod.glow, 1400, false)
	rays.Position = UDim2.fromScale(0.5, STAGE_Y)
	for _, d in rays:GetDescendants() do
		if d:IsA("ImageLabel") then
			d.ImageTransparency = 0.55
		end
	end
	aura.Position = UDim2.fromScale(0.5, STAGE_Y)
	Tween.every(aura, function(t)
		local s = 900 + 80 * math.sin(t * 2.2)
		aura.Size = UDim2.fromOffset(s, s)
	end)

	-- flash, puis la canne tombe du haut et se pose au-dessus du socle éteint avec un petit rebond
	local stage = make("Frame", { Name = "Stage", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, STAGE_Y), Size = UDim2.fromOffset(700, 550),
		BackgroundTransparency = 1 }, screen)
	local show = Preview.pedestal(stage, rod, 460)
	show.setLit(0)
	VFX.flash(rod.glow:Lerp(Color3.new(1, 1, 1), 0.6), 0.25, 0.2)
	show.vp.Position = UDim2.fromOffset(0, -700)
	Tween.play(show.vp, 0.7, { Position = UDim2.new() }, Tween.Back, Tween.Out)
	-- deux tours rapides qui ralentissent jusqu'à la rotation lente du socle
	Tween.value(-2, 0, 0.9, function(v)
		show.vp:SetAttribute("Spin", v)
	end, Tween.Quad, Tween.Out)
	UIKit.sound("whoosh", 1.3)
	task.wait(0.7)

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
	local stats = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.85), Size = UDim2.fromOffset(560, 70), BackgroundTransparency = 1 }, screen)
	local luck, luckHolder = UIKit.panel(stats, { color = "orange", size = UDim2.fromOffset(270, 66), radius = 24, stroke = 5, lip = 7, rotation = -2 })
	UIKit.text(luck, "CHANCE ×" .. tostring(rod.luck):gsub("%.", ","), 32, { title = true, Size = UDim2.fromScale(1, 1) })
	local speed, speedHolder = UIKit.panel(stats, { color = "blue", size = UDim2.fromOffset(270, 66), position = UDim2.fromOffset(290, 0), radius = 24, stroke = 5, lip = 7,
		rotation = 2 })
	UIKit.text(speed, string.format("TOUCHE -%d %%", math.floor((1 - rod.speed) * 100 + 0.5)), 32, { title = true, Size = UDim2.fromScale(1, 1) })
	-- les badges arrivent l'un après l'autre, chacun avec son pop
	for i, badge in { luckHolder, speedHolder } do
		Tween.pop(badge, 0.25 + (i - 1) * 0.25, 1.25)
		task.delay(0.25 + (i - 1) * 0.25, UIKit.sound, "tick", 1 + i * 0.15)
	end
	if not equipOnly then
		UIKit.confetti(screen, 80)
		UIKit.sound("purchase")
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
