-- HUD : colonne de tuiles à gauche (Boutique, Inventaire, Aquarium, Cannes) et barres en bas (pièces, revenu,
-- niveau de l'aquarium). Les nombres défilent, un « +X » monte à chaque gain, l'icône pièce pulse.
-- Pastille « ! » qui pulse quand une action est possible. Petit écran « pendant ton absence ».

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
	{ id = "Shop", text = "Boutique", icon = "Shop", color = "red" },
	{ id = "Inventory", text = "Inventaire", icon = "Bag", color = "orange" },
	{ id = "Aquarium", text = "Aquarium", icon = "Aquarium", color = "blue" },
	{ id = "Rods", text = "Cannes", icon = "Rod", color = "green" },
}
local TILE = 86
local column = make("Frame", { Name = "Tiles", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 16, 0.46, 0),
	Size = UDim2.fromOffset(TILE * 2 + 12, TILE * 2 + 12), BackgroundTransparency = 1 }, root)

local tiles = {}
local handlers = {}

for i, def in TILES do
	local col, row = (i - 1) % 2, (i - 1) // 2
	local btn = UIKit.button(column, { color = def.color, size = UDim2.fromOffset(TILE, TILE), position = UDim2.fromOffset(col * (TILE + 12), row * (TILE + 12)),
		radius = 16, name = def.id, onClick = function()
			if handlers[def.id] then
				handlers[def.id]()
			end
		end })
	-- l'icône dépasse du cadre et flotte (±3 px, sinus 2 s, décalée entre tuiles)
	local icon = UIKit.icon(btn.body, def.icon, 66, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.36, 0), ZIndex = btn.holder.ZIndex + 3 })
	Tween.every(icon, function(t)
		icon.Position = UDim2.new(0.5, 0, 0.36, math.sin((t + i * 0.5) * math.pi) * 3 - 6)
	end)
	UIKit.text(btn.body, def.text, 17, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -2), Size = UDim2.new(1, 4, 0, 20),
		ZIndex = btn.holder.ZIndex + 4 })
	UIKit.sweep(btn.body, 4, i * 0.9) -- reflet toutes les 4 s, décalé
	tiles[def.id] = { button = btn, badge = UIKit.badge(btn.holder) }
	Tween.pop(btn.holder, 0.2 + i * 0.06)
end

-- Associe une action à une tuile (appelé par les contrôleurs des fenêtres).
function Hud.bind(id: string, fn: () -> ())
	handlers[id] = fn
end

function Hud.tile(id: string)
	return tiles[id] and tiles[id].button.holder
end

---------------------------------------------------------------- Barres du bas

local bottom = make("Frame", { Name = "Bottom", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, if UIKit.touch then -22 else -14),
	Size = UDim2.fromOffset(560, 116), BackgroundTransparency = 1 }, root)

local levelBar = UIKit.bar(bottom, { size = UDim2.fromOffset(560, 36), position = UDim2.fromOffset(0, 0), color = "cyan", textSize = 19, name = "AquariumBar" })

local function stat(x: number, width: number, color: string)
	local body, holder = UIKit.panel(bottom, { color = color, size = UDim2.fromOffset(width, 62), position = UDim2.fromOffset(x, 48), radius = 14, stroke = 3.5 })
	return body, holder
end

-- Pièces
local coinBody, coinHolder = stat(0, 250, "yellow")
local coinIcon = UIKit.coin(coinBody, 46, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0, 30, 0.5, 0), ZIndex = 5 })
local coinLabel = UIKit.text(coinBody, "0", 32, { Position = UDim2.fromOffset(58, 0), Size = UDim2.new(1, -64, 1, 0), TextXAlignment = Enum.TextXAlignment.Left,
	ZIndex = 5, TextScaled = true })
make("UITextSizeConstraint", { MaxTextSize = 34 }, coinLabel)
local coinCounter = UIKit.counter(coinLabel, function(v)
	return Format.thousands(v)
end)

-- Revenu par seconde
local incomeBody = stat(262, 150, "green")
local incomeLabel = UIKit.text(incomeBody, "+0/s", 26, { Size = UDim2.fromScale(1, 1), ZIndex = 5, TextScaled = true })
make("UITextSizeConstraint", { MaxTextSize = 28 }, incomeLabel)
make("UIPadding", { PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8) }, incomeLabel)
local incomeCounter = UIKit.counter(incomeLabel, function(v)
	return "+" .. Format.rate(v) .. "/s"
end)

-- Canne équipée (chance)
local rodBody, rodHolder = stat(424, 136, "purple")
local rodLabel = UIKit.text(rodBody, "", 18, { Size = UDim2.fromScale(1, 1), ZIndex = 5, TextWrapped = true, LineHeight = 0.95 })
make("UIPadding", { PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 6) }, rodLabel)
local rodButton = make("TextButton", { Text = "", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 9 }, rodHolder)
rodButton.Activated:Connect(function()
	if handlers.Rods then
		UIKit.sound("click")
		handlers.Rods()
	end
end)

for i, holder in { levelBar.holder, coinHolder, incomeBody.Parent, rodHolder } do
	Tween.pop(holder, 0.1 + i * 0.07)
end

-- Cible des pièces qui volent.
function Hud.coinTarget(): GuiObject
	return coinIcon
end

-- Pièces qui volent depuis un point de l'écran (pixels) jusqu'au compteur.
function Hud.coinBurst(from: Vector2, amount: number)
	local count = math.clamp(math.floor(math.log10(math.max(amount, 1)) * 4) + 8, 8, 20)
	VFX.coinsTo(from, coinIcon, count, function()
		Tween.punch(coinIcon, 1.25, 0.15)
	end)
end

---------------------------------------------------------------- Mise à jour

local lastCoins = nil
local function update()
	local data = State.data
	if not data then
		return
	end
	-- pièces : défilement + « +X » flottant + pulsation de l'icône
	if lastCoins and data.Coins > lastCoins then
		local gain = data.Coins - lastCoins
		VFX.floatText(bottom, "+" .. Format.number(gain), Color3.fromRGB(255, 230, 90), UDim2.fromOffset(150, 30), if gain >= 100 then 30 else 24)
		Tween.punch(coinIcon, 1.2, 0.3)
	elseif lastCoins and data.Coins < lastCoins then
		Tween.punch(coinLabel, 0.9, 0.25)
	end
	coinCounter:set(data.Coins, lastCoins == nil)
	lastCoins = data.Coins

	incomeCounter:set(Odds.aquariumIncome(data))
	local levels = GameConfig.Aquarium.Levels
	local level = levels[data.Aquarium.Level]
	local placed = #data.Aquarium.Fish
	levelBar:set(placed / level.capacity, string.format("Aquarium niv. %d · %d / %d poissons", data.Aquarium.Level, placed, level.capacity))
	local rod = GameConfig.RodsById[data.Rod]
	rodLabel.Text = string.format("%s\n<font size=\"15\">Chance ×%s</font>", rod.name:gsub("^Canne ", ""):gsub("^en ", ""):gsub("^de ", ""), tostring(rod.luck))

	-- pastilles « ! »
	local rodAffordable = false
	for _, r in GameConfig.Rods do
		if not data.Rods[r.id] and r.price <= data.Coins then
			rodAffordable = true
		end
	end
	local nextLevel = levels[data.Aquarium.Level + 1]
	local upgradable = nextLevel ~= nil and nextLevel.price <= data.Coins
	local loose = 0
	for _ in data.Inventory do
		loose += 1
	end
	loose -= placed
	local full = loose >= GameConfig.Economy.InventoryMax
	-- poissons en attente et place libre dans l'aquarium : on invite à les placer
	local canPlace = loose > 0 and placed < level.capacity
	tiles.Shop.badge.Visible = rodAffordable or upgradable
	tiles.Rods.badge.Visible = rodAffordable
	tiles.Aquarium.badge.Visible = upgradable
	tiles.Inventory.badge.Visible = full or canPlace
end
State.watch(update)

---------------------------------------------------------------- Pendant ton absence

local away = UIKit.window({ title = "Bon retour !", icon = "Coin", color = "purple", size = Vector2.new(520, 330) })
local awayText = UIKit.text(away.content, "", 26, { Position = UDim2.fromOffset(10, 16), Size = UDim2.new(1, -20, 0, 120), TextWrapped = true })
local awayCoins = UIKit.text(away.content, "", 46, { Position = UDim2.fromOffset(10, 130), Size = UDim2.new(1, -20, 0, 52), TextColor3 = Color3.fromRGB(255, 225, 80),
	FontFace = UIKit.TitleFont })
UIKit.button(away.content, { text = "Super !", color = "green", size = UDim2.fromOffset(200, 56), anchor = Vector2.new(0.5, 1),
	position = UDim2.new(0.5, 0, 1, -10), shine = true, onClick = function(self)
		local holder = self.holder
		Hud.coinBurst(holder.AbsolutePosition + holder.AbsoluteSize / 2, 1000)
		away:close()
	end })

Net.on("Away", function(info)
	awayText.Text = string.format("Pendant ton absence (%s), tes poissons ont travaillé%s :", Format.duration(info.seconds),
		if info.capped then string.format(" (%d h max)", GameConfig.Economy.OfflineCapHours) else "")
	local counter = UIKit.counter(awayCoins, function(v)
		return "+" .. Format.thousands(v) .. " pièces"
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
