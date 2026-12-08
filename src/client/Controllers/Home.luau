-- Bouton « Ma maison » : téléportation à sa parcelle (le serveur déplace le personnage).
-- Et cadrage de départ au spawn : caméra presque à l'horizontale derrière le personnage, pour que l'arche
-- « PORT CORAIL » se découpe sous les monnaies et la barre d'XP au lieu de passer derrière elles.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)
local Hud = require(script.Parent.Hud)
local UI = require(script.Parent.UI)

Hud.addButton("🏠 Maison", 1, function()
	UI.feedback(Net.request("GoHome"))
end, "home")

local SPAWN_RADIUS = 12

local function frameSpawn(character: Model)
	local root = character:WaitForChild("HumanoidRootPart", 10) :: BasePart?
	local spawn = workspace:FindFirstChild("SpawnLocation", true) :: BasePart?
	if not root or not spawn then
		return
	end
	task.wait(0.2) -- le module caméra se place d'abord
	if (root.Position - spawn.Position).Magnitude > SPAWN_RADIUS then
		return -- apparu ailleurs (nouveau joueur envoyé devant son aquarium)
	end
	local look = spawn.CFrame.LookVector
	local eye = root.Position - look * 14 + Vector3.new(0, 2, 0)
	workspace.CurrentCamera.CFrame = CFrame.lookAt(eye, root.Position + look * 6 + Vector3.new(0, 2.5, 0))
end

local player = Players.LocalPlayer
player.CharacterAdded:Connect(frameSpawn)
if player.Character then
	task.spawn(frameSpawn, player.Character)
end

return {}
