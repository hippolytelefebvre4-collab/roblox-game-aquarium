-- Réglages de test. Actifs seulement dans Roblox Studio, jamais sur les vrais serveurs.

return {
	-- Rareté imposée à CHAQUE poisson pêché ("Common", "Uncommon", "Rare", "Epic", "Legendary", "Mythic") ; nil = tirage normal.
	-- Pour un seul poisson : en jeu, Maj + 1 à 6 (1 = Commun … 6 = Mythique) force la rareté du prochain lancer.
	ForceRarity = nil,
	-- Touche au bout d'une seconde au lieu de 3 à 8 s.
	FastBite = false,
	-- Pièces ajoutées à l'arrivée (pour tester boutique et aquarium).
	StartCoins = 0,
}
