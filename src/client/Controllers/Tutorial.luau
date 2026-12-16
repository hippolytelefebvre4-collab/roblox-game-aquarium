-- Les 3 premières minutes (une seule fois, sauvegardé dans le profil, bouton PASSER) :
--   0:00-0:08  survol de la place puis titre du jeu
--   0:08-0:25  « Va pêcher ! » + flèche vers le portail
--   0:25-0:50  1er lancer guidé (mini-jeu facile, Peu commun garanti par le serveur)
--   0:50-1:30  2e prise : Rare garanti, séquence « 1 sur X » complète
--   1:30-2:15  retour par le portail, placement dans l'aquarium (plongeon), le revenu démarre (pièces qui volent)
--   2:15-3:00  assez de pièces pour la Canne de Saule vers 2:30, présentation, puis l'objectif suivant
-- Étapes et coups de pouce : GameConfig.Tutorial (le serveur décide, le client ne fait que guider).
-- Ensuite, le bandeau OBJECTIF montre en permanence le prochain achat (canne ou aquarium).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local Format = require(Shared.Format)
local GameConfig = require(Shared.GameConfig)
local Layout = require(Shared.Layout)
local Net = require(Shared.Net)
local Util = require(Shared.Util)
local Hud = require(script.Parent.Hud)
local RarityReveal = require(script.Parent.RarityReveal)
local RodShowcase = require(script.Parent.RodShowcase)
local State = require(script.Parent.State)
local Tween = require(script.Parent.Tween)
local UIKit = require(script.Parent.UIKit)
local VFX = require(script.Parent.VFX)

local Tutorial = {}

local player = Players.LocalPlayer
local make = UIKit.make
local T = GameConfig.Tutorial
local Map = GameConfig.Map
local skipped = false

local function step(): number
	return State.data and State.data.Tutorial or T.Done
end

local function hrp(): BasePart?
	return player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function zone(): string
	local root = hrp()
	return if root then Layout.zoneAt(root.Position) else "Hub"
end

-- Attend une condition (vérifiée 5 fois par seconde). false si le tutoriel a été passé entre-temps.
local function waitUntil(fn: () -> boolean): boolean
	while not skipped and not fn() do
		task.wait(0.2)
	end
	return not skipped
end

local function advance(from: number)
	-- redemande tant que l'étape n'a pas avancé : un refus (deux étapes enchaînées trop vite) bloquait le tutoriel
	while not skipped and step() <= from do
		Net.request("Tutorial", "next", from)
		task.wait(0.5)
	end
end

---------------------------------------------------------------- Flèche dans le monde

-- Grosse flèche dorée qui rebondit 9 studs au-dessus de la cible (au-dessus des panneaux du portail et du ponton) (pas AlwaysOnTop : la capture d'écran de Studio ne le rend pas).
local arrowPart = make("Part", { Name = "TutorialArrow", Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, Transparency = 1,
	Size = Vector3.one })
-- taille en studs + un minimum en pixels : reste lisible de loin
local board = make("BillboardGui", { Size = UDim2.new(2.5, 50, 3.5, 70), LightInfluence = 0, Enabled = false }, arrowPart)
local gold, ink = UIKit.hex(0xFFD23F), UIKit.Ink
local shaft = make("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0), Size = UDim2.fromScale(0.36, 0.6), BackgroundColor3 = gold,
	ZIndex = 2 }, board)
make("UIStroke", { Color = ink, Thickness = 4 }, shaft)
local head = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.62), Size = UDim2.fromScale(0.62, 0.62 * 5 / 7),
	Rotation = 45, BackgroundColor3 = gold, ZIndex = 1 }, board)
make("UIAspectRatioConstraint", {}, head)
make("UIStroke", { Color = ink, Thickness = 4 }, head)
local target: Vector3? = nil

-- Au-dessus de l'anneau d'un portail (pas au milieu du vortex).
local function portalTop(name: string): Vector3
	return Layout.portalCenter(name).Position + Vector3.new(0, Map.PortalRadius + 4, 0) -- au-dessus de son panneau
end

local function pointAt(position: Vector3?)
	target = position
	board.Enabled = position ~= nil
	arrowPart.Parent = if position then workspace else nil
end

RunService.RenderStepped:Connect(function()
	if target then
		local t = os.clock()
		arrowPart.Position = target + Vector3.new(0, 9 + math.abs(math.sin(t * 3)) * 1.5, 0)
		-- la flèche s'efface quand on arrive dessus
		local root = hrp()
		board.Enabled = not root or (root.Position - target).Magnitude > 12
	end
end)

local function ownPlot(): number?
	local plots = ReplicatedStorage:FindFirstChild("Plots")
	for _, state in if plots then plots:GetChildren() else {} do
		if state:GetAttribute("OwnerUserId") == player.UserId then
			return tonumber(state.Name)
		end
	end
	return nil
end

---------------------------------------------------------------- Bouton PASSER

-- à droite de l'objectif : en bas à gauche il était sous le joystick des téléphones
local skipButton = UIKit.button(UIKit.hud, { text = "PASSER", textSize = 28, color = "blue", size = UDim2.fromOffset(170, 60), anchor = Vector2.new(0, 0),
	position = UDim2.new(0.5, 420, 0, 60), name = "SkipTutorial", onClick = function()
		skipped = true
		pointAt(nil)
		Net.request("Tutorial", "skip")
	end })
skipButton.holder.Visible = false

---------------------------------------------------------------- Étapes

-- 1 : survol de la place (5 s) puis titre du jeu (1,6 s) : le tout tient dans les 8 premières secondes.
local function intro()
	local camera = workspace.CurrentCamera
	Hud.setVisible(false)
	camera.CameraType = Enum.CameraType.Scriptable
	local center = Map.HubCenter
	local radius = Map.HubRadius * 0.75 -- à l'intérieur de la ceinture de sapins
	local t0 = os.clock()
	while os.clock() - t0 < 5 and not skipped do
		local k = (os.clock() - t0) / 5
		local eased = k * k * (3 - 2 * k)
		local a = math.rad(200) - eased * math.rad(160)
		local height = 60 - eased * 28
		camera.CFrame = CFrame.lookAt(center + Vector3.new(math.sin(a) * radius, height, math.cos(a) * radius), center + Vector3.new(0, 4, 0))
		RunService.RenderStepped:Wait()
	end
	-- retour à la caméra du joueur (0,8 s) pendant que le titre apparaît
	if not skipped then
		-- même nom que l'écran de chargement
		local title = UIKit.text(UIKit.fx, "FAIRE POUSSER UN AQUARIUM", 120, { title = true, TextScaled = true, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.32),
			Size = UDim2.fromOffset(1600, 170), gradient = { UIKit.hex(0x8AF0FF), UIKit.hex(0x2E8BFF) } })
		Tween.pop(title, 0, 1.3)
		UIKit.sound("reveal")
		VFX.releaseCamera(0.8)
		task.wait(1.4)
		Tween.play(Tween.scaleOf(title), 0.25, { Scale = 0 }, Tween.Back, Tween.In)
		task.delay(0.3, function()
			title:Destroy()
		end)
		task.wait(0.2)
	end
	if camera.CameraType == Enum.CameraType.Scriptable then -- tutoriel passé pendant le survol
		VFX.releaseCamera(0.5)
	end
	Hud.setVisible(true)
end

-- 3 et 4 : au lac, flèche vers le bout du ponton ; au village, vers le portail.
local function fishingGuide(text: string, until_: number)
	Hud.setObjective(text, 0, 1)
	return waitUntil(function()
		-- au bout du ponton, au-dessus de son panneau
		pointAt(if zone() == "Lake" then Layout.dockEnd() + Vector3.new(0, 7, 0) else portalTop("Hub"))
		return step() >= until_ and not RarityReveal.busy()
	end)
end

-- Pièces qui s'envolent de l'aquarium vers le compteur (le revenu démarre).
local function incomeCoins(plot: number?)
	if not plot then
		return
	end
	local camera = workspace.CurrentCamera
	for _ = 1, 6 do
		local point, visible = camera:WorldToViewportPoint(Layout.tank(plot, State.data.Aquarium.Level).Position)
		if visible then
			Hud.coinBurst(Vector2.new(point.X, point.Y), 10)
		end
		task.wait(0.5)
	end
end

local function run()
	skipButton.holder.Visible = true
	if step() == 1 then
		intro()
		if skipped then
			return
		end
		advance(1)
	end
	if step() == 2 and not skipped then
		Hud.setObjective("Va pêcher ! Traverse le portail", 0, 1)
		UIKit.notify("Va pêcher ! Le portail mène au lac de nuit.", "info", { icon = "Rod", time = 4 })
		if waitUntil(function()
			pointAt(portalTop("Hub"))
			return zone() == "Lake"
		end) then
			advance(2)
		end
	end
	if step() == 3 and not skipped then
		fishingGuide("Lance ta ligne au ponton", 4)
	end
	if step() == 4 and not skipped then
		fishingGuide("Encore un ! Un gros rôde…", 5)
	end
	if step() == 5 and not skipped then
		local plot = ownPlot()
		if waitUntil(function()
			-- les deux prises du tutoriel (moins si l'une a été vendue)
			local goal = math.clamp(Util.count(State.data.Inventory), 1, 2)
			if next(State.data.Inventory) == nil then -- les deux prises ont été vendues
				Hud.setObjective("Pêche un poisson au lac", 0, 1)
				pointAt(if zone() == "Lake" then Layout.dockEnd() + Vector3.new(0, 7, 0) else portalTop("Hub"))
			elseif zone() == "Lake" then
				Hud.setObjective("Rentre au village (portail)", 0, 1)
				pointAt(portalTop("Lake"))
			else
				Hud.setObjective("Place tes poissons (Inventaire)", #State.data.Aquarium.Fish, goal)
				plot = plot or ownPlot()
				pointAt(if plot then Layout.plotEntrance(plot).Position else nil)
			end
			return #State.data.Aquarium.Fish >= goal
		end) then
			pointAt(nil)
			task.spawn(incomeCoins, plot)
			advance(5)
		end
	end
	if step() == 6 and not skipped then
		local rod = GameConfig.Rods[2]
		local pedestal = Layout.pedestal(2).Position
		waitUntil(function()
			local coins = State.data.Coins
			if coins < rod.price then
				Hud.setObjective("Économise : " .. rod.name, math.floor(coins), rod.price)
				pointAt(nil)
			else
				Hud.setObjective("Achète la " .. rod.name, rod.price, rod.price)
				pointAt(if zone() == "Hub" then pedestal else nil)
			end
			return Util.count(State.data.Rods) >= 2 and not RodShowcase.busy()
		end)
		pointAt(nil)
		if not skipped then
			advance(6)
		end
	end
end

-- Après le tutoriel : le prochain achat (canne ou aquarium, le moins cher des deux), avec l'avancement en pièces.
-- Tant que cet achat est loin (moins de DISCOVER_BELOW du prix), la collection prend le relais : une prise peut la faire avancer.
local DISCOVER_BELOW = 0.35
local function nextObjective()
	local data = State.data
	if not data or step() < T.Done then
		return
	end
	local best, text = nil, nil
	for _, rod in GameConfig.Rods do
		if not data.Rods[rod.id] then
			best, text = rod.price, "Achète la " .. rod.name
			break
		end
	end
	local level = GameConfig.Aquarium.Levels[data.Aquarium.Level + 1]
	if level and (not best or level.price < best) then
		best, text = level.price, "Agrandis ton aquarium (niv. " .. (data.Aquarium.Level + 1) .. ")"
	end
	local known = Util.count(data.Species or {})
	if known < #GameConfig.Fish and (not best or data.Coins < best * DISCOVER_BELOW) then
		Hud.setObjective("Découvre une nouvelle espèce", known, #GameConfig.Fish)
		return
	end
	Hud.setObjective(text, if best then math.min(math.floor(data.Coins), best) else 0, best or 1)
end

task.spawn(function()
	while not State.data do
		State.changed.Event:Wait()
	end
	if step() < T.Done then
		task.wait(0.5) -- laisse la carte et le personnage apparaître
		run()
		pointAt(nil)
		skipButton.holder.Visible = false
		if skipped then
			Hud.setVisible(true)
			if workspace.CurrentCamera.CameraType == Enum.CameraType.Scriptable then
				VFX.releaseCamera(0.5)
			end
		end
	end
	State.watch(nextObjective)
	nextObjective()
end)

return Tutorial
