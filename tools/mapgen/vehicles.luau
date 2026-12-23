--!nocheck
-- Five road vehicles. Origin = ground under the middle, front = -Z.
-- Parts tagged "Paint" take the color of the car, "PlateText" the plate.

local B = require("./lib")
local C = B.C
local V3 = B.roblox.Vector3
local at = B.at

local TRIM = B.rgb(30, 31, 33)
local RUBBER = B.rgb(26, 26, 27)
local INTERIOR = B.rgb(52, 50, 48)
local PAINT = B.rgb(150, 152, 156)

local function finish(model, driverX, driverY, driverZ)
	local seat = B.part(model, at(driverX, driverY, driverZ), 0.4, 0.4, 0.4, C.black, "SmoothPlastic", {
		name = "DriverSeat",
		alpha = 1,
		solid = false,
		shadow = false,
	})
	local root = B.part(model, at(0, 0, 0), 0.4, 0.4, 0.4, C.black, "SmoothPlastic", {
		name = "Root",
		alpha = 1,
		solid = false,
		shadow = false,
	})
	model.PrimaryPart = root
	return seat
end

local function paint(model, cf, x, y, z, opts)
	opts = opts or {}
	opts.tags = { "Paint" }
	opts.reflect = 0.06
	return B.part(model, cf, x, y, z, PAINT, "SmoothPlastic", opts)
end

local function wheel(model, x, z, radius, width)
	local side = if x < 0 then -1 else 1
	local y = radius
	local function disc(offset, r, w, color, material)
		B.part(model, at(x + side * offset, y, z), w, r * 2, r * 2, color, material, {
			shape = "Cylinder",
			solid = false,
			shadow = r > 0.8,
			name = "Wheel",
		})
	end
	disc(0, radius, width, RUBBER, "Rubber")
	disc(width * 0.42, radius * 0.68, width * 0.25, B.rgb(134, 137, 142), "Metal")
	disc(width * 0.5, radius * 0.5, width * 0.18, B.rgb(70, 72, 76), "Metal")
	for index = 0, 4 do
		local spoke = at(x + side * width * 0.56, y, z) * B.roblox.CFrame.Angles(math.rad(index * 72), 0, 0)
		B.part(
			model,
			spoke * at(0, radius * 0.33, 0),
			width * 0.12,
			radius * 0.62,
			radius * 0.17,
			B.rgb(168, 171, 176),
			"Metal",
			{
				solid = false,
				shadow = false,
			}
		)
	end
	disc(width * 0.6, radius * 0.14, width * 0.14, B.rgb(48, 50, 54), "Metal")
end

local function plate(model, z, y, back)
	local board = B.sign(model, at(0, y, z, 0, if back then 180 else 0, 0), 1.7, 0.46, "AB 123 C", {
		depth = 0.06,
		back = B.rgb(226, 226, 220),
		color = B.rgb(26, 32, 46),
		label = "PlateText",
		ppi = 80,
		font = "RobotoMono",
		pad = 0.04,
		name = "Plate",
		distance = 90,
	})
	return board
end

local function lamps(model, halfWidth, y, front, rear, tall)
	for _, side in { -1, 1 } do
		local head = B.part(
			model,
			at(side * halfWidth, y, front),
			1.25,
			if tall then 0.62 else 0.42,
			0.16,
			B.rgb(236, 240, 244),
			"Glass",
			{
				name = "HeadLamp",
				solid = false,
				shadow = false,
				tags = { "HeadLamp" },
			}
		)
		B.light(head, "SpotLight", {
			Angle = 62,
			Range = 42,
			Brightness = 2.2,
			Face = B.roblox.Enum.NormalId.Front,
			Color = B.rgb(255, 240, 214),
		})
		B.part(
			model,
			at(side * halfWidth, y, front + 0.09),
			1.42,
			if tall then 0.8 else 0.58,
			0.14,
			TRIM,
			"SmoothPlastic",
			{ solid = false }
		)
		B.part(
			model,
			at(side * halfWidth, y + 0.05, rear),
			1.2,
			if tall then 0.8 else 0.4,
			0.16,
			B.rgb(150, 16, 18),
			"Neon",
			{
				name = "TailLamp",
				solid = false,
				shadow = false,
			}
		)
		B.part(
			model,
			at(side * (halfWidth - 0.75), y + 0.05, rear),
			0.4,
			0.34,
			0.15,
			B.rgb(214, 116, 22),
			"SmoothPlastic",
			{ solid = false }
		)
	end
end

local function seats(model, zs, width, y)
	for _, z in zs do
		for _, side in { -1, 1 } do
			B.part(model, at(side * width * 0.24, y, z), width * 0.32, 0.5, 1.7, INTERIOR, "Fabric", { solid = false })
			B.part(
				model,
				at(side * width * 0.24, y + 0.85, z + 0.85, -10),
				width * 0.32,
				1.7,
				0.4,
				INTERIOR,
				"Fabric",
				{ solid = false }
			)
		end
	end
end

-- Passenger cars share one recipe; the numbers make the difference.
local function car(name, s)
	local model = B.group(name)
	local L, W = s.length, s.width
	local half, front, rear = W / 2, -L / 2, L / 2
	local belt = s.belt -- height of the window line
	local floor = s.clearance
	local bodyH = belt - floor

	-- body: lower tub, shoulders pulled in a little, bumpers
	local wheelZ1, wheelZ2 = front + s.frontOverhang, rear - s.rearOverhang
	local r = s.wheel
	local gap = r * 2 + 0.5
	local function tub(z1, z2)
		paint(model, at(0, floor + bodyH * 0.42, (z1 + z2) / 2), W, bodyH * 0.84, z2 - z1, { solid = true })
	end
	tub(wheelZ1 + gap / 2, wheelZ2 - gap / 2)
	tub(front + 0.35, wheelZ1 - gap / 2)
	tub(wheelZ2 + gap / 2, rear - 0.35)
	-- over the wheels: narrow core, arch on top
	for _, z in { wheelZ1, wheelZ2 } do
		B.part(
			model,
			at(0, floor + bodyH * 0.4, z),
			W - 2.2,
			bodyH * 0.8,
			gap,
			TRIM,
			"SmoothPlastic",
			{ solid = false }
		)
		paint(model, at(0, r * 2 + 0.28 + (belt - r * 2 - 0.28) / 2, z), W + 0.06, belt - r * 2 - 0.28, gap)
		for _, side in { -1, 1 } do
			-- slanted corners make the wheel arch look round
			paint(model, at(side * (half - 0.2), r * 2 + 0.02, z - gap / 2 + 0.24, 45), 0.42, 0.62, 0.62)
			paint(model, at(side * (half - 0.2), r * 2 + 0.02, z + gap / 2 - 0.24, 45), 0.42, 0.62, 0.62)
		end
	end
	paint(model, at(0, belt - bodyH * 0.1, 0), W - 0.22, bodyH * 0.2, L - 0.9)
	-- bumpers
	for _, e in { { front, 1 }, { rear, -1 } } do
		paint(model, at(0, floor + bodyH * 0.42, e[1] + e[2] * 0.2), W - 0.5, bodyH * 0.62, 0.55)
		B.part(
			model,
			at(0, floor + 0.16, e[1] + e[2] * 0.22),
			W - 0.3,
			0.42,
			0.66,
			TRIM,
			"SmoothPlastic",
			{ solid = false }
		)
	end
	-- sills and door seams
	for _, side in { -1, 1 } do
		B.part(
			model,
			at(side * (half + 0.01), floor + 0.14, 0),
			0.12,
			0.34,
			L * 0.42,
			TRIM,
			"SmoothPlastic",
			{ solid = false }
		)
		for _, z in s.doors do
			B.part(
				model,
				at(side * (half + 0.005), floor + bodyH * 0.5, z),
				0.03,
				bodyH * 0.78,
				0.06,
				TRIM,
				"SmoothPlastic",
				{ solid = false, shadow = false }
			)
		end
		for _, z in s.handles do
			B.part(
				model,
				at(side * (half + 0.05), belt - bodyH * 0.24, z),
				0.1,
				0.13,
				0.62,
				B.rgb(120, 122, 126),
				"Metal",
				{ solid = false, shadow = false }
			)
		end
	end

	-- hood: two slightly sloped panels
	local hoodEnd = s.cowl
	local hoodLen = hoodEnd - front - 0.3
	paint(model, at(0, belt + 0.1, front + 0.3 + hoodLen / 2, -s.hoodSlope), W - 0.5, 0.34, hoodLen + 0.1)
	paint(model, at(0, belt + 0.22, front + 0.5 + hoodLen / 2, -s.hoodSlope), W - 2.6, 0.3, hoodLen - 0.5)
	-- grille
	B.part(
		model,
		at(0, floor + bodyH * 0.72, front - 0.04),
		W * 0.42,
		bodyH * 0.24,
		0.14,
		TRIM,
		"DiamondPlate",
		{ solid = false, shadow = false }
	)
	B.part(
		model,
		at(0, floor + bodyH * 0.72, front - 0.1),
		W * 0.4,
		0.05,
		0.08,
		B.rgb(150, 153, 158),
		"Metal",
		{ solid = false, shadow = false }
	)
	if s.trunk then
		paint(model, at(0, belt + 0.12, (s.rearGlass + rear) / 2 + 0.1, 2), W - 0.5, 0.34, rear - s.rearGlass - 0.2)
	end

	-- greenhouse
	local roofY = s.height
	local glassH = roofY - belt
	local roofW = W - 1.5
	local function pane(z1, y1, z2, y2, width, isBack)
		local dz, dy = z2 - z1, y2 - y1
		local length = math.sqrt(dz * dz + dy * dy)
		local angle = math.deg(math.atan2(dy, dz))
		B.part(model, at(0, (y1 + y2) / 2, (z1 + z2) / 2, -angle), width, 0.1, length, C.glassDark, "Glass", {
			alpha = 0.35,
			reflect = 0.15,
			solid = false,
			shadow = false,
			name = if isBack then "RearGlass" else "Windshield",
		})
		for _, side in { -1, 1 } do
			paint(model, at(side * (width / 2 + 0.08), (y1 + y2) / 2, (z1 + z2) / 2, -angle), 0.34, 0.24, length + 0.16)
		end
	end
	pane(hoodEnd, belt + 0.1, s.roofFront, roofY, roofW + 0.2, false)
	pane(s.roofRear, roofY, s.rearGlass, belt + 0.1, roofW + 0.2, true)
	paint(model, at(0, roofY + 0.08, (s.roofFront + s.roofRear) / 2), roofW + 0.4, 0.28, s.roofRear - s.roofFront + 0.3)
	paint(model, at(0, roofY + 0.2, (s.roofFront + s.roofRear) / 2), roofW - 0.6, 0.18, s.roofRear - s.roofFront - 0.5)
	for _, side in { -1, 1 } do
		local tilt = side * 12
		local x = side * (roofW / 2 + 0.38)
		local sideLen = s.sideRear - s.sideFront
		B.part(
			model,
			at(x, belt + glassH / 2, (s.sideFront + s.sideRear) / 2, 0, 0, tilt),
			0.08,
			glassH,
			sideLen,
			C.glassDark,
			"Glass",
			{
				alpha = 0.35,
				reflect = 0.12,
				solid = false,
				shadow = false,
				name = "SideGlass",
			}
		)
		for _, z in s.pillars do
			B.part(
				model,
				at(x + side * 0.02, belt + glassH / 2, z, 0, 0, tilt),
				0.14,
				glassH,
				0.36,
				TRIM,
				"SmoothPlastic",
				{ solid = false }
			)
		end
		-- mirrors
		paint(model, at(side * (half + 0.36), belt + 0.34, s.sideFront - 0.1), 0.62, 0.46, 0.3)
		B.part(
			model,
			at(side * (half + 0.36), belt + 0.34, s.sideFront + 0.07),
			0.5,
			0.34,
			0.04,
			B.rgb(160, 170, 178),
			"Glass",
			{ reflect = 0.5, solid = false, shadow = false }
		)
	end

	-- interior
	B.part(model, at(0, belt - 0.1, hoodEnd + 0.6), W - 1.4, 0.8, 1, TRIM, "SmoothPlastic", { solid = false })
	B.part(
		model,
		at(-W * 0.2, belt + 0.35, hoodEnd + 1.3, 62),
		1.2,
		0.1,
		1.2,
		C.black,
		"Rubber",
		{ solid = false, shape = nil }
	)
	seats(model, s.seats, W, belt - 0.95)

	for _, side in { -1, 1 } do
		wheel(model, side * (half - 0.42), wheelZ1, r, 0.86)
		wheel(model, side * (half - 0.42), wheelZ2, r, 0.86)
	end
	lamps(model, half - 1, floor + bodyH * 0.74, front - 0.06, rear + 0.06, s.tallLamps)
	plate(model, front - 0.14, floor + bodyH * 0.3, false)
	plate(model, rear + 0.14, floor + bodyH * 0.44, true)
	B.rod(
		model,
		V3.new(half - 1.3, floor + 0.1, rear - 0.4),
		V3.new(half - 1.3, floor + 0.1, rear + 0.2),
		0.24,
		C.steelDark,
		"Metal",
		{ solid = false }
	)
	if s.rails then
		for _, side in { -1, 1 } do
			B.rod(
				model,
				V3.new(side * (roofW / 2 - 0.1), roofY + 0.45, s.roofFront + 0.6),
				V3.new(side * (roofW / 2 - 0.1), roofY + 0.45, s.roofRear - 0.5),
				0.14,
				TRIM,
				"Metal",
				{ solid = false }
			)
		end
	end
	finish(model, -W * 0.22, belt + 1.05, s.seats[1] + 0.3)
	return model
end

local function sedan()
	return car("Sedan", {
		length = 17,
		width = 6.7,
		height = 5.1,
		belt = 3.3,
		clearance = 0.75,
		wheel = 1.18,
		frontOverhang = 3.1,
		rearOverhang = 3.5,
		cowl = -3.2,
		hoodSlope = 2.6,
		roofFront = -0.9,
		roofRear = 3.5,
		rearGlass = 5.6,
		trunk = true,
		sideFront = -2.1,
		sideRear = 4.4,
		pillars = { 1.3, 4.1 },
		doors = { -2.6, 1.3, 4.3 },
		handles = { 0.6, 3.7 },
		seats = { -0.4, 3 },
	})
end

local function hatchback()
	return car("Hatchback", {
		length = 14.2,
		width = 6.3,
		height = 5.3,
		belt = 3.35,
		clearance = 0.75,
		wheel = 1.14,
		frontOverhang = 2.7,
		rearOverhang = 2.4,
		cowl = -3.1,
		hoodSlope = 4,
		roofFront = -1.2,
		roofRear = 5,
		rearGlass = 6.5,
		trunk = false,
		sideFront = -2.1,
		sideRear = 5.2,
		pillars = { 1.2, 4.6 },
		doors = { -2.4, 1.2, 4 },
		handles = { 0.5, 3.4 },
		seats = { -0.5, 2.8 },
	})
end

local function suv()
	return car("Suv", {
		length = 17.2,
		width = 7.2,
		height = 6.7,
		belt = 4.4,
		clearance = 1.15,
		wheel = 1.45,
		frontOverhang = 3.1,
		rearOverhang = 3.2,
		cowl = -3.6,
		hoodSlope = 2,
		roofFront = -1.8,
		roofRear = 7,
		rearGlass = 8.2,
		trunk = false,
		sideFront = -2.7,
		sideRear = 7.2,
		pillars = { 1, 4.4, 6.9 },
		doors = { -2.9, 1, 4.5 },
		handles = { 0.3, 3.8 },
		seats = { -0.8, 2.8 },
		tallLamps = true,
		rails = true,
	})
end

-- Van and truck: cab in front, box behind.
local function cab(model, s)
	local W, half, front = s.width, s.width / 2, s.front
	paint(
		model,
		at(0, (s.floor + s.belt) / 2, front + s.cabLen / 2 + 0.4),
		W,
		s.belt - s.floor,
		s.cabLen - 0.8,
		{ solid = true }
	)
	paint(model, at(0, s.belt - 0.5, front + 0.75, -s.nose), W - 0.3, 1.3, 1.7)
	paint(model, at(0, (s.floor + s.belt) / 2 - 0.1, front + 0.4), W - 0.2, s.belt - s.floor - 0.5, 0.9)
	B.part(model, at(0, s.floor + 0.35, front + 0.1), W + 0.05, 0.9, 0.7, TRIM, "SmoothPlastic", { solid = false })
	for index = 0, 3 do
		B.part(
			model,
			at(0, s.floor + 1.25 + index * 0.3, front - 0.09),
			W * 0.46,
			0.14,
			0.1,
			TRIM,
			"Metal",
			{ solid = false, shadow = false }
		)
	end
	-- windshield
	local glassBottom, glassTop = s.belt + 0.05, s.roof - 0.25
	local z1, z2 = front + s.glassStart, front + s.glassEnd
	local dz, dy = z2 - z1, glassTop - glassBottom
	local angle = math.deg(math.atan2(dy, dz))
	B.part(
		model,
		at(0, (glassBottom + glassTop) / 2, (z1 + z2) / 2, -angle),
		W - 0.8,
		0.12,
		math.sqrt(dz * dz + dy * dy),
		C.glassDark,
		"Glass",
		{
			alpha = 0.35,
			reflect = 0.15,
			solid = false,
			shadow = false,
			name = "Windshield",
		}
	)
	for _, side in { -1, 1 } do
		paint(
			model,
			at(side * (half - 0.22), (glassBottom + glassTop) / 2, (z1 + z2) / 2, -angle),
			0.42,
			0.3,
			math.sqrt(dz * dz + dy * dy) + 0.2
		)
		local windowLen = s.cabLen - s.glassEnd - 0.7
		B.part(
			model,
			at(side * (half - 0.08), (glassBottom + glassTop) / 2, z2 + windowLen / 2),
			0.08,
			dy,
			windowLen,
			C.glassDark,
			"Glass",
			{
				alpha = 0.35,
				reflect = 0.12,
				solid = false,
				shadow = false,
				name = "SideGlass",
			}
		)
		B.wedge(
			model,
			at(side * (half - 0.1), (glassBottom + glassTop) / 2, (z1 + z2) / 2, 0, 180, 0),
			0.08,
			dy,
			z2 - z1,
			C.glassDark,
			"Glass",
			{ alpha = 0.35, solid = false, shadow = false }
		)
		paint(
			model,
			at(side * (half - 0.1), (glassBottom + s.roof) / 2, front + s.cabLen - 0.35),
			0.24,
			s.roof - s.belt,
			0.75
		)
		B.part(
			model,
			at(side * (half + 0.01), (s.floor + s.belt) / 2 + 0.2, z2 - 0.4),
			0.04,
			s.belt - s.floor - 0.6,
			0.07,
			TRIM,
			"SmoothPlastic",
			{ solid = false, shadow = false }
		)
		B.part(
			model,
			at(side * (half + 0.01), (s.floor + s.belt) / 2 + 0.2, front + s.cabLen - 0.5),
			0.04,
			s.belt - s.floor - 0.6,
			0.07,
			TRIM,
			"SmoothPlastic",
			{ solid = false, shadow = false }
		)
		B.part(
			model,
			at(side * (half + 0.06), s.belt - 0.6, front + s.cabLen - 1.2),
			0.12,
			0.18,
			0.7,
			TRIM,
			"SmoothPlastic",
			{ solid = false, shadow = false }
		)
		-- big mirrors on arms
		B.rod(
			model,
			V3.new(side * half, s.belt + 0.5, z1 + 0.5),
			V3.new(side * (half + 0.7), s.belt + 0.8, z1 + 0.2),
			0.12,
			TRIM,
			"Metal",
			{ solid = false, shadow = false }
		)
		B.part(
			model,
			at(side * (half + 0.78), s.belt + 1, z1 + 0.2),
			0.52,
			1.3,
			0.28,
			TRIM,
			"SmoothPlastic",
			{ solid = false }
		)
	end
	paint(model, at(0, s.roof, front + (s.glassEnd + s.cabLen) / 2), W - 0.3, 0.36, s.cabLen - s.glassEnd + 0.2)
	-- interior
	B.part(model, at(0, s.belt - 0.15, z1 + 1.2), W - 0.8, 0.8, 1.4, TRIM, "SmoothPlastic", { solid = false })
	B.part(model, at(-W * 0.24, s.belt + 0.4, z1 + 2.1, 40), 1.5, 0.12, 1.5, C.black, "Rubber", { solid = false })
	seats(model, { front + s.cabLen - 2.4 }, W, s.belt - 1)
	lamps(model, half - 0.95, s.lampY, front - 0.08, s.rear + 0.08, true)
	plate(model, front - 0.3, s.floor + 0.4, false)
	plate(model, s.rear + 0.18, s.floor + 0.6, true)
	finish(model, -W * 0.25, s.belt + 1.05, front + s.cabLen - 2.1)
end

local function van()
	local model = B.group("Van")
	local s = {
		width = 7.4,
		front = -9.6,
		rear = 9.6,
		floor = 1,
		belt = 4.6,
		roof = 7.6,
		cabLen = 7,
		glassStart = 1.7,
		glassEnd = 3.6,
		nose = 14,
		lampY = 3.2,
	}
	cab(model, s)
	local boxStart = s.front + s.cabLen
	local boxLen = s.rear - boxStart
	paint(model, at(0, (s.floor + 8.2) / 2 + 0.2, boxStart + boxLen / 2), 7.4, 8 - s.floor, boxLen, { solid = true })
	paint(model, at(0, 8.2, boxStart + boxLen / 2), 6.7, 0.3, boxLen - 0.3)
	for _, side in { -1, 1 } do
		for index = 0, 2 do
			B.part(
				model,
				at(side * 3.72, 4.6, boxStart + 1.2 + index * 3.9),
				0.05,
				6,
				0.08,
				TRIM,
				"SmoothPlastic",
				{ solid = false, shadow = false }
			)
		end
		B.part(
			model,
			at(side * 3.74, 4.4, boxStart + boxLen / 2),
			0.08,
			0.16,
			boxLen - 0.6,
			TRIM,
			"Metal",
			{ solid = false, shadow = false }
		)
		B.part(model, at(side * 3.72, 1.2, 0.5), 0.1, 0.4, 9.4, TRIM, "SmoothPlastic", { solid = false })
	end
	-- rear doors
	B.part(model, at(0, 4.6, s.rear + 0.02), 0.08, 6.4, 0.06, TRIM, "SmoothPlastic", { solid = false, shadow = false })
	for _, side in { -1, 1 } do
		B.part(
			model,
			at(side * 1.75, 6.2, s.rear + 0.03),
			2.5,
			1.8,
			0.08,
			C.glassDark,
			"Glass",
			{ alpha = 0.1, reflect = 0.15, solid = false, shadow = false }
		)
		B.part(
			model,
			at(side * 0.4, 4.2, s.rear + 0.08),
			0.16,
			0.7,
			0.12,
			C.steel,
			"Metal",
			{ solid = false, shadow = false }
		)
		wheel(model, side * 3.35, -6.3, 1.4, 0.95)
		wheel(model, side * 3.35, 5.8, 1.4, 0.95)
	end
	B.part(model, at(0, 1.35, s.rear + 0.25), 7, 0.5, 0.6, TRIM, "SmoothPlastic", { solid = false })
	return model
end

local function boxTruck()
	local model = B.group("BoxTruck")
	local s = {
		width = 8.2,
		front = -13.4,
		rear = 13.4,
		floor = 1.8,
		belt = 6,
		roof = 9.6,
		cabLen = 7.2,
		glassStart = 0.7,
		glassEnd = 1.7,
		nose = 4,
		lampY = 3.1,
	}
	cab(model, s)
	-- frame
	for _, side in { -1, 1 } do
		B.part(model, at(side * 1.6, 2, 3.2), 0.5, 0.8, 20, C.steelDark, "Metal", { solid = false })
	end
	-- box with ribs and corner posts
	local z1, z2 = -5.6, 13.2
	local mid, len = (z1 + z2) / 2, z2 - z1
	local skin = B.rgb(214, 214, 208)
	B.part(model, at(0, 7.6, mid), 8.6, 9.6, len, skin, "Metal", {})
	for _, side in { -1, 1 } do
		for index = 0, 9 do
			B.part(
				model,
				at(side * 4.33, 7.6, z1 + 1 + index * (len - 2) / 9),
				0.1,
				9.2,
				0.16,
				B.rgb(196, 196, 190),
				"Metal",
				{ solid = false, shadow = false }
			)
		end
		paint(model, at(side * 4.36, 5.2, mid), 0.1, 1.1, len - 0.4)
		for _, z in { z1, z2 } do
			B.part(model, at(side * 4.25, 7.6, z), 0.35, 9.8, 0.35, C.steel, "Metal", { solid = false })
		end
		B.part(model, at(side * 4.25, 2.5, mid), 0.2, 0.5, len, C.steelDark, "Metal", { solid = false })
		B.part(model, at(side * 4.1, 2, 0), 0.12, 0.9, 6, C.steel, "Metal", { solid = false })
		-- fuel tank and side markers
		B.part(model, at(side * 3.2, 1.7, -3.4), 1.2, 1.3, 2.6, C.steel, "Metal", { shape = nil, solid = false })
		for _, z in { -4, 2, 8, 12.4 } do
			B.part(
				model,
				at(side * 4.4, 2.6, z),
				0.08,
				0.2,
				0.4,
				B.rgb(220, 130, 30),
				"Neon",
				{ solid = false, shadow = false }
			)
		end
		wheel(model, side * 3.55, -9.8, 1.75, 1.1)
		wheel(model, side * 3.5, 7.2, 1.75, 1.3)
		wheel(model, side * 3.5, 10.9, 1.75, 1.3)
		B.part(model, at(side * 3.6, 1.7, 12.9), 1.4, 2, 0.12, C.black, "Rubber", { solid = false })
	end
	-- roller door
	for index = 0, 8 do
		B.part(
			model,
			at(0, 3.6 + index * 1, z2 + 0.04),
			7.6,
			0.9,
			0.1,
			B.rgb(200, 200, 194),
			"Metal",
			{ solid = false, shadow = false }
		)
	end
	B.part(model, at(0, 3.1, z2 + 0.16), 1.4, 0.2, 0.2, C.steelDark, "Metal", { solid = false, shadow = false })
	B.part(model, at(0, 1.7, 13.3), 8, 0.4, 0.4, C.red, "Metal", { solid = false })
	-- air deflector
	B.wedge(model, at(0, 10.6, -8.3), 7, 1.8, 3, PAINT, "SmoothPlastic", { tags = { "Paint" }, solid = false })
	return model
end

-- Only for the street, never drives.
local function bus()
	local model = B.group("Bus")
	local W, L = 8.6, 36
	local red = B.rgb(150, 44, 38)
	local cream = B.rgb(222, 214, 194)
	B.part(model, at(0, 3, 0), W, 3.6, L, red, "SmoothPlastic", { reflect = 0.05 })
	B.part(model, at(0, 9.7, 0), W, 1.2, L, cream, "SmoothPlastic", { reflect = 0.05 })
	B.part(model, at(0, 10.4, 0), W - 1, 0.4, L - 1, cream, "SmoothPlastic", { solid = false })
	B.part(model, at(0, 10.9, 4), 5, 0.9, 6, C.concreteLight, "Metal", { solid = false })
	B.part(model, at(0, 6.9, 0), W - 0.3, 4.4, L - 0.4, C.glassDark, "Glass", { alpha = 0.25, reflect = 0.15 })
	for index = 0, 9 do
		for _, side in { -1, 1 } do
			B.part(
				model,
				at(side * (W / 2 - 0.05), 6.9, -L / 2 + 0.4 + index * (L - 0.8) / 9),
				0.2,
				4.4,
				0.4,
				B.rgb(40, 40, 42),
				"SmoothPlastic",
				{ solid = false, shadow = false }
			)
		end
	end
	for _, side in { -1, 1 } do
		B.part(
			model,
			at(side * (W / 2 + 0.02), 4.4, 0),
			0.08,
			0.35,
			L - 0.6,
			cream,
			"SmoothPlastic",
			{ solid = false, shadow = false }
		)
		wheel(model, side * 3.9, -11.5, 1.8, 1)
		wheel(model, side * 3.9, 10.5, 1.8, 1)
	end
	for _, z in { -14.8, 1.5 } do
		B.part(
			model,
			at(W / 2 + 0.04, 5.2, z),
			0.1,
			7.2,
			3.4,
			B.rgb(60, 66, 70),
			"Glass",
			{ solid = false, reflect = 0.1 }
		)
		B.part(model, at(W / 2 + 0.1, 5.2, z), 0.08, 7.2, 0.14, C.black, "Metal", { solid = false, shadow = false })
	end
	lamps(model, 3.1, 2.6, -L / 2 - 0.08, L / 2 + 0.08, true)
	B.sign(
		model,
		at(0, 9.6, -L / 2 - 0.1),
		6,
		0.9,
		"NORTH GATE",
		{ depth = 0.1, back = C.black, color = B.rgb(255, 176, 58), glow = true, font = "RobotoMono" }
	)
	B.part(model, at(0, 1.3, -L / 2 - 0.1), W - 0.2, 0.9, 0.6, C.black, "SmoothPlastic", { solid = false })
	B.part(model, at(0, 1.3, L / 2 + 0.1), W - 0.2, 0.9, 0.6, C.black, "SmoothPlastic", { solid = false })
	finish(model, -2.6, 6, -15)
	return model
end

return { Sedan = sedan, Hatchback = hatchback, Suv = suv, Van = van, BoxTruck = boxTruck, Bus = bus }
