-- Espacement des poissons d'un même bassin : ils se contournent au lieu de se traverser.
-- Chaque corps est une capsule couchée (vue de dessus) avec une hauteur, dans le repère du bassin :
--   pos : position, yaw : cap (0 = nez vers -Z), w : demi-largeur, a : demi-longueur du segment central, h : demi-hauteur,
--   mass : les légers s'écartent devant les lourds.
-- Un bassin rempli de géants n'a pas la place pour tous (2 krakens remplissent le niveau 1) : les plus gros rétrécissent (fit).

local FishSpacing = {}

local ITERATIONS = 4
local GAP = 0.1 -- eau laissée entre deux corps
local FILL = 0.45 -- part de l'eau occupée par les corps au-delà de laquelle ils ne peuvent plus se contourner

-- Change les dimensions d'un corps (largeur X, hauteur Y, longueur Z).
function FishSpacing.resize(body, size: Vector3)
	body.w = size.X / 2
	body.a = math.max(size.Z / 2 - body.w, 0)
	body.h = size.Y / 2
	body.mass = size.X * size.Y * size.Z
	return body
end

function FishSpacing.body(size: Vector3)
	return FishSpacing.resize({ pos = Vector3.zero, yaw = 0 }, size)
end

-- Volume maximal d'un corps pour que tous tiennent dans l'eau (half : demi-dimensions) : seuls les plus gros sont touchés.
-- volumes : celui de chaque corps à sa vraie taille. math.huge si tout tient.
function FishSpacing.fit(volumes: { number }, half: Vector3): number
	local left = half.X * half.Y * half.Z * 8 * FILL
	local sorted = table.clone(volumes)
	table.sort(sorted)
	for i, volume in sorted do
		local share = left / (#sorted - i + 1) -- part de chacun de ceux qui restent, tous au moins aussi gros
		if volume > share then
			return share
		end
		left -= volume
	end
	return math.huge
end

-- Plus petit vecteur (vu de dessus) entre les segments centraux, de q vers p.
local function between(p, q): Vector3
	local u = Vector3.new(-math.sin(p.yaw), 0, -math.cos(p.yaw))
	local v = Vector3.new(-math.sin(q.yaw), 0, -math.cos(q.yaw))
	local r = (p.pos - q.pos) * Vector3.new(1, 0, 1)
	local b, c, f = u:Dot(v), u:Dot(r), v:Dot(r)
	local denom = 1 - b * b
	local s = if denom > 1e-4 then math.clamp((b * f - c) / denom, -p.a, p.a) else 0
	local t = math.clamp(b * s + f, -q.a, q.a)
	s = math.clamp(b * t - c, -p.a, p.a)
	return r + u * s - v * t
end

-- Débordement des deux corps : à plat, en hauteur (<= 0 : ils ne se touchent pas), et le vecteur qui les sépare.
function FishSpacing.overlap(p, q): (number, number, Vector3)
	local tall = p.h + q.h + GAP - math.abs(p.pos.Y - q.pos.Y)
	if tall <= 0 then
		return 0, tall, Vector3.zero
	end
	local d = between(p, q)
	return p.w + q.w + GAP - d.Magnitude, tall, d
end

-- Espace laissé au centre du corps par les parois (demi-dimensions).
local function room(body, half: Vector3): Vector3
	local x = half.X - body.w - body.a * math.abs(math.sin(body.yaw))
	local z = half.Z - body.w - body.a * math.abs(math.cos(body.yaw))
	return Vector3.new(x, half.Y - body.h, z):Max(Vector3.zero)
end

-- Écarte les corps qui se touchent et les garde dans l'eau (half : demi-dimensions). maxStep : déplacement maximal.
function FishSpacing.separate(bodies, half: Vector3, maxStep: number)
	local start, rooms = {}, {}
	for i, body in bodies do
		start[i], rooms[i] = body.pos, room(body, half)
	end
	-- paires assez proches pour se toucher : les seules comparées en détail (70 poissons = 2 415 paires)
	local near = {}
	for i, p in bodies do
		local x, y, z, reach, h = p.pos.X, p.pos.Y, p.pos.Z, p.w + p.a + GAP + maxStep * 2, p.h + GAP + maxStep * 2
		for j = i + 1, #bodies do
			local q = bodies[j]
			local at = q.pos
			local r = reach + q.w + q.a
			if math.abs(at.X - x) < r and math.abs(at.Z - z) < r and math.abs(at.Y - y) < h + q.h then
				table.insert(near, { i, j })
			end
		end
	end
	for _ = 1, ITERATIONS do
		for _, pair in near do
			local i, j = pair[1], pair[2]
			local p, q = bodies[i], bodies[j]
			local flat, tall, d = FishSpacing.overlap(p, q)
			if flat <= 0 or tall <= 0 then
				continue
			end
			local push
			-- le plus court : passer dessus ou dessous, si la hauteur d'eau le permet ; sinon s'écarter à plat
			if tall < flat and rooms[i].Y + rooms[j].Y >= p.h + q.h + GAP then
				push = Vector3.new(0, if p.pos.Y >= q.pos.Y then tall else -tall, 0)
			else
				if d.Magnitude < 1e-3 then
					d = (p.pos - q.pos) * Vector3.new(1, 0, 1)
				end
				push = (if d.Magnitude < 1e-3 then Vector3.xAxis else d.Unit) * flat
			end
			local share = q.mass / (p.mass + q.mass)
			p.pos += push * share
			q.pos -= push * (1 - share)
		end
		for i, body in bodies do
			body.pos = body.pos:Max(-rooms[i]):Min(rooms[i])
		end
	end
	for i, body in bodies do
		local move = body.pos - start[i]
		if move.Magnitude > maxStep then
			body.pos = start[i] + move.Unit * maxStep
		end
	end
end

return FishSpacing
