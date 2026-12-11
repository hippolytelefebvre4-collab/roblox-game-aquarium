-- Carnet de collection : toutes les espèces, de la plus commune à la plus rare.
-- Espèce déjà pêchée (profil.Species) : carte normale, poisson 3D qui nage sur place.
-- Pas encore pêchée : silhouette noire qui nage aussi, et « ??? » (on voit la rareté et le prix, pour donner envie).
-- S'ouvre depuis l'inventaire (bouton COLLECTION).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local GameConfig = require(Shared.GameConfig)
local Util = require(Shared.Util)
local Preview = require(script.Parent.Preview)
local State = require(script.Parent.State)
local UIKit = require(script.Parent.UIKit)

local Collection = {}

local make = UIKit.make
local window = UIKit.window({ title = "COLLECTION", icon = "Fish", size = Vector2.new(1560, 880), header = "purple" })
local content = window.content

local progress = UIKit.bar(content, { size = UDim2.fromOffset(520, 52), position = UDim2.fromOffset(66, 22), color = "purple", radius = 26, stroke = 5, textSize = 30 })
UIKit.icon(progress.holder, "Fish", 76, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0, 0, 0.5, -4), Rotation = -8 })

local scroll = make("ScrollingFrame", { Name = "Grid", Position = UDim2.fromOffset(16, 96), Size = UDim2.new(1, -32, 1, -112), BackgroundTransparency = 1,
	ScrollBarThickness = 12, ScrollBarImageColor3 = UIKit.hex(0xFFD84A), CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y,
	BorderSizePixel = 0, ScrollingDirection = Enum.ScrollingDirection.Y }, content)
make("UIGridLayout", { CellSize = UDim2.fromOffset(220, 290), CellPadding = UDim2.fromOffset(28, 40), SortOrder = Enum.SortOrder.LayoutOrder,
	HorizontalAlignment = Enum.HorizontalAlignment.Left }, scroll)
make("UIPadding", { PaddingTop = UDim.new(0, 30), PaddingBottom = UDim.new(0, 20), PaddingLeft = UDim.new(0, 12) }, scroll)

local shown = {} -- [id d'espèce] = true si la carte affichée est celle d'une espèce découverte

local function card(species, known: boolean, order: number)
	local old = scroll:FindFirstChild(species.id)
	if old then
		old:Destroy()
	end
	local face = if known then species else { id = species.id, name = "???", rarity = species.rarity, color = Color3.new(0, 0, 0) }
	local c = UIKit.fishCard(scroll, { species = face, weight = species.weight[2], value = species.value, slots = GameConfig.slotsOf(species), income = species.income,
		view = function(view)
			-- silhouette : le rendu du ViewportFrame est multiplié par du noir
			Preview.fish(view, species.id, true, if known then nil else { ImageColor3 = Color3.new(0, 0, 0) })
		end })
	c.holder.Name = species.id
	c.holder.LayoutOrder = order
	shown[species.id] = known
end

local function refresh()
	local known = State.data and State.data.Species or {}
	for order, species in GameConfig.Fish do
		local isKnown = known[species.id] == true
		if shown[species.id] ~= isKnown then
			card(species, isKnown, order)
		end
	end
	local count, total = Util.count(known), #GameConfig.Fish
	progress:set(count / total, string.format("%d / %d espèces", count, total))
end

function Collection.open()
	window:open()
	refresh()
end

State.watch(function()
	if window:isOpen() then
		refresh()
	end
end)

return Collection
