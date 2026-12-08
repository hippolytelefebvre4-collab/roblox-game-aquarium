-- Nage en 3D : monter et descendre sous l'eau, sur tous les appareils.
--   PC      : Espace = monter, Ctrl ou C = descendre
--   Tactile : boutons ⬆ / ⬇ à droite de l'écran, visibles seulement dans l'eau
--   Manette : A (Croix) = monter, B (Rond) ou R2 = descendre
-- Sans commande, le nageur garde sa profondeur (flottabilité neutre) ; à la surface, la nage normale reprend
-- (Espace / A fait sortir de l'eau comme d'habitude).
-- Ambiance quand la caméra est immergée : teinte bleu-vert, léger flou, écho sous-marin, bulles.

local ContextActionService = game:GetService("ContextActionService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local MapConfig = require(ReplicatedStorage.Shared.Config.Map)
local UI = require(script.Parent.UI)

local player = Players.LocalPlayer
local SEA = MapConfig.SeaLevel
local SPEED = 14 -- studs/s à la verticale
local SURFACE = 3 -- en dessous de SEA - SURFACE, on est « sous l'eau »

local Swim = {}
Swim.swimming = false

local up, down = false, false
local root: BasePart? = nil
local humanoid: Humanoid? = nil
local lift: LinearVelocity? = nil
local bubbles: ParticleEmitter? = nil

---------------------------------------------------------------- Personnage

local function setup(character: Model)
	root = character:WaitForChild("HumanoidRootPart", 10) :: BasePart?
	humanoid = character:WaitForChild("Humanoid", 10) :: Humanoid?
	if not root or not humanoid then
		return
	end
	local attachment = Instance.new("Attachment")
	attachment.Name = "SwimAttachment"
	attachment.Parent = root
	-- vitesse imposée sur l'axe vertical seulement : les déplacements horizontaux restent ceux de la nage
	local lv = Instance.new("LinearVelocity")
	lv.Name = "SwimLift"
	lv.Attachment0 = attachment
	lv.VelocityConstraintMode = Enum.VelocityConstraintMode.Line
	lv.LineDirection = Vector3.yAxis
	lv.RelativeTo = Enum.ActuatorRelativeTo.World
	lv.MaxForce = 1e6
	lv.Enabled = false
	lv.Parent = root
	lift = lv

	local head = character:WaitForChild("Head", 10)
	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = "SwimBubbles"
	emitter.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	emitter.Color = ColorSequence.new(Color3.fromRGB(210, 245, 255))
	emitter.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.15), NumberSequenceKeypoint.new(1, 0.35) })
	emitter.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 1) })
	emitter.Lifetime = NumberRange.new(1.2, 2)
	emitter.Speed = NumberRange.new(1, 2)
	emitter.Acceleration = Vector3.new(0, 5, 0)
	emitter.SpreadAngle = Vector2.new(20, 20)
	emitter.Rate = 3
	emitter.Enabled = false
	emitter.Parent = head
	bubbles = emitter

	humanoid.StateChanged:Connect(function(_, new)
		Swim.swimming = new == Enum.HumanoidStateType.Swimming
	end)
	Swim.swimming = false
end

player.CharacterAdded:Connect(setup)
if player.Character then
	task.spawn(setup, player.Character)
end

local function underwater(): boolean
	return Swim.swimming and root ~= nil and root.Position.Y < SEA - SURFACE
end

---------------------------------------------------------------- Commandes

-- Les touches ne sont prises que sous l'eau ; ailleurs elles gardent leur rôle (saut, menus, pêche...).
local function handler(direction: string)
	return function(_, state: Enum.UserInputState)
		local pressed = state == Enum.UserInputState.Begin
		if state == Enum.UserInputState.End or state == Enum.UserInputState.Cancel then
			if direction == "up" then
				up = false
			else
				down = false
			end
			return Enum.ContextActionResult.Pass
		end
		if not Swim.swimming then
			return Enum.ContextActionResult.Pass
		end
		if direction == "up" then
			up = pressed
			-- à la surface, Espace / A garde son effet normal (sortir de l'eau)
			return if underwater() then Enum.ContextActionResult.Sink else Enum.ContextActionResult.Pass
		end
		down = pressed
		return Enum.ContextActionResult.Sink
	end
end

local PRIORITY = Enum.ContextActionPriority.High.Value
ContextActionService:BindActionAtPriority("SwimUp", handler("up"), false, PRIORITY, Enum.KeyCode.Space, Enum.KeyCode.ButtonA)
ContextActionService:BindActionAtPriority("SwimDown", handler("down"), false, PRIORITY,
	Enum.KeyCode.LeftControl, Enum.KeyCode.RightControl, Enum.KeyCode.C, Enum.KeyCode.ButtonB, Enum.KeyCode.ButtonR2)

-- Boutons tactiles, au-dessus du bouton de saut
local function touchButton(text: string, y: number, onHold: (boolean) -> ())
	local button = UI.make("TextButton", {
		AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -24, 1, y), Size = UDim2.fromOffset(88, 88),
		BackgroundColor3 = UI.Dark, BackgroundTransparency = 0.15, Text = text, TextSize = 44, AutoButtonColor = false, Visible = false,
	}, UI.gui)
	button:FindFirstChildOfClass("UICorner").CornerRadius = UDim.new(1, 0)
	UI.make("UIStroke", { Color = UI.Stroke, Thickness = 3, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, button)
	button.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
			onHold(true)
		end
	end)
	button.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
			onHold(false)
		end
	end)
	return button
end
local upButton = touchButton("⬆️", -300, function(held)
	up = held
end)
local downButton = touchButton("⬇️", -200, function(held)
	down = held
end)

---------------------------------------------------------------- Mouvement vertical

RunService.Heartbeat:Connect(function()
	local lv = lift
	if not lv or not root or not root.Parent then
		return
	end
	local deep = underwater()
	if Swim.swimming and (deep or down) then
		-- monter près de la surface : on rend la main à la nage normale pour pouvoir sortir de l'eau
		if up and root.Position.Y > SEA - SURFACE - 1 then
			lv.Enabled = false
		else
			lv.LineVelocity = (if up then SPEED else 0) - (if down then SPEED else 0)
			lv.Enabled = true
		end
	else
		lv.Enabled = false
	end
	local touch = UserInputService.TouchEnabled and Swim.swimming
	upButton.Visible = touch
	downButton.Visible = touch
	if not Swim.swimming then
		up, down = false, false
	end
end)

---------------------------------------------------------------- Ambiance sous l'eau

local tint = Instance.new("ColorCorrectionEffect")
tint.Name = "UnderwaterTint"
tint.TintColor = Color3.fromRGB(170, 225, 255)
tint.Saturation = 0.15
tint.Contrast = 0.05
tint.Brightness = 0.04
tint.Enabled = false
tint.Parent = Lighting
local blur = Instance.new("BlurEffect")
blur.Name = "UnderwaterBlur"
blur.Size = 0
blur.Parent = Lighting

local function waterAt(position: Vector3): boolean
	if position.Y > SEA then
		return false
	end
	local region = Region3.new(position - Vector3.new(1, 1, 1), position + Vector3.new(1, 1, 1)):ExpandToGrid(4)
	local materials = workspace.Terrain:ReadVoxels(region, 4)
	for _, plane in materials do
		for _, row in plane do
			for _, material in row do
				if material == Enum.Material.Water then
					return true
				end
			end
		end
	end
	return false
end

local wasUnder = false
local hintShown = false
local savedReverb = SoundService.AmbientReverb

local function controlsText(): string
	local last = UserInputService:GetLastInputType()
	if last == Enum.UserInputType.Touch then
		return "🏊 Sous l'eau : ⬆️ pour monter, ⬇️ pour descendre"
	elseif last.Name:match("^Gamepad") then
		return "🏊 Sous l'eau : A pour monter, B ou R2 pour descendre"
	end
	return "🏊 Sous l'eau : Espace pour monter, Ctrl ou C pour descendre"
end

task.spawn(function()
	while true do
		local camera = workspace.CurrentCamera
		local under = camera ~= nil and waterAt(camera.CFrame.Position)
		if under ~= wasUnder then
			wasUnder = under
			tint.Enabled = true
			TweenService:Create(blur, TweenInfo.new(0.4), { Size = if under then 3 else 0 }):Play()
			TweenService:Create(tint, TweenInfo.new(0.4), {
				TintColor = if under then Color3.fromRGB(170, 225, 255) else Color3.new(1, 1, 1),
				Saturation = if under then 0.15 else 0,
				Contrast = if under then 0.05 else 0,
				Brightness = if under then 0.04 else 0,
			}):Play()
			if under then
				savedReverb = SoundService.AmbientReverb
				SoundService.AmbientReverb = Enum.ReverbType.UnderWater
			else
				SoundService.AmbientReverb = savedReverb
			end
		end
		if bubbles then
			bubbles.Enabled = underwater()
		end
		if underwater() and not hintShown then
			hintShown = true
			UI.toast(controlsText(), "info")
		end
		task.wait(0.15)
	end
end)

return Swim
