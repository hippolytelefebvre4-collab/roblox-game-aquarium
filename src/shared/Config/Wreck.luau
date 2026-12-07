-- Plongées dans l'Épave du Nautilus Doré (section 5.5).

return {
	-- Niveaux de bouteille d'oxygène (Marina) : durée de plongée et prix.
	Oxygen = {
		{ seconds = 60, price = 0 },
		{ seconds = 90, price = 20000 },
		{ seconds = 120, price = 100000 },
		{ seconds = 180, price = 500000 },
		{ seconds = 240, price = 2000000 },
	},
	DockDistance = 30, -- distance max au Quai de Plongée pour plonger ou acheter
	WreckRadius = 120, -- au-delà (et hors de l'eau), la plongée s'arrête
	ChestDistance = 12,
	ChestCount = 8,
	ChestCooldown = 600, -- chaque joueur a ses propres coffres, qui reviennent après 10 min

	-- Coffre de cale : des pièces + un objet.
	ChestCoins = { 200, 1500 },
	ChestLoot = { Shells = 40, Pearls = 25, Egg = 35 },
	ChestShells = { 2, 6 },
	ChestPearls = { 2, 5 },
	ChestEggs = { WreckEgg = 60, OpenSeaEgg = 30, AbyssEgg = 10 },

	-- Salle du capitaine : une clé = un coffre garanti épique ou mieux.
	CaptainCoins = { 5000, 20000 },
	CaptainEggs = { WreckEgg = 55, AbyssEgg = 30, GoldenEgg = 10, LegendaryEgg = 5 },
}
