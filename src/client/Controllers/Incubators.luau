-- Couveuses côté client :
--   - active les prompts de SES couveuses libres et ouvre le choix de l'œuf ;
--   - dessine les œufs en incubation de toutes les parcelles (ils tremblent de plus en plus) ;
--   - joue l'animation d'éclosion quand le serveur annonce un poisson.

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage.Shared
local Eggs = require(Shared.Config.Eggs)
local FishConfig = require(Shared.Config.Fish)
local Mutations = require(Shared.Config.Mutations)
local Rarities = require(Shared.Config.Rarities)
local EggModel = require(Shared.EggModel)
local Format = require(Shared.Format)
local Growth = require(Shared.Growth)
local Layout = require(Shared.Layout)
local Net = require(Shared.Net)
local State = require(script.Parent.State)
local FX = require(script.Parent.FX)
local UI = require(script.Parent.UI)

local player = Players.LocalPlayer
local plotStates = ReplicatedStorage:WaitForChild("Plots")

local visuals = Instance.new("Folder")
visuals.Name = "ClientEggs"
visuals.Parent = workspace

-- Index de ma parcelle (nil tant qu'elle n'est pas attribuée).
local function myPlot(): number?
	for _, state in plotStates:GetChildren() do
		if state:GetAttribute("OwnerUserId") == player.UserId then
			return tonumber(state.Name)
		end
	end
	return nil
end

---------------------------------------------------------------- Choix de l'œuf

local picker = UI.window("Choisis un œuf à couver", UDim2.fromOffset(460, 380))
local pickerList = UI.make("ScrollingFrame", {
	Position = UDim2.fromOffset(12, 56), Size = UDim2.new(1, -24, 1, -68), BackgroundTransparency = 1,
	CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollBarThickness = 6,
}, picker)
UI.make("UIListLayout", { Padding = UDim.new(0, 8) }, pickerList)

local function openPicker(slot: number)
	for _, child in pickerList:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
	-- Regroupe les œufs du sac par type
	local byType = {}
	for uid, egg in State.data.Eggs do
		byType[egg.EggType] = byType[egg.EggType] or {}
		table.insert(byType[egg.EggType], uid)
	end
	if next(byType) == nil then
		UI.toast("Ton sac est vide : achète un œuf à la Couveuse !", "warning")
		return
	end
	for _, egg in Eggs.List do
		local uids = byType[egg.id]
		if uids then
			UI.button({
				Size = UDim2.new(1, -8, 0, 60), BackgroundColor3 = UI.Panel, TextSize = 22,
				Text = string.format("%s  ×%d  ·  %s", egg.name, #uids, Format.duration(egg.incubateSeconds / Growth.TimeScale)),
			}, pickerList, function()
				if UI.feedback(Net.request("PlaceEgg", slot, uids[1]), egg.name .. " mis à couver !") then
					UI.close(picker)
				end
			end)
		end
	end
	UI.open(picker)
end

ProximityPromptService.PromptTriggered:Connect(function(prompt)
	if prompt.Name == "IncubatorPrompt" then
		openPicker(prompt.Parent:GetAttribute("Slot"))
	end
end)

-- Active les prompts de mes couveuses débloquées et libres. Les parcelles arrivent par streaming :
-- on vérifie régulièrement plutôt que de supposer qu'elles sont chargées.
task.spawn(function()
	while true do
		local index = myPlot()
		local state = index and plotStates:FindFirstChild(tostring(index))
		local model = index and workspace:FindFirstChild("Plots") and workspace.Plots:FindFirstChild("Plot" .. index)
		local incubators = model and model:FindFirstChild("Incubators")
		if incubators and state then
			local unlocked = state:GetAttribute("Incubators") or 0
			for _, shell in incubators:GetChildren() do
				local slot = shell:GetAttribute("Slot")
				local prompt = shell:FindFirstChildOfClass("ProximityPrompt")
				if prompt then
					prompt.Enabled = slot <= unlocked and state.Incubators:FindFirstChild(tostring(slot)) == nil
				end
				for _, p in { shell, table.unpack(shell:GetChildren()) } do
					if p:IsA("BasePart") then
						p.Transparency = if slot <= unlocked then 0 else 0.85
					end
				end
			end
		end
		task.wait(0.5)
	end
end)

---------------------------------------------------------------- Œufs en incubation

local eggParts = {} -- [Folder d'état] = Part

local function makeEgg(entry: Folder, plotIndex: number)
	local egg = Eggs.ById[entry:GetAttribute("EggType")]
	if not egg then
		return
	end
	local base = Layout.incubator(plotIndex, tonumber(entry.Name)) * CFrame.new(0, 2.45, 0)
	local part = EggModel.build("Egg", base, egg.color, nil, egg.tier)
	part:SetAttribute("BaseCFrame", base)
	-- Compte à rebours au-dessus de l'œuf
	local gui = Instance.new("BillboardGui")
	gui.Name = "TimerGui"
	gui.Size = UDim2.fromOffset(110, 28)
	gui.StudsOffset = Vector3.new(0, 2.2, 0)
	gui.MaxDistance = 50
	local text = Instance.new("TextLabel")
	text.Size = UDim2.fromScale(1, 1)
	text.BackgroundTransparency = 1
	text.Font = UI.Font
	text.TextScaled = true
	text.TextColor3 = UI.White
	text.TextStrokeTransparency = 0.3
	text.Name = "Timer"
	text.Parent = gui
	gui.Parent = part
	part.Parent = visuals
	eggParts[entry] = part
end

local function watchPlot(state: Folder)
	local plotIndex = tonumber(state.Name)
	local incubators = state:WaitForChild("Incubators")
	for _, entry in incubators:GetChildren() do
		makeEgg(entry, plotIndex)
	end
	incubators.ChildAdded:Connect(function(entry)
		makeEgg(entry, plotIndex)
	end)
	incubators.ChildRemoved:Connect(function(entry)
		if eggParts[entry] then
			eggParts[entry]:Destroy()
			eggParts[entry] = nil
		end
	end)
end

for _, state in plotStates:GetChildren() do
	task.spawn(watchPlot, state)
end
plotStates.ChildAdded:Connect(watchPlot)

-- Tremblement de plus en plus fort à l'approche de l'éclosion.
RunService.RenderStepped:Connect(function()
	local now = State.now()
	local t = os.clock()
	for entry, part in eggParts do
		local start, hatch = entry:GetAttribute("StartTime"), entry:GetAttribute("HatchTime")
		if start and hatch then
			local progress = math.clamp((now - start) / math.max(1, hatch - start), 0, 1)
			local shake = if progress > 0.6 then (progress - 0.6) * 0.5 else 0
			part.CFrame = part:GetAttribute("BaseCFrame") * CFrame.Angles(0, 0, math.sin(t * 25) * shake)
			part.TimerGui.Timer.Text = if now >= hatch then "Éclosion…" else Format.duration(hatch - now)
		end
	end
end)

---------------------------------------------------------------- Éclosion

local banner = UI.make("TextLabel", {
	AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.3), Size = UDim2.fromOffset(600, 90),
	BackgroundTransparency = 1, TextSize = 46, TextStrokeTransparency = 0.2, Visible = false, ZIndex = 30, RichText = true,
}, UI.gui)
local bannerScale = UI.make("UIScale", {}, banner)

Net.on("Hatched", function(info)
	local species = FishConfig.ById[info.Species]
	local rarity = Rarities.ById[species.rarity]
	-- Flash de la couleur de la rareté sur la couveuse
	local index = myPlot()
	if index then
		local flash = Instance.new("Part")
		flash.Shape = Enum.PartType.Ball
		flash.Anchored = true
		flash.CanCollide = false
		flash.CanQuery = false
		flash.Material = Enum.Material.Neon
		flash.Color = rarity.color
		flash.Size = Vector3.new(2, 2, 2)
		flash.CFrame = Layout.incubator(index, info.Slot) * CFrame.new(0, 2.7, 0)
		flash.Parent = visuals
		TweenService:Create(flash, TweenInfo.new(0.6), { Size = Vector3.new(12, 12, 12), Transparency = 1 }):Play()
		task.delay(0.7, flash.Destroy, flash)
	end
	-- Nom et rareté en grand
	local mutation = info.Mutation and Mutations.ById[info.Mutation]
	banner.Text = string.format('%s%s<br/><font size="30" color="#%s">%s</font>%s',
		if mutation then string.format('<font color="#%s">%s </font>', mutation.color:ToHex(), mutation.name) else "",
		species.name, rarity.color:ToHex(), rarity.name,
		if info.IsNew then '<font size="26"> · Nouveau !</font>' else "")
	banner.TextColor3 = UI.White
	banner.Visible = true
	bannerScale.Scale = 0.3
	TweenService:Create(bannerScale, TweenInfo.new(0.5, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	task.delay(2.5, function()
		banner.Visible = false
	end)
	-- Légendaire et plus : ralenti du son, confettis, caméra qui se rapproche un instant.
	if rarity.order >= Rarities.ById.Legendary.order then
		FX.sound("reward", 0.8, 0.6)
		-- après le grand nom de l'espèce : notification plein centre (confettis et son compris)
		task.delay(2.6, UI.toast, "🌟 Poisson " .. rarity.name .. " : " .. species.name .. " !", "big")
		local camera = workspace.CurrentCamera
		local fov = camera.FieldOfView
		TweenService:Create(camera, TweenInfo.new(0.4), { FieldOfView = fov - 20 }):Play()
		task.delay(1.6, function()
			TweenService:Create(camera, TweenInfo.new(0.6), { FieldOfView = fov }):Play()
		end)
	else
		FX.sound("pop", 0.6, 1.2)
	end
	if info.Location == "Inventory" then
		UI.toast("Aquarium plein : " .. species.name .. " est rangé dans ton inventaire.", "warning")
	end
end)

return {}
