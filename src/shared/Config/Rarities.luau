-- Raretés, de la plus commune à la plus rare (section 4.1 du cahier).

local Rarities = {
	List = {
		{ id = "Common", name = "Commun", color = Color3.fromRGB(190, 190, 190) },
		{ id = "Uncommon", name = "Peu commun", color = Color3.fromRGB(90, 200, 110) },
		{ id = "Rare", name = "Rare", color = Color3.fromRGB(80, 150, 255) },
		{ id = "Epic", name = "Épique", color = Color3.fromRGB(170, 90, 255) },
		{ id = "Legendary", name = "Légendaire", color = Color3.fromRGB(255, 200, 60) },
		{ id = "Mythic", name = "Mythique", color = Color3.fromRGB(255, 80, 140) },
		{ id = "Secret", name = "Secret", color = Color3.fromRGB(255, 255, 255) }, -- arc-en-ciel animé côté client
	},
}

Rarities.ById = {}
for order, rarity in Rarities.List do
	rarity.order = order
	Rarities.ById[rarity.id] = rarity
end

return Rarities
