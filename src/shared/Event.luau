-- Événement « Pluie d'étoiles filantes » (GameConfig.Event) : actif Duration secondes toutes les Every secondes,
-- calé sur l'heure du serveur (workspace:GetServerTimeNow, la même côté client et côté serveur).

local RunService = game:GetService("RunService")

local GameConfig = require(script.Parent.GameConfig)

local E = GameConfig.Event
local Event = {}

function Event.now(): number
	return workspace:GetServerTimeNow()
end

local function forced(): boolean
	return RunService:IsStudio() and workspace:GetAttribute("DevEvent") == true
end

function Event.active(): boolean
	if forced() then
		return true
	end
	return Event.now() % E.Every < E.Duration
end

-- Secondes restantes de l'événement en cours (0 s'il n'y en a pas).
function Event.remaining(): number
	if forced() then
		return E.Duration
	elseif not Event.active() then
		return 0
	end
	return math.max(E.Duration - Event.now() % E.Every, 0)
end

-- Secondes avant le prochain début.
function Event.untilNext(): number
	return E.Every - Event.now() % E.Every
end

-- Canne avec la chance de l'événement (une copie stable par canne : Odds garde ses calculs en cache par canne).
local boosted = {}
function Event.rod(rod)
	if not Event.active() then
		return rod
	end
	boosted[rod] = boosted[rod] or setmetatable({ luck = rod.luck * E.Luck }, { __index = rod })
	return boosted[rod]
end

return Event
