-- Œuf 3D partagé (couveuses côté client, bassins de marée côté serveur) : base ronde, pointe plus fine, taches claires.
-- La pièce principale (ancrée) porte le nom donné ; les autres lui sont soudées et suivent ses déplacements de CFrame.

local EggModel = {}

-- Taches : { angle autour de l'œuf, hauteur relative (-1 bas, 1 haut) }
local SPOTS = { { 0, 0.15 }, { 1.3, -0.35 }, { 2.4, 0.45 }, { 3.6, -0.05 }, { 4.9, 0.35 }, { 5.6, -0.45 } }

local function piece(name: string, size: Vector3, cf: CFrame): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.CanCollide = false
	p.CanQuery = false
	p.Material = Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = p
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

local function spotColor(color: Color3): Color3
	return color:Lerp(Color3.new(1, 1, 1), 0.55)
end

-- cf = centre de la base ronde. scale 1 : 2 studs de large, 2,6 de haut (de -1,05 à +1,55).
function EggModel.build(name: string, cf: CFrame, color: Color3, scale: number?): Part
	local s = scale or 1
	local main = piece(name, Vector3.new(2, 2.1, 2) * s, cf)
	main.Anchored = true
	main.Color = color
	local tip = piece("EggTip", Vector3.new(1.7, 2.3, 1.7) * s, cf * CFrame.new(0, 0.4 * s, 0))
	tip.Color = color
	attach(main, tip)
	for _, spot in SPOTS do
		local y = spot[2] * 0.75 * s
		local r = math.sqrt(1 - (y / (1.05 * s)) ^ 2) * s * 0.97
		local at = cf * CFrame.new(math.cos(spot[1]) * r, y, math.sin(spot[1]) * r)
		local p = piece("EggSpot", Vector3.new(0.55, 0.5, 0.16) * s, CFrame.lookAt(at.Position, (cf * CFrame.new(0, y, 0)).Position))
		p.Color = spotColor(color)
		attach(main, p)
	end
	return main
end

-- Change la couleur (si donnée) et la visibilité de tout l'œuf.
function EggModel.paint(main: BasePart, color: Color3?, visible: boolean)
	for _, p in { main, table.unpack(main:GetChildren()) } do
		if p:IsA("BasePart") then
			p.Transparency = if visible then 0 else 1
			if color then
				p.Color = if p.Name == "EggSpot" then spotColor(color) else color
			end
		end
	end
end

return EggModel
