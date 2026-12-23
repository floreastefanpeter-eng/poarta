--!strict
-- Things that go wrong during a shift: runners, raids, storms, blackouts and
-- the inspector from headquarters.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.Config.GameConfig)
local Net = require(Shared.Net)
local Rng = require(Shared.Util.Rng)
local Looks = require(script.Parent.Parent.Logic.Looks)
local Combat = require(script.Parent.Combat)
local Duty = require(script.Parent.Duty)
local MapRefs = require(script.Parent.MapRefs)
local Npcs = require(script.Parent.Npcs)
local State = require(script.Parent.State)

local Events = {}

local rng = Rng.new(os.time() + 1234)
local shiftToken = 0
local hostiles: { [Model]: boolean } = {}
local runners: { [Model]: boolean } = {}

local function active(token: number): boolean
	return token == shiftToken and State.phase == "Shift"
end

local function announce(kind: string, seconds: number)
	Net.sendAll("WorldEvent", kind, seconds)
end

local function runner(token: number)
	local path = MapRefs.points("RunnerPath")
	local model = Npcs.spawn(Looks.appearance(rng), path[1], "Runner")
	model:SetAttribute("Runner", true)
	runners[model] = true
	announce("runner", 0)
	Duty.noticeRole("Guard", "event.runner", "bad")
	local escaped = Npcs.walk(model, path, 17)
	if runners[model] and model.Parent then
		runners[model] = nil
		if escaped and active(token) then
			Duty.incident("robbery", nil, "headline.runner")
		end
		Npcs.remove(model)
	end
end

local function nearestGuard(position: Vector3): (Player?, BasePart?)
	local best, bestRoot, bestDistance = nil, nil, 260
	for _, player in Players:GetPlayers() do
		if player:GetAttribute("Role") == "Guard" then
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
			local humanoid = character and character:FindFirstChildOfClass("Humanoid")
			if root and humanoid and humanoid.Health > 0 then
				local distance = (root.Position - position).Magnitude
				if distance < bestDistance then
					best, bestRoot, bestDistance = player, root, distance
				end
			end
		end
	end
	return best, bestRoot
end

local function raider(token: number, spawnAt: CFrame, goal: CFrame)
	local look = Looks.appearance(rng)
	look.hat = "Beanie"
	look.jacket = 6
	local model = Npcs.spawn(look, spawnAt, "Raider")
	model:SetAttribute("Hostile", true)
	hostiles[model] = true
	local gun = Instance.new("Part")
	gun.Size = Vector3.new(0.25, 0.3, 2.2)
	gun.Color = Color3.fromRGB(30, 30, 32)
	gun.Material = Enum.Material.Metal
	gun.CanCollide = false
	gun.CanQuery = false
	gun.Massless = true
	local hand = model:FindFirstChild("RightHand") :: BasePart?
	if hand then
		gun.CFrame = hand.CFrame * CFrame.new(0, -0.2, -0.8)
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = hand
		weld.Part1 = gun
		weld.Parent = gun
	end
	gun.Parent = model

	Npcs.walk(model, { goal }, 14)
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	local deadline = os.clock() + 90
	while model.Parent and humanoid and humanoid.Health > 0 and active(token) and os.clock() < deadline do
		task.wait(rng:int(9, 16) / 10)
		local root = Npcs.root(model)
		if root and not Combat.isStunned(model) then
			local player, target = nearestGuard(root.Position)
			if player and target then
				root.CFrame =
					CFrame.lookAt(root.Position, Vector3.new(target.Position.X, root.Position.Y, target.Position.Z))
				local origin = root.Position + Vector3.new(0, 1.2, 0)
				local miss = 0.05
				local direction = ((target.Position - origin).Unit + Vector3.new(
					(rng:next() - 0.5) * miss,
					(rng:next() - 0.5) * miss,
					(rng:next() - 0.5) * miss
				)).Unit
				local hitAt, result = Combat.cast(origin, direction, 260, { model })
				Net.sendAll("Shot", 0, "Carbine", hitAt, false, origin)
				local character = player.Character
				if result and character and result.Instance:IsDescendantOf(character) then
					local victim = character:FindFirstChildOfClass("Humanoid")
					if victim and not player:GetAttribute("Station") then
						victim:TakeDamage(9)
					end
				end
			end
		end
	end
	if hostiles[model] then
		hostiles[model] = nil
		Npcs.remove(model)
	end
end

local function raid(token: number)
	announce("raid", 90)
	Duty.noticeRole("Guard", "event.raid", "bad")
	local spawns = MapRefs.points("RaiderSpawn")
	local goals = MapRefs.points("RaiderGoal")
	local count = math.clamp(1 + #Players:GetPlayers() // 2, 2, #spawns)
	for index = 1, count do
		task.spawn(raider, token, spawns[index], goals[(index - 1) % #goals + 1])
	end
	task.delay(92, function()
		if active(token) then
			announce("raidOver", 0)
		end
	end)
end

local function blackout(token: number)
	State.blackout = true
	workspace:SetAttribute("Blackout", true)
	announce("blackout", 40)
	Duty.noticeRole("Guard", "event.blackout", "warn")
	task.wait(40)
	if token == shiftToken then
		State.blackout = false
		workspace:SetAttribute("Blackout", nil)
	end
end

local function storm(token: number)
	workspace:SetAttribute("Weather", "Storm")
	announce("storm", 100)
	task.wait(100)
	if token == shiftToken then
		workspace:SetAttribute("Weather", nil)
	end
end

local function inspection(token: number)
	State.inspection = true
	announce("inspection", 60)
	Duty.noticeRole("Guard", "event.inspection", "warn")
	task.wait(60)
	if token == shiftToken then
		State.inspection = false
	end
end

local CATALOG: { { id: string, from: number, weight: number, run: (number) -> () } } = {
	{ id = "runner", from = 1, weight = 5, run = runner },
	{ id = "storm", from = 1, weight = 2, run = storm },
	{ id = "blackout", from = 2, weight = 3, run = blackout },
	{ id = "inspection", from = 2, weight = 3, run = inspection },
	{ id = "raid", from = 3, weight = 3, run = raid },
}

function Events.trigger(id: string)
	for _, event in CATALOG do
		if event.id == id then
			task.spawn(event.run, shiftToken)
		end
	end
end

local function schedule(token: number)
	task.wait(GameConfig.Events.FirstAfter)
	local last: string? = nil
	while active(token) do
		-- nothing big in the last half minute
		if State.endsAt - workspace:GetServerTimeNow() > 45 then
			local weights: { [string]: number } = {}
			for _, event in CATALOG do
				if State.day >= event.from and event.id ~= last then
					weights[event.id] = event.weight
				end
			end
			last = rng:weighted(weights)
			Events.trigger(last :: string)
		end
		local range = GameConfig.Events.Interval
		task.wait(rng:int(range[1], range[2]))
	end
end

local function cleanUp()
	shiftToken += 1
	State.blackout = false
	State.inspection = false
	workspace:SetAttribute("Blackout", nil)
	workspace:SetAttribute("Weather", nil)
	for model in table.clone(hostiles) do
		hostiles[model] = nil
		Npcs.remove(model)
	end
	for model in table.clone(runners) do
		runners[model] = nil
		Npcs.remove(model)
	end
end

function Events.start()
	State.PhaseChanged:connect(function(phase: string)
		cleanUp()
		if phase == "Shift" then
			schedule(shiftToken)
		end
	end)
	Combat.Cuffed:connect(function(guard: Player, model: Model)
		if runners[model] or hostiles[model] then
			local wasRunner = runners[model]
			runners[model] = nil
			hostiles[model] = nil
			Duty.bonus(
				guard,
				GameConfig.Pay.CatchRunner,
				25,
				if wasRunner then "notice.caught" else "notice.raiderDown"
			)
			Duty.changeCity({ security = 2 })
			Npcs.remove(model)
		end
	end)
	Combat.Downed:connect(function(attacker: Player?, model: Model)
		if runners[model] then
			-- a runner should be caught alive
			runners[model] = nil
			if attacker then
				Duty.bonus(attacker, 0, 5, "notice.runnerShot")
			end
			Duty.changeCity({ trust = -4 })
			task.delay(3, Npcs.remove, model)
		elseif hostiles[model] then
			hostiles[model] = nil
			if attacker then
				Duty.bonus(attacker, GameConfig.Pay.DefeatRaider, 20, "notice.raiderDown")
			end
			task.delay(3, Npcs.remove, model)
		end
	end)
end

return Events
