--!nocheck
-- The gate: wall, canopy over the road, passenger terminal, guard building.
-- Outside the city is +Z, the city is -Z, the wall stands on z = 0.

local B = require("./lib")
local P = require("./props")
local C = B.C
local V3 = B.roblox.Vector3
local Enum = B.roblox.Enum
local at = B.at

local function ceilingLight(parent, x, y, z, w, d, night)
	B.part(parent, at(x, y + 0.08, z), w + 0.3, 0.2, d + 0.3, C.steel, "Metal", { solid = false, shadow = false })
	local lens =
		B.part(parent, at(x, y - 0.04, z), w, 0.1, d, C.cool, "Neon", { solid = false, shadow = false, name = "Lens" })
	B.light(
		lens,
		"SurfaceLight",
		{ Face = Enum.NormalId.Bottom, Angle = 120, Range = 20, Brightness = 1.7, Color = B.rgb(255, 244, 226) },
		night
	)
end

-- Glass wall with mullions, along X (yaw 0) or Z (yaw 90).
local function glazing(parent, cf, width, height, columns, rows, alpha)
	B.part(
		parent,
		cf,
		width,
		height,
		0.16,
		C.glass,
		"Glass",
		{ alpha = alpha or 0.62, reflect = 0.08, solid = true, shadow = false, name = "Pane" }
	)
	for index = 0, columns do
		B.part(
			parent,
			cf * at(-width / 2 + index * width / columns, 0, 0),
			0.24,
			height,
			0.4,
			C.steelDark,
			"Metal",
			{ solid = false }
		)
	end
	for index = 0, rows do
		B.part(
			parent,
			cf * at(0, -height / 2 + index * height / rows, 0),
			width,
			0.24,
			0.42,
			C.steelDark,
			"Metal",
			{ solid = false }
		)
	end
end

local function cityWall(root)
	local m = B.group("Wall", root)
	local H = 24
	local function section(x1, x2)
		local length = x2 - x1
		local n = math.max(1, math.floor(length / 13 + 0.5))
		for index = 0, n - 1 do
			local x = x1 + (index + 0.5) * length / n
			local w = length / n
			local tone = B.tint(C.concrete, 0.035)
			B.part(m, at(x, H / 2, 0), w - 0.12, H, 4, tone, "Concrete")
			-- pilaster, base and stains break up the flat concrete
			B.part(m, at(x - w / 2, H / 2, 0), 1.6, H + 0.6, 5, B.tint(C.concreteDark, 0.03), "Concrete")
			B.part(m, at(x, 1.1, 2.2), w, 2.2, 0.5, C.concreteDark, "Concrete", { solid = false })
			B.part(m, at(x, 1.1, -2.2), w, 2.2, 0.5, C.concreteDark, "Concrete", { solid = false })
			B.part(
				m,
				at(x, H * 0.62, 2.03),
				w - 3,
				0.14,
				0.12,
				C.concreteDark,
				"Concrete",
				{ solid = false, shadow = false }
			)
		end
		B.part(m, at((x1 + x2) / 2, H + 0.3, 0), length, 0.7, 5, C.concreteLight, "Concrete", { solid = false })
		-- a painted band and little lamps instead of wire: this is a proud gate
		B.part(
			m,
			at((x1 + x2) / 2, H - 2.6, 2.08),
			length,
			1.5,
			0.2,
			C.teal,
			"Concrete",
			{ solid = false, shadow = false }
		)
		B.part(
			m,
			at((x1 + x2) / 2, H - 2.6, -2.08),
			length,
			1.5,
			0.2,
			C.teal,
			"Concrete",
			{ solid = false, shadow = false }
		)
		for index = 0, math.floor(length / 7) - 1 do
			B.part(m, at(x1 + 3.5 + index * 7, H + 1.5, 0), 3, 1.9, 3.4, C.concreteLight, "Concrete", { solid = false })
		end
	end
	section(-214, -74)
	section(74, 214)
end

local function tower(root, x, z)
	local m = B.group("Watchtower", root)
	B.part(m, at(x, 15, z), 9, 30, 9, C.concrete, "Concrete")
	for index = 0, 3 do
		B.part(m, at(x, 5 + index * 7, z + 4.56), 1.6, 2.6, 0.1, C.black, "Glass", { solid = false, shadow = false })
		B.part(m, at(x, 5 + index * 7, z - 4.56), 1.6, 2.6, 0.1, C.black, "Glass", { solid = false, shadow = false })
	end
	B.part(m, at(x, 30.4, z), 15, 0.9, 15, C.concreteDark, "Concrete")
	for _, side in { 0, 90, 180, 270 } do
		local cf = at(x, 0, z, 0, side, 0)
		B.part(m, cf * at(0, 32.2, -7), 14.4, 2.8, 0.5, C.concrete, "Concrete")
		B.part(
			m,
			cf * at(0, 35.4, -6.9),
			13.8,
			3.6,
			0.14,
			C.glass,
			"Glass",
			{ alpha = 0.55, solid = false, shadow = false }
		)
		B.part(m, cf * at(-6.9, 35.4, -6.9), 0.6, 4, 0.6, C.steelDark, "Metal", { solid = false })
		B.part(m, cf * at(0, 35.4, -6.9), 0.3, 3.6, 0.4, C.steelDark, "Metal", { solid = false })
	end
	B.part(m, at(x, 37.8, z), 17, 0.8, 17, C.steelDark, "Metal")
	B.part(m, at(x, 38.5, z), 13, 0.7, 13, C.steel, "Metal", { solid = false })
	B.pole(m, x + 4, 38, z + 4, 11, 0.2, C.steel, "Metal", { solid = false })
	local beacon = B.ball(
		m,
		at(x + 4, 49, z + 4),
		0.6,
		0.6,
		0.6,
		C.red,
		"Neon",
		{ solid = false, shadow = false, name = "Beacon", tags = { "Beacon" } }
	)
	B.light(beacon, "PointLight", { Range = 20, Brightness = 2, Color = B.rgb(255, 60, 50) }, true)
	local spot = B.part(m, at(x, 39.6, z + 7, -34), 1.8, 1.8, 1.6, C.steelDark, "Metal", { solid = false })
	local lens = B.part(
		m,
		spot.CFrame * at(0, 0, 0.9, 0, 180, 0),
		1.5,
		1.5,
		0.1,
		C.cool,
		"Neon",
		{ solid = false, shadow = false, name = "Lens" }
	)
	B.light(
		lens,
		"SpotLight",
		{ Face = Enum.NormalId.Front, Angle = 34, Range = 60, Brightness = 6, Color = C.cool },
		true
	)
end

-- Barrier arm. `stationId` tells the client which station moves it.
local function barrierArm(parent, x, z, direction, length, stationId)
	local m = B.group("BarrierArm", parent)
	B.part(m, at(x, 1.9, z), 1.5, 3.4, 1.7, C.amber, "Metal", { solid = true })
	B.part(m, at(x, 3.7, z), 1.7, 0.24, 1.9, C.steelDark, "Metal", { solid = false })
	B.part(m, at(x, 0.4, z), 2.2, 0.5, 2.4, C.concreteDark, "Concrete")
	local arm = B.group("Arm", m)
	arm:SetAttribute("Station", stationId)
	arm:SetAttribute("Direction", direction)
	arm:AddTag("BarrierArm")
	local pivot =
		B.part(arm, at(x, 3.2, z + 1.1), 0.8, 0.8, 0.8, C.steelDark, "Metal", { name = "Pivot", solid = false })
	arm.PrimaryPart = pivot
	local segments = 7
	local seg = length / segments
	for index = 0, segments - 1 do
		P.gate(
			B.part(
				arm,
				at(x + direction * (0.6 + seg * (index + 0.5)), 3.2, z + 1.1),
				seg,
				0.62,
				0.26,
				if index % 2 == 0 then C.red else C.white,
				"SmoothPlastic",
				{ solid = true, name = "ArmPart" }
			)
		)
	end
	for _, d in { 0.35, 0.65, 0.98 } do
		B.part(
			arm,
			at(x + direction * length * d, 3.6, z + 1.1),
			0.22,
			0.2,
			0.22,
			B.rgb(255, 40, 30),
			"Neon",
			{ solid = false, shadow = false, name = "ArmPart" }
		)
	end
	-- counterweight
	B.part(
		arm,
		at(x - direction * 1.3, 3.2, z + 1.1),
		1.4,
		0.9,
		0.5,
		C.steelDark,
		"Metal",
		{ solid = false, name = "ArmPart" }
	)
	return m
end

local function road(root)
	local m = B.group("Road", root)
	-- long slabs with slightly different ages
	for index = 0, 11 do
		local z = -300 + index * 50 + 25
		B.part(m, at(0, -0.4, z), 42, 1, 50, B.tint(C.asphalt, 0.012), "Asphalt", { shadow = false })
	end
	for _ = 1, 26 do -- patches and tar seams
		local x, z = B.rand(-19, 19), B.rand(-280, 280)
		if math.abs(z - 14) > 24 then
			B.part(
				m,
				at(x, 0.11, z, 0, B.rand(0, 8), 0),
				B.rand(3, 7),
				0.03,
				B.rand(4, 14),
				C.asphaltNew,
				"Asphalt",
				{ solid = false, shadow = false }
			)
		end
	end
	for _, side in { -1, 1 } do
		B.part(
			m,
			at(side * 20.4, 0.12, 0),
			0.4,
			0.04,
			600,
			C.paintWhite,
			"SmoothPlastic",
			{ solid = false, shadow = false }
		)
		for index = 0, 46 do
			local z = -295 + index * 12.8
			if z < -8 or z > 62 then
				if side == 1 then
					B.part(
						m,
						at(0, 0.12, z),
						0.4,
						0.04,
						6,
						C.paintWhite,
						"SmoothPlastic",
						{ solid = false, shadow = false }
					)
				end
			end
		end
		-- curbs and sidewalks
		B.part(m, at(side * 21.4, 0.05, 0), 0.8, 0.9, 600, C.curb, "Concrete", { shadow = false })
		B.part(m, at(side * 26, 0, -170), 8.4, 0.8, 300, C.paving, "Pavement", { shadow = false })
		B.part(m, at(side * 26, 0, 178), 8.4, 0.8, 244, C.paving, "Pavement", { shadow = false })
		-- gutters
		for index = 0, 9 do
			B.part(
				m,
				at(side * 20.2, 0.13, -270 + index * 60),
				1.6,
				0.04,
				2.4,
				C.black,
				"DiamondPlate",
				{ solid = false, shadow = false }
			)
		end
	end
	-- STOP lines and lettering
	B.part(m, at(12.2, 0.125, 27), 15, 0.04, 1.2, C.paintWhite, "SmoothPlastic", { solid = false, shadow = false })
	local stop = B.part(m, at(12.2, 0.12, 40), 9, 0.04, 6, C.asphalt, "Asphalt", { solid = false, shadow = false })
	stop.Transparency = 0
	B.sign(
		m,
		at(12.2, 0.13, 40, 90, 0, 0) * at(0, 0, 0, 0, 0, 180),
		9,
		6,
		"STOP",
		{ depth = 0.04, back = C.asphalt, material = "Asphalt", face = "Back", color = C.paintWhite, ppi = 20 }
	)
	-- weighbridge
	B.part(m, at(12.2, 0.12, 14), 10, 0.1, 28, C.steel, "DiamondPlate", { solid = false, shadow = false })
	for _, dx in { -5.2, 5.2 } do
		B.part(m, at(12.2 + dx, 0.13, 14), 0.4, 0.1, 28.6, C.amber, "Metal", { solid = false, shadow = false })
	end
	-- crosswalks
	for _, z in { -34, -112, -138, -206 } do
		for index = 0, 9 do
			B.part(
				m,
				at(-18 + index * 4, 0.12, z),
				2,
				0.04,
				7,
				C.paintWhite,
				"SmoothPlastic",
				{ solid = false, shadow = false }
			)
		end
	end
end

local function canopy(root)
	local m = B.group("Canopy", root)
	-- median island
	B.part(m, at(0, 0.25, 14), 8.4, 0.9, 42, C.curb, "Concrete")
	for index = 0, 9 do
		for _, side in { -1, 1 } do
			B.part(
				m,
				at(side * 4.23, 0.4, -6 + index * 4.4),
				0.06,
				0.62,
				2.2,
				C.amber,
				"SmoothPlastic",
				{ solid = false, shadow = false }
			)
		end
	end
	-- steel columns, trusses and roof
	for _, z in { -3, 14, 31 } do
		for _, x in { -23.4, 0, 23.4 } do
			if not (x == 0 and z == 14) then
				B.part(m, at(x, 1, z), 2.6, 2, 2.6, C.concreteDark, "Concrete")
				B.part(m, at(x, 8.6, z), 1.1, 15.2, 1.1, C.steelDark, "Metal")
				B.part(m, at(x, 8.6, z), 1.7, 15.2, 0.3, C.steelDark, "Metal", { solid = false })
			end
		end
		B.part(m, at(0, 16, z), 50, 0.5, 0.9, C.steelDark, "Metal", { solid = false })
		B.part(m, at(0, 18, z), 50, 0.5, 0.9, C.steelDark, "Metal", { solid = false })
		for index = 0, 11 do
			local x = -23 + index * 4
			local up = index % 2 == 0
			B.rod(
				m,
				V3.new(x, if up then 16.2 else 17.8, z),
				V3.new(x + 4, if up then 17.8 else 16.2, z),
				0.24,
				C.steel,
				"Metal",
				{ solid = false, shadow = false }
			)
		end
	end
	B.part(m, at(0, 18.9, 14), 54, 0.9, 42, C.steel, "Metal", { solid = true })
	for index = 0, 13 do
		B.part(m, at(-26 + index * 4, 19.5, 14), 0.5, 0.4, 42, C.steelDark, "Metal", { solid = false, shadow = false })
	end
	-- fascia
	for _, side in { -1, 1 } do
		B.part(m, at(0, 19.2, 14 + side * 21.4), 55, 3.4, 0.8, C.navy, "Metal", { solid = false })
		B.part(m, at(0, 17.6, 14 + side * 21.5), 55, 0.24, 0.9, C.amber, "Neon", { solid = false, shadow = false })
		B.part(m, at(side * 27.4, 19.2, 14), 0.8, 3.4, 43.4, C.navy, "Metal", { solid = false })
	end
	B.sign(
		m,
		at(0, 19.3, 35.9, 0, 180, 0),
		30,
		2.4,
		"VARDENA  ·  NORTH GATE",
		{ back = C.navy, depth = 0.1, glow = true, brightness = 1.4, pad = 0.05 }
	)
	B.sign(
		m,
		at(0, 19.3, -7.9),
		30,
		2.4,
		"THANK YOU  ·  DRIVE SAFELY",
		{ back = C.navy, depth = 0.1, glow = true, brightness = 1.4, pad = 0.05 }
	)
	for _, x in { -12.2, 12.2 } do
		for _, z in { 1, 13, 25 } do
			ceilingLight(m, x, 18.3, z, 7, 1.6, false)
		end
	end
	-- lane signals
	for _, lane in { { 12.2, "VEHICLES", B.rgb(48, 200, 96) }, { -12.2, "EXIT ONLY", B.rgb(226, 60, 50) } } do
		B.part(m, at(lane[1], 14.6, 34.4), 7.4, 2.4, 0.6, C.black, "Metal", { solid = false })
		B.sign(
			m,
			at(lane[1], 14.6, 34.75, 0, 180, 0),
			7,
			2,
			lane[2],
			{ back = C.black, color = lane[3], glow = true, font = "RobotoMono", depth = 0.1 }
		)
		B.rod(m, V3.new(lane[1], 15.8, 34.4), V3.new(lane[1], 17.6, 34.4), 0.3, C.steel, "Metal", { solid = false })
	end
	-- the vehicle booth on the island
	local b = B.group("VehicleBooth", m)
	B.part(b, at(0, 0.9, 13), 7, 0.4, 11, C.concreteDark, "Concrete")
	B.part(b, at(0, 2.4, 7.7), 7, 3, 0.4, C.white, "Metal")
	B.part(b, at(0, 2.4, 18.3), 7, 3, 0.4, C.white, "Metal")
	B.part(b, at(3.3, 2.4, 13), 0.4, 3, 11, C.white, "Metal")
	B.part(b, at(-3.3, 2.4, 10), 0.4, 3, 5, C.white, "Metal")
	B.part(b, at(3.52, 2.4, 13), 0.1, 0.9, 11, C.navy, "Metal", { solid = false, shadow = false })
	for _, corner in { { -3.3, 7.7 }, { 3.3, 7.7 }, { -3.3, 18.3 }, { 3.3, 18.3 } } do
		B.part(b, at(corner[1], 6, corner[2]), 0.5, 10, 0.5, C.steelDark, "Metal", { solid = false })
	end
	B.part(b, at(0, 6.6, 7.7), 6.4, 5.4, 0.14, C.glass, "Glass", { alpha = 0.7, solid = true, shadow = false })
	B.part(b, at(0, 6.6, 18.3), 6.4, 5.4, 0.14, C.glass, "Glass", { alpha = 0.7, solid = true, shadow = false })
	B.part(b, at(3.3, 6.6, 9.4), 0.14, 5.4, 3, C.glass, "Glass", { alpha = 0.7, solid = true, shadow = false })
	B.part(b, at(3.3, 6.6, 16.6), 0.14, 5.4, 3, C.glass, "Glass", { alpha = 0.7, solid = true, shadow = false })
	B.part(b, at(0, 10, 13), 8.4, 0.6, 12.4, C.steelDark, "Metal", { solid = false })
	ceilingLight(b, 0, 9.5, 13, 2.6, 5, false)
	B.part(b, at(2.3, 3.7, 13), 1.6, 0.2, 9, C.wood, "Wood", { solid = false })
	B.part(b, at(2.1, 4.6, 9.6, 0, 60, 0), 1.7, 1.2, 0.14, C.black, "SmoothPlastic", { solid = false })
	B.part(b, at(2.1, 4.7, 16.6, 0, 120, 0), 1.7, 1.2, 0.14, C.black, "SmoothPlastic", { solid = false })
	B.sign(b, at(3.6, 9, 13, 0, -90, 0), 6, 1.1, "VEHICLE CONTROL", { back = C.navy, depth = 0.1, glow = true })
	-- weight display
	B.part(m, at(3.2, 6.6, 26), 0.6, 2.4, 4.6, C.black, "Metal", { solid = false })
	B.pole(m, 3.2, 0.7, 26, 5, 0.4, C.steelDark, "Metal", { solid = false })
	B.sign(m, at(3.55, 6.6, 26, 0, -90, 0), 4.2, 2, "----- kg", {
		back = C.black,
		color = B.rgb(255, 96, 40),
		glow = true,
		font = "RobotoMono",
		depth = 0.08,
		name = "WeightDisplay",
		tags = { "WeightDisplay" },
	})

	barrierArm(m, 4.9, 0, 1, 15, "VehicleA")
	barrierArm(m, -4.9, 0, -1, 15, "Outbound")
	for _, x in { 20.6, -20.6 } do
		B.part(m, at(x, 1.7, 1.1), 0.6, 2.4, 0.8, C.steelDark, "Metal", { solid = false })
	end
	-- concrete planters funnel the traffic
	for _, z in { 36, 45 } do
		P.jersey(m, 21.6, z, 90, true)
		P.jersey(m, -21.6, z, 90, true)
	end
	for index = 0, 3 do
		P.cone(m, 3.2 - index * 0.6, 66 + index * 5)
	end
	P.camera(m, 20, 15.6, 32, 200)
	P.camera(m, -20, 15.6, -5, 20)
end

local function gateTowers(root)
	-- the old city gate the modern checkpoint was built around
	local m = B.group("OldGate", root)
	local stone = B.rgb(244, 224, 184)
	for _, side in { -1, 1 } do
		local x = side * 25.4
		B.part(m, at(x, 14, -12), 7, 28, 9, stone, "Limestone")
		for index = 0, 6 do
			B.part(
				m,
				at(x, 2 + index * 4, -12),
				7.24,
				0.24,
				9.24,
				B.tint(B.rgb(222, 196, 152), 0.03),
				"Limestone",
				{ solid = false, shadow = false }
			)
		end
		for _, dz in { -4.6, 4.6 } do
			for index = 0, 4 do
				for _, dx in { -3.3, 3.3 } do
					B.part(
						m,
						at(x + dx, 2.4 + index * 5.4, -12 + dz),
						1,
						1.8,
						0.3,
						B.tint(B.rgb(255, 242, 212), 0.03),
						"Limestone",
						{ solid = false, shadow = false }
					)
				end
			end
		end
		B.part(m, at(x, 28.6, -12), 8.6, 1.4, 10.6, stone, "Limestone")
		for _, dx in { -3.2, 0, 3.2 } do
			for _, dz in { -4.4, 4.4 } do
				B.part(m, at(x + dx, 30.4, -12 + dz), 1.8, 2.4, 1.4, stone, "Limestone")
			end
		end
		for _, dz in { -4.55, 4.55 } do
			B.part(m, at(x, 18, -12 + dz), 1.4, 4.6, 0.1, C.black, "SmoothPlastic", { solid = false, shadow = false })
		end
		-- banners
		B.part(m, at(x, 14.5, -16.7), 3.6, 11, 0.14, C.navy, "Fabric", { solid = false })
		B.part(m, at(x, 14.5, -16.8), 0.6, 11, 0.06, C.amber, "Fabric", { solid = false, shadow = false })
		B.part(m, at(x, 16.5, -16.86, 0, 0, 45), 1.6, 1.6, 0.06, C.amber, "Fabric", { solid = false, shadow = false })
	end
	-- arch
	B.part(m, at(0, 25.4, -12), 44, 5.2, 7, stone, "Limestone")
	B.part(m, at(0, 28.3, -12), 45, 0.8, 8.4, stone, "Limestone")
	for index = 0, 10 do
		B.part(m, at(-20 + index * 4, 29.6, -15), 2, 2, 1.4, stone, "Limestone", { solid = false })
		B.part(m, at(-20 + index * 4, 29.6, -9), 2, 2, 1.4, stone, "Limestone", { solid = false })
	end
	for _, side in { -1, 1 } do
		-- stepped corbels make the opening look arched
		for index = 0, 4 do
			B.part(
				m,
				at(side * (21.2 - index * 1.5), 22.4 - (4 - index) * 1.05 + index * 0.2, -12),
				1.8,
				1.4 + (4 - index) * 1.9,
				6.6,
				B.tint(stone, 0.02),
				"Limestone",
				{ solid = false }
			)
		end
	end
	B.part(m, at(0, 25.4, -8.3), 12, 3.4, 0.4, B.rgb(214, 186, 142), "Limestone", { solid = false })
	B.sign(m, at(0, 25.4, -8.04, 0, 180, 0), 11, 2.6, "VARDENA", {
		back = B.rgb(214, 186, 142),
		material = "Limestone",
		depth = 0.1,
		color = B.rgb(110, 78, 46),
		font = "Garamond",
	})
	B.sign(m, at(0, 25.4, -15.6), 11, 2.6, "MMXXXI", {
		back = B.rgb(214, 186, 142),
		material = "Limestone",
		depth = 0.1,
		color = B.rgb(110, 78, 46),
		font = "Garamond",
	})
end

local function pedestrianBooth(parent, x, letter, accent, dark)
	local m = B.group("Booth" .. letter, parent)
	local W = 14
	-- counter wall with a window towards the queue
	B.part(m, at(x, 2.2, 12), W, 3.6, 0.8, C.white, "Metal")
	B.part(m, at(x, 2.2, 12.44), W, 1.3, 0.08, accent, "Metal", { solid = false, shadow = false })
	B.part(m, at(x, 4.1, 12.2), W, 0.24, 2.2, B.rgb(204, 148, 98), "Metal", { solid = false })
	for _, dx in { -W / 2 + 0.3, W / 2 - 0.3 } do
		B.part(m, at(x + dx, 6.2, 12), 0.7, 11.6, 0.96, C.steelDark, "Metal")
	end
	B.part(m, at(x - 4.4, 7.1, 12), 4.6, 5.8, 0.14, C.glass, "Glass", { alpha = 0.78, solid = true, shadow = false })
	B.part(m, at(x + 4.4, 7.1, 12), 4.6, 5.8, 0.14, C.glass, "Glass", { alpha = 0.78, solid = true, shadow = false })
	B.part(m, at(x, 7.7, 12), 4.2, 4.6, 0.14, C.glass, "Glass", { alpha = 0.86, solid = true, shadow = false })
	for _, dx in { -2.1, 2.1 } do
		B.part(m, at(x + dx, 7.1, 12), 0.2, 5.8, 0.3, C.steelDark, "Metal", { solid = false })
	end
	B.part(m, at(x, 11, 12), W, 2, 0.8, dark, "Metal", { solid = false })
	B.sign(
		m,
		at(x, 11, 12.46, 0, 180, 0),
		9,
		1.5,
		"DOCUMENT CONTROL " .. letter,
		{ back = dark, depth = 0.06, glow = true, name = "StationSign" }
	)
	local status = B.part(
		m,
		at(x + 6, 11, 12.5),
		0.8,
		0.8,
		0.14,
		B.rgb(200, 40, 34),
		"Neon",
		{ solid = false, shadow = false, name = "StatusLamp", tags = { "StatusLamp" } }
	)
	status:SetAttribute("Station", "Booth" .. letter)
	-- side walls
	for _, dx in { -W / 2, W / 2 } do
		B.part(m, at(x + dx, 2.2, 6.6), 0.5, 3.6, 10.4, C.white, "Metal")
		B.part(
			m,
			at(x + dx, 7.2, 6.6),
			0.16,
			6.4,
			10.4,
			C.glass,
			"Glass",
			{ alpha = 0.7, solid = true, shadow = false }
		)
	end
	-- desk
	B.part(m, at(x, 3.9, 10.5), W - 1.2, 0.24, 2.6, C.wood, "Wood", { solid = false })
	for _, dx in { -5.6, 5.6 } do
		B.part(m, at(x + dx, 2.2, 10.4), 1.6, 3.4, 2.2, B.rgb(178, 124, 80), "Metal", { solid = false })
	end
	B.part(m, at(x - 4.6, 5.1, 10.4, 0, 24, 0), 2.6, 1.6, 0.14, C.black, "SmoothPlastic", { solid = false })
	B.part(
		m,
		at(x - 4.6, 5.1, 10.32, 0, 24, 0),
		2.4,
		1.4,
		0.06,
		B.rgb(60, 120, 150),
		"Neon",
		{ solid = false, shadow = false }
	)
	B.part(m, at(x - 4.6, 4.3, 10.5), 0.3, 0.6, 0.3, C.black, "Metal", { solid = false, shadow = false })
	B.part(m, at(x - 4.4, 4.08, 9.5), 2, 0.12, 0.7, C.black, "SmoothPlastic", { solid = false, shadow = false })
	B.pole(m, x + 4.4, 4, 10.6, 2, 0.16, C.black, "Metal", { solid = false })
	local lamp = B.part(
		m,
		at(x + 4, 5.9, 10.3, 0, 0, 14),
		1.2,
		0.3,
		0.8,
		B.rgb(40, 78, 62),
		"Metal",
		{ solid = false, shadow = false }
	)
	B.light(lamp, "SpotLight", { Face = Enum.NormalId.Bottom, Angle = 90, Range = 9, Brightness = 1.6, Color = C.warm })
	B.part(
		m,
		at(x + 1.6, 4.1, 10.7),
		1.4,
		0.06,
		1.8,
		B.rgb(228, 224, 210),
		"SmoothPlastic",
		{ solid = false, shadow = false }
	)
	B.part(
		m,
		at(x + 1.8, 4.16, 10.6, 0, 12, 0),
		1.4,
		0.06,
		1.8,
		B.rgb(214, 226, 224),
		"SmoothPlastic",
		{ solid = false, shadow = false }
	)
	for index, color in { C.red, B.rgb(36, 120, 62) } do
		B.pole(m, x - 2.2 + index * 0.8, 4, 10.7, 0.5, 0.44, color, "Wood", { solid = false, shadow = false })
		B.pole(m, x - 2.2 + index * 0.8, 4.4, 10.7, 0.4, 0.2, C.black, "Wood", { solid = false, shadow = false })
	end
	-- a mug and a small cactus: somebody works here every day
	B.pole(m, x - 2.6, 4, 9.8, 0.62, 0.56, accent, "SmoothPlastic", { solid = false, shadow = false })
	B.pole(m, x - 2.6, 4.56, 9.8, 0.08, 0.46, B.rgb(120, 78, 52), "SmoothPlastic", { solid = false, shadow = false })
	B.pole(m, x + 3, 4, 11.2, 0.34, 0.46, C.coral, "SmoothPlastic", { solid = false, shadow = false })
	B.ball(m, at(x + 3, 4.62, 11.2), 0.42, 0.7, 0.42, C.leaf, "SmoothPlastic", { solid = false, shadow = false })
	B.ball(
		m,
		at(x + 3, 4.99, 11.2),
		0.2,
		0.16,
		0.2,
		B.rgb(255, 150, 180),
		"SmoothPlastic",
		{ solid = false, shadow = false }
	)
	-- chair
	B.part(m, at(x, 2.5, 5.2), 2.2, 0.4, 2.2, C.black, "Fabric", { solid = false })
	B.part(m, at(x, 4.2, 4.2, 8), 2.1, 2.8, 0.34, C.black, "Fabric", { solid = false })
	B.pole(m, x, 0.5, 5.2, 1.8, 0.3, C.steel, "Metal", { solid = false })
	ceilingLight(m, x, 12, 7, 6, 1.4, false)
end

local function terminal(root)
	local m = B.group("Terminal", root)
	local x1, x2, z1, z2 = -74, -28, -18, 54
	local cx, cz, W, D = (x1 + x2) / 2, (z1 + z2) / 2, x2 - x1, z2 - z1
	local H = 15
	-- floor tiles in two tones
	B.part(m, at(cx, 0, cz), W, 0.8, D, C.floor, "CeramicTiles", { shadow = false })
	B.part(m, at(-62, 0.42, 34), 5, 0.04, 40, B.rgb(255, 216, 118), "CeramicTiles", { solid = false, shadow = false })
	B.part(m, at(-40, 0.42, 34), 5, 0.04, 40, B.rgb(255, 216, 118), "CeramicTiles", { solid = false, shadow = false })
	-- big tiles in two tones
	for ix = 0, 6 do
		for iz = 0, 11 do
			if (ix + iz) % 2 == 0 then
				B.part(
					m,
					at(x1 + 3.7 + ix * 6.4, 0.405, z1 + 3.2 + iz * 6),
					6.4,
					0.03,
					6,
					B.rgb(206, 228, 220),
					"SmoothPlastic",
					{ solid = false, shadow = false }
				)
			end
		end
	end
	-- a light ceiling
	B.part(m, at(cx, H - 0.05, cz), W - 1, 0.1, D - 1, C.white, "Concrete", { solid = false, shadow = false })
	-- west wall
	B.part(m, at(x1, H / 2, cz), 1.2, H, D, C.plaster, "Plaster")
	B.part(m, at(x1 + 0.66, 2, cz), 0.12, 3.2, D - 1, C.teal, "CeramicTiles", { solid = false, shadow = false })
	-- east wall: glazed towards the road
	B.part(m, at(x2, 1.8, cz), 1, 3.6, D, C.concrete, "Concrete")
	glazing(m, at(x2, 8, cz + 15.5, 0, 90, 0), 40, 8.8, 8, 2)
	glazing(m, at(x2, 8, -9, 0, 90, 0), 16, 8.8, 3, 2)
	B.part(m, at(x2, 8, 9.6), 1, 9, 12, C.concrete, "Concrete")
	B.part(m, at(x2, 13.7, cz), 1, 2.6, D, C.concrete, "Concrete")
	-- front (north): wide opening with glass on both sides
	glazing(m, at(-66, 7, z2), 16, 12.4, 3, 3)
	glazing(m, at(-36, 7, z2), 16, 12.4, 3, 3)
	B.part(m, at(-51, 13, z2), 14, 4, 0.6, C.navy, "Metal")
	B.sign(m, at(-51, 13, z2 + 0.36, 0, 180, 0), 13, 2.4, "ARRIVALS", { back = C.navy, depth = 0.08, glow = true })
	for _, dx in { -57.6, -44.4 } do
		B.part(m, at(dx, 5.6, z2), 0.8, 11, 0.9, C.steelDark, "Metal")
	end
	-- back (south, city side)
	B.part(m, at(-65.5, H / 2, z1), 17, H, 1.2, C.plaster, "Plaster")
	B.part(m, at(-36.5, H / 2, z1), 17, H, 1.2, C.plaster, "Plaster")
	B.part(m, at(-51, 12.8, z1), 12, 4.6, 1.2, C.plaster, "Plaster")
	B.sign(
		m,
		at(-51, 11.6, z1 + 0.68, 0, 180, 0),
		10,
		1.6,
		"TO THE CITY",
		{ back = B.rgb(44, 150, 104), depth = 0.08, glow = true }
	)
	B.sign(m, at(-51, 12.6, z1 - 0.68), 14, 2, "NORTH TERMINAL", { back = C.navy, depth = 0.08, glow = true })
	-- roof with parapet and skylights
	B.part(m, at(cx, H + 0.4, cz), W + 1.6, 0.8, D + 1.6, C.concreteDark, "Concrete")
	for _, side in { -1, 1 } do
		B.part(
			m,
			at(cx + side * (W / 2 + 0.5), H + 1.5, cz),
			0.8,
			1.6,
			D + 1.8,
			C.concreteLight,
			"Concrete",
			{ solid = false }
		)
		B.part(
			m,
			at(cx, H + 1.5, cz + side * (D / 2 + 0.5)),
			W + 1.8,
			1.6,
			0.8,
			C.concreteLight,
			"Concrete",
			{ solid = false }
		)
	end
	for _, z in { -6, 22, 40 } do
		B.part(m, at(-62, H + 1.6, z), 5, 1.8, 6, C.steel, "Metal", { solid = false })
		B.pole(m, -40, H + 0.8, z, 1.6, 3.4, C.steel, "Metal", { solid = false })
	end
	-- entrance canopy
	B.part(m, at(-51, 12, z2 + 5), 24, 0.6, 10, C.steelDark, "Metal", { solid = false })
	for _, dx in { -62, -40 } do
		B.pole(m, dx, 0, z2 + 9, 11.8, 0.6, C.steelDark, "Metal", { solid = true })
	end
	ceilingLight(m, -51, 11.6, z2 + 5, 8, 1.4, false)

	-- control line between the booths
	pedestrianBooth(m, -62, "A", C.teal, C.tealDark)
	pedestrianBooth(m, -40, "B", C.coral, C.coralDark)
	B.part(m, at(-71.6, 5, 12), 4.8, 9.2, 0.6, C.plaster, "Plaster")
	B.part(m, at(-30.6, 5, 12), 4.4, 9.2, 0.6, C.plaster, "Plaster")
	-- turnstiles in the aisle
	for _, dx in { -54.7, -51, -47.3 } do
		B.part(m, at(dx, 2.2, 8), 0.5, 3.6, 5, C.steel, "Metal", { solid = true })
		B.part(m, at(dx, 4.1, 8), 0.8, 0.2, 5.2, C.steelDark, "Metal", { solid = false })
		B.part(m, at(dx, 4.26, 10.2), 0.5, 0.1, 0.5, B.rgb(60, 210, 110), "Neon", { solid = false, shadow = false })
	end
	for _, dx in { -52.7, -49.3 } do
		P.gate(
			B.part(
				m,
				at(dx, 3, 8),
				2.6,
				3.4,
				0.14,
				C.glass,
				"Glass",
				{ alpha = 0.5, solid = true, shadow = false, name = "Turnstile" }
			)
		)
	end
	B.sign(
		m,
		at(-51, 9.6, 11.8, 0, 180, 0),
		5.6,
		2.2,
		"NO ENTRY\nWITHOUT STAMP",
		{ back = C.red, depth = 0.12, name = "StopSign" }
	)
	B.rod(
		m,
		V3.new(-53, 10.6, 11.8),
		V3.new(-53, 14.8, 11.8),
		0.14,
		C.steel,
		"Metal",
		{ solid = false, shadow = false }
	)
	B.rod(
		m,
		V3.new(-49, 10.6, 11.8),
		V3.new(-49, 14.8, 11.8),
		0.14,
		C.steel,
		"Metal",
		{ solid = false, shadow = false }
	)

	-- queue ropes (never block anyone)
	for _, bx in { -62, -40 } do
		for _, dx in { -2.8, 2.8 } do
			for index = 0, 5 do
				local z = 19 + index * 5
				B.pole(m, bx + dx, 0.4, z, 3.2, 0.24, C.steel, "Metal", { solid = false })
				B.pole(m, bx + dx, 0.4, z, 0.16, 1.2, C.steelDark, "Metal", { solid = false, shadow = false })
				if index < 5 then
					B.part(
						m,
						at(bx + dx, 3.3, z + 2.5),
						0.08,
						0.3,
						4.8,
						if bx == -62 then C.tealDark else C.coralDark,
						"Fabric",
						{ solid = false, shadow = false }
					)
				end
			end
		end
	end
	for _, z in { 24, 37, 50 } do
		P.bunting(m, V3.new(-73, 13.6, z), V3.new(-29, 13.6, z), 22, 1.1)
	end
	-- a travel poster: sun, hills and a lake, nobody's real country
	do
		local cf = at(-73.24, 8.4, 50, 0, 90, 0)
		local flat = { solid = false, shadow = false }
		B.part(m, cf, 6, 8, 0.1, C.white, "SmoothPlastic", { solid = false, shadow = false })
		B.part(m, cf * at(0, 0.8, 0.08), 5.4, 5.6, 0.06, B.rgb(255, 206, 150), "SmoothPlastic", flat)
		B.ball(
			m,
			cf * at(1, 1.9, 0.1),
			1.7,
			1.7,
			0.1,
			B.rgb(255, 120, 92),
			"SmoothPlastic",
			{ solid = false, shadow = false }
		)
		B.wedge(
			m,
			cf * at(-1.35, -0.3, 0.16, 0, 90, 0),
			0.06,
			3,
			2.7,
			C.tealDark,
			"SmoothPlastic",
			{ solid = false, shadow = false }
		)
		B.wedge(
			m,
			cf * at(1.35, -0.7, 0.16, 0, -90, 0),
			0.06,
			2.2,
			2.7,
			C.teal,
			"SmoothPlastic",
			{ solid = false, shadow = false }
		)
		B.part(
			m,
			cf * at(0, -1.7, 0.2),
			5.4,
			0.8,
			0.06,
			B.rgb(120, 196, 226),
			"SmoothPlastic",
			{ solid = false, shadow = false }
		)
		B.sign(
			m,
			cf * at(0, -3.1, 0.12, 0, 180, 0),
			5.2,
			1.2,
			"LAKE QUESSA",
			{ back = C.white, color = C.coralDark, depth = 0.06 }
		)
	end
	-- waiting area: benches, notice boards, plants, clock
	for index = 0, 2 do
		P.bench(m, -72, 24 + index * 9, -90)
	end
	for index = 0, 2 do
		P.bench(m, -30.4, 24 + index * 9, 90)
	end
	B.sign(
		m,
		at(-73.2, 8.4, 28, 0, -90, 0),
		8,
		5,
		"HAVE READY\nPASSPORT\nENTRY PERMIT",
		{ back = B.rgb(232, 230, 222), color = C.navy, depth = 0.1 }
	)
	B.sign(
		m,
		at(-73.2, 8.4, 40, 0, -90, 0),
		8,
		5,
		"WANTED\nSEE BULLETIN",
		{ back = B.rgb(226, 214, 184), color = C.red, depth = 0.1 }
	)
	for _, plant in { { -72, 50 }, { -30, 50 }, { -72, 17 } } do
		B.pole(m, plant[1], 0.4, plant[2], 1.6, 2, C.coral, "ClayRoofTiles", { solid = true })
		for index = 1, 4 do
			B.ball(
				m,
				at(
					plant[1] + math.cos(index * 1.6) * 0.6,
					3 + index * 0.4,
					plant[2] + math.sin(index * 1.6) * 0.6,
					20,
					index * 60,
					30
				),
				1.1,
				2.4,
				1.1,
				B.tint(C.leaf, 0.05),
				"Grass",
				{ solid = false }
			)
		end
	end
	for _, z in { 20, 32, 44 } do
		ceilingLight(m, -62, 14.7, z, 6, 1.6, false)
		ceilingLight(m, -40, 14.7, z, 6, 1.6, false)
	end
	for _, x in { -64, -51, -38 } do
		ceilingLight(m, x, 14.7, -8, 5, 1.6, false)
	end
	for index = 0, 5 do -- beams
		B.part(m, at(cx, 14.6, -14 + index * 13), W - 2, 0.7, 0.8, C.concreteLight, "Concrete", { solid = false })
	end
	-- behind the booths: holding room on the left, customs tables on the right
	B.part(m, at(-57, 5, -14.9), 0.5, 9.2, 5.2, C.plaster, "Plaster")
	B.part(m, at(-57, 5, -4.1), 0.5, 9.2, 7.2, C.plaster, "Plaster")
	B.part(m, at(-57, 8.8, -10), 0.5, 1.6, 4.6, C.plaster, "Plaster")
	B.part(m, at(-65.4, 5, -0.6), 16.8, 9.2, 0.5, C.plaster, "Plaster")
	B.sign(m, at(-56.7, 8.8, -10, 0, -90, 0), 6, 1.4, "HOLDING ROOM", { back = C.red, depth = 0.08 })
	for _, z in { -13, -5 } do
		B.part(m, at(-35, 3, z), 8, 0.3, 3.4, C.steel, "Metal", { solid = true })
		for _, dx in { -3.6, 3.6 } do
			B.part(m, at(-35 + dx, 1.7, z), 0.3, 2.6, 3, C.steelDark, "Metal", { solid = false })
		end
	end
	B.part(m, at(-36, 4, -13), 2.6, 1.8, 1.6, B.rgb(210, 120, 76), "Leather", { solid = false })
	B.part(m, at(-33, 3.9, -5), 2.2, 1.6, 1.4, B.rgb(96, 132, 190), "Fabric", { solid = false })
	P.camera(m, -51, 13.6, 51, 180)
	P.camera(m, -29.5, 13, 14, 60)
end

local function headquarters(root)
	local m = B.group("Headquarters", root)
	local x1, x2, z1, z2 = 28, 74, -34, 26
	local cx, cz, W, D = (x1 + x2) / 2, (z1 + z2) / 2, x2 - x1, z2 - z1
	local H = 14
	local brick = B.rgb(214, 126, 100)
	B.part(m, at(cx, 0, cz), W, 0.8, D, B.rgb(232, 226, 214), "Concrete", { shadow = false })
	-- outside walls
	local function wallX(z, from, to, y1, y2)
		B.part(m, at((from + to) / 2, (y1 + y2) / 2, z), to - from, y2 - y1, 1, brick, "Brick")
	end
	local function wallZ(x, from, to, y1, y2)
		B.part(m, at(x, (y1 + y2) / 2, (from + to) / 2), 1, y2 - y1, to - from, brick, "Brick")
	end
	wallX(z2, x1, x2, 0.4, H)
	wallZ(x2, z1, z2, 0.4, H)
	-- city side: door at x = 44..52
	wallX(z1, x1, 44, 0.4, H)
	wallX(z1, 52, x2, 0.4, H)
	wallX(z1, 44, 52, 9.4, H)
	-- road side: door at z = -24..-17
	wallZ(x1, z1, -24, 0.4, H)
	wallZ(x1, -17, -2, 0.4, 4)
	wallZ(x1, -17, -2, 10, H)
	wallZ(x1, -2, z2, 0.4, H)
	wallZ(x1, -24, -17, 9.4, H)
	B.part(m, at(x1, 7, -9.5), 0.16, 6, 15, C.glass, "Glass", { alpha = 0.6, solid = true, shadow = false })
	for index = 0, 3 do
		B.part(m, at(x1, 7, -17 + index * 5), 0.4, 6, 0.3, C.steelDark, "Metal", { solid = false })
	end
	B.sign(m, at(x1 - 0.6, 11.8, -13, 0, 90, 0), 16, 2.2, "BORDER GUARD", { back = C.navy, depth = 0.14, glow = true })
	B.sign(m, at(48, 11.6, z1 - 0.6), 9, 1.8, "GUARDS ONLY", { back = C.navy, depth = 0.14, glow = true })
	-- the side travelers see: pilasters, barred windows, emblem
	B.part(m, at(cx, 1.2, z2 + 0.7), W + 1, 2.4, 0.5, C.concreteDark, "Concrete", { solid = false })
	for index = 0, 5 do
		B.part(
			m,
			at(x1 + 1 + index * 8.8, 7, z2 + 0.7),
			1.6,
			13,
			0.5,
			brick:Lerp(C.black, 0.12),
			"Brick",
			{ solid = false }
		)
	end
	for index = 0, 4 do
		local x = x1 + 5.4 + index * 8.8
		if index ~= 2 then
			B.part(m, at(x, 8, z2 + 0.56), 4.6, 4, 0.2, C.concreteLight, "Concrete", { solid = false, shadow = false })
			B.part(
				m,
				at(x, 8, z2 + 0.7),
				3.8,
				3.2,
				0.12,
				C.glassDark,
				"Glass",
				{ solid = false, shadow = false, reflect = 0.15 }
			)
			for bar = -2, 2 do
				B.part(
					m,
					at(x + bar * 0.8, 8, z2 + 0.86),
					0.14,
					3.4,
					0.14,
					C.black,
					"Metal",
					{ solid = false, shadow = false }
				)
			end
		end
	end
	B.sign(m, at(cx, 8.4, z2 + 0.8, 0, 180, 0), 6.4, 5, "BORDER\nGUARD", { back = C.navy, depth = 0.2, glow = true })
	for index = 0, 6 do
		B.part(
			m,
			at(x2 + 0.7, 7, z1 + 3 + index * 9),
			0.5,
			13,
			1.6,
			brick:Lerp(C.black, 0.12),
			"Brick",
			{ solid = false }
		)
	end
	-- plinth and cornice
	for _, f in { { cx, z2 + 0.6, W + 1.4, 0.4 }, { cx, z1 - 0.6, W + 1.4, 0.4 } } do
		B.part(m, at(f[1], H - 0.4, f[2]), f[3], 0.8, f[4], C.concreteLight, "Concrete", { solid = false })
	end
	B.part(m, at(cx, H + 0.4, cz), W + 1.4, 0.8, D + 1.4, C.concreteDark, "Concrete")
	B.part(m, at(cx, H + 1.4, z2 + 0.4), W + 1.6, 1.4, 0.8, C.concreteLight, "Concrete", { solid = false })
	B.part(m, at(cx, H + 1.4, z1 - 0.4), W + 1.6, 1.4, 0.8, C.concreteLight, "Concrete", { solid = false })
	B.part(m, at(x1 - 0.4, H + 1.4, cz), 0.8, 1.4, D + 1.6, C.concreteLight, "Concrete", { solid = false })
	B.part(m, at(x2 + 0.4, H + 1.4, cz), 0.8, 1.4, D + 1.6, C.concreteLight, "Concrete", { solid = false })
	-- roof: antennas and air conditioning
	B.part(m, at(60, H + 2.2, 10), 8, 3, 5, C.steel, "Metal", { solid = false })
	for index = 0, 3 do
		B.part(
			m,
			at(57 + index * 2, H + 2.2, 7.44),
			1.4,
			2.2,
			0.1,
			C.black,
			"DiamondPlate",
			{ solid = false, shadow = false }
		)
	end
	B.pole(m, 40, H + 0.8, 8, 22, 0.34, C.steel, "Metal", { solid = false })
	for index = 1, 5 do
		B.rod(
			m,
			V3.new(38.6, H + 6 + index * 3, 8),
			V3.new(41.4, H + 6 + index * 3, 8),
			0.12,
			C.steel,
			"Metal",
			{ solid = false, shadow = false }
		)
	end
	B.ball(m, at(48, H + 4, 14, 40), 5, 5, 1.2, C.white, "SmoothPlastic", { solid = false })
	-- operations room (city side half)
	for _, p in { { 38, -26 }, { 52, -26 }, { 66, -26 }, { 38, -8 }, { 52, -8 }, { 66, -8 } } do
		ceilingLight(m, p[1], 13.6, p[2], 6, 1.6, false)
	end
	B.part(m, at(cx, 7, 2), W - 1, 13.2, 0.8, C.plaster, "Plaster") -- partition to the cells
	-- lockers
	for index = 0, 8 do
		local z = -30 + index * 2.4
		B.part(m, at(72.4, 4.4, z), 2, 8, 2.3, B.tint(B.rgb(104, 160, 200), 0.02), "Metal", { solid = true })
		B.part(m, at(71.36, 6.6, z), 0.06, 1, 1.4, C.black, "DiamondPlate", { solid = false, shadow = false })
		B.part(m, at(71.3, 4.4, z + 0.8), 0.12, 0.7, 0.14, C.steel, "Metal", { solid = false, shadow = false })
	end
	-- armoury wall
	B.part(m, at(60, 6, 1.3), 18, 7, 0.3, B.rgb(90, 112, 138), "Metal", { solid = false })
	for index = 0, 6 do
		B.part(m, at(53 + index * 2.3, 6, 1), 0.3, 4.4, 0.3, C.black, "Metal", { solid = false, shadow = false })
		B.part(
			m,
			at(53 + index * 2.3, 4.8, 0.96),
			0.5,
			1.2,
			0.34,
			C.steelDark,
			"Metal",
			{ solid = false, shadow = false }
		)
	end
	B.sign(m, at(60, 10.4, 1.44), 8, 1.4, "ARMOURY", { back = C.black, color = C.amber, depth = 0.08 })
	-- briefing table, map and chairs
	B.part(m, at(48, 3.2, -14), 13, 0.4, 6, C.wood, "Wood", { solid = true })
	for _, dx in { -5.6, 5.6 } do
		B.part(m, at(48 + dx, 1.8, -14), 0.6, 2.8, 5, C.steelDark, "Metal", { solid = false })
	end
	B.part(m, at(48, 3.44, -14), 6, 0.06, 4, B.rgb(198, 204, 186), "SmoothPlastic", { solid = false, shadow = false })
	for index = 0, 3 do
		B.part(m, at(43.5 + index * 3, 2.2, -18.6), 1.8, 0.3, 1.8, C.black, "Fabric", { solid = false })
		B.part(m, at(43.5 + index * 3, 3.6, -19.5), 1.8, 2.4, 0.3, C.black, "Fabric", { solid = false })
	end
	-- wall of monitors
	for col = 0, 3 do
		for row = 0, 1 do
			B.part(
				m,
				at(33 + col * 4.2, 6 + row * 2.8, 1.4),
				3.9,
				2.5,
				0.3,
				C.black,
				"SmoothPlastic",
				{ solid = false }
			)
			B.part(
				m,
				at(33 + col * 4.2, 6 + row * 2.8, 1.22),
				3.6,
				2.2,
				0.06,
				B.pick({ B.rgb(44, 84, 104), B.rgb(60, 98, 84), B.rgb(38, 60, 86) }),
				"Neon",
				{ solid = false, shadow = false }
			)
		end
	end
	B.part(m, at(39, 3, -2), 16, 0.3, 3, B.rgb(204, 148, 98), "Metal", { solid = true })
	-- cells
	B.part(m, at(cx, 0.44, 14), W - 1, 0.06, 23, B.rgb(206, 202, 194), "Concrete", { solid = false, shadow = false })
	for index = 0, 2 do
		local x = 36 + index * 14
		ceilingLight(m, x, 13.6, 14, 3, 3, false)
		B.part(m, at(x + 7, 7, 14), 0.8, 13.2, 23, C.concrete, "Concrete")
		B.part(m, at(x - 3, 2, 23), 6.4, 0.5, 3.4, C.steel, "Metal", { solid = false })
		B.part(m, at(x - 3, 2.5, 23), 6.2, 0.5, 3.2, B.rgb(150, 180, 210), "Fabric", { solid = false })
		B.pole(m, x + 4.6, 0.4, 23.4, 2, 1.5, C.concreteLight, "SmoothPlastic", { solid = false })
		-- bars
		for bar = 0, 11 do
			B.pole(m, x - 6 + bar * 1.1, 0.4, 3.2, 10, 0.24, C.steelDark, "Metal", { solid = false, shadow = false })
		end
		B.part(m, at(x, 5.4, 3.2), 13, 10, 0.3, C.steelDark, "Metal", { alpha = 1, solid = true, shadow = false })
		B.part(m, at(x, 5.6, 3.2), 13, 0.3, 0.4, C.steelDark, "Metal", { solid = false, shadow = false })
	end
end

return function(root)
	road(root)
	cityWall(root)
	tower(root, -100, -6)
	tower(root, 100, -6)
	gateTowers(root)
	canopy(root)
	terminal(root)
	headquarters(root)
end
