-- Signatures des cannes, partagées par l'impact du flotteur (Fishing) et les socles de la boutique (RodShowcase).
-- Chaque canne rappelle le monde de l'aquarium :
--   Bambou : gouttes et petites bulles        Saule : feuilles qui tombent en tournoyant
--   Océan  : petits poissons lumineux          Néon  : anneaux nets, façon signal électrique
--   Lave   : bulles qui éclatent en braises    Aurore : rubans de lumière qui ondulent
--   Céleste : constellations qui apparaissent puis s'effacent
-- Plus la canne est chère (rod.order, 1 à 7), plus l'effet est riche.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local FishModel = require(ReplicatedStorage.Shared.FishModel)
local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local Tween = require(script.Parent.Tween)
local UIKit = require(script.Parent.UIKit)
local VFX = require(script.Parent.VFX)

local RodFx = {}

local make = UIKit.make
local WHITE = Color3.new(1, 1, 1)
local UP = Vector3.yAxis

local folder = Instance.new("Folder")
folder.Name = "RodFx"
folder.Parent = workspace

---------------------------------------------------------------- Animation des éléments

-- Un seul RenderStepped pour tous les éléments : fn(k de 0 à 1, secondes écoulées), puis destruction.
local active = {}
RunService.RenderStepped:Connect(function()
	local now = os.clock()
	for i = #active, 1, -1 do
		local a = active[i]
		local k = (now - a.t0) / a.life
		if k >= 1 or not a.inst.Parent then
			table.remove(active, i)
			a.inst:Destroy()
			if a.done then
				a.done()
			end
		else
			a.fn(k, now - a.t0)
		end
	end
end)

local function animate(inst: Instance, life: number, fn: (number, number) -> (), done: (() -> ())?)
	table.insert(active, { inst = inst, t0 = os.clock(), life = life, fn = fn, done = done })
	fn(0, 0)
end

-- Transparence d'un élément qui apparaît (inK premiers %) et s'efface (outK derniers %).
local function fade(k: number, inK: number, outK: number): number
	return math.clamp(math.max(1 - k / inK, (k - (1 - outK)) / outK), 0, 1)
end

local function piece(props): Part
	local p = make("Part", { Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false,
		TopSurface = Enum.SurfaceType.Smooth, BottomSurface = Enum.SurfaceType.Smooth })
	for k, v in props do
		p[k] = v
	end
	p.Parent = folder
	return p
end

local function terrainAttachment(): Attachment
	return make("Attachment", {}, workspace.Terrain)
end

---------------------------------------------------------------- Éléments

-- Lueur douce à plat (image Glow dans un SurfaceGui : visible la nuit), qui s'éteint en life secondes.
local function glowPool(at: Vector3, color: Color3, size: number, life: number, from: number?)
	local p = piece({ Size = Vector3.new(size, 0.05, size), Transparency = 1, CFrame = CFrame.new(at) })
	local gui = make("SurfaceGui", { Face = Enum.NormalId.Top, LightInfluence = 0, Brightness = 1.6, SizingMode = Enum.SurfaceGuiSizingMode.FixedSize,
		CanvasSize = Vector2.new(256, 256) }, p)
	local img = make("ImageLabel", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Image = GameConfig.texture("Glow"), ImageColor3 = color,
		ImageTransparency = from or 0.15 }, gui)
	Tween.play(img, life, { ImageTransparency = 1 }, Tween.Quad, Tween.In)
	task.delay(life + 0.1, p.Destroy, p)
end

-- Anneau net (épaisseur constante en studs) qui s'agrandit, reste plein puis s'éteint d'un coup : un « signal ».
local function crispRing(at: Vector3, color: Color3, size: number, time: number, width: number?)
	local p = piece({ Size = Vector3.new(0.5, 0.05, 0.5), Transparency = 1, CFrame = CFrame.new(at) })
	local gui = make("SurfaceGui", { Face = Enum.NormalId.Top, LightInfluence = 0, Brightness = 5, SizingMode = Enum.SurfaceGuiSizingMode.FixedSize,
		CanvasSize = Vector2.new(256, 256) }, p)
	local ring = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 }, gui)
	UIKit.corner(ring, 128)
	local stroke = make("UIStroke", { Color = color, Thickness = 4 }, ring)
	local w = width or 0.16
	animate(p, time, function(k)
		local s = 0.5 + (size - 0.5) * k
		p.Size = Vector3.new(s, 0.05, s)
		stroke.Thickness = math.max(1, 256 * w / s)
		stroke.Transparency = if k < 0.65 then 0 else (k - 0.65) / 0.35
	end)
end

-- Arc électrique bref entre deux points (Néon).
local function arc(a: Vector3, b: Vector3, color: Color3, time: number)
	local a0, a1 = terrainAttachment(), terrainAttachment()
	a0.WorldPosition, a1.WorldPosition = a, b
	local beam = make("Beam", { Attachment0 = a0, Attachment1 = a1, Width0 = 0.3, Width1 = 0.12, LightEmission = 1, LightInfluence = 0, Brightness = 4,
		FaceCamera = true, Segments = 10, Color = ColorSequence.new(WHITE, color) }, a0)
	animate(a0, time, function()
		beam.CurveSize0 = math.random(-3, 3)
		beam.CurveSize1 = math.random(-3, 3)
	end, function()
		a1:Destroy()
	end)
end

-- Feuille qui tombe en tournoyant jusqu'à floorY, se pose, dérive et s'efface (Saule).
local function leaf(from: Vector3, floorY: number, color: Color3, life: number)
	-- pièce invisible portant une feuille dessinée sur ses deux faces (ovale + nervure) : elle tournoie, on voit les deux côtés
	local p = piece({ Size = Vector3.new(1.1, 0.05, 0.5), CFrame = CFrame.new(from), Transparency = 1 })
	local shapes = {}
	for _, face in { Enum.NormalId.Top, Enum.NormalId.Bottom } do
		local gui = make("SurfaceGui", { Face = face, LightInfluence = 0.4, Brightness = 1.4, SizingMode = Enum.SurfaceGuiSizingMode.FixedSize,
			CanvasSize = Vector2.new(220, 100) }, p)
		local blade = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = color, BorderSizePixel = 0 }, gui)
		make("UICorner", { CornerRadius = UDim.new(0.5, 0) }, blade)
		local vein = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(0.8, 0, 0, 6),
			BackgroundColor3 = color:Lerp(Color3.new(), 0.35), BorderSizePixel = 0 }, blade)
		table.insert(shapes, blade)
		table.insert(shapes, vein)
	end
	local function alpha(a: number)
		for _, f in shapes do
			f.BackgroundTransparency = a
		end
	end
	local phase = math.random() * math.pi * 2
	local fall = math.max(from.Y - floorY, 0.1)
	local land = 0.55 -- part de la vie passée à tomber
	local drift = Vector3.new(math.random() - 0.5, 0, math.random() - 0.5) * 1.6
	local landed = false
	animate(p, life, function(k, t)
		if k < land then
			local f = k / land
			local a = phase + t * 6
			local pos = from + Vector3.new(math.cos(a) * 0.9, -fall * f * f, math.sin(a) * 0.9) + drift * f
			p.CFrame = CFrame.new(pos) * CFrame.Angles(math.sin(a) * 0.9, a, math.cos(a) * 0.6)
			alpha(math.max(0, 1 - k / 0.06))
		else
			local f = (k - land) / (1 - land)
			local a = phase + land * life * 6
			local pos = Vector3.new(from.X + math.cos(a) * 0.9, floorY + 0.03 + math.sin(t * 4) * 0.03, from.Z + math.sin(a) * 0.9) + drift * (1 + f * 0.6)
			if not landed then
				landed = true
				VFX.ripple(pos, color:Lerp(WHITE, 0.5), 2.6, 0.8, 8)
			end
			p.CFrame = CFrame.new(pos) * CFrame.Angles(0, a + f * 0.6, 0)
			alpha(f * f)
		end
	end)
end

-- Petit poisson lumineux qui suit path(k) (Océan) : silhouette du Néon (FishModel), tout en Neon de la couleur donnée.
local GLOW_FISH = GameConfig.FishById.Neon
local function swimmer(color: Color3, life: number, path: (number) -> Vector3, length: number?)
	local rig = FishModel.build(GLOW_FISH, length or 1.3, "GlowFish")
	for _, part in rig.parts do
		if not table.find(rig.skin, part) and not table.find(rig.fins, part) then
			continue -- les yeux restent visibles
		end
		part.Material = Enum.Material.Neon
		part.Color = color
	end
	for _, part in rig.parts do
		part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = false, false, false, false
	end
	rig.model.Parent = folder
	animate(rig.model, life, function(k, t)
		local pos = path(k)
		local ahead = path(math.min(k + 0.02, 1))
		FishModel.pose(rig, if (ahead - pos).Magnitude > 1e-3 then CFrame.lookAt(pos, ahead) else CFrame.new(pos), t, 3)
		local a = fade(k, 0.1, 0.3)
		for _, part in rig.parts do
			part.Transparency = a
		end
	end)
end

-- Bulle de lave qui gonfle puis éclate en braises (Lave).
local function emberBubble(at: Vector3, rod, life: number, embers: number)
	local size = 0.5 + math.random() * 0.4
	local p = piece({ Shape = Enum.PartType.Ball, Size = Vector3.one * 0.1, Color = rod.color2, Material = Enum.Material.Neon, Transparency = 0.3,
		CFrame = CFrame.new(at) })
	animate(p, life, function(k)
		local s = 0.1 + size * math.sqrt(k)
		p.Size = Vector3.one * s
		p.CFrame = CFrame.new(at + UP * s * 0.25)
	end, function()
		VFX.burst(at + UP * size * 0.4, { color = rod.color2, color2 = Color3.fromRGB(255, 60, 20), count = embers, speed = 7, size = 0.2, lifetime = 0.9,
			gravity = 5, spread = 35 })
		VFX.ripple(at, rod.color2, 1.6, 0.4, 6)
	end)
end

-- Ruban de lumière de a à b qui ondule (CurveSize) et change doucement de teinte (Aurore).
local function ribbon(a: Vector3, b: Vector3, life: number, width: number)
	local a0, a1 = terrainAttachment(), terrainAttachment()
	local dir = (b - a).Unit
	local side = dir:Cross(UP)
	if side.Magnitude < 0.1 then
		side = Vector3.xAxis
	end
	side = side.Unit
	-- l'axe X des attachements donne le sens de la courbure : à plat sur l'eau, ou autour de la colonne
	a0.WorldCFrame = CFrame.fromMatrix(a, side, dir:Cross(side).Unit)
	a1.WorldCFrame = CFrame.fromMatrix(b, side, dir:Cross(side).Unit)
	local beam = make("Beam", { Attachment0 = a0, Attachment1 = a1, Width0 = width, Width1 = width * 0.6, LightEmission = 1, LightInfluence = 0, Brightness = 3,
		FaceCamera = true, Segments = 24 }, a0)
	local phase = math.random() * math.pi * 2
	animate(a0, life, function(k, t)
		beam.CurveSize0 = math.sin(t * 3 + phase) * 2.2
		beam.CurveSize1 = math.sin(t * 3 + phase + 1.6) * 2.2
		-- même palette que les bandes de la canne (RodAurora) : vert d'eau -> violet
		local h = 0.42 + 0.18 * math.sin(t * 1.5 + phase)
		beam.Color = ColorSequence.new(Color3.fromHSV(h % 1, 0.6, 1), Color3.fromHSV((h + 0.14) % 1, 0.6, 1))
		local tr = 0.15 + 0.85 * fade(k, 0.25, 0.4)
		beam.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.2, tr), NumberSequenceKeypoint.new(0.8, tr),
			NumberSequenceKeypoint.new(1, 1) })
	end, function()
		a1:Destroy()
	end)
end

-- Constellation : étoiles qui s'allument une à une dans le plan XZ de plane, reliées par des traits, puis s'effacent (Céleste).
local function constellation(plane: CFrame, radius: number, color: Color3, life: number, count: number)
	local holder = piece({ Size = Vector3.one * 0.2, Transparency = 1, CFrame = plane })
	local stars, lines, points = {}, {}, {}
	local p = Vector3.new((math.random() - 0.5) * radius, 0, (math.random() - 0.5) * radius)
	for i = 1, count do
		local att = make("Attachment", { Position = p }, holder)
		points[i] = att
		local gui = make("BillboardGui", { Size = UDim2.fromScale(1.6, 1.6), LightInfluence = 0, Brightness = 3 }, att)
		stars[i] = make("ImageLabel", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Image = GameConfig.texture("Star"), ImageColor3 = WHITE,
			ImageTransparency = 1 }, gui)
		if i > 1 then
			lines[i] = make("Beam", { Attachment0 = points[i - 1], Attachment1 = att, Width0 = 0.14, Width1 = 0.14, FaceCamera = true,
				LightEmission = 1, LightInfluence = 0, Color = ColorSequence.new(color), Transparency = NumberSequence.new(1) }, holder)
		end
		-- pas suivant : à côté, sans sortir du disque
		local a = math.random() * math.pi * 2
		local nextP = p + Vector3.new(math.cos(a), 0, math.sin(a)) * radius * (0.35 + math.random() * 0.25)
		p = if nextP.Magnitude > radius then nextP.Unit * radius * 0.6 else nextP
	end
	local step = 0.07
	animate(holder, life, function(k, t)
		local out = math.clamp((k - 0.65) / 0.35, 0, 1)
		for i, star in stars do
			local on = math.clamp((k - (i - 1) * step) / step, 0, 1)
			star.ImageTransparency = 1 - on * (1 - out) * (0.85 + 0.15 * math.sin(t * 9 + i))
			local line = lines[i]
			if line then
				local lit = math.clamp((k - i * step) / step, 0, 1)
				line.Transparency = NumberSequence.new(1 - lit * (1 - out) * 0.85)
			end
		end
	end)
end

RodFx.glowPool = glowPool -- aussi utilisée par RarityReveal (surface qui s'illumine)

---------------------------------------------------------------- Impact du flotteur

local function around(at: Vector3, rMin: number, rMax: number): Vector3
	local a = math.random() * math.pi * 2
	local r = rMin + math.random() * (rMax - rMin)
	return at + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r)
end

-- Signature de chaque canne au point d'impact (water : surface de l'eau). tier : 1 (Bambou) à 7 (Céleste).
local Impact = {}

function Impact.Bamboo(rod, water: Vector3, tier: number)
	local bubbles = { color = WHITE, color2 = Color3.fromRGB(200, 235, 255), count = 14 + tier * 3, speed = 4, size = 1.1, lifetime = 2, texture = "Bubble",
		gravity = -3, spread = 50, emission = 0.7 }
	-- trois vagues de grosses bulles (lisibles depuis le ponton)
	VFX.burst(water, bubbles)
	task.delay(0.3, VFX.burst, water, bubbles)
	task.delay(0.6, VFX.burst, water, bubbles)
end

function Impact.Willow(rod, water: Vector3, tier: number)
	Impact.Bamboo(rod, water, tier)
	for i = 1, 3 + tier do
		task.delay(i * 0.06, leaf, around(water, 0.6, 3) + UP * (3 + math.random() * 2.5), water.Y, rod.glow:Lerp(rod.color2, math.random()), 3.6)
	end
end

function Impact.Ocean(rod, water: Vector3, tier: number)
	local n = 4 + tier
	local offset = math.random() * math.pi * 2
	for i = 1, n do
		local a = offset + i * math.pi * 2 / n
		local dir = Vector3.new(math.cos(a), 0, math.sin(a))
		local side = dir:Cross(UP)
		local reach = 8 + math.random() * 3
		swimmer(if i % 2 == 0 then rod.color2 else rod.glow, 2.2, function(k)
			return water + dir * reach * (1 - (1 - k) ^ 2) + side * math.sin(k * 18) * 0.4 + UP * 0.05
		end, 2.2)
	end
	glowPool(water + UP * 0.03, rod.glow, 7, 1.8, 0.25) -- l'eau s'éclaire sous les poissons
	VFX.burst(water, { color = rod.glow, color2 = WHITE, count = 8, speed = 2, size = 0.3, lifetime = 1, texture = "Bubble", gravity = -3, spread = 40 })
end

function Impact.Neon(rod, water: Vector3, tier: number)
	for i = 0, tier - 1 do
		task.delay(i * 0.12, crispRing, water + UP * 0.08, if i % 2 == 0 then rod.glow else rod.color2, 9 + i * 1.5, 0.9, 0.25)
	end
	for _ = 1, 3 do
		arc(water + UP * 0.2, around(water, 3, 6) + UP * 0.1, rod.color2, 0.6)
	end
end

function Impact.Lava(rod, water: Vector3, tier: number)
	glowPool(water + UP * 0.03, Color3.fromRGB(255, 70, 20), 6, 1.6, 0.2)
	-- l'eau frémit : petites ondes partout autour pendant 1,2 s
	task.spawn(function()
		local t0 = os.clock()
		while os.clock() - t0 < 1.2 do
			VFX.ripple(around(water, 0.5, 3.5), rod.color2, 1.2 + math.random(), 0.5, 5)
			task.wait(0.07)
		end
	end)
	for i = 1, tier + 1 do
		task.delay(i * 0.14, emberBubble, around(water, 0.4, 2.6), rod, 0.35 + math.random() * 0.25, 8)
	end
end

function Impact.Aurora(rod, water: Vector3, tier: number)
	local offset = math.random() * math.pi * 2
	for i = 1, tier - 3 do
		local a = offset + i * math.pi * 2 / (tier - 3)
		local dir = Vector3.new(math.cos(a), 0, math.sin(a))
		task.delay(i * 0.08, ribbon, water + dir * 0.8 + UP * 0.1, water + dir * (7 + math.random() * 2) + UP * 0.1, 2, 0.9)
	end
	VFX.burst(water, { color = rod.glow, color2 = rod.color2, count = 10, speed = 2, size = 0.3, lifetime = 1.2, texture = "Bubble", gravity = -3, spread = 40 })
end

function Impact.Celestial(rod, water: Vector3, tier: number)
	-- reflets d'étoiles juste sous la surface
	local plane = CFrame.new(water + UP * 0.05)
	glowPool(water + UP * 0.03, rod.glow, 8, 2.4, 0.2) -- le ciel se reflète : l'eau s'éclaire en rose
	constellation(plane * CFrame.new(-2, 0.3, 0), 6.5, rod.glow, 2.6, 6)
	task.delay(0.25, constellation, plane * CFrame.new(2.5, 0.3, 1.5), 5.5, WHITE, 2.4, 5)
	VFX.burst(water + UP * 0.3, { color = WHITE, color2 = rod.glow, count = 6 + tier, speed = 3, size = 0.35, lifetime = 1.4, texture = "Star", spread = 60 })
end

-- Impact du flotteur, en couches : flash, gouttes (≈ 0,4 s), ondes (≈ 1,2 s), lueur de la canne qui s'éteint, puis la signature.
-- (Le flotteur qui s'enfonce et rebondit est animé par Fishing.)
function RodFx.impact(rod, at: Vector3)
	local tier = rod.order
	local water = Vector3.new(at.X, GameConfig.Map.WaterY + 0.05, at.Z)
	-- 1. petit flash
	VFX.burst(water + UP * 0.4, { texture = "Glow", color = WHITE, color2 = rod.glow, count = 1, speed = 0, size = 3 + tier * 0.35, lifetime = 0.15, spread = 0 })
	-- 2. gouttes : lancées à 5-10 studs/s, gravité 50 -> retombées en 2v/g ≤ 0,4 s
	VFX.burst(water, { texture = "Splash", color = WHITE, color2 = Color3.fromRGB(170, 215, 255), count = 12 + tier * 3, speed = 10, size = 0.32, lifetime = 0.42,
		spread = 30, gravity = 50, emission = 0.5, drag = 0 })
	-- 3. ondes (1,2 s), une de plus pour les cannes chères
	VFX.ripple(water, WHITE, 7 + tier * 0.5, 1.2, 10)
	for i = 1, 1 + tier // 3 do
		task.delay(i * 0.18, VFX.ripple, water, rod.glow, 7 + tier * 0.5 + i * 3, 1.2, 8)
	end
	-- 4. lueur de la couleur de la canne, qui s'éteint doucement
	glowPool(water + UP * 0.02, rod.glow, 6 + tier * 0.8, 1.6, 0.35 - tier * 0.03)
	VFX.lightPulse(water + UP, rod.glow, 10 + tier * 2, 1.6)
	VFX.sound3D("splash", water)
	local signature = Impact[rod.id] or Impact.Bamboo
	signature(rod, water, tier)
end

---------------------------------------------------------------- Socles (boutique)

-- Signature en continu autour d'un socle (base : centre au sol, +Y vers le haut). Un élément toutes les « every » secondes.
local Ambient = {
	Bamboo = { every = 1.6, spawn = function(rod, base: CFrame)
		VFX.ripple((base * CFrame.new(0, 0.2, 0)).Position, rod.glow, 6, 1.4, 6)
	end },
	Willow = { every = 0.6, spawn = function(rod, base: CFrame)
		leaf(around((base * CFrame.new(0, 8, 0)).Position, 0.6, 2.4), base.Y + 0.2, rod.glow:Lerp(rod.color2, math.random()), 4.5)
	end },
	Ocean = { every = 0.7, spawn = function(rod, base: CFrame)
		local r, y, a0 = 2.2 + math.random() * 0.8, 1.5 + math.random() * 5, math.random() * math.pi * 2
		local turn = if math.random() < 0.5 then 1 else -1
		swimmer(if math.random() < 0.5 then rod.glow else rod.color2, 3.2, function(k)
			local a = a0 + turn * k * math.pi * 1.6
			return (base * CFrame.new(math.cos(a) * r, y + math.sin(k * 20) * 0.15, math.sin(a) * r)).Position
		end)
	end },
	Neon = { every = 0.8, spawn = function(rod, base: CFrame)
		crispRing((base * CFrame.new(0, 0.2, 0)).Position, if math.random() < 0.5 then rod.glow else rod.color2, 8, 0.9, 0.12)
	end },
	Lava = { every = 0.3, spawn = function(rod, base: CFrame)
		emberBubble(around((base * CFrame.new(0, 0.2, 0)).Position, 0.6, 2.6), rod, 0.5 + math.random() * 0.3, 6)
	end },
	Aurora = { every = 1.2, spawn = function(rod, base: CFrame)
		local a, r = math.random() * math.pi * 2, 2.4
		ribbon((base * CFrame.new(math.cos(a) * r, 0.5, math.sin(a) * r)).Position, (base * CFrame.new(math.cos(a + 1.4) * r, 9, math.sin(a + 1.4) * r)).Position,
			3, 0.7)
	end },
	Celestial = { every = 1.8, spawn = function(rod, base: CFrame)
		local a = math.random() * math.pi * 2
		-- plan vertical tourné vers l'extérieur, à hauteur de la canne
		local plane = base * CFrame.Angles(0, a, 0) * CFrame.new(0, 2.5 + math.random() * 4.5, 2.6) * CFrame.Angles(math.rad(90), 0, 0)
		constellation(plane, 2.2, if math.random() < 0.5 then rod.glow else WHITE, 3, 4 + math.random(0, 1))
	end },
}

-- Lance la signature autour d'un socle tant que la caméra est à moins de 150 studs. Renvoie la fonction d'arrêt.
function RodFx.ambient(rod, base: CFrame): () -> ()
	local def = Ambient[rod.id]
	if not def then
		return function() end
	end
	local alive = true
	task.spawn(function()
		task.wait(math.random() * def.every) -- les socles ne battent pas tous en même temps
		while alive do
			if (workspace.CurrentCamera.CFrame.Position - base.Position).Magnitude < 150 then
				def.spawn(rod, base)
			end
			task.wait(def.every)
		end
	end)
	return function()
		alive = false
	end
end

return RodFx
