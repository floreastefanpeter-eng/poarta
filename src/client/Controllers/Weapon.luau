--!strict
-- Aiming, firing, tracers and the ammunition counter. The server decides what
-- was hit; this only shows it.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Debris = game:GetService("Debris")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)
local Weapons = require(Shared.Config.Weapons)
local Kit = require(script.Parent.Parent.UI.Kit)
local Sounds = require(script.Parent.Parent.Sounds)

local new = Kit.new

local Weapon = {}

local player = Players.LocalPlayer
local gui: ScreenGui
local crosshair: Frame
local ammoLabel: TextLabel
local reloadButton: TextButton

local current: Tool? = nil
local rounds = 0
local reloading = false
local holding = false
local lastShot = 0
local kick = 0

local function spec(): Weapons.WeaponSpec?
	local tool = current
	local name = tool and tool:GetAttribute("Weapon")
	return if typeof(name) == "string" then Weapons[name] else nil
end

-- Where the player aims: screen centre on touch and gamepad, else the mouse.
local function aimRay(): Ray
	local camera = workspace.CurrentCamera :: Camera
	local size = camera.ViewportSize
	local last = UserInputService:GetLastInputType()
	local centred = last == Enum.UserInputType.Touch
		or last == Enum.UserInputType.Gamepad1
		or UserInputService.MouseBehavior == Enum.MouseBehavior.LockCenter
	if centred then
		return camera:ViewportPointToRay(size.X / 2, size.Y / 2)
	end
	local mouse = UserInputService:GetMouseLocation()
	return camera:ViewportPointToRay(mouse.X, mouse.Y)
end

local function fire()
	local weapon = spec()
	local tool = current
	local character = player.Character
	local head = character and character:FindFirstChild("Head") :: BasePart?
	if not weapon or not tool or not character or not head or reloading then
		return
	end
	local now = os.clock()
	if now - lastShot < weapon.cooldown then
		return
	end
	if rounds <= 0 then
		Net.fire("Reload")
		lastShot = now
		return
	end
	lastShot = now
	-- the bullet leaves from the head towards the point under the crosshair
	local ray = aimRay()
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character }
	local hit = workspace:Raycast(ray.Origin, ray.Direction * 600, params)
	local target = if hit then hit.Position else ray.Origin + ray.Direction * 600
	local origin = head.Position
	Net.fire("Fire", origin, (target - origin).Unit)
	kick = math.min(kick + weapon.recoil, 3)
end

local function tracer(from: Vector3, to: Vector3, color: Color3, thickness: number)
	local distance = (to - from).Magnitude
	if distance < 1 then
		return
	end
	local beam = Instance.new("Part")
	beam.Anchored = true
	beam.CanCollide = false
	beam.CanQuery = false
	beam.CanTouch = false
	beam.CastShadow = false
	beam.Material = Enum.Material.Neon
	beam.Color = color
	beam.Transparency = 0.25
	beam.Size = Vector3.new(thickness, thickness, distance)
	beam.CFrame = CFrame.lookAt(from, to) * CFrame.new(0, 0, -distance / 2)
	beam.Parent = workspace
	Kit.tween(beam, 0.12, { Transparency = 1 })
	Debris:AddItem(beam, 0.2)
end

local function onShot(userId: number, weapon: string, hitAt: Vector3, hitPerson: boolean, origin: Vector3?)
	local from = origin
	local shooter = Players:GetPlayerByUserId(userId)
	if shooter and shooter.Character then
		local tool = shooter.Character:FindFirstChildOfClass("Tool")
		local muzzle = tool and (tool:FindFirstChild("Barrel") or tool:FindFirstChild("Muzzle")) :: BasePart?
		if muzzle then
			from = muzzle.Position
			local flash = Instance.new("PointLight")
			flash.Color = if weapon == "Taser" then Color3.fromRGB(120, 180, 255) else Color3.fromRGB(255, 200, 120)
			flash.Range = 12
			flash.Brightness = 4
			flash.Parent = muzzle
			Debris:AddItem(flash, 0.06)
			Sounds.playAt(if weapon == "Taser" then "taser" else "shot", muzzle)
		end
	end
	if not from then
		return
	end
	tracer(
		from,
		hitAt,
		if weapon == "Taser" then Color3.fromRGB(120, 190, 255) else Color3.fromRGB(255, 220, 150),
		if weapon == "Taser" then 0.06 else 0.09
	)
	if not hitPerson then
		local puff = Instance.new("Part")
		puff.Anchored = true
		puff.CanCollide = false
		puff.CanQuery = false
		puff.Shape = Enum.PartType.Ball
		puff.Material = Enum.Material.Slate
		puff.Color = Color3.fromRGB(150, 146, 138)
		puff.Size = Vector3.one * 0.2
		puff.Position = hitAt
		puff.Parent = workspace
		Kit.tween(puff, 0.3, { Size = Vector3.one * 1.1, Transparency = 1 })
		Debris:AddItem(puff, 0.35)
	end
end

local function updateHud()
	local weapon = spec()
	gui.Enabled = weapon ~= nil
	if weapon then
		ammoLabel.Text = if reloading then "· · ·" else `{rounds} / {weapon.magazine}`
		ammoLabel.TextColor3 = if rounds == 0 then Kit.Color.badText else Kit.Color.text
	end
end

local function watch(character: Model)
	character.ChildAdded:Connect(function(child)
		if child:IsA("Tool") and child:GetAttribute("Weapon") then
			current = child
			holding = false
			reloading = false
			rounds = (Weapons[child:GetAttribute("Weapon") :: string] :: Weapons.WeaponSpec).magazine
			updateHud()
			child.Activated:Connect(function()
				holding = true
				fire()
			end)
			child.Deactivated:Connect(function()
				holding = false
			end)
		end
	end)
	character.ChildRemoved:Connect(function(child)
		if child == current then
			current = nil
			holding = false
			updateHud()
		end
	end)
end

function Weapon.start()
	local root: Frame
	gui, root = Kit.screen("Weapon", 6)
	gui.Enabled = false
	crosshair = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(26, 26),
		BackgroundTransparency = 1,
		Parent = root,
	})
	for _, piece in { { 0.5, 0, 2, 8 }, { 0.5, 1, 2, 8 }, { 0, 0.5, 8, 2 }, { 1, 0.5, 8, 2 } } do
		new("Frame", {
			AnchorPoint = Vector2.new(piece[1], piece[2]),
			Position = UDim2.fromScale(piece[1], piece[2]),
			Size = UDim2.fromOffset(piece[3], piece[4]),
			BackgroundColor3 = Color3.new(1, 1, 1),
			Parent = crosshair,
		}, { Kit.stroke(Color3.new(0, 0, 0), 1, 0.5) })
	end
	ammoLabel = Kit.label("", 30, {
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -24, 1, -92),
		Size = UDim2.fromOffset(160, 40),
		FontFace = Kit.Font.title,
		TextXAlignment = Enum.TextXAlignment.Right,
		TextStrokeTransparency = 0.5,
		Parent = root,
	})
	reloadButton = Kit.button("R", {
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -24, 1, -140),
		Size = UDim2.fromOffset(52, 44),
		Parent = root,
	}, { color = Kit.Color.panel }, function()
		Net.fire("Reload")
	end)
	if UserInputService.TouchEnabled then
		-- the jump button sits in that corner
		ammoLabel.Position = UDim2.new(1, -24, 1, -190)
		reloadButton.Position = UDim2.new(1, -24, 1, -238)
	end
	reloadButton.Visible = UserInputService.TouchEnabled

	Net.listen("Shot", onShot)
	Net.listen("Ammo", function(_: string, left: number, _: number, busy: boolean)
		rounds = left
		if busy and not reloading then
			Sounds.play("reload")
		end
		reloading = busy
		updateHud()
	end)
	UserInputService.InputBegan:Connect(function(input, processed)
		if not processed and current and (input.KeyCode == Enum.KeyCode.R or input.KeyCode == Enum.KeyCode.ButtonX) then
			Net.fire("Reload")
		end
	end)

	local character = player.Character
	if character then
		watch(character)
	end
	player.CharacterAdded:Connect(watch)

	RunService.RenderStepped:Connect(function(delta)
		if not gui.Enabled then
			return
		end
		local weapon = spec()
		if holding and weapon and weapon.automatic then
			fire()
		end
		kick = math.max(0, kick - delta * 12)
		local camera = workspace.CurrentCamera
		if camera and kick > 0 then
			camera.CFrame *= CFrame.Angles(math.rad(kick * 0.18), 0, 0)
		end
		local scale = Kit.scale()
		local ray = UserInputService:GetLastInputType()
		if ray == Enum.UserInputType.Touch or ray == Enum.UserInputType.Gamepad1 then
			crosshair.Position = UDim2.fromScale(0.5, 0.5)
		else
			local mouse = UserInputService:GetMouseLocation() - gui.AbsolutePosition
			crosshair.Position = UDim2.fromOffset(mouse.X / scale, mouse.Y / scale)
		end
		crosshair.Size = UDim2.fromOffset(26 + kick * 8, 26 + kick * 8)
	end)
end

return Weapon
