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

-- Numéro du jour (UTC) : sert aux récompenses quotidiennes, à la roue, à l'œuf vedette.
function Util.day(t: number): number
	return t // 86400
end

-- Partie la plus proche parmi les enfants d'un dossier (nil si aucune n'est à moins de maxDistance).
function Util.nearestChild(container: Instance, position: Vector3, maxDistance: number): BasePart?
	local best, bestDistance = nil, maxDistance
	for _, child in container:GetChildren() do
		if child:IsA("BasePart") then
			local distance = (child.Position - position).Magnitude
			if distance <= bestDistance then
				best, bestDistance = child, distance
			end
		end
	end
	return best
end

return Util
