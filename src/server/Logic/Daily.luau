--!strict
-- The daily challenge: the same ten travelers for everyone, all over the world.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Rng = require(Shared.Util.Rng)
local Types = require(Shared.Types)
local CaseGenerator = require(script.Parent.CaseGenerator)
local Rules = require(script.Parent.Rules)

local Daily = {}

Daily.Count = 10
-- the mix is fixed so every day is equally hard
local MIX = { "honest", "honest", "honest", "honest", "mistake", "mistake", "fraud", "smuggler", "spy", "wanted" }

function Daily.dayNumber(unixTime: number): number
	return math.floor(unixTime / 86400)
end

function Daily.build(dayNumber: number): (Types.ShiftContext, { Types.Case })
	local seed = dayNumber * 7919 + 17
	local ctx = Rules.context(seed, 6)
	ctx.difficulty = 0.45
	local rng = Rng.new(seed + 1)
	local cases = {}
	for index, intent in rng:shuffle(MIX) do
		local kind: Types.StationKind = if index % 4 == 0 then "Vehicle" else "Pedestrian"
		table.insert(cases, CaseGenerator.generate(rng, ctx, { intent = intent, kind = kind, id = "D" .. index }))
	end
	return ctx, cases
end

-- 100 per correct decision, 40 per partial one, plus up to 30 for speed.
function Daily.points(grade: string, seconds: number): number
	local speed = math.floor(math.clamp((45 - seconds) / 45, 0, 1) * 30)
	if grade == "Correct" then
		return 100 + speed
	elseif grade == "Partial" then
		return 40
	end
	return 0
end

return Daily
