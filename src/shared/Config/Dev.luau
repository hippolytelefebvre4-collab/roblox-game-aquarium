-- Réglages de test. Actifs seulement dans Roblox Studio, jamais sur les vrais serveurs.

return {
	-- Accélère croissance et incubation (10 = dix fois plus vite). 1 = temps réel.
	TimeScale = 1,
	-- Envoie chaque remote 30 fois d'un coup au démarrage et affiche le résultat dans Output.
	SpamTest = false,
	-- Rejoue deux fois un faux reçu Robux (+100 perles) à l'arrivée : vérifie qu'il n'est donné qu'une fois.
	ReceiptTest = false,
}
