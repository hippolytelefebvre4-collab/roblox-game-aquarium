-- Effets côté client : sons courts, confettis, pièces qui volent, vibration. Sons : Config/Audio.

local HapticService = game:GetService("HapticService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local Audio = require(game:GetService("ReplicatedStorage").Shared.Config.Audio)
local UI = require(script.Parent.UI)

local FX = {}

local SOUNDS = Audio.Sounds

-- Réglage « Effets sonores » (Paramètres) : lu dans les données du joueur.
FX.enabled = true

function FX.sound(name: string, volume: number?, pitch: number?)
	if not FX.enabled then
		return
	end
	local sound = Instance.new("Sound")
	sound.SoundId = SOUNDS[name] or name
	sound.Volume = volume or 0.5
	sound.PlaybackSpeed = pitch or 1
	SoundService:PlayLocalSound(sound)
	task.delay(3, sound.Destroy, sound)
end

local CONFETTI_COLORS = {
	Color3.fromRGB(255, 120, 100), Color3.fromRGB(255, 220, 90), Color3.fromRGB(90, 220, 150),
	Color3.fromRGB(120, 200, 255), Color3.fromRGB(200, 140, 255),
}

-- Pluie de confettis sur tout l'écran.
function FX.confetti(count: number?)
	for _ = 1, count or 40 do
		local piece = UI.make("Frame", {
			Position = UDim2.fromScale(math.random(), -0.05), Size = UDim2.fromOffset(math.random(8, 14), math.random(12, 20)),
			BackgroundColor3 = CONFETTI_COLORS[math.random(#CONFETTI_COLORS)], Rotation = math.random(0, 360), ZIndex = 30,
			BorderSizePixel = 0,
		}, UI.gui)
		local duration = 1.5 + math.random() * 1.5
		TweenService:Create(piece, TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
			Position = UDim2.fromScale(piece.Position.X.Scale + (math.random() - 0.5) * 0.3, 1.1),
			Rotation = piece.Rotation + math.random(-360, 360),
		}):Play()
		task.delay(duration, piece.Destroy, piece)
	end
end

-- Pièces qui volent du centre de l'écran vers le compteur, avec une cascade de sons.
FX.lastCoins = 0 -- os.clock() du dernier envol : le HUD n'en relance pas un second pour le même gain
function FX.coins(count: number?)
	FX.lastCoins = os.clock()
	count = math.clamp(count or 8, 1, 16)
	for i = 1, count do
		task.delay(i * 0.05, function()
			local coin = UI.make("TextLabel", {
				AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5 + (math.random() - 0.5) * 0.2, 0.5 + (math.random() - 0.5) * 0.2),
				Size = UDim2.fromOffset(36, 36), BackgroundTransparency = 1, TextSize = 30, Text = "💰", ZIndex = 28,
			}, UI.gui)
			TweenService:Create(coin, TweenInfo.new(0.6, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
				Position = UDim2.new(0.5, -186, 0, 76), TextTransparency = 0.3, -- icône du compteur de pièces
			}):Play()
			task.delay(0.6, function()
				coin:Destroy()
				FX.sound("coins", 0.25, 1 + i * 0.04)
			end)
		end)
	end
end

-- Petite vibration (manette ou mobile compatible) ; sans effet ailleurs.
function FX.vibrate(strength: number?, duration: number?)
	for _, input in { Enum.UserInputType.Gamepad1, Enum.UserInputType.Touch } do
		pcall(HapticService.SetMotor, HapticService, input, Enum.VibrationMotor.Large, strength or 0.6)
	end
	task.delay(duration or 0.2, function()
		for _, input in { Enum.UserInputType.Gamepad1, Enum.UserInputType.Touch } do
			pcall(HapticService.SetMotor, HapticService, input, Enum.VibrationMotor.Large, 0)
		end
	end)
end

return FX
