-- La seule boucle serveur du jeu (section 0) : toutes les secondes, elle appelle les services qui ont
-- quelque chose à mettre à jour (éclosions, coffre). Tout le reste se calcule à partir d'horodatages.

local DataService = require(script.Parent.DataService)

local ClockService = {}

local handlers = {} -- function(player, data, now)

function ClockService.onTick(handler)
	table.insert(handlers, handler)
end

function ClockService.start()
	task.spawn(function()
		while true do
			task.wait(1)
			local now = os.time()
			for player, profile in DataService.players() do
				for _, handler in handlers do
					local ok, err = pcall(handler, player, profile.Data, now)
					if not ok then
						warn("[ClockService] " .. tostring(err))
					end
				end
			end
		end
	end)
end

return ClockService
