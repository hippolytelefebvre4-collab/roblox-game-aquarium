-- Sauvegarde des joueurs avec ProfileStore (bibliothèque éprouvée de loleris, copiée dans Packages) :
--   - verrou de session : un seul serveur à la fois écrit le profil d'un joueur ;
--   - nouvelles tentatives automatiques en cas d'erreur DataStore ;
--   - sauvegarde automatique, au départ du joueur et dans game:BindToClose (géré par ProfileStore) ;
--   - versionnage du schéma : GameConfig.Data.SchemaVersion + table de migrations ci-dessous.
-- Sans accès aux API dans Studio, ProfileStore passe en mode simulé : on joue, rien n'est sauvegardé (mode test signalé).

local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local GameConfig = require(Shared.GameConfig)
local Net = require(Shared.Net)
local ProfileStore = require(script.Parent.Parent.Packages.ProfileStore)

local DataService = {}

-- Profil d'un nouveau joueur.
DataService.Template = {
	SchemaVersion = GameConfig.Data.SchemaVersion,
	Coins = GameConfig.Economy.StartCoins,
	TotalEarned = 0,
	Rods = { Bamboo = true }, -- cannes possédées
	Rod = "Bamboo", -- canne équipée
	Inventory = {}, -- [uid] = { Species, Weight }
	Aquarium = { Level = 1, Fish = {} }, -- Fish = liste d'uid placés (ils restent dans Inventory)
	LastOnline = 0,
	Stats = { Caught = 0, Sold = 0, BestOneIn = 0 },
	Species = {}, -- [id d'espèce] = true : espèces déjà pêchées (collection, objectif « nouvelle espèce »)
	Tutorial = 1, -- étape des 3 premières minutes (GameConfig.Tutorial), Done = terminé ou passé
}

-- Migrations : Migrations[v] transforme un profil de la version v-1 en version v.
local Migrations = {
	[1] = function(_data) end, -- version de départ
	[2] = function(data) -- tutoriel : les joueurs qui ont déjà pêché ne le voient pas
		data.Tutorial = if data.Stats and data.Stats.Caught > 0 then GameConfig.Tutorial.Done else 1
	end,
}

local function migrate(data)
	local version = data.SchemaVersion or 0
	while version < GameConfig.Data.SchemaVersion do
		version += 1
		Migrations[version](data)
		data.SchemaVersion = version
	end
end

local store = ProfileStore.New(GameConfig.Data.StoreName, DataService.Template)
local profiles = {} -- [Player] = Profile
local syncQueued = {} -- [Player] = true

local function setupLeaderstats(player: Player)
	local stats = Instance.new("Folder")
	stats.Name = "leaderstats"
	local coins = Instance.new("IntValue")
	coins.Name = "Pièces"
	coins.Parent = stats
	local record = Instance.new("IntValue")
	record.Name = "Record" -- plus belle prise : « 1 sur X »
	record.Parent = stats
	stats.Parent = player
end

-- Classement mondial : record (« 1 sur X ») de chaque joueur dans un OrderedDataStore, affiché par le classement intégré de Roblox
-- (onglets Mondial / Amis de la liste des joueurs). À enregistrer une fois dans le Creator Hub : GameConfig.Data.LeaderboardStore.
local boardOk, boardStore = pcall(DataStoreService.GetOrderedDataStore, DataStoreService, GameConfig.Data.LeaderboardStore)
local pushed = {} -- [Player] = dernier record envoyé
local function pushRecord(player: Player, record: number)
	if not boardOk or ProfileStore.DataStoreState ~= "Access" or pushed[player] == record then
		return
	end
	pushed[player] = record
	task.spawn(function()
		local ok, err = pcall(boardStore.UpdateAsync, boardStore, tostring(player.UserId), function(old)
			return if old and old >= record then nil else record -- nil : pas d'écriture
		end)
		if not ok then
			warn("[DataService] classement :", err)
			pushed[player] = nil -- nouvel essai au prochain envoi
		end
	end)
end
Players.PlayerRemoving:Connect(function(player)
	pushed[player] = nil
end)

-- Retire les entrées corrompues (espèce supprimée, uid placé introuvable, canne inconnue).
local function sanitize(data)
	for uid, fish in data.Inventory do
		if type(fish) ~= "table" or not GameConfig.FishById[fish.Species] or type(fish.Weight) ~= "number" then
			data.Inventory[uid] = nil
		end
	end
	local seen, placed = {}, {}
	for _, uid in data.Aquarium.Fish do
		if data.Inventory[uid] and not seen[uid] then
			seen[uid] = true
			table.insert(placed, uid)
		end
	end
	data.Aquarium.Fish = placed
	-- collection : espèces connues, au moins celles du sac (profils d'avant la collection)
	for id in data.Species do
		if not GameConfig.FishById[id] then
			data.Species[id] = nil
		end
	end
	for _, fish in data.Inventory do
		data.Species[fish.Species] = true
	end
	data.Aquarium.Level = math.clamp(math.floor(tonumber(data.Aquarium.Level) or 1), 1, #GameConfig.Aquarium.Levels)
	for id in data.Rods do
		if not GameConfig.RodsById[id] then
			data.Rods[id] = nil
		end
	end
	data.Rods.Bamboo = true
	if not data.Rods[data.Rod] then
		data.Rod = "Bamboo"
	end
	data.Tutorial = math.clamp(math.floor(tonumber(data.Tutorial) or GameConfig.Tutorial.Done), 1, GameConfig.Tutorial.Done)
end

function DataService.load(player: Player)
	local profile = store:StartSessionAsync(GameConfig.Data.KeyPrefix .. player.UserId, {
		Cancel = function()
			return player.Parent ~= Players -- le joueur est parti pendant le chargement
		end,
	})
	if not profile then
		if player.Parent == Players then
			player:Kick("Impossible de charger ta partie. Réessaie dans un instant.")
		end
		return nil
	end
	profile:AddUserId(player.UserId) -- RGPD
	migrate(profile.Data)
	profile:Reconcile() -- ajoute les champs des nouvelles versions du jeu
	sanitize(profile.Data)

	-- LastOnline = heure de la dernière sauvegarde : sert au revenu hors ligne au retour.
	profile.OnSave:Connect(function()
		profile.Data.LastOnline = os.time()
	end)
	profile.OnSessionEnd:Connect(function()
		profiles[player] = nil
		if player.Parent == Players then
			player:Kick("Ta partie a été ouverte sur un autre serveur.")
		end
	end)
	if player.Parent ~= Players then
		profile:EndSession()
		return nil
	end
	profiles[player] = profile
	setupLeaderstats(player)
	if ProfileStore.DataStoreState ~= "Access" then
		warn("[DataService] Mode test : pas d'accès aux API DataStore, rien ne sera sauvegardé.")
		task.delay(3, Net.notify, player, "Mode test : ta progression ne sera pas sauvegardée.", "warning")
	end
	return profile.Data
end

function DataService.get(player: Player)
	local profile = profiles[player]
	return profile and profile.Data
end

function DataService.players()
	return profiles
end

function DataService.sync(player: Player)
	syncQueued[player] = nil
	local data = DataService.get(player)
	if data then
		local stats = player:FindFirstChild("leaderstats")
		if stats then
			stats["Pièces"].Value = math.min(data.Coins, 2 ^ 53)
			stats.Record.Value = data.Stats.BestOneIn
		end
		Net.fire("Sync", player, data, { serverTime = os.time() })
		pushRecord(player, data.Stats.BestOneIn)
	end
end

-- Regroupe les changements proches en un seul envoi au client.
function DataService.changed(player: Player)
	if syncQueued[player] or not profiles[player] then
		return
	end
	syncQueued[player] = true
	task.delay(0.1, DataService.sync, player)
end

function DataService.addCoins(player: Player, amount: number)
	local data = DataService.get(player)
	if not data or amount <= 0 or amount ~= amount then
		return
	end
	data.Coins += amount
	data.TotalEarned += amount
	DataService.changed(player)
end

-- Revenu passif (chaque seconde) : seules les pièces partent au client, pas tout le profil (il grossit avec l'inventaire).
function DataService.addIncome(player: Player, amount: number)
	local data = DataService.get(player)
	if not data or amount <= 0 or amount ~= amount then
		return
	end
	data.Coins += amount
	data.TotalEarned += amount
	if syncQueued[player] then
		return -- un envoi complet part déjà dans 0,1 s
	end
	local stats = player:FindFirstChild("leaderstats")
	if stats then
		stats["Pièces"].Value = math.min(data.Coins, 2 ^ 53)
	end
	Net.fire("Coins", player, data.Coins, data.TotalEarned)
end

-- Faux (et rien ne change) si le joueur n'a pas assez de pièces.
function DataService.spendCoins(player: Player, amount: number): boolean
	local data = DataService.get(player)
	if not data or amount < 0 or data.Coins < amount then
		return false
	end
	data.Coins -= amount
	DataService.changed(player)
	return true
end

function DataService.newUid(): string
	return HttpService:GenerateGUID(false):sub(1, 13)
end

-- Nombre de poissons hors aquarium (limité par Economy.InventoryMax).
function DataService.looseCount(data): number
	local n = 0
	for _ in data.Inventory do
		n += 1
	end
	return n - #data.Aquarium.Fish
end

Players.PlayerRemoving:Connect(function(player)
	syncQueued[player] = nil
	local profile = profiles[player]
	if profile then
		profiles[player] = nil
		profile:EndSession()
	end
end)

return DataService
