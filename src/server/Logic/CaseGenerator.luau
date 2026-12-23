--!strict
-- Builds travelers. A case starts out perfectly valid; flaws are then injected.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Calendar = require(Shared.Util.Calendar)
local Documents = require(Shared.Config.Documents)
local Rng = require(Shared.Util.Rng)
local Types = require(Shared.Types)
local World = require(Shared.Config.World)
local Evaluator = require(script.Parent.Evaluator)
local Looks = require(script.Parent.Looks)

type Rng = Rng.Rng
type Case = Types.Case
type ShiftContext = Types.ShiftContext

export type Options = {
	kind: Types.StationKind?,
	intent: string?,
	flaws: { string }?,
	name: string?,
	appearance: Types.Appearance?,
	id: string?,
}

local CaseGenerator = {}

local nextId = 0

local function makeSeal(kind: string): Types.Seal
	return table.clone(Documents.Specs[kind].seal)
end

local function makeDocument(kind: string, fields: { [string]: Types.FieldValue }): Types.Document
	return { id = kind, kind = kind, fields = fields, seal = makeSeal(kind) }
end

local function allowed(ctx: ShiftContext, ruleId: string, value: string): boolean
	local rule = Evaluator.rule(ctx, ruleId)
	return rule == nil or rule.param ~= value
end

local function pickAllowed(rng: Rng, list: { string }, ctx: ShiftContext, ruleId: string): string
	local value = rng:pick(list)
	while not allowed(ctx, ruleId, value) do
		value = rng:pick(list)
	end
	return value
end

local function validCase(rng: Rng, ctx: ShiftContext, kind: Types.StationKind, options: Options): Case
	local today = Calendar.ofShift(ctx.day)
	local name = options.name or Looks.name(rng, rng:chance(0.5))
	local appearance = options.appearance or Looks.appearance(rng, name)
	local origin = pickAllowed(rng, World.Origins, ctx, "originBanned")
	local born = today - rng:int(20 * 365, 66 * 365)
	local number = Looks.number(rng)

	local stayRule = Evaluator.rule(ctx, "maxStay")
	local stayLimit = if stayRule then tonumber(stayRule.param) or 30 else 45
	local stay = rng:int(2, stayLimit)

	local vehicle: Types.VehicleInfo? = nil
	local goods: string? = nil
	if kind == "Vehicle" then
		local model = rng:pick(World.VehicleNames)
		if model == "BoxTruck" and Evaluator.rule(ctx, "noTrucks") then
			model = "Van"
		end
		local spec = World.Vehicles[model]
		local weightRule = Evaluator.rule(ctx, "maxWeight")
		local top = spec.weight[2]
		if weightRule then
			top = math.min(top, tonumber(weightRule.param) or top)
		end
		vehicle = {
			model = model,
			color = rng:int(1, #World.PaintColors),
			plate = Looks.plate(rng),
			measuredWeight = math.floor(rng:int(spec.weight[1], top) / 10) * 10,
		}
		if spec.goods then
			goods = pickAllowed(rng, World.Goods, ctx, "goodsBanned")
		end
	end

	local purpose = if goods then "trade" else rng:pick(World.Purposes)
	if purpose == "trade" and not goods then
		purpose = "family"
	end

	local passport = makeDocument("Passport", {
		name = name,
		born = born,
		origin = origin,
		number = number,
		expires = today + rng:int(20, 1500),
	})
	passport.photo = Looks.photoOf(appearance)

	local documents = {
		passport,
		makeDocument("EntryPermit", {
			name = name,
			number = number,
			purpose = purpose,
			stay = stay,
			expires = today + rng:int(1, 60),
		}),
	}
	local answers: { [string]: Types.FieldValue } = {
		purpose = purpose,
		stay = stay,
		origin = origin,
		born = Calendar.year(born),
	}

	if purpose == "work" then
		local job = rng:pick(World.Jobs)
		table.insert(
			documents,
			makeDocument("WorkPermit", { name = name, job = job, expires = today + rng:int(10, 400) })
		)
		answers.job = job
	end
	if Evaluator.rule(ctx, "health") then
		table.insert(
			documents,
			makeDocument("HealthCertificate", {
				name = name,
				status = "clear",
				expires = today + rng:int(1, 90),
			})
		)
	end
	if vehicle and goods then
		table.insert(
			documents,
			makeDocument("CargoManifest", {
				name = name,
				plate = vehicle.plate,
				goods = goods,
				weight = vehicle.measuredWeight + rng:int(-4, 4) * 10,
				expires = today + rng:int(0, 20),
			})
		)
		answers.goods = goods
	end

	nextId += 1
	return {
		id = options.id or ("T" .. nextId),
		kind = kind,
		intent = "honest",
		name = name,
		appearance = appearance,
		documents = documents,
		answers = answers,
		stress = rng:int(10, 48),
		vehicle = vehicle,
	}
end

type Flaw = (Rng, Case, ShiftContext) -> boolean

local function randomDocument(rng: Rng, case: Case, skipPassport: boolean?): Types.Document
	local list: { Types.Document } = {}
	for _, doc in case.documents do
		if not (skipPassport and doc.kind == "Passport") then
			table.insert(list, doc)
		end
	end
	return rng:pick(list) :: any
end

-- Every flaw returns false when it does not apply to this traveler.
local Flaws: { [string]: Flaw } = {
	expired = function(rng, case, ctx)
		local doc = randomDocument(rng, case)
		-- hard days: expired only yesterday
		local back = if rng:chance(ctx.difficulty) then rng:int(1, 5) else rng:int(20, 400)
		doc.fields.expires = Calendar.ofShift(ctx.day) - back
		return true
	end,
	missing = function(rng, case)
		local doc = randomDocument(rng, case, true)
		if doc.kind == "EntryPermit" and #case.documents > 2 then
			-- without a permit nobody could tell that a work permit is needed
			doc = case.documents[#case.documents]
		end
		table.remove(case.documents, table.find(case.documents, doc) :: number)
		return true
	end,
	nameMismatch = function(rng, case, ctx)
		local doc = randomDocument(rng, case, true)
		if rng:chance(ctx.difficulty) then
			doc.fields.name = Looks.typo(rng, case.name)
		else
			local first = string.split(case.name, " ")[1]
			local last = string.split(case.name, " ")[2]
			doc.fields.name = first .. " " .. rng:pickOther(World.LastNames, last)
		end
		return true
	end,
	numberMismatch = function(rng, case)
		local permit = Evaluator.document(case, "EntryPermit")
		if not permit then
			return false
		end
		permit.fields.number = Looks.typo(rng, tostring(permit.fields.number))
		return true
	end,
	photoMismatch = function(rng, case, ctx)
		local passport = Evaluator.document(case, "Passport")
		if not passport then
			return false
		end
		passport.photo = Looks.wrongPhoto(rng, case.appearance, ctx.difficulty, Looks.isFemale(case.name))
		return true
	end,
	forgedSeal = function(rng, case, ctx)
		local doc = randomDocument(rng, case)
		if rng:chance(ctx.difficulty * 0.7) then
			doc.seal.rings = if doc.seal.rings == 1 then 2 else 1
		elseif rng:chance(0.5) then
			doc.seal.glyph = rng:pickOther(Documents.Glyphs, doc.seal.glyph)
		else
			doc.seal.color = 1 + doc.seal.color % #Documents.SealColors
		end
		return true
	end,
	sick = function(_, case)
		local health = Evaluator.document(case, "HealthCertificate")
		if not health then
			return false
		end
		health.fields.status = "quarantine"
		return true
	end,
	originBanned = function(_, case, ctx)
		local rule = Evaluator.rule(ctx, "originBanned")
		local passport = Evaluator.document(case, "Passport")
		if not rule or not rule.param or not passport then
			return false
		end
		passport.fields.origin = rule.param
		case.answers.origin = rule.param
		return true
	end,
	stayTooLong = function(rng, case, ctx)
		local rule = Evaluator.rule(ctx, "maxStay")
		local permit = Evaluator.document(case, "EntryPermit")
		if not rule or not permit then
			return false
		end
		local stay = (tonumber(rule.param) or 30) + rng:int(1, 20)
		permit.fields.stay = stay
		case.answers.stay = stay
		return true
	end,
	goodsBanned = function(_, case, ctx)
		local rule = Evaluator.rule(ctx, "goodsBanned")
		local manifest = Evaluator.document(case, "CargoManifest")
		if not rule or not rule.param or not manifest then
			return false
		end
		manifest.fields.goods = rule.param
		case.answers.goods = rule.param
		return true
	end,
	plateMismatch = function(rng, case)
		local manifest = Evaluator.document(case, "CargoManifest")
		if not manifest then
			return false
		end
		manifest.fields.plate = Looks.typo(rng, tostring(manifest.fields.plate))
		return true
	end,
	weightMismatch = function(rng, case, ctx)
		local manifest = Evaluator.document(case, "CargoManifest")
		local vehicle = case.vehicle
		if not manifest or not vehicle then
			return false
		end
		local extra = if rng:chance(ctx.difficulty) then rng:int(13, 18) else rng:int(20, 40)
		manifest.fields.weight = math.floor(vehicle.measuredWeight / (1 + extra / 100) / 10) * 10
		return true
	end,
	contradiction = function(rng, case)
		local options: { string } = {}
		for _, source in Evaluator.AnswerSources do
			if case.answers[source.question] ~= nil and Evaluator.document(case, source.doc) then
				table.insert(options, source.question)
			end
		end
		local question: string = rng:pick(options) :: any
		case.answers[question] = CaseGenerator.wrongAnswer(rng, question, case.answers[question])
		return true
	end,
	contraband = function(rng, case, ctx)
		local options: { string } = {}
		for _, item in World.Contraband do
			if item.severity <= 1 or ctx.day >= 2 then
				table.insert(options, item.id)
			end
		end
		case.contraband = rng:pick(options) :: any
		if case.vehicle then
			case.hiddenIn = rng:pick(World.HiddenVehicle)
		elseif case.appearance.backpack then
			case.hiddenIn = "backpackLining"
		else
			case.hiddenIn = rng:pick({ "coat", "shoes", "thermos" })
		end
		return true
	end,
	wantedFace = function(rng, case, ctx)
		if #ctx.wanted == 0 then
			return false
		end
		local wanted = rng:pick(ctx.wanted)
		local look = table.clone(wanted.appearance)
		look.hat = rng:pick(World.Hats)
		case.appearance = look
		-- a false name, but one that goes with the face
		case.name = Looks.name(rng, Looks.isFemale(wanted.name))
		for _, doc in case.documents do
			doc.fields.name = case.name
		end
		local passport = Evaluator.document(case, "Passport")
		if passport then
			passport.photo = Looks.photoOf(look)
		end
		return true
	end,
}
CaseGenerator.Flaws = Flaws

-- A believable but wrong answer to a question.
function CaseGenerator.wrongAnswer(rng: Rng, question: string, truth: Types.FieldValue): Types.FieldValue
	if question == "purpose" then
		return rng:pickOther(World.Purposes, truth :: string)
	elseif question == "origin" then
		return rng:pickOther(World.Origins, truth :: string)
	elseif question == "job" then
		return rng:pickOther(World.Jobs, truth :: string)
	elseif question == "goods" then
		return rng:pickOther(World.Goods, truth :: string)
	elseif question == "stay" then
		local days = truth :: number
		return if days > 6 and rng:chance(0.5) then math.floor(days / 2) else days + rng:int(3, 12)
	end
	local offset = rng:int(2, 9)
	return (truth :: number) + (if rng:chance(0.5) then offset else -offset)
end

local MISTAKES = {
	"expired",
	"missing",
	"originBanned",
	"stayTooLong",
	"goodsBanned",
	"sick",
	"expired",
	"missing",
}
local FRAUDS = { "nameMismatch", "numberMismatch", "photoMismatch", "plateMismatch", "contradiction" }

local function intentWeights(ctx: ShiftContext): { [string]: number }
	local d = ctx.difficulty
	return {
		honest = 50 - 8 * d,
		mistake = 24 - 6 * d,
		fraud = 14 + 6 * d,
		smuggler = if ctx.day <= 1 then 5 else 9 + 5 * d,
		spy = if ctx.day <= 1 then 0 else 4 + 4 * d,
		wanted = 5 + 2 * d,
	}
end

local function applyOne(rng: Rng, case: Case, ctx: ShiftContext, names: { string }): string?
	for _, name in rng:shuffle(names) do
		if Flaws[name](rng, case, ctx) then
			return name
		end
	end
	return nil
end

local function build(rng: Rng, ctx: ShiftContext, kind: Types.StationKind, options: Options): Case
	local case = validCase(rng, ctx, kind, options)
	local intent = options.intent or rng:weighted(intentWeights(ctx))
	case.intent = intent

	if options.flaws then
		for _, name in options.flaws do
			Flaws[name](rng, case, ctx)
		end
		return case
	end

	if intent == "mistake" then
		applyOne(rng, case, ctx, MISTAKES)
	elseif intent == "fraud" then
		applyOne(rng, case, ctx, FRAUDS)
		case.stress = rng:int(48, 82)
		if rng:chance(0.3) then
			case.bribe = rng:int(3, 9) * 10
		end
	elseif intent == "smuggler" then
		Flaws.contraband(rng, case, ctx)
		case.stress = rng:int(62, 95)
		-- there is always a second hint besides the nerves
		if case.vehicle and Evaluator.document(case, "CargoManifest") then
			applyOne(rng, case, ctx, { "weightMismatch", "contradiction" })
		elseif rng:chance(0.55) then
			Flaws.contradiction(rng, case, ctx)
		end
		if rng:chance(0.35) then
			case.bribe = rng:int(8, 20) * 10
		end
	elseif intent == "spy" then
		Flaws.forgedSeal(rng, case, ctx)
		if rng:chance(0.4) then
			Flaws.photoMismatch(rng, case, ctx)
		end
		-- spies are trained: calmer than smugglers
		case.stress = rng:int(20, 60)
	elseif intent == "wanted" then
		Flaws.wantedFace(rng, case, ctx)
		case.stress = rng:int(55, 90)
	end
	return case
end

function CaseGenerator.generate(rng: Rng, ctx: ShiftContext, options: Options?): Case
	local opts: Options = options or {}
	local kind: Types.StationKind = opts.kind or "Pedestrian"
	local case = build(rng, ctx, kind, opts)
	-- The evaluator has the last word: an honest traveler has no problem at
	-- all, everybody else has at least one.
	for _ = 1, 12 do
		local problems = Evaluator.problems(case, ctx)
		local clean = #problems == 0
		if opts.flaws or (case.intent == "honest") == clean then
			break
		end
		case = build(rng, ctx, kind, opts)
	end
	return case
end

return CaseGenerator
