-- Écran de chargement (ReplicatedFirst : s'affiche avant tout le reste).
-- Reste jusqu'au chargement du jeu et à la réception des données du joueur (remote Sync), 20 s au plus.

local Players = game:GetService("Players")
local ReplicatedFirst = game:GetService("ReplicatedFirst")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

ReplicatedFirst:RemoveDefaultLoadingScreen()

local gui = Instance.new("ScreenGui")
gui.Name = "Loading"
gui.IgnoreGuiInset = true
gui.DisplayOrder = 100
gui.ResetOnSpawn = false

local background = Instance.new("Frame")
background.Size = UDim2.fromScale(1, 1)
background.BackgroundColor3 = Color3.fromRGB(10, 18, 40)
background.Parent = gui
local gradient = Instance.new("UIGradient")
gradient.Color = ColorSequence.new(Color3.fromRGB(40, 60, 130), Color3.fromRGB(8, 12, 35))
gradient.Rotation = 90
gradient.Parent = background

local function text(content: string, y: number, size: number, dy: number?)
	local label = Instance.new("TextLabel")
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.Position = UDim2.new(0.5, 0, y, dy or 0)
	label.Size = UDim2.new(0.9, 0, 0, size + 10)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.TextColor3 = Color3.new(1, 1, 1)
	label.Text = content
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(7, 26, 46)
	stroke.Thickness = math.clamp(size / 12, 1.5, 4)
	stroke.Parent = label
	label.Parent = background
	return label
end

text("Faire pousser un aquarium", 0.38, 64)
text("Le lac de nuit", 0.38, 30, 64) -- collé sous le titre en pixels : en proportion, il le chevauchait sur téléphone
local tip = text("Pêche au bout du ponton, puis place tes poissons dans ton aquarium !", 0.75, 20)
local fish = text("🎣", 0.38, 48, -66) -- au-dessus du titre : à 0.6 elle recouvrait le sous-titre sur téléphone
gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

local tips = {
	"Pêche au bout du ponton, puis place tes poissons dans ton aquarium !",
	"Tes poissons rapportent des pièces chaque seconde, même hors ligne.",
	"Une meilleure canne attrape plus souvent des poissons rares.",
	"Vise la zone MAX de la jauge pour ne pas laisser filer ta prise.",
	"Agrandis ton aquarium pour y mettre plus de poissons.",
}
local running = true
task.spawn(function()
	local i = 1
	while running do
		fish.Rotation = math.sin(os.clock() * 3) * 15
		if os.clock() % 4 < 0.05 then
			i = i % #tips + 1
			tip.Text = tips[i]
		end
		task.wait(0.03)
	end
end)

-- Attend le jeu chargé et les premières données (ou 20 s, pour ne jamais bloquer).
local start = os.clock()
if not game:IsLoaded() then
	game.Loaded:Wait()
end
local synced = false
task.spawn(function()
	local remotes = ReplicatedStorage:WaitForChild("Remotes", 20)
	local sync = remotes and remotes:WaitForChild("Sync", 20)
	if sync then
		sync.OnClientEvent:Once(function()
			synced = true
		end)
	end
end)
while not synced and os.clock() - start < 20 do
	task.wait(0.1)
end

running = false
local fade = TweenInfo.new(0.6)
TweenService:Create(background, fade, { BackgroundTransparency = 1 }):Play()
for _, child in background:GetChildren() do
	if child:IsA("TextLabel") then
		TweenService:Create(child, fade, { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
	end
end
task.wait(0.6)
gui:Destroy()
