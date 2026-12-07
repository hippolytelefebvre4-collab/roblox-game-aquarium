-- Reproduction (section 5.8) : deux adultes de la même espèce → un œuf de cette espèce après un délai.

return {
	-- Délai avant l'œuf, selon la rareté de l'espèce (secondes).
	Seconds = { Common = 300, Uncommon = 600, Rare = 1200, Epic = 2400, Legendary = 4800, Mythic = 9600, Secret = 19200 },
	TiredSeconds = 3600, -- les parents restent dans l'aquarium mais ne peuvent plus se reproduire pendant 1 h
	-- Chance que le bébé hérite de la mutation : les deux parents l'ont / un seul l'a.
	BothParentsChance = 0.2,
	OneParentChance = 0.07,
	-- Croisements secrets (non affichés en jeu) : deux espèces précises → chance d'une espèce secrète,
	-- sinon l'œuf est de l'espèce d'un des deux parents.
	Secrets = {
		{ a = "CelestialManta", b = "AbyssSiren", result = "EternalRainbow", chance = 0.1 },
	},
}
