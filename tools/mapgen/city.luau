--!nocheck
-- The city behind the wall. Streets: Main Street along Z, Market Street at
-- z = -125, Station Street at z = -215, the town hall closing the view.

local B = require("./lib")
local P = require("./props")
local C = B.C
local V3 = B.roblox.Vector3
local at = B.at

local PLASTERS = {
	B.rgb(250, 214, 140), -- butter
	B.rgb(244, 172, 140), -- peach
	B.rgb(166, 212, 190), -- mint
	B.rgb(248, 232, 204), -- cream
	B.rgb(236, 146, 126), -- salmon
	B.rgb(158, 198, 222), -- sky
	B.rgb(240, 196, 204), -- rose
}
local BRICKS = { B.rgb(204, 116, 92), B.rgb(188, 104, 88), B.rgb(218, 138, 104) }
local ROOFS = { B.rgb(214, 104, 76), B.rgb(188, 88, 74), B.rgb(96, 116, 142) }
local AWNINGS = { B.rgb(224, 82, 76), B.rgb(64, 160, 130), B.rgb(66, 122, 188), B.rgb(248, 176, 62) }

-- One facade element: frame, glass, sill, sometimes shutters or a lit room.
local function window(m, cf, w, h, frame, lit, shutters)
	B.part(m, cf * at(0, 0, -0.06), w + 0.5, h + 0.5, 0.3, frame, "Plaster", { solid = false, shadow = false })
	local glass = B.part(
		m,
		cf * at(0, 0, -0.2),
		w,
		h,
		0.12,
		if lit then B.rgb(255, 206, 134) else C.glassDark,
		if lit then "Neon" else "Glass",
		{
			solid = false,
			shadow = false,
			reflect = if lit then nil else 0.18,
			name = if lit then "LitWindow" else "Window",
			tags = if lit then { "LitWindow" } else nil,
		}
	)
	B.part(m, cf * at(0, 0, -0.28), 0.14, h, 0.08, frame, "Wood", { solid = false, shadow = false })
	B.part(m, cf * at(0, h * 0.16, -0.28), w, 0.14, 0.08, frame, "Wood", { solid = false, shadow = false })
	B.part(m, cf * at(0, -h / 2 - 0.3, -0.36), w + 0.9, 0.24, 0.8, C.concreteLight, "Concrete", { solid = false })
	if shutters then
		for _, side in { -1, 1 } do
			B.part(
				m,
				cf * at(side * (w * 0.75 + 0.2), 0, -0.24),
				w * 0.46,
				h + 0.2,
				0.14,
				shutters,
				"WoodPlanks",
				{ solid = false, shadow = false }
			)
		end
	end
	return glass
end

-- opts: floors, color, material, shop (text), awning, roof ("flat" | "gable"), door
-- `cf`: middle of the front edge on the ground, looking out of the building.
local function building(root, cf, width, depth, opts)
	local m = B.group(opts.name or "Building", root)
	local floors = opts.floors
	local ground = 13
	local storey = 10.5
	local H = ground + (floors - 1) * storey
	local body = cf * at(0, H / 2, depth / 2)
	local color = opts.color
	B.part(m, body, width, H, depth, color, opts.material or "Plaster", { solid = true })
	-- base, floor bands, cornice, corner quoins
	B.part(m, cf * at(0, 1, -0.1), width + 0.3, 2, 0.6, C.concreteDark, "Concrete", { solid = false })
	B.part(m, cf * at(0, ground - 0.4, -0.2), width + 0.4, 0.9, 0.9, C.concreteLight, "Concrete", { solid = false })
	for f = 2, floors - 1 do
		B.part(
			m,
			cf * at(0, ground + (f - 1) * storey - 0.3, -0.1),
			width + 0.2,
			0.34,
			0.5,
			C.concreteLight,
			"Concrete",
			{ solid = false, shadow = false }
		)
	end
	B.part(m, cf * at(0, H - 0.2, -0.3), width + 0.8, 1, 1.2, C.concreteLight, "Concrete", { solid = false })
	B.part(
		m,
		cf * at(0, H - 1, -0.1),
		width + 0.3,
		0.6,
		0.7,
		C.concreteLight,
		"Concrete",
		{ solid = false, shadow = false }
	)
	for _, side in { -1, 1 } do
		B.part(
			m,
			cf * at(side * (width / 2 - 0.5), H / 2, -0.08),
			1.2,
			H,
			0.4,
			color:Lerp(C.white, 0.14),
			opts.material or "Plaster",
			{ solid = false, shadow = false }
		)
	end

	-- upper windows
	local columns = math.max(2, math.floor((width - 3) / 7))
	local spacing = (width - 4) / columns
	local shutters = if opts.shutters then opts.shutters else nil
	for f = 2, floors do
		for c = 1, columns do
			local x = -width / 2 + 2 + (c - 0.5) * spacing
			local wcf = cf * at(x, ground + (f - 2) * storey + storey * 0.5, 0)
			window(m, wcf, 2.9, 5.4, color:Lerp(C.white, 0.45), B.rand() < 0.3, shutters)
			if opts.balconies and f == 2 and c % 2 == 0 then
				B.part(m, wcf * at(0, -3.4, -1.5), 5.4, 0.4, 3, C.concreteLight, "Concrete", { solid = false })
				B.part(m, wcf * at(0, -1.6, -2.9), 5.4, 0.16, 0.16, C.black, "Metal", { solid = false, shadow = false })
				for bar = -4, 4 do
					B.part(
						m,
						wcf * at(bar * 0.64, -2.4, -2.9),
						0.09,
						1.7,
						0.09,
						C.black,
						"Metal",
						{ solid = false, shadow = false }
					)
				end
			end
			-- air conditioner here and there
			if not shutters and B.rand() < 0.14 then
				B.part(m, wcf * at(0, -4, -0.8), 2.2, 1.5, 1.2, C.concreteLight, "Metal", { solid = false })
				B.part(
					m,
					wcf * at(0, -4, -1.44),
					1.4,
					1.1,
					0.06,
					C.steelDark,
					"DiamondPlate",
					{ solid = false, shadow = false }
				)
			end
		end
	end

	-- ground floor: shop front or plain windows and a door
	if opts.shop then
		local frame = opts.awning or C.steelDark
		B.part(m, cf * at(0, 5.6, -0.3), width - 3, 9.6, 0.5, frame:Lerp(C.black, 0.45), "Wood", { solid = false })
		local bays = math.max(2, math.floor(width / 9))
		local bay = (width - 4) / bays
		local doorBay = math.ceil(bays / 2)
		for index = 1, bays do
			local x = -width / 2 + 2 + (index - 0.5) * bay
			if index == doorBay then
				B.part(
					m,
					cf * at(x, 4.8, -0.6),
					4.4,
					8.6,
					0.24,
					frame:Lerp(C.black, 0.2),
					"Wood",
					{ solid = false, name = "Door" }
				)
				B.part(
					m,
					cf * at(x, 5.6, -0.74),
					3.2,
					5.4,
					0.1,
					B.rgb(255, 214, 150),
					"Neon",
					{ solid = false, shadow = false, name = "LitWindow", tags = { "LitWindow" } }
				)
				B.part(
					m,
					cf * at(x + 1.7, 4.4, -0.84),
					0.16,
					1.2,
					0.2,
					C.amber,
					"Metal",
					{ solid = false, shadow = false }
				)
				B.part(m, cf * at(x, 0.5, -1.6), 6, 0.5, 2.6, C.concreteLight, "Concrete", { solid = false })
			else
				local lit = B.part(
					m,
					cf * at(x, 5.8, -0.6),
					bay - 1.2,
					6.6,
					0.14,
					B.rgb(255, 220, 164),
					"Neon",
					{ solid = false, shadow = false, name = "LitWindow", tags = { "LitWindow" } }
				)
				B.part(
					m,
					cf * at(x, 5.8, -0.72),
					bay - 1.2,
					6.6,
					0.1,
					C.glass,
					"Glass",
					{ alpha = 0.45, solid = false, shadow = false, reflect = 0.1 }
				)
				B.part(
					m,
					cf * at(x, 5.8, -0.8),
					0.16,
					6.6,
					0.14,
					frame:Lerp(C.black, 0.3),
					"Wood",
					{ solid = false, shadow = false }
				)
				-- goods in the window
				for item = 0, 2 do
					B.part(
						m,
						cf * at(x - bay * 0.28 + item * bay * 0.28, 3.2, -0.76),
						B.rand(0.8, 1.4),
						B.rand(0.8, 2),
						0.16,
						B.pick(AWNINGS),
						"Fabric",
						{ solid = false, shadow = false }
					)
				end
				if index == 1 or index == bays then
					B.light(lit, "SurfaceLight", {
						Face = B.roblox.Enum.NormalId.Front,
						Angle = 110,
						Range = 15,
						Brightness = 1.1,
						Color = C.warm,
					}, true)
				end
			end
		end
		B.sign(
			m,
			cf * at(0, 11, -0.62),
			width - 5,
			1.7,
			opts.shop,
			{ back = frame, depth = 0.24, color = B.rgb(238, 226, 200), font = "Merriweather" }
		)
		if opts.awning then
			local stripes = math.floor((width - 3) / 2)
			local sw = (width - 3) / stripes
			for index = 1, stripes do
				B.part(
					m,
					cf * at(-width / 2 + 1.5 + (index - 0.5) * sw, 9.3, -2.4, -20),
					sw,
					0.16,
					4.2,
					if index % 2 == 0 then B.rgb(255, 250, 238) else opts.awning,
					"Fabric",
					{ solid = false }
				)
				B.part(
					m,
					cf * at(-width / 2 + 1.5 + (index - 0.5) * sw, 8.3, -4.3),
					sw,
					0.7,
					0.1,
					if index % 2 == 0 then B.rgb(255, 250, 238) else opts.awning,
					"Fabric",
					{ solid = false, shadow = false }
				)
			end
		end
	else
		local bays = math.max(2, math.floor((width - 3) / 7))
		local bay = (width - 4) / bays
		local doorBay = math.ceil(bays / 2)
		for index = 1, bays do
			local x = -width / 2 + 2 + (index - 0.5) * bay
			if index == doorBay then
				B.part(m, cf * at(x, 4.6, -0.2), 5, 9, 0.7, C.concreteLight, "Concrete", { solid = false })
				B.part(
					m,
					cf * at(x, 4.4, -0.5),
					3.8,
					8,
					0.3,
					opts.door or B.rgb(150, 96, 66),
					"Wood",
					{ solid = false, name = "Door" }
				)
				B.part(
					m,
					cf * at(x + 1.4, 4, -0.7),
					0.24,
					0.24,
					0.24,
					C.amber,
					"Metal",
					{ solid = false, shadow = false }
				)
				B.part(m, cf * at(x, 0.5, -1.4), 5.6, 0.6, 2.2, C.concreteLight, "Concrete", { solid = false })
			else
				window(m, cf * at(x, 6.6, 0), 2.9, 5.2, color:Lerp(C.white, 0.45), B.rand() < 0.25, shutters)
			end
		end
	end

	-- a few windows on the bare side walls
	for _, side in { -1, 1 } do
		for f = 2, floors do
			for _, d in { 0.3, 0.7 } do
				if B.rand() < 0.75 then
					window(
						m,
						cf * at(side * width / 2, ground + (f - 2) * storey + storey * 0.5, depth * d, 0, -side * 90, 0),
						2.6,
						5,
						color:Lerp(C.white, 0.45),
						B.rand() < 0.25,
						nil
					)
				end
			end
		end
	end

	-- drain pipe
	B.pole(m, 0, 0, 0, H - 1, 0.4, C.steel, "Metal", { solid = false, shadow = false }).CFrame = cf
		* at(width / 2 - 1.5, H / 2, -0.4, 0, 0, 90)

	-- roof
	if opts.roof == "gable" then
		local tone = B.pick(ROOFS)
		local rise = depth * 0.34
		local half = depth / 2 + 1
		local slope = math.deg(math.atan2(rise, half))
		local length = math.sqrt(rise * rise + half * half)
		for _, side in { -1, 1 } do
			B.part(
				m,
				cf * at(0, H + rise / 2 + 0.3, depth / 2 + side * half / 2, side * slope),
				width + 1.6,
				0.6,
				length,
				tone,
				"ClayRoofTiles",
				{ solid = false }
			)
		end
		for _, side in { -1, 1 } do
			local x = side * (width / 2 - 0.6)
			B.wedge(
				m,
				cf * at(x, H + rise / 2, depth / 4),
				1.1,
				rise,
				depth / 2,
				color,
				opts.material or "Plaster",
				{ solid = false }
			)
			B.wedge(
				m,
				cf * at(x, H + rise / 2, depth * 0.75, 0, 180, 0),
				1.1,
				rise,
				depth / 2,
				color,
				opts.material or "Plaster",
				{ solid = false }
			)
		end
		B.part(
			m,
			cf * at(width * 0.28, H + rise * 0.8, depth * 0.36),
			2.2,
			rise + 1,
			2.2,
			BRICKS[1],
			"Brick",
			{ solid = false }
		)
	else
		B.part(m, cf * at(0, H + 1, 0.3), width, 1.8, 0.8, color, opts.material or "Plaster", { solid = false })
		B.part(
			m,
			cf * at(0, H + 0.1, depth / 2),
			width - 1,
			0.3,
			depth - 1,
			C.concreteDark,
			"Asphalt",
			{ solid = false, shadow = false }
		)
		for _, side in { -1, 1 } do
			B.part(
				m,
				cf * at(side * (width / 2 - 0.4), H + 0.8, depth / 2),
				0.8,
				1.4,
				depth,
				color,
				opts.material or "Plaster",
				{ solid = false }
			)
		end
		B.part(m, cf * at(width * 0.2, H + 2, depth * 0.5), 5, 3.6, 4, C.steel, "Metal", { solid = false })
		B.part(
			m,
			cf * at(-width * 0.24, H + 2.6, depth * 0.6),
			6,
			5,
			7,
			color:Lerp(C.black, 0.1),
			opts.material or "Plaster",
			{ solid = false }
		)
		if B.rand() < 0.6 then
			local p = (cf * at(-width * 0.1, H, depth * 0.3)).Position
			B.pole(m, p.X, H, p.Z, 9, 0.18, C.steel, "Metal", { solid = false, shadow = false })
			for index = 0, 2 do
				B.part(
					m,
					at(p.X, H + 5 + index * 1.4, p.Z),
					3 - index * 0.6,
					0.1,
					0.1,
					C.steel,
					"Metal",
					{ solid = false, shadow = false }
				)
			end
		end
	end
	return m, H
end

-- Cheap background block with window bands.
local function tower(root, x, z, w, d, h, color)
	local m = B.group("Tower", root)
	B.part(m, at(x, h / 2, z), w, h, d, color, "Concrete", { solid = true })
	local bands = math.floor(h / 9)
	for index = 1, bands - 1 do
		B.part(
			m,
			at(x, index * 9 + 2, z),
			w + 0.3,
			3.6,
			d + 0.3,
			C.glassDark,
			"Glass",
			{ reflect = 0.2, solid = false, shadow = false }
		)
	end
	for index = 0, math.floor(w / 9) do
		for _, side in { -1, 1 } do
			B.part(
				m,
				at(x - w / 2 + index * 9, h / 2, z + side * (d / 2 + 0.2)),
				1.2,
				h,
				0.5,
				color,
				"Concrete",
				{ solid = false, shadow = false }
			)
		end
	end
	B.part(m, at(x, h + 1, z), w + 0.6, 2, d + 0.6, color:Lerp(C.black, 0.15), "Concrete", { solid = false })
	B.part(m, at(x + w * 0.2, h + 4, z), w * 0.35, 5, d * 0.35, color:Lerp(C.black, 0.2), "Concrete", { solid = false })
end

local function streets(root)
	local m = B.group("CityStreets", root)
	-- ground slab of the city
	B.part(m, at(0, -0.72, -180), 430, 1, 356, B.rgb(214, 204, 186), "Pavement", { shadow = false })
	for _, z in { -125, -215 } do
		for _, side in { -1, 1 } do
			for index = 0, 3 do
				B.part(
					m,
					at(side * (21 + 23.5 + index * 47), -0.42, z),
					47,
					1,
					24,
					B.tint(C.asphalt, 0.012),
					"Asphalt",
					{ shadow = false }
				)
			end
			for index = 0, 14 do
				B.part(
					m,
					at(side * (28 + index * 12.5), 0.1, z),
					6,
					0.04,
					0.4,
					C.paintWhite,
					"SmoothPlastic",
					{ solid = false, shadow = false }
				)
			end
			for _, dz in { -1, 1 } do
				B.part(m, at(side * 121, 0, z + dz * 16), 182, 0.8, 8, C.paving, "Pavement", { shadow = false })
			end
		end
		-- the crossing cuts the sidewalk of Main Street
		for _, side in { -1, 1 } do
			B.part(m, at(side * 26, 0.02, z), 10, 0.84, 24, C.asphalt, "Asphalt", { shadow = false })
		end
	end
end

local function block(root, side, z, width, depth, opts)
	-- side = 1: east side of Main Street (front faces -X), -1: west (faces +X)
	local cf = at(side * 31, 0, z, 0, if side == 1 then 90 else -90, 0)
	return building(root, cf, width, depth, opts)
end

local function mainStreet(root)
	local m = B.group("MainStreet", root)
	local function p()
		return B.pick(PLASTERS)
	end
	-- west side, north to south
	block(
		m,
		-1,
		-58,
		30,
		34,
		{ floors = 3, color = p(), shop = "CAFÉ NORD", awning = AWNINGS[2], roof = "gable", balconies = true }
	)
	block(
		m,
		-1,
		-89,
		30,
		34,
		{ floors = 4, color = p(), shop = "BAKERY", awning = AWNINGS[4], roof = "flat", name = "Bakery" }
	)
	block(m, -1, -155, 32, 34, {
		floors = 3,
		color = BRICKS[1],
		material = "Brick",
		shop = "MECHANIC & TOOLS",
		awning = AWNINGS[3],
		roof = "flat",
		name = "Workshop",
	})
	block(m, -1, -186, 28, 34, { floors = 4, color = p(), roof = "gable", shutters = B.rgb(82, 154, 132) })
	-- east side
	block(m, 1, -58, 30, 34, { floors = 4, color = BRICKS[2], material = "Brick", roof = "flat" })
	block(
		m,
		1,
		-90,
		32,
		34,
		{ floors = 3, color = p(), shop = "CITY CLINIC", awning = AWNINGS[2], roof = "flat", name = "Clinic" }
	)
	block(
		m,
		1,
		-154,
		30,
		34,
		{ floors = 4, color = p(), shop = "HOTEL AURORA", awning = AWNINGS[1], roof = "flat", balconies = true }
	)
	block(m, 1, -186, 28, 34, { floors = 3, color = p(), roof = "gable", shutters = B.rgb(200, 90, 78) })

	-- green cross of the clinic
	local cross = at(29.2, 17, -80, 0, 90, 0)
	B.part(m, cross, 3, 1, 0.4, B.rgb(40, 210, 110), "Neon", { solid = false, shadow = false })
	B.part(m, cross, 1, 3, 0.4, B.rgb(40, 210, 110), "Neon", { solid = false, shadow = false })

	-- street life
	for index = 0, 5 do
		local z = -44 - index * 32
		if math.abs(z + 125) > 16 then
			P.streetLamp(m, -23.4, z, 4)
			P.streetLamp(m, 23.4, z - 14, -4)
		end
	end
	for _, spot in
		{
			{ -23.6, -58 },
			{ -23.6, -92 },
			{ 23.6, -72 },
			{ 23.6, -102 },
			{ -23.6, -158 },
			{ 23.6, -170 },
			{ -23.6, -190 },
			{ 23.6, -196 },
		}
	do
		B.part(m, at(spot[1], 0.44, spot[2]), 4, 0.1, 4, C.black, "Metal", { solid = false, shadow = false })
		P.tree(m, spot[1], spot[2], 0.92)
	end
	for _, spot in { { -29, -72, -90 }, { 29, -106, 90 }, { -29, -170, -90 }, { 29, -170, 90 } } do
		P.bench(m, spot[1], spot[2], spot[3])
		P.bin(m, spot[1], spot[2] + 4.4)
	end
	for index = 0, 5 do
		P.bollard(m, -22.8, -104 - index * 1.7)
		P.bollard(m, 22.8, -104 - index * 1.7)
	end
	-- café tables
	for index = 0, 2 do
		local z = -50 - index * 7
		B.pole(m, -27.6, 0.4, z, 2.6, 0.2, C.black, "Metal", { solid = false })
		B.pole(m, -27.6, 3, z, 0.16, 2.6, C.wood, "Wood", { solid = false })
		for _, dz in { -1.9, 1.9 } do
			B.part(m, at(-27.6, 1.9, z + dz), 1.4, 0.16, 1.4, C.wood, "Wood", { solid = false })
			B.part(m, at(-27.6, 3, z + dz * 1.36), 1.4, 1.6, 0.14, C.wood, "Wood", { solid = false })
			B.pole(m, -27.6, 0.4, z + dz, 1.5, 0.16, C.black, "Metal", { solid = false, shadow = false })
		end
	end
	-- news kiosk with the screen that shows what your decisions did
	local k = B.group("NewsKiosk", m)
	B.part(k, at(26.4, 4.4, -38), 6, 8, 5, B.rgb(72, 156, 132), "Metal")
	B.part(k, at(26.4, 8.8, -38), 7.4, 0.8, 6.4, B.rgb(52, 128, 110), "Metal", { solid = false })
	B.part(
		k,
		at(23.3, 4.6, -38),
		0.2,
		4,
		4,
		B.rgb(255, 218, 160),
		"Neon",
		{ solid = false, shadow = false, tags = { "LitWindow" }, name = "LitWindow" }
	)
	for index = 0, 5 do
		B.part(
			k,
			at(23.1, 2.4 + (index % 2) * 1.6, -39.4 + index * 0.56),
			0.1,
			1.2,
			0.5,
			B.pick(AWNINGS),
			"SmoothPlastic",
			{ solid = false, shadow = false }
		)
	end
	B.sign(k, at(26.4, 12.4, -35, 0, 180, 0), 12, 5.4, "THE GATE GAZETTE", {
		back = C.black,
		color = B.rgb(255, 236, 200),
		glow = true,
		depth = 0.5,
		name = "NewsScreen",
		tags = { "NewsScreen" },
		distance = 300,
	})
	B.pole(k, 26.4, 8.8, -38, 2, 0.5, C.steelDark, "Metal", { solid = false })
end

local function sideStreets(root)
	local m = B.group("SideStreets", root)
	local function row(z, facing, xs)
		for _, x in xs do
			local yaw = if facing == 1 then 180 else 0
			building(m, at(x, 0, z, 0, yaw, 0), 30, 28, {
				floors = B.pick({ 2, 3, 3, 4 }),
				color = if B.rand() < 0.4 then B.pick(BRICKS) else B.pick(PLASTERS),
				material = nil,
				roof = if B.rand() < 0.5 then "gable" else "flat",
				shutters = if B.rand() < 0.4
					then B.pick({ B.rgb(82, 154, 132), B.rgb(92, 128, 176), B.rgb(200, 90, 78) })
					else nil,
			})
		end
	end
	-- facing Market Street: from the south side (front looks +Z) and north side (-Z)
	row(-145, 1, { -86, 88 })
	row(-105, 0, { -84, 86, 118 })
	row(-195, 0, { -86, 120 })
	for _, p in { { -70, -112 }, { -104, -112 }, { 70, -112 }, { 104, -138 }, { -104, -138 } } do
		P.tree(m, p[1], p[2], 0.9)
	end
	for _, x in { -60, -110, 60, 110 } do
		P.streetLamp(m, x, -139.6, 0.1)
	end
	for _, z in { -201, -229 } do
		for _, x in { -64, 64, 112 } do
			P.streetLamp(m, x, z, 0.1)
		end
	end
end

-- Mission goals away from the main street.
local function landmarks(root)
	local m = B.group("Landmarks", root)
	-- warehouse (west end of Station Street)
	local w = B.group("Warehouse", m)
	local rust = B.rgb(196, 140, 108)
	B.part(w, at(-126, 9, -252), 52, 18, 44, B.rgb(150, 188, 200), "Metal")
	for index = 0, 16 do
		B.part(
			w,
			at(-151 + index * 3.1, 9, -229.9),
			1.2,
			18,
			0.3,
			B.rgb(134, 174, 188),
			"Metal",
			{ solid = false, shadow = false }
		)
	end
	for _, side in { -1, 1 } do
		B.part(
			w,
			at(-126 + side * 13.4, 20.6, -252, 0, 0, -side * 13),
			28,
			0.6,
			46,
			rust,
			"CorrodedMetal",
			{ solid = false }
		)
	end
	B.part(w, at(-126, 7, -229.6), 14, 14, 0.4, B.rgb(96, 124, 146), "Metal", { solid = false })
	for index = 0, 8 do
		B.part(
			w,
			at(-126, 1 + index * 1.55, -229.3),
			13.6,
			0.16,
			0.2,
			C.steelDark,
			"Metal",
			{ solid = false, shadow = false }
		)
	end
	B.sign(w, at(-126, 16, -229.5, 0, 180, 0), 18, 2.2, "DEPOT 7", { back = B.rgb(74, 104, 132), depth = 0.2 })
	P.crate(w, -112, 0, -224, 4.2, 12)
	P.crate(w, -108, 0, -226, 3.4, 40)
	P.crate(w, -111.6, 4.2, -224.2, 3, 30)
	P.barrel(w, -140, 0, -226, B.rgb(76, 138, 186))
	P.barrel(w, -142.4, 0, -225.4, rust)
	P.container(w, -160, 0, -232, 20, B.rgb(226, 104, 82), "OSTRA LINE")

	-- power station (east end)
	local e = B.group("PowerStation", m)
	B.part(e, at(140, 0.02, -254), 60, 0.3, 48, B.rgb(214, 202, 178), "Pebble", { solid = false, shadow = false })
	P.chainFence(e, 110, -230, 132, -230, 9)
	P.chainFence(e, 146, -230, 170, -230, 9)
	P.chainFence(e, 110, -230, 110, -278, 9)
	P.chainFence(e, 170, -230, 170, -278, 9)
	for index = 0, 2 do
		local x = 122 + index * 17
		B.part(e, at(x, 3.4, -250), 7, 6.6, 9, B.rgb(156, 204, 190), "Metal")
		for fin = 0, 6 do
			B.part(
				e,
				at(x + 3.9, 3.4, -253.4 + fin * 1.1),
				0.9,
				5.4,
				0.3,
				B.rgb(120, 172, 160),
				"Metal",
				{ solid = false, shadow = false }
			)
			B.part(
				e,
				at(x - 3.9, 3.4, -253.4 + fin * 1.1),
				0.9,
				5.4,
				0.3,
				B.rgb(120, 172, 160),
				"Metal",
				{ solid = false, shadow = false }
			)
		end
		for ins = -1, 1 do
			for ring = 0, 3 do
				B.pole(
					e,
					x + ins * 2,
					6.7 + ring * 0.7,
					-250,
					0.4,
					1 - ring * 0.12,
					B.rgb(214, 124, 88),
					"SmoothPlastic",
					{ solid = false, shadow = false }
				)
			end
			B.rod(
				e,
				V3.new(x + ins * 2, 9.6, -250),
				V3.new(x + ins * 2, 17, -266),
				0.14,
				C.black,
				"Metal",
				{ solid = false, shadow = false }
			)
		end
	end
	for _, x in { 116, 164 } do
		for _, dz in { -1.4, 1.4 } do
			B.part(e, at(x, 10, -266 + dz), 0.5, 20, 0.5, C.steel, "Metal", { solid = true })
		end
		for index = 0, 5 do
			B.rod(
				e,
				V3.new(x, 1 + index * 3.2, -267.4),
				V3.new(x, 4 + index * 3.2, -264.6),
				0.2,
				C.steel,
				"Metal",
				{ solid = false, shadow = false }
			)
		end
	end
	B.part(e, at(140, 17.4, -266), 50, 0.8, 3.4, C.steel, "Metal", { solid = false })
	B.part(e, at(156, 5, -268), 14, 10, 12, B.rgb(232, 220, 198), "Concrete")
	B.sign(
		e,
		at(139, 6, -229.6, 0, 180, 0),
		8,
		2.4,
		"DANGER\nHIGH VOLTAGE",
		{ back = C.amber, color = C.black, depth = 0.2 }
	)

	-- safehouse: a tired courtyard house in the back alley
	building(m, at(-74, 0, -72, 0, 180, 0), 24, 20, {
		floors = 2,
		color = B.rgb(236, 206, 164),
		roof = "gable",
		shutters = B.rgb(160, 120, 88),
		name = "Safehouse",
		door = B.rgb(78, 142, 116),
	})
	B.part(m, at(-74, 0.02, -58), 34, 0.3, 26, B.rgb(208, 196, 174), "Cobblestone", { solid = false, shadow = false })
	P.crate(m, -84, 0, -66, 3, 20)
	P.barrel(m, -64, 0, -67, B.rgb(120, 164, 96))
	B.rod(m, V3.new(-86, 10, -52), V3.new(-62, 10.4, -52), 0.07, C.black, "Metal", { solid = false, shadow = false })
	for index = 0, 5 do
		B.part(
			m,
			at(-84 + index * 4, 8.6, -52),
			2.4,
			2.8,
			0.1,
			B.tint(B.pick(PLASTERS), 0.1),
			"Fabric",
			{ solid = false }
		)
	end

	-- town hall
	local t = B.group("TownHall", m)
	local stone = B.rgb(252, 238, 206)
	B.part(t, at(0, -0.1, -262), 84, 0.8, 58, B.rgb(224, 208, 180), "Cobblestone", { shadow = false })
	for index = 0, 5 do
		B.part(t, at(0, 0.6 + index * 0.6, -292 - index * 1), 54 - index * 1.6, 0.62, 10, stone, "Limestone")
	end
	B.part(t, at(0, 17, -314), 72, 26, 30, stone, "Limestone")
	B.part(t, at(0, 30.6, -314), 75, 1.6, 33, C.concreteLight, "Limestone", { solid = false })
	for index = 0, 5 do
		local x = -20 + index * 8
		B.pole(t, x, 4.2, -296, 18, 2.2, B.rgb(255, 248, 228), "Limestone", { solid = true })
		B.part(t, at(x, 4.6, -296), 3, 1, 3, stone, "Limestone", { solid = false })
		B.part(t, at(x, 22.4, -296), 3.2, 1, 3.2, stone, "Limestone", { solid = false })
	end
	B.part(t, at(0, 24.4, -297), 48, 3.2, 6, stone, "Limestone", { solid = false })
	B.part(t, at(0, 26.4, -297), 50, 0.8, 7, C.concreteLight, "Limestone", { solid = false })
	for _, side in { -1, 1 } do
		B.wedge(t, at(side * 12.4, 30, -297, 0, side * -90, 0), 5, 6.6, 24.8, stone, "Limestone", { solid = false })
	end
	B.sign(
		t,
		at(0, 24.4, -293.9, 0, 180, 0),
		34,
		2,
		"CITY OF VARDENA",
		{ back = stone, material = "Limestone", depth = 0.1, color = B.rgb(74, 62, 44), font = "Garamond" }
	)
	for _, x in { -30, -26.4, 26.4, 30 } do
		window(t, at(x, 14, -299, 0, 180, 0), 2.6, 7, B.rgb(255, 250, 238), true, nil)
	end
	B.part(t, at(0, 10, -298.8), 7, 13, 0.6, B.rgb(150, 96, 66), "Wood", { solid = false })
	-- clock tower
	B.part(t, at(0, 42, -316), 14, 24, 14, stone, "Limestone", { solid = false })
	B.part(t, at(0, 54.6, -316), 16, 1.4, 16, C.concreteLight, "Limestone", { solid = false })
	for _, yaw in { 0, 90, 180, 270 } do
		local cf = at(0, 47, -316, 0, yaw, 0) * at(0, 0, -7.1)
		B.part(
			t,
			cf * at(0, 0, 0, 0, 90, 0),
			0.3,
			8,
			8,
			B.rgb(240, 232, 206),
			"Neon",
			{ shape = "Cylinder", solid = false, shadow = false }
		)
		B.part(t, cf * at(0, 1.3, -0.24), 0.36, 2.8, 0.1, C.black, "Metal", { solid = false, shadow = false })
		B.part(t, cf * at(1, 0, -0.24), 2.2, 0.36, 0.1, C.black, "Metal", { solid = false, shadow = false })
	end
	for index = 0, 6 do
		local s = 14 - index * 2
		B.part(t, at(0, 56.4 + index * 1.9, -316), s, 2, s, B.rgb(92, 178, 156), "Metal", { solid = false })
	end
	B.pole(t, 0, 69, -316, 9, 0.3, C.steel, "Metal", { solid = false })
	B.part(t, at(2.6, 75.6, -316), 5, 3.2, 0.1, C.navy, "Fabric", { solid = false })
	B.part(t, at(2.6, 75.6, -316), 5, 0.7, 0.14, C.amber, "Fabric", { solid = false, shadow = false })
	-- square: fountain, trees, lamps
	B.pole(t, 0, 0.3, -262, 1.8, 20, stone, "Limestone", { solid = true })
	B.pole(
		t,
		0,
		1.6,
		-262,
		0.6,
		17.6,
		B.rgb(104, 196, 220),
		"Glass",
		{ solid = false, shadow = false, alpha = 0.15, reflect = 0.2 }
	)
	B.pole(t, 0, 2, -262, 5, 2.2, stone, "Limestone", { solid = true })
	B.pole(t, 0, 6.6, -262, 0.7, 7, stone, "Limestone", { solid = false })
	B.pole(t, 0, 7.2, -262, 3, 1, stone, "Limestone", { solid = false })
	for _, side in { -1, 1 } do
		for index = 0, 2 do
			P.tree(t, side * 35, -240 - index * 18, 1.1)
		end
		P.bench(t, side * 18, -262, side * -90)
		P.streetLamp(t, side * 15, -246, side * -0.1, 13)
		P.streetLamp(t, side * 15, -280, side * -0.1, 13)
	end
end

local function skyline(root)
	local m = B.group("Skyline", root)
	local tones = { B.rgb(206, 218, 226), B.rgb(232, 206, 184), B.rgb(196, 214, 208), B.rgb(214, 202, 220) }
	for _, t in
		{
			{ -190, -60, 30, 34, 58 },
			{ -192, -110, 28, 28, 42 },
			{ -186, -166, 36, 30, 74 },
			{ -196, -206, 26, 26, 50 },
			{ 188, -52, 34, 30, 48 },
			{ 190, -106, 28, 34, 66 },
			{ 186, -160, 32, 30, 54 },
			{ 194, -200, 26, 28, 80 },
			{ -78, -330, 40, 30, 60 },
			{ 82, -332, 36, 30, 72 },
			{ -140, -330, 34, 30, 44 },
			{ 142, -330, 40, 30, 52 },
			{ -128, -62, 26, 26, 34 },
			{ 126, -66, 28, 24, 38 },
		}
	do
		tower(m, t[1], t[2], t[3], t[4], t[5], B.pick(tones))
	end
	-- the far end of the map is closed by a wall of houses, not by nothing
	B.part(m, at(0, 10, -352), 430, 22, 4, B.rgb(206, 208, 204), "Concrete", { shadow = false })
	for _, side in { -1, 1 } do
		B.part(m, at(side * 214, 10, -178), 4, 22, 352, B.rgb(206, 208, 204), "Concrete", { shadow = false })
	end
end

return function(root)
	streets(root)
	mainStreet(root)
	sideStreets(root)
	landmarks(root)
	skyline(root)
end
