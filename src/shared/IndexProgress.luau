-- Progression de l'Index : part des espèces découvertes, par habitat ou au total ("All").

local FishConfig = require(script.Parent.Config.Fish)

local IndexProgress = {}

function IndexProgress.percent(index, group: string): number
	local total, found = 0, 0
	for _, species in FishConfig.List do
		if group == "All" or species.habitat == group then
			total += 1
			if index[species.id] then
				found += 1
			end
		end
	end
	return if total > 0 then found / total * 100 else 0
end

return IndexProgress
