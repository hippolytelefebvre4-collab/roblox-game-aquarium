-- Événements serveur automatiques du Lagon (section 9.1) et boutique de coquillages (section 9.3).
-- État publié dans ReplicatedStorage (attributs) : NextEvent, EventStarts, Event, EventEnds, EventProgress.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Events = require(Shared.Config.Events)
local MapConfig = require(Shared.Config.Map)
local EventClock = require(Shared.EventClock)
local Net = require(Shared.Net)
local Util = require(Shared.Util)
local AnalyticsService = require(script.Parent.AnalyticsService)
local AquariumService = require(script.Parent.AquariumService)
local ClockService = require(script.Parent.ClockService)
local DataService = require(script.Parent.DataService)
local ProgressService = require(script.Parent.ProgressService)
local RewardService = require(script.Parent.RewardService)

local EventService = {}

local rng = Random.new()
local G = MapConfig.GroundY
local folder -- objets temporaires de l'événement en cours
local current = nil -- { event, endsAt, clicks = {[Player] = n}, goal }

local function scheduleNext(now: number)
	local nextAt = now + rng:NextInteger(Events.Auto.every[1], Events.Auto.every[2])
	ReplicatedStorage:SetAttribute("NextEvent", Events.List[rng:NextInteger(1, #Events.List)].id)
	ReplicatedStorage:SetAttribute("EventStarts", nextAt)
	ReplicatedStorage:SetAttribute("EventWarned", false)
end

local function lagoonPoint(minRadius: number, maxRadius: number): Vector3
	local angle = rng:NextNumber(0, 2 * math.pi)
	local radius = rng:NextNumber(minRadius, maxRadius)
	return Vector3.new(math.cos(angle) * radius, G + 0.4, math.sin(angle) * radius)
end

---------------------------------------------------------------- Déroulés

local starters = {}

function starters.StarfishRain(event)
	for _ = 1, event.starfish do
		local star = Instance.new("Part")
		star.Name = "Starfish"
		star.Size = Vector3.new(2, 0.4, 2)
		star.Color = Color3.fromRGB(255, 150, 80)
		star.Material = Enum.Material.Neon
		star.Anchored, star.CanCollide = true, false
		star.Position = lagoonPoint(MapConfig.IsletRadius + 6, MapConfig.LagoonRadius - 8)
		local prompt = Instance.new("ProximityPrompt")
		prompt.ActionText = "Ramasser"
		prompt.ObjectText = "Étoile de mer"
		prompt.MaxActivationDistance = 12
		prompt.RequiresLineOfSight = false
		prompt.Parent = star
		prompt.Triggered:Connect(function(player)
			if not star.Parent or not DataService.get(player) then
				return
			end
			star:Destroy() -- une seule personne la ramasse
			local rewards = { { kind = "Shells", amount = rng:NextInteger(event.shells[1], event.shells[2]) } }
			if rng:NextNumber() < event.eggChance then
				table.insert(rewards, { kind = "Egg", id = event.egg })
			end
			Net.notify(player, "⭐ " .. RewardService.grantAll(player, rewards, "Event"), "reward")
			ProgressService.add(player, "EventPick")
		end)
		star.Parent = folder
	end
end

function starters.GoldenSchool()
	-- Effet lu par FishService.rollTraits (attribut Event) ; un banc doré décoratif traverse le lagon.
	for i = 1, 12 do
		local fish = Instance.new("Part")
		fish.Name = "GoldenFish"
		fish.Size = Vector3.new(1.6, 0.8, 0.8)
		fish.Color = Color3.fromRGB(255, 205, 60)
		fish.Material = Enum.Material.Neon
		fish.Anchored, fish.CanCollide, fish.CanQuery = true, false, false
		fish.Position = Vector3.new(-60 + (i % 4) * 3, G - 1, -10 + (i // 4) * 3)
		fish.Parent = folder
	end
end

function starters.MagicTide(event)
	-- Les œufs déjà en couveuse avancent comme s'ils incubaient ×speed pendant l'événement.
	-- shortcut: les œufs posés pendant l'événement ne sont pas accélérés ; à gérer si les joueurs le remarquent.
	local now = os.time()
	local gain = Events.Auto.duration * (event.speed - 1) -- secondes d'incubation offertes
	for player in DataService.players() do
		local data = DataService.get(player)
		for key, incubator in data and data.Incubators or {} do
			local remaining = incubator.HatchTime - now
			if remaining > 0 then
				incubator.HatchTime = now + math.max(remaining / event.speed, remaining - gain)
				AquariumService.publishIncubator(player, key, incubator)
			end
		end
	end
end

function starters.Whale(event)
	current.clicks = {}
	current.goal = event.clicksPerPlayer * math.max(1, #Players:GetPlayers())
	ReplicatedStorage:SetAttribute("EventProgress", 0)
	local whale = Instance.new("Part")
	whale.Name = "Whale"
	whale.Shape = Enum.PartType.Ball
	whale.Size = Vector3.new(30, 14, 14)
	whale.Color = Color3.fromRGB(60, 90, 140)
	whale.Anchored = true
	whale.Position = Vector3.new(50, G + 2, 0)
	local detector = Instance.new("ClickDetector")
	detector.MaxActivationDistance = 120
	detector.Parent = whale
	local lastClick = {}
	detector.MouseClick:Connect(function(player)
		local t = os.clock()
		if not current or current.event.id ~= "Whale" or (lastClick[player] and t - lastClick[player] < 0.15) then
			return -- limiteur : 6-7 clics par seconde au plus
		end
		lastClick[player] = t
		current.clicks[player] = (current.clicks[player] or 0) + 1
		local total = 0
		for _, n in current.clicks do
			total += n
		end
		ReplicatedStorage:SetAttribute("EventProgress", math.min(1, total / current.goal))
		if total >= current.goal then
			for participant, n in current.clicks do
				if n >= event.minClicks and participant.Parent == Players then
					Net.notify(participant, "🐋 La baleine vous remercie : " .. RewardService.grantAll(participant, event.rewards, "Event"), "reward")
				end
			end
			Net.fireAll("Announce", "🐋 Jauge remplie ! Bravo à tous !", "Epic")
			EventService.stop()
		end
	end)
	whale.Parent = folder
end

function EventService.start(id: string, now: number)
	local event = Events.ById[id]
	folder = Instance.new("Folder")
	folder.Name = "EventObjects"
	folder.Parent = workspace
	current = { event = event, endsAt = now + Events.Auto.duration }
	ReplicatedStorage:SetAttribute("Event", id)
	ReplicatedStorage:SetAttribute("EventEnds", current.endsAt)
	Net.fireAll("Announce", "🎉 " .. event.name .. " : " .. event.text, "Epic")
	starters[id](event)
end

function EventService.stop()
	if folder then
		folder:Destroy()
		folder = nil
	end
	current = nil
	ReplicatedStorage:SetAttribute("Event", nil)
	ReplicatedStorage:SetAttribute("EventEnds", nil)
	ReplicatedStorage:SetAttribute("EventProgress", nil)
	scheduleNext(os.time())
end

ClockService.onGlobalTick(function(now)
	if current then
		if now >= current.endsAt then
			EventService.stop()
		end
		return
	end
	local startsAt = ReplicatedStorage:GetAttribute("EventStarts")
	if not ReplicatedStorage:GetAttribute("EventWarned") and now >= startsAt - Events.Auto.warning then
		ReplicatedStorage:SetAttribute("EventWarned", true)
		local event = Events.ById[ReplicatedStorage:GetAttribute("NextEvent")]
		Net.fireAll("Announce", "🔔 " .. event.name .. " au Lagon dans " .. Events.Auto.warning .. " s !", "Rare")
	end
	if now >= startsAt then
		EventService.start(ReplicatedStorage:GetAttribute("NextEvent"), now)
	end
end)

---------------------------------------------------------------- Boutique de coquillages

Net.handle("BuyEventItem", function(player, index)
	local data = DataService.get(player)
	local item = data and type(index) == "number" and EventClock.shop(os.time())[index]
	if not item then
		return { ok = false, reason = "Article indisponible." }
	end
	if not Util.near(player, Vector3.new(-6, G, -5), 25) then
		return { ok = false, reason = "Va à la boutique des coquillages, sur l'îlot du lagon." }
	end
	if data.Shells < item.price then
		return { ok = false, reason = "Pas assez de coquillages." }
	end
	data.Shells -= item.price
	AnalyticsService.economy(player, "Sink", "Shells", item.price, data.Shells, "Shop", item.reward.id or item.reward.kind)
	local text = RewardService.grant(player, item.reward, "EventShop")
	DataService.changed(player)
	return { ok = true, text = text }
end)

function EventService.init()
	scheduleNext(os.time())
end

-- Test Studio : lancer un événement tout de suite depuis la barre de commande
--   require(game.ServerScriptService.Server.Services.EventService).start("Whale", os.time())
return EventService
