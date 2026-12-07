-- Test anti-spam (Studio seulement, si Config.Dev.SpamTest = true) : envoie chaque demande 30 fois d'un coup
-- et compte combien ont atteint le serveur. Attendu : 1 par remote (les autres répondent « Doucement ! »).
-- Résultat dans la fenêtre Output.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local Dev = require(Shared.Config.Dev)
local NetConfig = require(Shared.Config.Net)
local Net = require(Shared.Net)

if RunService:IsStudio() and Dev.SpamTest then
	task.delay(8, function()
		local failures = 0
		for name in NetConfig.Requests do
			local reached, done = 0, 0
			for _ = 1, 30 do
				task.spawn(function()
					local response = Net.request(name, "spam", "spam")
					if response.reason ~= "Doucement !" then
						reached += 1
					end
					done += 1
				end)
			end
			while done < 30 do
				task.wait()
			end
			if reached > 1 then
				failures += 1
			end
			print(string.format("[SpamTest] %-14s %d/30 traitées %s", name, reached, if reached <= 1 then "OK" else "ÉCHEC"))
		end
		print(if failures == 0 then "[SpamTest] OK : aucune demande ne passe en rafale" else "[SpamTest] ÉCHECS : " .. failures)
	end)
end

return {}
