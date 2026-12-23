--!strict
-- A face in a ViewportFrame, for passport photos and wanted posters.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Appearance = require(Shared.Appearance)
local Types = require(Shared.Types)
local Kit = require(script.Parent.Kit)

local Portrait = {}

export type Options = { photo: boolean?, background: Color3?, angle: number? }

function Portrait.new(look: Types.Appearance, props: { [string]: any }, options: Options?): ViewportFrame
	local opts: Options = options or {}
	local merged: { [string]: any } = {
		BackgroundColor3 = opts.background or Color3.fromRGB(176, 186, 190),
		Ambient = if opts.photo then Color3.fromRGB(196, 196, 196) else Color3.fromRGB(150, 156, 168),
		LightColor = Color3.fromRGB(255, 246, 232),
		LightDirection = Vector3.new(-0.4, -0.7, 1),
	}
	for key, value in props do
		merged[key] = value
	end
	local frame: ViewportFrame = Kit.new("ViewportFrame", merged)
	Appearance.bust(look).Parent = frame
	local camera = Instance.new("Camera")
	camera.FieldOfView = 26
	local angle = math.rad(opts.angle or (if opts.photo then 0 else 16))
	local from = Vector3.new(math.sin(angle) * 6.4, 0.1, -math.cos(angle) * 6.4)
	camera.CFrame = CFrame.lookAt(from, Vector3.new(0, -0.18, 0))
	camera.Parent = frame
	frame.CurrentCamera = camera
	return frame
end

return Portrait
