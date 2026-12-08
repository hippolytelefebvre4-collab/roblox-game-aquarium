-- Social : liste des aquarium à visiter, bandeau d'annonces, compagnons qui suivent les joueurs.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage.Shared
local FishConfig = require(Shared.Config.Fish)
local Mutations = require(Shared.Config.Mutations)
local Rarities = require(Shared.Config.Rarities)
local Net = require(Shared.Net)
local FX = require(script.Parent.FX)
local Hud = require(script.Parent.Hud)
local UI = require(script.Parent.UI)

local player = Players.LocalPlayer

---------------------------------------------------------------- Visites

local window = UI.window("Visiter un aquarium", UDim2.fromOffset(420, 420))
local list = UI.make("ScrollingFrame", {
	Position = UDim2.fromOffset(12, 50), Size = UDim2.new(1, -24, 1, -62), BackgroundTransparency = 1,
	CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollBarThickness = 6,
}, window)
UI.make("UIListLayout", { Padding = UDim.new(0, 6) }, list)

local function refreshVisits()
	for _, child in list:GetChildren() do
		if child:IsA("TextButton") then
			child:Destroy()
		end
	end
	for _, other in Players:GetPlayers() do
		if other ~= player then
			UI.button({ Size = UDim2.new(1, -8, 0, 44), BackgroundColor3 = UI.Green, TextSize = 18, Text = "🐠 Aquarium de " .. other.DisplayName }, list, function()
				if UI.feedback(Net.request("VisitPlot", other.UserId)) then
					UI.close(window)
				end
			end)
		end
	end
end

Hud.addButton("👥 Visiter", 9, function()
	refreshVisits()
	UI.toggle(window)
end, "visit")

---------------------------------------------------------------- Annonces

local banner = UI.make("TextLabel", {
	AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 130), Size = UDim2.fromOffset(640, 46),
	BackgroundColor3 = UI.Dark, BackgroundTransparency = 0.15, TextSize = 22, Visible = false, ZIndex = 25, TextWrapped = true,
}, UI.gui)
UI.make("UICorner", { CornerRadius = UDim.new(0, 12) }, banner)
local bannerStroke = UI.make("UIStroke", { Thickness = 3 }, banner)
local bannerId = 0

Net.on("Announce", function(text, rarityId)
	local rarity = Rarities.ById[rarityId]
	bannerId += 1
	local id = bannerId
	banner.Text = text
	bannerStroke.Color = if rarity then rarity.color else UI.White
	banner.Visible = true
	banner.Position = UDim2.new(0.5, 0, 0, 90)
	TweenService:Create(banner, TweenInfo.new(0.4, Enum.EasingStyle.Back), { Position = UDim2.new(0.5, 0, 0, 130) }):Play()
	FX.sound("reward")
	task.delay(5, function()
		if bannerId == id then
			banner.Visible = false
		end
	end)
end)

---------------------------------------------------------------- Compagnons

local pets = {} -- [Player] = Part

local function petPart(owner: Player): BasePart?
	local speciesId = owner:GetAttribute("PetSpecies")
	local species = speciesId and FishConfig.ById[speciesId]
	if not species then
		return nil
	end
	local mutation = owner:GetAttribute("PetMutation") and Mutations.ById[owner:GetAttribute("PetMutation")]
	local part = Instance.new("Part")
	part.Name = "Pet_" .. owner.UserId
	part.Shape = Enum.PartType.Ball
	part.Size = Vector3.new(1.6, 1, 1)
	part.Color = if mutation then mutation.color else species.color
	part.Material = if mutation then Enum.Material.Neon else Enum.Material.SmoothPlastic
	part.Anchored, part.CanCollide, part.CanQuery, part.CastShadow = true, false, false, false
	local bubble = Instance.new("Part")
	bubble.Shape = Enum.PartType.Ball
	bubble.Size = Vector3.new(2.6, 2.6, 2.6)
	bubble.Transparency = 0.8
	bubble.Material = Enum.Material.Glass
	bubble.Color = Color3.fromRGB(180, 230, 255)
	bubble.Anchored, bubble.CanCollide, bubble.CanQuery = true, false, false
	bubble.Name = "Bubble"
	bubble.Parent = part
	part.Parent = workspace
	return part
end

local function refreshPet(owner: Player)
	if pets[owner] then
		pets[owner]:Destroy()
		pets[owner] = nil
	end
	pets[owner] = petPart(owner)
end

local function watch(owner: Player)
	refreshPet(owner)
	owner:GetAttributeChangedSignal("PetSpecies"):Connect(function()
		refreshPet(owner)
	end)
	owner:GetAttributeChangedSignal("PetMutation"):Connect(function()
		refreshPet(owner)
	end)
end
Players.PlayerAdded:Connect(watch)
for _, other in Players:GetPlayers() do
	task.spawn(watch, other)
end
Players.PlayerRemoving:Connect(function(owner)
	if pets[owner] then
		pets[owner]:Destroy()
		pets[owner] = nil
	end
end)

-- Le compagnon flotte à côté de l'épaule de son maître (animation locale, aucun réseau).
RunService.RenderStepped:Connect(function(dt)
	local t = os.clock()
	for owner, part in pets do
		local root = owner.Character and owner.Character:FindFirstChild("HumanoidRootPart")
		if root then
			local goal = root.CFrame * CFrame.new(2.5, 1.5 + math.sin(t * 2) * 0.3, 1)
			local cf = part.CFrame:Lerp(goal, math.min(1, dt * 6))
			part.CFrame = cf
			part.Bubble.CFrame = cf
		end
	end
end)

return {}
