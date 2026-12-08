-- Écran « Pendant ton absence… » (section 7.3) : ce qui a éclos, grandi et été gagné.
-- Et écran d'accueil à la toute première connexion.

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage.Shared
local FishConfig = require(Shared.Config.Fish)
local Format = require(Shared.Format)
local Net = require(Shared.Net)
local Hud = require(script.Parent.Hud)
local State = require(script.Parent.State)
local UI = require(script.Parent.UI)

local window = UI.window("Pendant ton absence…", UDim2.fromOffset(460, 330))
local body = UI.make("TextLabel", {
	Position = UDim2.fromOffset(16, 60), Size = UDim2.new(1, -32, 1, -140), BackgroundTransparency = 1,
	TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, TextSize = 20,
	TextWrapped = true, RichText = true,
}, window)
UI.button({
	AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -14), Size = UDim2.fromOffset(200, 56),
	BackgroundColor3 = UI.Green, TextSize = 24, Text = "Super !",
}, window, function()
	UI.close(window)
end)

local function plural(n: number, word: string): string
	return n .. " " .. word .. (if n > 1 then "s" else "")
end

Net.on("Welcome", function(summary)
	local lines = { "Tu es parti " .. Format.duration(summary.Away) .. "." }
	if #summary.Hatched > 0 then
		local names = {}
		for _, id in summary.Hatched do
			table.insert(names, FishConfig.ById[id].name)
		end
		table.insert(lines, "🥚 " .. plural(#summary.Hatched, "œuf") .. " éclos : " .. table.concat(names, ", "))
	end
	if summary.Grown > 0 then
		table.insert(lines, "🐟 " .. plural(summary.Grown, "poisson") .. (if summary.Grown > 1 then " sont devenus adultes" else " est devenu adulte"))
	end
	if summary.Coins > 0 then
		table.insert(lines, "💰 " .. Hud.thousands(summary.Coins) .. " pièces t'attendent dans ton coffre")
	end
	body.Text = table.concat(lines, "<br/><br/>")
	UI.open(window)
end)

---------------------------------------------------------------- Accueil (première connexion seulement)

-- Présente le but du jeu en trois phrases, puis « C'est parti ! » lance le tutoriel (la carte Premiers pas
-- reste cachée tant que l'accueil est ouvert). Vu une fois : Settings.WelcomeSeen (facultatif, absent = pas vu).
local Welcome = { showing = false, started = Instance.new("BindableEvent") }

local intro = UI.window("Bienvenue à Port Corail !", UDim2.fromOffset(500, 340))
intro.Title.TextSize = 24
UI.make("TextLabel", {
	Position = UDim2.fromOffset(20, 64), Size = UDim2.new(1, -40, 1, -150), BackgroundTransparency = 1,
	TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, TextSize = 19,
	TextWrapped = true, RichText = true,
	Text = "🥚 Fais éclore des œufs pour élever des poissons qui te rapportent des pièces.<br/><br/>"
		.. "🐠 Agrandis et décore ton aquarium pour accueillir des espèces toujours plus rares.<br/><br/>"
		.. "👑 Ton but : devenir le plus riche du port !",
}, intro)

local function start()
	if not Welcome.showing then
		return
	end
	Welcome.showing = false
	UI.close(intro)
	task.spawn(Net.request, "SaveSetting", "WelcomeSeen", true)
	Welcome.started:Fire()
end

local go = UI.button({
	AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -16), Size = UDim2.fromOffset(240, 60),
	BackgroundColor3 = UI.Green, TextSize = 26, Text = "C'est parti !",
}, intro, start)
intro:GetPropertyChangedSignal("Visible"):Connect(function()
	if not intro.Visible then
		start() -- fermé par la croix : même effet
	end
end)

-- Vrai nouveau joueur : jamais accueilli et rien encore fait (même règle que l'apparition devant l'aquarium).
local function isNewcomer(data): boolean
	local q = data.Quests
	return data.Settings.WelcomeSeen ~= true and q.Story == 1 and q.StoryProgress == 0 and (data.Stats.Hatched or 0) == 0
end

local checked = false
State.watch(function()
	if checked or not State.data then
		return
	end
	checked = true
	if isNewcomer(State.data) then
		Welcome.showing = true
		task.wait(1) -- laisse le temps d'arriver devant l'aquarium
		UI.open(intro)
		if UserInputService.GamepadEnabled then
			GuiService.SelectedObject = go -- manette : « C'est parti ! » déjà sélectionné
		end
	end
end)

return Welcome
