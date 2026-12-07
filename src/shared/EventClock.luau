-- Événements calculés depuis l'heure (serveur et client voient la même chose, sans réseau).

local Events = require(script.Parent.Config.Events)
local Util = require(script.Parent.Util)

local EventClock = {}

-- Bonus du week-end en cours, ou nil en semaine.
function EventClock.weekend(now: number)
	local day = Util.day(now)
	local weekday = (day + 3) % 7 -- 0 = lundi ... 5 = samedi, 6 = dimanche
	if weekday < 5 then
		return nil
	end
	local week = (day + 3) // 7
	return Events.Weekend[week % #Events.Weekend + 1]
end

-- Saison active, ou nil.
function EventClock.season(now: number)
	for _, season in Events.Seasons do
		if now >= season.from and now < season.to then
			return season
		end
	end
	return nil
end

-- Articles de la boutique de coquillages en ce moment (permanents + saison).
function EventClock.shop(now: number)
	local items = table.clone(Events.Shop)
	local season = EventClock.season(now)
	for _, item in if season then season.shop else {} do
		table.insert(items, item)
	end
	return items
end

return EventClock
