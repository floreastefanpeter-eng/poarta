--!nocheck
-- Geometry of the map: can people and vehicles really move along their
-- markers without walking into a wall, and is there a floor under them?

local fs = require("@lune/fs")
local roblox = require("@lune/roblox")
local Check = require("./check")
local test, equal, truthy = Check.test, Check.equal, Check.truthy
local Vector3 = roblox.Vector3

local map = roblox.deserializeModel(fs.readFile("assets/Map.rbxm"))[1]
local vehicles = roblox.deserializeModel(fs.readFile("assets/Vehicles.rbxm"))[1]

-- Everything a character bumps into.
local solids = {}
for _, part in map:GetDescendants() do
	if part:IsA("BasePart") and part.CanCollide and not part:HasTag("Gate") then
		local size = part.Size
		table.insert(solids, {
			part = part,
			inverse = part.CFrame:Inverse(),
			half = size / 2,
			position = part.CFrame.Position,
			reach = size.Magnitude / 2,
		})
	end
end

local function distance(solid, point)
	local p = solid.inverse * point
	local h = solid.half
	local dx = math.max(math.abs(p.X) - h.X, 0)
	local dy = math.max(math.abs(p.Y) - h.Y, 0)
	local dz = math.max(math.abs(p.Z) - h.Z, 0)
	return math.sqrt(dx * dx + dy * dy + dz * dz)
end

-- The first thing within `radius` of the point, or nil.
local function blocked(point, radius)
	for _, solid in solids do
		if (solid.position - point).Magnitude < solid.reach + radius and distance(solid, point) < radius then
			return solid.part
		end
	end
	return nil
end

local function checkPath(name, points, radius, heights)
	for index = 2, #points do
		local a, b = points[index - 1], points[index]
		local steps = math.max(1, math.ceil((b - a).Magnitude / 0.6))
		for step = 0, steps do
			local at = a + (b - a) * (step / steps)
			for _, height in heights do
				local part = blocked(at + Vector3.new(0, height, 0), radius)
				if part then
					error(
						`{name}, leg {index - 1}: blocked at ({math.round(at.X)}, {math.round(at.Z)}) by {part:GetFullName()}`,
						0
					)
				end
			end
		end
	end
end

local function markers(folder, prefix)
	local list = {}
	local index = 1
	while folder:FindFirstChild(prefix .. index) do
		table.insert(list, folder:FindFirstChild(prefix .. index).CFrame.Position)
		index += 1
	end
	return list
end

local function join(...)
	local all = {}
	for _, list in { ... } do
		for _, item in list do
			table.insert(all, item)
		end
	end
	return all
end

local PERSON = { 2.1, 3, 4.2 } -- above knee height: smaller steps are climbed

print("map")

local stations = map:FindFirstChild("Stations")
for _, id in { "BoothA", "BoothB" } do
	local folder = stations:FindFirstChild(id)
	local window = { folder:FindFirstChild("Window").CFrame.Position }
	local spawnAt = { folder:FindFirstChild("Spawn").CFrame.Position }
	local queue = markers(folder, "Queue")
	test(id .. ": from the bus to every place in line", function()
		for _, spot in queue do
			checkPath("enter", join(spawnAt, markers(folder, "Enter"), { spot }), 1, PERSON)
		end
		checkPath("line", join({ queue[#queue] }, { queue[1] }, window), 1, PERSON)
	end)
	test(id .. ": let in, turned away, arrested", function()
		checkPath("approve", join(window, markers(folder, "Approve")), 1, PERSON)
		checkPath("reject", join(window, markers(folder, "Reject")), 1, PERSON)
		checkPath("arrest", join(window, markers(folder, "Arrest")), 1, PERSON)
	end)
	test(id .. ": the guard stands free and sees the window", function()
		local operator = folder:FindFirstChild("Operator").CFrame.Position
		equal(blocked(operator + Vector3.new(0, 3, 0), 0.9), nil, "room for the guard")
		local eye = folder:FindFirstChild("Camera").CFrame
		local face = window[1] + Vector3.new(0, 4.6, 0)
		local direction = (face - eye.Position).Unit
		truthy(direction:Dot(eye.LookVector) > 0.95, "the face is near the middle of the picture")
		for step = 1, 30 do
			local at = eye.Position + (face - eye.Position) * (step / 31)
			for _, solid in solids do
				if solid.part.Transparency < 0.6 and distance(solid, at) < 0.05 then
					error("view blocked by " .. solid.part:GetFullName(), 0)
				end
			end
		end
	end)
end

test("vehicles fit through the gate and can turn around", function()
	local folder = stations:FindFirstChild("VehicleA")
	local window = { folder:FindFirstChild("Window").CFrame.Position }
	local spawnAt = { folder:FindFirstChild("Spawn").CFrame.Position }
	-- half a truck wide, at bumper and at roof height
	checkPath("in", join(spawnAt, window, markers(folder, "Approve")), 4.4, { 5.5, 8 })
	checkPath("out", join(window, markers(folder, "Reject")), 4.4, { 5.5, 8 })
end)

test("vehicles waiting in line do not touch each other", function()
	local folder = stations:FindFirstChild("VehicleA")
	local longest = 0
	for _, model in vehicles:GetChildren() do
		for _, part in model:GetDescendants() do
			if part:IsA("BasePart") then
				longest = math.max(longest, (math.abs(part.CFrame.Position.Z) + part.Size.Z / 2) * 2)
			end
		end
	end
	local queue = markers(folder, "Queue")
	for index = 2, #queue do
		truthy((queue[index] - queue[index - 1]).Magnitude > longest + 2, "gap " .. index)
	end
end)

test("runners and raiders have a free way", function()
	local points = map:FindFirstChild("Points")
	checkPath("runner", markers(points, "RunnerPath"), 1, PERSON)
	local spawns, goals = markers(points, "RaiderSpawn"), markers(points, "RaiderGoal")
	for index, from in spawns do
		checkPath("raider " .. index, { from, goals[(index - 1) % #goals + 1] }, 1, PERSON)
	end
end)

test("the drains in the wall are open on both sides", function()
	for _, x in { -144, 144 } do
		checkPath("drain " .. x, { Vector3.new(x, 0.1, 30), Vector3.new(x, 0.1, -26) }, 1, PERSON)
	end
end)

test("the wall is closed everywhere else", function()
	for x = -205, 205, 2 do
		local drain = math.abs(x + 144) < 4 or math.abs(x - 144) < 4
		local gate = math.abs(x) < 26 or (x > -58 and x < -44) -- road and turnstiles
		if not drain and not gate then
			local closed = false
			for z = -36, 56, 0.7 do
				closed = closed or blocked(Vector3.new(x, 3, z), 0.6) ~= nil
			end
			truthy(closed, "gap in the wall at x = " .. x)
		end
	end
end)

test("solid ground under every spawn and goal", function()
	local points = map:FindFirstChild("Points")
	for _, marker in points:GetChildren() do
		local at = marker.CFrame.Position
		local floor = false
		for _, solid in solids do
			floor = floor or distance(solid, at - Vector3.new(0, 0.8, 0)) < 0.5
		end
		truthy(floor, "no floor under " .. marker.Name)
		if not string.find(marker.Name, "Runner") then
			equal(blocked(at + Vector3.new(0, 3, 0), 1), nil, "room at " .. marker.Name)
		end
	end
end)

test("goals can be reached from the gate", function()
	-- a coarse flood fill over the city at walking height
	local cell = 3
	local seen, queue = {}, { { 0, -30 } }
	local function key(x, z)
		return math.floor(x / cell) .. "," .. math.floor(z / cell)
	end
	seen[key(0, -30)] = true
	local head = 1
	while head <= #queue do
		local at = queue[head]
		head += 1
		for _, d in { { cell, 0 }, { -cell, 0 }, { 0, cell }, { 0, -cell } } do
			local x, z = at[1] + d[1], at[2] + d[2]
			if math.abs(x) < 210 and z < -4 and z > -345 and not seen[key(x, z)] then
				if not blocked(Vector3.new(x, 3, z), 1) then
					seen[key(x, z)] = true
					table.insert(queue, { x, z })
				end
			end
		end
	end
	for _, marker in map:FindFirstChild("Points"):GetChildren() do
		if string.find(marker.Name, "Destination") then
			local p = marker.CFrame.Position
			truthy(seen[key(p.X, p.Z)], marker.Name .. " is walled in")
		end
	end
	-- out of the drains as well
	truthy(seen[key(-144, -28)] and seen[key(144, -28)], "drains lead into the city")
end)

test("the map stays light enough for phones", function()
	local parts, lights, shadows = 0, 0, 0
	for _, item in map:GetDescendants() do
		if item:IsA("BasePart") then
			parts += 1
			shadows += if item.CastShadow then 1 else 0
		elseif item:IsA("Light") then
			lights += 1
			equal(item.Shadows and item.ClassName == "PointLight", false, "point lights without shadows")
		end
	end
	print(`        {parts} parts, {shadows} with shadows, {lights} lights`)
	truthy(parts < 9000, "parts: " .. parts)
	truthy(lights < 130, "lights: " .. lights)
end)

Check.finish("map")
