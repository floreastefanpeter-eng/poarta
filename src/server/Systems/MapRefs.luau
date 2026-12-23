--!strict
-- The contract between the map and the code. An artist may replace any
-- geometry as long as the folders "Stations", "Points" and "Zones" keep their
-- markers. See docs/MAP.md.

local Types = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared").Types)

export type Station = {
	id: string,
	kind: Types.StationKind,
	folder: Folder,
	operator: CFrame,
	window: CFrame,
	spawn: CFrame,
	enter: { CFrame }, -- on the way from the spawn to the line
	queue: { CFrame },
	approve: { CFrame },
	reject: { CFrame },
	arrest: { CFrame },
}

local MapRefs = {}

local map = workspace:WaitForChild("Map")

local function marker(folder: Instance, name: string): CFrame
	local part = folder:FindFirstChild(name)
	assert(part and part:IsA("BasePart"), `Map marker missing: {folder:GetFullName()}.{name}`)
	return part.CFrame
end

local function numbered(folder: Instance, prefix: string): { CFrame }
	local list = {}
	local index = 1
	while true do
		local part = folder:FindFirstChild(prefix .. index)
		if not part or not part:IsA("BasePart") then
			break
		end
		table.insert(list, part.CFrame)
		index += 1
	end
	assert(#list > 0, `Map markers missing: {folder:GetFullName()}.{prefix}1`)
	return list
end

local points = map:WaitForChild("Points")
local zones = map:WaitForChild("Zones")

MapRefs.Map = map

function MapRefs.stations(): { Station }
	local list: { Station } = {}
	for _, folder in map:WaitForChild("Stations"):GetChildren() do
		table.insert(list, {
			id = folder.Name,
			kind = folder:GetAttribute("Kind") :: any,
			folder = folder :: Folder,
			operator = marker(folder, "Operator"),
			window = marker(folder, "Window"),
			spawn = marker(folder, "Spawn"),
			enter = numbered(folder, "Enter"),
			queue = numbered(folder, "Queue"),
			approve = numbered(folder, "Approve"),
			reject = numbered(folder, "Reject"),
			arrest = numbered(folder, "Arrest"),
		})
	end
	table.sort(list, function(a: Station, b: Station)
		return a.id < b.id
	end)
	return list
end

function MapRefs.points(prefix: string): { CFrame }
	return numbered(points, prefix)
end

function MapRefs.destination(id: string): CFrame
	return marker(points, "Destination_" .. id)
end

function MapRefs.inZone(zoneName: string, position: Vector3): boolean
	for _, zone in zones:GetChildren() do
		if zone.Name == zoneName and zone:IsA("BasePart") then
			local offset = zone.CFrame:PointToObjectSpace(position)
			local half = zone.Size / 2
			if math.abs(offset.X) <= half.X and math.abs(offset.Y) <= half.Y and math.abs(offset.Z) <= half.Z then
				return true
			end
		end
	end
	return false
end

return MapRefs
