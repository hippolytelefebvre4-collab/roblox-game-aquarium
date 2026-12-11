-- Construit la carte : trois zones de nuit dans la même place, reliées par des portails.
--   - Village (hub compact) : place ronde et point d'apparition au centre ; sur l'anneau autour de la place,
--     le portail (nord), la boutique de cannes (nord-ouest) et les 8 aquariums (construits par AquariumService).
--   - Lac de nuit (loin à l'est) : eau Terrain qui reflète, ponton à rambardes et lanternes, sapins, cabanes,
--     roseaux, montagnes, lune et son reflet ; portail de retour sur la rive.
--   - Volcan (loin à l'ouest) : caverne de basalte, cratère, lac de magma (Canne de Lave), portail de retour.
-- Les noms (Map.Dock.FishingZone, Map.Shop.PedestalN, Map.Portals.<id de Layout.Portals>, Map.Volcano.FishingSign) sont lus par le client.

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Audio = require(Shared.Config.Audio)
local GameConfig = require(Shared.GameConfig)
local Layout = require(Shared.Layout)
local P = require(script.Parent.Parent.Map.Props)

local MapService = {}

local Map = GameConfig.Map
local G = Map.GroundY

local STONE = Color3.fromRGB(95, 100, 115)
local DARK_STONE = Color3.fromRGB(62, 66, 80)
local WOOD = Color3.fromRGB(105, 75, 50)
local DARK_WOOD = Color3.fromRGB(60, 42, 30)

local function flatDir(from: Vector3, to: Vector3): Vector3
	return ((to - from) * Vector3.new(1, 0, 1)).Unit
end

---------------------------------------------------------------- Terrain

-- Le Terrain lisse affleure 2 studs au-dessus du volume rempli (mesuré en jeu) ; l'eau affleure au haut du volume.
-- Les volumes sont donc alignés sur la grille de 4 studs : sol rempli jusqu'à 0 (herbe à G = 2), eau jusqu'à 0.
local function fillGround(min: Vector3, max: Vector3)
	local terrain = workspace.Terrain
	local top = G - 2
	for x = min.X, max.X - 1, 140 do
		for z = min.Z, max.Z - 1, 140 do
			local size = Vector3.new(math.min(140, max.X - x), 16, math.min(140, max.Z - z))
			terrain:FillBlock(CFrame.new(x + size.X / 2, top - 8, z + size.Z / 2), size, Enum.Material.Grass)
		end
	end
end

local function buildTerrain()
	local terrain = workspace.Terrain
	terrain:Clear()
	local top = G - 2
	local r = Map.HubRadius + 40
	fillGround(Vector3.new(-r, 0, -r), Vector3.new(r, 0, r))
	fillGround(Map.LakeZone.min, Map.LakeZone.max)
	-- rive de sable, puis creux du lac rempli d'eau jusqu'à WaterY
	local lake = Map.LakeCenter
	terrain:FillCylinder(CFrame.new(lake.X, top - 2, lake.Z), 4, Map.LakeRadius + 10, Enum.Material.Sand)
	terrain:FillCylinder(CFrame.new(lake.X, top - 4, lake.Z), 24, Map.LakeRadius, Enum.Material.Air)
	terrain:FillCylinder(CFrame.new(lake.X, top - 18, lake.Z), 4, Map.LakeRadius, Enum.Material.Mud)
	local depth = Map.WaterY - (top - 16)
	terrain:FillCylinder(CFrame.new(lake.X, top - 16 + depth / 2, lake.Z), depth, Map.LakeRadius, Enum.Material.Water)
	-- volcan : massif de basalte creusé d'une grande voûte (boule d'air dont le haut perce le sommet : le cratère, ouvert
	-- sur le ciel), sol refait jusqu'à 0, creux du lac de magma (le magma lui-même est une pièce Neon, voir buildVolcano)
	local v = Map.VolcanoCenter
	terrain:FillCylinder(CFrame.new(v.X, 40, v.Z), 130, Map.VolcanoRadius + 30, Enum.Material.Basalt)
	terrain:FillBall(Vector3.new(v.X, 16, v.Z), Map.VolcanoRadius + 1, Enum.Material.Air)
	terrain:FillCylinder(CFrame.new(v.X, top - 12, v.Z), 24, Map.VolcanoRadius + 30, Enum.Material.Basalt)
	local pool = Map.LavaPool
	terrain:FillCylinder(CFrame.new(pool.Center.X, top - 2, pool.Center.Z), 12, pool.Radius, Enum.Material.Air)
	terrain:FillCylinder(CFrame.new(pool.Center.X, top - 10, pool.Center.Z), 4, pool.Radius, Enum.Material.Basalt)
	terrain:SetMaterialColor(Enum.Material.Basalt, Color3.fromRGB(48, 38, 38))
	-- montagnes en silhouette au nord du lac
	local rng = Random.new(5)
	for i = 0, 6 do
		local x = Map.LakeZone.min.X - 40 + i * 70 + rng:NextNumber(-15, 15)
		terrain:FillBall(Vector3.new(x, top - 30, Map.LakeZone.min.Z - 70 - rng:NextNumber(0, 50)), rng:NextNumber(70, 110), Enum.Material.Slate)
	end
	terrain.WaterColor = Color3.fromRGB(16, 40, 80)
	terrain.WaterReflectance = 1
	terrain.WaterTransparency = 0.4
	terrain.WaterWaveSize = 0.06
	terrain.WaterWaveSpeed = 5
	terrain:SetMaterialColor(Enum.Material.Grass, Color3.fromRGB(52, 98, 78))
	terrain:SetMaterialColor(Enum.Material.Sand, Color3.fromRGB(110, 102, 92))
	terrain:SetMaterialColor(Enum.Material.Slate, Color3.fromRGB(28, 36, 66))
end

---------------------------------------------------------------- Lumière : nuit permanente

local function buildLighting()
	Lighting.ClockTime = 0.5
	Lighting.Brightness = 2.5
	Lighting.Ambient = Color3.fromRGB(70, 80, 120)
	Lighting.OutdoorAmbient = Color3.fromRGB(120, 135, 185)
	Lighting.EnvironmentDiffuseScale = 0.4
	Lighting.EnvironmentSpecularScale = 0.8
	Lighting.GlobalShadows = true
	Lighting.ExposureCompensation = 0.6
	for _, child in Lighting:GetChildren() do
		child:Destroy()
	end
	local sky = Instance.new("Sky")
	sky.StarCount = 5000
	sky.CelestialBodiesShown = false -- la lune est dessinée au-dessus du lac (buildMoon)
	sky.Parent = Lighting
	local atmosphere = Instance.new("Atmosphere")
	atmosphere.Density = 0.3
	atmosphere.Offset = 0.1
	atmosphere.Color = Color3.fromRGB(70, 95, 150)
	atmosphere.Decay = Color3.fromRGB(25, 35, 70)
	atmosphere.Glare = 0.2
	atmosphere.Haze = 1.4
	atmosphere.Parent = Lighting
	local bloom = Instance.new("BloomEffect")
	bloom.Intensity = 0.9
	bloom.Size = 30
	bloom.Threshold = 0.85
	bloom.Parent = Lighting
	local cc = Instance.new("ColorCorrectionEffect")
	cc.Name = "Night"
	cc.TintColor = Color3.fromRGB(225, 235, 255)
	cc.Saturation = 0.1
	cc.Contrast = 0.1
	cc.Brightness = 0.02
	cc.Parent = Lighting
end

---------------------------------------------------------------- Outils communs

-- Bordure invisible rectangulaire.
local function walls(min: Vector3, max: Vector3, parent: Instance)
	local c = (min + max) / 2
	local w, d = max.X - min.X, max.Z - min.Z
	for _, wall in { { c.X, min.Z, w + 4, 4 }, { c.X, max.Z, w + 4, 4 }, { min.X, c.Z, 4, d + 4 }, { max.X, c.Z, 4, d + 4 } } do
		P.part({ Name = "Border", Size = Vector3.new(wall[3], 160, wall[4]), CFrame = CFrame.new(wall[1], G + 80, wall[2]), Transparency = 1, Parent = parent })
	end
end

local function angleGap(a: number, b: number): number
	return math.abs(((a - b + math.pi) % (2 * math.pi)) - math.pi)
end

-- Ceinture de sapins sur un anneau [r1, r2] autour de center, sauf dans les secteurs exclus ({angle, demi-largeur}).
local function pineBelt(center: Vector3, r1: number, r2: number, count: number, parent: Instance, rng: Random, exclude)
	for _ = 1, count do
		local a = rng:NextNumber(0, math.pi * 2)
		local skip = false
		for _, e in exclude or {} do
			if angleGap(a, e[1]) < e[2] then
				skip = true
			end
		end
		if not skip then
			local r = rng:NextNumber(r1, r2)
			local height = rng:NextNumber(18, 34) * (0.8 + (r - r1) / (r2 - r1) * 0.5)
			P.pine(CFrame.new(center.X + math.cos(a) * r, G, center.Z + math.sin(a) * r), height, parent, rng)
		end
	end
end

---------------------------------------------------------------- Portails

local BASALT = Color3.fromRGB(52, 42, 42)
local DARK_BASALT = Color3.fromRGB(28, 22, 24)
local MAGMA = Color3.fromRGB(255, 95, 20)

-- Tube arrondi en anneau (tore) : segments cylindriques le long du cercle, une boule à chaque jointure pour un tube lisse.
local function torus(name: string, center: CFrame, radius: number, thickness: number, n: number, props, parent: Instance)
	local length = 2 * radius * math.sin(math.pi / n)
	for k = 0, n - 1 do
		local cf = center * CFrame.Angles(0, 0, k / n * math.pi * 2) * CFrame.new(0, radius, 0)
		local seg = P.part({ Name = name, Shape = Enum.PartType.Cylinder, Size = Vector3.new(length, thickness, thickness), CFrame = cf * CFrame.Angles(0, 0, math.pi / n) })
		local joint = P.part({ Name = name, Shape = Enum.PartType.Ball, Size = Vector3.new(thickness, thickness, thickness), CFrame = cf })
		for _, part in { seg, joint } do
			for key, value in props do
				(part :: any)[key] = value
			end
			part.Parent = parent
		end
	end
end

-- Portail : arche (pierres levées au lac et au village, tube de basalte lisse cerclé de magma pour le volcan), vortex
-- (tourné par le client), particules aspirées vers le centre, lumière qui pulse, son d'ambiance. Trigger = volume que le
-- client surveille ; le serveur vérifie la distance au moment de traverser. Portail à canne exigée (volcan, depuis le
-- village) : une paroi invisible le ferme, le client l'ouvre pour lui seul s'il a la canne ; le serveur vérifie la canne.
local function buildPortal(id: string, parent: Instance)
	local info = Layout.Portals[id]
	local model = Instance.new("Model")
	model.Name = id
	local base = Layout.portal(id)
	local center = Layout.portalCenter(id)
	local R = Map.PortalRadius
	local dest = info.dest
	local volcanic = dest == "Volcano" or id == "Volcano"
	local stone, darkStone = if volcanic then BASALT else STONE, if volcanic then DARK_BASALT else DARK_STONE
	local stoneMaterial = if volcanic then Enum.Material.SmoothPlastic else Enum.Material.Slate
	local tint = if volcanic then Color3.fromRGB(255, 120, 30) elseif id == "Hub" then Color3.fromRGB(60, 220, 255) else Color3.fromRGB(255, 170, 80)
	local tint2 = if volcanic then Color3.fromRGB(255, 50, 10) elseif id == "Hub" then Color3.fromRGB(170, 90, 255) else Color3.fromRGB(80, 220, 255)
	model:SetAttribute("Zone", info.zone)
	model:SetAttribute("Dest", dest)
	-- socle à deux marches
	P.cylinder("Step", base, 0.6, R * 3.4, darkStone, model, { Material = stoneMaterial })
	P.cylinder("Step", base * CFrame.new(0, 0.6, 0), 0.6, R * 2.8, stone, model, { Material = stoneMaterial })
	local rng = Random.new(#id * 7)
	if volcanic then
		-- arche lisse : gros tube de basalte, liseré de magma à l'intérieur et sur les deux faces
		local glow = { Material = Enum.Material.Neon, Color = MAGMA, CanCollide = false, CastShadow = false }
		local rock = Color3.fromRGB(92, 58, 52)
		torus("Arch", center, R + 1.6, 3.2, 48, { Color = rock, Material = Enum.Material.SmoothPlastic }, model)
		torus("Rim", center, R + 0.1, 0.7, 48, glow, model)
		for _, z in { -1.62, 1.62 } do -- posé sur les faces du tube, pas enfoncé dedans
			torus("Rim", center * CFrame.new(0, 0, z), R + 1.6, 0.5, 48, glow, model)
		end
		for _, part in model:GetChildren() do
			if part.Name == "Rim" then
				part:SetAttribute("Pulse", true)
			end
		end
		-- deux rochers arrondis au pied de l'arche, coiffés d'une braise qui pulse
		for _, x in { -1, 1 } do
			local foot = base * CFrame.new(x * (R + 3.6), 1.2, 0.5)
			P.part({ Name = "Boulder", Shape = Enum.PartType.Ball, Size = Vector3.new(4.4, 4.4, 4.4), CFrame = foot, Color = rock:Lerp(DARK_BASALT, 0.3),
				Material = Enum.Material.SmoothPlastic, Parent = model })
			P.part({ Name = "Boulder", Shape = Enum.PartType.Ball, Size = Vector3.new(2.6, 2.6, 2.6), CFrame = foot * CFrame.new(x * 1.9, -0.6, -1.2),
				Color = rock, Material = Enum.Material.SmoothPlastic, Parent = model })
			local ember = P.part({ Name = "Ember", Shape = Enum.PartType.Ball, Size = Vector3.new(1.3, 1.3, 1.3), CFrame = foot * CFrame.new(0, 2.3, 0),
				Color = MAGMA, Material = Enum.Material.Neon, CanCollide = false, CastShadow = false, Parent = model })
			ember:SetAttribute("Pulse", true)
		end
	else
		-- anneau de pierres, runes lumineuses une pierre sur trois
		local n = 18
		for k = 0, n - 1 do
			local cf = center * CFrame.Angles(0, 0, k / n * math.pi * 2) * CFrame.new(0, R + 1.3, 0)
			P.part({ Name = "Stone", Size = Vector3.new(2 * math.pi * (R + 1.3) / n + 0.5, 2.6 + rng:NextNumber(-0.2, 0.5), 3 + rng:NextNumber(-0.3, 0.3)),
				CFrame = cf * CFrame.Angles(rng:NextNumber(-0.05, 0.05), 0, rng:NextNumber(-0.06, 0.06)),
				Color = stone:Lerp(darkStone, rng:NextNumber()), Material = stoneMaterial, Parent = model })
			if k % 3 == 0 then
				for _, z in { -1.6, 1.6 } do
					local rune = P.part({ Name = "Rune", Size = Vector3.new(0.9, 0.9, 0.1), CFrame = cf * CFrame.new(0, 0, z) * CFrame.Angles(0, 0, math.rad(45)),
						Color = tint, Material = Enum.Material.Neon, CanCollide = false, CastShadow = false, Parent = model })
					rune:SetAttribute("Pulse", true)
				end
			end
		end
		-- pierres dressées de part et d'autre
		for _, x in { -1, 1 } do
			P.part({ Name = "Menhir", Size = Vector3.new(2.2, 7 + rng:NextNumber(0, 2), 2), CFrame = base * CFrame.new(x * (R + 5.5), 4, 1) * CFrame.Angles(0, 0, x * -0.08),
				Color = darkStone, Material = stoneMaterial, Parent = model })
			-- grappe de cristaux lumineux au pied de la pierre
			local crystals = P.placeMesh("Crystals", base * CFrame.new(x * (R + 3.4), 0, -1.5) * CFrame.Angles(0, rng:NextNumber(0, 6), 0), 1.5, {}, model)
			if crystals then
				for _, d in crystals:GetDescendants() do
					if d:IsA("BasePart") then
						d.Color = tint
						d.Material = Enum.Material.Neon
						d.CanCollide = false
					end
				end
			end
		end
	end
	-- vortex : deux couches d'image par face, que le client fait tourner en sens contraires
	local vortex = P.part({ Name = "Vortex", Size = Vector3.new(R * 2, R * 2, 0.2), CFrame = center, Transparency = 1, CanCollide = false, CanQuery = false,
		CastShadow = false, Parent = model })
	for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
		local gui = Instance.new("SurfaceGui")
		gui.Name = "Vortex" .. face.Name
		gui.Face = face
		gui.LightInfluence = 0
		gui.Brightness = 2.5
		gui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
		gui.CanvasSize = Vector2.new(512, 512)
		for i, color in { tint2, tint } do
			local img = Instance.new("ImageLabel")
			img.Name = "Layer" .. i
			img.BackgroundTransparency = 1
			img.Image = GameConfig.texture("Vortex")
			img.ImageColor3 = color
			img.ImageTransparency = if i == 1 then 0.1 else 0.3
			img.AnchorPoint = Vector2.new(0.5, 0.5)
			img.Position = UDim2.fromScale(0.5, 0.5)
			img.Size = if i == 1 then UDim2.fromScale(1, 1) else UDim2.fromScale(0.8, 0.8)
			img.Parent = gui
		end
		gui.Parent = vortex
	end
	-- particules aspirées vers le centre (disque : émission depuis le bord, vers l'intérieur)
	local suck = Instance.new("ParticleEmitter")
	suck.Name = "Suck"
	suck.Shape = Enum.ParticleEmitterShape.Disc
	suck.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
	suck.ShapeInOut = Enum.ParticleEmitterShapeInOut.Inward
	suck.EmissionDirection = Enum.NormalId.Front
	suck.Texture = GameConfig.texture("Sparkle")
	suck.Color = ColorSequence.new(Color3.new(1, 1, 1), tint)
	suck.LightEmission = 1
	suck.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(1, 0) })
	suck.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.2, 0), NumberSequenceKeypoint.new(1, 0.3) })
	suck.Lifetime = NumberRange.new(1, 1.3)
	suck.Speed = NumberRange.new(R * 0.8, R)
	suck.Rate = 40
	suck.RotSpeed = NumberRange.new(-180, 180)
	suck.Parent = vortex
	-- poussières lumineuses qui montent du socle
	local moteBox = P.part({ Name = "MoteBox", Size = Vector3.new(R * 3, 0.2, 6), CFrame = base * CFrame.new(0, 1.3, 0), Transparency = 1, CanCollide = false,
		CanQuery = false, Parent = model })
	local motes = Instance.new("ParticleEmitter")
	motes.Name = "Motes"
	motes.Texture = GameConfig.texture("Glow")
	motes.Color = ColorSequence.new(tint)
	motes.LightEmission = 1
	motes.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.3, 0.35), NumberSequenceKeypoint.new(1, 0) })
	motes.Lifetime = NumberRange.new(2, 3.5)
	motes.Speed = NumberRange.new(1, 2.5)
	motes.SpreadAngle = Vector2.new(25, 25)
	motes.Rate = 12
	motes.EmissionDirection = Enum.NormalId.Top
	motes.Shape = Enum.ParticleEmitterShape.Box
	motes.Parent = moteBox
	-- lumière (pulsée par le client) et halo au sol
	P.light(vortex, tint, 32, 3).Name = "Glow"
	local floor = P.cylinder("FloorGlow", base * CFrame.new(0, 1.22, 0), 0.05, R * 2.4, tint, model, { Material = Enum.Material.Neon, Transparency = 0.55,
		CanCollide = false, CastShadow = false })
	floor:SetAttribute("Pulse", true)
	-- son d'ambiance en boucle
	local def = Audio.Sounds.portalHum
	local hum = Instance.new("Sound")
	hum.Name = "Hum"
	hum.SoundId = def.id
	hum.PlaybackSpeed = def.pitch or 1
	hum.Volume = def.volume or 0.4
	hum.Looped = true
	hum.RollOffMinDistance = 8
	hum.RollOffMaxDistance = 70
	hum.Playing = true
	hum.Parent = vortex
	-- volume de traversée (lu par le client)
	P.part({ Name = "Trigger", Size = Vector3.new(R * 2, R * 2 + 2, 3), CFrame = center, Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false,
		Parent = model })
	local names = { Lake = "🎣 LAC DE NUIT", Hub = "🏠 VILLAGE", Volcano = "🌋 VOLCAN" }
	P.label(vortex, names[dest], R + 4, 260, Color3.fromRGB(255, 230, 140), UDim2.new(14, 40, 2.6, 16))
	if volcanic then
		-- braises qui s'échappent du magma tourbillonnant
		local embers = Instance.new("ParticleEmitter")
		embers.Name = "Embers"
		embers.Shape = Enum.ParticleEmitterShape.Disc
		embers.Texture = GameConfig.texture("Glow")
		embers.Color = ColorSequence.new(Color3.fromRGB(255, 210, 90), Color3.fromRGB(255, 60, 10))
		embers.LightEmission = 1
		embers.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 0) })
		embers.Lifetime = NumberRange.new(1.5, 3)
		embers.Speed = NumberRange.new(2, 5)
		embers.Acceleration = Vector3.new(0, 4, 0)
		embers.SpreadAngle = Vector2.new(40, 40)
		embers.Rate = 20
		embers.Parent = vortex
	end
	if info.rod then
		-- paroi invisible : sans la canne on bute contre le portail (le client affiche le message et l'ouvre pour qui a la canne)
		P.part({ Name = "Barrier", Size = Vector3.new(R * 2 + 1, R * 2 + 2, 1), CFrame = center, Transparency = 1, CanQuery = false, Parent = model })
	end
	model.Parent = parent
	return model
end

---------------------------------------------------------------- Village

local function buildHub(map: Instance)
	local hub = P.folder("Hub", map)
	local c = Map.HubCenter
	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "SpawnLocation"
	spawn.Anchored = true
	spawn.Size = Vector3.new(10, 1, 10)
	spawn.CFrame = CFrame.lookAt(Map.Spawn + Vector3.new(0, -0.4, 0), Map.HubPortal + Vector3.new(0, -0.4, 0))
	spawn.Transparency = 1
	spawn.CanCollide = false
	spawn.Neutral = true
	spawn.Duration = 0
	local decal = spawn:FindFirstChildOfClass("Decal")
	if decal then
		decal:Destroy()
	end
	spawn.Parent = hub
	-- place pavée ronde : bordure, anneau intérieur, rosace lumineuse au centre
	P.cylinder("PlazaRim", CFrame.new(c.X, G - 0.35, c.Z), 0.4, Map.PlazaRadius * 2 + 4, Color3.fromRGB(62, 64, 78), hub, { Material = Enum.Material.Pavement })
	P.cylinder("Plaza", CFrame.new(c.X, G - 0.3, c.Z), 0.4, Map.PlazaRadius * 2, STONE, hub, { Material = Enum.Material.Pavement })
	P.cylinder("PlazaRing", CFrame.new(c.X, G - 0.28, c.Z), 0.4, 30, DARK_STONE, hub, { Material = Enum.Material.Pavement })
	P.cylinder("PlazaInner", CFrame.new(c.X, G - 0.26, c.Z), 0.4, 26, STONE, hub, { Material = Enum.Material.Pavement })
	local rose = P.cylinder("Rose", CFrame.new(c.X, G - 0.24, c.Z), 0.4, 8, Color3.fromRGB(90, 200, 255), hub, { Material = Enum.Material.Neon, Transparency = 0.2 })
	P.light(rose, Color3.fromRGB(90, 200, 255), 14, 1)
	-- allées pavées de la place vers chaque élément de l'anneau
	local function lane(to: Vector3, width: number, stop: number)
		local dir = flatDir(c, to)
		local length = ((to - c) * Vector3.new(1, 0, 1)).Magnitude - stop - (Map.PlazaRadius - 2)
		if length <= 0 then
			return
		end
		local a = Vector3.new(c.X, G, c.Z) + dir * (Map.PlazaRadius - 2)
		local b = a + dir * length
		P.part({ Name = "Lane", Size = Vector3.new(width, 0.3, length), CFrame = CFrame.lookAt((a + b) / 2, b) * CFrame.new(0, -0.27, 0),
			Color = Color3.fromRGB(120, 105, 85), Material = Enum.Material.Pavement, Parent = hub })
	end
	lane(Map.HubPortal, 14, Map.PortalRadius * 1.4)
	lane(Map.HubVolcanoPortal, 10, Map.PortalRadius * 1.4)
	lane(Map.ShopCenter, 12, Map.ShopRadius)
	for i = 1, #Map.PlotAngles do
		lane(Layout.plot(i).Position, 10, Map.PlotSize / 2)
	end
	-- lanternes sur le pourtour de la place (entre les allées)
	for k = 0, 9 do
		local a = math.rad(18 + k * 36)
		P.lantern(CFrame.new(c.X + math.sin(a) * (Map.PlazaRadius - 2), G, c.Z - math.cos(a) * (Map.PlazaRadius - 2)), 6, hub)
	end
	-- panneau indicateur à droite de l'apparition, hors du champ de la caméra au départ (il était planté devant le joueur)
	local postPos = Vector3.new(Map.Spawn.X + 20, G, Map.Spawn.Z + 4)
	P.cylinder("SignPost", CFrame.new(postPos), 7, 0.6, WOOD, hub, { Material = Enum.Material.Wood })
	for k, entry in { { "🌀 Lac de nuit", Map.HubPortal }, { "🌋 Volcan", Map.HubVolcanoPortal }, { "🎣 Cannes", Map.ShopCenter } } do
		local dir = flatDir(postPos, entry[2])
		local center = postPos + dir * 3.4 + Vector3.new(0, 6.6 - k * 1.45, 0)
		local board = P.part({ Name = "SignBoard", Size = Vector3.new(6.5, 1.3, 0.3), Color = Color3.fromRGB(150, 110, 70), Material = Enum.Material.Wood,
			CFrame = CFrame.lookAt(center, center + dir:Cross(Vector3.yAxis)), Parent = hub })
		-- texte peint sur la planche (un BillboardGui collé à l'apparition remplissait le bas de l'écran)
		for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
			local gui = Instance.new("SurfaceGui")
			gui.Face = face
			gui.LightInfluence = 0
			gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
			gui.PixelsPerStud = 50
			gui.Parent = board
			local text = Instance.new("TextLabel")
			text.Size = UDim2.new(1, -20, 1, -10)
			text.Position = UDim2.fromOffset(10, 5)
			text.BackgroundTransparency = 1
			text.FontFace = Font.fromEnum(Enum.Font.FredokaOne)
			text.TextScaled = true
			text.TextColor3 = Color3.new(1, 1, 1)
			text.Text = entry[1]
			local stroke = Instance.new("UIStroke")
			stroke.Thickness = 3
			stroke.Color = Color3.fromRGB(10, 15, 30)
			stroke.Parent = text
			text.Parent = gui
		end
	end
	-- nature : ceinture de sapins et rochers derrière l'anneau
	local rng = Random.new(42)
	-- le portail du volcan est derrière l'anneau : ni sapin ni rocher devant lui
	local volcanoGate = math.atan2(Map.HubVolcanoPortal.Z - c.Z, Map.HubVolcanoPortal.X - c.X)
	pineBelt(c, Map.RingRadius + 34, Map.HubRadius + 30, 170, hub, rng, { { volcanoGate, 0.17 } })
	for _ = 1, 24 do
		local a = rng:NextNumber(0, math.pi * 2)
		local r = rng:NextNumber(Map.RingRadius + 28, Map.HubRadius)
		if angleGap(a, volcanoGate) < 0.17 then
			continue
		end
		P.rock(CFrame.new(c.X + math.cos(a) * r, G - 0.5, c.Z + math.sin(a) * r), rng:NextNumber(2, 6), hub, rng)
	end
	local r = Map.HubRadius + 30
	walls(Vector3.new(c.X - r, 0, c.Z - r), Vector3.new(c.X + r, 0, c.Z + r), hub)
end

-- Boutique : socles en pierre avec anneau (rotation, faisceau, particules et canne : client, RodShowcase).
local function buildShop(map: Instance)
	local shop = P.folder("Shop", map)
	for i, rod in GameConfig.Rods do
		local cf = Layout.pedestal(i)
		local base = P.cylinder("Pedestal" .. i, cf, 1.6, 6, Color3.fromRGB(40, 42, 55), shop, { Material = Enum.Material.Slate })
		P.cylinder("PedestalRim", cf * CFrame.new(0, 1.6, 0), 0.2, 6.4, Color3.fromRGB(70, 72, 90), shop, { Material = Enum.Material.Metal })
		P.cylinder("PedestalStep", cf, 0.5, 7.5, Color3.fromRGB(30, 32, 42), shop, { Material = Enum.Material.Slate })
		base:SetAttribute("Rod", rod.id)
		base:SetAttribute("Index", i)
		local prompt = P.prompt(base, "ShopPrompt", "Voir", rod.name, 12)
		prompt.UIOffset = Vector2.new(0, 60)
	end
	-- dalle et arche « Boutique de cannes » derrière les socles, face à la place
	local center = Map.ShopCenter
	local out = flatDir(Map.HubCenter, center)
	P.cylinder("ShopFloor", CFrame.new(center.X, G - 0.32, center.Z), 0.4, Map.ShopRadius * 2 + 10, Color3.fromRGB(70, 74, 90), shop, { Material = Enum.Material.Pavement })
	local arch = CFrame.lookAt(center + out * (Map.ShopRadius + 7), center - out * 10)
	for _, x in { -15, 15 } do
		P.cylinder("ArchPost", arch * CFrame.new(x, 0, 0), 13, 1.4, WOOD, shop, { Material = Enum.Material.Wood })
	end
	local beam = P.part({ Name = "ArchBeam", Size = Vector3.new(34, 2.4, 1.6), Color = Color3.fromRGB(90, 60, 40), Material = Enum.Material.Wood,
		CFrame = arch * CFrame.new(0, 13.5, 0), Parent = shop })
	P.label(beam, "Boutique de cannes", 3, 220, Color3.fromRGB(255, 220, 120))
end

---------------------------------------------------------------- Lac de nuit

-- Poteau carré surmonté d'une lanterne (comme sur bg-lac-nuit).
local function postLantern(cf: CFrame, height: number, parent: Instance)
	P.part({ Name = "Post", Size = Vector3.new(1.3, height, 1.3), CFrame = cf * CFrame.new(0, height / 2, 0), Color = DARK_WOOD, Material = Enum.Material.Wood, Parent = parent })
	P.part({ Name = "PostCap", Size = Vector3.new(1.6, 0.3, 1.6), CFrame = cf * CFrame.new(0, height + 0.15, 0), Color = Color3.fromRGB(80, 56, 38), Material = Enum.Material.Wood,
		Parent = parent })
	local lantern = P.lantern(cf * CFrame.new(0, height + 0.3, 0), 0.2, parent)
	-- lanternes serrées sur le ponton : leurs lumières s'additionnaient et teintaient l'avatar en orange
	local light = lantern:FindFirstChildWhichIsA("Light", true)
	if light then
		light.Brightness = 0.6
		light.Range = 12
	end
end

-- Corde entre deux points (cylindre fin, légèrement affaissé).
local function rope(a: Vector3, b: Vector3, parent: Instance)
	local mid = (a + b) / 2 - Vector3.new(0, 0.25, 0)
	P.part({ Name = "Rope", Shape = Enum.PartType.Cylinder, Size = Vector3.new((b - a).Magnitude, 0.35, 0.35),
		CFrame = CFrame.lookAt(mid, b) * CFrame.Angles(0, math.rad(90), 0), Color = Color3.fromRGB(150, 110, 70), Material = Enum.Material.Fabric,
		CanCollide = false, Parent = parent })
end

local function buildDock(map: Instance)
	local dock = P.folder("Dock", map)
	local origin = Layout.dock()
	local L, W = Map.DockLength, Map.DockWidth
	local deck = G + 0.6
	-- planches irrégulières
	local rng = Random.new(3)
	for z = 0, L, 1.25 do
		P.part({ Name = "Plank", Size = Vector3.new(W + rng:NextNumber(-0.3, 0.3), 0.35, 1.15), Material = Enum.Material.WoodPlanks,
			Color = Color3.fromRGB(120, 80, 52):Lerp(Color3.fromRGB(88, 60, 40), rng:NextNumber()),
			CFrame = origin * CFrame.new(rng:NextNumber(-0.15, 0.15), deck - G - 0.17, -z), Parent = dock })
	end
	-- plateforme du bout, plus large : la zone de pêche
	local zone = P.part({ Name = "FishingZone", Size = Vector3.new(W + 8, 0.4, 12), Material = Enum.Material.WoodPlanks, Color = Color3.fromRGB(105, 72, 48),
		CFrame = origin * CFrame.new(0, deck - G - 0.2, -L - 4), Parent = dock })
	-- poutres latérales et pilotis
	for _, x in { -W / 2, W / 2 } do
		P.part({ Name = "Beam", Size = Vector3.new(0.6, 0.6, L), Color = DARK_WOOD, Material = Enum.Material.Wood,
			CFrame = origin * CFrame.new(x, deck - G - 0.6, -L / 2), Parent = dock })
		for z = 4, L + 8, 8 do
			P.cylinder("Piling", origin * CFrame.new(x + (if z > L then x * 0.8 else 0), Map.WaterY - 10, -z), deck - Map.WaterY + 10.6, 0.9,
				DARK_WOOD, dock, { Material = Enum.Material.Wood })
		end
	end
	-- poteaux (une lanterne sur deux) et rambardes en corde le long du ponton
	for _, x in { -W / 2 - 0.2, W / 2 + 0.2 } do
		local tops = {}
		for k = 0, Map.DockSpots do
			local cf = origin * CFrame.new(x, deck - G, -k * L / Map.DockSpots)
			local ends = k == 0 or k == Map.DockSpots
			local h = if ends then 3.4 else 2.6
			if ends or k % 2 == 0 then
				postLantern(cf, h, dock)
			else
				P.part({ Name = "Post", Size = Vector3.new(0.9, h, 0.9), CFrame = cf * CFrame.new(0, h / 2, 0), Color = DARK_WOOD, Material = Enum.Material.Wood, Parent = dock })
			end
			table.insert(tops, (cf * CFrame.new(0, 2.4, 0)).Position)
		end
		for k = 1, #tops - 1 do
			rope(tops[k], tops[k + 1], dock)
		end
	end
	for _, x in { -(W + 8) / 2 + 0.7, (W + 8) / 2 - 0.7 } do
		postLantern(origin * CFrame.new(x, deck - G, -L - 9.3), 3, dock)
	end
	P.label(zone, "🎣 Ponton de pêche", 9, 140, Color3.fromRGB(255, 220, 140))
	-- barque amarrée
	local boat = P.part({ Name = "Boat", Size = Vector3.new(4, 1.4, 9), Color = Color3.fromRGB(110, 60, 40), Material = Enum.Material.Wood,
		CFrame = origin * CFrame.new(W / 2 + 4, Map.WaterY - G + 0.3, -L * 0.45) * CFrame.Angles(0, 0.2, 0), Parent = dock })
	boat.CanCollide = false
end

-- Cabane en bois aux fenêtres éclairées, sur la rive d'en face (cf regarde le lac).
local function cabin(cf: CFrame, parent: Instance)
	local model = Instance.new("Model")
	model.Name = "Cabin"
	P.part({ Name = "Walls", Size = Vector3.new(12, 7, 9), CFrame = cf * CFrame.new(0, 3.5, 0), Color = Color3.fromRGB(80, 52, 36), Material = Enum.Material.WoodPlanks,
		Parent = model })
	for _, s in { -1, 1 } do
		P.part({ Name = "Roof", Size = Vector3.new(13.5, 0.6, 6.6), CFrame = cf * CFrame.new(0, 9, s * 2.5) * CFrame.Angles(s * math.rad(38), 0, 0),
			Color = Color3.fromRGB(60, 40, 45), Material = Enum.Material.Wood, Parent = model })
	end
	P.part({ Name = "Chimney", Size = Vector3.new(1.4, 4, 1.4), CFrame = cf * CFrame.new(3.5, 10, 1.5), Color = DARK_STONE, Material = Enum.Material.Slate, Parent = model })
	for _, x in { -3.2, 3.2 } do
		local win = P.part({ Name = "Window", Size = Vector3.new(2.2, 2, 0.2), CFrame = cf * CFrame.new(x, 3.8, -4.55), Color = Color3.fromRGB(255, 180, 90),
			Material = Enum.Material.Neon, CanCollide = false, Parent = model })
		P.light(win, Color3.fromRGB(255, 170, 80), 16, 1.5)
	end
	P.part({ Name = "Door", Size = Vector3.new(2, 4, 0.2), CFrame = cf * CFrame.new(0, 2, -4.55), Color = DARK_WOOD, Material = Enum.Material.Wood, Parent = model })
	model.Parent = parent
end

-- Touffe de roseaux (massettes).
local function cattails(cf: CFrame, parent: Instance, rng: Random)
	for _ = 1, 6 do
		local h = rng:NextNumber(4, 7)
		local p = cf * CFrame.new(rng:NextNumber(-2, 2), 0, rng:NextNumber(-2, 2)) * CFrame.Angles(rng:NextNumber(-0.15, 0.15), 0, rng:NextNumber(-0.15, 0.15))
		P.cylinder("Reed", p, h, 0.18, Color3.fromRGB(40, 70, 45), parent, { CanCollide = false, CastShadow = false })
		P.cylinder("Head", p * CFrame.new(0, h * 0.72, 0), h * 0.18, 0.45, Color3.fromRGB(90, 55, 35), parent, { CanCollide = false })
	end
end

-- Lune (disque + halo) au-dessus du lac, face au ponton, et son reflet en éclats Neon sur l'eau.
local function buildMoon(parent: Instance)
	local lake = Map.LakeCenter
	local dir = Vector3.new(0.35, 0, -1).Unit
	local anchor = P.part({ Name = "Moon", Size = Vector3.one, CFrame = CFrame.new(lake + dir * 700 + Vector3.new(0, 260, 0)), Transparency = 1, CanCollide = false,
		CanQuery = false, Parent = parent })
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromScale(140, 140)
	gui.LightInfluence = 0
	gui.MaxDistance = 1e5
	gui.Parent = anchor
	local halo = Instance.new("ImageLabel")
	halo.BackgroundTransparency = 1
	halo.Image = GameConfig.texture("Glow")
	halo.ImageColor3 = Color3.fromRGB(170, 200, 255)
	halo.ImageTransparency = 0.25
	halo.AnchorPoint = Vector2.new(0.5, 0.5)
	halo.Position = UDim2.fromScale(0.5, 0.5)
	halo.Size = UDim2.fromScale(1, 1)
	halo.Parent = gui
	local disc = Instance.new("Frame")
	disc.AnchorPoint = Vector2.new(0.5, 0.5)
	disc.Position = UDim2.fromScale(0.5, 0.5)
	disc.Size = UDim2.fromScale(0.34, 0.34)
	disc.BackgroundColor3 = Color3.new(1, 1, 1)
	disc.Parent = gui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = disc
	local gradient = Instance.new("UIGradient")
	gradient.Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(190, 205, 235))
	gradient.Rotation = 60
	gradient.Parent = disc
	-- reflet : éclats sur l'eau, du ponton vers la lune (scintillement : client, attribut Glint)
	local rng = Random.new(9)
	local start = Layout.dockEnd()
	for k = 1, 26 do
		local p = Vector3.new(start.X, Map.WaterY + 0.08, start.Z) + dir * (10 + k * 3.2) + Vector3.new(rng:NextNumber(-1.5, 1.5), 0, 0)
		if (p - Vector3.new(lake.X, p.Y, lake.Z)).Magnitude < Map.LakeRadius - 4 then
			local glint = P.part({ Name = "Glint", Size = Vector3.new(rng:NextNumber(2, 6) * (1 - k / 40), 0.05, 0.5), CFrame = CFrame.new(p),
				Color = Color3.fromRGB(190, 215, 255), Material = Enum.Material.Neon, Transparency = 0.35, CanCollide = false, CanQuery = false,
				CastShadow = false, Parent = parent })
			glint:SetAttribute("Glint", true)
		end
	end
end

---------------------------------------------------------------- Volcan

local CHARRED = Color3.fromRGB(32, 26, 24)
local OBSIDIAN = Color3.fromRGB(20, 14, 30)
local OBSIDIAN_GLOW = Color3.fromRGB(150, 70, 255)

-- Lave qui coule : Neon + texture de fissures qui défile (tag Caustics, animé par le client dans Ambience).
local function lavaFlow(part: BasePart, face: Enum.NormalId, speed: number)
	part.Material = Enum.Material.Neon
	part.Color = MAGMA
	local id = GameConfig.texture("LavaCracks")
	if id == "" then
		return
	end
	local tex = Instance.new("Texture")
	tex.Texture = id
	tex.Face = face
	tex.StudsPerTileU, tex.StudsPerTileV = 20, 20
	tex.Color3 = Color3.fromRGB(255, 210, 90)
	tex.Transparency = 0.25
	tex:SetAttribute("Speed", speed)
	CollectionService:AddTag(tex, "Caustics")
	tex.Parent = part
end

-- Émetteur de particules dans une boîte invisible.
local function particleBox(name: string, cf: CFrame, size: Vector3, props, parent: Instance): BasePart
	local box = P.part({ Name = name, Size = size, CFrame = cf, Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false, Parent = parent })
	local emitter = Instance.new("ParticleEmitter")
	emitter.Shape = Enum.ParticleEmitterShape.Box
	emitter.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	for k, v in props do
		emitter[k] = v
	end
	emitter.Parent = box
	return box
end

-- Arbre mort calciné : tronc penché et trois branches nues.
local function deadTree(cf: CFrame, h: number, parent: Instance, rng: Random)
	local model = Instance.new("Model")
	model.Name = "DeadTree"
	local trunk = cf * CFrame.Angles(rng:NextNumber(-0.1, 0.1), rng:NextNumber(0, 6), rng:NextNumber(-0.1, 0.1))
	P.cylinder("Trunk", trunk, h, h * 0.09, CHARRED, model, { Material = Enum.Material.Wood })
	for i = 1, 3 do
		P.cylinder("Branch", trunk * CFrame.new(0, h * (0.4 + i * 0.15), 0) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0) * CFrame.Angles(0, 0, math.rad(rng:NextNumber(40, 65))),
			h * rng:NextNumber(0.22, 0.38), h * 0.045, CHARRED, model, { Material = Enum.Material.Wood })
	end
	-- braises encore rouges au pied
	P.part({ Name = "Ember", Shape = Enum.PartType.Ball, Size = Vector3.one * h * 0.08, CFrame = trunk * CFrame.new(h * 0.05, 0.1, 0), Color = MAGMA,
		Material = Enum.Material.Neon, CanCollide = false, Parent = model })
	model.Parent = parent
end

-- Rocher fendu : la lave brille dans les fissures (lames Neon qui traversent le rocher, seuls les bords dépassent).
local function crackedRock(cf: CFrame, size: number, parent: Instance, rng: Random)
	P.rock(cf, size, parent, rng, Color3.fromRGB(40, 32, 32))
	for _ = 1, 2 do
		P.part({ Name = "Crack", Size = Vector3.new(0.18, size * 0.55, size * 0.95), Color = MAGMA, Material = Enum.Material.Neon, CanCollide = false, CastShadow = false,
			CFrame = cf * CFrame.new(0, size * 0.25, 0) * CFrame.Angles(rng:NextNumber(-0.3, 0.3), rng:NextNumber(0, 6.28), rng:NextNumber(-0.2, 0.2)), Parent = parent })
	end
end

-- Pilier d'obsidienne (noir brillant, arête violette) entouré de quelques cristaux.
local function obsidian(cf: CFrame, h: number, parent: Instance, rng: Random)
	local w = h * rng:NextNumber(0.16, 0.24)
	local pillar = cf * CFrame.Angles(rng:NextNumber(-0.12, 0.12), rng:NextNumber(0, 6.28), rng:NextNumber(-0.12, 0.12))
	P.part({ Name = "Obsidian", Size = Vector3.new(w, h, w), CFrame = pillar * CFrame.new(0, h / 2 - 1, 0), Color = OBSIDIAN, Material = Enum.Material.Glass,
		Reflectance = 0.3, Parent = parent })
	P.part({ Name = "Edge", Size = Vector3.new(0.3, h * 0.85, 0.3), CFrame = pillar * CFrame.new(w / 2, h / 2 - 1, w / 2), Color = OBSIDIAN_GLOW,
		Material = Enum.Material.Neon, CanCollide = false, Parent = parent })
	for _ = 1, 4 do
		local s = rng:NextNumber(1.5, 3.5)
		local crystal = cf * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0) * CFrame.new(w * 0.9, 0, 0) * CFrame.Angles(0, 0, math.rad(rng:NextNumber(-35, -10)))
		P.part({ Name = "Crystal", Size = Vector3.new(s * 0.45, s * 2, s * 0.45), CFrame = crystal * CFrame.new(0, s * 0.6, 0), Color = OBSIDIAN,
			Material = Enum.Material.Glass, Reflectance = 0.35, CanCollide = false, Parent = parent })
		P.part({ Name = "CrystalTip", Size = Vector3.new(s * 0.25, s * 0.4, s * 0.25), CFrame = crystal * CFrame.new(0, s * 1.7, 0), Color = OBSIDIAN_GLOW,
			Material = Enum.Material.Neon, CanCollide = false, Parent = parent })
	end
end

-- Geyser décoratif : bouche de basalte, fumerolle continue ; le client fait jaillir la gerbe de temps en temps (tag Geyser).
local function geyser(position: Vector3, parent: Instance)
	P.cylinder("GeyserRim", CFrame.new(position), 1, 6, DARK_BASALT, parent, { Material = Enum.Material.Basalt })
	local mouth = P.cylinder("Geyser", CFrame.new(position + Vector3.new(0, 0.6, 0)), 0.5, 3.6, MAGMA, parent, { Material = Enum.Material.Neon, CanCollide = false })
	local att = Instance.new("Attachment")
	att.CFrame = CFrame.Angles(0, 0, math.rad(-90)) -- le cylindre est couché sur X : l'attachement regarde vers le haut
	att.Parent = mouth
	local spout = Instance.new("ParticleEmitter")
	spout.Name = "Spout"
	spout.Texture = GameConfig.texture("Fire")
	spout.Color = ColorSequence.new(Color3.fromRGB(255, 220, 120), Color3.fromRGB(255, 70, 10))
	spout.LightEmission = 1
	spout.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.5), NumberSequenceKeypoint.new(1, 3.5) })
	spout.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 1) })
	spout.Lifetime = NumberRange.new(1, 1.6)
	spout.Speed = NumberRange.new(28, 42)
	spout.Acceleration = Vector3.new(0, -30, 0)
	spout.SpreadAngle = Vector2.new(8, 8)
	spout.Rate = 0 -- jaillissements : Emit côté client
	spout.Parent = att
	local steam = Instance.new("ParticleEmitter")
	steam.Name = "Steam"
	steam.Texture = "rbxasset://textures/particles/smoke_main.dds"
	steam.Color = ColorSequence.new(Color3.fromRGB(120, 100, 95))
	steam.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 2), NumberSequenceKeypoint.new(1, 6) })
	steam.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(1, 1) })
	steam.Lifetime = NumberRange.new(3, 5)
	steam.Speed = NumberRange.new(3, 6)
	steam.SpreadAngle = Vector2.new(12, 12)
	steam.Rate = 3
	steam.Parent = att
	P.light(mouth, MAGMA, 16, 1.5)
	CollectionService:AddTag(mouth, "Geyser")
end

-- Intérieur du volcan : lac de magma au centre (on y pêche, Canne de Lave ou mieux), pont de roche avec parapets,
-- rambarde invisible tout autour du lac, cascades et rivières de lave, arbres calcinés, rochers fendus, piliers
-- et cristaux d'obsidienne, geysers, braises, fumée et cendres. Éclairage et sons : client (Controllers/Volcano).
local function buildVolcano(map: Instance)
	local folder = P.folder("Volcano", map)
	local v = Map.VolcanoCenter
	local R = Map.LavaPool.Radius
	local rng = Random.new(11)
	local function at(angle: number, r: number, y: number?): Vector3
		return Vector3.new(v.X + math.cos(angle) * r, y or G, v.Z + math.sin(angle) * r)
	end
	local portalAngle = math.atan2(Map.VolcanoPortal.Z - v.Z, Map.VolcanoPortal.X - v.X)

	-- lac de magma : surface au niveau de l'eau du lac (Map.WaterY), le flotteur s'y pose comme sur le lac
	local magma = P.cylinder("Magma", CFrame.new(v.X, Map.WaterY - 3, v.Z), 3, R * 2 + 2, MAGMA, folder)
	lavaFlow(magma, Enum.NormalId.Right, 0.6) -- cylindre dressé : son dessus est la face Right
	P.light(magma, Color3.fromRGB(255, 120, 40), 60, 3)
	-- rambarde invisible au bord (on pêche par-dessus), ouverte seulement aux deux bouts du pont
	local n = 40
	for k = 0, n - 1 do
		local a = (k + 0.5) / n * math.pi * 2
		if angleGap(a, 0) > 0.12 and angleGap(a, math.pi) > 0.12 then
			local p = at(a, R + 0.6, G + 2.5)
			P.part({ Name = "Guard", Size = Vector3.new(2 * math.pi * (R + 0.6) / n + 0.4, 7, 0.6), CFrame = CFrame.lookAt(p, Vector3.new(v.X, p.Y, v.Z)),
				Transparency = 1, CanQuery = false, Parent = folder })
		end
	end
	-- pont de roche d'est en ouest, parapets de blocs irréguliers, piles plongées dans le magma
	local length = R * 2 + 10
	P.part({ Name = "Bridge", Size = Vector3.new(length, 1.2, 8), CFrame = CFrame.new(v.X, G, v.Z), Color = BASALT, Material = Enum.Material.Basalt, Parent = folder })
	for _, side in { -1, 1 } do
		for x = -length / 2 + 2, length / 2 - 2, 4 do
			local h = rng:NextNumber(1.4, 2.1)
			P.part({ Name = "Parapet", Size = Vector3.new(4.2, h, 0.9), CFrame = CFrame.new(v.X + x, G + 0.6 + h / 2, v.Z + side * 4.4) * CFrame.Angles(0, rng:NextNumber(-0.05, 0.05), 0),
				Color = DARK_BASALT, Material = Enum.Material.Basalt, Parent = folder })
		end
	end
	for _, x in { -R * 0.55, 0, R * 0.55 } do
		P.part({ Name = "Pile", Size = Vector3.new(3, 6, 7), CFrame = CFrame.new(v.X + x, G - 3.5, v.Z), Color = DARK_BASALT, Material = Enum.Material.Basalt, Parent = folder })
	end
	-- bulles de magma qui éclatent à la surface
	particleBox("MagmaBubbles", CFrame.new(v.X, Map.WaterY + 0.3, v.Z), Vector3.new(R * 1.6, 0.2, R * 1.6), {
		Texture = GameConfig.texture("Bubble"), Color = ColorSequence.new(Color3.fromRGB(255, 200, 80), Color3.fromRGB(255, 80, 10)), LightEmission = 1,
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.4), NumberSequenceKeypoint.new(0.8, 1.6), NumberSequenceKeypoint.new(1, 0) }),
		Lifetime = NumberRange.new(0.6, 1.2), Speed = NumberRange.new(0.5, 1.5), Rate = 10, EmissionDirection = Enum.NormalId.Top,
	}, folder)
	-- fumée lente au-dessus du lac
	particleBox("Smoke", CFrame.new(v.X, Map.WaterY + 2, v.Z), Vector3.new(R * 2, 1, R * 2), {
		Texture = "rbxasset://textures/particles/smoke_main.dds", Color = ColorSequence.new(Color3.fromRGB(90, 70, 65)),
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 6), NumberSequenceKeypoint.new(1, 18) }),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0.75), NumberSequenceKeypoint.new(1, 1) }),
		Lifetime = NumberRange.new(8, 12), Speed = NumberRange.new(2, 4), Rate = 4, EmissionDirection = Enum.NormalId.Top, RotSpeed = NumberRange.new(-10, 10),
	}, folder)
	-- ciel rougeoyant vu par le cratère : voile Neon orangé tendu au-dessus de l'ouverture
	P.cylinder("SkyGlow", CFrame.new(v.X, 112, v.Z), 0.5, 140, Color3.fromRGB(255, 80, 30), folder,
		{ Material = Enum.Material.Neon, Transparency = 0.55, CanCollide = false, CanQuery = false, CastShadow = false })
	-- braises qui flottent dans toute la caverne, cendres qui tombent du cratère
	particleBox("Embers", CFrame.new(v.X, G + 14, v.Z), Vector3.new(170, 24, 170), {
		Texture = GameConfig.texture("Glow"), Color = ColorSequence.new(Color3.fromRGB(255, 210, 90), Color3.fromRGB(255, 70, 10)), LightEmission = 1, LightInfluence = 0,
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.2, 0.35), NumberSequenceKeypoint.new(1, 0) }),
		Lifetime = NumberRange.new(6, 10), Speed = NumberRange.new(0.5, 2), SpreadAngle = Vector2.new(40, 40), Acceleration = Vector3.new(0, 0.6, 0),
		Rate = 40, EmissionDirection = Enum.NormalId.Top,
	}, folder)
	particleBox("Ash", CFrame.new(v.X, 96, v.Z), Vector3.new(80, 2, 80), {
		Texture = GameConfig.texture("Glow"), Color = ColorSequence.new(Color3.fromRGB(150, 140, 135)), LightInfluence = 1,
		Size = NumberSequence.new(0.25), Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.1, 0.3), NumberSequenceKeypoint.new(1, 0.6) }),
		Lifetime = NumberRange.new(22, 28), Speed = NumberRange.new(3, 4.5), SpreadAngle = Vector2.new(15, 15), Rate = 15, EmissionDirection = Enum.NormalId.Bottom,
		RotSpeed = NumberRange.new(-90, 90),
	}, folder)

	-- cascades de lave qui coulent des parois et rivières jusqu'au lac
	local flows = { -math.pi / 2, -0.5, -2.65, 2.35 }
	for _, a in flows do
		local wall = at(a, 93, G + 19)
		local fall = P.part({ Name = "Lavafall", Size = Vector3.new(7, 40, 1.5), CFrame = CFrame.lookAt(wall, Vector3.new(v.X, wall.Y, v.Z)), CanCollide = false,
			CastShadow = false, Parent = folder })
		lavaFlow(fall, Enum.NormalId.Front, 1.6)
		P.light(fall, MAGMA, 40, 2)
		local foot = at(a, 92, G - 0.6)
		P.cylinder("LavaSplash", CFrame.new(foot), 0.8, 12, MAGMA, folder, { Material = Enum.Material.Neon, CanCollide = false })
		local from, to = at(a, 91, G - 0.15), at(a, R + 1, G - 0.15)
		local river = P.part({ Name = "LavaRiver", Size = Vector3.new(5, 0.4, (to - from).Magnitude), CFrame = CFrame.lookAt((from + to) / 2, to), Parent = folder })
		lavaFlow(river, Enum.NormalId.Top, 1)
		particleBox("FallSpray", CFrame.new(foot + Vector3.new(0, 1, 0)), Vector3.new(6, 1, 6), {
			Texture = GameConfig.texture("Glow"), Color = ColorSequence.new(Color3.fromRGB(255, 200, 80)), LightEmission = 1,
			Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 0) }), Lifetime = NumberRange.new(0.6, 1.2),
			Speed = NumberRange.new(6, 12), SpreadAngle = Vector2.new(50, 50), Acceleration = Vector3.new(0, -25, 0), Rate = 25, EmissionDirection = Enum.NormalId.Top,
		}, folder)
	end
	-- emplacement libre pour un décor : loin des rivières, du pont, de l'allée du portail et du bord du lac
	local function freeSpot(r1: number, r2: number): Vector3?
		for _ = 1, 20 do
			local a = rng:NextNumber(0, math.pi * 2)
			local ok = angleGap(a, portalAngle) > 0.3 and angleGap(a, 0) > 0.12 and angleGap(a, math.pi) > 0.12
			for _, f in flows do
				ok = ok and angleGap(a, f) > 0.12
			end
			if ok then
				return at(a, rng:NextNumber(r1, r2))
			end
		end
		return nil
	end
	for _ = 1, 12 do
		local p = freeSpot(R + 10, 88)
		if p then
			deadTree(CFrame.new(p), rng:NextNumber(9, 16), folder, rng)
		end
	end
	for _ = 1, 5 do -- troncs calcinés couchés
		local p = freeSpot(R + 10, 85)
		if p then
			local len = rng:NextNumber(6, 10)
			P.part({ Name = "Log", Shape = Enum.PartType.Cylinder, Size = Vector3.new(len, 1.4, 1.4), Color = CHARRED, Material = Enum.Material.Wood,
				CFrame = CFrame.new(p + Vector3.new(0, 0.5, 0)) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), Parent = folder })
		end
	end
	for _ = 1, 12 do
		local p = freeSpot(R + 7, 90)
		if p then
			crackedRock(CFrame.new(p - Vector3.new(0, 0.5, 0)), rng:NextNumber(3, 7), folder, rng)
		end
	end
	for _ = 1, 8 do
		local p = freeSpot(60, 92)
		if p then
			obsidian(CFrame.new(p), rng:NextNumber(14, 30), folder, rng)
		end
	end
	for _ = 1, 4 do
		local p = freeSpot(R + 14, 75)
		if p then
			geyser(p - Vector3.new(0, 0.4, 0), folder)
		end
	end
	-- allée du portail de retour jusqu'au bord du lac, panneau du coin de pêche
	local gate, shore = Map.VolcanoPortal, at(portalAngle, R + 2)
	P.part({ Name = "Path", Size = Vector3.new(9, 0.3, (shore - gate).Magnitude), CFrame = CFrame.lookAt((gate + shore) / 2, shore) * CFrame.new(0, -0.27, 0),
		Color = Color3.fromRGB(70, 58, 55), Material = Enum.Material.Pavement, Parent = folder })
	local sign = P.part({ Name = "FishingSign", Size = Vector3.new(0.6, 5, 0.6), CFrame = CFrame.new(at(portalAngle + 0.25, R + 4, G + 2.5)), Color = CHARRED,
		Material = Enum.Material.Wood, Parent = folder })
	P.label(sign, "🌋 Lac de magma", 4, 140, Color3.fromRGB(255, 170, 70))
end

local function buildLake(map: Instance)
	local lakeFolder = P.folder("Lake", map)
	buildDock(map)
	local rng = Random.new(42)
	local lake = Map.LakeCenter
	local dockAngle = math.atan2(Map.DockStart.Z - lake.Z, Map.DockStart.X - lake.X)
	-- sapins autour du lac (pas devant le ponton ni sur le chemin du portail)
	pineBelt(lake, Map.LakeRadius + 12, Map.LakeRadius + 70, 190, lakeFolder, rng, { { dockAngle, 0.5 } })
	-- cabanes et leur petit ponton sur la rive d'en face
	local center = Vector3.new(lake.X, G, lake.Z)
	for _, a in { dockAngle + math.pi - 0.55, dockAngle + math.pi + 0.5 } do
		local p = center + Vector3.new(math.cos(a), 0, math.sin(a)) * (Map.LakeRadius + 14)
		cabin(CFrame.lookAt(p, center), lakeFolder)
		local toward = flatDir(p, center)
		P.part({ Name = "Jetty", Size = Vector3.new(4, 0.4, 14), CFrame = CFrame.lookAt(p + toward * 14, p + toward * 30) * CFrame.new(0, 0.5, 0),
			Color = Color3.fromRGB(95, 65, 45), Material = Enum.Material.WoodPlanks, Parent = lakeFolder })
		postLantern(CFrame.new(p + toward * 20 + Vector3.new(0, 0.7, 0)), 2.5, lakeFolder)
	end
	-- roseaux près du ponton et sur la rive
	local origin = Layout.dock()
	for _, x in { -1, 1 } do
		cattails(origin * CFrame.new(x * (Map.DockWidth / 2 + 4), -1, -4), lakeFolder, rng)
	end
	for _ = 1, 10 do
		local a = rng:NextNumber(0, math.pi * 2)
		if angleGap(a, dockAngle) > 0.3 then
			cattails(CFrame.new(lake.X + math.cos(a) * (Map.LakeRadius + 2), G - 1.5, lake.Z + math.sin(a) * (Map.LakeRadius + 2)), lakeFolder, rng)
		end
	end
	-- rochers sur la rive
	for _ = 1, 26 do
		local a = rng:NextNumber(0, math.pi * 2)
		if angleGap(a, dockAngle) > 0.3 then
			local r = Map.LakeRadius + rng:NextNumber(-2, 8)
			P.rock(CFrame.new(lake.X + math.cos(a) * r, G - 0.5, lake.Z + math.sin(a) * r), rng:NextNumber(2, 6), lakeFolder, rng)
		end
	end
	-- galets et coquillages au bord de l'eau
	local kinds = { "Pebble", "Pebble", "Conch", "Scallop" }
	for _ = 1, 30 do
		local a = rng:NextNumber(0, math.pi * 2)
		if angleGap(a, dockAngle) > 0.3 then
			local kind = kinds[rng:NextInteger(1, #kinds)]
			local r = Map.LakeRadius + rng:NextNumber(0, 5)
			P.placeMesh(kind, CFrame.new(lake.X + math.cos(a) * r, G - 0.2, lake.Z + math.sin(a) * r) * CFrame.Angles(0, rng:NextNumber(0, 6), 0),
				rng:NextNumber(1, 1.6), { Rock = Color3.fromRGB(105, 108, 118), Shell = Color3.fromRGB(225, 190, 160), Scallop = Color3.fromRGB(235, 170, 150) }, lakeFolder)
		end
	end
	-- chemin du portail au ponton
	local a, b = Map.LakePortal, Map.DockStart
	P.part({ Name = "Path", Size = Vector3.new(8, 0.3, (b - a).Magnitude + 2), CFrame = CFrame.lookAt((a + b) / 2, b) * CFrame.new(0, -0.27, 0),
		Color = Color3.fromRGB(120, 105, 85), Material = Enum.Material.Pavement, Parent = lakeFolder })
	buildMoon(lakeFolder)
	walls(Map.LakeZone.min, Map.LakeZone.max, lakeFolder)
end

function MapService.build()
	buildLighting()
	buildTerrain()
	local map = Instance.new("Folder")
	map.Name = "Map"
	buildHub(map)
	buildShop(map)
	buildLake(map)
	buildVolcano(map)
	local portals = P.folder("Portals", map)
	buildPortal("Hub", portals)
	buildPortal("Lake", portals)
	buildPortal("HubVolcano", portals)
	buildPortal("Volcano", portals)
	map.Parent = workspace
end

return MapService
