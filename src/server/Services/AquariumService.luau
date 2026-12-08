-- Parcelles du Quartier des Aquariums (section 3.2 B) : construction, attribution, libération, téléportation.
-- L'état visible de chaque aquarium (poissons, couveuses, coffre) est publié dans ReplicatedStorage.Plots :
-- le client dessine et anime les poissons à partir de cet état (le serveur n'envoie que l'état).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local AquariumConfig = require(Shared.Config.Aquarium)
local Bonuses = require(Shared.Bonuses)
local MapConfig = require(Shared.Config.Map)
local Layout = require(Shared.Layout)
local Net = require(Shared.Net)
local DataService = require(script.Parent.DataService)
local P = require(script.Parent.Parent.Map.Props)

local AquariumService = {}

local plots = {} -- [index] = { index, model, sign, chestLabel, state, owner }
local byPlayer = {} -- [Player] = plot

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

local function billboard(adornee: BasePart, height: number, size: UDim2, maxDistance: number): TextLabel
	local gui = Instance.new("BillboardGui")
	gui.Size = size
	gui.StudsOffsetWorldSpace = Vector3.new(0, height, 0)
	gui.MaxDistance = maxDistance
	local text = Instance.new("TextLabel")
	text.Size = UDim2.fromScale(1, 1)
	text.BackgroundTransparency = 1
	text.Font = Enum.Font.FredokaOne
	text.TextScaled = true
	text.TextColor3 = Color3.new(1, 1, 1)
	text.TextStrokeTransparency = 0.3
	text.Parent = gui
	gui.Parent = adornee
	return text
end

-- Couleur d'accent de chaque parcelle (arche, bordure du toit) : on reconnaît la sienne de loin.
local ACCENTS = {
	Color3.fromRGB(255, 118, 98), Color3.fromRGB(64, 202, 205), Color3.fromRGB(246, 202, 84), Color3.fromRGB(255, 170, 195),
	Color3.fromRGB(170, 130, 255), Color3.fromRGB(110, 220, 170), Color3.fromRGB(100, 170, 255), Color3.fromRGB(255, 160, 80),
}

local function stateFolder(name: string, parent: Instance)
	local f = Instance.new("Folder")
	f.Name = name
	f.Parent = parent
	return f
end

-- Construit la parcelle i. Repère local : -Z = entrée (vers le lagon), +Z = fond.
local function buildPlot(i: number, parent: Instance, statesRoot: Instance)
	local cf = Layout.plot(i)
	local half = AquariumConfig.PlotSize / 2
	local model = Instance.new("Model")
	model.Name = "Plot" .. i

	-- plancher posé sur le sol : de G à G + PlotFloor
	part({ Name = "Ground", Size = Vector3.new(AquariumConfig.PlotSize, Layout.PlotFloor, AquariumConfig.PlotSize), Material = Enum.Material.WoodPlanks,
		Color = Color3.fromRGB(225, 205, 170), CFrame = cf * CFrame.new(0, -Layout.PlotFloor / 2, 0), Parent = model })
	local accent = ACCENTS[(i - 1) % #ACCENTS + 1]
	local rng = Random.new(i) -- décor identique à chaque démarrage
	-- Barrière blanche sur les côtés et devant (portail ouvert au milieu), allée pavée, buissons, fleurs, lampadaires
	local function at(x: number, z: number): Vector3
		return (cf * CFrame.new(x, 0, z)).Position
	end
	local edge = half - 0.5
	P.fence(at(-edge, -edge), at(-edge, half - 37), model)
	P.fence(at(edge, -edge), at(edge, half - 37), model)
	P.fence(at(-edge, -edge), at(-11, -edge), model)
	P.fence(at(edge, -edge), at(11, -edge), model)
	part({ Name = "Walkway", Size = Vector3.new(7, 0.2, 14), Material = Enum.Material.Pavement, Color = Color3.fromRGB(236, 230, 218),
		CFrame = cf * CFrame.new(0, 0.1, -half + 7), Parent = model })
	for _, x in { -1, 1 } do
		P.lamp(cf * CFrame.new(x * 26, 0, -half + 3), model)
		P.bush(cf * CFrame.new(x * 15, 0, -half + 3), 3.5, model, rng)
		P.flowers(cf * CFrame.new(x * 6, 0, -half + 9), model, rng)
	end

	-- Pavillon en verre : structure en bois clair, grandes vitres, ouvert côté entrée
	local pavilion = Instance.new("Model")
	pavilion.Name = "Pavilion"
	local glass = { Material = Enum.Material.Glass, Transparency = 0.7, Color = Color3.fromRGB(200, 235, 255) }
	local function glassPart(name, size, offset)
		local p = part({ Name = name, Size = size, CFrame = cf * offset, Parent = pavilion })
		for k, v in glass do
			p[k] = v
		end
		return p
	end
	glassPart("BackWall", Vector3.new(56, 18, 0.5), CFrame.new(0, 9, half - 1))
	glassPart("LeftWall", Vector3.new(0.5, 18, 36), CFrame.new(-28, 9, half - 19))
	glassPart("RightWall", Vector3.new(0.5, 18, 36), CFrame.new(28, 9, half - 19))
	glassPart("Roof", Vector3.new(57, 0.5, 37), CFrame.new(0, 18.25, half - 19))
	for _, x in { -28, 28 } do
		for _, z in { half - 1, half - 37 } do
			part({ Name = "Post", Size = Vector3.new(1, 18, 1), Color = Color3.fromRGB(235, 215, 180), CFrame = cf * CFrame.new(x, 9, z), Parent = pavilion })
		end
	end
	for _, trim in { { 0, half - 1, 57.5, 1 }, { 0, half - 37, 57.5, 1 }, { -28, half - 19, 1, 37 }, { 28, half - 19, 1, 37 } } do
		part({ Name = "RoofTrim", Size = Vector3.new(trim[3], 1, trim[4]), Color = accent, CFrame = cf * CFrame.new(trim[1], 18.8, trim[2]), Parent = pavilion })
	end
	pavilion.Parent = model

	-- Bassin principal (le client y dessine les poissons)
	local tankCf = Layout.tank(i)
	local size = AquariumConfig.TankSize
	part({ Name = "TankStand", Size = Vector3.new(size.X + 1, 3, size.Z + 1), Color = Color3.fromRGB(120, 85, 55),
		CFrame = tankCf * CFrame.new(0, -size.Y / 2 - 1.5, 0), Parent = model })
	part({ Name = "TankGlass", Size = size, Material = Enum.Material.Glass, Transparency = 0.75, Color = Color3.fromRGB(120, 200, 255),
		CFrame = tankCf, Parent = model })
	part({ Name = "TankSand", Size = Vector3.new(size.X, 0.6, size.Z), Color = Color3.fromRGB(240, 220, 160), Material = Enum.Material.Sand,
		CFrame = tankCf * CFrame.new(0, -size.Y / 2 + 0.3, 0), CanCollide = false, CanQuery = false, Parent = model })

	-- Couveuses en coquillage : toutes construites, seules celles débloquées sont actives
	local incubators = Instance.new("Folder")
	incubators.Name = "Incubators"
	for slot = 1, AquariumConfig.MaxIncubators do
		local shell = part({ Name = "Incubator" .. slot, Shape = Enum.PartType.Cylinder, Size = Vector3.new(1.4, 5, 5),
			Color = Color3.fromRGB(250, 225, 230), Material = Enum.Material.SmoothPlastic,
			CFrame = Layout.incubator(i, slot) * CFrame.new(0, 0.7, 0) * CFrame.Angles(0, 0, math.rad(90)), Parent = incubators })
		shell:SetAttribute("Slot", slot)
		-- valve arrière ouverte en éventail (côtes alternées), enfants de la couveuse : même transparence (client)
		local hinge = Layout.incubator(i, slot) * CFrame.new(0, 1.3, 2.2) * CFrame.Angles(math.rad(-22), 0, 0)
		for k = -3, 3 do
			local rib = part({ Name = "ShellRib", Size = Vector3.new(1.1, 4, 0.4), CanCollide = false, CanQuery = false,
				Color = if k % 2 == 0 then Color3.fromRGB(250, 225, 230) else Color3.fromRGB(255, 190, 200),
				CFrame = hinge * CFrame.Angles(0, 0, math.rad(k * 22)) * CFrame.new(0, 2, 0), Parent = shell })
			local mesh = Instance.new("SpecialMesh")
			mesh.MeshType = Enum.MeshType.Sphere
			mesh.Parent = rib
		end
		part({ Name = "ShellRib", Shape = Enum.PartType.Ball, Size = Vector3.new(1, 1, 1), Color = Color3.fromRGB(255, 190, 200),
			CanCollide = false, CanQuery = false, CFrame = hinge, Parent = shell })
		local prompt = Instance.new("ProximityPrompt")
		prompt.Name = "IncubatorPrompt"
		prompt.ActionText = "Couver un œuf"
		prompt.ObjectText = "Couveuse"
		prompt.HoldDuration = 0
		prompt.MaxActivationDistance = 10
		prompt.RequiresLineOfSight = false
		prompt.Enabled = false -- activée pour le propriétaire, côté client
		prompt.Parent = shell
	end
	incubators.Parent = model

	-- Coffre collecteur
	-- Coffre au trésor : caisse en bois (pièce « Chest », touchée par IncomeService), couvercle bombé, ferrures dorées.
	local chestCf = Layout.chest(i)
	local gold, wood, darkWood = Color3.fromRGB(246, 202, 84), Color3.fromRGB(160, 100, 58), Color3.fromRGB(110, 66, 40)
	local chest = part({ Name = "Chest", Size = Vector3.new(5, 2.4, 3.5), Color = wood, Material = Enum.Material.WoodPlanks,
		CFrame = chestCf * CFrame.new(0, 1.2, 0), Parent = model })
	local function chestPiece(name: string, size: Vector3, cf: CFrame, color: Color3, shape: Enum.PartType?)
		part({ Name = name, Size = size, CFrame = chestCf * cf, Color = color, Shape = shape or Enum.PartType.Block,
			Material = if color == gold then Enum.Material.Metal else Enum.Material.Wood, CanCollide = false, Parent = model })
	end
	-- couvercle : demi-cylindre couché le long de X
	chestPiece("ChestLid", Vector3.new(5, 3.5, 3.5), CFrame.new(0, 2.4, 0), darkWood, Enum.PartType.Cylinder)
	chestPiece("ChestTrim", Vector3.new(5.2, 0.35, 3.7), CFrame.new(0, 0.18, 0), gold)
	chestPiece("ChestTrim", Vector3.new(5.2, 0.3, 3.7), CFrame.new(0, 2.35, 0), gold)
	for _, x in { -1.7, 1.7 } do
		chestPiece("ChestBand", Vector3.new(0.45, 2.45, 3.62), CFrame.new(x, 1.2, 0), gold)
		chestPiece("ChestBand", Vector3.new(0.45, 3.62, 3.62), CFrame.new(x, 2.4, 0), gold, Enum.PartType.Cylinder)
	end
	chestPiece("ChestLock", Vector3.new(0.9, 1.1, 0.3), CFrame.new(0, 2.1, -1.85), gold)
	chestPiece("ChestKeyhole", Vector3.new(0.2, 0.4, 0.1), CFrame.new(0, 2, -2.02), darkWood)
	-- pièces qui dépassent du couvercle
	for k, offset in { Vector3.new(-1, 4.1, -0.6), Vector3.new(-0.2, 4.2, 0.1), Vector3.new(0.8, 4.05, -0.4) } do
		part({ Name = "ChestCoin", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.2, 1, 1), Color = gold, Material = Enum.Material.Metal,
			CFrame = chestCf * CFrame.new(offset) * CFrame.Angles(0, k, math.rad(70)), CanCollide = false, Parent = model })
	end
	local chestLabel = billboard(chest, 4.8, UDim2.fromOffset(130, 32), 70)
	chestLabel.Text = "💰 0"
	local chestPrompt = Instance.new("ProximityPrompt")
	chestPrompt.Name = "ChestPrompt"
	chestPrompt.ActionText = "Collecter"
	chestPrompt.ObjectText = "Coffre"
	chestPrompt.MaxActivationDistance = 12
	chestPrompt.RequiresLineOfSight = false
	chestPrompt.Parent = chest

	-- Arche d'entrée : nom et niveau du propriétaire, bouton cœur « J'aime » (SocialService)
	for _, x in { -10, 10 } do
		part({ Name = "ArchPost", Size = Vector3.new(1.5, 14, 1.5), Color = Color3.fromRGB(235, 215, 180), CFrame = cf * CFrame.new(x, 7, -half + 1), Parent = model })
	end
	local beam = part({ Name = "ArchBeam", Size = Vector3.new(22, 2, 2), Color = accent, CFrame = cf * CFrame.new(0, 14, -half + 1), Parent = model })
	-- taille mixte (studs + pixels) : rapetisse avec la distance au lieu de déborder de l'écran
	local sign = billboard(beam, 4, UDim2.new(4.5, 70, 0.9, 12), 110)
	local heart = part({ Name = "LikeHeart", Shape = Enum.PartType.Ball, Size = Vector3.new(2.5, 2.5, 2.5), Material = Enum.Material.Neon,
		Color = Color3.fromRGB(255, 90, 140), CFrame = cf * CFrame.new(12, 5, -half + 1), Parent = model })
	local likePrompt = Instance.new("ProximityPrompt")
	likePrompt.Name = "LikePrompt"
	likePrompt.ActionText = "J'aime ❤️"
	likePrompt.ObjectText = "Aquarium"
	likePrompt.MaxActivationDistance = 12
	likePrompt.RequiresLineOfSight = false
	likePrompt.Parent = heart

	-- Pad de téléportation vers la place
	local pad = part({ Name = "TeleportPad", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.6, 7, 7), Material = Enum.Material.Neon,
		Color = Color3.fromRGB(80, 220, 255), CFrame = cf * CFrame.new(-16, 0.3, -half + 9) * CFrame.Angles(0, 0, math.rad(90)),
		CanCollide = false, Parent = model })
	billboard(pad, 3, UDim2.fromOffset(160, 30), 50).Text = "Retour à la place"
	local lastTeleport = {}
	pad.Touched:Connect(function(hit)
		local player = Players:GetPlayerFromCharacter(hit.Parent)
		if player and os.clock() - (lastTeleport[player] or 0) > 3 then
			lastTeleport[player] = os.clock()
			player.Character:PivotTo(Layout.zone("Spawn") * CFrame.new(0, 4, -20))
		end
	end)

	model.Parent = parent

	-- État publié pour les clients
	local state = stateFolder(tostring(i), statesRoot)
	stateFolder("Fish", state)
	stateFolder("Incubators", state)

	return { index = i, model = model, sign = sign, chestLabel = chestLabel, state = state, owner = nil }
end

local function setFree(plot)
	plot.owner = nil
	plot.sign.Text = "Parcelle libre"
	plot.chestLabel.Text = "💰 0"
	plot.state:SetAttribute("OwnerUserId", nil)
	plot.state:SetAttribute("Incubators", 0)
	plot.state.Fish:ClearAllChildren()
	plot.state.Incubators:ClearAllChildren()
	local decorations = plot.model:FindFirstChild("Decorations")
	if decorations then
		decorations:ClearAllChildren()
	end
end

function AquariumService.build()
	local folder = Instance.new("Folder")
	folder.Name = "Plots"
	local statesRoot = Instance.new("Folder")
	statesRoot.Name = "Plots"
	statesRoot.Parent = ReplicatedStorage
	for i = 1, #MapConfig.PlotAngles do
		plots[i] = buildPlot(i, folder, statesRoot)
		setFree(plots[i])
	end
	folder.Parent = workspace
end

-- Nombre de couveuses et de places de poissons (les améliorations s'ajouteront en phase 4).
function AquariumService.incubatorCount(data): number
	return Bonuses.incubators(data)
end

function AquariumService.fishSlots(data): number
	return Bonuses.fishSlots(data)
end

function AquariumService.refreshSign(player: Player)
	local plot = byPlayer[player]
	local data = DataService.get(player)
	if plot and data then
		plot.sign.Text = string.format("Aquarium de %s · Niv. %d · Beauté %d", player.DisplayName, data.Level, Bonuses.beauty(data))
		plot.state:SetAttribute("Incubators", AquariumService.incubatorCount(data))
	end
end

-- Donne la première parcelle libre. nil si le serveur est plein.
function AquariumService.assign(player: Player)
	for _, plot in plots do
		if not plot.owner then
			plot.owner = player
			byPlayer[player] = plot
			plot.state:SetAttribute("OwnerUserId", player.UserId)
			AquariumService.refreshSign(player)
			return plot
		end
	end
	return nil
end

function AquariumService.release(player: Player)
	local plot = byPlayer[player]
	if plot then
		byPlayer[player] = nil
		setFree(plot)
	end
end

function AquariumService.get(player: Player)
	return byPlayer[player]
end

function AquariumService.all()
	return plots
end

-- Publication de l'état visible (appelée par FishService, EggService et la boucle du coffre).
function AquariumService.publishFish(player: Player, uid: string, fish)
	local plot = byPlayer[player]
	if not plot then
		return
	end
	local entry = plot.state.Fish:FindFirstChild(uid)
	if fish == nil or fish.Location ~= "Aquarium" then
		if entry then
			entry:Destroy()
		end
		return
	end
	if not entry then
		entry = Instance.new("Folder")
		entry.Name = uid
	end
	entry:SetAttribute("Species", fish.Species)
	entry:SetAttribute("Grown", fish.Grown)
	entry:SetAttribute("GrowingSince", fish.GrowingSince)
	entry:SetAttribute("Mutation", fish.Mutation)
	entry:SetAttribute("Weight", fish.Weight)
	entry:SetAttribute("Speed", fish.Speed)
	entry:SetAttribute("FeedFrom", fish.FeedFrom)
	entry:SetAttribute("FeedUntil", fish.FeedUntil)
	entry:SetAttribute("Nickname", fish.Nickname)
	entry.Parent = plot.state.Fish
end

function AquariumService.publishIncubator(player: Player, slot: string, incubator)
	local plot = byPlayer[player]
	if not plot then
		return
	end
	local entry = plot.state.Incubators:FindFirstChild(slot)
	if incubator == nil then
		if entry then
			entry:Destroy()
		end
		return
	end
	if not entry then
		entry = Instance.new("Folder")
		entry.Name = slot
	end
	entry:SetAttribute("EggType", incubator.EggType)
	entry:SetAttribute("StartTime", incubator.StartTime)
	entry:SetAttribute("HatchTime", incubator.HatchTime)
	entry.Parent = plot.state.Incubators
end

function AquariumService.publishChest(player: Player, coins: number)
	local plot = byPlayer[player]
	if plot then
		plot.chestLabel.Text = "💰 " .. math.floor(coins)
		plot.state:SetAttribute("ChestCoins", math.floor(coins))
	end
end

-- Devant l'entrée d'une parcelle, tourné vers le bassin (retour maison et visites).
function AquariumService.entrance(plot): CFrame
	return Layout.plot(plot.index) * CFrame.new(0, 4, -AquariumConfig.PlotSize / 2 + 6) * CFrame.Angles(0, math.pi, 0)
end

function AquariumService.sendHome(player: Player)
	local plot = byPlayer[player]
	local character = player.Character
	if plot and character then
		character:PivotTo(AquariumService.entrance(plot))
	end
end

Net.handle("GoHome", function(player)
	if not byPlayer[player] then
		return { ok = false, reason = "Tu n'as pas encore de parcelle." }
	end
	AquariumService.sendHome(player)
	return { ok = true }
end)

Players.PlayerRemoving:Connect(AquariumService.release)

return AquariumService
