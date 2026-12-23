--!strict
-- Turns a decision into pay, a citation and consequences for the city.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.Config.GameConfig)
local Types = require(Shared.Types)
local World = require(Shared.Config.World)
local Evaluator = require(script.Parent.Evaluator)

local Pay = GameConfig.Pay

local Scoring = {}

-- What the guard proved before deciding.
export type Evidence = {
	searched: boolean,
	found: boolean?, -- nil: whatever there was
	uv: { [string]: boolean }, -- document id → was it checked
	registryHit: boolean,
	flags: { [string]: boolean },
}

Scoring.Incidents = {
	shooting = { city = { security = -14, trust = -6 } },
	explosion = { city = { security = -22, economy = -10, health = -8, trust = -8 } },
	inflation = { city = { economy = -14 } },
	blackmarket = { city = { economy = -8, security = -3 } },
	sabotage = { city = { security = -10, economy = -10 } },
	epidemic = { city = { health = -18, economy = -4 } },
	robbery = { city = { security = -10, economy = -5 } },
	fraud = { city = { economy = -4, trust = -2 } },
	shortage = { city = { health = -9, trust = -4 } },
	protest = { city = { trust = -10 } },
} :: { [string]: { city: Types.CityDelta } }

function Scoring.contrabandInfo(id: string): { id: string, harm: string, severity: number }
	for _, item in World.Contraband do
		if item.id == id then
			return item
		end
	end
	return World.Contraband[1]
end

function Scoring.hasEvidence(problems: { Types.Problem }, evidence: Evidence): boolean
	for _, problem in problems do
		if problem.level == "Arrest" then
			local flag = Evaluator.flagId(problem)
			if problem.code == "contraband" and evidence.searched and evidence.found ~= false then
				return true
			elseif problem.code == "forgedSeal" and problem.doc and evidence.uv[problem.doc] then
				return true
			elseif problem.code == "wanted" and evidence.registryHit then
				return true
			elseif flag and evidence.flags[flag] then
				return true
			end
		end
	end
	return false
end

local function incidentFor(case: Types.Case, problems: { Types.Problem }): string?
	if case.contraband then
		return Scoring.contrabandInfo(case.contraband).harm
	end
	for _, problem in problems do
		if problem.code == "wanted" then
			return "robbery"
		elseif problem.code == "sick" then
			return "epidemic"
		elseif problem.code == "forgedSeal" then
			return "sabotage"
		end
	end
	for _, problem in problems do
		if problem.code == "photoMismatch" or problem.code == "nameMismatch" or problem.code == "weightMismatch" then
			return "fraud"
		end
	end
	return nil
end

function Scoring.evaluate(
	case: Types.Case,
	ctx: Types.ShiftContext,
	evidence: Evidence,
	verdict: Types.Verdict,
	streak: number
): Types.Outcome
	local problems = Evaluator.problems(case, ctx)
	local best = Evaluator.best(problems)

	local validFlags: { [string]: boolean } = {}
	for _, problem in problems do
		local id = Evaluator.flagId(problem)
		if id then
			validFlags[id] = true
		end
	end
	local correctFlags, wrongFlags = 0, 0
	for flag in evidence.flags do
		if validFlags[flag] then
			correctFlags += 1
		else
			wrongFlags += 1
		end
	end

	local grade: "Correct" | "Partial" | "Wrong" = "Wrong"
	local cash, xp = 0, 0
	local citation: string? = nil
	local city: Types.CityDelta = {}
	local incident: string? = nil

	if verdict == best then
		if verdict == "Arrest" and not Scoring.hasEvidence(problems, evidence) then
			grade = "Partial"
			citation = "noEvidence"
		else
			grade = "Correct"
		end
	elseif best == "Arrest" and verdict == "Deny" then
		grade = "Partial"
	elseif best == "Arrest" and verdict == "Approve" then
		citation = "criminalEntered"
	elseif best == "Deny" and verdict == "Approve" then
		citation = "invalidEntered"
	elseif best == "Deny" and verdict == "Arrest" then
		citation = "excessiveArrest"
	elseif verdict == "Deny" then
		citation = "honestDenied"
	else
		citation = "innocentArrested"
	end

	if grade == "Correct" then
		cash = Pay.Correct + math.min(streak * Pay.StreakStep, Pay.StreakCap)
		xp = Pay.CorrectXp
		if verdict == "Arrest" then
			cash += 15
			xp += 10
			city.security = 2
		elseif verdict == "Approve" then
			city.economy = 1
			city.trust = 1
		end
	elseif grade == "Partial" then
		cash = Pay.Partial
		xp = Pay.PartialXp
	else
		local severe = citation == "criminalEntered" or citation == "innocentArrested"
		cash = -(if severe then Pay.SevereFine else Pay.CitationFine)
		if verdict == "Approve" then
			incident = incidentFor(case, problems)
		elseif citation == "honestDenied" then
			city.trust = -2
			city.economy = -1
		elseif citation == "excessiveArrest" then
			city.trust = -2
		else
			city.trust = -6
		end
	end

	-- Searched, and the smuggler was quicker. Nobody can blame the guard.
	if
		citation == "criminalEntered"
		and case.contraband
		and evidence.searched
		and evidence.found == false
		and #problems == 1
	then
		grade = "Partial"
		cash = 0
		xp = Pay.PartialXp
		citation = "fooled"
		incident = nil -- it happens when the goods are delivered
	end

	-- A backpack that had to be opened under today's orders and was not.
	if
		verdict == "Approve"
		and grade == "Correct"
		and Evaluator.rule(ctx, "searchBackpacks")
		and case.kind == "Pedestrian"
		and case.appearance.backpack
		and not evidence.searched
	then
		grade = "Partial"
		cash = Pay.Partial
		xp = Pay.PartialXp
		citation = "searchSkipped"
	end

	-- The rulebook does not care that the city needs this person. The city does.
	if case.needed then
		if verdict == "Approve" then
			city.health = (city.health or 0) + 8
			incident = nil
		else
			incident = "shortage"
		end
	end

	cash += correctFlags * Pay.FlagBonus - wrongFlags * Pay.FlagPenalty
	xp += correctFlags * 3

	return {
		verdict = verdict,
		best = best,
		grade = grade,
		cash = cash,
		xp = math.max(xp, 0),
		citation = citation,
		problems = problems,
		city = city,
		incident = incident,
		correctFlags = correctFlags,
		wrongFlags = wrongFlags,
	}
end

-- Letter for the end-of-shift report.
function Scoring.shiftGrade(processed: number, correct: number, partial: number): string
	if processed == 0 then
		return "–"
	end
	local score = (correct + partial * 0.5) / processed
	if score >= 0.95 and processed >= 8 then
		return "S"
	elseif score >= 0.85 then
		return "A"
	elseif score >= 0.7 then
		return "B"
	elseif score >= 0.5 then
		return "C"
	end
	return "D"
end

return Scoring
