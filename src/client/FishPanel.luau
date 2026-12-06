-- Clic (ou toucher) sur un poisson : fiche avec nom, stade, temps restant et bouton « Vendre ».
-- Le stade se calcule ici avec Growth, comme sur le serveur ; la vente reste une demande que le serveur vérifie.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.Config)
local Format = require(ReplicatedStorage.Shared.Format)
local Growth = require(ReplicatedStorage.Shared.Growth)
local Hud = require(script.Parent.Hud)
local State = require(script.Parent.State)

local make = Hud.make
local FONT = Enum.Font.FredokaOne
local WHITE = Color3.new(1, 1, 1)
local player = Players.LocalPlayer

local panel = make("Frame", {
	AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12, 0.5, 0), Size = UDim2.fromOffset(280, 220),
	BackgroundColor3 = Color3.fromRGB(20, 40, 70), BackgroundTransparency = 0.1, Visible = false,
}, Hud.gui)
local title = make("TextLabel", {
	Position = UDim2.fromOffset(12, 8), Size = UDim2.new(1, -56, 0, 32), BackgroundTransparency = 1,
	TextXAlignment = Enum.TextXAlignment.Left, Font = FONT, TextSize = 26, TextColor3 = WHITE,
}, panel)
local closeButton = make("TextButton", {
	AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -8, 0, 8), Size = UDim2.fromOffset(32, 32),
	BackgroundColor3 = Color3.fromRGB(220, 80, 80), TextColor3 = WHITE, Font = FONT, TextSize = 20, Text = "X",
}, panel)
local info = make("TextLabel", {
	Position = UDim2.fromOffset(12, 44), Size = UDim2.new(1, -24, 0, 56), BackgroundTransparency = 1,
	TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, Font = FONT,
	TextSize = 18, TextColor3 = Color3.fromRGB(200, 220, 240), TextWrapped = true,
}, panel)
local bar = make("Frame", {
	Position = UDim2.fromOffset(12, 108), Size = UDim2.new(1, -24, 0, 16), BackgroundColor3 = Color3.fromRGB(50, 70, 100),
}, panel)
local fill = make("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = Color3.fromRGB(90, 200, 255) }, bar)
local sellButton = make("TextButton", {
	AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -12), Size = UDim2.new(1, -24, 0, 56),
	Font = FONT, TextSize = 24, TextColor3 = WHITE,
}, panel)

local current: BasePart? = nil -- poisson affiché
local openId = 0 -- change à chaque ouverture, arrête l'ancienne mise à jour

local function close()
	current = nil
	openId += 1
	panel.Visible = false
end

-- Recalcule la fiche. Les attributs du poisson suffisent, même pour l'aquarium d'un autre joueur.
local function refresh()
	local part = current
	if not part or not part.Parent then
		close() -- vendu ou propriétaire parti
		return
	end
	local fish = { species = part:GetAttribute("Species"), bornAt = part:GetAttribute("BornAt") }
	local species = Config.SpeciesById[fish.species]
	if not species or not fish.bornAt then
		return
	end
	local rarity = Config.RaritiesById[species.rarity]
	local now = State.now()
	local adult = Growth.isAdult(fish, now)
	local mine = part:GetAttribute("OwnerUserId") == player.UserId

	title.Text = species.name
	title.TextColor3 = rarity.color
	info.Text = string.format("%s · %s\n%s", rarity.name, Growth.stage(fish, now).name,
		if adult then "Adulte ! Prêt à vendre." else "Adulte dans " .. Format.duration(Growth.remaining(fish, now)))
	fill.Size = UDim2.fromScale(Growth.progress(fish, now), 1)
	fill.BackgroundColor3 = if adult then Color3.fromRGB(90, 200, 110) else Color3.fromRGB(90, 200, 255)

	sellButton.Visible = mine
	sellButton.Active = adult
	sellButton.AutoButtonColor = adult
	sellButton.Text = if adult then "Vendre  +" .. species.sellPrice .. " 🪙" else "Pas encore adulte"
	sellButton.BackgroundColor3 = if adult then Color3.fromRGB(70, 180, 90) else Color3.fromRGB(110, 110, 120)
end

local function open(part: BasePart)
	current = part
	openId += 1
	local id = openId
	panel.Visible = true
	refresh()
	-- Compte à rebours : une mise à jour par seconde, seulement tant que la fiche est ouverte.
	task.spawn(function()
		while openId == id do
			task.wait(1)
			if openId == id then
				refresh()
			end
		end
	end)
end

closeButton.Activated:Connect(close)

sellButton.Activated:Connect(function()
	local part = current
	if not part or not sellButton.Active then
		return
	end
	local response = State.request("sellFish", part:GetAttribute("FishId"))
	if response.ok then
		Hud.toast("Vendu ! +" .. response.amount .. " 🪙")
		close()
	else
		Hud.toast(response.reason or "Vente impossible.")
	end
end)

-- Trouve le poisson sous le curseur ou le doigt. Le rayon ne touche que les poissons,
-- pour passer à travers la vitre de l'aquarium.
local function pick(screenPosition)
	local tanks = workspace:FindFirstChild("Tanks")
	if not tanks then
		return
	end
	local folders = {}
	for _, tank in tanks:GetChildren() do
		table.insert(folders, tank:FindFirstChild("Fish"))
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = folders
	local ray = workspace.CurrentCamera:ScreenPointToRay(screenPosition.X, screenPosition.Y)
	local result = workspace:Raycast(ray.Origin, ray.Direction * 300, params)
	if result and result.Instance:GetAttribute("FishId") then
		open(result.Instance)
	end
end

UserInputService.InputBegan:Connect(function(input, processedByUI)
	if not processedByUI and input.UserInputType == Enum.UserInputType.MouseButton1 then
		pick(input.Position)
	end
end)

UserInputService.TouchTapInWorld:Connect(function(position, processedByUI)
	if not processedByUI then
		pick(position)
	end
end)

return {}
