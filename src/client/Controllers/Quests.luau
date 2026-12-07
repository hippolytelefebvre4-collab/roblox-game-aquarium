-- Tableau des Quêtes (📜) : histoire, quotidiennes, hebdomadaires, succès.
-- Tutoriel : l'étape d'histoire en cours s'affiche dans le HUD et une flèche lumineuse montre où aller.

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Quests = require(Shared.Config.Quests)
local Layout = require(Shared.Layout)
local Net = require(Shared.Net)
local Rewards = require(Shared.Rewards)
local FX = require(script.Parent.FX)
local Hud = require(script.Parent.Hud)
local State = require(script.Parent.State)
local UI = require(script.Parent.UI)

local player = Players.LocalPlayer

local window = UI.window("Quêtes du Capitaine Marlin", UDim2.fromOffset(620, 540))
local list = UI.make("ScrollingFrame", {
	Position = UDim2.fromOffset(12, 50), Size = UDim2.new(1, -24, 1, -62), BackgroundTransparency = 1,
	CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollBarThickness = 6,
}, window)
UI.make("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, list)

local order = 0
local function header(text: string)
	order += 1
	UI.make("TextLabel", { Size = UDim2.new(1, -8, 0, 30), BackgroundTransparency = 1, TextSize = 20, Text = text, LayoutOrder = order }, list)
end

local function row(title: string, progress: number, goal: number, rewards, claimed: boolean, onClaim)
	order += 1
	local frame = UI.make("Frame", { Size = UDim2.new(1, -8, 0, 58), BackgroundColor3 = UI.Panel, LayoutOrder = order }, list)
	UI.make("TextLabel", {
		Position = UDim2.fromOffset(12, 4), Size = UDim2.new(1, -170, 0, 28), BackgroundTransparency = 1,
		TextXAlignment = Enum.TextXAlignment.Left, TextSize = 17, Text = title .. string.format("  (%s/%s)", Hud.thousands(math.min(progress, goal)), Hud.thousands(goal)),
	}, frame)
	UI.make("TextLabel", {
		Position = UDim2.fromOffset(12, 30), Size = UDim2.new(1, -170, 0, 24), BackgroundTransparency = 1,
		TextXAlignment = Enum.TextXAlignment.Left, TextSize = 14, TextColor3 = Color3.fromRGB(255, 220, 120),
		Text = "🎁 " .. Rewards.describeAll(rewards),
	}, frame)
	local done = progress >= goal
	UI.button({
		AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -8, 0.5, 0), Size = UDim2.fromOffset(140, 40), TextSize = 16,
		Text = if claimed then "✔ Fait" elseif done then "Récupérer" else "En cours",
		BackgroundColor3 = if done and not claimed then UI.Green else UI.Grey,
	}, frame, function()
		if done and not claimed then
			local response = onClaim()
			if UI.feedback(response, response.ok and ("Récompense : " .. response.text)) then
				FX.sound("reward")
			end
		end
	end)
end

local function refresh()
	local data = State.data
	if not window.Visible then
		return
	end
	for _, child in list:GetChildren() do
		if not child:IsA("UIListLayout") then
			child:Destroy()
		end
	end
	order = 0
	local q = data.Quests
	local step = Quests.Story[q.Story]
	if step then
		header("📖 Histoire · étape " .. q.Story .. "/" .. #Quests.Story)
		row(Quests.text(step), q.StoryProgress, step.goal, step.rewards, false, function()
			return Net.request("ClaimQuest", "Story")
		end)
	end
	for _, section in { { "Daily", "☀️ Quotidiennes (minuit UTC)" }, { "Weekly", "📅 Hebdomadaires (lundi UTC)" } } do
		header(section[2])
		for i, entry in q[section[1]] do
			local quest = Quests.ById[entry.Id]
			if quest then
				row(Quests.text(quest), entry.Progress, quest.goal, quest.rewards, entry.Claimed, function()
					return Net.request("ClaimQuest", section[1], i)
				end)
			end
		end
	end
	header("🏆 Succès")
	for _, achievement in Quests.Achievements do
		row(achievement.text, Quests.achievementValue(data, achievement), achievement.goal, achievement.rewards,
			q.Achievements[achievement.id] == true, function()
				return Net.request("ClaimQuest", "Achievement", achievement.id)
			end)
	end
end
State.watch(refresh)

local function open()
	UI.toggle(window)
	refresh()
end
Hud.addButton("📜 Quêtes", 8, open, "scroll")
ProximityPromptService.PromptTriggered:Connect(function(prompt)
	if prompt.Name == "QuestPrompt" then
		UI.open(window)
		refresh()
	end
end)

---------------------------------------------------------------- Tutoriel

local stepLabel = Hud.addInfoButton("", 0, open)
stepLabel.TextSize = 14
stepLabel.TextWrapped = true
stepLabel.Size = UDim2.fromOffset(230, 54)

-- Flèche lumineuse : un Beam entre le joueur et la cible.
local anchor = Instance.new("Part")
anchor.Name = "TutorialTarget"
anchor.Anchored, anchor.CanCollide, anchor.CanQuery, anchor.Transparency = true, false, false, 1
anchor.Size = Vector3.new(1, 1, 1)
anchor.Parent = workspace
local targetAttachment = Instance.new("Attachment", anchor)
local beam = Instance.new("Beam")
beam.Attachment1 = targetAttachment
beam.Color = ColorSequence.new(Color3.fromRGB(255, 230, 120))
beam.Transparency = NumberSequence.new(0.3)
beam.LightEmission = 1
beam.Width0, beam.Width1 = 1.2, 0.3
beam.FaceCamera = true
beam.Parent = anchor

local function homePosition(): Vector3?
	local plots = ReplicatedStorage:FindFirstChild("Plots")
	for _, state in if plots then plots:GetChildren() else {} do
		if state:GetAttribute("OwnerUserId") == player.UserId then
			return Layout.plot(tonumber(state.Name)).Position
		end
	end
	return nil
end

local function onCharacter(character: Model)
	local root = character:WaitForChild("HumanoidRootPart")
	local attachment = Instance.new("Attachment")
	attachment.Name = "TutorialAttachment"
	attachment.Parent = root
	beam.Attachment0 = attachment
end
player.CharacterAdded:Connect(onCharacter)
if player.Character then
	task.spawn(onCharacter, player.Character)
end

State.watch(function()
	local q = State.data.Quests
	local step = Quests.Story[q.Story]
	stepLabel.Visible = step ~= nil
	beam.Enabled = false
	if not step then
		return
	end
	local done = q.StoryProgress >= step.goal
	stepLabel.Text = if done then "📖 Étape réussie ! Touche pour récupérer" else "📖 " .. Quests.text(step)
	stepLabel.BackgroundColor3 = if done then UI.Green else UI.Dark
	-- Pas de flèche pour les joueurs qui ont dépassé le tutoriel de base (10 premières étapes).
	if done or q.Story > 10 then
		return
	end
	local position = if step.target == "Home" then homePosition() else Layout.zone(step.target).Position
	if position then
		anchor.Position = position + Vector3.new(0, 3, 0)
		beam.Enabled = true
	end
end)

return {}
