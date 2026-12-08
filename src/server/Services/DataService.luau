-- Sauvegarde des joueurs avec ProfileStore (bibliothèque éprouvée de loleris, copiée dans Packages) :
--   - verrou de session : un seul serveur à la fois écrit le profil d'un joueur ;
--   - nouvelles tentatives automatiques en cas d'erreur DataStore ;
--   - sauvegarde automatique, au départ du joueur et dans game:BindToClose (géré par ProfileStore) ;
--   - versionnage du schéma : SchemaVersion + table de migrations ci-dessous.
-- Sans accès aux API dans Studio, ProfileStore passe en mode simulé : on joue, rien n'est sauvegardé.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local DataConfig = require(Shared.Config.Data)
local Economy = require(Shared.Config.Economy)
local Net = require(Shared.Net)
local ProfileStore = require(script.Parent.Parent.Packages.ProfileStore)
local AnalyticsService = require(script.Parent.AnalyticsService)

local DataService = {}

-- Profil d'un nouveau joueur (sous-ensemble de la section 12, complété au fil des phases).
DataService.Template = {
	SchemaVersion = DataConfig.SchemaVersion,
	Coins = Economy.StartCoins,
	Pearls = 0,
	Shells = 0,
	Level = 1,
	XP = 0,
	Rebirths = 0,
	TotalCoinsEarned = 0,
	Aquarium = { Level = 1, Upgrades = {}, Decorations = {}, ChestCoins = 0, FedAt = 0 },
	DecorationsOwned = {}, -- [id] = nombre en réserve (non posées)
	Breeding = {}, -- { ParentA, ParentB, Species, ReadyAt, Bonus } pendant une reproduction
	Quests = { Day = 0, Daily = {}, Week = 0, Weekly = {}, Story = 1, StoryProgress = 0, Achievements = {} },
	Incubators = {}, -- ["1"] = { EggType, StartTime, HatchTime }
	Eggs = {}, -- [uid] = { EggType, Source }
	Fish = {}, -- [uid] = { Species, Mutation, Weight, Grown, GrowingSince, Location, Locked, Nickname }
	Index = {}, -- [Species] = { Discovered, Mutations }
	Daily = { Streak = 0, LastClaimDay = 0, WheelFreeDay = 0, ExtraSpins = 0, FeaturedDay = 0 },
	Shop = { Cycle = 0, Bought = {} }, -- achats du réassort en cours : [EggType] = quantité
	Fishing = { Rod = "Bamboo", Baits = {} },
	Codes = {}, -- [CODE] = horodatage d'utilisation
	Boosts = { LuckUntil = 0 },
	Wreck = { OxygenLevel = 1, Keys = 0, ChestCooldowns = {} }, -- [coffre] = horodatage où il revient
	Social = { Likes = {}, Visits = {}, LikesWeek = 0, LikesWeekId = 0, LikesTotal = 0 }, -- [UserId] = jour du dernier like / visite
	Passes = {}, -- [id du pass] = true
	Pet = "", -- uid du poisson porté en compagnon ("" = aucun)
	IndexClaims = {}, -- ["Lagoon:25"] = true : paliers de l'Index déjà récompensés
	LastOnline = 0,
	ProcessedReceipts = {},
	Settings = {},
	Stats = { EggsBought = 0, Hatched = 0, Sold = 0, Fished = 0, TidePicked = 0, Spins = 0, Legendary = 0, Bred = 0 },
}

-- Migrations : Migrations[v] transforme un profil de la version v-1 en version v.
-- Ajouter une entrée ici et augmenter Config.Data.SchemaVersion à chaque changement de format.
local Migrations = {
	[1] = function(_data)
		-- version de départ : rien à transformer
	end,
	[2] = function(_data)
		-- Phase 2 : seulement de nouveaux champs (Daily, Shop, Fishing, Codes), ajoutés par Reconcile
	end,
	[4] = function(_data)
		-- Phase 4 : nouveaux champs (décorations, reproduction, quêtes), ajoutés par Reconcile
	end,
	[5] = function(_data)
		-- Phase 5 : Social et Pet, ajoutés par Reconcile
	end,
	[3] = function(data)
		-- Phase 3 : poids des poissons (les anciens sont de poids moyen)
		for _, fish in data.Fish or {} do
			fish.Weight = fish.Weight or 1
		end
	end,
}

function DataService.migrate(data)
	local version = data.SchemaVersion or 0
	while version < DataConfig.SchemaVersion do
		version += 1
		Migrations[version](data)
		data.SchemaVersion = version
	end
end

local store = ProfileStore.New(DataConfig.StoreName, DataService.Template)
local profiles = {} -- [Player] = Profile
local syncQueued = {} -- [Player] = true

-- Classement visible dans la liste des joueurs.
local function setupLeaderstats(player: Player)
	local stats = Instance.new("Folder")
	stats.Name = "leaderstats"
	local coins = Instance.new("IntValue")
	coins.Name = "Pièces"
	coins.Parent = stats
	for _, name in { "Niveau", "Index" } do
		local value = Instance.new("IntValue")
		value.Name = name
		value.Parent = stats
	end
	stats.Parent = player
end

function DataService.load(player: Player)
	local profile = store:StartSessionAsync(DataConfig.KeyPrefix .. player.UserId, {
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
	DataService.migrate(profile.Data)
	profile:Reconcile() -- ajoute les champs des nouvelles versions du jeu

	-- LastOnline = heure de la dernière sauvegarde : sert au calcul hors ligne au retour.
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
			stats["Pièces"].Value = data.Coins
			stats.Niveau.Value = data.Level
			local species = 0
			for _ in data.Index do
				species += 1
			end
			stats.Index.Value = species
		end
		Net.fire("Sync", player, data, { serverTime = os.time() })
	end
end

-- Regroupe les changements proches en un seul envoi au client.
function DataService.changed(player: Player)
	if syncQueued[player] or not profiles[player] then
		return
	end
	syncQueued[player] = true
	task.delay(0.15, DataService.sync, player)
end

-- Sauvegarde immédiate (après un achat Robux ou un échange, plus tard).
function DataService.saveNow(player: Player)
	local profile = profiles[player]
	if profile and profile:IsActive() then
		profile:Save()
	end
end

function DataService.addCoins(player: Player, amount: number)
	local data = DataService.get(player)
	if not data or amount <= 0 then
		return
	end
	amount = math.floor(amount)
	data.Coins += amount
	data.TotalCoinsEarned += amount
	AnalyticsService.economy(player, "Source", "Coins", amount, data.Coins, "Gameplay")
	DataService.changed(player)
end

-- Faux (et rien ne change) si le joueur n'a pas assez de pièces.
function DataService.spendCoins(player: Player, amount: number): boolean
	local data = DataService.get(player)
	if not data or amount < 0 or data.Coins < amount then
		return false
	end
	data.Coins -= amount
	AnalyticsService.economy(player, "Sink", "Coins", amount, data.Coins, "Shop")
	DataService.changed(player)
	return true
end

-- Paramètres du joueur : seulement des booléens connus, tous facultatifs (absent = valeur par défaut).
-- WelcomeSeen : écran d'accueil déjà vu ; NotifyAsked : notifications déjà proposées une fois.
-- Ils vivent dans la table Settings qui existe déjà dans chaque profil : aucune migration nécessaire.
local SETTINGS = { Music = true, Effects = true, WelcomeSeen = true, NotifyAsked = true }
Net.handle("SaveSetting", function(player, key, value)
	local data = DataService.get(player)
	if not data or not SETTINGS[key] or type(value) ~= "boolean" then
		return { ok = false, reason = "Réglage inconnu." }
	end
	data.Settings[key] = value
	DataService.changed(player)
	return { ok = true }
end)

Players.PlayerRemoving:Connect(function(player)
	syncQueued[player] = nil
	local profile = profiles[player]
	if profile then
		profiles[player] = nil
		profile:EndSession()
	end
end)

return DataService
