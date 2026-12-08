-- Faisceau de guidage (quêtes, tutoriel) : chevrons qui défilent du joueur vers la cible, du jaune au cyan,
-- légèrement courbé. À l'arrivée : anneau lumineux qui pulse au sol et « ! » flottant. Le faisceau s'efface
-- en fondu quand le joueur est à moins de 10 studs de la cible.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Guide = {}

-- assets/ui/beam_chevron.png : chevron blanc pointant vers le bas de l'image, qui suit la longueur du faisceau
-- (vers la cible). Blanc : c'est le faisceau qui le teinte.
local CHEVRONS = "rbxassetid://125957513708547"
local FADE_DISTANCE = 10
local YELLOW = Color3.fromRGB(255, 205, 50)
local CYAN = Color3.fromRGB(40, 200, 255)

local player = Players.LocalPlayer

local anchor = Instance.new("Part")
anchor.Name = "GuideTarget"
anchor.Anchored, anchor.CanCollide, anchor.CanQuery, anchor.CanTouch = true, false, false, false
anchor.Transparency = 1
anchor.Size = Vector3.new(1, 1, 1)
anchor.Parent = workspace

local targetAttachment = Instance.new("Attachment")
targetAttachment.Position = Vector3.new(0, 3, 0)
targetAttachment.Axis = Vector3.new(0, 1, 0) -- courbe vers le haut
targetAttachment.Parent = anchor

local beam = Instance.new("Beam")
beam.Attachment1 = targetAttachment
beam.Texture = CHEVRONS
beam.TextureMode = Enum.TextureMode.Static
beam.TextureLength = 3
beam.TextureSpeed = 1.2
beam.Color = ColorSequence.new(YELLOW, CYAN)
beam.LightEmission = 0.2
beam.LightInfluence = 0
beam.Width0, beam.Width1 = 2.2, 2.2
beam.CurveSize0, beam.CurveSize1 = 6, -6
beam.FaceCamera = true
beam.Segments = 30
beam.Enabled = false
beam.Parent = anchor

-- Transparence le long du faisceau : presque invisible au départ (le joueur reste visible), net vers la cible.
-- fade = 1 efface tout.
local function setFade(fade: number)
	local function t(value: number): number
		return value + (1 - value) * fade
	end
	beam.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.08, t(0.85)),
		NumberSequenceKeypoint.new(0.3, t(0.25)),
		NumberSequenceKeypoint.new(1, t(0.1)),
	})
end
setFade(0)

-- Anneau au sol qui pulse.
local ring = Instance.new("CylinderHandleAdornment")
ring.Adornee = anchor
ring.Color3 = CYAN
ring.Height = 0.15
ring.Radius = 3.5
ring.InnerRadius = 2.8
ring.CFrame = CFrame.Angles(math.rad(90), 0, 0)
ring.Transparency = 0.25
ring.Visible = false
ring.Parent = anchor
local pulse = TweenInfo.new(0.9, Enum.EasingStyle.Sine, Enum.EasingDirection.Out, -1)
TweenService:Create(ring, pulse, { Radius = 5.5, InnerRadius = 4.9, Transparency = 0.9 }):Play()

-- « ! » flottant au-dessus de la cible.
local bang = Instance.new("BillboardGui")
bang.Size = UDim2.fromOffset(60, 70)
bang.StudsOffset = Vector3.new(0, 7, 0)
bang.AlwaysOnTop = false -- comme les autres panneaux du jeu (AlwaysOnTop ne s'affiche pas en test Studio)
bang.LightInfluence = 0
bang.MaxDistance = 250
bang.Enabled = false
bang.Parent = anchor
local bangText = Instance.new("TextLabel")
bangText.Size = UDim2.fromScale(1, 1)
bangText.BackgroundTransparency = 1
bangText.Font = Enum.Font.FredokaOne
bangText.TextScaled = true
bangText.Text = "!"
bangText.TextColor3 = YELLOW
bangText.Parent = bang
local bangStroke = Instance.new("UIStroke")
bangStroke.Color = Color3.fromRGB(7, 26, 46)
bangStroke.Thickness = 4
bangStroke.Parent = bangText
TweenService:Create(bang, TweenInfo.new(0.7, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), {
	StudsOffset = Vector3.new(0, 8.2, 0),
}):Play()

local function onCharacter(character: Model)
	local root = character:WaitForChild("HumanoidRootPart")
	local attachment = Instance.new("Attachment")
	attachment.Name = "GuideAttachment"
	attachment.Axis = Vector3.new(0, 1, 0)
	attachment.Parent = root
	beam.Attachment0 = attachment
end
player.CharacterAdded:Connect(onCharacter)
if player.Character then
	task.spawn(onCharacter, player.Character)
end

-- Point au sol sous une position (part de juste au-dessus : pas sur un toit).
local function ground(position: Vector3): Vector3
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { anchor, player.Character }
	local hit = workspace:Raycast(position + Vector3.new(0, 4, 0), Vector3.new(0, -60, 0), params)
	return if hit then hit.Position else position
end

local active = false
local fade = 0

-- Montre le chemin vers position ; nil enlève le guidage.
function Guide.point(position: Vector3?)
	active = position ~= nil
	if position then
		anchor.Position = ground(position)
	end
	beam.Enabled = active
	ring.Visible = active
	bang.Enabled = active
end

RunService.RenderStepped:Connect(function(dt)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not active or not root then
		return
	end
	local offset = root.Position - anchor.Position
	local near = Vector3.new(offset.X, 0, offset.Z).Magnitude < FADE_DISTANCE
	local goal = if near then 1 else 0
	if fade ~= goal then
		fade = math.clamp(fade + (if near then dt else -dt) * 3, 0, 1)
		setFade(fade)
	end
end)

return Guide
