-- L'Index (section 7.6) : toutes les espèces, en silhouette tant qu'elles ne sont pas découvertes,
-- avec les mutations obtenues, et les paliers à réclamer par habitat et au total.

local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local FishConfig = require(Shared.Config.Fish)
local IndexConfig = require(Shared.Config.Index)
local Mutations = require(Shared.Config.Mutations)
local Rarities = require(Shared.Config.Rarities)
local IndexProgress = require(Shared.IndexProgress)
local Net = require(Shared.Net)
local FX = require(script.Parent.FX)
local Hud = require(script.Parent.Hud)
local State = require(script.Parent.State)
local UI = require(script.Parent.UI)

local window = UI.window("L'Index", UDim2.fromOffset(760, 500))
local group = "All"

-- Onglets : Tout + chaque habitat
local tabs = UI.make("Frame", { Position = UDim2.fromOffset(12, 52), Size = UDim2.new(1, -24, 0, 36), BackgroundTransparency = 1 }, window)
UI.make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 6) }, tabs)
local progressLabel = UI.make("TextLabel", {
	Position = UDim2.fromOffset(12, 94), Size = UDim2.new(1, -24, 0, 26), BackgroundTransparency = 1,
	TextXAlignment = Enum.TextXAlignment.Left, TextSize = 18, TextColor3 = Color3.fromRGB(255, 230, 140),
}, window)
local milestones = UI.make("Frame", { Position = UDim2.fromOffset(12, 122), Size = UDim2.new(1, -24, 0, 40), BackgroundTransparency = 1 }, window)
UI.make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 6) }, milestones)
local grid = UI.make("ScrollingFrame", {
	Position = UDim2.fromOffset(12, 170), Size = UDim2.new(1, -24, 1, -182), BackgroundTransparency = 1,
	CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollBarThickness = 6,
}, window)
UI.make("UIGridLayout", { CellSize = UDim2.fromOffset(170, 74), CellPadding = UDim2.fromOffset(8, 8) }, grid)

local refresh

local tabButtons = {}
for _, id in { "All", table.unpack(FishConfig.Habitats) } do
	tabButtons[id] = UI.button({
		Size = UDim2.fromOffset(96, 34), TextSize = 15, Text = if id == "All" then "Tout" else FishConfig.HabitatNames[id],
	}, tabs, function()
		group = id
		refresh()
	end)
end

local function clear(container: Instance)
	for _, child in container:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
end

function refresh()
	if not window.Visible or not State.data then
		return
	end
	local index = State.data.Index
	for id, button in tabButtons do
		button.BackgroundColor3 = if id == group then UI.Green else UI.Panel
	end
	local percent = IndexProgress.percent(index, group)
	progressLabel.Text = string.format("%s : %d %% découvert", if group == "All" then "Index complet" else FishConfig.HabitatNames[group], percent)

	clear(milestones)
	for _, milestone in IndexConfig.Milestones do
		local claimed = State.data.IndexClaims[group .. ":" .. milestone]
		local ready = percent >= milestone and not claimed
		UI.button({
			Size = UDim2.fromOffset(140, 38), TextSize = 15,
			BackgroundColor3 = if ready then UI.Green elseif claimed then Color3.fromRGB(40, 70, 100) else UI.Grey,
			Text = milestone .. " % " .. (if claimed then "✓" elseif ready then "🎁" else "🔒"),
		}, milestones, function()
			local response = Net.request("ClaimIndex", group, milestone)
			if UI.feedback(response) then
				FX.sound("reward")
				FX.confetti(25)
				UI.toast("📖 Palier " .. milestone .. " % : " .. response.text .. " !", "reward")
			end
		end)
	end

	clear(grid)
	for order, species in FishConfig.List do
		if group == "All" or species.habitat == group then
			local entry = index[species.id]
			local rarity = Rarities.ById[species.rarity]
			local tile = UI.make("Frame", { BackgroundColor3 = UI.Panel, LayoutOrder = order }, grid)
			UI.make("UIStroke", { Color = rarity.color, Thickness = 2 }, tile)
			UI.make("Frame", {
				Position = UDim2.fromOffset(8, 10), Size = UDim2.fromOffset(30, 20),
				BackgroundColor3 = if entry then species.color else Color3.new(0, 0, 0),
			}, tile)
			UI.make("TextLabel", {
				Position = UDim2.fromOffset(44, 4), Size = UDim2.new(1, -48, 0, 32), BackgroundTransparency = 1,
				TextXAlignment = Enum.TextXAlignment.Left, TextSize = 15, TextWrapped = true,
				Text = if entry then species.name else "???", TextColor3 = if entry then UI.White else UI.Grey,
			}, tile)
			-- une pastille par mutation, colorée si obtenue sur cette espèce
			for i, mutation in Mutations.List do
				local owned = entry and entry.Mutations[mutation.id]
				UI.make("Frame", {
					Position = UDim2.fromOffset(8 + (i - 1) * 24, 44), Size = UDim2.fromOffset(18, 18),
					BackgroundColor3 = if owned then mutation.color else Color3.fromRGB(50, 60, 75),
				}, tile)
			end
		end
	end
end

State.changed.Event:Connect(refresh)

local function open()
	UI.open(window)
	refresh()
end

Hud.addButton("📖 Index", 4, function()
	if window.Visible then
		UI.close(window)
	else
		open()
	end
end, "book")

ProximityPromptService.PromptTriggered:Connect(function(prompt)
	if prompt.Name == "IndexPrompt" then
		open()
	end
end)

return {}
