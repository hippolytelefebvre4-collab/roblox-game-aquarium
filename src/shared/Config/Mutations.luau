-- Mutations (section 4.5) et poids (section 4.6), tirés à l'éclosion. Une seule mutation par poisson.
--   chance     : probabilité de base
--   multiplier : multiplie le revenu ET la valeur de revente
--   night      : seulement si l'éclosion a lieu la nuit
--   rainbowBonus : chance multipliée pendant un arc-en-ciel

local Mutations = {}

Mutations.List = {
	{ id = "Giant", name = "Géant", chance = 0.05, multiplier = 1.5, size = 1.6, color = Color3.fromRGB(255, 180, 120) },
	{ id = "Golden", name = "Doré", chance = 0.02, multiplier = 3, color = Color3.fromRGB(255, 205, 60) },
	{ id = "Neon", name = "Néon", chance = 0.01, multiplier = 4, color = Color3.fromRGB(80, 255, 200) },
	{ id = "Crystal", name = "Cristal", chance = 0.005, multiplier = 6, color = Color3.fromRGB(200, 240, 255) },
	{ id = "Shadow", name = "Ombre", chance = 0.003, multiplier = 8, night = true, color = Color3.fromRGB(150, 90, 220) },
	{ id = "Rainbow", name = "Arc-en-ciel", chance = 0.001, multiplier = 15, rainbowBonus = 20, color = Color3.fromRGB(255, 120, 200) },
}

Mutations.ById = {}
for order, mutation in Mutations.List do
	mutation.order = order
	Mutations.ById[mutation.id] = mutation
end

-- Poids : facteur tiré entre ces deux valeurs (×1 = poids moyen). Il multiplie la valeur de revente.
Mutations.Weight = { 0.8, 1.4 }

-- Bonus de chance (boost de la roue, plus tard groupe et game pass) : multiplie les chances de mutation.
Mutations.LuckBoost = 2

return Mutations
