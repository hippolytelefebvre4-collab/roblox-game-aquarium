-- Positions calculées à partir de GameConfig.Map. Partagé : le serveur construit la carte, le client sait où sont
-- les socles, le ponton et les bassins sans attendre la réplication.

local GameConfig = require(script.Parent.GameConfig)

local Map = GameConfig.Map
local Layout = {}

-- Socle n° i (1 à 7) de la boutique de cannes, tourné vers l'accueil. Arc de 140° au nord du centre de la boutique.
function Layout.pedestal(i: number): CFrame
	local n = #GameConfig.Rods
	local a = math.rad(-70 + 140 * (i - 1) / math.max(n - 1, 1))
	local center = Map.ShopCenter
	local p = center + Vector3.new(math.sin(a) * Map.ShopRadius, 0, -math.cos(a) * Map.ShopRadius)
	return CFrame.lookAt(p, Vector3.new(center.X, p.Y, center.Z + 30))
end

-- Repère du ponton : origine au début (rivage), -Z local = vers le lac.
function Layout.dock(): CFrame
	return CFrame.lookAt(Map.DockStart, Vector3.new(Map.LakeCenter.X, Map.DockStart.Y, Map.LakeCenter.Z))
end

-- Bout du ponton (là où l'on pêche).
function Layout.dockEnd(): Vector3
	return (Layout.dock() * CFrame.new(0, 0, -Map.DockLength)).Position
end

-- Parcelle i : centre au sol, l'avant (-Z local) regarde l'allée centrale.
function Layout.plot(i: number): CFrame
	local col = (i - 1) % 4
	local row = (i - 1) // 4 -- 0 = côté nord, 1 = côté sud
	local x = Map.PlotOrigin.X + col * Map.PlotSpacing
	local z = Map.PlotOrigin.Z + (if row == 0 then -Map.PlotRowOffset else Map.PlotRowOffset)
	local p = Vector3.new(x, Map.GroundY, z)
	return CFrame.lookAt(p, Vector3.new(x, Map.GroundY, Map.PlotOrigin.Z))
end

-- Centre de l'eau du bassin de la parcelle i pour un niveau d'aquarium (le bassin grandit vers le haut).
Layout.StandHeight = 3
function Layout.tank(i: number, level: number): CFrame
	local size = (GameConfig.Aquarium.Levels[level] or GameConfig.Aquarium.Levels[1]).tank
	return Layout.plot(i) * CFrame.new(0, Layout.StandHeight + size.Y / 2, 6)
end

-- Devant le bassin, tourné vers lui (retour à l'aquarium).
function Layout.plotEntrance(i: number): CFrame
	return Layout.plot(i) * CFrame.new(0, 3, -16) * CFrame.Angles(0, math.pi, 0)
end

return Layout
