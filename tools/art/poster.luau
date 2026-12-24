--!nocheck
-- lune run tools/art/poster <folder>
-- The people and things on the icon and the store pictures. Everybody is made
-- by the game's own Outfits module, so the pictures show what players get.
-- Writes <scene>.rbxm and <scene>.json (the camera) for tools/preview/shot.py.

local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local H = require("../../tests/harness")

local out = process.args[1]
H.load("build/Poarta.rbxl")
local server = H.startServer()
local Outfits = server.require(H.get("ReplicatedStorage/Shared/Outfits"))
local Looks = server.require(H.get("ServerScriptService/Server/Logic/Looks"))
local Rng = server.require(H.get("ReplicatedStorage/Shared/Util/Rng"))
local World = server.require(H.get("ReplicatedStorage/Shared/Config/World"))
local MAP = fs.readFile("assets/Map.rbxm")

local V, CF, RGB = roblox.Vector3.new, roblox.CFrame.new, roblox.Color3.fromRGB
local function turn(x, y, z)
	return roblox.CFrame.Angles(math.rad(x or 0), math.rad(y or 0), math.rad(z or 0))
end

local root
local function put(at, size, color, shape, options)
	local part = roblox.Instance.new("Part")
	part.Anchored = true
	part.Size, part.CFrame, part.Color = size, at, color
	part.Material = roblox.Enum.Material[options and options.material or "SmoothPlastic"]
	part.Transparency = options and options.transparency or 0
	part.Shape = roblox.Enum.PartType[if shape == "Cylinder" then "Cylinder" else "Block"]
	if shape == "Ball" then
		roblox.Instance.new("SpecialMesh").Parent = part
	end
	part.Parent = root
end

-- ── Things worth hiding ─────────────────────────────────────────────────────

local GOLD, GOLD_LIGHT, INK = RGB(255, 190, 40), RGB(255, 226, 120), RGB(34, 40, 56)
local Things = {}
function Things.gold(at)
	put(at, V(1.15, 0.36, 0.56), GOLD)
	put(at * CF(0, 0.2, 0), V(0.96, 0.14, 0.42), GOLD_LIGHT)
	put(at * CF(0, 0.275, 0), V(0.5, 0.02, 0.16), GOLD)
end
function Things.painting(at)
	put(at, V(1.7, 1.4, 0.12), RGB(176, 112, 48))
	put(at * CF(0, 0, -0.05), V(1.46, 1.16, 0.08), RGB(150, 214, 236))
	put(at * CF(0.4, 0.26, -0.09), V(0.34, 0.34, 0.06), RGB(255, 214, 92), "Ball")
	put(at * CF(-0.3, -0.24, -0.09) * turn(0, 0, 45), V(0.5, 0.5, 0.05), RGB(78, 172, 120))
	put(at * CF(0.28, -0.3, -0.095) * turn(0, 0, 45), V(0.36, 0.36, 0.05), RGB(48, 138, 104))
	put(at * CF(0, -0.45, -0.1), V(1.46, 0.27, 0.07), RGB(62, 140, 190))
end
function Things.egg(at)
	put(at, V(0.72, 0.94, 0.72), RGB(126, 218, 196), "Ball")
	for index, spot in { { 0.1, 0.2 }, { -0.16, 0.02 }, { 0.14, -0.14 }, { -0.06, -0.28 }, { -0.12, 0.3 } } do
		put(at * CF(spot[1], spot[2], -0.3), V(0.14, 0.14, 0.12), RGB(255, 132, 104), "Ball")
	end
end
function Things.rocket(at)
	put(at * turn(0, 0, 90), V(1, 0.4, 0.4), RGB(232, 72, 66), "Cylinder")
	put(at * CF(0, 0.12, 0) * turn(0, 0, 90), V(0.16, 0.42, 0.42), RGB(255, 246, 226), "Cylinder")
	put(at * CF(0, 0.55, 0), V(0.42, 0.5, 0.42), RGB(255, 196, 66), "Ball")
	put(at * CF(0.2, -0.8, 0), V(0.07, 1.2, 0.07), RGB(196, 146, 96))
end
function Things.radio(at)
	put(at, V(1.1, 0.74, 0.36), RGB(196, 74, 66))
	put(at * CF(-0.26, 0, -0.17), V(0.44, 0.44, 0.08), INK, "Ball")
	put(at * CF(0.27, 0.12, -0.17), V(0.36, 0.18, 0.05), RGB(255, 236, 178))
	put(at * CF(0.27, -0.16, -0.17), V(0.14, 0.14, 0.08), GOLD, "Ball")
	put(at * CF(0.44, 0.75, 0.05) * turn(0, 0, -12), V(0.05, 0.9, 0.05), RGB(210, 216, 224))
end
function Things.money(at)
	for index = 0, 2 do
		put(at * CF(0, index * 0.13, 0) * turn(0, index * 7 - 7, 0), V(0.95, 0.11, 0.5), RGB(116, 190, 122))
		put(at * CF(0, index * 0.13, 0) * turn(0, index * 7 - 7, 0), V(0.2, 0.125, 0.52), RGB(250, 246, 226))
	end
end
-- the lens looks along -Z, the handle points down and to the holding hand
function Things.lens(at)
	local k = 0.8
	put(at * turn(0, 90, 0), V(0.16, 1.7 * k, 1.7 * k), RGB(52, 60, 84), "Cylinder")
	put(at * CF(0, 0, -0.03) * turn(0, 90, 0), V(0.18, 1.42 * k, 1.42 * k), RGB(222, 246, 252), "Cylinder")
	-- the eye behind it, much too big
	put(at * CF(0, -0.02, -0.1), V(0.62 * k, 0.8 * k, 0.12), INK, "Ball")
	put(at * CF(0.12 * k, 0.18 * k, -0.16), V(0.22 * k, 0.24 * k, 0.08), RGB(255, 255, 255), "Ball")
	put(at * CF(0, 0.52 * k, -0.08) * turn(0, 0, 14), V(0.84 * k, 0.13, 0.12), INK)
	put(
		at * turn(0, 0, -48) * CF(0, -1.34 * k, 0) * turn(0, 0, 90),
		V(1.1 * k, 0.26, 0.26),
		RGB(214, 112, 74),
		"Cylinder"
	)
end
function Things.stamp(at)
	put(at * turn(0, 0, 90), V(0.7, 0.3, 0.3), RGB(150, 92, 58), "Cylinder")
	put(at * CF(0, 0.42, 0), V(0.52, 0.46, 0.52), RGB(178, 112, 70), "Ball")
	put(at * CF(0, -0.44, 0), V(1, 0.3, 0.7), RGB(214, 62, 56))
end
function Things.sweat(at)
	put(at, V(0.16, 0.26, 0.12), RGB(150, 220, 250), "Ball")
end

-- ── People ──────────────────────────────────────────────────────────────────

local PIVOT = {
	Head = V(0, 1, 0),
	Torso = V(0, -1, 0),
	LeftArm = V(-1.5, 0.75, 0),
	RightArm = V(1.5, 0.75, 0),
	LeftLeg = V(-0.5, -1, 0),
	RightLeg = V(0.5, -1, 0),
}

-- pose = { Head = {x, y, z}, … } in degrees around the joints.
-- hold = { { "gold", "RightArm", CFrame }, … } things that move with a limb.
local function person(who)
	local base = CF(who.x, (who.y or 0) + 3.4, who.z) * turn(who.tilt, who.yaw, who.lean)
	local look = who.look or Looks.appearance(Rng.new(who.rand))
	for key, value in who.set or {} do
		look[key] = value
	end
	local pieces = Outfits.head(look)
	local body = if who.uniform then Outfits.uniform(who.uniform, World.SkinTones[look.skin]) else Outfits.body(look)
	table.move(body, 1, #body, #pieces + 1, pieces)
	local function joint(slot)
		local angles = who.pose and who.pose[slot]
		if not angles then
			return CF(0, 0, 0)
		end
		local pivot = CF(PIVOT[slot].X, PIVOT[slot].Y, PIVOT[slot].Z)
		return pivot * turn(angles[1], angles[2], angles[3]) * pivot:Inverse()
	end
	for _, piece in pieces do
		put(base * joint(piece.slot) * piece.at, piece.size, piece.color, piece.shape)
	end
	for _, item in who.hold or {} do
		Things[item[1]](base * joint(item[2]) * item[3])
	end
end

local NAVY = #World.JacketColors + 1
World.JacketColors[NAVY] = RGB(40, 54, 96) -- the guard's cap

local HERO = {
	skin = 2,
	hair = "Short",
	hairColor = 2,
	beard = "None",
	glasses = false,
	hat = "Beanie",
	jacket = 4,
	pants = 2,
	shoes = 1,
	backpack = true,
	top = "Hoodie",
	print = "None",
	bottom = "Joggers",
	face = "Smirk",
}
local GUARD = {
	skin = 3,
	hair = "Short",
	hairColor = 1,
	beard = "Moustache",
	glasses = false,
	hat = "Cap",
	jacket = NAVY,
	pants = 1,
	shoes = 1,
	backpack = false,
	top = "Tee",
	print = "None",
	bottom = "Pants",
	face = "Tough",
}

-- a bag that is much too full, seen from behind and from the side
local function loot(open)
	local z = 1.15
	return {
		{ "painting", "Torso", CF(-0.35, 1.75, z) * turn(0, 180, 14) },
		{ "rocket", "Torso", CF(0.85, 1.7, z) * turn(0, 0, -20) },
		{ "gold", "Torso", CF(0.1, 1.1, z + 0.2) * turn(10, 24, 8) },
		{ "gold", "Torso", CF(-0.6, 0.95, z + 0.3) * turn(0, -30, -10) },
		{ "egg", "Torso", CF(0.62, 1.05, z + 0.42) },
	}
end

local SCENES = {
	icon = {
		view = {
			from = { 0.35, 5.5, -11 },
			to = { 0.3, 4.62, 0 },
			fov = 33.5,
			w = 1536,
			h = 1536,
			cut = true,
			shadow = 14,
			tone = "poster",
			exposure = 1.02,
			sun = { 0.35, 0.6, -0.85 },
		},
		people = {
			{
				look = HERO,
				x = 0.62,
				y = -0.35,
				z = -0.8,
				yaw = 8,
				lean = 4,
				pose = { Head = { 0, 12, -4 }, RightArm = { 142, 0, 8 }, LeftArm = { 14, 0, -6 } },
				hold = {
					{ "gold", "RightArm", CF(1.5, -1.45, -0.2) * turn(70, 0, 0) },
					{ "painting", "Torso", CF(-1.25, 1.35, 1.2) * turn(0, 0, 20) },
					{ "rocket", "Torso", CF(0.5, 2.5, 1.2) * turn(0, 0, -16) },
				},
			},
			{
				look = GUARD,
				uniform = "Standard",
				x = -1.45,
				z = 0.9,
				y = 0.85,
				yaw = -14,
				lean = -10,
				pose = { Head = { 0, 0, 8 }, LeftArm = { 98, 0, 6 }, RightArm = { 20, 0, 6 } },
				hold = { { "lens", "Head", CF(-0.46, 1.68, -0.95) } },
			},
		},
	},
	-- everybody can see it except the guard
	behind = {
		map = true,
		view = {
			from = { -56.6, 6.6, 25.4 },
			to = { -61.9, 5.3, 11 },
			fov = 41,
			w = 1920,
			h = 1080,
			shadow = 45,
			tone = "poster",
			exposure = 1.3,
			quality = 0.95,
		},
		people = {
			{
				look = HERO,
				x = -59.3,
				z = 15.8,
				yaw = 6,
				pose = { Head = { 0, -26, 0 }, LeftArm = { -38, 0, -14 }, RightArm = { -38, 0, 14 } },
				hold = {
					{ "gold", "LeftArm", CF(-1.5, -1.35, 0.1) },
					{ "money", "RightArm", CF(1.5, -1.3, 0.1) },
					table.unpack(loot()),
				},
			},
			{
				look = GUARD,
				uniform = "Standard",
				x = -63.5,
				z = 9.9,
				y = 0.5,
				yaw = 208,
				tilt = -12,
				pose = { Head = { 0, 6, 8 }, RightArm = { 30, 0, 10 }, LeftArm = { 98, 0, 6 } },
				hold = { { "lens", "Head", CF(-0.46, 1.68, -0.95) } },
			},
		},
	},
	gate = {
		map = true,
		view = {
			from = { -46.5, 3.6, 107 },
			to = { -47.4, 7.4, 80 },
			fov = 50,
			w = 1920,
			h = 1080,
			shadow = 80,
			tone = "poster",
			exposure = 0.98,
			quality = 0.95,
			sun = { 0.45, 0.62, 0.7 },
		},
		people = {
			{
				look = HERO,
				x = -43,
				z = 96,
				yaw = 200,
				lean = 4,
				pose = {
					Head = { 0, 8, 4 },
					RightArm = { 146, 0, 24 },
					LeftArm = { -48, 0, -14 },
					RightLeg = { 50, 0, 0 },
					LeftLeg = { -40, 0, 0 },
				},
				hold = {
					{ "gold", "RightArm", CF(1.5, -1.45, -0.2) * turn(70, 0, 0) },
					{ "painting", "Torso", CF(-1.15, 1.5, 1.15) * turn(0, 0, 18) },
					{ "rocket", "Torso", CF(0.6, 2.4, 1.15) * turn(0, 0, -16) },
					{ "egg", "LeftArm", CF(-1.5, -1.5, 0) },
				},
			},
			{
				look = GUARD,
				uniform = "Standard",
				x = -52,
				z = 91.6,
				yaw = 160,
				lean = -4,
				pose = {
					Head = { 0, -14, 0 },
					LeftArm = { 84, 0, -26 },
					RightArm = { 156, 0, 20 },
					RightLeg = { 26, 0, 0 },
					LeftLeg = { -26, 0, 0 },
				},
				hold = { { "stamp", "RightArm", CF(1.5, -1.55, 0) } },
			},
			{ rand = 41, x = -58, z = 82, yaw = 168, set = { face = "Worried" } },
			{ rand = 90, x = -62.5, z = 88, yaw = 150, set = { face = "Grin" } },
			{ rand = 77, x = -35.5, z = 86, yaw = 205, set = { face = "Grin" } },
		},
		things = {
			{ "gold", CF(-38.6, 3.8, 91.6) * turn(20, 40, 24) },
			{ "gold", CF(-37.4, 0.7, 91) * turn(0, 60, 0) },
			{ "money", CF(-39.6, 6, 91) * turn(30, 20, 30) },
		},
	},
	line = {
		map = true,
		view = {
			from = { -65.8, 7.2, 11.6 },
			to = { -60.2, 4.1, 30 },
			fov = 46,
			w = 1920,
			h = 1080,
			shadow = 50,
			tone = "poster",
			exposure = 1.4,
			quality = 0.95,
		},
		people = {
			{
				look = HERO,
				x = -64.2,
				z = 20.8,
				yaw = 10,
				lean = 2,
				pose = { Head = { 0, 4, -6 }, RightArm = { 74, 0, -12 }, LeftArm = { 74, 0, 12 } },
				hold = {
					{ "gold", "RightArm", CF(1.3, -1.35, 0) * turn(90, 0, 0) },
					{ "gold", "LeftArm", CF(-1.3, -1.35, 0) * turn(90, 0, 0) },
					{ "painting", "Torso", CF(-1.15, 1.5, 1.15) * turn(0, 0, 18) },
					{ "rocket", "Torso", CF(0.6, 2.4, 1.15) * turn(0, 0, -16) },
				},
			},
			{
				rand = 3,
				x = -61.2,
				z = 22.6,
				yaw = 18,
				set = { face = "Grin", top = "Overalls", hat = "None", jacket = 6 },
				pose = { LeftArm = { 160, 0, -18 }, Head = { 0, 0, 8 } },
			},
			{
				rand = 12,
				x = -59.6,
				z = 26,
				yaw = 12,
				set = { face = "Worried", top = "Stripes", backpack = false, jacket = 2 },
				pose = { LeftArm = { 12, 0, -8 }, RightArm = { 12, 0, 8 } },
			},
			{
				rand = 58,
				x = -57.2,
				z = 27.4,
				yaw = 22,
				set = { face = "Tough", top = "Varsity", jacket = 5 },
				pose = { LeftArm = { 16, 0, -20 }, RightArm = { 16, 0, 20 } },
			},
			{
				rand = 65,
				x = -61.2,
				z = 31,
				yaw = 14,
				set = { face = "Grin", top = "Jersey", jacket = 3 },
				pose = { RightArm = { 168, 0, 20 }, LeftArm = { 168, 0, -20 } },
			},
			{ rand = 71, x = -58.4, z = 33, yaw = 20, set = { face = "Smirk", top = "Hoodie", jacket = 1 } },
		},
	},
}

for name, scene in SCENES do
	if scene.map then
		root = roblox.deserializeModel(MAP)[1]
	else
		root = roblox.Instance.new("Folder")
	end
	for _, who in scene.people do
		person(who)
	end
	for _, item in scene.things or {} do
		Things[item[1]](item[2])
	end
	fs.writeFile(`{out}/{name}.rbxm`, roblox.serializeModel({ root }))
	scene.view.name = name
	fs.writeFile(`{out}/{name}.json`, serde.encode("json", { scene.view }))
end
