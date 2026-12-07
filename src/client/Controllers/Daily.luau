-- Calendrier des Marées (7 jours, s'ouvre tout seul s'il y a un cadeau à prendre) et cadeaux de temps de jeu.

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Daily = require(Shared.Config.Daily)
local Format = require(Shared.Format)
local Net = require(Shared.Net)
local Rewards = require(Shared.Rewards)
local Util = require(Shared.Util)
local FX = require(script.Parent.FX)
local Hud = require(script.Parent.Hud)
local State = require(script.Parent.State)
local UI = require(script.Parent.UI)

local player = Players.LocalPlayer

---------------------------------------------------------------- Calendrier

local window = UI.window("Calendrier des Marées", UDim2.fromOffset(700, 330))
local streakLabel = UI.make("TextLabel", {
	Position = UDim2.fromOffset(16, 52), Size = UDim2.new(1, -32, 0, 26), BackgroundTransparency = 1,
	TextXAlignment = Enum.TextXAlignment.Left, TextSize = 18, TextColor3 = Color3.fromRGB(255, 230, 140),
}, window)
local tiles = {}
for day = 1, #Daily.Calendar do
	local tile = UI.make("Frame", {
		Position = UDim2.fromOffset(16 + (day - 1) * 96, 86), Size = UDim2.fromOffset(88, 140), BackgroundColor3 = UI.Panel,
	}, window)
	UI.make("TextLabel", {
		Size = UDim2.new(1, 0, 0, 28), BackgroundTransparency = 1, TextSize = 18, Text = "Jour " .. day,
	}, tile)
	UI.make("TextLabel", {
		Position = UDim2.fromOffset(4, 30), Size = UDim2.new(1, -8, 1, -34), BackgroundTransparency = 1, TextSize = 14,
		TextWrapped = true, Text = Rewards.describeAll(Daily.Calendar[day]),
	}, tile)
	tiles[day] = tile
end
local claimButton = UI.button({
	AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -16), Size = UDim2.fromOffset(260, 56),
	TextSize = 22,
}, window, function()
	local response = Net.request("ClaimDaily")
	if UI.feedback(response) then
		FX.sound("reward")
		FX.confetti()
		UI.toast("📅 Jour " .. response.streak .. " : " .. response.text .. " !", "reward")
	end
end)

local function canClaim(): boolean
	return State.data.Daily.LastClaimDay ~= Util.day(State.now())
end

local function refreshCalendar()
	local today = Util.day(State.now())
	local d = State.data.Daily
	local claimable = canClaim()
	-- jour mis en avant : celui qu'on prend aujourd'hui, ou celui de demain si c'est déjà fait
	local streak = if claimable then (if d.LastClaimDay == today - 1 then d.Streak + 1 else 1) else d.Streak + 1
	local highlight = (streak - 1) % #Daily.Calendar + 1
	for day, tile in tiles do
		tile.BackgroundColor3 = if day == highlight then (if claimable then UI.Green else Color3.fromRGB(70, 110, 160))
			elseif day < highlight then Color3.fromRGB(40, 70, 100) else UI.Panel
	end
	streakLabel.Text = if claimable then "Série : " .. (streak - 1) .. " jour(s). Prends ton cadeau du jour !"
		else "Série : " .. d.Streak .. " jour(s). Demain : " .. Rewards.describeAll(Daily.Calendar[highlight])
	claimButton.Text = if claimable then "Prendre le cadeau" else "Reviens demain"
	claimButton.BackgroundColor3 = if claimable then UI.Green else UI.Grey
end

local opened = false
State.watch(function()
	refreshCalendar()
	-- à l'arrivée, le calendrier s'ouvre tout seul s'il y a un cadeau
	if not opened then
		opened = true
		if canClaim() then
			task.delay(2, UI.open, window)
		end
	end
end)

Hud.addButton("📅 Cadeaux", 3, function()
	UI.toggle(window)
end, "gift")

ProximityPromptService.PromptTriggered:Connect(function(prompt)
	if prompt.Name == "CalendarPrompt" then
		UI.open(window)
	end
end)

---------------------------------------------------------------- Temps de jeu

local timerLabel = Hud.addInfo("🎁 …", 3)
local giftButton = Hud.addInfoButton("🎁 Ouvrir le cadeau !", 4, function()
	local response = Net.request("ClaimPlaytime")
	if UI.feedback(response) then
		FX.sound("reward")
		UI.toast("🎁 Cadeau : " .. response.text .. " !", "reward")
	end
end)
giftButton.Visible = false

task.spawn(function()
	while true do
		local start = player:GetAttribute("SessionStart")
		local gift = Daily.PlayTime[(player:GetAttribute("PlaytimeClaimed") or 0) + 1]
		if start and gift then
			local left = start + gift.seconds - State.now()
			timerLabel.Visible = left > 0
			giftButton.Visible = left <= 0
			timerLabel.Text = "🎁 Cadeau dans " .. Format.clock(left)
		else
			timerLabel.Visible = false
			giftButton.Visible = false
		end
		task.wait(1)
	end
end)

return {}
