-- Point d'entrée serveur.

local Game = require(script.Game)

if game:GetService("RunService"):IsStudio() then
	require(script.SelfCheck)()
end

Game.start()
