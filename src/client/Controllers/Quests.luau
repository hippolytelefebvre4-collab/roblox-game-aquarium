-- Tableau des Quêtes (📜) : histoire, quotidiennes, hebdomadaires, succès.
-- Tutoriel : l'étape d'histoire en cours s'affiche dans le HUD et le faisceau de Guide montre où aller.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage.Shared
local Quests = require(Shared.Config.Quests)
local Growth = require(Shared.Growth)
local Layout = require(Shared.Layout)
local Net = require(Shared.Net)
local Rewards = require(Shared.Rewards)
local FX = require(script.Parent.FX)
local Guide = require(script.Parent.Guide)
local Hud = require(script.Parent.Hud)
local State = require(script.Parent.State)
local UI = require(script.Parent.UI)
local Welcome = require(script.Parent.Welcome)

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

local function myPlot(): number?
	local plots = ReplicatedStorage:FindFirstChild("Plots")
	for _, state in if plots then plots:GetChildren() else {} do
		if state:GetAttribute("OwnerUserId") == player.UserId then
			return tonumber(state.Name)
		end
	end
	return nil
end

local function homePosition(): Vector3?
	local index = myPlot()
	return if index then Layout.plot(index).Position else nil
end

-- Premiers pas guidés (nouveaux joueurs) : 1. poser l'œuf, 2. nourrir, 3. vendre.
-- Aucun champ sauvegardé en plus : tout se déduit des données existantes (étape d'histoire, FedAt, Stats.Sold).
-- Un joueur qui a déjà vendu un poisson, ou fait éclore plus de 3 œufs, ne le voit jamais.
-- Carte rangée à gauche, sous les minuteurs (colonne d'infos du HUD) : elle ne cache ni le personnage
-- ni la barre de boutons. Le texte s'enroule et la carte grandit vers le bas.
local card = UI.make("Frame", {
	Size = UDim2.fromOffset(230, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundColor3 = UI.Dark,
	BackgroundTransparency = 0.05, Visible = false, LayoutOrder = 2,
}, Hud.infos)
card.UICorner.CornerRadius = UDim.new(0, 16)
UI.make("UIStroke", { Color = UI.Stroke, Thickness = 3 }, card)
UI.make("UIPadding", {
	PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 12), PaddingTop = UDim.new(0, 6), PaddingBottom = UDim.new(0, 10),
}, card)
UI.make("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }, card)
local titleRow = UI.make("Frame", { Size = UDim2.new(1, 0, 0, 22), BackgroundTransparency = 1, LayoutOrder = 1 }, card)
local cardTitle = UI.make("TextLabel", {
	Size = UDim2.new(1, -66, 1, 0), BackgroundTransparency = 1, TextSize = 15,
	TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = UI.Gold,
}, titleRow)
local cardText = UI.make("TextLabel", {
	Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, TextSize = 15,
	TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = true, LayoutOrder = 2,
}, card)
local dots = {}
for i = 1, 3 do
	dots[i] = UI.make("Frame", {
		AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -(3 - i) * 20, 0.5, 0), Size = UDim2.fromOffset(13, 13),
		BackgroundColor3 = UI.Ink,
	}, titleRow)
	dots[i].UICorner.CornerRadius = UDim.new(0.5, 0)
	UI.make("UIStroke", { Color = UI.Stroke, Thickness = 2 }, dots[i])
end
-- « Y aller » : téléporte devant son aquarium (toutes les étapes s'y passent). Visible seulement loin de la cible.
local goButton = UI.button({
	Size = UDim2.new(1, 0, 0, 38), BackgroundColor3 = UI.Green, TextSize = 18, Text = "🏠 Y aller", LayoutOrder = 3,
	Visible = false,
}, card, function()
	UI.feedback(Net.request("GoHome"))
end)
local GO_DISTANCE = 60
local tutorialSeen = false -- vu pendant cette session : on fête la fin

-- Étape (1 à 3), texte et cible du faisceau ; nil si le tutoriel ne concerne pas ce joueur.
local function tutorialStep(data)
	local q, stats = data.Quests, data.Stats
	if (stats.Sold or 0) > 0 or (stats.Hatched or 0) > 3 or q.Story > 8 then
		return nil
	end
	local index = myPlot()
	if not index then
		return nil
	end
	local tank = Layout.tank(index).Position
	local eggPlaced = q.Story > 1 or q.StoryProgress >= 1 or (stats.Hatched or 0) > 0
	if not eggPlaced then
		return 1, "Pose ton œuf de bienvenue dans une couveuse de ton aquarium.", Layout.incubator(index, 1).Position
	end
	local now = State.now()
	local hasFish, adult = false, false
	for _, fish in data.Fish do
		if fish.Location == "Aquarium" then
			hasFish = true
			adult = adult or Growth.isAdult(fish, now)
		end
	end
	if not hasFish then
		return 2, "Ton œuf éclot dans la couveuse… encore un peu de patience !", Layout.incubator(index, 1).Position
	end
	if (data.Aquarium.FedAt or 0) == 0 then
		return 2, "Ton poisson a faim : touche « Nourrir » près de ton bassin, il grandira plus vite.", tank
	end
	if not adult then
		return 3, "Ton poisson grandit. Une fois adulte, touche-le dans le bassin pour le vendre.", tank
	end
	return 3, "Il est adulte ! Touche-le dans le bassin, puis « Vendre ».", tank
end

local function refreshGuide()
	if not State.data then
		return
	end
	local q = State.data.Quests
	local step = Quests.Story[q.Story]
	stepLabel.Visible = step ~= nil
	Guide.point(nil)
	local done = step ~= nil and q.StoryProgress >= step.goal
	if step then
		stepLabel.Text = if done then "📖 Étape réussie ! Touche pour récupérer" else "📖 " .. Quests.text(step)
		stepLabel.BackgroundColor3 = if done then UI.Green else UI.Dark
	end

	local n, text, target = tutorialStep(State.data)
	if Welcome.showing then
		n = nil -- l'écran d'accueil passe d'abord ; « C'est parti ! » relance cette fonction
	end
	card.Visible = n ~= nil
	stepLabel.Visible = step ~= nil and n == nil -- la carte du tutoriel dit déjà la même chose
	if Hud.buttons.Nourrir then
		Hud.setBadge(Hud.buttons.Nourrir, if n == 2 and target ~= nil and (State.data.Aquarium.FedAt or 0) == 0
			and next(State.data.Fish) ~= nil then "!" else nil)
	end
	if n then
		tutorialSeen = true
		cardTitle.Text = "🎓 Premiers pas · " .. n .. "/3"
		cardText.Text = text
		for i, dot in dots do
			dot.BackgroundColor3 = if i < n then UI.Green elseif i == n then UI.Gold else UI.Ink
		end
		Guide.point(target)
		return
	elseif tutorialSeen and (State.data.Stats.Sold or 0) > 0 then
		tutorialSeen = false
		UI.toast("🎓 Premiers pas réussis : à toi l'océan !", "big")
	end

	-- Pas de flèche pour les joueurs qui ont dépassé le tutoriel de base (10 premières étapes), sauf pour la
	-- découverte de la plongée (quai, plongée, coffres de l'épave) : le chemin n'y est pas évident.
	local diveStep = step ~= nil and (step.target == "DiveDock" or step.target == "Wreck")
	if not step or done or (q.Story > 10 and not diveStep) then
		return
	end
	local position = if step.target == "Home" then homePosition() else Layout.zone(step.target).Position
	-- « Pêche une prise » : vers le poste de pêche au bout du ponton plutôt que vers son entrée
	local post = step.stat == "Fish" and workspace:FindFirstChild("Map") and workspace.Map:FindFirstChild("Pier")
		and workspace.Map.Pier:FindFirstChild("FishingSpotPost")
	if post then
		position = post.Position
	end
	Guide.point(position)
end

State.watch(refreshGuide)
Welcome.started.Event:Connect(function()
	refreshGuide()
	if card.Visible then
		FX.sound("swoosh", 0.3, 1.2)
		if UserInputService.GamepadEnabled then
			GuiService.SelectedObject = if goButton.Visible then goButton else nil
		end
	end
end)
-- Le poisson devient adulte sans que les données changent : on revérifie le tutoriel de temps en temps.
task.spawn(function()
	local elapsed = 0
	while true do
		task.wait(0.5)
		elapsed += 0.5
		if card.Visible then
			local distance = Guide.distance()
			goButton.Visible = distance ~= nil and distance > GO_DISTANCE
			if elapsed >= 5 then
				elapsed = 0
				refreshGuide()
			end
		end
	end
end)

return {}
