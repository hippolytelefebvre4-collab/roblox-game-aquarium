-- Classements globaux (section 8.4) : OrderedDataStore, mis à jour toutes les 5 min, affichés sur les panneaux
-- de la Place du Phare. Le classement du serveur est la liste des joueurs (leaderstats).

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local FishConfig = require(Shared.Config.Fish)
local Mutations = require(Shared.Config.Mutations)
local Social = require(Shared.Config.Social)
local Util = require(Shared.Util)
local ClockService = require(script.Parent.ClockService)
local DataService = require(script.Parent.DataService)
local SocialService = require(script.Parent.SocialService)

local LeaderboardService = {}

-- Taille du plus gros poisson (×100 pour un entier) : longueur de l'espèce × poids × taille de mutation.
function LeaderboardService.biggest(data): number
	local best = 0
	for _, fish in data.Fish do
		local mutation = fish.Mutation and Mutations.ById[fish.Mutation]
		local size = FishConfig.ById[fish.Species].size * (fish.Weight or 1) * (mutation and mutation.size or 1)
		best = math.max(best, size)
	end
	return math.floor(best * 100)
end

local function boards(now: number)
	local week = (Util.day(now) + 3) // 7
	return {
		{ store = "LB_Richest", value = function(data) return data.TotalCoinsEarned end, format = function(v) return v .. " 🪙" end },
		{ store = "LB_Collection", value = function(data) local n = 0 for _ in data.Index do n += 1 end return n end, format = function(v) return v .. " espèces" end },
		{ store = "LB_Likes_" .. week, value = function(data) return SocialService.weeklyLikes(data, now) end, format = function(v) return v .. " ❤️" end },
		{ store = "LB_Biggest", value = LeaderboardService.biggest, format = function(v) return string.format("%.2f m", v / 100) end },
	}
end

local names = {} -- [UserId] = nom affiché (cache)
local function nameOf(userId: number): string
	if not names[userId] then
		local ok, name = pcall(Players.GetNameFromUserIdAsync, Players, userId)
		names[userId] = if ok then name else "?"
	end
	return names[userId]
end

local function surface(part: BasePart, face: Enum.NormalId): TextLabel
	local gui = Instance.new("SurfaceGui")
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 30
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextYAlignment = Enum.TextYAlignment.Top
	label.Text = "Chargement…"
	label.Parent = gui
	gui.Parent = part
	return label
end

local labels = {} -- [i] = { TextLabel avant, TextLabel arrière }

local function update()
	local now = os.time()
	for i, board in boards(now) do
		local store = DataStoreService:GetOrderedDataStore(board.store)
		for player in DataService.players() do
			local data = DataService.get(player)
			if data then
				pcall(store.SetAsync, store, tostring(player.UserId), math.floor(board.value(data)))
			end
		end
		local ok, pages = pcall(store.GetSortedAsync, store, false, Social.LeaderboardSize)
		local lines = {}
		if ok then
			for rank, entry in pages:GetCurrentPage() do
				table.insert(lines, string.format("%d. %s — %s", rank, nameOf(tonumber(entry.key)), board.format(entry.value)))
			end
		else
			table.insert(lines, "Classement indisponible")
		end
		for _, label in labels[i] or {} do
			label.Text = table.concat(lines, "\n")
		end
	end
end

function LeaderboardService.init()
	for i = 1, 4 do
		local part = workspace.Map:FindFirstChild("Leaderboard" .. i, true)
		if part then
			labels[i] = { surface(part, Enum.NormalId.Front), surface(part, Enum.NormalId.Back) }
		end
	end
	task.delay(20, update) -- laisse les profils se charger
	local last = os.time()
	ClockService.onGlobalTick(function(now)
		if now - last >= Social.LeaderboardSeconds then
			last = now
			task.spawn(update)
		end
	end)
end

return LeaderboardService
