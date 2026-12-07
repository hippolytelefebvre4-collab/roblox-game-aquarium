-- Social (section 8) : visites, « J'aime », échanges, annonces, compagnon, titres, classements.

local function c(r, g, b)
	return Color3.fromRGB(r, g, b)
end

return {
	VisitBonus = 100, -- pièces pour le visiteur, une fois par aquarium et par jour

	Trade = {
		Level = 5, -- niveau minimum (anti-comptes jetables)
		MaxItems = 8, -- poissons + œufs déposés par joueur
		ConfirmDelay = 5, -- secondes entre « Prêt » des deux joueurs et « Confirmer »
		InviteSeconds = 30,
		Radius = 40, -- distance max au Quai des Échanges
	},

	-- Annonces : serveur pour ces raretés ou mutations, tous les serveurs (MessagingService) pour les plus rares.
	AnnounceRarities = { "Legendary", "Mythic", "Secret" },
	AnnounceMutations = { "Crystal", "Shadow", "Rainbow" },
	GlobalRarities = { "Mythic", "Secret" },

	PetMinRarity = "Rare", -- rareté minimum pour porter un poisson en compagnon
	NicknameMax = 20,

	-- Titre au-dessus de la tête : le plus haut niveau atteint (remplacé par le titre de renaissance).
	LevelTitles = {
		{ level = 1, title = "Moussaillon" },
		{ level = 10, title = "Aquariophile" },
		{ level = 25, title = "Gardien du Récif" },
		{ level = 50, title = "Maître des Marées" },
		{ level = 75, title = "Légende de Port Corail" },
	},
	RebirthTitle = "🌟 Renaissant",
	-- Couleur du nom selon le nombre de renaissances (la dernière reste au-delà).
	RebirthColors = { c(255, 255, 255), c(120, 230, 255), c(140, 255, 160), c(255, 210, 90), c(255, 130, 220), c(200, 150, 255) },

	LeaderboardSeconds = 300, -- mise à jour des classements globaux
	LeaderboardSize = 10,
}
