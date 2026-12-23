--!strict
-- The four meters of the city behind the gate, and the newspaper about them.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.Config.GameConfig)
local Types = require(Shared.Types)

local City = {}
City.__index = City

City.Stats = { "security", "economy", "health", "trust" }

type CityData = { stats: { [string]: number }, headlines: { Types.Message } }
export type City = typeof(setmetatable({} :: CityData, City))

function City.new(): City
	return setmetatable(
		{
			stats = table.clone(GameConfig.City.Start) :: { [string]: number },
			headlines = {},
		} :: CityData,
		City
	)
end

function City.apply(self: City, delta: Types.CityDelta)
	for stat, amount in delta do
		local current = self.stats[stat]
		if current then
			self.stats[stat] = math.clamp(current + amount, 0, 100)
		end
	end
end

function City.addHeadline(self: City, message: Types.Message)
	-- the same news twice is no news: it only moves to the top
	for index, old in self.headlines do
		if old.key == message.key and not message.params then
			table.remove(self.headlines, index)
			break
		end
	end
	table.insert(self.headlines, 1, message)
	if #self.headlines > 8 then
		table.remove(self.headlines)
	end
end

-- Between shifts the city slowly heals (or cools down).
function City.endShift(self: City)
	for stat, start in GameConfig.City.Start :: { [string]: number } do
		local current = self.stats[stat]
		local drift = GameConfig.City.Drift * 4
		if current < start then
			self.stats[stat] = math.min(start, current + drift)
		elseif current > start then
			self.stats[stat] = math.max(start, current - GameConfig.City.Drift)
		end
	end
end

function City.fallen(self: City): string?
	for _, stat in City.Stats do
		if self.stats[stat] <= 0 then
			return stat
		end
	end
	return nil
end

-- A poor city pays its guards less, a rich one a little more.
function City.payFactor(self: City): number
	local economy = self.stats.economy
	if economy < 25 then
		return 0.8
	elseif economy > 80 then
		return 1.15
	end
	return 1
end

return City
