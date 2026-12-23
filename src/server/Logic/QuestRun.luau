--!strict
-- The state of one quest, without any Roblox objects: where the player may go
-- next, how long they have stood there, and what happens when they arrive.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Quests = require(Shared.Config.Quests)
local Rng = require(Shared.Util.Rng)

export type State = {
	id: string,
	step: number,
	open: { string }, -- places that still count for this step
	target: string?, -- the right one when searching
	holdPlace: string?,
	holdAt: number?,
	warned: boolean,
	deadline: number?,
	late: boolean,
	finished: boolean,
}

local QuestRun = {}

function QuestRun.spec(state: State): Quests.Quest
	return Quests.List[state.id]
end

function QuestRun.current(state: State): Quests.Step?
	return Quests.List[state.id].steps[state.step]
end

local function enter(state: State, rng: Rng.Rng, now: number)
	local step = QuestRun.current(state)
	state.holdAt = nil
	state.holdPlace = nil
	state.warned = false
	state.target = nil
	state.deadline = nil
	if not step then
		state.open = {}
		state.finished = true
		return
	end
	if step.order == "riddle" then
		state.open = { rng:pick(step.places) }
	else
		state.open = table.clone(step.places)
		if step.order == "find" then
			state.target = rng:pick(step.places)
		end
	end
	if step.limit then
		state.deadline = now + step.limit
	end
end

function QuestRun.new(id: string, rng: Rng.Rng, now: number): State
	local state: State = {
		id = id,
		step = 1,
		open = {},
		warned = false,
		late = false,
		finished = false,
	}
	enter(state, rng, now)
	return state
end

-- Which quests fit this traveler. Ones never done before come up more often.
function QuestRun.pick(rng: Rng.Rng, kind: string, purpose: any, done: { [string]: number }): string
	local weights: { [string]: number } = {}
	for id, quest in Quests.List do
		if quest.kind == kind and (quest.purpose == nil or quest.purpose == purpose) then
			weights[id] = if done[id] then 1 else 3
		end
	end
	if next(weights) == nil then
		for id, quest in Quests.List do
			if quest.kind == kind then
				weights[id] = 1
			end
		end
	end
	return rng:weighted(weights)
end

-- `near`: the open place the player stands at. `seen`: a guard is close.
-- Returns what happened, if anything:
--   late · seen · hold · left · wrong · place · step · done
function QuestRun.tick(state: State, rng: Rng.Rng, near: string?, seen: boolean, now: number): string?
	local step = QuestRun.current(state)
	if not step then
		return nil
	end
	local deadline = state.deadline
	if deadline and now > deadline then
		state.deadline = nil
		state.late = true
		return "late"
	end
	local index = if near then table.find(state.open, near) else nil
	if not near or not index then
		local was = state.holdAt
		state.holdAt = nil
		state.holdPlace = nil
		state.warned = false
		return if was then "left" else nil
	end
	if step.unseen and seen then
		local first = not state.warned or state.holdAt ~= nil
		state.warned = true
		state.holdAt = nil
		return if first then "seen" else nil
	end
	local hold = step.hold or 0
	if hold > 0 then
		local since = state.holdAt
		if not since or state.holdPlace ~= near then
			state.holdAt = now
			state.holdPlace = near
			return "hold"
		elseif now - since < hold then
			return nil
		end
	end
	table.remove(state.open, index)
	state.holdAt = nil
	state.holdPlace = nil
	if step.order == "find" then
		if near ~= state.target then
			return "wrong"
		end
	elseif #state.open > 0 then
		return "place"
	end
	state.step += 1
	enter(state, rng, now)
	return if state.finished then "done" else "step"
end

return QuestRun
