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
beam.LightEmission = 0.5
beam.LightInfluence = 0
beam.Width0, beam.Width1 = 2.2, 2.2
beam.CurveSize0, beam.CurveSize1 = 6, -6
beam.FaceCamera = true
beam.Segments = 30
beam.Enabled = false
beam.Parent = anchor

-- Transparence le long du faisceau : déjà bien visible aux pieds du joueur (on voit tout de suite par où partir),
-- de plus en plus net vers la cible. fade = 1 efface tout.
local function setFade(fade: number)
	local function t(value: number): number
		return value + (1 - value) * fade
	end
	beam.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, t(0.45)),
		NumberSequenceKeypoint.new(0.03, t(0.2)),
		NumberSequenceKeypoint.new(1, t(0.05)),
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

-- Flèche en bord d'écran quand la cible est hors champ : un rond (distance) et une pointe qui tourne vers la cible.
-- ScreenGui à part, sans UIScale ni marge du haut : ses coordonnées sont celles de WorldToViewportPoint.
local arrowGui = Instance.new("ScreenGui")
arrowGui.Name = "GuideArrow"
arrowGui.IgnoreGuiInset = true
arrowGui.ResetOnSpawn = false
arrowGui.DisplayOrder = -1 -- sous le HUD
arrowGui.Parent = player:WaitForChild("PlayerGui")

local arrow = Instance.new("Frame")
arrow.AnchorPoint = Vector2.new(0.5, 0.5)
arrow.Size = UDim2.fromOffset(52, 52)
arrow.BackgroundTransparency = 1
arrow.Visible = false
arrow.Parent = arrowGui
local arrowScale = Instance.new("UIScale")
arrowScale.Parent = arrow

local pointerHolder = Instance.new("Frame") -- tourne : la pointe est en haut quand Rotation = 0
pointerHolder.Size = UDim2.fromScale(1, 1)
pointerHolder.BackgroundTransparency = 1
pointerHolder.Parent = arrow
local pointer = Instance.new("Frame")
pointer.AnchorPoint = Vector2.new(0.5, 0.5)
pointer.Position = UDim2.new(0.5, 0, 0, 0)
pointer.Size = UDim2.fromOffset(26, 26)
pointer.Rotation = 45
pointer.BackgroundColor3 = YELLOW
pointer.BorderSizePixel = 0
pointer.Parent = pointerHolder
local pointerStroke = Instance.new("UIStroke")
pointerStroke.Color = Color3.fromRGB(7, 26, 46)
pointerStroke.Thickness = 3
pointerStroke.Parent = pointer

local disc = Instance.new("TextLabel")
disc.Size = UDim2.fromScale(1, 1)
disc.BackgroundColor3 = Color3.fromRGB(26, 76, 126)
disc.Font = Enum.Font.FredokaOne
disc.TextColor3 = YELLOW
disc.TextSize = 15
disc.ZIndex = 2
disc.Parent = arrow
local discCorner = Instance.new("UICorner")
discCorner.CornerRadius = UDim.new(0.5, 0)
discCorner.Parent = disc
local discStroke = Instance.new("UIStroke")
discStroke.Color = CYAN
discStroke.Thickness = 3
discStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
discStroke.Parent = disc
TweenService:Create(arrowScale, TweenInfo.new(0.6, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), {
	Scale = 1.12,
}):Play()

-- Place la flèche au bord de l'écran, dans la direction de la cible (zone sûre : ni monnaies en haut,
-- ni barre de boutons en bas). Cachée quand la cible est dans le champ.
local function updateArrow(distance: number)
	local camera = workspace.CurrentCamera
	local view = camera.ViewportSize
	local point, onScreen = camera:WorldToViewportPoint(anchor.Position + Vector3.new(0, 3, 0))
	if onScreen and point.Z > 0 or distance < FADE_DISTANCE * 2 then
		arrow.Visible = false
		return
	end
	local k = math.clamp(math.min(view.X / 1280, view.Y / 720), 0.5, 1) -- même échelle que le HUD
	local left, right = 40 * k, view.X - 40 * k
	local top, bottom = 160 * k, view.Y - 150 * k
	local center = Vector2.new((left + right) / 2, (top + bottom) / 2)
	local dir = Vector2.new(point.X, point.Y) - center
	if point.Z < 0 then
		dir = -dir -- derrière la caméra : la projection est inversée
	end
	if dir.Magnitude < 1 then
		dir = Vector2.new(0, 1)
	end
	local sx = if dir.X ~= 0 then ((if dir.X > 0 then right else left) - center.X) / dir.X else math.huge
	local sy = if dir.Y ~= 0 then ((if dir.Y > 0 then bottom else top) - center.Y) / dir.Y else math.huge
	local edge = center + dir * math.min(sx, sy)
	arrow.Position = UDim2.fromOffset(edge.X, edge.Y)
	arrow.Size = UDim2.fromOffset(52 * k, 52 * k)
	pointer.Size = UDim2.fromOffset(26 * k, 26 * k)
	disc.TextSize = math.floor(15 * k + 0.5)
	pointerHolder.Rotation = math.deg(math.atan2(dir.X, -dir.Y))
	disc.Text = if distance >= 1000 then (string.gsub(string.format("%.1f km", distance / 1000), "%.", ","))
		else tostring(math.floor(distance)) .. " m"
	arrow.Visible = true
end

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

-- Deux sources de cible : la quête (Guide.point) et une cible prioritaire temporaire (Guide.override, par
-- exemple le coffre le plus proche pendant une plongée). La cible prioritaire gagne tant qu'elle existe.
local questTarget: Vector3? = nil
local overrideTarget: Vector3? = nil
local show

-- Montre le chemin vers position ; nil enlève le guidage.
function Guide.point(position: Vector3?)
	questTarget = position
	show(overrideTarget or questTarget)
end

function Guide.override(position: Vector3?)
	overrideTarget = position
	show(overrideTarget or questTarget)
end

function show(position: Vector3?)
	active = position ~= nil
	if position then
		anchor.Position = ground(position)
	end
	beam.Enabled = active
	ring.Visible = active
	bang.Enabled = active
	if not active then
		arrow.Visible = false
	end
end

-- Distance (à plat) du joueur à la cible ; nil sans guidage.
function Guide.distance(): number?
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not active or not root then
		return nil
	end
	local offset = root.Position - anchor.Position
	return Vector3.new(offset.X, 0, offset.Z).Magnitude
end

RunService.RenderStepped:Connect(function(dt)
	local distance = Guide.distance()
	if not distance then
		arrow.Visible = false
		return
	end
	updateArrow(distance)
	local near = distance < FADE_DISTANCE
	local goal = if near then 1 else 0
	if fade ~= goal then
		fade = math.clamp(fade + (if near then dt else -dt) * 3, 0, 1)
		setFade(fade)
	end
end)

return Guide
