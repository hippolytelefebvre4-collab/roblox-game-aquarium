-- Fenêtre des codes (bouteille à la mer, Place du Phare).

local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)
local FX = require(script.Parent.FX)
local UI = require(script.Parent.UI)

local window = UI.window("Bouteille à la mer", UDim2.fromOffset(420, 220))
local box = UI.make("TextBox", {
	Position = UDim2.fromOffset(20, 70), Size = UDim2.new(1, -40, 0, 50), BackgroundColor3 = UI.Panel,
	Font = UI.Font, TextColor3 = UI.White, TextSize = 22, PlaceholderText = "Tape un code", Text = "",
	ClearTextOnFocus = false,
}, window)
UI.button({
	AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -16), Size = UDim2.fromOffset(200, 52),
	BackgroundColor3 = UI.Green, TextSize = 22, Text = "Valider",
}, window, function()
	local response = Net.request("RedeemCode", box.Text)
	if UI.feedback(response) then
		box.Text = ""
		FX.sound("reward")
		UI.toast("🍾 Code accepté : " .. response.text .. " !", "reward")
	end
end)

ProximityPromptService.PromptTriggered:Connect(function(prompt)
	if prompt.Name == "CodesPrompt" then
		UI.open(window)
	end
end)

return {}
