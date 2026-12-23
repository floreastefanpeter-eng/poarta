--!strict
-- Everything the server told this client, in one place. Controllers read it
-- and listen to `Changed`; nobody else talks to the remotes for state.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)
local Signal = require(Shared.Util.Signal)
local Types = require(Shared.Types)

export type Phase = {
	phase: Types.PhaseName,
	endsAt: number,
	day: number,
	rules: { Types.Rule },
	wanted: { Types.Wanted },
	night: boolean,
}

export type Profile = {
	cash: number,
	xp: number,
	rank: number,
	progress: number,
	items: { [string]: boolean },
	equipped: { [string]: string },
	settings: { [string]: string },
	stats: { [string]: number },
	day: number,
	daily: { day: number, points: number },
	tutorialDone: boolean,
}

export type TravelerState = {
	documents: { Types.Document },
	appearance: Types.Appearance,
	problems: { Types.Problem },
	contraband: string?,
	mission: { id: string, destination: string, position: Vector3, pay: number },
	status: string,
	queuePosition: number,
	station: string?,
	untilTime: number?,
}

local Store = {
	phase = nil :: Phase?,
	profile = nil :: Profile?,
	city = nil :: { stats: { [string]: number }, headlines: { Types.Message } }?,
	case = nil :: Types.CaseView?,
	traveler = nil :: TravelerState?,
	daily = nil :: any,
	goal = nil :: { id: string, target: number, progress: number, done: boolean }?,
	-- fired as (what) with what = "phase" | "profile" | "city" | "case" |
	-- "traveler" | "role" | "station" | "daily" | "goal"
	Changed = Signal.new(),
}

local player = Players.LocalPlayer

function Store.role(): Types.RoleName?
	return player:GetAttribute("Role") :: any
end

function Store.station(): string?
	return player:GetAttribute("Station") :: any
end

function Store.on(topics: { string }, handler: () -> ())
	Store.Changed:connect(function(topic: string)
		if table.find(topics, topic) then
			handler()
		end
	end)
end

function Store.secondsLeft(): number
	local phase = Store.phase
	return if phase then math.max(0, phase.endsAt - workspace:GetServerTimeNow()) else 0
end

-- Orders and wanted list of whatever is on screen: the shift or the daily run.
function Store.orders(): (number, { Types.Rule }, { Types.Wanted })
	local daily = Store.daily
	if daily and daily.stage == "Playing" then
		return daily.day, daily.rules, daily.wanted
	end
	local phase = Store.phase
	if phase then
		return phase.day, phase.rules, phase.wanted
	end
	return 1, {}, {}
end

function Store.start()
	local function changed(topic: string)
		Store.Changed:fire(topic)
	end
	Net.listen("Phase", function(payload)
		Store.phase = payload
		changed("phase")
	end)
	Net.listen("Profile", function(payload)
		Store.profile = payload
		changed("profile")
	end)
	Net.listen("City", function(payload)
		Store.city = payload
		changed("city")
	end)
	Net.listen("Case", function(payload)
		Store.case = payload
		changed("case")
	end)
	Net.listen("Traveler", function(payload)
		Store.traveler = payload
		changed("traveler")
	end)
	Net.listen("DailyState", function(payload)
		Store.daily = payload
		changed("daily")
	end)
	Net.listen("Goal", function(payload)
		Store.goal = payload
		changed("goal")
	end)
	player:GetAttributeChangedSignal("Role"):Connect(function()
		changed("role")
	end)
	player:GetAttributeChangedSignal("Station"):Connect(function()
		changed("station")
	end)
end

return Store
