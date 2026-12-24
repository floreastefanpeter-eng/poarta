--!nocheck
-- The land in front of the gate: approach road, bus stop, camp, lorry park.

local B = require("./lib")
local P = require("./props")
local C = B.C
local V3 = B.roblox.Vector3
local at = B.at

return function(root, placeVehicle)
	local m = B.group("Outside", root)
	-- meadow and dirt shoulders
	B.part(m, at(0, -1.1, 160), 520, 1.8, 330, C.grass, "Grass", { shadow = false })
	B.part(m, at(0, -0.62, 55), 420, 1, 122, B.rgb(150, 202, 112), "Grass", { shadow = false })
	B.part(m, at(-58, -0.5, 176), 62, 1, 90, B.rgb(150, 202, 112), "Grass", { shadow = false })
	-- trodden ground in the camp
	B.part(m, at(-95, -0.6, 130), 46, 1.02, 64, B.rgb(232, 208, 160), "Ground", { shadow = false })
	-- the way from the bus to the hall
	B.part(m, at(-36, -0.08, 127), 9, 0.9, 58, C.paving, "Pavement", { shadow = false })
	for index = 0, 5 do
		P.flowers(m, -43.5 - (index % 2) * 3, 106 + index * 9, 7, 1.8, 0)
	end
	for index = 0, 4 do
		P.flowers(m, -86 + index * 3.4, 62 + index * 7, 7, 2, -0.1)
	end
	for _ = 1, 26 do
		local side = if B.rand() < 0.5 then -1 else 1
		P.flowers(m, side * B.rand(110, 180), B.rand(16, 120), 6, 2.4, -0.15)
	end
	for _, z in { 62, 76, 90 } do
		P.planter(m, -71.5, z, 2.6, 8, 0.4)
	end
	P.planter(m, -62, 95.4, 10, 2.4, 0.4)
	P.flag(m, -69, 57.6, 21, 0.3, C.teal)
	P.flag(m, -33, 57.6, 21, 0.3, C.coral)
	P.bunting(m, V3.new(-68.8, 16.6, 57.6), V3.new(-51, 14.6, 60), 11, 0.7)
	P.bunting(m, V3.new(-51, 14.6, 60), V3.new(-33.2, 16.6, 57.6), 11, 0.7)
	-- shade along the wall and beside the hall
	for _, t in
		{
			{ -84, 26, 1.3 },
			{ -96, 44, 1.1 },
			{ -88, 78, 1.2 },
			{ -110, 22, 1.5 },
			{ -80, 96, 1 },
			{ 122, 24, 1.3 },
			{ 134, 52, 1.2 },
		}
	do
		P.tree(m, t[1], t[2], t[3], -0.1)
	end
	for index = 0, 9 do
		P.bush(m, -82 - index * 6.2, 7, B.rand(0.9, 1.3))
		P.bush(m, 82 + index * 6.2, 7, B.rand(0.9, 1.3))
	end
	B.part(m, at(66, -0.45, 150), 78, 1, 130, C.asphaltNew, "Asphalt", { shadow = false })
	-- forecourt of the terminal
	B.part(m, at(-51, -0.05, 76), 46, 0.9, 44, C.paving, "Pavement", { shadow = false })
	for index = 0, 6 do
		P.bollard(m, -29, 58 + index * 6)
	end

	-- bus stop: travelers arrive here
	local s = B.group("BusStop", m)
	B.part(s, at(-36, 0, 178), 14, 0.8, 44, C.paving, "Pavement", { shadow = false })
	for _, z in { 168, 178, 188 } do
		B.pole(s, -41.6, 0.4, z, 9.6, 0.4, C.steelDark, "Metal", { solid = true })
	end
	B.part(s, at(-41.8, 5.4, 178), 0.16, 7, 20, C.glass, "Glass", { alpha = 0.6, solid = true, shadow = false })
	B.part(s, at(-38.6, 10.2, 178, 0, 0, 4), 8.4, 0.4, 23, C.teal, "Metal", { solid = false })
	P.bench(s, -40, 174, -90)
	P.bench(s, -40, 182, -90)
	B.sign(s, at(-41.6, 6, 191.4, 0, -90, 0), 4, 6, "BUS\nNORTH\nGATE", { back = C.navy, depth = 0.2 })
	P.bin(s, -38, 192)
	placeVehicle(s, "Bus", at(-25.4, 0.1, 182, 0, 0, 0), nil)

	-- lorry park and containers
	for index = 0, 6 do
		B.part(
			m,
			at(50 + index * 7.6, 0.08, 104),
			0.3,
			0.04,
			26,
			C.paintWhite,
			"SmoothPlastic",
			{ solid = false, shadow = false }
		)
	end
	placeVehicle(m, "BoxTruck", at(53.8, 0.05, 106), B.rgb(74, 134, 196))
	placeVehicle(m, "Van", at(69, 0.05, 104), B.rgb(250, 246, 236))
	placeVehicle(m, "Sedan", at(76.6, 0.05, 102), B.rgb(240, 190, 96))
	placeVehicle(m, "Hatchback", at(91.8, 0.05, 102), B.rgb(216, 78, 74))
	P.container(m, 54, 0, 166, 4, B.rgb(228, 108, 84), "OSTRA LINE")
	P.container(m, 66, 0, 168, -3, B.rgb(78, 160, 180), "NORDSEE CARGO")
	P.container(m, 60, 8.8, 167, 1, B.rgb(250, 196, 84), nil)
	P.container(m, 86, 0, 160, 92, B.rgb(124, 176, 116), "BELMAR FREIGHT")
	P.container(m, 84, 0, 186, 80, B.rgb(170, 158, 206), nil)
	for index = 0, 5 do
		P.crate(m, 46 + (index % 3) * 4.4, 0, 140 + math.floor(index / 3) * 5, 3.6, index * 13)
	end
	P.barrel(m, 62, 0, 144, B.rgb(76, 138, 186))
	P.barrel(m, 64.4, 0, 145, B.rgb(240, 146, 84))
	P.barrel(m, 63, 0, 147.2, B.rgb(76, 138, 186))
	P.chainFence(m, 30, 58, 30, 88, 9)
	P.chainFence(m, 30, 58, 74, 58, 9)
	P.chainFence(m, 106, 58, 106, 214, 9)
	P.chainFence(m, 74, 58, 106, 58, 9)

	-- camp of the people who have been waiting for days
	local c = B.group("Camp", m)
	local cloths = { B.rgb(120, 190, 150), B.rgb(250, 200, 100), B.rgb(104, 164, 214), B.rgb(238, 126, 104) }
	for index, t in { { -86, 118, 10 }, { -100, 134, 60 }, { -84, 146, -20 }, { -112, 112, 90 }, { -104, 158, 30 } } do
		local cf = at(t[1], 0, t[2], 0, t[3], 0)
		local cloth = cloths[(index - 1) % #cloths + 1]
		for _, side in { -1, 1 } do
			B.part(
				c,
				cf * at(side * 2.5, 3.2, 0, 0, 0, side * 38),
				0.2,
				8,
				11,
				B.tint(cloth, 0.03),
				"Fabric",
				{ solid = true }
			)
		end
		B.part(c, cf * at(0, 6.3, 0), 0.24, 0.24, 11.6, C.wood, "Wood", { solid = false })
		B.part(c, cf * at(0, 0.2, 0), 8, 0.2, 10, B.rgb(190, 168, 136), "Fabric", { solid = false, shadow = false })
		B.part(c, cf * at(-1.4, 0.7, 0), 2.6, 0.7, 6.6, cloths[index % #cloths + 1], "Fabric", { solid = false })
	end
	for index = 0, 7 do
		local a = index * math.pi / 4
		B.ball(
			c,
			at(-95 + math.cos(a) * 2, 0.3, 125 + math.sin(a) * 2, 0, index * 40, 0),
			1.2,
			0.9,
			1,
			B.tint(C.concreteDark, 0.04),
			"Rock",
			{ solid = false }
		)
	end
	for index = 0, 2 do
		B.part(c, at(-95, 0.6, 125, 0, index * 60, 12), 0.5, 0.5, 3, C.bark, "Wood", { solid = false })
	end
	local fire = B.part(
		c,
		at(-95, 1, 125),
		0.8,
		0.6,
		0.8,
		B.rgb(255, 130, 40),
		"Neon",
		{ solid = false, shadow = false, name = "Campfire", tags = { "Campfire" } }
	)
	B.light(fire, "PointLight", { Range = 22, Brightness = 2.4, Color = B.rgb(255, 156, 74) })
	for _, p in { { -91, 129 }, { -99.6, 122 }, { -90, 121 } } do
		B.rod(
			c,
			V3.new(p[1] - 2, 0.7, p[2] - 1),
			V3.new(p[1] + 2, 0.7, p[2] + 1),
			1.2,
			C.bark,
			"Wood",
			{ solid = false }
		)
	end

	-- approach: chicane, floodlights, signs
	P.jersey(m, 21.8, 92, 90, true)
	P.jersey(m, 21.8, 101, 90, true)
	for _, z in { 84, 118, 152 } do
		P.jersey(m, -21.8, z, 90, false)
	end
	P.jersey(m, 34, 96, 15, false)
	P.jersey(m, -34, 104, -12, false)
	P.jersey(m, -6, 262, 0, true)
	P.jersey(m, 8, 262, 0, true)
	P.jersey(m, -16, 264, 8, true)
	P.jersey(m, 18, 264, -8, true)
	P.floodMast(m, -26.5, 64, -120)
	P.floodMast(m, 27, 72, 130)
	P.floodMast(m, 40, 128, -150)
	for index = 0, 4 do
		P.streetLamp(m, 23.6, 116 + index * 32, -4)
		P.streetLamp(m, -23.6, 132 + index * 32, 4)
	end
	P.roadSign(m, 24.4, 214, 180, "VARDENA\nNORTH GATE 200 m", C.navy, C.white, 9, 4)
	P.roadSign(m, 24.4, 150, 180, "SLOW\n20", C.white, C.red, 4, 4)
	P.roadSign(m, 24.4, 74, 180, "HAVE DOCUMENTS\nREADY", C.amber, C.black, 7, 3)
	P.roadSign(m, -24.4, 126, 180, "← PASSENGERS", C.navy, C.white, 8, 2)

	-- billboard
	local bx, bz = -70, 214
	for _, dx in { -9, 9 } do
		B.pole(m, bx + dx, 0, bz, 22, 0.9, C.steelDark, "Metal", { solid = true })
	end
	B.sign(
		m,
		at(bx, 17, bz, 0, 150, 0),
		26,
		11,
		"A SAFE CITY\nSTARTS WITH AN\nHONEST ANSWER",
		{ back = B.rgb(255, 224, 150), color = C.navy, depth = 0.6, distance = 500, ppi = 24, font = "Merriweather" }
	)

	P.utilityPoles(m, { { 118, 240 }, { 118, 190 }, { 118, 140 }, { 118, 90 }, { 118, 40 } })

	-- trees thin out towards the gate (the guards want a clear view)
	for _ = 1, 46 do
		local x = B.rand(-230, 230)
		local z = B.rand(110, 300)
		local clear = math.abs(x) < 34 or (x > 28 and x < 110 and z < 218) or (x < -28 and x > -118 and z < 226)
		if not clear then
			if B.rand() < 0.55 then
				P.pine(m, x, z, B.rand(0.9, 1.6), -0.3)
			else
				P.tree(m, x, z, B.rand(1, 1.5), -0.3)
			end
		end
	end
	for _ = 1, 26 do
		local x, z = B.rand(-200, 200), B.rand(24, 290)
		if math.abs(x) > 122 then
			P.bush(m, x, z, B.rand(0.8, 1.5))
		end
	end
	for _ = 1, 24 do
		local x, z = B.rand(-205, 205), B.rand(12, 290)
		if math.abs(x) > 112 then
			local s = B.rand(1.2, 4)
			B.ball(
				m,
				at(x, s * 0.15 - 0.3, z, B.rand(0, 30), B.rand(0, 180), B.rand(0, 30)),
				s * 1.4,
				s,
				s * 1.2,
				B.tint(B.rgb(200, 196, 188), 0.05),
				"Rock",
				{ solid = false }
			)
		end
	end
end
