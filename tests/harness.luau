--!nocheck
-- Runs the real game code without Roblox Studio.
--
-- The built place file is loaded, every instance becomes a small Lua object
-- with working events, and time is virtual: a seven-minute shift takes about
-- a second. Server and client scripts run in one process and talk through
-- fake remotes. There is no physics; humanoids simply walk to their target.

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")

local Vector3, CFrame, Vector2 = roblox.Vector3, roblox.CFrame, roblox.Vector2

local Harness = {}

-- ── Virtual time ────────────────────────────────────────────────────────────

local now = 0
local queue = {} -- { at, seq, thread, args }
local sequence = 0
local current = nil
Harness.errors = {}

local function push(at, thread, ...)
	sequence += 1
	local item = { at = at, seq = sequence, thread = thread, args = table.pack(...) }
	table.insert(queue, item)
	return item
end

local function resume(thread, ...)
	if coroutine.status(thread) ~= "suspended" then
		return
	end
	local before = current
	current = thread
	local ok, message = coroutine.resume(thread, ...)
	current = before
	if not ok then
		table.insert(Harness.errors, tostring(message) .. "\n" .. debug.traceback(thread))
	end
end

local task = {}
function task.spawn(f, ...)
	local thread = if type(f) == "thread" then f else coroutine.create(f)
	resume(thread, ...)
	return thread
end
function task.defer(f, ...)
	local thread = if type(f) == "thread" then f else coroutine.create(f)
	push(now, thread, ...)
	return thread
end
function task.delay(seconds, f, ...)
	local thread = if type(f) == "thread" then f else coroutine.create(f)
	push(now + (seconds or 0), thread, ...)
	return thread
end
function task.wait(seconds)
	local started = now
	push(now + math.max(seconds or 0, 1 / 60), coroutine.running())
	coroutine.yield()
	return now - started
end
function task.cancel(thread)
	for index = #queue, 1, -1 do
		if queue[index].thread == thread then
			table.remove(queue, index)
		end
	end
end
Harness.task = task

local steppers = {}

-- Advances time, running everything that becomes due, in order.
function Harness.advance(seconds)
	local target = now + seconds
	local tick = math.clamp(seconds, 0.01, 0.1) -- short steps still move the screen
	local nextTick = now + tick
	while true do
		local best, bestIndex = nil, nil
		for index, item in queue do
			if not best or item.at < best.at or (item.at == best.at and item.seq < best.seq) then
				best, bestIndex = item, index
			end
		end
		local due = if best then best.at else math.huge
		if nextTick <= target and nextTick < due then
			now = nextTick
			nextTick += tick
			for _, step in steppers do
				step(tick)
			end
		elseif due <= target then
			table.remove(queue, bestIndex)
			now = math.max(now, best.at)
			resume(best.thread, table.unpack(best.args, 1, best.args.n))
		else
			break
		end
	end
	now = target
end

function Harness.now()
	return now
end

-- ── Signals ─────────────────────────────────────────────────────────────────

local function newSignal()
	local signal = { handlers = {}, waiting = {} }
	local function connect(_, handler)
		local connection = { Connected = true }
		local entry = { handler = handler, connection = connection }
		table.insert(signal.handlers, entry)
		function connection.Disconnect()
			connection.Connected = false
			local index = table.find(signal.handlers, entry)
			if index then
				table.remove(signal.handlers, index)
			end
		end
		return connection
	end
	signal.Connect = connect
	function signal.Once(_, handler)
		local connection
		connection = connect(nil, function(...)
			connection:Disconnect()
			handler(...)
		end)
		return connection
	end
	function signal.Wait(_)
		table.insert(signal.waiting, coroutine.running())
		return coroutine.yield()
	end
	function signal.Fire(_, ...)
		for _, entry in table.clone(signal.handlers) do
			task.spawn(entry.handler, ...)
		end
		local waiting = signal.waiting
		signal.waiting = {}
		for _, thread in waiting do
			resume(thread, ...)
		end
	end
	return signal
end

-- ── Instances ───────────────────────────────────────────────────────────────

local store = setmetatable({}, { __mode = "k" })
local exemplars = {}
local tagged = {}
local tagAdded, tagRemoved = {}, {}
local extraProperties = {}

local function exemplar(class)
	if exemplars[class] == nil then
		local ok, item = pcall(roblox.Instance.new, class)
		exemplars[class] = if ok then item else false
	end
	return exemplars[class]
end

local EVENTS = {}
for name in
	string.gmatch(
		[[Changed ChildAdded ChildRemoved DescendantAdded AncestryChanged Destroying Touched TouchEnded
	OnServerEvent OnClientEvent PlayerAdded PlayerRemoving CharacterAdded CharacterRemoving Died HealthChanged
	Triggered Activated Deactivated Equipped Unequipped MouseEnter MouseLeave MouseButton1Down MouseButton1Up
	InputBegan InputEnded InputChanged Heartbeat RenderStepped PreRender PreSimulation Stepped Completed Ended
	FocusLost PromptGamePassPurchaseFinished]],
		"%S+"
	)
do
	EVENTS[name] = true
end

local methods = {}
local meta = {}

local function isInstance(value)
	return type(value) == "table" and store[value] ~= nil
end
Harness.isInstance = isInstance

local function create(class, real)
	local object = setmetatable({}, meta)
	store[object] = {
		class = class,
		real = real,
		props = {},
		children = {},
		attributes = {},
		signals = {},
		changed = {},
		attributeChanged = {},
		tags = {},
	}
	return object
end

local function signalOf(object, name)
	local data = store[object]
	local signal = data.signals[name]
	if not signal then
		signal = newSignal()
		data.signals[name] = signal
	end
	return signal
end
Harness.signal = signalOf

local function inGame(object)
	local current_ = object
	while current_ do
		if current_ == Harness.game then
			return true
		end
		current_ = store[current_].parent
	end
	return false
end

local function eachDescendant(object, visit)
	for _, child in store[object].children do
		visit(child)
		eachDescendant(child, visit)
	end
end

local function announceTags(object, added)
	for tag in store[object].tags do
		tagged[tag] = tagged[tag] or {}
		if added and not table.find(tagged[tag], object) then
			table.insert(tagged[tag], object)
			if tagAdded[tag] then
				tagAdded[tag]:Fire(object)
			end
		elseif not added then
			local index = table.find(tagged[tag], object)
			if index then
				table.remove(tagged[tag], index)
				if tagRemoved[tag] then
					tagRemoved[tag]:Fire(object)
				end
			end
		end
	end
end

local function setParent(object, parent)
	local data = store[object]
	if data.parent == parent then
		return
	end
	if data.destroyed and parent then
		error("The Parent property of " .. tostring(object) .. " is locked", 3)
	end
	local wasIn = inGame(object)
	local old = data.parent
	if old then
		local siblings = store[old].children
		table.remove(siblings, table.find(siblings, object))
	end
	data.parent = parent
	if parent then
		assert(isInstance(parent), "Parent must be an Instance")
		table.insert(store[parent].children, object)
	end
	local isIn = inGame(object)
	if wasIn ~= isIn then
		announceTags(object, isIn)
		eachDescendant(object, function(item)
			announceTags(item, isIn)
		end)
	end
	if old and store[old].signals.ChildRemoved then
		store[old].signals.ChildRemoved:Fire(object)
	end
	if parent and store[parent].signals.ChildAdded then
		store[parent].signals.ChildAdded:Fire(object)
	end
end

local function pivotPart(model)
	local primary = store[model].props.PrimaryPart
	if primary and store[primary].parent then
		return primary
	end
	local fallback = nil
	eachDescendant(model, function(item)
		if not fallback and item:IsA("BasePart") then
			fallback = item
		end
	end)
	return model:FindFirstChild("HumanoidRootPart") or fallback
end

function meta.__index(object, key)
	local data = store[object]
	if key == "Parent" then
		return data.parent
	elseif key == "ClassName" then
		return data.class
	end
	local method = methods[key]
	if method then
		return method
	end
	local extra = extraProperties[data.class]
	if extra and extra[key] then
		return extra[key](object)
	end
	if EVENTS[key] then
		return signalOf(object, key)
	end
	if data.props[key] ~= nil then
		return data.props[key]
	end
	if data.cleared and data.cleared[key] then
		return nil
	end
	if key == "Position" and object:IsA("BasePart") then
		return object.CFrame.Position
	elseif key == "PrimaryPart" then
		return nil
	elseif key == "Name" then
		return if data.real then data.real.Name else data.class
	end
	for _, child in data.children do
		if child.Name == key then
			return child
		end
	end
	local source = data.real or exemplar(data.class)
	if source then
		local ok, value = pcall(function()
			return source[key]
		end)
		if ok and typeof(value) ~= "Instance" and type(value) ~= "function" then
			return value
		elseif ok then
			return nil
		end
		if string.find(tostring(value), "missing default value") then
			if string.find(key, "^Absolute") then
				return Vector2.new(0, 0)
			end
			return nil
		end
	end
	error(`{tostring(key)} is not a valid member of {data.class} "{object:GetFullName()}"`, 2)
end

function meta.__newindex(object, key, value)
	local data = store[object]
	if key == "Parent" then
		setParent(object, value)
	else
		if type(value) == "table" and isInstance(value) == false and key ~= "OnInvoke" then
			error(`{key} of {data.class} cannot be a table`, 2)
		end
		-- catch wrong types the way Studio would
		local source = exemplar(data.class)
		if source and value ~= nil and not isInstance(value) and type(value) ~= "function" then
			local ok, before = pcall(function()
				return source[key]
			end)
			if ok and before ~= nil and typeof(before) ~= typeof(value) then
				if not (typeof(before) == "BrickColor" or typeof(before) == "Content") then
					error(
						`Unable to assign property {key} of {data.class}. {typeof(before)} expected, got {typeof(value)}`,
						2
					)
				end
			elseif
				not ok
				and string.find(tostring(before), "is not a valid member")
				and not (extraProperties[data.class] or {})[key]
			then
				error(`{key} is not a valid member of {data.class}`, 2)
			end
		end
		if key == "Position" and object:IsA("BasePart") then
			data.props.CFrame = CFrame.new(value.X, value.Y, value.Z) * object.CFrame.Rotation
		elseif key == "CFrame" and data.parent and object.Name == "HumanoidRootPart" then
			-- the joints carry the whole body along
			data.parent:PivotTo(value)
		else
			data.props[key] = value
			if value == nil then
				data.cleared = data.cleared or {}
				data.cleared[key] = true
			elseif data.cleared then
				data.cleared[key] = nil
			end
		end
		if data.changed[key] then
			data.changed[key]:Fire()
		end
		if data.signals.Changed then
			data.signals.Changed:Fire(if data.class == "NumberValue" then value else key)
		end
		if key == "Health" and data.class == "Humanoid" and value <= 0 and not data.died then
			data.died = true
			signalOf(object, "Died"):Fire()
		end
	end
end

function meta.__tostring(object)
	return object.Name
end
meta.__type = "Instance"

function methods.IsA(self, class)
	local item = store[self].real or exemplar(store[self].class)
	return store[self].class == class or (item and item:IsA(class)) or false
end
function methods.GetFullName(self)
	local parent = store[self].parent
	return if parent and parent ~= Harness.game then parent:GetFullName() .. "." .. self.Name else self.Name
end
function methods.GetChildren(self)
	return table.clone(store[self].children)
end
function methods.GetDescendants(self)
	local list = {}
	eachDescendant(self, function(item)
		table.insert(list, item)
	end)
	return list
end
function methods.FindFirstChild(self, name, recursive)
	for _, child in store[self].children do
		if child.Name == name then
			return child
		end
	end
	if recursive then
		local found = nil
		eachDescendant(self, function(item)
			if not found and item.Name == name then
				found = item
			end
		end)
		return found
	end
	return nil
end
function methods.FindFirstChildOfClass(self, class)
	for _, child in store[self].children do
		if store[child].class == class then
			return child
		end
	end
	return nil
end
function methods.FindFirstChildWhichIsA(self, class, recursive)
	local list = if recursive then self:GetDescendants() else store[self].children
	for _, child in list do
		if child:IsA(class) then
			return child
		end
	end
	return nil
end
function methods.WaitForChild(self, name, timeout)
	local deadline = now + (timeout or 30)
	while true do
		local child = self:FindFirstChild(name)
		if child then
			return child
		end
		if now >= deadline then
			if timeout then
				return nil
			end
			error("Infinite yield possible on " .. self:GetFullName() .. ":WaitForChild(" .. name .. ")", 2)
		end
		task.wait(0.05)
	end
end
function methods.IsDescendantOf(self, other)
	local item = store[self].parent
	while item do
		if item == other then
			return true
		end
		item = store[item].parent
	end
	return false
end
function methods.Destroy(self)
	for _, child in table.clone(store[self].children) do
		child:Destroy()
	end
	setParent(self, nil)
	store[self].destroyed = true
end
function methods.Clone(self)
	local data = store[self]
	local copy = create(data.class, data.real)
	local mine = store[copy]
	mine.props = table.clone(data.props)
	mine.attributes = table.clone(data.attributes)
	mine.tags = table.clone(data.tags)
	mine.cleared = data.cleared and table.clone(data.cleared)
	local map = { [self] = copy }
	for _, child in data.children do
		local cloned = child:Clone()
		setParent(cloned, copy)
		map[child] = cloned
	end
	-- references inside the clone (PrimaryPart) point to the copies
	if mine.props.PrimaryPart then
		mine.props.PrimaryPart = copy:FindFirstChild(mine.props.PrimaryPart.Name)
	end
	return copy
end
function methods.GetPropertyChangedSignal(self, key)
	local data = store[self]
	data.changed[key] = data.changed[key] or newSignal()
	return data.changed[key]
end
function methods.GetAttribute(self, name)
	return store[self].attributes[name]
end
function methods.GetAttributes(self)
	return table.clone(store[self].attributes)
end
function methods.SetAttribute(self, name, value)
	local data = store[self]
	assert(not isInstance(value) and type(value) ~= "table", "Attribute " .. name .. " has an unsupported type")
	if data.attributes[name] == value then
		return
	end
	data.attributes[name] = value
	if data.attributeChanged[name] then
		data.attributeChanged[name]:Fire()
	end
end
function methods.GetAttributeChangedSignal(self, name)
	local data = store[self]
	data.attributeChanged[name] = data.attributeChanged[name] or newSignal()
	return data.attributeChanged[name]
end
function methods.AddTag(self, tag)
	store[self].tags[tag] = true
	if inGame(self) then
		announceTags(self, true)
	end
end
function methods.HasTag(self, tag)
	return store[self].tags[tag] == true
end
function methods.GetPivot(self)
	if self:IsA("BasePart") then
		return self.CFrame
	end
	local part = pivotPart(self)
	return if part then part.CFrame else CFrame.new()
end
function methods.PivotTo(self, target)
	if self:IsA("BasePart") then
		self.CFrame = target
		return
	end
	local part = pivotPart(self)
	if part then
		local delta = target * part.CFrame:Inverse()
		eachDescendant(self, function(item)
			if item:IsA("BasePart") then
				store[item].props.CFrame = delta * item.CFrame
			end
		end)
	end
end

-- parts, humanoids, tools
function methods.CanSetNetworkOwnership()
	return true
end
function methods.SetNetworkOwner() end
function methods.SetStateEnabled() end
function methods.MoveTo(self, position)
	store[self].goal = position
end
function methods.TakeDamage(self, amount)
	self.Health = math.max(0, self.Health - amount)
end
function methods.UnequipTools(self)
	local character = store[self].parent
	local player = Harness.playerOf(character)
	local tool = character:FindFirstChildOfClass("Tool")
	if tool and player then
		setParent(tool, player:FindFirstChildOfClass("Backpack"))
	end
end
function methods.EquipTool(self, tool)
	setParent(tool, store[self].parent)
end
function methods.LoadAnimation(self, animation)
	assert(string.find(animation.AnimationId, "^rbxassetid://%d+$"), "bad animation id")
	local track = { IsPlaying = false, Looped = false }
	function track.Play()
		track.IsPlaying = true
	end
	function track.Stop()
		track.IsPlaying = false
	end
	return track
end
function methods.Play(self)
	store[self].plays = (store[self].plays or 0) + 1
end

-- ── Services ────────────────────────────────────────────────────────────────

local services = {}
local function method(class, name, f)
	services[class] = services[class] or {}
	services[class][name] = f
end

local baseIndex = meta.__index
function meta.__index(object, key)
	local data = store[object]
	local own = services[data.class]
	if own and own[key] ~= nil then
		return own[key]
	end
	return baseIndex(object, key)
end

method("RemoteEvent", "FireServer", function(self, ...)
	local player = Harness.localPlayer
	task.defer(function(...)
		signalOf(self, "OnServerEvent"):Fire(player, ...)
	end, ...)
end)

-- What survives a trip over the network (functions and mixed tables do not).
local function serialise(value, path)
	if type(value) == "function" or type(value) == "thread" then
		error("cannot send a " .. type(value) .. " at " .. path, 0)
	end
	if type(value) ~= "table" or isInstance(value) then
		return value
	end
	assert(getmetatable(value) == nil, "metatables are lost over the network: " .. path)
	local copy = {}
	local strings, numbers = 0, 0
	for key, item in value do
		if type(key) == "string" then
			strings += 1
		else
			assert(type(key) == "number", "bad key type at " .. path)
			numbers += 1
		end
		copy[key] = serialise(item, path .. "." .. tostring(key))
	end
	assert(strings == 0 or numbers == 0, "mixed table at " .. path)
	assert(numbers == #value or strings > 0 or numbers == 0, "array with holes at " .. path)
	return copy
end

local function toClient(self, player, ...)
	Harness.sent = Harness.sent or {}
	local args = table.pack(...)
	for index = 1, args.n do
		args[index] = serialise(args[index], self.Name)
	end
	table.insert(Harness.sent, { name = self.Name, player = player, args = args, at = now })
	if player == Harness.localPlayer then
		task.defer(function()
			signalOf(self, "OnClientEvent"):Fire(table.unpack(args, 1, args.n))
		end)
	end
end
method("RemoteEvent", "FireClient", toClient)
method("RemoteEvent", "FireAllClients", function(self, ...)
	for _, player in Harness.players do
		toClient(self, player, ...)
	end
end)

method("CollectionService", "GetTagged", function(_, tag)
	return table.clone(tagged[tag] or {})
end)
method("CollectionService", "AddTag", function(_, item, tag)
	item:AddTag(tag)
end)
method("CollectionService", "GetInstanceAddedSignal", function(_, tag)
	tagAdded[tag] = tagAdded[tag] or newSignal()
	return tagAdded[tag]
end)
method("CollectionService", "GetInstanceRemovedSignal", function(_, tag)
	tagRemoved[tag] = tagRemoved[tag] or newSignal()
	return tagRemoved[tag]
end)

Harness.studio = false
method("RunService", "IsStudio", function()
	return Harness.studio
end)
method("RunService", "IsServer", function()
	return true
end)

-- Sounds load, except the ones a test breaks on purpose.
Harness.brokenSounds = {}
method("ContentProvider", "PreloadAsync", function(_, items, callback)
	for _, item in items do
		local broken = Harness.brokenSounds[item.SoundId] == true
		callback(item.SoundId, roblox.Enum.AssetFetchStatus[if broken then "Failure" else "Success"])
	end
end)
method("Sound", "IsPlaying", false)
Harness.canInvite = true
Harness.invites = 0
method("SocialService", "CanSendGameInviteAsync", function()
	return Harness.canInvite
end)
method("SocialService", "PromptGameInvite", function()
	Harness.invites += 1
end)

method("PhysicsService", "RegisterCollisionGroup", function() end)
method("PhysicsService", "CollisionGroupSetCollidable", function() end)
method("HttpService", "GenerateGUID", function()
	return "guid-" .. math.random(1, 1e9)
end)
method("Debris", "AddItem", function(_, item, seconds)
	task.delay(seconds, function()
		item:Destroy()
	end)
end)
method("UserInputService", "GetLastInputType", function()
	return roblox.Enum.UserInputType.MouseMovement
end)
method("UserInputService", "GetMouseLocation", function()
	return Vector2.new(640, 360)
end)
method("GuiService", "IsTenFootInterface", function()
	return false
end)
method("TweenService", "Create", function(_, object, info, goal)
	local tween = { Completed = newSignal() }
	function tween.Play()
		for key, value in goal do
			object[key] = value
		end
		task.delay(info.Time, function()
			tween.Completed:Fire()
		end)
	end
	return tween
end)

-- DataStores: memory, with switches for failure.
Harness.data = {}
Harness.dataFails = false
Harness.dataCalls = 0
local function dataStore(name)
	Harness.data[name] = Harness.data[name] or {}
	local values = Harness.data[name]
	local object = {}
	local function check()
		Harness.dataCalls += 1
		if Harness.dataFails then
			error("502: API Services rejected request", 0)
		end
	end
	function object.GetAsync(_, key)
		check()
		return values[key] and serde.decode("json", values[key]) or nil
	end
	function object.SetAsync(_, key, value)
		check()
		values[key] = serde.encode("json", value)
	end
	function object.UpdateAsync(_, key, transform)
		check()
		local old = values[key] and serde.decode("json", values[key]) or nil
		local new = transform(old)
		if new ~= nil then
			serialise(new, name .. "/" .. key)
			values[key] = serde.encode("json", new)
		end
		return new
	end
	function object.GetSortedAsync(_, ascending, size)
		check()
		local rows = {}
		for key, value in values do
			table.insert(rows, { key = key, value = serde.decode("json", value) })
		end
		table.sort(rows, function(a, b)
			return if ascending then a.value < b.value else a.value > b.value
		end)
		return {
			GetCurrentPage = function()
				return table.move(rows, 1, math.min(size, #rows), 1, {})
			end,
		}
	end
	return object
end
method("DataStoreService", "GetDataStore", function(_, name)
	return dataStore(name)
end)
method("DataStoreService", "GetOrderedDataStore", function(_, name, scope)
	return dataStore(name .. "/" .. (scope or ""))
end)

-- ── Players and characters ──────────────────────────────────────────────────

Harness.players = {}

local LIMBS = {
	Head = { 0, 1.6, 1.2, 1.2, 1.2 },
	UpperTorso = { 0, 0.2, 2, 1.6, 1 },
	LowerTorso = { 0, -0.8, 2, 0.4, 1 },
	LeftUpperArm = { -1.5, 0.4, 1, 1.2, 1 },
	LeftLowerArm = { -1.5, -0.4, 1, 1, 1 },
	LeftHand = { -1.5, -1, 1, 0.3, 1 },
	RightUpperArm = { 1.5, 0.4, 1, 1.2, 1 },
	RightLowerArm = { 1.5, -0.4, 1, 1, 1 },
	RightHand = { 1.5, -1, 1, 0.3, 1 },
	LeftUpperLeg = { -0.5, -1.4, 1, 1.2, 1 },
	LeftLowerLeg = { -0.5, -2.2, 1, 1, 1 },
	LeftFoot = { -0.5, -2.8, 1, 0.3, 1 },
	RightUpperLeg = { 0.5, -1.4, 1, 1.2, 1 },
	RightLowerLeg = { 0.5, -2.2, 1, 1, 1 },
	RightFoot = { 0.5, -2.8, 1, 0.3, 1 },
}

-- joint → { upper part, lower part, x, y }
local JOINTS = {
	RootRigAttachment = { "HumanoidRootPart", "LowerTorso", 0, -1 },
	WaistRigAttachment = { "LowerTorso", "UpperTorso", 0, -0.6 },
	NeckRigAttachment = { "UpperTorso", "Head", 0, 1 },
	LeftShoulderRigAttachment = { "UpperTorso", "LeftUpperArm", -1, 0.8 },
	RightShoulderRigAttachment = { "UpperTorso", "RightUpperArm", 1, 0.8 },
	LeftHipRigAttachment = { "LowerTorso", "LeftUpperLeg", -0.5, -1 },
	RightHipRigAttachment = { "LowerTorso", "RightUpperLeg", 0.5, -1 },
}

local function dummy(name)
	local model = Harness.new("Model")
	model.Name = name
	local root = Harness.new("Part")
	root.Name = "HumanoidRootPart"
	root.Size = Vector3.new(2, 2, 1)
	root.CFrame = CFrame.new(0, 3, 0)
	root.Parent = model
	model.PrimaryPart = root
	for limb, box in LIMBS do
		local part = Harness.new("MeshPart")
		part.Name = limb
		part.Size = Vector3.new(box[3], box[4], box[5])
		part.CFrame = CFrame.new(box[1], 3 + box[2], 0)
		part.Parent = model
	end
	for joint, spec in JOINTS do
		for side = 1, 2 do
			local attachment = Harness.new("Attachment")
			attachment.Name = joint
			local center = if spec[side] == "HumanoidRootPart" then { 0, 0 } else LIMBS[spec[side]]
			attachment.CFrame = CFrame.new(spec[3] - center[1], spec[4] - center[2], 0)
			attachment.Parent = model:FindFirstChild(spec[side])
		end
	end
	local humanoid = Harness.new("Humanoid")
	humanoid.Health = 100
	humanoid.Parent = model
	local animator = Harness.new("Animator")
	animator.Parent = humanoid
	return model
end

function Harness.playerOf(character)
	for _, player in Harness.players do
		if player.Character == character then
			return player
		end
	end
	return nil
end

local function loadCharacter(player)
	local old = player.Character
	local character = dummy(player.Name)
	store[player].props.Character = character
	if old then
		old:Destroy()
	end
	local backpack = player:FindFirstChildOfClass("Backpack")
	if backpack then
		backpack:Destroy()
	end
	Harness.new("Backpack").Parent = player
	character.Parent = Harness.game:GetService("Workspace")
	signalOf(player, "CharacterAdded"):Fire(character)
	task.wait(0.1) -- it is an async call in the real thing
end
method("Player", "LoadCharacterAsync", loadCharacter)
method("Player", "LoadCharacterWithHumanoidDescriptionAsync", loadCharacter)
method("Player", "Kick", function(self, message)
	store[self].kicked = message
	Harness.leave(self)
end)
extraProperties.Player = {
	Character = function(self)
		return store[self].props.Character
	end,
	DisplayName = function(self)
		return self.Name
	end,
	LocaleId = function(self)
		return store[self].props.LocaleId or "en-us"
	end,
	Team = function(self)
		return store[self].props.Team
	end,
}
extraProperties.Players = {
	LocalPlayer = function()
		return Harness.localPlayer
	end,
}
extraProperties.Workspace = {
	CurrentCamera = function()
		return Harness.camera
	end,
	Terrain = function()
		return { FillBall = function() end }
	end,
}
extraProperties.UserInputService = {
	KeyboardEnabled = function()
		return Harness.keyboard == true
	end,
	TouchEnabled = function()
		return Harness.keyboard ~= true
	end,
	MouseBehavior = function()
		return roblox.Enum.MouseBehavior.Default
	end,
}
extraProperties.DataModel = {
	JobId = function()
		return Harness.jobId or "server-1"
	end,
}

method("Players", "GetPlayers", function()
	return table.clone(Harness.players)
end)
method("Players", "GetPlayerFromCharacter", function(_, character)
	return Harness.playerOf(character)
end)
method("Players", "GetPlayerByUserId", function(_, id)
	for _, player in Harness.players do
		if player.UserId == id then
			return player
		end
	end
	return nil
end)
method("Players", "GetHumanoidDescriptionFromUserIdAsync", function()
	return Harness.new("HumanoidDescription")
end)
method("StarterGui", "SetCoreGuiEnabled", function() end)
method("Players", "GetNameFromUserIdAsync", function(_, id)
	return "User" .. id
end)
method("Players", "CreateHumanoidModelFromDescriptionAsync", function()
	task.wait(0.2)
	return dummy("Rig")
end)

function Harness.join(name, userId)
	local player = Harness.new("Player")
	store[player].props.Name = name
	store[player].props.UserId = userId
	local gui = Harness.new("PlayerGui")
	gui.Parent = player
	table.insert(Harness.players, player)
	setParent(player, Harness.game:GetService("Players"))
	signalOf(Harness.game:GetService("Players"), "PlayerAdded"):Fire(player)
	return player
end

function Harness.leave(player)
	local index = table.find(Harness.players, player)
	if index then
		table.remove(Harness.players, index)
		signalOf(Harness.game:GetService("Players"), "PlayerRemoving"):Fire(player)
		if player.Character then
			player.Character:Destroy()
		end
		setParent(player, nil)
	end
end

function Harness.kickMessage(player)
	return store[player].kicked
end

-- A remote call as if it came from `player`'s client.
function Harness.fire(player, name, ...)
	local remote = Harness.game:GetService("ReplicatedStorage"):FindFirstChild("Remotes"):FindFirstChild(name)
	signalOf(remote, "OnServerEvent"):Fire(player, ...)
end

-- The newest message of that kind sent to `player`.
function Harness.last(player, name)
	for index = #(Harness.sent or {}), 1, -1 do
		local item = Harness.sent[index]
		if item.player == player and item.name == name then
			return item.args[1], item
		end
	end
	return nil
end

function Harness.teleport(player, position)
	player.Character:PivotTo(CFrame.new(position.X, position.Y + 3, position.Z))
end

-- Humanoids walk straight to their goal.
table.insert(steppers, function(delta)
	local function walk(model)
		local humanoid = model:FindFirstChildOfClass("Humanoid")
		local goal = humanoid and store[humanoid].goal
		local root = goal and model:FindFirstChild("HumanoidRootPart")
		if root and not humanoid.PlatformStand and humanoid.Health > 0 then
			local position = root.CFrame.Position
			local offset = Vector3.new(goal.X - position.X, 0, goal.Z - position.Z)
			local distance = offset.Magnitude
			if distance > 0.05 then
				local move = offset.Unit * math.min(distance, humanoid.WalkSpeed * delta)
				model:PivotTo(root.CFrame + move)
			end
		end
	end
	local npcs = Harness.game:GetService("Workspace"):FindFirstChild("Npcs")
	if npcs then
		for _, model in npcs:GetChildren() do
			walk(model)
		end
	end
	for _, signalName in { "Heartbeat", "PreRender", "RenderStepped" } do
		signalOf(Harness.game:GetService("RunService"), signalName):Fire(delta)
	end
end)

method("Workspace", "GetServerTimeNow", function()
	return 1_800_000_000 + now
end)
-- Finds the character closest to the line. Walls do not exist here.
method("Workspace", "Raycast", function(self, origin, direction, params)
	local ignore = if params then params.FilterDescendantsInstances or {} else {}
	local unit, range = direction.Unit, direction.Magnitude
	local best, bestAt = nil, range
	local function test(model)
		if table.find(ignore, model) then
			return
		end
		local root = model:FindFirstChild("HumanoidRootPart")
		if root then
			local offset = root.CFrame.Position - origin
			local along = offset:Dot(unit)
			if along > 0 and along < bestAt and (offset - unit * along).Magnitude < 1.4 then
				best, bestAt = model:FindFirstChild("UpperTorso"), along
			end
		end
	end
	local npcs = self:FindFirstChild("Npcs")
	if npcs then
		for _, model in npcs:GetChildren() do
			test(model)
		end
	end
	for _, player in Harness.players do
		if player.Character then
			test(player.Character)
		end
	end
	if best then
		return { Instance = best, Position = origin + unit * bestAt, Normal = Vector3.new(0, 1, 0) }
	end
	return nil
end)
method("Camera", "ViewportPointToRay", function(self)
	local cf = self.CFrame
	return { Origin = cf.Position, Direction = cf.LookVector }
end)
method("Workspace", "GetPlatform", function() end)

-- ── Loading the place and running scripts ───────────────────────────────────

function Harness.new(class)
	assert(exemplar(class), "Unknown class " .. tostring(class))
	return create(class, nil)
end

local function convert(real)
	local object = create(real.ClassName, real)
	local data = store[object]
	data.props.Name = real.Name
	for name, value in real:GetAttributes() do
		data.attributes[name] = value
	end
	for _, tag in real:GetTags() do
		data.tags[tag] = true
	end
	for _, child in real:GetChildren() do
		local copy = convert(child)
		store[copy].parent = object
		table.insert(data.children, copy)
	end
	if real.ClassName == "Model" and real.PrimaryPart then
		data.props.PrimaryPart = object:FindFirstChild(real.PrimaryPart.Name)
	end
	return object
end

Harness.closeHandlers = {}

function Harness.load(path)
	local real = roblox.deserializePlace(fs.readFile(path))
	local game = convert(real)
	Harness.game = game
	services.DataModel = {
		GetService = function(_, name)
			local found = game:FindFirstChildOfClass(name)
			if not found then
				found = create(name, nil)
				store[found].props.Name = name
				setParent(found, game)
			end
			return found
		end,
		BindToClose = function(_, handler)
			table.insert(Harness.closeHandlers, handler)
		end,
	}
	eachDescendant(game, function(item)
		announceTags(item, true)
	end)
	Harness.camera = Harness.new("Camera")
	Harness.camera.ViewportSize = Harness.viewport or Vector2.new(1280, 720)
	Harness.camera.Parent = game:GetService("Workspace")
	return game
end

function Harness.close()
	local pending = 0
	for _, handler in Harness.closeHandlers do
		pending += 1
		task.spawn(function()
			handler()
			pending -= 1
		end)
	end
	Harness.advance(30)
	return pending == 0
end

local osLibrary = {
	clock = function()
		return now
	end,
	time = function()
		return 1_800_000_000 + math.floor(now)
	end,
	date = os.date,
	difftime = os.difftime,
}

local TweenInfo = {
	new = function(time, style, direction)
		return { Time = time or 1, EasingStyle = style, EasingDirection = direction }
	end,
}

local RandomLibrary = {
	new = function(seed)
		local state = seed or math.random(1, 2 ^ 30)
		local function step()
			state = (state * 1103515245 + 12345) % 2147483648
			return state / 2147483648
		end
		return {
			NextNumber = function(_, low, high)
				return if low then low + (high - low) * step() else step()
			end,
			NextInteger = function(_, low, high)
				return low + math.floor(step() * (high - low + 1))
			end,
		}
	end,
}

local Fake = {}
function Fake.typeof(value)
	if isInstance(value) then
		return "Instance"
	end
	return typeof(value)
end

-- side = "server" | "client": each keeps its own module cache.
function Harness.environment()
	local cache = {}
	local env = {}
	local function run(script)
		local source = store[script].real.Source
		local chunkEnv = table.clone(env)
		chunkEnv.script = script
		return luau.load(luau.compile(source, { debugLevel = 1 }), {
			debugName = script:GetFullName(),
			environment = chunkEnv,
			injectGlobals = true,
		})
	end
	env.game = Harness.game
	env.workspace = Harness.game:GetService("Workspace")
	env.task = task
	env.os = osLibrary
	env.typeof = Fake.typeof
	env.warn = function(...)
		Harness.warnings = Harness.warnings or {}
		table.insert(Harness.warnings, table.concat({ ... }, " "))
	end
	env.print = print
	env.Random = RandomLibrary
	env.TweenInfo = TweenInfo
	env.RaycastParams = {
		new = function()
			return {}
		end,
	}
	env.Instance = {
		new = function(class)
			return Harness.new(class)
		end,
	}
	for _, name in
		{
			"Vector3",
			"Vector2",
			"CFrame",
			"Color3",
			"UDim",
			"UDim2",
			"Enum",
			"Font",
			"Rect",
			"NumberRange",
			"NumberSequence",
			"NumberSequenceKeypoint",
			"ColorSequence",
			"ColorSequenceKeypoint",
			"BrickColor",
			"Ray",
			"Region3",
		}
	do
		env[name] = roblox[name]
	end
	env.require = function(module)
		assert(isInstance(module), "require expects a ModuleScript")
		local entry = cache[module]
		if not entry then
			entry = { loading = true }
			cache[module] = entry
			entry.value = run(module)()
			entry.loading = false
		end
		if entry.loading then
			error("Cyclic require of " .. module:GetFullName())
		end
		return entry.value
	end
	return { require = env.require, run = run, env = env }
end

function Harness.get(path)
	local item = Harness.game
	for index, name in string.split(path, "/") do
		item = if index == 1 then Harness.game:GetService(name) else item:FindFirstChild(name)
		assert(item, "Not found: " .. path .. " at " .. name)
	end
	return item
end

function Harness.startServer()
	local environment = Harness.environment()
	task.spawn(environment.run(Harness.get("ServerScriptService/Server")))
	Harness.advance(0.1)
	return environment
end

function Harness.startClient(player)
	Harness.localPlayer = player
	local scripts = Harness.new("PlayerScripts")
	scripts.Parent = player
	local environment = Harness.environment()
	task.spawn(environment.run(Harness.get("StarterPlayer/StarterPlayerScripts/Client")))
	return environment
end

function Harness.internals(object)
	return store[object]
end

return Harness
