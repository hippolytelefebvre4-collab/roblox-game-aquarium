-- Modèles 3D des poissons (bassins, compagnons) : style cartoon low-poly, une silhouette par famille d'espèces.
-- Seuls les visuels sont ici : identifiants, raretés et valeurs restent dans GameConfig.
--
-- Un « rig » = des pièces ancrées et leur position de repos par rapport à un repère (nez vers -Z, dos vers +Y),
-- pour une longueur donnée. FishModel.pose place tout le poisson en un seul BulkMoveTo et fait onduler queue,
-- nageoires, tentacules ou bras. 8 à 16 pièces par poisson.
-- Espèces de Shared.Creatures : maillage animé par un squelette à la place des pièces (gardées en repli).

local Creatures = require(script.Parent.Creatures)
local GameConfig = require(script.Parent.GameConfig)

local FishModel = {}

local WHITE = Color3.fromRGB(250, 250, 250)
local BLACK = Color3.fromRGB(20, 22, 30)
local DARK = Color3.fromRGB(60, 30, 40)

local function c(r, g, b)
	return Color3.fromRGB(r, g, b)
end

-- Silhouette et détails par espèce (couleur principale : GameConfig.Fish). Valeurs en fraction de la longueur.
--   kind     : famille de silhouette
--   w, h     : largeur et hauteur du corps
--   accent   : couleur des bandes / taches / nageoires ; stripes : positions Z des bandes
--   fin      : couleur des nageoires (sinon couleur du corps assombrie)
local SPECS = {
	Clownfish = { kind = "fish", w = 0.42, h = 0.55, accent = WHITE, stripes = { -0.22, 0.05, 0.3 }, fin = c(255, 150, 60) },
	Guppy = { kind = "fish", w = 0.3, h = 0.4, fin = c(255, 120, 200), bigTail = true },
	Neon = { kind = "fish", w = 0.28, h = 0.36, accent = c(80, 255, 255), line = true, belly = c(255, 60, 70) },
	Goby = { kind = "fish", w = 0.36, h = 0.36, accent = c(150, 120, 80), dots = true, flat = true },
	PinkShrimp = { kind = "shrimp" },
	Angelfish = { kind = "disc", w = 0.2, h = 0.85, accent = BLACK, stripes = { -0.15, 0.12 }, longFins = true },
	Seahorse = { kind = "seahorse" },
	BlueTang = { kind = "fish", w = 0.3, h = 0.7, accent = BLACK, swoosh = true, fin = c(255, 220, 40) },
	Butterflyfish = { kind = "disc", w = 0.2, h = 0.75, accent = BLACK, eyeSpot = true, fin = c(255, 200, 60) },
	Stingray = { kind = "ray", accent = c(120, 100, 85), dots = true },
	Lanternfish = { kind = "fish", w = 0.34, h = 0.48, lure = true, accent = c(150, 255, 230), dots = true },
	RubyJelly = { kind = "jelly" },
	CoralTurtle = { kind = "turtle", shell = c(60, 140, 100), coral = { c(255, 120, 150), c(255, 200, 80), c(120, 220, 255) } },
	GhostFish = { kind = "fish", w = 0.34, h = 0.5, ghost = true, bigTail = true },
	LeafySeadragon = { kind = "seahorse", leafy = true },
	BabyKraken = { kind = "octopus", accent = c(255, 120, 200), big = true },
	CelestialManta = { kind = "ray", manta = true, accent = c(255, 255, 200), stars = true },
	PearlLeviathan = { kind = "serpent", accent = c(140, 120, 255), pearly = true, horns = true },
	EmberFish = { kind = "fish", w = 0.34, h = 0.5, accent = c(255, 220, 80), dots = true, fin = c(255, 60, 20) },
	MagmaSalamander = { kind = "serpent", accent = c(255, 180, 40) },
	LavaDragon = { kind = "serpent", accent = c(255, 140, 20), horns = true },
}

---------------------------------------------------------------- Construction

local Builder = {}
Builder.__index = Builder

local function newBuilder(length: number, color: Color3)
	return setmetatable({ L = length, color = color, rig = {
		model = nil, parts = {}, rest = {}, joints = {}, axes = {}, amps = {}, phases = {}, skin = {}, fins = {}, length = length,
	} }, Builder)
end

-- Ajoute une pièce. shape : "ball" | "block" | "wedge" | "cyl". size et position en fraction de L.
-- role : "skin" (prend la couleur des mutations), "fin", "eye", "detail".
-- wiggle = { joint = Vector3 (fraction de L), axis = "Y"|"X"|"Z", amp = radians, phase = number }
function Builder:add(shape: string, size: Vector3, cf: CFrame, color: Color3, role: string, wiggle)
	local L = self.L
	local p: BasePart
	if shape == "wedge" then
		p = Instance.new("WedgePart")
	else
		p = Instance.new("Part")
		if shape == "cyl" then
			p.Shape = Enum.PartType.Cylinder
		elseif shape == "ball" then
			local mesh = Instance.new("SpecialMesh")
			mesh.MeshType = Enum.MeshType.Sphere
			mesh.Parent = p
		end
	end
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = role == "skin" -- le clic/survol ne vise que le corps
	p.CastShadow = false
	p.Material = Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Size = size * L
	p.Color = color
	local rest = CFrame.new(cf.Position * L) * cf.Rotation
	local rig = self.rig
	table.insert(rig.parts, p)
	table.insert(rig.rest, rest)
	table.insert(rig.joints, if wiggle then wiggle.joint * L else Vector3.zero)
	table.insert(rig.axes, if wiggle then wiggle.axis or "Y" else "Y")
	table.insert(rig.amps, if wiggle then wiggle.amp or 0.4 else 0)
	table.insert(rig.phases, if wiggle then wiggle.phase or 0 else 0)
	if role == "skin" then
		table.insert(rig.skin, p)
	elseif role == "fin" then
		table.insert(rig.fins, p)
	end
	return p
end

local function darker(color: Color3, k: number): Color3
	return color:Lerp(Color3.new(0, 0, 0), k)
end
local function lighter(color: Color3, k: number): Color3
	return color:Lerp(Color3.new(1, 1, 1), k)
end

-- Deux yeux (blanc + pupille) de chaque côté, et une petite bouche.
local function face(b, x: number, y: number, z: number, eye: number, mouth: boolean?)
	for _, side in { -1, 1 } do
		b:add("ball", Vector3.new(eye, eye, eye), CFrame.new(side * x, y, z), WHITE, "eye")
		b:add("ball", Vector3.new(eye * 0.55, eye * 0.6, eye * 0.55), CFrame.new(side * (x + eye * 0.3), y + eye * 0.05, z - eye * 0.12),
			BLACK, "eye")
	end
	if mouth ~= false then
		b:add("ball", Vector3.new(0.12, 0.05, 0.06), CFrame.new(0, y - 0.13, z - 0.1), DARK, "detail")
	end
end

-- Queue en éventail : deux lobes qui ondulent autour du point d'attache (joint).
local function tailFan(b, z: number, h: number, color: Color3, big: boolean?)
	local k = if big then 1.5 else 1
	local joint = Vector3.new(0, 0, z)
	for _, side in { -1, 1 } do
		b:add("ball", Vector3.new(0.05, 0.34 * h * k + 0.1, 0.32 * k),
			CFrame.new(0, side * 0.1 * h * k, z + 0.14 * k) * CFrame.Angles(math.rad(side * 32), 0, 0), color, "fin",
			{ joint = joint, axis = "Y", amp = 0.45 })
	end
end

local KINDS = {}

function KINDS.fish(b, s)
	local w, h, color = s.w, s.h, b.color
	local fin = s.fin or darker(color, 0.15)
	local skinColor = if s.ghost then lighter(color, 0.2) else color
	local body = b:add("ball", Vector3.new(w, h, 1), CFrame.new(0, 0, 0), skinColor, "skin")
	if s.ghost then
		body.Transparency = 0.35
		body.Material = Enum.Material.Glass
	end
	if s.flat then
		body.Size = Vector3.new(w, h * 0.8, 1) * b.L
	end
	-- arrière du corps qui ondule légèrement avec la queue
	b:add("ball", Vector3.new(w * 0.7, h * 0.6, 0.45), CFrame.new(0, 0, 0.3), skinColor, "skin",
		{ joint = Vector3.new(0, 0, 0.1), axis = "Y", amp = 0.15 })
	if s.belly then
		b:add("ball", Vector3.new(w * 0.85, h * 0.45, 0.7), CFrame.new(0, -h * 0.22, 0.05), s.belly, "detail")
	end
	for _, z in s.stripes or {} do
		local stripe = b:add("ball", Vector3.new(w * 1.04, h * 0.98 * math.sqrt(1 - (z * 1.9) ^ 2), 0.09), CFrame.new(0, 0, z),
			s.accent or WHITE, "detail")
		stripe.Size = Vector3.new(stripe.Size.X, math.max(stripe.Size.Y, 0.05), stripe.Size.Z)
	end
	if s.line then -- ligne lumineuse sur le flanc (Néon)
		local line = b:add("ball", Vector3.new(w * 1.03, h * 0.18, 0.8), CFrame.new(0, h * 0.08, 0), s.accent, "detail")
		line.Material = Enum.Material.Neon
	end
	if s.swoosh then -- palette sombre du chirurgien
		b:add("ball", Vector3.new(w * 1.03, h * 0.35, 0.6), CFrame.new(0, h * 0.12, 0.05), s.accent, "detail")
	end
	if s.dots then
		for _, spot in { { 0.15, -0.2 }, { -0.1, 0.05 }, { 0.2, 0.2 } } do
			for _, side in { -1, 1 } do
				local d = b:add("ball", Vector3.new(0.04, 0.08, 0.08), CFrame.new(side * w * 0.48, spot[1] * h, spot[2]),
					s.accent or lighter(color, 0.5), "detail")
				if s.lure then
					d.Material = Enum.Material.Neon -- points lumineux du Poisson-Lanterne
				end
			end
		end
	end
	-- nageoire dorsale, ventrale et pectorales
	b:add("ball", Vector3.new(0.04, h * (if s.lobed then 0.5 else 0.45), 0.45), CFrame.new(0, h * 0.45, 0.05) * CFrame.Angles(math.rad(-20), 0, 0),
		fin, "fin")
	b:add("ball", Vector3.new(0.04, h * 0.3, 0.3), CFrame.new(0, -h * 0.42, 0.12) * CFrame.Angles(math.rad(25), 0, 0), fin, "fin")
	for _, side in { -1, 1 } do
		b:add("ball", Vector3.new(0.03, 0.12, 0.22), CFrame.new(side * w * 0.5, -h * 0.12, -0.12) * CFrame.Angles(0, math.rad(side * 30), 0),
			fin, "fin", { joint = Vector3.new(side * w * 0.45, -h * 0.12, -0.2), axis = "Y", amp = 0.5, phase = side })
	end
	if s.lure then -- leurre lumineux au bout d'une tige
		b:add("cyl", Vector3.new(0.35, 0.03, 0.03), CFrame.new(0, h * 0.55, -0.4) * CFrame.Angles(0, math.rad(90), math.rad(-60)),
			darker(color, 0.3), "detail")
		local bulb = b:add("ball", Vector3.new(0.12, 0.12, 0.12), CFrame.new(0, h * 0.72, -0.52), s.accent, "detail")
		bulb.Material = Enum.Material.Neon
	end
	face(b, w * 0.36, h * 0.1, -0.36, math.clamp(h * 0.25, 0.1, 0.16))
	if s.eyeSpot then
		b:add("ball", Vector3.new(w * 1.05, 0.12, 0.12), CFrame.new(0, h * 0.1, 0.3), BLACK, "detail")
	end
	if s.truncated then
		b:add("ball", Vector3.new(0.05, h * 0.7, 0.18), CFrame.new(0, 0, 0.5), fin, "fin", { joint = Vector3.new(0, 0, 0.45), amp = 0.25 })
	else
		tailFan(b, 0.48, h, s.fin or (if s.accent and s.bigTail then lighter(color, 0.35) else fin), s.bigTail)
	end
end

function KINDS.disc(b, s)
	local w, h, color = s.w, s.h, b.color
	local fin = s.fin or darker(color, 0.1)
	b:add("ball", Vector3.new(w, h, 0.85), CFrame.new(0, 0, 0), color, "skin")
	for _, z in s.stripes or {} do
		b:add("ball", Vector3.new(w * 1.05, h * 0.9, 0.08), CFrame.new(0, 0, z), s.accent, "detail")
	end
	if s.eyeSpot then
		b:add("ball", Vector3.new(w * 1.05, 0.14, 0.14), CFrame.new(0, h * 0.2, 0.22), s.accent, "detail")
	end
	local tall = if s.longFins then 1.25 else (if s.truncated then 0.9 else 0.6)
	b:add("ball", Vector3.new(0.04, h * tall, 0.35), CFrame.new(0, h * 0.55, 0.15) * CFrame.Angles(math.rad(-25), 0, 0), fin, "fin",
		{ joint = Vector3.new(0, h * 0.4, 0.1), axis = "Z", amp = 0.12 })
	b:add("ball", Vector3.new(0.04, h * tall, 0.35), CFrame.new(0, -h * 0.55, 0.15) * CFrame.Angles(math.rad(25), 0, 0), fin, "fin",
		{ joint = Vector3.new(0, -h * 0.4, 0.1), axis = "Z", amp = 0.12, phase = 1 })
	for _, side in { -1, 1 } do
		b:add("ball", Vector3.new(0.03, 0.1, 0.18), CFrame.new(side * w * 0.5, -h * 0.05, -0.08), fin, "fin",
			{ joint = Vector3.new(side * w * 0.45, 0, -0.15), amp = 0.5, phase = side })
	end
	face(b, w * 0.38, h * 0.12, -0.3, 0.13)
	if s.truncated then
		b:add("ball", Vector3.new(0.05, h * 0.75, 0.2), CFrame.new(0, 0, 0.42), fin, "fin", { joint = Vector3.new(0, 0, 0.38), amp = 0.25 })
	else
		tailFan(b, 0.38, h * 0.7, fin)
	end
end

function KINDS.ray(b, s)
	local color = b.color
	local belly = lighter(color, 0.6)
	local wing = if s.manta then 1.5 else 1.15
	b:add("ball", Vector3.new(wing, 0.16, 0.85), CFrame.new(0, 0, 0), color, "skin")
	b:add("ball", Vector3.new(wing * 0.95, 0.08, 0.8), CFrame.new(0, -0.05, 0), belly, "detail")
	-- bouts d'ailes qui battent
	for _, side in { -1, 1 } do
		b:add("ball", Vector3.new(wing * 0.45, 0.07, 0.5), CFrame.new(side * wing * 0.55, 0, 0.05), color, "skin",
			{ joint = Vector3.new(side * wing * 0.3, 0, 0), axis = "Z", amp = 0.35 * side })
	end
	if s.manta then -- cornes céphaliques
		for _, side in { -1, 1 } do
			b:add("ball", Vector3.new(0.08, 0.06, 0.3), CFrame.new(side * 0.2, 0, -0.5), color, "fin")
		end
	end
	if s.dots or s.stars then
		for i, spot in { { -0.25, -0.1 }, { 0.25, -0.1 }, { 0, 0.15 }, { -0.4, 0.15 }, { 0.4, 0.15 } } do
			if s.stars or i <= 3 then
				local d = b:add("ball", Vector3.new(0.07, 0.04, 0.07), CFrame.new(spot[1], 0.075, spot[2]), s.accent, "detail")
				if s.stars then
					d.Material = Enum.Material.Neon
				end
			end
		end
	end
	-- longue queue fine
	b:add("cyl", Vector3.new(0.7, 0.04, 0.04), CFrame.new(0, 0, 0.75) * CFrame.Angles(0, math.rad(90), 0), darker(color, 0.2), "fin",
		{ joint = Vector3.new(0, 0, 0.4), amp = 0.5 })
	for _, side in { -1, 1 } do
		b:add("ball", Vector3.new(0.08, 0.08, 0.08), CFrame.new(side * 0.13, 0.08, -0.25), WHITE, "eye")
		b:add("ball", Vector3.new(0.045, 0.045, 0.045), CFrame.new(side * 0.13, 0.11, -0.27), BLACK, "eye")
	end
end

function KINDS.jelly(b, s)
	local color = b.color
	local bell = b:add("ball", Vector3.new(0.75, 0.55, 0.75), CFrame.new(0, 0.15, 0), color, "skin")
	bell.Transparency = 0.15
	local inner = b:add("ball", Vector3.new(0.4, 0.3, 0.4), CFrame.new(0, 0.12, 0), lighter(color, 0.5), "detail")
	inner.Material = Enum.Material.Neon
	b:add("cyl", Vector3.new(0.05, 0.72, 0.72), CFrame.new(0, -0.08, 0) * CFrame.Angles(0, 0, math.rad(90)), lighter(color, 0.3), "skin")
	for i = 1, 5 do
		local a = i / 5 * math.pi * 2
		local x, z = math.cos(a) * 0.22, math.sin(a) * 0.22
		b:add("cyl", Vector3.new(0.6, 0.04, 0.04), CFrame.new(x, -0.4, z) * CFrame.Angles(0, 0, math.rad(90)), lighter(color, 0.2), "fin",
			{ joint = Vector3.new(x, -0.1, z), axis = "X", amp = 0.35, phase = i })
	end
	for _, side in { -1, 1 } do
		b:add("ball", Vector3.new(0.08, 0.1, 0.06), CFrame.new(side * 0.13, 0.15, -0.36), BLACK, "eye")
	end
end

-- Pieuvre : manteau dressé au-dessus de la tête, huit tentacules qui pendent et se recourbent vers l'extérieur
-- (couchés vers l'arrière et passés en Neon par la rareté, ils faisaient une coquille d'escargot sur un pied jaune).
function KINDS.octopus(b, s)
	local color = b.color
	local k = if s.big then 1.15 else 1
	b:add("ball", Vector3.new(0.55, 0.8, 0.6) * k, CFrame.new(0, 0.32 * k, 0.1) * CFrame.Angles(math.rad(-20), 0, 0), color, "skin")
	b:add("ball", Vector3.new(0.5, 0.42, 0.46) * k, CFrame.new(0, -0.02, -0.04), color, "skin")
	for _, spot in { { -0.16, 0.42, 0.02 }, { 0.17, 0.3, 0.12 }, { 0.02, 0.58, 0.16 }, { -0.1, 0.22, 0.24 } } do
		b:add("ball", Vector3.new(0.1, 0.1, 0.1) * k, CFrame.new(spot[1] * k, spot[2] * k, spot[3] * k), s.accent, "detail")
	end
	local tip = lighter(color, 0.15)
	for i = 1, 8 do
		local a = (i - 0.5) / 8 * math.pi * 2
		local r = Vector3.new(math.cos(a), 0, math.sin(a))
		local tilt = Vector3.new(math.sin(a), 0, -math.cos(a)) -- axe qui fait partir le bas du tentacule vers l'extérieur
		local base = r * 0.17 * k + Vector3.new(0, -0.16, -0.02)
		local wiggle = { joint = base, axis = "X", amp = 0.22, phase = i * 0.8 }
		b:add("ball", Vector3.new(0.11, 0.42, 0.11) * k, CFrame.new(base + r * 0.07 + Vector3.new(0, -0.18 * k, 0)) * CFrame.fromAxisAngle(tilt, -0.4),
			color, "skin", wiggle)
		b:add("ball", Vector3.new(0.08, 0.24, 0.08) * k, CFrame.new(base + r * 0.2 * k + Vector3.new(0, -0.38 * k, 0)) * CFrame.fromAxisAngle(tilt, -1.1),
			tip, "skin", wiggle)
	end
	face(b, 0.16 * k, 0.04, -0.24 * k, 0.17 * k, false)
end

function KINDS.seahorse(b, s)
	local color = b.color
	-- debout : la tête en haut, le museau vers l'avant
	b:add("ball", Vector3.new(0.3, 0.32, 0.36), CFrame.new(0, 0.38, -0.05), color, "skin")
	b:add("cyl", Vector3.new(0.28, 0.1, 0.1), CFrame.new(0, 0.35, -0.3) * CFrame.Angles(0, math.rad(90), 0), color, "skin")
	b:add("ball", Vector3.new(0.34, 0.5, 0.36), CFrame.new(0, 0.05, 0.02), color, "skin")
	b:add("ball", Vector3.new(0.22, 0.4, 0.2), CFrame.new(0, 0.08, -0.12), lighter(color, 0.35), "detail")
	-- queue enroulée
	local tail = { { 0.24, -0.28, 0.05 }, { 0.18, -0.48, 0.12 }, { 0.13, -0.6, 0.02 }, { 0.09, -0.6, -0.1 } }
	for i, seg in tail do
		b:add("ball", Vector3.new(seg[1], seg[1], seg[1]), CFrame.new(0, seg[2], seg[3]), color, "skin",
			{ joint = Vector3.new(0, -0.15, 0), axis = "X", amp = 0.12, phase = i * 0.5 })
	end
	b:add("ball", Vector3.new(0.03, 0.25, 0.18), CFrame.new(0, 0.08, 0.2), lighter(color, 0.2), "fin",
		{ joint = Vector3.new(0, 0.08, 0.15), amp = 0.6 })
	b:add("wedge", Vector3.new(0.05, 0.14, 0.12), CFrame.new(0, 0.56, 0.05), darker(color, 0.15), "fin") -- couronne
	if s.leafy then -- excroissances en feuilles
		for i, leaf in { { 0.2, 0.15 }, { -0.2, 0.1 }, { 0.15, -0.25 }, { -0.15, -0.35 }, { 0, 0.5 } } do
			b:add("ball", Vector3.new(0.03, 0.12, 0.3), CFrame.new(leaf[1], leaf[2], 0.1) * CFrame.Angles(math.rad(40), 0, math.rad(leaf[1] * 150)),
				lighter(color, 0.15), "fin", { joint = Vector3.new(leaf[1] * 0.5, leaf[2], 0.05), axis = "Z", amp = 0.3, phase = i })
		end
	end
	face(b, 0.13, 0.42, -0.12, 0.1, false)
end

function KINDS.crab(b, s)
	local color = b.color
	b:add("ball", Vector3.new(0.6, 0.6, 0.55), CFrame.new(0, 0.2, 0.2), s.shell, "skin") -- coquillage
	b:add("ball", Vector3.new(0.38, 0.4, 0.36), CFrame.new(0, 0.48, 0.32), lighter(s.shell, 0.2), "skin")
	b:add("ball", Vector3.new(0.18, 0.2, 0.18), CFrame.new(0, 0.66, 0.38), lighter(s.shell, 0.35), "skin")
	b:add("ball", Vector3.new(0.48, 0.28, 0.4), CFrame.new(0, -0.02, -0.15), color, "skin")
	for _, side in { -1, 1 } do
		-- pinces
		b:add("ball", Vector3.new(0.2, 0.16, 0.24), CFrame.new(side * 0.3, 0, -0.42), color, "fin",
			{ joint = Vector3.new(side * 0.2, 0, -0.3), axis = "Y", amp = 0.3 * side })
		-- pattes
		for k = 1, 2 do
			b:add("cyl", Vector3.new(0.3, 0.05, 0.05), CFrame.new(side * 0.32, -0.12, -0.15 + k * 0.15) * CFrame.Angles(0, 0, math.rad(side * -35)),
				darker(color, 0.1), "fin", { joint = Vector3.new(side * 0.2, -0.05, -0.15 + k * 0.15), axis = "Y", amp = 0.25, phase = k })
		end
		-- yeux sur pédoncules
		b:add("cyl", Vector3.new(0.18, 0.04, 0.04), CFrame.new(side * 0.1, 0.15, -0.3) * CFrame.Angles(0, 0, math.rad(90)), color, "detail")
		b:add("ball", Vector3.new(0.08, 0.08, 0.08), CFrame.new(side * 0.1, 0.25, -0.3), BLACK, "eye")
	end
end

function KINDS.shrimp(b, s)
	local color = b.color
	-- corps segmenté et courbé
	local segs = { { 0.3, 0.28, -0.3, 0.05 }, { 0.28, 0.26, -0.1, 0.06 }, { 0.24, 0.22, 0.1, 0.02 }, { 0.2, 0.18, 0.27, -0.06 } }
	for i, seg in segs do
		b:add("ball", Vector3.new(seg[1] * 0.85, seg[2], seg[1] * 1.05), CFrame.new(0, seg[4], seg[3]), if i % 2 == 0 then lighter(color, 0.15) else color,
			"skin", if i >= 3 then { joint = Vector3.new(0, 0, 0.05), axis = "X", amp = 0.2 } else nil)
	end
	tailFan(b, 0.36, 0.3, lighter(color, 0.25))
	for _, side in { -1, 1 } do
		b:add("cyl", Vector3.new(0.6, 0.02, 0.02), CFrame.new(side * 0.06, 0.15, -0.65) * CFrame.Angles(0, math.rad(90 + side * 12), math.rad(-15)),
			darker(color, 0.1), "fin", { joint = Vector3.new(side * 0.05, 0.08, -0.4), axis = "Y", amp = 0.2, phase = side })
		for k = 1, 3 do
			b:add("cyl", Vector3.new(0.16, 0.025, 0.025), CFrame.new(side * 0.08, -0.15, -0.25 + k * 0.12) * CFrame.Angles(0, 0, math.rad(80)),
				darker(color, 0.1), "fin", { joint = Vector3.new(0, -0.1, -0.25 + k * 0.12), axis = "X", amp = 0.4, phase = k })
		end
	end
	face(b, 0.1, 0.1, -0.42, 0.08, false)
end

function KINDS.turtle(b, s)
	local color = b.color
	b:add("ball", Vector3.new(0.85, 0.38, 0.9), CFrame.new(0, 0.05, 0.05), s.shell, "skin")
	b:add("ball", Vector3.new(0.78, 0.15, 0.82), CFrame.new(0, -0.08, 0.05), lighter(color, 0.4), "detail")
	for i, spot in { { -0.2, -0.1 }, { 0.18, 0.15 }, { 0.05, -0.25 } } do -- coraux sur la carapace
		b:add("ball", Vector3.new(0.14, 0.14, 0.14), CFrame.new(spot[1], 0.22, spot[2]), s.coral[i], "detail")
	end
	b:add("ball", Vector3.new(0.26, 0.24, 0.3), CFrame.new(0, 0.05, -0.55), color, "skin",
		{ joint = Vector3.new(0, 0, -0.4), axis = "Y", amp = 0.12 })
	for _, side in { -1, 1 } do
		b:add("ball", Vector3.new(0.5, 0.06, 0.2), CFrame.new(side * 0.5, -0.02, -0.25) * CFrame.Angles(0, math.rad(side * -25), 0), color, "fin",
			{ joint = Vector3.new(side * 0.35, 0, -0.25), axis = "Z", amp = 0.4 * side })
		b:add("ball", Vector3.new(0.28, 0.05, 0.14), CFrame.new(side * 0.36, -0.03, 0.38), color, "fin",
			{ joint = Vector3.new(side * 0.25, 0, 0.32), axis = "Z", amp = 0.3 * side, phase = 1.5 })
	end
	face(b, 0.1, 0.1, -0.64, 0.08, false)
end

function KINDS.shark(b, s)
	local color = b.color
	b:add("ball", Vector3.new(0.38, 0.4, 1), CFrame.new(0, 0, 0), color, "skin")
	b:add("ball", Vector3.new(0.34, 0.2, 0.85), CFrame.new(0, -0.1, -0.02), lighter(color, 0.6), "detail")
	b:add("ball", Vector3.new(0.26, 0.26, 0.45), CFrame.new(0, 0, 0.38), color, "skin", { joint = Vector3.new(0, 0, 0.15), amp = 0.15 })
	for _, spot in { { 0.12, 0.12, -0.2 }, { -0.12, 0.1, -0.05 }, { 0.1, 0.15, 0.12 }, { -0.1, 0.13, 0.25 }, { 0, 0.19, -0.1 } } do
		b:add("ball", Vector3.new(0.06, 0.06, 0.06), CFrame.new(spot[1], spot[2], spot[3]), s.accent, "detail")
	end
	b:add("wedge", Vector3.new(0.04, 0.22, 0.22), CFrame.new(0, 0.28, 0.05), color, "fin") -- aileron
	for _, side in { -1, 1 } do
		b:add("ball", Vector3.new(0.32, 0.04, 0.16), CFrame.new(side * 0.25, -0.1, -0.12) * CFrame.Angles(0, math.rad(side * -20), math.rad(side * -15)),
			color, "fin", { joint = Vector3.new(side * 0.15, -0.1, -0.12), axis = "Z", amp = 0.15 * side })
	end
	b:add("ball", Vector3.new(0.04, 0.5, 0.2), CFrame.new(0, 0.08, 0.66) * CFrame.Angles(math.rad(20), 0, 0), color, "fin",
		{ joint = Vector3.new(0, 0, 0.55), amp = 0.4 })
	b:add("ball", Vector3.new(0.22, 0.03, 0.05), CFrame.new(0, -0.06, -0.49), DARK, "detail") -- large bouche
	for _, side in { -1, 1 } do
		b:add("ball", Vector3.new(0.06, 0.06, 0.06), CFrame.new(side * 0.15, 0.03, -0.38), BLACK, "eye")
	end
end

function KINDS.serpent(b, s)
	local color = b.color
	-- corps en segments qui ondulent en vague
	-- (plus épais qu'avant, et bagué de la couleur d'accent : blanc sur blanc, le Léviathan ressemblait à une larve)
	local n = 6
	for i = 1, n do
		local t = (i - 1) / (n - 1)
		local r = 0.36 - t * 0.2
		local seg = b:add("ball", Vector3.new(r, r * 1.1, 0.26), CFrame.new(0, 0, -0.32 + t * 0.85), if i % 2 == 0 then color:Lerp(s.accent, if s.pearly then 0.65 else 0.35) else color,
			"skin", { joint = Vector3.new(0, 0, -0.32 + t * 0.85 - 0.25), axis = "Y", amp = 0.06 + t * 0.25, phase = -t * 2.5 })
		if s.pearly then
			seg.Reflectance = 0.25
		end
	end
	-- tête et museau
	b:add("ball", Vector3.new(0.34, 0.32, 0.34), CFrame.new(0, 0.03, -0.5), color, "skin")
	b:add("ball", Vector3.new(0.2, 0.16, 0.2), CFrame.new(0, -0.03, -0.64), color, "skin")
	if s.horns then -- cornes couchées vers l'arrière et barbillons
		for _, side in { -1, 1 } do
			b:add("ball", Vector3.new(0.06, 0.06, 0.26), CFrame.new(side * 0.1, 0.2, -0.42) * CFrame.Angles(math.rad(30), math.rad(side * 15), 0), s.accent, "detail")
			b:add("ball", Vector3.new(0.025, 0.025, 0.3), CFrame.new(side * 0.13, -0.08, -0.6) * CFrame.Angles(math.rad(-15), math.rad(side * 40), 0), s.accent,
				"fin", { joint = Vector3.new(side * 0.08, -0.06, -0.68), axis = "Y", amp = 0.25, phase = side })
		end
	end
	-- crête / nageoire dorsale continue
	for i = 1, 3 do
		b:add("ball", Vector3.new(0.03, 0.2, 0.25), CFrame.new(0, 0.18 - i * 0.02, -0.3 + i * 0.22), s.accent, "fin",
			{ joint = Vector3.new(0, 0.15, -0.3 + i * 0.22 - 0.15), axis = "Y", amp = 0.1 + i * 0.08, phase = -i * 0.8 })
	end
	if s.crest then -- longues nageoires flottantes de la sirène
		for _, side in { -1, 1 } do
			b:add("ball", Vector3.new(0.03, 0.12, 0.45), CFrame.new(side * 0.16, 0.12, -0.25) * CFrame.Angles(0, 0, math.rad(side * 40)),
				s.accent, "fin", { joint = Vector3.new(side * 0.12, 0.1, -0.45), axis = "Y", amp = 0.3, phase = side })
		end
	end
	tailFan(b, 0.55, 0.3, s.accent, s.horns)
	face(b, 0.14, 0.09, -0.56, 0.11)
end

---------------------------------------------------------------- API

-- Construit le rig d'une espèce (table de GameConfig.Fish) pour une longueur donnée.
function FishModel.build(species, length: number, name: string?)
	local spec = SPECS[species.id] or { kind = "fish", w = 0.38, h = 0.5 }
	local rig = Creatures.build(species.id, length)
	if not rig then
		local b = newBuilder(length, species.color)
		KINDS[spec.kind](b, spec)
		rig = b.rig
		rig.model = Instance.new("Model")
		for _, p in rig.parts do
			p.Parent = rig.model
		end
		rig.model.PrimaryPart = rig.parts[1]
	end
	rig.model.Name = name or species.id
	rig.kind = spec.kind

	-- Rareté visible : brillance dès Rare, aura lumineuse et nageoires lumineuses dès Légendaire.
	local rarity = GameConfig.RaritiesById[species.rarity]
	local order = if rarity then rarity.order else 1
	if order >= 3 then
		for _, p in rig.skin do
			p.Reflectance = math.max(p.Reflectance, 0.08)
		end
	end
	if order >= 5 and not rig.bones then -- sur un maillage, l'aura délave la texture
		local aura = Instance.new("PointLight")
		aura.Name = "Aura"
		aura.Color = rarity.color
		-- discrète : plusieurs poissons rares dans un même bassin brûlaient le sable en blanc
		aura.Range = length * 1.6
		aura.Brightness = if order >= 6 then 0.8 else 0.5
		aura.Shadows = false
		aura.Parent = rig.parts[1]
		for _, p in rig.fins do
			p.Material = Enum.Material.Neon
			p.Color = p.Color:Lerp(rarity.color, 0.5)
		end
	end
	return rig
end

-- Couleur de mutation (arc-en-ciel des Mythiques). La texture d'un maillage masque Color, et un script ne peut pas
-- créer de SurfaceAppearance : Highlight translucide. shortcut: un Highlight ne se voit pas dans un ViewportFrame,
-- passer à des textures par mutation le jour où une créature 3D en a une.
function FishModel.tint(rig, color: Color3)
	if rig.bones then
		local highlight = rig.model:FindFirstChildOfClass("Highlight")
		if not highlight then
			highlight = Instance.new("Highlight")
			highlight.FillTransparency = 0.55
			highlight.OutlineTransparency = 1
			highlight.DepthMode = Enum.HighlightDepthMode.Occluded
			highlight.Parent = rig.model
		end
		highlight.FillColor = color
		return
	end
	for _, part in rig.skin do
		part.Color = color
	end
end

-- Change la taille d'un rig déjà construit (factor : par rapport à sa taille actuelle).
function FishModel.rescale(rig, factor: number)
	rig.model:ScaleTo(rig.model:GetScale() * factor)
	for i, rest in rig.rest do
		rig.rest[i] = CFrame.new(rest.Position * factor) * rest.Rotation
	end
	for i, joint in rig.joints or {} do
		rig.joints[i] = joint * factor
	end
	for _, b in rig.bones or {} do
		for _, w in b.move do
			w.amp *= factor
		end
	end
	rig.length *= factor
end

-- Met le repère du poisson (près de la tête pour ceux en pièces) au milieu de son corps.
function FishModel.center(rig)
	FishModel.pose(rig, CFrame.identity, 0)
	local middle = rig.model:GetBoundingBox().Position
	for i, rest in rig.rest do
		rig.rest[i] = rest - middle
	end
	for i, joint in rig.joints or {} do
		rig.joints[i] = joint - middle
	end
end

-- Les méduses avancent dôme vers le haut ; les autres nez en avant.
function FishModel.upright(rig): boolean
	return rig.kind == "jelly" or rig.kind == "seahorse"
end

local AXES = {
	X = function(a)
		return CFrame.Angles(a, 0, 0)
	end,
	Y = function(a)
		return CFrame.Angles(0, a, 0)
	end,
	Z = function(a)
		return CFrame.Angles(0, 0, a)
	end,
}

-- Place le rig au repère root à l'instant t (secondes), avec ondulation. speed : vitesse de battement.
local cfBuffer = {}
function FishModel.pose(rig, root: CFrame, t: number, speed: number?)
	local w = (speed or 1) * 6
	table.clear(cfBuffer)
	for i, rest in rig.rest do
		local amp = rig.amps[i]
		if amp ~= 0 then
			local joint = rig.joints[i]
			local a = math.sin(t * w + rig.phases[i]) * amp
			cfBuffer[i] = root * CFrame.new(joint) * AXES[rig.axes[i]](a) * CFrame.new(-joint) * rest
		else
			cfBuffer[i] = root * rest
		end
	end
	if rig.model and rig.model:IsDescendantOf(workspace) then
		workspace:BulkMoveTo(rig.parts, cfBuffer, Enum.BulkMoveMode.FireCFrameChanged)
	else
		-- aperçu dans un ViewportFrame : BulkMoveTo ne vise que le Workspace
		for i, p in rig.parts do
			p.CFrame = cfBuffer[i]
		end
	end
	if rig.bones then
		Creatures.swim(rig, t)
	end
end

return FishModel
