-- Petites fonctions partagées.

local Util = {}

function Util.count(t): number
	local n = 0
	for _ in t do
		n += 1
	end
	return n
end

-- Vrai si le personnage du joueur est à moins de maxDistance studs de position.
function Util.near(player: Player, position: Vector3, maxDistance: number): boolean
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return root ~= nil and (root.Position - position).Magnitude <= maxDistance
end

return Util
