-- Petits éléments de décor réutilisables (pièces, lanternes, sapins, rochers, maillages low poly, panneaux) pour la carte et les parcelles.

local InsertService = game:GetService("InsertService")
local AssetIds = require(game:GetService("ReplicatedStorage").Shared.AssetIds)

local Props = {}

local CYL_UP = CFrame.Angles(0, 0, math.rad(90)) -- un cylindre s'allonge sur X : on le dresse sur Y

function Props.part(props, className: string?)
	local p = Instance.new(className or "Part")
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	for k, v in props do
		p[k] = v
	end
	return p
end

-- Cylindre debout : cf = centre de la base au sol.
function Props.cylinder(name: string, cf: CFrame, height: number, diameter: number, color: Color3, parent: Instance, extra)
	local p = Props.part({ Name = name, Shape = Enum.PartType.Cylinder, Size = Vector3.new(height, diameter, diameter), Color = color,
		CFrame = cf * CFrame.new(0, height / 2, 0) * CYL_UP, Material = Enum.Material.SmoothPlastic })
	for k, v in extra or {} do
		p[k] = v
	end
	p.Parent = parent
	return p
end

function Props.folder(name: string, parent: Instance)
	local f = Instance.new("Folder")
	f.Name = name
	f.Parent = parent
	return f
end

function Props.light(adornee: BasePart, color: Color3, range: number, brightness: number, className: string?)
	local light = Instance.new(className or "PointLight")
	light.Color = color
	light.Range = range
	light.Brightness = brightness
	light.Shadows = false
	light.Parent = adornee
	return light
end

-- Lanterne sur poteau : lumière chaude orangée qui vacille (tag « Lantern », animée par le client).
local WARM = Color3.fromRGB(255, 170, 80)
function Props.lantern(cf: CFrame, height: number, parent: Instance)
	local model = Instance.new("Model")
	model.Name = "Lantern"
	Props.cylinder("Post", cf, height, 0.5, Color3.fromRGB(70, 50, 35), model, { Material = Enum.Material.Wood })
	local top = cf * CFrame.new(0, height + 0.7, 0)
	Props.part({ Name = "Cap", Size = Vector3.new(1.3, 0.25, 1.3), Color = Color3.fromRGB(40, 35, 30), CFrame = top * CFrame.new(0, 0.75, 0), Parent = model })
	Props.part({ Name = "Base", Size = Vector3.new(1.1, 0.2, 1.1), Color = Color3.fromRGB(40, 35, 30), CFrame = top * CFrame.new(0, -0.7, 0), Parent = model })
	local glass = Props.part({ Name = "Glass", Size = Vector3.new(0.8, 1.2, 0.8), Color = Color3.fromRGB(255, 190, 110), Material = Enum.Material.Neon,
		CFrame = top, CanCollide = false, Parent = model })
	for _, x in { -0.45, 0.45 } do
		for _, z in { -0.45, 0.45 } do
			Props.part({ Name = "Bar", Size = Vector3.new(0.12, 1.3, 0.12), Color = Color3.fromRGB(40, 35, 30), CFrame = top * CFrame.new(x, 0, z), Parent = model })
		end
	end
	local light = Props.light(glass, WARM, 18, 1.6)
	game:GetService("CollectionService"):AddTag(light, "Lantern")
	model.Parent = parent
	return model
end

-- Maillage low poly téléversé (AssetIds.Models) : chargé une fois, puis cloné. Pivot = centre de la base au sol.
-- Rend nil si le chargement échoue (Studio hors ligne, asset refusé) : l'appelant garde alors sa version en pièces.
local templates = {}
function Props.mesh(name: string): Model?
	if templates[name] == nil then
		local ok, asset = pcall(InsertService.LoadAsset, InsertService, AssetIds.Models[name])
		local model = ok and asset:FindFirstChildOfClass("Model")
		if model then
			local cf, size = model:GetBoundingBox()
			model.WorldPivot = CFrame.new(cf.X, cf.Y - size.Y / 2, cf.Z)
			for _, d in model:GetDescendants() do
				if d:IsA("BasePart") then
					d.Anchored = true
					d.Material = Enum.Material.SmoothPlastic -- facettes nettes
				end
			end
		else
			warn("Props.mesh : " .. name .. " indisponible, décor en pièces simples", asset)
		end
		templates[name] = model or false
	end
	return if templates[name] then templates[name]:Clone() else nil
end

-- Pose un maillage (pivot sur cf, échelle uniforme) ; colors = couleur par nom de pièce ({ Foliage = ... }).
function Props.placeMesh(name: string, cf: CFrame, scale: number, colors, parent: Instance): Model?
	local model = Props.mesh(name)
	if not model then
		return nil
	end
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") and colors[d.Name] then
			d.Color = colors[d.Name]
		end
	end
	model:ScaleTo(scale)
	model:PivotTo(cf)
	model.Parent = parent
	return model
end

-- Sapin : maillage PineA/B/C (≈ 10 studs de haut à l'échelle 1), ou silhouette en cônes si les maillages manquent.
local PINES = { "PineA", "PineB", "PineC" }
local CONE = "rbxassetid://1033714" -- maillage cône classique de Roblox
function Props.pine(cf: CFrame, height: number, parent: Instance, rng: Random)
	local green = Color3.fromRGB(14, 32, 30):Lerp(Color3.fromRGB(22, 46, 40), rng:NextNumber())
	local mesh = Props.placeMesh(PINES[rng:NextInteger(1, 3)], cf * CFrame.Angles(0, rng:NextNumber(0, 6), 0), height / 10,
		{ Foliage = green, Trunk = Color3.fromRGB(35, 25, 20) }, parent)
	if mesh then
		mesh.Name = "Pine"
		return mesh
	end
	local model = Instance.new("Model")
	model.Name = "Pine"
	Props.cylinder("Trunk", cf, height * 0.25, height * 0.06, Color3.fromRGB(35, 25, 20), model)
	for i = 0, 2 do
		local w = height * (0.5 - i * 0.12)
		local h = height * 0.42
		local cone = Props.part({ Name = "Cone", Size = Vector3.new(w, h, w), Color = green, Material = Enum.Material.Grass,
			CFrame = cf * CFrame.new(0, height * 0.2 + i * height * 0.22 + h / 2, 0) * CFrame.Angles(0, rng:NextNumber(0, 6), 0), CastShadow = false })
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.FileMesh
		mesh.MeshId = CONE
		mesh.Scale = Vector3.new(w, h, w) * 0.5
		mesh.Parent = cone
		cone.Parent = model
	end
	model.Parent = parent
	return model
end

-- Rocher moussu : maillage RockA/B/C (size ≈ largeur, base à cf - 0.1 × size), ou bloc d'ardoise.
-- Rend un Model (maillage) ou une Part (secours).
local ROCKS = { "RockA", "RockB", "RockC" }
function Props.rock(cf: CFrame, size: number, parent: Instance, rng: Random, color: Color3?)
	color = color or Color3.fromRGB(70, 75, 85)
	local mesh = Props.placeMesh(ROCKS[rng:NextInteger(1, 3)], cf * CFrame.new(0, -0.1 * size, 0) * CFrame.Angles(0, rng:NextNumber(0, 6), 0), size / 2.2,
		{ Rock = color, Moss = Color3.fromRGB(40, 70, 50) }, parent)
	if mesh then
		mesh.Name = "Rock"
		return mesh
	end
	local p = Props.part({ Name = "Rock", Size = Vector3.new(size, size * 0.6, size * 0.8), Color = color,
		Material = Enum.Material.Slate, CFrame = cf * CFrame.new(0, size * 0.2, 0) * CFrame.Angles(rng:NextNumber(-0.3, 0.3), rng:NextNumber(0, 6), rng:NextNumber(-0.3, 0.3)) })
	p.Parent = parent
	return p
end

-- Texte flottant au-dessus d'un élément (taille mixte studs + pixels : rapetisse avec la distance).
function Props.label(adornee: BasePart, text: string, height: number, maxDistance: number?, color: Color3?, size: UDim2?)
	local gui = Instance.new("BillboardGui")
	gui.Name = "Label"
	gui.Size = size or UDim2.new(8, 60, 1.6, 14)
	gui.StudsOffsetWorldSpace = Vector3.new(0, height, 0)
	gui.MaxDistance = maxDistance or 120
	gui.LightInfluence = 0
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.FontFace = Font.fromEnum(Enum.Font.FredokaOne)
	label.TextScaled = true
	label.Text = text
	label.TextColor3 = color or Color3.new(1, 1, 1)
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 2.5
	stroke.Color = Color3.fromRGB(10, 15, 30)
	stroke.Parent = label
	label.Parent = gui
	gui.Parent = adornee
	return label
end

-- Prompt « E » sur un élément : le client écoute son nom.
function Props.prompt(parent: Instance, name: string, action: string, object: string, distance: number?)
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = name
	prompt.ActionText = action
	prompt.ObjectText = object
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = distance or 10
	prompt.RequiresLineOfSight = false
	prompt.Parent = parent
	return prompt
end

return Props
