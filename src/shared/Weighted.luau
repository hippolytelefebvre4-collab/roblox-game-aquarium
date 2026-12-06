-- Tirage pondéré. Le Random est fourni par le serveur (jamais de tirage côté client).

local Weighted = {}

-- weights = { [id] = poids }. Renvoie un id, avec une probabilité proportionnelle à son poids.
function Weighted.pick(weights: { [string]: number }, rng: Random): string
	local keys, total = {}, 0
	for key, weight in weights do
		if weight > 0 then
			table.insert(keys, key)
			total += weight
		end
	end
	assert(total > 0, "table de probabilités vide")
	table.sort(keys) -- ordre fixe : même nombre tiré = même résultat
	local roll = rng:NextNumber() * total
	for _, key in keys do
		roll -= weights[key]
		if roll < 0 then
			return key
		end
	end
	return keys[#keys]
end

-- Probabilité (0 à 1) de chaque id, pour l'affichage.
function Weighted.chances(weights: { [string]: number }): { [string]: number }
	local total = 0
	for _, weight in weights do
		total += weight
	end
	local chances = {}
	for key, weight in weights do
		chances[key] = weight / total
	end
	return chances
end

return Weighted
