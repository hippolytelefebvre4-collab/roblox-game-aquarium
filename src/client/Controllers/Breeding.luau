-- Bassin de Reproduction : choisir deux adultes, suivre le délai, récupérer l'œuf.

local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local FishConfig = require(Shared.Config.Fish)
local Mutations = require(Shared.Config.Mutations)
local Format = require(Shared.Format)
local Growth = require(Shared.Growth)
local Net = require(Shared.Net)
local FX = require(script.Parent.FX)
local State = require(script.Parent.State)
local UI = require(script.Parent.UI)

local window = UI.window("Bassin de Reproduction", UDim2.fromOffset(560, 520))
local status = UI.make("TextLabel", {
	Position = UDim2.fromOffset(16, 46), Size = UDim2.new(1, -200, 0, 44), BackgroundTransparency = 1, TextWrapped = true,
	TextXAlignment = Enum.TextXAlignment.Left, TextSize = 15, TextColor3 = Color3.fromRGB(200, 225, 245),
}, window)
local selected = {} -- uids choisis (2 au plus)

local action = UI.button({
	AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -16, 0, 46), Size = UDim2.fromOffset(170, 44), TextSize = 17,
}, window, function()
	local data = State.data
	if data.Breeding.ReadyAt then
		local response = Net.request("CollectBreeding")
		if UI.feedback(response, response.ok and ("Œuf de " .. response.species .. " récupéré !")) then
			FX.sound("reward")
		end
	elseif #selected == 2 then
		if UI.feedback(Net.request("StartBreeding", selected[1], selected[2]), "Les poissons se font la cour… 💕") then
			FX.sound("pop")
			table.clear(selected)
		end
	else
		UI.toast("Choisis deux poissons adultes.", "warning")
	end
end)

local list = UI.make("ScrollingFrame", {
	Position = UDim2.fromOffset(12, 100), Size = UDim2.new(1, -24, 1, -112), BackgroundTransparency = 1,
	CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollBarThickness = 6,
}, window)
UI.make("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }, list)

local function refresh()
	local data = State.data
	if not data or not window.Visible then
		return
	end
	local now = State.now()
	local breeding = data.Breeding
	if breeding.ReadyAt then
		local left = breeding.ReadyAt - now
		status.Text = "Œuf de " .. FishConfig.ById[breeding.Species].name .. (if left > 0 then " dans " .. Format.clock(left) else " prêt !")
		action.Text = "Récupérer l'œuf"
		action.BackgroundColor3 = if left <= 0 then UI.Green else UI.Grey
	else
		status.Text = "Choisis deux adultes de la même espèce (" .. #selected .. "/2). Les mutations des parents se transmettent parfois !"
		action.Text = "Reproduire"
		action.BackgroundColor3 = if #selected == 2 then UI.Green else UI.Grey
	end

	for _, child in list:GetChildren() do
		if child:IsA("TextButton") then
			child:Destroy()
		end
	end
	local entries = {}
	for uid, fish in data.Fish do
		if Growth.isAdult(fish, now) then
			table.insert(entries, { uid = uid, fish = fish, species = FishConfig.ById[fish.Species] })
		end
	end
	table.sort(entries, function(a, b)
		return a.species.name < b.species.name
	end)
	for i, entry in entries do
		local tired = (entry.fish.TiredUntil or 0) > now
		local isSelected = table.find(selected, entry.uid) ~= nil
		local mutation = entry.fish.Mutation and Mutations.ById[entry.fish.Mutation]
		UI.button({
			Size = UDim2.new(1, -8, 0, 38), TextSize = 16, LayoutOrder = i, TextXAlignment = Enum.TextXAlignment.Left,
			BackgroundColor3 = if isSelected then UI.Green elseif tired then UI.Grey else UI.Panel,
			Text = "  " .. (entry.fish.Nickname or entry.species.name) .. (if mutation then " · " .. mutation.name else "")
				.. (if tired then " · fatigué " .. Format.clock(entry.fish.TiredUntil - now) else ""),
		}, list, function()
			local at = table.find(selected, entry.uid)
			if at then
				table.remove(selected, at)
			elseif not tired and #selected < 2 then
				table.insert(selected, entry.uid)
			end
			refresh()
		end)
	end
end
State.watch(refresh)

ProximityPromptService.PromptTriggered:Connect(function(prompt)
	if prompt.Name == "BreedingPrompt" then
		table.clear(selected)
		UI.open(window)
		refresh()
	end
end)

-- Compte à rebours de l'œuf
task.spawn(function()
	while true do
		local data = State.data
		if data and window.Visible and data.Breeding.ReadyAt then
			local left = data.Breeding.ReadyAt - State.now()
			status.Text = "Œuf de " .. FishConfig.ById[data.Breeding.Species].name .. (if left > 0 then " dans " .. Format.clock(left) else " prêt !")
		end
		task.wait(1)
	end
end)

return {}
