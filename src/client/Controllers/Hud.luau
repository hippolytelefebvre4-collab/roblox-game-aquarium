-- HUD de l'Écran 1 (references/figma/ecran-1-jeu-lac.png) :
--   tuiles 2 × 2 au milieu à gauche (Boutique orange, Inventaire vert, Aquarium bleu, Cannes violet), icônes qui flottent et débordent ;
--   3 barres en bas (Argent, Aquarium avec niveau / places / jauge, Revenu) ; « +X » qui monte au-dessus de l'argent ;
--   bandeau OBJECTIF violet en haut au centre. Les nombres défilent, les pastilles « ! » pulsent.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Format = require(Shared.Format)
local GameConfig = require(Shared.GameConfig)
local Net = require(Shared.Net)
local Odds = require(Shared.Odds)
local State = require(script.Parent.State)
local Tween = require(script.Parent.Tween)
local UIKit = require(script.Parent.UIKit)
local VFX = require(script.Parent.VFX)

local Hud = {}

local make = UIKit.make
local root = UIKit.hud

---------------------------------------------------------------- Tuiles de gauche

local TILES = {
	{ id = "Shop", text = "Boutique", icon = "Shop", color = "orange" },
	{ id = "Inventory", text = "Inventaire", icon = "Bag", color = "green" },
	{ id = "Aquarium", text = "Aquarium", icon = "Aquarium", color = "blue" },
	{ id = "Rods", text = "Cannes", icon = "Rod", color = "purple" },
}
local TILE, GAP_X, GAP_Y = 136, 34, 48
local column = make("Frame", { Name = "Tiles", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 46, 0.5, -20),
	Size = UDim2.fromOffset(TILE * 2 + GAP_X, TILE * 2 + GAP_Y), BackgroundTransparency = 1 }, root)

local tiles = {}
local handlers = {}
-- Pastilles « ! » : une raison déjà vue (tuile ouverte) ne rallume plus la pastille ; une nouvelle, si.
local seen = { fish = {}, rods = {}, level = 0 }
local refresh: () -> () = function() end
local function markSeen(id: string)
	local data = State.data
	if not data then
		return
	end
	if id == "Inventory" then
		for uid in data.Inventory do
			seen.fish[uid] = true
		end
	end
	if id == "Shop" or id == "Rods" then
		for _, r in GameConfig.Rods do
			if r.price <= data.Coins then
				seen.rods[r.id] = true
			end
		end
	end
	local nextLevel = GameConfig.Aquarium.Levels[data.Aquarium.Level + 1]
	if (id == "Shop" or id == "Aquarium") and nextLevel and nextLevel.price <= data.Coins then
		seen.level = data.Aquarium.Level
	end
	refresh()
end

for i, def in TILES do
	local col, row = (i - 1) % 2, (i - 1) // 2
	local btn = UIKit.button(column, { color = def.color, size = UDim2.fromOffset(TILE, TILE), position = UDim2.fromOffset(col * (TILE + GAP_X), row * (TILE + GAP_Y)),
		radius = 28, stroke = 5, lip = 7, name = def.id, onClick = function()
			markSeen(def.id)
			if handlers[def.id] then
				handlers[def.id]()
			end
		end })
	-- icône de 112 qui déborde du haut de 22 et flotte (±4 px, décalée entre tuiles)
	local icon = UIKit.icon(btn.holder, def.icon, 112, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, -22), ZIndex = 10 })
	Tween.every(icon, function(t)
		local k = math.sin((t + i * 0.45) * math.pi * 0.9)
		icon.Position = UDim2.new(0.5, 0, 0, -22 + k * 4)
		icon.Rotation = k * 3
	end)
	UIKit.text(btn.body, def.text, 23, { title = true, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -8), Size = UDim2.new(1, 8, 0, 28) })
	UIKit.sweep(btn.body, 4.5, i * 1.1)
	local badge = UIKit.badge(btn.holder)
	badge.Position = UDim2.new(1, -6, 0, 6)
	tiles[def.id] = { button = btn, badge = badge }
	Tween.pop(btn.holder, 0.2 + i * 0.07)
end

-- Associe une action à une tuile (appelé par les contrôleurs des fenêtres).
function Hud.bind(id: string, fn: () -> ())
	handlers[id] = fn
end

function Hud.tile(id: string)
	return tiles[id] and tiles[id].button.holder
end

function Hud.badge(id: string)
	return tiles[id] and tiles[id].badge
end

-- Étiquettes du monde marquées « HudAvoid » (panneaux « Parcelle libre ») : masquées quand elles passent derrière les tuiles.
task.spawn(function()
	local CollectionService = game:GetService("CollectionService")
	while true do
		task.wait(0.2)
		local camera = workspace.CurrentCamera
		local min, max = column.AbsolutePosition, column.AbsolutePosition + column.AbsoluteSize
		for _, gui in CollectionService:GetTagged("HudAvoid") do
			local adornee = gui.Parent
			if gui:IsA("BillboardGui") and adornee and adornee:IsA("BasePart") then
				local p, onScreen = camera:WorldToViewportPoint(adornee.Position + gui.StudsOffsetWorldSpace)
				local hidden = onScreen and p.X > min.X - 60 and p.X < max.X + 160 and p.Y > min.Y - 40 and p.Y < max.Y + 40
				gui.Enabled = not hidden
			end
		end
	end
end)

---------------------------------------------------------------- Barres du bas

-- Pilule de 320 × 68 (#24398A -> #121F52, contour 5) et cercle-icône de 84 qui déborde à gauche.
local ITEM_W = 362
local bottom = make("Frame", { Name = "Bottom", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -30),
	Size = UDim2.fromOffset(ITEM_W * 3 + 2 * 36, 90), BackgroundTransparency = 1 }, root)

local function statBar(index: number, circleColor: string, iconName: string)
	local item = make("Frame", { Name = "Stat" .. index, BackgroundTransparency = 1, Size = UDim2.fromOffset(ITEM_W, 90),
		Position = UDim2.fromOffset((index - 1) * (ITEM_W + 36), 0) }, bottom)
	local pill = UIKit.pill(item, { size = UDim2.fromOffset(320, 68), position = UDim2.fromOffset(42, 11) })
	local circle = make("Frame", { Name = "Circle", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(42, 45), Size = UDim2.fromOffset(84, 84),
		BackgroundColor3 = UIKit.White, ZIndex = 5 }, item)
	UIKit.corner(circle, 42)
	UIKit.stroke(circle, 5)
	UIKit.gradient(circle, circleColor)
	local shine = make("Frame", { Position = UDim2.fromOffset(12, 5), Size = UDim2.new(1, -24, 0.45, 0), BackgroundColor3 = UIKit.White, ZIndex = 5 }, circle)
	UIKit.corner(shine, 30)
	make("UIGradient", { Rotation = 90, Transparency = NumberSequence.new(0.5, 1) }, shine)
	local icon = UIKit.icon(circle, iconName, 64, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), ZIndex = 6 })
	return item, pill, circle, icon
end

-- Argent
local coinItem, coinPill, coinCircle, coinIcon = statBar(1, "coin", "Coin")
local coinLabel = UIKit.text(coinPill, "0", 38, { Position = UDim2.fromOffset(62, 0), Size = UDim2.new(1, -80, 1, 0), TextXAlignment = Enum.TextXAlignment.Left })
local coinCounter = UIKit.counter(coinLabel, function(v)
	return Format.thousands(v)
end)

-- Aquarium : NIV. N, « x / y places » et jauge à rayures
local aquaItem, aquaPill, aquaCircle = statBar(2, "aqua", "Aquarium")
local levelLabel = UIKit.text(aquaPill, "NIV. 1", 32, { Position = UDim2.fromOffset(58, 2), Size = UDim2.fromOffset(120, 40), TextXAlignment = Enum.TextXAlignment.Left })
local placesLabel = UIKit.text(aquaPill, "0 / 10", 28, { Position = UDim2.fromOffset(176, 4), Size = UDim2.fromOffset(120, 36),
	TextXAlignment = Enum.TextXAlignment.Left, color = Color3.fromRGB(205, 220, 255) })
local placesBar = UIKit.bar(aquaPill, { size = UDim2.fromOffset(226, 14), position = UDim2.fromOffset(62, 44), color = "aqua", radius = 7, stroke = 2,
	textSize = 1, track = Color3.fromRGB(14, 26, 70) })
placesBar.label.Visible = false

-- Revenu
local incomeItem, incomePill, incomeCircle = statBar(3, "income", "Coin")
local plus = UIKit.text(incomeCircle, "+", 34, { title = true, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(1, -6, 0, 6), Size = UDim2.fromOffset(30, 30),
	color = UIKit.IncomeGreen, ZIndex = 8 })
plus.ZIndex = 8
local incomeLabel = UIKit.text(incomePill, "+0 /s", 38, { Position = UDim2.fromOffset(62, 0), Size = UDim2.new(1, -80, 1, 0), TextXAlignment = Enum.TextXAlignment.Left,
	color = UIKit.IncomeGreen })
local incomeCounter = UIKit.counter(incomeLabel, function(v)
	return "+" .. Format.rate(v) .. " /s"
end)

for i, item in { coinItem, aquaItem, incomeItem } do
	Tween.pop(item, 0.15 + i * 0.08)
end

-- Cible des pièces qui volent.
function Hud.coinTarget(): GuiObject
	return coinCircle
end

-- Pièces qui volent depuis un point de l'écran (pixels) jusqu'au compteur.
function Hud.coinBurst(from: Vector2, amount: number)
	local count = math.clamp(math.floor(math.log10(math.max(amount, 1)) * 4) + 8, 8, 20)
	VFX.coinsTo(from, coinCircle, count, function()
		Tween.punch(coinCircle, 1.25, 0.15)
	end)
end

-- Pièce d'entrée du revenu : petite pièce qui saute du cercle Revenu vers le cercle Argent (une par seconde de revenu).
function Hud.incomeTick()
	local from = incomeCircle.AbsolutePosition + incomeCircle.AbsoluteSize / 2
	VFX.coinsTo(from, coinCircle, 1, function()
		Tween.punch(coinCircle, 1.12, 0.12)
	end)
end

-- Revenu gagné (poisson placé) : « +X /s » vert qui monte au-dessus de la barre Revenu.
function Hud.incomeGain(amount: number)
	VFX.floatText(incomeItem, "+" .. Format.rate(amount) .. " /s", UIKit.IncomeGreen, UDim2.fromOffset(190, -36), 46)
	Tween.punch(incomeCircle, 1.3, 0.3)
	UIKit.sound("coin", 1.1)
end

---------------------------------------------------------------- Bandeau OBJECTIF

-- Violet, centré en haut : icône poisson, « OBJECTIF » (or), texte LuckiestGuy, pilule de progression « 1 / 3 ».
local objective = make("Frame", { Name = "Objective", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 40), Size = UDim2.fromOffset(730, 100),
	BackgroundTransparency = 1, Visible = false }, root)
local objBody = UIKit.panel(objective, { color = "purple", size = UDim2.fromScale(1, 1), radius = 30, stroke = 5, lip = 9 })
local objIcon = UIKit.icon(objBody, "Fish", 92, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(74, 50) })
Tween.every(objIcon, function(t)
	objIcon.Rotation = math.sin(t * 2.2) * 8
end)
UIKit.text(objBody, "OBJECTIF", 22, { title = true, Position = UDim2.fromOffset(136, 10), Size = UDim2.fromOffset(200, 24), TextXAlignment = Enum.TextXAlignment.Left,
	gradient = { UIKit.hex(0xFFF08A), UIKit.hex(0xFFB22E) } })
-- hauteur d'une seule ligne : plus haut, les longs objectifs passaient sur deux
local objText = UIKit.text(objBody, "", 44, { title = true, Position = UDim2.fromOffset(136, 41), Size = UDim2.new(1, -330, 0, 38), TextXAlignment = Enum.TextXAlignment.Left,
	TextScaled = true })
make("UITextSizeConstraint", { MaxTextSize = 44 }, objText)
local objPillBody = UIKit.pill(objBody, { size = UDim2.fromOffset(150, 56), position = UDim2.new(1, -172, 0, 22), radius = 28, stroke = 4, lip = 0 })
objPillBody.UIGradient.Color = ColorSequence.new(UIKit.Ink, UIKit.Ink)
-- Remplissage : la même pilule que le cadre, en retrait de 5 px. Jamais plus étroite que haute, sinon les coins
-- arrondis l'écrasent en trait ; au-delà, sa largeur suit l'avancement.
local FILL_INSET = 5
local FILL_W, FILL_H = 150 - FILL_INSET * 2, 56 - FILL_INSET * 2
local objFill = make("Frame", { Name = "Fill", Position = UDim2.fromOffset(FILL_INSET, FILL_INSET), Size = UDim2.fromOffset(FILL_H, FILL_H),
	BackgroundColor3 = UIKit.White, Visible = false, ZIndex = 2 }, objPillBody)
UIKit.corner(objFill, FILL_H / 2)
UIKit.gradient(objFill, "green")
-- reflet brillant qui traverse le remplissage quand il avance (même forme que lui : aucun débord)
local objGlint = make("Frame", { Name = "Glint", Size = UDim2.fromScale(1, 1), BackgroundColor3 = UIKit.White, ZIndex = 2 }, objFill)
UIKit.corner(objGlint, FILL_H / 2)
local objGlintGradient = make("UIGradient", { Rotation = 20, Offset = Vector2.new(-1.2, 0), Transparency = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.4, 1), NumberSequenceKeypoint.new(0.5, 0.2),
	NumberSequenceKeypoint.new(0.6, 1), NumberSequenceKeypoint.new(1, 1) }) }, objGlint)
local objCount = UIKit.text(objPillBody, "", 34, { Position = UDim2.fromOffset(10, 8), Size = UDim2.new(1, -20, 1, -16), ZIndex = 3, TextScaled = true })
make("UITextSizeConstraint", { MaxTextSize = 34 }, objCount) -- « 3 000 / 3 000 » débordait de la pastille
local objFraction = 0

local shown = true -- HUD affiché (Hud.setVisible)

-- Affiche (ou masque avec nil) l'objectif : texte, avancement, total.
local lastObjective = nil
function Hud.setObjective(text: string?, done: number?, total: number?)
	if not text then
		if objective.Visible then
			Tween.play(objective, 0.25, { Position = UDim2.new(0.5, 0, 0, -160) }, Tween.Back, Tween.In)
			task.delay(0.26, function()
				if not lastObjective then
					objective.Visible = false
				end
			end)
		end
		lastObjective = nil
		return
	end
	local isNew = text ~= lastObjective
	lastObjective = text
	objText.Text = Format.upper(text)
	done, total = done or 0, total or 1
	local countText = Format.number(done) .. " / " .. Format.number(total) -- pièces : « 120 k / 250 k »
	local moved = countText ~= objCount.Text
	objCount.Text = countText
	local fraction = math.clamp(done / total, 0, 1)
	Tween.play(objFill, 0.4, { Size = UDim2.fromOffset(math.max(fraction * FILL_W, FILL_H), FILL_H) }, Tween.Quad, Tween.Out)
	objFill.Visible = done > 0
	if fraction > objFraction and not isNew then
		objGlintGradient.Offset = Vector2.new(-1.2, 0)
		Tween.play(objGlintGradient, 0.7, { Offset = Vector2.new(1.2, 0) }, Tween.Quad, Tween.InOut, 0.15)
	end
	objFraction = fraction
	if isNew then
		objective.Visible = true
		objective.Position = UDim2.new(0.5, 0, 0, -160)
		if shown then
			Tween.play(objective, 0.45, { Position = UDim2.new(0.5, 0, 0, 40) }, Tween.Back, Tween.Out)
			UIKit.sound("tick", 1.2)
		end
	elseif moved then
		Tween.punch(objCount, 1.3, 0.3)
	end
end

---------------------------------------------------------------- Visibilité (mini-jeu, cinématiques)

function Hud.isVisible(): boolean
	return shown
end

function Hud.setVisible(on: boolean)
	if on == shown then
		return
	end
	shown = on
	Tween.play(column, 0.3, { Position = UDim2.new(0, if on then 46 else -420, 0.5, -20) }, Tween.Back, if on then Tween.Out else Tween.In)
	Tween.play(bottom, 0.3, { Position = UDim2.new(0.5, 0, 1, if on then -30 else 160) }, Tween.Back, if on then Tween.Out else Tween.In)
	Tween.play(objective, 0.3, { Position = UDim2.new(0.5, 0, 0, if on then 40 else -160) }, Tween.Back, if on then Tween.Out else Tween.In)
end

---------------------------------------------------------------- Mise à jour

local lastCoins = nil
local function update()
	local data = State.data
	if not data then
		return
	end
	-- argent : défilement + « +X » flottant au-dessus de la barre + pulsation du cercle
	-- le revenu de chaque seconde ne fait qu'une petite pièce (pas de « +X » toutes les secondes) ; rien quand le HUD est caché
	if lastCoins and data.Coins > lastCoins and shown then
		local gain = data.Coins - lastCoins
		if gain <= math.ceil(Odds.aquariumIncome(data)) + 1 then
			Hud.incomeTick()
		else
			VFX.floatText(coinItem, "+" .. Format.number(gain), UIKit.Gold, UDim2.fromOffset(150, -36), if gain >= 100 then 50 else 40)
			Tween.punch(coinCircle, 1.2, 0.3)
		end
	elseif lastCoins and data.Coins < lastCoins then
		Tween.punch(coinLabel, 0.9, 0.25)
	end
	coinCounter:set(data.Coins, lastCoins == nil)
	lastCoins = data.Coins

	incomeCounter:set(Odds.aquariumIncome(data))
	local used, capacity = Odds.slots(data)
	levelLabel.Text = "NIV. " .. data.Aquarium.Level
	placesLabel.Text = string.format("%d / %d", used, capacity) -- sans « places » : plus gros, lisible sur téléphone
	placesBar:set(used / capacity)

	-- pastilles « ! »
	local rodAffordable = false
	for _, r in GameConfig.Rods do
		if not data.Rods[r.id] and r.price <= data.Coins and not seen.rods[r.id] then
			rodAffordable = true
		end
	end
	local levels = GameConfig.Aquarium.Levels
	local nextLevel = levels[data.Aquarium.Level + 1]
	local upgradable = nextLevel ~= nil and nextLevel.price <= data.Coins and seen.level < data.Aquarium.Level
	local loose = 0
	for _ in data.Inventory do
		loose += 1
	end
	loose -= #data.Aquarium.Fish
	local full = loose >= GameConfig.Economy.InventoryMax
	-- poissons en attente et place libre dans l'aquarium : on invite à les placer
	local canPlace = false
	for uid, fish in data.Inventory do
		if GameConfig.FishById[fish.Species] and not table.find(data.Aquarium.Fish, uid) and not seen.fish[uid] and used + GameConfig.slotsOf(fish.Species) <= capacity then
			canPlace = true
			break
		end
	end
	tiles.Shop.badge.Visible = rodAffordable or upgradable
	tiles.Rods.badge.Visible = rodAffordable
	tiles.Aquarium.badge.Visible = upgradable
	tiles.Inventory.badge.Visible = full or canPlace
	tiles.Inventory.badge:SetAttribute("Urgent", full)
	Hud.inventoryFull = full
end
refresh = update
State.watch(update)

---------------------------------------------------------------- Pendant ton absence

local away = UIKit.window({ title = "Bon retour !", icon = "Coin", size = Vector2.new(800, 520), header = "purple" })
local awayText = UIKit.text(away.content, "", 34, { Position = UDim2.fromOffset(20, 30), Size = UDim2.new(1, -40, 0, 140), TextWrapped = true })
local awayCoins = UIKit.text(away.content, "", 70, { title = true, Position = UDim2.fromOffset(20, 180), Size = UDim2.new(1, -40, 0, 80), color = UIKit.Gold })
UIKit.button(away.content, { text = "Super !", color = "green", textSize = 40, size = UDim2.fromOffset(300, 84), anchor = Vector2.new(0.5, 1),
	position = UDim2.new(0.5, 0, 1, -24), shine = true, onClick = function(self)
		local holder = self.holder
		Hud.coinBurst(holder.AbsolutePosition + holder.AbsoluteSize / 2, 1000)
		away:close()
	end })

Net.on("Away", function(info)
	awayText.Text = string.format("Pendant ton absence (%s), tes poissons ont travaillé%s :", Format.duration(info.seconds),
		if info.capped then string.format(" (%d h max)", GameConfig.Economy.OfflineCapHours) else "")
	local counter = UIKit.counter(awayCoins, function(v)
		return "+" .. Format.thousands(v)
	end, 1.2)
	task.delay(1.5, function()
		away:open()
		counter:set(0, true)
		task.delay(0.3, function()
			counter:set(info.coins)
		end)
	end)
end)

return Hud
