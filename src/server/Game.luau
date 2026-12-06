-- Arrivée / départ des joueurs et routeur des demandes du client.
-- Le client n'envoie que des demandes (Remotes.Request). Chaque action vérifie tout côté serveur.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Growth = require(ReplicatedStorage.Shared.Growth)

local Fish = require(script.Parent.Fish)
local Net = require(script.Parent.Net)
local PlayerData = require(script.Parent.PlayerData)
local Tanks = require(script.Parent.Tanks)

local Game = {}

-- Anti-spam : délai minimum entre deux demandes d'un même joueur.
local MIN_GAP = 0.2

-- [nom] = function(player, data, arg) -> { ok = bool, reason = texte? }
local actions = {
	buyEgg = Fish.buyEgg, -- arg : id d'espèce
	sellFish = Fish.sellFish, -- arg : id du poisson
}

local lastRequest = {} -- [Player] = os.clock()

PlayerData.metaProvider = function(_player)
	return { serverTime = os.time() }
end

Net.Request.OnServerInvoke = function(player: Player, action, arg)
	local data = PlayerData.get(player)
	local handler = type(action) == "string" and actions[action]
	if not data or not handler then
		return { ok = false }
	end
	local now = os.clock()
	if now - (lastRequest[player] or 0) < MIN_GAP then
		return { ok = false, reason = "Doucement !" }
	end
	lastRequest[player] = now
	local ok, result = pcall(handler, player, data, arg)
	if not ok then
		warn("[Game] action " .. action .. " en erreur : " .. tostring(result))
		return { ok = false }
	end
	return result or { ok = true }
end

local function onPlayerAdded(player: Player)
	local data = PlayerData.load(player)
	if not data then
		return
	end
	local away = if data.lastOnline > 0 then os.time() - data.lastOnline else nil
	print(string.format("[Game] %s chargé : %d pièces, %s", player.Name, data.coins,
		if away then "dernière visite il y a " .. away .. " s" else "première visite"))
	if Tanks.assign(player) then
		Fish.spawnAll(player, data)
	else
		-- ne devrait pas arriver si Game Settings limite le serveur à Config.TankCount joueurs
		Net.notify(player, "Plus d'aquarium libre sur ce serveur.", "warning")
	end
	PlayerData.sync(player)

	-- Retour : la croissance hors ligne est déjà comptée par Growth. On le dit au joueur, ça donne envie de revenir.
	if data.lastOnline > 0 then
		local grown = 0
		for _, fish in data.fish do
			if Growth.isAdult(fish, os.time()) and not Growth.isAdult(fish, data.lastOnline) then
				grown += 1
			end
		end
		if grown > 0 then
			Net.notify(player, string.format("Pendant ton absence, %d poisson%s devenu%s adulte%s !", grown,
				if grown > 1 then "s sont" else " est", if grown > 1 then "s" else "", if grown > 1 then "s" else ""), "reward")
		end
	end
end

function Game.start()
	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerAdded, player)
	end
	Players.PlayerRemoving:Connect(function(player)
		lastRequest[player] = nil
	end)
end

return Game
