-- Compte à rebours de la prochaine marée basse dans le HUD (l'heure vient du serveur).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local TidePools = require(ReplicatedStorage.Shared.Config.TidePools)
local Format = require(ReplicatedStorage.Shared.Format)
local Hud = require(script.Parent.Hud)
local State = require(script.Parent.State)

local label = Hud.addInfo("🔔 Marée basse …", 2)

task.spawn(function()
	while true do
		local next_ = ReplicatedStorage:GetAttribute("NextLowTide")
		if next_ then
			local left = next_ - State.now()
			label.Text = if left <= 0 and left > -TidePools.LowTideDuration then "🔔 Marée basse !"
				else "🔔 Marée basse " .. Format.clock(left)
		end
		task.wait(1)
	end
end)

return {}
