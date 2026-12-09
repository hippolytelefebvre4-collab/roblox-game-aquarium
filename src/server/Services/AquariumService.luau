-- Parcelles d'aquarium (8) : construction, attribution, placement des poissons, agrandissement par niveaux.
-- L'état visible de chaque aquarium est publié dans ReplicatedStorage.Plots[i] (attributs + un dossier par poisson) :
-- le client dessine et anime les poissons et l'agrandissement du bassin à partir de cet état.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local GameConfig = require(Shared.GameConfig)
local Layout = require(Shared.Layout)
local Net = require(Shared.Net)
local Odds = require(Shared.Odds)
local DataService = require(script.Parent.DataService)
local P = require(script.Parent.Parent.Map.Props)

local AquariumService = {}

local Levels = GameConfig.Aquarium.Levels
local plots = {} -- [index] = { index, model, sign, state, owner }
local byPlayer = {} -- [Player] = plot

local GLASS = Color3.fromRGB(170, 220, 255)
local FRAME = Color3.fromRGB(35, 40, 55)
local WATER_LIGHT = Color3.fromRGB(70, 170, 255)

-- Bassin (pivot = centre du dessous de l'eau, pour que le client puisse l'agrandir depuis le sol).
local function buildTank(i: number, level: number): Model
	local size = Levels[level].tank
	local cf = Layout.tank(i, level)
	local tank = Instance.new("Model")
	tank.Name = "Tank"
	local half = size / 2
	-- meuble
	P.part({ Name = "Stand", Size = Vector3.new(size.X + 1.2, Layout.StandHeight, size.Z + 1.2), Color = Color3.fromRGB(60, 45, 35), Material = Enum.Material.Wood,
		CFrame = cf * CFrame.new(0, -half.Y - Layout.StandHeight / 2, 0), Parent = tank })
	-- vitres (4 côtés) : on voit les poissons sans reflet gênant
	for _, side in { { 0, half.Z, size.X, 0.3 }, { 0, -half.Z, size.X, 0.3 }, { half.X, 0, 0.3, size.Z }, { -half.X, 0, 0.3, size.Z } } do
		P.part({ Name = "Glass", Size = Vector3.new(side[3], size.Y, side[4]), Color = GLASS, Material = Enum.Material.Glass, Transparency = 0.82,
			CFrame = cf * CFrame.new(side[1], 0, side[2]), CastShadow = false, Parent = tank })
	end
	-- eau, sable, cadre (montants aux coins et rebord)
	local water = P.part({ Name = "Water", Size = size - Vector3.new(0.4, 0.8, 0.4), Color = Color3.fromRGB(30, 140, 230), Material = Enum.Material.SmoothPlastic,
		Transparency = 0.6, CFrame = cf * CFrame.new(0, -0.4, 0), CanCollide = false, CanQuery = false, CastShadow = false, Parent = tank })
	P.part({ Name = "Sand", Size = Vector3.new(size.X - 0.4, 0.8, size.Z - 0.4), Color = Color3.fromRGB(200, 185, 140), Material = Enum.Material.Sand,
		CFrame = cf * CFrame.new(0, -half.Y + 0.4, 0), CanQuery = false, Parent = tank })
	for _, x in { -half.X, half.X } do
		for _, z in { -half.Z, half.Z } do
			P.part({ Name = "Frame", Size = Vector3.new(0.5, size.Y + 0.4, 0.5), Color = FRAME, Material = Enum.Material.Metal, CFrame = cf * CFrame.new(x, 0, z), Parent = tank })
		end
	end
	for _, rim in { { 0, half.Z, size.X, 0.5 }, { 0, -half.Z, size.X, 0.5 }, { half.X, 0, 0.5, size.Z }, { -half.X, 0, 0.5, size.Z } } do
		P.part({ Name = "Frame", Size = Vector3.new(rim[3], 0.4, rim[4]), Color = FRAME, Material = Enum.Material.Metal, CFrame = cf * CFrame.new(rim[1], half.Y, rim[2]), Parent = tank })
	end
	-- lumière bleutée qui sort du bassin + bande lumineuse sous le rebord
	P.light(water, WATER_LIGHT, 18 + level * 2, 2.2)
	local strip = P.part({ Name = "LightStrip", Size = Vector3.new(size.X - 0.6, 0.15, 0.3), Color = WATER_LIGHT, Material = Enum.Material.Neon,
		CFrame = cf * CFrame.new(0, half.Y - 0.35, -half.Z + 0.35), CanCollide = false, Parent = tank })
	P.light(strip, WATER_LIGHT, 10, 1, "SurfaceLight").Face = Enum.NormalId.Bottom
	-- quelques rochers au fond
	local rng = Random.new(i)
	for k = 1, 2 + level // 2 do
		local rock = P.rock(cf * CFrame.new(rng:NextNumber(-half.X + 1.5, half.X - 1.5), -half.Y + 0.6, rng:NextNumber(-half.Z + 1.5, half.Z - 1.5)),
			rng:NextNumber(0.8, 1.8), tank, rng, Color3.fromRGB(90, 100, 120))
		for _, p in { rock, unpack(rock:GetDescendants()) } do
			if p:IsA("BasePart") then
				p.CanQuery = false
			end
		end
	end
	tank.WorldPivot = cf * CFrame.new(0, -half.Y, 0)
	return tank
end

local function buildPlot(i: number, parent: Instance, statesRoot: Instance)
	local cf = Layout.plot(i)
	local S = GameConfig.Map.PlotSize -- diamètre du socle rond
	local model = Instance.new("Model")
	model.Name = "Plot" .. i
	-- socle rond (dalle + bordure), lanternes autour
	P.cylinder("Rim", cf * CFrame.new(0, -0.1, 0), 0.4, S + 1.5, Color3.fromRGB(45, 48, 60), model, { Material = Enum.Material.Pavement })
	P.cylinder("Floor", cf * CFrame.new(0, 0, 0), 0.4, S, Color3.fromRGB(70, 75, 90), model, { Material = Enum.Material.Pavement })
	for _, deg in { -50, 50, -140, 140 } do
		local a = math.rad(deg)
		P.lantern(cf * CFrame.new(math.sin(a) * (S / 2 - 1.5), 0.4, -math.cos(a) * (S / 2 - 1.5)), 5, model)
	end
	-- panneau du propriétaire, devant le bassin
	local signPost = P.part({ Name = "SignPost", Size = Vector3.new(0.6, 6, 0.6), Color = Color3.fromRGB(60, 45, 35), Material = Enum.Material.Wood,
		CFrame = cf * CFrame.new(-8, 3.4, -S / 2 + 3), Parent = model })
	local sign = P.label(signPost, "Parcelle libre", 4.5, 120)
	model.Parent = parent

	local state = Instance.new("Folder")
	state.Name = tostring(i)
	state:SetAttribute("Level", 1)
	P.folder("Fish", state)
	state.Parent = statesRoot

	local plot = { index = i, model = model, sign = sign, state = state, owner = nil, tank = nil }
	return plot
end

local function setTank(plot, level: number)
	if plot.tank then
		plot.tank:Destroy()
	end
	plot.tank = buildTank(plot.index, level)
	plot.tank.Parent = plot.model
	plot.state:SetAttribute("Level", level)
end

local function setFree(plot)
	plot.owner = nil
	plot.sign.Text = "Parcelle libre"
	plot.state:SetAttribute("OwnerUserId", nil)
	plot.state.Fish:ClearAllChildren()
	setTank(plot, 1)
end

function AquariumService.build()
	local folder = Instance.new("Folder")
	folder.Name = "Plots"
	local statesRoot = Instance.new("Folder")
	statesRoot.Name = "Plots"
	statesRoot.Parent = ReplicatedStorage
	for i = 1, GameConfig.Aquarium.PlotCount do
		plots[i] = buildPlot(i, folder, statesRoot)
		setFree(plots[i])
	end
	folder.Parent = workspace
end

function AquariumService.get(player: Player)
	return byPlayer[player]
end

-- Panneau : nom, niveau, revenu par seconde.
function AquariumService.refreshSign(player: Player)
	local plot = byPlayer[player]
	local data = DataService.get(player)
	if plot and data then
		plot.sign.Text = string.format("Aquarium de %s · Niv. %d", player.DisplayName, data.Aquarium.Level)
	end
end

-- Republie la liste des poissons placés (uid -> Species, Weight).
function AquariumService.publish(player: Player)
	local plot = byPlayer[player]
	local data = DataService.get(player)
	if not plot or not data then
		return
	end
	local wanted = {}
	for _, uid in data.Aquarium.Fish do
		wanted[uid] = data.Inventory[uid]
	end
	for _, entry in plot.state.Fish:GetChildren() do
		if not wanted[entry.Name] then
			entry:Destroy()
		end
	end
	for uid, fish in wanted do
		if not plot.state.Fish:FindFirstChild(uid) then
			local entry = Instance.new("Folder")
			entry.Name = uid
			entry:SetAttribute("Species", fish.Species)
			entry:SetAttribute("Weight", fish.Weight)
			entry.Parent = plot.state.Fish
		end
	end
	plot.state:SetAttribute("Income", Odds.aquariumIncome(data))
end

-- Donne la première parcelle libre. nil si le serveur est plein.
function AquariumService.assign(player: Player)
	local data = DataService.get(player)
	for _, plot in plots do
		if not plot.owner then
			plot.owner = player
			byPlayer[player] = plot
			plot.state:SetAttribute("OwnerUserId", player.UserId)
			setTank(plot, data.Aquarium.Level)
			AquariumService.refreshSign(player)
			AquariumService.publish(player)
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

function AquariumService.sendHome(player: Player)
	local plot = byPlayer[player]
	local character = player.Character
	if plot and character then
		character:PivotTo(Layout.plotEntrance(plot.index))
	end
end

---------------------------------------------------------------- Remotes

local function isUid(v): boolean
	return type(v) == "string" and #v <= 40
end

Net.handle("PlaceFish", function(player, uid)
	local data = DataService.get(player)
	if not data or not isUid(uid) or not data.Inventory[uid] then
		return { ok = false, reason = "Poisson introuvable." }
	end
	if table.find(data.Aquarium.Fish, uid) then
		return { ok = false, reason = "Il est déjà dans l'aquarium." }
	end
	if #data.Aquarium.Fish >= Levels[data.Aquarium.Level].capacity then
		return { ok = false, reason = "Aquarium plein : agrandis-le !" }
	end
	table.insert(data.Aquarium.Fish, uid)
	AquariumService.publish(player)
	DataService.changed(player)
	return { ok = true }
end)

Net.handle("RemoveFish", function(player, uid)
	local data = DataService.get(player)
	local index = data and isUid(uid) and table.find(data.Aquarium.Fish, uid)
	if not index then
		return { ok = false, reason = "Ce poisson n'est pas dans l'aquarium." }
	end
	if DataService.looseCount(data) >= GameConfig.Economy.InventoryMax then
		return { ok = false, reason = "Inventaire plein." }
	end
	table.remove(data.Aquarium.Fish, index)
	AquariumService.publish(player)
	DataService.changed(player)
	return { ok = true }
end)

Net.handle("UpgradeAquarium", function(player)
	local data = DataService.get(player)
	if not data then
		return { ok = false, reason = "Données introuvables." }
	end
	local nextLevel = Levels[data.Aquarium.Level + 1]
	if not nextLevel then
		return { ok = false, reason = "Ton aquarium est déjà au maximum !" }
	end
	if not DataService.spendCoins(player, nextLevel.price) then
		return { ok = false, reason = "Pas assez de pièces." }
	end
	data.Aquarium.Level += 1
	local plot = byPlayer[player]
	if plot then
		setTank(plot, data.Aquarium.Level)
	end
	AquariumService.refreshSign(player)
	AquariumService.publish(player)
	return { ok = true, level = data.Aquarium.Level }
end)

Players.PlayerRemoving:Connect(AquariumService.release)

return AquariumService
