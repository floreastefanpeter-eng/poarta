--!strict
-- The whole network API of the game. The server creates the remotes; every
-- client → server call goes through type checks and a rate limit.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = {}

export type Check = "string" | "number" | "boolean" | "Vector3" | "string?"
type Inbound = { args: { Check }, rate: number, burst: number }

-- client → server
Net.Inbound = {
	Ready = { args = {}, rate = 1, burst = 2 },
	Operate = { args = { "string" }, rate = 2, burst = 3 },
	LeaveStation = { args = {}, rate = 2, burst = 3 },
	Ask = { args = { "string" }, rate = 3, burst = 6 },
	Action = { args = { "string", "string?" }, rate = 3, burst = 6 },
	Flag = { args = { "string" }, rate = 8, burst = 16 },
	Decide = { args = { "string" }, rate = 1, burst = 2 },
	JoinQueue = { args = { "string" }, rate = 1, burst = 3 },
	Pack = { args = { "string", "string" }, rate = 6, burst = 12 },
	Hide = { args = { "number" }, rate = 4, burst = 6 },
	AnswerQuestion = { args = { "number" }, rate = 2, burst = 4 },
	Buy = { args = { "string" }, rate = 2, burst = 4 },
	Equip = { args = { "string" }, rate = 3, burst = 6 },
	SetSetting = { args = { "string", "string" }, rate = 3, burst = 8 },
	Fire = { args = { "Vector3", "Vector3" }, rate = 14, burst = 20 },
	Reload = { args = {}, rate = 2, burst = 3 },
	Daily = { args = { "string" }, rate = 1, burst = 3 },
} :: { [string]: Inbound }

-- server → client
Net.Outbound = {
	"Phase",
	"Profile",
	"City",
	"Case",
	"Busy",
	"Notice",
	"Report",
	"Traveler",
	"Question",
	"Search",
	"Tips",
	"Shot",
	"Ammo",
	"WorldEvent",
	"Goal",
	"Odds",
	"DailyState",
	"Radio",
	"Stamp",
}

local folder: Folder? = nil

local function getFolder(): Folder
	if not folder then
		folder = ReplicatedStorage:WaitForChild("Remotes") :: Folder
	end
	return folder :: Folder
end

local function remote(name: string): RemoteEvent
	return getFolder():WaitForChild(name) :: RemoteEvent
end

-- ── Server ──────────────────────────────────────────────────────────────────

function Net.createRemotes()
	local created = Instance.new("Folder")
	created.Name = "Remotes"
	for name in Net.Inbound do
		local event = Instance.new("RemoteEvent")
		event.Name = name
		event.Parent = created
	end
	for _, name in Net.Outbound do
		local event = Instance.new("RemoteEvent")
		event.Name = name
		event.Parent = created
	end
	created.Parent = ReplicatedStorage
	folder = created
end

local function valid(check: Check, value: any): boolean
	local kind = typeof(value)
	if check == "string?" then
		return value == nil or (kind == "string" and #value <= 64)
	elseif kind ~= check then
		return false
	elseif kind == "string" then
		return #value <= 64
	elseif kind == "number" then
		return value == value and math.abs(value) < 1e9
	elseif kind == "Vector3" then
		local size = value.Magnitude
		return size == size and size < 1e6
	end
	return true
end

type Bucket = { tokens: number, at: number }
local buckets: { [Player]: { [string]: Bucket } } = {}

local function allowed(player: Player, name: string, spec: Inbound): boolean
	local mine = buckets[player]
	if not mine then
		mine = {}
		buckets[player] = mine
	end
	local now = os.clock()
	local bucket = mine[name]
	if not bucket then
		bucket = { tokens = spec.burst, at = now }
		mine[name] = bucket
	end
	bucket.tokens = math.min(spec.burst, bucket.tokens + (now - bucket.at) * spec.rate)
	bucket.at = now
	if bucket.tokens < 1 then
		return false
	end
	bucket.tokens -= 1
	return true
end

function Net.on(name: string, handler: (player: Player, ...any) -> ())
	local spec = Net.Inbound[name]
	assert(spec, "Unknown inbound remote " .. name)
	remote(name).OnServerEvent:Connect(function(player: Player, ...: any)
		if not player.Parent or not allowed(player, name, spec) then
			return
		end
		local args = table.pack(...)
		if args.n > #spec.args then
			return
		end
		for index, check in spec.args do
			if not valid(check, args[index]) then
				return
			end
		end
		handler(player, table.unpack(args, 1, #spec.args))
	end)
end

function Net.send(player: Player, name: string, ...: any)
	if player.Parent == Players then
		remote(name):FireClient(player, ...)
	end
end

function Net.sendAll(name: string, ...: any)
	remote(name):FireAllClients(...)
end

function Net.forget(player: Player)
	buckets[player] = nil
end

-- ── Client ──────────────────────────────────────────────────────────────────

function Net.fire(name: string, ...: any)
	remote(name):FireServer(...)
end

function Net.listen(name: string, handler: (...any) -> ())
	remote(name).OnClientEvent:Connect(handler)
end

return Net
