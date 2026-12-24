--!strict
-- Five short hints on a yellow note that lies on the desk next to the papers
-- during the first inspection. It never covers or blocks anything.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Locale = require(Shared.Locale)
local Net = require(Shared.Net)
local Signal = require(Shared.Util.Signal)
local Kit = require(script.Parent.Parent.UI.Kit)
local Store = require(script.Parent.Parent.Store)

local new = Kit.new

local Tutorial = {}
Tutorial.Changed = Signal.new()

local STEPS = 5
local step = 1
local finished = false

-- 0 when there is nothing to show; otherwise the current step.
function Tutorial.step(): number
	local profile = Store.profile
	if finished or not profile or profile.tutorialDone or Store.station() == nil then
		return 0
	end
	return step
end

local function finish()
	finished = true
	Net.fire("SetSetting", "tutorial", "done")
	Tutorial.Changed:fire()
end

function Tutorial.note(size: Vector2): Frame
	local ink = Kit.Color.ink
	local note: Frame = new("Frame", {
		Name = "Note",
		Size = UDim2.fromOffset(size.X, size.Y),
		BackgroundColor3 = Color3.fromRGB(250, 214, 96),
		Rotation = 1.2,
	}, { Kit.corner(10) })
	Kit.label(`{step} / {STEPS}`, 15, {
		Position = UDim2.fromOffset(14, 10),
		Size = UDim2.new(1, -28, 0, 18),
		TextColor3 = ink,
		Parent = note,
	})
	Kit.label(Locale.t("tutorial." .. step), 18, {
		Position = UDim2.fromOffset(14, 32),
		Size = UDim2.new(1, -28, 1, -128),
		TextWrapped = true,
		TextYAlignment = Enum.TextYAlignment.Top,
		TextColor3 = ink,
		FontFace = Kit.Font.bold,
		Parent = note,
	})
	Kit.button(Locale.t("tutorial.next"), {
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 14, 1, -48),
		Size = UDim2.new(1, -28, 0, 40),
		Parent = note,
	}, { color = ink, size = 17 }, function()
		if step >= STEPS then
			finish()
		else
			step += 1
			Tutorial.Changed:fire()
		end
	end)
	Kit.button(Locale.t("tutorial.skip"), {
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 14, 1, -10),
		Size = UDim2.new(1, -28, 0, 32),
		Parent = note,
	}, { color = Color3.fromRGB(250, 214, 96), textColor = ink, size = 15 }, finish)
	return note
end

return Tutorial
