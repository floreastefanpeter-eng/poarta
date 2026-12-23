--!strict
-- The phone in the guard room. Somebody always talks: the more a traveler
-- carries, the likelier. Some callers only want to annoy a neighbour. A tip
-- is a good reason for a body search. Only guards ever receive one.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.Config.GameConfig)
local Net = require(Shared.Net)
local Rng = require(Shared.Util.Rng)
local Types = require(Shared.Types)
local Tips = require(script.Parent.Parent.Logic.Tips)
local State = require(script.Parent.State)

type Tip = { id: number, station: string, clues: { string }, untilTime: number }

local TipLine = {}

local SETTINGS = GameConfig.Tips
local rng = Rng.new(os.time() + 911)
local tips: { Tip } = {}
local nextId = 0

local function prune()
	local now = workspace:GetServerTimeNow()
	for index = #tips, 1, -1 do
		if tips[index].untilTime <= now then
			table.remove(tips, index)
		end
	end
end

function TipLine.send(player: Player)
	prune()
	Net.send(player, "Tips", tips)
end

local function sendAll()
	prune()
	for _, player in Players:GetPlayers() do
		if player:GetAttribute("Role") == "Guard" then
			TipLine.send(player)
		end
	end
end

local function call(look: Types.Appearance, station: string)
	nextId += 1
	local clues = Tips.describe(rng, look)
	table.insert(tips, {
		id = nextId,
		station = station,
		clues = clues,
		untilTime = workspace:GetServerTimeNow() + SETTINGS.Lifetime,
	})
	if #tips > SETTINGS.MaxOpen then
		table.remove(tips, 1)
	end
	sendAll()
	for _, player in Players:GetPlayers() do
		if player:GetAttribute("Role") == "Guard" and player:GetAttribute("Station") ~= station then
			Net.send(player, "Notice", "notice.tip", "warn", {
				place = { format = "ui", value = station },
				a = { format = "clue", value = clues[1] },
				b = { format = "clue", value = clues[2] },
			})
		end
	end
end

-- Somebody got in line. `chance` in percent; the call comes a moment later.
function TipLine.consider(look: Types.Appearance, station: string, chance: number)
	if not rng:chance(chance / 100) then
		return
	end
	local day = State.day
	task.delay(SETTINGS.Delay[1] + rng:next() * (SETTINGS.Delay[2] - SETTINGS.Delay[1]), function()
		if State.phase == "Shift" and State.day == day then
			call(look, station)
		end
	end)
end

function TipLine.considerNpc(case: Types.Case, station: string)
	if case.kind == "Pedestrian" then
		TipLine.consider(case.appearance, station, if case.contraband then SETTINGS.Smuggler else SETTINGS.Innocent)
	end
end

-- Does an open tip fit this person?
function TipLine.fits(look: Types.Appearance): boolean
	prune()
	for _, tip in tips do
		if Tips.matches(tip.clues, look) then
			return true
		end
	end
	return false
end

function TipLine.start()
	State.PhaseChanged:connect(function()
		tips = {}
		sendAll()
	end)
end

return TipLine
