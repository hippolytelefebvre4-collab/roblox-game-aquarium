-- Aquariums : construction des emplacements, attribution à l'arrivée, libération au départ.
-- Modèles = formes de couleur (placeholders) en attendant les vrais visuels.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)

local Tanks = {}

-- Taille de l'eau de l'aquarium (largeur, hauteur, profondeur). Les poissons nagent dedans.
Tanks.WaterSize = Vector3.new(16, 8, 8)
local STAND_HEIGHT = 4
local SPACING_X = 40 -- écart entre deux aquariums d'une même rangée
local ROW_Z = 30 -- distance de chaque rangée à l'allée centrale

local tanks = {} -- liste des emplacements
local byPlayer = {} -- [Player] = tank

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

-- Emplacement i : deux rangées face à face, de part et d'autre de l'allée centrale (z = 0).
local function slotFrame(i: number): CFrame
	local perRow = math.ceil(Config.TankCount / 2)
	local row = if i <= perRow then 0 else 1
	local col = (i - 1) % perRow
	local x = (col - (perRow - 1) / 2) * SPACING_X
	local pos = Vector3.new(x, 0, if row == 0 then -ROW_Z else ROW_Z)
	-- l'avant de l'aquarium regarde l'allée
	return CFrame.lookAt(pos, Vector3.new(x, 0, 0))
end

local function buildTank(i: number, parent: Instance)
	local cf = slotFrame(i)
	local model = Instance.new("Model")
	model.Name = "Tank" .. i

	part({ Name = "Pad", Size = Vector3.new(30, 1, 26), CFrame = cf * CFrame.new(0, 0.5, 4),
		Color = Color3.fromRGB(230, 215, 180), Material = Enum.Material.WoodPlanks, Parent = model })
	part({ Name = "Stand", Size = Vector3.new(Tanks.WaterSize.X + 1, STAND_HEIGHT, Tanks.WaterSize.Z + 1),
		CFrame = cf * CFrame.new(0, 1 + STAND_HEIGHT / 2, 6), Color = Color3.fromRGB(90, 60, 40),
		Material = Enum.Material.Wood, Parent = model })
	-- Centre de l'eau : repère pour placer les poissons.
	local waterCFrame = cf * CFrame.new(0, 1 + STAND_HEIGHT + Tanks.WaterSize.Y / 2, 6)
	part({ Name = "Water", Size = Tanks.WaterSize, CFrame = waterCFrame, Color = Color3.fromRGB(110, 190, 255),
		Material = Enum.Material.Glass, Transparency = 0.6, Parent = model })
	part({ Name = "Gravel", Size = Vector3.new(Tanks.WaterSize.X, 0.4, Tanks.WaterSize.Z),
		CFrame = waterCFrame * CFrame.new(0, -Tanks.WaterSize.Y / 2 + 0.2, 0), Color = Color3.fromRGB(240, 220, 160),
		Material = Enum.Material.Sand, CanCollide = false, CanQuery = false, Parent = model })

	-- Panneau au-dessus : nom du propriétaire
	local signAnchor = part({ Name = "Sign", Size = Vector3.new(1, 1, 1), Transparency = 1, CanCollide = false,
		CanQuery = false, CFrame = waterCFrame * CFrame.new(0, Tanks.WaterSize.Y / 2 + 3, 0), Parent = model })
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(260, 50)
	gui.MaxDistance = 120
	gui.Parent = signAnchor
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextStrokeTransparency = 0.4
	label.Parent = gui

	local fishFolder = Instance.new("Folder")
	fishFolder.Name = "Fish"
	fishFolder.Parent = model
	model.Parent = parent

	return {
		index = i,
		model = model,
		waterCFrame = waterCFrame,
		fishFolder = fishFolder,
		label = label,
		-- devant l'aquarium, tourné vers lui
		spawnCFrame = CFrame.lookAt((cf * CFrame.new(0, 3, -6)).Position, waterCFrame.Position * Vector3.new(1, 0, 1) + Vector3.new(0, 3, 0)),
		owner = nil,
	}
end

local function setFree(tank)
	tank.owner = nil
	tank.model:SetAttribute("OwnerUserId", nil)
	tank.label.Text = "Aquarium libre"
	tank.fishFolder:ClearAllChildren()
end

function Tanks.init()
	-- Sol de la carte (supprimer la Baseplate d'origine dans Studio)
	part({ Name = "Ground", Size = Vector3.new(SPACING_X * 4, 1, ROW_Z * 2 + 60), CFrame = CFrame.new(0, -0.5, 0),
		Color = Color3.fromRGB(120, 200, 120), Material = Enum.Material.Grass, Parent = workspace })
	local folder = Instance.new("Folder")
	folder.Name = "Tanks"
	folder.Parent = workspace
	for i = 1, Config.TankCount do
		tanks[i] = buildTank(i, folder)
		setFree(tanks[i])
	end
end

-- Place le personnage devant son aquarium.
local function sendHome(player: Player, character: Model)
	local tank = byPlayer[player]
	if tank and character:WaitForChild("HumanoidRootPart", 5) then
		task.wait() -- laisse Roblox finir l'apparition, sinon le déplacement est écrasé
		character:PivotTo(tank.spawnCFrame)
	end
end

-- Donne le premier aquarium libre. nil si le serveur est plein.
function Tanks.assign(player: Player)
	for _, tank in tanks do
		if not tank.owner then
			tank.owner = player
			byPlayer[player] = tank
			tank.model:SetAttribute("OwnerUserId", player.UserId)
			tank.label.Text = "Aquarium de " .. player.DisplayName
			player.CharacterAdded:Connect(function(character)
				sendHome(player, character)
			end)
			if player.Character then
				task.spawn(sendHome, player, player.Character)
			end
			return tank
		end
	end
	return nil
end

function Tanks.release(player: Player)
	local tank = byPlayer[player]
	if tank then
		byPlayer[player] = nil
		setFree(tank)
	end
end

function Tanks.get(player: Player)
	return byPlayer[player]
end

Players.PlayerRemoving:Connect(Tanks.release)

return Tanks
