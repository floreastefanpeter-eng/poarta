--!strict
-- Booths and vehicle lanes: who operates them, who is waiting, who is next.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.Config.GameConfig)
local Net = require(Shared.Net)
local Rng = require(Shared.Util.Rng)
local Signal = require(Shared.Util.Signal)
local Types = require(Shared.Types)
local CaseGenerator = require(script.Parent.Parent.Logic.CaseGenerator)
local Characters = require(script.Parent.Parent.Logic.Characters)
local Session = require(script.Parent.Parent.Logic.Session)
local Duty = require(script.Parent.Duty)
local Inspection = require(script.Parent.Inspection)
local MapRefs = require(script.Parent.MapRefs)
local Npcs = require(script.Parent.Npcs)
local PlayerData = require(script.Parent.PlayerData)
local State = require(script.Parent.State)
local TipLine = require(script.Parent.TipLine)
local Vehicles = require(script.Parent.Vehicles)

export type Entry = {
	kind: "Npc" | "Vehicle" | "Player",
	case: Types.Case,
	model: Model?,
	player: Player?,
	ready: boolean,
}

type Station = {
	id: string,
	kind: Types.StationKind,
	refs: MapRefs.Station,
	operator: Player?,
	queue: { Entry },
	current: Entry?,
	session: Session.Session?,
	calling: boolean,
	lastSpawn: number,
}

local Stations = {}
-- (player, verdict, guard) for a player traveler who was judged
Stations.PlayerJudged = Signal.new()
-- (player, status, position) status = "Queued" | "Called" | "Inspected" | "Removed"
Stations.PlayerQueue = Signal.new()
-- set by Travelers: asks a player a question and yields for the answer
Stations.askPlayer = nil :: ((player: Player, case: Types.Case, question: string) -> Types.FieldValue?)?
-- (player, case, seconds) → what was found. Set by Travelers.
Stations.searchPlayer = nil :: ((Player, Types.Case, number) -> string?)?

local stations: { [string]: Station } = {}
local order: { Station } = {}
local rng = Rng.new(os.time())
local VEHICLE_SPEED = 26

local function publish(station: Station)
	local folder = station.refs.folder
	local operator = station.operator
	folder:SetAttribute("OperatorId", if operator then operator.UserId else nil)
	folder:SetAttribute("OperatorName", if operator then operator.DisplayName else nil)
	folder:SetAttribute("Waiting", #station.queue)
	folder:SetAttribute("Open", operator ~= nil and State.phase == "Shift")
end

local function inQueue(station: Station, entry: Entry): number?
	return table.find(station.queue, entry)
end

local function removeEntity(entry: Entry)
	local model = entry.model
	if model and entry.kind ~= "Player" then
		if entry.kind == "Vehicle" then
			Vehicles.remove(model)
		else
			Npcs.remove(model)
		end
		entry.model = nil
	end
end

local function moveTo(entry: Entry, path: { CFrame }): boolean
	local model = entry.model
	if not model then
		return false
	end
	if entry.kind == "Vehicle" then
		return Vehicles.drive(model, path, VEHICLE_SPEED)
	end
	return Npcs.walk(model, path)
end

-- The way to `spot`, including the entrance if the traveler is still outside.
local function wayTo(station: Station, entry: Entry, spot: CFrame): { CFrame }
	local path: { CFrame } = {}
	local model = entry.model
	if model and entry.kind == "Npc" then
		local position = model:GetPivot().Position
		for _, point in station.refs.enter do
			if (point.Position - position):Dot(point.LookVector) > 1 then
				table.insert(path, point)
			end
		end
	end
	table.insert(path, spot)
	return path
end

-- Everybody steps up to their place in line.
local function advance(station: Station)
	for index, entry in station.queue do
		if entry.kind == "Player" then
			local player = entry.player
			if player then
				Stations.PlayerQueue:fire(player, "Queued", index, station.id)
			end
		else
			local spot = station.refs.queue[math.min(index, #station.refs.queue)]
			task.spawn(function()
				entry.ready = false
				if moveTo(entry, wayTo(station, entry, spot)) then
					entry.ready = true
				end
			end)
		end
	end
	publish(station)
end

local function storyCase(station: Station): Types.Case?
	local operator = station.operator
	local profile = operator and PlayerData.get(operator)
	if station.kind ~= "Pedestrian" or not operator or not profile or not rng:chance(0.28) then
		return nil
	end
	-- nobody may stand in two lines at once
	local waiting: { [string]: boolean } = {}
	for _, other in order do
		for _, entry in other.queue do
			if entry.case.story then
				waiting[entry.case.story.character] = true
			end
		end
		local current = other.current
		if current and current.case.story then
			waiting[current.case.story.character] = true
		end
	end
	local options: { Characters.Character } = {}
	for _, character in Characters.available(profile.story, State.day) do
		if not waiting[character.id] then
			table.insert(options, character)
		end
	end
	if #options == 0 then
		return nil
	end
	return Characters.buildCase(rng:pick(options) :: any, profile.story, rng, State.ctx)
end

local function spawnNpc(station: Station)
	station.lastSpawn = os.clock()
	local case = storyCase(station) or CaseGenerator.generate(rng, State.ctx, { kind = station.kind })
	local entry: Entry = { kind = "Npc", case = case, model = nil, player = nil, ready = false }
	local vehicle = case.vehicle
	if vehicle then
		entry.kind = "Vehicle"
		entry.model = Vehicles.spawn(vehicle, case.appearance, station.refs.spawn)
	else
		entry.model = Npcs.spawn(case.appearance, station.refs.spawn, "Traveler")
	end
	table.insert(station.queue, entry)
	TipLine.considerNpc(case, station.id)
	advance(station)
end

local function playerPosition(player: Player): Vector3?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	return if root then root.Position else nil
end

local function near(player: Player, point: Vector3, distance: number): boolean
	local position = playerPosition(player)
	return position ~= nil and (position - point).Magnitude <= distance
end

local function leave(station: Station, entry: Entry, path: { CFrame })
	task.spawn(function()
		if moveTo(entry, path) then
			task.wait(0.2)
		end
		removeEntity(entry)
	end)
end

local function closeCase(station: Station)
	local operator = station.operator
	if operator then
		Inspection.close(operator)
	end
	station.current = nil
	station.session = nil
	station.calling = false
end

local function decide(station: Station, entry: Entry, verdict: Types.Verdict)
	local operator = station.operator
	local session = station.session
	if not operator or not session or station.current ~= entry then
		return
	end
	local outcome = session:decide(verdict, Duty.streak(operator))
	Duty.process(operator, entry.case, outcome, session.bribeTaken)
	-- everyone nearby sees how the traveler takes it, player or not
	Net.sendAll("Stamp", station.id, verdict, entry.model or (entry.player and entry.player.Character))
	closeCase(station)

	if entry.kind == "Player" then
		local player = entry.player
		if player then
			Stations.PlayerJudged:fire(player, verdict)
		end
	elseif verdict == "Approve" then
		station.refs.folder:SetAttribute("GateOpen", true)
		leave(station, entry, station.refs.approve)
		task.delay(if entry.kind == "Vehicle" then 5 else 3, function()
			station.refs.folder:SetAttribute("GateOpen", false)
		end)
	elseif verdict == "Deny" then
		leave(station, entry, station.refs.reject)
	else
		leave(station, entry, station.refs.arrest)
	end
end

-- Hands in somebody's pockets, no reason and nothing found.
local function onUnfounded(operator: Player)
	Duty.bonus(operator, -GameConfig.Pay.ComplaintFine, 0, "notice.complaint")
	Duty.changeCity({ trust = -1 })
end

local function openSession(station: Station)
	local operator = station.operator
	local session = station.session
	local entry = station.current
	if not operator or not session or not entry then
		return
	end
	local askPlayer: ((string) -> Types.FieldValue?)? = nil
	local searchPlayer: ((number) -> string?)? = nil
	local player = entry.player
	if player then
		askPlayer = function(question: string): Types.FieldValue?
			local ask = Stations.askPlayer
			return if ask then ask(player, entry.case, question) else nil
		end
		searchPlayer = function(seconds: number): string?
			local search = Stations.searchPlayer
			return if search then search(player, entry.case, seconds) else nil
		end
	end
	Inspection.open(operator, session, function(verdict)
		decide(station, entry, verdict)
	end, { askPlayer = askPlayer, searchPlayer = searchPlayer, onUnfounded = onUnfounded })
end

-- Calls the next traveler to the window. Yields until they stand there.
local function callNext(station: Station)
	local entry = station.queue[1]
	if not entry or station.calling then
		return
	end
	station.calling = true
	table.remove(station.queue, 1)
	station.current = entry
	advance(station)

	local arrived = false
	local player = entry.player
	if player then
		Stations.PlayerQueue:fire(player, "Called", 0, station.id)
		local deadline = os.clock() + GameConfig.Queue.PlayerArriveTimeout
		while os.clock() < deadline and player.Parent == Players and station.current == entry do
			if near(player, station.refs.window.Position, 9) then
				arrived = true
				break
			end
			task.wait(0.2)
		end
	else
		arrived = moveTo(entry, wayTo(station, entry, station.refs.window))
	end

	if station.current ~= entry then
		return -- the shift ended meanwhile
	end
	if not arrived then
		if player then
			Stations.PlayerQueue:fire(player, "Removed", 0, station.id)
		else
			removeEntity(entry)
		end
		closeCase(station)
		return
	end
	station.calling = false
	station.session = Session.new(entry.case, State.ctx, rng:int(1, 2 ^ 30), player ~= nil)
	if player then
		Stations.PlayerQueue:fire(player, "Inspected", 0, station.id)
	end
	openSession(station)
end

function Stations.list(): { string }
	local ids = {}
	for _, station in order do
		table.insert(ids, station.id)
	end
	return ids
end

function Stations.operatedBy(player: Player): string?
	for _, station in order do
		if station.operator == player then
			return station.id
		end
	end
	return nil
end

function Stations.leave(player: Player)
	for _, station in order do
		if station.operator == player then
			station.operator = nil
			Inspection.close(player)
			publish(station)
			player:SetAttribute("Station", nil)
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if root then
				root.Anchored = false
			end
		end
	end
end

function Stations.operate(player: Player, id: string)
	local station = stations[id]
	if not station or player:GetAttribute("Role") ~= "Guard" then
		return
	end
	if station.operator == player then
		return
	end
	if station.operator then
		Duty.notice(player, "notice.stationTaken", "warn")
		return
	end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not root or not humanoid or humanoid.Health <= 0 then
		return
	end
	Stations.leave(player)
	humanoid:UnequipTools()
	root.Anchored = true
	root.CFrame = station.refs.operator + Vector3.new(0, 3, 0)
	station.operator = player
	player:SetAttribute("Station", id)
	Duty.assignGoal(player)
	publish(station)
	if station.session then
		openSession(station) -- a colleague left in the middle of an inspection
	end
end

-- A player traveler gets in line. Returns false when the line is full.
function Stations.enqueue(player: Player, case: Types.Case, id: string): boolean
	local station = stations[id]
	if not station or not station.operator or station.kind ~= "Pedestrian" or State.phase ~= "Shift" then
		return false
	end
	if #station.queue >= GameConfig.Queue.MaxLength then
		return false
	end
	Stations.withdraw(player)
	local entry: Entry = {
		kind = "Player",
		case = case,
		player = player,
		ready = true,
	}
	-- players wait less: right behind the first NPC
	table.insert(station.queue, math.min(#station.queue + 1, 2), entry)
	advance(station)
	return true
end

-- Removes a player from every line and window.
function Stations.withdraw(player: Player)
	for _, station in order do
		for index = #station.queue, 1, -1 do
			if station.queue[index].player == player then
				table.remove(station.queue, index)
				advance(station)
			end
		end
		local current = station.current
		if current and current.player == player then
			closeCase(station)
			publish(station)
		end
	end
end

local function clear(station: Station)
	for _, entry in station.queue do
		removeEntity(entry)
	end
	table.clear(station.queue)
	local current = station.current
	if current then
		removeEntity(current)
	end
	closeCase(station)
	station.refs.folder:SetAttribute("GateOpen", false)
end

function Stations.clearAll()
	for _, station in order do
		clear(station)
		local operator = station.operator
		if operator then
			Stations.leave(operator)
		end
		publish(station)
	end
end

local function step(station: Station)
	if State.phase ~= "Shift" then
		return
	end
	local current = station.current
	if current then
		local player = current.player
		if player and not station.calling and not near(player, station.refs.window.Position, 16) then
			-- walked away from the window
			Stations.PlayerQueue:fire(player, "Removed", 0, station.id)
			if station.operator then
				Duty.notice(station.operator, "notice.travelerLeft", "warn")
			end
			closeCase(station)
		end
		return
	end
	if not station.operator then
		return
	end
	local npcs = 0
	for _, entry in station.queue do
		if entry.kind ~= "Player" then
			npcs += 1
		end
	end
	local target = if npcs < #station.queue then GameConfig.Queue.NpcWithPlayers else GameConfig.Queue.NpcTarget
	if npcs < target and os.clock() - station.lastSpawn >= GameConfig.Queue.SpawnInterval then
		spawnNpc(station)
	end
	local first = station.queue[1]
	if first and first.ready and not station.calling then
		task.spawn(callNext, station)
	end
end

function Stations.init()
	for _, refs in MapRefs.stations() do
		local station: Station = {
			id = refs.id,
			kind = refs.kind,
			refs = refs,
			queue = {},
			calling = false,
			lastSpawn = 0,
		}
		stations[refs.id] = station
		table.insert(order, station)
		publish(station)
	end
end

function Stations.start()
	Net.on("Operate", function(player, id: string)
		if State.phase == "Shift" or State.phase == "Briefing" then
			Stations.operate(player, id)
		end
	end)
	Net.on("LeaveStation", Stations.leave)
	for _, station in order do
		local prompt = station.refs.folder:FindFirstChildWhichIsA("ProximityPrompt", true)
		if prompt then
			prompt.Triggered:Connect(function(player: Player)
				Stations.operate(player, station.id)
			end)
		end
	end
	Players.PlayerRemoving:Connect(function(player)
		Stations.leave(player)
		Stations.withdraw(player)
	end)
	State.PhaseChanged:connect(function()
		for _, station in order do
			publish(station)
		end
	end)
	while true do
		task.wait(0.25)
		for _, station in order do
			step(station)
		end
	end
end

Stations.inQueue = inQueue

return Stations
