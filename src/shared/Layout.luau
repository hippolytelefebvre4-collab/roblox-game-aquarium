-- Positions calculées à partir de GameConfig.Map. Partagé : le serveur construit la carte, le client sait où sont
-- les socles, le ponton, les bassins et les portails sans attendre la réplication.

local GameConfig = require(script.Parent.GameConfig)

local Map = GameConfig.Map
local Layout = {}

local function flat(v: Vector3, y: number): Vector3
	return Vector3.new(v.X, y, v.Z)
end

-- Socle n° i (1 à 7) de la boutique de cannes : arc de 140° du côté opposé à la place, tourné vers la place.
function Layout.pedestal(i: number): CFrame
	local n = #GameConfig.Rods
	local center = Map.ShopCenter
	local out = flat(center - Map.HubCenter, 0).Unit -- de la place vers la boutique
	local a = math.rad(-70 + 140 * (i - 1) / math.max(n - 1, 1))
	local dir = CFrame.Angles(0, a, 0):VectorToWorldSpace(out)
	local p = center + dir * Map.ShopRadius
	return CFrame.lookAt(p, flat(center - out * 30, p.Y))
end

-- Repère du ponton : origine au début (rivage), -Z local = vers le lac.
function Layout.dock(): CFrame
	return CFrame.lookAt(Map.DockStart, Vector3.new(Map.LakeCenter.X, Map.DockStart.Y, Map.LakeCenter.Z))
end

-- Bout du ponton (là où l'on pêche).
function Layout.dockEnd(): Vector3
	return (Layout.dock() * CFrame.new(0, 0, -Map.DockLength)).Position
end

-- Le joueur est-il sur le ponton, assez loin du rivage pour pêcher ? (8 joueurs s'y répartissent sur les deux bords)
-- Au bord du lac de magma du volcan (ou sur son pont), comme au bout du ponton (les plans de la révélation filment depuis la lave).
function Layout.onLava(position: Vector3): boolean
	local pool = Map.LavaPool
	local flat = Vector3.new(position.X - pool.Center.X, 0, position.Z - pool.Center.Z).Magnitude
	return flat <= pool.Radius + 5 and math.abs(position.Y - pool.Center.Y) <= 8
end

-- Point à la surface (ou juste au-dessus) de la lave : sert aux effets (gerbe et son de lave au lieu d'eau).
function Layout.inLava(position: Vector3): boolean
	local pool = Map.LavaPool
	local flat = Vector3.new(position.X - pool.Center.X, 0, position.Z - pool.Center.Z).Magnitude
	return flat <= pool.Radius + 1 and math.abs(position.Y - Map.WaterY) <= 4
end

function Layout.onDock(position: Vector3): boolean
	local p = Layout.dock():PointToObjectSpace(position)
	return math.abs(p.X) <= Map.DockWidth / 2 + 4 and p.Z <= -10 and p.Z >= -Map.DockLength - 8 and math.abs(p.Y) <= 8
end

-- Parcelle i : centre au sol sur l'anneau du village, l'avant (-Z local) regarde la place.
function Layout.plot(i: number): CFrame
	local a = math.rad(Map.PlotAngles[i])
	local p = Map.HubCenter + Vector3.new(math.sin(a) * Map.RingRadius, 0, -math.cos(a) * Map.RingRadius)
	return CFrame.lookAt(flat(p, Map.GroundY), flat(Map.HubCenter, Map.GroundY))
end

-- Centre de l'eau du bassin de la parcelle i pour un niveau d'aquarium (le bassin grandit vers le haut).
Layout.StandHeight = 3
function Layout.tank(i: number, level: number): CFrame
	local size = (GameConfig.Aquarium.Levels[level] or GameConfig.Aquarium.Levels[1]).tank
	return Layout.plot(i) * CFrame.new(0, Layout.StandHeight + size.Y / 2, 4)
end

-- Devant le bassin, tourné vers lui (retour à l'aquarium).
function Layout.plotEntrance(i: number): CFrame
	return Layout.plot(i) * CFrame.new(0, 3, -16) * CFrame.Angles(0, math.pi, 0)
end

-- Portails (id = nom du modèle sous Map.Portals) : "Hub" (village -> lac), "Lake" (lac -> village),
-- "HubVolcano" (village -> volcan, Canne de Lave requise) et "Volcano" (volcan -> village).
-- Link : portail d'arrivée (on ressort devant lui) ; Zone : zone où il se trouve.
Layout.Portals = {
	Hub = { link = "Lake", zone = "Hub", dest = "Lake" },
	Lake = { link = "Hub", zone = "Lake", dest = "Hub" },
	HubVolcano = { link = "Volcano", zone = "Hub", dest = "Volcano", rod = Map.LavaPool.Rod },
	Volcano = { link = "HubVolcano", zone = "Volcano", dest = "Hub" },
}

-- Portail : centre de la base au sol, -Z local = côté d'où l'on arrive (tourné vers ce qu'il dessert).
function Layout.portal(id: string): CFrame
	if id == "Hub" then
		return CFrame.lookAt(Map.HubPortal, flat(Map.HubCenter, Map.HubPortal.Y))
	elseif id == "HubVolcano" then
		return CFrame.lookAt(Map.HubVolcanoPortal, flat(Map.HubCenter, Map.HubVolcanoPortal.Y))
	elseif id == "Volcano" then
		return CFrame.lookAt(Map.VolcanoPortal, flat(Map.VolcanoCenter, Map.VolcanoPortal.Y))
	end
	return CFrame.lookAt(Map.LakePortal, flat(Map.DockStart, Map.LakePortal.Y))
end

-- Centre de l'anneau du portail (là où tourne le vortex).
function Layout.portalCenter(id: string): CFrame
	return Layout.portal(id) * CFrame.new(0, Map.PortalRadius + 2, 0)
end

-- Point d'arrivée devant un portail, dos à lui.
function Layout.arrival(id: string): CFrame
	return Layout.portal(id) * CFrame.new(0, 3, -12)
end

-- Zone où se trouve une position : "Hub", "Lake" ou "Volcano".
function Layout.zoneAt(position: Vector3): string
	if (flat(position, 0) - flat(Map.VolcanoCenter, 0)).Magnitude < Map.VolcanoRadius + 60 then
		return "Volcano"
	end
	return if (flat(position, 0) - flat(Map.HubCenter, 0)).Magnitude < Map.HubRadius + 60 then "Hub" else "Lake"
end

return Layout
