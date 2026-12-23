--!strict
-- Anonymous tips: two things about the look of a person. Vague on purpose,
-- somebody innocent may fit just as well.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Rng = require(Shared.Util.Rng)
local Types = require(Shared.Types)

local Tips = {}

local function traits(look: Types.Appearance): { string }
	local list = { "top." .. look.top }
	if look.hat ~= "None" then
		table.insert(list, "hat." .. look.hat)
	else
		table.insert(list, "hair." .. look.hair)
	end
	if look.glasses then
		table.insert(list, "glasses.true")
	end
	if look.beard ~= "None" then
		table.insert(list, "beard." .. look.beard)
	end
	if look.backpack then
		table.insert(list, "backpack.true")
	end
	return list
end

-- The color of the top and one more thing.
function Tips.describe(rng: Rng.Rng, look: Types.Appearance): { string }
	return { "jacket." .. look.jacket, rng:pick(traits(look)) }
end

function Tips.matches(clues: { string }, look: Types.Appearance): boolean
	local mine = traits(look)
	table.insert(mine, "jacket." .. look.jacket)
	for _, clue in clues do
		if not table.find(mine, clue) then
			return false
		end
	end
	return true
end

return Tips
