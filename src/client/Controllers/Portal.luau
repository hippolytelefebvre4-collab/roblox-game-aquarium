-- Portails côté client : animation (vortex qui tourne, runes et lumière qui pulsent) et traversée.
-- Traversée : le joueur entre dans le vortex -> FOV 70 → 100 + souffle, flash, fondu au noir, le serveur téléporte
-- (remote Portal : distance, canne exigée et délai vérifiés), puis fondu de retour, FOV normal, éclaboussure et son à l'arrivée.
-- Portail du volcan : fermé pour qui n'a pas la Canne de Lave ; le toucher affiche un message.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local GameConfig = require(Shared.GameConfig)
local Layout = require(Shared.Layout)
local Net = require(Shared.Net)
local Tween = require(script.Parent.Tween)
local UIKit = require(script.Parent.UIKit)
local State = require(script.Parent.State)
local VFX = require(script.Parent.VFX)

local Portal = {}

local player = Players.LocalPlayer
local Map = GameConfig.Map
local BASE_FOV = GameConfig.Effects.BaseFov

-- Déclenché après chaque traversée réussie (zone d'arrivée) : sert au tutoriel.
Portal.arrived = Instance.new("BindableEvent")

---------------------------------------------------------------- Animation

local animated = {} -- { layers = {ImageLabel}, glow = PointLight, pulse = {BasePart}, base = {transparency} }

local function watch(model: Instance)
	local vortex = model:WaitForChild("Vortex", 10)
	if not vortex then
		return
	end
	local entry = { layers = {}, pulse = {}, glow = vortex:FindFirstChild("Glow") }
	for _, gui in vortex:GetChildren() do
		if gui:IsA("SurfaceGui") then
			for _, img in gui:GetChildren() do
				table.insert(entry.layers, img)
			end
		end
	end
	for _, part in model:GetChildren() do
		if part:IsA("BasePart") and part:GetAttribute("Pulse") then
			table.insert(entry.pulse, { part = part, base = part.Transparency })
		end
	end
	animated[model] = entry
end

task.spawn(function()
	local portals = workspace:WaitForChild("Map"):WaitForChild("Portals")
	for _, model in portals:GetChildren() do
		task.spawn(watch, model)
	end
	portals.ChildAdded:Connect(watch)
end)

RunService.RenderStepped:Connect(function()
	local t = os.clock()
	for _, entry in animated do
		for i, img in entry.layers do
			-- couches en sens contraires, la couche intérieure plus vite ; léger battement de taille
			local layer = if img.Name == "Layer1" then 1 else 2
			img.Rotation = (if layer == 1 then -t * 70 else t * 120) + i * 13
			local s = (if layer == 1 then 1 else 0.8) * (1 + 0.04 * math.sin(t * 3 + layer))
			img.Size = UDim2.fromScale(s, s)
		end
		local pulse = 0.5 + 0.5 * math.sin(t * 2.4)
		if entry.glow then
			entry.glow.Brightness = 2 + pulse * 3
			entry.glow.Range = 26 + pulse * 10
		end
		for _, p in entry.pulse do
			p.part.Transparency = p.base + (1 - p.base) * 0.6 * (1 - pulse)
		end
	end
end)

---------------------------------------------------------------- Verrou du volcan

-- Portail à canne exigée (HubVolcano) : une paroi invisible le ferme (MapService) ; le client la rend traversable pour
-- lui seul s'il a la canne, sinon toucher le portail affiche un message. La téléportation reste vérifiée par le serveur.
local function hasRodFor(id: string): boolean
	local rod = Layout.Portals[id].rod
	return rod == nil or (State.data ~= nil and GameConfig.hasRodAtLeast(State.data.Rods, rod))
end

task.spawn(function()
	local portals = workspace:WaitForChild("Map"):WaitForChild("Portals")
	for id, info in Layout.Portals do
		if info.rod then
			local model = portals:WaitForChild(id)
			local barrier = model:WaitForChild("Barrier")
			-- sans la canne : vortex terne et titre qui dit ce qu'il faut (pas de cadenas, cf. retour joueur)
			local vortex = model:WaitForChild("Vortex")
			local label = vortex:WaitForChild("Label"):FindFirstChildOfClass("TextLabel")
			local openText = label and label.Text
			local rodName = GameConfig.RodsById[info.rod].name
			State.watch(function()
				local open = hasRodFor(id)
				barrier.CanCollide = not open
				if label then
					label.Text = if open then openText else openText .. "\n(" .. rodName .. ")"
				end
				for _, gui in vortex:GetChildren() do
					if gui:IsA("SurfaceGui") then
						for _, img in gui:GetChildren() do
							if img:IsA("ImageLabel") then
								local base = img:GetAttribute("BaseTransparency") or img.ImageTransparency
								img:SetAttribute("BaseTransparency", base)
								img.ImageTransparency = if open then base else base + (1 - base) * 0.6
							end
						end
					end
				end
			end)
		end
	end
end)

---------------------------------------------------------------- Traversée

local busy = false
local lastTry = 0

local ARRIVALS = {
	Lake = { name = "Lac de nuit", icon = "Rod", color = Color3.fromRGB(120, 220, 255) },
	Hub = { name = "Village", icon = "Aquarium", color = Color3.fromRGB(120, 220, 255) },
	Volcano = { name = "Volcan", icon = "Rod", color = Color3.fromRGB(255, 130, 40) },
}

-- Le personnage est-il dans le volume du vortex de ce portail ?
local function inPortal(id: string, position: Vector3): boolean
	local localPos = Layout.portalCenter(id):PointToObjectSpace(position)
	local R = Map.PortalRadius
	return math.abs(localPos.X) < R and math.abs(localPos.Y) < R + 1 and math.abs(localPos.Z) < 1.8
end

local function blackout(): Frame
	return UIKit.make("Frame", { Name = "PortalFade", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 1,
		ZIndex = 60 }, UIKit.top)
end

function Portal.traverse(id: string)
	if busy then
		return
	end
	busy = true
	lastTry = os.clock()
	local camera = workspace.CurrentCamera
	local character = player.Character
	local hrp = character and character:FindFirstChild("HumanoidRootPart")
	local center = Layout.portalCenter(id).Position
	local tint = if Layout.Portals[id].dest == "Volcano" then Color3.fromRGB(255, 150, 60) else Color3.fromRGB(140, 230, 255)
	-- aspiration : FOV qui s'ouvre, souffle, lumière vive
	UIKit.sound("portal")
	VFX.sound3D("portal", center, 1)
	VFX.lightPulse(center, tint:Lerp(Color3.new(1, 1, 1), 0.3), 40, 0.6)
	Tween.play(camera, 0.45, { FieldOfView = 100 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	if hrp then
		VFX.burst(hrp.Position, { color = tint, count = 30, speed = 16, size = 0.6, lifetime = 0.6 })
	end
	task.wait(0.35)
	VFX.flash(Color3.new(1, 1, 1), 0.25, 0)
	local fade = blackout()
	Tween.play(fade, 0.2, { BackgroundTransparency = 0 })
	task.wait(0.2)
	local response = Net.request("Portal", id)
	camera.FieldOfView = BASE_FOV
	if response.ok then
		task.wait(0.15) -- laisse la caméra rejoindre le personnage
		local arrival = Layout.arrival(response.portal)
		local look = ARRIVALS[response.zone]
		Tween.play(fade, 0.45, { BackgroundTransparency = 1 })
		local splashAt = arrival.Position - Vector3.new(0, 2.6, 0)
		VFX.splash(splashAt, look.color, 1.6)
		VFX.burst(splashAt + Vector3.new(0, 1, 0), { color = look.color, count = 40, speed = 18, size = 0.7, lifetime = 0.8, spread = 60, gravity = 20 })
		VFX.lightPulse(splashAt + Vector3.new(0, 3, 0), look.color, 30, 0.8)
		VFX.sound3D("arrive", splashAt, 1)
		camera.FieldOfView = 85
		Tween.play(camera, 0.5, { FieldOfView = BASE_FOV }, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
		UIKit.notify(look.name, "info", { icon = look.icon, time = 2 })
		Portal.arrived:Fire(response.zone)
	else
		Tween.play(fade, 0.3, { BackgroundTransparency = 1 })
		UIKit.check(response)
	end
	task.delay(0.6, function()
		fade:Destroy()
	end)
	task.wait(0.5)
	busy = false
end

-- Portail verrouillé touché : message clair (pas de fondu ni de téléportation), au plus une fois par délai de portail.
local function refuse(id: string)
	lastTry = os.clock()
	UIKit.notify("🔒 " .. GameConfig.RodsById[Layout.Portals[id].rod].name .. " requise pour entrer dans le volcan !", "error", { time = 3 })
end

RunService.Heartbeat:Connect(function()
	if busy or os.clock() - lastTry < Map.PortalCooldown then
		return
	end
	local hrp = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not hrp then
		return
	end
	local zone = Layout.zoneAt(hrp.Position)
	for id, info in Layout.Portals do
		if info.zone == zone and inPortal(id, hrp.Position) then
			if hasRodFor(id) then
				task.spawn(Portal.traverse, id)
			else
				refuse(id)
			end
			return
		end
	end
end)

return Portal
