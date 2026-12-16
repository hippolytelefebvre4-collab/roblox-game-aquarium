-- Pluie d'étoiles filantes (Shared/Event) côté client : annonce 1 min avant et au début, bandeau doré avec le temps restant,
-- étoiles filantes qui traversent le ciel autour du joueur. La chance ×2 elle-même est appliquée par le serveur.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local Event = require(Shared.Event)
local Format = require(Shared.Format)
local GameConfig = require(Shared.GameConfig)
local Hud = require(script.Parent.Hud)
local Tween = require(script.Parent.Tween)
local UIKit = require(script.Parent.UIKit)

local E = GameConfig.Event
local make = UIKit.make

-- bandeau sous l'objectif
local banner = make("Frame", { Name = "EventBanner", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 150), Size = UDim2.fromOffset(620, 64),
	BackgroundTransparency = 1, Visible = false }, UIKit.hud)
local body = UIKit.panel(banner, { color = "orange", size = UDim2.fromScale(1, 1), radius = 32, stroke = 5, lip = 6 })
local label = UIKit.text(body, "", 30, { title = true, Size = UDim2.fromScale(1, 1), TextScaled = true })
make("UITextSizeConstraint", { MaxTextSize = 30 }, label)
make("UIPadding", { PaddingLeft = UDim.new(0, 20), PaddingRight = UDim.new(0, 20), PaddingTop = UDim.new(0, 8), PaddingBottom = UDim.new(0, 12) }, body)

-- Étoile filante : petite boule Neon avec traînée, en diagonale dans le ciel, au-dessus et autour de la caméra.
local folder = make("Folder", { Name = "ShootingStars" }, workspace)
local function shootingStar()
	local cam = workspace.CurrentCamera.CFrame.Position
	local a = math.random() * math.pi * 2
	local from = cam + Vector3.new(math.cos(a) * 120, 90 + math.random() * 40, math.sin(a) * 120)
	local dir = Vector3.new(math.cos(a + 2.2), -0.35, math.sin(a + 2.2)).Unit
	local star = make("Part", { Shape = Enum.PartType.Ball, Size = Vector3.one * 1.2, Material = Enum.Material.Neon, Color = Color3.fromRGB(255, 240, 200),
		Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false, CFrame = CFrame.new(from) }, folder)
	local a0 = make("Attachment", { Position = Vector3.new(0, 0.5, 0) }, star)
	local a1 = make("Attachment", { Position = Vector3.new(0, -0.5, 0) }, star)
	make("Trail", { Attachment0 = a0, Attachment1 = a1, Lifetime = 0.6, LightEmission = 1, LightInfluence = 0, FaceCamera = true,
		Color = ColorSequence.new(Color3.fromRGB(255, 250, 230), Color3.fromRGB(255, 160, 220)), Transparency = NumberSequence.new(0, 1),
		WidthScale = NumberSequence.new(1, 0) }, star)
	Tween.play(star, 1.4, { CFrame = CFrame.new(from + dir * 160) }, Enum.EasingStyle.Linear)
	task.delay(2.1, star.Destroy, star)
end

local function clock(seconds: number): string
	seconds = math.max(math.floor(seconds), 0)
	return string.format("%d:%02d", seconds // 60, seconds % 60)
end

local wasActive = Event.active()
local warned = false
local nextStar = 0
local accumulator = 0
RunService.Heartbeat:Connect(function(dt)
	accumulator += dt
	if accumulator < 0.2 then
		return
	end
	accumulator = 0
	local active = Event.active()
	if active ~= wasActive then
		wasActive = active
		warned = false
		if active then
			UIKit.notify(string.format("%s : chance ×%d pendant %d min !", E.Name, E.Luck, E.Duration // 60), "reward", { icon = "Fish" })
			UIKit.sound("reward", 1.3)
			banner.Visible = true
			Tween.pop(banner)
		else
			UIKit.notify(E.Name .. " terminée. Prochaine dans " .. math.floor(Event.untilNext() / 60 + 0.5) .. " min.", "info")
		end
	end
	if not active and not warned and Event.untilNext() <= 60 then
		warned = true
		UIKit.notify(E.Name .. " dans 1 minute ! Va au lac.", "warning")
	end
	UIKit.setBanner(active and Hud.isVisible())
	banner.Visible = active and Hud.isVisible() -- il recouvrait les tirs du mini-jeu et la carte de prise
	if active then
		label.Text = string.format("★ %s · CHANCE ×%d · %s", Format.upper(E.Name), E.Luck, clock(Event.remaining()))
		if os.clock() >= nextStar then
			nextStar = os.clock() + 0.25 + math.random() * 0.5
			shootingStar()
		end
	end
end)

return {}
