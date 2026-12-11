-- Revenu passif : chaque seconde, le serveur crédite (poissons placés × multiplicateur du niveau d'aquarium).
-- Hors ligne : OfflineRate du revenu, plafonné à OfflineCapHours, crédité au retour (écran « pendant ton absence »).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local GameConfig = require(Shared.GameConfig)
local Net = require(Shared.Net)
local Odds = require(Shared.Odds)
local DataService = require(script.Parent.DataService)

local IncomeService = {}

local remainder = {} -- [Player] = fraction de pièce pas encore créditée

function IncomeService.start()
	task.spawn(function()
		while true do
			task.wait(1)
			for player in DataService.players() do
				local data = DataService.get(player)
				local rate = data and Odds.aquariumIncome(data) or 0
				if rate > 0 then
					local total = (remainder[player] or 0) + rate
					local whole = math.floor(total)
					remainder[player] = total - whole
					DataService.addIncome(player, whole)
				end
			end
		end
	end)
end

-- À l'arrivée : revenu hors ligne. Envoie l'écran « pendant ton absence » s'il y a quelque chose à montrer.
function IncomeService.catchUp(player: Player, data)
	local now = os.time()
	if data.LastOnline <= 0 or now <= data.LastOnline then
		return
	end
	local away = now - data.LastOnline
	local counted = math.min(away, GameConfig.Economy.OfflineCapHours * 3600)
	local earned = math.floor(Odds.aquariumIncome(data) * counted * GameConfig.Economy.OfflineRate)
	if earned >= 1 then
		DataService.addCoins(player, earned)
		Net.fire("Away", player, { seconds = away, coins = earned, capped = away > counted })
	end
end

Players.PlayerRemoving:Connect(function(player)
	remainder[player] = nil
end)

return IncomeService
