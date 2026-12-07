-- Relais des actions du joueur (éclore, pêcher, vendre...) vers les quêtes, succès et XP.
-- Les services signalent ici ; QuestService et LevelService écoutent. Aucune dépendance : pas de boucle de require.

local ProgressService = {}

local listeners = {} -- function(player, stat, amount, extra)

function ProgressService.add(player: Player, stat: string, amount: number?, extra: any?)
	for _, listener in listeners do
		task.spawn(listener, player, stat, amount or 1, extra)
	end
end

function ProgressService.listen(listener)
	table.insert(listeners, listener)
end

return ProgressService
