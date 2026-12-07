-- Outils d'interface partagés par les contrôleurs : création d'éléments, style, messages.
-- Style : arrondi, couleurs vives et douces, gros boutons (mobile d'abord).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Net = require(ReplicatedStorage.Shared.Net)

local UI = {}

UI.Font = Enum.Font.FredokaOne
UI.Dark = Color3.fromRGB(18, 52, 86)
UI.Panel = Color3.fromRGB(30, 80, 120)
UI.Green = Color3.fromRGB(70, 190, 110)
UI.Grey = Color3.fromRGB(120, 125, 135)
UI.Coral = Color3.fromRGB(255, 120, 100)
UI.White = Color3.new(1, 1, 1)

-- Crée une instance avec ses propriétés. Cadres et boutons sont arrondis.
function UI.make(class: string, props, parent: Instance?)
	local obj = Instance.new(class)
	if obj:IsA("TextLabel") or obj:IsA("TextButton") then
		obj.Font = UI.Font
		obj.TextColor3 = UI.White
		obj.TextScaled = false
	end
	for key, value in props do
		obj[key] = value
	end
	if obj:IsA("Frame") or obj:IsA("TextButton") or obj:IsA("ImageButton") then
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0, 12)
		corner.Parent = obj
	end
	obj.Parent = parent
	return obj
end

-- Bouton qui rebondit légèrement au clic (retour visuel sur chaque clic).
function UI.button(props, parent: Instance?, onClick)
	local button = UI.make("TextButton", props, parent)
	local scale = Instance.new("UIScale")
	scale.Parent = button
	button.Activated:Connect(function()
		scale.Scale = 0.9
		TweenService:Create(scale, TweenInfo.new(0.25, Enum.EasingStyle.Back), { Scale = 1 }):Play()
		if onClick then
			onClick()
		end
	end)
	return button
end

UI.gui = UI.make("ScreenGui", { Name = "Hud", ResetOnSpawn = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling },
	Players.LocalPlayer:WaitForChild("PlayerGui"))

-- Mise à l'échelle mobile : l'interface est dessinée pour 1280×720 et réduite sur les petits écrans.
local uiScale = UI.make("UIScale", {}, UI.gui)
local function rescale()
	local size = workspace.CurrentCamera.ViewportSize
	uiScale.Scale = math.clamp(math.min(size.X / 1280, size.Y / 720), 0.5, 1)
end
workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(rescale)
rescale()

-- Fenêtre centrale avec titre et bouton fermer. Une seule fenêtre ouverte à la fois.
local openWindow: Frame? = nil

function UI.window(title: string, size: UDim2)
	local frame = UI.make("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = size,
		BackgroundColor3 = UI.Dark, BackgroundTransparency = 0.05, Visible = false,
	}, UI.gui)
	UI.make("TextLabel", {
		Size = UDim2.new(1, -60, 0, 46), Position = UDim2.fromOffset(14, 4), BackgroundTransparency = 1,
		TextXAlignment = Enum.TextXAlignment.Left, TextSize = 28, Text = title, Name = "Title",
	}, frame)
	UI.button({
		AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -8, 0, 8), Size = UDim2.fromOffset(40, 40),
		BackgroundColor3 = UI.Coral, TextSize = 22, Text = "X",
	}, frame, function()
		UI.close(frame)
	end)
	return frame
end

function UI.open(frame: Frame)
	if openWindow and openWindow ~= frame then
		openWindow.Visible = false
	end
	openWindow = frame
	frame.Visible = true
end

function UI.close(frame: Frame)
	frame.Visible = false
	if openWindow == frame then
		openWindow = nil
	end
end

function UI.toggle(frame: Frame)
	if frame.Visible then
		UI.close(frame)
	else
		UI.open(frame)
	end
end

-- Message temporaire en bas de l'écran.
local toast = UI.make("TextLabel", {
	AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -110), Size = UDim2.fromOffset(480, 44),
	BackgroundColor3 = UI.Dark, BackgroundTransparency = 0.15, TextSize = 20, TextWrapped = true, Visible = false,
	ZIndex = 20,
}, UI.gui)
UI.make("UICorner", { CornerRadius = UDim.new(0, 12) }, toast)
local toastId = 0
local KIND_COLORS = { warning = Color3.fromRGB(255, 200, 80), reward = Color3.fromRGB(255, 230, 120), success = Color3.fromRGB(140, 255, 160) }

function UI.toast(text: string, kind: string?)
	toastId += 1
	local id = toastId
	toast.Text = text
	toast.TextColor3 = KIND_COLORS[kind or ""] or UI.White
	toast.Visible = true
	task.delay(3, function()
		if toastId == id then
			toast.Visible = false
		end
	end)
end

-- Réponse du serveur à une demande : affiche la raison d'un refus.
function UI.feedback(response, successText: string?)
	if response.ok then
		if successText then
			UI.toast(successText, "success")
		end
	else
		UI.toast(response.reason or "Action impossible.", "warning")
	end
	return response.ok
end

Net.on("Notify", function(text, kind)
	UI.toast(text, kind)
end)

return UI
