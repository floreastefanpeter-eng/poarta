--!strict
-- The shape of people. Everybody is built from a few clean blocks in the
-- classic proportions: one block per limb, plain strong colors, and the small
-- things that make clothes read as clothes: drawstrings, cuffs, hems, soles.
--
-- A look turns into a list of pieces in "body space": the origin is the middle
-- of the torso, -Z is the front, one unit is one stud. Appearance.luau hangs
-- them on a rig or puts them in a ViewportFrame.

local Types = require(script.Parent.Types)
local World = require(script.Parent.Config.World)

export type Slot = "Head" | "Torso" | "LeftArm" | "RightArm" | "LeftLeg" | "RightLeg"
export type Piece = {
	slot: Slot,
	size: Vector3,
	at: CFrame,
	color: Color3,
	shape: "Block" | "Ball" | "Cylinder",
	solid: boolean, -- enough volume to throw a shadow
}

local Outfits = {}

-- The middle of the head, 1.2 studs tall, above the middle of the torso.
Outfits.HeadHeight = 1.58

local INK = Color3.fromRGB(26, 26, 32)
local WHITE = Color3.fromRGB(250, 250, 246)

local function dark(color: Color3, amount: number): Color3
	return color:Lerp(INK, amount)
end

-- A tone that stands out from the piece it sits on.
local function trim(color: Color3): Color3
	local light = color.R * 0.3 + color.G * 0.59 + color.B * 0.11
	return if light < 0.25 then color:Lerp(WHITE, 0.16) else dark(color, 0.2)
end

-- ── A little drawing kit ────────────────────────────────────────────────────

type Pen = {
	pieces: { Piece },
	slot: Slot,
	origin: Vector3,
}

local function put(
	pen: Pen,
	shape: "Block" | "Ball" | "Cylinder",
	x: number,
	y: number,
	z: number,
	sx: number,
	sy: number,
	sz: number,
	color: Color3,
	turn: Vector3?
)
	local at = CFrame.new(pen.origin + Vector3.new(x, y, z))
	if turn then
		at *= CFrame.Angles(math.rad(turn.X), math.rad(turn.Y), math.rad(turn.Z))
	end
	table.insert(pen.pieces, {
		slot = pen.slot,
		size = Vector3.new(sx, sy, sz),
		at = at,
		color = color,
		shape = shape,
		solid = sx * sy * sz >= 0.25,
	})
end

local function box(
	pen: Pen,
	x: number,
	y: number,
	z: number,
	sx: number,
	sy: number,
	sz: number,
	color: Color3,
	roll: number?
)
	put(pen, "Block", x, y, z, sx, sy, sz, color, if roll then Vector3.new(0, 0, roll) else nil)
end

local function ball(pen: Pen, x: number, y: number, z: number, sx: number, sy: number, sz: number, color: Color3)
	put(pen, "Ball", x, y, z, sx, sy, sz, color)
end

-- Standing upright, `wide` across.
local function drum(pen: Pen, x: number, y: number, z: number, wide: number, tall: number, color: Color3)
	put(pen, "Cylinder", x, y, z, tall, wide, wide, color, Vector3.new(0, 0, 90))
end

-- ── Faces ───────────────────────────────────────────────────────────────────

local function drawFace(pen: Pen, face: string)
	local z = -0.6
	local function eye(x: number, height: number)
		ball(pen, x, 0.08, z + 0.035, 0.13, height, 0.1, INK)
		ball(pen, x + 0.025, 0.08 + height * 0.2, z - 0.005, 0.05, 0.06, 0.05, WHITE)
	end
	local function brow(x: number, y: number, roll: number)
		box(pen, x, y, z + 0.02, 0.24, 0.05, 0.08, INK, roll)
	end
	-- a line from three strokes; `bend` lifts the corners
	local function mouth(x: number, y: number, width: number, bend: number)
		local part = width / 3
		box(pen, x, y, z + 0.01, part * 1.15, 0.045, 0.06, INK)
		box(pen, x - part, y + bend * 0.5, z + 0.025, part * 1.15, 0.045, 0.06, INK, -bend * 260)
		box(pen, x + part, y + bend * 0.5, z + 0.025, part * 1.15, 0.045, 0.06, INK, bend * 260)
	end
	if face == "Smirk" then
		eye(-0.2, 0.21)
		eye(0.2, 0.21)
		brow(-0.2, 0.27, 0)
		brow(0.2, 0.31, 10)
		box(pen, -0.03, -0.21, z + 0.01, 0.24, 0.045, 0.06, INK, 4)
		box(pen, 0.13, -0.17, z + 0.02, 0.12, 0.045, 0.06, INK, 34)
	elseif face == "Flat" then
		eye(-0.2, 0.2)
		eye(0.2, 0.2)
		box(pen, 0, -0.2, z + 0.01, 0.24, 0.045, 0.06, INK)
	elseif face == "Grin" then
		eye(-0.2, 0.22)
		eye(0.2, 0.22)
		ball(pen, 0, -0.18, z + 0.03, 0.4, 0.22, 0.1, INK)
		box(pen, 0, -0.13, z - 0.012, 0.26, 0.06, 0.05, WHITE)
	elseif face == "Tough" then
		eye(-0.2, 0.17)
		eye(0.2, 0.17)
		brow(-0.2, 0.22, -18)
		brow(0.2, 0.22, 18)
		mouth(0, -0.21, 0.28, 0.03)
	elseif face == "Worried" then
		eye(-0.2, 0.22)
		eye(0.2, 0.22)
		brow(-0.2, 0.29, 16)
		brow(0.2, 0.29, -16)
		mouth(0, -0.2, 0.24, -0.04)
	else
		eye(-0.2, 0.22)
		eye(0.2, 0.22)
		mouth(0, -0.2, 0.34, 0.06)
	end
end

local function drawBeard(pen: Pen, beard: string, hair: Color3)
	local color = dark(hair, 0.18)
	if beard == "Full" then
		ball(pen, 0, -0.42, -0.2, 1.2, 0.56, 0.98, color)
		box(pen, 0, -0.1, -0.6, 0.44, 0.09, 0.08, color)
	elseif beard == "Moustache" then
		box(pen, -0.11, -0.1, -0.6, 0.25, 0.1, 0.1, color, 12)
		box(pen, 0.11, -0.1, -0.6, 0.25, 0.1, 0.1, color, -12)
	elseif beard == "Goatee" then
		box(pen, 0, -0.42, -0.54, 0.26, 0.22, 0.14, color)
	end
end

local function drawGlasses(pen: Pen, shades: boolean)
	for _, side in { -1, 1 } do
		if shades then
			box(pen, side * 0.22, 0.09, -0.62, 0.37, 0.27, 0.06, INK)
			box(pen, side * 0.25, 0.15, -0.655, 0.16, 0.05, 0.02, Color3.fromRGB(126, 146, 176), 20)
		else
			-- big round reading glasses, the eyes behind them
			ball(pen, side * 0.21, 0.08, -0.6, 0.42, 0.42, 0.1, INK)
			ball(pen, side * 0.21, 0.08, -0.625, 0.33, 0.33, 0.1, Color3.fromRGB(226, 240, 248))
			ball(pen, side * 0.2, 0.07, -0.665, 0.12, 0.18, 0.06, INK)
			ball(pen, side * 0.2 + 0.025, 0.12, -0.69, 0.045, 0.05, 0.03, WHITE)
		end
		box(pen, side * 0.47, 0.13, -0.42, 0.05, 0.07, 0.4, INK)
	end
	box(pen, 0, 0.13, -0.62, 0.12, 0.06, 0.05, INK)
end

-- ── Hair ────────────────────────────────────────────────────────────────────

local COVERS = { Cap = true, Beanie = true, Bucket = true }

local function drawHair(pen: Pen, style: string, hair: Color3, covered: boolean, accent: Color3)
	if style == "Bald" then
		return
	end
	local shade = dark(hair, 0.14)
	if not covered then
		ball(pen, 0, 0.3, 0.07, 1.36, 0.92, 1.32, hair)
	end
	ball(pen, 0, 0.08, 0.27, 1.34, 1.02, 0.86, shade)

	-- Locks along the forehead: { x, y, width, height, roll }. They follow the
	-- curve of the head, so nothing sticks out like a visor.
	local function fringe(list: { { number } })
		if covered then
			return
		end
		for index, lock in list do
			local around = math.asin(math.clamp(lock[1] / 0.6, -1, 1))
			put(
				pen,
				"Block",
				0.6 * math.sin(around),
				lock[2],
				0.03 - 0.6 * math.cos(around),
				lock[3],
				lock[4],
				0.2,
				if index % 2 == 0 then hair else shade,
				Vector3.new(0, -math.deg(around), lock[5])
			)
		end
	end

	if style == "Short" then
		-- a crew cut: flat on top, a straight edge in front
		if not covered then
			box(pen, 0, 0.66, 0.02, 0.92, 0.22, 0.92, hair)
		end
		fringe({ { -0.34, 0.44, 0.42, 0.2, 0 }, { 0, 0.44, 0.42, 0.2, 0 }, { 0.34, 0.44, 0.42, 0.2, 0 } })
	elseif style == "Side" then
		fringe({ { 0.38, 0.38, 0.4, 0.24, -16 }, { 0.06, 0.44, 0.44, 0.26, -12 }, { -0.32, 0.46, 0.36, 0.2, 18 } })
		if not covered then
			box(pen, 0.05, 0.7, -0.16, 0.9, 0.24, 0.7, hair, -8)
		end
	elseif style == "Spiky" then
		if not covered then
			for index, spike in
				{
					{ -0.4, 0.62, -0.32, 34 },
					{ 0, 0.76, -0.38, 45 },
					{ 0.4, 0.62, -0.32, 56 },
					{ -0.24, 0.8, 0.04, 40 },
					{ 0.26, 0.8, 0.04, 50 },
					{ -0.46, 0.56, 0.24, 30 },
					{ 0.46, 0.56, 0.24, 60 },
					{ 0, 0.72, 0.36, 45 },
				}
			do
				put(
					pen,
					"Block",
					spike[1],
					spike[2],
					spike[3],
					0.4,
					0.4,
					0.4,
					if index % 2 == 0 then hair else shade,
					Vector3.new(index * 14, 0, spike[4])
				)
			end
		end
		fringe({
			{ -0.36, 0.4, 0.26, 0.26, 45 },
			{ -0.08, 0.38, 0.28, 0.28, 45 },
			{ 0.22, 0.4, 0.26, 0.26, 45 },
			{ 0.46, 0.4, 0.22, 0.22, 45 },
		})
	elseif style == "Long" then
		for _, side in { -1, 1 } do
			box(pen, side * 0.6, -0.3, 0.02, 0.24, 1.3, 0.62, hair, side * 3)
		end
		box(pen, 0, -0.36, 0.5, 1.26, 1.5, 0.34, shade)
		fringe({
			{ -0.38, 0.38, 0.38, 0.28, 12 },
			{ -0.12, 0.45, 0.32, 0.22, 16 },
			{ 0.12, 0.45, 0.32, 0.22, -16 },
			{ 0.38, 0.38, 0.38, 0.28, -12 },
		})
	elseif style == "Bun" then
		ball(pen, 0, if covered then 0.1 else 0.86, if covered then 0.78 else 0.24, 0.62, 0.58, 0.62, hair)
		ball(pen, 0, if covered then 0.1 else 0.66, if covered then 0.6 else 0.22, 0.46, 0.2, 0.46, accent)
		fringe({
			{ -0.36, 0.4, 0.4, 0.2, 18 },
			{ -0.1, 0.48, 0.3, 0.16, 10 },
			{ 0.1, 0.48, 0.3, 0.16, -10 },
			{ 0.36, 0.4, 0.4, 0.2, -18 },
		})
	elseif style == "Ponytail" then
		ball(pen, 0, 0.36, 0.68, 0.32, 0.32, 0.26, accent)
		ball(pen, 0, 0.12, 0.92, 0.46, 0.72, 0.5, hair)
		ball(pen, 0, -0.34, 0.98, 0.36, 0.76, 0.4, shade)
		fringe({ { 0.4, 0.36, 0.36, 0.26, -18 }, { 0.12, 0.43, 0.42, 0.26, -14 }, { -0.28, 0.45, 0.42, 0.2, 16 } })
	elseif style == "Curly" then
		for index = 0, 7 do
			local angle = math.pi * 2 * index / 8
			local front = math.sin(angle) < -0.5
			local y = if front then 0.5 else 0.3
			if not covered or not front then
				ball(
					pen,
					math.cos(angle) * 0.56,
					if covered then -0.02 else y,
					math.sin(angle) * 0.5 + 0.06,
					0.52,
					0.52,
					0.52,
					if index % 2 == 0 then hair else shade
				)
			end
		end
		if not covered then
			ball(pen, -0.26, 0.74, -0.08, 0.58, 0.5, 0.58, hair)
			ball(pen, 0.26, 0.74, -0.04, 0.58, 0.5, 0.58, shade)
			ball(pen, 0, 0.78, 0.26, 0.62, 0.5, 0.58, hair)
		end
	end
end

local function drawHat(pen: Pen, hat: string, color: Color3, accent: Color3)
	if hat == "Cap" then
		ball(pen, 0, 0.32, 0.04, 1.4, 1.02, 1.4, color)
		box(pen, 0, 0.3, -0.84, 0.92, 0.09, 0.56, dark(color, 0.16))
		box(pen, 0, 0.27, -0.84, 0.92, 0.03, 0.56, accent)
		box(pen, 0, 0.5, -0.6, 0.36, 0.26, 0.12, accent)
		ball(pen, 0, 0.83, 0.04, 0.16, 0.1, 0.16, accent)
	elseif hat == "Beanie" then
		ball(pen, 0, 0.36, 0.05, 1.42, 1.18, 1.42, color)
		ball(pen, 0, 0.26, 0.04, 1.5, 0.34, 1.5, dark(color, 0.14))
		box(pen, 0, 0.28, -0.72, 0.26, 0.17, 0.06, accent)
		ball(pen, 0, 0.98, 0.05, 0.36, 0.36, 0.36, accent)
	elseif hat == "Bucket" then
		drum(pen, 0, 0.27, 0.03, 1.92, 0.12, dark(color, 0.12))
		drum(pen, 0, 0.52, 0.03, 1.42, 0.5, color)
		drum(pen, 0, 0.38, 0.03, 1.46, 0.14, accent)
		ball(pen, 0, 0.77, 0.03, 1.42, 0.2, 1.42, color)
	elseif hat == "Headband" then
		drum(pen, 0, 0.3, 0.03, 1.39, 0.2, accent)
	elseif hat == "Headphones" then
		for _, side in { -1, 1 } do
			ball(pen, side * 0.68, 0.02, 0.04, 0.26, 0.52, 0.52, accent)
			ball(pen, side * 0.76, 0.02, 0.04, 0.2, 0.36, 0.36, INK)
			box(pen, side * 0.62, 0.5, 0.04, 0.1, 0.62, 0.16, INK, side * 26)
		end
		box(pen, 0, 0.82, 0.04, 0.96, 0.1, 0.18, INK)
	end
end

-- ── Clothes ─────────────────────────────────────────────────────────────────

local FRONT = -0.5

local function drawPrint(pen: Pen, name: string, color: Color3)
	local z = FRONT - 0.03
	if name == "Heart" then
		ball(pen, -0.14, 0.18, z, 0.34, 0.34, 0.08, color)
		ball(pen, 0.14, 0.18, z, 0.34, 0.34, 0.08, color)
		box(pen, 0, 0.08, z, 0.3, 0.3, 0.05, color, 45)
	elseif name == "Bolt" then
		box(pen, 0.09, 0.32, z, 0.17, 0.44, 0.05, color, 22)
		box(pen, 0, 0.12, z, 0.36, 0.14, 0.05, color)
		box(pen, -0.09, -0.08, z, 0.17, 0.44, 0.05, color, 22)
	elseif name == "Smiley" then
		ball(pen, 0, 0.12, z, 0.62, 0.62, 0.08, Color3.fromRGB(255, 214, 64))
		ball(pen, -0.11, 0.2, z - 0.035, 0.08, 0.14, 0.05, INK)
		ball(pen, 0.11, 0.2, z - 0.035, 0.08, 0.14, 0.05, INK)
		box(pen, 0, -0.01, z - 0.03, 0.18, 0.04, 0.04, INK)
		box(pen, -0.11, 0.025, z - 0.03, 0.09, 0.04, 0.04, INK, -40)
		box(pen, 0.11, 0.025, z - 0.03, 0.09, 0.04, 0.04, INK, 40)
	elseif name == "Star" then
		for index = 0, 4 do
			-- a diamond for each point
			local angle = math.rad(90 + index * 72)
			box(pen, math.cos(angle) * 0.17, 0.12 + math.sin(angle) * 0.17, z, 0.2, 0.2, 0.05, color, 45 + index * 72)
		end
		ball(pen, 0, 0.12, z - 0.005, 0.32, 0.32, 0.08, color)
	elseif name == "Band" then
		box(pen, 0, 0.12, z + 0.015, 2.02, 0.34, 0.04, color)
	end
end

-- Arm: a sleeve that ends `sleeve` studs below the shoulder, then skin.
local function drawArms(pieces: { Piece }, skin: Color3, color: Color3, sleeve: number, cuff: Color3?, loose: boolean?)
	for _, side in { -1, 1 } do
		local pen: Pen = {
			pieces = pieces,
			slot = if side < 0 then "LeftArm" else "RightArm",
			origin = Vector3.new(side * 1.5, 0, 0),
		}
		local wide = if loose then 1.08 else 1.03
		if sleeve < 1.98 then
			box(pen, 0, -sleeve / 2, 0, 0.96, 2 - sleeve, 0.96, skin)
		end
		if sleeve > 0 then
			box(pen, 0, 1 - sleeve / 2, 0, wide, sleeve, wide, color)
			if cuff then
				box(pen, 0, 1 - sleeve + 0.09, 0, wide + 0.04, 0.18, wide + 0.04, cuff)
			end
		end
	end
end

local function drawTop(pieces: { Piece }, look: Types.Appearance, skin: Color3, accent: Color3, pants: Color3)
	local color = World.JacketColors[look.jacket] or World.JacketColors[1]
	local shade = trim(color)
	local pen: Pen = { pieces = pieces, slot = "Torso", origin = Vector3.zero }
	local cut = look.top

	if cut == "Hoodie" then
		box(pen, 0, 0, 0, 2, 2, 1, color)
		box(pen, 0, -0.91, 0, 2.05, 0.2, 1.05, shade) -- hem
		box(pen, 0, -0.5, FRONT - 0.03, 1.2, 0.5, 0.08, shade) -- pocket
		box(pen, 0, 1.03, 0.1, 1.42, 0.24, 1.02, shade) -- collar
		box(pen, 0, 0.72, 0.6, 1.3, 0.74, 0.3, color) -- hood on the back
		box(pen, 0, 0.98, 0.56, 1.1, 0.3, 0.42, shade)
		for _, side in { -1, 1 } do
			box(pen, side * 0.24, 0.68, FRONT - 0.04, 0.07, 0.52, 0.06, accent)
			ball(pen, side * 0.24, 0.4, FRONT - 0.05, 0.13, 0.13, 0.12, accent)
		end
		if look.print ~= "Band" then
			pen.origin = Vector3.new(0, -0.05, 0)
			drawPrint(pen, look.print, accent)
		end
		drawArms(pieces, skin, color, 1.3, shade, true)
	elseif cut == "Varsity" then
		box(pen, 0, 0, 0, 2, 2, 1, color)
		box(pen, 0, -0.91, 0, 2.05, 0.2, 1.05, WHITE)
		box(pen, 0, -0.91, 0, 2.07, 0.07, 1.07, accent)
		box(pen, 0, 1.02, 0.02, 1.2, 0.18, 1.02, WHITE)
		box(pen, 0, 0.05, FRONT - 0.02, 0.05, 1.8, 0.05, shade)
		for index = 0, 3 do
			ball(pen, 0.09, 0.66 - index * 0.42, FRONT - 0.03, 0.12, 0.12, 0.08, WHITE)
		end
		-- a letter on the chest
		box(pen, -0.62, 0.36, FRONT - 0.03, 0.11, 0.46, 0.05, accent, 18)
		box(pen, -0.42, 0.36, FRONT - 0.03, 0.11, 0.46, 0.05, accent, -18)
		drawArms(pieces, skin, WHITE, 1.5, color, true)
	elseif cut == "Jersey" then
		box(pen, 0, 0, 0, 2, 2, 1, color)
		for _, side in { -1, 1 } do
			box(pen, side * 0.93, 0, 0, 0.16, 2.01, 1.03, accent)
		end
		box(pen, 0, 1, FRONT + 0.1, 0.72, 0.08, 0.84, accent)
		-- the number 7, drawn from behind: the viewer's right is -X
		box(pen, 0, 0.42, FRONT - 0.03, 0.62, 0.16, 0.05, accent)
		box(pen, -0.07, 0.02, FRONT - 0.03, 0.17, 0.82, 0.05, accent, 22)
		drawArms(pieces, skin, color, 0.34, accent)
	elseif cut == "Stripes" then
		box(pen, 0, 0, 0, 2, 2, 1, WHITE)
		-- white on white would be no stripes at all
		local stripe = if color.R > 0.9 and color.G > 0.9 then accent else color
		for index = 0, 3 do
			box(pen, 0, 0.72 - index * 0.5, 0, 2.02, 0.24, 1.02, stripe)
		end
		box(pen, 0, 1.02, 0, 0.9, 0.12, 0.9, color)
		drawArms(pieces, skin, WHITE, 0.95, color)
	elseif cut == "Jacket" then
		box(pen, 0, 0, 0, 1.96, 2, 0.96, WHITE) -- the shirt below
		for _, side in { -1, 1 } do
			box(pen, side * 0.72, 0, 0, 0.62, 2.02, 1.08, color)
			box(pen, side * 0.5, 0.78, FRONT - 0.07, 0.2, 0.5, 0.08, shade, side * 20)
			box(pen, side * 0.74, -0.42, FRONT - 0.06, 0.36, 0.08, 0.05, shade)
		end
		box(pen, 0, 0, 0.32, 2.02, 2.02, 0.44, color)
		box(pen, 0, 1.04, 0.16, 1.3, 0.24, 0.86, shade)
		if look.print ~= "None" and look.print ~= "Band" then
			pen.origin = Vector3.new(0, 0.05, 0.02)
			drawPrint(pen, look.print, accent)
		end
		drawArms(pieces, skin, color, 1.62, shade, true)
	elseif cut == "Overalls" then
		box(pen, 0, 0, 0, 2, 2, 1, color)
		box(pen, 0, -0.62, 0, 2.05, 0.8, 1.05, pants)
		box(pen, 0, 0.02, FRONT - 0.02, 1.16, 0.7, 0.1, pants)
		box(pen, 0, -0.02, FRONT - 0.08, 0.56, 0.34, 0.04, trim(pants))
		for _, side in { -1, 1 } do
			box(pen, side * 0.56, 0.66, 0, 0.22, 0.74, 1.07, pants)
			ball(pen, side * 0.5, 0.3, FRONT - 0.08, 0.15, 0.15, 0.08, accent)
		end
		drawArms(pieces, skin, color, 0.9, shade)
	else
		box(pen, 0, 0, 0, 2, 2, 1, color)
		box(pen, 0, 1.01, -0.02, 0.8, 0.1, 0.94, shade)
		drawPrint(pen, look.print, accent)
		drawArms(pieces, skin, color, 0.85, if look.print == "Band" then accent else shade)
	end
end

local function drawLegs(pieces: { Piece }, bottom: string, skin: Color3, color: Color3, shoe: Color3, accent: Color3)
	local shade = trim(color)
	local pale = shoe.R > 0.9 and shoe.G > 0.9
	for _, side in { -1, 1 } do
		-- a hair's breadth between the legs, or trousers look like a skirt
		local pen: Pen = {
			pieces = pieces,
			slot = if side < 0 then "LeftLeg" else "RightLeg",
			origin = Vector3.new(side * 0.51, -2, 0),
		}
		if bottom == "Shorts" then
			box(pen, 0, 0.54, 0, 0.97, 0.94, 1.02, color)
			box(pen, 0, 0.14, 0, 0.98, 0.13, 1.05, shade)
			box(pen, 0, -0.2, 0, 0.88, 0.8, 0.92, skin)
			box(pen, 0, -0.5, 0, 0.92, 0.34, 0.96, WHITE) -- socks
			box(pen, 0, -0.45, 0, 0.94, 0.07, 0.98, accent)
		else
			box(pen, 0, 0.18, 0, 0.95, 1.66, 1, color)
			if bottom == "Joggers" then
				box(pen, side * 0.475, 0.18, 0, 0.04, 1.64, 0.22, accent)
				box(pen, 0, -0.56, 0, 0.97, 0.2, 1.04, shade)
			else
				box(pen, 0, -0.6, 0, 0.97, 0.16, 1.05, shade) -- turned up
			end
		end
		-- sneakers: upper, sole, toe cap, laces
		box(pen, 0, -0.78, -0.05, 0.96, 0.3, 1.14, shoe)
		box(pen, 0, -0.94, -0.06, 0.98, 0.13, 1.22, if pale then accent else WHITE)
		box(pen, 0, -0.84, -0.6, 0.9, 0.1, 0.1, if pale then dark(shoe, 0.12) else WHITE)
		for lace = 0, 1 do
			box(pen, 0, -0.62, -0.42 + lace * 0.16, 0.4, 0.04, 0.07, if pale then dark(shoe, 0.3) else WHITE)
		end
	end
end

local function drawBackpack(pieces: { Piece }, color: Color3, accent: Color3)
	local pen: Pen = { pieces = pieces, slot = "Torso", origin = Vector3.zero }
	local shade = trim(color)
	box(pen, 0, 0.02, 0.86, 1.46, 1.6, 0.66, color)
	box(pen, 0, 0.6, 0.86, 1.5, 0.12, 0.7, shade)
	box(pen, 0, -0.32, 1.24, 1.06, 0.66, 0.18, shade)
	box(pen, 0, -0.1, 1.34, 0.5, 0.07, 0.04, accent)
	box(pen, 0, 0.92, 0.72, 0.42, 0.14, 0.12, shade)
	for _, side in { -1, 1 } do
		box(pen, side * 0.7, 0.32, FRONT - 0.05, 0.2, 1.36, 0.08, shade)
		box(pen, side * 0.7, 1.03, 0.02, 0.2, 0.08, 1.12, shade)
	end
end

-- ── Whole people ────────────────────────────────────────────────────────────

local function accentOf(look: Types.Appearance): Color3
	local base = World.JacketColors[look.jacket] or World.JacketColors[1]
	local list = World.AccentColors
	-- the same look always gets the same accent, and it can always be seen
	for step = 0, #list - 1 do
		local color = list[1 + (look.jacket * 3 + look.shoes + look.pants + step) % #list]
		local apart = math.abs(color.R - base.R) + math.abs(color.G - base.G) + math.abs(color.B - base.B)
		if apart > 0.75 then
			return color
		end
	end
	return WHITE
end

function Outfits.pants(look: Types.Appearance): Color3
	local jacket = World.JacketColors[look.jacket] or World.JacketColors[1]
	return World.PantsColors[look.pants] or jacket
end

function Outfits.head(look: Types.Appearance): { Piece }
	local pieces: { Piece } = {}
	local pen: Pen = { pieces = pieces, slot = "Head", origin = Vector3.new(0, Outfits.HeadHeight, 0) }
	local skin = World.SkinTones[look.skin] or World.SkinTones[1]
	local hair = World.HairColors[look.hairColor] or INK
	local jacket = World.JacketColors[look.jacket] or World.JacketColors[1]
	local accent = accentOf(look)
	local covered = COVERS[look.hat] == true
	-- the classic head: a drum with soft edges
	drum(pen, 0, 0, 0, 1.2, 0.72, skin)
	ball(pen, 0, 0.36, 0, 1.2, 0.48, 1.2, skin)
	ball(pen, 0, -0.36, 0, 1.2, 0.48, 1.2, skin)
	drawFace(pen, look.face)
	drawHair(pen, look.hair, hair, covered, accent)
	drawBeard(pen, look.beard, hair)
	if look.glasses then
		drawGlasses(pen, (look.skin + look.hairColor) % 2 == 0)
	end
	drawHat(pen, look.hat, jacket, accent)
	return pieces
end

function Outfits.body(look: Types.Appearance): { Piece }
	local pieces: { Piece } = {}
	local skin = World.SkinTones[look.skin] or World.SkinTones[1]
	local accent = accentOf(look)
	local pants = Outfits.pants(look)
	-- dungarees in the color of the shirt would be a boiler suit
	if look.top == "Overalls" and not World.PantsColors[look.pants] then
		pants = World.PantsColors[3]
	end
	drawTop(pieces, look, skin, accent, pants)
	drawLegs(pieces, look.bottom, skin, pants, World.ShoeColors[look.shoes] or INK, accent)
	if look.backpack then
		drawBackpack(pieces, accent, World.JacketColors[look.jacket] or WHITE)
	end
	return pieces
end

-- ── Uniforms ────────────────────────────────────────────────────────────────

export type Uniform = { shirt: Color3, pants: Color3, vest: Color3, trim: Color3 }

Outfits.Uniforms = {
	Standard = {
		shirt = Color3.fromRGB(70, 116, 196),
		pants = Color3.fromRGB(38, 48, 78),
		vest = Color3.fromRGB(34, 42, 66),
		trim = Color3.fromRGB(255, 206, 72),
	},
	UniformWinter = {
		shirt = Color3.fromRGB(232, 236, 240),
		pants = Color3.fromRGB(74, 84, 102),
		vest = Color3.fromRGB(244, 124, 40),
		trim = Color3.fromRGB(250, 250, 246),
	},
	UniformParade = {
		shirt = Color3.fromRGB(196, 44, 52),
		pants = Color3.fromRGB(34, 36, 48),
		vest = Color3.fromRGB(150, 28, 40),
		trim = Color3.fromRGB(255, 206, 72),
	},
} :: { [string]: Uniform }

-- A guard: short sleeves, vest with pockets, badge, belt and boots.
function Outfits.uniform(style: string, skin: Color3): { Piece }
	local uniform = Outfits.Uniforms[style] or Outfits.Uniforms.Standard
	local pieces: { Piece } = {}
	local pen: Pen = { pieces = pieces, slot = "Torso", origin = Vector3.zero }
	local shade = trim(uniform.vest)
	box(pen, 0, 0, 0, 2, 2, 1, uniform.shirt)
	box(pen, 0, 0.1, 0, 2.06, 1.3, 1.12, uniform.vest)
	for _, side in { -1, 1 } do
		box(pen, side * 0.62, 0.86, 0, 0.44, 0.34, 1.12, uniform.vest) -- shoulders
		box(pen, side * 0.52, -0.24, FRONT - 0.12, 0.62, 0.42, 0.14, shade) -- pockets
		box(pen, side * 0.52, -0.08, FRONT - 0.2, 0.64, 0.12, 0.03, uniform.trim)
	end
	box(pen, 0, 0.1, FRONT - 0.07, 0.06, 1.28, 0.04, shade)
	ball(pen, -0.52, 0.42, FRONT - 0.09, 0.34, 0.36, 0.1, uniform.trim) -- badge
	ball(pen, -0.52, 0.42, FRONT - 0.13, 0.18, 0.19, 0.06, WHITE)
	box(pen, 0.52, 0.42, FRONT - 0.08, 0.5, 0.14, 0.05, WHITE) -- name tag
	box(pen, 0.84, 0.5, FRONT - 0.1, 0.2, 0.46, 0.16, INK) -- radio
	box(pen, 0.88, 0.82, FRONT - 0.1, 0.05, 0.3, 0.05, INK)
	box(pen, 0, -0.82, 0, 2.06, 0.24, 1.08, INK) -- belt
	box(pen, 0, -0.82, FRONT - 0.06, 0.34, 0.26, 0.06, uniform.trim)
	box(pen, 0, 1.03, 0, 1, 0.14, 0.94, uniform.shirt)
	box(pen, 0, 0.82, FRONT - 0.02, 0.2, 0.34, 0.06, INK) -- tie
	drawArms(pieces, skin, uniform.shirt, 0.95, uniform.vest)
	drawLegs(pieces, "Pants", skin, uniform.pants, INK, uniform.trim)
	return pieces
end

return Outfits
