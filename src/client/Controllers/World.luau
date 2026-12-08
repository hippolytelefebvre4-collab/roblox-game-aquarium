-- Ambiance côté client : heure du jour lissée, couleurs du ciel et de la lumière heure par heure (aube, jour, coucher,
-- nuit), lampadaires et phare allumés la nuit, lucioles sur toute l'île, pluie et arc-en-ciel.
-- Tout est calculé depuis l'heure serveur et la météo publiée : rien n'est décidé ici.

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local MapConfig = require(Shared.Config.Map)
local Format = require(Shared.Format)
local World = require(Shared.World)
local Hud = require(script.Parent.Hud)

local label = Hud.addInfo("☀️ …", 1)

-- Pluie : émetteur de particules qui suit la caméra.
local rainPart = Instance.new("Part")
rainPart.Name = "ClientRain"
rainPart.Anchored = true
rainPart.CanCollide = false
rainPart.CanQuery = false
rainPart.Transparency = 1
rainPart.Size = Vector3.new(120, 1, 120)
local rain = Instance.new("ParticleEmitter")
rain.Texture = "rbxasset://textures/particles/sparkles_main.dds"
rain.Color = ColorSequence.new(Color3.fromRGB(190, 220, 255))
rain.Size = NumberSequence.new(0.15)
rain.Speed = NumberRange.new(60, 70)
rain.EmissionDirection = Enum.NormalId.Bottom
rain.Lifetime = NumberRange.new(1, 1.5)
rain.Rate = 0
rain.LightEmission = 0.3
rain.Parent = rainPart
rainPart.Parent = workspace

-- Arc-en-ciel : arcs de couleur dans le ciel, au-dessus du lagon.
local rainbow = Instance.new("Model")
rainbow.Name = "ClientRainbow"
local COLORS = { Color3.fromRGB(255, 80, 80), Color3.fromRGB(255, 170, 60), Color3.fromRGB(255, 240, 80),
	Color3.fromRGB(90, 220, 110), Color3.fromRGB(80, 160, 255), Color3.fromRGB(170, 100, 255) }
for band, color in COLORS do
	local radius = 260 - band * 8
	for i = 0, 24 do
		local a = math.pi * i / 24
		local p = Instance.new("Part")
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.Material = Enum.Material.Neon
		p.Color = color
		p.Transparency = 0.45
		p.Size = Vector3.new(8, 8, radius * math.pi / 24 + 2)
		p.CFrame = CFrame.new(math.cos(a) * radius, MapConfig.GroundY + math.sin(a) * radius - 40, -600)
			* CFrame.Angles(0, math.rad(90), 0) * CFrame.Angles(-a, 0, 0)
		p.Parent = rainbow
	end
end

-- Lucioles de nuit sur toute l'île : une zone par huitième de cercle, sur trois anneaux (lagon, pelouse, plages).
local fireflies = {}
for _, radius in { 90, 195, 285 } do
	for k = 0, 7 do
		local a = k * math.pi / 4 + radius
		local zone = Instance.new("Part")
		zone.Name = "ClientFireflies"
		zone.Anchored = true
		zone.CanCollide = false
		zone.CanQuery = false
		zone.Transparency = 1
		zone.Size = Vector3.new(90, 8, 90)
		zone.Position = Vector3.new(math.cos(a) * radius, MapConfig.GroundY + 7, math.sin(a) * radius)
		local sparks = Instance.new("ParticleEmitter")
		sparks.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		sparks.Color = ColorSequence.new(Color3.fromRGB(255, 240, 140))
		sparks.LightEmission = 1
		sparks.Size = NumberSequence.new(0.4)
		sparks.Speed = NumberRange.new(0.5, 1.5)
		sparks.SpreadAngle = Vector2.new(180, 180)
		sparks.Lifetime = NumberRange.new(3, 6)
		sparks.Rate = 0
		sparks.Parent = zone
		zone.Parent = workspace
		table.insert(fireflies, sparks)
	end
end

-- Coraux phosphorescents la nuit : une lueur douce (cyan, rose, vert) dans les coraux du décor.
-- 60 lumières au plus, sans ombres : coût négligeable.
local coralLights = {}
local GLOW = { Color3.fromRGB(90, 230, 255), Color3.fromRGB(255, 120, 210), Color3.fromRGB(140, 255, 170) }
task.spawn(function()
	local map = workspace:WaitForChild("Map", 60)
	if not map then
		return
	end
	task.wait(5) -- le serveur finit de construire le décor
	for _, part in map:GetDescendants() do
		if #coralLights >= 60 then
			break
		end
		if part:IsA("BasePart") and string.find(string.lower(part.Name), "coral") then
			local light = Instance.new("PointLight")
			light.Name = "CoralGlow"
			light.Color = GLOW[#coralLights % #GLOW + 1]
			light.Range = 9
			light.Shadows = false
			light.Brightness = 0
			light.Enabled = false
			light.Parent = part
			table.insert(coralLights, light)
		end
	end
end)

-- Ambiance selon l'heure : couleurs du ciel, de la lumière et de l'eau. Entre deux repères, on mélange.
local function rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end
-- Nuit « clair de lune » : bleutée mais lisible (l'aquarium et les chemins restent visibles).
local NIGHT = { ambient = rgb(105, 116, 158), outdoor = rgb(150, 165, 212), brightness = 2.1, color = rgb(80, 105, 160),
	decay = rgb(50, 65, 110), haze = 0.9, tint = rgb(205, 215, 255), water = rgb(35, 105, 185) }
local DAY = { ambient = rgb(70, 80, 95), outdoor = rgb(150, 165, 180), brightness = 3, color = rgb(205, 232, 255),
	decay = rgb(110, 170, 210), haze = 0.6, tint = rgb(255, 250, 245), water = rgb(40, 200, 210) }
local KEYS = {
	{ 0, NIGHT },
	{ 5, NIGHT },
	{ 6.5, { ambient = rgb(110, 90, 90), outdoor = rgb(200, 160, 140), brightness = 2.2, color = rgb(255, 190, 150),
		decay = rgb(220, 140, 120), haze = 1.6, tint = rgb(255, 225, 205), water = rgb(60, 170, 200) } }, -- aube
	{ 9, DAY },
	{ 16, DAY },
	{ 18.2, { ambient = rgb(120, 80, 90), outdoor = rgb(210, 140, 130), brightness = 2.2, color = rgb(255, 170, 140),
		decay = rgb(200, 110, 130), haze = 1.8, tint = rgb(255, 210, 195), water = rgb(70, 140, 200) } }, -- coucher
	{ 19.5, { ambient = rgb(100, 95, 140), outdoor = rgb(150, 142, 200), brightness = 1.9, color = rgb(130, 110, 180),
		decay = rgb(70, 60, 120), haze = 1.2, tint = rgb(210, 200, 255), water = rgb(40, 100, 180) } }, -- crépuscule
	{ 24, NIGHT },
}

local function ambianceAt(hour: number)
	for i = 1, #KEYS - 1 do
		local h0, a = KEYS[i][1], KEYS[i][2]
		local h1, b = KEYS[i + 1][1], KEYS[i + 1][2]
		if hour >= h0 and hour <= h1 then
			local t = if h1 > h0 then (hour - h0) / (h1 - h0) else 0
			t = t * t * (3 - 2 * t) -- transition douce
			local out = {}
			for key, value in a do
				out[key] = if typeof(value) == "Color3" then value:Lerp(b[key], t) else value + (b[key] - value) * t
			end
			return out
		end
	end
	return DAY
end

-- 0 en plein jour, 1 la nuit : lampadaires, lucioles, faisceau du phare.
local function nightFactor(hour: number): number
	if hour >= 7 and hour <= 17.5 then
		return 0
	elseif hour >= 18.7 or hour <= 5.5 then
		return 1
	elseif hour > 17.5 then
		return (hour - 17.5) / 1.2
	end
	return (7 - hour) / 1.5
end

-- Faisceau tournant du phare (visible la nuit depuis toute l'île).
local beam = Instance.new("Model")
beam.Name = "ClientLighthouseBeam"
local beamParts = {}
for k = 0, 1 do
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CastShadow = false
	p.Material = Enum.Material.Neon
	p.Color = Color3.fromRGB(255, 245, 200)
	p.Transparency = 0.82
	p.Size = Vector3.new(6, 4, 220)
	p.Parent = beam
	beamParts[k + 1] = p
end

local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere")
local grading = Lighting:FindFirstChildOfClass("ColorCorrectionEffect")
local baseDensity = atmosphere and atmosphere.Density or 0.3
local OFF = Color3.fromRGB(235, 225, 200)
local ON = Color3.fromRGB(255, 222, 150)

local function applyAmbiance(hour: number, weather: string)
	local a = ambianceAt(hour)
	local rain = weather == "Rain"
	Lighting.Ambient = a.ambient
	Lighting.OutdoorAmbient = a.outdoor
	Lighting.Brightness = a.brightness * (if rain then 0.7 else 1)
	if atmosphere then
		atmosphere.Color = a.color
		atmosphere.Decay = a.decay
		atmosphere.Haze = a.haze
		atmosphere.Density = if rain then baseDensity + 0.2 else baseDensity
	end
	if grading then
		grading.TintColor = if rain then a.tint:Lerp(rgb(200, 205, 215), 0.5) else a.tint
	end
	workspace.Terrain.WaterColor = a.water

	local night = nightFactor(hour)
	for _, light in CollectionService:GetTagged("NightLight") do
		light.Brightness = (light:GetAttribute("NightBrightness") or 1) * night
		light.Enabled = night > 0.05
	end
	for _, lantern in CollectionService:GetTagged("Lantern") do
		lantern.Color = OFF:Lerp(ON, night)
		lantern.Material = if night > 0.3 then Enum.Material.Neon else Enum.Material.SmoothPlastic
	end
	for _, sparks in fireflies do
		sparks.Rate = 4 * night
	end
	for _, light in coralLights do
		light.Brightness = 1.6 * night
		light.Enabled = night > 0.05
	end
	beam.Parent = if night > 0.3 then workspace else nil
end

local lastSecond = 0
RunService.RenderStepped:Connect(function()
	local t = workspace:GetServerTimeNow()
	local hour = World.clockTime(t)
	Lighting.ClockTime = hour
	rainPart.Position = workspace.CurrentCamera.CFrame.Position + Vector3.new(0, 40, 0)
	if beam.Parent then
		local lamp = CollectionService:GetTagged("LighthouseLamp")[1]
		if lamp then
			for k, p in beamParts do
				p.CFrame = CFrame.new(lamp.Position) * CFrame.Angles(0, t * 0.6 + k * math.pi, 0) * CFrame.new(0, 0, -p.Size.Z / 2 - 2)
			end
		end
	end
	if t - lastSecond < 1 then
		return
	end
	lastSecond = t
	local night = World.isNight(t)
	local weather = World.weather()
	rain.Rate = if weather == "Rain" then 400 else 0
	rainbow.Parent = if weather == "Rainbow" and not night then workspace else nil
	applyAmbiance(hour, weather)
	local icon = if weather == "Rain" then "🌧️" elseif weather == "Rainbow" then "🌈" elseif night then "🌙" else "☀️"
	label.Text = icon .. (if night then " Nuit · jour dans " else " Jour · nuit dans ") .. Format.clock(World.untilSwitch(t))
end)

return {}
