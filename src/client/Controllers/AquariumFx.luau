-- Cinématique d'agrandissement de TON aquarium (déclenchée par le bouton AMÉLIORER de la boutique) :
--   caméra sur le bassin, les poissons s'écartent, le verre s'étire avec un rebond, l'eau monte avec des éclaboussures,
--   les nouveaux éléments (attribut Unlock = nouveau niveau) apparaissent un à un, flash et son, les poissons reviennent,
--   puis la caméra rend la main et la boutique affiche AVANT > APRÈS.
-- Les bassins des autres joueurs s'étirent simplement (Fish.luau).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local GameConfig = require(Shared.GameConfig)
local Layout = require(Shared.Layout)
local Fish = require(script.Parent.Fish)
local Hud = require(script.Parent.Hud)
local Tween = require(script.Parent.Tween)
local UIKit = require(script.Parent.UIKit)
local VFX = require(script.Parent.VFX)

local Levels = GameConfig.Aquarium.Levels
local player = Players.LocalPlayer
local WATER = Color3.fromRGB(120, 200, 255)

local AquariumFx = {}
AquariumFx.pending = false -- posé par la boutique juste avant la demande au serveur
AquariumFx.playing = false

-- Anime fn(k) de 0 à 1 sur time secondes et attend la fin.
local function animate(time: number, fn: (number) -> ())
	local t0 = os.clock()
	repeat
		local k = math.min((os.clock() - t0) / time, 1)
		fn(k)
		RunService.RenderStepped:Wait()
	until k >= 1
end

local function backOut(k: number): number
	local c = 1.70158
	return 1 + (c + 1) * (k - 1) ^ 3 + c * (k - 1) ^ 2
end

local function smooth(k: number): number
	return k * k * (3 - 2 * k)
end

local function play(plotIndex: number, old: number, new: number)
	AquariumFx.playing = true
	local tank = workspace:WaitForChild("Plots"):WaitForChild("Plot" .. plotIndex):WaitForChild("Tank", 5)
	if not tank then
		Fish.setLevel(plotIndex, new)
		AquariumFx.playing = false
		return
	end
	local size = Levels[new].tank
	local center = Layout.tank(plotIndex, new)
	local bottom = center * CFrame.new(0, -size.Y / 2, 0)
	local ratio = Levels[old].tank.X / size.X

	-- état de départ : nouveaux éléments minuscules, eau vide, bassin à l'ancienne taille
	local pops = {}
	for _, child in tank:GetChildren() do
		if child:IsA("Model") and child:GetAttribute("Unlock") == new then
			table.insert(pops, { model = child, scale = child:GetScale() })
			child:ScaleTo(child:GetScale() * 0.02)
		end
	end
	table.sort(pops, function(a, b) -- de gauche à droite vu de devant
		return center:PointToObjectSpace(a.model:GetPivot().Position).X > center:PointToObjectSpace(b.model:GetPivot().Position).X
	end)
	local water = tank:FindFirstChild("Water")
	local waterSize, waterCf, waterAlpha
	if water then
		waterSize, waterCf, waterAlpha = water.Size, water.CFrame, water.Transparency
		water.Transparency = 1
	end
	tank:ScaleTo(ratio)

	-- caméra : de la vue du joueur à la face avant du bassin (taille finale dans le cadre)
	Hud.setVisible(false)
	local camera = workspace.CurrentCamera
	local oldType, from = camera.CameraType, camera.CFrame
	camera.CameraType = Enum.CameraType.Scriptable
	local focus = (center * CFrame.new(0, -size.Y * 0.1, 0)).Position
	local shot = CFrame.lookAt((center * CFrame.new(0, size.Y * 0.35, -(size.X * 0.85 + 4))).Position, focus)
	UIKit.sound("whoosh", 1.2, 0.6)
	animate(0.7, function(k)
		camera.CFrame = from:Lerp(shot, smooth(k))
	end)

	-- les poissons s'écartent
	animate(0.35, function(k)
		Fish.aside[plotIndex] = smooth(k)
	end)

	-- le verre s'étire avec rebond, le volume de nage suit
	UIKit.sound("upgrade", 0.9, 0.8)
	local oldSize = Levels[old].tank
	animate(0.9, function(k)
		local s = ratio + (1 - ratio) * backOut(k)
		tank:ScaleTo(math.max(s, 0.05))
		local grown = oldSize:Lerp(size, math.clamp(backOut(k), 0, 1.2))
		Fish.volume[plotIndex] = { size = grown, center = bottom * CFrame.new(0, grown.Y / 2, 0) }
	end)
	tank:ScaleTo(1)
	Fish.volume[plotIndex] = nil
	Fish.setLevel(plotIndex, new)

	-- l'eau monte du fond, avec des éclaboussures à la surface
	if water then
		water.Transparency = waterAlpha
		VFX.sound3D("bigSplash", center.Position)
		local nextSplash = 0
		animate(0.8, function(k)
			local h = math.max(waterSize.Y * smooth(k), 0.05)
			water.Size = Vector3.new(waterSize.X, h, waterSize.Z)
			water.CFrame = waterCf * CFrame.new(0, (h - waterSize.Y) / 2, 0)
			if os.clock() >= nextSplash then
				nextSplash = os.clock() + 0.12
				local top = waterCf * CFrame.new((math.random() - 0.5) * waterSize.X * 0.8, h - waterSize.Y / 2, (math.random() - 0.5) * waterSize.Z * 0.6)
				VFX.splash(top.Position, WATER, 0.7)
			end
		end)
		water.Size, water.CFrame = waterSize, waterCf
	end

	-- les nouveaux éléments poussent un à un
	for n, pop in pops do
		local model = pop.model
		if model.Parent then
			local base = model:GetScale()
			UIKit.sound("tick", 1 + n * 0.12, 0.6)
			VFX.burst(model:GetPivot().Position + Vector3.new(0, 1, 0), { color = Color3.fromRGB(255, 240, 160), count = 14, speed = 6, size = 0.4,
				texture = "Sparkle", lifetime = 0.8 })
			task.spawn(animate, 0.4, function(k)
				if model.Parent then
					model:ScaleTo(base + (pop.scale - base) * backOut(k))
				end
			end)
			task.wait(0.18)
		end
	end
	task.wait(0.35)

	-- flash, lumière et son
	VFX.flash(Color3.new(1, 1, 1), 0.3, 0.45)
	VFX.lightPulse(center.Position, Color3.fromRGB(90, 190, 255), 40, 1.2)
	VFX.splash((center * CFrame.new(0, size.Y / 2, 0)).Position, WATER, 2)
	UIKit.sound("reward", 1, 0.8)
	for _, pop in pops do
		if pop.model.Parent then
			pop.model:ScaleTo(pop.scale) -- au cas où le rebond n'est pas tout à fait fini
		end
	end

	-- les poissons reviennent, la caméra rend la main
	animate(0.6, function(k)
		Fish.aside[plotIndex] = 1 - smooth(k)
	end)
	Fish.aside[plotIndex] = nil
	local back = camera.CFrame
	animate(0.5, function(k)
		camera.CFrame = back:Lerp(from, smooth(k))
	end)
	camera.CameraType = if oldType == Enum.CameraType.Scriptable then Enum.CameraType.Custom else oldType
	Hud.setVisible(true)
	AquariumFx.playing = false
end

-- Attend la fin de la cinématique demandée (au plus 15 s : si le serveur n'a pas changé le niveau, on ne bloque pas).
function AquariumFx.wait()
	local t0 = os.clock()
	while (AquariumFx.pending or AquariumFx.playing) and os.clock() - t0 < 15 do
		task.wait()
	end
	AquariumFx.pending = false
end

-- Ton bassin change de niveau : cinématique si c'est un achat, sinon simple mise à jour (arrivée en jeu, chargement).
local function watch(state: Folder)
	local plotIndex = tonumber(state.Name)
	local last = state:GetAttribute("Level")
	state:GetAttributeChangedSignal("Level"):Connect(function()
		local level = state:GetAttribute("Level")
		local old = last
		last = level
		if state:GetAttribute("OwnerUserId") ~= player.UserId then
			return
		end
		if AquariumFx.pending and old and level == old + 1 then
			AquariumFx.pending = false
			task.spawn(play, plotIndex, old, level)
		else
			Fish.setLevel(plotIndex, level)
		end
	end)
end

local states = ReplicatedStorage:WaitForChild("Plots")
for _, state in states:GetChildren() do
	watch(state)
end
states.ChildAdded:Connect(watch)

return AquariumFx
