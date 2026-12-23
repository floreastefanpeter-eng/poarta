--!strict
-- What every system needs to know about the running shift. Written by Shift,
-- read by everyone.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Signal = require(Shared.Util.Signal)
local Types = require(Shared.Types)
local City = require(script.Parent.Parent.Logic.City)
local Rules = require(script.Parent.Parent.Logic.Rules)

local State = {
	phase = "Intermission" :: Types.PhaseName,
	endsAt = 0, -- workspace:GetServerTimeNow() of the phase end
	day = 1,
	ctx = Rules.context(1, 1),
	city = City.new(),
	inspection = false, -- headquarters is watching: pay and fines count double
	blackout = false,
	PhaseChanged = Signal.new(), -- (phase)
	RolesAssigned = Signal.new(), -- () after the draw of every shift
}

return State
