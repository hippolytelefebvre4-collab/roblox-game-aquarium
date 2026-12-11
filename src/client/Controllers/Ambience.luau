-- Ambiance de nuit côté client : lanternes qui vacillent, lucioles qui dérivent et clignotent, poussières lumineuses
-- autour du joueur, musique d'ambiance (Config/Audio.Music).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")

local Shared = ReplicatedStorage.Shared
local Audio = require(Shared.Config.Audio)
local GameConfig = require(Shared.GameConfig)

local player = Players.LocalPlayer
local Ambience = { swell = 0, zone = nil :: string? } -- zone : où est le joueur (Hub, Lake, Volcano)
local Map = GameConfig.Map
local Layout = require(Shared.Layout)
local setZone -- plus bas (coupure des effets hors zone)

-- Lanternes : la lumière vacille doucement (chaque lanterne a sa phase).
local lanterns = {}
local function addLantern(light)
	if light:IsA("Light") then
		lanterns[light] = { base = light.Brightness, phase = math.random() * 100 }
	end
end
for _, light in CollectionService:GetTagged("Lantern") do
	addLantern(light)
end
CollectionService:GetInstanceAddedSignal("Lantern"):Connect(addLantern)
CollectionService:GetInstanceRemovedSignal("Lantern"):Connect(function(light)
	lanterns[light] = nil
end)

local accumulator = 0
RunService.Heartbeat:Connect(function(dt)
	accumulator += dt
	if accumulator < 1 / 30 then
		return -- 30 fois par seconde suffit pour un vacillement
	end
	accumulator = 0
	local t = os.clock()
	for light, info in lanterns do
		if not light.Enabled then
			continue -- lanterne d'une autre zone (coupée plus bas)
		end
		local n = math.noise(t * 2.5, info.phase)
		light.Brightness = info.base * (0.85 + n * 0.35)
	end
end)

-- Bassins : les algues (tag Sway) se balancent autour de leur pied, les caustiques (tag Caustics) défilent.
-- Pas de balancement tant que la pièce n'a pas sa taille de départ (bassin qui s'étire, algue qui apparaît).
local sway, caustics = {}, {}
local function track(tag: string, set, info)
	local function add(inst)
		set[inst] = info(inst)
	end
	for _, inst in CollectionService:GetTagged(tag) do
		add(inst)
	end
	CollectionService:GetInstanceAddedSignal(tag):Connect(add)
	CollectionService:GetInstanceRemovedSignal(tag):Connect(function(inst)
		set[inst] = nil
	end)
end
track("Sway", sway, function(part)
	-- pied de l'algue = bas de la pièce ; on tourne autour de ce point
	local foot = part.CFrame * CFrame.new(0, -part.Size.Y / 2, 0)
	return { size = part.Size, foot = foot, offset = foot:ToObjectSpace(part.CFrame), phase = math.random() * 10 }
end)
track("Caustics", caustics, function(tex)
	return tex:GetAttribute("Speed") or 0.5
end)
RunService.RenderStepped:Connect(function()
	local t = os.clock()
	for part, s in sway do
		if (part.Size - s.size).Magnitude < 1e-3 then
			part.CFrame = s.foot * CFrame.Angles(math.sin(t * 1.3 + s.phase) * 0.12, 0, math.sin(t * 0.9 + s.phase) * 0.18) * s.offset
		end
	end
	for tex, speed in caustics do
		tex.OffsetStudsU = t * speed
		tex.OffsetStudsV = t * speed * 0.7
	end
end)

-- Émetteur de particules dans une boîte invisible.
local function field(name: string, center: Vector3, size: Vector3, props)
	local box = Instance.new("Part")
	box.Name = name
	box.Anchored, box.CanCollide, box.CanQuery, box.CanTouch = true, false, false, false
	box.Transparency = 1
	box.Size = size
	box.CFrame = CFrame.new(center)
	local emitter = Instance.new("ParticleEmitter")
	emitter.Shape = Enum.ParticleEmitterShape.Box
	emitter.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	for k, v in props do
		emitter[k] = v
	end
	emitter.Parent = box
	box.Parent = workspace
	return box
end

-- Lucioles : points jaunes qui dérivent et clignotent (transparence qui pulse sur leur durée de vie).
local fireflies = {
	Texture = GameConfig.texture("Glow"),
	Color = ColorSequence.new(Color3.fromRGB(255, 240, 120), Color3.fromRGB(200, 255, 120)),
	LightEmission = 1, LightInfluence = 0,
	Size = NumberSequence.new(0.35),
	Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.15, 0.1), NumberSequenceKeypoint.new(0.3, 0.9),
		NumberSequenceKeypoint.new(0.45, 0.1), NumberSequenceKeypoint.new(0.6, 0.8), NumberSequenceKeypoint.new(0.75, 0.05), NumberSequenceKeypoint.new(1, 1),
	}),
	Lifetime = NumberRange.new(5, 9), Speed = NumberRange.new(0.3, 1), SpreadAngle = Vector2.new(180, 180),
	Rate = 14, Acceleration = Vector3.new(0, 0.05, 0), Drag = 0.5,
	RotSpeed = NumberRange.new(-30, 30),
}
local lake = Map.LakeCenter
local lakeFlies = field("Fireflies", Vector3.new(lake.X, Map.GroundY + 4, lake.Z + 20), Vector3.new(Map.LakeRadius * 2.4, 7, Map.LakeRadius * 2.6), fireflies)
local hubFlies = table.clone(fireflies)
hubFlies.Rate = 8
local hubFliesBox = field("FirefliesHub", Map.HubCenter + Vector3.new(0, 4, 0), Vector3.new(Map.RingRadius * 2.6, 7, Map.RingRadius * 2.6), hubFlies)

-- Brume bleutée qui rampe au ras de l'eau (grandes taches douces, très transparentes).
local mist = field("Mist", Vector3.new(lake.X, Map.WaterY + 1.5, lake.Z), Vector3.new(Map.LakeRadius * 2, 1, Map.LakeRadius * 2), {
	Texture = GameConfig.texture("Glow"),
	Color = ColorSequence.new(Color3.fromRGB(120, 150, 220)),
	LightEmission = 0.3, LightInfluence = 0.2,
	Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 10), NumberSequenceKeypoint.new(1, 22) }),
	Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.4, 0.82), NumberSequenceKeypoint.new(1, 1) }),
	Lifetime = NumberRange.new(10, 16), Speed = NumberRange.new(0.5, 1.5), SpreadAngle = Vector2.new(180, 0),
	Rate = 6, RotSpeed = NumberRange.new(-5, 5), Rotation = NumberRange.new(0, 360),
	Orientation = Enum.ParticleOrientation.FacingCamera,
})

-- Reflet de la lune : les éclats sur l'eau scintillent (attribut Glint posé par MapService).
local glints = {}
task.spawn(function()
	for _, d in workspace:WaitForChild("Map"):WaitForChild("Lake"):GetChildren() do
		if d:GetAttribute("Glint") then
			table.insert(glints, { part = d, phase = math.random() * 10 })
		end
	end
end)
RunService.Heartbeat:Connect(function()
	if Ambience.zone ~= "Lake" then
		return
	end
	local t = os.clock()
	for _, g in glints do
		g.part.Transparency = 0.25 + 0.6 * (0.5 + 0.5 * math.sin(t * 2.2 + g.phase))
	end
end)

-- Poussières lumineuses qui suivent le joueur (fines, bleutées).
local dust = field("Dust", Vector3.zero, Vector3.new(50, 18, 50), {
	Texture = GameConfig.texture("Sparkle"),
	Color = ColorSequence.new(Color3.fromRGB(180, 210, 255)),
	LightEmission = 1, LightInfluence = 0,
	Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.5, 0.12), NumberSequenceKeypoint.new(1, 0) }),
	Transparency = NumberSequence.new(0.3),
	Lifetime = NumberRange.new(4, 7), Speed = NumberRange.new(0.1, 0.4), SpreadAngle = Vector2.new(180, 180), Rate = 18,
})
RunService.Heartbeat:Connect(function()
	local hrp = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if hrp then
		dust.CFrame = CFrame.new(hrp.Position + Vector3.new(0, 4, 0))
	end
end)

-- Fond sonore continu : musique douce + nature (grillons hors du volcan, clapotis au lac), en fondu selon la zone du joueur.
-- Ambience.swell (0-1, posé par RarityReveal) : pendant une prise Rare et plus, la musique monte et la nature se retire.

local function loop(id: number): Sound?
	if id == 0 then
		return nil
	end
	local sound = Instance.new("Sound")
	sound.SoundId = "rbxassetid://" .. id
	sound.Looped = true
	sound.Volume = 0
	sound.Parent = SoundService
	sound:Play()
	return sound
end
-- Effets des autres zones coupés (particules, lumières, faisceaux) : les zones sont à 800 studs les unes des autres,
-- on ne les voit jamais, mais le moteur les simulait quand même (gros coût sur mobile). Emit() marche toujours.
local CULLED = { ParticleEmitter = true, PointLight = true, SpotLight = true, SurfaceLight = true, Beam = true }
local culled = {} -- [effet] = { zone, enabled (état d'origine) }
local function register(inst: Instance)
	if not CULLED[inst.ClassName] then
		return
	end
	local parent = inst.Parent
	local position = if parent and parent:IsA("Attachment") then parent.WorldPosition elseif parent and parent:IsA("BasePart") then parent.Position else nil
	if not position then
		return
	end
	local entry = { zone = Layout.zoneAt(position), enabled = (inst :: any).Enabled }
	culled[inst] = entry
	if Ambience.zone and entry.zone ~= Ambience.zone then
		(inst :: any).Enabled = false
	end
end
function setZone(zone: string)
	Ambience.zone = zone
	for inst, entry in culled do
		(inst :: any).Enabled = entry.enabled and entry.zone == zone
	end
end
for _, box in { lakeFlies, hubFliesBox, mist } do
	register(box:FindFirstChildOfClass("ParticleEmitter"))
end
task.spawn(function()
	local map = workspace:WaitForChild("Map")
	for _, inst in map:GetDescendants() do
		register(inst)
	end
	map.DescendantAdded:Connect(register)
	map.DescendantRemoving:Connect(function(inst)
		culled[inst] = nil
	end)
end)

local music = {} -- [zone] = Sound : chaque zone a sa musique, fondu enchaîné au changement de zone
for zone, id in Audio.Music do
	music[zone] = loop(id)
end
local crickets, water = loop(Audio.Crickets), loop(Audio.Water)
local swell = 0
RunService.Heartbeat:Connect(function(dt)
	local hrp = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	local zone = if hrp then Layout.zoneAt(hrp.Position) else "Hub"
	if zone ~= Ambience.zone then
		setZone(zone)
	end
	local lake = zone == "Lake"
	swell += (Ambience.swell - swell) * math.min(dt * 3, 1)
	local k = math.min(dt * 1.5, 1) -- fondu d'environ 1 s au passage du portail
	local nature = 1 - swell * 0.7
	local function fade(sound: Sound?, target: number)
		if sound then
			sound.Volume += (target - sound.Volume) * k
		end
	end
	for id, sound in music do
		local target = if id == zone then Audio.MusicVolume * (1 + swell) else 0
		fade(sound, target)
		-- éteinte : en pause (reprend où elle en était au retour dans la zone)
		if target == 0 and sound.Volume < 0.005 then
			if sound.Playing then
				sound:Pause()
			end
		elseif not sound.Playing then
			sound:Resume()
		end
	end
	-- pas de grillons dans le volcan (ses propres sons : Controllers/Volcano)
	fade(crickets, if zone == "Volcano" then 0 else Audio.CricketsVolume[if lake then 2 else 1] * nature)
	fade(water, (if lake then Audio.WaterVolume else 0) * nature)
end)

return Ambience
