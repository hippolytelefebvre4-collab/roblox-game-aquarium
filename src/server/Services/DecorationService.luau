-- Décorations (sections 6.1 et 6.3) : achat à la Couveuse, pose sur les 12 emplacements de la parcelle.
-- Les décorations sont des formes simples (placeholders) construites par le serveur et nommées par leur id.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Decorations = require(Shared.Config.Decorations)
local MapConfig = require(Shared.Config.Map)
local Layout = require(Shared.Layout)
local Net = require(Shared.Net)
local Util = require(Shared.Util)
local AnalyticsService = require(script.Parent.AnalyticsService)
local AquariumService = require(script.Parent.AquariumService)
local DataService = require(script.Parent.DataService)
local ProgressService = require(script.Parent.ProgressService)

local DecorationService = {}

local SHAPES = { Ball = Enum.PartType.Ball, Block = Enum.PartType.Block, Cylinder = Enum.PartType.Cylinder }

-- Reconstruit les décorations posées sur la parcelle du joueur.
function DecorationService.render(player: Player)
	local data = DataService.get(player)
	local plot = AquariumService.get(player)
	if not data or not plot then
		return
	end
	local folder = plot.model:FindFirstChild("Decorations")
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = "Decorations"
		folder.Parent = plot.model
	end
	folder:ClearAllChildren()
	for slot, decoId in data.Aquarium.Decorations do
		local deco = Decorations.ById[decoId]
		if deco then
			local p = Instance.new("Part")
			p.Name = deco.id
			p.Anchored = true
			p.Shape = SHAPES[deco.shape]
			p.Size = if deco.shape == "Cylinder" then Vector3.new(deco.size.Y, deco.size.X, deco.size.Z) else deco.size
			p.Color = deco.color
			local base = Layout.decoration(plot.index, tonumber(slot)) * CFrame.new(0, deco.size.Y / 2, 0)
			p.CFrame = if deco.shape == "Cylinder" then base * CFrame.Angles(0, 0, math.rad(90)) else base
			if deco.light then
				local light = Instance.new("PointLight")
				light.Color = deco.color
				light.Range = 12
				light.Parent = p
			end
			p.Parent = folder
		end
	end
	AquariumService.refreshSign(player)
end

Net.handle("BuyDecoration", function(player, id)
	local data = DataService.get(player)
	local deco = type(id) == "string" and Decorations.ById[id]
	if not data or not deco or not deco.price then
		return { ok = false, reason = "Décoration inconnue." }
	end
	if not Util.near(player, Layout.zone("Hatchery").Position, MapConfig.ShopRadius) then
		return { ok = false, reason = "Va au coin décoration de la Couveuse." }
	end
	if deco.currency == "Pearls" then
		if data.Pearls < deco.price then
			return { ok = false, reason = "Pas assez de perles." }
		end
		data.Pearls -= deco.price
		AnalyticsService.economy(player, "Sink", "Pearls", deco.price, data.Pearls, "Shop", deco.id)
		DataService.changed(player)
	elseif not DataService.spendCoins(player, deco.price) then
		return { ok = false, reason = "Pas assez de pièces." }
	end
	data.DecorationsOwned[id] = (data.DecorationsOwned[id] or 0) + 1
	return { ok = true }
end)

local function nearOwnPlot(player: Player): boolean
	local plot = AquariumService.get(player)
	return plot ~= nil and Util.near(player, Layout.plot(plot.index).Position, 50)
end

Net.handle("PlaceDecoration", function(player, slot, id)
	local data = DataService.get(player)
	if not data or type(slot) ~= "number" or slot % 1 ~= 0 or slot < 1 or slot > Decorations.Slots then
		return { ok = false, reason = "Emplacement invalide." }
	end
	if type(id) ~= "string" or (data.DecorationsOwned[id] or 0) <= 0 then
		return { ok = false, reason = "Tu n'as pas cette décoration." }
	end
	if data.Aquarium.Decorations[tostring(slot)] then
		return { ok = false, reason = "Emplacement occupé." }
	end
	if not nearOwnPlot(player) then
		return { ok = false, reason = "Va sur ta parcelle pour décorer." }
	end
	data.DecorationsOwned[id] -= 1
	if data.DecorationsOwned[id] == 0 then
		data.DecorationsOwned[id] = nil
	end
	data.Aquarium.Decorations[tostring(slot)] = id
	DecorationService.render(player)
	DataService.changed(player)
	ProgressService.add(player, "Decorate")
	return { ok = true }
end)

Net.handle("RemoveDecoration", function(player, slot)
	local data = DataService.get(player)
	local key = type(slot) == "number" and tostring(slot)
	local id = data and key and data.Aquarium.Decorations[key]
	if not id then
		return { ok = false, reason = "Rien à retirer ici." }
	end
	if not nearOwnPlot(player) then
		return { ok = false, reason = "Va sur ta parcelle pour décorer." }
	end
	data.Aquarium.Decorations[key] = nil
	data.DecorationsOwned[id] = (data.DecorationsOwned[id] or 0) + 1
	DecorationService.render(player)
	DataService.changed(player)
	return { ok = true }
end)

return DecorationService
