-- Petits éléments de décor réutilisables (palmiers, lampadaires, étals, barrières...) pour la carte et les parcelles.
-- Tout est en pièces simples, style cartoon : couleurs vives, formes arrondies, détails (anneaux, ferrures, planches).
-- Aperçu 3D sans Roblox : tools/preview (même géométrie, à garder en phase).

local CollectionService = game:GetService("CollectionService")

local Props = {}

-- Tags lus par le client (World.luau) : « Lantern » = vitre qui s'allume la nuit, « NightLight » = lumière nocturne.
function Props.nightLight(lantern: BasePart, light: Light)
	CollectionService:AddTag(lantern, "Lantern")
	CollectionService:AddTag(light, "NightLight")
	light:SetAttribute("NightBrightness", light.Brightness)
end

Props.Colors = {
	wood = Color3.fromRGB(160, 110, 70),
	lightWood = Color3.fromRGB(222, 188, 140),
	darkWood = Color3.fromRGB(105, 72, 48),
	white = Color3.fromRGB(250, 247, 238),
	sand = Color3.fromRGB(240, 222, 170),
	stone = Color3.fromRGB(232, 226, 212),
	rock = Color3.fromRGB(128, 124, 116),
	coral = Color3.fromRGB(255, 118, 98),
	pink = Color3.fromRGB(255, 170, 195),
	turquoise = Color3.fromRGB(64, 202, 205),
	sea = Color3.fromRGB(40, 150, 200),
	navy = Color3.fromRGB(38, 64, 110),
	gold = Color3.fromRGB(246, 202, 84),
	pearl = Color3.fromRGB(248, 238, 244),
	leaf = Color3.fromRGB(82, 178, 88),
	darkLeaf = Color3.fromRGB(48, 138, 72),
	trunk = Color3.fromRGB(150, 112, 74),
}
local C = Props.Colors

function Props.part(props, className: string?)
	local p = Instance.new(className or "Part")
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Material = Enum.Material.SmoothPlastic
	for k, v in props do
		p[k] = v
	end
	return p
end
local part = Props.part

-- Cylindre debout (l'axe d'un Part cylindre est X : on le fait pivoter).
function Props.cylinder(name: string, cf: CFrame, height: number, diameter: number, color: Color3, parent: Instance, extra)
	local p = part({
		Name = name, Shape = Enum.PartType.Cylinder, Size = Vector3.new(height, diameter, diameter),
		CFrame = cf * CFrame.Angles(0, 0, math.rad(90)), Color = color, Parent = parent,
	})
	for k, v in extra or {} do
		p[k] = v
	end
	return p
end
local cylinder = Props.cylinder

-- Boule ; si la taille n'est pas uniforme, ellipsoïde (bloc + SpecialMesh sphère : une Part boule reste ronde).
function Props.ball(name: string, cf: CFrame, size: Vector3, color: Color3, parent: Instance, extra)
	local uniform = size.X == size.Y and size.Y == size.Z
	local p = part({ Name = name, Shape = if uniform then Enum.PartType.Ball else Enum.PartType.Block, Size = size, CFrame = cf,
		Color = color, Parent = parent })
	if not uniform then
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = p
	end
	for k, v in extra or {} do
		p[k] = v
	end
	return p
end
local ball = Props.ball

function Props.folder(name: string, parent: Instance)
	local f = Instance.new("Folder")
	f.Name = name
	f.Parent = parent
	return f
end

function Props.model(name: string, parent: Instance)
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = parent
	return m
end

function Props.light(adornee: BasePart, color: Color3, range: number, brightness: number)
	local light = Instance.new("PointLight")
	light.Color = color
	light.Range = range
	light.Brightness = brightness
	light.Shadows = false
	light.Parent = adornee
	return light
end

-- Texte flottant au-dessus d'un élément. Taille mixte (studs + pixels) : il rapetisse avec la distance comme
-- l'objet qu'il nomme, au lieu de garder 300 pixels et de recouvrir les étals voisins. Part en pixels réduite
-- et portée raccourcie (×0,7) : plus de textes énormes au loin ni coupés par les bords de l'écran.
function Props.label(adornee: BasePart, text: string, height: number, maxDistance: number?)
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.new(3.5, 50, 0.6, 9)
	gui.StudsOffsetWorldSpace = Vector3.new(0, height, 0)
	gui.MaxDistance = math.floor((maxDistance or 100) * 0.7)
	gui.LightInfluence = 0
	gui.Adornee = adornee
	local text_ = Instance.new("TextLabel")
	text_.Size = UDim2.fromScale(1, 1)
	text_.BackgroundTransparency = 1
	text_.Font = Enum.Font.FredokaOne
	text_.TextScaled = true
	text_.TextColor3 = Color3.new(1, 1, 1)
	text_.TextStrokeTransparency = 0.3
	text_.Text = text
	text_.Parent = gui
	gui.Parent = adornee
	return gui
end

-- Panneau de lieu : pastille sombre, icône et nom. Taille fixe à l'écran : gardée petite (sinon coupée par les
-- bords quand on est tout près, ni caché derrière la barre de boutons) et visible jusqu'à 170 studs
-- (les lieux voisins, sans empiler ceux de l'horizon).
function Props.marker(adornee: BasePart, icon: string, title: string, height: number)
	local gui = Instance.new("BillboardGui")
	gui.Name = "ZoneMarker"
	gui.Size = UDim2.fromOffset(132, 28)
	gui.StudsOffsetWorldSpace = Vector3.new(0, height, 0)
	gui.MaxDistance = 170
	gui.LightInfluence = 0
	gui.Adornee = adornee
	local frame = Instance.new("Frame")
	frame.Size = UDim2.fromScale(1, 1)
	frame.BackgroundColor3 = Color3.fromRGB(18, 52, 86)
	frame.BackgroundTransparency = 0.2
	frame.Parent = gui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = frame
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.new(1, 1, 1)
	stroke.Thickness = 2
	stroke.Transparency = 0.3
	stroke.Parent = frame
	local text = Instance.new("TextLabel")
	text.Size = UDim2.new(1, -20, 1, -10)
	text.Position = UDim2.fromOffset(10, 5)
	text.BackgroundTransparency = 1
	text.Font = Enum.Font.FredokaOne
	text.TextScaled = true
	text.TextColor3 = Color3.new(1, 1, 1)
	text.Text = icon .. " " .. title
	text.Parent = frame
	gui.Parent = adornee
	return gui
end

-- Texte peint sur une face (panneaux, enseignes).
function Props.sign(surfacePart: BasePart, text: string, face: Enum.NormalId?, color: Color3?)
	local gui = Instance.new("SurfaceGui")
	gui.Face = face or Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 30
	gui.LightInfluence = 0.3
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.TextColor3 = color or C.white
	label.Text = text
	label.Parent = gui
	gui.Parent = surfacePart
	return gui
end

-- Prompt « E » sur un élément : le client écoute son nom (ShopPrompt, WheelPrompt...).
function Props.prompt(parent: Instance, name: string, action: string, object: string, distance: number?)
	local p = Instance.new("ProximityPrompt")
	p.Name = name
	p.ActionText = action
	p.ObjectText = object
	p.MaxActivationDistance = distance or 12
	p.RequiresLineOfSight = false
	p.Parent = parent
	return p
end

-- PNJ : jambes, corps (PrimaryPart « Body »), bras, tête avec yeux, chapeau optionnel. L'avant regarde -Z.
function Props.npc(name: string, cf: CFrame, color: Color3, parent: Instance, hatColor: Color3?)
	local model = Instance.new("Model")
	model.Name = "NPC_" .. name:gsub("%s", "")
	local skin = Color3.fromRGB(255, 218, 178)
	for _, x in { -0.5, 0.5 } do
		part({ Name = "Leg", Size = Vector3.new(0.9, 2, 0.9), CFrame = cf * CFrame.new(x, 1, 0), Color = C.navy, Parent = model })
		part({ Name = "Arm", Size = Vector3.new(0.7, 2.2, 0.7), CFrame = cf * CFrame.new(x * 2.8, 3.1, 0), Color = color, Parent = model })
	end
	local body = part({ Name = "Body", Size = Vector3.new(2, 2.4, 1.2), CFrame = cf * CFrame.new(0, 3.2, 0), Color = color, Parent = model })
	ball("Head", cf * CFrame.new(0, 5.3, 0), Vector3.new(1.9, 1.9, 1.9), skin, model)
	for _, x in { -0.35, 0.35 } do
		ball("Eye", cf * CFrame.new(x, 5.45, -0.85), Vector3.new(0.3, 0.4, 0.2), Color3.fromRGB(30, 30, 40), model, { CanCollide = false })
	end
	if hatColor then
		cylinder("HatBrim", cf * CFrame.new(0, 6.1, 0), 0.25, 2.8, hatColor, model)
		cylinder("Hat", cf * CFrame.new(0, 6.6, 0), 1, 1.9, hatColor, model)
	end
	model.PrimaryPart = body
	Props.label(body, name, 5, 60)
	model.Parent = parent
	return model
end

-- Palmier courbé : tronc en segments cerclés, couronne de palmes en arc qui retombent, noix de coco.
function Props.palm(cf: CFrame, height: number, parent: Instance, rng: Random)
	local model = Props.model("Palm", parent)
	local lean = math.rad(rng:NextNumber(10, 24)) / 6
	local segment = height / 6
	-- chaque tronçon déborde de 0,2 sous sa base (jointure) : on monte d'autant pour que le pied ne s'enfonce pas
	local c = cf * CFrame.new(0, 0.2, 0) * CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0)
	for i = 1, 6 do
		c *= CFrame.Angles(lean, 0, 0)
		local width = 2.4 - i * 0.18
		cylinder("Trunk", c * CFrame.new(0, segment / 2, 0), segment + 0.4, width,
			if i % 2 == 0 then C.trunk else C.trunk:Lerp(C.darkWood, 0.25), model, { Material = Enum.Material.Wood })
		if i % 2 == 1 then
			cylinder("TrunkRing", c * CFrame.new(0, segment * 0.08, 0), 0.35, width + 0.25, C.darkWood, model, { Material = Enum.Material.Wood })
		end
		c *= CFrame.new(0, segment, 0)
	end
	local crown = CFrame.new(c.Position) * CFrame.Angles(0, rng:NextNumber(0, math.pi), 0)
	ball("Crown", crown, Vector3.new(2.2, 1.4, 2.2), C.darkLeaf, model, { CanCollide = false })
	-- tirages des palmes dans un générateur dérivé, en consommant autant de tirages que l'ancienne version (16) :
	-- la suite du décor aléatoire de la carte ne se décale pas
	local fr = Random.new(rng:NextInteger(1, 2 ^ 30))
	for _ = 1, 15 do
		rng:NextNumber()
	end
	-- palmes : 7 grandes qui s'arquent puis retombent (3 tronçons, le dernier en pointe), 2 jeunes palmes dressées.
	-- Chaque tronçon est replié en V le long de la nervure (inclinaison latérale alternée) pour casser l'effet planche.
	for k = 1, 7 do
		local color = (if k % 2 == 0 then C.leaf else C.darkLeaf):Lerp(C.gold, fr:NextNumber(0, 0.12))
		local f = crown * CFrame.Angles(0, k * math.pi * 2 / 7 + fr:NextNumber(-0.2, 0.2), 0)
			* CFrame.Angles(math.rad(fr:NextNumber(14, 26)), 0, 0)
		for j, seg in { { 4.2, 2.4 }, { 4.2, 2.1 }, { 3.4, 1.4 } } do
			f *= CFrame.Angles(math.rad(-13 * j), 0, 0)
			local tipCf = f * CFrame.new(0, 0, -seg[1] / 2) * CFrame.Angles(0, 0, math.rad(if j % 2 == 0 then 12 else -12))
			if j == 3 then
				-- pointe : coin couché (le bord épais côté tige, la pointe vers l'extérieur)
				part({ Name = "Leaf", Size = Vector3.new(0.25, seg[2], seg[1]), CanCollide = false, Color = color:Lerp(C.gold, 0.1),
					CFrame = tipCf * CFrame.Angles(0, 0, math.rad(90)), Parent = model }, "WedgePart")
			else
				part({ Name = "Leaf", Size = Vector3.new(seg[2], 0.25, seg[1]), CanCollide = false, Color = color,
					CFrame = tipCf, Parent = model })
			end
			f *= CFrame.new(0, 0, -seg[1] + 0.15)
		end
	end
	for k = 1, 2 do
		local f = crown * CFrame.Angles(0, k * math.pi + 0.6, 0) * CFrame.Angles(math.rad(62), 0, 0)
		part({ Name = "Leaf", Size = Vector3.new(1.2, 0.25, 3.2), CanCollide = false, Color = C.leaf:Lerp(C.gold, 0.2),
			CFrame = f * CFrame.new(0, 0, -1.6), Parent = model })
	end
	for k = 1, 3 do
		local a = k * math.pi * 2 / 3
		ball("Coconut", crown * CFrame.new(math.cos(a) * 0.9, -0.9, math.sin(a) * 0.9), Vector3.new(1.2, 1.2, 1.2), C.darkWood, model)
	end
	return model
end

-- Arbre rond (feuillu) : tronc, deux branches, feuillage en grappe de boules (trois verts).
function Props.tree(cf: CFrame, size: number, parent: Instance, rng: Random)
	local model = Props.model("Tree", parent)
	cylinder("Trunk", cf * CFrame.new(0, size * 0.5, 0), size, size * 0.18, C.trunk, model, { Material = Enum.Material.Wood })
	for _, side in { -1, 1 } do
		part({ Name = "Branch", Size = Vector3.new(size * 0.09, size * 0.45, size * 0.09), Color = C.trunk, Material = Enum.Material.Wood,
			CFrame = cf * CFrame.new(side * size * 0.12, size * 0.75, 0) * CFrame.Angles(0, 0, math.rad(-side * 40)), Parent = model })
	end
	local greens = { C.leaf, C.darkLeaf, C.leaf:Lerp(C.gold, 0.15) }
	for k = 1, 6 do
		local s = size * rng:NextNumber(0.5, 0.75)
		local a = k * math.pi / 3 + rng:NextNumber(-0.3, 0.3)
		local r = if k == 6 then 0 else size * 0.28
		ball("Foliage", cf * CFrame.new(math.cos(a) * r, size * (if k == 6 then 1.35 else 1.0) + rng:NextNumber(-0.1, 0.1) * size, math.sin(a) * r),
			Vector3.new(s, s * 0.85, s), greens[k % 3 + 1], model, { CanCollide = false })
	end
	return model
end

-- groundAt (facultatif) : hauteur du sol sous un point, pour poser chaque boule sur une pente.
function Props.bush(cf: CFrame, size: number, parent: Instance, rng: Random, color: Color3?, groundAt: ((Vector3) -> number)?)
	local model = Props.model("Bush", parent)
	local function base(dx: number, dz: number): CFrame
		local at = cf * CFrame.new(dx, 0, dz)
		return if groundAt then CFrame.new(at.X, groundAt(at.Position), at.Z) * at.Rotation else at
	end
	for _ = 1, 3 do
		local s = size * rng:NextNumber(0.6, 1)
		local dx, dz = rng:NextNumber(-0.4, 0.4) * size, rng:NextNumber(-0.4, 0.4) * size
		-- boule de hauteur 0,8 s posée sur le sol (centre à 0,4 s)
		ball("Leaves", base(dx, dz) * CFrame.new(0, s * 0.4, 0),
			Vector3.new(s, s * 0.8, s), color or (if rng:NextNumber() < 0.5 then C.leaf else C.darkLeaf), model)
	end
	-- quelques fleurs posées dessus
	if rng:NextNumber() < 0.5 then
		local flower = ({ C.pink, C.gold, C.coral, C.white })[rng:NextInteger(1, 4)]
		for _ = 1, 3 do
			local dx, dz = rng:NextNumber(-0.4, 0.4) * size, rng:NextNumber(-0.4, 0.4) * size
			ball("Flower", base(dx, dz) * CFrame.new(0, size * 0.7, 0),
				Vector3.new(0.8, 0.8, 0.8), flower, model, { CanCollide = false })
		end
	end
	return model
end

function Props.rock(cf: CFrame, size: number, parent: Instance, rng: Random)
	local model = Props.model("Rock", parent)
	-- gros galet arrondi, un moyen, deux petits ; teintes de gris chaud
	for k, scale in { 1, 0.65, 0.3, 0.25 } do
		local s = size * scale * rng:NextNumber(0.85, 1)
		local spread = if k == 1 then 0 else size * 0.55
		local a = rng:NextNumber(0, math.pi * 2)
		-- galet de hauteur 0,7 s un peu penché : centre à 0,38 s pour qu'il repose sur le sol sans s'y enfoncer
		ball("Stone", cf * CFrame.new(math.cos(a) * spread, s * 0.38, math.sin(a) * spread)
			* CFrame.Angles(rng:NextNumber(-0.3, 0.3), rng:NextNumber(0, math.pi), rng:NextNumber(-0.3, 0.3)),
			Vector3.new(s, s * 0.7, s * 0.9), C.rock:Lerp(Color3.fromRGB(176, 166, 146), rng:NextNumber()), model,
			{ Material = Enum.Material.Rock })
	end
	return model
end

function Props.flowers(cf: CFrame, parent: Instance, rng: Random)
	local model = Props.model("Flowers", parent)
	local color = ({ C.pink, C.gold, C.coral, C.white, Color3.fromRGB(170, 120, 255) })[rng:NextInteger(1, 5)]
	for _ = 1, 5 do
		local p = cf * CFrame.new(rng:NextNumber(-2, 2), 0, rng:NextNumber(-2, 2))
		part({ Name = "Stem", Size = Vector3.new(0.2, 1.2, 0.2), CFrame = p * CFrame.new(0, 0.6, 0), Color = C.darkLeaf,
			CanCollide = false, Parent = model })
		ball("Petals", p * CFrame.new(0, 1.3, 0), Vector3.new(0.9, 0.6, 0.9), color, model, { CanCollide = false })
	end
	return model
end

-- Lampadaire de port : socle, fût cerclé, lanterne vitrée à montants, chapeau et pointe dorée. Allumé en permanence.
function Props.lamp(cf: CFrame, parent: Instance)
	local model = Props.model("Lamp", parent)
	cylinder("Base", cf * CFrame.new(0, 0.3, 0), 0.6, 2.4, C.navy, model)
	cylinder("Base", cf * CFrame.new(0, 0.9, 0), 0.6, 1.6, C.navy, model)
	cylinder("Pole", cf * CFrame.new(0, 5, 0), 8.4, 0.6, C.navy, model)
	for _, y in { 2, 6.5, 8.6 } do
		cylinder("PoleRing", cf * CFrame.new(0, y, 0), 0.3, 0.95, C.gold, model, { Material = Enum.Material.Metal })
	end
	part({ Name = "LanternFloor", Size = Vector3.new(1.8, 0.3, 1.8), Color = C.navy, CFrame = cf * CFrame.new(0, 9.25, 0), Parent = model })
	local lantern = part({ Name = "Lantern", Size = Vector3.new(1.2, 1.6, 1.2), Material = Enum.Material.Neon,
		Color = Color3.fromRGB(255, 222, 150), CFrame = cf * CFrame.new(0, 10.2, 0), Parent = model })
	for _, x in { -0.75, 0.75 } do
		for _, z in { -0.75, 0.75 } do
			part({ Name = "LanternPost", Size = Vector3.new(0.2, 1.8, 0.2), Color = C.navy, CFrame = cf * CFrame.new(x, 10.2, z), Parent = model })
		end
	end
	part({ Name = "Cap", Size = Vector3.new(2.2, 0.35, 2.2), Color = C.navy, CFrame = cf * CFrame.new(0, 11.2, 0), Parent = model })
	part({ Name = "Cap", Size = Vector3.new(1.4, 0.4, 1.4), Color = C.navy, CFrame = cf * CFrame.new(0, 11.55, 0), Parent = model })
	ball("Finial", cf * CFrame.new(0, 12, 0), Vector3.new(0.6, 0.6, 0.6), C.gold, model, { Material = Enum.Material.Metal })
	Props.nightLight(lantern, Props.light(lantern, Color3.fromRGB(255, 210, 150), 20, 1.2))
	return model
end

-- Auvent rayé incliné (largeur le long de X, profondeur le long de Z) ; tilt = pente en degrés, l'avant (-Z) plus bas.
function Props.awning(cf: CFrame, width: number, depth: number, colorA: Color3, colorB: Color3, parent: Instance, tilt: number?)
	local slope = math.rad(tilt or 14)
	local count = math.max(2, math.floor(width / 2.2))
	local stripe = width / count
	for k = 0, count - 1 do
		part({ Name = "Awning", Size = Vector3.new(stripe, 0.3, depth), Color = if k % 2 == 0 then colorA else colorB,
			CFrame = cf * CFrame.new(-width / 2 + stripe * (k + 0.5), 0, 0) * CFrame.Angles(-slope, 0, 0), Parent = parent })
	end
	-- petits festons sur l'avant
	for k = 0, count - 1 do
		ball("Scallop", cf * CFrame.new(-width / 2 + stripe * (k + 0.5), -depth / 2 * math.sin(slope) - 0.2, -depth / 2 * math.cos(slope)),
			Vector3.new(stripe * 0.9, 0.8, 0.3), if k % 2 == 0 then colorA else colorB, parent, { CanCollide = false })
	end
end

-- Étal de marché : comptoir nommé (porte les prompts), poteaux et auvent rayé. L'avant regarde -Z.
function Props.stall(cf: CFrame, counterName: string, colorA: Color3, colorB: Color3, parent: Instance, width: number?)
	local w = width or 8
	local counter = part({ Name = counterName, Size = Vector3.new(w, 3.5, 3), Color = C.lightWood, Material = Enum.Material.WoodPlanks,
		CFrame = cf * CFrame.new(0, 1.75, 0), Parent = parent })
	part({ Name = "CounterTop", Size = Vector3.new(w + 0.6, 0.4, 3.6), Color = C.wood, CFrame = cf * CFrame.new(0, 3.7, 0), Parent = parent })
	for _, x in { -w / 2, w / 2 } do
		part({ Name = "Post", Size = Vector3.new(0.6, 8, 0.6), Color = C.white, CFrame = cf * CFrame.new(x, 4, 1.5), Parent = parent })
	end
	Props.awning(cf * CFrame.new(0, 8.2, 0), w + 1.5, 5, colorA, colorB, parent)
	return counter
end

-- Barrière à piquets blancs entre deux points au sol.
function Props.fence(from: Vector3, to: Vector3, parent: Instance, color: Color3?)
	local length = (to - from).Magnitude
	if length < 1 then
		return
	end
	local base = CFrame.lookAt(from, to)
	local tint = color or C.white
	for _, y in { 1.2, 2.6 } do
		part({ Name = "Rail", Size = Vector3.new(0.3, 0.4, length), Color = tint, CFrame = base * CFrame.new(0, y, -length / 2), Parent = parent })
	end
	for k = 0, math.floor(length / 2.5) do
		part({ Name = "Picket", Size = Vector3.new(0.5, 3.4, 0.5), Color = tint, CFrame = base * CFrame.new(0, 1.7, -math.min(k * 2.5, length)), Parent = parent })
	end
end

function Props.bench(cf: CFrame, parent: Instance)
	local model = Props.model("Bench", parent)
	-- assise et dossier en lattes, pieds et accoudoirs en fer
	for k, z in { -0.65, 0, 0.65 } do
		part({ Name = "Seat", Size = Vector3.new(6, 0.3, 0.55), Color = if k == 2 then C.wood else C.wood:Lerp(C.lightWood, 0.2),
			Material = Enum.Material.WoodPlanks, CFrame = cf * CFrame.new(0, 1.65, z), Parent = model })
	end
	for k, y in { 2.4, 3.2 } do
		part({ Name = "Back", Size = Vector3.new(6, 0.55, 0.25), Color = if k == 1 then C.wood else C.wood:Lerp(C.lightWood, 0.2),
			Material = Enum.Material.WoodPlanks, CFrame = cf * CFrame.new(0, y, 1.0 + (y - 2.4) * 0.18) * CFrame.Angles(math.rad(-12), 0, 0), Parent = model })
	end
	for _, x in { -2.6, 2.6 } do
		part({ Name = "Leg", Size = Vector3.new(0.3, 1.5, 0.3), Color = C.navy, CFrame = cf * CFrame.new(x, 0.75, -0.7), Parent = model })
		part({ Name = "Leg", Size = Vector3.new(0.3, 3.5, 0.3), Color = C.navy, CFrame = cf * CFrame.new(x, 1.75, 0.95) * CFrame.Angles(math.rad(-8), 0, 0), Parent = model })
		part({ Name = "Armrest", Size = Vector3.new(0.35, 0.3, 2), Color = C.navy, CFrame = cf * CFrame.new(x, 2.5, 0.1), Parent = model })
		part({ Name = "Leg", Size = Vector3.new(0.3, 0.9, 0.3), Color = C.navy, CFrame = cf * CFrame.new(x, 2.05, -0.75), Parent = model })
	end
	return model
end

function Props.crate(cf: CFrame, size: number, parent: Instance)
	local box = part({ Name = "Crate", Size = Vector3.new(size, size, size), Color = C.lightWood, Material = Enum.Material.WoodPlanks,
		CFrame = cf * CFrame.new(0, size / 2, 0), Parent = parent })
	-- cadre sombre sur les 12 arêtes
	local e, h = size * 0.14, size / 2 - size * 0.06
	for _, a in { -1, 1 } do
		for _, b in { -1, 1 } do
			part({ Name = "Band", Size = Vector3.new(e, size + 0.05, e), Color = C.darkWood, CFrame = box.CFrame * CFrame.new(a * h, 0, b * h), Parent = parent })
			part({ Name = "Band", Size = Vector3.new(size + 0.05, e, e), Color = C.darkWood, CFrame = box.CFrame * CFrame.new(0, a * h, b * h), Parent = parent })
			part({ Name = "Band", Size = Vector3.new(e, e, size + 0.05), Color = C.darkWood, CFrame = box.CFrame * CFrame.new(a * h, b * h, 0), Parent = parent })
		end
	end
	-- planche en diagonale sur deux faces
	for _, z in { -1, 1 } do
		part({ Name = "Brace", Size = Vector3.new(size * 1.2, e * 0.9, 0.1), Color = C.wood, CFrame = box.CFrame * CFrame.new(0, 0, z * (size / 2 + 0.05)) * CFrame.Angles(0, 0, math.rad(45)),
			Parent = parent })
	end
	return box
end

function Props.barrel(cf: CFrame, parent: Instance)
	-- ventre bombé : trois tronçons, plus large au milieu ; cercles métalliques et couvercle clair
	cylinder("Barrel", cf * CFrame.new(0, 0.55, 0), 1.1, 2.3, C.wood, parent, { Material = Enum.Material.Wood })
	cylinder("Barrel", cf * CFrame.new(0, 1.6, 0), 1.1, 2.6, C.wood, parent, { Material = Enum.Material.Wood })
	cylinder("Barrel", cf * CFrame.new(0, 2.65, 0), 1.1, 2.3, C.wood, parent, { Material = Enum.Material.Wood })
	for _, ring in { { 0.35, 2.4 }, { 1.2, 2.7 }, { 2, 2.7 }, { 2.85, 2.4 } } do
		cylinder("Hoop", cf * CFrame.new(0, ring[1], 0), 0.22, ring[2], C.navy, parent, { Material = Enum.Material.Metal })
	end
	cylinder("Lid", cf * CFrame.new(0, 3.22, 0), 0.06, 2.1, C.lightWood, parent, { Material = Enum.Material.WoodPlanks })
end

-- Barque posée sur l'eau (ou le sable). L'avant regarde -Z.
function Props.boat(cf: CFrame, color: Color3, parent: Instance)
	-- Barque en bois creuse : fond, flancs évasés avec bande blanche et plat-bord, proue effilée, tableau arrière,
	-- deux bancs et deux rames posées dedans. 19 pièces.
	local model = Props.model("Boat", parent)
	local planks = Enum.Material.WoodPlanks
	part({ Name = "Hull", Size = Vector3.new(3.2, 0.4, 10), Color = color, Material = planks, CFrame = cf * CFrame.new(0, 0.2, 1), Parent = model })
	part({ Name = "Floor", Size = Vector3.new(3, 0.15, 9.6), Color = C.lightWood, Material = planks, CFrame = cf * CFrame.new(0, 0.45, 1),
		Parent = model })
	for _, s in { -1, 1 } do
		local side = cf * CFrame.new(s * 1.9, 1.1, 1) * CFrame.Angles(0, 0, math.rad(-s * 15))
		part({ Name = "Side", Size = Vector3.new(0.35, 2, 10), Color = color, Material = planks, CFrame = side, Parent = model })
		part({ Name = "Stripe", Size = Vector3.new(0.4, 0.35, 10.02), Color = C.white, CFrame = side * CFrame.new(s * 0.03, 0.5, 0), Parent = model })
		part({ Name = "Gunwale", Size = Vector3.new(0.55, 0.25, 10.1), Color = C.darkWood, Material = Enum.Material.Wood,
			CFrame = side * CFrame.new(0, 1.05, 0), Parent = model })
		-- proue : flanc oblique jusqu'à l'étrave
		local from, to = (cf * CFrame.new(s * 2.05, 1.2, -4)).Position, (cf * CFrame.new(0, 1.35, -6.7)).Position
		local bow = CFrame.lookAt((from + to) / 2, to)
		part({ Name = "Bow", Size = Vector3.new(0.35, 2.2, (to - from).Magnitude + 0.3), Color = color, Material = planks,
			CFrame = bow, Parent = model })
		part({ Name = "Gunwale", Size = Vector3.new(0.5, 0.25, (to - from).Magnitude + 0.3), Color = C.darkWood, Material = Enum.Material.Wood,
			CFrame = bow * CFrame.new(0, 1.15, 0), Parent = model })
	end
	part({ Name = "BowFloor", Size = Vector3.new(2.6, 0.4, 2.6), Color = color, Material = planks,
		CFrame = cf * CFrame.new(0, 0.25, -4.7) * CFrame.Angles(0, math.rad(45), 0), Parent = model })
	part({ Name = "Stem", Size = Vector3.new(0.4, 2.6, 0.4), Color = C.darkWood, CFrame = cf * CFrame.new(0, 1.4, -6.7), Parent = model })
	part({ Name = "Transom", Size = Vector3.new(4.4, 2, 0.35), Color = color, Material = planks, CFrame = cf * CFrame.new(0, 1.1, 6), Parent = model })
	for _, z in { -1.2, 3 } do
		part({ Name = "Seat", Size = Vector3.new(4, 0.3, 1), Color = C.wood, Material = planks, CFrame = cf * CFrame.new(0, 1.5, z), Parent = model })
	end
	-- rames rangées le long des bancs
	for _, s in { -1, 1 } do
		local oar = cf * CFrame.new(s * 1, 1.8, 1) * CFrame.Angles(0, math.rad(s * 4), 0)
		cylinder("Oar", oar * CFrame.Angles(math.rad(90), 0, 0), 7, 0.22, C.lightWood, model)
		part({ Name = "OarBlade", Size = Vector3.new(0.7, 0.1, 1.6), Color = C.lightWood, CFrame = oar * CFrame.new(0, 0, s * 3.6), Parent = model })
	end
	return model
end

function Props.buoy(cf: CFrame, color: Color3, parent: Instance, name: string?)
	return ball(name or "Buoy", cf, Vector3.new(2, 2, 2), color, parent)
end

-- Poteau indicateur : planches en flèche tournées vers chaque destination (texte sur les deux faces), boule au sommet.
function Props.signpost(cf: CFrame, entries: { { text: string, target: Vector3 } }, parent: Instance)
	local model = Props.model("Signpost", parent)
	local height = 4 + #entries * 1.8
	part({ Name = "Post", Size = Vector3.new(0.8, height, 0.8), Color = C.wood, Material = Enum.Material.Wood,
		CFrame = cf * CFrame.new(0, height / 2, 0), Parent = model })
	ball("PostCap", cf * CFrame.new(0, height + 0.3, 0), Vector3.new(1.1, 1.1, 1.1), C.gold, model)
	cylinder("PostFoot", cf * CFrame.new(0, 0.3, 0), 0.6, 1.6, C.darkWood, model)
	for k, entry in entries do
		local at = cf.Position + Vector3.new(0, 2.6 + k * 1.8, 0)
		-- +X de la planche pointe vers la destination
		local boardCf = CFrame.lookAt(at, Vector3.new(entry.target.X, at.Y, entry.target.Z)) * CFrame.Angles(0, math.rad(90), 0) * CFrame.new(3.4, 0, 0)
		local board = part({ Name = "Board", Size = Vector3.new(7.2, 1.4, 0.3), Color = C.lightWood, Material = Enum.Material.WoodPlanks,
			CFrame = boardCf, Parent = model })
		-- pointe : carré tourné de 45° dans le plan de la planche
		part({ Name = "BoardTip", Size = Vector3.new(0.99, 0.99, 0.3), Color = C.lightWood, Material = Enum.Material.WoodPlanks,
			CFrame = boardCf * CFrame.new(3.6, 0, 0) * CFrame.Angles(0, 0, math.rad(45)), Parent = model })
		part({ Name = "BoardEdge", Size = Vector3.new(7.2, 0.18, 0.34), Color = C.wood, CFrame = boardCf * CFrame.new(0, -0.62, 0), Parent = model })
		Props.sign(board, entry.text, Enum.NormalId.Front, C.darkWood)
		Props.sign(board, entry.text, Enum.NormalId.Back, C.darkWood)
	end
	return model
end

function Props.seaweed(cf: CFrame, parent: Instance, rng: Random)
	-- brins ondulés : tronçons qui penchent à gauche puis à droite, du vert foncé au vert clair
	for _ = 1, 3 do
		local c = cf * CFrame.new(rng:NextNumber(-1, 1), 0, rng:NextNumber(-1, 1)) * CFrame.Angles(0, rng:NextNumber(0, math.pi), 0)
		local count = rng:NextInteger(3, 5)
		for j = 1, count do
			local h = rng:NextNumber(1.4, 2)
			c *= CFrame.Angles(0, 0, math.rad(if j % 2 == 0 then 18 else -18))
			part({ Name = "Seaweed", Size = Vector3.new(0.7, h, 0.25), CanCollide = false,
				Color = Color3.fromRGB(50, 130, 80):Lerp(Color3.fromRGB(120, 200, 110), j / count),
				CFrame = c * CFrame.new(0, h / 2, 0), Parent = parent })
			c *= CFrame.new(0, h * 0.9, 0)
		end
	end
end

function Props.starfish(cf: CFrame, color: Color3, parent: Instance)
	for k = 1, 5 do
		part({ Name = "Starfish", Size = Vector3.new(0.5, 0.25, 1.4), Color = color, CanCollide = false,
			CFrame = cf * CFrame.Angles(0, k * math.pi * 2 / 5, 0) * CFrame.new(0, 0.12, -0.6), Parent = parent })
	end
end

-- Corail : tiges qui se ramifient, bouts arrondis plus clairs, et une boule de corail-cerveau au pied.
function Props.coral(cf: CFrame, parent: Instance, rng: Random)
	local color = ({ C.coral, C.pink, Color3.fromRGB(170, 120, 255), C.gold })[rng:NextInteger(1, 4)]
	local tip = color:Lerp(C.white, 0.35)
	local function branch(base: CFrame, length: number, width: number, depth: number)
		part({ Name = "Coral", Size = Vector3.new(width, length, width), Color = color, CanCollide = false,
			CFrame = base * CFrame.new(0, length / 2, 0), Parent = parent })
		local top = base * CFrame.new(0, length, 0)
		if depth == 0 then
			ball("CoralTip", top, Vector3.new(width * 1.5, width * 1.5, width * 1.5), tip, parent, { CanCollide = false })
			return
		end
		for _, side in { -1, 1 } do
			branch(top * CFrame.Angles(0, rng:NextNumber(0, math.pi), math.rad(side * rng:NextNumber(25, 40))), length * 0.65, width * 0.75, depth - 1)
		end
	end
	for _ = 1, 2 do
		branch(cf * CFrame.new(rng:NextNumber(-1.5, 1.5), 0, rng:NextNumber(-1.5, 1.5))
			* CFrame.Angles(rng:NextNumber(-0.3, 0.3), rng:NextNumber(0, math.pi), rng:NextNumber(-0.3, 0.3)), rng:NextNumber(1.5, 2.5), 0.7, 2)
	end
	ball("CoralBall", cf * CFrame.new(rng:NextNumber(-2, 2), 0.8, rng:NextNumber(-2, 2)), Vector3.new(2.6, 1.8, 2.6), color:Lerp(C.white, 0.2), parent, { CanCollide = false })
end

return Props
