--!strict
-- Puts players into the world: guards in uniform, travelers in disguise.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Appearance = require(Shared.Appearance)
local Types = require(Shared.Types)
local MapRefs = require(script.Parent.MapRefs)
local PlayerData = require(script.Parent.PlayerData)

local Spawner = {}

local random = Random.new()

local function place(character: Model, at: CFrame)
	character:PivotTo(at + Vector3.new(random:NextNumber(-2, 2), 3, random:NextNumber(-2, 2)))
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
	return Appearance.plain(description)
end

function Spawner.guard(player: Player)
	player:LoadCharacterWithHumanoidDescriptionAsync(guardDescription(player))
	local character = alive(player)
	if not character then
		return
	end
	local profile = PlayerData.get(player)
	Appearance.uniform(character, if profile then profile.equipped.Style or "Standard" else "Standard")
	local spots = MapRefs.points("GuardSpawn")
	place(character, spots[random:NextInteger(1, #spots)])
end

function Spawner.traveler(player: Player, look: Types.Appearance)
	player:LoadCharacterWithHumanoidDescriptionAsync(Appearance.plain(Instance.new("HumanoidDescription")))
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

-- Hands up: nobody walks away in the middle of a search.
function Spawner.freeze(player: Player, frozen: boolean)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root then
		root.Anchored = frozen
	end
end

function Spawner.teleport(player: Player, at: CFrame)
	local character = player.Character
	if character then
		place(character, at)
	end
end

return Spawner
