-- Inventaire de base : onglet Poissons (aquarium + sac : placer, ranger, vendre, verrouiller) et onglet Œufs.
-- Toutes les actions passent par le serveur, qui revérifie tout.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local AquariumConfig = require(Shared.Config.Aquarium)
local Bonuses = require(Shared.Bonuses)
local Eggs = require(Shared.Config.Eggs)
local FishConfig = require(Shared.Config.Fish)
local Mutations = require(Shared.Config.Mutations)
local Rarities = require(Shared.Config.Rarities)
local Format = require(Shared.Format)
local Growth = require(Shared.Growth)
local Net = require(Shared.Net)
local Util = require(Shared.Util)
local FX = require(script.Parent.FX)
local Hud = require(script.Parent.Hud)
local State = require(script.Parent.State)
local UI = require(script.Parent.UI)

local window = UI.window("Inventaire", UDim2.fromOffset(720, 460))
local tab = "Fish"

local header = UI.make("TextLabel", {
	Position = UDim2.fromOffset(290, 56), Size = UDim2.new(1, -302, 0, 40), BackgroundTransparency = 1,
	TextXAlignment = Enum.TextXAlignment.Right, TextSize = 16, TextColor3 = Color3.fromRGB(200, 225, 245),
}, window)
local list = UI.make("ScrollingFrame", {
	Position = UDim2.fromOffset(12, 104), Size = UDim2.new(1, -24, 1, -116), BackgroundTransparency = 1,
	CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollBarThickness = 6,
}, window)
UI.make("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, list)

local refresh -- défini plus bas

local tabButtons = {}
for i, def in { { "Fish", "🐟 Poissons" }, { "Eggs", "🥚 Œufs" } } do
	tabButtons[def[1]] = UI.button({
		Position = UDim2.fromOffset(12 + (i - 1) * 138, 56), Size = UDim2.fromOffset(130, 40), TextSize = 18, Text = def[2],
	}, window, function()
		tab = def[1]
		refresh()
	end)
end

local function row(order: number, color: Color3, title: string, subtitle: string): Frame
	local frame = UI.make("Frame", { Size = UDim2.new(1, -8, 0, 64), BackgroundColor3 = UI.Panel, LayoutOrder = order }, list)
	UI.make("Frame", { Position = UDim2.fromOffset(10, 12), Size = UDim2.fromOffset(40, 40), BackgroundColor3 = color }, frame)
	UI.make("TextLabel", {
		Position = UDim2.fromOffset(60, 6), Size = UDim2.new(1, -420, 0, 28), BackgroundTransparency = 1,
		TextXAlignment = Enum.TextXAlignment.Left, TextSize = 20, Text = title, RichText = true,
	}, frame)
	UI.make("TextLabel", {
		Position = UDim2.fromOffset(60, 34), Size = UDim2.new(1, -420, 0, 22), BackgroundTransparency = 1,
		TextXAlignment = Enum.TextXAlignment.Left, TextSize = 14, TextColor3 = Color3.fromRGB(200, 225, 245), Text = subtitle,
	}, frame)
	return frame
end

-- Bouton d'action en bout de ligne, numéroté de droite à gauche.
local function action(frame: Frame, index: number, width: number, text: string, color: Color3, onClick)
	UI.button({
		AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10 - (index - 1) * 96, 0.5, 0),
		Size = UDim2.fromOffset(width, 44), BackgroundColor3 = color, TextSize = 15, Text = text,
	}, frame, onClick)
end

-- Petit bouton icône à gauche des actions (slot 1 = le plus à droite).
local function iconButton(frame: Frame, slot: number, text: string, color: Color3, onClick)
	UI.button({
		AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -298 - (slot - 1) * 50, 0.5, 0),
		Size = UDim2.fromOffset(44, 44), BackgroundColor3 = color, TextSize = 20, Text = text,
	}, frame, onClick)
end

-- Fenêtre de surnom (filtré par le serveur)
local renameWindow = UI.window("Surnom", UDim2.fromOffset(380, 190))
local renameBox = UI.make("TextBox", {
	Position = UDim2.fromOffset(20, 56), Size = UDim2.new(1, -40, 0, 44), BackgroundColor3 = UI.Panel, TextSize = 18,
	PlaceholderText = "Surnom (vide = retirer)", ClearTextOnFocus = false, Text = "",
}, renameWindow)
local renameUid = nil
UI.button({
	AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -14), Size = UDim2.fromOffset(160, 44), TextSize = 18,
	Text = "Valider", BackgroundColor3 = UI.Green,
}, renameWindow, function()
	if renameUid and UI.feedback(Net.request("RenameFish", renameUid, renameBox.Text), "Surnom enregistré !") then
		UI.close(renameWindow)
	end
end)

local function fishRows(data)
	local now = State.now()
	local entries = {}
	for uid, fish in data.Fish do
		table.insert(entries, { uid = uid, fish = fish, species = FishConfig.ById[fish.Species] })
	end
	-- Aquarium d'abord, puis rareté décroissante, puis nom
	table.sort(entries, function(a, b)
		if a.fish.Location ~= b.fish.Location then
			return a.fish.Location == "Aquarium"
		end
		local ra, rb = Rarities.ById[a.species.rarity].order, Rarities.ById[b.species.rarity].order
		if ra ~= rb then
			return ra > rb
		end
		return a.species.name < b.species.name
	end)

	local inAquarium = 0
	for order, e in entries do
		local fish, species = e.fish, e.species
		local rarity = Rarities.ById[species.rarity]
		local adult = Growth.isAdult(fish, now)
		local here = fish.Location == "Aquarium"
		if here then
			inAquarium += 1
		end
		local state = if adult then "Adulte" elseif here then "Adulte dans " .. Format.duration(Growth.remaining(fish, now))
			else Growth.stage(fish, now).name .. " · croissance en pause"
		local mutation = fish.Mutation and Mutations.ById[fish.Mutation]
		local frame = row(order, if mutation then mutation.color else species.color,
			string.format('%s%s  <font color="#%s" size="14">%s</font>%s', if fish.Locked then "🔒 " else "",
				fish.Nickname or species.name, rarity.color:ToHex(), rarity.name,
				if mutation then string.format(' <font color="#%s" size="14">%s</font>', mutation.color:ToHex(), mutation.name) else ""),
			(if here then "Aquarium · " else "Sac · ") .. state)

		local canSell = adult and not fish.Locked
		action(frame, 1, 90, if canSell then "+" .. Hud.thousands(Growth.value(fish)) .. " 💰" else "Vendre",
			if canSell then UI.Green else UI.Grey, function()
				local response = Net.request("SellFish", e.uid)
				if UI.feedback(response, if response.ok then species.name .. " vendu : +" .. Hud.thousands(response.amount) .. " 💰" else nil) then
					FX.coins(6)
				end
			end)
		action(frame, 2, 90, if here then "Ranger" else "Placer", UI.Dark, function()
			UI.feedback(Net.request("MoveFish", e.uid, if here then "Inventory" else "Aquarium"))
		end)
		action(frame, 3, 90, if fish.Locked then "Déverr." else "Verrouiller", UI.Dark, function()
			UI.feedback(Net.request("LockFish", e.uid, not fish.Locked))
		end)
		iconButton(frame, 1, "✏️", UI.Dark, function()
			renameUid = e.uid
			renameBox.Text = fish.Nickname or ""
			UI.open(renameWindow)
		end)
		local isPet = data.Pet == e.uid
		iconButton(frame, 2, "🐾", if isPet then UI.Green else UI.Dark, function()
			UI.feedback(Net.request("EquipPet", if isPet then nil else e.uid), if isPet then "Compagnon rangé." else species.name .. " t'accompagne !")
		end)
	end
	header.Text = string.format("Aquarium %d/%d · Sac %d/%d", inAquarium, Bonuses.fishSlots(data),
		#entries - inAquarium, Bonuses.inventorySlots(data))
	return #entries
end

local function eggRows(data)
	local byType = {}
	for _, egg in data.Eggs do
		byType[egg.EggType] = (byType[egg.EggType] or 0) + 1
	end
	local shown = 0
	for order, egg in Eggs.List do
		local n = byType[egg.id]
		if n then
			shown += 1
			row(order, egg.color, string.format("%s  ×%d", egg.name, n),
				"Éclosion en " .. Format.duration(egg.incubateSeconds / Growth.TimeScale) .. " · pose-le dans un incubateur de ton aquarium")
		end
	end
	header.Text = string.format("Œufs %d/%d", Util.count(data.Eggs), AquariumConfig.EggSlots)
	return shown
end

function refresh()
	if not window.Visible or not State.data then
		return
	end
	for _, child in list:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
	for id, button in tabButtons do
		button.BackgroundColor3 = if id == tab then UI.Green else UI.Panel
	end
	local shown = if tab == "Fish" then fishRows(State.data) else eggRows(State.data)
	if shown == 0 then
		UI.make("TextLabel", {
			Size = UDim2.new(1, -8, 0, 60), BackgroundTransparency = 1, TextSize = 18, TextWrapped = true,
			Text = if tab == "Fish" then "Aucun poisson : fais éclore un œuf !" else "Aucun œuf : achète-en à la Couveuse de Perla.",
		}, list)
	end
end

State.changed.Event:Connect(refresh)
-- Les comptes à rebours de croissance avancent même sans changement de données.
task.spawn(function()
	while true do
		task.wait(5)
		refresh()
	end
end)

Hud.addButton("🎒 Inventaire", 2, function()
	UI.toggle(window)
	refresh()
end, "bag")

return {}
