--!strict
-- Who is a guard and who is a traveler. Players state a wish; the server keeps
-- the numbers fair and rotates.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Teams = game:GetService("Teams")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.Config.GameConfig)
local Net = require(Shared.Net)
local Types = require(Shared.Types)
local Combat = require(script.Parent.Combat)
local Duty = require(script.Parent.Duty)
local Spawner = require(script.Parent.Spawner)
local State = require(script.Parent.State)
local Stations = require(script.Parent.Stations)
local Travelers = require(script.Parent.Travelers)

local Roles = {}

local wishes: { [Player]: Types.RoleName } = {}
local guardShifts: { [Player]: number } = {} -- in a row
local lastSwitch: { [Player]: number } = {}

function Roles.slots(playerCount: number): number
	return math.clamp(math.ceil(playerCount / GameConfig.Roles.PlayersPerGuard), 1, GameConfig.Roles.MaxGuards)
end

local function roleOf(player: Player): Types.RoleName?
	return player:GetAttribute("Role") :: any
end

function Roles.guards(): { Player }
	local list = {}
	for _, player in Players:GetPlayers() do
		if roleOf(player) == "Guard" then
			table.insert(list, player)
		end
	end
	return list
end

local function spawnFor(player: Player)
	if roleOf(player) == "Guard" then
		Travelers.stop(player)
		Spawner.guard(player)
		Combat.give(player, Combat.guardLoadout(player))
	else
		Travelers.begin(player)
	end
end

local function assign(player: Player, role: Types.RoleName)
	Stations.leave(player)
	player:SetAttribute("Role", role)
	player.Team = Teams:FindFirstChild(if role == "Guard" then "Guards" else "Travelers") :: Team?
	task.spawn(spawnFor, player)
end

-- New teams before every shift. Wishes first, then whoever waited longest.
function Roles.assignAll()
	local players = Players:GetPlayers()
	local slots = Roles.slots(#players)
	local function priority(player: Player): number
		local wish = wishes[player]
		local score = if wish == "Guard" then 0 elseif wish == nil then 10 else 20
		-- two shifts in a row at the gate: let somebody else try
		return score + (guardShifts[player] or 0) * 6 + player.UserId % 97 / 100
	end
	table.sort(players, function(a, b)
		return priority(a) < priority(b)
	end)
	for index, player in players do
		if index <= slots then
			guardShifts[player] = (guardShifts[player] or 0) + 1
			assign(player, "Guard")
		else
			guardShifts[player] = 0
			assign(player, "Traveler")
		end
	end
end

local function onWish(player: Player, role: string)
	if role ~= "Guard" and role ~= "Traveler" then
		return
	end
	wishes[player] = role
	player:SetAttribute("Wish", role)
	if State.phase ~= "Shift" or roleOf(player) == role then
		return
	end
	-- switching in the middle of a shift, if the numbers allow it
	if os.clock() - (lastSwitch[player] or -100) < 30 then
		Duty.notice(player, "notice.switchCooldown", "warn")
		return
	end
	local guards = #Roles.guards()
	if role == "Guard" and guards >= Roles.slots(#Players:GetPlayers()) then
		Duty.notice(player, "notice.guardsFull", "warn")
		return
	end
	if role == "Traveler" and guards <= 1 then
		Duty.notice(player, "notice.lastGuard", "warn")
		return
	end
	lastSwitch[player] = os.clock()
	assign(player, role)
end

local function onJoin(player: Player)
	player.CharacterAdded:Connect(function(character)
		local humanoid = character:WaitForChild("Humanoid", 10) :: Humanoid?
		if humanoid then
			humanoid.Died:Connect(function()
				Stations.leave(player)
				task.wait(4)
				if player.Parent == Players and player.Character == character then
					spawnFor(player)
				end
			end)
		end
	end)
end

-- Called once the profile is loaded.
function Roles.join(player: Player)
	local guards = #Roles.guards()
	if guards < Roles.slots(#Players:GetPlayers()) then
		assign(player, "Guard")
	else
		assign(player, "Traveler")
	end
end

function Roles.init()
	Players.CharacterAutoLoads = false
end

function Roles.start()
	Net.on("SetRole", onWish)
	Players.PlayerAdded:Connect(onJoin)
	for _, player in Players:GetPlayers() do
		onJoin(player)
	end
	Players.PlayerRemoving:Connect(function(player)
		wishes[player] = nil
		guardShifts[player] = nil
		lastSwitch[player] = nil
		task.defer(function()
			-- the gate may never stand empty
			local remaining = Players:GetPlayers()
			if State.phase == "Shift" and #remaining > 0 and #Roles.guards() == 0 then
				Duty.notice(remaining[1], "notice.promotedToGuard", "good")
				assign(remaining[1], "Guard")
			end
		end)
	end)
end

return Roles
