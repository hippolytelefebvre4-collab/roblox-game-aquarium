-- Effets côté client : sons courts et confettis. Sons intégrés à Roblox en attendant de vrais sons (Phase 7).

local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local UI = require(script.Parent.UI)

local FX = {}

local SOUNDS = {
	click = "rbxasset://sounds/clickfast.wav",
	pop = "rbxasset://sounds/electronicpingshort.wav",
	swoosh = "rbxasset://sounds/swoosh.wav",
	splash = "rbxasset://sounds/impact_water.mp3",
	reward = "rbxasset://sounds/electronicpingshort.wav",
}

function FX.sound(name: string, volume: number?, pitch: number?)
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

return FX
