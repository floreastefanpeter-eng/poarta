--!strict
-- Player travelers are smugglers. They fill their pockets, get past the guard
-- and are paid on the spot. Nobody strolls through the city: a moment later
-- they stand at the bus stop again as somebody else. Whoever crawls through a
-- hole in the wall has to reach a buyer while the alarm is on. If a guard
-- searches them, every item has to be hidden at the right moment.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.Config.GameConfig)
local Net = require(Shared.Net)
local Rng = require(Shared.Util.Rng)
local Signal = require(Shared.Util.Signal)
local Smuggling = require(Shared.Config.Smuggling)
local Types = require(Shared.Types)
local CaseGenerator = require(script.Parent.Parent.Logic.CaseGenerator)
local Scoring = require(script.Parent.Parent.Logic.Scoring)
local Combat = require(script.Parent.Combat)
local Duty = require(script.Parent.Duty)
local MapRefs = require(script.Parent.MapRefs)
local PlayerData = require(script.Parent.PlayerData)
local Spawner = require(script.Parent.Spawner)
local State = require(script.Parent.State)
local Stations = require(script.Parent.Stations)
local TipLine = require(script.Parent.TipLine)

type Status = "Outside" | "Queued" | "Called" | "Inspected" | "Passed" | "Wanted" | "Cell"

type Run = {
	case: Types.Case,
	pockets: { string },
	buyer: string, -- where the goods go after a drain
	earned: number?, -- paid for this run
	status: Status,
	position: number,
	station: string?,
	illegalSince: number?,
	alarmAt: number?,
	untilTime: number?,
	token: number,
}

local SETTINGS = GameConfig.Traveler
local BUYERS = {
	"bakery",
	"clinic",
	"workshop",
	"safehouse",
	"warehouse",
	"powerstation",
	"townhall",
	"square",
	"home",
	"terminal",
}

local Travelers = {}
Travelers.Delivered = Signal.new() -- (player)
Travelers.TookPart = Signal.new() -- (player)

local runs: { [Player]: Run } = {}
local parts: { [Player]: boolean } = {} -- really played as a traveler this shift
local lastLoad: { [Player]: { string } } = {} -- packed again for the next run
local chains: { [Player]: number } = {} -- deliveries in a row
local told: { [Player]: boolean } = {} -- knows about the drains
local rng = Rng.new(os.time() + 77)
local tokens = 0

type PendingQuestion = { options: { Types.FieldValue }, answer: Types.FieldValue?, asked: number }
local questions: { [Player]: PendingQuestion } = {}

-- One pocket of a running search.
type Round = { started: number, seconds: number, speed: number, center: number, width: number, hidden: boolean? }
local rounds: { [Player]: Round } = {}

local function itemsOf(player: Player): { [string]: boolean }
	local profile = PlayerData.get(player)
	return if profile then profile.items else {}
end

local function send(player: Player)
	local run = runs[player]
	if not run then
		Net.send(player, "Traveler", nil)
		return
	end
	local items = itemsOf(player)
	local chain = chains[player] or 0
	Net.send(player, "Traveler", {
		documents = run.case.documents,
		appearance = run.case.appearance,
		pockets = run.pockets,
		capacity = Smuggling.pockets(items),
		risk = Smuggling.risk(run.pockets, items),
		pay = if #run.pockets > 0 then Smuggling.pay(run.pockets, chain) else SETTINGS.EmptyPay,
		chain = chain,
		earned = run.earned,
		buyer = MapRefs.destination(run.buyer).Position,
		status = run.status,
		queuePosition = run.position,
		station = run.station,
		untilTime = run.untilTime,
	})
end

local function setStatus(player: Player, run: Run, status: Status)
	run.status = status
	player:SetAttribute("Wanted", status == "Wanted" or nil)
	player:SetAttribute("Stamped", status == "Passed" or nil)
	send(player)
end

-- The guard's side of the truth: what the case hides is what the pockets hold.
local function syncCase(run: Run)
	run.case.contraband = run.pockets[1]
	run.case.hiddenIn = if run.pockets[1] then "coat" else nil
	run.case.intent = if run.pockets[1] then "smuggler" else "honest"
end

local function newRun(player: Player): Run
	-- the papers are fine; only the pockets are not
	local case = CaseGenerator.generate(rng, State.ctx, { kind = "Pedestrian", intent = "honest", flaws = {} })
	case.stress = rng:int(20, 40)
	tokens += 1
	local pockets = table.clone(lastLoad[player] or { Smuggling.Goods[1].id })
	while #pockets > Smuggling.pockets(itemsOf(player)) do
		table.remove(pockets)
	end
	local run: Run = {
		case = case,
		pockets = pockets,
		buyer = rng:pick(BUYERS),
		status = "Outside",
		position = 0,
		token = tokens,
	}
	syncCase(run)
	return run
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
	rounds[player] = nil
	local run = newRun(player)
	runs[player] = run
	Spawner.traveler(player, run.case.appearance)
	Combat.give(player, {})
	setStatus(player, run, "Outside")
	if State.phase == "Shift" and not told[player] then
		told[player] = true
		Duty.notice(player, "traveler.drains", "warn")
	end
end

function Travelers.stop(player: Player)
	if runs[player] then
		runs[player] = nil
		questions[player] = nil
		rounds[player] = nil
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
	chains[player] = nil
	Combat.give(player, {})
	Spawner.teleport(player, rng:pick(MapRefs.points("Cell")))
	run.untilTime = workspace:GetServerTimeNow() + GameConfig.Cell.PlayerSeconds
	setStatus(player, run, "Cell")
	restartAfter(player, GameConfig.Cell.PlayerSeconds)
end

-- The end of a run: money, consequences, and on to the next one.
local function pass(player: Player, run: Run)
	local chain = chains[player] or 0
	local loaded = #run.pockets > 0
	local pay = if loaded then Smuggling.pay(run.pockets, chain) else SETTINGS.EmptyPay
	if run.status == "Wanted" then
		pay = math.floor(pay * SETTINGS.LoudShare) -- noisy work pays less
	end
	run.earned = pay
	run.alarmAt = nil
	run.untilTime = nil
	if loaded then
		chains[player] = chain + 1
		Duty.tally(player).missionsDone += 1
		PlayerData.update(player, function(profile)
			profile.stats.missions += 1
			profile.stats.bestHaul = math.max(profile.stats.bestHaul, pay)
		end)
		Duty.bonus(player, pay, SETTINGS.Xp, "traveler.delivered")
		Travelers.Delivered:fire(player)
		-- the city pays for the worst of it
		local worst = Scoring.contrabandInfo(run.pockets[1])
		for _, id in run.pockets do
			local info = Scoring.contrabandInfo(id)
			if info.severity > worst.severity then
				worst = info
			end
		end
		local name = run.case.name
		Duty.later(8, function()
			local travelers = 0
			for _ in runs do
				travelers += 1
			end
			Duty.incident(worst.harm, name, nil, SETTINGS.HarmShare / math.max(1, travelers))
		end)
	else
		Duty.bonus(player, pay, 5, "traveler.empty")
	end
	setStatus(player, run, "Passed")
	restartAfter(player, SETTINGS.PassedSeconds)
end

local function onJudged(player: Player, verdict: Types.Verdict)
	local run = runs[player]
	if not run then
		return
	end
	questions[player] = nil
	if verdict == "Approve" then
		pass(player, run)
	elseif verdict == "Deny" then
		Duty.bonus(player, 5, 5, "traveler.denied")
		run.untilTime = workspace:GetServerTimeNow() + SETTINGS.DeniedSeconds
		setStatus(player, run, "Outside")
		restartAfter(player, SETTINGS.DeniedSeconds)
	else
		Duty.notice(player, "traveler.arrested", "bad")
		imprison(player)
	end
end

-- ── Pockets ─────────────────────────────────────────────────────────────────

local function onPack(player: Player, action: string, id: string)
	local run = runs[player]
	if not run then
		return
	end
	if action == "add" then
		-- goods are only sold at the bus stop
		if run.status ~= "Outside" or run.untilTime or not Smuggling.good(id) then
			return
		end
		if #run.pockets >= Smuggling.pockets(itemsOf(player)) then
			return
		end
		table.insert(run.pockets, id)
	elseif action == "drop" then
		-- whoever gets cold feet in line can still throw something away
		if run.status ~= "Outside" and run.status ~= "Queued" and run.status ~= "Called" then
			return
		end
		local index = table.find(run.pockets, id)
		if not index then
			return
		end
		table.remove(run.pockets, index)
	else
		return
	end
	if run.status == "Outside" then
		lastLoad[player] = table.clone(run.pockets)
	end
	syncCase(run)
	send(player)
end

-- ── The body search ─────────────────────────────────────────────────────────

local function onHide(player: Player, claimed: number)
	local round = rounds[player]
	if not round or round.hidden ~= nil then
		return
	end
	-- The player reacts to what they see, and that is a little behind us. Their
	-- own stopwatch counts as long as the connection can explain the gap.
	local elapsed = os.clock() - round.started
	local at = claimed
	if claimed < 0 or claimed > elapsed + 0.05 or elapsed - claimed > SETTINGS.PressTolerance then
		at = elapsed
	end
	local marker = Smuggling.marker(at, round.speed)
	round.hidden = math.abs(marker - round.center) <= round.width / 2 + 0.008
end

-- Goes through the pockets one by one. Takes exactly `seconds`, whatever they
-- hold: the guard must not be able to tell a player from an NPC by the time.
-- Returns what was found, if anything.
local function searchPlayer(player: Player, case: Types.Case, seconds: number): string?
	local run = runs[player]
	local finish = os.clock() + seconds
	if not run or run.case ~= case then
		task.wait(seconds)
		return case.contraband
	end
	local token = run.token
	local items = itemsOf(player)
	local pockets = table.clone(run.pockets)
	local results: { string } = {}
	local found: { string } = {}
	Spawner.freeze(player, true)
	if #pockets == 0 then
		Net.send(player, "Search", { pockets = pockets, results = results, seconds = seconds })
	end
	local slot = seconds / math.max(1, #pockets)
	for index, id in pockets do
		local width = Smuggling.zone(id, items)
		local speed = Smuggling.speed(index)
		-- somewhere the marker gets to in time, even with a dog in a hurry
		local first = 0.12 + width / 2
		local last = math.min(0.88 - width / 2, speed * (slot - SETTINGS.ResultSeconds) * 0.8)
		local round: Round = {
			started = os.clock(),
			seconds = slot,
			speed = speed,
			center = first + rng:next() * math.max(0, last - first),
			width = width,
		}
		rounds[player] = round
		local function show()
			Net.send(player, "Search", {
				pockets = pockets,
				results = results,
				index = index,
				seconds = slot,
				speed = round.speed,
				center = round.center,
				width = round.width,
			})
		end
		show()
		-- the last moment of every pocket shows the result
		local limit = round.started + slot - SETTINGS.ResultSeconds
		while round.hidden == nil and os.clock() < limit do
			if runs[player] ~= run or player.Parent ~= Players then
				break
			end
			task.wait(0.05)
		end
		local hidden = round.hidden == true
		rounds[player] = nil
		results[index] = if hidden then "hidden" else "found"
		if not hidden then
			table.insert(found, id)
		end
		show()
		task.wait(math.max(0, round.started + slot - os.clock()))
	end
	task.wait(math.max(0, finish - os.clock()))
	Spawner.freeze(player, false)
	Net.send(player, "Search", nil)
	if runs[player] == run and run.token == token and #found > 0 then
		-- what the guard finds, the guard keeps
		for _, id in found do
			local at = table.find(run.pockets, id)
			if at then
				table.remove(run.pockets, at)
			end
		end
		chains[player] = nil
		send(player)
	end
	return found[1]
end

-- ── Behind the wall ─────────────────────────────────────────────────────────────

local function rootPosition(player: Player): Vector3?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	return if root then root.Position else nil
end

local function watch(player: Player, run: Run)
	local position = rootPosition(player)
	if not position or run.status == "Cell" or run.status == "Passed" then
		return
	end
	local inCity = MapRefs.inZone("City", position)
	local now = os.clock()

	if inCity and run.status ~= "Wanted" then
		local since = run.illegalSince
		if not since then
			run.illegalSince = now
			Duty.notice(player, "traveler.trespass", "warn")
		elseif now - since > SETTINGS.IllegalEntryGrace then
			Stations.withdraw(player)
			takePart(player)
			run.alarmAt = now
			run.untilTime = workspace:GetServerTimeNow() + SETTINGS.EscapeSeconds
			setStatus(player, run, "Wanted")
			Duty.noticeRole("Guard", "notice.intruder", "bad")
			Net.sendAll("WorldEvent", "intruder", player.UserId)
		end
	elseif not inCity then
		run.illegalSince = nil
	end

	if run.status == "Wanted" then
		local offset = MapRefs.destination(run.buyer).Position - position
		local alarmAt = run.alarmAt or now
		if inCity and Vector3.new(offset.X, 0, offset.Z).Magnitude < SETTINGS.ReachRadius then
			pass(player, run)
		elseif now - alarmAt > SETTINGS.EscapeSeconds then
			-- the guards lost the trail: as good as delivered
			Duty.notice(player, "traveler.lostThem", "good")
			pass(player, run)
		end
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
	Stations.searchPlayer = searchPlayer
end

function Travelers.start()
	Stations.PlayerJudged:connect(onJudged)
	Stations.PlayerQueue:connect(function(player: Player, status: string, position: number, stationId: string)
		local run = runs[player]
		if not run or run.status == "Cell" or run.status == "Wanted" or run.status == "Passed" then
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
		local run = player and runs[player]
		-- whoever is through is through
		if player and run and run.status ~= "Passed" then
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
			return
		end
		takePart(player)
		-- a full coat is a nervous coat
		run.case.stress = math.min(70, run.case.stress + #run.pockets * SETTINGS.StressPerItem)
		TipLine.consider(run.case.appearance, stationId, Smuggling.risk(run.pockets, itemsOf(player)))
	end)
	Net.on("Pack", onPack)
	Net.on("Hide", onHide)
	Net.on("AnswerQuestion", function(player, index: number)
		local pending = questions[player]
		if pending and pending.answer == nil then
			pending.answer = pending.options[math.floor(index)]
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		runs[player] = nil
		parts[player] = nil
		questions[player] = nil
		rounds[player] = nil
		lastLoad[player] = nil
		chains[player] = nil
		told[player] = nil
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
