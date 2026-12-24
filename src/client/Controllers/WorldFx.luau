--!strict
-- Everything in the world that only needs to look right on this screen:
-- barrier arms, driving vehicles, lamps at dusk, weather, screens, camera.

local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Locale = require(Shared.Locale)
local Net = require(Shared.Net)
local Kit = require(script.Parent.Parent.UI.Kit)
local Sounds = require(script.Parent.Parent.Sounds)
local Store = require(script.Parent.Parent.Store)
local Hud = require(script.Parent.Hud)

local WorldFx = {}

local player = Players.LocalPlayer
local map = workspace:WaitForChild("Map")
local stations = map:WaitForChild("Stations")

-- Runs `attach` for tagged instances now and whenever they stream in.
local function each(tag: string, attach: (Instance) -> ())
	for _, item in CollectionService:GetTagged(tag) do
		task.spawn(attach, item)
	end
	CollectionService:GetInstanceAddedSignal(tag):Connect(attach)
end

-- ── Barrier arms ────────────────────────────────────────────────────────────

local function barrierArms()
	each("BarrierArm", function(item)
		local arm = item :: Model
		local id = arm:GetAttribute("Station")
		local station = if typeof(id) == "string" then stations:FindFirstChild(id) else nil
		if not station then
			return -- the exit lane stays closed
		end
		local pivot = arm:WaitForChild("Pivot", 10) :: BasePart?
		if not pivot then
			return
		end
		local closed = pivot.CFrame
		local direction = (arm:GetAttribute("Direction") or 1) :: number
		local value = Instance.new("NumberValue")
		value.Changed:Connect(function(angle)
			if pivot.Parent then
				arm:PivotTo(closed * CFrame.Angles(0, 0, math.rad(angle * direction)))
			end
		end)
		arm.PrimaryPart = pivot
		station:GetAttributeChangedSignal("GateOpen"):Connect(function()
			local open = station:GetAttribute("GateOpen") == true
			TweenService:Create(value, TweenInfo.new(1.1, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), {
				Value = if open then 82 else 0,
			}):Play()
		end)
	end)
end

-- Gates let through whoever has a stamp or a badge.
local function gates()
	local function passable(): boolean
		return player:GetAttribute("Stamped") == true or player:GetAttribute("Role") == "Guard"
	end
	local function apply()
		local open = passable()
		for _, gate in CollectionService:GetTagged("Gate") do
			(gate :: BasePart).CanCollide = not open
		end
	end
	each("Gate", function(gate)
		(gate :: BasePart).CanCollide = not passable()
	end)
	player:GetAttributeChangedSignal("Stamped"):Connect(apply)
	player:GetAttributeChangedSignal("Role"):Connect(apply)
end

-- ── Vehicles ────────────────────────────────────────────────────────────────

type Drive = { model: Model, from: CFrame, to: CFrame, start: number, time: number, ease: string }
local drives: { [Model]: Drive } = {}

local function easing(kind: string, t: number): number
	if kind == "In" then
		return t * t * (1.5 - 0.5 * t)
	elseif kind == "Out" then
		local u = 1 - t
		return 1 - u * u * (1.5 - 0.5 * u)
	elseif kind == "InOut" then
		return t * t * (3 - 2 * t)
	end
	return t
end

local function vehicles()
	each("MovingVehicle", function(item)
		local model = item :: Model
		local function read()
			local start = model:GetAttribute("MoveStart")
			if typeof(start) == "number" then
				drives[model] = {
					model = model,
					from = model:GetAttribute("MoveFrom") :: CFrame,
					to = model:GetAttribute("MoveTo") :: CFrame,
					start = start,
					time = model:GetAttribute("MoveTime") :: number,
					ease = model:GetAttribute("Ease") :: string,
				}
			end
		end
		model:GetAttributeChangedSignal("MoveStart"):Connect(read)
		read()
	end)
	CollectionService:GetInstanceRemovedSignal("MovingVehicle"):Connect(function(item)
		drives[item :: Model] = nil
	end)
	RunService.PreRender:Connect(function()
		local now = workspace:GetServerTimeNow()
		for model, drive in drives do
			local t = math.clamp((now - drive.start) / drive.time, 0, 1)
			if model.PrimaryPart then
				model:PivotTo(drive.from:Lerp(drive.to, easing(drive.ease, t)))
			end
			if t >= 1 then
				drives[model] = nil
			end
		end
	end)
end

-- ── Light ───────────────────────────────────────────────────────────────────

local lampsOn: boolean? = nil

-- What project.json says is the look of the day; the night is darker and bluer.
local DAY = {
	Ambient = Lighting.Ambient,
	OutdoorAmbient = Lighting.OutdoorAmbient,
	Brightness = Lighting.Brightness,
	ExposureCompensation = Lighting.ExposureCompensation,
}
local NIGHT = {
	Ambient = Color3.fromRGB(64, 66, 84),
	OutdoorAmbient = Color3.fromRGB(78, 86, 118),
}

local function isDark(): boolean
	local clock = Lighting.ClockTime
	return clock < 6.9 or clock > 17.8 or workspace:GetAttribute("Weather") == "Storm"
end

local function setLamp(item: Instance, on: boolean)
	local part = item :: BasePart
	for _, light in part:GetChildren() do
		if light:IsA("Light") then
			light.Enabled = on
		end
	end
	if part.Name == "Lens" then
		part.Material = if on then Enum.Material.Neon else Enum.Material.Glass
	end
end

local function setWindow(item: Instance, on: boolean)
	local part = item :: BasePart
	if not part:GetAttribute("Lit") then
		part:SetAttribute("Lit", part.Color)
	end
	part.Material = if on then Enum.Material.Neon else Enum.Material.Glass
	part.Color = if on then part:GetAttribute("Lit") :: Color3 else Color3.fromRGB(58, 66, 70)
	local light = part:FindFirstChildOfClass("SurfaceLight")
	if light then
		light.Enabled = on
	end
end

local function lights()
	local function apply()
		local blackout = workspace:GetAttribute("Blackout") == true
		local on = isDark() and not blackout
		if on ~= lampsOn then
			lampsOn = on
			local mood = if isDark() then NIGHT else DAY
			Kit.tween(Lighting, 4, { Ambient = mood.Ambient, OutdoorAmbient = mood.OutdoorAmbient })
			for _, item in CollectionService:GetTagged("NightLight") do
				if not item:HasTag("LitWindow") then
					setLamp(item, on)
				end
			end
			for _, item in CollectionService:GetTagged("LitWindow") do
				setWindow(item, on)
			end
		end
	end
	each("NightLight", function(item)
		if not item:HasTag("LitWindow") then
			setLamp(item, lampsOn == true)
		end
	end)
	each("LitWindow", function(item)
		setWindow(item, lampsOn == true)
	end)
	Lighting:GetPropertyChangedSignal("ClockTime"):Connect(apply)
	workspace:GetAttributeChangedSignal("Weather"):Connect(apply)
	local graded = Lighting:FindFirstChild("Grade") :: ColorCorrectionEffect?
	local clear = {
		Brightness = if graded then graded.Brightness else 0,
		Contrast = if graded then graded.Contrast else 0,
	}
	workspace:GetAttributeChangedSignal("Blackout"):Connect(function()
		lampsOn = nil
		apply()
		-- inside, the emergency light is all that is left
		local grade = Lighting:FindFirstChild("Grade")
		if grade and grade:IsA("ColorCorrectionEffect") then
			local dark = workspace:GetAttribute("Blackout") == true
			Kit.tween(grade, 0.3, if dark then { Brightness = -0.12, Contrast = 0.2 } else clear)
		end
	end)
	apply()
end

-- ── Weather ─────────────────────────────────────────────────────────────────

local function weather()
	local atmosphere = Lighting:WaitForChild("Atmosphere") :: Atmosphere
	local calm = {
		Density = atmosphere.Density,
		Haze = atmosphere.Haze,
		Color = atmosphere.Color,
		Decay = atmosphere.Decay,
	}
	local holder = Instance.new("Part")
	holder.Name = "Rain"
	holder.Anchored = true
	holder.CanCollide = false
	holder.CanQuery = false
	holder.Transparency = 1
	holder.Size = Vector3.new(70, 1, 70)
	local rain = Instance.new("ParticleEmitter")
	rain.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	rain.Rate = 480
	rain.Lifetime = NumberRange.new(0.7)
	rain.Speed = NumberRange.new(70)
	rain.EmissionDirection = Enum.NormalId.Bottom
	rain.Size = NumberSequence.new(0.16)
	rain.Squash = NumberSequence.new(3)
	rain.Transparency = NumberSequence.new(0.45)
	rain.Color = ColorSequence.new(Color3.fromRGB(190, 204, 220))
	rain.Orientation = Enum.ParticleOrientation.VelocityParallel
	rain.LightInfluence = 1
	rain.Enabled = false
	rain.Parent = holder
	holder.Parent = workspace

	RunService.Heartbeat:Connect(function()
		local camera = workspace.CurrentCamera
		if rain.Enabled and camera then
			holder.CFrame = CFrame.new(camera.CFrame.Position + Vector3.new(0, 26, 0))
		end
	end)
	-- no rain under a roof
	task.spawn(function()
		while true do
			task.wait(0.3)
			local camera = workspace.CurrentCamera
			if camera then
				local storm = workspace:GetAttribute("Weather") == "Storm"
				local covered = storm and workspace:Raycast(camera.CFrame.Position, Vector3.new(0, 60, 0)) ~= nil
				rain.Enabled = storm and not covered
			end
		end
	end)
	workspace:GetAttributeChangedSignal("Weather"):Connect(function()
		local storm = workspace:GetAttribute("Weather") == "Storm"
		TweenService:Create(
			atmosphere,
			TweenInfo.new(6),
			if storm
				then {
					Density = 0.48,
					Haze = 3,
					Color = Color3.fromRGB(128, 136, 148),
					Decay = Color3.fromRGB(70, 76, 88),
				}
				else calm
		):Play()
		TweenService:Create(Lighting, TweenInfo.new(6), { Brightness = if storm then 1 else DAY.Brightness }):Play()
		while workspace:GetAttribute("Weather") == "Storm" do
			task.wait(math.random(9, 20))
			if workspace:GetAttribute("Weather") == "Storm" then
				Lighting.ExposureCompensation = 1.1
				task.wait(0.07)
				Lighting.ExposureCompensation = DAY.ExposureCompensation
				task.wait(0.09)
				Lighting.ExposureCompensation = 0.7
				task.wait(0.05)
				Lighting.ExposureCompensation = DAY.ExposureCompensation
			end
		end
	end)
end

-- ── Screens and lamps on the booths ─────────────────────────────────────────

local function screens()
	local function drawNews()
		local city = Store.city
		local headline = city and city.headlines[1]
		local text = if headline then Locale.t(headline.key, headline.params) else Locale.t("headline.none")
		for _, screen in CollectionService:GetTagged("NewsScreen") do
			local label = screen:FindFirstChild("Text", true)
			if label and label:IsA("TextLabel") then
				label.Text = text
			end
		end
	end
	Store.on({ "city" }, drawNews)
	each("NewsScreen", drawNews)

	each("StatusLamp", function(item)
		local id = item:GetAttribute("Station")
		local station = if typeof(id) == "string" then stations:FindFirstChild(id) else nil
		if station then
			local function apply()
				(item :: BasePart).Color = if station:GetAttribute("Open")
					then Color3.fromRGB(60, 210, 110)
					else Color3.fromRGB(200, 40, 34)
			end
			station:GetAttributeChangedSignal("Open"):Connect(apply)
			apply()
		end
	end)

	Store.on({ "case" }, function()
		local view = Store.case
		local text = if view and view.vehicle then Locale.value("kg", view.vehicle.measuredWeight) else "----- kg"
		for _, display in CollectionService:GetTagged("WeightDisplay") do
			local label = display:FindFirstChild("Text", true)
			if label and label:IsA("TextLabel") then
				label.Text = text
			end
		end
	end)
end

-- ── Camera at the booth ─────────────────────────────────────────────────────

local BOOTH_FOV = 62
local HEAD = 4.6 -- studs above the window marker
local HEAD_ON_SCREEN = 0.24 -- share of the screen above the traveler's head

-- The desk covers the lower half of the screen, so the camera looks down far
-- enough to put the traveler's face in the free part above it.
local function aim(from: CFrame, head: Vector3): CFrame
	local offset = head - from.Position
	local elevation = math.atan2(offset.Y, Vector3.new(offset.X, 0, offset.Z).Magnitude)
	local above = math.atan((0.5 - HEAD_ON_SCREEN) * 2 * math.tan(math.rad(BOOTH_FOV / 2)))
	local flat = Vector3.new(from.LookVector.X, 0, from.LookVector.Z)
	return CFrame.lookAt(from.Position, from.Position + flat) * CFrame.Angles(elevation - above, 0, 0)
end

local function boothCamera()
	local function apply()
		local camera = workspace.CurrentCamera
		if not camera then
			return
		end
		local id = Store.station()
		local station = if id then stations:FindFirstChild(id) else nil
		local mark = if station then station:WaitForChild("Camera", 5) :: BasePart? else nil
		local character = player.Character
		if mark and station then
			local window = station:FindFirstChild("Window") :: BasePart?
			local view = if window then aim(mark.CFrame, window.Position + Vector3.new(0, HEAD, 0)) else mark.CFrame
			camera.CameraType = Enum.CameraType.Scriptable
			Kit.tween(camera, 0.5, { CFrame = view, FieldOfView = BOOTH_FOV }, Enum.EasingStyle.Sine)
		else
			camera.CameraType = Enum.CameraType.Custom
			camera.FieldOfView = 70
			local humanoid = character and character:FindFirstChildOfClass("Humanoid")
			if humanoid then
				camera.CameraSubject = humanoid
			end
		end
		-- your own head would block the view
		if character then
			for _, part in character:GetDescendants() do
				if part:IsA("BasePart") then
					part.LocalTransparencyModifier = if mark then 1 else 0
				end
			end
		end
	end
	Store.on({ "station" }, apply)
	player.CharacterAdded:Connect(function()
		task.wait(0.2)
		apply()
	end)
end

-- ── What travelers say when they hear the verdict ───────────────────────────

local REACTIONS = 5

-- Picked at random on purpose: the words never tell whether you were right.
local function react(model: Model, verdict: string)
	local anchor = model:FindFirstChild("Head", true) or model.PrimaryPart
	if not anchor or not anchor:IsA("BasePart") then
		return
	end
	local key = `reaction.{verdict}.{math.random(REACTIONS)}`
	local bubble: BillboardGui = Kit.new("BillboardGui", {
		Name = "Reaction",
		Adornee = anchor,
		Size = UDim2.fromOffset(240, 60),
		StudsOffsetWorldSpace = Vector3.new(0, 2.4, 0),
		MaxDistance = 60,
		AlwaysOnTop = true,
		Parent = player:WaitForChild("PlayerGui"),
	})
	Kit.new("Frame", {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.fromScale(0.5, 1),
		AutomaticSize = Enum.AutomaticSize.XY,
		BackgroundColor3 = Kit.Color.paper,
		Parent = bubble,
	}, {
		Kit.corner(10),
		Kit.pad(12, 7),
		Kit.new("TextLabel", {
			AutomaticSize = Enum.AutomaticSize.XY,
			BackgroundTransparency = 1,
			Text = Locale.t(key),
			TextSize = 18,
			FontFace = Kit.Font.body,
			TextColor3 = Kit.Color.paperInk,
		}),
	})
	Debris:AddItem(bubble, 3)
end

-- ── Alarms and incidents ────────────────────────────────────────────────────

local function shake(strength: number, seconds: number)
	local started = os.clock()
	local connection: RBXScriptConnection
	connection = RunService.RenderStepped:Connect(function()
		local left = 1 - (os.clock() - started) / seconds
		local camera = workspace.CurrentCamera
		if left <= 0 or not camera then
			connection:Disconnect()
			return
		end
		local s = strength * left
		camera.CFrame *= CFrame.Angles(math.rad((math.random() - 0.5) * s), math.rad((math.random() - 0.5) * s), 0)
	end)
end

local function events()
	Net.listen("WorldEvent", function(kind: string, detail: any, headline: string?)
		local bad = Kit.Color.badText
		if kind == "incident" then
			Hud.banner(Locale.t(headline or "headline." .. tostring(detail)), bad)
			Sounds.play("alarm")
			if detail == "explosion" then
				-- somewhere over the market square
				local flash = Instance.new("Explosion")
				flash.BlastPressure = 0
				flash.DestroyJointRadiusPercent = 0
				flash.BlastRadius = 30
				flash.Position = Vector3.new(-40, 24, -150)
				flash.Parent = workspace
				shake(3, 1.4)
			end
		elseif kind == "raid" or kind == "runner" then
			Sounds.play("alarm")
			if player:GetAttribute("Role") == "Guard" then
				Hud.banner(Locale.t("event." .. kind), bad)
			end
		elseif kind == "blackout" then
			Sounds.play("bad")
		end
	end)
	Net.listen("Stamp", function(id: string, verdict: string, model: Model?)
		if model then
			react(model, verdict)
		end
		local station = stations:FindFirstChild(id)
		local window = station and station:FindFirstChild("Window")
		if window and Store.station() ~= id then
			Sounds.playAt("stamp", window)
		end
		if verdict == "Arrest" and Store.station() == id then
			shake(0.8, 0.25)
		end
	end)
	-- the red lights on the towers and the camp fire
	local clock = 0
	RunService.Heartbeat:Connect(function(delta)
		clock += delta
		local on = clock % 2 < 1
		for _, beacon in CollectionService:GetTagged("Beacon") do
			(beacon :: BasePart).Transparency = if on then 0 else 0.7
		end
		for _, fire in CollectionService:GetTagged("Campfire") do
			local light = fire:FindFirstChildOfClass("PointLight")
			if light then
				light.Brightness = 2.2 + math.noise(clock * 6) * 1.2
			end
		end
	end)
	each("Campfire", function(item)
		local flames = Instance.new("Fire")
		flames.Heat = 6
		flames.Size = 4
		flames.Parent = item
	end)
end

function WorldFx.start()
	barrierArms()
	gates()
	vehicles()
	lights()
	weather()
	screens()
	boothCamera()
	events()
end

return WorldFx
