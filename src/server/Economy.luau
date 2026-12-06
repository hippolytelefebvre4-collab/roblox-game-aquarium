-- Seul endroit où les pièces du joueur changent. Tout passe par ici, côté serveur.

local PlayerData = require(script.Parent.PlayerData)

local Economy = {}

function Economy.earn(player: Player, amount: number)
	local data = PlayerData.get(player)
	if not data or amount <= 0 then
		return
	end
	amount = math.floor(amount)
	data.coins += amount
	data.stats.earned += amount
	PlayerData.changed(player)
end

-- Faux (et rien ne change) si le joueur n'a pas assez de pièces.
function Economy.spend(player: Player, amount: number): boolean
	local data = PlayerData.get(player)
	if not data or amount < 0 or data.coins < amount then
		return false
	end
	data.coins -= amount
	PlayerData.changed(player)
	return true
end

return Economy
