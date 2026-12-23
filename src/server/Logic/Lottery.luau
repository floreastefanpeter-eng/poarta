--!strict
-- Who guards the gate next shift. Everybody holds a weight; `chances` turns
-- weights into real probabilities and `draw` keeps exactly those, so the
-- percentage on the screen is never a lie.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Rng = require(ReplicatedStorage:WaitForChild("Shared").Util.Rng)

local Lottery = {}

-- The chance of each player to get one of `slots` places. They add up to
-- `slots`; nobody goes above 1, the rest is shared by the others.
function Lottery.chances(weights: { number }, slots: number): { number }
	local count = #weights
	local chances = table.create(count, 0)
	if slots >= count then
		return table.create(count, 1)
	end
	local certain: { [number]: boolean } = {}
	local left = slots
	while true do
		local total = 0
		for index, weight in weights do
			if not certain[index] then
				total += weight
			end
		end
		local again = false
		for index, weight in weights do
			if not certain[index] then
				local chance = if total > 0 then left * weight / total else 0
				if chance >= 1 then
					certain[index] = true
					chances[index] = 1
					again = true
				else
					chances[index] = chance
				end
			end
		end
		if not again then
			return chances
		end
		left = slots
		for _ in certain do
			left -= 1
		end
	end
end

-- Systematic sampling: lay the chances next to each other on a line and take
-- whoever stands at u, u + 1, u + 2 … Picks exactly `slots` players, each with
-- exactly their own chance.
function Lottery.draw(chances: { number }, slots: number, rng: Rng.Rng): { number }
	local order: { number } = {}
	for index in chances do
		table.insert(order, index)
	end
	order = rng:shuffle(order)
	local picks = {}
	local point = rng:next()
	local reached = 0
	for _, index in order do
		reached += chances[index]
		if #picks < slots and point < reached then
			table.insert(picks, index)
			point += 1
		end
	end
	-- rounding may leave the very last place open
	for _, index in order do
		if #picks < math.min(slots, #order) and not table.find(picks, index) then
			table.insert(picks, index)
		end
	end
	return picks
end

return Lottery
