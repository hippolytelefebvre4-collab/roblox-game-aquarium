-- Prise d'un poisson : courte séquence de cinéma, de plus en plus impressionnante avec la rareté (réglages : GameConfig.Effects).
--   Commun / Peu commun : pas de changement de caméra. Le poisson saute, petite éclaboussure, la carte pop.
--   Rare et plus : vrais plans (caméra Scriptable, coupes nettes), de plus en plus courts vers le moment fort :
--     Plan 1 Tension       : plan large depuis le ponton, le monde s'assombrit, lueur et bulles sous l'eau de plus en plus fortes.
--     Plan 2 Effort        : contre-plongée de 3/4 sur le joueur qui tire, secousse, la lueur l'éclaire par en dessous.
--     Plan 3 Jaillissement : au ras de l'eau, le poisson jaillit (gerbe, ondes, flash, surface qui s'illumine), FOV élargi d'un coup.
--     Plan 4 Présentation  : le poisson devant le jeu flouté et un voile de la couleur de la rareté, rappel de son habitat
--                           (braises ou bulles), anneau de lumière, faisceau, la carte. Mythique : arc-en-ciel partout, flash, secousse.
--     Retour              : caméra normale derrière le joueur, effets en fondu, le poisson part vers le sac.
-- Une seule lumière, de la couleur de la rareté, raconte l'action (le reste est assombri par ColorCorrection et l'exposition).
-- Dès Rare, un clic ou une touche passe la séquence. À la fin : caméra, FOV, Lighting et post-effets remis comme avant.
-- Les autres joueurs ne voient que la gerbe et le flash (Fishing, remote CatchFx).

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage.Shared
local Audio = require(Shared.Config.Audio)
local Format = require(Shared.Format)
local GameConfig = require(Shared.GameConfig)
local Layout = require(Shared.Layout)
local Net = require(Shared.Net)
local Preview = require(script.Parent.Preview)
local RodFx = require(script.Parent.RodFx)
local Tween = require(script.Parent.Tween)
local UIKit = require(script.Parent.UIKit)
local VFX = require(script.Parent.VFX)

local RarityReveal = {}

local player = Players.LocalPlayer
local make = UIKit.make
local Effects = GameConfig.Effects
local WHITE = Color3.new(1, 1, 1)
local UP = Vector3.yAxis
local CAMERA_STEP = "RevealShot"

local running = false
local skip = false
local canSkip = false

function RarityReveal.busy(): boolean
	return running
end

-- Appelée à la fin d'une révélation (choix : "keep" ou "sell").
RarityReveal.finished = Instance.new("BindableEvent")

-- Secondes entre la fin du mini-jeu et le jaillissement : les autres joueurs voient la gerbe à ce moment-là.
function RarityReveal.leapDelay(rarityId: string): number
	local fx = Effects[rarityId]
	local shots = fx and fx.shots
	return if shots then (shots.tension or 0) + (shots.effort or 0) else 0
end

-- Calque plein écran (sous les notifications). Le bouton du fond capte le clic qui passe la séquence.
local stage = make("Frame", { Name = "Reveal", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Visible = false }, UIKit.fx)
local skipButton = make("TextButton", { Text = "", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1) }, stage)
skipButton.Activated:Connect(function()
	if canSkip then
		skip = true
	end
end)
UserInputService.InputBegan:Connect(function(input)
	if canSkip and (input.UserInputType == Enum.UserInputType.Keyboard or input.UserInputType.Name:find("Gamepad")) then
		skip = true
	end
end)

-- Attente interrompue par un passage de la séquence.
local function wait_(seconds: number)
	local t0 = os.clock()
	while os.clock() - t0 < seconds and not skip do
		task.wait()
	end
end

-- Son calé sur l'image ; gain : puissance de la rareté (GameConfig.Effects.volume).
local revealAt: Vector3? -- point du flotteur de la révélation en cours (son de lave au bassin de lave)
local function sfx(name: string, pitch: number, gain: number)
	name = VFX.lavaSound(name, revealAt)
	local def = Audio.Sounds[name]
	UIKit.sound(name, pitch, (def and def.volume or 0.5) * gain)
end

-- Couleur de la lumière de la rareté ; Mythique : prismatique (fait le tour de l'arc-en-ciel ; en blanc nacré, elle paraissait terne).
local function lightOf(fx, rarity, t: number): Color3
	if fx.iridescent then
		return Color3.fromHSV((t * 0.25) % 1, 0.65, 1)
	end
	return fx.light or rarity.color
end

local function anchored(props): Part
	local p = make("Part", { Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false, Transparency = 1,
		Size = Vector3.one * 0.2 })
	for k, v in props do
		p[k] = v
	end
	p.Parent = workspace
	return p
end

---------------------------------------------------------------- Caméra

-- Coupe nette vers un plan : la caméra suit fn(secondes depuis la coupe) jusqu'au plan suivant.
-- Priorité Camera + 1 : la secousse de VFX (Camera + 2) s'ajoute par-dessus.
local function shoot(fn: (number) -> CFrame)
	local camera = workspace.CurrentCamera
	RunService:UnbindFromRenderStep(CAMERA_STEP)
	camera.CameraType = Enum.CameraType.Scriptable
	local t0 = os.clock()
	camera.CFrame = fn(0)
	RunService:BindToRenderStep(CAMERA_STEP, Enum.RenderPriority.Camera.Value + 1, function()
		camera.CFrame = fn(os.clock() - t0)
	end)
end

---------------------------------------------------------------- Éléments du monde

-- Lueur sous l'eau (disque Neon + lumière) et bulles qui montent ; grow(from, to, time) la fait grossir.
local function underwaterGlow(target: Vector3, fx, rarity, scene)
	local color = lightOf(fx, rarity, 0)
	local disc = anchored({ Shape = Enum.PartType.Cylinder, Material = Enum.Material.Neon, Color = color, Transparency = 0.35, Size = Vector3.new(0.1, 2, 2),
		-- juste sous la surface : plus profond, l'eau du terrain le masquait presque entièrement
		CFrame = CFrame.new(target - UP * 0.5) * CFrame.Angles(0, 0, math.rad(90)) })
	local light = make("PointLight", { Color = color, Range = 6, Brightness = 2, Shadows = false }, disc)
	-- le disque est couché (90° sur Z) : l'attachement est redressé pour que les bulles montent
	local att = make("Attachment", { CFrame = CFrame.Angles(0, 0, math.rad(-90)) }, disc)
	local bubbles = make("ParticleEmitter", { Texture = GameConfig.texture("Bubble"), Color = ColorSequence.new(WHITE, color), LightEmission = 0.6,
		Size = NumberSequence.new(0.3, 0.1), Transparency = NumberSequence.new(0.2, 1), Lifetime = NumberRange.new(0.6, 1), Speed = NumberRange.new(2, 3),
		SpreadAngle = Vector2.new(20, 20), Rate = 4, EmissionDirection = Enum.NormalId.Top }, att)
	table.insert(scene.items, disc)
	table.insert(scene.lights, { light, { Brightness = 0 } })
	table.insert(scene.lights, { disc, { Transparency = 1 } })
	local level = 0
	Tween.every(disc, function(t)
		if fx.iridescent then
			local c = lightOf(fx, rarity, t)
			disc.Color, light.Color = c, c
		end
		disc.Size = Vector3.new(0.1, 2 + 8 * level, 2 + 8 * level)
		bubbles.Rate = 4 + 60 * level
		bubbles.Speed = NumberRange.new(2 + 6 * level, 3 + 7 * level)
	end)
	return function(from: number, to: number, time: number)
		Tween.value(from, to, time, function(v)
			level = v
			light.Range = 6 + 16 * v
			light.Brightness = 2 + 4 * v
		end, Tween.Quad, Tween.In)
	end
end

-- Mythique, plan 1 : l'eau tremble tout autour (petites ondes partout, légère vibration de l'image).
local function tremble(target: Vector3, fx, rarity, time: number)
	task.spawn(function()
		local t0 = os.clock()
		local lastShake = 0
		while os.clock() - t0 < time and not skip do
			local a, r = math.random() * math.pi * 2, 2 + math.random() * 12
			VFX.ripple(target + Vector3.new(math.cos(a) * r, 0.05, math.sin(a) * r), lightOf(fx, rarity, os.clock()), 3 + math.random() * 3, 0.7, 12)
			if os.clock() - lastShake > 0.25 then
				lastShake = os.clock()
				VFX.shake(0.12 + 0.25 * (os.clock() - t0) / time, 0.3)
			end
			task.wait(0.05)
		end
	end)
end

-- Moment fort : gerbe d'eau, ondes, flash, surface qui s'illumine depuis le point de sortie, FOV élargi d'un coup.
local function burst(water: Vector3, fx, rarity, leap: () -> ())
	local color = lightOf(fx, rarity, os.clock())
	workspace.CurrentCamera.FieldOfView = fx.fovKick
	leap()
	VFX.splash(water, color, fx.spray)
	if fx.doubleSpray then
		task.delay(0.15, VFX.splash, water, WHITE, fx.spray * 0.8)
	end
	for i = 1, fx.waves do
		task.delay((i - 1) * 0.12, VFX.ripple, water + UP * 0.06, color, 10 + i * 6, 1.2, 14)
	end
	VFX.flash(color, 0.15, 0.25)
	RodFx.glowPool(water + UP * 0.03, color, 10 + fx.spray * 4, 1.2, 0)
	VFX.lightPulse(water + UP * 1.5, color, 20 + fx.spray * 8, 1)
	VFX.shake(fx.shake)
	sfx("bigSplash", 1, fx.volume)
	sfx("boom", 1.15 - rarity.order * 0.07, fx.volume)
end

---------------------------------------------------------------- Écran

-- Bulles lumineuses qui montent (cadres ronds), centrées en (cx, cy) sur la largeur w et la hauteur h (pixels).
-- filled : pastilles pleines de la couleur (braises) au lieu de bulles blanches cerclées.
local function risingBubbles(parent: GuiObject, count: number, cx: number, cy: number, w: number, h: number, color: (number) -> Color3, filled: boolean?)
	local list = {}
	for i = 1, count do
		local size = math.random(6, 16)
		local m = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(size, size), BackgroundColor3 = if filled then color(0) else WHITE,
			BorderSizePixel = 0, Rotation = if filled then 45 else 0 }, parent)
		UIKit.corner(m, if filled then 3 else 99)
		list[i] = { frame = m, stroke = make("UIStroke", { Thickness = 2 }, m), x = math.random() - 0.5, speed = 0.15 + math.random() * 0.25,
			phase = math.random() }
	end
	Tween.every(parent, function(t)
		local c = color(t)
		for _, b in list do
			local k = (t * b.speed + b.phase) % 1
			b.frame.Position = UDim2.new(cx, b.x * w + math.sin(t * 2 + b.phase * 6) * 10, cy, -k * h)
			b.frame.BackgroundTransparency = 0.2 + 0.8 * k * k
			b.stroke.Transparency = 0.2 + 0.8 * k
			b.stroke.Color = c
		end
	end)
end

-- Habitat rappelé derrière le poisson : lueur en bas de l'écran et particules qui montent (braises ou bulles).
local HABITATS = {
	Lava = { glow = Color3.fromRGB(255, 100, 20), particle = Color3.fromRGB(255, 150, 40), filled = true },
	Water = { glow = Color3.fromRGB(40, 140, 255), particle = Color3.fromRGB(140, 220, 255), filled = false },
}

-- Plan 4 : le poisson devant le jeu flouté (le flou est posé par RarityReveal.play), voile de la couleur de la rareté,
-- rappel de l'habitat, anneau de lumière dessous, faisceau en fondu au-dessus, bulles, titre. Mythique : tout en arc-en-ciel.
local function presentation(result, rarity, fx, time: number): Frame
	local FX, FY = 0.38, 0.46 -- position du poisson (la carte est à droite)
	local species = GameConfig.FishById[result.species]
	-- voile semi-transparent : plus sombre en haut et en bas, le jeu se devine au milieu ; la carte reste lisible dessus
	local screen = make("Frame", { Name = "Present", Size = UDim2.fromScale(1, 1), BackgroundColor3 = lightOf(fx, rarity, 0):Lerp(Color3.new(), 0.7),
		BackgroundTransparency = 0.25, BorderSizePixel = 0 }, stage)
	make("UIGradient", { Rotation = 90, Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.5, 0.45),
		NumberSequenceKeypoint.new(1, 0) }) }, screen)
	local habitat = HABITATS[if species.pool == "Lava" then "Lava" else "Water"]
	local floorGlow = make("Frame", { Name = "Habitat", AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.fromScale(1, 0.5),
		BackgroundColor3 = habitat.glow, BorderSizePixel = 0 }, screen)
	make("UIGradient", { Rotation = 90, Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, 0.45) }) }, floorGlow)
	Tween.every(floorGlow, function(t)
		floorGlow.BackgroundTransparency = 0.15 * (0.5 + 0.5 * math.sin(t * 2.5))
	end)
	risingBubbles(screen, 26, 0.5, 1.05, 1900, 1150, function()
		return habitat.particle
	end, habitat.filled)
	local rays = if fx.rays then VFX.rays(screen, WHITE, 2400, fx.iridescent) else nil
	if rays then
		rays.Position = UDim2.fromScale(FX, FY)
	end
	-- faisceau : fondu vers le haut (CanvasGroup) et bords latéraux adoucis (cadre intérieur), deux dégradés impossibles sur un seul cadre
	local beamGroup = make("CanvasGroup", { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(FX, 0.72), Size = UDim2.fromScale(0.2, 0.75),
		BackgroundTransparency = 1, GroupTransparency = 1 }, screen)
	make("UIGradient", { Rotation = 90, Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.45, 0.55),
		NumberSequenceKeypoint.new(1, 0.15) }) }, beamGroup)
	local beam = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = WHITE, BorderSizePixel = 0 }, beamGroup)
	make("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0),
		NumberSequenceKeypoint.new(0.7, 0), NumberSequenceKeypoint.new(1, 1) }) }, beam)
	Tween.play(beamGroup, time * 0.5, { GroupTransparency = 0 })
	local pool = make("ImageLabel", { BackgroundTransparency = 1, Image = GameConfig.texture("Glow"), AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(FX, 0.72), Size = UDim2.fromOffset(700, 220), ImageTransparency = 0.2 }, screen)
	local ring = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(FX, 0.72), Size = UDim2.fromOffset(460, 110), BackgroundTransparency = 1 },
		screen)
	UIKit.corner(ring, 999)
	local ringStroke = make("UIStroke", { Thickness = 10 }, ring)
	Tween.pop(ring, 0, 1.2)
	local view = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(FX, FY), Size = UDim2.fromOffset(640, 430), BackgroundTransparency = 1 },
		screen)
	local vp = Preview.fish(view, result.species, "turn", nil, true)
	if fx.orbit then
		-- la caméra fait un tour complet autour du poisson (au centre du ViewportFrame)
		local camera = vp.CurrentCamera :: Camera
		local base = camera.CFrame
		local t0 = os.clock()
		Tween.every(vp, function()
			local k = math.min((os.clock() - t0) / time, 1)
			camera.CFrame = CFrame.Angles(0, k * k * (3 - 2 * k) * math.pi * 2, 0) * base
		end)
	end
	risingBubbles(screen, 10 + rarity.order * 3, FX, 0.72, 520, 700, function(t)
		return lightOf(fx, rarity, t)
	end)
	if fx.iridescent then
		-- socle prismatique : l'anneau prend l'arc-en-ciel de la bordure de carte
		ringStroke.Color = WHITE
		UIKit.rainbow(ringStroke, 120)
	end
	Tween.every(screen, function(t)
		local c = lightOf(fx, rarity, t)
		vp.Ambient = c:Lerp(Color3.new(), 0.45)
		if fx.iridescent then
			-- reflets irisés : une lumière colorée tourne autour du poisson (le Léviathan de Nacre, blanc, ne se fond plus dans le fond)
			vp.LightColor = Color3.fromHSV((t * 0.4) % 1, 0.5, 1)
			vp.Ambient = WHITE:Lerp(c, 0.3):Lerp(Color3.new(), 0.25)
			vp.LightDirection = Vector3.new(math.cos(t * 1.5), -0.5, math.sin(t * 1.5))
			screen.BackgroundColor3 = c:Lerp(Color3.new(), 0.7)
		else
			ringStroke.Color = c
		end
		ringStroke.Transparency = 0.1 * (0.5 + 0.5 * math.sin(t * 4))
		pool.ImageColor3 = c
		beam.BackgroundColor3 = c:Lerp(WHITE, 0.5)
	end)
	if fx.iridescent then
		-- plus que le Légendaire : flash, secousse, étincelles de toutes les couleurs autour du poisson, son dédié
		VFX.flash(WHITE, 0.4, 0.15)
		VFX.shake(0.45, 0.5)
		sfx("mythic", 1, fx.volume)
		local spot = make("Frame", { Position = UDim2.fromScale(FX, FY), BackgroundTransparency = 1 }, screen)
		for _, color in GameConfig.Rainbow do
			VFX.sparkles2D(spot, color, 4, 300, time)
		end
	end
	if fx.title then
		local light = lightOf(fx, rarity, 0)
		local title = UIKit.text(screen, fx.title, 130, { title = true, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.09),
			Size = UDim2.fromOffset(1500, 150), gradient = if fx.iridescent then "rainbow" else { light:Lerp(WHITE, 0.55), light } })
		Tween.pop(title, time * 0.15, 1.4)
		task.delay(time * 0.15, function()
			if title.Parent then
				sfx("boom", 0.9, fx.volume)
			end
		end)
	end
	return screen
end

-- Le poisson rangé vole de la carte jusqu'au bouton Inventaire.
local function flyToBag(from: Vector2)
	local bag = require(script.Parent.Hud).tile("Inventory")
	if not bag then
		return
	end
	local s = UIKit.scale
	local start = from / s
	local finish = (bag.AbsolutePosition + bag.AbsoluteSize / 2) / s
	local icon = UIKit.icon(UIKit.fx, "Fish", 110, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(start.X, start.Y), ZIndex = 45 })
	Tween.play(icon, 0.5, { Position = UDim2.fromOffset(finish.X, finish.Y), Size = UDim2.fromOffset(44, 44) }, Tween.Quad, Tween.In)
	task.delay(0.5, function()
		icon:Destroy()
		Tween.punch(bag, 1.2, 0.15)
		UIKit.sound("coin", 0.8)
	end)
end

---------------------------------------------------------------- Carte poisson

-- Carte agrandie (×1,5) + GARDER et VENDRE, centrée en (x, y). Dès Rare, « 1 SUR X » au-dessus.
-- Renvoie le choix ("keep" / "sell") et le centre de la carte à l'écran (pixels).
local function fishCard(result, autoKeep: number?, x: number, y: number): (string, Vector2)
	if RunService:IsStudio() and workspace:GetAttribute("DevAutoFish") == "loop" then
		autoKeep = 1 -- test en boucle : garde tout
	end
	local species = GameConfig.FishById[result.species]
	local rarity = GameConfig.RaritiesById[species.rarity]
	local items = {}
	local holder = make("Frame", { Name = "Card", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(x, y), Size = UDim2.fromOffset(220, 290),
		BackgroundTransparency = 1 }, stage)
	make("UIScale", { Scale = 1.5 }, holder)
	table.insert(items, holder)
	UIKit.fishCard(holder, { species = species, weight = result.weight, value = result.value, slots = GameConfig.slotsOf(species),
		view = function(frame)
			Preview.fish(frame, result.species, true, nil, true)
		end })
	Tween.pop(holder, 0, 1.15)
	UIKit.sound("reveal", 1, 0.7)
	if rarity.order >= 3 then
		local odds = UIKit.text(stage, "1 SUR " .. Format.thousands(math.max(1, math.floor(result.oneIn + 0.5))), 44, { title = true,
			AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(x, 0, y, -236), Size = UDim2.fromOffset(600, 52), color = rarity.color })
		Tween.pop(odds, 0.08)
		table.insert(items, odds)
	end
	local income = UIKit.text(stage, string.format("+%s /s dans l'aquarium", Format.rate(result.income)), 36, { AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(x, 0, y, 232), Size = UDim2.fromOffset(700, 44), color = UIKit.IncomeGreen })
	Tween.pop(income, 0.1)
	table.insert(items, income)

	local choice = nil
	local buttons = make("Frame", { Name = "Buttons", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(x, 0, y, 286), Size = UDim2.fromOffset(640, 96),
		BackgroundTransparency = 1 }, stage)
	table.insert(items, buttons)
	-- GARDER est le choix mis en avant (un poisson placé rapporte plus que sa vente) ; vendre un Épique ou mieux demande un 2e clic
	UIKit.button(buttons, { text = "GARDER", textSize = 40, color = "green", size = UDim2.fromOffset(300, 88), icon = "Bag", shine = true, onClick = function()
		choice = "keep"
	end })
	UIKit.button(buttons, { price = result.value, textSize = 40, color = "blue", size = UDim2.fromOffset(310, 88), anchor = Vector2.new(1, 0), position = UDim2.fromScale(1, 0),
		onClick = function(btn)
			if rarity.order >= GameConfig.RaritiesById.Epic.order and not UIKit.confirm(btn, result.uid, "SÛR ?") then
				return
			end
			local response = Net.request("SellFish", result.uid)
			if UIKit.check(response) then
				local h = btn.holder
				require(script.Parent.Hud).coinBurst(h.AbsolutePosition + h.AbsoluteSize / 2, response.coins)
				choice = "sell"
			end
		end })
	Tween.pop(buttons, 0.2)
	local t0 = os.clock()
	while not choice do
		if autoKeep and os.clock() - t0 > autoKeep then
			choice = "keep"
		end
		task.wait()
	end
	local center = holder.AbsolutePosition + holder.AbsoluteSize / 2
	for _, gui in items do
		Tween.play(Tween.scaleOf(gui), 0.15, { Scale = 0 }, Tween.Back, Tween.In)
	end
	task.delay(0.16, function()
		for _, gui in items do
			gui:Destroy()
		end
	end)
	if choice == "keep" then
		UIKit.notify("Dans le sac : " .. species.name .. " !", "success", { icon = "Bag" })
	end
	return choice, center
end

---------------------------------------------------------------- Séquence

-- result : réponse de Reel (species, weight, value, income, oneIn, uid).
-- ctx    : { target = point d'eau du flotteur, leap = fonction qui fait jaillir le poisson (Fishing) }.
function RarityReveal.play(result, ctx)
	if running then
		return
	end
	running = true
	skip = false
	ctx = ctx or {}
	local species = GameConfig.FishById[result.species]
	local rarity = GameConfig.RaritiesById[species.rarity]
	local fx = Effects[rarity.id]
	local shots = fx.shots
	local Hud = require(script.Parent.Hud)
	local camera = workspace.CurrentCamera
	local character = player.Character
	local hrp = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local target: Vector3? = ctx.target
	revealAt = target
	local leaped = false
	local function leap()
		if not leaped then
			leaped = true
			if ctx.leap then
				ctx.leap()
			end
		end
	end
	stage.Visible = true
	Hud.setVisible(false)
	canSkip = fx.skip == true
	local Ambience = require(script.Parent.Ambience)
	Ambience.swell = if shots then 1 else 0 -- Rare et plus : la musique monte

	-- tout ce qui sera remis comme avant
	local scene = { items = {}, lights = {}, fov = camera.FieldOfView, exposure = Lighting.ExposureCompensation }
	local cinematic = shots ~= nil and hrp ~= nil and target ~= nil
	local choice, cardCenter

	if cinematic and hrp and target then
		local water = Vector3.new(target.X, GameConfig.Map.WaterY, target.Z)
		local toWater = Vector3.new(water.X - hrp.Position.X, 0, water.Z - hrp.Position.Z).Unit
		local side = toWater:Cross(UP)
		-- le monde s'assombrit pendant le premier plan
		local cc = make("ColorCorrectionEffect", { Name = "RevealGrade" }, Lighting)
		table.insert(scene.items, cc)
		local darkTime = (shots.tension or shots.effort or shots.burst) * 0.8
		Tween.play(Lighting, darkTime, { ExposureCompensation = scene.exposure - fx.dark * 1.4 })
		Tween.play(cc, darkTime, { Brightness = -0.08 * fx.dark, Contrast = 0.1 + 0.25 * fx.dark, Saturation = -0.7 * fx.dark,
			TintColor = WHITE:Lerp(lightOf(fx, rarity, 0), 0.1) })
		local grow = if shots.tension or shots.effort then underwaterGlow(water, fx, rarity, scene) else nil

		-- Plan 1 : Tension
		if shots.tension and not skip then
			local d = shots.tension
			sfx("whoosh", 0.55, 0.8 * fx.volume)
			local mid = hrp.Position:Lerp(water, 0.45) + UP
			local eye = hrp.Position - toWater * 10 + side * 6 + UP * 3.5
			shoot(function(t)
				return CFrame.lookAt(eye:Lerp(mid, math.min(t / d, 1) * 0.12), mid)
			end)
			if grow then
				grow(0, 0.5, d)
			end
			if fx.tremble then
				tremble(water, fx, rarity, d)
			end
			wait_(d)
		end

		-- Plan 2 : Effort
		if shots.effort and not skip then
			local d = shots.effort
			sfx("whoosh", 0.95, 0.8 * fx.volume)
			sfx("boom", 1.8, 0.4 * fx.volume)
			-- trois-quarts face, à hauteur de poitrine : le rivage derrière le joueur (la contre-plongée ne montrait que le ciel noir)
			local focus = hrp.Position + UP * 1.2
			local eye = hrp.Position + toWater * 7 + side * 3.5 + UP * 1.6
			shoot(function(t)
				return CFrame.lookAt(eye + Vector3.new(math.noise(t * 12, 0), math.noise(0, t * 12), 0) * 0.08, focus)
			end)
			VFX.shake(fx.shake * 0.4, d)
			-- la lueur sous l'eau éclaire le joueur par en dessous
			-- au bassin de lave, le rebord est au-dessus de la lave : la lumière reste au-dessus du sol, sinon elle est enterrée
			local lightY = if Layout.inLava(water) then GameConfig.Map.GroundY + 0.3 else water.Y + 0.3
			local under = anchored({ CFrame = CFrame.new(Vector3.new(hrp.Position.X, lightY, hrp.Position.Z) + toWater * 4) })
			local light = make("PointLight", { Color = lightOf(fx, rarity, 0), Range = 18, Brightness = 0, Shadows = false }, under)
			-- plus le monde est assombri (fx.dark), plus la lueur est forte ; pas trop, sinon le flotteur décoratif de la canne brille dans les mains
			Tween.play(light, 0.3, { Brightness = 3 + 3 * fx.dark })
			table.insert(scene.items, under)
			table.insert(scene.lights, { light, { Brightness = 0 } })
			if grow then
				grow(0.5, 1, d)
			end
			wait_(d)
		end

		-- Plan 3 : Jaillissement
		if shots.burst and not skip then
			local d = shots.burst
			-- au bassin de lave, plus haut : au ras de la lave Neon l'image n'était qu'un aplat jaune
			local eye = water - toWater * 7 + side * 2.5 + UP * (if Layout.inLava(water) then 3.5 else 0.6)
			shoot(function(t)
				return CFrame.lookAt(eye + UP * t * 1.2, water + UP * (2.5 + t * 3))
			end)
			burst(water, fx, rarity, leap)
			wait_(d)
		end
		if not leaped then
			-- séquence passée avant le jaillissement : le poisson saute quand même avec sa gerbe et son son
			VFX.splash(water, lightOf(fx, rarity, os.clock()), fx.spray)
			sfx("bigSplash", 1, fx.volume)
		end
		leap()

		-- Retour : coupe vers la caméra du joueur, les effets s'éteignent en fondu
		local function back()
			local d = shots.back or 0.5
			sfx("whoosh", 1.4, 0.5 * fx.volume)
			RunService:UnbindFromRenderStep(CAMERA_STEP)
			camera.FieldOfView = scene.fov
			if camera.CameraType == Enum.CameraType.Scriptable then
				VFX.releaseCamera(0, true) -- coupe : la caméra Roblox repart derrière le joueur
			end
			Tween.play(Lighting, d, { ExposureCompensation = scene.exposure })
			Tween.play(cc, d, { Brightness = 0, Contrast = 0, Saturation = 0, TintColor = WHITE })
			for _, entry in scene.lights do
				Tween.play(entry[1], d, entry[2])
			end
			task.wait(d) -- jamais raccourci : le fondu doit finir avant la remise à zéro
		end

		-- Plan 4 : Présentation (la carte y apparaît), puis Retour après le choix
		if shots.present and not skip then
			local d = shots.present
			sfx("reveal", 0.8 + rarity.order * 0.05, fx.volume)
			sfx("reward", 1, 0.7 * fx.volume)
			-- le jeu reste visible derrière, flouté (plus de fond noir) : l'image remonte un peu, le flou s'éteint au retour
			local blur = make("BlurEffect", { Name = "RevealBlur", Size = 0 }, Lighting)
			table.insert(scene.items, blur)
			table.insert(scene.lights, { blur, { Size = 0 } })
			Tween.play(blur, 0.25, { Size = 20 })
			Tween.play(Lighting, 0.3, { ExposureCompensation = scene.exposure - fx.dark * 0.4 })
			local screen = presentation(result, rarity, fx, d)
			table.insert(scene.items, screen)
			wait_(d - 0.28) -- la carte finit son pop à la fin du plan
			canSkip = false
			choice, cardCenter = fishCard(result, nil, 0.74, 0.42)
			screen:Destroy()
			back()
		else
			canSkip = false
			back()
			choice, cardCenter = fishCard(result, nil, 0.5, 0.45)
		end
	else
		-- Commun / Peu commun : sans changement de caméra
		leap()
		local color = if fx.halo then rarity.color else WHITE
		if target then
			VFX.splash(target, color, fx.spray)
			if fx.halo then
				RodFx.glowPool(target + UP * 0.05, rarity.color, 8, 1, 0.3)
				VFX.burst(target + UP * 0.5, { color = WHITE, color2 = rarity.color, count = fx.sparkles, speed = 4, size = 0.45, lifetime = 1, texture = "Bubble",
					gravity = -4, spread = 50 })
			end
		end
		sfx("splash", 1.1, fx.volume)
		if fx.halo then
			local glow = make("ImageLabel", { BackgroundTransparency = 1, Image = GameConfig.texture("Glow"), ImageColor3 = rarity.color, AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.45), Size = UDim2.fromOffset(900, 900), ImageTransparency = 0.45 }, stage)
			table.insert(scene.items, glow)
			Tween.pop(glow, fx.pop - 0.28)
			VFX.sparkles2D(stage, rarity.color:Lerp(WHITE, 0.3), fx.sparkles, 420, 1)
		end
		task.wait(fx.pop - 0.28) -- la carte finit son pop à fx.pop secondes
		choice, cardCenter = fishCard(result, 3, 0.5, 0.45)
	end

	-- remise à zéro : caméra, FOV, Lighting, post-effets
	RunService:UnbindFromRenderStep(CAMERA_STEP)
	if camera.CameraType == Enum.CameraType.Scriptable then
		VFX.releaseCamera(0, true)
	end
	camera.FieldOfView = scene.fov
	Lighting.ExposureCompensation = scene.exposure
	for _, item in scene.items do
		item:Destroy()
	end
	canSkip = false
	stage.Visible = false
	Hud.setVisible(true)
	Ambience.swell = 0
	if choice == "keep" then
		task.delay(0.3, flyToBag, cardCenter) -- le temps que la barre du HUD revienne
	end
	running = false
	RarityReveal.finished:Fire(choice, result)
end

return RarityReveal
