--!strict
-- Puts players into the world: guards in uniform, travelers in disguise.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Appearance = require(Shared.Appearance)
local Quests = require(Shared.Config.Quests)
local Types = require(Shared.Types)
local MapRefs = require(script.Parent.MapRefs)
local PlayerData = require(script.Parent.PlayerData)

local Spawner = {}

local random = Random.new()

local UNIFORMS = {
	Standard = {
		shirt = Color3.fromRGB(38, 48, 66),
		pants = Color3.fromRGB(30, 34, 42),
		vest = Color3.fromRGB(24, 27, 32),
	},
	UniformWinter = {
		shirt = Color3.fromRGB(72, 82, 94),
		pants = Color3.fromRGB(46, 50, 58),
		vest = Color3.fromRGB(196, 120, 24),
	},
	UniformParade = {
		shirt = Color3.fromRGB(24, 30, 48),
		pants = Color3.fromRGB(24, 30, 48),
		vest = Color3.fromRGB(120, 28, 34),
	},
}

local function place(character: Model, at: CFrame)
	character:PivotTo(at + Vector3.new(random:NextNumber(-2, 2), 3, random:NextNumber(-2, 2)))
end

local function attach(
	character: Model,
	to: BasePart,
	size: Vector3,
	offset: CFrame,
	color: Color3,
	material: Enum.Material
): Part
	local part = Instance.new("Part")
	part.Name = "Gear"
	part.Size = size
	part.Color = color
	part.Material = material
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Massless = true
	part.CFrame = to.CFrame * offset
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = to
	weld.Part1 = part
	weld.Parent = part
	part.Parent = character
	return part
end

-- Keeps the player's own head and hair, replaces the clothes with a uniform.
local function dressGuard(character: Model, style: string)
	local uniform = UNIFORMS[style] or UNIFORMS.Standard
	for _, child in character:GetChildren() do
		if child:IsA("Clothing") or child:IsA("ShirtGraphic") then
			child:Destroy()
		elseif child:IsA("BasePart") then
			local name = child.Name
			if string.find(name, "Torso") or string.find(name, "Arm") then
				child.Color = uniform.shirt
				child.Material = Enum.Material.Fabric
			elseif string.find(name, "Leg") then
				child.Color = uniform.pants
				child.Material = Enum.Material.Fabric
			elseif string.find(name, "Foot") then
				child.Color = Color3.fromRGB(20, 20, 22)
				child.Material = Enum.Material.Leather
			end
		end
	end
	local torso = character:FindFirstChild("UpperTorso") :: BasePart?
	if torso then
		local size = torso.Size
		local fabric = Enum.Material.Fabric
		attach(
			character,
			torso,
			Vector3.new(size.X * 1.06, size.Y * 0.86, 0.22),
			CFrame.new(0, -0.04, -size.Z / 2 - 0.08),
			uniform.vest,
			fabric
		)
		attach(
			character,
			torso,
			Vector3.new(size.X * 1.06, size.Y * 0.86, 0.22),
			CFrame.new(0, -0.04, size.Z / 2 + 0.08),
			uniform.vest,
			fabric
		)
		for index = -1, 1 do
			attach(
				character,
				torso,
				Vector3.new(0.42, 0.42, 0.18),
				CFrame.new(index * 0.5, -0.36, -size.Z / 2 - 0.26),
				uniform.vest:Lerp(Color3.new(1, 1, 1), 0.08),
				fabric
			)
		end
		attach(
			character,
			torso,
			Vector3.new(0.24, 0.28, 0.06),
			CFrame.new(-0.46, 0.34, -size.Z / 2 - 0.22),
			Color3.fromRGB(206, 176, 92),
			Enum.Material.Metal
		)
		attach(
			character,
			torso,
			Vector3.new(0.2, 0.42, 0.16),
			CFrame.new(0.6, 0.36, -size.Z / 2 - 0.22),
			Color3.fromRGB(18, 18, 20),
			Enum.Material.SmoothPlastic
		)
	end
end

local function alive(player: Player): Model?
	local character = player.Character
	if character then
		character:WaitForChild("HumanoidRootPart", 5)
	end
	return character
end

-- The player's own look without clothes and big accessories.
local function guardDescription(player: Player): HumanoidDescription
	local ok, result = pcall(function()
		return Players:GetHumanoidDescriptionFromUserIdAsync(player.UserId)
	end)
	local description: HumanoidDescription = if ok and result then result else Instance.new("HumanoidDescription")
	description.Shirt = 0
	description.Pants = 0
	description.GraphicTShirt = 0
	description.BackAccessory = ""
	description.FrontAccessory = ""
	description.ShouldersAccessory = ""
	description.WaistAccessory = ""
	for _, part in { "Head", "Torso", "LeftArm", "RightArm", "LeftLeg", "RightLeg" } do
		(description :: any)[part] = 0 -- the uniform is cut for the standard body
	end
	return description
end

function Spawner.guard(player: Player)
	player:LoadCharacterWithHumanoidDescriptionAsync(guardDescription(player))
	local character = alive(player)
	if not character then
		return
	end
	local profile = PlayerData.get(player)
	dressGuard(character, if profile then profile.equipped.Style or "Standard" else "Standard")
	local spots = MapRefs.points("GuardSpawn")
	place(character, spots[random:NextInteger(1, #spots)])
end

function Spawner.traveler(player: Player, look: Types.Appearance)
	player:LoadCharacterWithHumanoidDescriptionAsync(Instance.new("HumanoidDescription"))
	local character = alive(player)
	if not character then
		return
	end
	Appearance.dress(character, look)
	-- no floating name: guards must not know who is a player
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	end
	local spots = MapRefs.points("TravelerSpawn")
	place(character, spots[random:NextInteger(1, #spots)])
end

-- What the player carries, for everybody to see. nil takes it away.
function Spawner.carry(player: Player, id: string?)
	local character = player.Character
	if not character then
		return
	end
	local old = character:FindFirstChild("Carried")
	if old then
		old:Destroy()
	end
	local spec = if id then Quests.Props[id] else nil
	local torso = character:FindFirstChild("UpperTorso") :: BasePart?
	if spec and torso then
		local part = attach(
			character,
			torso,
			spec.size,
			CFrame.new(0, -0.2, -torso.Size.Z / 2 - spec.size.Z / 2 - 0.1),
			spec.color,
			(Enum.Material :: any)[spec.material]
		)
		part.Name = "Carried"
	end
end

function Spawner.teleport(player: Player, at: CFrame)
	local character = player.Character
	if character then
		place(character, at)
	end
end

return Spawner
