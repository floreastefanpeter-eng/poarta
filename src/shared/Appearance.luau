--!strict
-- Draws a traveler from plain appearance data. The booth, the queue and the
-- passport photo all use this module, so "same face" always looks the same.

local Types = require(script.Parent.Types)
local World = require(script.Parent.Config.World)

type Piece = { size: Vector3, offset: CFrame, color: Color3, material: Enum.Material?, ball: boolean? }

local Appearance = {}

local BLACK = Color3.fromRGB(22, 22, 24)

-- Pieces are designed for a head 1.2 studs tall, looking down -Z.
local function headPieces(look: Types.Appearance): { Piece }
	local pieces: { Piece } = {}
	local hair = World.HairColors[look.hairColor] or BLACK

	local function add(
		x: number,
		y: number,
		z: number,
		sx: number,
		sy: number,
		sz: number,
		color: Color3?,
		box: boolean?
	)
		table.insert(pieces, {
			size = Vector3.new(sx, sy, sz),
			offset = CFrame.new(x, y, z),
			color = color or hair,
			ball = not box,
		})
	end

	local covered = look.hat ~= "None"
	if look.hair ~= "Bald" then
		if not covered then
			add(0, 0.36, 0.08, 1.34, 0.78, 1.32)
		end
		add(0, 0.12, 0.34, 1.3, 1, 0.76) -- back of the head
	end
	if look.hair == "Side" and not covered then
		add(-0.18, 0.62, -0.28, 1.06, 0.4, 0.82)
		add(0.4, 0.5, -0.2, 0.5, 0.36, 0.8)
	elseif look.hair == "Long" then
		add(0, -0.42, 0.42, 1.26, 1.7, 0.56)
		add(-0.6, -0.2, 0.14, 0.32, 1.5, 0.72)
		add(0.6, -0.2, 0.14, 0.32, 1.5, 0.72)
	elseif look.hair == "Bun" then
		add(0, if covered then 0 else 0.74, 0.62, 0.62, 0.6, 0.6)
	elseif look.hair == "Curly" then
		for index = 0, 6 do
			local angle = math.pi * index / 6
			local y = if covered then 0.02 else 0.44
			add(math.cos(angle) * 0.56, y, math.sin(angle) * 0.44 + 0.04, 0.56, 0.62, 0.56)
		end
		if not covered then
			add(-0.24, 0.72, -0.14, 0.62, 0.5, 0.62)
			add(0.26, 0.72, -0.06, 0.62, 0.5, 0.62)
			add(0, 0.76, 0.24, 0.66, 0.5, 0.62)
		end
	end

	local beard = hair:Lerp(BLACK, 0.25)
	if look.beard == "Full" then
		add(0, -0.42, -0.26, 1.06, 0.62, 0.82, beard)
		add(0, -0.18, -0.56, 0.56, 0.14, 0.16, beard)
	elseif look.beard == "Moustache" then
		add(-0.14, -0.17, -0.58, 0.34, 0.15, 0.14, beard)
		add(0.14, -0.17, -0.58, 0.34, 0.15, 0.14, beard)
	elseif look.beard == "Goatee" then
		add(0, -0.5, -0.46, 0.36, 0.36, 0.34, beard)
	end

	if look.glasses then
		add(-0.24, 0.08, -0.6, 0.36, 0.28, 0.06, BLACK, true)
		add(0.24, 0.08, -0.6, 0.36, 0.28, 0.06, BLACK, true)
		add(0, 0.12, -0.61, 0.16, 0.05, 0.05, BLACK, true)
	end

	local jacket = World.JacketColors[look.jacket] or BLACK
	if look.hat == "Cap" then
		add(0, 0.46, 0.04, 1.38, 0.72, 1.38, jacket:Lerp(BLACK, 0.35))
		add(0, 0.38, -0.72, 0.94, 0.1, 0.62, jacket:Lerp(BLACK, 0.5))
	elseif look.hat == "Beanie" then
		add(0, 0.5, 0.06, 1.4, 0.96, 1.4, jacket:Lerp(Color3.new(1, 1, 1), 0.12))
		add(0, 0.3, 0.02, 1.42, 0.3, 1.42, jacket:Lerp(BLACK, 0.25))
	end
	return pieces
end

local function makePart(piece: Piece, scale: number): Part
	local part = Instance.new("Part")
	part.Name = "LookPiece"
	part.Size = piece.size * scale
	part.Color = piece.color
	part.Material = piece.material or Enum.Material.Fabric
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Massless = true
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	if piece.ball then
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = part
	end
	return part
end

local function weld(part: BasePart, to: BasePart, offset: CFrame)
	part.CFrame = to.CFrame * offset
	local constraint = Instance.new("WeldConstraint")
	constraint.Part0 = to
	constraint.Part1 = part
	constraint.Parent = part
end

local LIMBS: { [string]: string } = {
	Head = "skin",
	LeftHand = "skin",
	RightHand = "skin",
	UpperTorso = "jacket",
	LowerTorso = "jacket",
	LeftUpperArm = "jacket",
	RightUpperArm = "jacket",
	LeftLowerArm = "jacket",
	RightLowerArm = "jacket",
	LeftUpperLeg = "pants",
	RightUpperLeg = "pants",
	LeftLowerLeg = "pants",
	RightLowerLeg = "pants",
	LeftFoot = "shoes",
	RightFoot = "shoes",
}

function Appearance.colors(look: Types.Appearance): { [string]: Color3 }
	return {
		skin = World.SkinTones[look.skin] or World.SkinTones[1],
		jacket = World.JacketColors[look.jacket] or World.JacketColors[1],
		pants = World.PantsColors[look.pants] or World.PantsColors[1],
		shoes = World.ShoeColors[look.shoes] or World.ShoeColors[1],
	}
end

-- Dresses an R15 character (NPC or disguised player).
function Appearance.dress(character: Model, look: Types.Appearance)
	local colors = Appearance.colors(look)
	for _, child in character:GetChildren() do
		if
			child:IsA("Accessory")
			or child:IsA("Clothing")
			or child:IsA("ShirtGraphic")
			or child.Name == "LookPiece"
		then
			child:Destroy()
		elseif child:IsA("BodyColors") then
			child:Destroy()
		elseif child:IsA("BasePart") then
			local slot = LIMBS[child.Name]
			if slot then
				child.Color = colors[slot]
				child.Material = if slot == "skin" then Enum.Material.SmoothPlastic else Enum.Material.Fabric
			end
		end
	end

	local head = character:FindFirstChild("Head") :: BasePart?
	if head then
		local scale = head.Size.Y / 1.2
		for _, piece in headPieces(look) do
			local part = makePart(piece, scale)
			weld(part, head, piece.offset.Rotation + piece.offset.Position * scale)
			part.Parent = character
		end
	end

	local torso = character:FindFirstChild("UpperTorso") :: BasePart?
	if torso then
		local size = torso.Size
		local dark = colors.jacket:Lerp(BLACK, 0.35)
		local extras: { Piece } = {
			-- collar, zipper and belt give the flat torso some depth
			{
				size = Vector3.new(size.X * 0.62, 0.26, size.Z * 1.08),
				offset = CFrame.new(0, size.Y * 0.5, 0),
				color = dark,
			},
			{
				size = Vector3.new(0.08, size.Y * 0.95, 0.06),
				offset = CFrame.new(0, 0, -size.Z * 0.5 - 0.01),
				color = dark,
			},
		}
		if look.backpack then
			table.insert(extras, {
				size = Vector3.new(1.4, 1.5, 0.62),
				offset = CFrame.new(0, 0.05, size.Z * 0.5 + 0.3),
				color = Color3.fromRGB(58, 62, 48),
			})
			table.insert(extras, {
				size = Vector3.new(1, 0.62, 0.3),
				offset = CFrame.new(0, -0.25, size.Z * 0.5 + 0.7),
				color = Color3.fromRGB(46, 50, 40),
			})
			for _, side in { -1, 1 } do
				table.insert(extras, {
					size = Vector3.new(0.2, size.Y, 0.08),
					offset = CFrame.new(side * size.X * 0.3, 0.05, -size.Z * 0.5 - 0.03),
					color = Color3.fromRGB(46, 50, 40),
				})
			end
		end
		for _, piece in extras do
			local part = makePart(piece, 1)
			weld(part, torso, piece.offset)
			part.Parent = character
		end
	end
end

-- A head-and-shoulders model for ViewportFrames, centred on the origin.
function Appearance.bust(look: Types.Appearance): Model
	local colors = Appearance.colors(look)
	local model = Instance.new("Model")
	model.Name = "Bust"

	local function place(piece: Piece): Part
		local part = makePart(piece, 1)
		part.Anchored = true
		part.CFrame = piece.offset
		part.Parent = model
		return part
	end

	local head = place({ size = Vector3.new(1.2, 1.2, 1.2), offset = CFrame.identity, color = colors.skin })
	head.Name = "Head"
	head.Material = Enum.Material.SmoothPlastic
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Head
	mesh.Scale = Vector3.new(1.02, 1.02, 1.02)
	mesh.Parent = head
	local face = Instance.new("Decal")
	face.Texture = "rbxasset://textures/face.png"
	face.Face = Enum.NormalId.Front
	face.Parent = head

	place({ size = Vector3.new(0.6, 0.4, 0.6), offset = CFrame.new(0, -0.72, 0.04), color = colors.skin, ball = true })
	place({ size = Vector3.new(2.1, 1.5, 1), offset = CFrame.new(0, -1.62, 0.1), color = colors.jacket })
	place({
		size = Vector3.new(1.1, 0.26, 1.06),
		offset = CFrame.new(0, -0.86, 0.1),
		color = colors.jacket:Lerp(BLACK, 0.35),
	})
	for _, piece in headPieces(look) do
		place(piece)
	end
	return model
end

return Appearance
