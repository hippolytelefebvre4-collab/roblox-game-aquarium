-- Vérifications lancées en Studio au démarrage : cohérence de Config, croissance, verrou de sauvegarde.
-- Une erreur ici apparaît en rouge dans Output et signale un réglage cassé avant de jouer.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Growth = require(ReplicatedStorage.Shared.Growth)
local PlayerData = require(script.Parent.PlayerData)

return function()
	-- Config : chaque espèce est complète et rentable
	assert(#Config.Species == 5, "5 espèces prévues")
	for _, s in Config.Species do
		assert(Config.SpeciesById[s.id] == s, "id d'espèce en double : " .. s.id)
		assert(Config.RaritiesById[s.rarity], s.id .. " : rareté inconnue")
		assert(s.growSeconds > 0 and s.eggPrice > 0, s.id .. " : temps et prix > 0")
		assert(s.sellPrice > s.eggPrice, s.id .. " : la revente doit rapporter plus que l'œuf")
	end
	assert(Config.Stages[1].from == 0 and Config.Stages[#Config.Stages].from == 1, "stades de 0 à 1")
	for i = 2, #Config.Stages do
		assert(Config.Stages[i].from > Config.Stages[i - 1].from, "stades dans l'ordre")
	end

	-- Croissance : poisson rouge (60 s) né à t = 1000
	local fish = { species = "goldfish", bornAt = 1000 }
	assert(Growth.stage(fish, 1000).id == "egg", "œuf à la naissance")
	assert(Growth.stage(fish, 1006).id == "baby", "bébé à 10 %")
	assert(Growth.stage(fish, 1030).id == "young", "jeune à 50 %")
	assert(Growth.stage(fish, 1060).id == "adult", "adulte à 100 %")
	assert(Growth.stage(fish, 999999).id == "adult", "toujours adulte après une longue absence")
	assert(not Growth.isAdult(fish, 1059) and Growth.isAdult(fish, 1060), "adulte pile à 60 s")
	assert(Growth.remaining(fish, 1030) == 30 and Growth.remaining(fish, 2000) == 0, "temps restant")
	assert(Growth.nextStageAt(fish, 1000) == 1006, "prochain stade : bébé")
	assert(Growth.nextStageAt(fish, 1030) == 1060, "prochain stade : adulte")
	assert(Growth.nextStageAt(fish, 1060) == nil, "plus rien après adulte")

	-- Verrou de session
	assert(not PlayerData.lockedByOther(nil, 100, "a"), "pas de verrou")
	assert(not PlayerData.lockedByOther({ jobId = "a", time = 90 }, 100, "a"), "mon propre verrou")
	assert(PlayerData.lockedByOther({ jobId = "b", time = 90 }, 100, "a"), "verrou d'un autre serveur")
	assert(not PlayerData.lockedByOther({ jobId = "b", time = 0 }, 1000, "a"), "verrou périmé")

	print("[SelfCheck] OK")
end
