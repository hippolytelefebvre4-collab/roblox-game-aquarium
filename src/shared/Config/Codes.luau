-- Codes de la bouteille à la mer (section 5.11). Clé = code en MAJUSCULES.
--   expires = horodatage UTC de fin (nil = sans fin)
-- Exemple de date : os.time({ year = 2027, month = 1, day = 31, hour = 23 })

return {
	BIENVENUE = { rewards = { { kind = "Coins", amount = 500 }, { kind = "Egg", id = "ReefEgg" } } },
	PORTCORAIL = { rewards = { { kind = "Pearls", amount = 15 } } },
	MILLEJAIME = { rewards = { { kind = "Egg", id = "OpenSeaEgg" }, { kind = "Spins", amount = 2 } }, expires = 1830297600 },
}
