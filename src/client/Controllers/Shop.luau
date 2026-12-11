-- Boutique (construite avec les composants de references/figma/01-systeme-composants.png) : une fenêtre, onglets CANNES / AQUARIUM / VENTE,
-- porte-monnaie dans l'en-tête. L'en-tête change de couleur avec l'onglet (cyan, vert, orange).
--   CANNES   : à gauche la canne choisie en grand sur son socle, son nom en dégradé, pastilles CHANCE et TOUCHE, « 1 sur X »
--              par rareté avec cette canne et le bouton prix ; à droite une grille 4 + 3 de cartes canne.
--   AQUARIUM : AVANT > APRÈS de l'agrandissement, jauge de places, bouton AMÉLIORER avec le prix.
--   VENTE    : poissons du sac par rareté, VENDRE LES COMMUNS, ouvrir l'inventaire.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Format = require(Shared.Format)
local GameConfig = require(Shared.GameConfig)
local Net = require(Shared.Net)
local Odds = require(Shared.Odds)
local AquariumFx = require(script.Parent.AquariumFx)
local Hud = require(script.Parent.Hud)
local Preview = require(script.Parent.Preview)
local RodShowcase = require(script.Parent.RodShowcase)
local State = require(script.Parent.State)
local Tween = require(script.Parent.Tween)
local UIKit = require(script.Parent.UIKit)

local Shop = {}

local make = UIKit.make
local hex = UIKit.hex
local Rods = GameConfig.Rods
local Levels = GameConfig.Aquarium.Levels

local TABS = {
	Rods = { header = "header", title = "BOUTIQUE", icon = "Shop" },
	Aquarium = { header = "green", title = "AQUARIUM", icon = "Aquarium" },
	Sell = { header = "orange", title = "VENTE", icon = "Coin" },
}

local pages = {}
local refreshPage
local window
window = UIKit.window({
	title = "BOUTIQUE", icon = "Shop", size = Vector2.new(1560, 880),
	tabs = { { id = "Rods", text = "CANNES" }, { id = "Aquarium", text = "AQUARIUM" }, { id = "Sell", text = "VENTE" } },
	onTab = function(id)
		local tab = TABS[id]
		window:setHeader(tab.header, tab.title, tab.icon)
		for pageId, page in pages do
			page.Visible = pageId == id
		end
		refreshPage(id, true)
	end,
})

-- porte-monnaie dans l'en-tête
local walletBody = UIKit.pill(window.header, { size = UDim2.fromOffset(330, 66), anchor = Vector2.new(1, 0.5), position = UDim2.new(1, -110, 0.5, 0), lip = 5 })
UIKit.coin(walletBody, 70, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(14, 33) })
local walletLabel = UIKit.text(walletBody, "0", 38, { Position = UDim2.fromOffset(62, 0), Size = UDim2.new(1, -76, 1, 0), TextXAlignment = Enum.TextXAlignment.Left })
local walletCounter = UIKit.counter(walletLabel, Format.thousands)

local function page(id: string)
	local f = make("Frame", { Name = id, Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Visible = false }, window.content)
	pages[id] = f
	return f
end

local pedestal = Preview.pedestal

---------------------------------------------------------------- Onglet CANNES

local rodsPage = page("Rods")
local selectedRod = Rods[2]

-- Panneau de gauche
local left = make("Frame", { Name = "Detail", Position = UDim2.fromOffset(22, 20), Size = UDim2.new(0, 500, 1, -40), BackgroundTransparency = 1 }, rodsPage)
local stage = make("Frame", { Name = "Stage", Size = UDim2.new(1, 0, 0, 300), BackgroundColor3 = UIKit.Ink, BackgroundTransparency = 0.35, ClipsDescendants = true }, left)
UIKit.corner(stage, 28)
local stageView = make("Frame", { Name = "View", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 }, stage)
-- Canne de Lave et mieux : elles ouvrent le volcan (portail du village) et ses poissons de lave
local LAVA = GameConfig.RodsById[GameConfig.Map.LavaPool.Rod]
local lavaSpecies = 0
for _, species in GameConfig.Fish do
	if species.pool == "Lava" then
		lavaSpecies += 1
	end
end
local volcanoBadge, volcanoHolder = UIKit.panel(left, { color = "orange", size = UDim2.fromOffset(330, 48), anchor = Vector2.new(0, 0), position = UDim2.fromOffset(-10, -8),
	radius = 18, stroke = 4, lip = 5, rotation = -4 })
UIKit.text(volcanoBadge, string.format("🌋 OUVRE LE VOLCAN · %d ESPÈCES", lavaSpecies), 24, { title = true, Size = UDim2.fromScale(1, 1) })
local nameLabel = UIKit.text(left, "", 54, { title = true, Position = UDim2.fromOffset(0, 312), Size = UDim2.new(1, 0, 0, 62), TextScaled = true })
make("UITextSizeConstraint", { MaxTextSize = 54 }, nameLabel)
local statRow = make("Frame", { Name = "Stats", Position = UDim2.fromOffset(0, 384), Size = UDim2.new(1, 0, 0, 62), BackgroundTransparency = 1 }, left)
local luckBody = UIKit.panel(statRow, { color = "orange", size = UDim2.fromOffset(240, 56), radius = 22, stroke = 4, lip = 6 })
local luckLabel = UIKit.text(luckBody, "", 28, { title = true, Size = UDim2.fromScale(1, 1) })
local speedBody = UIKit.panel(statRow, { color = "blue", size = UDim2.fromOffset(240, 56), position = UDim2.fromOffset(260, 0), radius = 22, stroke = 4, lip = 6 })
local speedLabel = UIKit.text(speedBody, "", 28, { title = true, Size = UDim2.fromScale(1, 1) })
local oddsGrid = make("Frame", { Name = "Odds", Position = UDim2.fromOffset(0, 456), Size = UDim2.new(1, 0, 0, 132), BackgroundTransparency = 1 }, left)
make("UIGridLayout", { CellSize = UDim2.fromOffset(245, 40), CellPadding = UDim2.fromOffset(10, 6), SortOrder = Enum.SortOrder.LayoutOrder }, oddsGrid)
local oddsLabels = {}
for i = 1, #GameConfig.Rarities do
	local rarity = GameConfig.Rarities[i]
	local cell = make("Frame", { BackgroundTransparency = 1, LayoutOrder = i }, oddsGrid)
	UIKit.rarityTag(cell, rarity.id, 26, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromScale(0, 0.5) })
	oddsLabels[rarity.id] = UIKit.text(cell, "", 26, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.fromScale(1, 0.5), Size = UDim2.fromOffset(92, 32),
		TextXAlignment = Enum.TextXAlignment.Right, TextScaled = true })
	make("UITextSizeConstraint", { MaxTextSize = 26 }, oddsLabels[rarity.id])
end
local mainButton

-- Grille 4 + 3
local grid = make("Frame", { Name = "Grid", Position = UDim2.fromOffset(548, 20), Size = UDim2.new(1, -570, 1, -40), BackgroundTransparency = 1 }, rodsPage)
local CARD_W, CARD_H, GAP = 218, 322, 18
local rodCards = {} -- [rodId] = { holder, body, button }

local function rodAction(rod)
	local data = State.data
	if not data then
		return
	end
	if data.Rods[rod.id] then
		if data.Rod ~= rod.id and UIKit.check(Net.request("EquipRod", rod.id)) then
			window:close()
			RodShowcase.present(rod.id, true)
		end
	else
		local response = Net.request("BuyRod", rod.id)
		if UIKit.check(response) then
			window:close()
			RodShowcase.present(rod.id)
		end
	end
end

-- Bouton d'une canne : ÉQUIPÉE (bleu) / ÉQUIPER (violet) / prix (vert, pièce) / grisé si trop cher.
local function styleRodButton(button, rod, data)
	if data.Rod == rod.id then
		button:setColor("blue")
		button:setEnabled(true)
		button:setText("ÉQUIPÉE")
		button:showIcon(false)
	elseif data.Rods[rod.id] then
		button:setColor("purple")
		button:setEnabled(true)
		button:setText("ÉQUIPER")
		button:showIcon(false)
	else
		button:setColor("green")
		button:setPrice(rod.price)
		button:setEnabled(data.Coins >= rod.price)
	end
end

local selectRod
for i, rod in Rods do
	local row, col = if i <= 4 then 0 else 1, if i <= 4 then i - 1 else i - 5
	local x = col * (CARD_W + GAP) + (if row == 1 then (CARD_W + GAP) / 2 else 0)
	local holder = make("Frame", { Name = rod.id, Position = UDim2.fromOffset(x, row * (CARD_H + 28)), Size = UDim2.fromOffset(CARD_W, CARD_H), BackgroundTransparency = 1 }, grid)
	local body = UIKit.panel(holder, { color = "card", size = UDim2.fromScale(1, 1), radius = 26, stroke = 5, lip = 8, shine = false })
	local view = make("Frame", { Name = "View", Position = UDim2.fromOffset(8, 8), Size = UDim2.new(1, -16, 0, 196), BackgroundTransparency = 1, ClipsDescendants = true }, body)
	pedestal(view, rod, 132)
	UIKit.text(body, Format.upper(rod.short), 30, { title = true, Position = UDim2.fromOffset(4, 210), Size = UDim2.new(1, -8, 0, 36) })
	-- pastille de chance inclinée, dans le coin de la carte (dépassant du cadre, la grille la coupait)
	local luck = UIKit.panel(holder, { color = "orange", size = UDim2.fromOffset(92, 42), anchor = Vector2.new(0.5, 0.5), position = UDim2.new(1, -52, 0, 30),
		radius = 16, stroke = 4, lip = 5, rotation = 10 })
	UIKit.text(luck, "×" .. tostring(rod.luck):gsub("%.", ","), 26, { title = true, Size = UDim2.fromScale(1, 1) })
	local button = UIKit.button(body, { text = "", textSize = 26, color = "green", size = UDim2.new(1, -28, 0, 58), position = UDim2.new(0, 14, 1, -76), onClick = function()
		rodAction(rod)
	end, onDisabled = function()
		selectRod(rod)
		UIKit.notify("Pas assez de pièces !", "error")
	end })
	button.icon = UIKit.icon(button.body.Row, "Coin", 32, { LayoutOrder = 1, Visible = false })
	local hit = make("TextButton", { Name = "Select", Text = "", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 1, -84) }, holder)
	UIKit.pressable(holder, hit, function()
		UIKit.sound("click")
		selectRod(rod)
	end)
	rodCards[rod.id] = { holder = holder, body = body, button = button }
end

-- Bouton principal (panneau de gauche)
mainButton = UIKit.button(left, { text = "", textSize = 40, color = "green", size = UDim2.new(1, 0, 0, 84), anchor = Vector2.new(0, 1), position = UDim2.new(0, 0, 1, -6),
	shine = true, onClick = function()
		rodAction(selectedRod)
	end, onDisabled = function()
		UIKit.notify("Pas assez de pièces !", "error")
	end })
mainButton.icon = UIKit.icon(mainButton.body.Row, "Coin", 52, { LayoutOrder = 1, Visible = false })

local currentStage = nil
function selectRod(rod)
	local changed = rod ~= selectedRod or currentStage == nil
	selectedRod = rod
	for id, card in rodCards do
		local on = id == rod.id
		card.body.UIStroke.Color = if on then rod.glow else UIKit.Ink
		card.body.UIStroke.Thickness = if on then 7 else 5
	end
	if changed then
		if currentStage then
			currentStage:Destroy()
		end
		currentStage = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 }, stageView)
		pedestal(currentStage, rod, 280)
		Tween.pop(currentStage, 0, 1.06)
		nameLabel.Text = Format.upper(rod.name)
		local face = nameLabel.Face
		local old = face:FindFirstChildOfClass("UIGradient")
		if old then
			old:Destroy()
		end
		UIKit.gradient(face, { rod.glow:Lerp(UIKit.White, 0.55), rod.glow })
		Tween.punch(nameLabel, 1.12, 0.3)
	end
	luckLabel.Text = "CHANCE ×" .. tostring(rod.luck):gsub("%.", ",")
	speedLabel.Text = string.format("TOUCHE -%d %%", math.floor((1 - rod.speed) * 100 + 0.5))
	local chances = Odds.rarityChances(rod)
	for id, label in oddsLabels do
		label.Text = Format.oneIn(Odds.oneIn(chances[id]))
	end
	volcanoHolder.Visible = rod.order >= LAVA.order
	local data = State.data
	if data then
		styleRodButton(mainButton, rod, data)
	end
end

local function refreshRods()
	local data = State.data
	for _, rod in Rods do
		styleRodButton(rodCards[rod.id].button, rod, data)
	end
	selectRod(selectedRod)
end

-- Canne à mettre en avant : la prochaine non possédée (sinon l'équipée).
local function nextRod()
	local data = State.data
	for _, rod in Rods do
		if not data.Rods[rod.id] then
			return rod
		end
	end
	return GameConfig.RodsById[data.Rod]
end

---------------------------------------------------------------- Onglet AQUARIUM

local aquaPage = page("Aquarium")
local aquaCompare = UIKit.beforeAfter(aquaPage, { size = UDim2.new(1, -120, 0, 440), position = UDim2.fromOffset(60, 34), boxWidth = 470 })
local placesBar = UIKit.bar(aquaPage, { size = UDim2.fromOffset(760, 46), anchor = Vector2.new(0.5, 0), position = UDim2.new(0.5, 0, 0, 506), color = "aqua", radius = 23,
	stroke = 5, textSize = 28 })
local aquaBuy = UIKit.button(aquaPage, { text = "AMÉLIORER", textSize = 44, color = "green", size = UDim2.fromOffset(520, 96), anchor = Vector2.new(0.5, 1),
	position = UDim2.new(0.5, 0, 1, -28), shine = true, onClick = function()
		local data = State.data
		local level = data.Aquarium.Level
		AquariumFx.pending = true -- le changement de niveau lancera la cinématique
		local response = Net.request("UpgradeAquarium")
		if UIKit.check(response) then
			window:close()
			AquariumFx.wait()
			-- retour à la boutique : AVANT (ancien niveau) > APRÈS (nouveau), puis la validation
			Shop.open("Aquarium")
			Shop.onUpgraded(level + 1, aquaCompare)
		else
			AquariumFx.pending = false
		end
	end, onDisabled = function()
		UIKit.notify("Pas assez de pièces !", "error")
	end })
-- pastille de prix à droite du bouton (elle chevauchait son coin)
local buyPrice = UIKit.pill(aquaBuy.body, { size = UDim2.fromOffset(180, 50), anchor = Vector2.new(0, 0.5), position = UDim2.new(1, 24, 0.5, 0), lip = 4, stroke = 4,
	rotation = 6 })
UIKit.coin(buyPrice, 52, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(10, 25) })
local buyPriceLabel = UIKit.text(buyPrice, "", 30, { Position = UDim2.fromOffset(40, 0), Size = UDim2.new(1, -46, 1, 0) })

-- Petit bassin dessiné en 2D (taille selon le niveau) avec ses éléments.
local function tankScene(level: number)
	local def = Levels[level]
	return function(scene: Frame)
		local w = 200 + (def.tank.X - 14) * 9
		local tank = make("Frame", { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -8), Size = UDim2.fromOffset(w, 84 + (def.tank.Y - 8) * 5),
			BackgroundColor3 = UIKit.White }, scene)
		UIKit.corner(tank, 8)
		UIKit.stroke(tank, 4)
		make("UIGradient", { Rotation = 90, Color = ColorSequence.new(hex(0x7FD8FF), hex(0x1C6BE0)) }, tank)
		local sand = make("Frame", { AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, 14), BackgroundColor3 = hex(0xF2D28B),
			BorderSizePixel = 0 }, tank)
		UIKit.corner(sand, 6)
		-- un élément par décor acquis jusqu'à ce niveau
		local n = 0
		for l = 1, level do
			for _, d in Levels[l].decor do
				n += 1
				local color = ({ hex(0x5BE36B), hex(0x8A93A6), hex(0xFF6FA8), hex(0xB45CFF), hex(0x4DC9FF), hex(0xFFC93C) })[n % 6 + 1]
				local blob = make("Frame", { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new((n * 0.137) % 0.84 + 0.08, 0, 1, -8),
					Size = UDim2.fromOffset(12 + (n % 3) * 4, 18 + (n % 4) * 8), BackgroundColor3 = color }, tank)
				UIKit.corner(blob, 6)
				make("UIStroke", { Thickness = 2, Color = UIKit.Ink }, blob)
			end
		end
		local fish = UIKit.icon(tank, "Fish", 34, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.4, 0.4) })
		Tween.every(fish, function(t)
			fish.Position = UDim2.fromScale(0.5 + math.sin(t * 0.9) * 0.3, 0.4 + math.sin(t * 2) * 0.05)
			fish.Rotation = math.cos(t * 0.9) * -6
		end)
	end
end

local function levelBox(level: number, isNext: boolean?)
	local l = Levels[level]
	-- revenu des poissons placés actuellement, recalculé avec le multiplicateur de ce niveau (ce que le joueur gagne vraiment)
	local data = State.data
	local current = Levels[data.Aquarium.Level] or Levels[1]
	local base = Odds.aquariumIncome(data) / current.income
	local prev = Levels[level - 1]
	local lines = {
		{ "Places", tostring(l.capacity) .. (if isNext and prev then string.format(" (+%d)", l.capacity - prev.capacity) else ""), isNext },
		{ "Revenu", "×" .. tostring(l.income):gsub("%.", ","), isNext },
		{ "Tes poissons", "+" .. Format.rate(base * l.income) .. " /s", isNext },
	}
	if isNext then
		local names = {}
		for _, d in l.decor do
			table.insert(names, GameConfig.DecorNames[d] or d)
		end
		table.insert(lines, { "Nouveau", "NOUVEAU : " .. Format.upper(table.concat(names, ", ")), true, wide = true })
	end
	return { title = if isNext then "APRÈS" else "AVANT", lines = lines, scene = tankScene(level) }
end

-- Niveau maximum : la case APRÈS l'annonce au lieu de rester vide.
local function maxBox(level: number)
	return { title = "MAX", lines = { { "", "NIVEAU MAXIMUM ATTEINT !", true, wide = true }, { "", "TON AQUARIUM EST AU PLUS GRAND", false, wide = true } },
		scene = tankScene(level) }
end

local function refreshAquarium(opening: boolean?)
	local data = State.data
	local level = data.Aquarium.Level
	local nextLevel = Levels[level + 1]
	if opening then
		aquaCompare:set(levelBox(level), if nextLevel then levelBox(level + 1, true) else maxBox(level))
	end
	local used, capacity = Odds.slots(data)
	placesBar:set(used / capacity, string.format("%d / %d places", used, capacity))
	aquaBuy.holder.Visible = nextLevel ~= nil
	if nextLevel then
		buyPriceLabel.Text = Format.number(nextLevel.price)
		aquaBuy:setEnabled(data.Coins >= nextLevel.price)
	end
end

-- Après la cinématique d'agrandissement (AquariumFx) : AVANT glisse, APRÈS prend sa place, confettis.
function Shop.onUpgraded(newLevel: number, compare)
	compare:set(levelBox(newLevel - 1), levelBox(newLevel, true))
	local nextAfter = if Levels[newLevel + 1] then levelBox(newLevel + 1, true) else maxBox(newLevel)
	compare:play(levelBox(newLevel), nextAfter)
	UIKit.notify("Aquarium agrandi au niveau " .. newLevel .. " !", "reward", { icon = "Aquarium" })
end

---------------------------------------------------------------- Onglet VENTE

local sellPage = page("Sell")
local sellRows = make("Frame", { Name = "Rows", Position = UDim2.fromOffset(60, 34), Size = UDim2.new(1, -120, 0, 440), BackgroundTransparency = 1 }, sellPage)
make("UIListLayout", { Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder }, sellRows)
local sellLabels = {}
for i, rarity in GameConfig.Rarities do
	local row = UIKit.pill(sellRows, { size = UDim2.new(1, 0, 0, 62), lip = 5, stroke = 4, radius = 24 })
	row.Parent.LayoutOrder = i
	UIKit.rarityTag(row, rarity.id, 40, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 18, 0.5, 0) })
	local count = UIKit.text(row, "", 32, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 330, 0.5, 0), Size = UDim2.fromOffset(300, 40),
		TextXAlignment = Enum.TextXAlignment.Left })
	local value = UIKit.text(row, "", 34, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -24, 0.5, 0), Size = UDim2.fromOffset(300, 40),
		TextXAlignment = Enum.TextXAlignment.Right, color = UIKit.Gold })
	local coin = UIKit.coin(row, 40, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -24, 0.5, 0) })
	sellLabels[rarity.id] = { count = count, value = value, coin = coin }
end
UIKit.button(sellPage, { text = "VENDRE LES COMMUNS", textSize = 38, color = "orange", size = UDim2.fromOffset(560, 92), anchor = Vector2.new(1, 1),
	position = UDim2.new(0.5, -14, 1, -28), shine = true, onClick = function(self)
		local response = Net.request("SellCommons")
		if UIKit.check(response) then
			local h = self.holder
			Hud.coinBurst(h.AbsolutePosition + h.AbsoluteSize / 2, response.coins)
			UIKit.notify(Format.sold(response.count, response.coins), "reward")
		end
	end })
UIKit.button(sellPage, { text = "OUVRIR L'INVENTAIRE", textSize = 38, color = "blue", size = UDim2.fromOffset(560, 92), anchor = Vector2.new(0, 1),
	position = UDim2.new(0.5, 14, 1, -28), onClick = function()
		window:close()
		task.delay(0.2, function()
			require(script.Parent.Inventory).open()
		end)
	end })

local function refreshSell()
	local data = State.data
	local placed = {}
	for _, uid in data.Aquarium.Fish do
		placed[uid] = true
	end
	local counts, values = {}, {}
	for uid, fish in data.Inventory do
		local species = GameConfig.FishById[fish.Species]
		if species and not placed[uid] then
			counts[species.rarity] = (counts[species.rarity] or 0) + 1
			values[species.rarity] = (values[species.rarity] or 0) + Odds.value(fish)
		end
	end
	for id, labels in sellLabels do
		local n = counts[id] or 0
		labels.count.Text = string.format("%d poisson%s", n, if n > 1 then "s" else "")
		labels.value.Text = if n > 0 then Format.thousands(values[id]) else "-"
		-- pièce à droite, le montant juste à sa gauche
		labels.coin.Visible = n > 0
		labels.value.Position = UDim2.new(1, if n > 0 then -72 else -24, 0.5, 0)
	end
end

---------------------------------------------------------------- Ouverture

function refreshPage(id: string, opening: boolean?)
	if not State.data then
		return
	end
	walletCounter:set(State.data.Coins, opening)
	if id == "Rods" then
		refreshRods()
		if opening then
			local list = {}
			for _, rod in Rods do
				table.insert(list, rodCards[rod.id].holder)
			end
			UIKit.cascade(list)
		end
	elseif id == "Aquarium" then
		refreshAquarium(opening)
		if opening then
			Tween.pop(aquaCompare.before.holder, 0)
			Tween.pop(aquaCompare.arrow, 0.08)
			Tween.pop(aquaCompare.after.holder, 0.16)
		end
	elseif id == "Sell" then
		refreshSell()
		if opening then
			local rows = {}
			for _, child in sellRows:GetChildren() do
				if child:IsA("GuiObject") then
					table.insert(rows, child)
				end
			end
			UIKit.cascade(rows)
		end
	end
end

State.watch(function()
	if window:isOpen() and window.tab then
		refreshPage(window.tab, false)
	end
end)

function Shop.open(tab: string, rodId: string?)
	if State.data then
		selectedRod = if rodId then GameConfig.RodsById[rodId] else nextRod()
	end
	window:open()
	window:selectTab(tab)
end

Hud.bind("Shop", function()
	if window:isOpen() then
		window:close()
	else
		Shop.open("Rods")
	end
end)
Hud.bind("Rods", function()
	Shop.open("Rods")
end)
Hud.bind("Aquarium", function()
	Shop.open("Aquarium")
end)

return Shop
