-- Interface : solde de pièces, place dans l'aquarium, boutique d'œufs, messages.
-- N'affiche que ce que le serveur envoie ; un achat n'est qu'une demande, que le serveur vérifie.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Format = require(ReplicatedStorage.Shared.Format)
local State = require(script.Parent.State)

local Hud = {}

local FONT = Enum.Font.FredokaOne
local DARK = Color3.fromRGB(20, 40, 70)

function Hud.make(class: string, props, parent: Instance?)
	local obj = Instance.new(class)
	for k, v in props do
		obj[k] = v
	end
	if class == "Frame" or class == "TextButton" then
		Instance.new("UICorner").Parent = obj
	end
	obj.Parent = parent
	return obj
end
local make = Hud.make

local gui = make("ScreenGui", { Name = "Hud", ResetOnSpawn = false, IgnoreGuiInset = false },
	Players.LocalPlayer:WaitForChild("PlayerGui"))
Hud.gui = gui

-- Solde et place dans l'aquarium, en haut au centre
local topBar = make("TextLabel", {
	AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 8), Size = UDim2.fromOffset(280, 44),
	BackgroundColor3 = DARK, BackgroundTransparency = 0.2, TextColor3 = Color3.new(1, 1, 1),
	Font = FONT, TextSize = 26, Text = "…",
}, gui)
make("UICorner", {}, topBar)

-- Message temporaire en bas de l'écran
local toast = make("TextLabel", {
	AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -90), Size = UDim2.fromOffset(460, 40),
	BackgroundColor3 = DARK, BackgroundTransparency = 0.2, TextColor3 = Color3.new(1, 1, 1),
	Font = FONT, TextSize = 20, TextWrapped = true, Visible = false,
}, gui)
make("UICorner", {}, toast)
local toastId = 0

function Hud.toast(text: string)
	toastId += 1
	local id = toastId
	toast.Text = text
	toast.Visible = true
	task.delay(3, function()
		if toastId == id then
			toast.Visible = false
		end
	end)
end

-- Boutique d'œufs
local shopButton = make("TextButton", {
	AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 12, 0.5, 0), Size = UDim2.fromOffset(130, 50),
	BackgroundColor3 = Color3.fromRGB(255, 190, 60), TextColor3 = DARK, Font = FONT, TextSize = 24,
	Text = "🥚 Boutique",
}, gui)

local shop = make("Frame", {
	AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(420, 400),
	BackgroundColor3 = DARK, BackgroundTransparency = 0.1, Visible = false,
}, gui)
make("TextLabel", {
	Size = UDim2.new(1, 0, 0, 44), BackgroundTransparency = 1, TextColor3 = Color3.new(1, 1, 1),
	Font = FONT, TextSize = 28, Text = "Boutique d'œufs",
}, shop)
make("TextButton", {
	AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -6, 0, 6), Size = UDim2.fromOffset(32, 32),
	BackgroundColor3 = Color3.fromRGB(220, 80, 80), TextColor3 = Color3.new(1, 1, 1), Font = FONT, TextSize = 20,
	Text = "X",
}, shop).Activated:Connect(function()
	shop.Visible = false
end)
local list = make("Frame", {
	Position = UDim2.fromOffset(10, 50), Size = UDim2.new(1, -20, 1, -60), BackgroundTransparency = 1,
}, shop)
make("UIListLayout", { Padding = UDim.new(0, 6) }, list)

local buyButtons = {} -- [speciesId] = TextButton

for _, species in Config.Species do
	local rarity = Config.RaritiesById[species.rarity]
	local row = make("Frame", { Size = UDim2.new(1, 0, 0, 62), BackgroundColor3 = Color3.fromRGB(40, 70, 110) }, list)
	make("Frame", { Position = UDim2.fromOffset(8, 11), Size = UDim2.fromOffset(40, 40), BackgroundColor3 = species.color }, row)
	make("TextLabel", {
		Position = UDim2.fromOffset(58, 6), Size = UDim2.new(1, -180, 0, 26), BackgroundTransparency = 1,
		TextXAlignment = Enum.TextXAlignment.Left, Font = FONT, TextSize = 22, TextColor3 = rarity.color,
		Text = species.name,
	}, row)
	make("TextLabel", {
		Position = UDim2.fromOffset(58, 32), Size = UDim2.new(1, -180, 0, 22), BackgroundTransparency = 1,
		TextXAlignment = Enum.TextXAlignment.Left, Font = FONT, TextSize = 16, TextColor3 = Color3.fromRGB(200, 220, 240),
		Text = string.format("%s · adulte en %s · revente %d 🪙", rarity.name, Format.duration(species.growSeconds), species.sellPrice),
	}, row)
	local buy = make("TextButton", {
		AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -8, 0.5, 0), Size = UDim2.fromOffset(110, 44),
		Font = FONT, TextSize = 22, TextColor3 = Color3.new(1, 1, 1), Text = species.eggPrice .. " 🪙",
	}, row)
	buy.Activated:Connect(function()
		local response = State.request("buyEgg", species.id)
		Hud.toast(if response.ok then "Œuf de " .. species.name .. " posé dans ton aquarium !"
			else response.reason or "Achat impossible.")
	end)
	buyButtons[species.id] = buy
end

shopButton.Activated:Connect(function()
	shop.Visible = not shop.Visible
end)

local function refresh()
	local data = State.data
	if not data then
		return
	end
	local fishCount = 0
	for _ in data.fish do
		fishCount += 1
	end
	topBar.Text = string.format("🪙 %d    🐟 %d/%d", data.coins, fishCount, Config.TankCapacity)
	-- vert = assez de pièces, gris = pas encore (le serveur revérifie de toute façon)
	for id, button in buyButtons do
		local affordable = data.coins >= Config.SpeciesById[id].eggPrice
		button.BackgroundColor3 = if affordable then Color3.fromRGB(70, 180, 90) else Color3.fromRGB(110, 110, 120)
	end
end

State.changed.Event:Connect(refresh)
refresh()

State.remotes:WaitForChild("Notify").OnClientEvent:Connect(function(text)
	Hud.toast(text)
end)

return Hud
