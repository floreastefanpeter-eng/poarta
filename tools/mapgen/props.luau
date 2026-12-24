--!nocheck
-- Street furniture and nature, reused all over the map.

local B = require("./lib")
local C = B.C
local V3 = B.roblox.Vector3
local at = B.at

local P = {}

-- Gate parts let approved players and NPCs through (collision group "Gate").
function P.gate(part)
	part:AddTag("Gate")
	return part
end

function P.streetLamp(parent, x, z, armX, height)
	height = height or 17
	local m = B.group("StreetLamp", parent)
	B.pole(m, x, 0, z, 0.6, 1.5, C.steelDark, "Metal")
	B.pole(m, x, 0.6, z, height, 0.44, C.steelDark, "Metal", { solid = true })
	B.rod(
		m,
		V3.new(x, height + 0.4, z),
		V3.new(x + armX, height + 1.1, z),
		0.28,
		C.steelDark,
		"Metal",
		{ solid = false }
	)
	B.part(m, at(x + armX, height + 1, z), 2.2, 0.34, 0.9, C.steelDark, "Metal", { solid = false })
	local lens = B.part(
		m,
		at(x + armX, height + 0.8, z),
		1.8,
		0.1,
		0.7,
		C.warm,
		"Neon",
		{ solid = false, shadow = false, name = "Lens" }
	)
	B.light(lens, "SpotLight", {
		Face = B.roblox.Enum.NormalId.Bottom,
		Angle = 130,
		Range = 46,
		Brightness = 2.6,
		Color = C.warm,
	}, true)
	return m
end

function P.floodMast(parent, x, z, yaw, height)
	height = height or 32
	local m = B.group("FloodMast", parent)
	B.part(m, at(x, 0.5, z), 3, 1, 3, C.concrete, "Concrete")
	B.pole(m, x, 1, z, height, 0.8, C.steel, "Metal", { solid = true })
	local head = at(x, height + 1, z, 0, yaw, 0)
	B.part(m, head, 7, 0.4, 0.5, C.steelDark, "Metal", { solid = false })
	for index = -1, 1 do
		local lamp = head * at(index * 2.4, 0.4, -0.5, -38)
		B.part(m, lamp, 1.8, 1.4, 0.7, C.steelDark, "Metal", { solid = false })
		local lens = B.part(
			m,
			lamp * at(0, 0, -0.38),
			1.6,
			1.2,
			0.08,
			C.cool,
			"Neon",
			{ solid = false, shadow = false, name = "Lens" }
		)
		if index == 0 then
			B.light(lens, "SpotLight", {
				Face = B.roblox.Enum.NormalId.Front,
				Angle = 100,
				Range = 60,
				Brightness = 4,
				Color = C.cool,
				Shadows = true,
			}, true)
		end
	end
	for index = 1, 8 do
		B.part(m, at(x + 0.5, 1 + index * 3.4, z), 0.7, 0.1, 0.1, C.steel, "Metal", { solid = false, shadow = false })
	end
	return m
end

function P.jersey(parent, x, z, yaw, striped)
	local m = B.group("Barrier", parent)
	local cf = at(x, 0, z, 0, yaw or 0, 0)
	local tone = B.tint(C.concrete, 0.04)
	B.part(m, cf * at(0, 0.35, 0), 8, 0.7, 2.2, tone, "Concrete")
	B.part(m, cf * at(0, 1.1, 0), 8, 0.9, 1.4, tone, "Concrete")
	B.part(m, cf * at(0, 2.3, 0), 8, 1.7, 0.8, tone, "Concrete")
	if striped then
		for index = -2, 2 do
			B.part(
				m,
				cf * at(index * 1.6, 2.4, 0, 0, 0, 24),
				0.7,
				1.2,
				0.84,
				if index % 2 == 0 then C.red else C.white,
				"Concrete",
				{ solid = false, shadow = false }
			)
		end
	end
	return m
end

function P.cone(parent, x, z)
	local m = B.group("Cone", parent)
	local orange = B.rgb(255, 128, 58)
	B.part(m, at(x, 0.1, z), 1.1, 0.16, 1.1, C.black, "Rubber", { solid = false })
	B.pole(m, x, 0.15, z, 0.6, 0.74, orange, "SmoothPlastic", { solid = false })
	B.pole(m, x, 0.7, z, 0.5, 0.54, C.white, "SmoothPlastic", { solid = false })
	B.pole(m, x, 1.15, z, 0.55, 0.34, orange, "SmoothPlastic", { solid = false })
end

function P.bollard(parent, x, z)
	B.pole(parent, x, 0, z, 2.7, 0.7, C.steelDark, "Metal", { solid = true, name = "Bollard" })
	B.pole(parent, x, 2.1, z, 0.35, 0.74, C.amber, "SmoothPlastic", { solid = false })
end

function P.bench(parent, x, z, yaw)
	local m = B.group("Bench", parent)
	local cf = at(x, 0.3, z, 0, yaw or 0, 0)
	for index = 0, 2 do
		B.part(
			m,
			cf * at(0, 1.45, -0.55 + index * 0.55),
			5.4,
			0.16,
			0.46,
			B.tint(C.wood, 0.04),
			"WoodPlanks",
			{ solid = false }
		)
	end
	for index = 0, 1 do
		B.part(
			m,
			cf * at(0, 2.2 + index * 0.62, 0.95, -10),
			5.4,
			0.48,
			0.14,
			B.tint(C.wood, 0.04),
			"WoodPlanks",
			{ solid = false }
		)
	end
	for _, side in { -2.2, 2.2 } do
		B.part(m, cf * at(side, 0.7, 0), 0.18, 1.4, 1.5, C.black, "Metal", { solid = false })
		B.part(m, cf * at(side, 2.1, 0.98, -10), 0.18, 1.9, 0.16, C.black, "Metal", { solid = false })
	end
	B.part(m, cf * at(0, 0.8, 0), 5.4, 1.5, 1.6, C.black, "Metal", { alpha = 1, solid = true, shadow = false })
end

local PETALS =
	{ B.rgb(255, 112, 104), B.rgb(255, 206, 84), B.rgb(255, 255, 250), B.rgb(178, 132, 230), B.rgb(255, 158, 190) }

-- A handful of flowers in the grass. Never in anybody's way.
function P.flowers(parent, x, z, count, spread, ground)
	local color = B.pick(PETALS)
	for _ = 1, count do
		local fx, fz = x + B.rand(-spread, spread), z + B.rand(-spread, spread)
		local h = B.rand(0.5, 1)
		B.part(
			parent,
			at(fx, ground + h / 2, fz),
			0.12,
			h,
			0.12,
			C.leafDark,
			"Grass",
			{ solid = false, shadow = false }
		)
		B.ball(parent, at(fx, ground + h, fz), 0.6, 0.4, 0.6, color, "SmoothPlastic", { solid = false, shadow = false })
	end
end

function P.planter(parent, x, z, w, d, ground)
	local m = B.group("Planter", parent)
	B.part(m, at(x, ground + 0.7, z), w, 1.4, d, C.white, "Concrete", { solid = true })
	B.part(m, at(x, ground + 1.1, z), w + 0.1, 0.3, d + 0.1, C.teal, "Concrete", { solid = false, shadow = false })
	local n = math.max(2, math.floor(math.max(w, d) / 1.7))
	for index = 0, n - 1 do
		local t = (index + 0.5) / n - 0.5
		local px, pz = x + (if w > d then t * w else 0), z + (if w > d then 0 else t * d)
		B.ball(m, at(px, ground + 1.9, pz), 1.9, 1.6, 1.9, B.tint(C.leaf, 0.05), "Grass", { solid = false })
		B.ball(
			m,
			at(px + B.rand(-0.5, 0.5), ground + 2.7, pz + B.rand(-0.5, 0.5)),
			0.6,
			0.5,
			0.6,
			B.pick(PETALS),
			"SmoothPlastic",
			{ solid = false, shadow = false }
		)
	end
end

-- The city's own flag: a yellow sun-diamond on two stripes.
function P.flag(parent, x, z, height, ground, color)
	local m = B.group("Flag", parent)
	B.pole(m, x, ground, z, height, 0.34, C.white, "Metal", { solid = true })
	B.ball(m, at(x, ground + height + 0.2, z), 0.8, 0.8, 0.8, C.amber, "Metal", { solid = false })
	B.part(m, at(x + 3, ground + height - 1.2, z), 5.8, 1.9, 0.14, color, "Fabric", { solid = false })
	B.part(m, at(x + 3, ground + height - 3.1, z), 5.8, 1.9, 0.14, C.white, "Fabric", { solid = false })
	B.part(
		m,
		at(x + 3, ground + height - 2.15, z, 0, 0, 45),
		1.5,
		1.5,
		0.2,
		C.amber,
		"Fabric",
		{ solid = false, shadow = false }
	)
end

-- A string of little flags between two points.
function P.bunting(parent, from, to, count, sag)
	local colors = { C.coral, C.amber, C.teal, C.white }
	local previous = from
	for index = 1, count do
		local t = index / count
		local point = from + (to - from) * t - V3.new(0, sag * 4 * t * (1 - t), 0)
		B.rod(parent, previous, point, 0.07, C.white, "Fabric", { solid = false, shadow = false })
		local middle = (previous + point) / 2
		local across = if math.abs(to.X - from.X) > math.abs(to.Z - from.Z) then 0 else 90
		B.part(
			parent,
			at(middle.X, middle.Y - 0.35, middle.Z, 0, across, 45),
			0.85,
			0.85,
			0.06,
			colors[(index - 1) % #colors + 1],
			"Fabric",
			{ solid = false, shadow = false }
		)
		previous = point
	end
end

function P.bin(parent, x, z)
	local m = B.group("Bin", parent)
	B.pole(m, x, 0.3, z, 2.6, 1.5, B.rgb(84, 160, 128), "Metal", { solid = true })
	B.pole(m, x, 2.9, z, 0.26, 1.7, C.black, "Metal", { solid = false })
end

function P.crate(parent, x, y, z, size, yaw)
	local m = B.group("Crate", parent)
	local cf = at(x, y + size / 2, z, 0, yaw or 0, 0)
	local wood = B.tint(B.rgb(222, 168, 108), 0.05)
	B.part(m, cf, size - 0.2, size - 0.2, size - 0.2, wood, "WoodPlanks", { solid = true })
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			B.part(
				m,
				cf * at(sx * (size / 2 - 0.12), 0, sz * (size / 2 - 0.12)),
				0.3,
				size,
				0.3,
				wood,
				"Wood",
				{ solid = false }
			)
		end
		for _, sy in { -1, 1 } do
			B.part(
				m,
				cf * at(0, sy * (size / 2 - 0.12), sx * (size / 2 - 0.1)),
				size,
				0.3,
				0.26,
				wood,
				"Wood",
				{ solid = false }
			)
			B.part(
				m,
				cf * at(sx * (size / 2 - 0.1), sy * (size / 2 - 0.12), 0),
				0.26,
				0.3,
				size,
				wood,
				"Wood",
				{ solid = false }
			)
		end
	end
end

function P.barrel(parent, x, y, z, color)
	B.pole(parent, x, y, z, 3.1, 2, color, "Metal", { solid = true, name = "Barrel" })
	for _, h in { 0.1, 1.1, 2.05, 2.95 } do
		B.pole(parent, x, y + h, z, 0.14, 2.12, color, "Metal", { solid = false, shadow = false, name = "Barrel" })
	end
end

function P.container(parent, x, y, z, yaw, color, label)
	local m = B.group("Container", parent)
	local cf = at(x, y, z, 0, yaw or 0, 0)
	local W, H, L = 8.4, 8.8, 24
	B.part(m, cf * at(0, H / 2, 0), W - 0.3, H - 0.3, L - 0.3, color, "Metal", { solid = true })
	for index = 0, 14 do
		for _, side in { -1, 1 } do
			B.part(
				m,
				cf * at(side * (W / 2 - 0.12), H / 2, -L / 2 + 1 + index * (L - 2) / 14),
				0.18,
				H - 1,
				0.8,
				color,
				"Metal",
				{ solid = false, shadow = false }
			)
		end
	end
	local frame = B.rgb(60, 62, 64)
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			B.part(
				m,
				cf * at(sx * (W / 2 - 0.15), H / 2, sz * (L / 2 - 0.15)),
				0.4,
				H,
				0.4,
				frame,
				"Metal",
				{ solid = false }
			)
		end
		for _, sy in { 0.2, H - 0.2 } do
			B.part(m, cf * at(sx * (W / 2 - 0.15), sy, 0), 0.4, 0.4, L, frame, "Metal", { solid = false })
			B.part(m, cf * at(0, sy, sx * (L / 2 - 0.15)), W, 0.4, 0.4, frame, "Metal", { solid = false })
		end
	end
	for _, dx in { -2.6, -1, 1, 2.6 } do
		B.part(
			m,
			cf * at(dx, H / 2, -L / 2 - 0.06),
			0.16,
			H - 1,
			0.16,
			C.steel,
			"Metal",
			{ solid = false, shadow = false }
		)
	end
	if label then
		B.sign(
			m,
			cf * at(-W / 2 - 0.06, H * 0.62, 0, 0, 90, 0),
			10,
			2.2,
			label,
			{ back = color, depth = 0.05, material = "Metal", ppi = 20 }
		)
	end
	return m
end

-- Trees: a few overlapping, slightly rotated ellipsoids read as foliage.
function P.tree(parent, x, z, scale, y)
	scale = scale or 1
	y = y or 0
	local m = B.group("Tree", parent)
	local h = 7 * scale
	local lean = B.rand(-0.5, 0.5)
	B.rod(
		m,
		V3.new(x, y - 0.3, z),
		V3.new(x + lean, y + h, z + lean * 0.6),
		1 * scale,
		B.tint(C.bark, 0.03),
		"Wood",
		{ solid = true }
	)
	B.rod(
		m,
		V3.new(x + lean * 0.6, y + h * 0.62, z),
		V3.new(x + 2 * scale, y + h * 1.12, z + 0.8 * scale),
		0.44 * scale,
		C.bark,
		"Wood",
		{ solid = false }
	)
	B.rod(
		m,
		V3.new(x + lean * 0.6, y + h * 0.68, z),
		V3.new(x - 1.8 * scale, y + h * 1.16, z - 1 * scale),
		0.4 * scale,
		C.bark,
		"Wood",
		{ solid = false }
	)
	local base = if B.rand() < 0.5 then C.leaf else C.leafDark
	for index = 1, 12 do
		local angle = index * 2.4 + B.rand(-0.4, 0.4)
		local radius = if index == 7 then 0 else B.rand(1.2, 3.2) * scale
		local size = (if index <= 5 then B.rand(3.8, 5) else B.rand(2, 3.6)) * scale
		B.ball(
			m,
			at(
				x + lean + math.cos(angle) * radius,
				y + h + B.rand(0, 3.8) * scale + (if index == 7 then 2.4 * scale else 0),
				z + math.sin(angle) * radius,
				B.rand(0, 40),
				B.rand(0, 180),
				B.rand(0, 30)
			),
			size,
			size * 0.72,
			size * 0.9,
			B.tint(base, 0.07),
			"Grass",
			{ solid = false, shadow = true }
		)
	end
end

function P.pine(parent, x, z, scale, y)
	scale = scale or 1
	y = y or 0
	local m = B.group("Pine", parent)
	local h = 16 * scale
	B.pole(m, x, y - 0.3, z, h * 0.9, 0.9 * scale, B.tint(C.bark, 0.03), "Wood", { solid = true })
	local tone = B.tint(B.rgb(92, 164, 104), 0.03)
	for index = 0, 5 do
		local t = index / 5
		local size = (7.4 - 5.8 * t) * scale
		B.ball(
			m,
			at(x + B.rand(-0.2, 0.2), y + h * (0.24 + 0.74 * t), z + B.rand(-0.2, 0.2), B.rand(-5, 5), index * 50, 0),
			size,
			3.6 * scale,
			size,
			B.tint(tone, 0.025),
			"Grass",
			{ solid = false, shadow = true }
		)
	end
end

function P.bush(parent, x, z, scale)
	for _ = 1, 3 do
		local s = B.rand(1.8, 2.9) * scale
		B.ball(
			parent,
			at(x + B.rand(-1, 1) * scale, s * 0.3, z + B.rand(-1, 1) * scale, 0, B.rand(0, 180), 0),
			s * 1.2,
			s,
			s * 1.1,
			B.tint(C.leafDark, 0.05),
			"Grass",
			{ solid = false, shadow = true, name = "Bush" }
		)
	end
end

function P.utilityPoles(parent, points, height)
	height = height or 24
	for index, p in points do
		B.pole(parent, p[1], 0, p[2], height, 0.8, B.tint(C.bark, 0.03), "Wood", { solid = true, name = "UtilityPole" })
		B.part(parent, at(p[1], height - 1.4, p[2]), 6, 0.4, 0.4, C.bark, "Wood", { solid = false })
		for _, dx in { -2.6, 0, 2.6 } do
			B.pole(
				parent,
				p[1] + dx,
				height - 1.2,
				p[2],
				0.6,
				0.26,
				C.concreteLight,
				"SmoothPlastic",
				{ solid = false, shadow = false }
			)
			local nextPoint = points[index + 1]
			if nextPoint then
				-- a cable sags: two straight pieces are enough from the ground
				local a = V3.new(p[1] + dx, height - 0.6, p[2])
				local b = V3.new(nextPoint[1] + dx, height - 0.6, nextPoint[2])
				local mid = (a + b) / 2 - V3.new(0, 2.2, 0)
				B.rod(parent, a, mid, 0.1, C.black, "Metal", { solid = false, shadow = false })
				B.rod(parent, mid, b, 0.1, C.black, "Metal", { solid = false, shadow = false })
			end
		end
	end
end

function P.chainFence(parent, x1, z1, x2, z2, height)
	height = height or 9
	local a, b = V3.new(x1, 0, z1), V3.new(x2, 0, z2)
	local delta = b - a
	local n = math.max(1, math.floor(delta.Magnitude / 10 + 0.5))
	for index = 0, n do
		local p = a + delta * (index / n)
		B.pole(parent, p.X, 0, p.Z, height, 0.32, C.steel, "Metal", { solid = false, name = "FencePost" })
		B.rod(
			parent,
			V3.new(p.X, height, p.Z),
			V3.new(p.X, height + 1.2, p.Z + 1),
			0.16,
			C.steel,
			"Metal",
			{ solid = false, shadow = false }
		)
	end
	local cf = B.roblox.CFrame.lookAt(a + delta / 2 + V3.new(0, height / 2, 0), b + V3.new(0, height / 2, 0))
	B.part(
		parent,
		cf,
		0.1,
		height,
		delta.Magnitude,
		B.rgb(140, 144, 148),
		"DiamondPlate",
		{ alpha = 0.72, solid = true, shadow = false, name = "FenceMesh" }
	)
	B.rod(parent, a + V3.new(0, height, 0), b + V3.new(0, height, 0), 0.2, C.steel, "Metal", { solid = false })
	for index = 0, 2 do
		local off = V3.new(0, height + 0.3 + index * 0.4, 0.3 + index * 0.33)
		B.rod(parent, a + off, b + off, 0.07, C.steelDark, "Metal", { solid = false, shadow = false })
	end
end

function P.roadSign(parent, x, z, yaw, text, back, color, width, height)
	local m = B.group("RoadSign", parent)
	width, height = width or 4, height or 2.4
	B.pole(m, x, 0, z, 9, 0.3, C.steel, "Metal", { solid = false })
	B.sign(
		m,
		at(x, 9 - height / 2, z, 0, yaw, 0) * at(0, 0, -0.25),
		width,
		height,
		text,
		{ back = back or C.navy, color = color or C.white, depth = 0.14 }
	)
	return m
end

function P.camera(parent, x, y, z, yaw)
	local cf = at(x, y, z, 0, yaw, 0) * at(0, 0, 0, -18)
	B.part(parent, cf, 0.6, 0.6, 1.5, C.white, "SmoothPlastic", { solid = false })
	B.part(parent, cf * at(0, 0, -0.8), 0.44, 0.44, 0.12, C.black, "Glass", { solid = false, shadow = false })
	B.part(parent, cf * at(0, 0.5, 0.4), 0.2, 0.9, 0.2, C.steel, "Metal", { solid = false, shadow = false })
end

return P
