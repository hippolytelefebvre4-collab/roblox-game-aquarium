-- Boutique : une fenêtre, trois onglets verticaux.
--   Cannes    : une carte par canne (aperçu 3D qui tourne + anneau, faisceau et particules recréés en 2D, chance,
--               vitesse, « 1 sur X » par rareté avec cette canne, prix sur un bouton vert).
--   Prochaine : AVANT > APRÈS entre la canne équipée et la suivante.
--   Aquarium  : AVANT > APRÈS de l'agrandissement (capacité, revenu, taille), et téléportations.
-- Tuiles du HUD : Boutique -> Cannes, Cannes -> Prochaine, Aquarium -> Aquarium.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Format = require(Shared.Format)
local GameConfig = require(Shared.GameConfig)
local Net = require(Shared.Net)
local Odds = require(Shared.Odds)
local Hud = require(script.Parent.Hud)
local Preview = require(script.Parent.Preview)
local RodShowcase = require(script.Parent.RodShowcase)
local State = require(script.Parent.State)
local Tween = require(script.Parent.Tween)
local UIKit = require(script.Parent.UIKit)

local Shop = {}

local make = UIKit.make
local Rods = GameConfig.Rods
local Levels = GameConfig.Aquarium.Levels

local pages = {}
local refreshPage

local window = UIKit.window({
	title = "Boutique", icon = "Shop", color = "purple", size = Vector2.new(980, 580),
	tabs = {
		{ id = "Rods", text = "Cannes", color = "green" },
		{ id = "Next", text = "Prochaine", color = "orange" },
		{ id = "Aquarium", text = "Aquarium", color = "blue" },
	},
	onTab = function(id)
		for pageId, page in pages do
			page.Visible = pageId == id
		end
		refreshPage(id, true)
	end,
})

local function page(id: string)
	local f = make("Frame", { Name = id, Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Visible = false }, window.content)
	pages[id] = f
	return f
end

local function buyRod(rod)
	local response = Net.request("BuyRod", rod.id)
	if UIKit.check(response) then
		window:close()
		RodShowcase.present(rod.id)
	end
end

---------------------------------------------------------------- Onglet Cannes

local rodsPage = page("Rods")
local strip = make("ScrollingFrame", { Size = UDim2.new(1, -10, 1, -10), Position = UDim2.fromOffset(5, 5), BackgroundTransparency = 1, BorderSizePixel = 0,
	ScrollingDirection = Enum.ScrollingDirection.X, AutomaticCanvasSize = Enum.AutomaticSize.X, CanvasSize = UDim2.new(), ScrollBarThickness = 8,
	ScrollBarImageColor3 = Color3.fromRGB(255, 220, 120) }, rodsPage)
make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 14), SortOrder = Enum.SortOrder.LayoutOrder,
	VerticalAlignment = Enum.VerticalAlignment.Center }, strip)
make("UIPadding", { PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10) }, strip)

-- Effets 2D autour de l'aperçu (les ViewportFrame ne rendent pas les particules) :
-- faisceau en dégradé, anneau Neon aplati qui pulse, particules qui montent.
local function showcase2D(parent: GuiObject, rod)
	local beam = make("Frame", { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -18), Size = UDim2.new(0.62, 0, 1, -10), BackgroundColor3 = rod.color,
		BorderSizePixel = 0, ZIndex = 3 }, parent)
	make("UIGradient", { Rotation = 90, Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.6, 0.75),
		NumberSequenceKeypoint.new(1, 0.45) }) }, beam)
	UIKit.corner(beam, 30)
	local ring = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 1, -22), Size = UDim2.new(0.7, 0, 0, 26), BackgroundTransparency = 1,
		ZIndex = 4 }, parent)
	UIKit.corner(ring, 999)
	local ringStroke = make("UIStroke", { Color = rod.color, Thickness = 4 }, ring)
	Tween.every(ring, function(t)
		ringStroke.Transparency = 0.2 + 0.3 * (0.5 + 0.5 * math.sin(t * 4))
		beam.BackgroundTransparency = 0.1 + 0.15 * math.sin(t * 2)
	end)
	-- particules : petits points lumineux qui montent et s'éteignent
	local motes = {}
	for i = 1, 12 do
		local size = if i % 3 == 0 then 8 else 4
		local mote = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(size, size), BackgroundColor3 = rod.color2:Lerp(Color3.new(1, 1, 1), 0.4),
			BorderSizePixel = 0, ZIndex = 6 }, parent)
		UIKit.corner(mote, 99)
		motes[i] = { frame = mote, x = math.random(), speed = 0.25 + math.random() * 0.35, phase = math.random() }
	end
	Tween.every(parent, function(t)
		for _, m in motes do
			local k = (t * m.speed + m.phase) % 1
			m.frame.Position = UDim2.new(0.2 + m.x * 0.6 + math.sin(t * 2 + m.phase * 6) * 0.03, 0, 1 - k, -20)
			m.frame.BackgroundTransparency = k
		end
	end)
end

local rodCards = {} -- [rodId] = { holder, button, stats }

for i, rod in Rods do
	local body, holder = UIKit.panel(strip, { color = rod.color, size = UDim2.fromOffset(236, 450), radius = 16, stroke = 4, name = rod.id })
	holder.LayoutOrder = i
	UIKit.text(body, rod.name, 24, { Position = UDim2.fromOffset(6, 6), Size = UDim2.new(1, -12, 0, 30), TextScaled = true, ZIndex = 5 })
	local view = make("Frame", { Position = UDim2.fromOffset(10, 40), Size = UDim2.new(1, -20, 0, 196), BackgroundColor3 = Color3.fromRGB(8, 12, 30),
		BackgroundTransparency = 0.15, ClipsDescendants = true, ZIndex = 2 }, body)
	UIKit.corner(view, 12)
	showcase2D(view, rod)
	Preview.rod(view, rod.id, true, { ZIndex = 5 })
	local stats = UIKit.text(body, "", 17, { Position = UDim2.fromOffset(10, 242), Size = UDim2.new(1, -20, 0, 140), TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top, TextWrapped = true, LineHeight = 1.05, ZIndex = 5 })
	local button = UIKit.button(body, { text = "", textSize = 22, color = "green", size = UDim2.new(1, -20, 0, 52), position = UDim2.new(0, 10, 1, -62), zIndex = 5,
		onClick = function()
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
				buyRod(rod)
			end
		end, onDisabled = function()
			UIKit.notify("Pas assez de pièces !", "error")
		end })
	rodCards[rod.id] = { holder = holder, button = button, stats = stats }
end

-- « 1 sur X » par rareté avec une canne, en couleurs.
local function oddsLines(rod): string
	local chances = Odds.rarityChances(rod)
	local lines = {}
	for i = 2, #GameConfig.Rarities do
		local rarity = GameConfig.Rarities[i]
		table.insert(lines, string.format('<font color="#%s">%s</font> %s', rarity.color:ToHex(), rarity.name, Format.oneIn(Odds.oneIn(chances[rarity.id]))))
	end
	return table.concat(lines, "\n")
end

local function refreshRods()
	local data = State.data
	for _, rod in Rods do
		local card = rodCards[rod.id]
		card.stats.Text = string.format("Chance ×%s · Vitesse %d %%\n%s", tostring(rod.luck):gsub("%.", ","), math.floor(100 / rod.speed + 0.5), oddsLines(rod))
		local btn = card.button
		if data.Rods[rod.id] then
			btn:setEnabled(true)
			btn:setText(if data.Rod == rod.id then "✔ Équipée" else "Équiper")
			btn:setColor(if data.Rod == rod.id then "gray" else "blue")
		else
			btn:setText(Format.number(rod.price) .. " $")
			btn:setColor("green")
			btn:setEnabled(data.Coins >= rod.price)
		end
	end
end

---------------------------------------------------------------- Onglet Prochaine canne

local nextPage = page("Next")
local rodCompare = UIKit.beforeAfter(nextPage, { size = UDim2.new(1, -20, 0, 250), position = UDim2.fromOffset(10, 60), boxWidth = 270 })
local nextTitle = UIKit.text(nextPage, "", 30, { Position = UDim2.fromOffset(0, 12), Size = UDim2.new(1, 0, 0, 40), FontFace = UIKit.TitleFont })
local nextBuy = UIKit.button(nextPage, { text = "", textSize = 28, color = "green", size = UDim2.fromOffset(320, 70), anchor = Vector2.new(0.5, 1),
	position = UDim2.new(0.5, 0, 1, -20), shine = true, onClick = function()
		local data = State.data
		local current = GameConfig.RodsById[data.Rod]
		local nextRod = Rods[current.order + 1]
		if nextRod and not data.Rods[nextRod.id] then
			buyRod(nextRod)
		elseif nextRod then
			if UIKit.check(Net.request("EquipRod", nextRod.id)) then
				window:close()
				RodShowcase.present(nextRod.id, true)
			end
		end
	end, onDisabled = function()
		UIKit.notify("Pas assez de pièces !", "error")
	end })

local function rodBox(rod)
	local chances = Odds.rarityChances(rod)
	return { title = rod.name:gsub("^Canne ", ""):gsub("^en ", ""):gsub("^de ", ""), lines = {
		"Chance ×" .. tostring(rod.luck):gsub("%.", ","),
		"Vitesse " .. math.floor(100 / rod.speed + 0.5) .. " %",
		"Rare : " .. Format.oneIn(Odds.oneIn(chances.Rare)),
		"Légendaire : " .. Format.oneIn(Odds.oneIn(chances.Legendary)),
		"Mythique : " .. Format.oneIn(Odds.oneIn(chances.Mythic)),
	} }
end

local function refreshNext()
	local data = State.data
	local current = GameConfig.RodsById[data.Rod]
	local nextRod = Rods[current.order + 1]
	if not nextRod then
		nextTitle.Text = "Tu as la meilleure canne !"
		rodCompare:set(rodBox(current), nil)
		nextBuy.holder.Visible = false
		return
	end
	nextTitle.Text = "Prochaine canne"
	nextBuy.holder.Visible = true
	rodCompare:set(rodBox(current), rodBox(nextRod), nextRod.color)
	if data.Rods[nextRod.id] then
		nextBuy:setText("Équiper")
		nextBuy:setEnabled(true)
	else
		nextBuy:setText("Acheter · " .. Format.number(nextRod.price) .. " $")
		nextBuy:setEnabled(data.Coins >= nextRod.price)
	end
end

---------------------------------------------------------------- Onglet Aquarium

local aquaPage = page("Aquarium")
local aquaTitle = UIKit.text(aquaPage, "", 30, { Position = UDim2.fromOffset(0, 12), Size = UDim2.new(1, 0, 0, 40), FontFace = UIKit.TitleFont })
local aquaCompare = UIKit.beforeAfter(aquaPage, { size = UDim2.new(1, -20, 0, 210), position = UDim2.fromOffset(10, 60), boxWidth = 260, color = "cyan" })
local function levelBox(level: number)
	local l = Levels[level]
	return { title = "Niveau " .. level, lines = {
		"Capacité " .. l.capacity,
		"Revenu ×" .. tostring(l.income):gsub("%.", ","),
		string.format("Bassin %d × %d", l.tank.X, l.tank.Z),
	} }
end

local aquaBuy = UIKit.button(aquaPage, { text = "", textSize = 26, color = "green", size = UDim2.fromOffset(320, 64), anchor = Vector2.new(0.5, 0),
	position = UDim2.new(0.5, 0, 0, 286), shine = true, onClick = function()
		local data = State.data
		local level = data.Aquarium.Level
		local response = Net.request("UpgradeAquarium")
		if UIKit.check(response) then
			local nextAfter = if Levels[level + 2] then levelBox(level + 2) else nil
			aquaCompare:play(levelBox(level + 1), nextAfter)
			UIKit.notify("Aquarium agrandi au niveau " .. (level + 1) .. " !", "reward")
		end
	end, onDisabled = function()
		UIKit.notify("Pas assez de pièces !", "error")
	end })

local function teleport(place: string)
	if UIKit.check(Net.request("Teleport", place)) then
		window:close()
	end
end
local places = { { "Mon aquarium", "Aquarium", "blue" }, { "Ponton de pêche", "Dock", "cyan" }, { "Boutique", "Shop", "purple" } }
for i, p in places do
	UIKit.button(aquaPage, { text = p[1], textSize = 20, color = p[3], size = UDim2.fromOffset(210, 52), anchor = Vector2.new(0.5, 1),
		position = UDim2.new(0.5, (i - 2) * 226, 1, -14), onClick = function()
			teleport(p[2])
		end })
end

local function refreshAquarium(instant: boolean?)
	local data = State.data
	local level = data.Aquarium.Level
	local nextLevel = Levels[level + 1]
	aquaTitle.Text = if nextLevel then "Agrandir l'aquarium" else "Aquarium au maximum !"
	if instant then
		aquaCompare:set(levelBox(level), if nextLevel then levelBox(level + 1) else nil, "cyan")
	end
	aquaBuy.holder.Visible = nextLevel ~= nil
	if nextLevel then
		aquaBuy:setText("Agrandir · " .. Format.number(nextLevel.price) .. " $")
		aquaBuy:setEnabled(data.Coins >= nextLevel.price)
	end
end

---------------------------------------------------------------- Ouverture

function refreshPage(id: string, opening: boolean?)
	if not State.data then
		return
	end
	if id == "Rods" then
		refreshRods()
		if opening then
			local list = {}
			for _, rod in Rods do
				table.insert(list, rodCards[rod.id].holder)
			end
			UIKit.cascade(list, 0.05)
		end
	elseif id == "Next" then
		refreshNext()
		if opening then
			Tween.pop(rodCompare.frame)
		end
	elseif id == "Aquarium" then
		refreshAquarium(opening)
		if opening then
			Tween.pop(aquaCompare.frame)
		end
	end
end

State.watch(function()
	if window:isOpen() and window.tab then
		refreshPage(window.tab, false)
	end
end)

function Shop.open(tab: string, rodId: string?)
	window:open()
	window:selectTab(tab)
	if rodId and rodCards[rodId] then
		-- fait défiler jusqu'à la carte choisie (socle de la boutique)
		task.defer(function()
			local holder = rodCards[rodId].holder
			strip.CanvasPosition = Vector2.new(math.max(0, holder.AbsolutePosition.X - strip.AbsolutePosition.X + strip.CanvasPosition.X - 40), 0)
			Tween.punch(holder, 1.08)
		end)
	end
end

Hud.bind("Shop", function()
	if window:isOpen() then
		window:close()
	else
		Shop.open("Rods")
	end
end)
Hud.bind("Rods", function()
	Shop.open("Next")
end)
Hud.bind("Aquarium", function()
	Shop.open("Aquarium")
end)

return Shop
