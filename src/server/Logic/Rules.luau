--!strict
-- Picks the orders of the day and the wanted bulletin.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Rng = require(Shared.Util.Rng)
local Types = require(Shared.Types)
local World = require(Shared.Config.World)
local Looks = require(script.Parent.Looks)

type Rng = Rng.Rng

local Rules = {}

-- `from` = first day the rule may appear.
type PoolEntry = { id: string, from: number, param: ((Rng) -> string)? }
local POOL: { PoolEntry } = {
	{ id = "health", from = 2 },
	{
		id = "maxStay",
		from = 2,
		param = function(rng: Rng): string
			return tostring(rng:pick({ 14, 21, 30 }))
		end,
	},
	{
		id = "originBanned",
		from = 3,
		param = function(rng: Rng): string
			return rng:pick(World.Origins)
		end,
	},
	{ id = "searchBackpacks", from = 3 },
	{
		id = "goodsBanned",
		from = 2,
		param = function(rng: Rng): string
			return rng:pick(World.Goods)
		end,
	},
	{
		id = "maxWeight",
		from = 4,
		param = function(rng: Rng): string
			return tostring(rng:pick({ 5000, 6000 }))
		end,
	},
	{ id = "noTrucks", from = 5 },
}

function Rules.forDay(rng: Rng, day: number): { Types.Rule }
	local available: { PoolEntry } = {}
	for _, entry in POOL do
		if day >= entry.from then
			table.insert(available, entry)
		end
	end
	local count = if day <= 1 then 0 elseif day <= 3 then 1 elseif day <= 6 then 2 else 3
	local rules: { Types.Rule } = {}
	local hasTruckRule = false
	local shuffled: { PoolEntry } = rng:shuffle(available) :: any
	for _, entry in shuffled do
		if #rules >= count then
			break
		end
		-- a weight cap and a truck ban together would say the same thing twice
		local truckRule = entry.id == "maxWeight" or entry.id == "noTrucks"
		if not (truckRule and hasTruckRule) then
			hasTruckRule = hasTruckRule or truckRule
			local makeParam = entry.param
			local param = if makeParam then makeParam(rng) else nil
			table.insert(rules, { id = entry.id, param = param })
		end
	end
	return rules
end

function Rules.wantedFor(rng: Rng, day: number): { Types.Wanted }
	local wanted: { Types.Wanted } = {}
	local count = if day <= 1 then 1 elseif day <= 4 then 2 else 3
	for _ = 1, count do
		local name = Looks.name(rng, rng:chance(0.35))
		table.insert(wanted, {
			name = name,
			appearance = Looks.appearance(rng, name),
			crime = rng:pick(World.Crimes),
			reward = rng:int(4, 9) * 10,
		})
	end
	return wanted
end

function Rules.context(seed: number, day: number): Types.ShiftContext
	local rng = Rng.new(seed)
	return {
		day = day,
		difficulty = math.clamp((day - 1) / 9, 0, 1),
		rules = Rules.forDay(rng, day),
		wanted = Rules.wantedFor(rng, day),
	}
end

return Rules
