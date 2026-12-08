-- Modèles 3D des décorations d'aquarium (Config.Decorations), construits par le serveur sur les emplacements.
-- Un modèle par id, nommé par l'id (inchangé) ; 20 pièces au plus, toutes ancrées. Seule la pièce principale
-- (PrimaryPart, au sol) est solide : les détails ne bloquent pas le joueur.
-- cf = centre de l'emplacement, au sol ; l'avant regarde -Z.

local Props = require(script.Parent.Props)

local part, cyl, ball = Props.part, Props.cylinder, Props.ball
local M = Enum.Material
local WHITE = Color3.new(1, 1, 1)
local BLACK = Color3.new(0, 0, 0)
local GOLD = Color3.fromRGB(255, 205, 60)
local RAINBOW = {
	Color3.fromRGB(255, 95, 95), Color3.fromRGB(255, 170, 60), Color3.fromRGB(255, 230, 90), Color3.fromRGB(110, 220, 120),
	Color3.fromRGB(90, 170, 255), Color3.fromRGB(150, 110, 255), Color3.fromRGB(240, 110, 220),
}

local DecoModels = {}
local builders = {}

local function dark(c: Color3, k: number?): Color3
	return c:Lerp(BLACK, k or 0.2)
end
local function light(c: Color3, k: number?): Color3
	return c:Lerp(WHITE, k or 0.3)
end

-- Coquille Saint-Jacques dressée et penchée vers l'arrière : côtes en éventail depuis la charnière.
local function scallop(m: Model, cf: CFrame, colors: { Color3 }, s: number, material: Enum.Material)
	local hinge = cf * CFrame.new(0, 0.4 * s, -0.4 * s) * CFrame.Angles(math.rad(-65), 0, 0)
	local main = part({ Name = "Base", Size = Vector3.new(2.6, 0.3, 2) * s, Color = dark(colors[1], 0.1), CFrame = cf * CFrame.new(0, 0.15 * s, 0),
		Material = M.Sand, Parent = m })
	ball("Hinge", hinge, Vector3.new(1.3, 0.6, 0.9) * s, dark(colors[1], 0.1), m)
	for k = -3, 3 do
		ball("Rib", hinge * CFrame.Angles(0, math.rad(k * 21), 0) * CFrame.new(0, 0, 1.45 * s), Vector3.new(0.95, 0.5, 3) * s,
			colors[(k + 3) % #colors + 1], m, { Material = material })
	end
	ball("Pearl", cf * CFrame.new(0, 0.7 * s, -1.2 * s), Vector3.one * 0.8 * s, Color3.fromRGB(250, 245, 255), m, { Reflectance = 0.35 })
	return main
end

builders.Rock = function(m, cf, color)
	local main = ball("Stone", cf * CFrame.new(0, 1.25, 0) * CFrame.Angles(0.15, 0.5, 0.1), Vector3.new(3.8, 2.7, 3.2), light(color, 0.2), m,
		{ Material = M.Slate })
	ball("Stone", cf * CFrame.new(1.7, 0.7, 1) * CFrame.Angles(0, 1, 0.3), Vector3.new(2.2, 1.5, 1.8), light(color, 0.3), m, { Material = M.Slate })
	ball("Stone", cf * CFrame.new(-1.5, 0.45, -1.2), Vector3.new(1.4, 0.95, 1.2), light(color, 0.1), m, { Material = M.Slate })
	ball("Moss", cf * CFrame.new(-0.3, 2.35, 0.2) * CFrame.Angles(0.15, 0.5, 0.1), Vector3.new(2.3, 0.55, 1.9), Color3.fromRGB(90, 150, 80), m,
		{ Material = M.Grass })
	ball("Shell", cf * CFrame.new(0.6, 0.25, -1.7), Vector3.new(0.7, 0.4, 0.6), Color3.fromRGB(250, 215, 200), m)
	return main
end

builders.Seaweed = function(m, cf, color)
	local main = cyl("Base", cf * CFrame.new(0, 0.2, 0), 0.4, 2.2, Color3.fromRGB(120, 110, 90), m, { Material = M.Slate })
	for s = 1, 4 do
		local a = s * math.pi / 2 + 0.4
		local c = cf * CFrame.new(math.cos(a) * 0.5, 0.3, math.sin(a) * 0.5) * CFrame.Angles(0, a, 0)
		for j = 1, 4 do
			local h = 1.45 - j * 0.08 + (s % 2) * 0.3
			c *= CFrame.Angles(0, 0, math.rad(if (j + s) % 2 == 0 then 16 else -16))
			part({ Name = "Blade", Size = Vector3.new(0.85 - j * 0.12, h, 0.2), Color = color:Lerp(Color3.fromRGB(160, 225, 120), j / 4),
				CFrame = c * CFrame.new(0, h / 2, 0), Parent = m })
			c *= CFrame.new(0, h * 0.92, 0)
		end
	end
	return main
end

builders.Shell = function(m, cf, color)
	return scallop(m, cf, { color, light(color, 0.25), Color3.fromRGB(255, 200, 185) }, 1, M.SmoothPlastic)
end

builders.Coral = function(m, cf, color)
	local rng = Random.new(11)
	local tip = light(color, 0.45)
	local main = ball("Base", cf * CFrame.new(0, 0.4, 0), Vector3.new(2.6, 0.9, 2.6), dark(color, 0.15), m)
	local function branch(base: CFrame, len: number, w: number, depth: number)
		cyl("Branch", base * CFrame.new(0, len / 2, 0), len, w, color, m)
		local top = base * CFrame.new(0, len, 0)
		if depth == 0 then
			ball("Tip", top, Vector3.one * w * 1.5, tip, m)
			return
		end
		for _, side in { -1, 1 } do
			branch(top * CFrame.Angles(0, rng:NextNumber(0, math.pi), math.rad(side * rng:NextNumber(22, 38))), len * 0.7, w * 0.75, depth - 1)
		end
	end
	branch(cf * CFrame.new(0, 0.6, 0), 2, 0.7, 2)
	branch(cf * CFrame.new(0.9, 0.6, 0.5) * CFrame.Angles(0, 1, 0.35), 1.4, 0.55, 1)
	return main
end

builders.Starfish = function(m, cf, color)
	local main = ball("Center", cf * CFrame.new(0, 0.3, 0), Vector3.new(1.7, 0.6, 1.7), color, m)
	for k = 1, 5 do
		local arm = cf * CFrame.Angles(0, k * math.pi * 2 / 5, 0)
		ball("Arm", arm * CFrame.new(0, 0.25, -1.15) * CFrame.Angles(math.rad(-4), 0, 0), Vector3.new(1.05, 0.5, 2.3), color, m)
		ball("Dot", arm * CFrame.new(0, 0.5, -1.0), Vector3.new(0.3, 0.12, 0.3), light(color, 0.55), m)
	end
	return main
end

builders.TreasureChest = function(m, cf, color)
	local wood = Enum.Material.WoodPlanks
	local main = part({ Name = "Body", Size = Vector3.new(3.4, 1.9, 2.4), Color = color, Material = wood, CFrame = cf * CFrame.new(0, 0.95, 0), Parent = m })
	-- couvercle ouvert, rabattu vers l'arrière
	local hingeCf = cf * CFrame.new(0, 1.9, 1.2)
	part({ Name = "Lid", Size = Vector3.new(3.5, 0.45, 2.4), Color = light(color, 0.1), Material = wood,
		CFrame = hingeCf * CFrame.Angles(math.rad(105), 0, 0) * CFrame.new(0, 0.22, -1.2), Parent = m })
	for _, x in { -1.25, 1.25 } do
		part({ Name = "Band", Size = Vector3.new(0.3, 1.95, 2.45), Color = GOLD, Material = M.Metal, CFrame = cf * CFrame.new(x, 0.95, 0), Parent = m })
	end
	part({ Name = "Lock", Size = Vector3.new(0.55, 0.65, 0.2), Color = GOLD, Material = M.Metal, CFrame = cf * CFrame.new(0, 1.4, -1.25), Parent = m })
	-- trésor qui déborde
	ball("Gold", cf * CFrame.new(0, 1.95, 0), Vector3.new(3, 1.2, 2.1), GOLD, m, { Material = M.Metal, Reflectance = 0.25 })
	ball("Ruby", cf * CFrame.new(-0.7, 2.45, -0.2), Vector3.one * 0.5, Color3.fromRGB(230, 40, 70), m, { Material = M.Neon })
	ball("Emerald", cf * CFrame.new(0.8, 2.4, 0.3), Vector3.one * 0.45, Color3.fromRGB(60, 220, 120), m, { Material = M.Neon })
	for k = 1, 4 do
		part({ Name = "Coin", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.15, 0.7, 0.7), Color = GOLD, Material = M.Metal,
			CFrame = cf * CFrame.new(-1.2 + k * 0.6, 0.08, -1.6 - (k % 2) * 0.5) * CFrame.Angles(0, 0, math.rad(90)), Parent = m })
	end
	return main
end

builders.Lantern = function(m, cf, color)
	local metal = Color3.fromRGB(40, 60, 95)
	local main = cyl("Base", cf * CFrame.new(0, 0.2, 0), 0.4, 1.6, metal, m, { Material = M.Metal })
	cyl("Post", cf * CFrame.new(0, 1.7, 0), 2.8, 0.35, metal, m, { Material = M.Metal })
	part({ Name = "Floor", Size = Vector3.new(1.4, 0.2, 1.4), Color = metal, CFrame = cf * CFrame.new(0, 3.15, 0), Parent = m })
	local glass = part({ Name = "Glass", Size = Vector3.new(1, 1.3, 1), Color = color, Material = M.Neon, CFrame = cf * CFrame.new(0, 3.9, 0),
		Parent = m })
	for _, x in { -0.55, 0.55 } do
		for _, z in { -0.55, 0.55 } do
			part({ Name = "Frame", Size = Vector3.new(0.15, 1.45, 0.15), Color = metal, CFrame = cf * CFrame.new(x, 3.9, z), Parent = m })
		end
	end
	part({ Name = "Cap", Size = Vector3.new(1.6, 0.25, 1.6), Color = metal, CFrame = cf * CFrame.new(0, 4.65, 0), Parent = m })
	part({ Name = "Cap", Size = Vector3.new(1, 0.3, 1), Color = metal, CFrame = cf * CFrame.new(0, 4.9, 0), Parent = m })
	ball("Finial", cf * CFrame.new(0, 5.2, 0), Vector3.one * 0.45, GOLD, m, { Material = M.Metal })
	return main, glass
end

builders.Anchor = function(m, cf, color)
	local metal = { Material = M.Metal }
	local main = ball("Crown", cf * CFrame.new(0, 0.8, 0), Vector3.one * 1.1, color, m, metal)
	cyl("Shank", cf * CFrame.new(0, 3.2, 0), 4.8, 0.6, color, m, metal)
	part({ Name = "Stock", Size = Vector3.new(3.4, 0.45, 0.45), Color = dark(color, 0.1), Material = M.Metal, CFrame = cf * CFrame.new(0, 5, 0), Parent = m })
	for _, s in { -1, 1 } do
		local arm = cf * CFrame.new(0, 0.8, 0) * CFrame.Angles(0, 0, math.rad(-s * 55))
		part({ Name = "Arm", Size = Vector3.new(0.55, 2.3, 0.5), Color = color, Material = M.Metal, CFrame = arm * CFrame.new(0, 1.15, 0), Parent = m })
		part({ Name = "Fluke", Size = Vector3.new(1, 1, 0.3), Color = color, Material = M.Metal,
			CFrame = arm * CFrame.new(0, 2.2, 0) * CFrame.Angles(0, 0, math.rad(45)), Parent = m })
		ball("StockEnd", cf * CFrame.new(s * 1.8, 5, 0), Vector3.one * 0.6, dark(color, 0.1), m, metal)
	end
	-- anneau en losange au sommet, corde enroulée sur la tige
	for k = 0, 3 do
		part({ Name = "Ring", Size = Vector3.new(0.25, 0.9, 0.25), Color = color, Material = M.Metal,
			CFrame = cf * CFrame.new(0, 6.15, 0) * CFrame.Angles(0, 0, math.rad(45 + k * 90)) * CFrame.new(0, 0.35, 0), Parent = m })
	end
	cyl("Rope", cf * CFrame.new(0, 3.4, 0), 0.9, 0.85, Color3.fromRGB(200, 170, 120), m, { Material = M.Fabric })
	return main
end

builders.Castle = function(m, cf, color)
	local sand = { Material = M.Sand }
	local main = part({ Name = "Base", Size = Vector3.new(6, 1.2, 6), Color = dark(color, 0.08), Material = M.Sand, CFrame = cf * CFrame.new(0, 0.6, 0),
		Parent = m })
	part({ Name = "Keep", Size = Vector3.new(3, 3.6, 3), Color = color, Material = M.Sand, CFrame = cf * CFrame.new(0, 3, 0), Parent = m })
	for _, x in { -1.1, 1.1 } do
		for _, z in { -1.1, 1.1 } do
			part({ Name = "Merlon", Size = Vector3.new(0.7, 0.6, 0.7), Color = color, Material = M.Sand, CFrame = cf * CFrame.new(x, 5.1, z), Parent = m })
		end
	end
	for _, x in { -2.3, 2.3 } do
		for _, z in { -2.3, 2.3 } do
			cyl("Tower", cf * CFrame.new(x, 2.9, z), 3.4, 1.5, light(color, 0.06), m, sand)
			cyl("TowerTop", cf * CFrame.new(x, 4.85, z), 0.5, 1.9, color, m, sand)
		end
	end
	part({ Name = "Door", Size = Vector3.new(1.1, 1.6, 0.2), Color = Color3.fromRGB(120, 85, 55), CFrame = cf * CFrame.new(0, 2, -1.55), Parent = m })
	ball("DoorTop", cf * CFrame.new(0, 2.8, -1.55), Vector3.new(1.1, 1.1, 0.2), Color3.fromRGB(120, 85, 55), m)
	cyl("FlagPole", cf * CFrame.new(0, 6.1, 0), 1.6, 0.12, Color3.fromRGB(120, 85, 55), m)
	part({ Name = "Flag", Size = Vector3.new(1, 0.6, 0.08), Color = Color3.fromRGB(255, 110, 90), CFrame = cf * CFrame.new(0.5, 6.6, 0), Parent = m })
	ball("Shell", cf * CFrame.new(-1.6, 1.35, -3), Vector3.new(0.7, 0.5, 0.3), Color3.fromRGB(255, 190, 200), m)
	ball("Shell", cf * CFrame.new(1.4, 1.35, -3), Vector3.new(0.6, 0.45, 0.3), Color3.fromRGB(250, 240, 220), m)
	return main
end

builders.Arch = function(m, cf, color)
	local main = ball("Foot", cf * CFrame.new(-3.2, 0.9, 0), Vector3.new(2.2, 1.8, 2), dark(color, 0.12), m)
	ball("Foot", cf * CFrame.new(3.2, 0.9, 0), Vector3.new(2.2, 1.8, 2), dark(color, 0.12), m)
	ball("Leg", cf * CFrame.new(-3.2, 2.2, 0.1), Vector3.new(1.9, 1.8, 1.8), color, m)
	ball("Leg", cf * CFrame.new(3.2, 2.2, -0.1), Vector3.new(1.9, 1.8, 1.8), color, m)
	for k = 0, 8 do
		local a = math.rad(k * 22.5)
		local s = 1.9 + (k % 2) * 0.25
		ball("Arc", cf * CFrame.new(math.cos(a) * 3.2, 2.9 + math.sin(a) * 3.1, 0), Vector3.new(s, s * 0.9, 1.8),
			if k % 2 == 0 then color else light(color, 0.18), m)
	end
	for k, at in { { -2.3, 5.3 }, { 1.2, 6.4 }, { 2.9, 4.6 }, { -0.8, 6.6 } } do
		ball("Tip", cf * CFrame.new(at[1], at[2], if k % 2 == 0 then 0.8 else -0.8), Vector3.one * 0.7, light(color, 0.5), m)
	end
	return main
end

builders.PearlFountain = function(m, cf, color)
	local marble = { Material = M.Marble }
	local water = Color3.fromRGB(120, 210, 240)
	local main = cyl("Basin", cf * CFrame.new(0, 0.55, 0), 1.1, 5, color, m, marble)
	cyl("Water", cf * CFrame.new(0, 1.05, 0), 0.15, 4.4, water, m, { Material = M.Glass, Transparency = 0.25 })
	cyl("Pillar", cf * CFrame.new(0, 2.6, 0), 3, 0.9, color, m, marble)
	cyl("Bowl", cf * CFrame.new(0, 4.1, 0), 0.6, 2.8, color, m, marble)
	cyl("BowlWater", cf * CFrame.new(0, 4.42, 0), 0.1, 2.4, water, m, { Material = M.Glass, Transparency = 0.25 })
	ball("Shell", cf * CFrame.new(0, 4.7, 0.2) * CFrame.Angles(math.rad(-30), 0, 0), Vector3.new(1.8, 0.4, 1.5), Color3.fromRGB(255, 210, 225), m)
	local pearl = ball("Pearl", cf * CFrame.new(0, 5.25, 0), Vector3.one * 1.1, Color3.fromRGB(250, 245, 255), m,
		{ Material = M.Neon })
	-- filets d'eau qui tombent de la vasque
	for k = 1, 4 do
		local a = k * math.pi / 2 + math.pi / 4
		part({ Name = "Stream", Size = Vector3.new(0.2, 3, 0.2), Color = water, Material = M.Glass, Transparency = 0.35,
			CFrame = cf * CFrame.new(math.cos(a) * 1.45, 2.65, math.sin(a) * 1.45), Parent = m })
	end
	return main, pearl
end

builders.GoldenStatue = function(m, cf, color)
	local gold = { Material = M.Metal, Reflectance = 0.3 }
	local main = part({ Name = "Plinth", Size = Vector3.new(3, 0.8, 3), Color = Color3.fromRGB(70, 75, 95), Material = M.Marble,
		CFrame = cf * CFrame.new(0, 0.4, 0), Parent = m })
	part({ Name = "Pedestal", Size = Vector3.new(2.2, 2, 2.2), Color = Color3.fromRGB(235, 230, 240), Material = M.Marble,
		CFrame = cf * CFrame.new(0, 1.8, 0), Parent = m })
	part({ Name = "Plaque", Size = Vector3.new(1.4, 0.5, 0.1), Color = color, Material = M.Metal, CFrame = cf * CFrame.new(0, 1.9, -1.12), Parent = m })
	-- poisson doré qui bondit, dressé sur sa queue, vu de profil depuis l'avant : longueur sur Y (tête en haut),
	-- dos vers +X, flancs (et yeux) vers ±Z
	local body = cf * CFrame.new(0, 5, 0) * CFrame.Angles(0, 0, math.rad(-22))
	ball("Body", body, Vector3.new(1.6, 3.2, 0.9), color, m, gold)
	ball("Head", body * CFrame.new(-0.1, 1.4, 0), Vector3.new(1.25, 1.1, 0.8), color, m, gold)
	for _, z in { -0.4, 0.4 } do
		ball("Eye", body * CFrame.new(0.15, 1.55, z), Vector3.one * 0.28, Color3.fromRGB(40, 40, 50), m)
		part({ Name = "Fin", Size = Vector3.new(0.5, 0.8, 0.1), Color = color, Material = M.Metal, Reflectance = 0.3,
			CFrame = body * CFrame.new(-0.2, 0.5, z * 1.25) * CFrame.Angles(0, 0, math.rad(-35)), Parent = m })
	end
	for _, s in { -1, 1 } do
		part({ Name = "Tail", Size = Vector3.new(0.9, 1.5, 0.15), Color = color, Material = M.Metal, Reflectance = 0.3,
			CFrame = body * CFrame.new(s * 0.45, -1.95, 0) * CFrame.Angles(0, 0, math.rad(-s * 35)), Parent = m })
	end
	part({ Name = "Dorsal", Size = Vector3.new(0.8, 1.2, 0.12), Color = color, Material = M.Metal, Reflectance = 0.3,
		CFrame = body * CFrame.new(0.85, 0.1, 0) * CFrame.Angles(0, 0, math.rad(-20)), Parent = m })
	cyl("Rod", cf * CFrame.new(0, 3.1, 0), 0.6, 0.4, color, m, gold)
	return main, main
end

builders.TideBanner = function(m, cf, color)
	local main = cyl("Foot", cf * CFrame.new(-1.9, 0.3, 0), 0.6, 1.4, Color3.fromRGB(130, 125, 115), m, { Material = M.Slate })
	cyl("Pole", cf * CFrame.new(-1.9, 4.2, 0), 7.6, 0.35, Color3.fromRGB(120, 85, 55), m, { Material = M.Wood })
	ball("Finial", cf * CFrame.new(-1.9, 8.15, 0), Vector3.one * 0.55, GOLD, m, { Material = M.Metal })
	part({ Name = "Bar", Size = Vector3.new(4, 0.25, 0.25), Color = Color3.fromRGB(120, 85, 55), CFrame = cf * CFrame.new(0, 7.6, 0), Parent = m })
	part({ Name = "Cloth", Size = Vector3.new(3.4, 4.6, 0.12), Color = color, CFrame = cf * CFrame.new(0.1, 5.2, 0), Parent = m })
	-- pointes en queue d'aronde
	for _, x in { -0.75, 0.95 } do
		part({ Name = "ClothTip", Size = Vector3.new(1.2, 1.2, 0.12), Color = color,
			CFrame = cf * CFrame.new(x, 2.9, 0) * CFrame.Angles(0, 0, math.rad(45)), Parent = m })
	end
	-- vague blanche et soleil doré
	for k = 0, 2 do
		part({ Name = "Wave", Size = Vector3.new(1.3, 0.3, 0.14), Color = WHITE, Material = M.Fabric,
			CFrame = cf * CFrame.new(-1 + k * 1.05, 4.4, 0) * CFrame.Angles(0, 0, math.rad(if k % 2 == 0 then 20 else -20)), Parent = m })
	end
	ball("Sun", cf * CFrame.new(0.1, 6.2, 0), Vector3.new(1.2, 1.2, 0.16), GOLD, m)
	return main
end

builders.RainbowShell = function(m, cf, color)
	local main = scallop(m, cf, RAINBOW, 1.3, M.SmoothPlastic)
	local pearl = m:FindFirstChild("Pearl") :: BasePart
	pearl.Material = M.Neon
	pearl.Color = light(color, 0.6)
	return main, pearl
end

builders.SnowGlobe = function(m, cf, color)
	local main = cyl("Base", cf * CFrame.new(0, 0.45, 0), 0.9, 3.4, Color3.fromRGB(120, 80, 50), m, { Material = M.Wood })
	cyl("Ring", cf * CFrame.new(0, 0.95, 0), 0.2, 3.2, GOLD, m, { Material = M.Metal })
	local glass = ball("Glass", cf * CFrame.new(0, 2.55, 0), Vector3.one * 3.4, color, m, { Material = M.Glass, Transparency = 0.65 })
	cyl("Snow", cf * CFrame.new(0, 1.15, 0), 0.3, 2.7, WHITE, m)
	for k, w in { 1.5, 1.1, 0.7 } do
		cyl("Pine", cf * CFrame.new(-0.4, 1.3 + k * 0.5, 0.2), 0.55, w, Color3.fromRGB(40, 130, 80), m)
	end
	part({ Name = "House", Size = Vector3.new(0.8, 0.6, 0.7), Color = Color3.fromRGB(230, 90, 80), CFrame = cf * CFrame.new(0.6, 1.6, -0.2), Parent = m })
	part({ Name = "HouseRoof", Size = Vector3.new(0.9, 0.2, 0.8), Color = WHITE, CFrame = cf * CFrame.new(0.6, 2, -0.2), Parent = m })
	-- flocons discrets
	local snow = Instance.new("ParticleEmitter")
	snow.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	snow.Color = ColorSequence.new(WHITE)
	snow.Size = NumberSequence.new(0.12)
	snow.Speed = NumberRange.new(0.2, 0.5)
	snow.Acceleration = Vector3.new(0, -0.6, 0)
	snow.Lifetime = NumberRange.new(1.2, 2)
	snow.Rate = 4
	snow.Shape = Enum.ParticleEmitterShape.Sphere
	snow.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	snow.Parent = glass
	return main, glass
end

builders.BeachUmbrella = function(m, cf, color)
	local main = cyl("Foot", cf * CFrame.new(0, 0.15, 0), 0.3, 1.2, Color3.fromRGB(240, 222, 170), m, { Material = M.Sand })
	for k = 0, 2 do
		cyl("Pole", cf * CFrame.new(0, 1.15 + k * 1.9, 0), 1.9, 0.25, if k % 2 == 0 then WHITE else color, m)
	end
	-- toile : 8 pans inclinés qui alternent la couleur et le blanc
	local top = cf * CFrame.new(0, 6.3, 0)
	for k = 0, 7 do
		part({ Name = "Canopy", Size = Vector3.new(2.3, 0.15, 2.9), Color = if k % 2 == 0 then color else WHITE,
			CFrame = top * CFrame.Angles(0, k * math.pi / 4, 0) * CFrame.Angles(math.rad(-20), 0, 0) * CFrame.new(0, 0, -1.4), Parent = m })
	end
	ball("Cap", top * CFrame.new(0, 0.3, 0), Vector3.one * 0.5, color, m)
	-- serviette rayée posée à l'ombre
	for k = 0, 2 do
		part({ Name = "Towel", Size = Vector3.new(0.65, 0.08, 3.2), Color = if k == 1 then WHITE else Color3.fromRGB(80, 170, 230),
			CFrame = cf * CFrame.new(1.2 + k * 0.65, 0.04, 0.4) * CFrame.Angles(0, math.rad(12), 0), Parent = m })
	end
	return main
end

-- Construit le modèle de la décoration ; repli : forme simple de la config si l'id n'a pas de modèle.
function DecoModels.build(deco, cf: CFrame): Model
	local m = Instance.new("Model")
	m.Name = deco.id
	local builder = builders[deco.id]
	local main: BasePart, glow: BasePart?
	if builder then
		main, glow = builder(m, cf, deco.color)
	else
		main = part({ Name = "Main", Size = deco.size, Color = deco.color, CFrame = cf * CFrame.new(0, deco.size.Y / 2, 0), Parent = m })
	end
	for _, p in m:GetDescendants() do
		if p:IsA("BasePart") then
			p.CanCollide = p == main
			p.CanTouch = false
		end
	end
	m.PrimaryPart = main
	if deco.light then
		local l = Instance.new("PointLight")
		l.Color = deco.color
		l.Range = 12
		l.Brightness = 1.2
		l.Shadows = false
		l.Parent = glow or main
	end
	return m
end

return DecoModels
