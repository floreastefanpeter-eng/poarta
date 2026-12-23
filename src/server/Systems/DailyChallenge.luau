--!strict
-- Ten travelers, the same for every player today. One scored attempt per day,
-- a global leaderboard, and "how many let this one in?".

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)
local Types = require(Shared.Types)
local Daily = require(script.Parent.Parent.Logic.Daily)
local Session = require(script.Parent.Parent.Logic.Session)
local Inspection = require(script.Parent.Inspection)
local PlayerData = require(script.Parent.PlayerData)
local State = require(script.Parent.State)
local Stations = require(script.Parent.Stations)

type Run = {
	day: number,
	index: number,
	points: number,
	startedAt: number,
	verdicts: { string },
	results: { { name: string, verdict: string, best: string, grade: string, points: number } },
	scored: boolean,
}

local DailyChallenge = {}

local runs: { [Player]: Run } = {}
local offline = false

type Votes = { [string]: { [string]: number } }
local votesCache: { day: number, votes: Votes, at: number } = { day = 0, votes = {}, at = -1000 }
local boardCache: { day: number, rows: { { name: string, points: number } }, at: number } =
	{ day = 0, rows = {}, at = -1000 }

local function board(day: number): OrderedDataStore
	return DataStoreService:GetOrderedDataStore("PoartaDaily_v1", "d" .. day)
end

local function readVotes(day: number): Votes
	if offline then
		return {}
	end
	if votesCache.day ~= day or os.clock() - votesCache.at > 60 then
		local ok, result = pcall(function(): any
			return DataStoreService:GetDataStore("PoartaDailyVotes_v1"):GetAsync("d" .. day)
		end)
		votesCache = { day = day, votes = if ok and result then result else {}, at = os.clock() }
	end
	return votesCache.votes
end

local function readBoard(day: number): { { name: string, points: number } }
	if offline then
		return {}
	end
	if boardCache.day ~= day or os.clock() - boardCache.at > 60 then
		local rows = {}
		pcall(function()
			for _, item in board(day):GetSortedAsync(false, 10):GetCurrentPage() do
				local name = "?"
				pcall(function()
					name = Players:GetNameFromUserIdAsync(tonumber(item.key) :: number)
				end)
				table.insert(rows, { name = name, points = item.value })
			end
		end)
		boardCache = { day = day, rows = rows, at = os.clock() }
	end
	return boardCache.rows
end

local function saveResult(player: Player, run: Run)
	if offline then
		return
	end
	pcall(function()
		board(run.day):SetAsync(tostring(player.UserId), run.points)
	end)
	pcall(function()
		DataStoreService:GetDataStore("PoartaDailyVotes_v1"):UpdateAsync("d" .. run.day, function(old: any)
			local votes = old or {}
			for index, verdict in run.verdicts do
				local key = tostring(index)
				votes[key] = votes[key] or {}
				votes[key][verdict] = (votes[key][verdict] or 0) + 1
			end
			return votes
		end)
	end)
	boardCache.at = -1000
end

local function finish(player: Player, run: Run)
	runs[player] = nil
	Inspection.close(player)
	player:SetAttribute("InDaily", nil)
	local profile = PlayerData.get(player)
	if run.scored and profile then
		PlayerData.update(player, function(data)
			data.daily = { day = run.day, points = run.points }
		end)
		PlayerData.reward(player, math.floor(run.points / 8), math.floor(run.points / 12))
		saveResult(player, run)
	end
	Net.send(player, "DailyState", {
		stage = "Result",
		points = run.points,
		scored = run.scored,
		results = run.results,
		board = readBoard(run.day),
	})
end

local function nextTraveler(player: Player, run: Run, ctx: Types.ShiftContext, cases: { Types.Case })
	run.index += 1
	local case = cases[run.index]
	if not case then
		finish(player, run)
		return
	end
	run.startedAt = os.clock()
	Net.send(player, "DailyState", {
		stage = "Playing",
		index = run.index,
		count = #cases,
		points = run.points,
		rules = ctx.rules,
		wanted = ctx.wanted,
		day = ctx.day,
	})
	local session = Session.new(case, ctx, run.day * 100 + run.index)
	Inspection.open(player, session, function(verdict)
		if runs[player] ~= run then
			return
		end
		local outcome = session:decide(verdict, 0)
		local gained = Daily.points(outcome.grade, os.clock() - run.startedAt)
		run.points += gained
		run.verdicts[run.index] = verdict
		table.insert(run.results, {
			name = case.name,
			verdict = verdict,
			best = outcome.best,
			grade = outcome.grade,
			points = gained,
		})
		-- share of players who let this traveler in
		local votes = readVotes(run.day)[tostring(run.index)]
		local percent: number? = nil
		if votes then
			local total = 0
			for _, count in votes do
				total += count
			end
			if total >= 5 then
				percent = math.floor((votes.Approve or 0) / total * 100 + 0.5)
			end
		end
		Inspection.close(player)
		Net.send(player, "DailyState", {
			stage = "Verdict",
			verdict = verdict,
			best = outcome.best,
			grade = outcome.grade,
			gained = gained,
			problem = outcome.problems[1],
			percentApproved = percent,
		})
		task.wait(2.6)
		if runs[player] == run then
			nextTraveler(player, run, ctx, cases)
		end
	end, { allTools = true })
end

local function begin(player: Player)
	if runs[player] or not PlayerData.get(player) or Stations.operatedBy(player) then
		return
	end
	-- not in the middle of a duty: only between shifts or as a waiting traveler
	if State.phase == "Shift" and player:GetAttribute("Role") == "Guard" then
		Net.send(player, "Notice", "daily.busy", "warn")
		return
	end
	local day = Daily.dayNumber(os.time())
	local ctx, cases = Daily.build(day)
	local profile = PlayerData.get(player)
	local run: Run = {
		day = day,
		index = 0,
		points = 0,
		startedAt = 0,
		verdicts = {},
		results = {},
		scored = profile ~= nil and profile.daily.day ~= day,
	}
	runs[player] = run
	player:SetAttribute("InDaily", true)
	nextTraveler(player, run, ctx, cases)
end

local function abandon(player: Player)
	if runs[player] then
		runs[player] = nil
		Inspection.close(player)
		player:SetAttribute("InDaily", nil)
		Net.send(player, "DailyState", { stage = "Closed" })
	end
end
DailyChallenge.abandon = abandon

function DailyChallenge.init()
	offline = RunService:IsStudio()
end

function DailyChallenge.start()
	Net.on("Daily", function(player, action: string)
		if action == "Start" then
			begin(player)
		elseif action == "Quit" then
			abandon(player)
		elseif action == "Board" then
			local day = Daily.dayNumber(os.time())
			Net.send(player, "DailyState", { stage = "Board", board = readBoard(day) })
		end
	end)
	State.PhaseChanged:connect(function(phase: string)
		if phase == "Briefing" then
			-- guards are needed at the gate
			for player in table.clone(runs) do
				if player:GetAttribute("Role") == "Guard" then
					abandon(player)
				end
			end
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		runs[player] = nil
	end)
end

return DailyChallenge
