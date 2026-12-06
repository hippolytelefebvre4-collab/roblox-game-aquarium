-- Croissance des poissons, calculée à partir d'horodatages (os.time()).
-- Aucune boucle : le stade se déduit à tout moment de bornAt, même après des heures hors ligne.
-- Partagé : le serveur décide, le client affiche le compte à rebours avec la même formule.

local Config = require(script.Parent.Config)

local Growth = {}

-- fish = { species = "goldfish", bornAt = 1765000000 }

-- Part du temps de croissance écoulée, de 0 à 1.
function Growth.progress(fish, now: number): number
	local species = Config.SpeciesById[fish.species]
	return math.clamp((now - fish.bornAt) / species.growSeconds, 0, 1)
end

-- Stade actuel (entrée de Config.Stages).
function Growth.stage(fish, now: number)
	local progress = Growth.progress(fish, now)
	local current = Config.Stages[1]
	for _, stage in Config.Stages do
		if progress >= stage.from then
			current = stage
		end
	end
	return current
end

function Growth.isAdult(fish, now: number): boolean
	return Growth.progress(fish, now) >= 1
end

-- Secondes restantes avant l'âge adulte.
function Growth.remaining(fish, now: number): number
	local species = Config.SpeciesById[fish.species]
	return math.max(0, fish.bornAt + species.growSeconds - now)
end

-- Horodatage du prochain changement de stade, ou nil si adulte.
function Growth.nextStageAt(fish, now: number): number?
	local species = Config.SpeciesById[fish.species]
	local progress = Growth.progress(fish, now)
	for _, stage in Config.Stages do
		if stage.from > progress then
			return fish.bornAt + math.ceil(stage.from * species.growSeconds)
		end
	end
	return nil
end

return Growth
