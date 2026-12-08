-- Œuf 3D partagé (couveuses côté client, bassins de marée côté serveur) : base ronde, pointe plus fine, taches.
-- La pièce principale (ancrée) porte le nom donné ; les autres lui sont soudées et suivent ses déplacements de CFrame.
--
-- La coquille garde la couleur de son type d'œuf ; les ornements prennent la couleur de sa rareté (Config.Rarities)
-- et s'enrichissent avec elle, pour la deviner d'un coup d'œil :
--   Commun      taches claires
--   Peu commun  + ceinture de la couleur de rareté, taches colorées
--   Rare        + seconde ceinture, coquille brillante
--   Épique      + gemme au sommet, taches néon
--   Légendaire  + ceintures néon, halo au sol, lumière, quelques étincelles
--   Mythique    + halo plus large, lumière et étincelles plus vives
--   Secret      ceintures arc-en-ciel
-- 12 pièces au plus par œuf.

local Rarities = require(script.Parent.Config.Rarities)

local EggModel = {}

-- Taches : { angle autour de l'œuf, hauteur relative (-1 bas, 1 haut) }
local SPOTS = { { 0, 0.15 }, { 1.3, -0.35 }, { 2.4, 0.45 }, { 3.6, -0.05 }, { 4.9, 0.35 }, { 5.6, -0.45 } }
local RAINBOW = {
	Color3.fromRGB(255, 90, 90), Color3.fromRGB(255, 190, 60), Color3.fromRGB(110, 230, 120), Color3.fromRGB(90, 170, 255),
	Color3.fromRGB(190, 110, 255),
}

local function piece(name: string, size: Vector3, cf: CFrame, shape: string?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if shape == "Cylinder" then
		p.Shape = Enum.PartType.Cylinder
	else
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = p
	end
	return p
end

local function attach(main: BasePart, p: BasePart)
	p.Anchored = false
	p.Massless = true
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = main
	weld.Part1 = p
	weld.Parent = p
	p.Parent = main
end

local function rank(tier: string?): number
	local rarity = tier and Rarities.ById[tier]
	return if rarity then rarity.order else 1
end

local function accent(tier: string?, color: Color3): Color3
	local rarity = tier and Rarities.ById[tier]
	if not rarity or rarity.order <= 1 then
		return color:Lerp(Color3.new(1, 1, 1), 0.55) -- commun : taches claires de la couleur de l'œuf
	end
	return rarity.color
end

-- Retire puis recrée les ornements de rareté (ceintures, gemme, halo, lumière, étincelles).
local function decorate(main: BasePart, tier: string?, color: Color3)
	for _, child in main:GetChildren() do
		if child:GetAttribute("EggDeco") then
			child:Destroy()
		end
	end
	main:SetAttribute("Tier", tier or "Common")
	local cf = main.CFrame -- la pièce principale est centrée sur la base ronde, même après un déplacement
	local s = main:GetAttribute("Scale") or 1
	local r = rank(tier)
	local tint = accent(tier, color)
	-- couleur de rareté trop proche de la coquille (œuf bleu, rareté bleue) : on l'éclaircit pour qu'elle ressorte
	local dr, dg, db = tint.R - color.R, tint.G - color.G, tint.B - color.B
	if r > 1 and r < 5 and math.sqrt(dr * dr + dg * dg + db * db) < 0.45 then -- le néon (Légendaire+) ressort déjà
		tint = tint:Lerp(Color3.new(1, 1, 1), 0.6)
	end
	local glow = r >= 5

	local function deco(p: Instance)
		p:SetAttribute("EggDeco", true)
		if p:IsA("BasePart") then
			attach(main, p)
		else
			p.Parent = main
		end
		return p
	end

	-- coquille : brillante à partir de Rare
	main.Reflectance = if r >= 3 then 0.18 else 0
	for _, p in main:GetChildren() do
		if p.Name == "EggTip" then
			p.Reflectance = main.Reflectance
		end
	end

	-- ceintures (bande aplatie un peu plus large que la coquille)
	local belts = if r >= 3 then { { 0.05, 2.08 }, { 0.85, 1.76 } } elseif r >= 2 then { { 0.05, 2.08 } } else {}
	for i, belt in belts do
		local band = piece("EggBand", Vector3.new(belt[2], 0.5, belt[2]) * s, cf * CFrame.new(0, belt[1] * s, 0))
		band.Color = if tier == "Secret" then RAINBOW[(i * 2) % #RAINBOW + 1] else tint
		band.Material = if glow then Enum.Material.Neon else Enum.Material.SmoothPlastic
		deco(band)
	end

	-- gemme au sommet (Épique et plus)
	if r >= 4 then
		local gem = piece("EggGem", Vector3.new(0.5, 0.6, 0.5) * s, cf * CFrame.new(0, 1.62 * s, 0))
		gem.Color = if tier == "Secret" then RAINBOW[1] else tint
		gem.Material = Enum.Material.Neon
		deco(gem)
	end

	-- halo, lumière et étincelles discrètes (Légendaire et plus)
	if glow then
		local width = (if r >= 6 then 3.8 else 3.2) * s
		local halo = piece("EggHalo", Vector3.new(0.06, width, width), cf * CFrame.new(0, -1.02 * s, 0) * CFrame.Angles(0, 0, math.rad(90)),
			"Cylinder")
		halo.Color = tint
		halo.Material = Enum.Material.Neon
		halo.Transparency = 0.55
		deco(halo)

		local light = Instance.new("PointLight")
		light.Name = "EggLight"
		light.Color = tint
		light.Range = (if r >= 6 then 10 else 7) * s
		light.Brightness = if r >= 6 then 2 else 1.2
		light.Shadows = false
		deco(light)

		local sparkles = Instance.new("ParticleEmitter")
		sparkles.Name = "EggSparkles"
		sparkles.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		sparkles.Color = if tier == "Secret" then ColorSequence.new(RAINBOW[1], RAINBOW[4]) else ColorSequence.new(tint)
		sparkles.LightEmission = 1
		sparkles.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.25 * s), NumberSequenceKeypoint.new(1, 0) })
		sparkles.Transparency = NumberSequence.new(0.2)
		sparkles.Lifetime = NumberRange.new(1, 1.6)
		sparkles.Speed = NumberRange.new(0.4, 0.9)
		sparkles.SpreadAngle = Vector2.new(180, 180)
		sparkles.Rate = if r >= 7 then 6 elseif r >= 6 then 4 else 2.5
		deco(sparkles)
	end

	-- taches : couleur de rareté dès Peu commun, néon dès Épique
	for _, p in main:GetChildren() do
		if p.Name == "EggSpot" then
			p.Color = if tier == "Secret" then RAINBOW[(p:GetAttribute("Index") or 1) % #RAINBOW + 1] else tint
			p.Material = if r >= 4 then Enum.Material.Neon else Enum.Material.SmoothPlastic
		end
	end
end

-- cf = centre de la base ronde. scale 1 : 2 studs de large, 2,6 de haut (de -1,05 à +1,55).
-- tier : rareté de l'œuf (Eggs[...].tier) ; absent = Commun.
function EggModel.build(name: string, cf: CFrame, color: Color3, scale: number?, tier: string?): Part
	local s = scale or 1
	local main = piece(name, Vector3.new(2, 2.1, 2) * s, cf)
	main.Anchored = true
	main.Color = color
	main:SetAttribute("Scale", s)
	local tip = piece("EggTip", Vector3.new(1.7, 2.3, 1.7) * s, cf * CFrame.new(0, 0.4 * s, 0))
	tip.Color = color
	attach(main, tip)
	for i, spot in SPOTS do
		local y = spot[2] * 0.75 * s
		local r = math.sqrt(1 - (y / (1.05 * s)) ^ 2) * s * 0.97
		local at = cf * CFrame.new(math.cos(spot[1]) * r, y, math.sin(spot[1]) * r)
		local p = piece("EggSpot", Vector3.new(0.55, 0.5, 0.16) * s, CFrame.lookAt(at.Position, (cf * CFrame.new(0, y, 0)).Position))
		p:SetAttribute("Index", i)
		attach(main, p)
	end
	decorate(main, tier, color)
	return main
end

-- Change la couleur et la rareté (si données) et la visibilité de tout l'œuf.
function EggModel.paint(main: BasePart, color: Color3?, visible: boolean, tier: string?)
	if color then
		main.Color = color
		for _, p in main:GetChildren() do
			if p.Name == "EggTip" then
				p.Color = color
			end
		end
	end
	if color or (tier and tier ~= main:GetAttribute("Tier")) then
		decorate(main, tier or main:GetAttribute("Tier"), main.Color)
	end
	for _, p in { main, table.unpack(main:GetChildren()) } do
		if p:IsA("BasePart") then
			p.Transparency = if not visible then 1 elseif p.Name == "EggHalo" then 0.55 else 0
		elseif p:IsA("Light") or p:IsA("ParticleEmitter") then
			p.Enabled = visible
		end
	end
end

return EggModel
