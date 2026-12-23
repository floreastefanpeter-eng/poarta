--!strict
-- The heartbeat of the game: Intermission → Briefing → Shift → Report.

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.Config.GameConfig)
local Net = require(Shared.Net)
local Rules = require(script.Parent.Parent.Logic.Rules)
local Duty = require(script.Parent.Duty)
local PlayerData = require(script.Parent.PlayerData)
local Roles = require(script.Parent.Roles)
local State = require(script.Parent.State)
local Stations = require(script.Parent.Stations)
local Travelers = require(script.Parent.Travelers)

local Shift = {}

local failedStat: string? = nil
local ready: { [Player]: boolean } = {}

local function phasePayload()
	return {
		phase = State.phase,
		endsAt = State.endsAt,
		day = State.day,
		rules = State.ctx.rules,
		wanted = State.ctx.wanted,
		night = Shift.isNight(State.day),
	}
end

function Shift.isNight(day: number): boolean
	return day % 3 == 0
end

local function setPhase(phase: any, seconds: number)
	State.phase = phase
	State.endsAt = workspace:GetServerTimeNow() + seconds
	Net.sendAll("Phase", phasePayload())
	State.PhaseChanged:fire(phase)
end

local function waitUntilEnd(stopEarly: (() -> boolean)?)
	while workspace:GetServerTimeNow() < State.endsAt do
		if stopEarly and stopEarly() then
			return
		end
		task.wait(0.25)
	end
end

-- The clock runs from dawn to dusk (or dusk to dawn) during one shift.
local function runClock(day: number, token: number)
	local from, hours = 6.4, 13
	if Shift.isNight(day) then
		from, hours = 18.6, 11
	end
	local started = workspace:GetServerTimeNow()
	while State.phase == "Shift" and State.day == day and token > 0 do
		local progress = (workspace:GetServerTimeNow() - started) / GameConfig.Phases.Shift
		Lighting.ClockTime = (from + hours * math.clamp(progress, 0, 1)) % 24
		task.wait(1)
	end
end

-- The day follows the experience of the guards on duty.
local function pickDay(guards: { Player }): number
	local total, count = 0, 0
	for _, player in guards do
		local profile = PlayerData.get(player)
		if profile then
			total += profile.day
			count += 1
		end
	end
	return if count == 0 then 1 else math.floor(total / count + 0.5) + 1
end

local function anyoneReady(): boolean
	for player in ready do
		if player.Parent == Players and PlayerData.get(player) then
			return true
		end
	end
	return false
end

local function playOne()
	setPhase("Intermission", GameConfig.Phases.Intermission)
	Roles.sendOdds()
	waitUntilEnd()

	Duty.reset()
	local picks = Roles.draw()
	State.day = pickDay(picks)
	State.ctx = Rules.context(os.time() + State.day * 31, State.day)
	Lighting.ClockTime = if Shift.isNight(State.day) then 18.6 else 6.4
	setPhase("Briefing", GameConfig.Phases.Briefing)
	task.wait(GameConfig.Roles.DrawSeconds)
	Roles.assign(picks)
	waitUntilEnd()
	Roles.ensureGuard()

	failedStat = nil
	setPhase("Shift", GameConfig.Phases.Shift)
	-- papers must match the orders of the new day
	for _, player in Players:GetPlayers() do
		if player:GetAttribute("Role") == "Traveler" then
			task.spawn(Travelers.begin, player)
		end
	end
	task.spawn(runClock, State.day, 1)
	waitUntilEnd(function()
		return failedStat ~= nil or #Players:GetPlayers() == 0
	end)

	local failed = failedStat ~= nil
	setPhase("Report", GameConfig.Phases.Report)
	Stations.clearAll()
	Duty.flush()
	Roles.settle()
	for _, player in Players:GetPlayers() do
		local tally = Duty.tally(player)
		if player:GetAttribute("Role") == "Guard" and tally.processed >= 3 and not failed then
			PlayerData.update(player, function(profile)
				profile.day += 1
				profile.stats.shifts += 1
			end)
		end
		Net.send(player, "Report", Duty.report(player, failed))
	end
	if failed then
		Duty.newCity()
	else
		State.city:endShift()
		Duty.sendCity()
	end
	waitUntilEnd()
end

function Shift.start()
	Duty.CityFell:connect(function(stat: string)
		if State.phase == "Shift" then
			failedStat = stat
		end
	end)
	local function tryJoin(player: Player)
		-- the client may be ready before the profile, or the other way round
		if ready[player] and PlayerData.get(player) and not player:GetAttribute("Role") then
			Net.send(player, "Phase", phasePayload())
			Duty.sendCity(player)
			PlayerData.sync(player)
			Roles.join(player)
		end
	end
	Net.on("Ready", function(player)
		ready[player] = true
		tryJoin(player)
	end)
	PlayerData.Loaded:connect(tryJoin)
	Players.PlayerRemoving:Connect(function(player)
		ready[player] = nil
	end)

	while true do
		if anyoneReady() then
			playOne()
		else
			task.wait(1)
		end
	end
end

return Shift
