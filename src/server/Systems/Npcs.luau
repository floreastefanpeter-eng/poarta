--!strict
-- Creating, dressing and walking NPCs. All movement runs on the server.

local CollectionService = game:GetService("CollectionService")
local PhysicsService = game:GetService("PhysicsService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Appearance = require(Shared.Appearance)
local Types = require(Shared.Types)

local Npcs = {}

local ANIMATIONS: { [string]: string } = {
	idle = "rbxassetid://507766388",
	walk = "rbxassetid://507777826",
	run = "rbxassetid://507767714",
}

local folder: Folder
local template: Model? = nil
local walkTokens: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any
local tracks: { [Model]: { [string]: AnimationTrack } } = setmetatable({}, { __mode = "k" }) :: any

local function getTemplate(): Model
	local existing = template
	if existing then
		return existing
	end
	local model = Players:CreateHumanoidModelFromDescriptionAsync(
		Appearance.plain(Instance.new("HumanoidDescription")),
		Enum.HumanoidRigType.R15
	)
	local animate = model:FindFirstChild("Animate")
	if animate then
		animate:Destroy()
	end
	for _, item in model:GetDescendants() do
		if item:IsA("BasePart") then
			item.CollisionGroup = "Npc"
		end
	end
	template = model
	return model
end

function Npcs.folder(): Folder
	return folder
end

function Npcs.spawn(look: Types.Appearance, at: CFrame, name: string): Model
	local model = getTemplate():Clone()
	model.Name = name
	local humanoid = model:FindFirstChildOfClass("Humanoid") :: Humanoid
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	humanoid.BreakJointsOnDeath = true
	humanoid.WalkSpeed = 8
	humanoid:SetStateEnabled(Enum.HumanoidStateType.Climbing, false)
	humanoid:SetStateEnabled(Enum.HumanoidStateType.Swimming, false)
	Appearance.dress(model, look)
	model:PivotTo(at + Vector3.new(0, 3, 0))
	model.Parent = folder
	local root = model:FindFirstChild("HumanoidRootPart") :: BasePart
	if root:CanSetNetworkOwnership() then
		root:SetNetworkOwner(nil)
	end

	local animator = humanoid:FindFirstChildOfClass("Animator") or Instance.new("Animator")
	animator.Parent = humanoid
	local loaded: { [string]: AnimationTrack } = {}
	for key, id in ANIMATIONS do
		local animation = Instance.new("Animation")
		animation.AnimationId = id
		local track = (animator :: Animator):LoadAnimation(animation)
		track.Looped = true
		loaded[key] = track
	end
	tracks[model] = loaded
	loaded.idle:Play()
	return model
end

local function animate(model: Model, name: string)
	local mine: { [string]: AnimationTrack }? = tracks[model]
	if mine then
		for key, track in mine do
			if key == name then
				if not track.IsPlaying then
					track:Play(0.2)
				end
			elseif track.IsPlaying then
				track:Stop(0.2)
			end
		end
	end
end
Npcs.animate = animate

function Npcs.root(model: Model): BasePart?
	return model:FindFirstChild("HumanoidRootPart") :: BasePart?
end

-- Walks through the points. Yields; false when interrupted by a newer walk,
-- a stun or the end of the NPC. An NPC that gets stuck is placed on the point,
-- because a queue that jams forever would end the game.
function Npcs.walk(model: Model, path: { CFrame }, speed: number?): boolean
	local token = (walkTokens[model] or 0) + 1
	walkTokens[model] = token
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	local root = Npcs.root(model)
	if not humanoid or not root then
		return false
	end
	local walkSpeed = speed or 8
	humanoid.WalkSpeed = walkSpeed
	animate(model, if walkSpeed > 12 then "run" else "walk")

	for _, point in path do
		local target = point.Position
		local flat = Vector3.new(target.X, root.Position.Y, target.Z)
		local deadline = os.clock() + (flat - root.Position).Magnitude / walkSpeed * 1.7 + 2.5
		local reissue = 0
		while true do
			if walkTokens[model] ~= token or not model.Parent or humanoid.Health <= 0 then
				return false
			end
			if model:GetAttribute("Stunned") then
				deadline += 0.1
				reissue = 0
			else
				local offset = target - root.Position
				if Vector3.new(offset.X, 0, offset.Z).Magnitude < 1.3 then
					break
				end
				if os.clock() > deadline then
					model:PivotTo(CFrame.new(target.X, root.Position.Y, target.Z) * root.CFrame.Rotation)
					break
				end
				if os.clock() >= reissue then
					humanoid:MoveTo(target)
					reissue = os.clock() + 5
				end
			end
			task.wait(0.1)
		end
	end
	animate(model, "idle")
	-- face the way the marker points
	local last = path[#path]
	if last then
		local look = last.LookVector
		local position = root.Position
		root.CFrame = CFrame.lookAt(position, position + Vector3.new(look.X, 0, look.Z))
	end
	return true
end

function Npcs.stop(model: Model)
	walkTokens[model] = (walkTokens[model] or 0) + 1
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	local root = Npcs.root(model)
	if humanoid and root then
		humanoid:MoveTo(root.Position)
	end
	animate(model, "idle")
end

function Npcs.remove(model: Model)
	walkTokens[model] = nil
	tracks[model] = nil
	model:Destroy()
end

function Npcs.init()
	folder = Instance.new("Folder")
	folder.Name = "Npcs"
	folder.Parent = workspace
	for _, group in { "Npc", "Gate" } do
		PhysicsService:RegisterCollisionGroup(group)
	end
	PhysicsService:CollisionGroupSetCollidable("Npc", "Npc", false)
	PhysicsService:CollisionGroupSetCollidable("Npc", "Gate", false)
	for _, gate in CollectionService:GetTagged("Gate") do
		(gate :: BasePart).CollisionGroup = "Gate"
	end
end

return Npcs
