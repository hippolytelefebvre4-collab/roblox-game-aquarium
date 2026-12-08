-- Inventaire : grille de cartes (aperçu 3D, nom, poids, valeur, bordure de la couleur de la rareté, animée pour le
-- Mythique), triable par rareté ou par valeur. Actions : placer dans l'aquarium / retirer, vendre, vendre tous les
-- communs (avec confirmation). Les pièces volent jusqu'au compteur à chaque vente.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Format = require(Shared.Format)
local GameConfig = require(Shared.GameConfig)
local Net = require(Shared.Net)
local Odds = require(Shared.Odds)
local Hud = require(script.Parent.Hud)
local Preview = require(script.Parent.Preview)
local State = require(script.Parent.State)
local Tween = require(script.Parent.Tween)
local UIKit = require(script.Parent.UIKit)

local Inventory = {}

local make = UIKit.make

local window = UIKit.window({ title = "Inventaire", icon = "Bag", color = "orange", size = Vector2.new(900, 560) })
local content = window.content

-- barre d'outils : compteur, tri, vendre les communs
local countLabel = UIKit.text(content, "", 24, { Position = UDim2.fromOffset(14, 8), Size = UDim2.fromOffset(240, 40), TextXAlignment = Enum.TextXAlignment.Left })
local sortMode = "rarity"
local sortButtons = {}
local refresh

local function setSort(mode: string)
	sortMode = mode
	for id, btn in sortButtons do
		btn:setColor(if id == mode then "blue" else "dark")
	end
	refresh(true)
end
sortButtons.rarity = UIKit.button(content, { text = "Rareté", textSize = 18, color = "blue", size = UDim2.fromOffset(110, 40), position = UDim2.fromOffset(250, 8),
	onClick = function()
		setSort("rarity")
	end })
sortButtons.value = UIKit.button(content, { text = "Valeur", textSize = 18, color = "dark", size = UDim2.fromOffset(110, 40), position = UDim2.fromOffset(370, 8),
	onClick = function()
		setSort("value")
	end })

local confirmUntil = 0
UIKit.button(content, { text = "Vendre les communs", textSize = 18, color = "red", size = UDim2.fromOffset(230, 40), anchor = Vector2.new(1, 0),
	position = UDim2.new(1, -14, 0, 8), onClick = function(self)
		if os.clock() > confirmUntil then
			-- premier clic : demande de confirmation pendant 3 s
			confirmUntil = os.clock() + 3
			self:setText("Confirmer ?")
			self:setColor("orange")
			Tween.punch(self.holder, 1.1)
			task.delay(3, function()
				if os.clock() >= confirmUntil then
					self:setText("Vendre les communs")
					self:setColor("red")
				end
			end)
			return
		end
		confirmUntil = 0
		self:setText("Vendre les communs")
		self:setColor("red")
		local response = Net.request("SellCommons")
		if UIKit.check(response) then
			local h = self.holder
			Hud.coinBurst(h.AbsolutePosition + h.AbsoluteSize / 2, response.coins)
			UIKit.notify(string.format("%d poissons vendus : +%s pièces", response.count, Format.thousands(response.coins)), "reward")
		end
	end })

-- grille
local scroll = make("ScrollingFrame", { Name = "Grid", Position = UDim2.fromOffset(10, 58), Size = UDim2.new(1, -20, 1, -140), BackgroundTransparency = 1,
	ScrollBarThickness = 8, ScrollBarImageColor3 = Color3.fromRGB(255, 220, 120), CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y,
	BorderSizePixel = 0, ScrollingDirection = Enum.ScrollingDirection.Y }, content)
make("UIGridLayout", { CellSize = UDim2.fromOffset(150, 176), CellPadding = UDim2.fromOffset(12, 12), SortOrder = Enum.SortOrder.LayoutOrder,
	HorizontalAlignment = Enum.HorizontalAlignment.Center }, scroll)
make("UIPadding", { PaddingTop = UDim.new(0, 8), PaddingBottom = UDim.new(0, 8) }, scroll)
local emptyLabel = UIKit.text(content, "Pas encore de poisson : va pêcher au bout du ponton !", 26, { Position = UDim2.fromOffset(0, 200), Size = UDim2.new(1, 0, 0, 40),
	Visible = false })

-- panneau d'action du poisson choisi
local actionBar = make("Frame", { Name = "Actions", AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 10, 1, -8), Size = UDim2.new(1, -20, 0, 66),
	BackgroundTransparency = 1 }, content)
local selectedLabel = UIKit.text(actionBar, "Choisis un poisson", 22, { Size = UDim2.new(1, -470, 1, 0), TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = true })
local selected: string? = nil
local cards = {} -- [uid] = holder

local placeButton = UIKit.button(actionBar, { text = "Placer", textSize = 22, color = "blue", size = UDim2.fromOffset(210, 58), anchor = Vector2.new(1, 0.5),
	position = UDim2.new(1, -240, 0.5, 0), onClick = function()
		local uid = selected
		local data = State.data
		if not uid or not data then
			return
		end
		local placed = table.find(data.Aquarium.Fish, uid) ~= nil
		local response = Net.request(if placed then "RemoveFish" else "PlaceFish", uid)
		if UIKit.check(response) then
			UIKit.notify(if placed then "Poisson rangé dans l'inventaire." else "Poisson placé dans ton aquarium !", "success")
			if cards[uid] then
				Tween.punch(cards[uid], 1.15)
			end
		end
	end })
local sellButton = UIKit.button(actionBar, { text = "Vendre", textSize = 22, color = "green", size = UDim2.fromOffset(220, 58), anchor = Vector2.new(1, 0.5),
	position = UDim2.new(1, 0, 0.5, 0), shine = true, onClick = function()
		local uid = selected
		if not uid then
			return
		end
		local card = cards[uid]
		local from = if card then card.AbsolutePosition + card.AbsoluteSize / 2 else Vector2.new(640, 360)
		local response = Net.request("SellFish", uid)
		if UIKit.check(response) then
			Hud.coinBurst(from, response.coins)
			selected = nil
		end
	end })

local function updateActions()
	local data = State.data
	local fish = data and selected and data.Inventory[selected]
	if not fish then
		selected = nil
		selectedLabel.Text = "Choisis un poisson"
		placeButton:setEnabled(false)
		sellButton:setEnabled(false)
		return
	end
	local species = GameConfig.FishById[fish.Species]
	local rarity = GameConfig.RaritiesById[species.rarity]
	local placed = table.find(data.Aquarium.Fish, selected) ~= nil
	selectedLabel.Text = string.format('<font color="#%s">%s</font> %s · %s · <font color="#7dff8a">+%s/s</font>', rarity.color:ToHex(), rarity.name, species.name,
		Format.kg(fish.Weight), Format.rate(Odds.income(fish)))
	placeButton:setText(if placed then "Retirer" else "Placer")
	placeButton:setColor(if placed then "orange" else "blue")
	placeButton:setEnabled(true)
	sellButton:setText("Vendre " .. Format.number(Odds.value(fish)))
	sellButton:setEnabled(true)
end

-- Carte d'un poisson.
local function makeCard(uid: string, fish, placed: boolean, order: number)
	local species = GameConfig.FishById[fish.Species]
	local rarity = GameConfig.RaritiesById[species.rarity]
	local body, holder, stroke = UIKit.panel(scroll, { color = rarity.color, size = UDim2.fromOffset(150, 176), radius = 14, stroke = 4, name = uid })
	holder.LayoutOrder = order
	stroke.Color = rarity.color:Lerp(Color3.new(0, 0, 0), 0.45)
	if rarity.rainbow then
		Tween.every(stroke, function(t)
			stroke.Color = Color3.fromHSV(t * 0.4 % 1, 0.9, 1)
			UIKit.recolor(body, Color3.fromHSV((t * 0.4 + 0.1) % 1, 0.7, 0.95))
		end)
	end
	local view = make("Frame", { Size = UDim2.new(1, -12, 0, 84), Position = UDim2.fromOffset(6, 8), BackgroundColor3 = Color3.fromRGB(10, 25, 60),
		BackgroundTransparency = 0.45, ZIndex = 3 }, body)
	UIKit.corner(view, 10)
	Preview.fish(view, fish.Species, false, { ZIndex = 4 })
	UIKit.text(body, species.name, 16, { Position = UDim2.fromOffset(4, 94), Size = UDim2.new(1, -8, 0, 20), TextScaled = true, ZIndex = 5 })
	UIKit.text(body, Format.kg(fish.Weight), 15, { Position = UDim2.fromOffset(4, 116), Size = UDim2.new(1, -8, 0, 18), ZIndex = 5, TextColor3 = Color3.fromRGB(220, 235, 255) })
	UIKit.text(body, "Vaut " .. Format.number(Odds.value(fish)), 19, { Position = UDim2.fromOffset(4, 138), Size = UDim2.new(1, -8, 0, 24), ZIndex = 5,
		TextColor3 = Color3.fromRGB(255, 230, 100) })
	if placed then
		local tag = make("Frame", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 4, 0, -6), Size = UDim2.fromOffset(34, 34), BackgroundColor3 = Color3.fromRGB(40, 140, 255),
			ZIndex = 8 }, holder)
		UIKit.corner(tag, 17)
		UIKit.stroke(tag, 2.5)
		UIKit.text(tag, "🐠", 20, { Size = UDim2.fromScale(1, 1), ZIndex = 9 })
	end
	local hit = make("TextButton", { Text = "", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 10 }, holder)
	local scale = make("UIScale", {}, holder)
	hit.MouseEnter:Connect(function()
		Tween.play(scale, 0.1, { Scale = 1.06 })
	end)
	hit.MouseLeave:Connect(function()
		Tween.play(scale, 0.1, { Scale = 1 })
	end)
	hit.Activated:Connect(function()
		UIKit.sound("click")
		if selected and cards[selected] then
			local old = cards[selected]:FindFirstChild("Selected")
			if old then
				old:Destroy()
			end
		end
		selected = uid
		local ring = make("Frame", { Name = "Selected", Size = UDim2.new(1, 10, 1, 10), Position = UDim2.fromOffset(-5, -5), BackgroundTransparency = 1, ZIndex = 0 }, holder)
		UIKit.corner(ring, 18)
		local s = make("UIStroke", { Color = Color3.new(1, 1, 1), Thickness = 4 }, ring)
		Tween.every(ring, function(t)
			s.Transparency = 0.2 + 0.4 * math.abs(math.sin(t * 4))
		end)
		Tween.punch(holder, 1.1)
		updateActions()
	end)
	cards[uid] = holder
	return holder
end

-- Reconstruit la grille (à l'ouverture et quand l'inventaire change). cascade : cartes en pop une par une.
local lastKey = ""
function refresh(cascade: boolean?)
	local data = State.data
	if not data or not window:isOpen() then
		return
	end
	-- clé : contenu + tri + placement (évite de tout reconstruire à chaque gain de pièces)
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
		return GameConfig.RaritiesById[GameConfig.FishById[fish.Species].rarity].order, Odds.value(fish)
	end
	table.sort(uids, function(a, b)
		local ra, va = rank(a)
		local rb, vb = rank(b)
		if sortMode == "rarity" and ra ~= rb then
			return ra > rb
		end
		if va ~= vb then
			return va > vb
		end
		return a < b
	end)
	local keyParts = { sortMode }
	for _, uid in uids do
		table.insert(keyParts, uid .. (if placedSet[uid] then "*" else ""))
	end
	local key = table.concat(keyParts, ",")
	local loose = #uids - #data.Aquarium.Fish
	countLabel.Text = string.format("Dans le sac : %d / %d", loose, GameConfig.Economy.InventoryMax)
	countLabel.TextColor3 = if loose >= GameConfig.Economy.InventoryMax then Color3.fromRGB(255, 110, 110) else Color3.new(1, 1, 1)
	if key == lastKey and not cascade then
		updateActions()
		return
	end
	lastKey = key
	for _, holder in cards do
		holder:Destroy()
	end
	table.clear(cards)
	local list = {}
	for i, uid in uids do
		table.insert(list, makeCard(uid, data.Inventory[uid], placedSet[uid] == true, i))
	end
	emptyLabel.Visible = #uids == 0
	if cascade then
		UIKit.cascade(list)
	end
	if selected and cards[selected] then
		local holder = cards[selected]
		local ring = make("Frame", { Name = "Selected", Size = UDim2.new(1, 10, 1, 10), Position = UDim2.fromOffset(-5, -5), BackgroundTransparency = 1, ZIndex = 0 }, holder)
		UIKit.corner(ring, 18)
		make("UIStroke", { Color = Color3.new(1, 1, 1), Thickness = 4, Transparency = 0.2 }, ring)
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

Hud.bind("Inventory", function()
	if window:isOpen() then
		window:close()
	else
		Inventory.open()
	end
end)

return Inventory
