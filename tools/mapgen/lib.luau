--!nocheck
-- Tiny modelling kit on top of Lune's Roblox library. Everything is made of
-- plain parts and built-in materials, so the map needs no uploaded assets.

local roblox = require("@lune/roblox")

local Instance, Vector3, CFrame, Color3 = roblox.Instance, roblox.Vector3, roblox.CFrame, roblox.Color3
local UDim2, UDim, Enum = roblox.UDim2, roblox.UDim, roblox.Enum

local B = { count = 0 }

function B.rgb(r, g, b)
	return Color3.fromRGB(r, g, b)
end

-- A toy-like town in morning light: warm, clean, soft. The people wear strong
-- colors, so walls and floors stay light and quiet behind them.
B.C = {
	asphalt = B.rgb(98, 106, 122),
	asphaltNew = B.rgb(86, 94, 110),
	concrete = B.rgb(226, 214, 194),
	concreteDark = B.rgb(178, 166, 152),
	concreteLight = B.rgb(248, 240, 226),
	curb = B.rgb(232, 226, 214),
	paving = B.rgb(222, 210, 190),
	steel = B.rgb(176, 188, 198),
	steelDark = B.rgb(66, 82, 104),
	black = B.rgb(40, 46, 58),
	white = B.rgb(250, 248, 242),
	paintWhite = B.rgb(246, 246, 240),
	amber = B.rgb(250, 184, 62),
	red = B.rgb(226, 86, 74),
	navy = B.rgb(40, 78, 124),
	teal = B.rgb(78, 172, 164),
	coral = B.rgb(240, 132, 104),
	tealDark = B.rgb(24, 122, 122),
	coralDark = B.rgb(206, 82, 62),
	glass = B.rgb(168, 218, 232),
	glassDark = B.rgb(92, 134, 160),
	wood = B.rgb(204, 148, 98),
	grass = B.rgb(136, 190, 100),
	leaf = B.rgb(110, 178, 88),
	leafDark = B.rgb(78, 150, 92),
	bark = B.rgb(146, 108, 80),
	warm = B.rgb(255, 214, 160),
	cool = B.rgb(255, 248, 236),
	floor = B.rgb(236, 230, 218),
	plaster = B.rgb(250, 240, 222),
}

-- Materials with a photographic grain look dirty next to block people, so big
-- surfaces are plain. Brick, wood, tiles and cobbles keep their pattern.
local PLAIN = {
	Concrete = true,
	Plaster = true,
	Metal = true,
	CorrodedMetal = true,
	Asphalt = true,
	Limestone = true,
	Ground = true,
	Grass = true,
	Fabric = true,
	Rock = true,
	Rubber = true,
	Leather = true,
	Pebble = true,
	ClayRoofTiles = true,
	Wood = true,
}

-- xyz, optional rotation in degrees
function B.at(x, y, z, rx, ry, rz)
	local cf = CFrame.new(x, y, z)
	if rx or ry or rz then
		cf = cf * CFrame.Angles(math.rad(rx or 0), math.rad(ry or 0), math.rad(rz or 0))
	end
	return cf
end

function B.group(name, parent, class)
	local model = Instance.new(class or "Model")
	model.Name = name
	if parent then
		model.Parent = parent
	end
	return model
end

-- opts: name, class ("WedgePart" …), shape, alpha, solid, shadow, reflect, tags
function B.part(parent, cf, sx, sy, sz, color, material, opts)
	opts = opts or {}
	local part = Instance.new(opts.class or "Part")
	part.Name = opts.name or "Part"
	part.Anchored = true
	part.Size = Vector3.new(sx, sy, sz)
	part.CFrame = cf
	part.Color = color
	material = material or "Concrete"
	part.Material = Enum.Material[if PLAIN[material] then "SmoothPlastic" else material]
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	if opts.shape then
		part.Shape = Enum.PartType[opts.shape]
	end
	if opts.alpha then
		part.Transparency = opts.alpha
	end
	if opts.reflect then
		part.Reflectance = opts.reflect
	end
	local volume = sx * sy * sz
	local solid = opts.solid
	if solid == nil then
		solid = volume > 1.5
	end
	part.CanCollide = solid
	if not solid then
		part.CanTouch = false
		part.CanQuery = false
	end
	-- small details do not need a shadow: saves a lot on phones
	part.CastShadow = if opts.shadow ~= nil then opts.shadow else volume > 0.6
	part.Parent = parent
	if opts.tags then
		for _, tag in opts.tags do
			part:AddTag(tag)
		end
	end
	B.count += 1
	return part
end

function B.wedge(parent, cf, sx, sy, sz, color, material, opts)
	opts = opts or {}
	opts.class = "WedgePart"
	return B.part(parent, cf, sx, sy, sz, color, material, opts)
end

-- Upright cylinder (Roblox cylinders lie along X).
function B.pole(parent, x, y, z, height, diameter, color, material, opts)
	opts = opts or {}
	opts.shape = "Cylinder"
	return B.part(
		parent,
		CFrame.new(x, y + height / 2, z) * CFrame.Angles(0, 0, math.rad(90)),
		height,
		diameter,
		diameter,
		color,
		material or "Metal",
		opts
	)
end

-- Cylinder between two points: pipes, cables, rails.
function B.rod(parent, from, to, diameter, color, material, opts)
	opts = opts or {}
	opts.shape = "Cylinder"
	local delta = to - from
	local length = delta.Magnitude
	local up = if math.abs(delta.Unit.Y) > 0.99 then Vector3.new(1, 0, 0) else Vector3.new(0, 1, 0)
	local cf = CFrame.lookAt(from + delta / 2, to, up) * CFrame.Angles(0, math.rad(90), 0)
	return B.part(parent, cf, length, diameter, diameter, color, material or "Metal", opts)
end

function B.ball(parent, cf, sx, sy, sz, color, material, opts)
	local part = B.part(parent, cf, sx, sy, sz, color, material, opts)
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = part
	return part
end

-- Light source. `night` lights are switched by the client with the clock.
function B.light(part, kind, props, night)
	local light = Instance.new(kind)
	for key, value in props do
		light[key] = value
	end
	light.Shadows = props.Shadows == true
	light.Parent = part
	if night then
		part:AddTag("NightLight")
	end
	return light
end

-- A board with text on its front (-Z) face.
function B.sign(parent, cf, width, height, text, opts)
	opts = opts or {}
	local board = B.part(
		parent,
		cf,
		width,
		height,
		opts.depth or 0.3,
		opts.back or B.C.navy,
		opts.material or "SmoothPlastic",
		{ name = opts.name or "Sign", solid = false, shadow = true, tags = opts.tags }
	)
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Face"
	gui.Face = Enum.NormalId[opts.face or "Front"]
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = opts.ppi or 40
	gui.LightInfluence = if opts.glow then 0 else 1
	gui.Brightness = if opts.glow then (opts.brightness or 1.6) else 1
	gui.MaxDistance = opts.distance or 220
	local label = Instance.new("TextLabel")
	label.Name = opts.label or "Text"
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Text = text
	label.TextColor3 = opts.color or B.C.white
	label.TextScaled = true
	label.FontFace = roblox.Font.fromEnum(Enum.Font[opts.font or "GothamBold"])
	label.RichText = opts.rich == true
	if opts.align then
		label.TextXAlignment = Enum.TextXAlignment[opts.align]
	end
	local pad = Instance.new("UIPadding")
	local inset = UDim.new(opts.pad or 0.08, 0)
	pad.PaddingTop, pad.PaddingBottom = inset, inset
	pad.PaddingLeft, pad.PaddingRight = UDim.new(0.04, 0), UDim.new(0.04, 0)
	pad.Parent = label
	label.Parent = gui
	gui.Parent = board
	return board
end

-- Invisible marker used by the server (see docs/MAP.md).
function B.marker(folder, name, x, y, z, yaw)
	local part = B.part(folder, B.at(x, y, z, 0, yaw or 0, 0), 1, 0.2, 1, B.rgb(255, 0, 255), "SmoothPlastic", {
		name = name,
		alpha = 1,
		solid = false,
		shadow = false,
	})
	return part
end

-- Deterministic noise so a rebuild gives the same map.
local seed = 1234567
function B.rand(low, high)
	seed = (seed * 1103515245 + 12345) % 2147483648
	local value = seed / 2147483648
	if low == nil then
		return value
	end
	return low + (high - low) * value
end

function B.pick(list)
	return list[1 + math.floor(B.rand() * #list) % #list]
end

function B.tint(color, amount)
	local d = (B.rand() - 0.5) * 2 * amount
	return Color3.new(math.clamp(color.R + d, 0, 1), math.clamp(color.G + d, 0, 1), math.clamp(color.B + d, 0, 1))
end

B.roblox = roblox
return B
