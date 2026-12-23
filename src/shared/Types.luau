--!strict
-- Every shape that crosses a module or network boundary lives here.

export type Verdict = "Approve" | "Deny" | "Arrest"
export type StationKind = "Pedestrian" | "Vehicle"
export type RoleName = "Guard" | "Traveler"
export type PhaseName = "Intermission" | "Briefing" | "Shift" | "Report"

export type Appearance = {
	skin: number,
	hair: string,
	hairColor: number,
	beard: string,
	glasses: boolean,
	hat: string,
	jacket: number,
	pants: number,
	shoes: number,
	backpack: boolean,
	top: string, -- the cut, see World.Tops
	print: string,
	bottom: string,
	face: string, -- a mood, never a feature: photos do not show it
}

export type FieldValue = string | number

export type Seal = {
	glyph: string,
	color: number, -- index in Documents.SealColors
	rings: number,
}

export type Document = {
	id: string,
	kind: string,
	fields: { [string]: FieldValue },
	seal: Seal,
	photo: Appearance?,
}

-- A value the client formats in its own language: `format` says how.
export type Param = { format: string, value: FieldValue }
export type Message = { key: string, params: { [string]: Param }? }

export type Problem = {
	code: string,
	level: "Deny" | "Arrest",
	doc: string?,
	field: string?,
	param: FieldValue?,
}

export type Rule = { id: string, param: string? }

export type Wanted = { name: string, appearance: Appearance, crime: string, reward: number }

export type ShiftContext = {
	day: number,
	difficulty: number,
	rules: { Rule },
	wanted: { Wanted },
}

export type VehicleInfo = {
	model: string,
	color: number,
	plate: string,
	measuredWeight: number,
}

export type CityDelta = { [string]: number }

export type StoryRef = { character: string, stage: number }

-- The full truth about a traveler. NEVER leaves the server.
export type Case = {
	id: string,
	kind: StationKind,
	intent: string,
	name: string,
	appearance: Appearance,
	documents: { Document },
	answers: { [string]: FieldValue },
	stress: number,
	contraband: string?,
	hiddenIn: string?,
	vehicle: VehicleInfo?,
	bribe: number?,
	line: string?,
	story: StoryRef?,
	needed: string?, -- a profession the city misses if refused
}

-- What the guard's screen is allowed to know.
export type CaseView = {
	id: string,
	kind: StationKind,
	appearance: Appearance,
	documents: { Document },
	vehicle: VehicleInfo?,
	bribe: number?,
	line: string?,
	questions: { string },
	log: { LogEntry },
	uv: { [string]: boolean },
	searched: boolean,
	stressReading: number?,
	registry: string?,
	flags: { [string]: boolean },
	isPlayer: boolean?,
}

export type LogEntry = {
	kind: "Question" | "Answer" | "Finding" | "Speech",
	key: string,
	params: { [string]: Param }?,
	alert: boolean?,
}

export type Outcome = {
	verdict: Verdict,
	best: Verdict,
	grade: "Correct" | "Partial" | "Wrong",
	cash: number,
	xp: number,
	citation: string?,
	problems: { Problem },
	city: CityDelta,
	incident: string?,
	correctFlags: number,
	wrongFlags: number,
}

export type ShiftReport = {
	day: number,
	processed: number,
	correct: number,
	partial: number,
	wrong: number,
	cash: number,
	xp: number,
	fines: number,
	bribes: number,
	caughtBribes: boolean,
	grade: string,
	bestStreak: number,
	promoted: number?,
	mistakes: { Mistake },
	city: { [string]: number },
	headlines: { Message },
	failed: boolean,
	role: RoleName,
	missionsDone: number,
}

export type Mistake = { name: string, verdict: Verdict, best: Verdict, problem: Problem? }

return nil
