-- Poissons des aquariums, dessinés et animés côté client à partir de l'état publié (ReplicatedStorage.Plots) :
--   - modèles de Shared.FishModel (une silhouette par famille), queue et nageoires qui ondulent ;
--   - nage douce (bruit de Perlin) dans le volume du bassin, qui suit sa taille quand il grandit ;
--   - traînée légère pour les raretés Rare et plus ;
--   - au plus MAX_ANIMATED poissons animés, les plus proches de la caméra.
-- Agrandissement du bassin : le verre s'étire (Model:ScaleTo), éclaboussures, lumière et son.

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

local plotStates = ReplicatedStorage:WaitForChild("Plots")

local folder = Instance.new("Folder")
folder.Name = "ClientFish"
folder.Parent = workspace

local fishes = {} -- [Folder d'état] = info
local plotLevel = {} -- [plotIndex] = niveau affiché (taille du bassin)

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
	local tank = GameConfig.Aquarium.Levels[level].tank
	local margin = info.length * 0.6 + 0.6
	local hx, hy, hz = tank.X / 2 - margin, tank.Y / 2 - margin, tank.Z / 2 - margin
	local s = info.seed
	local x = math.clamp(math.noise(s, t * 0.08, 0) * 2, -1, 1)
	local y = math.clamp(math.noise(s, t * 0.06, 50) * 2, -1, 1)
	local z = math.clamp(math.noise(s, t * 0.07, 100) * 2, -1, 1)
	return (Layout.tank(info.plotIndex, level) * CFrame.new(x * math.max(hx, 0), y * math.max(hy, 0) * 0.8, z * math.max(hz, 0))).Position
end

local function place(info, t: number)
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
	local length = species.size * (0.85 + 0.4 * t)
	local rig = FishModel.build(species, length, entry.Name)
	local rarity = GameConfig.RaritiesById[species.rarity]
	addTrail(rig, rarity)
	local info = { rig = rig, plotIndex = plotIndex, seed = seed % 1000, length = length, upright = FishModel.upright(rig),
		rainbow = rarity.rainbow }
	place(info, os.clock())
	rig.model.Parent = folder
	fishes[entry] = info
	-- arrivée : petit pop d'échelle et bulles
	VFX.burst(rig.parts[1].Position, { color = Color3.fromRGB(180, 230, 255), count = 10, speed = 4, size = 0.3, texture = "Bubble", lifetime = 1 })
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

return {}
