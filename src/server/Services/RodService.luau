-- Cannes : achat et équipement validés ici (prix lu dans GameConfig), et canne en main (Tool) à chaque apparition.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local GameConfig = require(Shared.GameConfig)
local Net = require(Shared.Net)
local RodModel = require(Shared.RodModel)
local DataService = require(script.Parent.DataService)

local RodService = {}

-- Tenue en main : la poignée (axe Y de la canne) dans la paume, la canne pointée vers l'avant et le haut.
-- Le blank suit l'axe +X propre de la poignée (cylindre dressé) : Rz(-90) le ramène sur Y,
-- puis 50° autour de X le penche vers l'avant et le haut (≈ 40° au-dessus de l'horizontale, bras au repos).
local GRIP = CFrame.new(0, -0.35, 0) * CFrame.Angles(0, 0, math.rad(-90)) * CFrame.Angles(math.rad(50), 0, 0)

-- Canne dans le sac du joueur (outil sans script : le client gère lancer, animations et effets).
function RodService.giveRod(player: Player)
	local data = DataService.get(player)
	local backpack = player:FindFirstChildOfClass("Backpack")
	if not data or not backpack then
		return
	end
	local wasEquipped = false
	for _, container in { backpack, player.Character } do
		local old = container and container:FindFirstChild("FishingRod")
		if old then
			wasEquipped = wasEquipped or container == player.Character
			old:Destroy()
		end
	end
	local rod = GameConfig.RodsById[data.Rod]
	local tool = Instance.new("Tool")
	tool.Name = "FishingRod"
	tool.ToolTip = rod.name
	tool.CanBeDropped = false
	tool.Grip = GRIP
	tool:SetAttribute("Rod", rod.id)
	local model = RodModel.build(rod.id)
	RodModel.weld(model)
	for _, child in model:GetChildren() do
		child.Parent = tool
	end
	model:Destroy()
	tool.Parent = backpack
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if wasEquipped and humanoid then
		humanoid:EquipTool(tool)
	end
end

Net.handle("BuyRod", function(player, rodId)
	local data = DataService.get(player)
	local rod = type(rodId) == "string" and GameConfig.RodsById[rodId]
	if not data or not rod then
		return { ok = false, reason = "Canne inconnue." }
	end
	if data.Rods[rod.id] then
		return { ok = false, reason = "Tu as déjà cette canne." }
	end
	if not DataService.spendCoins(player, rod.price) then
		return { ok = false, reason = "Pas assez de pièces." }
	end
	data.Rods[rod.id] = true
	data.Rod = rod.id -- une canne achetée est équipée tout de suite
	RodService.giveRod(player)
	return { ok = true }
end)

Net.handle("EquipRod", function(player, rodId)
	local data = DataService.get(player)
	if not data or type(rodId) ~= "string" or not data.Rods[rodId] or not GameConfig.RodsById[rodId] then
		return { ok = false, reason = "Tu n'as pas cette canne." }
	end
	data.Rod = rodId
	DataService.changed(player)
	RodService.giveRod(player)
	return { ok = true }
end)

local function onPlayer(player: Player)
	player.CharacterAdded:Connect(function()
		task.wait(0.3) -- le sac est recréé après le personnage
		RodService.giveRod(player)
	end)
end
Players.PlayerAdded:Connect(onPlayer)
for _, player in Players:GetPlayers() do -- arrivé avant le démarrage du service : il perdait sa canne en réapparaissant
	onPlayer(player)
end

return RodService
