--!strict
-- Routes what a player does on the inspection screen to their open session.
-- Booths and the daily challenge both open sessions here.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.Config.GameConfig)
local Net = require(Shared.Net)
local Types = require(Shared.Types)
local Session = require(script.Parent.Parent.Logic.Session)
local PlayerData = require(script.Parent.PlayerData)
local State = require(script.Parent.State)
local TipLine = require(script.Parent.TipLine)

type Session = Session.Session

export type Open = {
	session: Session,
	busyUntil: number,
	allTools: boolean,
	onDecide: (verdict: Types.Verdict) -> (),
	-- lets a player traveler answer instead of the script
	askPlayer: ((question: string) -> Types.FieldValue?)?,
	onFinding: ((action: string) -> ())?,
	-- lets a player traveler hide things during a search; returns what was found
	searchPlayer: ((seconds: number) -> string?)?,
	-- somebody was searched without a reason and had nothing
	onUnfounded: ((guard: Player) -> ())?,
}

local Inspection = {}

local opened: { [Player]: Open? } = {}
local random = Random.new()

function Inspection.current(player: Player): Open?
	return opened[player]
end

function Inspection.refresh(player: Player)
	local entry = opened[player]
	if entry then
		Net.send(player, "Case", entry.session:view())
	end
end

function Inspection.open(
	player: Player,
	session: Session,
	onDecide: (Types.Verdict) -> (),
	options: {
		allTools: boolean?,
		askPlayer: ((string) -> Types.FieldValue?)?,
		onFinding: ((string) -> ())?,
		searchPlayer: ((number) -> string?)?,
		onUnfounded: ((Player) -> ())?,
	}?
)
	opened[player] = {
		session = session,
		busyUntil = 0,
		allTools = options ~= nil and options.allTools == true,
		onDecide = onDecide,
		askPlayer = if options then options.askPlayer else nil,
		onFinding = if options then options.onFinding else nil,
		searchPlayer = if options then options.searchPlayer else nil,
		onUnfounded = if options then options.onUnfounded else nil,
	}
	Inspection.refresh(player)
end

function Inspection.close(player: Player)
	if opened[player] then
		opened[player] = nil
		Net.send(player, "Case", nil)
	end
end

-- Occupies the guard for a moment. False if the traveler is gone afterwards.
local function busy(player: Player, entry: Open, action: string, seconds: number): boolean
	if os.clock() < entry.busyUntil then
		return false
	end
	entry.busyUntil = os.clock() + seconds
	Net.send(player, "Busy", action, seconds)
	task.wait(seconds)
	return opened[player] == entry and not entry.session.decided
end

local function search(player: Player, entry: Open, seconds: number)
	local session = entry.session
	-- the reason counts before the search, not after
	local reason = session:searchReason() or TipLine.fits(session.case.appearance)
	local searchPlayer = entry.searchPlayer
	if searchPlayer then
		if os.clock() < entry.busyUntil then
			return
		end
		entry.busyUntil = os.clock() + seconds + 0.5
		Net.send(player, "Busy", "Search", seconds)
		local found = searchPlayer(seconds)
		entry.busyUntil = 0
		if opened[player] ~= entry or session.decided then
			return
		end
		session:search(found or "nothing")
	else
		if not busy(player, entry, "Search", seconds) then
			return
		end
		session:search()
	end
	local onUnfounded = entry.onUnfounded
	if onUnfounded and not reason and not session.found then
		onUnfounded(player)
	end
	Inspection.refresh(player)
end

local ACTIONS: { [string]: { tool: string?, power: boolean, seconds: number } } = {
	Search = { power = false, seconds = GameConfig.Actions.Search },
	UV = { tool = "UVLamp", power = true, seconds = GameConfig.Actions.UV },
	Stress = { tool = "StressMeter", power = true, seconds = GameConfig.Actions.Stress },
	Registry = { tool = "Registry", power = true, seconds = GameConfig.Actions.Registry },
}

local function onAction(player: Player, action: string, docId: string?)
	local entry = opened[player]
	local spec = ACTIONS[action]
	if not entry or not spec then
		return
	end
	if spec.tool and not entry.allTools and not PlayerData.owns(player, spec.tool) then
		return
	end
	if spec.power and State.blackout and not entry.allTools then
		Net.send(player, "Notice", "notice.noPower", "warn")
		return
	end
	local session = entry.session
	if action == "Search" and session.searched or action == "UV" and (not docId or session.uv[docId]) then
		return
	end
	local seconds = spec.seconds
	if action == "Search" and (entry.allTools or PlayerData.owns(player, "SearchDog")) then
		seconds = GameConfig.Actions.SearchDog
	end
	if action == "Search" then
		search(player, entry, seconds)
		return
	end
	if not busy(player, entry, action, seconds) then
		return
	end
	if action == "UV" and docId then
		session:checkUV(docId)
	elseif action == "Stress" then
		session:measureStress()
	elseif action == "Registry" then
		session:checkRegistry()
	end
	if entry.onFinding then
		entry.onFinding(action)
	end
	Inspection.refresh(player)
end

local function onAsk(player: Player, question: string)
	local entry = opened[player]
	if not entry or os.clock() < entry.busyUntil or not entry.session:canAsk(question) then
		return
	end
	local session = entry.session
	session:beginQuestion(question)
	Inspection.refresh(player)
	-- The guard must not be able to tell a player from an NPC by the waiting
	-- time, so both look the same: "waiting for an answer", no countdown.
	local value: Types.FieldValue? = nil
	entry.busyUntil = os.clock() + GameConfig.PlayerAnswerTime + 2
	Net.send(player, "Busy", "Ask", -1)
	if entry.askPlayer then
		value = entry.askPlayer(question)
	else
		task.wait(if entry.allTools then 0.4 else random:NextNumber(0.8, 3))
	end
	entry.busyUntil = 0
	if opened[player] ~= entry or session.decided then
		return
	end
	Net.send(player, "Busy", "Ask", 0)
	session:answer(question, value)
	Inspection.refresh(player)
end

function Inspection.start()
	Net.on("Ask", onAsk)
	Net.on("Action", onAction)
	Net.on("Flag", function(player, flag: string)
		if flag == "bribe" then
			local entry = opened[player]
			if entry and entry.session:takeBribe() > 0 then
				Inspection.refresh(player)
			end
			return
		end
		local entry = opened[player]
		if entry and entry.session:toggleFlag(flag) then
			Inspection.refresh(player)
		end
	end)
	Net.on("Decide", function(player, verdict: string)
		local entry = opened[player]
		if not entry or entry.session.decided then
			return
		end
		if os.clock() < entry.busyUntil then
			return
		end
		if verdict == "Approve" or verdict == "Deny" or verdict == "Arrest" then
			entry.onDecide(verdict)
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		opened[player] = nil
	end)
end

return Inspection
