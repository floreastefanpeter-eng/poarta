--!strict
-- People who come back. What you did last time decides what they bring next.
-- All text lives in the locale files under "story.<id>.<stage>".

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Calendar = require(Shared.Util.Calendar)
local Rng = require(Shared.Util.Rng)
local Types = require(Shared.Types)
local World = require(Shared.Config.World)
local CaseGenerator = require(script.Parent.CaseGenerator)

export type Stage = {
	line: string,
	intent: string,
	flaws: { string },
	bribe: number?,
	needed: string?,
	contraband: string?,
	permitExpired: number?, -- days ago, when the text mentions it
	stress: number,
}

export type Character = {
	id: string,
	name: string,
	firstDay: number,
	appearance: Types.Appearance,
	-- last: verdict of the previous visit (nil on the first one)
	stage: (visit: number, last: string?) -> Stage?,
}

local function look(
	skin: number,
	hair: string,
	hairColor: number,
	beard: string,
	glasses: boolean,
	jacket: number,
	backpack: boolean
): Types.Appearance
	return {
		skin = skin,
		hair = hair,
		hairColor = hairColor,
		beard = beard,
		glasses = glasses,
		hat = "None",
		jacket = jacket,
		pants = 2,
		shoes = 1,
		backpack = backpack,
		-- regulars always wear the same: one cut per person
		top = World.Tops[1 + (jacket * 5 + hairColor) % #World.Tops],
		print = "None",
		bottom = "Pants",
		face = "Smile",
	}
end

local Characters = {}

local function honest(line: string, stress: number): Stage
	return { line = line, intent = "honest", flaws = {}, stress = stress }
end

Characters.List = {
	{
		-- A doctor whose papers are never in order while the city runs out of doctors.
		id = "mira",
		name = "Mira Olen",
		firstDay = 1,
		appearance = look(2, "Bun", 2, "None", true, 7, true),
		stage = function(visit: number, last: string?): Stage?
			if visit == 1 then
				return {
					line = "story.mira.1",
					intent = "mistake",
					flaws = {},
					permitExpired = 1,
					needed = "doctor",
					stress = 44,
				}
			elseif visit == 2 then
				if last == "Approve" then
					return honest("story.mira.2a", 12)
				end
				return {
					line = "story.mira.2b",
					intent = "spy",
					flaws = { "forgedSeal" },
					needed = "doctor",
					stress = 72,
				}
			elseif visit == 3 then
				return honest(if last == "Arrest" then "story.mira.3b" else "story.mira.3a", 15)
			end
			return nil
		end,
	},
	{
		-- Always forgets something. On his last visit he has everything.
		id = "tobin",
		name = "Tobin Marrow",
		firstDay = 1,
		appearance = look(1, "Bald", 6, "Full", false, 2, false),
		stage = function(visit: number, _: string?): Stage?
			if visit == 1 then
				return { line = "story.tobin.1", intent = "mistake", flaws = { "missing" }, stress = 20 }
			elseif visit == 2 then
				return { line = "story.tobin.2", intent = "mistake", flaws = { "expired" }, stress = 22 }
			elseif visit == 3 then
				return honest("story.tobin.3", 8)
			end
			return nil
		end,
	},
	{
		-- A smuggler with good manners. Every success makes the next cargo worse.
		id = "kess",
		name = "Kess Varro",
		firstDay = 2,
		appearance = look(3, "Side", 1, "Goatee", false, 6, true),
		stage = function(visit: number, last: string?): Stage?
			if visit == 1 then
				return {
					line = "story.kess.1",
					intent = "smuggler",
					flaws = { "contraband" },
					contraband = "fireworks",
					bribe = 60,
					stress = 58,
				}
			elseif visit == 2 then
				return {
					line = if last == "Approve" then "story.kess.2a" else "story.kess.2b",
					intent = "smuggler",
					flaws = { "contraband", "contradiction" },
					contraband = if last == "Approve" then "pistols" else "forgedMoney",
					bribe = 150,
					stress = 66,
				}
			elseif visit == 3 then
				if last == "Arrest" then
					return honest("story.kess.3b", 30)
				end
				return {
					line = "story.kess.3a",
					intent = "smuggler",
					flaws = { "contraband", "forgedSeal" },
					contraband = "explosives",
					bribe = 300,
					stress = 88,
				}
			end
			return nil
		end,
	},
	{
		-- She cut her hair to escape someone. The photo is old, the story is true.
		id = "lena",
		name = "Lena Dorr",
		firstDay = 3,
		appearance = look(1, "Short", 4, "None", false, 4, true),
		stage = function(visit: number, last: string?): Stage?
			if visit == 1 then
				return { line = "story.lena.1", intent = "mistake", flaws = { "photoMismatch" }, stress = 76 }
			elseif visit == 2 then
				if last == "Approve" then
					return honest("story.lena.2a", 18)
				end
				return { line = "story.lena.2b", intent = "fraud", flaws = { "nameMismatch" }, stress = 84 }
			end
			return nil
		end,
	},
	{
		-- The courier of the plot against the city.
		id = "juno",
		name = "Juno Pax",
		firstDay = 2,
		appearance = look(5, "Curly", 1, "None", true, 1, true),
		stage = function(visit: number, last: string?): Stage?
			if visit == 1 then
				return honest("story.juno.1", 38)
			elseif visit == 2 then
				return { line = "story.juno.2", intent = "spy", flaws = { "numberMismatch" }, stress = 45 }
			elseif visit == 3 then
				return {
					line = if last == "Approve" then "story.juno.3a" else "story.juno.3b",
					intent = "spy",
					flaws = { "forgedSeal", "contraband" },
					contraband = "spyRadio",
					stress = 52,
				}
			end
			return nil
		end,
	},
	{
		-- An inspector from headquarters, testing you.
		id = "halden",
		name = "Oren Halden",
		firstDay = 4,
		appearance = look(1, "Side", 6, "Moustache", true, 5, false),
		stage = function(visit: number, _: string?): Stage?
			if visit == 1 then
				return {
					line = "story.halden.1",
					intent = "fraud",
					flaws = { "numberMismatch" },
					bribe = 100,
					stress = 14,
				}
			elseif visit == 2 then
				return { line = "story.halden.2", intent = "spy", flaws = { "forgedSeal" }, stress = 12 }
			end
			return nil
		end,
	},
} :: { Character }

export type Progress = { [string]: { visits: number, last: string?, day: number? } }

function Characters.get(id: string): Character?
	for _, character in Characters.List do
		if character.id == id then
			return character
		end
	end
	return nil
end

-- Who could show up for a guard with this story progress, on this day?
function Characters.available(progress: Progress, day: number): { Character }
	local list = {}
	for _, character in Characters.List do
		local state = progress[character.id]
		local visits = if state then state.visits else 0
		local seenToday = state ~= nil and state.day == day
		if day >= character.firstDay and not seenToday then
			if character.stage(visits + 1, if state then state.last else nil) then
				table.insert(list, character)
			end
		end
	end
	return list
end

function Characters.buildCase(
	character: Character,
	progress: Progress,
	rng: Rng.Rng,
	ctx: Types.ShiftContext
): Types.Case?
	local state = progress[character.id]
	local visit = (if state then state.visits else 0) + 1
	local stage = character.stage(visit, if state then state.last else nil)
	if not stage then
		return nil
	end
	local case = CaseGenerator.generate(rng, ctx, {
		kind = "Pedestrian",
		intent = stage.intent,
		flaws = stage.flaws,
		name = character.name,
		appearance = table.clone(character.appearance),
	})
	if stage.permitExpired then
		for _, doc in case.documents do
			if doc.kind == "EntryPermit" then
				doc.fields.expires = Calendar.ofShift(ctx.day) - stage.permitExpired
			end
		end
	end
	case.line = stage.line
	case.stress = stage.stress
	case.bribe = stage.bribe
	case.needed = stage.needed
	if stage.contraband then
		case.contraband = stage.contraband
	end
	case.story = { character = character.id, stage = visit }
	return case
end

return Characters
