-- Roue du Phare côté client : la roue tourne et ralentit jusqu'à la case choisie par le serveur,
-- avec un cliquetis à chaque case et des confettis. Probabilités affichées à côté.

local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage.Shared
local Wheel = require(Shared.Config.Wheel)
local Net = require(Shared.Net)
local Rewards = require(Shared.Rewards)
local Util = require(Shared.Util)
local FX = require(script.Parent.FX)
local State = require(script.Parent.State)
local UI = require(script.Parent.UI)

local SEGMENTS = #Wheel.Segments
local STEP = 360 / SEGMENTS

local window = UI.window("Roue du Phare", UDim2.fromOffset(640, 440))

local wheel = UI.make("Frame", {
	Position = UDim2.fromOffset(24, 70), Size = UDim2.fromOffset(340, 340), BackgroundColor3 = Color3.fromRGB(240, 200, 90),
}, window)
wheel:FindFirstChildOfClass("UICorner").CornerRadius = UDim.new(0.5, 0)
for index, segment in Wheel.Segments do
	local angle = math.rad((index - 1) * STEP)
	UI.make("TextLabel", {
		AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(110, 30),
		Position = UDim2.fromScale(0.5 + 0.33 * math.sin(angle), 0.5 - 0.33 * math.cos(angle)),
		Rotation = (index - 1) * STEP, BackgroundColor3 = segment.color, BackgroundTransparency = 0,
		TextColor3 = Color3.fromRGB(30, 30, 40), TextSize = 13, TextWrapped = true,
		Text = Rewards.describe(segment.reward),
	}, wheel)
end
UI.make("Frame", {
	AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(40, 40),
	BackgroundColor3 = UI.Dark,
}, wheel):FindFirstChildOfClass("UICorner").CornerRadius = UDim.new(0.5, 0)
-- Flèche en haut
UI.make("TextLabel", {
	AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromOffset(194, 76), Size = UDim2.fromOffset(40, 40),
	BackgroundTransparency = 1, TextSize = 36, Text = "▼", TextColor3 = UI.Coral, ZIndex = 3,
}, window)

-- Probabilités
local total = 0
for _, segment in Wheel.Segments do
	total += segment.weight
end
local lines = {}
for _, segment in Wheel.Segments do
	table.insert(lines, string.format("%s : %s %%", Rewards.describe(segment.reward), string.format("%.3g", segment.weight / total * 100)))
end
UI.make("TextLabel", {
	Position = UDim2.fromOffset(384, 60), Size = UDim2.fromOffset(240, 250), BackgroundTransparency = 1,
	TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, TextSize = 14, TextWrapped = true,
	TextColor3 = Color3.fromRGB(200, 225, 245), Text = "Chances :\n" .. table.concat(lines, "\n"),
}, window)

local spinning = false
local spinButton = UI.button({
	Position = UDim2.fromOffset(384, 320), Size = UDim2.fromOffset(230, 56), BackgroundColor3 = UI.Green, TextSize = 22,
}, window, function()
	if spinning then
		return
	end
	local response = Net.request("SpinWheel")
	if not UI.feedback(response) then
		return
	end
	spinning = true
	-- tourne au moins 5 fois puis s'arrête avec la case gagnante sous la flèche
	local current = wheel.Rotation
	local target = current - current % 360 + 360 * 6 - (response.index - 1) * STEP
	local lastStep = math.floor(current / STEP)
	local ticking = RunService.RenderStepped:Connect(function()
		local step = math.floor((wheel.Rotation + STEP / 2) / STEP)
		if step ~= lastStep then
			lastStep = step
			FX.sound("click", 0.3)
		end
	end)
	local tween = TweenService:Create(wheel, TweenInfo.new(4.5, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { Rotation = target })
	tween:Play()
	tween.Completed:Wait()
	ticking:Disconnect()
	spinning = false
	FX.sound("reward")
	FX.confetti()
	UI.toast("🎡 Tu gagnes : " .. response.text .. " !", "reward")
end)

local function refresh()
	if not State.data then
		return
	end
	local free = State.data.Daily.WheelFreeDay ~= Util.day(State.now())
	local extra = State.data.Daily.ExtraSpins
	spinButton.Text = if free then "Tour gratuit !" elseif extra > 0 then "Tourner (" .. extra .. ")" else "Reviens demain"
	spinButton.BackgroundColor3 = if free or extra > 0 then UI.Green else UI.Grey
end
State.watch(refresh)

ProximityPromptService.PromptTriggered:Connect(function(prompt)
	if prompt.Name == "WheelPrompt" then
		refresh()
		UI.open(window)
	end
end)

return {}
