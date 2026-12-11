-- Point d'entrée client : le client affiche et envoie des demandes, rien de plus.

local StarterGui = game:GetService("StarterGui")

-- Pas de barre d'outils Roblox : sa case « FishingRod » passait par-dessus l'interface. La canne se sort
-- avec le bouton LANCER (Fishing.castFromButton) ou à l'achat (RodShowcase). L'appel échoue tant que le CoreGui n'est pas prêt.
task.spawn(function()
	for _ = 1, 30 do
		if pcall(StarterGui.SetCoreGuiEnabled, StarterGui, Enum.CoreGuiType.Backpack, false) then
			return
		end
		task.wait(0.5)
	end
end)

local Controllers = script.Controllers

require(Controllers.State)
require(Controllers.Hud)
require(Controllers.Inventory)
require(Controllers.Collection)
require(Controllers.Shop)
require(Controllers.RodShowcase)
require(Controllers.Fishing)
require(Controllers.Fish)
require(Controllers.Ambience)
require(Controllers.EventFx)
require(Controllers.Portal)
require(Controllers.Volcano)
require(Controllers.Tutorial)
