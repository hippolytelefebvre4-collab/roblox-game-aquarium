-- Coffre collecteur côté client : prompt « Collecter » sur SON coffre uniquement, et effet de collecte.

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Net = require(ReplicatedStorage.Shared.Net)
local FX = require(script.Parent.FX)
local Hud = require(script.Parent.Hud)
local UI = require(script.Parent.UI)

local player = Players.LocalPlayer
local plotStates = ReplicatedStorage:WaitForChild("Plots")

ProximityPromptService.PromptTriggered:Connect(function(prompt)
	if prompt.Name == "ChestPrompt" then
		local response = Net.request("CollectChest")
		if not response.ok then
			UI.feedback(response)
		end
	end
end)

-- Seul le coffre de ma parcelle affiche le prompt (les parcelles arrivent par streaming : on revérifie).
task.spawn(function()
	while true do
		local plots = workspace:FindFirstChild("Plots")
		if plots then
			for _, state in plotStates:GetChildren() do
				local model = plots:FindFirstChild("Plot" .. state.Name)
				local chest = model and model:FindFirstChild("Chest")
				local prompt = chest and chest:FindFirstChild("ChestPrompt")
				if prompt then
					prompt.Enabled = state:GetAttribute("OwnerUserId") == player.UserId
				end
			end
		end
		task.wait(1)
	end
end)

-- Revenus qui tombent : toutes les 3 s, « +X 💰 » doré s'élève au-dessus de MON coffre (si je suis à moins de 70 studs).
-- Lu dans l'attribut ChestCoins publié par le serveur : rien de nouveau côté serveur ni dans la sauvegarde.
local function floatAbove(part: BasePart, text: string)
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(150, 40)
	gui.StudsOffsetWorldSpace = Vector3.new(0, 6, 0) -- au-dessus de l'étiquette « 💰 » du coffre
	gui.MaxDistance = 70
	gui.LightInfluence = 0
	gui.Adornee = part
	local label = UI.make("TextLabel", {
		Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, TextSize = 28, Text = text, TextColor3 = UI.Gold,
	}, gui)
	gui.Parent = part
	local rise = TweenInfo.new(1.6, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(gui, rise, { StudsOffsetWorldSpace = Vector3.new(0, 10, 0) }):Play()
	TweenService:Create(label, TweenInfo.new(0.6, Enum.EasingStyle.Linear, Enum.EasingDirection.In, 0, false, 1),
		{ TextTransparency = 1 }):Play()
	local stroke = label:FindFirstChildOfClass("UIStroke")
	if stroke then
		TweenService:Create(stroke, TweenInfo.new(0.6, Enum.EasingStyle.Linear, Enum.EasingDirection.In, 0, false, 1),
			{ Transparency = 1 }):Play()
	end
	task.delay(1.7, gui.Destroy, gui)
end

task.spawn(function()
	local last, pending = nil, 0
	while true do
		task.wait(3)
		for _, state in plotStates:GetChildren() do
			if state:GetAttribute("OwnerUserId") == player.UserId then
				local coins = state:GetAttribute("ChestCoins") or 0
				if last and coins > last then
					pending += coins - last
				end
				last = coins -- une collecte fait baisser le coffre : on repart de là
				local plots = workspace:FindFirstChild("Plots")
				local model = plots and plots:FindFirstChild("Plot" .. state.Name)
				local chest = model and model:FindFirstChild("Chest")
				local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
				local near = chest and root and (root.Position - chest.Position).Magnitude < 70
				if not near then
					pending = 0 -- loin du coffre : pas de gros chiffre cumulé au retour
				elseif pending >= 1 then
					floatAbove(chest, "+" .. Hud.thousands(pending) .. " 💰")
					pending = 0
				end
			end
		end
	end
end)

-- Collecte : gros chiffre qui monte puis disparaît.
local popup = UI.make("TextLabel", {
	AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.42), Size = UDim2.fromOffset(400, 70),
	BackgroundTransparency = 1, TextSize = 48, TextColor3 = Color3.fromRGB(255, 220, 90), TextStrokeTransparency = 0.2,
	Visible = false, ZIndex = 25,
}, UI.gui)

Net.on("Collected", function(amount)
	FX.coins(math.ceil(math.log10(math.max(10, amount))) * 3) -- plus de pièces pour les grosses collectes
	popup.Text = "+" .. Hud.thousands(amount) .. " 💰"
	popup.Position = UDim2.fromScale(0.5, 0.42)
	popup.TextTransparency = 0
	popup.Visible = true
	TweenService:Create(popup, TweenInfo.new(1.2, Enum.EasingStyle.Quad), {
		Position = UDim2.new(0.5, 0, 0, 80), TextTransparency = 1,
	}):Play()
end)

return {}
