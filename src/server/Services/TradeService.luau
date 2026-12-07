-- Échanges sécurisés (section 8.2), au Quai des Échanges, à partir du niveau 5.
-- Déroulé : invitation → chacun dépose jusqu'à 8 poissons/œufs → « Prêt » des deux → 5 s → « Confirmer » des deux.
-- Toute modification annule les validations. L'échange est atomique : tout est revérifié puis transféré
-- sans attente entre la vérification et le transfert, puis les deux profils sont sauvegardés.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Social = require(Shared.Config.Social)
local Growth = require(Shared.Growth)
local Layout = require(Shared.Layout)
local Net = require(Shared.Net)
local Util = require(Shared.Util)
local AquariumService = require(script.Parent.AquariumService)
local DataService = require(script.Parent.DataService)
local FishService = require(script.Parent.FishService)
local ProgressService = require(script.Parent.ProgressService)
local ShopService = require(script.Parent.ShopService)

local TradeService = {}

local Trade = Social.Trade
local trades = {} -- [Player] = échange en cours (le même objet pour les deux joueurs)
local invites = {} -- [Player invité] = { from = Player, at = os.clock() }

local function eligible(player: Player): string?
	local data = DataService.get(player)
	if not data then
		return "Patiente un instant."
	end
	if data.Level < Trade.Level then
		return "Les échanges sont débloqués au niveau " .. Trade.Level .. "."
	end
	if not Util.near(player, Layout.zone("TradeDock").Position, Trade.Radius) then
		return "Les échanges se font aux tables du Quai des Échanges."
	end
	if trades[player] then
		return "Tu es déjà en train d'échanger."
	end
	return nil
end

local function other(trade, player: Player): Player
	return if trade.a == player then trade.b else trade.a
end

-- Description d'une offre pour l'affichage (le client ne reçoit que des données de lecture).
local function describe(player: Player, offer)
	local data = DataService.get(player)
	local items = {}
	for _, uid in offer.Fish do
		local fish = data and data.Fish[uid]
		if fish then
			table.insert(items, { Kind = "Fish", Uid = uid, Species = fish.Species, Mutation = fish.Mutation, Weight = fish.Weight,
				Value = Growth.value(fish), Adult = Growth.isAdult(fish, os.time()) })
		end
	end
	for _, uid in offer.Eggs do
		local egg = data and data.Eggs[uid]
		if egg then
			table.insert(items, { Kind = "Egg", Uid = uid, EggType = egg.EggType, Species = egg.Species })
		end
	end
	return items
end

local function send(trade)
	for _, player in { trade.a, trade.b } do
		local partner = other(trade, player)
		Net.fire("TradeState", player, {
			Partner = partner.DisplayName,
			Mine = describe(player, trade.offers[player]),
			Theirs = describe(partner, trade.offers[partner]),
			ReadyMe = trade.ready[player] == true, ReadyThem = trade.ready[partner] == true,
			ConfirmIn = if trade.confirmAt then math.max(0, trade.confirmAt - os.clock()) else nil,
			ConfirmedMe = trade.confirmed[player] == true, ConfirmedThem = trade.confirmed[partner] == true,
		})
	end
end

local function finish(trade, reason: string?)
	if trade.closed then
		return
	end
	trade.closed = true
	for _, player in { trade.a, trade.b } do
		if trades[player] == trade then
			trades[player] = nil
		end
		if player.Parent == Players then
			Net.fire("TradeState", player, nil)
			if reason then
				Net.notify(player, reason, "info")
			end
		end
	end
end

local function resetValidation(trade)
	table.clear(trade.ready)
	table.clear(trade.confirmed)
	trade.confirmAt = nil
end

-- Vérifie qu'une offre appartient toujours à son joueur (poissons non verrouillés).
local function valid(player: Player, offer): boolean
	local data = DataService.get(player)
	if not data then
		return false
	end
	for _, uid in offer.Fish do
		local fish = data.Fish[uid]
		if not fish or fish.Locked then
			return false
		end
	end
	for _, uid in offer.Eggs do
		if not data.Eggs[uid] then
			return false
		end
	end
	return true
end

-- Retire l'offre de from et la donne à to. Aucun appel qui attend ici (atomicité).
local function transfer(from: Player, to: Player, offer, now: number)
	local fromData, toData = DataService.get(from), DataService.get(to)
	local log = {}
	for _, uid in offer.Fish do
		local fish = fromData.Fish[uid]
		fromData.Fish[uid] = nil
		AquariumService.publishFish(from, uid, nil)
		-- Le poisson arrive dans l'inventaire (croissance en pause), avec son âge, sa mutation et son poids.
		FishService.add(to, fish.Species, "Inventory", now, Growth.age(fish, now), { Mutation = fish.Mutation, Weight = fish.Weight })
		table.insert(log, fish.Species .. (if fish.Mutation then "/" .. fish.Mutation else ""))
	end
	for _, uid in offer.Eggs do
		local egg = fromData.Eggs[uid]
		fromData.Eggs[uid] = nil
		local newUid = ShopService.giveEgg(to, egg.EggType, "Trade", true, egg.Species)
		toData.Eggs[newUid].Bonus = egg.Bonus
		table.insert(log, egg.EggType)
	end
	return log
end

-- Même vérification qu'à l'invitation, sans la règle « déjà en échange ».
local function eligibleAfter(player: Player): string?
	local data = DataService.get(player)
	if not data or player.Parent ~= Players then
		return "absent"
	end
	if not Util.near(player, Layout.zone("TradeDock").Position, Trade.Radius) then
		return "loin"
	end
	return nil
end

local function execute(trade)
	local a, b = trade.a, trade.b
	if eligibleAfter(a) or eligibleAfter(b) then
		finish(trade, "Échange annulé : un des joueurs s'est éloigné.")
		return
	end
	if not valid(a, trade.offers[a]) or not valid(b, trade.offers[b]) then
		finish(trade, "Échange annulé : une offre a changé.")
		return
	end
	trade.closed = true -- plus aucune action possible sur cet échange
	local now = os.time()
	local logA = transfer(a, b, trade.offers[a], now)
	local logB = transfer(b, a, trade.offers[b], now)
	trades[a], trades[b] = nil, nil
	-- Journal de l'échange (sortie serveur)
	print(string.format("[Échange] %d → %d : %s | %d → %d : %s", a.UserId, b.UserId, HttpService:JSONEncode(logA),
		b.UserId, a.UserId, HttpService:JSONEncode(logB)))
	for _, player in { a, b } do
		DataService.changed(player)
		Net.fire("TradeState", player, nil)
		Net.notify(player, "🤝 Échange réussi !", "success")
		ProgressService.add(player, "Trade")
	end
	DataService.saveNow(a)
	DataService.saveNow(b)
end

Net.handle("TradeInvite", function(player, userId)
	local target = type(userId) == "number" and Players:GetPlayerByUserId(userId)
	if not target or target == player then
		return { ok = false, reason = "Joueur introuvable." }
	end
	local problem = eligible(player)
	if problem then
		return { ok = false, reason = problem }
	end
	if eligible(target) then
		return { ok = false, reason = target.DisplayName .. " doit être au Quai des Échanges, niveau " .. Trade.Level .. ", et libre." }
	end
	invites[target] = { from = player, at = os.clock() }
	Net.fire("TradeInvited", target, player.UserId, player.DisplayName)
	return { ok = true }
end)

Net.handle("TradeAccept", function(player, userId)
	local invite = invites[player]
	if not invite or invite.from.UserId ~= userId or os.clock() - invite.at > Trade.InviteSeconds then
		return { ok = false, reason = "Cette invitation a expiré." }
	end
	invites[player] = nil
	local from = invite.from
	local problem = eligible(player) or (if from.Parent == Players then eligible(from) else "Ce joueur est parti.")
	if problem then
		return { ok = false, reason = problem }
	end
	local trade = {
		a = from, b = player,
		offers = { [from] = { Fish = {}, Eggs = {} }, [player] = { Fish = {}, Eggs = {} } },
		ready = {}, confirmed = {}, confirmAt = nil, closed = false,
	}
	trades[from], trades[player] = trade, trade
	send(trade)
	return { ok = true }
end)

-- Liste de chaînes uniques (uids), ou nil si le format est mauvais.
local function uidList(value)
	if type(value) ~= "table" then
		return nil
	end
	local seen, list = {}, {}
	for _, uid in value do
		if type(uid) ~= "string" or seen[uid] then
			return nil
		end
		seen[uid] = true
		table.insert(list, uid)
	end
	return list
end

Net.handle("TradeOffer", function(player, fishUids, eggUids)
	local trade = trades[player]
	local fish, eggs = uidList(fishUids), uidList(eggUids)
	if not trade or trade.closed then
		return { ok = false, reason = "Aucun échange en cours." }
	end
	if not fish or not eggs or #fish + #eggs > Trade.MaxItems then
		return { ok = false, reason = Trade.MaxItems .. " objets au maximum." }
	end
	local offer = { Fish = fish, Eggs = eggs }
	if not valid(player, offer) then
		return { ok = false, reason = "Objet introuvable ou verrouillé (les favoris 🔒 ne s'échangent pas)." }
	end
	trade.offers[player] = offer
	resetValidation(trade) -- toute modification annule les validations
	send(trade)
	return { ok = true }
end)

Net.handle("TradeReady", function(player)
	local trade = trades[player]
	if not trade or trade.closed then
		return { ok = false, reason = "Aucun échange en cours." }
	end
	trade.ready[player] = true
	if trade.ready[trade.a] and trade.ready[trade.b] then
		trade.confirmAt = os.clock() + Trade.ConfirmDelay
	end
	send(trade)
	return { ok = true }
end)

Net.handle("TradeConfirm", function(player)
	local trade = trades[player]
	if not trade or trade.closed then
		return { ok = false, reason = "Aucun échange en cours." }
	end
	if not trade.confirmAt or os.clock() < trade.confirmAt then
		return { ok = false, reason = "Attends la fin du compte à rebours." }
	end
	trade.confirmed[player] = true
	if trade.confirmed[trade.a] and trade.confirmed[trade.b] then
		execute(trade)
	else
		send(trade)
	end
	return { ok = true }
end)

Net.handle("TradeCancel", function(player)
	local trade = trades[player]
	if trade then
		finish(trade, player.DisplayName .. " a annulé l'échange.")
	end
	return { ok = true }
end)

Players.PlayerRemoving:Connect(function(player)
	invites[player] = nil
	local trade = trades[player]
	if trade then
		finish(trade, "Échange annulé : " .. player.DisplayName .. " est parti.")
	end
end)

return TradeService
