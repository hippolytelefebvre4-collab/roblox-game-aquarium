-- Poissons des aquariums, dessinés et animés côté client à partir de l'état publié (ReplicatedStorage.Plots) :
--   - modèles de Shared.FishModel (une silhouette par famille), queue et nageoires qui ondulent ;
--   - nage douce (bruit de Perlin) dans le volume du bassin, qui suit sa taille quand il grandit ;
--   - ils se contournent, et contournent le décor, au lieu de se traverser (Shared.FishSpacing) ; bassin trop plein : les plus gros rétrécissent ;
--   - traînée légère pour les raretés Rare et plus ;
--   - au plus MAX_ANIMATED poissons animés, les plus proches de la caméra.
-- Agrandissement du bassin : le verre s'étire (Model:ScaleTo), éclaboussures, lumière et son.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local GameConfig = require(Shared.GameConfig)
local FishModel = require(Shared.FishModel)
local FishSpacing = require(Shared.FishSpacing)
local Layout = require(Shared.Layout)
local Tween = require(script.Parent.Tween)
local VFX = require(script.Parent.VFX)

local MAX_ANIMATED = 80
local ANIMATE_DISTANCE = 200
local RETURN_SPEED = 1.5 -- studs/s : retour vers sa trajectoire après avoir contourné un voisin
local PUSH_SPEED = 5 -- studs/s : écart maximal devant un voisin
local TURN_SPEED = 2.5 -- radians/s
local MAX_PITCH = 0.35
local SCALE_SPEED = 0.4 -- par seconde : rétrécit ou regrandit quand le bassin se remplit ou se vide

local plotStates = ReplicatedStorage:WaitForChild("Plots", math.huge) -- créé après la construction de la carte (> 5 s) : pas d'alerte « Infinite yield »

local folder = Instance.new("Folder")
folder.Name = "ClientFish"
folder.Parent = workspace

local fishes = {} -- [Folder d'état] = info
local plotLevel = {} -- [plotIndex] = niveau affiché (taille du bassin)

local Fish = {}
-- Pendant la cinématique d'agrandissement (AquariumFx) :
--   volume[plotIndex] = { size = Vector3, center = CFrame } : volume de nage qui suit le verre qui s'étire ;
--   aside[plotIndex] = 0..1 : les poissons s'écartent vers les côtés (1) puis reviennent (0).
Fish.volume = {}
Fish.aside = {}
-- Plongeon : jusqu'à diveUntil (os.clock), le prochain poisson ajouté à TON bassin y plonge d'en haut (posé par AquariumFx.expectDive).
-- arrived(info, plotIndex, species, entry) est émis à son arrivée ; info.dive = instant où il quitte le point de départ.
Fish.diveUntil = 0
Fish.diveDelay = 0
Fish.arrived = Instance.new("BindableEvent")
local DIVE_TIME = 0.9
function Fish.setLevel(plotIndex: number, level: number)
	plotLevel[plotIndex] = level
end

local function addTrail(rig, rarity)
	if rarity.order < 3 then
		return
	end
	local a0 = Instance.new("Attachment")
	a0.Position = Vector3.new(0, 0.15, 0)
	a0.Parent = rig.parts[1]
	local a1 = Instance.new("Attachment")
	a1.Position = Vector3.new(0, -0.15, 0)
	a1.Parent = rig.parts[1]
	local trail = Instance.new("Trail")
	trail.Attachment0, trail.Attachment1 = a0, a1
	trail.Color = ColorSequence.new(rarity.color)
	trail.LightEmission = 1
	trail.Transparency = NumberSequence.new(0.5, 1)
	trail.Lifetime = 0.5 + rarity.order * 0.1
	trail.FaceCamera = true
	trail.Parent = rig.parts[1]
end

-- Volume d'eau où nage le poisson : dimensions et centre du bassin.
local function waterOf(plotIndex: number): (Vector3, CFrame)
	local volume = Fish.volume[plotIndex]
	if volume then
		return volume.size, volume.center
	end
	local level = plotLevel[plotIndex] or 1
	return GameConfig.Aquarium.Levels[level].tank, Layout.tank(plotIndex, level)
end

-- Décor du bassin vu comme des obstacles. Relu chaque seconde : il change avec le niveau, s'étire et apparaît pièce par pièce.
local decor = {} -- [plotIndex] = { at = os.clock(), list = obstacles }
local function obstaclesOf(plotIndex: number)
	local known = decor[plotIndex]
	if known and os.clock() - known.at < 1 then
		return known.list
	end
	local list = {}
	local plots = workspace:FindFirstChild("Plots")
	local plot = plots and plots:FindFirstChild("Plot" .. plotIndex)
	local tank = plot and plot:FindFirstChild("Tank")
	local _, center = waterOf(plotIndex)
	for _, model in if tank then tank:GetChildren() else {} do
		if model:IsA("Model") and model.Name ~= "Sand" then
			for _, part in model:GetDescendants() do
				if part:IsA("BasePart") then
					table.insert(list, FishSpacing.obstacle(center:ToObjectSpace(part.CFrame), part.Size))
				end
			end
		end
	end
	decor[plotIndex] = { at = os.clock(), list = list }
	return list
end

-- Position de nage souhaitée à l'instant t (repère du bassin) : bruit de Perlin dans le volume du bassin, loin des bords.
local function swimPosition(info, t: number): Vector3
	local tank = waterOf(info.plotIndex)
	local margin = math.max(info.length * 0.6, info.body.a + info.body.w) + 0.6 -- les longs dépassent leur length
	local hx, hy, hz = tank.X / 2 - margin, tank.Y / 2 - margin, tank.Z / 2 - margin
	local s = info.seed
	-- chaque poisson a son coin du bassin (suite à faible discrépance) autour duquel il erre : sans ça ils se regroupaient ;
	-- le bruit est lu hors des nœuds entiers (s + 0,37), où il s'annule
	local homeX, homeZ = (s * 0.6180339) % 1 * 2 - 1, (s * 0.7548777) % 1 * 2 - 1
	local n = s + 0.37
	local x = math.clamp(homeX * 0.6 + math.noise(n, t * 0.08, 0) * 1.6, -1, 1)
	local y = math.clamp(math.noise(n, t * 0.06, 50) * 2, -1, 1)
	local z = math.clamp(homeZ * 0.6 + math.noise(n, t * 0.07, 100) * 1.6, -1, 1)
	local aside = Fish.aside[info.plotIndex] or 0
	if aside > 0 then
		local side = if s % 2 == 0 then 1 else -1 -- moitié à gauche, moitié à droite
		x = x + (side - x) * aside
		z = z + (-1 - z) * aside * 0.5 -- et un peu vers la vitre avant, pour dégager le fond
	end
	return Vector3.new(x * math.max(hx, 0), y * math.max(hy, 0) * 0.8, z * math.max(hz, 0))
end

-- Trajet du plongeon : du dessus du bassin jusqu'à la position de nage, en accélérant, avec une petite cloche.
local function divePosition(info, k: number): Vector3
	local level = plotLevel[info.plotIndex] or 1
	local center = Layout.tank(info.plotIndex, level)
	local from = (center * CFrame.new(0, GameConfig.Aquarium.Levels[level].tank.Y / 2 + 3.5, 0)).Position
	local to = center * swimPosition(info, info.dive + DIVE_TIME)
	return from:Lerp(to, k * k) + Vector3.new(0, math.sin(k * math.pi) * 1, 0)
end

local function diving(info, t: number): boolean
	return info.dive ~= nil and (t - info.dive) / DIVE_TIME < 1
end

-- Nage des poissons d'un bassin : chacun suit sa trajectoire, puis ceux qui se touchent s'écartent.
local function swim(list, t: number, dt: number)
	local tank = waterOf(list[1].plotIndex)
	local half = tank / 2 - Vector3.new(0.2, 0.6, 0.2)
	local bodies, volumes = {}, {}
	for i, info in list do
		volumes[i] = info.size.X * info.size.Y * info.size.Z
	end
	local obstacles = obstaclesOf(list[1].plotIndex)
	local largest = FishSpacing.fit(volumes, half, obstacles)
	for i, info in list do
		local scale = math.min((largest / volumes[i]) ^ (1 / 3), 1)
		if math.abs(scale - info.scale) > 0.01 then
			scale = info.scale + math.clamp(scale - info.scale, -SCALE_SPEED * dt, SCALE_SPEED * dt)
			FishModel.rescale(info.rig, scale / info.scale)
			FishSpacing.resize(info.body, info.size * scale)
			info.length *= scale / info.scale
			info.scale = scale
		end
		if diving(info, t) then
			continue -- en plein plongeon (place)
		end
		local body = info.body
		local target = swimPosition(info, t)
		if not info.target then
			local ahead = swimPosition(info, t + 0.3) - target
			body.pos, body.yaw, info.velocity, info.target = target, math.atan2(-ahead.X, -ahead.Z), ahead / 0.3, target
			info.shown = target
		end
		local drift, gap = target - info.target, info.target - body.pos -- avance de la trajectoire, écart à la trajectoire
		body.pos += drift + (if gap.Magnitude > RETURN_SPEED * dt then gap.Unit * RETURN_SPEED * dt else gap)
		info.target = target
		table.insert(bodies, body)
	end
	FishSpacing.separate(bodies, obstacles, half, PUSH_SPEED * dt)
	for _, info in list do
		if diving(info, t) then
			continue
		end
		-- position affichée et nez : le vrai déplacement (écarts compris), lissé pour ne pas trembler contre un voisin
		local body = info.body
		local last = info.shown
		info.shown = last:Lerp(body.pos, math.min(dt * 5, 1))
		info.velocity = info.velocity:Lerp((info.shown - last) / dt, math.min(dt * 1.5, 1))
		local v = info.velocity
		if Vector2.new(v.X, v.Z).Magnitude > 0.1 then
			local turn = (math.atan2(-v.X, -v.Z) - body.yaw + math.pi) % (2 * math.pi) - math.pi
			local limit = math.min(TURN_SPEED, PUSH_SPEED * 0.4 / math.max(body.a, 0.1)) -- un long tourne lentement : ses bouts balaieraient ses voisins
			body.yaw += math.clamp(turn * 2, -limit, limit) * dt -- de moins en moins vite en approchant du cap
		end
	end
end

local function place(info, t: number)
	if info.dive then
		local k = (t - info.dive) / DIVE_TIME
		if k < 1 then
			k = math.max(k, 0)
			local here, ahead = divePosition(info, k), divePosition(info, math.min(k + 0.05, 1))
			FishModel.pose(info.rig, CFrame.lookAt(here, here + (ahead - here + Vector3.new(0, -1e-3, 0))), t + info.seed, 2)
			-- entrée dans l'eau (haut de l'eau = haut du bassin - 0,8) : gerbe, son et bulles de la couleur de la rareté
			local level = plotLevel[info.plotIndex] or 1
			local surface = Layout.tank(info.plotIndex, level).Y + GameConfig.Aquarium.Levels[level].tank.Y / 2 - 0.8
			if not info.splashed and here.Y < surface then
				info.splashed = true
				local at = Vector3.new(here.X, surface, here.Z)
				VFX.splash(at, info.color, 0.8 + info.order * 0.15)
				VFX.sound3D("bite", at)
				VFX.sound3D("bubbles", at, 1.2)
				VFX.burst(here, { color = Color3.new(1, 1, 1), color2 = info.color, count = 8 + info.order * 3, speed = 3, size = 0.3, texture = "Bubble",
					lifetime = 1.2, gravity = -3 })
			end
			return
		end
		info.dive = nil
	end
	local _, center = waterOf(info.plotIndex)
	local v = info.velocity
	-- méduses et hippocampes restent debout
	local pitch = if info.upright then 0 else math.clamp(v.Y / math.max(Vector2.new(v.X, v.Z).Magnitude, 0.5), -MAX_PITCH, MAX_PITCH)
	FishModel.pose(info.rig, center * CFrame.new(info.shown) * CFrame.Angles(0, info.body.yaw, 0) * CFrame.Angles(pitch, 0, 0), t + info.seed,
		0.7 + math.min(v.Magnitude * 0.3 / math.max(info.length, 0.5), 1.5))
end

local function addFish(entry: Folder, plotIndex: number)
	local species = GameConfig.FishById[entry:GetAttribute("Species")]
	if not species or fishes[entry] then
		return
	end
	local seed = 0
	for i = 1, #entry.Name do
		seed += string.byte(entry.Name, i) * i
	end
	-- les spécimens lourds sont un peu plus grands (×0,85 à ×1,25)
	local t = math.clamp((entry:GetAttribute("Weight") - species.weight[1]) / math.max(species.weight[2] - species.weight[1], 1e-6), 0, 1)
	-- plus de places = plus gros, mais jamais plus de la moitié du plus petit bassin (un Mythique de 6 ferait 16 studs)
	local length = math.min(species.size * (GameConfig.Aquarium.SlotScale[species.rarity] or 1) * (0.85 + 0.4 * t),
		GameConfig.Aquarium.Levels[1].tank.X * 0.5)
	local rig = FishModel.build(species, length, entry.Name)
	local rarity = GameConfig.RaritiesById[species.rarity]
	addTrail(rig, rarity)
	local info = { rig = rig, plotIndex = plotIndex, seed = seed % 1000, length = length, upright = FishModel.upright(rig),
		rainbow = rarity.rainbow, color = rarity.color, order = rarity.order }
	FishModel.pose(rig, CFrame.identity, 0)
	-- le repère des poissons en pièces est près de la tête : on le met au milieu, là où FishSpacing place le corps
	local middle = rig.model:GetBoundingBox().Position
	for i, rest in rig.rest do
		rig.rest[i] = rest - middle
	end
	for i, joint in rig.joints or {} do
		rig.joints[i] = joint - middle
	end
	info.size, info.scale = rig.model:GetExtentsSize(), 1 -- vraie taille, et réduction due au bassin trop plein
	info.body = FishSpacing.body(info.size)
	local state = entry.Parent and entry.Parent.Parent
	local dives = os.clock() < Fish.diveUntil and state and state:GetAttribute("OwnerUserId") == Players.LocalPlayer.UserId
	if dives then
		Fish.diveUntil = 0
		info.dive = os.clock() + Fish.diveDelay
	end
	swim({ info }, os.clock(), 1 / 60)
	place(info, os.clock())
	rig.model.Parent = folder
	fishes[entry] = info
	if dives then
		Fish.arrived:Fire(info, plotIndex, species, entry)
	else
		-- arrivée : bulles
		VFX.burst(rig.parts[1].Position, { color = Color3.fromRGB(180, 230, 255), count = 10, speed = 4, size = 0.3, texture = "Bubble", lifetime = 1 })
	end
end

local function removeFish(entry: Folder)
	local info = fishes[entry]
	if info then
		info.rig.model:Destroy()
		fishes[entry] = nil
	end
end

-- Le bassin grandit : le modèle (déjà à la nouvelle taille côté serveur) part de l'ancienne taille et s'étire.
local function onLevelChanged(state: Folder, plotIndex: number)
	if state:GetAttribute("OwnerUserId") == Players.LocalPlayer.UserId then
		return -- ton propre bassin : AquariumFx joue la cinématique et appelle Fish.setLevel
	end
	local level = state:GetAttribute("Level") or 1
	local old = plotLevel[plotIndex]
	plotLevel[plotIndex] = level
	if not old or level <= old then
		return
	end
	local plotModel = workspace:WaitForChild("Plots"):WaitForChild("Plot" .. plotIndex)
	local tank = plotModel:WaitForChild("Tank", 5)
	if not tank then
		return
	end
	local ratio = GameConfig.Aquarium.Levels[old].tank.X / GameConfig.Aquarium.Levels[level].tank.X
	local center = Layout.tank(plotIndex, level).Position
	tank:ScaleTo(ratio)
	Tween.value(ratio, 1, 0.9, function(s)
		if tank.Parent then
			tank:ScaleTo(math.max(s, 0.05))
		end
	end, Tween.Back, Tween.Out)
	VFX.splash(center + Vector3.new(0, GameConfig.Aquarium.Levels[level].tank.Y / 2, 0), Color3.fromRGB(120, 200, 255), 2)
	VFX.lightPulse(center, Color3.fromRGB(90, 190, 255), 40, 1.2)
	VFX.sound3D("bigSplash", center)
end

-- Parcelle libre : quelques poissons communs de décor (sur ce client seulement), pour que le village ne paraisse pas vide.
-- Ils partent dès qu'un joueur prend la parcelle.
local DECOR = { "Guppy", "Clownfish", "Neon", "Angelfish" }
local function decorate(state: Folder, plotIndex: number)
	local entries = {}
	local function update()
		local free = state:GetAttribute("OwnerUserId") == nil
		if free and #entries == 0 then
			for i, id in DECOR do
				local entry = Instance.new("Folder")
				entry.Name = "Decor" .. plotIndex .. "_" .. i
				entry:SetAttribute("Species", id)
				entry:SetAttribute("Weight", GameConfig.FishById[id].weight[2])
				table.insert(entries, entry)
				addFish(entry, plotIndex)
			end
		elseif not free then
			for _, entry in entries do
				removeFish(entry)
			end
			table.clear(entries)
		end
	end
	state:GetAttributeChangedSignal("OwnerUserId"):Connect(update)
	update()
end

local function watchPlot(state: Folder)
	local plotIndex = tonumber(state.Name)
	plotLevel[plotIndex] = state:GetAttribute("Level") or 1
	state:GetAttributeChangedSignal("Level"):Connect(function()
		onLevelChanged(state, plotIndex)
	end)
	local list = state:WaitForChild("Fish")
	for _, entry in list:GetChildren() do
		addFish(entry, plotIndex)
	end
	list.ChildAdded:Connect(function(entry)
		addFish(entry, plotIndex)
	end)
	list.ChildRemoved:Connect(removeFish)
	decorate(state, plotIndex)
end

for _, state in plotStates:GetChildren() do
	task.spawn(watchPlot, state)
end
plotStates.ChildAdded:Connect(watchPlot)

RunService.RenderStepped:Connect(function(dt)
	dt = math.clamp(dt, 1 / 240, 0.1)
	local camera = workspace.CurrentCamera.CFrame.Position
	local t = os.clock()
	local candidates = {}
	for _, info in fishes do
		local distance = (Layout.plot(info.plotIndex).Position - camera).Magnitude
		if distance < ANIMATE_DISTANCE then
			info.distance = distance
			table.insert(candidates, info)
		end
	end
	table.sort(candidates, function(a, b)
		return a.distance < b.distance
	end)
	local tanks = {}
	for i = 1, math.min(#candidates, MAX_ANIMATED) do
		local info = candidates[i]
		tanks[info.plotIndex] = tanks[info.plotIndex] or {}
		table.insert(tanks[info.plotIndex], info)
	end
	for _, list in tanks do
		swim(list, t, dt)
	end
	for i = 1, math.min(#candidates, MAX_ANIMATED) do
		local info = candidates[i]
		place(info, t)
		if info.rainbow then
			FishModel.tint(info.rig, Color3.fromHSV((t * 0.25 + info.seed / 1000) % 1, 0.6, 1))
		end
	end
end)

return Fish
