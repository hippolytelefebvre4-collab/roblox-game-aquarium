-- Point d'entrée serveur.

local Game = require(script.Game)
local Tanks = require(script.Tanks)

if game:GetService("RunService"):IsStudio() then
	require(script.SelfCheck)()
end

Tanks.init()
Game.start()
