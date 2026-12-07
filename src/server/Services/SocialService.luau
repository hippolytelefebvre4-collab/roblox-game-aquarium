-- Social (section 8) : visites, « J'aime », surnoms filtrés, compagnon, titre au-dessus de la tête.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextService = game:GetService("TextService")

local Shared = ReplicatedStorage.Shared
local FishConfig = require(Shared.Config.Fish)
local Rarities = require(Shared.Config.Rarities)
local Social = require(Shared.Config.Social)
local Growth = require(Shared.Growth)
local Net = require(Shared.Net)
local Util = require(Shared.Util)
local AquariumService = require(script.Parent.AquariumService)
local ClockService = require(script.Parent.ClockService)
local DataService = require(script.Parent.DataService)
local ProgressService = require(script.Parent.ProgressService)

local SocialService = {}

local function week(now: number): number
	return (Util.day(now) + 3) // 7 -- semaines du lundi au dimanche (UTC)
end

-- « J'aime » de la semaine (remis à zéro chaque lundi).
function SocialService.weeklyLikes(data, now: number): number
	return if data.Social.LikesWeekId == week(now) then data.Social.LikesWeek else 0
end

---------------------------------------------------------------- Visites

Net.handle("VisitPlot", function(player, userId)
	local data = DataService.get(player)
	local owner = type(userId) == "number" and Players:GetPlayerByUserId(userId)
	local plot = owner and AquariumService.get(owner)
	if not data or not plot or not player.Character then
		return { ok = false, reason = "Cet aquarium n'est pas disponible." }
	end
	player.Character:PivotTo(AquariumService.entrance(plot))
	if owner == player then
		return { ok = true }
	end
	local today = Util.day(os.time())
	local key = tostring(userId)
	if data.Social.Visits[key] ~= today then
		data.Social.Visits[key] = today
		DataService.addCoins(player, Social.VisitBonus)
		ProgressService.add(player, "VisitPlot")
	end
	return { ok = true, owner = owner.DisplayName }
end)

local function like(player: Player, plot)
	local owner = plot.owner
	local data, ownerData = DataService.get(player), owner and DataService.get(owner)
	if not data or not ownerData then
		return
	end
	if owner == player then
		Net.notify(player, "Tu ne peux pas aimer ton propre aquarium 😄", "info")
		return
	end
	local now = os.time()
	local key = tostring(owner.UserId)
	if data.Social.Likes[key] == Util.day(now) then
		Net.notify(player, "Tu as déjà aimé cet aquarium aujourd'hui.", "info")
		return
	end
	data.Social.Likes[key] = Util.day(now)
	local social = ownerData.Social
	if social.LikesWeekId ~= week(now) then
		social.LikesWeekId, social.LikesWeek = week(now), 0
	end
	social.LikesWeek += 1
	social.LikesTotal += 1
	DataService.changed(owner)
	Net.notify(player, "❤️ Tu as aimé l'aquarium de " .. owner.DisplayName .. " !", "success")
	Net.notify(owner, "❤️ " .. player.DisplayName .. " a aimé ton aquarium !", "reward")
	ProgressService.add(player, "Like")
end

---------------------------------------------------------------- Surnoms

Net.handle("RenameFish", function(player, uid, text)
	local data = DataService.get(player)
	local fish = data and type(uid) == "string" and data.Fish[uid]
	if not fish or type(text) ~= "string" then
		return { ok = false, reason = "Ce poisson ne t'appartient pas." }
	end
	text = text:gsub("%s+", " "):match("^%s*(.-)%s*$")
	if utf8.len(text) == nil or utf8.len(text) > Social.NicknameMax then
		return { ok = false, reason = "Surnom trop long (" .. Social.NicknameMax .. " caractères max)." }
	end
	if text == "" then
		fish.Nickname = nil
	else
		-- Le surnom est visible par tout le serveur : filtre « broadcast ».
		local ok, filtered = pcall(function()
			return TextService:FilterStringAsync(text, player.UserId):GetNonChatStringForBroadcastAsync()
		end)
		if not ok then
			return { ok = false, reason = "Filtre indisponible, réessaie plus tard." }
		end
		if not data.Fish[uid] then
			return { ok = false, reason = "Ce poisson ne t'appartient plus." } -- vendu ou échangé pendant le filtrage
		end
		fish.Nickname = filtered
	end
	AquariumService.publishFish(player, uid, fish)
	DataService.changed(player)
	return { ok = true, nickname = fish.Nickname }
end)

---------------------------------------------------------------- Compagnon

-- Affiche (ou retire) le compagnon : attributs du joueur lus par tous les clients.
function SocialService.refreshPet(player: Player)
	local data = DataService.get(player)
	local fish = data and data.Fish[data.Pet]
	if data and not fish then
		data.Pet = ""
	end
	player:SetAttribute("PetSpecies", fish and fish.Species)
	player:SetAttribute("PetMutation", fish and fish.Mutation)
end

Net.handle("EquipPet", function(player, uid)
	local data = DataService.get(player)
	if not data then
		return { ok = false, reason = "Patiente un instant." }
	end
	if uid == nil or uid == data.Pet then
		data.Pet = ""
	else
		local fish = type(uid) == "string" and data.Fish[uid]
		if not fish then
			return { ok = false, reason = "Ce poisson ne t'appartient pas." }
		end
		if Rarities.ById[FishConfig.ById[fish.Species].rarity].order < Rarities.ById[Social.PetMinRarity].order then
			return { ok = false, reason = "Seuls les poissons rares ou mieux peuvent t'accompagner." }
		end
		if not Growth.isAdult(fish, os.time()) then
			return { ok = false, reason = "Ton compagnon doit être adulte." }
		end
		data.Pet = uid
	end
	SocialService.refreshPet(player)
	DataService.changed(player)
	return { ok = true }
end)

---------------------------------------------------------------- Titre au-dessus de la tête

local function titleOf(data): (string, Color3)
	local color = Social.RebirthColors[math.min(data.Rebirths + 1, #Social.RebirthColors)]
	if data.Rebirths > 0 then
		return Social.RebirthTitle .. (if data.Rebirths > 1 then " ×" .. data.Rebirths else ""), color
	end
	local title = Social.LevelTitles[1].title
	for _, entry in Social.LevelTitles do
		if data.Level >= entry.level then
			title = entry.title
		end
	end
	return title, color
end

local function overhead(player: Player)
	local data = DataService.get(player)
	local head = player.Character and player.Character:FindFirstChild("Head")
	if not data or not head then
		return
	end
	local gui = head:FindFirstChild("Overhead")
	if not gui then
		gui = Instance.new("BillboardGui")
		gui.Name = "Overhead"
		gui.Size = UDim2.fromOffset(220, 50)
		gui.StudsOffset = Vector3.new(0, 2.6, 0)
		gui.MaxDistance = 90
		for i, name in { "PlayerName", "Title" } do
			local label = Instance.new("TextLabel")
			label.Name = name
			label.BackgroundTransparency = 1
			label.Size = UDim2.new(1, 0, 0.5, 0)
			label.Position = UDim2.fromScale(0, (i - 1) * 0.5)
			label.Font = Enum.Font.FredokaOne
			label.TextScaled = true
			label.TextStrokeTransparency = 0.4
			label.Parent = gui
		end
		gui.Parent = head
		local humanoid = player.Character:FindFirstChildOfClass("Humanoid")
		if humanoid then
			humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None -- remplacé par notre nom coloré
		end
	end
	local title, color = titleOf(data)
	gui.PlayerName.Text = player.DisplayName
	gui.PlayerName.TextColor3 = color
	gui.Title.Text = (if data.Passes.VIP then "👑 VIP · " else "") .. title .. " · Niv. " .. data.Level
	gui.Title.TextColor3 = Color3.fromRGB(255, 230, 150)
end

-- Une fois par seconde : coût négligeable (8 joueurs, textes inchangés la plupart du temps).
ClockService.onTick(function(player, data)
	overhead(player)
	if data.Pet ~= "" and not data.Fish[data.Pet] then
		SocialService.refreshPet(player) -- compagnon vendu ou échangé
	end
end)

---------------------------------------------------------------- Branchements

function SocialService.init()
	for _, plot in AquariumService.all() do
		plot.model:FindFirstChild("LikePrompt", true).Triggered:Connect(function(player)
			like(player, plot)
		end)
	end
end

function SocialService.onLoaded(player: Player)
	SocialService.refreshPet(player)
end

return SocialService
