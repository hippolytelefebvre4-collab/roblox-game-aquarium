-- Poissons des aquariums, dessinés et animés côté client à partir de l'état publié (ReplicatedStorage.Plots) :
--   - modèles de Shared.FishModel (une silhouette par famille), queue et nageoires qui ondulent ;
--   - nage douce (bruit de Perlin) dans le volume du bassin, qui suit sa taille quand il grandit ;
--   - traînée légère pour les raretés Rare et plus ;
--   - au plus MAX_ANIMATED poissons animés, les plus proches de la caméra.
-- Agrandissement du bassin : le verre s'étire (Model:ScaleTo), éclaboussures, lumière et son.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local GameConfig = require(Shared.GameConfig)
local FishModel = require(Shared.FishModel)
local Layout = require(Shared.Layout)
local Tween = require(script.Parent.Tween)
local VFX = require(script.Parent.VFX)

local MAX_ANIMATED = 80
local ANIMATE_DISTANCE = 200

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

-- Position de nage à l'instant t : bruit de Perlin dans le volume du bassin, loin des bords.
local function swimPosition(info, t: number): Vector3
	local level = plotLevel[info.plotIndex] or 1
	local volume = Fish.volume[info.plotIndex]
	local tank = if volume then volume.size else GameConfig.Aquarium.Levels[level].tank
	local center = if volume then volume.center else Layout.tank(info.plotIndex, level)
	local margin = info.length * 0.6 + 0.6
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
	return (center * CFrame.new(x * math.max(hx, 0), y * math.max(hy, 0) * 0.8, z * math.max(hz, 0))).Position
end

-- Trajet du plongeon : du dessus du bassin jusqu'à la position de nage, en accélérant, avec une petite cloche.
local function divePosition(info, k: number): Vector3
	local level = plotLevel[info.plotIndex] or 1
	local center = Layout.tank(info.plotIndex, level)
	local from = (center * CFrame.new(0, GameConfig.Aquarium.Levels[level].tank.Y / 2 + 3.5, 0)).Position
	local to = swimPosition(info, info.dive + DIVE_TIME)
	return from:Lerp(to, k * k) + Vector3.new(0, math.sin(k * math.pi) * 1, 0)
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
	local here = swimPosition(info, t)
	local ahead = swimPosition(info, t + 0.3)
	local dir = ahead - here
	if info.upright then
		dir = Vector3.new(dir.X, 0, dir.Z) -- méduses et hippocampes restent debout
	end
	local cf = if dir.Magnitude > 1e-3 then CFrame.lookAt(here, here + dir) else CFrame.new(here)
	FishModel.pose(info.rig, cf, t + info.seed, 0.7 + math.min(dir.Magnitude / math.max(info.length, 0.5), 1.5))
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
	local state = entry.Parent and entry.Parent.Parent
	local diving = os.clock() < Fish.diveUntil and state and state:GetAttribute("OwnerUserId") == Players.LocalPlayer.UserId
	if diving then
		Fish.diveUntil = 0
		info.dive = os.clock() + Fish.diveDelay
	end
	place(info, os.clock())
	rig.model.Parent = folder
	fishes[entry] = info
	if diving then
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

RunService.RenderStepped:Connect(function()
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
	for i, info in candidates do
		if i > MAX_ANIMATED then
			break
		end
		place(info, t)
		if info.rainbow then
			local color = Color3.fromHSV((t * 0.25 + info.seed / 1000) % 1, 0.6, 1)
			for _, part in info.rig.skin do
				part.Color = color
			end
		end
	end
end)

return Fish
