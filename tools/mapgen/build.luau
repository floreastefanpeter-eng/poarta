--!nocheck
-- lune run tools/mapgen/build
-- Writes assets/Map.rbxm and assets/Vehicles.rbxm. Run it after changing any
-- file in tools/mapgen. Once an artist edits the map in Studio, stop running
-- this and save the edited Map folder over assets/Map.rbxm instead.

local fs = require("@lune/fs")
local B = require("./lib")
local vehicles = require("./vehicles")
local checkpoint = require("./checkpoint")
local city = require("./city")
local outside = require("./outside")
local roblox = B.roblox
local Instance = roblox.Instance
local at = B.at

local ORDER = { "Sedan", "Hatchback", "Suv", "Van", "BoxTruck" }

-- ── Vehicles that drive: one anchored root, everything else welded to it ────
local folder = Instance.new("Folder")
folder.Name = "Vehicles"
for _, name in ORDER do
	local model = vehicles[name]()
	local root = model.PrimaryPart
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") and part ~= root then
			part.Anchored = false
			part.Massless = true
			local weld = Instance.new("Weld")
			weld.Part0 = root
			weld.Part1 = part
			weld.C0 = root.CFrame:Inverse() * part.CFrame
			weld.C1 = roblox.CFrame.new()
			weld.Parent = part
		end
	end
	model.Parent = folder
end
fs.writeFile("assets/Vehicles.rbxm", roblox.serializeModel({ folder }))
print("vehicles", B.count)
B.count = 0

-- ── Map ─────────────────────────────────────────────────────────────────────
local map = Instance.new("Folder")
map.Name = "Map"

-- A parked, purely static vehicle.
local function placeVehicle(parent, kind, cf, paint)
	local model = vehicles[kind]()
	model.Name = "Parked" .. kind
	model.PrimaryPart = nil
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			if part.Transparency >= 1 then
				part:Destroy()
			else
				part.CFrame = cf * part.CFrame
				if paint and part:HasTag("Paint") then
					part.Color = paint
				end
				part:RemoveTag("Paint")
				part:RemoveTag("HeadLamp")
				local light = part:FindFirstChildOfClass("SpotLight")
				if light then
					light:Destroy()
				end
			end
		end
	end
	model.Parent = parent
end

local geometry = Instance.new("Folder")
geometry.Name = "Geometry"
geometry.Parent = map
checkpoint(geometry)
city(geometry)
outside(geometry, placeVehicle)

local parked = B.group("Parked", geometry)
local paints = {
	B.rgb(104, 22, 26),
	B.rgb(30, 52, 88),
	B.rgb(196, 198, 200),
	B.rgb(40, 42, 46),
	B.rgb(120, 96, 66),
	B.rgb(70, 82, 74),
}
for index, p in
	{
		{ "Sedan", -17.2, -62, 0 },
		{ "Hatchback", -17.2, -82, 0 },
		{ "Suv", 17.2, -58, 180 },
		{ "Sedan", 17.2, -98, 180 },
		{ "Hatchback", 17.2, -160, 180 },
		{ "Van", -17, -166, 0 },
		{ "Sedan", -17.2, -192, 0 },
		{ "Suv", -70, -133, 90 },
		{ "Hatchback", 74, -117, -90 },
		{ "Sedan", 96, -207, -90 },
	}
do
	placeVehicle(parked, p[1], at(p[2], 0.1, p[3], 0, p[4], 0), paints[(index - 1) % #paints + 1])
end

-- the night bus that some travelers have to catch
placeVehicle(parked, "Bus", at(-128, 0.1, -132, 0, 90, 0), nil)

-- patrol cars in the guard yard
local yard = B.group("Yard", geometry)
B.part(yard, at(51, -0.2, -40), 46, 0.7, 12, B.C.asphaltNew, "Asphalt", { shadow = false })

-- ── Markers (contract described in docs/MAP.md) ─────────────────────────────
local stations = Instance.new("Folder")
stations.Name = "Stations"
stations.Parent = map

local function station(id, kind)
	local f = Instance.new("Folder")
	f.Name = id
	f:SetAttribute("Kind", kind)
	f.Parent = stations
	return f
end

local function path(f, prefix, points)
	for index, p in points do
		B.marker(f, prefix .. index, p[1], p[2], p[3], p[4])
	end
end

for _, booth in { { "BoothA", -62, -55, -52.85 }, { "BoothB", -40, -47, -49.15 } } do
	local id, x, side, lane = booth[1], booth[2], booth[3], booth[4]
	local f = station(id, "Pedestrian")
	local operator = B.marker(f, "Operator", x, 0.4, 7, 180)
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Open booth"
	prompt.ObjectText = "Document control " .. string.sub(id, -1)
	prompt.HoldDuration = 0.3
	prompt.MaxActivationDistance = 9
	prompt.RequiresLineOfSight = false
	prompt.Parent = operator
	-- eye height, slightly down: the traveler's face fills the window
	local camera = B.marker(f, "Camera", x, 6.1, 7.6, 180)
	camera.CFrame = at(x, 6.1, 7.6, 0, 180, 0) * at(0, 0, 0, -4)
	B.marker(f, "Window", x, 0.4, 15.4, 0)
	B.marker(f, "Spawn", -51, 0.4, 84, 0)
	path(f, "Enter", { { lane, 0.4, 64 }, { lane, 0.4, 50 } })
	path(
		f,
		"Queue",
		{ { x, 0.4, 21 }, { x, 0.4, 25.5 }, { x, 0.4, 30 }, { x, 0.4, 34.5 }, { x, 0.4, 39 }, { x, 0.4, 43.5 } }
	)
	path(f, "Approve", {
		{ side, 0.4, 16.5 },
		{ lane, 0.4, 14 },
		{ lane, 0.4, 0 },
		{ -51, 0.4, -24 },
		{ -31, 0.4, -30 },
		{ -26, 0.4, -40 },
		{ -26, 0.4, -98 },
	})
	path(f, "Reject", { { side, 0.4, 17 }, { side, 0.4, 48 }, { -51, 0.4, 58 }, { -51, 0.4, 74 }, { -40, 0.4, 112 } })
	path(f, "Arrest", { { side, 0.4, 16.5 }, { lane, 0.4, 14 }, { lane, 0.4, -10 }, { -62, 0.4, -10 } })
end

do
	local f = station("VehicleA", "Vehicle")
	local operator = B.marker(f, "Operator", -0.4, 1.1, 13, -90)
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Open lane"
	prompt.ObjectText = "Vehicle control"
	prompt.HoldDuration = 0.3
	prompt.MaxActivationDistance = 9
	prompt.RequiresLineOfSight = false
	prompt.Parent = operator
	local camera = B.marker(f, "Camera", 0, 6.8, 13, -90)
	camera.CFrame = at(-0.2, 6.9, 13.4, 0, -90, 0) * at(0, 0, 0, -9)
	B.marker(f, "Window", 12.2, 0.12, 15.5, 0)
	B.marker(f, "Spawn", 12.2, 0.12, 246, 0)
	path(f, "Enter", { { 12.2, 0.12, 240, 0 } })
	path(f, "Queue", { { 12.2, 0.12, 76, 0 }, { 12.2, 0.12, 110, 0 }, { 12.2, 0.12, 144, 0 }, { 12.2, 0.12, 178, 0 } })
	path(f, "Approve", { { 12.2, 0.12, -24, 0 }, { 8, 0.12, -52, 0 }, { 8, 0.12, -150, 0 }, { 8, 0.12, -222, 0 } })
	-- back out, turn around in front of the island, leave on the other side
	path(f, "Reject", {
		{ 13.4, 0.12, 50, 0 },
		{ 10, 0.12, 43, 38 },
		{ 0, 0.12, 40, 90 },
		{ -10, 0.12, 46, 148 },
		{ -12.2, 0.12, 60, 180 },
		{ -12.2, 0.12, 246, 180 },
	})
	path(f, "Arrest", { { 12.2, 0.12, -24, 0 }, { 8, 0.12, -44, 0 } })
end

local points = Instance.new("Folder")
points.Name = "Points"
points.Parent = map
path(points, "GuardSpawn", { { 40, 0.4, -24, 0 }, { 46, 0.4, -24, 0 }, { 58, 0.4, -22, 0 }, { 62, 0.4, -14, 0 } })
path(
	points,
	"TravelerSpawn",
	{ { -36, 0.4, 164, 0 }, { -34, 0.4, 172, 0 }, { -35, 0.4, 184, 0 }, { -36, 0.4, 196, 0 } }
)
path(points, "Cell", { { 36, 0.5, 13, 0 }, { 50, 0.5, 13, 0 }, { 64, 0.5, 13, 0 } })
path(points, "RunnerPath", {
	{ -46, 0.1, 139, 0 },
	{ -14, 0.1, 139, 0 },
	{ -12, 0.1, 40, 0 },
	{ -12, 0.1, -24, 0 },
	{ -7, 0.1, -110, 0 },
	{ -60, 0.1, -125, 0 },
	{ -150, 0.1, -125, 0 },
})
path(
	points,
	"RaiderSpawn",
	{ { -8, 0.1, 246, 0 }, { 4, 0.1, 252, 0 }, { 16, 0.1, 246, 0 }, { -16, 0.1, 252, 0 }, { 0, 0.1, 240, 0 } }
)
path(
	points,
	"RaiderGoal",
	{ { 14, 0.1, 118, 0 }, { -14, 0.1, 104, 0 }, { 18, 0.1, 128, 0 }, { -16, 0.1, 128, 0 }, { 2, 0.1, 122, 0 } }
)
for id, p in
	{
		bakery = { -27, -89 },
		clinic = { 27, -90 },
		workshop = { -27, -155 },
		safehouse = { -74, -66 },
		warehouse = { -126, -224 },
		powerstation = { 139, -238 },
		townhall = { 0, -284 },
		square = { 0, -248 },
		home = { 118, -117 },
		terminal = { -128, -139 },
	}
do
	B.marker(points, "Destination_" .. id, p[1], if id == "townhall" then 0.4 else 0.4, p[2], 0)
end

local zones = Instance.new("Folder")
zones.Name = "Zones"
zones.Parent = map
B.part(
	zones,
	at(0, 30, -188),
	440,
	80,
	334,
	B.rgb(0, 255, 0),
	"SmoothPlastic",
	{ name = "City", alpha = 1, solid = false, shadow = false }
)

-- invisible limits
local limits = Instance.new("Folder")
limits.Name = "Limits"
limits.Parent = map
for _, l in { { 0, 300, 480, 2 }, { -216, 150, 2, 300 }, { 216, 150, 2, 300 } } do
	B.part(
		limits,
		at(l[1], 30, l[2]),
		l[3],
		90,
		l[4],
		B.rgb(0, 0, 0),
		"SmoothPlastic",
		{ name = "Limit", alpha = 1, solid = true, shadow = false }
	)
end
-- nobody climbs over the wall or the roofs
B.part(
	limits,
	at(-144, 60, 0),
	142,
	70,
	2,
	B.rgb(0, 0, 0),
	"SmoothPlastic",
	{ name = "Limit", alpha = 1, solid = true, shadow = false }
)
B.part(
	limits,
	at(144, 60, 0),
	142,
	70,
	2,
	B.rgb(0, 0, 0),
	"SmoothPlastic",
	{ name = "Limit", alpha = 1, solid = true, shadow = false }
)

fs.writeFile("assets/Map.rbxm", roblox.serializeModel({ map }))
print("map", B.count)
