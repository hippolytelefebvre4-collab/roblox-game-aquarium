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

-- 185 -> "3:05" (comptes à rebours courts)
function Format.clock(seconds: number): string
	seconds = math.max(0, math.floor(seconds))
	if seconds >= 3600 then
		return string.format("%d:%02d:%02d", seconds // 3600, seconds % 3600 // 60, seconds % 60)
	end
	return string.format("%d:%02d", seconds // 60, seconds % 60)
end

return Format
