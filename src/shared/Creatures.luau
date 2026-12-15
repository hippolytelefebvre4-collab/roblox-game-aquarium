-- Créatures 3D animées (maillage texturé + squelette de Bones), utilisées par FishModel à la place du rig en pièces.
-- Le serveur charge les modèles au démarrage (AquariumService) dans ReplicatedStorage.Creatures, un Model par espèce.
-- Espèce absente de ce dossier (chargement échoué) : build rend nil et FishModel garde ses pièces.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Creatures = {}

Creatures.FOLDER = "Creatures"
-- Espèce de GameConfig.Fish -> modèle d'AssetIds.Models
Creatures.MODELS = {
	Clownfish = "PoissonClown",
	BlueTang = "ChirurgienBleu",
	Lanternfish = "LanterneAbyssale",
	CoralTurtle = "TortueVerte",
	CelestialManta = "RaieCristal",
	BabyKraken = "PoulpeVolcanique",
	RubyJelly = "MeduseAurore",
	LeafySeadragon = "DragonRecifs",
}

local PERIOD = 2 -- secondes par boucle de nage
local TAU = 2 * math.pi
-- Dans les modèles la tête est vers -X et le haut vers +Y : on tourne pour avoir le nez vers -Z (convention de FishModel).
local TO_FISH = CFrame.fromMatrix(Vector3.zero, Vector3.new(0, 0, 1), Vector3.new(0, 1, 0))

---------------------------------------------------------------- Animations

-- Axes de Blender (X = avant, Y = gauche, Z = haut) écrits dans le repère du maillage : (x, y, z) -> (-x, z, y).
local X, Y, Z = Vector3.new(-1, 0, 0), Vector3.new(0, 0, 1), Vector3.new(0, 1, 0)

-- amp · sin(TAU · freq · ph + phase) autour (rot, radians) ou le long (move, studs à l'échelle 1) de axis
local function wave(axis: Vector3, amp: number, phase: number?, freq: number?)
	return { axis = axis, amp = amp, phase = phase or 0, freq = freq or 1 }
end

local function fish()
	return {
		Tete = { rot = { wave(Z, -0.049) } },
		Corps1 = { rot = { wave(Z, 0.07, -TAU * 0.12) } },
		Corps2 = { rot = { wave(Z, 0.126, -TAU * 0.24) } },
		Queue1 = { rot = { wave(Z, 0.21, -TAU * 0.36) } },
		Queue2 = { rot = { wave(Z, 0.336, -TAU * 0.48) } },
	}
end

-- [modèle][os] = { rot = rotations composées dans l'ordre, move = décalages }
local ANIMS = {
	PoissonClown = fish(),
	ChirurgienBleu = fish(),
	LanterneAbyssale = fish(),
	TortueVerte = {
		Tete = { rot = { wave(Y, 0.07, 0.6) } },
		Corps = { rot = { wave(X, 0.04) }, move = { wave(Z, 0.04, -0.8) } },
	},
	RaieCristal = {
		Queue1 = { rot = { wave(Z, 0.10, -1.2) } },
		Queue2 = { rot = { wave(Z, 0.16, -2) } },
		Corps = { move = { wave(Z, -0.05) } },
	},
	PoulpeVolcanique = {
		Corps = { rot = { wave(Y, 0.04, 0.5) }, move = { wave(Z, 0.08) } },
	},
	MeduseAurore = {
		Cloche = { move = { wave(Z, 0.10, -TAU * 0.15) } },
	},
	DragonRecifs = {
		Tete = { rot = { wave(Y, -0.05) } },
		Nageoire = { rot = { wave(Y, 0.22, -TAU * 1.2) } },
	},
}
ANIMS.LanterneAbyssale.Antenne = { rot = { wave(Y, 0.12, 0, 2), wave(Z, 0.10) } }
for side, sg in { G = 1, D = -1 } do
	-- phase TAU/4 : cosinus
	ANIMS.TortueVerte["NageoireAv_" .. side] = { rot = { wave(Z, sg * 0.30, TAU / 4), wave(X, sg * 0.50) } }
	ANIMS.TortueVerte["NageoireAr_" .. side] = { rot = { wave(Z, sg * 0.25, 1.2) } }
	ANIMS.RaieCristal["AileInt_" .. side] = { rot = { wave(X, sg * 0.30) } }
	ANIMS.RaieCristal["AileExt_" .. side] = { rot = { wave(X, sg * 0.35, -0.9) } }
end
for k = 0, 7 do
	local a = TAU * k / 8 + math.pi / 8
	for j, amp in { 0.18, 0.22, 0.30 } do
		ANIMS.PoulpeVolcanique[`Tent{k}_{j}`] = { rot = { wave(X * -math.sin(a) + Y * math.cos(a), -amp, -0.6 * j + 0.35 * k) } }
	end
end
for j = 1, 3 do
	local lag = -TAU * 0.18 * j
	ANIMS.MeduseAurore["Tent" .. j] = { rot = { wave(X, 0.07, lag), wave(Y, 0.05, lag + 1.3) } }
end
for i, amp in { 0.03, 0.04, 0.05, 0.06, 0.07, 0.08, 0.10, 0.12, 0.14 } do
	ANIMS.DragonRecifs["Dos" .. i] = { rot = { wave(Y, amp, -TAU * 0.12 * (i - 1)) } }
end
ANIMS.DragonRecifs.Dos1.move = { wave(X, 0.04), wave(Z, 0.05, 0.7) }

---------------------------------------------------------------- API

-- Rig au format de FishModel (parts[1] = corps), plus bones ; length = plus grande dimension du modèle. nil si l'espèce n'a pas de modèle.
function Creatures.build(speciesId: string, length: number)
	local folder = ReplicatedStorage:FindFirstChild(Creatures.FOLDER)
	local source = folder and folder:FindFirstChild(speciesId)
	if not source then
		return nil
	end
	local model = source:Clone()
	local _, size = model:GetBoundingBox()
	model:ScaleTo(model:GetScale() * length / math.max(size.X, size.Y, size.Z))
	local scale = model:GetScale()
	local toCenter = CFrame.new(-model:GetBoundingBox().Position)

	local body = model.PrimaryPart
	local rig = { model = model, parts = { body }, rest = {}, amps = {}, skin = {}, fins = {}, length = length, bones = {}, offset = math.random() }
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") and d ~= body then
			table.insert(rig.parts, d)
		end
	end
	for i, p in rig.parts do
		rig.rest[i] = TO_FISH * toCenter * p.CFrame
		rig.amps[i] = 0
		if p:IsA("MeshPart") then
			table.insert(rig.skin, p)
		end
	end
	body.PivotOffset = rig.rest[1]:Inverse() -- pivot du modèle = repère du poisson (cadrage des aperçus)

	local function toBone(bone: Bone, waves, k: number)
		local list = {}
		for i, w in waves or {} do
			-- les pièces sources ne sont pas tournées : repère du maillage = repère du monde à cet instant
			list[i] = wave(bone.WorldCFrame:VectorToObjectSpace(w.axis), w.amp * k, w.phase, w.freq)
		end
		return list
	end
	for name, anim in ANIMS[Creatures.MODELS[speciesId]] do
		local bone = model:FindFirstChild(name, true)
		if bone then
			table.insert(rig.bones, { bone = bone, rot = toBone(bone, anim.rot, 1), move = toBone(bone, anim.move, scale) })
		end
	end
	return rig
end

-- Pose le squelette à l'instant t (secondes).
function Creatures.swim(rig, t: number)
	local ph = TAU * (t / PERIOD + rig.offset)
	for _, b in rig.bones do
		local cf = CFrame.identity
		for _, w in b.move do
			cf += w.axis * (w.amp * math.sin(w.freq * ph + w.phase))
		end
		for _, w in b.rot do
			cf *= CFrame.fromAxisAngle(w.axis, w.amp * math.sin(w.freq * ph + w.phase))
		end
		b.bone.Transform = cf
	end
end

return Creatures
