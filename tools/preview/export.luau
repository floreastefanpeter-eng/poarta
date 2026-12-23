--!nocheck
-- lune run tools/preview/export <model.rbxm> <out.json>
-- Flattens a model file so tools/preview/shot.py can draw it without Studio.

local fs = require("@lune/fs")
local net = require("@lune/serde")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local input, output = process.args[1], process.args[2]
local parts, lights = {}, {}

local function round(n)
	return math.floor(n * 1000 + 0.5) / 1000
end

for _, top in roblox.deserializeModel(fs.readFile(input)) do
	for _, item in top:GetDescendants() do
		if item:IsA("BasePart") and item.Transparency < 0.98 then
			local x, y, z, a, b, c, d, e, f, g, h, i = item.CFrame:GetComponents()
			local shape = "Block"
			if item.ClassName == "WedgePart" then
				shape = "Wedge"
			elseif item.ClassName == "Part" and item.Shape.Name == "Cylinder" then
				shape = "Cylinder"
			elseif item.ClassName == "Part" and item.Shape.Name == "Ball" then
				shape = "Ball"
			end
			if item:FindFirstChildOfClass("SpecialMesh") then
				shape = "Ball"
			end
			local entry = {
				s = shape,
				p = { round(x), round(y), round(z) },
				r = { a, b, c, d, e, f, g, h, i },
				z = { round(item.Size.X), round(item.Size.Y), round(item.Size.Z) },
				c = { item.Color.R, item.Color.G, item.Color.B },
				m = item.Material.Name,
				t = round(item.Transparency),
				k = item.CastShadow,
			}
			local gui = item:FindFirstChildOfClass("SurfaceGui")
			local label = gui and gui:FindFirstChildOfClass("TextLabel")
			if label then
				entry.text = label.Text
				entry.tc = { label.TextColor3.R, label.TextColor3.G, label.TextColor3.B }
				entry.face = gui.Face.Name
				entry.glow = gui.LightInfluence == 0
			end
			table.insert(parts, entry)
			for _, child in item:GetChildren() do
				if child:IsA("Light") then
					table.insert(lights, {
						kind = child.ClassName,
						p = { x, y, z },
						range = child.Range,
						brightness = child.Brightness,
						c = { child.Color.R, child.Color.G, child.Color.B },
						night = item:HasTag("NightLight"),
					})
				end
			end
		end
	end
end

fs.writeFile(output, net.encode("json", { parts = parts, lights = lights }))
print(#parts .. " parts, " .. #lights .. " lights")
