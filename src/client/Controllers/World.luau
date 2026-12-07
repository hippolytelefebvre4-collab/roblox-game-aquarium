-- Ambiance côté client : heure du jour lissée, nuit (lucioles, lagon lumineux), pluie et arc-en-ciel.
-- Tout est calculé depuis l'heure serveur et la météo publiée : rien n'est décidé ici.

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

-- Lucioles de nuit autour de la place et du lagon.
local fireflies = Instance.new("Part")
fireflies.Name = "ClientFireflies"
fireflies.Anchored = true
fireflies.CanCollide = false
fireflies.CanQuery = false
fireflies.Transparency = 1
fireflies.Size = Vector3.new(300, 10, 300)
fireflies.Position = Vector3.new(0, MapConfig.GroundY + 8, 0)
local sparks = Instance.new("ParticleEmitter")
sparks.Texture = "rbxasset://textures/particles/sparkles_main.dds"
sparks.Color = ColorSequence.new(Color3.fromRGB(255, 240, 140))
sparks.LightEmission = 1
sparks.Size = NumberSequence.new(0.4)
sparks.Speed = NumberRange.new(0.5, 1.5)
sparks.SpreadAngle = Vector2.new(180, 180)
sparks.Lifetime = NumberRange.new(3, 6)
sparks.Rate = 0
sparks.Parent = fireflies
fireflies.Parent = workspace

local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere")
local baseDensity = atmosphere and atmosphere.Density or 0.3

local lastSecond = 0
RunService.RenderStepped:Connect(function()
	local t = workspace:GetServerTimeNow()
	Lighting.ClockTime = World.clockTime(t)
	rainPart.Position = workspace.CurrentCamera.CFrame.Position + Vector3.new(0, 40, 0)
	if t - lastSecond < 1 then
		return
	end
	lastSecond = t
	local night = World.isNight(t)
	local weather = World.weather()
	rain.Rate = if weather == "Rain" then 400 else 0
	rainbow.Parent = if weather == "Rainbow" and not night then workspace else nil
	sparks.Rate = if night then 25 else 0
	if atmosphere then
		atmosphere.Density = if weather == "Rain" then baseDensity + 0.2 else baseDensity
	end
	workspace.Terrain.WaterColor = if night then Color3.fromRGB(40, 120, 200) else Color3.fromRGB(40, 200, 210)
	local icon = if weather == "Rain" then "🌧️" elseif weather == "Rainbow" then "🌈" elseif night then "🌙" else "☀️"
	label.Text = icon .. (if night then " Nuit · jour dans " else " Jour · nuit dans ") .. Format.clock(World.untilSwitch(t))
end)

return {}
