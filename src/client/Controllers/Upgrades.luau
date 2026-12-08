-- Améliorations de l'aquarium (menu ⬆️), bouton « Nourrir tout », barre de niveau et fête du niveau supérieur.

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage.Shared
local Levels = require(Shared.Config.Levels)
local Social = require(Shared.Config.Social)
local Upgrades = require(Shared.Config.Upgrades)
local Bonuses = require(Shared.Bonuses)
local Format = require(Shared.Format)
local Net = require(Shared.Net)
local FX = require(script.Parent.FX)
local Hud = require(script.Parent.Hud)
local State = require(script.Parent.State)
local UI = require(script.Parent.UI)

---------------------------------------------------------------- Améliorations

local window = UI.window("Améliorations de l'aquarium", UDim2.fromOffset(600, 480))
local summary = UI.make("TextLabel", {
	Position = UDim2.fromOffset(16, 50), Size = UDim2.new(1, -32, 0, 40), BackgroundTransparency = 1,
	TextXAlignment = Enum.TextXAlignment.Left, TextSize = 15, TextWrapped = true, TextColor3 = Color3.fromRGB(200, 225, 245),
}, window)
local list = UI.make("ScrollingFrame", {
	Position = UDim2.fromOffset(12, 94), Size = UDim2.new(1, -24, 1, -106), BackgroundTransparency = 1,
	CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollBarThickness = 6,
}, window)
UI.make("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, list)

local rows = {}
for _, upgrade in Upgrades.List do
	local frame = UI.make("Frame", { Size = UDim2.new(1, -8, 0, 64), BackgroundColor3 = UI.Panel, LayoutOrder = upgrade.order }, list)
	local title = UI.make("TextLabel", {
		Position = UDim2.fromOffset(12, 4), Size = UDim2.new(1, -190, 0, 30), BackgroundTransparency = 1,
		TextXAlignment = Enum.TextXAlignment.Left, TextSize = 20,
	}, frame)
	UI.make("TextLabel", {
		Position = UDim2.fromOffset(12, 34), Size = UDim2.new(1, -190, 0, 24), BackgroundTransparency = 1,
		TextXAlignment = Enum.TextXAlignment.Left, TextSize = 14, TextColor3 = Color3.fromRGB(200, 225, 245), Text = upgrade.text,
	}, frame)
	local button = UI.button({
		AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0), Size = UDim2.fromOffset(160, 48), TextSize = 17,
	}, frame, function()
		if UI.feedback(Net.request("BuyUpgrade", upgrade.id)) then
			FX.sound("pop")
		end
	end)
	rows[upgrade.id] = { title = title, button = button }
end

local function refresh()
	local data = State.data
	for id, row in rows do
		local upgrade = Upgrades.ById[id]
		local level = Bonuses.level(data, id)
		row.title.Text = string.format("%s  (%d/%d)", upgrade.name, level, upgrade.max)
		if level >= upgrade.max then
			row.button.Text = "Maximum"
			row.button.BackgroundColor3 = UI.Grey
		elseif data.Level < upgrade.level then
			row.button.Text = "🔒 Niveau " .. upgrade.level
			row.button.BackgroundColor3 = UI.Grey
		else
			local price = Upgrades.price(upgrade, level)
			row.button.Text = Hud.thousands(price) .. " 💰"
			row.button.BackgroundColor3 = if data.Coins >= price then UI.Green else UI.Grey
		end
	end
	summary.Text = string.format("Croissance ×%.2f · Revenu ×%.2f (beauté +%d %%) · %d places · %d couveuses · hors ligne %s",
		Bonuses.growthSpeed(data), Bonuses.incomeMultiplier(data), Bonuses.beautyBonus(data) * 100,
		Bonuses.fishSlots(data), Bonuses.incubators(data), Format.duration(Bonuses.offlineCap(data)))
end
State.watch(refresh)

Hud.addButton("⬆️ Améliorer", 5, function()
	UI.toggle(window)
end, "upgrade")
ProximityPromptService.PromptTriggered:Connect(function(prompt)
	if prompt.Name == "UpgradePrompt" then
		UI.open(window)
	end
end)

---------------------------------------------------------------- Nourrir

local feedButton = Hud.addButton("🍤 Nourrir", 6, function()
	if UI.feedback(Net.request("FeedAll"), "Miam ! Croissance ×" .. Upgrades.Feed.multiplier .. " pendant " .. Upgrades.Feed.seconds // 60 .. " min.") then
		FX.sound("pop")
	end
end, "food")
task.spawn(function()
	while true do
		if State.data then
			local ready = (State.data.Aquarium.FedAt or 0) + Upgrades.Feed.cooldown - State.now()
			feedButton.Text = if ready > 0 then Format.clock(ready) else "Nourrir"
		end
		task.wait(1)
	end
end)

---------------------------------------------------------------- Niveau

-- Une seule barre d'XP sous les monnaies, avec le titre dedans (« Moussaillon · Niv. 3 » à gauche, XP à droite).
-- Le titre au-dessus de sa propre tête est masqué chez soi : il chevauchait le HUD (les autres le voient toujours).
local levelBar = UI.make("Frame", {
	AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 110), Size = UDim2.fromOffset(400, 28),
	BackgroundColor3 = UI.Dark, BackgroundTransparency = 0.1,
}, UI.gui)
levelBar.UICorner.CornerRadius = UDim.new(0.5, 0)
UI.make("UIStroke", { Color = UI.Ink, Thickness = 3 }, levelBar)
local levelFill = UI.make("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = UI.Purple }, levelBar)
levelFill.UICorner.CornerRadius = UDim.new(0.5, 0)
UI.make("UIGradient", { Color = ColorSequence.new(UI.White, Color3.new(0.72, 0.72, 0.72)), Rotation = 90 }, levelFill)
local titleText = UI.make("TextLabel", {
	Position = UDim2.fromOffset(14, 0), Size = UDim2.new(0.62, -14, 1, 0), BackgroundTransparency = 1, TextSize = 16,
	TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Color3.fromRGB(255, 230, 150), ZIndex = 2,
	TextTruncate = Enum.TextTruncate.AtEnd,
}, levelBar)
local xpText = UI.make("TextLabel", {
	AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -14, 0, 0), Size = UDim2.new(0.38, -14, 1, 0),
	BackgroundTransparency = 1, TextSize = 15, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 2,
}, levelBar)

-- Même titre que SocialService (au-dessus de la tête) : renaissance, sinon le plus haut palier de niveau.
local function title(data): string
	if data.Rebirths > 0 then
		return Social.RebirthTitle .. (if data.Rebirths > 1 then " ×" .. data.Rebirths else "")
	end
	local best = Social.LevelTitles[1].title
	for _, entry in Social.LevelTitles do
		if data.Level >= entry.level then
			best = entry.title
		end
	end
	return best
end

State.watch(function()
	local data = State.data
	local need = Levels.xpToNext(data.Level)
	levelFill.Size = UDim2.fromScale(math.clamp(data.XP / need, 0.06, 1), 1)
	titleText.Text = (if data.Passes.VIP then "👑 " else "") .. title(data) .. " · Niv. " .. data.Level
	xpText.Text = string.format("%s / %s XP", Hud.thousands(data.XP), Hud.thousands(need))
end)

local function hideOwnOverhead(character: Model)
	local head = character:WaitForChild("Head", 10)
	local overhead = head and head:WaitForChild("Overhead", 10)
	if overhead then
		overhead.Enabled = false
	end
end
Players.LocalPlayer.CharacterAdded:Connect(hideOwnOverhead)
if Players.LocalPlayer.Character then
	task.spawn(hideOwnOverhead, Players.LocalPlayer.Character)
end

local banner = UI.make("TextLabel", {
	AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.25), Size = UDim2.fromOffset(600, 80),
	BackgroundTransparency = 1, TextSize = 44, TextColor3 = Color3.fromRGB(200, 180, 255), TextStrokeTransparency = 0.2,
	Visible = false, ZIndex = 30,
}, UI.gui)
local bannerScale = UI.make("UIScale", {}, banner)

Net.on("LevelUp", function(level, rewardText)
	banner.Text = "Niveau " .. level .. " !"
	banner.Visible = true
	bannerScale.Scale = 0.3
	TweenService:Create(bannerScale, TweenInfo.new(0.5, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	FX.sound("reward")
	FX.confetti(60)
	UI.toast("⭐ Niveau " .. level .. " : " .. rewardText .. " !", "reward")
	task.delay(2.5, function()
		banner.Visible = false
	end)
end)

return {}
