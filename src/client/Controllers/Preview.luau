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

-- Poisson de profil. spin : tourne lentement et ondule.
function Preview.fish(parent: Instance, speciesId: string, spin: boolean?, props)
	local species = GameConfig.FishById[speciesId]
	local vp, camera = viewport(parent, props)
	local rig = FishModel.build(species, 4)
	rig.model.Parent = vp
	local dist = 4 / math.tan(math.rad(15)) * 0.62
	camera.CFrame = CFrame.lookAt(Vector3.new(dist, 0.6, 0), Vector3.zero)
	local angle = 0 -- de profil (le poisson est le long de Z, la caméra sur X)
	FishModel.pose(rig, CFrame.Angles(0, angle, 0), 0)
	if spin then
		Tween.every(vp, function(t)
			FishModel.pose(rig, CFrame.Angles(0, angle + t * 0.8, math.sin(t * 1.5) * 0.1), t, 0.8)
		end)
	end
	return vp, rig
end

-- Canne debout, qui tourne (360° en 6 s) si spin est vrai.
function Preview.rod(parent: Instance, rodId: string, spin: boolean?, props)
	local vp, camera = viewport(parent, props)
	local model = RodModel.build(rodId)
	model.Parent = vp
	local center = Vector3.new(0, RodModel.Length / 2, 0)
	camera.FieldOfView = 34
	camera.CFrame = CFrame.lookAt(center + Vector3.new(0, 0.8, 15), center)
	if spin then
		Tween.every(vp, function(t)
			model:PivotTo(CFrame.new(0, math.sin(t * math.pi) * 0.15, 0) * CFrame.Angles(0, t * math.pi * 2 / 6, math.rad(-8)))
		end)
	else
		model:PivotTo(CFrame.Angles(0, math.rad(30), math.rad(-8)))
	end
	return vp, model
end

return Preview
