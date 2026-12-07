-- Niveau de joueur (section 7.4) : XP gagnée en jouant ; les niveaux débloquent œufs, cannes et améliorations.

local Levels = {}

-- XP par action (Hatch dépend de la rareté de l'espèce obtenue).
Levels.XP = {
	Hatch = { Common = 10, Uncommon = 20, Rare = 50, Epic = 150, Legendary = 500, Mythic = 2000, Secret = 5000 },
	Fish = 5,
	Sell = 3,
	TidePick = 5,
	DiveChest = 10,
	Breed = 40,
	Quest = 30,
	Dive = 10,
}

-- XP pour passer du niveau n au niveau n+1.
function Levels.xpToNext(level: number): number
	return math.floor(100 * level ^ 1.5)
end

-- Cadeau de passage de niveau : des perles.
function Levels.reward(level: number)
	return { kind = "Pearls", amount = 2 + level }
end

Levels.Max = 100

return Levels
