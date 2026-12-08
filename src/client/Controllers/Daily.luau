-- Calendrier des Marées (7 jours, pastille « Cadeau dispo ! » sur son bouton) et cadeaux de temps de jeu.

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

local window = UI.window("Calendrier des Marées", UDim2.fromOffset(700, 370))
local streakLabel = UI.make("TextLabel", {
	Position = UDim2.fromOffset(16, 52), Size = UDim2.new(1, -32, 0, 26), BackgroundTransparency = 1,
	TextXAlignment = Enum.TextXAlignment.Left, TextSize = 18, TextColor3 = Color3.fromRGB(255, 230, 140),
}, window)

-- Icône de chaque type de récompense : image de UI.Icons si elle existe, sinon emoji.
local REWARD_ICONS = {
	Coins = { "coin", "💰" }, Pearls = { "pearl", "🦪" }, Egg = { nil, "🥚" }, Spins = { nil, "🎡" }, Fish = { nil, "🐠" },
	Key = { nil, "🗝️" }, Decoration = { nil, "🐚" }, Shells = { nil, "🐚" }, XP = { nil, "⭐" }, LuckBoost = { nil, "🍀" },
	GrowthBoost = { nil, "🌱" },
}
local LAST = #Daily.Calendar
local PASSED = Color3.fromRGB(34, 60, 92)

local tiles = {}
for day = 1, LAST do
	local rewards = Daily.Calendar[day]
	local tile = UI.make("Frame", {
		Position = UDim2.fromOffset(16 + (day - 1) * 96, 86), Size = UDim2.fromOffset(88, 178), BackgroundColor3 = UI.Panel,
	}, window)
	-- jour 7 : cadre doré
	UI.make("UIStroke", { Color = if day == LAST then UI.Gold else UI.Ink, Thickness = if day == LAST then 4 else 3 }, tile)
	UI.make("TextLabel", {
		Size = UDim2.new(1, 0, 0, 28), BackgroundTransparency = 1, TextSize = 18, Text = (if day == LAST then "👑 " else "") .. "Jour " .. day,
		TextColor3 = if day == LAST then UI.Gold else UI.White,
	}, tile)
	local icons = UI.make("Frame", {
		Position = UDim2.fromOffset(0, 30), Size = UDim2.new(1, 0, 0, 44), BackgroundTransparency = 1,
	}, tile)
	UI.make("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center,
		Padding = UDim.new(0, 2),
	}, icons)
	for _, reward in rewards do
		local icon = REWARD_ICONS[reward.kind] or { nil, "🎁" }
		local size = if #rewards > 1 then 34 else 44
		UI.icon(icon[1], { Size = UDim2.fromOffset(size, size) }, icons, icon[2])
	end
	-- montants avec leur devise (Rewards.describe : « 300 💰 », « 5 🦪 perles »…)
	local amount = UI.make("TextLabel", {
		Position = UDim2.fromOffset(4, 76), Size = UDim2.new(1, -8, 0, 62), BackgroundTransparency = 1, TextSize = 14,
		TextWrapped = true, Text = Rewards.describeAll(rewards),
	}, tile)
	-- le contour épais (UIStroke) masque les emoji des devises : contour fin intégré à la place
	amount:FindFirstChildOfClass("UIStroke"):Destroy()
	amount.TextStrokeTransparency = 0
	local state = UI.make("TextLabel", {
		Name = "State", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -6), Size = UDim2.new(1, -10, 0, 26),
		BackgroundColor3 = UI.Ink, BackgroundTransparency = 0.3, TextSize = 13,
	}, tile)
	UI.make("UICorner", { CornerRadius = UDim.new(0.5, 0) }, state)
	tiles[day] = { frame = tile, amount = amount, state = state, icons = icons }
end
local claimButton = UI.button({
	AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -16), Size = UDim2.fromOffset(260, 56),
	TextSize = 22,
}, window, function()
	local response = Net.request("ClaimDaily")
	if UI.feedback(response) then
		if (response.streak - 1) % #Daily.Calendar + 1 == #Daily.Calendar then
			UI.toast("🏆 Jour " .. #Daily.Calendar .. " : " .. response.text .. " !", "big") -- dernier jour : grande récompense
		else
			FX.sound("reward")
			FX.confetti()
			UI.toast("📅 Jour " .. response.streak .. " : " .. response.text .. " !", "reward")
		end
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
	-- états : passé (✅, grisé) / aujourd'hui (vert) / demain ou plus tard (🔒)
	for day, tile in tiles do
		local passed = day < highlight
		local today = day == highlight and claimable
		tile.frame.BackgroundColor3 = if today then UI.Green elseif passed then PASSED else UI.Panel
		tile.amount.TextTransparency = if passed then 0.45 else 0
		for _, icon in tile.icons:GetChildren() do
			if icon:IsA("ImageLabel") then
				icon.ImageTransparency = if passed then 0.5 else 0
			elseif icon:IsA("TextLabel") then
				icon.TextTransparency = if passed then 0.5 else 0
			end
		end
		tile.state.Text = if passed then "✅ Pris" elseif today then "Aujourd'hui !"
			elseif day == highlight then "🔒 Demain" else "🔒"
		tile.state.TextColor3 = if today then UI.Gold else UI.White
	end
	streakLabel.Text = if claimable then "Série : " .. (streak - 1) .. " jour(s). Prends ton cadeau du jour !"
		else "Série : " .. d.Streak .. " jour(s). Demain : " .. Rewards.describeAll(Daily.Calendar[highlight])
	claimButton.Text = if claimable then "Prendre le cadeau" else "Reviens demain"
	claimButton.BackgroundColor3 = if claimable then UI.Green else UI.Grey
end

local calendarButton = Hud.addButton("📅 Calendrier", 3, function()
	UI.toggle(window)
end, "gift")

-- Pas d'ouverture automatique : une pastille animée sur le bouton signale le cadeau du jour.
State.watch(function()
	refreshCalendar()
	Hud.setBadge(calendarButton, if canClaim() then "Cadeau dispo !" else nil)
end)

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
