-- Paramètres (⚙️) : musique, effets sonores, et musique d'ambiance par zone (Config/Audio).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage.Shared
local Audio = require(Shared.Config.Audio)
local MapConfig = require(Shared.Config.Map)
local Layout = require(Shared.Layout)
local Net = require(Shared.Net)
local World = require(Shared.World)
local FX = require(script.Parent.FX)
local Hud = require(script.Parent.Hud)
local State = require(script.Parent.State)
local UI = require(script.Parent.UI)

local player = Players.LocalPlayer

local window = UI.window("Paramètres", UDim2.fromOffset(420, 260))
local toggles = {}
for i, def in { { "Music", "🎵 Musique" }, { "Effects", "🔊 Effets sonores" } } do
	toggles[def[1]] = UI.button({
		Position = UDim2.fromOffset(20, 50 + (i - 1) * 60), Size = UDim2.new(1, -40, 0, 50), TextSize = 19,
	}, window, function()
		local on = State.data.Settings[def[1]] == false -- on inverse
		UI.feedback(Net.request("SaveSetting", def[1], on))
	end)
	toggles[def[1]].Name = def[1]
end
UI.make("TextLabel", {
	Position = UDim2.fromOffset(20, 176), Size = UDim2.new(1, -40, 0, 60), BackgroundTransparency = 1, TextWrapped = true, TextSize = 14,
	TextColor3 = Color3.fromRGB(200, 225, 245), Text = "Qualité graphique : menu Roblox (Échap > Paramètres > Qualité graphique).",
}, window)

Hud.addButton("⚙️ Réglages", 11, function()
	UI.toggle(window)
end, "gear")

---------------------------------------------------------------- Musique

local music = Instance.new("Sound")
music.Name = "Music"
music.Looped = true
music.Volume = 0
music.Parent = SoundService
local playing = nil -- id en cours

local function musicFor(position: Vector3?): number
	if World.isNight(workspace:GetServerTimeNow()) and Audio.Music.Night ~= 0 then
		return Audio.Music.Night
	end
	if position then
		for zone in MapConfig.Zones do
			if Audio.Music[zone] and (Layout.zone(zone).Position - position).Magnitude < Audio.ZoneRadius then
				return Audio.Music[zone]
			end
		end
	end
	return Audio.Music.Default
end

task.spawn(function()
	while true do
		local data = State.data
		local wanted = 0
		if data and data.Settings.Music ~= false then
			local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
			wanted = musicFor(root and root.Position)
		end
		if wanted ~= playing then
			playing = wanted
			-- Fondu : on baisse, on change, on remonte.
			TweenService:Create(music, TweenInfo.new(1), { Volume = 0 }):Play()
			task.wait(1)
			if wanted ~= 0 then
				music.SoundId = "rbxassetid://" .. wanted
				music:Play()
				TweenService:Create(music, TweenInfo.new(1.5), { Volume = Audio.MusicVolume }):Play()
			else
				music:Stop()
			end
		end
		task.wait(2)
	end
end)

State.watch(function()
	local settings = State.data.Settings
	FX.enabled = settings.Effects ~= false
	for key, button in toggles do
		local on = settings[key] ~= false
		button.Text = (if key == "Music" then "🎵 Musique : " else "🔊 Effets sonores : ") .. (if on then "oui" else "non")
		button.BackgroundColor3 = if on then UI.Green else UI.Grey
	end
end)

return {}
