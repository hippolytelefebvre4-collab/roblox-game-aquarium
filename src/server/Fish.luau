-- Poissons : achat d'œuf, éclosion et croissance visibles dans l'aquarium, vente.
-- La croissance se calcule avec Growth (horodatages). Ici, un seul task.delay par poisson,
-- jusqu'au prochain changement de stade, pour mettre à jour le modèle. Aucune boucle permanente.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Growth = require(ReplicatedStorage.Shared.Growth)
local Economy = require(script.Parent.Economy)
local PlayerData = require(script.Parent.PlayerData)
local Tanks = require(script.Parent.Tanks)

local Fish = {}

local function count(t): number
	local n = 0
	for _ in t do
		n += 1
	end
	return n
end

-- Règles d'achat et de vente, sans effet : renvoient la raison du refus, ou nil si c'est permis.
-- Séparées pour être testées dans SelfCheck.
function Fish.cannotBuy(data, speciesId, hasTank: boolean): string?
	local species = type(speciesId) == "string" and Config.SpeciesById[speciesId]
	if not species then
		return "Espèce inconnue."
	elseif not hasTank then
		return "Tu n'as pas d'aquarium."
	elseif count(data.fish) >= Config.TankCapacity then
		return "Ton aquarium est plein. Vends un poisson adulte."
	elseif data.coins < species.eggPrice then
		return "Pas assez de pièces."
	end
	return nil
end

function Fish.cannotSell(data, fishId, now: number): string?
	local fish = type(fishId) == "string" and data.fish[fishId]
	if not fish then
		return "Ce poisson ne t'appartient pas."
	elseif not Growth.isAdult(fish, now) then
		return "Ce poisson n'est pas encore adulte."
	end
	return nil
end

-- Range les poissons dans l'eau : 3 colonnes x 2 rangées, par ordre d'achat. Les œufs reposent sur le gravier.
local function layout(tank)
	local parts = tank.fishFolder:GetChildren()
	table.sort(parts, function(a, b)
		return tonumber(a.Name) < tonumber(b.Name)
	end)
	local water = Tanks.WaterSize
	for i, part in parts do
		local col, row = (i - 1) % 3, (i - 1) // 3
		local x = (col - 1) * water.X / 3.2
		local z = if row == 0 then -water.Z / 5 else water.Z / 5
		local y = if part:GetAttribute("Stage") == "egg"
			then -water.Y / 2 + 0.4 + part.Size.Y / 2
			else (if row == 0 then -1 else 1.5)
		part.CFrame = tank.waterCFrame * CFrame.new(x, y, z)
	end
end

-- Crée ou met à jour le modèle placeholder d'un poisson selon son stade actuel.
local function render(player: Player, id: string)
	local data = PlayerData.get(player)
	local tank = Tanks.get(player)
	local fish = data and data.fish[id]
	if not tank or not fish then
		return
	end
	local now = os.time()
	local stage = Growth.stage(fish, now)
	local species = Config.SpeciesById[fish.species]

	local part = tank.fishFolder:FindFirstChild(id)
	if not part then
		part = Instance.new("Part")
		part.Name = id
		part.Anchored = true
		part.CanCollide = false
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere -- la sphère s'étire à la taille de la pièce : ovale
		mesh.Parent = part
		part:SetAttribute("FishId", id)
		part:SetAttribute("Species", fish.species)
		part:SetAttribute("OwnerUserId", player.UserId)
		part:SetAttribute("BornAt", fish.bornAt) -- le client calcule stade et temps restant avec Growth
		part.Parent = tank.fishFolder
	end
	if stage.id == "egg" then
		part.Size = Vector3.one * stage.size * 1.5
		part.Color = species.color:Lerp(Color3.new(1, 1, 1), 0.6)
	else
		part.Size = Vector3.new(2, 1.2, 0.6) * stage.size * 1.5
		part.Color = species.color
	end
	part:SetAttribute("Stage", stage.id)
	layout(tank)

	-- Prochaine mise à jour : au prochain stade seulement.
	local nextAt = Growth.nextStageAt(fish, now)
	if nextAt then
		task.delay(nextAt - now, function()
			local current = PlayerData.get(player)
			-- toujours le même poisson (pas vendu, joueur pas reparti) ?
			if current and current.fish[id] == fish then
				render(player, id)
			end
		end)
	end
end

-- À l'arrivée du joueur : affiche ses poissons. La croissance hors ligne est déjà comptée par Growth.
function Fish.spawnAll(player: Player, data)
	for id in data.fish do
		render(player, id)
	end
end

function Fish.buyEgg(player: Player, data, speciesId)
	local reason = Fish.cannotBuy(data, speciesId, Tanks.get(player) ~= nil)
	if reason then
		return { ok = false, reason = reason }
	end
	local species = Config.SpeciesById[speciesId]
	if not Economy.spend(player, species.eggPrice) then
		return { ok = false, reason = "Pas assez de pièces." }
	end
	local id = tostring(data.nextFishId)
	data.nextFishId += 1
	data.fish[id] = { species = speciesId, bornAt = os.time() }
	data.stats.bought += 1
	data.collection[speciesId] = true
	render(player, id)
	PlayerData.changed(player)
	return { ok = true }
end

function Fish.sellFish(player: Player, data, fishId)
	local reason = Fish.cannotSell(data, fishId, os.time())
	if reason then
		return { ok = false, reason = reason }
	end
	local species = Config.SpeciesById[data.fish[fishId].species]
	data.fish[fishId] = nil
	data.stats.sold += 1
	Economy.earn(player, species.sellPrice)
	local tank = Tanks.get(player)
	local part = tank and tank.fishFolder:FindFirstChild(fishId)
	if part then
		part:Destroy()
		layout(tank)
	end
	return { ok = true, amount = species.sellPrice }
end

return Fish
