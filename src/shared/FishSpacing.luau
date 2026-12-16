-- Espacement des poissons d'un même bassin : ils se contournent, et contournent le décor, au lieu de se traverser.
-- Chaque corps est une capsule couchée (vue de dessus) avec une hauteur, dans le repère du bassin :
--   pos : position, yaw : cap (0 = nez vers -Z), w : demi-largeur, a : demi-longueur du segment central, h : demi-hauteur,
--   mass : les légers s'écartent devant les lourds.
-- Un géant trop grand pour son bassin est réduit (cap), et si tous n'ont pas la place, les plus gros rétrécissent (fit).

local FishSpacing = {}

local ITERATIONS = 4
local MAX_TURN = 0.01 -- radians par itération
local GAP = 0.1 -- eau laissée entre deux corps
local FILL = 0.25 -- part de l'eau occupée par les corps au-delà de laquelle ils ne peuvent plus se contourner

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

-- Pièce de décor (corps immobile) de dimensions size, placée en cf dans le repère du bassin.
function FishSpacing.obstacle(cf: CFrame, size: Vector3)
	local yaw = 0
	if math.abs(cf.UpVector.Y) > 0.9 then
		yaw = math.atan2(-cf.LookVector.X, -cf.LookVector.Z)
	else
		-- pièce couchée ou penchée : sa boîte englobante
		local x, y, z = cf.XVector * size.X, cf.YVector * size.Y, cf.ZVector * size.Z
		size = x:Abs() + y:Abs() + z:Abs()
	end
	if size.X > size.Z then
		size, yaw = Vector3.new(size.Z, size.Y, size.X), yaw + math.pi / 2 -- la longueur d'un corps est sur Z
	end
	local body = FishSpacing.body(size)
	body.pos, body.yaw = cf.Position, yaw
	return body
end

-- Échelle (1 au plus) à laquelle un poisson de dimensions size peut faire demi-tour et contourner le décor dans ce bassin :
-- plus long que la profondeur (Z), il restait coincé en travers. Il grandit donc avec l'aquarium.
function FishSpacing.cap(size: Vector3, tank: Vector3): number
	return math.min(1, 0.55 * tank.Z / size.X, 0.7 * tank.Z / size.Z, 0.55 * tank.Y / size.Y)
end

-- Volume maximal d'un corps pour que tous tiennent dans l'eau (half : demi-dimensions) : seuls les plus gros sont touchés.
-- volumes : celui de chaque corps (après cap) ; obstacles : décor, qui prend aussi de la place. math.huge si tout tient.
function FishSpacing.fit(volumes: { number }, half: Vector3, obstacles): number
	local water = half.X * half.Y * half.Z * 8
	for _, o in obstacles do
		water -= o.mass
	end
	local left = water * FILL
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

-- Plus petit vecteur (vu de dessus) entre les segments centraux, de q vers p, et où il touche chacun (distance à son centre).
local function between(p, q): (Vector3, number, number)
	local u = Vector3.new(-math.sin(p.yaw), 0, -math.cos(p.yaw))
	local v = Vector3.new(-math.sin(q.yaw), 0, -math.cos(q.yaw))
	local r = (p.pos - q.pos) * Vector3.new(1, 0, 1)
	local b, c, f = u:Dot(v), u:Dot(r), v:Dot(r)
	local denom = 1 - b * b
	local s = if denom > 1e-4 then math.clamp((b * f - c) / denom, -p.a, p.a) else 0
	local t = math.clamp(b * s + f, -q.a, q.a)
	s = math.clamp(b * t - c, -p.a, p.a)
	return r + u * s - v * t, s, t
end

-- Débordement des deux corps : à plat, en hauteur (<= 0 : ils ne se touchent pas), le vecteur qui les sépare et les points touchés.
function FishSpacing.overlap(p, q): (number, number, Vector3, number, number)
	local tall = p.h + q.h + GAP - math.abs(p.pos.Y - q.pos.Y)
	if tall <= 0 then
		return 0, tall, Vector3.zero, 0, 0
	end
	local d, s, t = between(p, q)
	return p.w + q.w + GAP - d.Magnitude, tall, d, s, t
end

-- Un corps long poussé (push, à plat) par un bout pivote au lieu de seulement reculer. at : distance du point touché au centre.
local function pivot(body, push: Vector3, at: number)
	if body.a > 0 then
		local across = -push.X * math.cos(body.yaw) + push.Z * math.sin(body.yaw)
		body.yaw += math.clamp(across * at / (at * at + body.a * body.a + body.w * body.w), -MAX_TURN, MAX_TURN)
	end
end

-- Espace laissé au centre du corps par les parois (demi-dimensions).
local function room(body, half: Vector3): Vector3
	local x = half.X - body.w - body.a * math.abs(math.sin(body.yaw))
	local z = half.Z - body.w - body.a * math.abs(math.cos(body.yaw))
	return Vector3.new(x, half.Y - body.h, z):Max(Vector3.zero)
end

-- Sort le corps p de la pièce de décor o, par le plus court chemin qui reste dans l'eau.
local function avoid(p, o, limit: Vector3)
	local flat, tall, d, s = FishSpacing.overlap(p, o)
	if flat <= 0 or tall <= 0 then
		return
	end
	local n = if d.Magnitude > 1e-3 then d.Unit else -Vector3.zAxis -- au milieu de la pièce : vers la vitre avant
	local side = p.pos + n * flat
	if math.abs(side.X) > limit.X or math.abs(side.Z) > limit.Z then
		-- pas la place entre le décor et la vitre : de l'autre côté
		flat += 2 * d.Magnitude
		side = p.pos - n * flat
	end
	local reach = p.h + o.h + GAP
	local best, cost = side, flat
	for _, y in { o.pos.Y + reach, o.pos.Y - reach } do
		if math.abs(y) <= limit.Y and math.abs(y - p.pos.Y) < cost then
			best, cost = Vector3.new(p.pos.X, y, p.pos.Z), math.abs(y - p.pos.Y)
		end
	end
	if best == side then
		pivot(p, side - p.pos, s)
	end
	p.pos = best
end

-- Écarte les corps qui se touchent ou touchent le décor (obstacles) et les garde dans l'eau (half : demi-dimensions).
-- maxStep : déplacement maximal.
function FishSpacing.separate(bodies, obstacles, half: Vector3, maxStep: number)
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
	local blocked = {}
	for i, p in bodies do
		for _, o in obstacles do
			local r = p.w + p.a + o.w + o.a + GAP + maxStep * 2
			if math.abs(o.pos.X - p.pos.X) < r and math.abs(o.pos.Z - p.pos.Z) < r and math.abs(o.pos.Y - p.pos.Y) < p.h + o.h + GAP + maxStep * 2 then
				table.insert(blocked, { i, o })
			end
		end
	end
	for _ = 1, ITERATIONS do
		for _, pair in near do
			local i, j = pair[1], pair[2]
			local p, q = bodies[i], bodies[j]
			local flat, tall, d, s, t = FishSpacing.overlap(p, q)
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
			if push.Y == 0 then
				pivot(p, push * share, s)
				pivot(q, -push * (1 - share), t)
			end
			p.pos += push * share
			q.pos -= push * (1 - share)
		end
		for _, pair in blocked do
			avoid(bodies[pair[1]], pair[2], rooms[pair[1]])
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
