-- Construit Port Corail en placeholders (section 3) : île en Terrain, océan, lagon, chemin, toutes les zones.
-- Chaque élément est nommé proprement dans Workspace.Map.<Zone> pour être remplacé plus tard par un vrai modèle.

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local MapConfig = require(Shared.Config.Map)
local Layout = require(Shared.Layout)

local MapService = {}

local G = MapConfig.GroundY

local COLORS = {
	wood = Color3.fromRGB(170, 130, 90),
	driftwood = Color3.fromRGB(200, 175, 140),
	stone = Color3.fromRGB(235, 228, 210),
	coral = Color3.fromRGB(255, 120, 100),
	pearl = Color3.fromRGB(245, 235, 240),
	gold = Color3.fromRGB(240, 200, 90),
	turquoise = Color3.fromRGB(60, 200, 200),
	rock = Color3.fromRGB(110, 110, 100),
	leaf = Color3.fromRGB(70, 170, 80),
}

local function part(props)
	local p = Instance.new("Part")
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	for k, v in props do
		p[k] = v
	end
	return p
end

-- Cylindre debout (l'axe d'un Part cylindre est X : on le fait pivoter).
local function cylinder(name: string, cf: CFrame, height: number, diameter: number, color: Color3, parent: Instance, extra)
	local p = part({
		Name = name, Shape = Enum.PartType.Cylinder, Size = Vector3.new(height, diameter, diameter),
		CFrame = cf * CFrame.Angles(0, 0, math.rad(90)), Color = color, Parent = parent,
	})
	for k, v in extra or {} do
		p[k] = v
	end
	return p
end

-- Texte flottant au-dessus d'un élément.
local function label(adornee: BasePart, text: string, height: number, maxDistance: number?)
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(300, 50)
	gui.StudsOffsetWorldSpace = Vector3.new(0, height, 0)
	gui.MaxDistance = maxDistance or 150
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

-- PNJ placeholder : corps + tête + nom.
local function npc(name: string, cf: CFrame, color: Color3, parent: Instance)
	local model = Instance.new("Model")
	model.Name = "NPC_" .. name:gsub("%s", "")
	local body = part({ Name = "Body", Size = Vector3.new(2, 3, 1), CFrame = cf * CFrame.new(0, 2.5, 0), Color = color, Parent = model })
	part({ Name = "Head", Shape = Enum.PartType.Ball, Size = Vector3.new(1.6, 1.6, 1.6), CFrame = cf * CFrame.new(0, 4.8, 0),
		Color = Color3.fromRGB(255, 220, 180), Parent = model })
	model.PrimaryPart = body
	label(body, name, 4, 60)
	model.Parent = parent
	return model
end

-- Prompt « E » sur un élément : le client écoute son nom (ShopPrompt, WheelPrompt...).
local function prompt(parent: Instance, name: string, action: string, object: string, distance: number?)
	local p = Instance.new("ProximityPrompt")
	p.Name = name
	p.ActionText = action
	p.ObjectText = object
	p.MaxActivationDistance = distance or 12
	p.RequiresLineOfSight = false
	p.Parent = parent
	return p
end

local function folder(name: string, parent: Instance)
	local f = Instance.new("Folder")
	f.Name = name
	f.Parent = parent
	return f
end

local function buildTerrain()
	local terrain = workspace.Terrain
	local island = MapConfig.IslandRadius
	local sea = MapConfig.SeaLevel
	local oceanSize = (island + MapConfig.BorderDistance + 200) * 2
	-- Océan puis fond marin
	terrain:FillBlock(CFrame.new(0, sea - 12, 0), Vector3.new(oceanSize, 24, oceanSize), Enum.Material.Water)
	terrain:FillBlock(CFrame.new(0, sea - 26, 0), Vector3.new(oceanSize, 4, oceanSize), Enum.Material.Sand)
	-- Île : sable, puis herbe au centre
	terrain:FillCylinder(CFrame.new(0, G - 14, 0), 28, island, Enum.Material.Sand)
	terrain:FillCylinder(CFrame.new(0, G - 2, 0), 4, island - 25, Enum.Material.Grass)
	-- Lagon peu profond (on le traverse à pied), plage de sable autour, îlot central
	terrain:FillCylinder(CFrame.new(0, G - 2, 0), 4, MapConfig.LagoonRadius + 8, Enum.Material.Sand)
	terrain:FillCylinder(CFrame.new(0, G - 2.5, 0), 5, MapConfig.LagoonRadius, Enum.Material.Water)
	terrain:FillCylinder(CFrame.new(0, G - 1, 0), 6, MapConfig.IsletRadius, Enum.Material.Sand)
	terrain.WaterColor = Color3.fromRGB(40, 200, 210)
	terrain.WaterTransparency = 0.6
end

-- Bordure invisible à BorderDistance studs du rivage.
local function buildBorder(map: Instance)
	local f = folder("Border", map)
	local d = MapConfig.IslandRadius + MapConfig.BorderDistance
	for _, dir in { Vector3.xAxis, -Vector3.xAxis, Vector3.zAxis, -Vector3.zAxis } do
		part({ Name = "Wall", Size = Vector3.new(4, 400, d * 2 + 8), Transparency = 1,
			CFrame = CFrame.lookAt(dir * d, Vector3.zero) * CFrame.Angles(0, math.rad(90), 0), Parent = f })
	end
end

local function pathSegment(parent: Instance, from: Vector3, to: Vector3)
	local length = (to - from).Magnitude
	part({ Name = "Path", Size = Vector3.new(MapConfig.PathWidth, 1, length), Material = Enum.Material.WoodPlanks,
		Color = COLORS.driftwood, CFrame = CFrame.lookAt((from + to) / 2, to) * CFrame.new(0, -0.3, 0),
		CanCollide = true, Parent = parent })
end

-- Chemin de bois flotté autour du lagon + embranchements vers chaque lieu, avec panneaux.
local function buildPaths(map: Instance)
	local f = folder("Paths", map)
	local r = MapConfig.PathRadius
	local segments = 40
	for i = 0, segments - 1 do
		local a0, a1 = i * 360 / segments, (i + 1.15) * 360 / segments
		pathSegment(f, Layout.point(a0, r), Layout.point(a1, r))
	end
	local branches = { "Spawn", "Hatchery", "Pier", "TidePools", "DiveDock", "PublicAquarium", "TradeDock" }
	for _, name in branches do
		local zone = MapConfig.Zones[name]
		local from = Layout.point(zone.angle, r + MapConfig.PathWidth / 2)
		pathSegment(f, from, Layout.point(zone.angle, zone.radius - 20))
		-- Panneau indicateur au départ de l'embranchement
		local post = part({ Name = "Sign_" .. name, Size = Vector3.new(0.6, 6, 0.6), Color = COLORS.wood,
			CFrame = CFrame.new(Layout.point(zone.angle, r + 10) + Vector3.new(0, 3, 0)), Parent = f })
		label(post, "→ " .. zone.name, 4, 90)
	end
	for _, angle in MapConfig.PlotAngles do
		pathSegment(f, Layout.point(angle, r + MapConfig.PathWidth / 2), Layout.point(angle, MapConfig.PlotRadius - 30))
	end
end

local function buildSpawn(map: Instance)
	local f = folder("PlaceDuPhare", map)
	local cf = Layout.zone("Spawn")
	cylinder("Plaza", cf * CFrame.new(0, -0.4, 0), 1, 80, COLORS.stone, f, { Material = Enum.Material.Slate })
	-- Fontaine baleine
	cylinder("FountainBasin", cf * CFrame.new(0, 1, 0), 2, 16, COLORS.stone, f)
	part({ Name = "FountainWhale", Size = Vector3.new(4, 4, 9), CFrame = cf * CFrame.new(0, 4, 0), Color = Color3.fromRGB(80, 120, 170), Parent = f })
	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "SpawnLocation"
	spawn.Anchored = true
	spawn.Size = Vector3.new(10, 1, 10)
	spawn.CFrame = cf * CFrame.new(0, 0.1, -20)
	spawn.Transparency = 1
	spawn.CanCollide = false
	spawn.Neutral = true
	spawn.Duration = 0
	spawn.Parent = f

	-- Le Phare, rayé blanc et corail, au bord de la falaise
	local lighthouse = Layout.zone("Lighthouse")
	local lf = folder("Lighthouse", f)
	for i = 0, 6 do
		cylinder("Stripe" .. i, lighthouse * CFrame.new(0, 5 + i * 10, 0), 10, 12 - i * 0.6,
			if i % 2 == 0 then Color3.new(1, 1, 1) else COLORS.coral, lf)
	end
	local lamp = part({ Name = "Lamp", Shape = Enum.PartType.Ball, Size = Vector3.new(7, 7, 7), Material = Enum.Material.Neon,
		Color = Color3.fromRGB(255, 240, 180), CFrame = lighthouse * CFrame.new(0, 73, 0), Parent = lf })
	local light = Instance.new("PointLight")
	light.Range = 60
	light.Brightness = 2
	light.Parent = lamp
	label(lamp, "Le Phare", 8, 1000)

	-- Roue de la Fortune (Phase 2), Tableau des Quêtes, Calendrier des Marées, bouteille des codes, classements
	local wheel = cylinder("FortuneWheel", lighthouse * CFrame.new(-16, 9, -6) * CFrame.Angles(0, 0, math.rad(90)), 1.5, 16, COLORS.gold, f)
	prompt(wheel, "WheelPrompt", "Tourner la roue", "Roue du Phare", 16)
	local board = part({ Name = "QuestBoard", Size = Vector3.new(12, 8, 1), Color = Color3.fromRGB(190, 150, 100),
		CFrame = cf * CFrame.new(-28, 5, 0) * CFrame.Angles(0, math.rad(90), 0), Parent = f })
	label(board, "Tableau des Quêtes", 6, 80)
	prompt(board, "QuestPrompt", "Voir les quêtes", "Capitaine Marlin")
	npc("Capitaine Marlin", cf * CFrame.new(-24, 0, 6), Color3.fromRGB(40, 60, 110), f)
	local calendar = part({ Name = "TideCalendar", Size = Vector3.new(12, 8, 1), Color = COLORS.turquoise,
		CFrame = cf * CFrame.new(28, 5, 0) * CFrame.Angles(0, math.rad(-90), 0), Parent = f })
	label(calendar, "Calendrier des Marées", 6, 80)
	prompt(calendar, "CalendarPrompt", "Voir", "Calendrier des Marées")
	local bottle = cylinder("CodesBottle", cf * CFrame.new(20, 4, 22) * CFrame.Angles(math.rad(20), 0, 0), 8, 3.5,
		Color3.fromRGB(120, 200, 150), f, { Material = Enum.Material.Glass, Transparency = 0.3 })
	label(bottle, "Codes", 5, 60)
	prompt(bottle, "CodesPrompt", "Entrer un code", "Bouteille à la mer")
	for i, title in { "Plus riches", "Plus grande collection", "Aquarium le plus aimé (semaine)", "Plus gros spécimen" } do
		local lb = part({ Name = "Leaderboard" .. i, Size = Vector3.new(14, 16, 1), Material = Enum.Material.SmoothPlastic,
			Color = Color3.fromRGB(30, 60, 110), CFrame = cf * CFrame.new((i - 2.5) * 17, 10, 34), Parent = f })
		label(lb, title, 7, 100)
	end
end

local function buildHatchery(map: Instance)
	local f = folder("Hatchery", map)
	local cf = Layout.zone("Hatchery")
	local shell = part({ Name = "NautilusShell", Shape = Enum.PartType.Ball, Size = Vector3.new(44, 44, 44),
		Color = COLORS.pearl, Material = Enum.Material.SmoothPlastic, CFrame = cf * CFrame.new(0, 8, 10),
		CanCollide = false, Transparency = 0.25, Parent = f })
	label(shell, "La Couveuse", 26, 1000)
	part({ Name = "Floor", Size = Vector3.new(36, 1, 36), Color = Color3.fromRGB(240, 220, 200), CFrame = cf * CFrame.new(0, -0.3, 10), Parent = f })
	local counter = part({ Name = "EggCounter", Size = Vector3.new(16, 3.5, 3), Color = COLORS.wood, CFrame = cf * CFrame.new(0, 1.75, 6), Parent = f })
	prompt(counter, "ShopPrompt", "Acheter des œufs", "Perla", 14)
	part({ Name = "RestockClock", Size = Vector3.new(6, 6, 0.5), Material = Enum.Material.Neon, Color = COLORS.gold,
		CFrame = cf * CFrame.new(0, 12, 12), Parent = f })
	npc("Perla", cf * CFrame.new(0, 0, 10), Color3.fromRGB(255, 150, 200), f)
	local decoCorner = part({ Name = "DecorationCorner", Size = Vector3.new(6, 3, 6), Color = COLORS.leaf, CFrame = cf * CFrame.new(-12, 1.5, 18), Parent = f })
	prompt(decoCorner, "DecoShopPrompt", "Décorations", "Boutique de décorations")
	local upgradeCorner = part({ Name = "UpgradeCorner", Size = Vector3.new(6, 3, 6), Color = COLORS.turquoise, CFrame = cf * CFrame.new(12, 1.5, 18), Parent = f })
	prompt(upgradeCorner, "UpgradePrompt", "Améliorations", "Boutique d'améliorations")
	part({ Name = "RobuxEggShowcase", Size = Vector3.new(6, 5, 3), Material = Enum.Material.Glass, Transparency = 0.4,
		Color = COLORS.gold, CFrame = cf * CFrame.new(-12, 2.5, 4), Parent = f })
	return cf
end

local function buildPier(map: Instance)
	local f = folder("Pier", map)
	local zone = MapConfig.Zones.Pier
	local start = Layout.point(zone.angle, zone.radius - 10)
	local finish = Layout.point(zone.angle, zone.radius + 75)
	local length = (finish - start).Magnitude
	local cf = CFrame.lookAt(start, finish) * CFrame.new(0, 0, -length / 2)
	local deck = part({ Name = "Deck", Size = Vector3.new(10, 1, length), Material = Enum.Material.WoodPlanks,
		Color = COLORS.wood, CFrame = cf * CFrame.new(0, 0.5, 0), Parent = f })
	label(deck, "Ponton des Pêcheurs", 12, 400)
	-- 10 postes de pêche marqués par des bouées
	for i = 1, 10 do
		local side = if i % 2 == 0 then 1 else -1
		local z = -length / 2 + 10 + (i - 1) // 2 * 15
		part({ Name = "FishingSpot" .. i, Shape = Enum.PartType.Ball, Size = Vector3.new(2, 2, 2),
			Color = if i % 2 == 0 then Color3.new(1, 1, 1) else Color3.fromRGB(230, 60, 60),
			CFrame = cf * CFrame.new(side * 8, MapConfig.SeaLevel - G + 0.5, z), Parent = f })
	end
	local papy = npc("Papy Ancre", CFrame.lookAt(start, finish) * CFrame.new(3, 1, 6), Color3.fromRGB(60, 90, 140), f)
	prompt(papy.PrimaryPart, "RodShopPrompt", "Cannes à pêche", "Papy Ancre")
end

local function buildTidePools(map: Instance)
	local f = folder("TidePools", map)
	local cf = Layout.zone("TidePools")
	local anchor = part({ Name = "Center", Size = Vector3.new(1, 1, 1), Transparency = 1, CanCollide = false, CFrame = cf, Parent = f })
	label(anchor, "Bassins à Marée", 14, 400)
	for i = 1, 12 do
		local a = i * math.pi * 2 / 12
		local pos = cf * CFrame.new(math.cos(a) * 28, 0, math.sin(a) * 28)
		cylinder("Rock" .. i, pos * CFrame.new(0, 0.5, 0), 2, 12, COLORS.rock, f, { Material = Enum.Material.Rock })
		cylinder("Pool" .. i, pos * CFrame.new(0, 1.4, 0), 0.4, 8, COLORS.turquoise, f,
			{ Material = Enum.Material.Glass, Transparency = 0.3, CanCollide = false })
	end
end

local function buildWreck(map: Instance)
	local f = folder("Wreck", map)
	local dock = Layout.zone("DiveDock")
	local cabin = part({ Name = "DiveCabin", Size = Vector3.new(12, 8, 10), Color = Color3.fromRGB(90, 160, 200),
		CFrame = dock * CFrame.new(0, 4, 4), Parent = f })
	label(cabin, "Quai de Plongée", 8, 300)
	local marina = npc("Marina la plongeuse", dock * CFrame.new(0, 0, -4), Color3.fromRGB(40, 180, 200), f)
	prompt(marina.PrimaryPart, "DivePrompt", "Plonger", "Marina la plongeuse")
	-- Galion englouti : coque ouverte posée sur le fond, cales avec coffres, salle du capitaine fermée.
	-- Le mât et le drapeau déchiré dépassent de l'eau.
	local wreck = Layout.zone("Wreck")
	local sea = MapConfig.SeaLevel
	local base = CFrame.new(wreck.Position.X, sea - 23.5, wreck.Position.Z) * CFrame.Angles(0, math.rad(30), 0)
	local wood = Color3.fromRGB(90, 70, 50)
	local hull = folder("Hull", f)
	part({ Name = "Deck", Size = Vector3.new(26, 1, 70), Color = wood, Material = Enum.Material.Wood, CFrame = base, Parent = hull })
	-- flancs éventrés (trous pour entrer à la nage)
	for _, side in { -1, 1 } do
		for _, seg in { { -26, 18 }, { 4, 14 }, { 24, 10 } } do
			part({ Name = "Side", Size = Vector3.new(1, 10, seg[2]), Color = wood, Material = Enum.Material.Wood,
				CFrame = base * CFrame.new(side * 13, 5, seg[1]) * CFrame.Angles(0, 0, math.rad(side * 8)), Parent = hull })
		end
	end
	for z = -30, 30, 12 do
		part({ Name = "Rib", Size = Vector3.new(26, 1, 1), Color = Color3.fromRGB(70, 55, 40), Material = Enum.Material.Wood,
			CFrame = base * CFrame.new(0, 10, z), Parent = hull })
	end
	-- lumière bleu-vert et particules en suspension
	local glow = part({ Name = "WreckLight", Size = Vector3.new(1, 1, 1), Transparency = 1, CanCollide = false,
		CFrame = base * CFrame.new(0, 8, 0), Parent = hull })
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(80, 220, 200)
	light.Range = 45
	light.Brightness = 1.5
	light.Parent = glow
	local motes = Instance.new("ParticleEmitter")
	motes.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	motes.Color = ColorSequence.new(Color3.fromRGB(180, 255, 240))
	motes.Size = NumberSequence.new(0.2)
	motes.Speed = NumberRange.new(0.3, 1)
	motes.SpreadAngle = Vector2.new(180, 180)
	motes.Lifetime = NumberRange.new(4, 8)
	motes.Rate = 8
	motes.Parent = glow
	-- coffres de cale (gérés par WreckService)
	local chests = folder("Chests", f)
	for i = 1, 8 do
		local z = -26 + (i - 1) // 2 * 12
		local x = if i % 2 == 0 then 7 else -7
		part({ Name = "Chest" .. i, Size = Vector3.new(3, 2.4, 2), Color = Color3.fromRGB(150, 100, 50), Material = Enum.Material.Wood,
			CFrame = base * CFrame.new(x, 1.7, z), Parent = chests })
	end
	-- salle du capitaine à la poupe, porte fermée à clé
	local room = base * CFrame.new(0, 6, 40)
	part({ Name = "CaptainRoom", Size = Vector3.new(24, 12, 14), Color = Color3.fromRGB(110, 80, 55), Material = Enum.Material.Wood,
		CFrame = room, Parent = hull })
	local door = part({ Name = "CaptainDoor", Size = Vector3.new(5, 8, 0.6), Color = COLORS.gold, Material = Enum.Material.Metal,
		CFrame = room * CFrame.new(0, -2, -7.3), Parent = hull })
	label(door, "Salle du capitaine", 6, 40)
	local doorPrompt = prompt(door, "CaptainPrompt", "Ouvrir (1 clé)", "Coffre du capitaine", 12)
	doorPrompt.HoldDuration = 1
	-- le mât et le drapeau dépassent de l'eau
	local mast = part({ Name = "Mast", Size = Vector3.new(2, 40, 2), Color = Color3.fromRGB(110, 85, 60),
		CFrame = CFrame.new(wreck.Position.X, sea + 6, wreck.Position.Z) * CFrame.Angles(0, 0, math.rad(12)), Parent = f })
	part({ Name = "Flag", Size = Vector3.new(0.2, 6, 9), Color = COLORS.gold,
		CFrame = mast.CFrame * CFrame.new(0, 16, 4.5), Parent = f })
	label(mast, "Épave du Nautilus Doré", 24, 1000)
end

local function buildPublicAquarium(map: Instance)
	local f = folder("PublicAquarium", map)
	local cf = Layout.zone("PublicAquarium")
	cylinder("Base", cf * CFrame.new(0, 0.5, 0), 2, 74, COLORS.gold, f, { Material = Enum.Material.Metal })
	local dome = part({ Name = "Dome", Shape = Enum.PartType.Ball, Size = Vector3.new(70, 70, 70), Material = Enum.Material.Glass,
		Transparency = 0.55, Color = Color3.fromRGB(180, 230, 255), CFrame = cf * CFrame.new(0, 1, 0), CanCollide = false, Parent = f })
	label(dome, "Grand Aquarium Public", 40, 1000)
	local wall = part({ Name = "IndexWall", Size = Vector3.new(30, 14, 1), Color = COLORS.turquoise, CFrame = cf * CFrame.new(0, 8, 20), Parent = f })
	label(wall, "L'Index", 9, 80)
	prompt(wall, "IndexPrompt", "Voir l'Index", "Professeur Nacre", 16)
	local pool = cylinder("BreedingPool", cf * CFrame.new(-16, 1.5, 0), 1, 14, COLORS.turquoise, f, { Material = Enum.Material.Glass, Transparency = 0.3 })
	label(pool, "Bassin de Reproduction", 5, 60)
	prompt(pool, "BreedingPrompt", "Reproduire", "Bassin de Reproduction", 14)
	local desk = part({ Name = "RebirthDesk", Size = Vector3.new(8, 3.5, 3), Color = COLORS.pearl, CFrame = cf * CFrame.new(16, 1.75, 0), Parent = f })
	label(desk, "Renaissance", 5, 60)
	prompt(desk, "RebirthPrompt", "Renaissance", "Bureau de Renaissance")
	npc("Professeur Nacre", cf * CFrame.new(0, 0, 4), Color3.new(1, 1, 1), f)
end

local function buildTradeDock(map: Instance)
	local f = folder("TradeDock", map)
	local cf = Layout.zone("TradeDock")
	local roof = part({ Name = "Canopy", Size = Vector3.new(34, 1, 26), Color = COLORS.coral, CFrame = cf * CFrame.new(0, 12, 0), Parent = f })
	label(roof, "Quai des Échanges", 6, 400)
	for _, x in { -16, 16 } do
		for _, z in { -12, 12 } do
			part({ Name = "Pole", Size = Vector3.new(1, 12, 1), Color = COLORS.wood, CFrame = cf * CFrame.new(x, 6, z), Parent = f })
		end
	end
	for i = 1, 4 do
		local x = if i <= 2 then -8 else 8
		local z = if i % 2 == 0 then -6 else 6
		local tradeTable = part({ Name = "TradeTable" .. i, Size = Vector3.new(6, 3, 4), Color = COLORS.wood, CFrame = cf * CFrame.new(x, 1.5, z), Parent = f })
		prompt(tradeTable, "TradePrompt", "Échanger", "Table d'échange")
	end
end

local function buildLagoon(map: Instance)
	local f = folder("Lagoon", map)
	local trunk = part({ Name = "PalmTrunk", Size = Vector3.new(2, 16, 2), Color = COLORS.wood,
		CFrame = CFrame.new(0, G + 10, 0) * CFrame.Angles(0, 0, math.rad(8)), Parent = f })
	part({ Name = "PalmLeaves", Shape = Enum.PartType.Ball, Size = Vector3.new(12, 4, 12), Color = COLORS.leaf,
		CFrame = trunk.CFrame * CFrame.new(0, 8, 0), Parent = f })
	part({ Name = "Rock", Size = Vector3.new(6, 4, 5), Color = COLORS.rock, Material = Enum.Material.Rock,
		CFrame = CFrame.new(6, G + 1, 4), Parent = f })
	label(trunk, "Lagon des Événements", 14, 300)
	local stall = part({ Name = "ShellShop", Size = Vector3.new(6, 3, 3), Color = COLORS.coral, CFrame = CFrame.new(-6, G + 1.5, -5), Parent = f })
	label(stall, "Boutique des coquillages", 4, 60)
	prompt(stall, "EventShopPrompt", "Boutique", "Coquillages")
	-- Salon VIP : la porte ne laisse passer que les VIP (collision coupée côté client, voir Store.luau)
	local lounge = part({ Name = "VIPLounge", Size = Vector3.new(10, 0.6, 10), Color = COLORS.gold, Material = Enum.Material.Neon,
		CFrame = CFrame.new(6, G + 0.6, -6), Parent = f })
	label(lounge, "👑 Salon VIP", 5, 60)
	for i, offset in { Vector3.new(0, 3, 5), Vector3.new(0, 3, -5), Vector3.new(5, 3, 0), Vector3.new(-5, 3, 0) } do
		part({ Name = "VIPDoor" .. i, Size = if offset.X == 0 then Vector3.new(10, 6, 0.4) else Vector3.new(0.4, 6, 10),
			Transparency = 0.6, Color = COLORS.gold, Material = Enum.Material.ForceField, CFrame = lounge.CFrame * CFrame.new(offset), Parent = f })
	end
end

local function buildLighting()
	Lighting.Brightness = 2.5
	Lighting.OutdoorAmbient = Color3.fromRGB(150, 160, 170)
	local atmosphere = Instance.new("Atmosphere")
	atmosphere.Density = 0.25
	atmosphere.Haze = 0.8
	atmosphere.Color = Color3.fromRGB(200, 230, 255)
	atmosphere.Parent = Lighting
	local bloom = Instance.new("BloomEffect")
	bloom.Intensity = 0.4
	bloom.Size = 30
	bloom.Threshold = 1.4
	bloom.Parent = Lighting
end

function MapService.build()
	local map = folder("Map", workspace)
	buildTerrain()
	buildBorder(map)
	buildPaths(map)
	buildSpawn(map)
	buildHatchery(map)
	buildPier(map)
	buildTidePools(map)
	buildWreck(map)
	buildPublicAquarium(map)
	buildTradeDock(map)
	buildLagoon(map)
	buildLighting()
end

return MapService
