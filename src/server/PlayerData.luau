-- Chargement / sauvegarde des données joueur avec DataStoreService (repris de Car Wash Tycoon).
-- - Plusieurs tentatives avec attente croissante en cas d'erreur.
-- - Si le chargement échoue, la session n'est jamais sauvegardée (pour ne pas écraser les vraies données).
-- - Sauvegarde automatique, à la déconnexion et à la fermeture du serveur.
-- - Verrou de session : un seul serveur à la fois peut écrire les données d'un joueur.

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(script.Parent.Net)

local PlayerData = {}

local TEMPLATE = {
	version = 1,
	coins = Config.StartCoins,
	nextFishId = 1,
	fish = {}, -- [id texte] = { species, bornAt } ; clés en texte pour le DataStore
	stats = { bought = 0, sold = 0, earned = 0 },
	lastOnline = 0, -- heure de la dernière sauvegarde
	-- Prévus pour la suite, vides pour l'instant :
	decorations = {},
	collection = {}, -- espèces déjà obtenues
	passes = {}, -- Game Pass possédés
	receipts = {}, -- achats Robux déjà livrés
}

-- Un verrou plus vieux que ça vient d'un serveur planté. L'autosave le rafraîchit.
local LOCK_TIMEOUT = 120

local okStore, store = pcall(function()
	return DataStoreService:GetDataStore(Config.DataStoreName)
end)
if not okStore then
	warn("[PlayerData] DataStore indisponible :", store)
	store = nil
end

local sessions = {} -- [Player] = { data, canSave, syncQueued }

-- Infos envoyées avec chaque Sync (défini par Game).
PlayerData.metaProvider = function(_player)
	return {}
end

local function deepCopy(t)
	local copy = {}
	for k, v in t do
		copy[k] = if type(v) == "table" then deepCopy(v) else v
	end
	return copy
end

-- Ajoute les champs manquants (nouvelles versions du jeu) sans toucher aux existants.
local function reconcile(data, template)
	for k, v in template do
		if data[k] == nil then
			data[k] = if type(v) == "table" then deepCopy(v) else v
		elseif type(v) == "table" and type(data[k]) == "table" and next(v) ~= nil then
			reconcile(data[k], v)
		end
	end
	return data
end

-- En Studio sans accès aux API, inutile d'insister : une seule tentative.
local MAX_ATTEMPTS = if RunService:IsStudio() then 1 else 4

local function withRetries(label: string, fn)
	local lastErr
	for attempt = 1, MAX_ATTEMPTS do
		local ok, result = pcall(fn)
		if ok then
			return true, result
		end
		lastErr = result
		warn(string.format("[PlayerData] %s échoué (tentative %d) : %s", label, attempt, tostring(result)))
		if attempt < MAX_ATTEMPTS then
			task.wait(2 ^ attempt)
		end
	end
	return false, lastErr
end

-- Vrai si un autre serveur tient encore le verrou.
function PlayerData.lockedByOther(lock, now: number, jobId: string): boolean
	return lock ~= nil and lock.jobId ~= jobId and now - lock.time < LOCK_TIMEOUT
end

local function key(player: Player): string
	return Config.SaveKeyPrefix .. player.UserId
end

local function setupLeaderstats(player: Player)
	local stats = Instance.new("Folder")
	stats.Name = "leaderstats"
	local coins = Instance.new("IntValue")
	coins.Name = "Pièces"
	coins.Parent = stats
	stats.Parent = player
end

local function updateLeaderstats(player: Player, data)
	local stats = player:FindFirstChild("leaderstats")
	if stats then
		stats["Pièces"].Value = data.coins
	end
end

function PlayerData.load(player: Player)
	local data, canSave = nil, false
	if store then
		-- Si le joueur vient d'un autre serveur, on attend qu'il ait fini de sauvegarder (30 s max).
		for attempt = 1, 6 do
			local locked = false
			local ok, result = withRetries("Chargement de " .. player.Name, function()
				return store:UpdateAsync(key(player), function(old)
					old = old or {}
					locked = attempt < 6 and PlayerData.lockedByOther(old.lock, os.time(), game.JobId)
					if locked then
						return nil -- n'écrit rien
					end
					old.lock = { jobId = game.JobId, time = os.time() }
					return old
				end)
			end)
			if not ok then
				break
			end
			if not locked then
				data = result
				canSave = true
				break
			end
			task.wait(5)
			if not player.Parent then
				return nil
			end
		end
	end
	if type(data) == "table" then
		data.lock = nil
	else
		data = deepCopy(TEMPLATE)
	end
	reconcile(data, TEMPLATE)
	if not player.Parent then
		return nil
	end
	sessions[player] = { data = data, canSave = canSave, syncQueued = false }
	setupLeaderstats(player)
	updateLeaderstats(player, data)
	if not canSave then
		task.delay(3, function()
			if player.Parent then
				Net.notify(player, "Sauvegarde indisponible : ta progression de cette session ne sera pas enregistrée.", "warning")
			end
		end)
	end
	return data
end

function PlayerData.get(player: Player)
	local session = sessions[player]
	return session and session.data
end

function PlayerData.sync(player: Player)
	local session = sessions[player]
	if not session then
		return
	end
	session.syncQueued = false
	updateLeaderstats(player, session.data)
	Net.Sync:FireClient(player, session.data, PlayerData.metaProvider(player))
end

-- Regroupe les changements proches en un seul envoi au client.
function PlayerData.changed(player: Player)
	local session = sessions[player]
	if not session or session.syncQueued then
		return
	end
	session.syncQueued = true
	task.delay(0.15, PlayerData.sync, player)
end

-- release = true : dernière sauvegarde, on rend le verrou.
function PlayerData.save(player: Player, release: boolean?): boolean
	local session = sessions[player]
	if not session or not session.canSave or not store then
		return false
	end
	session.data.lastOnline = os.time()
	local snapshot = deepCopy(session.data)
	snapshot.lock = if release then nil else { jobId = game.JobId, time = os.time() }
	local lost = false
	local ok = withRetries("Sauvegarde de " .. player.Name, function()
		store:UpdateAsync(key(player), function(old)
			-- un autre serveur a repris le joueur : on n'écrase surtout pas ses données
			lost = old ~= nil and old.lock ~= nil and old.lock.jobId ~= game.JobId
			return if lost then nil else snapshot
		end)
	end)
	if lost then
		warn("[PlayerData] verrou perdu pour " .. player.Name .. " : sauvegarde annulée")
		session.canSave = false
		return false
	end
	return ok
end

function PlayerData.release(player: Player)
	if sessions[player] then
		PlayerData.save(player, true)
		sessions[player] = nil
	end
end

-- Sauvegarde automatique périodique
task.spawn(function()
	while true do
		task.wait(Config.AutosaveInterval)
		for player in sessions do
			task.spawn(PlayerData.save, player)
		end
	end
end)

-- Fermeture du serveur : sauvegarde de tout le monde en parallèle
game:BindToClose(function()
	local pending = 0
	for player in sessions do
		pending += 1
		task.spawn(function()
			PlayerData.save(player, true)
			pending -= 1
		end)
	end
	local start = os.clock()
	while pending > 0 and os.clock() - start < 25 do
		task.wait(0.2)
	end
end)

Players.PlayerRemoving:Connect(PlayerData.release)

return PlayerData
