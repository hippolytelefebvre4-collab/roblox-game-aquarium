-- L'aquarium du joueur (section 6.1) et sa parcelle (section 3.2 B).

return {
	PlotCount = 8, -- une parcelle par joueur : régler aussi 8 joueurs max dans Game Settings
	PlotSize = 60, -- côté de la parcelle, en studs
	TankSize = Vector3.new(28, 11, 12), -- bassin principal (largeur, hauteur, profondeur)

	StartIncubators = 3,
	MaxIncubators = 15, -- 12 par amélioration + 3 avec le pass Couveuses VIP
	StartFishSlots = 10, -- poissons dans l'aquarium
	InventorySlots = 50, -- poissons rangés (ne grandissent pas, ne produisent pas)
	EggSlots = 50, -- œufs en attente

	InteractDistance = 20, -- distance max pour poser un œuf ou collecter le coffre
}
