-- Mise en forme des nombres et durées pour l'affichage.

local Format = {}

-- 75 -> "1 min 15 s", 3600 -> "1 h"
function Format.duration(seconds: number): string
	seconds = math.max(0, math.floor(seconds))
	local h, m, s = seconds // 3600, seconds % 3600 // 60, seconds % 60
	local parts = {}
	if h > 0 then
		table.insert(parts, h .. " h")
	end
	if m > 0 then
		table.insert(parts, m .. " min")
	end
	if (s > 0 and h == 0) or #parts == 0 then
		table.insert(parts, s .. " s")
	end
	return table.concat(parts, " ")
end

return Format
