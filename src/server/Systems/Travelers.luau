--!strict
-- Player travelers: a false or true identity, a secret mission, and three ways
-- into the city — honest papers, a good lie, or a hole in the fence.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.Config.GameConfig)
local Net = require(Shared.Net)
local Rng = require(Shared.Util.Rng)
local Types = require(Shared.Types)
local CaseGenerator = require(script.Parent.Parent.Logic.CaseGenerator)
local Evaluator = require(script.Parent.Parent.Logic.Evaluator)
local Scoring = require(script.Parent.Parent.Logic.Scoring)
local Combat = require(script.Parent.Combat)
local Duty = require(script.Parent.Duty)
local MapRefs = require(script.Parent.MapRefs)
local PlayerData = require(script.Parent.PlayerData)
local Spawner = require(script.Parent.Spawner)
local State = require(script.Parent.State)
local Stations = require(script.Parent.Stations)

type Mission = { id: string, destination: string, pay: number }
type Status = "Outside" | "Queued" | "Called" | "Inspected" | "Approved" | "Wanted" | "Cell"

type Run = {
	case: Types.Case,
	mission: Mission,
	status: Status,
	position: number,
	station: string?,
	illegalSince: number?,
	alarmAt: number?,
	untilTime: number?,
	token: number,
}

local Travelers = {}

local runs: { [Player]: Run } = {}
local rng = Rng.new(os.time() + 77)
local tokens = 0

local MISSIONS: { [string]: { destinations: { string }, pay: number } } = {
	clean = { destinations = { "bakery", "clinic", "workshop" }, pay = GameConfig.Traveler.CleanPay },
	refugee = { destinations = { "clinic", "safehouse" }, pay = GameConfig.Traveler.RefugeePay },
	smuggler = { destinations = { "warehouse", "safehouse" }, pay = GameConfig.Traveler.SmugglerPay },
	spy = { destinations = { "powerstation", "townhall" }, pay = GameConfig.Traveler.SpyPay },
}

type PendingQuestion = { options: { Types.FieldValue }, answer: Types.FieldValue?, asked: number }
local questions: { [Player]: PendingQuestion } = {}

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
		mission = {
			id = run.mission.id,
			destination = run.mission.destination,
			position = MapRefs.destination(run.mission.destination).Position,
			pay = run.mission.pay,
		},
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

local function newRun(): Run
	local kind = rng:weighted({ clean = 40, refugee = 18, smuggler = 26, spy = 16 })
	local spec = MISSIONS[kind]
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
	return {
		case = case,
		mission = { id = kind, destination = rng:pick(spec.destinations), pay = spec.pay },
		status = "Outside",
		position = 0,
		token = tokens,
	}
end

-- A fresh identity at the bus stop.
function Travelers.begin(player: Player)
	Stations.withdraw(player)
	questions[player] = nil
	local run = newRun()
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

local function onJudged(player: Player, verdict: Types.Verdict, guard: Player?)
	local run = runs[player]
	if not run then
		return
	end
	questions[player] = nil
	if verdict == "Approve" then
		Duty.notice(player, "traveler.approved", "good")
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

local function completeMission(player: Player, run: Run)
	local pay = run.mission.pay
	if run.status == "Wanted" then
		pay = math.floor(pay * 0.8) -- noisy work pays less
	end
	Duty.tally(player).missionsDone += 1
	PlayerData.update(player, function(profile)
		profile.stats.missions += 1
	end)
	Duty.bonus(player, pay, GameConfig.Traveler.Xp, "traveler.mission." .. run.mission.id)
	local contraband = run.case.contraband
	local name = run.case.name
	if contraband then
		Duty.later(8, function()
			Duty.incident(Scoring.contrabandInfo(contraband).harm, name)
		end)
	elseif run.mission.id == "spy" then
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

local function watch(player: Player, run: Run)
	local position = rootPosition(player)
	if not position or run.status == "Cell" then
		return
	end
	local inCity = MapRefs.inZone("City", position)
	local now = os.clock()

	if inCity and run.status ~= "Approved" and run.status ~= "Wanted" then
		local since = run.illegalSince
		if not since then
			run.illegalSince = now
			Duty.notice(player, "traveler.trespass", "warn")
		elseif now - since > GameConfig.Traveler.IllegalEntryGrace then
			Stations.withdraw(player)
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
		local goal = MapRefs.destination(run.mission.destination).Position
		local offset = goal - position
		if Vector3.new(offset.X, 0, offset.Z).Magnitude < 7 then
			completeMission(player, run)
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
		case.stress = math.min(100, case.stress + 15)
	end
	return answer
end

function Travelers.has(player: Player): boolean
	return runs[player] ~= nil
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
		if not Stations.enqueue(player, run.case, stationId) then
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
