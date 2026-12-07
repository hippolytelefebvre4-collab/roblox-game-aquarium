-- Économie : monnaies de départ et revenu hors ligne (sections 7.1 à 7.3).

return {
	StartCoins = 150,
	OfflineIncomeRate = 0.5, -- part du revenu en ligne gagnée hors ligne
	-- Plafond du revenu hors ligne : Config/Upgrades.OfflineHours (8 h, améliorable à 12 h puis 24 h).

	-- Renaissance (section 7.5)
	RebirthCost = 10000000, -- pièces gagnées au total, ×(renaissances + 1)
	RebirthIncomeBonus = 0.25, -- +25 % de revenu par renaissance
}
