-- Échanges au Quai des Échanges : inviter un joueur, déposer ses objets, « Prêt » puis « Confirmer ».
-- Le client n'affiche que l'état envoyé par le serveur (TradeState) ; tout est revérifié là-bas.

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Eggs = require(Shared.Config.Eggs)
local FishConfig = require(Shared.Config.Fish)
local Mutations = require(Shared.Config.Mutations)
local Rarities = require(Shared.Config.Rarities)
local Social = require(Shared.Config.Social)
local Growth = require(Shared.Growth)
local Net = require(Shared.Net)
local FX = require(script.Parent.FX)
local Hud = require(script.Parent.Hud)
local State = require(script.Parent.State)
local UI = require(script.Parent.UI)

local player = Players.LocalPlayer

local function scrolling(parent, position: UDim2, size: UDim2)
	local list = UI.make("ScrollingFrame", {
		Position = position, Size = size, BackgroundColor3 = UI.Dark, BackgroundTransparency = 0.3,
		CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollBarThickness = 6,
	}, parent)
	UI.make("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }, list)
	return list
end

local function clear(list)
	for _, child in list:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
end

---------------------------------------------------------------- Invitation

local inviteWindow = UI.window("Inviter à échanger", UDim2.fromOffset(420, 400))
local inviteList = scrolling(inviteWindow, UDim2.fromOffset(12, 50), UDim2.new(1, -24, 1, -62))

local function openInvites()
	clear(inviteList)
	for _, other in Players:GetPlayers() do
		if other ~= player then
			UI.button({ Size = UDim2.new(1, -8, 0, 44), BackgroundColor3 = UI.Green, TextSize = 18, Text = "🤝 " .. other.DisplayName }, inviteList, function()
				if UI.feedback(Net.request("TradeInvite", other.UserId), "Invitation envoyée à " .. other.DisplayName .. ".") then
					UI.close(inviteWindow)
				end
			end)
		end
	end
	UI.open(inviteWindow)
end

ProximityPromptService.PromptTriggered:Connect(function(prompt)
	if prompt.Name == "TradePrompt" then
		openInvites()
	end
end)

local invitePopup = UI.window("Demande d'échange", UDim2.fromOffset(400, 190))
local inviteText = UI.make("TextLabel", {
	Position = UDim2.fromOffset(16, 50), Size = UDim2.new(1, -32, 0, 60), BackgroundTransparency = 1, TextSize = 18, TextWrapped = true,
}, invitePopup)
local inviteFrom = nil
UI.button({
	AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -14), Size = UDim2.fromOffset(180, 44), TextSize = 18,
	Text = "Accepter", BackgroundColor3 = UI.Green,
}, invitePopup, function()
	if inviteFrom then
		UI.feedback(Net.request("TradeAccept", inviteFrom))
	end
	UI.close(invitePopup)
end)

Net.on("TradeInvited", function(userId, name)
	inviteFrom = userId
	inviteText.Text = name .. " veut échanger avec toi. (" .. Social.Trade.InviteSeconds .. " s pour accepter)"
	UI.open(invitePopup)
	FX.sound("pop")
end)

---------------------------------------------------------------- Fenêtre d'échange

local window = UI.window("Échange", UDim2.fromOffset(760, 520))
local partnerLabel = UI.make("TextLabel", {
	Position = UDim2.fromOffset(16, 46), Size = UDim2.new(1, -32, 0, 26), BackgroundTransparency = 1, TextSize = 17,
	TextXAlignment = Enum.TextXAlignment.Left,
}, window)
UI.make("TextLabel", { Position = UDim2.fromOffset(12, 74), Size = UDim2.fromOffset(236, 24), BackgroundTransparency = 1, TextSize = 16, Text = "Ton sac (clic = déposer)" }, window)
UI.make("TextLabel", { Position = UDim2.fromOffset(256, 74), Size = UDim2.fromOffset(236, 24), BackgroundTransparency = 1, TextSize = 16, Text = "Ton offre" }, window)
local theirTitle = UI.make("TextLabel", { Position = UDim2.fromOffset(500, 74), Size = UDim2.fromOffset(248, 24), BackgroundTransparency = 1, TextSize = 16 }, window)
local bagList = scrolling(window, UDim2.fromOffset(12, 100), UDim2.new(0, 236, 1, -170))
local mineList = scrolling(window, UDim2.fromOffset(256, 100), UDim2.new(0, 236, 1, -170))
local theirList = scrolling(window, UDim2.fromOffset(500, 100), UDim2.new(0, 248, 1, -170))

local current = nil -- dernier état reçu
local offerFish, offerEggs = {}, {}

local function sendOffer()
	UI.feedback(Net.request("TradeOffer", offerFish, offerEggs))
end

local function itemText(item): (string, Color3)
	if item.Kind == "Egg" then
		local egg = Eggs.ById[item.EggType]
		return "🥚 " .. egg.name .. (if item.Species then " (" .. FishConfig.ById[item.Species].name .. ")" else ""), egg.color
	end
	local species = FishConfig.ById[item.Species]
	local mutation = item.Mutation and Mutations.ById[item.Mutation]
	local text = species.name .. (if mutation then " · " .. mutation.name else "")
	if item.Value then
		text ..= " · ~" .. Hud.thousands(item.Value) .. " 💰"
	end
	return text, Rarities.ById[species.rarity].color
end

local function itemButton(list, order: number, item, onClick)
	local text, color = itemText(item)
	local button = UI.button({
		Size = UDim2.new(1, -8, 0, 34), TextSize = 14, LayoutOrder = order, Text = text, TextWrapped = true, BackgroundColor3 = UI.Panel,
	}, list, onClick)
	UI.make("UIStroke", { Color = color, Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, button)
end

local readyButton = UI.button({
	AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -200, 1, -14), Size = UDim2.fromOffset(200, 48), TextSize = 18,
}, window, function()
	if not current then
		return
	end
	if current.ReadyMe and current.ReadyThem then
		UI.feedback(Net.request("TradeConfirm"))
	else
		UI.feedback(Net.request("TradeReady"))
	end
end)
UI.button({
	AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -14, 1, -14), Size = UDim2.fromOffset(170, 48), TextSize = 18,
	Text = "Annuler", BackgroundColor3 = UI.Coral,
}, window, function()
	Net.request("TradeCancel")
end)
local statusLabel = UI.make("TextLabel", {
	AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 16, 1, -14), Size = UDim2.new(1, -440, 0, 48), BackgroundTransparency = 1,
	TextSize = 15, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left,
}, window)
local confirmAt = nil -- os.clock() local où « Confirmer » devient possible

local function refresh()
	if not current or not State.data then
		return
	end
	local data = State.data
	partnerLabel.Text = "Échange avec " .. current.Partner .. " · " .. Social.Trade.MaxItems .. " objets max chacun · les favoris 🔒 sont exclus"
	theirTitle.Text = "Offre de " .. current.Partner

	clear(bagList)
	local order = 0
	local now = State.now()
	for uid, fish in data.Fish do
		if not fish.Locked and not table.find(offerFish, uid) then
			order += 1
			itemButton(bagList, order, { Kind = "Fish", Species = fish.Species, Mutation = fish.Mutation,
				Value = if Growth.isAdult(fish, now) then Growth.value(fish) else nil }, function()
				if #offerFish + #offerEggs < Social.Trade.MaxItems then
					table.insert(offerFish, uid)
					sendOffer()
				end
			end)
		end
	end
	for uid, egg in data.Eggs do
		if not table.find(offerEggs, uid) then
			order += 1
			itemButton(bagList, order, { Kind = "Egg", EggType = egg.EggType, Species = egg.Species }, function()
				if #offerFish + #offerEggs < Social.Trade.MaxItems then
					table.insert(offerEggs, uid)
					sendOffer()
				end
			end)
		end
	end

	clear(mineList)
	for i, item in current.Mine do
		itemButton(mineList, i, item, function()
			local list = if item.Kind == "Fish" then offerFish else offerEggs
			local at = table.find(list, item.Uid)
			if at then
				table.remove(list, at)
				sendOffer()
			end
		end)
	end
	clear(theirList)
	for i, item in current.Theirs do
		itemButton(theirList, i, item, function() end)
	end

	local function mark(ready, confirmed)
		return if confirmed then "✅ confirmé" elseif ready then "✔ prêt" else "…"
	end
	statusLabel.Text = "Toi : " .. mark(current.ReadyMe, current.ConfirmedMe) .. "   ·   " .. current.Partner .. " : " .. mark(current.ReadyThem, current.ConfirmedThem)
	if current.ReadyMe and current.ReadyThem then
		local left = math.ceil((confirmAt or 0) - os.clock())
		readyButton.Text = if current.ConfirmedMe then "En attente…" elseif left > 0 then "Confirmer (" .. left .. ")" else "Confirmer"
		readyButton.BackgroundColor3 = if left <= 0 and not current.ConfirmedMe then UI.Green else UI.Grey
	else
		readyButton.Text = if current.ReadyMe then "En attente…" else "Prêt"
		readyButton.BackgroundColor3 = if current.ReadyMe then UI.Grey else UI.Green
	end
end

Net.on("TradeState", function(state)
	current = state
	if not state then
		table.clear(offerFish)
		table.clear(offerEggs)
		UI.close(window)
		return
	end
	-- L'offre affichée est celle du serveur : on s'aligne dessus.
	table.clear(offerFish)
	table.clear(offerEggs)
	for _, item in state.Mine do
		table.insert(if item.Kind == "Fish" then offerFish else offerEggs, item.Uid)
	end
	confirmAt = if state.ConfirmIn then os.clock() + state.ConfirmIn else nil
	UI.close(inviteWindow)
	UI.open(window)
	refresh()
end)

-- Compte à rebours du bouton « Confirmer »
task.spawn(function()
	while true do
		if current and current.ReadyMe and current.ReadyThem and window.Visible then
			refresh()
		end
		task.wait(0.5)
	end
end)

return {}
