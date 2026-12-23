--!strict
-- The only server script. Every system gets `init` (no yielding, wire things
-- up) before any system gets `start` (loops and listeners).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Net = require(ReplicatedStorage:WaitForChild("Shared").Net)

Net.createRemotes()

local systems: { { name: string, module: any } } = {}
for _, child in script.Systems:GetChildren() do
	if child:IsA("ModuleScript") then
		table.insert(systems, { name = child.Name, module = (require :: any)(child) })
	end
end
table.sort(systems, function(a: any, b: any)
	return a.name < b.name
end)

for _, system in systems do
	local init = system.module.init
	if init then
		(init :: any)()
	end
end
for _, system in systems do
	local start = system.module.start
	if start then
		task.spawn(start :: any)
	end
end
