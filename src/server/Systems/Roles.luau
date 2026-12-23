--!strict
-- Who is a guard and who is a traveler. Nobody chooses: before every shift the
-- guards are drawn. Every shift as a traveler and every delivery raises your
-- chance, a shift at the gate lowers it again.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Teams = game:GetService("Teams")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.Config.GameConfig)
local Net = require(Shared.Net)
local Rng = require(Shared.Util.Rng)
local Types = require(Shared.Types)
local Lottery = require(script.Parent.Parent.Logic.Lottery)
local Combat = require(script.Parent.Combat)
local Duty = require(script.Parent.Duty)
local PlayerData = require(script.Parent.PlayerData)
local Spawner = require(script.Parent.Spawner)
local State = require(script.Parent.State)
local Stations = require(script.Parent.Stations)
local TipLine = require(script.Parent.TipLine)
local Travelers = require(script.Parent.Travelers)

local Roles = {}

local SETTINGS = GameConfig.Roles
local rng = Rng.new(os.time() + 4242)

function Roles.slots(playerCount: number): number
	return math.clamp(math.ceil(playerCount / SETTINGS.PlayersPerGuard), 1, SETTINGS.MaxGuards)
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

-- ── Chances ─────────────────────────────────────────────────────────────────

-- What the player will bring to the next draw, this shift included.
local function weightOf(player: Player): number
	local profile = PlayerData.get(player)
	local weight = if profile then profile.guardWeight else SETTINGS.StartWeight
	if State.phase == "Shift" and roleOf(player) == "Traveler" and Travelers.tookPart(player) then
		weight += SETTINGS.ShiftWeight
	end
	return math.clamp(weight, SETTINGS.GuardWeight, SETTINGS.MaxWeight)
end

local function addWeight(player: Player, amount: number)
	PlayerData.update(player, function(profile)
		profile.guardWeight = math.min(SETTINGS.MaxWeight, profile.guardWeight + amount)
	end)
end

-- Everybody who will take part in the next draw, with their real chances.
local function candidates(): ({ Player }, { number })
	local list = {}
	for _, player in Players:GetPlayers() do
		if roleOf(player) and PlayerData.get(player) then
			table.insert(list, player)
		end
	end
	local weights = {}
	for _, player in list do
		table.insert(weights, weightOf(player))
	end
	return list, Lottery.chances(weights, Roles.slots(#list))
end

local function sendOdds(picks: { Player }?)
	local list, chances = candidates()
	local rows = {}
	for index, player in list do
		table.insert(rows, {
			id = player.UserId,
			name = player.DisplayName,
			chance = math.floor(chances[index] * 100 + 0.5),
			picked = picks ~= nil and table.find(picks, player) ~= nil,
		})
	end
	Net.sendAll("Odds", { rows = rows, drawn = picks ~= nil })
end
Roles.sendOdds = sendOdds

-- ── Teams ───────────────────────────────────────────────────────────────────

local function spawnFor(player: Player)
	if roleOf(player) == "Guard" then
		Travelers.stop(player)
		TipLine.send(player)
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

-- Draws the guards of the next shift and shows everybody the result. The
-- teams only change with `assign`, when the drum on the screens has stopped.
function Roles.draw(): { Player }
	local list, chances = candidates()
	local picks = {}
	for _, index in Lottery.draw(chances, Roles.slots(#list), rng) do
		table.insert(picks, list[index])
	end
	sendOdds(picks)
	return picks
end

function Roles.assign(picks: { Player })
	for _, player in Players:GetPlayers() do
		if PlayerData.get(player) and roleOf(player) then
			local guard = table.find(picks, player) ~= nil
			assign(player, if guard then "Guard" else "Traveler")
			if guard then
				-- paid at once: leaving early does not keep the good chance
				PlayerData.update(player, function(profile)
					profile.guardWeight = SETTINGS.GuardWeight
				end)
			end
		end
	end
	Roles.ensureGuard()
	State.RolesAssigned:fire()
end

-- The gate may never stand empty. Whoever has the best chance steps in, and
-- keeps that chance: helping out is not a shift.
function Roles.ensureGuard()
	if #Roles.guards() > 0 then
		return
	end
	local list, chances = candidates()
	local best, bestChance = nil :: Player?, -1
	for index, player in list do
		if chances[index] > bestChance then
			best, bestChance = player, chances[index]
		end
	end
	if best then
		Duty.notice(best, "notice.promotedToGuard", "good")
		assign(best, "Guard")
	end
end

-- After the shift: a traveler who really tried comes closer to the gate.
function Roles.settle()
	for _, player in Players:GetPlayers() do
		if roleOf(player) == "Traveler" and Travelers.tookPart(player) then
			addWeight(player, SETTINGS.ShiftWeight)
		end
	end
	Travelers.forgetParts()
	sendOdds()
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

-- Called once the profile is loaded. Newcomers wait for the next draw, unless
-- nobody is at the gate.
function Roles.join(player: Player)
	assign(player, if #Roles.guards() == 0 then "Guard" else "Traveler")
	sendOdds()
end

function Roles.init()
	Players.CharacterAutoLoads = false
end

function Roles.start()
	Players.PlayerAdded:Connect(onJoin)
	for _, player in Players:GetPlayers() do
		onJoin(player)
	end
	Travelers.TookPart:connect(function()
		sendOdds()
	end)
	Travelers.Delivered:connect(function(player: Player)
		addWeight(player, SETTINGS.DeliveryWeight)
		sendOdds()
	end)
	Players.PlayerRemoving:Connect(function()
		task.defer(function()
			if State.phase == "Shift" then
				Roles.ensureGuard()
			end
			sendOdds()
		end)
	end)
end

return Roles
