-- Bassins à Marée (section 5.3) : vagues d'œufs toutes les 3 min, marée basse toutes les 15 min.
-- Le premier joueur qui maintient E 1,5 s récupère l'œuf. Le prompt est un ProximityPrompt serveur :
-- pas de remote à protéger, mais on revérifie la distance, l'œuf présent et la limite par joueur.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Eggs = require(Shared.Config.Eggs)
local TidePools = require(Shared.Config.TidePools)
local Format = require(Shared.Format)
local Net = require(Shared.Net)
local Util = require(Shared.Util)
local Weighted = require(Shared.Weighted)
local World = require(Shared.World)
local ClockService = require(script.Parent.ClockService)
local DataService = require(script.Parent.DataService)
local ProgressService = require(script.Parent.ProgressService)
local RewardService = require(script.Parent.RewardService)

local TidePoolService = {}

local rng = Random.new()
local pools = {} -- { part, egg (Part), prompt, eggType? }
local picked = {} -- [Player] = { cycle, count }
local lastWave, lastLowTide = nil, nil
local board = nil -- texte du panneau « Marée basse dans… »

-- Une vague = numéro de vague normale, ou de marée basse (préfixe L).
local function lowTideState(now: number): (boolean, number)
	local phase = now % TidePools.LowTideEvery
	return phase >= TidePools.LowTideEvery - TidePools.LowTideDuration, now // TidePools.LowTideEvery
end

local function setEgg(pool, eggType: string?)
	pool.eggType = eggType
	pool.egg.Transparency = if eggType then 0 else 1
	if eggType then
		pool.egg.Color = Eggs.ById[eggType].color
	end
	pool.prompt.Enabled = eggType ~= nil
	pool.prompt.ObjectText = if eggType then Eggs.ById[eggType].name else ""
	pool.bubbles.Enabled = eggType ~= nil
	pool.light.Enabled = eggType ~= nil
end

local function fill(count: number, weights)
	if World.isNight(os.time()) then
		weights = table.clone(weights)
		for id, weight in TidePools.NightEggs do
			weights[id] = weight
		end
	end
	local empty = {}
	for _, pool in pools do
		if not pool.eggType then
			table.insert(empty, pool)
		end
	end
	for _ = 1, math.min(count, #empty) do
		local pool = table.remove(empty, rng:NextInteger(1, #empty))
		setEgg(pool, Weighted.pick(weights, rng))
	end
end

local function onTriggered(pool, player: Player)
	if not pool.eggType or not DataService.get(player) then
		return
	end
	if not Util.near(player, pool.part.Position, TidePools.PickDistance) then
		return
	end
	local isLow, lowId = lowTideState(os.time())
	local cycle = if isLow then "L" .. lowId else "W" .. (os.time() // TidePools.SpawnEvery)
	local limit = if isLow then TidePools.PerPlayerLowTide else TidePools.PerPlayerPerWave
	local mine = picked[player]
	if not mine or mine.cycle ~= cycle then
		mine = { cycle = cycle, count = 0 }
		picked[player] = mine
	end
	if mine.count >= limit then
		Net.notify(player, "Laisse des œufs aux autres ! Reviens à la prochaine vague.", "warning")
		return
	end
	mine.count += 1
	local eggType = pool.eggType
	setEgg(pool, nil)
	DataService.get(player).Stats.TidePicked += 1
	ProgressService.add(player, "TidePick")
	Net.notify(player, "Tu as trouvé : " .. RewardService.grant(player, { kind = "Egg", id = eggType }, "TidePool") .. " !", "reward")
end

-- Prépare les 12 bassins (appelé après la construction de la carte).
function TidePoolService.init()
	local zone = workspace.Map.TidePools
	for i = 1, 12 do
		local part = zone:FindFirstChild("Pool" .. i)
		local egg = Instance.new("Part")
		egg.Name = "TideEgg"
		egg.Shape = Enum.PartType.Ball
		egg.Size = Vector3.new(1.8, 2.3, 1.8)
		egg.Anchored = true
		egg.CanCollide = false
		egg.Transparency = 1
		egg.Material = Enum.Material.SmoothPlastic
		egg.CFrame = CFrame.new(part.Position + Vector3.new(0, 1, 0))
		egg.Parent = part
		local prompt = Instance.new("ProximityPrompt")
		prompt.Name = "TidePrompt"
		prompt.ActionText = "Ramasser"
		prompt.HoldDuration = TidePools.HoldDuration
		prompt.MaxActivationDistance = 10
		prompt.RequiresLineOfSight = false
		prompt.Enabled = false
		prompt.Parent = egg
		local bubbles = Instance.new("ParticleEmitter")
		bubbles.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		bubbles.Rate = 6
		bubbles.Lifetime = NumberRange.new(1, 2)
		bubbles.Speed = NumberRange.new(1, 3)
		bubbles.Size = NumberSequence.new(0.3)
		bubbles.Enabled = false
		bubbles.Parent = egg
		local light = Instance.new("PointLight")
		light.Range = 8
		light.Brightness = 1.5
		light.Color = Color3.fromRGB(150, 230, 255)
		light.Enabled = false
		light.Parent = egg
		local pool = { part = part, egg = egg, prompt = prompt, bubbles = bubbles, light = light }
		prompt.Triggered:Connect(function(player)
			onTriggered(pool, player)
		end)
		table.insert(pools, pool)
	end

	local center = zone:FindFirstChild("Center")
	local gui = center:FindFirstChildOfClass("BillboardGui")
	local info = gui:Clone()
	info.StudsOffsetWorldSpace = Vector3.new(0, 9, 0)
	info.Parent = center
	board = info:FindFirstChildOfClass("TextLabel")
end

ClockService.onGlobalTick(function(now)
	if not board then
		return
	end
	local isLow, lowId = lowTideState(now)
	local wave = now // TidePools.SpawnEvery
	if isLow and lowId ~= lastLowTide then
		lastLowTide = lowId
		fill(#pools, TidePools.LowTideEggs)
		Net.fireAll("Notify", "🔔 Marée basse aux Bassins ! Tous les bassins sont pleins d'œufs.", "reward")
	elseif wave ~= lastWave then
		lastWave = wave
		fill(TidePools.SpawnCount, TidePools.Eggs)
	end
	-- panneau : temps avant la prochaine marée basse
	local phase = now % TidePools.LowTideEvery
	board.Text = if isLow then "Marée basse ! " .. Format.clock(TidePools.LowTideEvery - phase)
		else "Marée basse dans " .. Format.clock(TidePools.LowTideEvery - TidePools.LowTideDuration - phase)
	ReplicatedStorage:SetAttribute("NextLowTide", now - phase + TidePools.LowTideEvery - TidePools.LowTideDuration)
end)

Players.PlayerRemoving:Connect(function(player)
	picked[player] = nil
end)

return TidePoolService
