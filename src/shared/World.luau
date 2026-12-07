-- Heure du jeu, calculée depuis l'heure serveur : identique sur tous les serveurs et chez tous les joueurs.

local WorldConfig = require(script.Parent.Config.World)

local World = {}

local DAY = WorldConfig.CycleSeconds - WorldConfig.NightSeconds

function World.isNight(t: number): boolean
	return t % WorldConfig.CycleSeconds >= DAY
end

-- Heure de Lighting.ClockTime : 6 h → 18 h pendant le jour, 18 h → 6 h pendant la nuit.
function World.clockTime(t: number): number
	local phase = t % WorldConfig.CycleSeconds
	if phase < DAY then
		return 6 + 12 * phase / DAY
	end
	return (18 + 12 * (phase - DAY) / WorldConfig.NightSeconds) % 24
end

-- Secondes avant le prochain changement jour/nuit.
function World.untilSwitch(t: number): number
	local phase = t % WorldConfig.CycleSeconds
	return if phase < DAY then DAY - phase else WorldConfig.CycleSeconds - phase
end

-- Météo publiée par le serveur dans les attributs de ReplicatedStorage.
function World.weather(): string
	return game:GetService("ReplicatedStorage"):GetAttribute("Weather") or "Clear"
end

return World
