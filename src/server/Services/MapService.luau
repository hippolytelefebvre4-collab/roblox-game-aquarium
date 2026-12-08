-- Construit la carte : trois zones sur un sol plat, de nuit en permanence.
--   - Accueil : point d'apparition, place pavée et boutique de cannes (7 socles en arc, animés par le client).
--   - Lac de nuit à l'ouest : eau Terrain qui reflète, rive de sable, sapins en silhouette, ponton en bois et lanternes.
--   - Parcelles d'aquarium à l'est (construites par AquariumService).
-- Les noms (Map.Dock.FishingZone, Map.Shop.PedestalN) sont lus par les services et le client : ne pas les renommer.

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local GameConfig = require(Shared.GameConfig)
local Layout = require(Shared.Layout)
local P = require(script.Parent.Parent.Map.Props)

local MapService = {}

local Map = GameConfig.Map
local G = Map.GroundY

---------------------------------------------------------------- Terrain

-- Le Terrain lisse affleure 2 studs au-dessus du volume rempli (mesuré en jeu) ; l'eau affleure au haut du volume.
-- Les volumes sont donc alignés sur la grille de 4 studs : sol rempli jusqu'à 0 (herbe à G = 2), eau jusqu'à 0.
local function buildTerrain()
	local terrain = workspace.Terrain
	terrain:Clear()
	local top = G - 2
	local min, max = Vector3.new(-420, top - 16, -260), Vector3.new(420, top, 260)
	for x = min.X, max.X - 1, 140 do
		for z = min.Z, max.Z - 1, 130 do
			local size = Vector3.new(math.min(140, max.X - x), 16, math.min(130, max.Z - z))
			terrain:FillBlock(CFrame.new(x + size.X / 2, top - 8, z + size.Z / 2), size, Enum.Material.Grass)
		end
	end
	-- rive de sable, puis creux du lac rempli d'eau jusqu'à WaterY
	local lake = Map.LakeCenter
	terrain:FillCylinder(CFrame.new(lake.X, top - 2, lake.Z), 4, Map.LakeRadius + 10, Enum.Material.Sand)
	terrain:FillCylinder(CFrame.new(lake.X, top - 4, lake.Z), 24, Map.LakeRadius, Enum.Material.Air)
	terrain:FillCylinder(CFrame.new(lake.X, top - 18, lake.Z), 4, Map.LakeRadius, Enum.Material.Mud)
	local depth = Map.WaterY - (top - 16)
	terrain:FillCylinder(CFrame.new(lake.X, top - 16 + depth / 2, lake.Z), depth, Map.LakeRadius, Enum.Material.Water)
	terrain.WaterColor = Color3.fromRGB(16, 40, 70)
	terrain.WaterReflectance = 1
	terrain.WaterTransparency = 0.45
	terrain.WaterWaveSize = 0.08
	terrain.WaterWaveSpeed = 6
	terrain:SetMaterialColor(Enum.Material.Grass, Color3.fromRGB(60, 110, 80))
	terrain:SetMaterialColor(Enum.Material.Sand, Color3.fromRGB(120, 110, 95))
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
	sky.MoonAngularSize = 16
	sky.CelestialBodiesShown = true
	sky.Parent = Lighting
	local atmosphere = Instance.new("Atmosphere")
	atmosphere.Density = 0.32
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

---------------------------------------------------------------- Accueil et boutique de cannes

local STONE = Color3.fromRGB(95, 100, 115)
local WOOD = Color3.fromRGB(105, 75, 50)

local function buildSpawn(map: Instance)
	local spawnArea = P.folder("Spawn", map)
	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "SpawnLocation"
	spawn.Anchored = true
	spawn.Size = Vector3.new(10, 1, 10)
	spawn.CFrame = CFrame.new(Map.Spawn + Vector3.new(0, G - 0.4, 6))
	spawn.Transparency = 1
	spawn.CanCollide = false
	spawn.Neutral = true
	spawn.Duration = 0
	local decal = spawn:FindFirstChildOfClass("Decal")
	if decal then
		decal:Destroy()
	end
	spawn.Parent = spawnArea
	-- place pavée ronde et bordure
	P.cylinder("Plaza", CFrame.new(Map.Spawn.X, G - 0.3, Map.Spawn.Z - 18), 0.4, 96, STONE, spawnArea, { Material = Enum.Material.Pavement })
	P.cylinder("PlazaRim", CFrame.new(Map.Spawn.X, G - 0.35, Map.Spawn.Z - 18), 0.4, 99, Color3.fromRGB(70, 72, 85), spawnArea, { Material = Enum.Material.Pavement })
	-- chemins vers le lac (ouest) et les parcelles (est)
	local function path(from: Vector3, to: Vector3)
		local mid = (from + to) / 2
		P.part({ Name = "Path", Size = Vector3.new(10, 0.3, (to - from).Magnitude), CFrame = CFrame.lookAt(mid, to) * CFrame.new(0, G + 0.05 - mid.Y, 0),
			Color = Color3.fromRGB(120, 105, 85), Material = Enum.Material.Pavement, Parent = spawnArea })
		local n = math.floor((to - from).Magnitude / 22)
		for i = 1, n do
			local p = from:Lerp(to, i / (n + 1))
			local side = if i % 2 == 0 then 1 else -1
			P.lantern(CFrame.lookAt(p, to) * CFrame.new(side * 7, 0, 0), 6, spawnArea)
		end
	end
	path(Vector3.new(-46, G, -10), Map.DockStart + Vector3.new(2, 0, 0))
	path(Vector3.new(46, G, -10), Vector3.new(Map.PlotOrigin.X - 20, G, 0))

	-- panneaux indicateurs
	local post = P.cylinder("SignPost", CFrame.new(14, G, -2), 7, 0.6, WOOD, spawnArea, { Material = Enum.Material.Wood })
	for _, entry in { { "🎣 Lac", -1 }, { "🐠 Aquariums", 1 } } do
		local board = P.part({ Name = "SignBoard", Size = Vector3.new(6, 1.4, 0.3), Color = Color3.fromRGB(150, 110, 70), Material = Enum.Material.Wood,
			CFrame = CFrame.new(14 + entry[2] * 3, G + 5.5 + entry[2] * 0.4, -2), Parent = spawnArea })
		P.label(board, entry[1], 0, 80, nil, UDim2.new(4, 30, 0.9, 8))
	end
	P.label(post, "Accueil", 5, 60, nil, UDim2.new(4, 30, 0.9, 8))
end

-- Boutique : socles en pierre avec anneau Neon (rotation, faisceau, particules et canne : client, RodShowcase).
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
	-- arche « Boutique de cannes » derrière les socles
	local center = Map.ShopCenter
	for _, x in { -14, 14 } do
		P.cylinder("ArchPost", CFrame.new(center.X + x, G, center.Z - Map.ShopRadius - 8), 13, 1.4, WOOD, shop, { Material = Enum.Material.Wood })
	end
	local beam = P.part({ Name = "ArchBeam", Size = Vector3.new(32, 2.4, 1.6), Color = Color3.fromRGB(90, 60, 40), Material = Enum.Material.Wood,
		CFrame = CFrame.new(center.X, G + 13.5, center.Z - Map.ShopRadius - 8), Parent = shop })
	P.label(beam, "Boutique de cannes", 3, 160, Color3.fromRGB(255, 220, 120))
end

---------------------------------------------------------------- Lac : ponton, sapins, rochers

local function buildDock(map: Instance)
	local dock = P.folder("Dock", map)
	local origin = Layout.dock()
	local L, W = Map.DockLength, Map.DockWidth
	local deck = G + 0.6
	-- planches (une par 1,2 stud), légèrement irrégulières
	local rng = Random.new(3)
	for z = 0, L, 1.25 do
		local plank = P.part({ Name = "Plank", Size = Vector3.new(W + rng:NextNumber(-0.3, 0.3), 0.35, 1.15), Material = Enum.Material.WoodPlanks,
			Color = Color3.fromRGB(95, 70, 50):Lerp(Color3.fromRGB(70, 52, 38), rng:NextNumber()),
			CFrame = origin * CFrame.new(rng:NextNumber(-0.15, 0.15), deck - G - 0.17, -z), Parent = dock })
		plank.CastShadow = true
	end
	-- plateforme du bout, plus large : la zone de pêche
	local zone = P.part({ Name = "FishingZone", Size = Vector3.new(W + 8, 0.4, 12), Material = Enum.Material.WoodPlanks, Color = Color3.fromRGB(85, 62, 45),
		CFrame = origin * CFrame.new(0, deck - G - 0.2, -L - 4), Parent = dock })
	-- poutres latérales et pilotis plantés dans l'eau
	for _, x in { -W / 2, W / 2 } do
		P.part({ Name = "Beam", Size = Vector3.new(0.6, 0.6, L), Color = Color3.fromRGB(60, 45, 32), Material = Enum.Material.Wood,
			CFrame = origin * CFrame.new(x, deck - G - 0.6, -L / 2), Parent = dock })
		for z = 4, L + 8, 8 do
			P.cylinder("Piling", origin * CFrame.new(x + (if z > L then x * 0.8 else 0), Map.WaterY - 10, -z), deck - Map.WaterY + 10.6, 0.9,
				Color3.fromRGB(55, 42, 32), dock, { Material = Enum.Material.Wood })
		end
	end
	-- lanternes le long du ponton et aux coins de la plateforme
	for k = 1, Map.DockSpots do
		local z = k * L / (Map.DockSpots + 1)
		for _, x in { -W / 2 - 0.3, W / 2 + 0.3 } do
			P.lantern(origin * CFrame.new(x, deck - G, -z), 4, dock)
		end
	end
	for _, x in { -(W + 8) / 2 + 0.5, (W + 8) / 2 - 0.5 } do
		P.lantern(origin * CFrame.new(x, deck - G, -L - 9.5), 4.5, dock)
	end
	P.label(zone, "🎣 Ponton de pêche", 9, 140, Color3.fromRGB(255, 220, 140))
	-- barque amarrée
	local boat = P.part({ Name = "Boat", Size = Vector3.new(4, 1.4, 9), Color = Color3.fromRGB(110, 60, 40), Material = Enum.Material.Wood,
		CFrame = origin * CFrame.new(W / 2 + 4, Map.WaterY - G + 0.3, -L * 0.45) * CFrame.Angles(0, 0.2, 0), Parent = dock })
	boat.CanCollide = false
end

local function buildNature(map: Instance)
	local nature = P.folder("Nature", map)
	local rng = Random.new(42)
	local lake = Map.LakeCenter
	local dockAngle = math.atan2(Map.DockStart.Z - lake.Z, Map.DockStart.X - lake.X)
	-- sapins autour du lac (pas devant le ponton) : silhouette d'horizon
	for i = 1, 140 do
		local a = rng:NextNumber(0, math.pi * 2)
		local da = math.abs(((a - dockAngle + math.pi) % (2 * math.pi)) - math.pi)
		if da > 0.45 then
			local r = Map.LakeRadius + 14 + rng:NextNumber(0, 70)
			local p = Vector3.new(lake.X + math.cos(a) * r, G, lake.Z + math.sin(a) * r)
			P.pine(CFrame.new(p), rng:NextNumber(18, 34), nature, rng)
		end
	end
	-- ceinture de sapins au bord de la carte
	for i = 1, 120 do
		local side = rng:NextInteger(1, 4)
		local t = rng:NextNumber(-1, 1)
		local p = if side == 1 then Vector3.new(t * 400, G, -240 + rng:NextNumber(0, 15))
			elseif side == 2 then Vector3.new(t * 400, G, 240 - rng:NextNumber(0, 15))
			elseif side == 3 then Vector3.new(-400 + rng:NextNumber(0, 15), G, t * 240)
			else Vector3.new(400 - rng:NextNumber(0, 15), G, t * 240)
		P.pine(CFrame.new(p), rng:NextNumber(20, 40), nature, rng)
	end
	-- rochers sur la rive
	for i = 1, 26 do
		local a = rng:NextNumber(0, math.pi * 2)
		local da = math.abs(((a - dockAngle + math.pi) % (2 * math.pi)) - math.pi)
		if da > 0.25 then
			local r = Map.LakeRadius + rng:NextNumber(-2, 8)
			P.rock(CFrame.new(lake.X + math.cos(a) * r, G - 1, lake.Z + math.sin(a) * r), rng:NextNumber(2, 6), nature, rng)
		end
	end
	-- bordure invisible
	for _, wall in { { 0, -262, 840, 4 }, { 0, 262, 840, 4 }, { -422, 0, 4, 528 }, { 422, 0, 4, 528 } } do
		P.part({ Name = "Border", Size = Vector3.new(wall[3], 120, wall[4]), CFrame = CFrame.new(wall[1], G + 60, wall[2]), Transparency = 1, Parent = nature })
	end
end

function MapService.build()
	buildLighting()
	buildTerrain()
	local map = Instance.new("Folder")
	map.Name = "Map"
	buildSpawn(map)
	buildShop(map)
	buildDock(map)
	buildNature(map)
	map.Parent = workspace
end

return MapService
