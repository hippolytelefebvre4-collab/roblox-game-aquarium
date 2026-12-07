-- Bouton « Ma maison » : téléportation à sa parcelle (le serveur déplace le personnage).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)
local Hud = require(script.Parent.Hud)
local UI = require(script.Parent.UI)

Hud.addButton("🏠 Maison", 1, function()
	UI.feedback(Net.request("GoHome"))
end, "home")

return {}
