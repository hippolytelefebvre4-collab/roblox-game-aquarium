-- Effets visuels réutilisables. Tout ce qui est créé ici se nettoie seul (Debris ou fin de boucle).
--   Monde : particules (burst), éclaboussure, onde circulaire, halo sous l'eau, lumière qui pulse, aura, son 3D.
--   Écran : flash, secousse de caméra, ColorCorrection qui pulse, zoom (FOV), rayons tournants, anneau,
--           étincelles en croix, pièces qui volent jusqu'au compteur, texte flottant.
-- Les textures viennent de GameConfig.Textures (avec repli) ; sans texture, les formes 2D sont dessinées en cadres.

local Debris = game:GetService("Debris")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local Audio = require(Shared.Config.Audio)
local GameConfig = require(Shared.GameConfig)
local Tween = require(script.Parent.Tween)
local UIKit = require(script.Parent.UIKit)

local VFX = {}

local make = UIKit.make
local WHITE = Color3.new(1, 1, 1)

local fxFolder = Instance.new("Folder")
fxFolder.Name = "ClientFX"
fxFolder.Parent = workspace

-- Vitesse des effets (ralenti simulé des Légendaires : 0,3 pendant 1 s).
VFX.timeScale = 1

---------------------------------------------------------------- Monde

local function anchor(position: Vector3, life: number): Part
	local p = make("Part", { Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, Transparency = 1, Size = Vector3.one * 0.2,
		CFrame = CFrame.new(position) }, fxFolder)
	Debris:AddItem(p, life)
	return p
end

function VFX.sound3D(name: string, position: Vector3, pitch: number?)
	local def = Audio.Sounds[name]
	if not def then
		return
	end
	local p = anchor(position, 6)
	local s = make("Sound", { SoundId = def.id, Volume = (def.volume or 0.5) * 1.4, PlaybackSpeed = (def.pitch or 1) * (pitch or 1),
		RollOffMaxDistance = 200, RollOffMinDistance = 20 }, p)
	s:Play()
end

-- Gerbe de particules. opts : color, color2, count, speed, size, lifetime, texture, spread, gravity, emission, drag
function VFX.burst(position: Vector3, opts)
	local p = anchor(position, (opts.lifetime or 1) * 1.5 + 0.5)
	local att = make("Attachment", {}, p)
	local tex = GameConfig.texture(opts.texture or "Sparkle")
	local e = make("ParticleEmitter", {
		Texture = if tex ~= "" then tex else GameConfig.Textures.Sparkle.backup,
		Color = ColorSequence.new(opts.color or WHITE, opts.color2 or opts.color or WHITE),
		LightEmission = opts.emission or 1,
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, opts.size or 0.5), NumberSequenceKeypoint.new(1, 0) }),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.7, 0.2), NumberSequenceKeypoint.new(1, 1) }),
		Lifetime = NumberRange.new((opts.lifetime or 1) * 0.6, opts.lifetime or 1),
		Speed = NumberRange.new((opts.speed or 10) * 0.5, opts.speed or 10),
		SpreadAngle = Vector2.new(opts.spread or 180, opts.spread or 180),
		Acceleration = Vector3.new(0, -(opts.gravity or 0), 0),
		Drag = opts.drag or 1,
		Rotation = NumberRange.new(0, 360),
		RotSpeed = NumberRange.new(-90, 90),
		Rate = 0,
		EmissionDirection = Enum.NormalId.Top,
		LockedToPart = false,
	}, att)
	e:Emit(opts.count or 20)
	return e
end

-- Onde circulaire à plat (anneau dessiné par un UIStroke dans un SurfaceGui : aucune texture requise).
function VFX.ripple(position: Vector3, color: Color3?, size: number?, time: number?, thickness: number?)
	time = (time or 0.8) / VFX.timeScale
	local p = make("Part", { Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, Transparency = 1, Size = Vector3.new(0.5, 0.05, 0.5),
		CFrame = CFrame.new(position) }, fxFolder)
	local gui = make("SurfaceGui", { Face = Enum.NormalId.Top, SizingMode = Enum.SurfaceGuiSizingMode.FixedSize, CanvasSize = Vector2.new(200, 200),
		LightInfluence = 0, Brightness = 2, AlwaysOnTop = false }, p)
	local ring = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 }, gui)
	UIKit.corner(ring, 100)
	local stroke = make("UIStroke", { Color = color or WHITE, Thickness = thickness or 10, Transparency = 0.1 }, ring)
	local final = size or 8
	Tween.play(p, time, { Size = Vector3.new(final, 0.05, final) }, Tween.Quad, Tween.Out)
	Tween.play(stroke, time, { Transparency = 1, Thickness = 2 })
	Debris:AddItem(p, time + 0.1)
	return p
end

-- Éclaboussure : gouttelettes qui montent et retombent, écume blanche, 2 ondes qui s'agrandissent, son.
function VFX.splash(position: Vector3, color: Color3?, scale: number?)
	local s = scale or 1
	VFX.burst(position, { color = WHITE, color2 = color or Color3.fromRGB(150, 210, 255), count = math.floor(26 * s), speed = 14 * s, size = 0.45 * s,
		lifetime = 0.8, spread = 35, gravity = 40, texture = "Splash", emission = 0.6, drag = 0 })
	VFX.burst(position, { color = WHITE, count = math.floor(10 * s), speed = 4 * s, size = 1.2 * s, lifetime = 0.5, spread = 80, texture = "Bubble", emission = 0.4 })
	VFX.ripple(position + Vector3.new(0, 0.05, 0), WHITE, 7 * s, 0.8)
	task.delay(0.15, VFX.ripple, position + Vector3.new(0, 0.05, 0), color or WHITE, 11 * s, 0.8, 6)
end

-- Halo lumineux sous l'eau (disque Neon + PointLight portée 12), qui pulse. Renvoie la pièce (à détruire).
function VFX.halo(position: Vector3, color: Color3): Part
	local disc = make("Part", { Shape = Enum.PartType.Cylinder, Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false,
		Material = Enum.Material.Neon, Color = color, Transparency = 0.35, Size = Vector3.new(0.1, 5, 5),
		CFrame = CFrame.new(position) * CFrame.Angles(0, 0, math.rad(90)), CastShadow = false }, fxFolder)
	local light = make("PointLight", { Color = color, Range = 12, Brightness = 3, Shadows = false }, disc)
	Tween.every(disc, function(t)
		disc.Transparency = 0.35 + 0.25 * math.sin(t * 6)
		light.Brightness = 2.5 + math.sin(t * 6)
	end)
	return disc
end

-- Lumière qui s'allume fort puis s'éteint.
function VFX.lightPulse(position: Vector3, color: Color3, range: number, time: number)
	local p = anchor(position, time + 0.2)
	local light = make("PointLight", { Color = color, Range = range, Brightness = 6, Shadows = false }, p)
	Tween.play(light, time, { Brightness = 0 })
end

-- Aura autour d'un personnage : particules qui montent + Highlight (contour lumineux). Renvoie une fonction d'arrêt.
function VFX.aura(character: Model, color: Color3, rainbow: boolean?)
	local root = character:FindFirstChild("HumanoidRootPart")
	if not root then
		return function() end
	end
	local att = make("Attachment", { Position = Vector3.new(0, -2, 0) }, root)
	local e = make("ParticleEmitter", {
		Texture = GameConfig.texture("Glow"), Color = ColorSequence.new(color), LightEmission = 1,
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.2), NumberSequenceKeypoint.new(1, 0) }),
		Transparency = NumberSequence.new(0.3, 1), Lifetime = NumberRange.new(0.6, 1.1), Speed = NumberRange.new(4, 8),
		SpreadAngle = Vector2.new(20, 20), Rate = 40, Acceleration = Vector3.new(0, 4, 0),
		Shape = Enum.ParticleEmitterShape.Cylinder, ShapeInOut = Enum.ParticleEmitterShapeInOut.Outward, ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface,
	}, att)
	local highlight = make("Highlight", { FillColor = color, FillTransparency = 0.7, OutlineColor = color, OutlineTransparency = 0,
		DepthMode = Enum.HighlightDepthMode.Occluded }, character)
	if rainbow then
		Tween.every(highlight, function(t)
			local col = Color3.fromHSV(t * 0.5 % 1, 0.8, 1)
			highlight.OutlineColor = col
			highlight.FillColor = col
			e.Color = ColorSequence.new(col)
		end)
	end
	return function()
		e.Enabled = false
		Tween.play(highlight, 0.4, { FillTransparency = 1, OutlineTransparency = 1 })
		Debris:AddItem(att, 1.2)
		Debris:AddItem(highlight, 0.5)
	end
end

---------------------------------------------------------------- Caméra

local shakeAmp, shakeStart, shakeTime = 0, 0, 0.6
-- +2 : après le fondu de VFX.releaseCamera (+1), pour que la secousse s'applique par-dessus
RunService:BindToRenderStep("VFXShake", Enum.RenderPriority.Camera.Value + 2, function()
	if shakeAmp <= 0 then
		return
	end
	local k = (os.clock() - shakeStart) / shakeTime
	if k >= 1 then
		shakeAmp = 0
		return
	end
	local a = shakeAmp * (1 - k) ^ 2
	local t = os.clock() * 40
	local camera = workspace.CurrentCamera
	camera.CFrame *= CFrame.new(math.noise(t, 0) * a, math.noise(0, t) * a, 0) * CFrame.Angles(0, 0, math.noise(t, t) * a * 0.03)
end)

-- Secousse : amplitude 0,3 (Épique) à 1 (Mythique), qui s'atténue en GameConfig.Effects.ShakeDecay secondes.
function VFX.shake(amplitude: number, time: number?)
	shakeAmp = math.max(amplitude, if os.clock() - shakeStart < shakeTime then shakeAmp else 0)
	shakeStart = os.clock()
	shakeTime = time or GameConfig.Effects.ShakeDecay
end

function VFX.fov(target: number, time: number)
	Tween.play(workspace.CurrentCamera, time, { FieldOfView = target }, Tween.Quad, Tween.Out)
end

-- Rend la main à la caméra du joueur (Custom) en fondant depuis le plan scripté actuel pendant time secondes.
-- overShoulder : la caméra Roblox repart au-dessus de l'épaule droite (vers le lac, flotteur visible, comme le plan du lancer),
-- sinon elle garderait l'angle du dernier plan (ex. face au personnage). Sans lui, elle reprend son propre angle (tutoriel, aquarium).
function VFX.releaseCamera(time: number, overShoulder: boolean?)
	local camera = workspace.CurrentCamera
	local from = camera.CFrame
	-- image calculée par la caméra Roblox, rendue avant son calcul suivant (pas de dérive vers le plan) ;
	-- au départ, au-dessus de l'épaule. camera.CFrame reste le plan : un plan qui reprend la main tout de suite part de là.
	local own: CFrame? = nil
	local character = Players.LocalPlayer.Character
	local hrp = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if overShoulder and hrp then
		own = CFrame.lookAt((hrp.CFrame * CFrame.new(4, 6, 10)).Position, hrp.Position + Vector3.new(0, 1.5, 0))
	end
	camera.CameraType = Enum.CameraType.Custom
	local t0 = os.clock()
	local function stop()
		RunService:UnbindFromRenderStep("VFXReleaseCameraPre")
		RunService:UnbindFromRenderStep("VFXReleaseCamera")
	end
	stop()
	RunService:BindToRenderStep("VFXReleaseCameraPre", Enum.RenderPriority.Camera.Value - 1, function()
		if own and camera.CameraType == Enum.CameraType.Custom then
			camera.CFrame = own
		end
	end)
	RunService:BindToRenderStep("VFXReleaseCamera", Enum.RenderPriority.Camera.Value + 1, function()
		local k = math.min((os.clock() - t0) / time, 1)
		-- fini, ou un autre plan (cinématique, tutoriel) a repris la caméra
		if k >= 1 or camera.CameraType ~= Enum.CameraType.Custom then
			stop()
			return
		end
		own = camera.CFrame
		camera.CFrame = from:Lerp(camera.CFrame, k * k * (3 - 2 * k))
	end)
end

local cc = make("ColorCorrectionEffect", { Name = "FxColor" }, Lighting)
-- ColorCorrection qui pulse (teinte, contraste, saturation) puis revient au neutre.
local held = 0 -- nombre de VFX.grade actifs : les pulses ne les écrasent pas
function VFX.colorPulse(tint: Color3, contrast: number, saturation: number, time: number)
	if held > 0 then
		return
	end
	cc.TintColor = tint
	cc.Contrast = contrast
	cc.Saturation = saturation
	Tween.play(cc, time, { TintColor = WHITE, Contrast = 0, Saturation = 0 })
end

-- Étalonnage tenu (contraste, saturation) jusqu'à l'appel de la fonction renvoyée, qui revient au neutre.
function VFX.grade(contrast: number, saturation: number): (number?) -> ()
	held += 1
	Tween.play(cc, 0.2, { TintColor = WHITE, Contrast = contrast, Saturation = saturation })
	local released = false
	return function(time: number?)
		if released then
			return
		end
		released = true
		held -= 1
		if held == 0 then
			Tween.play(cc, time or 0.5, { TintColor = WHITE, Contrast = 0, Saturation = 0 })
		end
	end
end

---------------------------------------------------------------- Écran

local screen = UIKit.fx

-- Flash plein écran : cadre coloré de 0 à 100 % de transparence (0,3 s par défaut).
function VFX.flash(color: Color3?, time: number?, from: number?)
	local f = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = color or WHITE, BackgroundTransparency = from or 0, ZIndex = 50 }, screen)
	Tween.play(f, time or 0.3, { BackgroundTransparency = 1 })
	Debris:AddItem(f, (time or 0.3) + 0.1)
	return f
end

-- Impact (references/ref3-rarete s14-s15) : écran blanc et silhouette noire du personnage, vue de la caméra actuelle,
-- pendant time secondes. Le personnage est copié dans un ViewportFrame plein écran éclairé en noir.
function VFX.silhouette(character: Model, time: number)
	local camera = workspace.CurrentCamera
	local black = Color3.new()
	local vp = make("ViewportFrame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = WHITE, Ambient = black, LightColor = black, ZIndex = 49 }, screen)
	vp.CurrentCamera = make("Camera", { CFrame = camera.CFrame, FieldOfView = camera.FieldOfView }, vp)
	local archivable = character.Archivable
	character.Archivable = true
	local copy = character:Clone()
	character.Archivable = archivable
	for _, d in copy:GetDescendants() do
		-- rien qui tourne, brille ou s'affiche dans la copie : on ne garde que les formes
		if d:IsA("LuaSourceContainer") or d:IsA("Highlight") or d:IsA("ParticleEmitter") or d:IsA("Light") or d:IsA("Sound")
			or d:IsA("Beam") or d:IsA("Trail") or d:IsA("LayerCollector") or d:IsA("Humanoid") then
			d:Destroy()
		end
	end
	copy.Parent = vp
	Debris:AddItem(vp, time)
end

-- Rayons qui tournent (2 couches en sens contraires, ~30°/s). Renvoie le cadre (à détruire).
function VFX.rays(parent: GuiObject, color: Color3, size: number, rainbow: boolean?)
	local holder = make("Frame", { Name = "Rays", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(size, size),
		BackgroundTransparency = 1, ZIndex = 1 }, parent)
	local tex = GameConfig.Textures.SunRays.id
	local layers = {}
	for i = 1, 2 do
		local layer = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(i == 1 and 1 or 0.8, i == 1 and 1 or 0.8),
			BackgroundTransparency = 1, ZIndex = 1 }, holder)
		if tex ~= "" then
			local image = make("ImageLabel", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Image = tex, ImageColor3 = if rainbow then WHITE else color,
				ImageTransparency = 0.2 * i, ZIndex = 1 }, layer)
			if rainbow then
				-- toutes les couleurs à la fois : le dégradé tourne avec la couche
				local keys = {}
				for k, c in GameConfig.Rainbow do
					keys[k] = ColorSequenceKeypoint.new((k - 1) / (#GameConfig.Rainbow - 1), c)
				end
				make("UIGradient", { Color = ColorSequence.new(keys), Rotation = 45 * i }, image)
			end
		else
			-- repli : rayons dessinés en bandes qui s'estompent vers l'extérieur
			local n = if i == 1 then 14 else 10
			for k = 1, n do
				local ray = make("Frame", { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(0, if k % 2 == 0 then 22 else 40, 0.5, 0),
					Rotation = k * 360 / n, BackgroundColor3 = color, BorderSizePixel = 0, ZIndex = 1 }, layer)
				make("UIGradient", { Rotation = 90, Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0.55),
					NumberSequenceKeypoint.new(1, 0.25 + i * 0.1) }) }, ray)
				-- pivot au centre : un cadre tourne autour de son AnchorPoint
			end
		end
		layers[i] = layer
	end
	Tween.every(holder, function(t, dt)
		layers[1].Rotation += 30 * dt * VFX.timeScale
		layers[2].Rotation -= 30 * dt * VFX.timeScale
		if rainbow then
			local col = Color3.fromHSV(t * 0.3 % 1, 0.7, 1)
			for _, d in holder:GetDescendants() do
				if d:IsA("Frame") and d ~= layers[1] and d ~= layers[2] then
					d.BackgroundColor3 = col
				end
			end
		end
	end)
	Tween.pop(holder)
	return holder
end

-- Anneau qui s'agrandit et s'efface.
function VFX.ring2D(parent: GuiObject, color: Color3, from: number, to: number, time: number?)
	local ring = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(from, from),
		BackgroundTransparency = 1, ZIndex = 3 }, parent)
	UIKit.corner(ring, 9999)
	local stroke = make("UIStroke", { Color = color, Thickness = 10, Transparency = 0 }, ring)
	Tween.play(ring, time or 0.7, { Size = UDim2.fromOffset(to, to) })
	Tween.play(stroke, time or 0.7, { Transparency = 1, Thickness = 2 })
	Debris:AddItem(ring, (time or 0.7) + 0.1)
	return ring
end

-- Étincelle en croix à 4 branches (texture, ou deux traits dégradés croisés).
function VFX.sparkle(parent: GuiObject, color: Color3, size: number, position: UDim2)
	local holder = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = position, Size = UDim2.fromOffset(size, size), BackgroundTransparency = 1,
		ZIndex = 6 }, parent)
	local tex = GameConfig.Textures.Sparkle.id
	if tex ~= "" then
		make("ImageLabel", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Image = tex, ImageColor3 = color, ZIndex = 6 }, holder)
	else
		for _, rot in { 0, 90 } do
			local bar = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(0.14, 0, 1, 0), Rotation = rot,
				BackgroundColor3 = WHITE, BorderSizePixel = 0, ZIndex = 6 }, holder)
			UIKit.corner(bar, 6)
			make("UIGradient", { Rotation = 90, Color = ColorSequence.new(color, WHITE),
				Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0), NumberSequenceKeypoint.new(1, 1) }) }, bar)
		end
		local core = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.22, 0.22),
			BackgroundColor3 = WHITE, ZIndex = 7 }, holder)
		UIKit.corner(core, 99)
	end
	return holder
end

-- Étincelles qui scintillent autour du centre pendant time secondes.
function VFX.sparkles2D(parent: GuiObject, color: Color3, count: number, radius: number, time: number)
	for i = 1, count do
		task.delay(math.random() * time * 0.6, function()
			local a = math.random() * math.pi * 2
			local r = radius * (0.35 + math.random() * 0.65)
			local s = VFX.sparkle(parent, color, math.random(18, 46), UDim2.new(0.5, math.cos(a) * r, 0.5, math.sin(a) * r))
			local scale = Tween.scaleOf(s)
			scale.Scale = 0
			Tween.play(scale, 0.18, { Scale = 1 }, Tween.Back, Tween.Out)
			Tween.play(s, 0.6, { Rotation = 90 })
			task.delay(0.3, function()
				Tween.play(scale, 0.3, { Scale = 0 })
			end)
			Debris:AddItem(s, 0.7)
		end)
	end
end

-- Texte qui monte et s'efface (« +120 »).
function VFX.floatText(parent: GuiObject, text: string, color: Color3, position: UDim2, size: number?)
	local label = UIKit.text(parent, text, size or 42, { title = true, AnchorPoint = Vector2.new(0.5, 0.5), Position = position, Size = UDim2.fromOffset(400, (size or 42) + 12),
		TextColor3 = color, ZIndex = 40 })
	Tween.pop(label)
	Tween.play(label, 1, { Position = position - UDim2.fromOffset(0, 90) }, Tween.Quad, Tween.Out)
	Tween.play(label, 0.5, { TextTransparency = 1 }, Tween.Quad, Tween.In, 0.5)
	Debris:AddItem(label, 1.1)
end

-- Pièces qui volent en courbe d'un point de l'écran (pixels) jusqu'au compteur, une petite note chacune.
-- onArrive() est appelée à chaque pièce arrivée.
function VFX.coinsTo(from: Vector2, target: GuiObject, count: number, onArrive: (() -> ())?)
	local root = screen
	local s = UIKit.scale
	local function local_(p: Vector2): Vector2
		return p / s -- pixels écran -> pixels du calque mis à l'échelle
	end
	for i = 1, count do
		task.delay((i - 1) * 0.035, function()
			if not target.Parent then
				return
			end
			local start = local_(from) + Vector2.new(math.random(-50, 50), math.random(-40, 40))
			local finish = local_(target.AbsolutePosition + target.AbsoluteSize / 2)
			local control = (start + finish) / 2 + Vector2.new(math.random(-180, 180), -math.random(120, 260))
			local coin = UIKit.coin(root, 52, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(start.X, start.Y), ZIndex = 45 })
			local duration = 0.55 + math.random() * 0.2
			local t0 = os.clock()
			Tween.every(coin, function()
				local k = math.min((os.clock() - t0) / duration, 1)
				local e = k * k * (3 - 2 * k)
				local p = start:Lerp(control, e):Lerp(control:Lerp(finish, e), e)
				coin.Position = UDim2.fromOffset(p.X, p.Y)
				coin.Rotation = k * 360
				local sc = 1 + math.sin(k * math.pi) * 0.4
				coin.Size = UDim2.fromOffset(52 * sc, 52 * sc)
				if k >= 1 then
					coin:Destroy()
					UIKit.sound("coin", 1 + math.random() * 0.3)
					if onArrive then
						onArrive()
					end
				end
			end)
		end)
	end
end

return VFX
