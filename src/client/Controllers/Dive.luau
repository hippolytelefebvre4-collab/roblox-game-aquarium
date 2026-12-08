-- Plongée côté client : fenêtre de Marina, jauge d'oxygène, bouton « Remonter », coffres déjà ouverts grisés.
-- L'oxygène est compté par le serveur ; ici on ne fait qu'afficher.

local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Wreck = require(Shared.Config.Wreck)
local Format = require(Shared.Format)
local Net = require(Shared.Net)
local Hud = require(script.Parent.Hud)
local State = require(script.Parent.State)
local UI = require(script.Parent.UI)

local diveEndsAt = nil

---------------------------------------------------------------- Fenêtre de Marina

local window = UI.window("Marina la plongeuse", UDim2.fromOffset(440, 300))
local infoLabel = UI.make("TextLabel", {
	Position = UDim2.fromOffset(16, 56), Size = UDim2.new(1, -32, 0, 90), BackgroundTransparency = 1,
	TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, TextSize = 18, TextWrapped = true,
}, window)
UI.button({
	Position = UDim2.fromOffset(16, 160), Size = UDim2.new(1, -32, 0, 52), BackgroundColor3 = UI.Green, TextSize = 22,
	Text = "🤿 Plonger !",
}, window, function()
	if UI.feedback(Net.request("Dive")) then
		UI.close(window)
	end
end)
local upgradeButton = UI.button({
	Position = UDim2.fromOffset(16, 222), Size = UDim2.new(1, -32, 0, 52), TextSize = 18,
}, window, function()
	UI.feedback(Net.request("BuyOxygen"), "Bouteille améliorée !")
end)

local function refresh()
	local w = State.data.Wreck
	local level = Wreck.Oxygen[w.OxygenLevel]
	local nextLevel = Wreck.Oxygen[w.OxygenLevel + 1]
	infoLabel.Text = string.format("Oxygène : %s par plongée\nClés du capitaine : %d\nLes coffres de cale reviennent toutes les %d min.",
		Format.duration(level.seconds), w.Keys, Wreck.ChestCooldown // 60)
	upgradeButton.Text = if nextLevel then string.format("Bouteille %s : %s 💰", Format.duration(nextLevel.seconds), Hud.thousands(nextLevel.price))
		else "Bouteille au maximum"
	upgradeButton.BackgroundColor3 = if nextLevel and State.data.Coins >= nextLevel.price then UI.Green else UI.Grey
end
State.watch(refresh)

ProximityPromptService.PromptTriggered:Connect(function(prompt)
	if prompt.Name == "DivePrompt" then
		UI.open(window)
	end
end)

---------------------------------------------------------------- En plongée

local gauge = UI.make("Frame", {
	AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 110), Size = UDim2.fromOffset(320, 30),
	BackgroundColor3 = UI.Dark, Visible = false,
}, UI.gui)
local gaugeFill = UI.make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(90, 200, 255) }, gauge)
local gaugeText = UI.make("TextLabel", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, TextSize = 18, ZIndex = 2 }, gauge)
UI.button({
	AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 1, 8), Size = UDim2.fromOffset(160, 40),
	BackgroundColor3 = UI.Coral, TextSize = 18, Text = "⬆️ Remonter",
}, gauge, function()
	Net.request("Surface")
end)

Net.on("DiveState", function(endsAt)
	diveEndsAt = endsAt
	gauge.Visible = endsAt ~= nil
end)

task.spawn(function()
	while true do
		local now = State.now()
		if diveEndsAt and State.data then
			local total = (Wreck.Oxygen[State.data.Wreck.OxygenLevel] or Wreck.Oxygen[1]).seconds
			local left = math.max(0, diveEndsAt - now)
			gaugeFill.Size = UDim2.fromScale(left / total, 1)
			gaugeFill.BackgroundColor3 = if left < 10 then UI.Coral else Color3.fromRGB(90, 200, 255)
			gaugeText.Text = "Oxygène " .. Format.clock(left)
		end
		-- coffres : grisés et sans prompt s'ils sont déjà ouverts par MOI
		local map = workspace:FindFirstChild("Map")
		local chests = map and map:FindFirstChild("Wreck") and map.Wreck:FindFirstChild("Chests")
		if chests and State.data then
			for _, chest in chests:GetChildren() do
				local prompt = chest:FindFirstChild("WreckChestPrompt")
				if prompt then
					local ready = (State.data.Wreck.ChestCooldowns[tostring(prompt:GetAttribute("Chest"))] or 0) <= now
					prompt.Enabled = ready and diveEndsAt ~= nil
					chest.Transparency = if ready then 0 else 0.6
				end
			end
		end
		task.wait(1)
	end
end)

return {}
