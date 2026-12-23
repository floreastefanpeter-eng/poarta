--!strict
-- Puts a look on a person. The booth, the queue, the passport photo and the
-- wanted poster all use this module, so "same face" always looks the same.

local Outfits = require(script.Parent.Outfits)
local Types = require(script.Parent.Types)
local World = require(script.Parent.Config.World)

local Appearance = {}

-- Which part of an R15 rig carries which block. The rig itself is invisible:
-- it keeps the hitboxes and the animations, the blocks swing with it.
local RIG: { [Outfits.Slot]: { part: string, at: Vector3 } } = {
	Head = { part = "Head", at = Vector3.new(0, 1.6, 0) },
	Torso = { part = "UpperTorso", at = Vector3.new(0, 0.2, 0) },
	LeftArm = { part = "LeftUpperArm", at = Vector3.new(-1.5, 0.4, 0) },
	RightArm = { part = "RightUpperArm", at = Vector3.new(1.5, 0.4, 0) },
	LeftLeg = { part = "LeftUpperLeg", at = Vector3.new(-0.5, -1.4, 0) },
	RightLeg = { part = "RightUpperLeg", at = Vector3.new(0.5, -1.4, 0) },
}

local function makePart(piece: Outfits.Piece): Part
	local part = Instance.new("Part")
	part.Name = "LookPiece"
	part.Size = piece.size
	part.Color = piece.color
	part.Material = Enum.Material.SmoothPlastic
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Massless = true
	part.CastShadow = piece.solid
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	if piece.shape == "Cylinder" then
		part.Shape = Enum.PartType.Cylinder
	elseif piece.shape == "Ball" then
		-- a sphere mesh may be squashed, a ball part may not
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = part
	end
	return part
end

-- Every joint of an R15 rig has the same attachment on both sides.
local JOINTS: { [string]: { parent: string, joint: string } } = {
	LowerTorso = { parent = "HumanoidRootPart", joint = "RootRigAttachment" },
	UpperTorso = { parent = "LowerTorso", joint = "WaistRigAttachment" },
	Head = { parent = "UpperTorso", joint = "NeckRigAttachment" },
	LeftUpperArm = { parent = "UpperTorso", joint = "LeftShoulderRigAttachment" },
	RightUpperArm = { parent = "UpperTorso", joint = "RightShoulderRigAttachment" },
	LeftUpperLeg = { parent = "LowerTorso", joint = "LeftHipRigAttachment" },
	RightUpperLeg = { parent = "LowerTorso", joint = "RightHipRigAttachment" },
}

-- Where a part sits on a rig that stands still, whatever it is doing now.
local function restOf(character: Model, name: string, fallback: Vector3): CFrame
	local at = CFrame.identity
	local current = name
	while current ~= "HumanoidRootPart" do
		local spec = JOINTS[current]
		local part = spec and character:FindFirstChild(current)
		local parent = spec and character:FindFirstChild(spec.parent)
		local mine = part and part:FindFirstChild(spec.joint)
		local theirs = parent and parent:FindFirstChild(spec.joint)
		if not mine or not theirs or not mine:IsA("Attachment") or not theirs:IsA("Attachment") then
			return CFrame.new(fallback)
		end
		at = theirs.CFrame * mine.CFrame:Inverse() * at
		current = spec.parent
	end
	return at
end

local function strip(character: Model, slots: { [string]: boolean })
	for _, child in character:GetChildren() do
		if child.Name == "LookPiece" or child.Name == "Gear" then
			child:Destroy()
		elseif child:IsA("Clothing") or child:IsA("ShirtGraphic") then
			child:Destroy()
		elseif child:IsA("Accessory") and slots.Head then
			child:Destroy()
		end
	end
end

local BODY = {
	"UpperTorso",
	"LowerTorso",
	"LeftUpperArm",
	"LeftLowerArm",
	"LeftHand",
	"RightUpperArm",
	"RightLowerArm",
	"RightHand",
	"LeftUpperLeg",
	"LeftLowerLeg",
	"LeftFoot",
	"RightUpperLeg",
	"RightLowerLeg",
	"RightFoot",
}

local function hide(character: Model, name: string)
	local part = character:FindFirstChild(name) :: BasePart?
	if part then
		part.Transparency = 1
		for _, item in part:GetChildren() do
			if item:IsA("Decal") then
				item:Destroy()
			end
		end
	end
end

local function hang(character: Model, pieces: { Outfits.Piece })
	local offsets: { [string]: { part: BasePart, rest: CFrame } } = {}
	for slot, spec in RIG do
		local part = character:FindFirstChild(spec.part) :: BasePart?
		if part then
			offsets[slot] = { part = part, rest = restOf(character, spec.part, spec.at) }
		end
	end
	for _, piece in pieces do
		local carrier = offsets[piece.slot]
		if carrier then
			local part = makePart(piece)
			part.CFrame = carrier.part.CFrame * carrier.rest:Inverse() * piece.at
			local weld = Instance.new("WeldConstraint")
			weld.Part0 = carrier.part
			weld.Part1 = part
			weld.Parent = part
			part.Parent = character
		end
	end
end

-- Dresses an R15 character (NPC or disguised player) from head to toe.
function Appearance.dress(character: Model, look: Types.Appearance)
	strip(character, { Head = true })
	for _, name in BODY do
		hide(character, name)
	end
	hide(character, "Head")
	hang(character, Outfits.head(look))
	hang(character, Outfits.body(look))
end

-- A guard keeps their own head and hair and gets the uniform.
function Appearance.uniform(character: Model, style: string)
	strip(character, {})
	local head = character:FindFirstChild("Head") :: BasePart?
	for _, name in BODY do
		hide(character, name)
	end
	hang(character, Outfits.uniform(style, if head then head.Color else World.SkinTones[2]))
end

-- Every new rig in the classic proportions, so that the blocks fit.
function Appearance.plain(description: HumanoidDescription): HumanoidDescription
	description.HeightScale = 1
	description.WidthScale = 1
	description.DepthScale = 1
	description.HeadScale = 1
	description.BodyTypeScale = 0
	description.ProportionScale = 0
	return description
end

local function statue(name: string, pieces: { Outfits.Piece }, origin: Vector3): Model
	local model = Instance.new("Model")
	model.Name = name
	for _, piece in pieces do
		local part = makePart(piece)
		part.Anchored = true
		part.CFrame = piece.at - origin
		part.Parent = model
	end
	return model
end

-- Head, shoulders and chest for ViewportFrames, the head on the origin.
function Appearance.bust(look: Types.Appearance): Model
	local pieces = Outfits.head(look)
	for _, piece in Outfits.body(look) do
		if piece.slot == "Torso" or piece.slot == "LeftArm" or piece.slot == "RightArm" then
			table.insert(pieces, piece)
		end
	end
	return statue("Bust", pieces, Vector3.new(0, Outfits.HeadHeight, 0))
end

-- A whole person standing still, the middle of the torso on the origin.
function Appearance.figure(look: Types.Appearance): Model
	local pieces = Outfits.head(look)
	table.move(Outfits.body(look), 1, 1000, #pieces + 1, pieces)
	return statue("Figure", pieces, Vector3.zero)
end

function Appearance.guardFigure(look: Types.Appearance, style: string): Model
	local pieces = Outfits.head(look)
	table.move(Outfits.uniform(style, World.SkinTones[look.skin] or World.SkinTones[1]), 1, 1000, #pieces + 1, pieces)
	return statue("Figure", pieces, Vector3.zero)
end

return Appearance
