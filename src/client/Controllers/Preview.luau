-- Aperçus 3D dans l'interface (ViewportFrame) : un poisson ou une canne, qui tourne si spin est vrai.
-- Les ViewportFrame ne rendent pas les particules : les effets 2D autour sont faits par l'appelant.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local GameConfig = require(Shared.GameConfig)
local FishModel = require(Shared.FishModel)
local RodModel = require(Shared.RodModel)
local Tween = require(script.Parent.Tween)
local UIKit = require(script.Parent.UIKit)

local Preview = {}

local function viewport(parent: Instance, props)
	local vp = UIKit.make("ViewportFrame", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Ambient = Color3.fromRGB(170, 170, 190),
		LightColor = Color3.fromRGB(255, 250, 240), LightDirection = Vector3.new(-0.4, -1, -0.6) }, parent)
	for k, v in props or {} do
		vp[k] = v
	end
	local camera = UIKit.make("Camera", { FieldOfView = 30 }, vp)
	vp.CurrentCamera = camera
	return vp, camera
end

-- Poisson de profil.
-- spin : true = nage sur place (cartes), "turn" = tour complet (grande vue de la révélation).
-- large : cadre qui déborde un peu (affichage après la pêche).
function Preview.fish(parent: Instance, speciesId: string, spin: (boolean | "turn")?, props, large: boolean?)
	local species = GameConfig.FishById[speciesId]
	local vp, camera = viewport(parent, props)
	local rig = FishModel.build(species, 4)
	rig.model.Parent = vp
	if not rig.bones then
		FishModel.center(rig)
	end
	local angle = 0 -- de profil (le poisson est le long de Z, la caméra sur X)
	FishModel.pose(rig, CFrame.Angles(0, angle, 0), 0)
	-- cadrage sur la vraie taille (les serpents sont bien plus longs que hauts) : le plus grand côté remplit ~80 %
	local extents = rig.model:GetExtentsSize()
	local flat = extents.X > extents.Y * 2 -- raies : de profil ce n'est qu'un trait, on les voit de trois quarts dessus
	local fit = math.max(extents.Z, extents.Y * 1.6, if flat then extents.X else 0, 1)
	local dist = fit / 2 / math.tan(math.rad(15)) / 0.75
	local dir = if flat then Vector3.new(1, 1.1, 0).Unit else Vector3.new(1, 0.15, 0).Unit
	camera.CFrame = CFrame.lookAt(dir * dist, Vector3.zero)
	if large or not rig.bones then
		-- cadrage sur la forme réelle du cadre (les cartes sont plus larges que hautes), remplie à ~85 % ;
		-- dans les menus, les créatures 3D gardent le cadrage ci-dessus
		vp.AnchorPoint, vp.Position, vp.Size = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5), UDim2.fromScale(1.2, 1.2)
		local width = if spin == "turn" then math.max(extents.X, extents.Z) else extents.Z
		local height = if flat then extents.X * 0.75 else extents.Y
		local function frame()
			local s = vp.AbsoluteSize
			local aspect = if s.Y > 0 then s.X / s.Y else 1
			local d = math.max(height, width / aspect) / 2 / math.tan(math.rad(15)) / 0.85 + extents.X / 2
			camera.CFrame = CFrame.lookAt(dir * d, Vector3.zero)
		end
		frame()
		vp:GetPropertyChangedSignal("AbsoluteSize"):Connect(frame)
	end
	if spin == "turn" then
		Tween.every(vp, function(t)
			FishModel.pose(rig, CFrame.Angles(0, angle + t * 1.4, math.sin(t * 1.5) * 0.1), t, 0.8)
		end)
	elseif spin then
		-- nage sur place : flotte de haut en bas, le corps ondule de gauche à droite, queue et nageoires battent
		-- (FishModel.pose). Phase au hasard : les cartes d'une grille ne bougent pas toutes ensemble.
		-- Tween.every ne tourne que menu ouvert ; dans une liste qui défile, seules les cartes à l'écran bougent.
		local phase = math.random() * 20
		local bob = fit * 0.05
		local scroll = parent:FindFirstAncestorWhichIsA("ScrollingFrame")
		Tween.every(vp, function(clock)
			if scroll then
				local top, y = scroll.AbsolutePosition.Y, vp.AbsolutePosition.Y
				if y + vp.AbsoluteSize.Y < top or y > top + scroll.AbsoluteSize.Y then
					return
				end
			end
			local t = clock + phase
			local sway = math.sin(t * 1.6)
			FishModel.pose(rig, CFrame.new(0, math.sin(t * 1.1) * bob, 0) * CFrame.Angles(0, angle + sway * 0.35, math.sin(t * 1.6 + 1.2) * 0.08), t, 1.2)
		end)
	end
	return vp, rig
end

-- Vrai bassin d'un niveau (modèles préparés par le serveur), vu de devant. Cadré pour le niveau frameLevel :
-- deux vues au même cadrage montrent la différence de taille.
function Preview.tank(parent: Instance, level: number, frameLevel: number)
	local models = ReplicatedStorage:FindFirstChild("TankPreviews")
	local source = models and models:FindFirstChild(tostring(level))
	if not source then
		return
	end
	local vp, camera = viewport(parent)
	local tank = source:Clone()
	tank:PivotTo(CFrame.identity) -- pivot : centre du dessous de l'eau, face avant vers -Z
	tank.Parent = vp
	local size = GameConfig.Aquarium.Levels[frameLevel].tank
	local focus = Vector3.new(0, size.Y * 0.45, 0)
	local dist = (size.Y / 2 + 1) / math.tan(math.rad(camera.FieldOfView / 2)) + size.Z / 2
	Tween.every(vp, function(t)
		camera.CFrame = CFrame.new(focus) * CFrame.Angles(0, math.pi + math.sin(t * 0.6) * 0.25, 0) * CFrame.Angles(math.rad(-8), 0, 0) * CFrame.new(0, 0, dist)
	end)
end

-- Canne en diagonale (35°), centrée, cadrée sur sa vraie taille (boîte englobante + marge) : entière quelle que soit
-- sa longueur et la forme du cadre. spin : tourne lentement sur elle-même (un tour en 6 s).
local ROD_TILT = CFrame.Angles(0, 0, math.rad(-35))
function Preview.rod(parent: Instance, rodId: string, spin: boolean?, props)
	local vp, camera = viewport(parent, props)
	local model = RodModel.build(rodId)
	model.Parent = vp
	local pivot0 = model:GetPivot()
	local box, size = model:GetBoundingBox()
	local toCenter = CFrame.new(-box.Position)
	local radius = size.Magnitude / 2 -- sphère englobante : rien ne sort du cadre, même en tournant
	camera.FieldOfView = 34
	local function frame()
		local s = vp.AbsoluteSize
		local half = math.rad(camera.FieldOfView / 2)
		local halfX = math.atan(math.tan(half) * (if s.Y > 0 then s.X / s.Y else 1))
		camera.CFrame = CFrame.lookAt(Vector3.new(0, 0.5, radius * 1.08 / math.sin(math.min(half, halfX))), Vector3.zero)
	end
	frame()
	vp:GetPropertyChangedSignal("AbsoluteSize"):Connect(frame)
	local function pose(angle: number, bob: number)
		model:PivotTo(CFrame.new(0, bob, 0) * ROD_TILT * CFrame.Angles(0, angle, 0) * toCenter * pivot0)
	end
	if spin then
		Tween.every(vp, function(t)
			-- attribut Spin : tours en plus (l'écran d'achat le fait retomber à 0 pendant l'entrée)
			local extra = (vp:GetAttribute("Spin") or 0) * math.pi * 2
			pose(t * math.pi * 2 / 6 + extra, math.sin(t * math.pi) * 0.15)
		end)
	else
		pose(math.rad(30), 0)
	end
	return vp, model
end

-- Socle de présentation 2D (references/figma/01-systeme-composants.png, « Cannes — présentation sur socle ») :
-- anneau lumineux, colonne de lumière douce (s'efface vers le haut et sur les bords), ~14 particules au thème de la canne
-- (feuilles pour le saule, braises pour la lave, étincelles sinon), et la canne en 3D qui tourne au-dessus.
-- Les ViewportFrame ne rendent pas les particules : tout le reste est en 2D.
-- Renvoie { vp, setLit(0..1) } : setLit règle l'allumage de l'anneau, du faisceau et des particules (intro d'achat).
local MOTES = {
	Willow = { kind = "leaf", color = Color3.fromRGB(150, 230, 90) },
	Lava = { kind = "ember", color = Color3.fromRGB(255, 120, 30) },
}
function Preview.pedestal(parent: GuiObject, rod, ringWidth: number)
	local make = UIKit.make
	local glow = rod.glow
	local baseY = ringWidth * 0.12
	local lit = 1
	-- colonne : halo étiré (bords doux) centré sur l'anneau ; le dégradé efface le haut et tout ce qui passe sous l'anneau
	local beam = make("ImageLabel", { Name = "Beam", BackgroundTransparency = 1, Image = GameConfig.texture("Glow"), ImageColor3 = glow,
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 1, -baseY), Size = UDim2.new(0, ringWidth * 1.1, 2, -baseY * 2) }, parent)
	make("UIGradient", { Rotation = 90, Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0.7),
		NumberSequenceKeypoint.new(0.5, 0), NumberSequenceKeypoint.new(0.52, 1), NumberSequenceKeypoint.new(1, 1) }) }, beam)
	local halo = make("ImageLabel", { Name = "Halo", BackgroundTransparency = 1, Image = GameConfig.texture("Glow"), ImageColor3 = glow, AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 1, -baseY), Size = UDim2.fromOffset(ringWidth * 1.5, ringWidth * 0.6) }, parent)
	local disc = make("Frame", { Name = "Disc", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 1, -baseY), Size = UDim2.fromOffset(ringWidth, ringWidth * 0.26),
		BackgroundColor3 = UIKit.Ink, BackgroundTransparency = 0.2 }, parent)
	UIKit.corner(disc, 999)
	local ringStroke = make("UIStroke", { Color = glow, Thickness = math.max(4, ringWidth / 22) }, disc)
	local inner = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.72, 0.6), BackgroundTransparency = 1 }, disc)
	UIKit.corner(inner, 999)
	local innerStroke = make("UIStroke", { Color = glow:Lerp(UIKit.White, 0.5), Thickness = 2 }, inner)
	local motes = {}
	local theme = MOTES[rod.id]
	for i = 1, 14 do
		local size = (if i % 4 == 0 then 9 else 5) * ringWidth / 150
		local mote = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), BorderSizePixel = 0, BackgroundColor3 = if theme then theme.color else UIKit.White,
			Size = if theme and theme.kind == "leaf" then UDim2.fromOffset(size * 1.1, size * 2.2) else UDim2.fromOffset(size, size) }, parent)
		UIKit.corner(mote, if theme and theme.kind == "ember" then 2 else 99)
		make("UIStroke", { Color = if theme then theme.color:Lerp(Color3.new(), 0.35) else glow, Thickness = 2 }, mote)
		motes[i] = { frame = mote, x = math.random(), speed = 0.18 + math.random() * 0.3, phase = math.random() }
	end
	local spinMotes = theme ~= nil -- feuilles qui se balancent, braises qui tournoient
	Tween.every(disc, function(t)
		local pulse = 0.5 + 0.5 * math.sin(t * 3.5)
		local function fade(base: number)
			return 1 - lit * (1 - base)
		end
		ringStroke.Transparency = fade(0.1 * pulse)
		innerStroke.Transparency = fade(0.4)
		halo.ImageTransparency = fade(0.15 + 0.25 * pulse)
		beam.ImageTransparency = fade(0.1 + 0.2 * pulse)
		local height = parent.AbsoluteSize.Y / UIKit.scale
		for _, m in motes do
			local k = (t * m.speed + m.phase) % 1
			m.frame.Position = UDim2.new(0.5, (m.x - 0.5) * ringWidth * 0.9 + math.sin(t * 2 + m.phase * 6) * 6, 1, -baseY - k * height * 0.85)
			m.frame.BackgroundTransparency = fade(k * k)
			m.frame.UIStroke.Transparency = fade(0.3 + 0.7 * k)
			if spinMotes then
				m.frame.Rotation = math.sin(t * 2.5 + m.phase * 6) * 50 + m.phase * 90
			end
		end
	end)
	local vp = Preview.rod(parent, rod.id, true, { Size = UDim2.new(1, 0, 1, -ringWidth * 0.1) })
	-- canne sombre (Lave) : éclairée fort dans sa propre couleur, sinon simple silhouette noire sur le fond
	local c = rod.color
	if 0.3 * c.R + 0.59 * c.G + 0.11 * c.B < 0.3 then
		vp.Ambient = Color3.fromRGB(230, 230, 240)
		vp.LightColor = glow:Lerp(Color3.new(1, 1, 1), 0.4)
		vp.LightDirection = Vector3.new(0.3, -0.6, -1)
	end
	return {
		vp = vp,
		setLit = function(value: number)
			lit = value
		end,
	}
end

return Preview
