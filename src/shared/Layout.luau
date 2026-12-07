-- Positions calculées à partir de Config/Map. Partagé : le serveur construit la carte,
-- le client sait où sont les aquariums sans attendre que la carte lui soit envoyée (streaming).

local MapConfig = require(script.Parent.Config.Map)
local AquariumConfig = require(script.Parent.Config.Aquarium)

local Layout = {}

local CENTER = Vector3.new(0, MapConfig.GroundY, 0)

-- Point au sol à partir d'un angle (0 = nord = -Z) et d'une distance au centre.
function Layout.point(angle: number, radius: number): Vector3
	local a = math.rad(angle)
	return Vector3.new(radius * math.sin(a), MapConfig.GroundY, -radius * math.cos(a))
end

-- Repère au sol tourné vers le centre du lagon (l'avant, -Z local, regarde le lagon).
function Layout.facingCenter(angle: number, radius: number): CFrame
	local p = Layout.point(angle, radius)
	return CFrame.lookAt(p, CENTER)
end

function Layout.zone(name: string): CFrame
	local zone = MapConfig.Zones[name]
	return Layout.facingCenter(zone.angle, zone.radius)
end

-- Dessus du plancher des parcelles, au-dessus de la pelouse : tout ce qui est posé dans une parcelle part de là.
Layout.PlotFloor = 0.4

-- Repère du centre de la parcelle i, sur son plancher.
function Layout.plot(i: number): CFrame
	return Layout.facingCenter(MapConfig.PlotAngles[i], MapConfig.PlotRadius) * CFrame.new(0, Layout.PlotFloor, 0)
end

-- Repère du centre de l'eau du bassin principal de la parcelle i (au fond de la parcelle, vitre vers l'entrée).
function Layout.tank(i: number): CFrame
	local tank = AquariumConfig.TankSize
	return Layout.plot(i) * CFrame.new(0, 3 + tank.Y / 2, AquariumConfig.PlotSize / 2 - 16)
end

-- Couveuse n° slot de la parcelle i : deux rangées de 6 devant le bassin.
function Layout.incubator(plotIndex: number, slot: number): CFrame
	local col = (slot - 1) % 6
	local row = (slot - 1) // 6
	return Layout.plot(plotIndex) * CFrame.new((col - 2.5) * 7, 0, 2 - row * 7)
end

-- Coffre collecteur de la parcelle i, à droite de l'entrée.
function Layout.chest(i: number): CFrame
	return Layout.plot(i) * CFrame.new(17, 0, -14)
end

-- Emplacement de décoration n° slot (1 à 12) : 6 de chaque côté de la parcelle.
function Layout.decoration(plotIndex: number, slot: number): CFrame
	local side = if slot <= 6 then -1 else 1
	return Layout.plot(plotIndex) * CFrame.new(side * 24, 0, -20 + ((slot - 1) % 6) * 8)
end

return Layout
