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

-- 1234567 -> "1 234 567" (espaces fines entre milliers, à la française)
function Format.thousands(n: number): string
	local s = tostring(math.floor(math.abs(n)))
	local out = s:reverse():gsub("(%d%d%d)", "%1 "):reverse():gsub("^ ", "")
	return (if n < 0 then "-" else "") .. out
end

-- Nombre court pour l'interface : 950 -> "950", 12 500 -> "12,5 k", 3 400 000 -> "3,4 M".
local SUFFIXES = { "k", "M", "Md", "T" }
function Format.number(n: number): string
	if math.abs(n) < 10000 then
		return Format.thousands(n)
	end
	local i = 0
	while math.abs(n) >= 1000 and i < #SUFFIXES do
		n /= 1000
		i += 1
	end
	local text = if math.abs(n) >= 100 then string.format("%d", math.floor(n)) else string.format("%.1f", math.floor(n * 10) / 10)
	return text:gsub("%.0$", ""):gsub("%.", ",") .. " " .. SUFFIXES[i]
end

-- Revenu : 0.25 -> "0,25", 0.5 -> "0,5", 12 -> "12"
function Format.rate(n: number): string
	if n < 1 then
		local text = string.format("%.2f", n):gsub("0+$", ""):gsub("%.$", "")
		return (text:gsub("%.", ","))
	end
	if n < 100 then
		return (string.format("%.1f", n):gsub("%.0$", ""):gsub("%.", ","))
	end
	return Format.number(n)
end

-- 5000 -> "1 sur 5 000" ; arrondi à l'entier le plus proche (au moins 1).
function Format.oneIn(x: number): string
	if x == math.huge then
		return "impossible"
	end
	return "1 sur " .. Format.thousands(math.max(1, math.floor(x + 0.5)))
end

-- Poids : 0.25 -> "0,25 kg" ; 1200 -> "1 200 kg"
function Format.kg(w: number): string
	if w >= 100 then
		return Format.thousands(w) .. " kg"
	end
	return (string.format("%.2f", w):gsub("%.", ",")) .. " kg"
end

-- Vente : « 1 poisson vendu : +37 », « 3 poissons vendus : +120 »
function Format.sold(count: number, coins: number): string
	local s = if count > 1 then "s" else ""
	return string.format("%d poisson%s vendu%s : +%s", count, s, s, Format.thousands(coins))
end

-- Majuscules avec les accents (string.upper ne touche qu'à l'ASCII : « Néon » donnait « NéON »).
local ACCENTS = { ['é'] = 'É', ['è'] = 'È', ['ê'] = 'Ê', ['ë'] = 'Ë', ['à'] = 'À', ['â'] = 'Â', ['ç'] = 'Ç', ['î'] = 'Î', ['ï'] = 'Ï', ['ô'] = 'Ô', ['ù'] = 'Ù', ['û'] = 'Û' }
function Format.upper(text: string): string
	return (string.upper(text):gsub(utf8.charpattern, ACCENTS))
end

return Format
