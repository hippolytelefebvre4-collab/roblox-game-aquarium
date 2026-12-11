-- Dernier état du joueur reçu du serveur. Le client ne modifie jamais ces données lui-même.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)

local State = {
	data = nil,
	offset = 0, -- écart entre l'heure serveur et l'heure locale
	changed = Instance.new("BindableEvent"),
}

Net.on("Sync", function(data, meta)
	State.data = data
	State.offset = meta.serverTime - os.time()
	State.changed:Fire()
end)

-- Revenu passif : seulement les pièces (le profil complet n'est renvoyé que quand autre chose change)
Net.on("Coins", function(coins, totalEarned)
	if State.data then
		State.data.Coins = coins
		State.data.TotalEarned = totalEarned
		State.changed:Fire()
	end
end)

-- Heure serveur (en secondes) pour les comptes à rebours.
function State.now(): number
	return os.time() + State.offset
end

-- Appelle fn tout de suite si les données sont là, puis à chaque changement.
function State.watch(fn)
	if State.data then
		task.spawn(fn)
	end
	return State.changed.Event:Connect(fn)
end

return State
