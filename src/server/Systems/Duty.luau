--!strict
-- What decisions lead to: delayed pay and citations, incidents in the city,
-- and the tally for the end-of-shift report.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.Config.GameConfig)
local Net = require(Shared.Net)
local Signal = require(Shared.Util.Signal)
local Types = require(Shared.Types)
local City = require(script.Parent.Parent.Logic.City)
local Scoring = require(script.Parent.Parent.Logic.Scoring)
local PlayerData = require(script.Parent.PlayerData)
local State = require(script.Parent.State)

export type Tally = {
	processed: number,
	correct: number,
	partial: number,
	wrong: number,
	cash: number,
	xp: number,
	fines: number,
	bribes: number,
	streak: number,
	shownStreak: number, -- what the guard has been told so far
	bestStreak: number,
	mistakes: { Types.Mistake },
	missionsDone: number,
	startRank: number,
}

local Duty = {}
Duty.CityFell = Signal.new() -- (stat)

type Goal = { id: string, target: number, progress: number, done: boolean, cash: number, xp: number }

local tallies: { [Player]: Tally } = {}
local goals: { [Player]: Goal } = {}
local random = Random.new()

type Pending = { due: number, run: () -> () }
local pending: { Pending } = {}

function Duty.tally(player: Player): Tally
	local tally = tallies[player]
	if not tally then
		tally = {
			processed = 0,
			correct = 0,
			partial = 0,
			wrong = 0,
			cash = 0,
			xp = 0,
			fines = 0,
			bribes = 0,
			streak = 0,
			shownStreak = 0,
			bestStreak = 0,
			mistakes = {},
			missionsDone = 0,
			startRank = PlayerData.rank(player),
		}
		tallies[player] = tally
	end
	return tally
end

function Duty.reset()
	tallies = {}
	goals = {}
	for _, player in Players:GetPlayers() do
		player:SetAttribute("Streak", nil)
	end
	Net.sendAll("Goal", nil)
end

function Duty.later(seconds: number, run: () -> ())
	table.insert(pending, { due = os.clock() + seconds, run = run })
end

function Duty.sendCity(player: Player?)
	local payload = { stats = State.city.stats, headlines = State.city.headlines }
	if player then
		Net.send(player, "City", payload)
	else
		Net.sendAll("City", payload)
	end
end

function Duty.changeCity(delta: Types.CityDelta)
	if next(delta) == nil then
		return
	end
	State.city:apply(delta)
	Duty.sendCity()
	local stat = State.city:fallen()
	if stat then
		Duty.CityFell:fire(stat)
	end
end

function Duty.headline(key: string, params: { [string]: Types.Param }?)
	State.city:addHeadline({ key = key, params = params })
	Duty.sendCity()
end

-- `share` softens the damage: many small smugglers are not many disasters.
function Duty.incident(kind: string, who: string?, headline: string?, share: number?)
	local spec = Scoring.Incidents[kind]
	if not spec then
		return
	end
	State.city:addHeadline({
		key = headline or ("headline." .. kind .. (if who then ".named" else "")),
		params = if who then { name = { format = "text", value = who } } else nil,
	})
	Net.sendAll("WorldEvent", "incident", kind, headline)
	local delta: Types.CityDelta = {}
	for stat, amount in spec.city do
		delta[stat] = amount * (share or 1)
	end
	Duty.changeCity(delta)
	Duty.sendCity()
end

function Duty.notice(player: Player, key: string, tone: string, params: { [string]: Types.Param }?)
	Net.send(player, "Notice", key, tone, params)
end

function Duty.noticeRole(role: Types.RoleName, key: string, tone: string, params: { [string]: Types.Param }?)
	for _, player in Players:GetPlayers() do
		if player:GetAttribute("Role") == role then
			Duty.notice(player, key, tone, params)
		end
	end
end

-- Cash and XP for something outside the booth (runner caught, mission done …).
function Duty.bonus(player: Player, cash: number, xp: number, key: string, params: { [string]: Types.Param }?)
	local tally = Duty.tally(player)
	tally.cash += cash
	tally.xp += xp
	PlayerData.reward(player, cash, xp)
	local values = if params then table.clone(params) else {} :: { [string]: Types.Param }
	values.cash = { format = "cash", value = cash }
	Duty.notice(player, key, if cash >= 0 then "good" else "bad", values)
end

local function sendGoal(player: Player, goal: Goal)
	Net.send(player, "Goal", {
		id = goal.id,
		target = goal.target,
		progress = math.min(goal.progress, goal.target),
		done = goal.done,
	})
end

-- Every guard gets one goal per shift, the first time they sit down.
function Duty.assignGoal(player: Player)
	if goals[player] then
		return
	end
	local options: { typeof(GameConfig.Goals[1]) } = {}
	for _, spec in GameConfig.Goals do
		if State.day >= spec.fromDay then
			table.insert(options, spec)
		end
	end
	local spec = options[random:NextInteger(1, #options)]
	local goal: Goal = {
		id = spec.id,
		target = spec.target,
		progress = 0,
		done = false,
		cash = spec.cash,
		xp = spec.xp,
	}
	goals[player] = goal
	sendGoal(player, goal)
end

-- Runs together with the pay, never earlier: a counter that jumps right after
-- the stamp would tell the guard whether the verdict was right.
local function advanceGoal(player: Player, outcome: Types.Outcome, streak: number)
	local goal = goals[player]
	if not goal or goal.done then
		return
	end
	local before = goal.progress
	if goal.id == "streak" then
		goal.progress = streak
	elseif goal.id == "evidence" then
		goal.progress += outcome.correctFlags
	elseif goal.id == "arrests" then
		if outcome.verdict == "Arrest" and outcome.grade == "Correct" then
			goal.progress += 1
		end
	elseif outcome.grade == "Correct" then
		goal.progress += 1
	end
	if goal.progress == before then
		return
	end
	goal.done = goal.progress >= goal.target
	sendGoal(player, goal)
	if goal.done then
		Duty.bonus(player, goal.cash, goal.xp, "goal.done")
	end
end

local function settle(player: Player, case: Types.Case, outcome: Types.Outcome)
	local factor = State.city:payFactor()
	local cash = outcome.cash
	if cash > 0 then
		cash = math.floor(cash * factor)
	end
	if State.inspection then
		cash *= 2
	end
	local tally = Duty.tally(player)
	tally.cash += cash
	tally.xp += outcome.xp
	if cash < 0 then
		tally.fines -= cash
	end
	PlayerData.reward(player, cash, outcome.xp)
	if outcome.grade == "Correct" then
		tally.shownStreak += 1
	elseif outcome.grade == "Wrong" then
		tally.shownStreak = 0
	end
	player:SetAttribute("Streak", tally.shownStreak)

	local params: { [string]: Types.Param } = {
		name = { format = "text", value = case.name },
		cash = { format = "cash", value = cash },
	}
	local citation = outcome.citation
	if citation then
		Duty.notice(player, "citation." .. citation, if outcome.grade == "Wrong" then "bad" else "warn", params)
	else
		Duty.notice(player, "decision." .. string.lower(outcome.grade), "good", params)
	end
	advanceGoal(player, outcome, tally.shownStreak)
end

function Duty.streak(player: Player): number
	return Duty.tally(player).streak
end

-- Called by the booth once a verdict is final.
function Duty.process(player: Player, case: Types.Case, outcome: Types.Outcome, bribe: number)
	local tally = Duty.tally(player)
	tally.processed += 1
	if outcome.grade == "Correct" then
		tally.correct += 1
		tally.streak += 1
		tally.bestStreak = math.max(tally.bestStreak, tally.streak)
	elseif outcome.grade == "Partial" then
		tally.partial += 1
	else
		tally.wrong += 1
		tally.streak = 0
		if #tally.mistakes < 6 then
			table.insert(tally.mistakes, {
				name = case.name,
				verdict = outcome.verdict,
				best = outcome.best,
				problem = outcome.problems[1],
			})
		end
	end
	if bribe > 0 then
		tally.bribes += bribe
		PlayerData.reward(player, bribe, 0)
	end

	PlayerData.update(player, function(profile)
		profile.stats.processed += 1
		if outcome.grade == "Correct" then
			profile.stats.correct += 1
		end
		if outcome.verdict == "Arrest" and outcome.best == "Arrest" then
			profile.stats.arrests += 1
		end
		profile.stats.bestStreak = math.max(profile.stats.bestStreak, tally.streak)
		local story = case.story
		if story then
			profile.story[story.character] = { visits = story.stage, last = outcome.verdict, day = State.day }
		end
	end)

	local delayRange = GameConfig.CitationDelay
	Duty.later(random:NextNumber(delayRange[1], delayRange[2]), function()
		if player.Parent == Players then
			settle(player, case, outcome)
		end
		Duty.changeCity(outcome.city)
	end)

	local incident = outcome.incident
	if incident then
		local range = GameConfig.IncidentDelay
		Duty.later(random:NextNumber(range[1], range[2]), function()
			Duty.incident(incident, case.name)
		end)
	end

	local story = case.story
	if story then
		Duty.later(random:NextNumber(15, 30), function()
			Duty.headline(`story.{story.character}.{story.stage}.{outcome.verdict}`)
		end)
	end
end

-- Runs everything still waiting. Used when the shift ends.
function Duty.flush()
	local list = pending
	pending = {}
	table.sort(list, function(a: Pending, b: Pending)
		return a.due < b.due
	end)
	for _, item in list do
		item.run()
	end
end

-- Bribes are only discovered at the end of the shift.
local function audit(player: Player, tally: Tally): boolean
	if tally.bribes <= 0 or random:NextNumber() >= GameConfig.Bribe.AuditChance then
		return false
	end
	local fine = tally.bribes * GameConfig.Bribe.FineMultiplier
	tally.fines += fine
	tally.cash -= fine
	PlayerData.reward(player, -fine, 0)
	return true
end

function Duty.report(player: Player, failed: boolean): Types.ShiftReport
	local tally = Duty.tally(player)
	local caught = audit(player, tally)
	local rank = PlayerData.rank(player)
	return {
		day = State.day,
		processed = tally.processed,
		correct = tally.correct,
		partial = tally.partial,
		wrong = tally.wrong,
		cash = tally.cash,
		xp = tally.xp,
		fines = tally.fines,
		bribes = tally.bribes,
		caughtBribes = caught,
		grade = Scoring.shiftGrade(tally.processed, tally.correct, tally.partial),
		bestStreak = tally.bestStreak,
		promoted = if rank > tally.startRank then rank else nil,
		mistakes = tally.mistakes,
		city = table.clone(State.city.stats),
		headlines = table.clone(State.city.headlines),
		failed = failed,
		role = (player:GetAttribute("Role") or "Guard") :: any,
		missionsDone = tally.missionsDone,
	}
end

function Duty.newCity()
	State.city = City.new()
	Duty.sendCity()
end

function Duty.start()
	Players.PlayerRemoving:Connect(function(player)
		tallies[player] = nil
		goals[player] = nil
	end)
	while true do
		task.wait(0.5)
		local now = os.clock()
		for index = #pending, 1, -1 do
			local item = pending[index]
			if item and item.due <= now then
				table.remove(pending, index)
				task.spawn(item.run)
			end
		end
	end
end

return Duty
