-- Point d'entrée serveur : démarre les services et gère l'arrivée des joueurs.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Services = script.Services
local AquariumService = require(Services.AquariumService)
local ClockService = require(Services.ClockService)
local DataService = require(Services.DataService)
local EggService = require(Services.EggService)
local FishService = require(Services.FishService)
local IncomeService = require(Services.IncomeService)
local MapService = require(Services.MapService)
require(Services.ShopService)
require(Services.RewardService)
local FishingService = require(Services.FishingService)
local TidePoolService = require(Services.TidePoolService)
require(Services.WheelService)
require(Services.DailyService)
require(Services.CodesService)
require(Services.WorldService)
require(Services.IndexService)
local WreckService = require(Services.WreckService)
require(Services.UpgradeService)
require(Services.LevelService)
local DecorationService = require(Services.DecorationService)
require(Services.BreedingService)
require(Services.RebirthService)
local QuestService = require(Services.QuestService)
local SocialService = require(Services.SocialService)
require(Services.TradeService)
local LeaderboardService = require(Services.LeaderboardService)
local EventService = require(Services.EventService)
local MonetizationService = require(Services.MonetizationService)
require(Services.AnalyticsService)
local Shared = game:GetService("ReplicatedStorage").Shared
local Dev = require(Shared.Config.Dev)
local Growth = require(Shared.Growth)
local Net = require(Shared.Net)

if RunService:IsStudio() then
	require(script.SelfCheck)()
end

MapService.build()
AquariumService.build()
TidePoolService.init()
WreckService.init()
IncomeService.init()
SocialService.init()
LeaderboardService.init()
EventService.init()

-- Écran « Pendant ton absence… » : ce qui a éclos, grandi et été gagné.
local function welcome(player: Player, data, hatched: { string }, earned: number)
	local lastOnline = data.LastOnline
	if lastOnline <= 0 then
		return -- première visite
	end
	local now = os.time()
	local grown = 0
	for _, fish in data.Fish do
		if Growth.isAdult(fish, now) and not Growth.isAdult(fish, lastOnline) then
			grown += 1
		end
	end
	if #hatched > 0 or grown > 0 or earned >= 1 then
		Net.fire("Welcome", player, { Away = now - lastOnline, Hatched = hatched, Grown = grown, Coins = math.floor(earned) })
	end
end

local function onPlayerAdded(player: Player)
	local data = DataService.load(player)
	if not data then
		return
	end
	if AquariumService.assign(player) then
		FishService.publishAll(player, data)
		DecorationService.render(player)
		QuestService.onLoaded(player, data)
		SocialService.onLoaded(player)
		MonetizationService.onLoaded(player, data)
		if RunService:IsStudio() and Dev.ReceiptTest then
			MonetizationService.receiptTest(player)
		end
		local hatched = EggService.catchUp(player, data)
		local earned = IncomeService.catchUp(player, data)
		welcome(player, data, hatched, earned)
		-- Nouveau joueur (œuf de bienvenue pas encore posé) : il apparaît devant son aquarium, pas au port.
		local q = data.Quests
		if q.Story == 1 and q.StoryProgress == 0 and (data.Stats.Hatched or 0) == 0 then
			task.spawn(function()
				local character = player.Character or player.CharacterAdded:Wait()
				if character:WaitForChild("HumanoidRootPart", 10) then
					task.wait(0.3) -- laisse le spawn se terminer avant de déplacer
					AquariumService.sendHome(player)
				end
			end)
		end
	else
		-- ne devrait pas arriver si Game Settings limite le serveur à 8 joueurs
		Net.notify(player, "Plus de parcelle libre sur ce serveur.", "warning")
	end
	FishingService.giveRod(player)
	DataService.sync(player)
end

ClockService.start()
Players.PlayerAdded:Connect(onPlayerAdded)
for _, player in Players:GetPlayers() do
	task.spawn(onPlayerAdded, player)
end
