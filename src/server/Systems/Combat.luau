--!strict
-- Weapons, stuns and handcuffs. Clients only say where they aim; the server
-- checks the weapon, the rate of fire and the target, and does the raycast.

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)
local Signal = require(Shared.Util.Signal)
local Weapons = require(Shared.Config.Weapons)
local Duty = require(script.Parent.Duty)
local PlayerData = require(script.Parent.PlayerData)

local Combat = {}
Combat.Cuffed = Signal.new() -- (guard, model)
Combat.Downed = Signal.new() -- (attacker: Player?, model)

type Ammo = { rounds: number, lastShot: number, reloading: boolean }
local ammo: { [Tool]: Ammo } = setmetatable({}, { __mode = "k" }) :: any
local lastMisfire: { [Player]: number } = {}
local random = Random.new()

local function makePart(tool: Tool, handle: BasePart?, name: string, size: Vector3, offset: CFrame, color: Color3): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.Color = color
	part.Material = Enum.Material.Metal
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.Massless = true
	if handle then
		part.CFrame = handle.CFrame * offset
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = handle
		weld.Part1 = part
		weld.Parent = part
	end
	part.Parent = tool
	return part
end

local function buildTool(weapon: string): Tool
	local spec = Weapons[weapon]
	local tool = Instance.new("Tool")
	tool.Name = weapon
	tool.CanBeDropped = false
	tool.RequiresHandle = true
	tool:SetAttribute("Weapon", weapon)
	local dark = Color3.fromRGB(24, 25, 27)
	local handle = makePart(tool, nil, "Handle", Vector3.new(0.22, 0.62, 0.32), CFrame.identity, dark)
	if weapon == "Carbine" then
		makePart(tool, handle, "Receiver", Vector3.new(0.26, 0.38, 1.7), CFrame.new(0, 0.42, -0.35), spec.color)
		makePart(tool, handle, "Guard", Vector3.new(0.3, 0.34, 1.1), CFrame.new(0, 0.42, -1.7), dark)
		makePart(tool, handle, "Barrel", Vector3.new(0.12, 0.12, 0.9), CFrame.new(0, 0.46, -2.6), dark)
		makePart(tool, handle, "Stock", Vector3.new(0.2, 0.42, 1), CFrame.new(0, 0.34, 0.95), dark)
		makePart(
			tool,
			handle,
			"Magazine",
			Vector3.new(0.18, 0.8, 0.36),
			CFrame.new(0, -0.06, -0.75) * CFrame.Angles(0.2, 0, 0),
			dark
		)
		makePart(tool, handle, "Sight", Vector3.new(0.18, 0.22, 0.42), CFrame.new(0, 0.72, -0.3), dark)
	else
		makePart(tool, handle, "Slide", Vector3.new(0.24, 0.28, 1), CFrame.new(0, 0.38, -0.3), spec.color)
		makePart(tool, handle, "Muzzle", Vector3.new(0.12, 0.12, 0.14), CFrame.new(0, 0.4, -0.86), dark)
		if weapon == "Taser" then
			makePart(tool, handle, "Cartridge", Vector3.new(0.3, 0.34, 0.26), CFrame.new(0, 0.38, -0.92), dark)
		end
	end
	tool.Grip = CFrame.new(0, -0.1, 0.05)
	ammo[tool] = { rounds = spec.magazine, lastShot = 0, reloading = false }
	return tool
end

function Combat.give(player: Player, weapons: { string })
	local backpack = player:FindFirstChildOfClass("Backpack") or player:WaitForChild("Backpack", 5)
	if not backpack then
		return
	end
	-- the weapon in hand sits in the character, not in the backpack
	for _, holder in { backpack, player.Character } :: { Instance } do
		for _, item in holder:GetChildren() do
			if item:IsA("Tool") then
				item:Destroy()
			end
		end
	end
	for _, weapon in weapons do
		if Weapons[weapon] then
			buildTool(weapon).Parent = backpack
		end
	end
end

-- The guard's loadout: taser always, the rest is bought.
function Combat.guardLoadout(player: Player): { string }
	local list = { "Taser" }
	for _, weapon in { "Pistol", "Carbine" } do
		if PlayerData.owns(player, weapon) then
			table.insert(list, weapon)
		end
	end
	return list
end

function Combat.isStunned(model: Model): boolean
	return model:GetAttribute("Stunned") == true
end

function Combat.release(model: Model)
	model:SetAttribute("Stunned", nil)
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.PlatformStand = false
	end
	local prompt = model:FindFirstChild("CuffPrompt", true)
	if prompt then
		prompt:Destroy()
	end
end

function Combat.stun(model: Model, seconds: number)
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	local root = model:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not humanoid or not root or humanoid.Health <= 0 then
		return
	end
	local stamp = os.clock()
	model:SetAttribute("Stunned", true)
	model:SetAttribute("StunStamp", stamp)
	humanoid.PlatformStand = true
	if not root:FindFirstChild("CuffPrompt") then
		local prompt = Instance.new("ProximityPrompt")
		prompt.Name = "CuffPrompt"
		prompt.ActionText = "Arrest"
		prompt.ObjectText = "Suspect"
		prompt.HoldDuration = 0.8
		prompt.MaxActivationDistance = 10
		prompt.RequiresLineOfSight = false
		prompt.Triggered:Connect(function(guard: Player)
			if guard:GetAttribute("Role") == "Guard" and Combat.isStunned(model) then
				Combat.release(model)
				Combat.Cuffed:fire(guard, model)
			end
		end)
		prompt.Parent = root
	end
	task.delay(seconds, function()
		if model.Parent and model:GetAttribute("StunStamp") == stamp then
			Combat.release(model)
		end
	end)
end

-- May this player hurt that character?
local function legalTarget(attacker: Player, model: Model): boolean
	if model:GetAttribute("Hostile") or model:GetAttribute("Runner") then
		return attacker:GetAttribute("Role") == "Guard"
	end
	local victim = Players:GetPlayerFromCharacter(model)
	if victim then
		if attacker:GetAttribute("Role") == "Guard" then
			return victim:GetAttribute("Wanted") == true
		end
		return victim:GetAttribute("Role") == "Guard" and attacker:GetAttribute("Wanted") == true
	end
	return false
end

local function findCharacter(part: Instance?): (Model?, Humanoid?)
	local current = part
	while current and current ~= workspace do
		if current:IsA("Model") then
			local humanoid = current:FindFirstChildOfClass("Humanoid")
			if humanoid then
				return current, humanoid
			end
		end
		current = current.Parent
	end
	return nil, nil
end

function Combat.damage(attacker: Player?, model: Model, humanoid: Humanoid, amount: number)
	if humanoid.Health <= 0 then
		return
	end
	humanoid:TakeDamage(amount)
	if humanoid.Health <= 0 then
		Combat.Downed:fire(attacker, model)
	end
end

local function sendAmmo(player: Player, weapon: string, state: Ammo)
	Net.send(player, "Ammo", weapon, state.rounds, Weapons[weapon].magazine, state.reloading)
end

local function heldWeapon(player: Player): (Tool?, string?)
	local character = player.Character
	local tool = character and character:FindFirstChildOfClass("Tool")
	local weapon = tool and tool:GetAttribute("Weapon")
	if tool and typeof(weapon) == "string" then
		return tool, weapon
	end
	return nil, nil
end

local function reload(player: Player)
	local tool, weapon = heldWeapon(player)
	local state = tool and ammo[tool]
	if not tool or not weapon or not state or state.reloading or state.rounds == Weapons[weapon].magazine then
		return
	end
	state.reloading = true
	sendAmmo(player, weapon, state)
	task.wait(Weapons[weapon].reload)
	state.reloading = false
	if tool.Parent == player.Character then
		state.rounds = Weapons[weapon].magazine
	end
	sendAmmo(player, weapon, state)
end

-- Shared by players and raiders.
function Combat.cast(
	origin: Vector3,
	direction: Vector3,
	range: number,
	ignore: { Instance }
): (Vector3, RaycastResult?)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = ignore
	params.IgnoreWater = true
	local result = workspace:Raycast(origin, direction * range, params)
	return if result then result.Position else origin + direction * range, result
end

local function onFire(player: Player, origin: Vector3, direction: Vector3)
	local tool, weapon = heldWeapon(player)
	local state = tool and ammo[tool]
	local character = player.Character
	if not tool or not weapon or not state or not character or player:GetAttribute("Station") then
		return
	end
	local spec = Weapons[weapon]
	local head = character:FindFirstChild("Head") :: BasePart?
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local now = os.clock()
	if not head or not humanoid or humanoid.Health <= 0 or Combat.isStunned(character) then
		return
	end
	-- small tolerance for network jitter
	if state.reloading or state.rounds <= 0 or now - state.lastShot < spec.cooldown * 0.85 then
		return
	end
	if (origin - head.Position).Magnitude > 12 or direction.Magnitude < 0.5 then
		return
	end
	state.lastShot = now
	state.rounds -= 1
	sendAmmo(player, weapon, state)

	local aim = direction.Unit
	if spec.spread > 0 then
		aim = (CFrame.lookAt(Vector3.zero, aim) * CFrame.Angles(
			random:NextNumber(-spec.spread, spec.spread),
			random:NextNumber(-spec.spread, spec.spread),
			0
		)).LookVector
	end
	local position, result = Combat.cast(origin, aim, spec.range, { character })
	local model, target = findCharacter(if result then result.Instance else nil)
	Net.sendAll("Shot", player.UserId, weapon, position, model ~= nil)

	if model and target then
		if legalTarget(player, model) then
			if spec.stun > 0 then
				Combat.stun(model, spec.stun)
			else
				local headshot = result ~= nil and result.Instance.Name == "Head"
				Combat.damage(player, model, target, spec.damage * (if headshot then 2 else 1))
			end
		elseif player:GetAttribute("Role") == "Guard" and now - (lastMisfire[player] or 0) > 3 then
			lastMisfire[player] = now
			Duty.bonus(player, -30, 0, "notice.friendlyFire")
			Duty.changeCity({ trust = -3 })
		end
	end
	if state.rounds == 0 then
		reload(player)
	end
end

function Combat.effectAt(position: Vector3)
	local part = Instance.new("Part")
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.Transparency = 1
	part.Size = Vector3.one
	part.Position = position
	local explosion = Instance.new("Explosion")
	explosion.BlastPressure = 0
	explosion.DestroyJointRadiusPercent = 0
	explosion.Position = position
	explosion.Parent = part
	part.Parent = workspace
	Debris:AddItem(part, 4)
end

function Combat.start()
	Net.on("Fire", onFire)
	Net.on("Reload", reload)
	Players.PlayerRemoving:Connect(function(player)
		lastMisfire[player] = nil
	end)
end

return Combat
