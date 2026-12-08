-- Construit Port Corail (section 3) : île en Terrain au rivage organique (plages en pente, collines, chemins de sable),
-- océan jusqu'à l'horizon, lagon et îlot, puis chaque lieu avec son décor et un grand panneau visible de loin.
-- Les noms (dossiers, pièces, prompts) sont lus par les services et contrôleurs : ne pas les renommer.

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local MapConfig = require(Shared.Config.Map)
local AquariumConfig = require(Shared.Config.Aquarium)
local Layout = require(Shared.Layout)
local P = require(script.Parent.Parent.Map.Props)

local MapService = {}

local C = P.Colors
local G = MapConfig.GroundY
local SEA = MapConfig.SeaLevel
local M = Enum.Material
local rng = Random.new(2026) -- graine fixe : le décor est identique à chaque démarrage

-- Le Terrain lisse affleure 2 studs au-dessus du volume solide rempli (mesuré) : pour un sol à G, on remplit jusqu'à FILL.
-- L'eau, elle, affleure exactement au haut du volume rempli. Et l'eau ne remplace pas un sol déjà posé : on creuse d'abord.
local LIFT = 2
local FILL = G - LIFT

local groundParams = RaycastParams.new()
groundParams.FilterType = Enum.RaycastFilterType.Include
groundParams.IgnoreWater = true

-- Hauteur du sol (Terrain seul, fond marin compris) à la verticale de pos.
-- Sert à poser sur les pentes, les collines et le fond le décor qui n'est pas sur un sol plat à G.
local function groundHit(pos: Vector3): RaycastResult?
	groundParams.FilterDescendantsInstances = { workspace.Terrain }
	return workspace:Raycast(Vector3.new(pos.X, 200, pos.Z), Vector3.new(0, -400, 0), groundParams)
end

local function groundY(pos: Vector3): number
	local hit = groundHit(pos)
	return if hit then hit.Position.Y else pos.Y
end

-- Au démarrage du serveur, les rayons ne voient le Terrain tout juste rempli qu'après quelques images :
-- on attend que le sol de la place réponde avant de poser le décor dessus.
local function waitForTerrain()
	local probe = Layout.zone("Spawn").Position
	local deadline = os.clock() + 10
	while not groundHit(probe) do
		if os.clock() > deadline then
			warn("[MapService] Le Terrain ne répond pas aux rayons : décor posé à la hauteur par défaut")
			return
		end
		task.wait()
	end
end

local function onGround(pos: Vector3): CFrame
	return CFrame.new(pos.X, groundY(pos), pos.Z)
end

-- Collines (angle, distance au centre, rayon) : placées hors des lieux, chemins et parcelles (vérifié sur plan).
local HILLS = {
	{ -118, 288, 24 }, { -165, 292, 20 }, { 125, 240, 22 }, { 162, 318, 16 }, { -78, 305, 22 }, { 80, 300, 22 },
	{ 38, 322, 16 }, { -38, 314, 14 }, { -160, 200, 18 }, { 118, 185, 16 }, { -40, 175, 12 }, { 40, 175, 12 },
}
-- Encombrement au sol de chaque lieu (studs) et longueur qui avance dans la mer (ponton, jetée).
local EXTENT = { Spawn = 60, Lighthouse = 20, Hatchery = 36, Pier = 16, TidePools = 44, DiveDock = 22, PublicAquarium = 48, TradeDock = 28 }
local OUTWARD = { Pier = 85, DiveDock = 60 }

-- Rayon du rivage selon l'angle : ondulations douces, jamais plus près que l'Aquarium Public ne le permet.
local function coast(angle: number): number
	local a = math.rad(angle)
	return MapConfig.IslandRadius + 12 + 9 * math.sin(3 * a + 0.5) + 5 * math.sin(7 * a + 2)
end

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

-- Distance (au sol) entre pos et le segment radial [r0, r1] à l'angle donné.
local function distToRadial(pos: Vector3, angle: number, r0: number, r1: number): number
	local dir = Vector3.new(math.sin(math.rad(angle)), 0, -math.cos(math.rad(angle)))
	local p = flat(pos)
	return (p - dir * math.clamp(p:Dot(dir), r0, r1)).Magnitude
end

-- Vrai si un décor de rayon margin posé en pos ne gêne ni lieu, ni chemin, ni parcelle, ni lagon, ni colline.
local function isFree(pos: Vector3, margin: number): boolean
	local p = flat(pos)
	local r = p.Magnitude
	if r < MapConfig.LagoonRadius + 18 or math.abs(r - MapConfig.PathRadius) < MapConfig.PathWidth / 2 + margin then
		return false
	end
	for name, zone in MapConfig.Zones do
		local extent = EXTENT[name]
		if extent then
			if (p - flat(Layout.point(zone.angle, zone.radius))).Magnitude < extent + margin
				or distToRadial(p, zone.angle, MapConfig.PathRadius, zone.radius + (OUTWARD[name] or 0)) < 7 + margin then
				return false
			end
		end
	end
	for i, angle in MapConfig.PlotAngles do
		if (p - flat(Layout.plot(i).Position)).Magnitude < 44 + margin
			or distToRadial(p, angle, MapConfig.PathRadius, MapConfig.PlotRadius) < 6 + margin then
			return false
		end
	end
	for _, hill in HILLS do
		if (p - flat(Layout.point(hill[1], hill[2]))).Magnitude < hill[3] + margin then
			return false
		end
	end
	return true
end

---------------------------------------------------------------- Terrain

-- Remplit un grand carré par tuiles (une seule FillBlock géante peut dépasser la taille de région autorisée).
local function fillTiles(half: number, y0: number, y1: number, material: Enum.Material)
	local tile = 256
	for x = -half, half - tile, tile do
		for z = -half, half - tile, tile do
			workspace.Terrain:FillBlock(CFrame.new(x + tile / 2, (y0 + y1) / 2, z + tile / 2), Vector3.new(tile, y1 - y0, tile), material)
		end
	end
end

-- Bande de sol affleurante (chemin) : remplace la rangée de voxels du dessus, de FILL-4 à FILL (surface à G).
local function strip(from: Vector3, to: Vector3, width: number, material: Enum.Material)
	local length = (to - from).Magnitude
	workspace.Terrain:FillBlock(CFrame.lookAt(from, to) * CFrame.new(0, -LIFT - 2, -length / 2), Vector3.new(width, 4, length + width / 2), material)
end

local function disc(center: Vector3, radius: number, material: Enum.Material)
	workspace.Terrain:FillCylinder(CFrame.new(center.X, FILL - 2, center.Z), 4, radius, material)
end

-- Pilotis vertical sous un ponton : du haut (top) jusqu'au sol ou au fond marin réel, sans s'y enfoncer.
local function piling(at: Vector3, top: number, diameter: number, parent: Instance)
	local bottom = groundY(at)
	if top - bottom > 0.5 then
		P.cylinder("Piling", CFrame.new(at.X, (top + bottom) / 2, at.Z), top - bottom, diameter, C.darkWood, parent, { Material = M.Wood })
	end
end

-- Textures de sol maison : une MaterialVariant par matériau dont l'image est renseignée dans MapConfig.Ground.
local function applyGroundTextures(terrain: Terrain)
	local MaterialService = game:GetService("MaterialService")
	for name, tex in MapConfig.Ground do
		if tex.color ~= "" then
			local ok, err = pcall(function()
				local variant = Instance.new("MaterialVariant")
				variant.Name = "PortCorail" .. name
				variant.BaseMaterial = M[name]
				variant.ColorMap = tex.color
				if tex.normal ~= "" then
					variant.NormalMap = tex.normal
				end
				variant.StudsPerTile = tex.studs
				variant.Parent = MaterialService
				MaterialService:SetBaseMaterialOverride(M[name], variant.Name)
				terrain:SetMaterialColor(M[name], Color3.new(1, 1, 1)) -- l'image porte déjà ses couleurs
			end)
			if not ok then
				warn("Texture de sol " .. name .. " non appliquée : " .. tostring(err))
			end
		end
	end
end

local function buildTerrain()
	local terrain = workspace.Terrain
	-- Océan : plateau peu profond jusqu'à l'horizon, plus profond autour de l'île (épave, plongée)
	-- (fond réel : SEA-6 sur le plateau, SEA-22 dans la fosse ; le décor sous-marin est posé dessus avec groundY)
	fillTiles(2048, SEA - 8, SEA, M.Water)
	fillTiles(2048, SEA - 12, SEA - 8, M.Sand)
	fillTiles(768, SEA - 28, SEA, M.Air) -- creuse le plateau : sinon son sable reste et cache l'épave et le récif
	fillTiles(768, SEA - 24, SEA, M.Water)
	fillTiles(768, SEA - 28, SEA - 24, M.Sand)

	-- Île : socle de sable, puis plages en pente douce tout autour (boules de sable alignées sur le rivage)
	terrain:FillCylinder(CFrame.new(0, (SEA - 26 + FILL) / 2, 0), FILL - SEA + 26, 330, M.Sand)
	for angle = 0, 356, 4 do
		local edge = coast(angle) - 16
		local r = 322
		while true do
			terrain:FillBall(Layout.point(angle, math.min(r, edge)) - Vector3.new(0, 38 + LIFT, 0), 38, M.Sand)
			if r >= edge then
				break
			end
			r += 10
		end
	end
	-- Pelouse au centre, bord irrégulier qui suit le rivage
	terrain:FillCylinder(CFrame.new(0, FILL - 2, 0), 4, 280, M.Grass)
	for angle = 0, 354, 6 do
		disc(Layout.point(angle, coast(angle) - 60), 24, M.Grass)
	end
	for _, hill in HILLS do
		terrain:FillBall(Layout.point(hill[1], hill[2]) - Vector3.new(0, hill[3] * 0.6 + LIFT, 0), hill[3], M.Grass)
	end

	-- Lagon peu profond, plage autour, eau au ras de la plage (G), îlot central 2 studs au-dessus de l'eau.
	-- Les cylindres de Terrain s'arrondissent par tranches de 4 studs : on remplit trop haut, puis un FillBlock d'air
	-- (précis, lui) rabote tout au-dessus de G : l'eau affleure à G, et le sable de l'îlot à G + LIFT.
	local lagoon = MapConfig.LagoonRadius
	disc(Vector3.zero, lagoon + 16, M.Sand)
	terrain:FillCylinder(CFrame.new(0, G + 4, 0), 20, lagoon, M.Air) -- cuvette
	terrain:FillCylinder(CFrame.new(0, G - 4, 0), 12, lagoon, M.Water)
	terrain:FillCylinder(CFrame.new(0, FILL - 4, 0), 8, MapConfig.IsletRadius + 8, M.Sand) -- pied de l'îlot (mesuré : fond du lagon à G - 4 autour)
	terrain:FillCylinder(CFrame.new(0, FILL - 1, 0), 6, MapConfig.IsletRadius + 3, M.Sand) -- assez large pour le salon VIP
	terrain:FillBlock(CFrame.new(0, G + 10, 0), Vector3.new(2 * lagoon, 20, 2 * lagoon), M.Air)

	-- Chemins de sable : anneau autour du lagon, embranchements vers chaque lieu et chaque parcelle
	local ring = MapConfig.PathRadius
	for i = 0, 47 do
		strip(Layout.point(i * 7.5, ring), Layout.point((i + 1) * 7.5, ring), MapConfig.PathWidth, M.Sandstone)
	end
	for name, zone in MapConfig.Zones do
		if EXTENT[name] then
			strip(Layout.point(zone.angle, ring), Layout.point(zone.angle, zone.radius), MapConfig.PathWidth - 2, M.Sandstone)
		end
	end
	for _, angle in MapConfig.PlotAngles do
		strip(Layout.point(angle, ring), Layout.point(angle, MapConfig.PlotRadius - 26), 10, M.Sandstone)
		-- sous le plancher : pas de pelouse, ses brins d'herbe traverseraient le plancher et cacheraient le bas des objets
		terrain:FillBlock(Layout.facingCenter(angle, MapConfig.PlotRadius) * CFrame.new(0, -LIFT - 2, 0), Vector3.new(AquariumConfig.PlotSize, 4, AquariumConfig.PlotSize), M.Sandstone)
	end

	-- Places pavées, sable des bassins, rocher du phare
	local plazas = {
		{ "Spawn", 44, M.Pavement }, { "Hatchery", 32, M.Pavement }, { "PublicAquarium", 46, M.Pavement },
		{ "TradeDock", 26, M.Pavement }, { "TidePools", 42, M.Sand }, { "DiveDock", 16, M.Sand },
	}
	for _, plaza in plazas do
		disc(Layout.zone(plaza[1]).Position, plaza[2], plaza[3])
	end
	-- Rochers au pied du phare, en couronne : le socle reste posé à plat sur le sol, les rochers l'entourent
	local lighthouse = Layout.zone("Lighthouse")
	for k = 0, 6 do
		local a = k * math.pi * 2 / 7 + 0.4
		terrain:FillBall((lighthouse * CFrame.new(math.cos(a) * 11, -LIFT - 2, math.sin(a) * 11)).Position, 4.5 + (k % 3) * 0.5, M.Rock)
	end
	local pools = Layout.zone("TidePools")
	for k = 0, 9 do
		local a = k * math.pi / 5 + 0.3
		terrain:FillBall((pools * CFrame.new(math.cos(a) * 44, -3 - LIFT, math.sin(a) * 44)).Position, rng:NextNumber(5, 8), M.Rock)
	end

	terrain:SetMaterialColor(M.Grass, Color3.fromRGB(116, 196, 92))
	terrain:SetMaterialColor(M.Sand, Color3.fromRGB(242, 224, 170))
	terrain:SetMaterialColor(M.Sandstone, Color3.fromRGB(226, 196, 150))
	terrain:SetMaterialColor(M.Pavement, Color3.fromRGB(214, 206, 192))
	terrain:SetMaterialColor(M.Rock, Color3.fromRGB(140, 134, 124))
	applyGroundTextures(terrain)
	terrain.WaterColor = Color3.fromRGB(40, 200, 210)
	terrain.WaterTransparency = 0.55
	terrain.WaterReflectance = 0.5
	terrain.WaterWaveSize = 0.12
	terrain.WaterWaveSpeed = 8
	pcall(function()
		terrain.Decoration = true -- brins d'herbe (selon la version, la propriété peut être verrouillée)
	end)
	local clouds = Instance.new("Clouds")
	clouds.Cover = 0.45
	clouds.Density = 0.6
	clouds.Parent = terrain
end

-- Bordure invisible à BorderDistance studs du rivage.
local function buildBorder(map: Instance)
	local f = P.folder("Border", map)
	local d = MapConfig.IslandRadius + MapConfig.BorderDistance
	for _, dir in { Vector3.xAxis, -Vector3.xAxis, Vector3.zAxis, -Vector3.zAxis } do
		P.part({ Name = "Wall", Size = Vector3.new(4, 400, d * 2 + 8), Transparency = 1,
			CFrame = CFrame.lookAt(dir * d, Vector3.zero) * CFrame.Angles(0, math.rad(90), 0), Parent = f })
	end
end

---------------------------------------------------------------- Lieux

-- Panneau d'affichage en bois : poteaux, fond en liège encadré, toit à deux pentes, feuilles épinglées sur les deux faces.
local function noticeBoard(boardCf: CFrame, roofColor: Color3, parent: Instance)
	for _, x in { -6.5, 6.5 } do
		P.part({ Name = "Post", Size = Vector3.new(0.9, 10, 0.9), Color = C.wood, CFrame = boardCf * CFrame.new(x, 0, 0), Parent = parent })
	end
	P.part({ Name = "Cork", Size = Vector3.new(12.1, 7, 0.6), Color = Color3.fromRGB(196, 150, 104), Material = M.Fabric,
		CFrame = boardCf * CFrame.new(0, 0, 0), Parent = parent })
	for _, y in { -3.6, 3.6 } do
		P.part({ Name = "Frame", Size = Vector3.new(12.1, 0.4, 0.9), Color = C.darkWood, CFrame = boardCf * CFrame.new(0, y, 0), Parent = parent })
	end
	for _, z in { -1, 1 } do
		P.part({ Name = "Roof", Size = Vector3.new(15, 0.5, 2.2), Color = roofColor,
			CFrame = boardCf * CFrame.new(0, 5.5, z * 0.95) * CFrame.Angles(math.rad(z * 28), 0, 0), Parent = parent })
	end
	P.part({ Name = "RoofRidge", Shape = Enum.PartType.Cylinder, Size = Vector3.new(15.2, 0.5, 0.5), Color = C.white,
		CFrame = boardCf * CFrame.new(0, 6.05, 0), Parent = parent })
	for k = 1, 6 do
		local x = -4.5 + ((k - 1) % 3) * 4.5
		local y = if k <= 3 then 1.6 else -1.6
		for _, z in { -0.36, 0.36 } do
			P.part({ Name = "Note", Size = Vector3.new(2.6, 2.4, 0.1), CanCollide = false,
				Color = if k % 2 == 0 then C.white else Color3.fromRGB(255, 240, 190),
				CFrame = boardCf * CFrame.new(x, y, z) * CFrame.Angles(0, 0, math.rad((k % 3 - 1) * 6)), Parent = parent })
		end
	end
end

local function invisibleAnchor(cf: CFrame, parent: Instance)
	return P.part({ Name = "MarkerAnchor", Size = Vector3.one, Transparency = 1, CanCollide = false, CanQuery = false, CFrame = cf, Parent = parent })
end

local function buildSpawn(map: Instance)
	local f = P.folder("PlaceDuPhare", map)
	local cf = Layout.zone("Spawn")

	-- Rose des vents en mosaïque, fontaine baleine au centre
	P.cylinder("Mosaic", cf * CFrame.new(0, 0.1, 0), 0.2, 36, C.stone, f)
	P.cylinder("MosaicRing", cf * CFrame.new(0, 0.15, 0), 0.2, 33, C.turquoise, f)
	P.cylinder("MosaicInner", cf * CFrame.new(0, 0.2, 0), 0.2, 30, C.stone, f)
	for k = 0, 7 do
		P.part({ Name = "MosaicRay", Size = Vector3.new(if k % 2 == 0 then 2 else 1.2, 0.2, 13), Color = if k % 2 == 0 then C.coral else C.gold,
			CFrame = cf * CFrame.new(0, 0.25, 0) * CFrame.Angles(0, k * math.pi / 4, 0) * CFrame.new(0, 0, -9), Parent = f })
	end
	local whaleBlue = Color3.fromRGB(80, 130, 190)
	P.cylinder("FountainBasin", cf * CFrame.new(0, 1.2, 0), 2.4, 18, C.stone, f)
	P.cylinder("FountainWater", cf * CFrame.new(0, 2.25, 0), 0.4, 16, C.turquoise, f,
		{ Material = M.Glass, Transparency = 0.25, CanCollide = false })
	P.cylinder("FountainPillar", cf * CFrame.new(0, 4.5, 0), 5, 2.6, C.stone, f)
	P.cylinder("FountainBowl", cf * CFrame.new(0, 7.2, 0), 0.8, 7, C.stone, f)
	P.ball("FountainWhale", cf * CFrame.new(0, 9.6, 0), Vector3.new(5, 4, 8), whaleBlue, f)
	P.part({ Name = "WhaleTail", Size = Vector3.new(4.5, 0.4, 1.8), Color = whaleBlue,
		CFrame = cf * CFrame.new(0, 11, 4.4) * CFrame.Angles(math.rad(35), 0, 0), Parent = f })
	for _, x in { -1.3, 1.3 } do
		P.ball("WhaleEye", cf * CFrame.new(x, 10.1, -3.2), Vector3.new(0.6, 0.6, 0.6), Color3.fromRGB(30, 30, 40), f)
	end
	local spout = P.part({ Name = "Spout", Size = Vector3.one, Transparency = 1, CanCollide = false, CanQuery = false,
		CFrame = cf * CFrame.new(0, 11.8, -1), Parent = f })
	local jet = Instance.new("ParticleEmitter")
	jet.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	jet.Color = ColorSequence.new(Color3.fromRGB(200, 240, 255))
	jet.Size = NumberSequence.new(0.5, 0.2)
	jet.Speed = NumberRange.new(14, 18)
	jet.SpreadAngle = Vector2.new(8, 8)
	jet.Acceleration = Vector3.new(0, -30, 0)
	jet.Lifetime = NumberRange.new(1, 1.3)
	jet.Rate = 40
	jet.Parent = spout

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

	-- Arche d'entrée « Port Corail » côté lagon. Basse (enseigne vers 11 studs) : depuis le spawn, elle se
	-- découpe juste au-dessus du personnage, sous les monnaies du HUD, au lieu de passer derrière elles.
	-- Pas de panneau flottant : l'enseigne dit déjà « PORT CORAIL ».
	local gate = cf * CFrame.new(0, 0, -40)
	for _, x in { -12, 12 } do
		P.cylinder("ArchPillar", gate * CFrame.new(x, 6, 0), 12, 2.6, C.white, f)
		for _, y in { 3, 9 } do
			P.cylinder("ArchBand", gate * CFrame.new(x, y, 0), 1.2, 2.9, C.coral, f)
		end
		P.ball("ArchTop", gate * CFrame.new(x, 13.4, 0), Vector3.new(3, 3, 3), C.gold, f)
	end
	local archSign = P.part({ Name = "ArchSign", Size = Vector3.new(28, 4, 1), Color = C.navy, CFrame = gate * CFrame.new(0, 11, 0), Parent = f })
	P.sign(archSign, "PORT CORAIL", Enum.NormalId.Front, C.gold)
	P.sign(archSign, "PORT CORAIL", Enum.NormalId.Back, C.gold)
	for _, offset in { Vector3.new(-25, 0, -25), Vector3.new(25, 0, -25), Vector3.new(-31, 0, 18), Vector3.new(31, 0, 18) } do
		P.lamp(cf * CFrame.new(offset), f)
	end
	for _, spot in { { 14, -6 }, { 14, 8 }, { -14, -6 }, { -14, 8 } } do
		P.bench(cf * CFrame.new(spot[1], 0.3, spot[2]) * CFrame.Angles(0, math.rad(if spot[1] > 0 then 90 else -90), 0), f)
	end

	-- Le Phare, rayé blanc et corail, sur son rocher
	local lighthouse = Layout.zone("Lighthouse")
	local lf = P.folder("Lighthouse", f)
	P.cylinder("Foundation", lighthouse * CFrame.new(0, 3, 0), 6, 14, C.rock, lf, { Material = M.Rock })
	for i = 0, 6 do
		P.cylinder("Stripe" .. i, lighthouse * CFrame.new(0, 10.5 + i * 9, 0), 9, 12 - i * 0.6,
			if i % 2 == 0 then C.white else C.coral, lf)
	end
	P.part({ Name = "Door", Size = Vector3.new(3, 5, 0.4), Color = C.navy, CFrame = lighthouse * CFrame.new(0, 8.5, -6.05), Parent = lf })
	for _, w in { { 28, 5.45 }, { 46, 4.85 } } do
		P.part({ Name = "Window", Size = Vector3.new(1.6, 2.2, 0.3), Color = C.navy, CFrame = lighthouse * CFrame.new(0, w[1], -w[2]), Parent = lf })
	end
	P.cylinder("Gallery", lighthouse * CFrame.new(0, 69.5, 0), 1, 14, C.navy, lf)
	for k = 0, 11 do
		local a = k * math.pi / 6
		P.part({ Name = "Railing", Size = Vector3.new(0.3, 2.4, 0.3), Color = C.white,
			CFrame = lighthouse * CFrame.new(math.cos(a) * 6.6, 71.2, math.sin(a) * 6.6), Parent = lf })
	end
	P.cylinder("LanternGlass", lighthouse * CFrame.new(0, 73, 0), 6, 7, Color3.fromRGB(255, 245, 200), lf,
		{ Material = M.Glass, Transparency = 0.4, CanCollide = false })
	local lamp = P.ball("Lamp", lighthouse * CFrame.new(0, 73, 0), Vector3.new(4.5, 4.5, 4.5), Color3.fromRGB(255, 240, 180), lf,
		{ Material = M.Neon })
	P.nightLight(lamp, P.light(lamp, Color3.fromRGB(255, 230, 170), 60, 2))
	game:GetService("CollectionService"):AddTag(lamp, "LighthouseLamp") -- faisceau tournant la nuit (client)
	for k, d in { 9, 7, 5, 3 } do
		P.cylinder("LanternRoof", lighthouse * CFrame.new(0, 75.5 + k * 1.1, 0), 1.1, d, C.coral, lf)
	end
	P.ball("Finial", lighthouse * CFrame.new(0, 81.5, 0), Vector3.new(1.6, 1.6, 1.6), C.gold, lf)
	P.marker(lamp, "🗼", MapConfig.Zones.Lighthouse.name, 14)

	-- Roue de la Fortune (Phase 2), face à la place : disque doré, parts colorées, pointeur, pieds
	local wheelCf = lighthouse * CFrame.new(-16, 9, -6)
	local wheel = P.part({ Name = "FortuneWheel", Shape = Enum.PartType.Cylinder, Size = Vector3.new(1.5, 16, 16), Color = C.gold,
		CFrame = wheelCf * CFrame.Angles(0, math.rad(90), 0), Parent = f })
	local wheelColors = { C.coral, C.turquoise, C.white, C.pink }
	for k = 1, 8 do
		P.part({ Name = "WheelSlice", Size = Vector3.new(3, 6.5, 0.2), Color = wheelColors[(k - 1) % 4 + 1], CanCollide = false,
			CFrame = wheelCf * CFrame.new(0, 0, -0.85) * CFrame.Angles(0, 0, k * math.pi / 4) * CFrame.new(0, 3.8, 0), Parent = f })
	end
	P.ball("WheelHub", wheelCf * CFrame.new(0, 0, -1), Vector3.new(2.4, 2.4, 2.4), C.gold, f)
	P.part({ Name = "WheelPointer", Size = Vector3.new(1, 2.2, 0.4), Color = C.coral, CFrame = wheelCf * CFrame.new(0, 8.6, -1.1), Parent = f })
	for _, side in { -1, 1 } do
		P.part({ Name = "WheelLeg", Size = Vector3.new(1, 10, 1), Color = C.wood,
			CFrame = wheelCf * CFrame.new(side * 2.5, -4, 1) * CFrame.Angles(0, 0, math.rad(side * 15)), Parent = f })
	end
	P.label(wheel, "Roue de la Fortune", 10, 90)
	P.prompt(wheel, "WheelPrompt", "Tourner la roue", "Roue du Phare", 16)

	-- Tableau des Quêtes et Calendrier des Marées, tournés vers la fontaine
	local boardCf = cf * CFrame.new(-28, 5, 0) * CFrame.Angles(0, math.rad(-90), 0)
	local board = P.part({ Name = "QuestBoard", Size = Vector3.new(12, 8, 1), Color = Color3.fromRGB(196, 150, 100),
		Material = M.WoodPlanks, CFrame = boardCf, Parent = f })
	noticeBoard(boardCf, C.coral, f)
	P.label(board, "📜 Tableau des Quêtes", 8, 80)
	P.prompt(board, "QuestPrompt", "Voir les quêtes", "Capitaine Marlin")
	P.npc("Capitaine Marlin", cf * CFrame.new(-23, 0, 7) * CFrame.Angles(0, math.rad(-90), 0), C.navy, f, C.white)
	local calendarCf = cf * CFrame.new(28, 5, 0) * CFrame.Angles(0, math.rad(90), 0)
	local calendar = P.part({ Name = "TideCalendar", Size = Vector3.new(12, 8, 1), Color = C.turquoise, CFrame = calendarCf, Parent = f })
	noticeBoard(calendarCf, C.navy, f)
	P.label(calendar, "🌊 Calendrier des Marées", 8, 80)
	P.prompt(calendar, "CalendarPrompt", "Voir", "Calendrier des Marées")

	-- Bouteille des codes, à moitié enfoncée dans un tas de sable avec des coquillages
	P.ball("SandPile", cf * CFrame.new(20, 0.4, 22), Vector3.new(7, 2, 7), C.sand, f)
	-- (le cul de la bouteille inclinée touche le sol, sans passer dessous)
	local bottle = P.cylinder("CodesBottle", cf * CFrame.new(20, 4.4, 22) * CFrame.Angles(math.rad(20), 0, 0), 8, 3.5,
		Color3.fromRGB(120, 200, 150), f, { Material = M.Glass, Transparency = 0.3 })
	P.cylinder("Cork", cf * CFrame.new(20, 4.4, 22) * CFrame.Angles(math.rad(20), 0, 0) * CFrame.new(0, 4.4, 0), 1, 1.6, C.wood, f)
	for k = 1, 3 do
		P.ball("Shell", cf * CFrame.new(17 + k * 1.6, 1.2, 25), Vector3.new(1, 0.5, 1), if k == 2 then C.pink else C.pearl, f)
	end
	P.label(bottle, "🍾 Codes", 6, 60)
	P.prompt(bottle, "CodesPrompt", "Entrer un code", "Bouteille à la mer")

	-- Classements (LeaderboardService y peint les listes) : cadres dorés sous un petit toit
	-- deux de chaque côté : le phare et la Roue de la Fortune restent visibles depuis la place
	for i, title in { "Plus riches", "Plus grande collection", "Aquarium le plus aimé (semaine)", "Plus gros spécimen" } do
		local lbCf = cf * CFrame.new(({ -42, -26, 26, 42 })[i], 10, 34)
		local lb = P.part({ Name = "Leaderboard" .. i, Size = Vector3.new(14, 16, 1), Color = Color3.fromRGB(26, 56, 100), CFrame = lbCf, Parent = f })
		P.part({ Name = "Frame", Size = Vector3.new(15, 17, 0.6), Color = C.gold, CFrame = lbCf, Parent = f })
		for _, x in { -7.5, 7.5 } do
			P.part({ Name = "Post", Size = Vector3.new(1, 20, 1), Color = C.wood, CFrame = lbCf * CFrame.new(x, 0, 0), Parent = f })
		end
		P.part({ Name = "Roof", Size = Vector3.new(17, 0.6, 3), Color = C.coral, CFrame = lbCf * CFrame.new(0, 10.3, 0), Parent = f })
		P.label(lb, title, 12, 100)
	end
end

local function buildHatchery(map: Instance)
	local f = P.folder("Hatchery", map)
	local cf = Layout.zone("Hatchery")
	-- Coquille de nautile géante derrière le comptoir : corps nacré et spirale en relief
	local shell = P.ball("NautilusShell", cf * CFrame.new(0, 15, 42), Vector3.new(34, 30, 26), C.pearl, f)
	for k = 0, 5 do
		local t = k * math.rad(70)
		local r = 11 * 0.78 ^ k
		local s = 14 * 0.8 ^ k
		P.ball("ShellCoil", cf * CFrame.new(math.cos(t) * r, 15 + math.sin(t) * r, 29.5 + k * 0.4), Vector3.new(s, s, s * 0.5),
			if k % 2 == 0 then C.pink else C.pearl, f)
	end
	P.marker(shell, "🥚", MapConfig.Zones.Hatchery.name, 17) -- juste au-dessus du coquillage (haut à 15 + 15)

	-- Comptoir de Perla sous un auvent rose, horloge de réassort au-dessus
	local counter = P.stall(cf * CFrame.new(0, 0, 6), "EggCounter", C.pink, C.white, f, 16)
	P.prompt(counter, "ShopPrompt", "Acheter des œufs", "Perla", 14)
	P.part({ Name = "ClockPillar", Size = Vector3.new(1, 9, 1), Color = C.white, CFrame = cf * CFrame.new(0, 4.5, 12.9), Parent = f })
	P.part({ Name = "ClockFrame", Size = Vector3.new(7.2, 7.2, 0.4), Color = C.navy, CFrame = cf * CFrame.new(0, 12, 12.5), Parent = f })
	P.part({ Name = "RestockClock", Size = Vector3.new(6, 6, 0.5), Color = Color3.fromRGB(255, 246, 222), CFrame = cf * CFrame.new(0, 12, 12), Parent = f })
	P.npc("Perla", cf * CFrame.new(0, 0, 10), Color3.fromRGB(255, 150, 200), f)

	-- Vitrine des œufs Robux
	P.part({ Name = "ShowcaseBase", Size = Vector3.new(6.6, 0.6, 3.6), Color = C.gold, CFrame = cf * CFrame.new(-12, 0.3, 4), Parent = f })
	local showcase = P.part({ Name = "RobuxEggShowcase", Size = Vector3.new(6, 5, 3), Material = M.Glass, Transparency = 0.6,
		Color = Color3.fromRGB(220, 240, 255), CFrame = cf * CFrame.new(-12, 3.1, 4), Parent = f })
	for k, color in { C.gold, Color3.fromRGB(170, 120, 255) } do
		P.ball("ShowcaseEgg", cf * CFrame.new(-13.5 + (k - 1) * 3, 2.2, 4), Vector3.new(1.8, 2.3, 1.8), color, f, { Material = M.Neon })
	end
	P.label(showcase, "✨ Œufs rares", 4, 50)

	-- Coins Décorations et Améliorations
	local deco = P.stall(cf * CFrame.new(-12, 0, 18), "DecorationCorner", C.leaf, C.white, f, 7)
	P.prompt(deco, "DecoShopPrompt", "Décorations", "Boutique de décorations")
	P.label(deco, "🌿 Décorations", 9, 80)
	local upgrade = P.stall(cf * CFrame.new(12, 0, 18), "UpgradeCorner", C.turquoise, C.white, f, 7)
	P.prompt(upgrade, "UpgradePrompt", "Améliorations", "Boutique d'améliorations")
	P.label(upgrade, "⚙️ Améliorations", 9, 80)

	-- Œufs exposés sur socles, lampadaires, fleurs
	local eggColors = { C.pink, C.turquoise, C.gold, Color3.fromRGB(170, 120, 255) }
	for k, pos in { Vector3.new(-22, 0, -4), Vector3.new(22, 0, -4), Vector3.new(-22, 0, 10), Vector3.new(22, 0, 10) } do
		P.cylinder("Pedestal", cf * CFrame.new(pos) * CFrame.new(0, 1, 0), 2, 3, C.stone, f)
		P.ball("DisplayEgg", cf * CFrame.new(pos) * CFrame.new(0, 3.3, 0), Vector3.new(2.2, 2.8, 2.2), eggColors[k], f)
	end
	for _, x in { -16, 16 } do
		P.lamp(cf * CFrame.new(x, 0, -20), f)
		P.flowers(cf * CFrame.new(x * 1.3, 0, 24), f, rng)
	end
end

local function buildPier(map: Instance)
	local f = P.folder("Pier", map)
	local zone = MapConfig.Zones.Pier
	local start = Layout.point(zone.angle, zone.radius - 10)
	local finish = Layout.point(zone.angle, zone.radius + 75)
	local length = (finish - start).Magnitude
	local axis = CFrame.lookAt(start, finish) -- -Z vers le large
	local cf = axis * CFrame.new(0, 0, -length / 2)
	local deck = P.part({ Name = "Deck", Size = Vector3.new(10, 1, length), Material = M.WoodPlanks, Color = C.lightWood,
		CFrame = cf * CFrame.new(0, 0.5, 0), Parent = f })
	P.marker(deck, "🎣", zone.name, 14)
	local tip = axis * CFrame.new(0, 0, -length - 5)
	P.part({ Name = "EndDeck", Size = Vector3.new(20, 1, 12), Material = M.WoodPlanks, Color = C.lightWood,
		CFrame = tip * CFrame.new(0, 0.5, 0), Parent = f })

	-- Pilotis jusqu'au sol ou au fond, corde le long des bords
	for z = -length / 2, length / 2, 10 do
		for _, side in { -1, 1 } do
			piling((cf * CFrame.new(side * 5.2, 0, z)).Position, G + 1.5, 1.3, f)
			P.part({ Name = "RailPost", Size = Vector3.new(0.5, 3, 0.5), Color = C.darkWood, CFrame = cf * CFrame.new(side * 4.7, 2.5, z), Parent = f })
		end
	end
	for _, side in { -1, 1 } do
		P.part({ Name = "Rope", Size = Vector3.new(0.3, 0.3, length), Color = C.white, CanCollide = false,
			CFrame = cf * CFrame.new(side * 4.7, 3.6, 0), Parent = f })
	end

	-- 10 postes de pêche marqués par des bouées (FishingService les lit)
	for i = 1, 10 do
		local side = if i % 2 == 0 then 1 else -1
		local z = -40 + (i - 1) // 2 * 12
		local spot = P.buoy(cf * CFrame.new(side * 9, SEA - G + 0.6, z), if i % 2 == 0 then C.white else C.coral, f, "FishingSpot" .. i)
		P.cylinder("BuoyPole", spot.CFrame * CFrame.new(0, 1.8, 0), 2, 0.25, C.white, f)
		P.ball("BuoyLight", spot.CFrame * CFrame.new(0, 2.9, 0), Vector3.new(0.6, 0.6, 0.6), C.gold, f, { Material = M.Neon })
	end

	-- Bout du ponton : lampadaires et banc face au large ; barques amarrées
	for _, x in { -9, 9 } do
		P.lamp(tip * CFrame.new(x, 1, -5), f)
	end
	P.bench(tip * CFrame.new(0, 1, 3), f)

	-- Poste de pêche au bout du ponton : bitte d'amarrage (invite « Pêcher », compte comme une bouée de pêche),
	-- panneau qui explique la pêche, seau d'appâts, caisse de poissons, filet. Le guide y pointe pour « Pêche une prise ».
	local deckTop = tip * CFrame.new(0, 1, 0)
	local post = P.cylinder("FishingSpotPost", deckTop * CFrame.new(5.5, 1, -4), 2, 1.3, C.darkWood, f, { Material = M.Wood })
	P.cylinder("PostCap", deckTop * CFrame.new(5.5, 2.15, -4), 0.3, 1.6, C.navy, f)
	P.cylinder("RodHolder", deckTop * CFrame.new(6.1, 2.2, -4) * CFrame.Angles(math.rad(-25), 0, 0), 1.4, 0.35, C.navy, f)
	P.part({ Name = "HeldRod", Size = Vector3.new(0.2, 7, 0.2), Color = C.lightWood, CanCollide = false,
		CFrame = deckTop * CFrame.new(6.1, 4.8, -5.4) * CFrame.Angles(math.rad(-25), 0, 0), Parent = f })
	P.label(post, "🎣 Poste de pêche", 5, 60)
	P.prompt(post, "FishPrompt", "Pêcher", "Poste de pêche", 10)
	-- seau d'appâts avec des vers
	P.cylinder("BaitBucket", deckTop * CFrame.new(3.4, 0.55, -4.6), 1.1, 1.3, C.turquoise, f)
	P.cylinder("BucketRim", deckTop * CFrame.new(3.4, 1.12, -4.6), 0.12, 1.45, C.white, f)
	for k = 1, 2 do
		P.ball("Worm", deckTop * CFrame.new(3.1 + k * 0.3, 1.2, -4.6), Vector3.new(0.5, 0.25, 0.25), C.pink, f, { CanCollide = false })
	end
	-- caisse de la pêche du jour
	P.crate(deckTop * CFrame.new(7.8, 0, -1.6), 2, f)
	for k, color in { C.coral, C.gold } do
		P.ball("CaughtFish", deckTop * CFrame.new(7.4 + k * 0.6, 2.2, -1.6) * CFrame.Angles(0, math.rad(70 + k * 20), 0),
			Vector3.new(0.6, 0.55, 1.4), color, f, { CanCollide = false })
	end
	-- filet étalé et ses flotteurs
	P.part({ Name = "Net", Size = Vector3.new(3.4, 0.08, 2.4), Color = Color3.fromRGB(70, 150, 140), Transparency = 0.35, CanCollide = false,
		CFrame = deckTop * CFrame.new(-5.5, 0.05, -4) * CFrame.Angles(0, math.rad(15), 0), Parent = f })
	for k = 0, 2 do
		P.ball("NetFloat", deckTop * CFrame.new(-7 + k * 1.5, 0.25, -5.1), Vector3.one * 0.45, C.coral, f, { CanCollide = false })
	end
	-- panneau tourné vers le rivage (le joueur arrive par +Z)
	local boardCf = deckTop * CFrame.new(-7, 0, 3.5) * CFrame.Angles(0, math.rad(180 - 20), 0)
	for _, x in { -2.7, 2.7 } do
		P.part({ Name = "BoardPost", Size = Vector3.new(0.4, 4.6, 0.4), Color = C.darkWood, CFrame = boardCf * CFrame.new(x, 2.3, 0), Parent = f })
	end
	local board = P.part({ Name = "FishingBoard", Size = Vector3.new(6, 3, 0.3), Color = C.lightWood, Material = M.WoodPlanks,
		CFrame = boardCf * CFrame.new(0, 3.4, 0), Parent = f })
	P.sign(board, "🎣 PÊCHE\nVise la mer,\nmaintiens puis relâche !", Enum.NormalId.Front, C.darkWood)
	P.boat(axis * CFrame.new(-14, SEA - G - 0.6, -35) * CFrame.Angles(0, math.rad(20), 0), C.turquoise, f)
	P.boat(axis * CFrame.new(15, SEA - G - 0.6, -58) * CFrame.Angles(0, math.rad(-15), 0), C.coral, f)

	-- Échoppe de Papy Ancre au départ du ponton
	P.stall(axis * CFrame.new(-12, 0, 4) * CFrame.Angles(0, math.rad(-90), 0), "RodShop", C.navy, C.white, f, 7)
	for k = 1, 3 do
		P.part({ Name = "Rod", Size = Vector3.new(0.25, 9, 0.25), Color = C.darkWood,
			CFrame = axis * CFrame.new(-15, 4.5, -1 + k * 1.2) * CFrame.Angles(0, 0, math.rad(12)), Parent = f })
	end
	P.barrel(axis * CFrame.new(-12, 0, -4), f)
	P.crate(axis * CFrame.new(-16, 0, 10), 2.5, f)
	local papy = P.npc("Papy Ancre", axis * CFrame.new(-7, 0, 2) * CFrame.Angles(0, math.rad(-90), 0), Color3.fromRGB(60, 90, 140), f, C.coral)
	P.prompt(papy.PrimaryPart, "RodShopPrompt", "Cannes à pêche", "Papy Ancre")
end

local function buildTidePools(map: Instance)
	local f = P.folder("TidePools", map)
	local cf = Layout.zone("TidePools")
	local anchor = P.part({ Name = "Center", Size = Vector3.new(1, 1, 1), Transparency = 1, CanCollide = false, CFrame = cf, Parent = f })
	P.label(anchor, "Bassins à Marée", 14, 400) -- TidePoolService y affiche la marée
	local decor = P.folder("Decor", f)
	P.rock(cf, 9, decor, rng)
	P.rock(cf * CFrame.new(4, 0, 3), 6, decor, rng)
	P.marker(invisibleAnchor(cf * CFrame.new(0, 6, 0), decor), "🦀", MapConfig.Zones.TidePools.name, 14)
	for i = 1, 12 do
		local a = i * math.pi * 2 / 12
		local pos = cf * CFrame.new(math.cos(a) * 28, 0, math.sin(a) * 28)
		P.cylinder("Rock" .. i, pos * CFrame.new(0, 0.7, 0), 1.6, 10, C.rock, f, { Material = M.Rock })
		P.cylinder("Pool" .. i, pos * CFrame.new(0, 1.4, 0), 0.6, 7.5, C.turquoise, f,
			{ Material = M.Glass, Transparency = 0.25, CanCollide = false })
		P.rock(onGround((pos * CFrame.new(math.cos(a) * 6, 0, math.sin(a) * 6)).Position), 2.5, decor, rng)
		if i % 2 == 0 then
			P.starfish(pos * CFrame.new(2.2, 1.7, 1), if i % 4 == 0 then C.coral else C.gold, decor)
		else
			P.seaweed(pos * CFrame.new(-2, 1.1, -1), decor, rng)
		end
	end
end

local function buildWreck(map: Instance)
	local f = P.folder("Wreck", map)
	local dock = Layout.zone("DiveDock")
	-- Cabane de plongée : murs blancs, toit turquoise à deux pans, porte et hublots côté lagon
	local cabin = P.part({ Name = "DiveCabin", Size = Vector3.new(12, 8, 10), Color = Color3.fromRGB(235, 245, 250), Material = M.WoodPlanks,
		CFrame = dock * CFrame.new(0, 4, 4), Parent = f })
	for _, side in { -1, 1 } do
		P.part({ Name = "Roof", Size = Vector3.new(7.4, 0.6, 11.5), Color = C.turquoise,
			CFrame = dock * CFrame.new(side * 3.2, 9.6, 4) * CFrame.Angles(0, 0, math.rad(-side * 25)), Parent = f })
	end
	P.part({ Name = "Door", Size = Vector3.new(3, 5.5, 0.3), Color = C.navy, CFrame = dock * CFrame.new(0, 2.75, -1.1), Parent = f })
	for _, x in { -3.6, 3.6 } do
		P.part({ Name = "Porthole", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.3, 2, 2), Color = C.gold,
			CFrame = dock * CFrame.new(x, 5, -1.1) * CFrame.Angles(0, math.rad(90), 0), Parent = f })
	end
	for k = 1, 3 do
		P.cylinder("OxygenTank", dock * CFrame.new(-8, 1.75, -1 + k * 1.6), 3.5, 1.2, C.gold, f)
	end
	P.cylinder("FlagPole", dock * CFrame.new(8, 6, -2), 12, 0.4, C.white, f)
	local flag = P.part({ Name = "DiveFlag", Size = Vector3.new(0.2, 3, 4.5), Color = Color3.fromRGB(220, 50, 50),
		CFrame = dock * CFrame.new(8, 10.5, 0.4) * CFrame.Angles(0, math.rad(90), 0), Parent = f })
	P.part({ Name = "DiveFlagStripe", Size = Vector3.new(0.25, 0.7, 5.2), Color = C.white, CanCollide = false,
		CFrame = flag.CFrame * CFrame.Angles(math.rad(34), 0, 0), Parent = f })
	P.marker(cabin, "🤿", MapConfig.Zones.DiveDock.name, 10)
	local marina = P.npc("Marina la plongeuse", dock * CFrame.new(0, 0, -4), Color3.fromRGB(40, 180, 200), f)
	P.prompt(marina.PrimaryPart, "DivePrompt", "Plonger", "Marina la plongeuse")

	-- Jetée vers l'épave, bouées qui montrent le chemin
	local jetty = 50
	P.part({ Name = "Jetty", Size = Vector3.new(8, 1, jetty), Material = M.WoodPlanks, Color = C.lightWood,
		CFrame = dock * CFrame.new(0, 0.5, 9 + jetty / 2), Parent = f })
	for z = 12, 9 + jetty, 10 do
		for _, side in { -1, 1 } do
			piling((dock * CFrame.new(side * 4.2, 0, z)).Position, G + 1.5, 1.2, f)
		end
	end
	for _, x in { -3.5, 3.5 } do
		P.lamp(dock * CFrame.new(x, 1, 7 + jetty), f)
	end
	local wreck = Layout.zone("Wreck")
	local jettyEnd = (dock * CFrame.new(0, 0, 9 + jetty)).Position
	for k = 1, 4 do
		local p = jettyEnd:Lerp(wreck.Position, k / 5)
		P.buoy(CFrame.new(p.X, SEA + 0.6, p.Z), if k % 2 == 0 then C.white else C.coral, f)
	end

	-- Galion englouti, posé de travers sur le fond (gîte de 9°) : coque en V qui s'affine vers la proue, brisée au
	-- milieu (on y entre à la nage), cale avec coffres, château de poupe (salle du capitaine, porte fermée à clé).
	-- Le grand mât et sa voile déchirée dépassent de l'eau ; le mât de misaine, cassé, gît à côté.
	local base = CFrame.new(wreck.Position.X, groundY(wreck.Position) + 0.5, wreck.Position.Z) * CFrame.Angles(0, math.rad(30), 0)
	local ship = base * CFrame.Angles(0, 0, math.rad(9))
	-- bois clair et chaud : sous l'eau (et la nuit) les teintes foncées deviennent une masse noire illisible
	local wood = Color3.fromRGB(140, 104, 70)
	local woodDark = Color3.fromRGB(98, 72, 50)
	local woodLight = Color3.fromRGB(172, 132, 90)
	local moss = Color3.fromRGB(70, 110, 80)
	local hull = P.folder("Hull", f)
	-- quille et fond de cale
	P.part({ Name = "Keel", Size = Vector3.new(2, 2, 74), Color = woodDark, Material = M.Wood, CFrame = ship * CFrame.new(0, -0.2, 0), Parent = hull })
	P.part({ Name = "Deck", Size = Vector3.new(14, 1, 64), Color = wood, Material = M.WoodPlanks, CFrame = ship * CFrame.new(0, 0.6, 2),
		Parent = hull })
	-- couples de la coque : largeur selon la position (proue étroite à -Z, poupe large à +Z)
	local stations = { { -30, 9 }, { -20, 18 }, { -10, 23 }, { 0, 25 }, { 10, 25 }, { 20, 24 }, { 30, 22 } }
	for i, st in stations do
		local z, w = st[1], st[2]
		local broken = z == 0 -- la coque est brisée au milieu
		for _, side in { -1, 1 } do
			local tone = if (i + side) % 2 == 0 then wood else woodLight
			-- flanc bas, incliné (forme en V)
			P.part({ Name = "HullLow", Size = Vector3.new(1, 6, 10.4), Color = tone, Material = M.WoodPlanks,
				CFrame = ship * CFrame.new(side * (w * 0.25 + 1.5), 3, z) * CFrame.Angles(0, 0, math.rad(side * 38)), Parent = hull })
			-- flanc haut, presque vertical ; troué au milieu côté bâbord
			if not (broken and side == 1) then
				P.part({ Name = "HullHigh", Size = Vector3.new(1, if broken then 3 else 6, 10.4), Color = tone, Material = M.WoodPlanks,
					CFrame = ship * CFrame.new(side * w / 2, if broken then 6.5 else 8, z) * CFrame.Angles(0, 0, math.rad(side * 6)), Parent = hull })
			end
			-- liston (bande sombre) en haut du flanc
			if not broken then
				P.part({ Name = "Rail", Size = Vector3.new(1.3, 0.7, 10.4), Color = woodDark, Material = M.Wood,
					CFrame = ship * CFrame.new(side * (w / 2 + 0.3), 11, z), Parent = hull })
			end
		end
	end
	-- planches arrachées autour de la brèche
	for k, plank in { { 11, 9, -4, 35 }, { 12, 7, 4, -25 }, { 10.5, 4.5, 2, 60 }, { 6, 9, -1, -50 } } do
		P.part({ Name = "BrokenPlank", Size = Vector3.new(0.8, 5 - k * 0.4, 2.2), Color = if k % 2 == 0 then wood else woodLight, Material = M.WoodPlanks,
			CFrame = ship * CFrame.new(plank[1], plank[2], plank[3]) * CFrame.Angles(math.rad(plank[4]), 0, math.rad(plank[4] * 0.5)), Parent = hull })
	end
	-- côtes du squelette visibles dans la brèche
	for _, z in { -5, 0, 5 } do
		P.part({ Name = "Rib", Size = Vector3.new(1, 9, 1), Color = woodDark, Material = M.Wood,
			CFrame = ship * CFrame.new(12, 6, z) * CFrame.Angles(0, 0, math.rad(12)), Parent = hull })
	end
	-- proue en pointe et beaupré
	P.part({ Name = "Bow", Size = Vector3.new(7, 10, 7), Color = wood, Material = M.WoodPlanks,
		CFrame = ship * CFrame.new(0, 6.2, -35.5) * CFrame.Angles(0, math.rad(45), 0), Parent = hull })
	P.part({ Name = "Bowsprit", Shape = Enum.PartType.Cylinder, Size = Vector3.new(16, 1, 1), Color = woodDark, Material = M.Wood,
		CFrame = ship * CFrame.new(0, 12, -46) * CFrame.Angles(0, math.rad(90), 0) * CFrame.Angles(0, 0, math.rad(-20)), Parent = hull })
	-- ponts partiels à la proue et à la poupe (le milieu reste ouvert sur la cale)
	P.part({ Name = "BowDeck", Size = Vector3.new(14, 0.8, 10), Color = woodLight, Material = M.WoodPlanks,
		CFrame = ship * CFrame.new(0, 10, -30), Parent = hull })
	P.part({ Name = "SternDeck", Size = Vector3.new(22, 0.8, 12), Color = woodLight, Material = M.WoodPlanks,
		CFrame = ship * CFrame.new(0, 10, 24), Parent = hull })
	-- canons qui dépassent des sabords
	for _, spot in { { -1, -12 }, { -1, 12 }, { 1, 18 } } do
		P.part({ Name = "Cannon", Shape = Enum.PartType.Cylinder, Size = Vector3.new(4, 1.2, 1.2), Color = Color3.fromRGB(45, 45, 50), Material = M.Metal,
			CFrame = ship * CFrame.new(spot[1] * 12.5, 8.5, spot[2]), Parent = hull })
	end
	-- coquillages incrustés et mousse sur la coque
	for k = 1, 10 do
		local side = if k % 2 == 0 then -1 else 1
		P.ball("Barnacle", ship * CFrame.new(side * rng:NextNumber(9, 12), rng:NextNumber(2, 9), rng:NextNumber(-28, 28)),
			Vector3.one * rng:NextNumber(0.6, 1.2), if k % 3 == 0 then moss else Color3.fromRGB(190, 185, 170), hull, { Material = M.Slate })
	end
	for _, spot in { { -9, -18 }, { 9, 14 }, { -10, 26 }, { 6, -26 }, { 0, -36 } } do
		P.seaweed(ship * CFrame.new(spot[1], 10.4, spot[2]), hull, rng)
	end
	-- pièces d'or renversées près de la poupe
	for k = 1, 7 do
		P.part({ Name = "GoldCoin", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.2, 0.8, 0.8), Color = C.gold, Material = M.Metal,
			Reflectance = 0.3, CanCollide = false,
			CFrame = ship * CFrame.new(rng:NextNumber(-4, 4), 1.2, 30 + rng:NextNumber(-3, 1)) * CFrame.Angles(0, 0, math.rad(rng:NextNumber(70, 110))),
			Parent = hull })
	end
	-- lumière bleu-vert et particules en suspension
	local glow = P.part({ Name = "WreckLight", Size = Vector3.new(1, 1, 1), Transparency = 1, CanCollide = false,
		CFrame = base * CFrame.new(0, 8, 0), Parent = hull })
	P.light(glow, Color3.fromRGB(80, 220, 200), 45, 1.5)
	local motes = Instance.new("ParticleEmitter")
	motes.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	motes.Color = ColorSequence.new(Color3.fromRGB(180, 255, 240))
	motes.Size = NumberSequence.new(0.2)
	motes.Speed = NumberRange.new(0.3, 1)
	motes.SpreadAngle = Vector2.new(180, 180)
	motes.Lifetime = NumberRange.new(4, 8)
	motes.Rate = 8
	motes.Parent = glow
	-- coffres de cale (gérés par WreckService : la pièce ChestN porte l'invite). Corps en bois, couvercle bombé,
	-- ferrures dorées et serrure, posés sur le fond de cale incliné.
	local chests = P.folder("Chests", f)
	for i = 1, 8 do
		local z = -26 + (i - 1) // 2 * 12
		local x = if i % 2 == 0 then 4.5 else -4.5
		local chest = P.part({ Name = "Chest" .. i, Size = Vector3.new(3, 1.8, 2), Color = Color3.fromRGB(150, 100, 50), Material = M.WoodPlanks,
			CFrame = ship * CFrame.new(x, 2, z) * CFrame.Angles(0, math.rad(if i % 2 == 0 then -15 else 15), 0), Parent = chests })
		P.part({ Name = "Lid", Shape = Enum.PartType.Cylinder, Size = Vector3.new(3, 2, 2), Color = Color3.fromRGB(170, 115, 60),
			Material = M.WoodPlanks, CFrame = chest.CFrame * CFrame.new(0, 0.9, 0), Parent = chest })
		for _, bx in { -1.1, 1.1 } do
			P.part({ Name = "Band", Size = Vector3.new(0.25, 2.95, 2.1), Color = C.gold, Material = M.Metal,
				CFrame = chest.CFrame * CFrame.new(bx, 0.45, 0), Parent = chest })
		end
		P.part({ Name = "Lock", Size = Vector3.new(0.5, 0.6, 0.2), Color = C.gold, Material = M.Metal,
			CFrame = chest.CFrame * CFrame.new(0, 0.6, -1.05), Parent = chest })
	end
	-- château de poupe : salle du capitaine, porte fermée à clé côté cale, hublots à l'arrière, lanterne
	local room = ship * CFrame.new(0, 6, 40)
	P.part({ Name = "CaptainRoom", Size = Vector3.new(24, 12, 14), Color = Color3.fromRGB(110, 80, 55), Material = M.WoodPlanks,
		CFrame = room, Parent = hull })
	P.part({ Name = "CaptainRoof", Size = Vector3.new(25, 1, 15), Color = woodDark, Material = M.Wood,
		CFrame = room * CFrame.new(0, 6.5, 0), Parent = hull })
	for _, x in { -7, 0, 7 } do
		P.part({ Name = "SternWindow", Size = Vector3.new(3.2, 3.2, 0.4), Color = Color3.fromRGB(255, 210, 120), Material = M.Neon,
			Transparency = 0.25, CFrame = room * CFrame.new(x, 1.5, 7.1), Parent = hull })
		P.part({ Name = "WindowFrame", Size = Vector3.new(3.8, 3.8, 0.3), Color = C.gold, Material = M.Metal,
			CFrame = room * CFrame.new(x, 1.5, 7.3), Parent = hull })
	end
	local lantern = P.part({ Name = "SternLantern", Size = Vector3.new(1.2, 1.6, 1.2), Color = Color3.fromRGB(255, 200, 90), Material = M.Neon,
		CFrame = room * CFrame.new(0, 8, 7), Parent = hull })
	P.light(lantern, Color3.fromRGB(255, 190, 100), 18, 1.2)
	local door = P.part({ Name = "CaptainDoor", Size = Vector3.new(5, 8, 0.6), Color = C.gold, Material = M.Metal,
		CFrame = room * CFrame.new(0, -2, -7.3), Parent = hull })
	P.label(door, "Salle du capitaine", 6, 40)
	local doorPrompt = P.prompt(door, "CaptainPrompt", "Ouvrir (1 clé)", "Coffre du capitaine", 12)
	doorPrompt.HoldDuration = 1
	-- coraux et algues autour de l'épave
	local reef = P.folder("Reef", f)
	for _ = 1, 16 do
		local a, d = rng:NextNumber(0, math.pi * 2), rng:NextNumber(24, 48)
		local spot = onGround(Vector3.new(wreck.Position.X + math.cos(a) * d, 0, wreck.Position.Z + math.sin(a) * d))
		if rng:NextNumber() < 0.6 then
			P.coral(spot, reef, rng)
		else
			P.seaweed(spot, reef, rng)
		end
	end
	-- le mât part du pont, penché ; lui et le drapeau dépassent de l'eau
	local mastTop, mastBottom = SEA + 26, base.Position.Y + 0.5
	local mastLength = (mastTop - mastBottom) / math.cos(math.rad(12))
	local mast = P.part({ Name = "Mast", Size = Vector3.new(2, mastLength, 2), Color = Color3.fromRGB(110, 85, 60), Material = M.Wood,
		CFrame = CFrame.new(wreck.Position.X, mastBottom, wreck.Position.Z) * CFrame.Angles(0, 0, math.rad(12)) * CFrame.new(0, mastLength / 2, 0),
		Parent = f })
	-- hune, vergue, voile déchirée (deux lambeaux) et fanion doré en haut du mât
	P.cylinder("CrowsNest", mast.CFrame * CFrame.new(0, mastLength / 2 - 9, 0), 1.6, 5, Color3.fromRGB(95, 72, 52), f, { Material = M.WoodPlanks })
	local yard = P.part({ Name = "Yard", Shape = Enum.PartType.Cylinder, Size = Vector3.new(16, 0.8, 0.8), Color = Color3.fromRGB(95, 72, 52),
		Material = M.Wood, CFrame = mast.CFrame * CFrame.new(0, mastLength / 2 - 15, 0) * CFrame.Angles(0, math.rad(90), math.rad(8)), Parent = f })
	local cloth = Color3.fromRGB(225, 215, 185)
	P.part({ Name = "Sail", Size = Vector3.new(0.2, 7, 9), Color = cloth, CanCollide = false,
		CFrame = yard.CFrame * CFrame.Angles(0, math.rad(-90), 0) * CFrame.new(0, -3.8, -3) * CFrame.Angles(math.rad(6), 0, 0), Parent = f })
	P.part({ Name = "SailTatter", Size = Vector3.new(0.2, 4, 3.5), Color = cloth:Lerp(Color3.new(0.5, 0.45, 0.35), 0.2), CanCollide = false,
		CFrame = yard.CFrame * CFrame.Angles(0, math.rad(-90), 0) * CFrame.new(0, -2.4, 4.5) * CFrame.Angles(math.rad(-14), 0, math.rad(8)), Parent = f })
	P.part({ Name = "Flag", Size = Vector3.new(0.2, 2.6, 4), Color = C.gold, CFrame = mast.CFrame * CFrame.new(0, mastLength / 2 - 1.5, 2), Parent = f })
	-- mât de misaine cassé : moignon sur la proue, le reste couché sur le fond
	P.cylinder("ForemastStump", ship * CFrame.new(0, 14, -26) * CFrame.Angles(0, 0, math.rad(-6)), 8, 1.6, Color3.fromRGB(110, 85, 60), hull,
		{ Material = M.Wood })
	local fallen = onGround((ship * CFrame.new(-22, 0, -20)).Position)
	P.part({ Name = "FallenMast", Shape = Enum.PartType.Cylinder, Size = Vector3.new(30, 1.6, 1.6), Color = Color3.fromRGB(100, 78, 56),
		Material = M.Wood, CFrame = fallen * CFrame.new(0, 0.6, 0) * CFrame.Angles(0, math.rad(70), math.rad(4)), Parent = hull })
	P.marker(mast, "⚓", MapConfig.Zones.Wreck.name, 24)
end

local function buildPublicAquarium(map: Instance)
	local f = P.folder("PublicAquarium", map)
	local cf = Layout.zone("PublicAquarium")
	P.cylinder("Base", cf * CFrame.new(0, 0.6, 0), 1.2, 74, C.white, f, { Material = M.Marble })
	P.cylinder("BaseTrim", cf * CFrame.new(0, 0.3, 0), 0.6, 75.5, C.gold, f)
	P.part({ Name = "Step", Size = Vector3.new(20, 0.8, 3), Color = C.white, Material = M.Marble, CFrame = cf * CFrame.new(0, 0.4, -38.5), Parent = f })
	P.part({ Name = "Step", Size = Vector3.new(20, 0.4, 3), Color = C.white, Material = M.Marble, CFrame = cf * CFrame.new(0, 0.2, -41.5), Parent = f })

	-- Colonnade sous la coupole (entrée ouverte côté lagon)
	for k = 1, 11 do
		local a = k * math.pi / 6
		local col = cf * CFrame.new(math.sin(a) * 31, 0, -math.cos(a) * 31)
		P.part({ Name = "ColumnBase", Size = Vector3.new(3.4, 1, 3.4), Color = C.gold, CFrame = col * CFrame.new(0, 1.7, 0), Parent = f })
		P.cylinder("Column", col * CFrame.new(0, 7.2, 0), 10, 2.4, C.white, f, { Material = M.Marble })
		P.part({ Name = "ColumnCap", Size = Vector3.new(3.4, 1, 3.4), Color = C.gold, CFrame = col * CFrame.new(0, 12.7, 0), Parent = f })
	end

	-- Coupole de verre à nervures dorées
	local dome = P.ball("Dome", cf * CFrame.new(0, 1, 0), Vector3.new(70, 70, 70), Color3.fromRGB(190, 235, 255), f,
		{ Material = M.Glass, Transparency = 0.6, CanCollide = false })
	for rib = 0, 7 do
		local phi = rib * math.pi / 4
		for step = 0, 8 do
			local function at(deg)
				local t = math.rad(deg)
				return (cf * CFrame.new(math.cos(t) * math.sin(phi) * 35.2, 1 + math.sin(t) * 35.2, math.cos(t) * math.cos(phi) * 35.2)).Position
			end
			local a, b = at(step * 10), at(step * 10 + 10)
			P.part({ Name = "DomeRib", Size = Vector3.new(0.6, 0.6, (b - a).Magnitude + 0.3), Color = C.gold, CanCollide = false,
				CFrame = CFrame.lookAt((a + b) / 2, b), Parent = f })
		end
	end
	P.ball("DomeTop", cf * CFrame.new(0, 37, 0), Vector3.new(4, 4, 4), C.gold, f)
	P.cylinder("DomeSpire", cf * CFrame.new(0, 41, 0), 6, 0.8, C.gold, f)
	P.marker(dome, "🐠", MapConfig.Zones.PublicAquarium.name, 46)

	-- Mur de l'Index : grande vitre bleue avec poissons et bulles, cadre doré
	local wall = P.part({ Name = "IndexWall", Size = Vector3.new(30, 14, 1), Color = Color3.fromRGB(30, 110, 170), CFrame = cf * CFrame.new(0, 9.3, 20), Parent = f })
	for _, frame in { { 0, 7.5, 32, 1.2 }, { 0, -7.5, 32, 1.2 }, { -15.5, 0, 1.2, 16 }, { 15.5, 0, 1.2, 16 } } do
		P.part({ Name = "WallFrame", Size = Vector3.new(frame[3], frame[4], 1.6), Color = C.gold,
			CFrame = wall.CFrame * CFrame.new(frame[1], frame[2], 0), Parent = f })
	end
	local fishColors = { C.coral, C.gold, C.pink, C.white, Color3.fromRGB(170, 120, 255), C.turquoise }
	for k = 1, 9 do
		local fish = wall.CFrame * CFrame.new(rng:NextNumber(-12, 12), rng:NextNumber(-5, 5), -0.7)
		local color = fishColors[(k - 1) % #fishColors + 1]
		P.ball("WallFish", fish, Vector3.new(2.2, 1.3, 0.4), color, f, { CanCollide = false })
		P.part({ Name = "WallFishTail", Size = Vector3.new(0.9, 1.1, 0.3), Color = color, CanCollide = false,
			CFrame = fish * CFrame.new(1.4, 0, 0) * CFrame.Angles(0, 0, math.rad(45)), Parent = f })
	end
	local bubbles = Instance.new("ParticleEmitter")
	bubbles.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	bubbles.Color = ColorSequence.new(Color3.fromRGB(220, 245, 255))
	bubbles.Size = NumberSequence.new(0.3)
	bubbles.Speed = NumberRange.new(1, 2)
	bubbles.Lifetime = NumberRange.new(3, 5)
	bubbles.Rate = 6
	bubbles.EmissionDirection = Enum.NormalId.Top
	bubbles.Parent = wall
	P.label(wall, "📖 L'Index", 9, 80)
	P.prompt(wall, "IndexPrompt", "Voir l'Index", "Professeur Nacre", 16)

	-- Bassin de reproduction (cœurs qui pétillent) et bureau de Renaissance sous une arche nacrée
	P.cylinder("PoolRim", cf * CFrame.new(-16, 1.8, 0), 1.2, 15.6, C.stone, f)
	local pool = P.cylinder("BreedingPool", cf * CFrame.new(-16, 2, 0), 1, 14, C.turquoise, f, { Material = M.Glass, Transparency = 0.3 })
	local hearts = Instance.new("ParticleEmitter")
	hearts.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	hearts.Color = ColorSequence.new(C.pink)
	hearts.Size = NumberSequence.new(0.5)
	hearts.Speed = NumberRange.new(1, 3)
	hearts.Lifetime = NumberRange.new(1.5, 2.5)
	hearts.Rate = 4
	hearts.Parent = pool
	P.label(pool, "💞 Bassin de Reproduction", 5, 60)
	P.prompt(pool, "BreedingPrompt", "Reproduire", "Bassin de Reproduction", 14)
	local desk = P.part({ Name = "RebirthDesk", Size = Vector3.new(8, 3.5, 3), Color = C.pearl, CFrame = cf * CFrame.new(16, 2.95, 0), Parent = f })
	for _, x in { -4.5, 4.5 } do
		P.cylinder("RebirthPillar", cf * CFrame.new(16 + x, 5.2, 2.5), 8, 1.2, C.pearl, f)
	end
	P.part({ Name = "RebirthArch", Size = Vector3.new(10.5, 1, 1.2), Color = C.pink, Material = M.Neon, CFrame = cf * CFrame.new(16, 9.6, 2.5), Parent = f })
	P.label(desk, "🔁 Renaissance", 7, 60)
	P.prompt(desk, "RebirthPrompt", "Renaissance", "Bureau de Renaissance")
	P.npc("Professeur Nacre", cf * CFrame.new(0, 1.2, 4), C.white, f, C.navy)

	-- Deux colonnes-aquariums encadrent l'entrée, lampadaires
	for _, x in { -15, 15 } do
		local tank = cf * CFrame.new(x, 0, -43)
		P.cylinder("TankBase", tank * CFrame.new(0, 0.5, 0), 1, 7, C.stone, f)
		P.cylinder("TankGlass", tank * CFrame.new(0, 6, 0), 10, 6, C.turquoise, f, { Material = M.Glass, Transparency = 0.5 })
		P.cylinder("TankCap", tank * CFrame.new(0, 11.5, 0), 1, 7, C.gold, f)
		for k = 1, 3 do
			P.ball("TankFish", tank * CFrame.new(rng:NextNumber(-1.5, 1.5), 2 + k * 2.6, rng:NextNumber(-1.5, 1.5)), Vector3.new(1.4, 0.9, 0.5),
				fishColors[rng:NextInteger(1, #fishColors)], f, { CanCollide = false })
		end
		P.lamp(cf * CFrame.new(x * 1.5, 0, -48), f)
	end
end

local function buildTradeDock(map: Instance)
	local f = P.folder("TradeDock", map)
	local cf = Layout.zone("TradeDock")
	P.part({ Name = "Floor", Size = Vector3.new(36, 0.6, 28), Material = M.WoodPlanks, Color = C.lightWood, CFrame = cf * CFrame.new(0, 0.3, 0), Parent = f })
	for _, x in { -16, 16 } do
		for _, z in { -12, 12 } do
			P.part({ Name = "Pole", Size = Vector3.new(1, 12, 1), Color = C.white, CFrame = cf * CFrame.new(x, 6, z), Parent = f })
		end
	end
	P.awning(cf * CFrame.new(0, 12.3, 0), 36, 28, C.coral, C.white, f, 0)
	local sign = P.part({ Name = "TradeSign", Size = Vector3.new(16, 3, 0.4), Color = C.navy, CFrame = cf * CFrame.new(0, 14.4, -14.2), Parent = f })
	P.sign(sign, "QUAI DES ÉCHANGES", Enum.NormalId.Front, C.gold)
	P.sign(sign, "QUAI DES ÉCHANGES", Enum.NormalId.Back, C.gold)
	P.marker(sign, "🤝", MapConfig.Zones.TradeDock.name, 4)
	for i = 1, 4 do
		local x = if i <= 2 then -8 else 8
		local z = if i % 2 == 0 then -6 else 6
		local tradeTable = P.part({ Name = "TradeTable" .. i, Size = Vector3.new(6, 3, 4), Color = C.lightWood, Material = M.WoodPlanks,
			CFrame = cf * CFrame.new(x, 2.1, z), Parent = f })
		P.part({ Name = "Tablecloth", Size = Vector3.new(6.4, 0.2, 4.4), Color = if i % 2 == 0 then C.pink else C.turquoise,
			CFrame = cf * CFrame.new(x, 3.7, z), Parent = f })
		for _, dz in { -3.4, 3.4 } do
			P.cylinder("Stool", cf * CFrame.new(x, 1.8, z + dz), 2.4, 1.8, C.wood, f)
		end
		P.prompt(tradeTable, "TradePrompt", "Échanger", "Table d'échange")
	end
	P.crate(cf * CFrame.new(-20, 0, 10), 3, f)
	P.crate(cf * CFrame.new(-20, 0, 13.5), 2.2, f)
	P.barrel(cf * CFrame.new(20, 0, 10), f)
	P.barrel(cf * CFrame.new(21, 0, 13), f)
	for _, x in { -21, 21 } do
		P.lamp(cf * CFrame.new(x, 0, -16), f)
	end
end

local function buildLagoon(map: Instance)
	local f = P.folder("Lagoon", map)
	local top = G + LIFT -- dessus de l'îlot (voir buildTerrain)
	P.palm(onGround(Vector3.new(-2, 0, 7)), 20, f, rng)
	P.palm(onGround(Vector3.new(9, 0, 5)), 16, f, rng)
	P.rock(onGround(Vector3.new(-10, 0, 3)), 4, f, rng)
	P.marker(invisibleAnchor(CFrame.new(0, top + 20, 0), f), "🏝️", "Lagon des Événements", 4)
	local shop = P.stall(CFrame.new(-6, top, -5) * CFrame.Angles(0, math.pi, 0), "ShellShop", C.pink, C.white, f, 6)
	P.label(shop, "🐚 Boutique des coquillages", 8, 60)
	P.prompt(shop, "EventShopPrompt", "Boutique", "Coquillages")

	-- Salon VIP : la porte ne laisse passer que les VIP (collision coupée côté client, voir Store.luau)
	local lounge = P.part({ Name = "VIPLounge", Size = Vector3.new(10, 0.6, 10), Color = C.gold, Material = M.Marble,
		CFrame = CFrame.new(6, top + 0.3, -6), Parent = f })
	P.label(lounge, "👑 Salon VIP", 9, 60)
	for i, offset in { Vector3.new(0, 3, 5), Vector3.new(0, 3, -5), Vector3.new(5, 3, 0), Vector3.new(-5, 3, 0) } do
		P.part({ Name = "VIPDoor" .. i, Size = if offset.X == 0 then Vector3.new(10, 6, 0.4) else Vector3.new(0.4, 6, 10),
			Transparency = 0.6, Color = C.gold, Material = M.ForceField, CFrame = lounge.CFrame * CFrame.new(offset), Parent = f })
	end
	for _, x in { -5, 5 } do
		for _, z in { -5, 5 } do
			P.cylinder("VIPPost", lounge.CFrame * CFrame.new(x, 3.3, z), 6, 0.8, C.gold, f)
		end
	end
	P.part({ Name = "VIPRoof", Size = Vector3.new(11, 0.6, 11), Color = Color3.fromRGB(150, 90, 210), CFrame = lounge.CFrame * CFrame.new(0, 6.6, 0), Parent = f })
	P.bench(lounge.CFrame * CFrame.new(0, 0.3, 2.5), f)

	-- Passerelle depuis la place jusque sur l'îlot, sur pilotis. Le Terrain arrondit le bord de l'îlot :
	-- son sable est à G + LIFT jusqu'à r ≈ 10 (mesuré). La passerelle monte en pente douce pour arriver à niveau.
	local from = Layout.point(180, MapConfig.LagoonRadius + 18)
	local to = Layout.point(180, MapConfig.IsletRadius - 4) + Vector3.new(0, 0.8, 0)
	local length = (to - from).Magnitude
	local bridge = CFrame.lookAt(from, to) * CFrame.new(0, 0, -length / 2)
	P.part({ Name = "Bridge", Size = Vector3.new(8, 0.8, length), Material = M.WoodPlanks, Color = C.lightWood,
		CFrame = bridge * CFrame.new(0, 1, 0), Parent = f })
	for z = -length / 2 + 4, length / 2 - 4, 12 do
		for _, side in { -1, 1 } do
			local under = (bridge * CFrame.new(side * 3.6, 0.6, z)).Position -- sous le tablier
			piling(under, under.Y, 0.9, f)
			P.part({ Name = "RailPost", Size = Vector3.new(0.4, 2.6, 0.4), Color = C.darkWood, CFrame = bridge * CFrame.new(side * 3.8, 2.6, z), Parent = f })
		end
	end
	for _, side in { -1, 1 } do
		P.part({ Name = "Rope", Size = Vector3.new(0.25, 0.25, length - 8), Color = C.white, CanCollide = false,
			CFrame = bridge * CFrame.new(side * 3.8, 3.7, 0), Parent = f })
	end

	-- Plage du lagon : palmiers, barques, étoiles de mer
	for angle = 20, 340, 40 do
		if angle == 180 then
			continue -- la passerelle
		end
		P.palm(onGround(Layout.point(angle + rng:NextNumber(-6, 6), MapConfig.LagoonRadius + 9)), rng:NextNumber(14, 20), f, rng)
	end
	P.boat(CFrame.new(Layout.point(60, 70)) * CFrame.new(0, -0.6, 0) * CFrame.Angles(0, math.rad(30), 0), C.coral, f)
	P.boat(CFrame.new(Layout.point(-120, 80)) * CFrame.new(0, -0.6, 0) * CFrame.Angles(0, math.rad(-70), 0), C.white, f)
	for k = 1, 8 do
		P.starfish(onGround(Layout.point(k * 45 + 10, MapConfig.LagoonRadius + 4)) * CFrame.new(0, 0.05, 0),
			if k % 2 == 0 then C.coral else C.gold, f)
	end
end

---------------------------------------------------------------- Nature, panneaux, éclairage

local function buildNature(map: Instance)
	local f = P.folder("Nature", map)
	-- Palmiers en bord de plage
	for angle = 0, 352, 8 do
		local a = angle + rng:NextNumber(-2, 2)
		local pos = Layout.point(a, coast(a) - rng:NextNumber(14, 26))
		if isFree(pos, 6) then
			P.palm(onGround(pos), rng:NextNumber(16, 24), f, rng)
		end
	end
	-- Collines boisées
	for _, hill in HILLS do
		local center = Layout.point(hill[1], hill[2])
		P.tree(onGround(center), rng:NextNumber(9, 13), f, rng)
		for k = 1, 4 do
			local a = k * math.pi / 2 + rng:NextNumber(-0.4, 0.4)
			P.bush(onGround(center + Vector3.new(math.cos(a) * hill[3] * 0.9, 0, math.sin(a) * hill[3] * 0.9)), rng:NextNumber(3, 5), f, rng, nil, groundY)
		end
	end
	-- Buissons, fleurs, rochers et arbres semés sur la pelouse libre
	local placed = 0
	for _ = 1, 400 do
		if placed >= 110 then
			break
		end
		local a = rng:NextNumber(0, 360)
		local pos = Layout.point(a, rng:NextNumber(132, coast(a) - 40))
		if isFree(pos, 4) then
			placed += 1
			local roll = rng:NextNumber()
			local spot = onGround(pos)
			if roll < 0.4 then
				P.bush(spot, rng:NextNumber(3, 6), f, rng, nil, groundY)
			elseif roll < 0.7 then
				P.flowers(spot, f, rng)
			elseif roll < 0.85 then
				P.rock(spot, rng:NextNumber(2, 5), f, rng)
			else
				P.tree(spot, rng:NextNumber(8, 12), f, rng)
			end
		end
	end
	-- Récif de corail sous l'eau tout autour de l'île, posé sur le fond
	for _ = 1, 40 do
		local a = rng:NextNumber(0, 360)
		P.coral(onGround(Layout.point(a, coast(a) + rng:NextNumber(30, 70))), f, rng)
	end
end

local function buildSignage(map: Instance)
	local f = P.folder("Paths", map)
	local ring = MapConfig.PathRadius
	-- Un poteau à chaque embranchement, tourné vers le lieu
	for name, zone in MapConfig.Zones do
		if EXTENT[name] and name ~= "Spawn" and name ~= "Lighthouse" then
			P.signpost(CFrame.new(Layout.point(zone.angle + 4, ring + 10)), { { text = zone.name, target = Layout.point(zone.angle, zone.radius) } }, f)
		end
	end
	-- Grand poteau sur la place : toutes les destinations
	local entries = {}
	for _, name in { "Hatchery", "Pier", "TidePools", "DiveDock", "PublicAquarium", "TradeDock" } do
		local zone = MapConfig.Zones[name]
		table.insert(entries, { text = zone.name, target = Layout.point(zone.angle, zone.radius) })
	end
	table.insert(entries, { text = "Aquariums", target = Layout.point(0, MapConfig.PlotRadius) })
	-- sur le côté de l'allée (pas dans l'axe de l'arche) : la vue de départ reste dégagée sous le HUD
	P.signpost(Layout.zone("Spawn") * CFrame.new(18, 0, -30), entries, f)
	-- Lampadaires le long de l'anneau, hors embranchements
	local branches = table.clone(MapConfig.PlotAngles)
	for _, zone in MapConfig.Zones do
		table.insert(branches, zone.angle)
	end
	for angle = 15, 345, 30 do
		local clear = true
		for _, b in branches do
			if math.abs((angle - b + 180) % 360 - 180) < 6 then
				clear = false
			end
		end
		if clear then
			P.lamp(CFrame.new(Layout.point(angle, ring - 9)), f)
		end
	end
end

local function buildLighting()
	Lighting.Brightness = 3
	Lighting.Ambient = Color3.fromRGB(70, 80, 95)
	Lighting.OutdoorAmbient = Color3.fromRGB(150, 165, 180)
	Lighting.EnvironmentDiffuseScale = 0.6
	Lighting.EnvironmentSpecularScale = 0.4
	Lighting.ShadowSoftness = 0.25
	Lighting.GlobalShadows = true
	-- brume légère : on voit toute l'île depuis la place (World.luau l'épaissit quand il pleut)
	local atmosphere = Instance.new("Atmosphere")
	atmosphere.Density = 0.12
	atmosphere.Offset = 0.15
	atmosphere.Haze = 0.6
	atmosphere.Glare = 0.15
	atmosphere.Color = Color3.fromRGB(205, 232, 255)
	atmosphere.Decay = Color3.fromRGB(110, 170, 210)
	atmosphere.Parent = Lighting
	local grading = Instance.new("ColorCorrectionEffect")
	grading.Saturation = 0.15
	grading.Contrast = 0.05
	grading.Brightness = 0.02
	grading.TintColor = Color3.fromRGB(255, 250, 245)
	grading.Parent = Lighting
	local rays = Instance.new("SunRaysEffect")
	rays.Intensity = 0.06
	rays.Spread = 0.6
	rays.Parent = Lighting
	-- ciel : soleil, lune et étoiles (visibles la nuit, World.luau règle le reste)
	local sky = Instance.new("Sky")
	sky.StarCount = 3000
	sky.CelestialBodiesShown = true
	sky.SunAngularSize = 16
	sky.MoonAngularSize = 9
	sky.Parent = Lighting
	local bloom = Instance.new("BloomEffect")
	bloom.Intensity = 0.5
	bloom.Size = 28
	bloom.Threshold = 1.6
	bloom.Parent = Lighting
end

function MapService.build()
	local map = P.folder("Map", workspace)
	buildTerrain()
	waitForTerrain()
	buildBorder(map)
	buildSpawn(map)
	buildHatchery(map)
	buildPier(map)
	buildTidePools(map)
	buildWreck(map)
	buildPublicAquarium(map)
	buildTradeDock(map)
	buildLagoon(map)
	buildNature(map)
	buildSignage(map)
	buildLighting()
end

return MapService
