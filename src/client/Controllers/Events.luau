-- Événements : encart HUD (événement en cours, compte à rebours, jauge de la baleine, bonus du week-end,
-- saison, chance du serveur), boutique de coquillages, et activation des notifications d'expérience.

local ExperienceNotificationService = game:GetService("ExperienceNotificationService")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Events = require(Shared.Config.Events)
local EventClock = require(Shared.EventClock)
local Format = require(Shared.Format)
local Net = require(Shared.Net)
local Rewards = require(Shared.Rewards)
local FX = require(script.Parent.FX)
local Hud = require(script.Parent.Hud)
local State = require(script.Parent.State)
local UI = require(script.Parent.UI)

local info = Hud.addInfo("", 20)
info.TextWrapped = true
info.TextSize = 14
info.Size = UDim2.fromOffset(210, 54)

task.spawn(function()
	while true do
		local now = State.now()
		local lines = {}
		local eventId = ReplicatedStorage:GetAttribute("Event")
		if eventId then
			local event = Events.ById[eventId]
			local line = "🎉 " .. event.name .. " · " .. Format.clock(math.max(0, (ReplicatedStorage:GetAttribute("EventEnds") or now) - now))
			local progress = ReplicatedStorage:GetAttribute("EventProgress")
			if progress then
				line ..= string.format(" · jauge %d %%", progress * 100)
			end
			table.insert(lines, line)
		elseif ReplicatedStorage:GetAttribute("EventStarts") then
			table.insert(lines, "🏝️ Événement dans " .. Format.clock(math.max(0, ReplicatedStorage:GetAttribute("EventStarts") - now)))
		end
		local weekend = EventClock.weekend(now)
		if weekend then
			table.insert(lines, "🎊 " .. weekend.text)
		end
		if (ReplicatedStorage:GetAttribute("ServerLuckUntil") or 0) > now then
			table.insert(lines, "🍀 Chance serveur · " .. Format.clock(ReplicatedStorage:GetAttribute("ServerLuckUntil") - now))
		end
		local season = EventClock.season(now)
		if season then
			table.insert(lines, "❄️ " .. season.name)
		end
		info.Text = table.concat(lines, "\n")
		info.Visible = #lines > 0
		task.wait(1)
	end
end)

---------------------------------------------------------------- Boutique de coquillages

local window = UI.window("Boutique des coquillages", UDim2.fromOffset(520, 440))
local wallet = UI.make("TextLabel", {
	Position = UDim2.fromOffset(16, 46), Size = UDim2.new(1, -32, 0, 26), BackgroundTransparency = 1, TextSize = 17,
	TextXAlignment = Enum.TextXAlignment.Left,
}, window)
local list = UI.make("ScrollingFrame", {
	Position = UDim2.fromOffset(12, 78), Size = UDim2.new(1, -24, 1, -90), BackgroundTransparency = 1,
	CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollBarThickness = 6,
}, window)
UI.make("UIListLayout", { Padding = UDim.new(0, 6) }, list)

local function refresh()
	if not window.Visible or not State.data then
		return
	end
	wallet.Text = "🐚 " .. State.data.Shells .. " coquillages"
	for _, child in list:GetChildren() do
		if child:IsA("Frame") then
			child:Destroy()
		end
	end
	for index, item in EventClock.shop(State.now()) do
		local frame = UI.make("Frame", { Size = UDim2.new(1, -8, 0, 50), BackgroundColor3 = UI.Panel }, list)
		UI.make("TextLabel", {
			Position = UDim2.fromOffset(12, 0), Size = UDim2.new(1, -170, 1, 0), BackgroundTransparency = 1,
			TextXAlignment = Enum.TextXAlignment.Left, TextSize = 16, Text = Rewards.describe(item.reward),
		}, frame)
		UI.button({
			AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -8, 0.5, 0), Size = UDim2.fromOffset(140, 38), TextSize = 16,
			Text = item.price .. " 🐚", BackgroundColor3 = if State.data.Shells >= item.price then UI.Green else UI.Grey,
		}, frame, function()
			local response = Net.request("BuyEventItem", index)
			if UI.feedback(response, response.ok and response.text) then
				FX.sound("reward")
			end
		end)
	end
end
State.watch(refresh)

ProximityPromptService.PromptTriggered:Connect(function(prompt)
	if prompt.Name == "EventShopPrompt" then
		UI.open(window)
		refresh()
	end
end)

---------------------------------------------------------------- Notifications d'expérience

-- Bouton proposé UNE seule fois pour toute la vie du compte (choix du joueur, jamais forcé), et seulement
-- après les premiers pas : il disparaît après un clic ou au bout de 20 s. Le réglage facultatif
-- Settings.NotifyAsked (absent = pas encore proposé) retient qu'on l'a déjà montré.
local notifyButton = Hud.addInfoButton("🔔 Activer les notifications", 40, function()
	pcall(ExperienceNotificationService.PromptOptIn, ExperienceNotificationService)
end)
notifyButton.Visible = false
notifyButton.Activated:Connect(function()
	notifyButton:Destroy()
end)

local function pastFirstSteps(data): boolean
	return (data.Stats.Sold or 0) > 0 or (data.Stats.Hatched or 0) > 3 or data.Quests.Story > 8
end

task.spawn(function()
	while not (State.data and pastFirstSteps(State.data)) do
		State.changed.Event:Wait()
	end
	if State.data.Settings.NotifyAsked then
		notifyButton:Destroy()
		return
	end
	task.wait(10) -- pas en même temps que la fête de fin du tutoriel
	local ok, can = pcall(ExperienceNotificationService.CanPromptOptInAsync, ExperienceNotificationService)
	if notifyButton.Parent and ok and can == true then
		notifyButton.Visible = true
		Net.request("SaveSetting", "NotifyAsked", true)
		task.delay(20, function()
			if notifyButton.Parent then
				notifyButton:Destroy()
			end
		end)
	elseif notifyButton.Parent then
		notifyButton:Destroy()
	end
end)

return {}
