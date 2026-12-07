-- Bureau de Renaissance : explique ce qu'on perd et ce qu'on garde, puis confirme.

local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Economy = require(Shared.Config.Economy)
local Net = require(Shared.Net)
local FX = require(script.Parent.FX)
local Hud = require(script.Parent.Hud)
local State = require(script.Parent.State)
local UI = require(script.Parent.UI)

local window = UI.window("Renaissance", UDim2.fromOffset(520, 340))
local text = UI.make("TextLabel", {
	Position = UDim2.fromOffset(20, 50), Size = UDim2.new(1, -40, 0, 200), BackgroundTransparency = 1, TextWrapped = true,
	TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, TextSize = 17,
}, window)
local button = UI.button({
	AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -16), Size = UDim2.fromOffset(240, 50), TextSize = 20,
	Text = "Renaître 🌟",
}, window, function()
	local response = Net.request("Rebirth")
	if UI.feedback(response, response.ok and ("Renaissance n° " .. response.rebirths .. " ! Revenu +" .. Economy.RebirthIncomeBonus * 100 .. " % pour toujours.")) then
		FX.sound("reward")
		FX.confetti(120)
		UI.close(window)
	end
end)

State.watch(function()
	local data = State.data
	local need = Economy.RebirthCost * (data.Rebirths + 1)
	text.Text = string.format(
		"Renaissances : %d (revenu ×%.2f)\n\nTu perds : tes pièces et tes améliorations d'aquarium.\nTu gardes : tes poissons, ton index, tes décorations et tes perles.\nTu gagnes : +%d %% de revenu pour toujours.\n\nPièces gagnées au total : %s / %s",
		data.Rebirths, 1 + Economy.RebirthIncomeBonus * data.Rebirths, Economy.RebirthIncomeBonus * 100,
		Hud.thousands(data.TotalCoinsEarned), Hud.thousands(need))
	button.BackgroundColor3 = if data.TotalCoinsEarned >= need then UI.Green else UI.Grey
end)

ProximityPromptService.PromptTriggered:Connect(function(prompt)
	if prompt.Name == "RebirthPrompt" then
		UI.open(window)
	end
end)

return {}
