-- Modèles 3D des 7 cannes (outil en main, socles de la boutique, aperçus dans l'interface).
-- Repère : la poignée est à l'origine, la canne monte le long de +Y jusqu'au bout (attachement « Tip »).
-- Chaque canne : poignée, talon, porte-moulinet et moulinet avec bobine, blank en 3 segments effilés, 6 anneaux
-- guides, un ornement propre et des pièces Neon avec PointLight.
-- Les animations (pulsation, couleurs qui changent, étoiles en orbite, bulles, braises) sont jouées côté client
-- par RodShowcase à partir des tags posés ici : RodPulse, RodAurora, RodOrbit.

local CollectionService = game:GetService("CollectionService")

local GameConfig = require(script.Parent.GameConfig)

local RodModel = {}

RodModel.Length = 7.4 -- de la poignée au bout
local TIP_Y = RodModel.Length
-- Hauteurs des articulations du blank (bas de chaque segment, puis le bout) : 5 segments égaux de la poignée au bout.
RodModel.Joints = { 1.2, 2.44, 3.68, 4.92, 6.16, TIP_Y }

local function c(r, g, b)
	return Color3.fromRGB(r, g, b)
end

local UP = CFrame.Angles(0, 0, math.rad(90)) -- un cylindre Roblox s'allonge sur X : on le dresse sur Y

local function newPart(model: Model, name: string, shape: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?)
	local p = Instance.new("Part")
	p.Name = name
	if shape == "cyl" then
		p.Shape = Enum.PartType.Cylinder
	elseif shape == "ball" then
		p.Shape = Enum.PartType.Ball
	end
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.Anchored = true
	p.CanCollide, p.CanQuery, p.CanTouch, p.Massless = false, false, false, true
	p.CastShadow = false
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.Parent = model
	return p
end

-- Cylindre debout de hauteur h et diamètre d, centré à la hauteur y.
local function cyl(model, name, y: number, h: number, d: number, color, material)
	return newPart(model, name, "cyl", Vector3.new(h, d, d), CFrame.new(0, y, 0) * UP, color, material)
end

local function glow(p: BasePart, color: Color3, range: number?, brightness: number?)
	p.Material = Enum.Material.Neon
	p.Color = color
	local light = Instance.new("PointLight")
	light.Color = color
	light.Range = range or 6
	light.Brightness = brightness or 1.5
	light.Shadows = false
	light.Parent = p
	return light
end

-- Hauteurs des anneaux guides le long du blank.
local GUIDES = { 2.6, 3.6, 4.5, 5.3, 6.1, 6.8 }

-- Diamètre du blank à la hauteur y (effilé de la poignée au bout).
local function blankWidth(y: number): number
	return 0.26 - 0.17 * math.clamp((y - 1) / (TIP_Y - 1), 0, 1)
end

-- Base commune : poignée, talon, moulinet, blank, anneaux. Renvoie les segments du blank.
local function base(model: Model, look)
	local handle = cyl(model, "Handle", 0, 1.8, 0.42, look.grip, look.gripMaterial or Enum.Material.Fabric)
	cyl(model, "Butt", -1.05, 0.3, 0.5, look.metal)
	cyl(model, "Seat", 1.05, 0.35, 0.34, look.metal, Enum.Material.Metal)
	-- moulinet sur le côté (+Z), bobine et manivelle
	local reelCf = CFrame.new(0, 0.75, 0.5)
	newPart(model, "ReelFoot", "block", Vector3.new(0.12, 0.5, 0.3), CFrame.new(0, 0.75, 0.3), look.metal, Enum.Material.Metal)
	newPart(model, "Reel", "cyl", Vector3.new(0.38, 0.75, 0.75), reelCf, look.reel or look.metal, Enum.Material.Metal)
	newPart(model, "Spool", "cyl", Vector3.new(0.42, 0.45, 0.45), reelCf, look.spool or c(240, 240, 240))
	newPart(model, "Crank", "block", Vector3.new(0.08, 0.5, 0.08), reelCf * CFrame.new(0.26, 0.2, 0), look.metal, Enum.Material.Metal)
	newPart(model, "Knob", "ball", Vector3.new(0.18, 0.18, 0.18), reelCf * CFrame.new(0.28, 0.45, 0), look.knob or c(30, 30, 35))
	-- blank : 5 segments effilés (articulés : le client les plie pendant le combat, voir RodModel.Joints)
	local segments = {}
	local stops = RodModel.Joints
	for i = 1, #stops - 1 do
		local y0, y1 = stops[i], stops[i + 1]
		segments[i] = cyl(model, "Blank" .. i, (y0 + y1) / 2, y1 - y0, blankWidth((y0 + y1) / 2), look.blank, look.blankMaterial)
		-- virole entre deux segments
		cyl(model, "Ferrule" .. i, y0, 0.14, blankWidth(y0) + 0.06, look.metal, Enum.Material.Metal)
	end
	-- anneaux guides côté moulinet (+Z) : pied + anneau
	for i, y in GUIDES do
		local size = 0.34 - i * 0.03
		newPart(model, "GuideFoot" .. i, "block", Vector3.new(0.05, 0.05, 0.22), CFrame.new(0, y, 0.14), look.metal, Enum.Material.Metal)
		newPart(model, "Guide" .. i, "cyl", Vector3.new(0.05, size, size), CFrame.new(0, y, 0.28 + size / 2) * CFrame.Angles(0, math.rad(90), 0),
			look.guide or look.metal, Enum.Material.Metal)
	end
	cyl(model, "TipTop", TIP_Y, 0.1, 0.12, look.metal, Enum.Material.Metal)
	-- bout de ligne et attachement pour le fil
	local tip = Instance.new("Attachment")
	tip.Name = "Tip"
	-- la poignée est un cylindre couché puis dressé (UP) : son repère propre a +X vers le haut,
	-- d'où la conversion depuis le repère du modèle, et le pivot ramené au repère du modèle (+Y = vers le bout)
	tip.CFrame = handle.CFrame:ToObjectSpace(CFrame.new(0, TIP_Y + 0.05, 0))
	tip.Parent = handle
	handle.PivotOffset = handle.CFrame:Inverse()
	return segments, handle
end

local function tag(inst: Instance, name: string)
	CollectionService:AddTag(inst, name)
end

-- Flotteur rouge et blanc (deux demi-sphères + antenne).
local function bobber(model, cf: CFrame, size: number)
	newPart(model, "BobberTop", "ball", Vector3.one * size, cf * CFrame.new(0, size * 0.12, 0), c(235, 45, 45))
	newPart(model, "BobberBottom", "ball", Vector3.new(size * 0.98, size * 0.8, size * 0.98), cf * CFrame.new(0, -size * 0.12, 0), c(250, 250, 250))
	newPart(model, "BobberStick", "cyl", Vector3.new(size * 0.6, 0.06, 0.06), cf * CFrame.new(0, size * 0.65, 0) * UP, c(250, 250, 250))
end

-- Coquillage en spirale : boules de plus en plus petites qui tournent autour d'un axe.
local function spiralShell(model, cf: CFrame, color: Color3, color2: Color3, scale: number)
	for i = 0, 9 do
		local a = i * 0.75
		local r = (0.36 - i * 0.03) * scale
		local p = newPart(model, "Shell", "ball", Vector3.one * math.max(r * 1.6, 0.1),
			cf * CFrame.new(math.cos(a) * r * 0.9, i * 0.09 * scale, math.sin(a) * r * 0.9), if i % 2 == 0 then color else color2)
		p.Material = Enum.Material.SmoothPlastic
	end
end

-- Étoile à 4 branches (deux losanges croisés) + cœur.
local function star4(model, name, cf: CFrame, size: number, color: Color3)
	local parts = {}
	for _, a in { 0, 90 } do
		table.insert(parts, newPart(model, name, "block", Vector3.new(size * 0.28, size, size * 0.1), cf * CFrame.Angles(0, 0, math.rad(a + 45)) , color))
	end
	table.insert(parts, newPart(model, name, "ball", Vector3.one * size * 0.42, cf, color))
	return parts
end

local BUILD = {}

function BUILD.Bamboo(model, rod)
	local look = { grip = c(190, 140, 80), gripMaterial = Enum.Material.Wood, metal = c(120, 120, 128), blank = rod.color, blankMaterial = Enum.Material.Wood,
		reel = c(150, 105, 60), spool = c(230, 220, 200) }
	base(model, look)
	-- nœuds du bambou
	for y = 1.6, TIP_Y - 0.4, 0.75 do
		cyl(model, "Node", y, 0.09, blankWidth(y) + 0.07, c(160, 130, 70), Enum.Material.Wood)
	end
	bobber(model, CFrame.new(0, -0.2, -0.45), 0.42)
	local light = Instance.new("PointLight")
	light.Color, light.Range, light.Brightness = c(255, 220, 150), 4, 0.6
	light.Parent = model.Handle
end

function BUILD.Willow(model, rod)
	local look = { grip = c(235, 215, 170), gripMaterial = Enum.Material.Wood, metal = c(200, 190, 150), blank = c(225, 200, 150),
		blankMaterial = Enum.Material.Wood, reel = c(110, 170, 90), spool = rod.color }
	base(model, look)
	-- feuilles le long du blank, qui pendent en se balançant
	local rng = Random.new(7)
	for i = 1, 9 do
		local y = 2 + i * 0.55
		local a = i * 2.3
		local leaf = newPart(model, "Leaf", "ball", Vector3.new(0.12, 0.55, 0.26),
			CFrame.new(math.cos(a) * 0.22, y, math.sin(a) * 0.22) * CFrame.Angles(0, -a, math.rad(30 + rng:NextNumber(0, 30))),
			rod.color:Lerp(c(40, 140, 60), rng:NextNumber(0, 0.5)), Enum.Material.Grass)
		tag(leaf, "RodPulse")
	end
	local gem = newPart(model, "Gem", "ball", Vector3.one * 0.28, CFrame.new(0, 1.05, -0.2), rod.color)
	glow(gem, rod.color, 5, 1)
end

function BUILD.Ocean(model, rod)
	local look = { grip = c(20, 70, 90), metal = c(200, 230, 235), blank = rod.color, blankMaterial = Enum.Material.Glass,
		reel = c(230, 240, 245), spool = rod.color2, guide = rod.color2 }
	local segments = base(model, look)
	for _, s in segments do
		s.Transparency = 0.15
		s.Reflectance = 0.2
	end
	-- coquillage Saint-Jacques au talon : côtes en éventail
	for k = -3, 3 do
		newPart(model, "ShellRib", "block", Vector3.new(0.18, 0.75, 0.1),
			CFrame.new(0, -1.35, -0.1) * CFrame.Angles(0, 0, math.rad(k * 20)) * CFrame.new(0, 0.32, 0),
			if k % 2 == 0 then c(255, 235, 230) else c(255, 190, 200))
	end
	-- branche de corail rose sur le blank
	for i = 0, 3 do
		newPart(model, "Coral", "cyl", Vector3.new(0.5, 0.08, 0.08), CFrame.new(0.15, 3 + i * 0.3, 0) * CFrame.Angles(0, 0, math.rad(60 + i * 15)) , c(255, 130, 170))
	end
	local orb = newPart(model, "Orb", "ball", Vector3.one * 0.3, CFrame.new(0, TIP_Y - 0.35, 0), rod.color)
	glow(orb, rod.color, 8, 2)
	tag(orb, "RodPulse")
	-- bulles qui s'échappent du blank
	local att = Instance.new("Attachment")
	att.Position = Vector3.new(0, 1.5, 0)
	att.Parent = segments[3]
	local bubbles = Instance.new("ParticleEmitter")
	bubbles.Name = "Bubbles"
	bubbles.Texture = GameConfig.texture("Bubble")
	bubbles.Color = ColorSequence.new(rod.color2)
	bubbles.LightEmission = 0.6
	bubbles.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.05), NumberSequenceKeypoint.new(1, 0.22) })
	bubbles.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 1) })
	bubbles.Lifetime = NumberRange.new(1, 1.8)
	bubbles.Speed = NumberRange.new(0.6, 1.2)
	bubbles.SpreadAngle = Vector2.new(25, 25)
	bubbles.Acceleration = Vector3.new(0, 0.8, 0)
	bubbles.Rate = 6
	bubbles.Parent = att
end

function BUILD.Neon(model, rod)
	local look = { grip = c(25, 15, 40), metal = c(70, 60, 90), blank = c(40, 20, 70), reel = c(40, 30, 60), spool = rod.color2, guide = rod.color2 }
	base(model, look)
	-- segments lumineux qui pulsent, alternés violet / cyan
	for i = 0, 7 do
		local y = 1.6 + i * 0.7
		local band = cyl(model, "NeonBand", y, 0.22, blankWidth(y) + 0.05, if i % 2 == 0 then rod.color else rod.color2)
		glow(band, band.Color, 4, 1)
		tag(band, "RodPulse")
		band:SetAttribute("Phase", i * 0.5)
	end
	spiralShell(model, CFrame.new(0, 2.1, -0.32), c(235, 225, 255), rod.color, 1)
	local tipOrb = newPart(model, "TipOrb", "ball", Vector3.one * 0.22, CFrame.new(0, TIP_Y, 0), rod.color2)
	glow(tipOrb, rod.color2, 8, 2)
end

function BUILD.Lava(model, rod)
	-- basalte brun-rouge (pas noir : la canne n'était qu'une silhouette) ; fissures et cœur en orange et jaune de lave
	local look = { grip = c(45, 30, 26), metal = c(80, 62, 54), blank = c(88, 46, 34), blankMaterial = Enum.Material.Basalt, reel = c(60, 40, 32),
		spool = rod.color2, guide = rod.color2 }
	local hot = c(255, 210, 70)
	base(model, look)
	-- fissures lumineuses en zigzag sur le blank
	for i = 0, 11 do
		local y = 1.4 + i * 0.5
		local side = if i % 2 == 0 then 1 else -1
		local crack = newPart(model, "Crack", "block", Vector3.new(0.05, 0.55, 0.05),
			CFrame.new(side * (blankWidth(y) / 2 + 0.005), y, 0) * CFrame.Angles(0, 0, math.rad(side * 25)),
			if i % 3 == 0 then hot else rod.color2)
		glow(crack, crack.Color, 3, 0.8)
		tag(crack, "RodPulse")
		crack:SetAttribute("Phase", i * 0.7)
	end
	local core = newPart(model, "Core", "ball", Vector3.one * 0.5, CFrame.new(0, 0.75, 0.5), rod.color2)
	glow(core, rod.color2, 5, 1) -- contre la main : plus fort, il teignait tout le personnage en orange
	tag(core, "RodPulse")
	-- braises qui tombent
	local att = Instance.new("Attachment")
	att.Position = Vector3.new(0, 3, 0)
	att.Parent = model.Handle
	local embers = Instance.new("ParticleEmitter")
	embers.Name = "Embers"
	embers.Texture = GameConfig.texture("Sparkle")
	embers.Color = ColorSequence.new(hot, rod.color2)
	embers.LightEmission = 1
	embers.Size = NumberSequence.new(0.18, 0)
	embers.Lifetime = NumberRange.new(0.8, 1.6)
	embers.Speed = NumberRange.new(0.2, 0.6)
	embers.Acceleration = Vector3.new(0, -4, 0)
	embers.SpreadAngle = Vector2.new(180, 180)
	embers.Rate = 10
	embers.Parent = att
end

function BUILD.Aurora(model, rod)
	local look = { grip = c(220, 240, 255), metal = c(200, 230, 255), blank = rod.color, blankMaterial = Enum.Material.Ice, reel = c(210, 240, 255),
		spool = rod.color2, guide = c(230, 250, 255) }
	local segments = base(model, look)
	for _, s in segments do
		tag(s, "RodAurora")
	end
	-- cristaux de glace autour de la poignée et en haut
	for i = 0, 5 do
		local a = i * math.pi / 3
		local crystal = newPart(model, "Crystal", "block", Vector3.new(0.14, 0.6, 0.14),
			CFrame.new(math.cos(a) * 0.3, 1.25, math.sin(a) * 0.3) * CFrame.Angles(math.cos(a) * 0.5, 0, math.sin(a) * 0.5) * CFrame.Angles(0, math.rad(45), 0),
			rod.color:Lerp(rod.color2, i / 5), Enum.Material.Glass)
		crystal.Transparency = 0.2
		tag(crystal, "RodAurora")
	end
	local crown = newPart(model, "Crown", "ball", Vector3.one * 0.3, CFrame.new(0, TIP_Y - 0.2, 0), rod.color)
	glow(crown, rod.color, 10, 2)
	tag(crown, "RodAurora")
end

function BUILD.Celestial(model, rod)
	local look = { grip = c(250, 245, 255), metal = rod.color2, blank = c(255, 245, 252), reel = c(255, 230, 245), spool = rod.color, guide = rod.color2 }
	base(model, look)
	-- rubans roses enroulés
	for i = 0, 10 do
		local y = 1.5 + i * 0.5
		local a = i * 1.1
		newPart(model, "Ribbon", "block", Vector3.new(0.06, 0.3, 0.12), CFrame.new(math.cos(a) * (blankWidth(y) / 2 + 0.03), y, math.sin(a) * (blankWidth(y) / 2 + 0.03))
			* CFrame.Angles(0, -a, math.rad(35)), rod.color)
	end
	-- ailes près de la poignée
	for _, side in { -1, 1 } do
		for k = 0, 2 do
			newPart(model, "Wing", "block", Vector3.new(0.06, 0.55 - k * 0.12, 0.16), CFrame.new(side * (0.25 + k * 0.12), 1.4 + k * 0.08, 0) * CFrame.Angles(0, 0, math.rad(side * (-40 - k * 15))),
				c(255, 255, 255))
		end
	end
	-- étoile dorée au bout
	for _, p in star4(model, "TipStar", CFrame.new(0, TIP_Y + 0.35, 0), 0.75, rod.color2) do
		p.Material = Enum.Material.Neon
		tag(p, "RodPulse")
	end
	local light = Instance.new("PointLight")
	light.Color, light.Range, light.Brightness = rod.color2, 8, 1.2
	light.Parent = model:FindFirstChild("TipStar")
	-- petites étoiles en orbite (animées par le client)
	for i = 1, 4 do
		local s = newPart(model, "OrbitStar", "ball", Vector3.one * 0.16, CFrame.new(0, 2 + i * 1.1, 0.6), if i % 2 == 0 then rod.color else rod.color2)
		s.Material = Enum.Material.Neon
		s:SetAttribute("OrbitY", 2 + i * 1.1)
		s:SetAttribute("Phase", i * 1.6)
		tag(s, "RodOrbit")
	end
end

-- Construit la canne rodId (pièces ancrées, poignée à l'origine du repère « at »).
function RodModel.build(rodId: string, at: CFrame?): Model
	local rod = GameConfig.RodsById[rodId] or GameConfig.Rods[1]
	local model = Instance.new("Model")
	model.Name = rod.id
	BUILD[rod.id](model, rod)
	-- cannes chères (Néon et au-delà) : aura visible de loin, plus forte à chaque palier — étincelles de la couleur de la canne
	-- qui montent le long du blank et lueur qui éclaire le joueur (la canne en main est construite par le serveur : tout le monde la voit)
	local tier = rod.order - 3
	local handle = model:FindFirstChild("Handle") :: BasePart?
	if tier > 0 and handle then
		local aura = Instance.new("Attachment")
		aura.Name = "Aura"
		aura.CFrame = handle.CFrame:ToObjectSpace(CFrame.new(0, TIP_Y * 0.6, 0))
		aura.Parent = handle
		local sparks = Instance.new("ParticleEmitter")
		sparks.Name = "AuraSparks"
		sparks.Texture = GameConfig.texture("Sparkle")
		sparks.Color = ColorSequence.new(rod.glow, rod.color2)
		sparks.LightEmission, sparks.LightInfluence = 1, 0
		sparks.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.3, 0.3 + tier * 0.1), NumberSequenceKeypoint.new(1, 0) })
		sparks.Lifetime = NumberRange.new(1.2, 2)
		sparks.Speed = NumberRange.new(0.5, 1.5)
		sparks.SpreadAngle = Vector2.new(180, 180)
		sparks.Acceleration = Vector3.new(0, 1.5, 0)
		sparks.Drag = 1
		sparks.Rate = 6 + tier * 5
		sparks.Parent = aura
		local light = Instance.new("PointLight")
		light.Name = "AuraLight"
		-- lueur douce : plus forte, elle teintait tout le personnage (Céleste : rose/orange vif)
		light.Color, light.Range, light.Brightness, light.Shadows = rod.glow, 6 + tier * 1.5, 0.5 + tier * 0.15, false
		light.Parent = aura
	end
	model.PrimaryPart = model:FindFirstChild("Handle")
	model:SetAttribute("Rod", rod.id)
	if at then
		model:PivotTo(at)
	end
	return model
end

-- Soude toutes les pièces à la poignée et les libère (pour un Tool tenu en main).
-- Weld (et non WeldConstraint) : son C0 se modifie, ce qui permet à RodModel.bend de plier le blank.
function RodModel.weld(model: Model)
	local handle = model.PrimaryPart
	for _, p in model:GetDescendants() do
		-- les étoiles en orbite restent ancrées : le client les place à chaque image
		if p:IsA("BasePart") and p ~= handle and not CollectionService:HasTag(p, "RodOrbit") then
			local weld = Instance.new("Weld")
			weld.Part0 = handle
			weld.Part1 = p
			weld.C0 = handle.CFrame:ToObjectSpace(p.CFrame)
			weld.Parent = p
		end
	end
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") and not CollectionService:HasTag(p, "RodOrbit") then
			p.Anchored = false
		end
	end
end

-- Plie une canne soudée (côté client, pendant le combat) : amount 0 = droite, 1 = pliée au maximum vers -Z du repère de la canne,
-- qui, canne en main, est le côté de l'eau (vérifié en jeu). Chaque articulation de RodModel.Joints tourne un peu plus que la précédente : le bout plie le plus.
-- Chaque pièce suit l'articulation la plus haute sous son centre (anneaux, ornements et bout de ligne compris).
local BEND = { 0.06, 0.12, 0.2, 0.3, 0.42 } -- radians par articulation à amount = 1 (≈ 63° au bout)
-- Pas de table faible : la clé Instance y est ramassée alors que la pièce existe encore, le repos est alors relu
-- sur une canne déjà pliée et les plis s'empilent d'une prise à l'autre. On vide l'entrée à la destruction.
local bendState = {}
function RodModel.bend(handle: BasePart, amount: number)
	local joints = RodModel.Joints
	local toRod = handle.PivotOffset -- repère de la poignée -> repère de la canne (+Y vers le bout)
	local state = bendState[handle]
	if not state then
		state = { welds = {}, tip = nil }
		for _, weld in handle.Parent:GetDescendants() do
			if weld:IsA("Weld") and weld.Part0 == handle then
				local rest = toRod:Inverse() * weld.C0
				local k = 1
				for j = 1, #joints - 1 do
					if rest.Y > joints[j] then
						k = j + 1
					end
				end
				state.welds[weld] = { rest = rest, k = k }
			end
		end
		local tip = handle:FindFirstChild("Tip")
		if tip then
			state.tip = { att = tip, rest = toRod:Inverse() * tip.CFrame, k = #joints }
		end
		bendState[handle] = state
		handle.Destroying:Once(function()
			bendState[handle] = nil
		end)
	end
	local chain = { CFrame.identity }
	for j = 1, #joints - 1 do
		local y = joints[j]
		chain[j + 1] = chain[j] * CFrame.new(0, y, 0) * CFrame.Angles(-amount * BEND[j], 0, 0) * CFrame.new(0, -y, 0)
	end
	for weld, s in state.welds do
		weld.C0 = toRod * chain[s.k] * s.rest
	end
	if state.tip then
		state.tip.att.CFrame = toRod * chain[state.tip.k] * state.tip.rest
	end
end

return RodModel
