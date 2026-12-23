--!strict
-- Finds everything that is wrong with a traveler, from the case data alone.
-- It never looks at `intent`, so generator bugs cannot hide from it.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Calendar = require(Shared.Util.Calendar)
local Documents = require(Shared.Config.Documents)
local Types = require(Shared.Types)

type Case = Types.Case
type Document = Types.Document
type Problem = Types.Problem
type ShiftContext = Types.ShiftContext

local Evaluator = {}

Evaluator.WeightTolerance = 0.1

function Evaluator.document(case: Case, kind: string): Document?
	for _, doc in case.documents do
		if doc.kind == kind then
			return doc
		end
	end
	return nil
end

function Evaluator.rule(ctx: ShiftContext, id: string): Types.Rule?
	for _, rule in ctx.rules do
		if rule.id == id then
			return rule
		end
	end
	return nil
end

-- Glasses and hats may change; face, hair and beard may not.
function Evaluator.sameFace(a: Types.Appearance, b: Types.Appearance): boolean
	if a.skin ~= b.skin or a.hair ~= b.hair or a.beard ~= b.beard then
		return false
	end
	-- nobody can see the hair color of a bald, shaved person
	return a.hairColor == b.hairColor or (a.hair == "Bald" and a.beard == "None")
end

function Evaluator.requiredDocuments(case: Case, ctx: ShiftContext): { string }
	local required = { "Passport", "EntryPermit" }
	local permit = Evaluator.document(case, "EntryPermit")
	if permit and permit.fields.purpose == "work" then
		table.insert(required, "WorkPermit")
	end
	if Evaluator.rule(ctx, "health") then
		table.insert(required, "HealthCertificate")
	end
	local vehicle = case.vehicle
	if vehicle and (vehicle.model == "Van" or vehicle.model == "BoxTruck") then
		table.insert(required, "CargoManifest")
	end
	return required
end

local function sealIsGenuine(doc: Document): boolean
	local real = Documents.Specs[doc.kind].seal
	return doc.seal.glyph == real.glyph and doc.seal.color == real.color and doc.seal.rings == real.rings
end
Evaluator.sealIsGenuine = sealIsGenuine

local ANSWER_SOURCES = {
	{ question = "purpose", doc = "EntryPermit", field = "purpose" },
	{ question = "stay", doc = "EntryPermit", field = "stay" },
	{ question = "origin", doc = "Passport", field = "origin" },
	{ question = "born", doc = "Passport", field = "born" },
	{ question = "job", doc = "WorkPermit", field = "job" },
	{ question = "goods", doc = "CargoManifest", field = "goods" },
}
Evaluator.AnswerSources = ANSWER_SOURCES

-- What the papers say the answer to `question` should be.
function Evaluator.documentedAnswer(case: Case, question: string): Types.FieldValue?
	for _, source in ANSWER_SOURCES do
		if source.question == question then
			local doc = Evaluator.document(case, source.doc)
			local value = doc and doc.fields[source.field]
			if question == "born" and typeof(value) == "number" then
				return Calendar.year(value)
			end
			return value
		end
	end
	return nil
end

function Evaluator.problems(case: Case, ctx: ShiftContext): { Problem }
	local found: { Problem } = {}
	local today = Calendar.ofShift(ctx.day)

	local function add(code: string, level: "Deny" | "Arrest", doc: string?, field: string?, param: Types.FieldValue?)
		table.insert(found, { code = code, level = level, doc = doc, field = field, param = param })
	end

	for _, kind in Evaluator.requiredDocuments(case, ctx) do
		if not Evaluator.document(case, kind) then
			add("missing", "Deny", kind, nil, kind)
		end
	end

	local passport = Evaluator.document(case, "Passport")
	for _, doc in case.documents do
		local expires = doc.fields.expires
		if typeof(expires) == "number" and expires < today then
			add("expired", "Deny", doc.kind, "expires")
		end
		if not sealIsGenuine(doc) then
			add("forgedSeal", "Arrest", doc.kind, "seal")
		end
		if passport and doc ~= passport and doc.fields.name ~= passport.fields.name then
			add("nameMismatch", "Deny", doc.kind, "name")
		end
	end

	local permit = Evaluator.document(case, "EntryPermit")
	if passport and permit and passport.fields.number ~= permit.fields.number then
		add("numberMismatch", "Deny", "EntryPermit", "number")
	end
	if passport and passport.photo and not Evaluator.sameFace(passport.photo, case.appearance) then
		add("photoMismatch", "Deny", "Passport", "photo")
	end

	local health = Evaluator.document(case, "HealthCertificate")
	if health and health.fields.status == "quarantine" then
		add("sick", "Deny", "HealthCertificate", "status")
	end

	for _, source in ANSWER_SOURCES do
		local answer = case.answers[source.question]
		local expected = Evaluator.documentedAnswer(case, source.question)
		if answer ~= nil and expected ~= nil and answer ~= expected then
			add("contradiction", "Deny", source.doc, source.field, source.question)
		end
	end

	local originRule = Evaluator.rule(ctx, "originBanned")
	if originRule and passport and passport.fields.origin == originRule.param then
		add("originBanned", "Deny", "Passport", "origin", originRule.param)
	end
	local stayRule = Evaluator.rule(ctx, "maxStay")
	if stayRule and permit then
		local stay = permit.fields.stay
		if typeof(stay) == "number" and stay > (tonumber(stayRule.param) or 0) then
			add("stayTooLong", "Deny", "EntryPermit", "stay", stayRule.param)
		end
	end

	local vehicle = case.vehicle
	if vehicle then
		local manifest = Evaluator.document(case, "CargoManifest")
		if manifest then
			if manifest.fields.plate ~= vehicle.plate then
				add("plateMismatch", "Deny", "CargoManifest", "plate")
			end
			local declared = manifest.fields.weight
			if typeof(declared) == "number" then
				if math.abs(vehicle.measuredWeight - declared) > declared * Evaluator.WeightTolerance then
					add("weightMismatch", "Deny", "CargoManifest", "weight")
				end
			end
			local goodsRule = Evaluator.rule(ctx, "goodsBanned")
			if goodsRule and manifest.fields.goods == goodsRule.param then
				add("goodsBanned", "Deny", "CargoManifest", "goods", goodsRule.param)
			end
		end
		local weightRule = Evaluator.rule(ctx, "maxWeight")
		if weightRule and vehicle.measuredWeight > (tonumber(weightRule.param) or 0) then
			add("overweight", "Deny", nil, "weight", weightRule.param)
		end
		if vehicle.model == "BoxTruck" and Evaluator.rule(ctx, "noTrucks") then
			add("noTrucks", "Deny", nil, "vehicle")
		end
	end

	if case.contraband then
		add("contraband", "Arrest", nil, "contraband", case.contraband)
	end

	for _, wanted in ctx.wanted do
		local sameName = passport ~= nil and passport.fields.name == wanted.name
		if sameName or Evaluator.sameFace(case.appearance, wanted.appearance) then
			add("wanted", "Arrest", nil, "person", wanted.crime)
			break
		end
	end

	return found
end

function Evaluator.best(problems: { Problem }): Types.Verdict
	local best: Types.Verdict = "Approve"
	for _, problem in problems do
		if problem.level == "Arrest" then
			return "Arrest"
		end
		best = "Deny"
	end
	return best
end

-- "Passport.name", "vehicle.weight", "person" …: what the guard can tap to flag.
function Evaluator.flagId(problem: Problem): string?
	if problem.code == "wanted" then
		return "person"
	elseif problem.code == "weightMismatch" or problem.code == "overweight" then
		return "vehicle.weight"
	elseif problem.code == "noTrucks" then
		return "vehicle.model"
	elseif problem.doc and problem.field then
		return problem.doc .. "." .. problem.field
	end
	return nil
end

return Evaluator
