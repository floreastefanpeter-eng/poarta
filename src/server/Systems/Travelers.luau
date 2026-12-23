--!strict
-- Player travelers: a false or true identity, a secret mission, and three ways
-- into the city: honest papers, a good lie, or a hole in the fence. What they
-- do inside is a quest that belongs to their reason to come (Config/Quests).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.Config.GameConfig)
local Net = require(Shared.Net)
local Quests = require(Shared.Config.Quests)
local Rng = require(Shared.Util.Rng)
local Signal = require(Shared.Util.Signal)
local Types = require(Shared.Types)
local CaseGenerator = require(script.Parent.Parent.Logic.CaseGenerator)
local Evaluator = require(script.Parent.Parent.Logic.Evaluator)
local QuestRun = require(script.Parent.Parent.Logic.QuestRun)
local Scoring = require(script.Parent.Parent.Logic.Scoring)
local Combat = require(script.Parent.Combat)
local Duty = require(script.Parent.Duty)
local MapRefs = require(script.Parent.MapRefs)
local PlayerData = require(script.Parent.PlayerData)
local Spawner = require(script.Parent.Spawner)
local State = require(script.Parent.State)
local Stations = require(script.Parent.Stations)

type Status = "Outside" | "Queued" | "Called" | "Inspected" | "Approved" | "Wanted" | "Cell"
type Bonus = { id: string, state: "open" | "won" | "lost" }

type Run = {
	case: Types.Case,
	kind: string, -- clean, refugee, smuggler, spy
	quest: QuestRun.State,
	bonus: Bonus,
	enteredAt: number?, -- first step into the city
	status: Status,
	position: number,
	station: string?,
	illegalSince: number?,
	alarmAt: number?,
	untilTime: number?,
	token: number,
}

local Travelers = {}
Travelers.QuestDone = Signal.new() -- (player, bonusWon)
Travelers.TookPart = Signal.new() -- (player)

local runs: { [Player]: Run } = {}
local parts: { [Player]: boolean } = {} -- really played as a traveler this shift
local rng = Rng.new(os.time() + 77)
local tokens = 0

type PendingQuestion = { options: { Types.FieldValue }, answer: Types.FieldValue?, asked: number }
local questions: { [Player]: PendingQuestion } = {}
local mistaken: { [Player]: boolean } = {} -- gave a wrong answer on this journey

-- `os.clock` belongs to this server; clients count in server time.
local function serverTime(clock: number): number
	return workspace:GetServerTimeNow() + (clock - os.clock())
end

local function questView(player: Player, run: Run)
	local quest = run.quest
	local spec = QuestRun.spec(quest)
	local step = QuestRun.current(quest)
	local profile = PlayerData.get(player)
	local riddle = step ~= nil and step.order == "riddle"
	local points = {}
	if not riddle then
		for _, place in quest.open do
			table.insert(points, MapRefs.destination(place).Position)
		end
	end
	local holdAt = quest.holdAt
	return {
		id = quest.id,
		kind = run.kind,
		step = quest.step,
		steps = #spec.steps,
		left = #quest.open,
		points = points,
		riddle = if riddle then quest.open[1] else nil,
		deadline = if quest.deadline then serverTime(quest.deadline) else nil,
		hold = if holdAt and step then { from = serverTime(holdAt), seconds = step.hold } else nil,
		pay = spec.pay,
		bonus = run.bonus,
		new = profile ~= nil and profile.quests[quest.id] == nil,
	}
end

local function send(player: Player)
	local run = runs[player]
	if not run then
		Net.send(player, "Traveler", nil)
		return
	end
	local problems = {}
	for _, problem in Evaluator.problems(run.case, State.ctx) do
		table.insert(problems, { code = problem.code, doc = problem.doc, field = problem.field, param = problem.param })
	end
	Net.send(player, "Traveler", {
		documents = run.case.documents,
		appearance = run.case.appearance,
		problems = problems,
		contraband = run.case.contraband,
		mission = questView(player, run),
		status = run.status,
		queuePosition = run.position,
		station = run.station,
		untilTime = run.untilTime,
	})
end

local function setStatus(player: Player, run: Run, status: Status)
	run.status = status
	player:SetAttribute("Wanted", status == "Wanted" or nil)
	player:SetAttribute("Stamped", status == "Approved" or nil)
	send(player)
end

local function newRun(player: Player): Run
	local kind = rng:weighted({ clean = 40, refugee = 18, smuggler = 26, spy = 16 })
	local flaws: { string } = {}
	local intent = "honest"
	if kind == "refugee" then
		intent = "mistake"
		flaws = { rng:pick({ "expired", "missing", "nameMismatch" }) }
	elseif kind == "smuggler" then
		intent = "smuggler"
		flaws = { "contraband" }
	elseif kind == "spy" then
		intent = "spy"
		flaws = { rng:pick({ "forgedSeal", "photoMismatch" }) }
	end
	local case = CaseGenerator.generate(rng, State.ctx, { kind = "Pedestrian", intent = intent, flaws = flaws })
	case.stress = rng:int(25, 45)
	tokens += 1
	local profile = PlayerData.get(player)
	local id = QuestRun.pick(rng, kind, case.answers.purpose, if profile then profile.quests else {})
	return {
		case = case,
		kind = kind,
		quest = QuestRun.new(id, rng, os.clock()),
		bonus = { id = rng:pick(Quests.Bonuses), state = "open" },
		status = "Outside",
		position = 0,
		token = tokens,
	}
end

local function settleBonus(run: Run, id: string, won: boolean)
	local bonus = run.bonus
	if bonus.id == id and bonus.state == "open" then
		bonus.state = if won then "won" else "lost"
	end
end

local function takePart(player: Player)
	if not parts[player] then
		parts[player] = true
		Travelers.TookPart:fire(player)
	end
end

-- Waiting at the bus stop all shift does not bring anybody closer to the gate.
function Travelers.tookPart(player: Player): boolean
	return parts[player] == true
end

function Travelers.forgetParts()
	parts = {}
end

-- A fresh identity at the bus stop.
function Travelers.begin(player: Player)
	Stations.withdraw(player)
	questions[player] = nil
	mistaken[player] = nil
	local run = newRun(player)
	runs[player] = run
	Spawner.traveler(player, run.case.appearance)
	Combat.give(player, if run.case.contraband == "pistols" then { "Pistol" } else {})
	setStatus(player, run, "Outside")
end

function Travelers.stop(player: Player)
	if runs[player] then
		runs[player] = nil
		questions[player] = nil
		Stations.withdraw(player)
		player:SetAttribute("Wanted", nil)
		player:SetAttribute("Stamped", nil)
		send(player)
	end
end

local function restartAfter(player: Player, seconds: number)
	local run = runs[player]
	if not run then
		return
	end
	local token = run.token
	task.delay(seconds, function()
		local now = runs[player]
		if now and now.token == token and player.Parent == Players and State.phase == "Shift" then
			Travelers.begin(player)
		end
	end)
end

local function imprison(player: Player)
	local run = runs[player]
	if not run then
		return
	end
	Stations.withdraw(player)
	local cells = MapRefs.points("Cell")
	Combat.give(player, {})
	Spawner.teleport(player, rng:pick(cells))
	run.untilTime = workspace:GetServerTimeNow() + GameConfig.Cell.PlayerSeconds
	setStatus(player, run, "Cell")
	restartAfter(player, GameConfig.Cell.PlayerSeconds)
end

local function onJudged(player: Player, verdict: Types.Verdict, searched: boolean)
	local run = runs[player]
	if not run then
		return
	end
	questions[player] = nil
	if verdict == "Approve" then
		Duty.notice(player, "traveler.approved", "good")
		settleBonus(run, "unsearched", not searched)
		settleBonus(run, "flawless", not mistaken[player])
		setStatus(player, run, "Approved")
	elseif verdict == "Deny" then
		Duty.bonus(player, 5, 5, "traveler.denied")
		run.untilTime = workspace:GetServerTimeNow() + 6
		setStatus(player, run, "Outside")
		restartAfter(player, 6)
	else
		Duty.notice(player, "traveler.arrested", "bad")
		imprison(player)
	end
end

local function completeQuest(player: Player, run: Run)
	local settings = GameConfig.Traveler
	local quest = run.quest
	local pay = QuestRun.spec(quest).pay
	if quest.late then
		pay *= settings.LateShare
	end
	if run.status == "Wanted" then
		pay *= settings.LoudShare -- noisy work pays less
	end
	settleBonus(run, "quiet", true)
	settleBonus(run, "swift", os.clock() - (run.enteredAt or 0) <= settings.SwiftSeconds)
	local bonus = run.bonus.state == "won"
	local profile = PlayerData.get(player)
	local first = profile ~= nil and profile.quests[quest.id] == nil
	Duty.tally(player).missionsDone += 1
	PlayerData.update(player, function(data)
		data.stats.missions += 1
		data.quests[quest.id] = (data.quests[quest.id] or 0) + 1
	end)
	-- everything in one sum, and one line that says why it is more
	local extra = (if first then QuestRun.spec(quest).pay * settings.FirstTimeShare else 0)
		+ (if bonus then settings.BonusCash else 0)
	local xp = settings.Xp + (if bonus then settings.BonusXp else 0)
	Duty.bonus(player, math.floor(pay + extra), xp, `quest.{quest.id}.end`)
	if extra > 0 then
		local key = if first and bonus then "traveler.both" elseif first then "traveler.firstTime" else "traveler.bonus"
		Duty.notice(player, key, "good", { cash = { format = "cash", value = math.floor(extra) } })
	end
	Travelers.QuestDone:fire(player, bonus)

	local contraband = run.case.contraband
	local name = run.case.name
	if contraband then
		Duty.later(8, function()
			Duty.incident(Scoring.contrabandInfo(contraband).harm, name)
		end)
	elseif run.kind == "spy" then
		Duty.later(8, function()
			Duty.incident("sabotage", name)
		end)
	end
	Travelers.begin(player)
end

local function rootPosition(player: Player): Vector3?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	return if root then root.Position else nil
end

local function flat(offset: Vector3): number
	return Vector3.new(offset.X, 0, offset.Z).Magnitude
end

local function guardNear(position: Vector3): boolean
	for _, other in Players:GetPlayers() do
		if other:GetAttribute("Role") == "Guard" then
			local at = rootPosition(other)
			if at and flat(at - position) < GameConfig.Traveler.WatchRadius then
				return true
			end
		end
	end
	return false
end

-- One look at the quest. Returns false when the journey is over.
local function follow(player: Player, run: Run, position: Vector3): boolean
	local quest = run.quest
	local near: string? = nil
	local nearest = GameConfig.Traveler.ReachRadius
	for _, place in quest.open do
		local distance = flat(MapRefs.destination(place).Position - position)
		if distance < nearest then
			near, nearest = place, distance
		end
	end
	local finished = quest.step
	local event = QuestRun.tick(quest, rng, near, guardNear(position), os.clock())
	if not event then
		return true
	end
	if event == "done" then
		completeQuest(player, run)
		return false
	elseif event == "step" then
		Duty.notice(player, `quest.{quest.id}.{finished}.done`, "good")
		local step = QuestRun.current(quest)
		Spawner.carry(player, if step then step.carry else nil)
	elseif event == "late" then
		Duty.notice(player, "traveler.late", "bad")
	elseif event == "seen" then
		Duty.notice(player, "traveler.seen", "warn")
	elseif event == "wrong" then
		Duty.notice(player, "traveler.wrongPlace." .. rng:int(1, 3), "warn")
	end
	send(player)
	return true
end

local function watch(player: Player, run: Run)
	local position = rootPosition(player)
	if not position or run.status == "Cell" then
		return
	end
	local inCity = MapRefs.inZone("City", position)
	local now = os.clock()
	if inCity and not run.enteredAt then
		run.enteredAt = now
	end

	if inCity and run.status ~= "Approved" and run.status ~= "Wanted" then
		local since = run.illegalSince
		if not since then
			run.illegalSince = now
			Duty.notice(player, "traveler.trespass", "warn")
		elseif now - since > GameConfig.Traveler.IllegalEntryGrace then
			Stations.withdraw(player)
			takePart(player)
			for _, id in { "quiet", "flawless", "unsearched" } do
				settleBonus(run, id, false)
			end
			run.alarmAt = now
			run.untilTime = workspace:GetServerTimeNow() + GameConfig.Traveler.EscapeSeconds
			setStatus(player, run, "Wanted")
			Duty.noticeRole("Guard", "notice.intruder", "bad")
			Net.sendAll("WorldEvent", "intruder", player.UserId)
		end
	elseif not inCity then
		run.illegalSince = nil
	end

	if run.status == "Approved" or run.status == "Wanted" then
		if inCity and not follow(player, run, position) then
			return
		end
	end
	local alarmAt = run.alarmAt
	if run.status == "Wanted" and alarmAt and now - alarmAt > GameConfig.Traveler.EscapeSeconds then
		-- the guards lost the trail: blend in with the crowd
		Duty.notice(player, "traveler.lostThem", "good")
		run.alarmAt = nil
		run.untilTime = nil
		setStatus(player, run, "Approved")
	end
end

local function askPlayer(player: Player, case: Types.Case, question: string): Types.FieldValue?
	local truth = case.answers[question]
	if truth == nil then
		return nil
	end
	local options: { Types.FieldValue } = { truth }
	for _ = 1, 20 do
		if #options >= 3 then
			break
		end
		local wrong = CaseGenerator.wrongAnswer(rng, question, truth)
		if not table.find(options, wrong) then
			table.insert(options, wrong)
		end
	end
	options = rng:shuffle(options)
	local pending: PendingQuestion = { options = options, asked = os.clock() }
	questions[player] = pending
	Net.send(player, "Question", question, options, GameConfig.PlayerAnswerTime)
	while pending.answer == nil and os.clock() - pending.asked < GameConfig.PlayerAnswerTime do
		if questions[player] ~= pending then
			break
		end
		task.wait(0.1)
	end
	if questions[player] == pending then
		questions[player] = nil
	end
	Net.send(player, "Question", nil)
	-- hesitation and lies make the meter climb
	local waited = os.clock() - pending.asked
	local answer = pending.answer
	if answer == nil then
		answer = rng:pick(options)
		case.stress = math.min(100, case.stress + 25)
	elseif waited > 4 then
		case.stress = math.min(100, case.stress + 10)
	end
	if answer ~= truth then
		mistaken[player] = true
		case.stress = math.min(100, case.stress + 15)
	end
	return answer
end

function Travelers.has(player: Player): boolean
	return runs[player] ~= nil
end

-- The quest of a player, for tests and other systems.
function Travelers.quest(player: Player): QuestRun.State?
	local run = runs[player]
	return if run then run.quest else nil
end

function Travelers.init()
	Stations.askPlayer = askPlayer
end

function Travelers.start()
	Stations.PlayerJudged:connect(onJudged)
	Stations.PlayerQueue:connect(function(player: Player, status: string, position: number, stationId: string)
		local run = runs[player]
		if not run or run.status == "Cell" or run.status == "Wanted" or run.status == "Approved" then
			return
		end
		run.position = position
		run.station = stationId
		if status == "Removed" then
			run.station = nil
			questions[player] = nil
			setStatus(player, run, "Outside")
		else
			setStatus(player, run, status :: Status)
		end
	end)
	Combat.Cuffed:connect(function(guard: Player, model: Model)
		local player = Players:GetPlayerFromCharacter(model)
		if player and runs[player] then
			Duty.bonus(guard, GameConfig.Pay.CatchRunner, 25, "notice.caught")
			Duty.notice(player, "traveler.arrested", "bad")
			imprison(player)
		end
	end)
	Combat.Downed:connect(function(attacker: Player?, model: Model)
		local player = Players:GetPlayerFromCharacter(model)
		if attacker and player and runs[player] then
			Duty.bonus(attacker, 15, 10, "notice.intruderDown")
		end
	end)
	Net.on("JoinQueue", function(player, stationId: string)
		local run = runs[player]
		if not run or run.status ~= "Outside" or run.untilTime then
			return
		end
		if Stations.enqueue(player, run.case, stationId) then
			takePart(player)
		else
			Duty.notice(player, "notice.queueFull", "warn")
		end
	end)
	Net.on("AnswerQuestion", function(player, index: number)
		local pending = questions[player]
		if pending and pending.answer == nil then
			pending.answer = pending.options[math.floor(index)]
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		runs[player] = nil
		parts[player] = nil
		mistaken[player] = nil
		questions[player] = nil
	end)
	while true do
		task.wait(0.4)
		if State.phase == "Shift" then
			for player, run in table.clone(runs) do
				watch(player, run)
			end
		end
	end
end

return Travelers
