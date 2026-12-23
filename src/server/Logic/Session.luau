--!strict
-- One guard inspecting one traveler. Pure state machine: no instances, no
-- remotes, so the booths and the daily challenge share it.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.Config.GameConfig)
local Rng = require(Shared.Util.Rng)
local Types = require(Shared.Types)
local Evaluator = require(script.Parent.Evaluator)
local Scoring = require(script.Parent.Scoring)

local Session = {}
Session.__index = Session

type SessionData = {
	case: Types.Case,
	ctx: Types.ShiftContext,
	rng: Rng.Rng,
	log: { Types.LogEntry },
	asked: { [string]: boolean },
	uv: { [string]: boolean },
	searched: boolean,
	found: string?,
	stressReading: number?,
	registry: string?,
	flags: { [string]: boolean },
	bribeTaken: number,
	isPlayer: boolean,
	decided: boolean,
}
export type Session = typeof(setmetatable({} :: SessionData, Session))

local function note(self: Session, entry: Types.LogEntry)
	table.insert(self.log, entry)
end

local PEDESTRIAN_QUESTIONS = { "purpose", "stay", "origin", "born", "job" }
local VEHICLE_QUESTIONS = { "purpose", "stay", "origin", "born", "goods" }

local ANSWER_FORMATS = {
	purpose = "purpose",
	stay = "days",
	origin = "origin",
	born = "number",
	job = "job",
	goods = "goods",
}

function Session.new(case: Types.Case, ctx: Types.ShiftContext, seed: number, isPlayer: boolean?): Session
	local self = setmetatable(
		{
			case = case,
			ctx = ctx,
			rng = Rng.new(seed),
			log = {},
			asked = {},
			uv = {},
			searched = false,
			stressReading = nil,
			registry = nil,
			flags = {},
			bribeTaken = 0,
			isPlayer = isPlayer == true,
			decided = false,
		} :: SessionData,
		Session
	)
	local line = case.line
	if line then
		note(self, { kind = "Speech", key = line })
	else
		note(self, { kind = "Speech", key = "greeting." .. self.rng:int(1, 6) })
	end
	return self
end

function Session.questions(self: Session): { string }
	local list = {}
	for _, question in if self.case.kind == "Vehicle" then VEHICLE_QUESTIONS else PEDESTRIAN_QUESTIONS do
		if self.case.answers[question] ~= nil then
			table.insert(list, question)
		end
	end
	return list
end

function Session.canAsk(self: Session, question: string): boolean
	return not self.decided and not self.asked[question] and self.case.answers[question] ~= nil
end

function Session.beginQuestion(self: Session, question: string)
	self.asked[question] = true
	note(self, { kind = "Question", key = "question." .. question })
end

-- `value` overrides the scripted answer (a player traveler typed the choice).
function Session.answer(self: Session, question: string, value: Types.FieldValue?)
	if value ~= nil then
		self.case.answers[question] = value
	end
	local answer: Types.FieldValue = self.case.answers[question]
	note(self, {
		kind = "Answer",
		key = "answer." .. question .. "." .. self.rng:int(1, 3),
		params = { value = { format = ANSWER_FORMATS[question], value = answer } },
	})
end

function Session.checkUV(self: Session, docId: string): boolean
	for _, doc in self.case.documents do
		if doc.id == docId then
			if not self.uv[docId] then
				self.uv[docId] = true
				local genuine = Evaluator.sealIsGenuine(doc)
				note(self, {
					kind = "Finding",
					key = if genuine then "finding.uvOk" else "finding.uvFake",
					params = { doc = { format = "doc", value = doc.kind } },
					alert = not genuine,
				})
			end
			return true
		end
	end
	return false
end

-- `result` is what a player failed to hide, or "nothing". Without it the
-- search finds whatever the script hid.
function Session.search(self: Session, result: string?)
	if self.searched then
		return
	end
	self.searched = true
	local case = self.case
	local found = if result == "nothing" then nil else result or case.contraband
	self.found = found
	if found then
		note(self, {
			kind = "Finding",
			key = "finding.contraband",
			params = {
				item = { format = "contraband", value = found },
				place = { format = "hidden", value = case.hiddenIn or "coat" },
			},
			alert = true,
		})
	else
		note(self, { kind = "Finding", key = "finding.clean" })
	end
end

-- What the guard can point at when somebody complains. A tip is checked by
-- the caller; here count the orders, the tools and a mark on something.
function Session.searchReason(self: Session): boolean
	local reading = self.stressReading
	return next(self.flags) ~= nil
		or self.registry == "wanted"
		or (reading ~= nil and reading >= GameConfig.Pay.NervousAt)
		or (self.case.appearance.backpack and Evaluator.rule(self.ctx, "searchBackpacks") ~= nil)
end

function Session.measureStress(self: Session): number
	local reading = self.stressReading
	if not reading then
		local fresh = math.clamp(self.case.stress + self.rng:int(-8, 8), 0, 100)
		self.stressReading = fresh
		reading = fresh
		note(self, {
			kind = "Finding",
			key = if fresh >= 60 then "finding.stressHigh" else "finding.stressLow",
			params = { value = { format = "number", value = fresh } },
			alert = fresh >= 60,
		})
	end
	return reading :: number
end

function Session.checkRegistry(self: Session): string
	local result = self.registry
	if not result then
		result = "clear"
		for _, problem in Evaluator.problems(self.case, self.ctx) do
			if problem.code == "wanted" then
				result = "wanted"
			end
		end
		self.registry = result
		note(self, {
			kind = "Finding",
			key = "finding.registry." .. result :: string,
			alert = result == "wanted",
		})
	end
	return result :: string
end

local FLAG_FIELDS = { person = true, ["vehicle.weight"] = true, ["vehicle.model"] = true, ["vehicle.plate"] = true }

function Session.toggleFlag(self: Session, flag: string): boolean
	local valid = FLAG_FIELDS[flag] == true
	if not valid then
		local parts = string.split(flag, ".")
		local doc = Evaluator.document(self.case, parts[1])
		valid = doc ~= nil
			and #parts == 2
			and (doc.fields[parts[2]] ~= nil or parts[2] == "seal" or (parts[2] == "photo" and doc.photo ~= nil))
	end
	if not valid or self.decided then
		return false
	end
	if self.flags[flag] then
		self.flags[flag] = nil
		return true
	end
	local count = 0
	for _ in self.flags do
		count += 1
	end
	if count >= 6 then
		return false
	end
	self.flags[flag] = true
	return true
end

function Session.takeBribe(self: Session): number
	local amount = self.case.bribe
	if not amount or self.decided then
		return 0
	end
	self.case.bribe = nil
	self.bribeTaken = amount
	note(self, {
		kind = "Speech",
		key = "bribe.taken",
		params = { value = { format = "cash", value = amount } },
	})
	return amount
end

function Session.decide(self: Session, verdict: Types.Verdict, streak: number): Types.Outcome
	self.decided = true
	return Scoring.evaluate(self.case, self.ctx, {
		searched = self.searched,
		found = self.found ~= nil,
		uv = self.uv,
		registryHit = self.registry == "wanted",
		flags = self.flags,
	}, verdict, streak)
end

-- Only what the guard may see. Intent, contraband, true stress and the answers
-- not yet given stay on the server.
function Session.view(self: Session): Types.CaseView
	local case = self.case
	return {
		id = case.id,
		kind = case.kind,
		appearance = case.appearance,
		documents = case.documents,
		vehicle = case.vehicle,
		bribe = case.bribe,
		line = case.line,
		questions = self:questions(),
		log = self.log,
		uv = self.uv,
		searched = self.searched,
		stressReading = self.stressReading,
		registry = self.registry,
		flags = self.flags,
	}
end

Session.MaxActionTime = GameConfig.Actions.Search

return Session
