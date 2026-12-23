--!nocheck
-- lune run tools/preview/cast <out.rbxm> [seed]
-- A line-up of random people and the three uniforms, to look at the clothes
-- with tools/preview/shot.py. Needs build/Poarta.rbxl.

local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local H = require("../../tests/harness")

H.load("build/Poarta.rbxl")
local server = H.startServer()
local Appearance = server.require(H.get("ReplicatedStorage/Shared/Appearance"))
local Looks = server.require(H.get("ServerScriptService/Server/Logic/Looks"))
local World = server.require(H.get("ReplicatedStorage/Shared/Config/World"))
local Outfits = server.require(H.get("ReplicatedStorage/Shared/Outfits"))
local rng = server.require(H.get("ReplicatedStorage/Shared/Util/Rng")).new(tonumber(process.args[2]) or 7)

local root = roblox.Instance.new("Folder")
local function part(size, position, color)
	local item = roblox.Instance.new("Part")
	item.Anchored = true
	item.Size, item.CFrame, item.Color = size, roblox.CFrame.new(position), color
	item.Parent = root
end
part(roblox.Vector3.new(80, 1, 60), roblox.Vector3.new(0, -3.5, 0), roblox.Color3.fromRGB(150, 158, 166))

-- The simulator's instances cannot be written to a file: copy them.
local function place(model, x, z)
	for _, piece in model:GetDescendants() do
		if piece:IsA("BasePart") then
			local copy = roblox.Instance.new("Part")
			copy.Anchored = true
			copy.Size, copy.Color = piece.Size, piece.Color
			copy.CFrame = roblox.CFrame.new(x, 0, z) * piece.CFrame
			copy.Shape = roblox.Enum.PartType[piece.Shape.Name]
			copy.CastShadow = piece.CastShadow
			if piece:FindFirstChildOfClass("SpecialMesh") then
				roblox.Instance.new("SpecialMesh").Parent = copy
			end
			copy.Parent = root
		end
	end
end

-- one of every cut in front, everything random behind them
local cuts = { "Hoodie", "Tee", "Varsity", "Jersey", "Stripes", "Jacket", "Overalls" }
for index, cut in cuts do
	local look = Looks.appearance(rng)
	look.top = cut
	look.jacket = index
	look.hat = "None"
	look.print = World.Prints[2 + index % (#World.Prints - 1)]
	place(Appearance.figure(look), (index - 4) * 4.6, 0)
end
for index = 1, 7 do
	place(Appearance.figure(Looks.appearance(rng)), (index - 4) * 4.6, 60)
end
local index = 0
for style in Outfits.Uniforms do
	index += 1
	place(Appearance.guardFigure(Looks.appearance(rng), style), (index - 2) * 4.6, 120)
end
fs.writeFile(process.args[1], roblox.serializeModel({ root }))
