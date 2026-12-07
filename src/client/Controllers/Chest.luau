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

-- Collecte : gros chiffre qui monte puis disparaît.
local popup = UI.make("TextLabel", {
	AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.42), Size = UDim2.fromOffset(400, 70),
	BackgroundTransparency = 1, TextSize = 48, TextColor3 = Color3.fromRGB(255, 220, 90), TextStrokeTransparency = 0.2,
	Visible = false, ZIndex = 25,
}, UI.gui)

Net.on("Collected", function(amount)
	FX.coins(math.ceil(math.log10(math.max(10, amount))) * 3) -- plus de pièces pour les grosses collectes
	popup.Text = "+" .. Hud.thousands(amount) .. " 🪙"
	popup.Position = UDim2.fromScale(0.5, 0.42)
	popup.TextTransparency = 0
	popup.Visible = true
	TweenService:Create(popup, TweenInfo.new(1.2, Enum.EasingStyle.Quad), {
		Position = UDim2.new(0.5, 0, 0, 80), TextTransparency = 1,
	}):Play()
end)

return {}
