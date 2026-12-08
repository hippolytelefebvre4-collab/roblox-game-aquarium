-- Pêche côté client : lancer (maintenir puis relâcher), bouchon, touche, mini-jeu de la barre.
-- Le client ne connaît jamais le résultat avant la fin : le serveur le donne après le mini-jeu.

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage.Shared
local Fishing = require(Shared.Config.Fishing)
local MapConfig = require(Shared.Config.Map)
local Net = require(Shared.Net)
local FX = require(script.Parent.FX)
local Hud = require(script.Parent.Hud)
local State = require(script.Parent.State)
local UI = require(script.Parent.UI)

local player = Players.LocalPlayer
local mode = "idle" -- idle | charging | waiting | bite | game
local holding = false
local session = nil -- réponse du serveur au lancer
local bobber: Part? = nil

---------------------------------------------------------------- Interface

local powerBar = UI.make("Frame", {
	AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -170), Size = UDim2.fromOffset(260, 22),
	BackgroundColor3 = UI.Dark, Visible = false,
}, UI.gui)
local powerFill = UI.make("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = Color3.fromRGB(255, 200, 80) }, powerBar)

local hint = UI.make("TextLabel", {
	AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -200), Size = UDim2.fromOffset(560, 60),
	BackgroundTransparency = 1, TextSize = 24, TextStrokeTransparency = 0.3, TextWrapped = true, Visible = false,
	TextYAlignment = Enum.TextYAlignment.Bottom,
}, UI.gui)

local game_ = UI.make("Frame", {
	AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -160), Size = UDim2.fromOffset(440, 70),
	BackgroundColor3 = UI.Dark, BackgroundTransparency = 0.1, Visible = false,
}, UI.gui)
local track = UI.make("Frame", {
	Position = UDim2.fromOffset(10, 10), Size = UDim2.new(1, -20, 0, 28), BackgroundColor3 = Color3.fromRGB(40, 90, 140),
}, game_)
local zone = UI.make("Frame", { Size = UDim2.fromScale(0.3, 1), BackgroundColor3 = Color3.fromRGB(90, 210, 120) }, track)
local cursor = UI.make("Frame", {
	AnchorPoint = Vector2.new(0.5, 0), Size = UDim2.new(0, 6, 1, 0), BackgroundColor3 = UI.White, ZIndex = 2,
}, track)
local progressBack = UI.make("Frame", {
	Position = UDim2.fromOffset(10, 46), Size = UDim2.new(1, -20, 0, 14), BackgroundColor3 = Color3.fromRGB(40, 60, 80),
}, game_)
local progressFill = UI.make("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = Color3.fromRGB(255, 220, 90) }, progressBack)

local function say(text: string?)
	hint.Visible = text ~= nil
	hint.Text = text or ""
end

-- Commandes selon l'appareil : clic (PC), bouton 🎣 à l'écran (tactile), R2 (manette). Le texte d'aide suit
-- le dernier appareil utilisé.
local function device(): string
	local last = UserInputService:GetLastInputType()
	if last == Enum.UserInputType.Touch then
		return "touch"
	elseif last.Name:match("^Gamepad") then
		return "gamepad"
	end
	return if UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled then "touch" else "mouse"
end
local HOLD = { mouse = "le clic", touch = "le bouton 🎣", gamepad = "R2" }
local PRESS = { mouse = "Clique", touch = "Touche 🎣", gamepad = "Appuie sur R2" }

-- Bouton tactile : au-dessus du bouton de saut, visible quand la canne est en main sur un écran tactile.
local touchButton = UI.make("TextButton", {
	AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -24, 1, -200), Size = UDim2.fromOffset(96, 96),
	BackgroundColor3 = UI.Dark, BackgroundTransparency = 0.15, Text = "🎣", TextSize = 46, AutoButtonColor = false, Visible = false,
}, UI.gui)
touchButton:FindFirstChildOfClass("UICorner").CornerRadius = UDim.new(1, 0)
UI.make("UIStroke", { Color = UI.Stroke, Thickness = 3, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, touchButton)
UI.make("TextLabel", {
	Position = UDim2.new(0, 0, 1, -2), Size = UDim2.new(1, 0, 0, 22), BackgroundTransparency = 1, TextSize = 16, Text = "Pêcher",
	TextStrokeTransparency = 0.3,
}, touchButton)

-- Consigne au-dessus de la barre du mini-jeu (en dessous, elle passerait sous les boutons du bas)
local gameHint = UI.make("TextLabel", {
	AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 0, -6), Size = UDim2.new(1, 40, 0, 24), BackgroundTransparency = 1,
	TextSize = 18, TextStrokeTransparency = 0.3, TextWrapped = true,
}, game_)

---------------------------------------------------------------- Déroulé

local function equippedRod(): Tool?
	local character = player.Character
	local tool = character and character:FindFirstChildOfClass("Tool")
	return if tool and tool.Name == "FishingRod" then tool else nil
end

-- Pendant un lancer, le fil et le flotteur qui pendent de la canne sont cachés : un fil (Beam) part du bout
-- de la canne (attachement RodTip) jusqu'au bouchon sur l'eau.
local function showHangingLine(visible: boolean)
	local rod = equippedRod()
	for _, name in { "Line", "Float" } do
		local part = rod and rod:FindFirstChild(name)
		if part then
			part.LocalTransparencyModifier = if visible then 0 else 1
		end
	end
end

local function attachLine(target: BasePart)
	local rod = equippedRod()
	local tip = rod and rod:FindFirstChild("Handle") and rod.Handle:FindFirstChild("RodTip")
	if not tip then
		return
	end
	local a1 = Instance.new("Attachment")
	a1.Parent = target
	local line = Instance.new("Beam")
	line.Attachment0 = tip
	line.Attachment1 = a1
	line.Width0, line.Width1 = 0.05, 0.05
	line.Color = ColorSequence.new(Color3.fromRGB(240, 240, 240))
	line.Transparency = NumberSequence.new(0.15)
	line.CurveSize0 = -2 -- léger ventre du fil
	line.FaceCamera = true
	line.Segments = 12
	line.Parent = target
	showHangingLine(false)
end

local function clearBobber()
	if bobber then
		bobber:Destroy()
		bobber = nil
	end
	showHangingLine(true)
end

local function finish(success: boolean)
	local current = session
	mode, session = "idle", nil
	game_.Visible = false
	say(nil)
	clearBobber()
	if not current then
		return
	end
	local response = Net.request("Reel", current.token, success)
	if not response.ok then
		UI.feedback(response)
	elseif response.caught then
		UI.toast("🎣 Tu as pêché : " .. response.text .. " !", "reward")
		FX.sound("splash", 0.6)
		FX.vibrate(0.8, 0.25)
	else
		UI.toast("Le poisson s'est échappé…", "warning")
	end
end

local function playMinigame()
	mode = "game"
	say(nil)
	local settings = session
	local zoneWidth = settings.zone
	zone.Size = UDim2.fromScale(zoneWidth, 1)
	local zonePos, zoneTarget = 0.5 - zoneWidth / 2, math.random() * (1 - zoneWidth)
	local cursorPos, velocity, progress, elapsed = 0.5, 0, 0, 0
	gameHint.Text = "Maintiens " .. HOLD[device()] .. " : garde le curseur blanc dans le vert !"
	game_.Visible = true
	while mode == "game" and session == settings do
		local dt = RunService.RenderStepped:Wait()
		elapsed += dt
		-- la zone glisse vers une cible qui change au hasard
		if math.abs(zonePos - zoneTarget) < 0.01 then
			zoneTarget = math.random() * (1 - zoneWidth)
		end
		zonePos += math.clamp(zoneTarget - zonePos, -settings.speed * dt, settings.speed * dt)
		-- maintenir = le curseur monte vers la droite, relâcher = il retombe à gauche
		velocity = math.clamp(velocity + (if holding then 2.2 else -2.2) * dt, -0.9, 0.9)
		cursorPos = math.clamp(cursorPos + velocity * dt, 0, 1)
		if cursorPos <= 0 or cursorPos >= 1 then
			velocity = 0
		end
		local inside = cursorPos >= zonePos and cursorPos <= zonePos + zoneWidth
		progress = math.clamp(progress + (if inside then dt / settings.duration else -dt / (settings.duration * 2)), 0, 1)
		zone.Position = UDim2.fromScale(zonePos, 0)
		zone.BackgroundColor3 = if inside then Color3.fromRGB(90, 230, 130) else Color3.fromRGB(70, 160, 100)
		cursor.Position = UDim2.fromScale(cursorPos, 0)
		progressFill.Size = UDim2.fromScale(progress, 1)
		if progress >= 1 then
			finish(true)
			return
		elseif elapsed > settings.duration * Fishing.TimeoutFactor or not equippedRod() then
			finish(false)
			return
		end
	end
end

local function cast(power: number)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root then
		mode = "idle"
		return
	end
	mode = "waiting"
	local response = Net.request("Cast", power)
	if not response.ok then
		mode = "idle"
		UI.feedback(response)
		return
	end
	session = response
	local current = response
	-- bouchon placé devant le joueur, sur l'eau
	local target = root.Position + root.CFrame.LookVector * (8 + power * 30)
	bobber = Instance.new("Part")
	bobber.Name = "Bobber"
	bobber.Shape = Enum.PartType.Ball
	bobber.Size = Vector3.new(0.8, 0.8, 0.8)
	bobber.Color = Color3.fromRGB(230, 60, 60)
	bobber.Anchored = true
	bobber.CanCollide = false
	bobber.CanQuery = false
	bobber.Position = Vector3.new(target.X, MapConfig.SeaLevel + 0.2, target.Z)
	bobber.Parent = workspace
	attachLine(bobber)
	say("Patience…")
	task.wait(response.biteIn)
	if session ~= current or mode ~= "waiting" then
		return
	end
	-- touche : le bouchon plonge
	mode = "bite"
	say("❗ " .. PRESS[device()] .. " pour ferrer !")
	if bobber then
		TweenService:Create(bobber, TweenInfo.new(0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, 4, true),
			{ Position = bobber.Position - Vector3.new(0, 0.6, 0) }):Play()
	end
	task.delay(Fishing.ReactWindow, function()
		if session == current and mode == "bite" then
			finish(false)
		end
	end)
end

local function pressed()
	if not equippedRod() then
		return
	end
	if mode == "idle" then
		mode = "charging"
		powerBar.Visible = true
		local start = os.clock()
		while holding and mode == "charging" do
			-- la puissance va et vient : relâcher au bon moment
			local power = 1 - math.abs(((os.clock() - start) / 1.2) % 2 - 1)
			powerFill.Size = UDim2.fromScale(power, 1)
			RunService.RenderStepped:Wait()
		end
		powerBar.Visible = false
		if mode == "charging" then
			cast(powerFill.Size.X.Scale)
		end
	elseif mode == "bite" then
		task.spawn(playMinigame)
	end
end

-- Clic, toucher l'écran ou gâchette R2 de la manette. Pas en nageant (R2 sert alors à descendre).
local function isPress(input: InputObject): boolean
	return input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch
		or input.KeyCode == Enum.KeyCode.ButtonR2
end

local function swimming(): boolean
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	return humanoid ~= nil and humanoid:GetState() == Enum.HumanoidStateType.Swimming
end

local function press()
	if swimming() then
		return
	end
	holding = true
	task.spawn(pressed)
end

UserInputService.InputBegan:Connect(function(input, processed)
	if isPress(input) and (not processed or input.KeyCode == Enum.KeyCode.ButtonR2) then
		press()
	end
end)
UserInputService.InputEnded:Connect(function(input)
	if isPress(input) then
		holding = false
	end
end)
touchButton.InputBegan:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
		press()
	end
end)
touchButton.InputEnded:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
		holding = false
	end
end)

-- Près d'une bouée (ou du poste de pêche) ? Même règle que le serveur.
local function nearSpot(): boolean
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local pier = workspace:FindFirstChild("Map") and workspace.Map:FindFirstChild("Pier")
	if not root or not pier then
		return false
	end
	for _, child in pier:GetChildren() do
		if child.Name:match("^FishingSpot") and (child.Position - root.Position).Magnitude <= Fishing.SpotDistance then
			return true
		end
	end
	return false
end

-- Ranger la canne annule la pêche en cours. Canne en main et rien en cours : consigne selon l'endroit.
local nextHint = 0
RunService.Heartbeat:Connect(function()
	local rod = equippedRod()
	touchButton.Visible = UserInputService.TouchEnabled and (rod ~= nil or mode == "game") and not swimming()
	if mode ~= "idle" and mode ~= "game" and not rod then
		say(nil)
		powerBar.Visible = false
		if session then
			finish(false)
		else
			mode = "idle"
		end
	elseif mode == "idle" and os.clock() >= nextHint then
		nextHint = os.clock() + 0.4
		if not rod then
			if hint.Visible then
				say(nil)
			end
		elseif nearSpot() then
			say("🎣 Maintiens " .. HOLD[device()] .. " puis relâche pour lancer")
		else
			say("Approche-toi d'une bouée du Ponton des Pêcheurs pour lancer")
		end
	end
end)

-- Invite « Pêcher » du poste au bout du ponton : sort la canne et explique.
ProximityPromptService.PromptTriggered:Connect(function(prompt)
	if prompt.Name ~= "FishPrompt" then
		return
	end
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local tool = player.Backpack:FindFirstChild("FishingRod")
	if humanoid and tool then
		humanoid:EquipTool(tool)
	end
	UI.toast("🎣 Tourne-toi vers la mer, maintiens " .. HOLD[device()] .. " puis relâche !", "info")
end)

---------------------------------------------------------------- Boutique de Papy Ancre

local shopWindow = UI.window("Cannes de Papy Ancre", UDim2.fromOffset(520, 420))
local list = UI.make("ScrollingFrame", {
	Position = UDim2.fromOffset(12, 56), Size = UDim2.new(1, -24, 1, -68), BackgroundTransparency = 1,
	CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollBarThickness = 6,
}, shopWindow)
UI.make("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, list)

local rodButtons = {}
for _, rod in Fishing.Rods do
	local frame = UI.make("Frame", { Size = UDim2.new(1, -8, 0, 70), BackgroundColor3 = UI.Panel, LayoutOrder = rod.order }, list)
	UI.make("Frame", { Position = UDim2.fromOffset(12, 15), Size = UDim2.fromOffset(10, 40), BackgroundColor3 = rod.color }, frame)
	UI.make("TextLabel", {
		Position = UDim2.fromOffset(34, 6), Size = UDim2.new(1, -200, 0, 30), BackgroundTransparency = 1,
		TextXAlignment = Enum.TextXAlignment.Left, TextSize = 22, Text = rod.name,
	}, frame)
	UI.make("TextLabel", {
		Position = UDim2.fromOffset(34, 36), Size = UDim2.new(1, -200, 0, 24), BackgroundTransparency = 1,
		TextXAlignment = Enum.TextXAlignment.Left, TextSize = 15, TextColor3 = Color3.fromRGB(200, 225, 245),
		Text = string.format("Chance ×%.1f · zone du mini-jeu +%d %%", rod.luck, rod.ease * 100),
	}, frame)
	rodButtons[rod.id] = UI.button({
		AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0), Size = UDim2.fromOffset(150, 50),
		TextSize = 18,
	}, frame, function()
		UI.feedback(Net.request("BuyRod", rod.id), rod.name .. " équipée !")
	end)
end

State.watch(function()
	local current = Fishing.RodsById[State.data.Fishing.Rod] or Fishing.Rods[1]
	for id, button in rodButtons do
		local rod = Fishing.RodsById[id]
		if rod.order <= current.order then
			button.Text = if rod == current then "Équipée" else "Dépassée"
			button.BackgroundColor3 = UI.Grey
		elseif State.data.Level < rod.level then
			button.Text = "🔒 Niveau " .. rod.level
			button.BackgroundColor3 = UI.Grey
		else
			button.Text = Hud.thousands(rod.price) .. " 💰"
			button.BackgroundColor3 = if State.data.Coins >= rod.price then UI.Green else UI.Grey
		end
	end
end)

ProximityPromptService.PromptTriggered:Connect(function(prompt)
	if prompt.Name == "RodShopPrompt" then
		UI.open(shopWindow)
	end
end)

return {}
