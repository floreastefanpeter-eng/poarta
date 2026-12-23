--!strict
-- Player profiles: load with a session lock, keep in memory, autosave, release.
-- Gameplay code only touches the in-memory table.

local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.Config.GameConfig)
local Net = require(Shared.Net)
local Progression = require(Shared.Config.Progression)
local Signal = require(Shared.Util.Signal)

export type Stats = {
	processed: number,
	correct: number,
	arrests: number,
	shifts: number,
	bestStreak: number,
	missions: number,
}

export type Profile = {
	version: number,
	cash: number,
	xp: number,
	items: { [string]: boolean },
	equipped: { [string]: string },
	settings: { [string]: string },
	stats: Stats,
	story: { [string]: { visits: number, last: string?, day: number? } },
	day: number, -- how many guard shifts were finished, drives difficulty
	daily: { day: number, points: number },
	tutorialDone: boolean,
	guardWeight: number, -- see Roles
	quests: { [string]: number }, -- how often each one was finished
}

type Record = { profile: Profile, dirty: boolean, persistent: boolean }

local PlayerData = {}
PlayerData.Loaded = Signal.new()

local VERSION = 1
local DEFAULT: Profile = {
	version = VERSION,
	cash = 0,
	xp = 0,
	items = {},
	equipped = {},
	settings = {},
	stats = { processed = 0, correct = 0, arrests = 0, shifts = 0, bestStreak = 0, missions = 0 },
	story = {},
	day = 0,
	daily = { day = 0, points = 0 },
	tutorialDone = false,
	guardWeight = GameConfig.Roles.StartWeight,
	quests = {},
}

-- [n] turns a version n profile into version n + 1.
local MIGRATIONS: { [number]: (any) -> any } = {}

local records: { [Player]: Record } = {}
local serverId = if game.JobId ~= "" then game.JobId else HttpService:GenerateGUID(false)
local store: DataStore? = nil
local closing = false

local function deepCopy(value: any): any
	if typeof(value) ~= "table" then
		return value
	end
	local copy = {}
	for key, item in value do
		copy[key] = deepCopy(item)
	end
	return copy
end

local function reconcile(data: any, template: any): any
	for key, value in template do
		if data[key] == nil then
			data[key] = deepCopy(value)
		elseif typeof(value) == "table" and typeof(data[key]) == "table" then
			reconcile(data[key], value)
		end
	end
	return data
end

local function migrate(data: any): any
	while data.version < VERSION do
		local step = MIGRATIONS[data.version]
		if not step then
			error("Missing migration from version " .. tostring(data.version))
		end
		data = step(data)
		data.version += 1
	end
	return reconcile(data, DEFAULT)
end

local function withRetry(attempts: number, fn: () -> ()): boolean
	local delaySeconds = 1
	for attempt = 1, attempts do
		local ok, message = pcall(fn)
		if ok then
			return true
		end
		warn(`[PlayerData] attempt {attempt}/{attempts}: {message}`)
		if attempt < attempts then
			task.wait(delaySeconds)
			delaySeconds = math.min(delaySeconds * 2, 16)
		end
	end
	return false
end

local function keyFor(player: Player): string
	return "u_" .. player.UserId
end

-- Returns the profile, or nil when it is locked or unreachable.
local function claim(player: Player): Profile?
	local target = store
	if not target then
		return nil
	end
	local result: Profile? = nil
	for attempt = 1, 5 do
		local locked = false
		local ok = withRetry(3, function()
			target:UpdateAsync(keyFor(player), function(old: any)
				local entry = old or { data = deepCopy(DEFAULT) }
				local lock = entry.lock
				if lock and lock.server ~= serverId and os.time() - lock.at < GameConfig.Save.LockTimeout then
					locked = true
					return nil
				end
				locked = false
				entry.data = migrate(entry.data)
				entry.lock = { server = serverId, at = os.time() }
				result = deepCopy(entry.data)
				return entry
			end)
		end)
		if not ok then
			return nil
		end
		if not locked then
			return result
		end
		if attempt < 5 then
			task.wait(4)
		end
	end
	return nil
end

local function save(player: Player, release: boolean)
	local record = records[player]
	local target = store
	if not record or not record.persistent or not target then
		return
	end
	local snapshot = deepCopy(record.profile)
	record.dirty = false
	local ok = withRetry(if release then 5 else 2, function()
		target:UpdateAsync(keyFor(player), function(old: any)
			local lock = old and old.lock
			if lock and lock.server ~= serverId then
				return nil -- another server owns this profile now
			end
			if not release and (closing or records[player] ~= record) then
				return nil -- a late autosave must not lock the profile again
			end
			return {
				data = snapshot,
				lock = if release then nil else { server = serverId, at = os.time() },
			}
		end)
	end)
	if not ok then
		record.dirty = true
	end
end

function PlayerData.get(player: Player): Profile?
	local record = records[player]
	return if record then record.profile else nil
end

function PlayerData.rank(player: Player): number
	local profile = PlayerData.get(player)
	return if profile then Progression.rankFor(profile.xp) else 1
end

function PlayerData.owns(player: Player, item: string): boolean
	local profile = PlayerData.get(player)
	return profile ~= nil and profile.items[item] == true
end

function PlayerData.sync(player: Player)
	local profile = PlayerData.get(player)
	if not profile then
		return
	end
	Net.send(player, "Profile", {
		cash = profile.cash,
		xp = profile.xp,
		rank = Progression.rankFor(profile.xp),
		progress = Progression.progress(profile.xp),
		items = profile.items,
		equipped = profile.equipped,
		settings = profile.settings,
		stats = profile.stats,
		day = profile.day,
		daily = profile.daily,
		tutorialDone = profile.tutorialDone,
		quests = profile.quests,
	})
	player:SetAttribute("Rank", Progression.rankFor(profile.xp))
end

-- The only way to change a profile. Marks it for saving and updates the client.
function PlayerData.update(player: Player, change: (Profile) -> ())
	local record = records[player]
	if not record then
		return
	end
	change(record.profile)
	record.profile.cash = math.max(0, math.floor(record.profile.cash))
	record.profile.xp = math.max(0, math.floor(record.profile.xp))
	record.dirty = true
	PlayerData.sync(player)
end

function PlayerData.reward(player: Player, cash: number, xp: number)
	PlayerData.update(player, function(profile)
		profile.cash += cash
		profile.xp += xp
	end)
end

local function onJoin(player: Player)
	if records[player] then
		return
	end
	if not store then
		-- Studio without API access: play with a temporary profile.
		records[player] = { profile = deepCopy(DEFAULT), dirty = false, persistent = false }
	else
		local profile = claim(player)
		if not player.Parent then
			if profile then
				records[player] = { profile = profile, dirty = false, persistent = true }
				save(player, true)
				records[player] = nil
			end
			return
		end
		if not profile then
			player:Kick("Your progress could not be loaded. Please rejoin in a minute.")
			return
		end
		records[player] = { profile = profile, dirty = false, persistent = true }
	end
	PlayerData.sync(player)
	PlayerData.Loaded:fire(player)
end

local function onLeave(player: Player)
	save(player, true)
	records[player] = nil
	Net.forget(player)
end

function PlayerData.init()
	local ok, result = pcall(function(): any
		local candidate = DataStoreService:GetDataStore(GameConfig.Save.StoreName)
		if RunService:IsStudio() then
			candidate:GetAsync("studio_probe") -- fails when API access is off
		end
		return candidate
	end)
	if ok then
		store = result
	elseif RunService:IsStudio() then
		warn("[PlayerData] DataStore is off in Studio: progress will not be saved.")
	else
		error("DataStore unavailable: " .. tostring(result))
	end
end

function PlayerData.start()
	Players.PlayerAdded:Connect(onJoin)
	Players.PlayerRemoving:Connect(onLeave)
	for _, player in Players:GetPlayers() do
		task.spawn(onJoin, player)
	end

	game:BindToClose(function()
		closing = true
		local pending = 0
		for player in records do
			pending += 1
			task.spawn(function()
				save(player, true)
				pending -= 1
			end)
		end
		local deadline = os.clock() + 25
		while pending > 0 and os.clock() < deadline do
			task.wait(0.1)
		end
	end)

	-- One player per tick, so saves never bunch up.
	while true do
		local list = Players:GetPlayers()
		local pause = GameConfig.Save.Interval / math.max(1, #list)
		for _, player in list do
			task.wait(pause)
			if records[player] then
				save(player, false) -- also refreshes the lock
			end
		end
		if #list == 0 then
			task.wait(5)
		end
	end
end

return PlayerData
