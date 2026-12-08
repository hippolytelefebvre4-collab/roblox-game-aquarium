-- Poissons côté client (section 4.7) : dessinés et animés ici à partir de l'état publié par le serveur.
--   - nage douce (bruit de Perlin) à l'intérieur du bassin, taille selon le stade ;
--   - au plus MAX_ANIMATED poissons animés, les plus proches de la caméra ; les autres restent immobiles ;
--   - mutations visibles (géant, doré, néon, cristal, ombre, arc-en-ciel), traînée de particules des rares ;
--   - survol : bulle d'info ; clic ou toucher : fiche détaillée (vendre, ranger, verrouiller).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage.Shared
local AquariumConfig = require(Shared.Config.Aquarium)
local FishConfig = require(Shared.Config.Fish)
local Mutations = require(Shared.Config.Mutations)
local Rarities = require(Shared.Config.Rarities)
local Format = require(Shared.Format)
local Growth = require(Shared.Growth)
local Layout = require(Shared.Layout)
local Net = require(Shared.Net)
local FX = require(script.Parent.FX)
local Hud = require(script.Parent.Hud)
local State = require(script.Parent.State)
local UI = require(script.Parent.UI)

local MAX_ANIMATED = 60
local ANIMATE_DISTANCE = 160

local player = Players.LocalPlayer
local plotStates = ReplicatedStorage:WaitForChild("Plots")

local folder = Instance.new("Folder")
folder.Name = "ClientFish"
folder.Parent = workspace

local fishes = {} -- [Folder d'état] = { model, body, plotIndex, seed, stageId }

-- Lit l'état publié d'un poisson (mêmes champs que la sauvegarde).
local function read(entry: Folder)
	return {
		Species = entry:GetAttribute("Species"),
		Grown = entry:GetAttribute("Grown") or 0,
		GrowingSince = entry:GetAttribute("GrowingSince"),
		Mutation = entry:GetAttribute("Mutation"),
		Weight = entry:GetAttribute("Weight") or 1,
		Speed = entry:GetAttribute("Speed"),
		FeedFrom = entry:GetAttribute("FeedFrom"),
		FeedUntil = entry:GetAttribute("FeedUntil"),
		Nickname = entry:GetAttribute("Nickname"),
	}
end

-- Texte de la mutation et du poids : « Doré · 1,12 kg »
local function traitsText(fish): string
	local mutation = fish.Mutation and Mutations.ById[fish.Mutation]
	local species = FishConfig.ById[fish.Species]
	local kg = string.format("%.2f kg", species.size * species.size * 0.8 * fish.Weight):gsub("%.", ",")
	if mutation then
		return string.format('<font color="#%s">%s ×%s</font> · %s', mutation.color:ToHex(), mutation.name, mutation.multiplier, kg)
	end
	return kg
end

-- Apparence selon la mutation.
local function applyMutation(info, mutationId: string?)
	local mutation = mutationId and Mutations.ById[mutationId]
	if not mutation then
		return
	end
	for _, part in { info.body, info.tail } do
		if mutationId == "Golden" then
			part.Color = mutation.color
			part.Material = Enum.Material.Foil
			part.Reflectance = 0.3
		elseif mutationId == "Neon" then
			part.Color = mutation.color
			part.Material = Enum.Material.Neon
		elseif mutationId == "Crystal" then
			part.Color = mutation.color
			part.Material = Enum.Material.Glass
			part.Transparency = 0.35
			part.Reflectance = 0.2
		elseif mutationId == "Shadow" then
			part.Color = Color3.fromRGB(25, 20, 35)
		end
	end
	if mutationId == "Shadow" then
		local light = Instance.new("PointLight")
		light.Color = mutation.color
		light.Range = 6
		light.Brightness = 2
		light.Parent = info.body
	end
	info.rainbow = info.rainbow or mutationId == "Rainbow"
end

-- Petite traînée de particules derrière les poissons rares et plus.
local function addTrail(info, rarity)
	if rarity.order < 3 then
		return
	end
	local trail = Instance.new("ParticleEmitter")
	trail.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	trail.Color = ColorSequence.new(rarity.color)
	trail.LightEmission = 0.8
	trail.Size = NumberSequence.new(0.25, 0)
	trail.Lifetime = NumberRange.new(0.6, 1)
	trail.Speed = NumberRange.new(0)
	trail.Rate = 4 + rarity.order * 2
	trail.Parent = info.body
end

-- Modèle placeholder : corps ovale + queue, à la couleur de l'espèce. La longueur suit l'axe Z.
local function buildModel(uid: string, species)
	local model = Instance.new("Model")
	model.Name = uid
	local body = Instance.new("Part")
	body.Name = "Body"
	body.Anchored = true
	body.CanCollide = false
	body.Color = species.color
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = body
	body.Parent = model
	local tail = Instance.new("WedgePart")
	tail.Name = "Tail"
	tail.Anchored = true
	tail.CanCollide = false
	tail.Color = species.color
	tail.Parent = model
	model.PrimaryPart = body
	body:SetAttribute("FishId", uid)
	tail:SetAttribute("FishId", uid)
	return model, body, tail
end

-- Ajuste la taille au stade actuel.
local function resize(info, length: number)
	info.body.Size = Vector3.new(0.35, 0.55, 1) * length
	info.tail.Size = Vector3.new(0.08, 0.45, 0.3) * length
	info.length = length
end

-- Position de nage à l'instant t : bruit de Perlin dans le volume du bassin, loin des bords.
local function swimPosition(info, t: number): Vector3
	local tank = AquariumConfig.TankSize
	local margin = info.length * 0.6 + 0.5
	local hx, hy, hz = tank.X / 2 - margin, tank.Y / 2 - margin, tank.Z / 2 - margin
	local s = info.seed
	local x = math.noise(s, t * 0.08, 0) * 2
	local y = math.noise(s, t * 0.06, 50) * 2
	local z = math.noise(s, t * 0.07, 100) * 2
	return (Layout.tank(info.plotIndex) * CFrame.new(
		math.clamp(x, -1, 1) * math.max(hx, 0),
		math.clamp(y, -1, 1) * math.max(hy, 0) * 0.8,
		math.clamp(z, -1, 1) * math.max(hz, 0)
	)).Position
end

local function place(info, t: number)
	local here = swimPosition(info, t)
	local ahead = swimPosition(info, t + 0.3)
	local cf = if (ahead - here).Magnitude > 1e-3 then CFrame.lookAt(here, ahead) else CFrame.new(here)
	info.body.CFrame = cf
	info.tail.CFrame = cf * CFrame.new(0, 0, info.length * 0.6) * CFrame.Angles(0, math.rad(90), 0)
end

local function addFish(entry: Folder, plotIndex: number)
	local fish = read(entry)
	local species = FishConfig.ById[fish.Species]
	if not species then
		return
	end
	local model, body, tail = buildModel(entry.Name, species)
	local seed = 0
	for i = 1, #entry.Name do
		seed += string.byte(entry.Name, i) * i
	end
	local info = { model = model, body = body, tail = tail, plotIndex = plotIndex, seed = seed % 1000, entry = entry }
	-- taille et position tout de suite, pour ne jamais l'afficher au mauvais endroit
	local stage = Growth.stage(fish, State.now())
	info.stageId = stage.id
	info.rainbow = species.rarity == "Secret"
	info.scale = species.size * (if fish.Mutation and Mutations.ById[fish.Mutation] then Mutations.ById[fish.Mutation].size or 1 else 1)
	applyMutation(info, fish.Mutation)
	addTrail(info, Rarities.ById[species.rarity])
	resize(info, info.scale * stage.size)
	place(info, os.clock())
	fishes[entry] = info
	model.Parent = folder
end

local function watchPlot(state: Folder)
	local plotIndex = tonumber(state.Name)
	local list = state:WaitForChild("Fish")
	for _, entry in list:GetChildren() do
		addFish(entry, plotIndex)
	end
	list.ChildAdded:Connect(function(entry)
		addFish(entry, plotIndex)
	end)
	list.ChildRemoved:Connect(function(entry)
		local info = fishes[entry]
		if info then
			info.model:Destroy()
			fishes[entry] = nil
		end
	end)
end

for _, state in plotStates:GetChildren() do
	task.spawn(watchPlot, state)
end
plotStates.ChildAdded:Connect(watchPlot)

-- Taille selon le stade : recalculée une fois par seconde (pas besoin de plus).
local lastSizeUpdate = 0
local function updateSizes(now: number)
	for entry, info in fishes do
		local stage = Growth.stage(read(entry), now)
		if stage.id ~= info.stageId then
			info.stageId = stage.id
			resize(info, info.scale * stage.size)
		end
	end
end

RunService.RenderStepped:Connect(function()
	local now = State.now()
	if os.clock() - lastSizeUpdate > 1 then
		lastSizeUpdate = os.clock()
		updateSizes(now)
	end
	local camera = workspace.CurrentCamera.CFrame.Position
	local t = os.clock()
	-- Les plus proches d'abord, jusqu'à MAX_ANIMATED ; les autres gardent leur dernière position.
	local candidates = {}
	for _, info in fishes do
		local distance = (Layout.tank(info.plotIndex).Position - camera).Magnitude
		if distance < ANIMATE_DISTANCE then
			table.insert(candidates, { info = info, distance = distance })
		end
	end
	table.sort(candidates, function(a, b)
		return a.distance < b.distance
	end)
	for i, candidate in candidates do
		local info = candidate.info
		if i <= MAX_ANIMATED then
			place(info, t)
			if info.rainbow then
				local color = Color3.fromHSV((t * 0.2 + info.seed / 1000) % 1, 0.7, 1)
				info.body.Color = color
				info.tail.Color = color
			end
		end
	end
end)

---------------------------------------------------------------- Fiche du poisson

local panel = UI.make("Frame", {
	AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12, 0.45, 0), Size = UDim2.fromOffset(300, 300),
	BackgroundColor3 = UI.Dark, BackgroundTransparency = 0.05, Visible = false,
}, UI.gui)
local title = UI.make("TextLabel", {
	Position = UDim2.fromOffset(12, 8), Size = UDim2.new(1, -64, 0, 32), BackgroundTransparency = 1,
	TextXAlignment = Enum.TextXAlignment.Left, TextSize = 24, TextWrapped = true,
}, panel)
local info = UI.make("TextLabel", {
	Position = UDim2.fromOffset(12, 44), Size = UDim2.new(1, -24, 0, 70), BackgroundTransparency = 1,
	TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, TextSize = 17,
	TextColor3 = Color3.fromRGB(205, 225, 245), TextWrapped = true, RichText = true,
}, panel)
local bar = UI.make("Frame", { Position = UDim2.fromOffset(12, 120), Size = UDim2.new(1, -24, 0, 14), BackgroundColor3 = UI.Panel }, panel)
local fill = UI.make("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = Color3.fromRGB(90, 200, 255) }, bar)

local current: Folder? = nil -- état du poisson affiché
local openId = 0

local function close()
	current = nil
	openId += 1
	panel.Visible = false
end

UI.button({
	AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -8, 0, 8), Size = UDim2.fromOffset(40, 40),
	BackgroundColor3 = UI.Coral, TextSize = 22, Text = "X",
}, panel, close)

local function actionButton(text: string, y: number, color: Color3, onClick)
	return UI.button({
		Position = UDim2.fromOffset(12, y), Size = UDim2.new(1, -24, 0, 44), BackgroundColor3 = color, TextSize = 20, Text = text,
	}, panel, onClick)
end

local sellButton, storeButton, lockButton

local function myFish()
	return current and State.data and State.data.Fish[current.Name]
end

local function refresh()
	local entry = current
	if not entry or not entry.Parent then
		close() -- vendu, rangé, ou propriétaire parti
		return
	end
	local fish = read(entry)
	local species = FishConfig.ById[fish.Species]
	local rarity = Rarities.ById[species.rarity]
	local now = State.now()
	local adult = Growth.isAdult(fish, now)
	local mine = myFish()

	title.Text = fish.Nickname or species.name
	title.TextColor3 = rarity.color
	info.Text = string.format("%s · %s · %s<br/>%s<br/>Revenu : %s 💰/s",
		rarity.name, Growth.stage(fish, now).name, traitsText(fish),
		if adult then "Adulte !" else "Adulte dans " .. Format.duration(Growth.remaining(fish, now)),
		string.format("%.4g", Growth.incomeRate(fish, now)))
	fill.Size = UDim2.fromScale(Growth.progress(fish, now), 1)

	sellButton.Visible = mine ~= nil
	storeButton.Visible = mine ~= nil
	lockButton.Visible = mine ~= nil
	if mine then
		local canSell = adult and not mine.Locked
		sellButton.Text = if canSell then "Vendre  +" .. Hud.thousands(Growth.value(mine)) .. " 💰"
			elseif mine.Locked then "Verrouillé" else "Pas encore adulte"
		sellButton.BackgroundColor3 = if canSell then UI.Green else UI.Grey
		lockButton.Text = if mine.Locked then "🔒 Déverrouiller" else "🔓 Verrouiller"
	end
end

sellButton = actionButton("Vendre", 144, UI.Green, function()
	local fish = myFish()
	if fish and not fish.Locked and Growth.isAdult(fish, State.now()) then
		local response = Net.request("SellFish", current.Name)
		if UI.feedback(response) then
			FX.coins(6) -- pièces qui volent vers le compteur, avec leur son
			UI.toast("Vendu ! +" .. Hud.thousands(response.amount) .. " 💰", "reward")
			close()
		end
	end
end)
storeButton = actionButton("📦 Ranger dans l'inventaire", 194, UI.Panel, function()
	if current and UI.feedback(Net.request("MoveFish", current.Name, "Inventory"), "Rangé : il ne grandit plus jusqu'à son retour.") then
		close()
	end
end)
lockButton = actionButton("Verrouiller", 244, UI.Panel, function()
	local fish = myFish()
	if fish then
		UI.feedback(Net.request("LockFish", current.Name, not fish.Locked))
	end
end)

local function open(entry: Folder)
	current = entry
	openId += 1
	local id = openId
	panel.Visible = true
	refresh()
	task.spawn(function()
		while openId == id do
			task.wait(1)
			if openId == id then
				refresh()
			end
		end
	end)
end

State.changed.Event:Connect(function()
	if current then
		refresh()
	end
end)

-- Le rayon ne touche que les poissons : il traverse la vitre du bassin.
-- Poisson sous un point de l'écran. Le rayon ne touche que les poissons : il traverse la vitre du bassin.
local function find(screenPosition): Folder?
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { folder }
	local ray = workspace.CurrentCamera:ScreenPointToRay(screenPosition.X, screenPosition.Y)
	local result = workspace:Raycast(ray.Origin, ray.Direction * 300, params)
	local uid = result and result.Instance:GetAttribute("FishId")
	if uid then
		for entry, fishInfo in fishes do
			if fishInfo.model.Name == uid then
				return entry
			end
		end
	end
	return nil
end

local function pick(screenPosition)
	local entry = find(screenPosition)
	if entry then
		open(entry)
	end
end

-- Bulle d'info au survol (souris) : nom, rareté, mutation, poids, stade, temps restant.
local bubble = UI.make("TextLabel", {
	Size = UDim2.fromOffset(240, 66), BackgroundColor3 = UI.Dark, BackgroundTransparency = 0.15, TextSize = 15,
	TextWrapped = true, RichText = true, Visible = false, ZIndex = 15,
}, UI.gui)
UI.make("UICorner", { CornerRadius = UDim.new(0, 10) }, bubble)

UserInputService.InputChanged:Connect(function(input, processedByUI)
	if input.UserInputType ~= Enum.UserInputType.MouseMovement then
		return
	end
	-- la bulle ne s'affiche qu'une fois remplie (jamais de cadre vide « Label » en haut à gauche)
	bubble.Visible = false
	local entry = not processedByUI and find(input.Position)
	local fish = entry and read(entry)
	local species = fish and FishConfig.ById[fish.Species]
	if species then
		local rarity = Rarities.ById[species.rarity]
		local now = State.now()
		-- position écran → coordonnées de l'interface (réduite par l'UIScale sur petit écran)
		local scale = UI.gui:FindFirstChildOfClass("UIScale")
		local s = if scale then scale.Scale else 1
		bubble.Position = UDim2.fromOffset((input.Position.X + 16) / s, (input.Position.Y + 8) / s)
		bubble.Text = string.format('<font color="#%s">%s</font> · %s<br/>%s<br/>%s',
			rarity.color:ToHex(), fish.Nickname or species.name, rarity.name, traitsText(fish),
			if Growth.isAdult(fish, now) then "Adulte" else Growth.stage(fish, now).name .. " · adulte dans " .. Format.duration(Growth.remaining(fish, now)))
		bubble.Visible = true
	end
end)

UserInputService.InputBegan:Connect(function(input, processedByUI)
	if not processedByUI and input.UserInputType == Enum.UserInputType.MouseButton1 then
		pick(input.Position)
	end
end)

UserInputService.TouchTapInWorld:Connect(function(position, processedByUI)
	if not processedByUI then
		pick(position)
	end
end)

return {}
