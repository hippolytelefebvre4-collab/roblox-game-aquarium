-- Volcan côté client : à l'entrée dans la zone, éclairage de volcan (atmosphère orangée, ambiance rouge, brume, bloom
-- renforcé) et sons en boucle (grondement, bulles de magma, crépitements) ; on revient à l'éclairage de nuit en sortant.
-- Les geysers (tag Geyser, MapService) jaillissent de temps en temps, seulement quand le joueur est dans le volcan.

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage.Shared
local Audio = require(Shared.Config.Audio)
local Layout = require(Shared.Layout)

local player = Players.LocalPlayer

-- Réglages du volcan, par instance de Lighting (nom = enfant de Lighting, "" = Lighting lui-même).
local VOLCANO = {
	[""] = { Ambient = Color3.fromRGB(120, 45, 30), OutdoorAmbient = Color3.fromRGB(190, 80, 50) },
	Atmosphere = { Color = Color3.fromRGB(255, 120, 60), Decay = Color3.fromRGB(110, 25, 10), Density = 0.42, Haze = 2.2, Glare = 0.6 },
	Bloom = { Intensity = 1.5, Size = 40, Threshold = 0.8 },
	Night = { TintColor = Color3.fromRGB(255, 222, 200), Saturation = 0.25 },
}
local BLEND = TweenInfo.new(1.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

local function target(key: string): Instance?
	return if key == "" then Lighting else Lighting:FindFirstChild(key)
end

-- Valeurs de nuit relevées juste avant d'entrer (celles que MapService a posées).
local saved = {}
local function blend(inside: boolean)
	for key, props in VOLCANO do
		local inst = target(key)
		if inst then
			if inside then
				saved[key] = {}
				for prop in props do
					saved[key][prop] = (inst :: any)[prop]
				end
			end
			local goal = if inside then props else saved[key]
			if goal then
				TweenService:Create(inst, BLEND, goal):Play()
			end
		end
	end
end

local sounds = {}
for i, def in Audio.Volcano do
	local sound = Instance.new("Sound")
	sound.Name = "Volcano" .. i
	sound.SoundId = "rbxassetid://" .. def.id
	sound.PlaybackSpeed = def.pitch
	sound.Looped = true
	sound.Volume = 0
	sound.Parent = SoundService
	sounds[i] = { sound = sound, volume = def.volume }
end

local inside = false
local nextGeyser = 0
RunService.Heartbeat:Connect(function(dt)
	local hrp = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	local now = hrp ~= nil and Layout.zoneAt(hrp.Position) == "Volcano"
	if now ~= inside then
		inside = now
		blend(inside)
		for _, s in sounds do
			if inside then
				s.sound:Play()
			end
		end
	end
	-- fondu des sons (environ 1 s), arrêtés une fois éteints
	local k = math.min(dt * 1.5, 1)
	for _, s in sounds do
		if s.sound.Playing then
			local goal = if inside then s.volume else 0
			s.sound.Volume += (goal - s.sound.Volume) * k
			if not inside and s.sound.Volume < 0.01 then
				s.sound:Stop()
			end
		end
	end
	if inside and os.clock() > nextGeyser then
		nextGeyser = os.clock() + 1.5 + math.random() * 2.5
		local geysers = CollectionService:GetTagged("Geyser")
		local mouth = geysers[math.random(1, math.max(#geysers, 1))]
		local spout = mouth and mouth:FindFirstChild("Spout", true)
		if spout then
			spout:Emit(40)
		end
	end
end)

return {}
