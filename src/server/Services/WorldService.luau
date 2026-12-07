-- Météo (section 3.3) : pluie occasionnelle puis arc-en-ciel. Le jour et la nuit se calculent depuis l'heure
-- (Shared/World) ; ici on ne fait que tirer la météo et la publier.

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local WorldConfig = require(Shared.Config.World)
local Net = require(Shared.Net)
local World = require(Shared.World)
local ClockService = require(script.Parent.ClockService)

local rng = Random.new()
local lastCheck = nil

local function setWeather(name: string, endsAt: number)
	ReplicatedStorage:SetAttribute("Weather", name)
	ReplicatedStorage:SetAttribute("WeatherEnds", endsAt)
end
setWeather("Clear", 0)

ClockService.onGlobalTick(function(now)
	Lighting.ClockTime = World.clockTime(now) -- le client lisse entre deux secondes
	local weather = World.weather()
	local endsAt = ReplicatedStorage:GetAttribute("WeatherEnds")
	if weather == "Rain" and now >= endsAt then
		setWeather("Rainbow", now + WorldConfig.RainbowSeconds)
		Net.fireAll("Notify", "🌈 Un arc-en-ciel ! Les mutations Arc-en-ciel sont plus fréquentes.", "reward")
	elseif weather == "Rainbow" and now >= endsAt then
		setWeather("Clear", 0)
	end
	local check = now // WorldConfig.WeatherCheckEvery
	if check ~= lastCheck then
		lastCheck = check
		if World.weather() == "Clear" and rng:NextNumber() < WorldConfig.RainChance then
			setWeather("Rain", now + WorldConfig.RainSeconds)
			Net.fireAll("Notify", "🌧️ Il pleut ! +25 % de chance d'œuf à la pêche.", "info")
		end
	end
end)

return {}
