-- Vie autour de l'île, côté client seulement (décor, aucun effet sur le jeu) :
-- mouettes qui tournent au-dessus des plages le jour, dauphins qui sautent au large, voiliers à l'horizon.
-- Chaque animal = une liste de pièces placées à chaque image par rapport à un repère qui bouge.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local MapConfig = require(ReplicatedStorage.Shared.Config.Map)
local World = require(ReplicatedStorage.Shared.World)

local folder = Instance.new("Folder")
folder.Name = "ClientWildlife"
folder.Parent = workspace

local function part(size: Vector3, color: Color3, ball: boolean?): BasePart
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = Enum.Material.SmoothPlastic
	p.Size = size
	p.Color = color
	if ball then
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = p
	end
	p.Parent = folder
	return p
end

local parts: { BasePart } = {}
local frames: { CFrame } = {}
local updaters: { (t: number) -> () } = {}

local function place(p: BasePart, cf: CFrame)
	table.insert(parts, p)
	table.insert(frames, cf)
end

-- Mouettes : cercles lents au-dessus des plages, battement d'ailes, cachées la nuit.
local WHITE, GREY, ORANGE = Color3.fromRGB(245, 245, 245), Color3.fromRGB(150, 160, 170), Color3.fromRGB(255, 160, 60)
for i = 1, 6 do
	local body = part(Vector3.new(1.2, 1.1, 3), WHITE, true)
	local head = part(Vector3.new(0.9, 0.9, 0.9), WHITE, true)
	local beak = part(Vector3.new(0.25, 0.25, 0.8), ORANGE)
	local left = part(Vector3.new(3.2, 0.15, 1.2), GREY)
	local right = part(Vector3.new(3.2, 0.15, 1.2), GREY)
	local center = (i - 1) * math.pi / 3 + 0.4
	local cx, cz = math.cos(center) * 300, math.sin(center) * 300
	local radius, speed, height = 22 + i * 3, 0.25 + i * 0.02, MapConfig.GroundY + 34 + i * 3
	table.insert(updaters, function(t)
		if World.isNight(t) then
			for _, p in { body, head, beak, left, right } do
				place(p, CFrame.new(0, -500, 0))
			end
			return
		end
		local a = t * speed + i
		local root = CFrame.new(cx + math.cos(a) * radius, height + math.sin(t * 0.7 + i) * 2, cz + math.sin(a) * radius)
			* CFrame.Angles(0, math.pi - a, 0) * CFrame.Angles(0, 0, math.rad(-20)) -- penchée vers le centre du cercle
		local flap = math.sin(t * 6 + i) * 0.5
		place(body, root)
		place(head, root * CFrame.new(0, 0.4, -1.6))
		place(beak, root * CFrame.new(0, 0.3, -2.3))
		place(left, root * CFrame.new(-0.4, 0.2, 0) * CFrame.Angles(0, 0, flap) * CFrame.new(-1.6, 0, 0))
		place(right, root * CFrame.new(0.4, 0.2, 0) * CFrame.Angles(0, 0, -flap) * CFrame.new(1.6, 0, 0))
	end)
end

-- Dauphins : un saut en arc toutes les quelques secondes, éclaboussure à l'entrée et à la sortie de l'eau.
local DOLPHIN, BELLY = Color3.fromRGB(110, 130, 155), Color3.fromRGB(200, 210, 220)
local SEA = MapConfig.SeaLevel
for i = 1, 3 do
	local body = part(Vector3.new(1.6, 1.6, 5), DOLPHIN, true)
	local belly = part(Vector3.new(1.2, 1, 3.6), BELLY, true)
	local fin = part(Vector3.new(0.2, 1.2, 1), DOLPHIN)
	local tail = part(Vector3.new(2.2, 0.2, 0.9), DOLPHIN)
	local splashPart = Instance.new("Part")
	splashPart.Anchored = true
	splashPart.CanCollide = false
	splashPart.CanQuery = false
	splashPart.Transparency = 1
	splashPart.Size = Vector3.new(1, 1, 1)
	splashPart.Parent = folder
	local splash = Instance.new("ParticleEmitter")
	splash.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	splash.Color = ColorSequence.new(Color3.fromRGB(230, 250, 255))
	splash.Size = NumberSequence.new(0.6, 0)
	splash.Speed = NumberRange.new(8, 14)
	splash.SpreadAngle = Vector2.new(35, 35)
	splash.Acceleration = Vector3.new(0, -40, 0)
	splash.Lifetime = NumberRange.new(0.6, 1)
	splash.Rate = 0
	splash.Parent = splashPart

	local period, jump = 7 + i, 1.6 -- secondes entre deux sauts, durée d'un saut
	local wasUp = false
	table.insert(updaters, function(t)
		local cycle = (t + i * 2.3) % period
		local a = t * 0.05 + i * 2.1
		local radius = 410 + i * 15
		local x, z = math.cos(a) * radius, math.sin(a) * radius
		local up = cycle < jump
		if up ~= wasUp then -- franchit la surface : éclaboussure
			splashPart.Position = Vector3.new(x, SEA + 0.5, z)
			splash:Emit(18)
			wasUp = up
		end
		if not up then
			for _, p in { body, belly, fin, tail } do
				place(p, CFrame.new(0, -500, 0))
			end
			return
		end
		local k = cycle / jump -- 0 → 1 pendant le saut
		local y = SEA - 1 + math.sin(k * math.pi) * 7
		local pitch = math.cos(k * math.pi) * 0.9 -- nez vers le haut puis vers le bas
		local root = CFrame.new(x, y, z) * CFrame.Angles(0, math.pi - a, 0) * CFrame.Angles(pitch, 0, 0)
		place(body, root)
		place(belly, root * CFrame.new(0, -0.35, -0.2))
		place(fin, root * CFrame.new(0, 1, 0.3) * CFrame.Angles(math.rad(-30), 0, 0))
		place(tail, root * CFrame.new(0, 0, 2.8))
	end)
end

-- Voiliers : tournent très lentement au large, voile qui gonfle un peu.
local HULL, SAIL, MAST = Color3.fromRGB(235, 225, 205), Color3.fromRGB(255, 250, 240), Color3.fromRGB(120, 85, 60)
local STRIPE = { Color3.fromRGB(255, 127, 114), Color3.fromRGB(60, 192, 240), Color3.fromRGB(107, 226, 124) }
for i = 1, 3 do
	local hull = part(Vector3.new(6, 2.4, 16), HULL)
	local stripe = part(Vector3.new(6.1, 0.5, 16.1), STRIPE[i])
	local bow = part(Vector3.new(4, 2.4, 4), HULL, true)
	local mast = part(Vector3.new(0.5, 18, 0.5), MAST)
	local sail = part(Vector3.new(0.3, 14, 8), SAIL)
	local jib = part(Vector3.new(0.3, 10, 5), STRIPE[i])
	local radius = 620 + i * 60
	table.insert(updaters, function(t)
		local a = t * (0.012 - i * 0.002) + i * 2.1
		local roll = math.sin(t * 0.8 + i) * 0.06
		local root = CFrame.new(math.cos(a) * radius, SEA + 0.6 + math.sin(t + i) * 0.3, math.sin(a) * radius)
			* CFrame.Angles(0, math.pi - a, 0) * CFrame.Angles(0, 0, roll)
		place(hull, root)
		place(stripe, root * CFrame.new(0, 0.6, 0))
		place(bow, root * CFrame.new(0, 0, -8))
		place(mast, root * CFrame.new(0, 10, -1))
		place(sail, root * CFrame.new(0.4, 11, 3) * CFrame.Angles(0, 0.15 + math.sin(t * 0.5 + i) * 0.05, 0))
		place(jib, root * CFrame.new(0.4, 8, -5) * CFrame.Angles(0, 0.2, 0))
	end)
end

-- Poissons sauvages autour de l'épave : un petit banc qui tourne autour de la coque, à différentes profondeurs.
-- Animés seulement quand la caméra est à moins de 220 studs (sinon on ne les déplace pas).
local Layout = require(ReplicatedStorage.Shared.Layout)
local FishConfig = require(ReplicatedStorage.Shared.Config.Fish)
local FishModel = require(ReplicatedStorage.Shared.FishModel)
local wreckCenter = Layout.zone("Wreck").Position
local WILD = { "Guppy", "Neon", "Clownfish", "Butterflyfish", "Angelfish", "Goby", "Guppy", "Neon", "Clownfish", "Stingray" }
local school = {}
for i, id in WILD do
	local species = FishConfig.ById[id]
	if species then
		local rig = FishModel.build(species, species.size * (0.8 + (i % 3) * 0.15), "Wild" .. i)
		for _, p in rig.parts do
			p.CanQuery = false
		end
		rig.model.Parent = folder
		table.insert(school, {
			rig = rig,
			radius = 18 + (i * 7) % 24,
			depth = SEA - 6 - (i * 5) % 13,
			speed = (0.12 + (i % 4) * 0.03) * (if i % 2 == 0 then 1 else -1),
			phase = i * 1.7,
		})
	end
end
RunService.RenderStepped:Connect(function()
	local camera = workspace.CurrentCamera
	if not camera or (camera.CFrame.Position - wreckCenter).Magnitude > 220 then
		return
	end
	local t = os.clock()
	for _, fish in school do
		local a = t * fish.speed + fish.phase
		local function at(angle: number): Vector3
			return wreckCenter + Vector3.new(math.cos(angle) * fish.radius, 0, math.sin(angle) * fish.radius)
				+ Vector3.new(0, fish.depth - wreckCenter.Y + math.sin(angle * 3) * 1.5, 0)
		end
		local here, ahead = at(a), at(a + 0.05 * math.sign(fish.speed))
		FishModel.pose(fish.rig, CFrame.lookAt(here, ahead), t + fish.phase, 1)
	end
end)

RunService.RenderStepped:Connect(function()
	local t = workspace:GetServerTimeNow()
	table.clear(parts)
	table.clear(frames)
	for _, update in updaters do
		update(t)
	end
	workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
end)

return {}
