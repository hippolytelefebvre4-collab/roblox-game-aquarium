-- Inventaire (composants de references/figma/01-systeme-composants.png) : grille de cartes poisson, jauge « x / 100 »,
-- tri Rareté / Valeur / Poids, barre d'actions : PLACER DANS L'AQUARIUM (bleu), VENDRE (vert), VENDRE LES COMMUNS (orange).
-- Les poissons placés restent visibles (étiquette « AQUARIUM ») et peuvent être retirés. Les pièces volent à chaque vente.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Format = require(Shared.Format)
local GameConfig = require(Shared.GameConfig)
local Net = require(Shared.Net)
local Odds = require(Shared.Odds)
local AquariumFx = require(script.Parent.AquariumFx)
local Hud = require(script.Parent.Hud)
local Preview = require(script.Parent.Preview)
local State = require(script.Parent.State)
local Tween = require(script.Parent.Tween)
local UIKit = require(script.Parent.UIKit)

local Inventory = {}

local make = UIKit.make

local window = UIKit.window({ title = "INVENTAIRE", icon = "Bag", size = Vector2.new(1560, 880), header = "green" })
local content = window.content

---------------------------------------------------------------- Barre du haut : jauge et tri

local gauge = UIKit.bar(content, { size = UDim2.fromOffset(420, 52), position = UDim2.fromOffset(66, 22), color = "green", radius = 26, stroke = 5, textSize = 30 })
UIKit.icon(gauge.holder, "Bag", 76, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0, 0, 0.5, -4), Rotation = -8 })
UIKit.button(content, { text = "COLLECTION", textSize = 28, color = "purple", size = UDim2.fromOffset(250, 58), position = UDim2.fromOffset(512, 20),
	icon = "Fish", onClick = function()
		window:close()
		require(script.Parent.Collection).open()
	end })
local sortMode = "rarity"
local sortButtons = {}
local refresh
local SORTS = { { "rarity", "RARETÉ" }, { "value", "VALEUR" }, { "weight", "POIDS" } }
UIKit.text(content, "TRIER :", 30, { title = true, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -612, 0, 30), Size = UDim2.fromOffset(140, 40),
	TextXAlignment = Enum.TextXAlignment.Right })
for i, s in SORTS do
	sortButtons[s[1]] = UIKit.button(content, { text = s[2], textSize = 28, color = if i == 1 then "tabOn" else "tabOff", size = UDim2.fromOffset(180, 58),
		anchor = Vector2.new(1, 0), position = UDim2.new(1, -28 - (3 - i) * 196, 0, 20), onClick = function()
			sortMode = s[1]
			for id, btn in sortButtons do
				btn:setColor(if id == sortMode then "tabOn" else "tabOff")
			end
			refresh(true)
		end })
end

---------------------------------------------------------------- Grille

local scroll = make("ScrollingFrame", { Name = "Grid", Position = UDim2.fromOffset(16, 96), Size = UDim2.new(1, -32, 1, -228), BackgroundTransparency = 1,
	ScrollBarThickness = 12, ScrollBarImageColor3 = UIKit.hex(0xFFD84A), CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y,
	BorderSizePixel = 0, ScrollingDirection = Enum.ScrollingDirection.Y }, content)
make("UIGridLayout", { CellSize = UDim2.fromOffset(220, 290), CellPadding = UDim2.fromOffset(24, 40), SortOrder = Enum.SortOrder.LayoutOrder,
	HorizontalAlignment = Enum.HorizontalAlignment.Left }, scroll)
make("UIPadding", { PaddingTop = UDim.new(0, 30), PaddingBottom = UDim.new(0, 20), PaddingLeft = UDim.new(0, 6) }, scroll) -- la carte choisie grossit : sans marge son bord gauche était rogné
local emptyLabel = UIKit.text(content, "Pas encore de poisson : va pêcher !", 44, { title = true, Position = UDim2.fromOffset(0, 300), Size = UDim2.new(1, 0, 0, 60),
	Visible = false })

---------------------------------------------------------------- Barre d'actions

local actionBar = make("Frame", { Name = "Actions", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -22), Size = UDim2.new(1, -56, 0, 96),
	BackgroundTransparency = 1 }, content)
local selected: string? = nil
local cards = {} -- [uid] = carte (UIKit.fishCard)

local placeButton = UIKit.button(actionBar, { text = "PLACER DANS L'AQUARIUM", textSize = 32, color = "green", size = UDim2.fromOffset(540, 88), icon = "Aquarium",
	shine = true, onClick = function()
		local uid = selected
		local data = State.data
		if not uid or not data then
			return
		end
		local placed = table.find(data.Aquarium.Fish, uid) ~= nil
		local fish = data.Inventory[uid]
		local shot = not placed and fish and AquariumFx.expectDive(GameConfig.FishById[fish.Species])
		local response = Net.request(if placed then "RemoveFish" else "PlaceFish", uid)
		if UIKit.check(response) then
			if not placed then
				if shot then
					window:close() -- la caméra va voir le plongeon (AquariumFx)
				end
			else
				UIKit.notify("Poisson rangé dans le sac.", "success", { icon = "Bag" })
			end
		end
	end, onDisabled = function()
		UIKit.notify("Choisis d'abord un poisson.", "warning")
	end })
local sellButton = UIKit.button(actionBar, { text = "VENDRE", textSize = 36, color = "blue", size = UDim2.fromOffset(380, 88), anchor = Vector2.new(0.5, 0),
	position = UDim2.new(0.5, 80, 0, 0), icon = "Coin", onClick = function(self)
		local uid = selected
		local fish = uid and State.data and State.data.Inventory[uid]
		if not fish then
			return
		end
		-- Épique et plus : confirmation (2e clic), une vente ne se rattrape pas
		local species = GameConfig.FishById[fish.Species]
		if GameConfig.RaritiesById[species.rarity].order >= GameConfig.RaritiesById.Epic.order and not UIKit.confirm(self, uid, "SÛR ? VENDRE") then
			return
		end
		local card = cards[uid]
		local from = if card then card.holder.AbsolutePosition + card.holder.AbsoluteSize / 2 else Vector2.new(960, 540) * UIKit.scale
		local response = Net.request("SellFish", uid)
		if UIKit.check(response) then
			Hud.coinBurst(from, response.coins)
			selected = nil
		end
	end, onDisabled = function()
		UIKit.notify("Choisis d'abord un poisson.", "warning")
	end })
local sellCommonsButton = UIKit.button(actionBar, { text = "VENDRE LES COMMUNS", textSize = 30, color = "orange", size = UDim2.fromOffset(440, 88), anchor = Vector2.new(1, 0),
	position = UDim2.fromScale(1, 0), onClick = function(self)
		local response = Net.request("SellCommons")
		if UIKit.check(response) then
			local h = self.holder
			Hud.coinBurst(h.AbsolutePosition + h.AbsoluteSize / 2, response.coins)
			UIKit.notify(Format.sold(response.count, response.coins), "reward")
		end
	end, onDisabled = function()
		UIKit.notify("Aucun poisson commun dans le sac.", "warning")
	end })

local function updateActions()
	local data = State.data
	-- « Vendre les communs » grisé s'il n'y a aucun commun dans le sac (hors aquarium)
	local commons = false
	for uid, f in if data then data.Inventory else {} do
		local species = GameConfig.FishById[f.Species]
		if species and species.rarity == "Common" and not table.find(data.Aquarium.Fish, uid) then
			commons = true
			break
		end
	end
	sellCommonsButton:setEnabled(commons)
	local fish = data and selected and data.Inventory[selected]
	if sellButton.armed and sellButton.armed.key ~= selected then
		UIKit.disarm(sellButton) -- confirmation de vente d'un autre poisson
	end
	if not fish then
		selected = nil
		placeButton:setEnabled(false)
		sellButton:setEnabled(false)
		sellButton:setText("VENDRE")
		placeButton:setText("PLACER DANS L'AQUARIUM")
		return
	end
	local placed = table.find(data.Aquarium.Fish, selected) ~= nil
	placeButton:setText(if placed then "RETIRER DE L'AQUARIUM" else "PLACER DANS L'AQUARIUM")
	placeButton:setColor(if placed then "purple" else "green")
	placeButton:setEnabled(true)
	sellButton:setEnabled(not placed)
	if not sellButton.armed then
		sellButton:setText(if placed then "VENDRE" else "VENDRE " .. Format.number(Odds.value(fish)))
	end
end

local function select(uid: string?)
	if selected and cards[selected] then
		cards[selected]:setSelected(false)
	end
	selected = uid
	if uid and cards[uid] then
		cards[uid]:setSelected(true)
	end
	updateActions()
end

local function makeCard(uid: string, fish, placed: boolean, key: string)
	local species = GameConfig.FishById[fish.Species]
	local level = GameConfig.Aquarium.Levels[State.data.Aquarium.Level] or GameConfig.Aquarium.Levels[1]
	local card = UIKit.fishCard(scroll, { species = species, weight = fish.Weight, value = Odds.value(fish), slots = GameConfig.slotsOf(species),
		income = Odds.income(fish) * level.income,
		view = function(frame)
			Preview.fish(frame, fish.Species, true)
		end, onClick = function()
			select(if selected == uid then nil else uid)
		end })
	card.key = key
	card.holder.Name = uid
	if placed then
		local tag = UIKit.panel(card.holder, { color = "blue", size = UDim2.fromOffset(150, 34), anchor = Vector2.new(0.5, 0.5), position = UDim2.new(0.5, 0, 1, -2),
			radius = 14, stroke = 4, lip = 4, rotation = -3 })
		UIKit.text(tag, "AQUARIUM", 22, { title = true, Size = UDim2.fromScale(1, 1) })
		card.body.BackgroundTransparency = 0.25
	end
	cards[uid] = card
end

-- Met la grille à jour (à l'ouverture et quand l'inventaire change) : seules les cartes nouvelles ou changées sont refaites
-- (tout refaire figeait le jeu 0,7 s à chaque vente, sac plein). cascade : cartes en pop une par une (0,04 s).
local lastKey = ""
function refresh(cascade: boolean?)
	local data = State.data
	if not data or not window:isOpen() then
		return
	end
	local uids = {}
	for uid in data.Inventory do
		table.insert(uids, uid)
	end
	local placedSet = {}
	for _, uid in data.Aquarium.Fish do
		placedSet[uid] = true
	end
	local function rank(uid)
		local fish = data.Inventory[uid]
		return GameConfig.RaritiesById[GameConfig.FishById[fish.Species].rarity].order, Odds.value(fish), fish.Weight
	end
	table.sort(uids, function(a, b)
		local ra, va, wa = rank(a)
		local rb, vb, wb = rank(b)
		if sortMode == "rarity" and ra ~= rb then
			return ra > rb
		elseif sortMode == "weight" and wa ~= wb then
			return wa > wb
		end
		if va ~= vb then
			return va > vb
		end
		return a < b
	end)
	local keyParts = { sortMode, data.Aquarium.Level } -- le niveau change le revenu affiché
	for _, uid in uids do
		table.insert(keyParts, uid .. (if placedSet[uid] then "*" else ""))
	end
	local key = table.concat(keyParts, ",")
	local loose = #uids - #data.Aquarium.Fish
	local max = GameConfig.Economy.InventoryMax
	gauge:set(loose / max, string.format("%d / %d", loose, max))
	UIKit.recolor(gauge.fill, if loose >= max then "red" elseif loose >= max * 0.8 then "orange" else "green")
	if key == lastKey and not cascade then
		updateActions()
		return
	end
	lastKey = key
	local function cardKey(uid: string): string
		return data.Aquarium.Level .. (if placedSet[uid] then "*" else "") -- revenu affiché et étiquette AQUARIUM
	end
	for uid, card in cards do
		if not data.Inventory[uid] or card.key ~= cardKey(uid) then
			card.holder:Destroy()
			cards[uid] = nil
		end
	end
	local list = {}
	for i, uid in uids do
		if not cards[uid] then
			makeCard(uid, data.Inventory[uid], placedSet[uid] == true, cardKey(uid))
		end
		cards[uid].holder.LayoutOrder = i
		list[i] = cards[uid].holder
	end
	emptyLabel.Visible = #uids == 0
	if cascade then
		UIKit.cascade(list, 0.04)
	end
	for uid, card in cards do
		if card.selected ~= (uid == selected) then
			card:setSelected(uid == selected)
		end
	end
	updateActions()
end

State.watch(function()
	refresh(false)
end)

function Inventory.open(uid: string?)
	selected = uid
	lastKey = ""
	window:open()
	refresh(true)
end

function Inventory.close()
	window:close()
end

Hud.bind("Inventory", function()
	if window:isOpen() then
		window:close()
	else
		Inventory.open()
	end
end)

return Inventory
