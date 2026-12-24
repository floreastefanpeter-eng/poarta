--!strict
-- The look of the interface: colors, type, and the few building blocks every
-- screen is made of.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local Kit = {}

-- One rule for the whole interface: what you READ is on paper, what you PRESS
-- is blue or colored. White words over the world sit in a dark pill (chip).
Kit.Color = {
	ink = Color3.fromRGB(20, 32, 52), -- the navy of the gate's signs, darker
	panel = Color3.fromRGB(42, 66, 102), -- quiet buttons
	raised = Color3.fromRGB(54, 82, 122),
	line = Color3.fromRGB(74, 98, 132),
	text = Color3.fromRGB(240, 243, 245),
	muted = Color3.fromRGB(178, 189, 199),
	amber = Color3.fromRGB(255, 190, 66), -- the color of the barrier
	good = Color3.fromRGB(28, 132, 88),
	goodText = Color3.fromRGB(132, 230, 172),
	warn = Color3.fromRGB(184, 102, 10),
	warnText = Color3.fromRGB(255, 212, 118),
	bad = Color3.fromRGB(206, 58, 50),
	badText = Color3.fromRGB(255, 158, 146),
	uv = Color3.fromRGB(104, 70, 220),
	paper = Color3.fromRGB(255, 251, 242), -- warm white, like the hall
	paperLine = Color3.fromRGB(226, 217, 200),
	paperInk = Color3.fromRGB(32, 42, 62),
	paperMuted = Color3.fromRGB(98, 104, 120),
}

Kit.Font = {
	title = Font.fromEnum(Enum.Font.Oswald),
	body = Font.fromEnum(Enum.Font.BuilderSans),
	bold = Font.fromEnum(Enum.Font.BuilderSansBold),
	typed = Font.fromEnum(Enum.Font.SpecialElite),
	mono = Font.fromEnum(Enum.Font.RobotoMono),
	serif = Font.fromEnum(Enum.Font.Merriweather),
}

type Props = { [string]: any }

-- new("Frame", { … }, { children }). Defaults remove Roblox's borders.
function Kit.new(class: string, props: Props, children: { Instance }?): any
	local object: any = Instance.new(class :: any)
	if object:IsA("GuiObject") then
		object.BorderSizePixel = 0
		if object:IsA("TextLabel") or object:IsA("TextButton") then
			object.FontFace = Kit.Font.body
			object.TextColor3 = Kit.Color.text
			object.TextSize = 18
			object.Text = ""
		end
		if object:IsA("TextLabel") or object:IsA("ImageLabel") then
			object.BackgroundTransparency = 1
		end
		if object:IsA("GuiButton") then
			object.AutoButtonColor = false
		end
	end
	for key, value in props do
		if key ~= "Parent" then
			object[key] = value
		end
	end
	if children then
		for _, child in children do
			child.Parent = object
		end
	end
	if props.Parent then
		object.Parent = props.Parent
	end
	return object
end
local new = Kit.new

function Kit.corner(radius: number): UICorner
	return new("UICorner", { CornerRadius = UDim.new(0, radius) })
end

-- White words need a dark ground now that the world is bright: a small pill,
-- as wide as its text.
function Kit.chip(label: TextLabel, x: number?): TextLabel
	label.BackgroundColor3 = Kit.Color.ink
	label.BackgroundTransparency = 0.14
	label.AutomaticSize = Enum.AutomaticSize.X
	label.Size = UDim2.fromOffset(0, label.Size.Y.Offset)
	Kit.corner(14).Parent = label
	Kit.pad(x or 14, 0).Parent = label
	return label
end

function Kit.stroke(color: Color3, thickness: number?, transparency: number?): UIStroke
	return new("UIStroke", {
		Color = color,
		Thickness = thickness or 1,
		Transparency = transparency or 0,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	})
end

function Kit.pad(x: number, y: number?): UIPadding
	local vertical = UDim.new(0, y or x)
	local horizontal = UDim.new(0, x)
	return new("UIPadding", {
		PaddingLeft = horizontal,
		PaddingRight = horizontal,
		PaddingTop = vertical,
		PaddingBottom = vertical,
	})
end

function Kit.list(gap: number, horizontal: boolean?, alignX: string?, alignY: string?): UIListLayout
	return new("UIListLayout", {
		Padding = UDim.new(0, gap),
		SortOrder = Enum.SortOrder.LayoutOrder,
		FillDirection = if horizontal then Enum.FillDirection.Horizontal else Enum.FillDirection.Vertical,
		HorizontalAlignment = (Enum.HorizontalAlignment :: any)[alignX or "Left"],
		VerticalAlignment = (Enum.VerticalAlignment :: any)[alignY or "Top"],
	})
end

function Kit.label(text: string, size: number, props: Props?): TextLabel
	local merged: Props = {
		Text = text,
		TextSize = size,
		TextXAlignment = Enum.TextXAlignment.Left,
		Size = UDim2.new(1, 0, 0, math.ceil(size * 1.3)),
	}
	for key, value in props or {} :: Props do
		merged[key] = value
	end
	return new("TextLabel", merged)
end

-- Text that wraps and makes its own height.
function Kit.paragraph(text: string, size: number, props: Props?): TextLabel
	local merged: Props = {
		TextWrapped = true,
		AutomaticSize = Enum.AutomaticSize.Y,
		Size = UDim2.new(1, 0, 0, 0),
		TextYAlignment = Enum.TextYAlignment.Top,
	}
	for key, value in props or {} :: Props do
		merged[key] = value
	end
	return Kit.label(text, size, merged)
end

function Kit.tween(object: Instance, time: number, goal: Props, style: Enum.EasingStyle?): Tween
	local info = TweenInfo.new(time, style or Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	local tween = TweenService:Create(object, info, goal)
	tween:Play()
	return tween
end

-- A panel that arrives with a little bounce.
function Kit.pop(object: GuiObject, from: number?)
	local scale = object:FindFirstChildOfClass("UIScale") or new("UIScale", { Parent = object })
	scale.Scale = from or 0.86
	Kit.tween(scale, 0.28, { Scale = 1 }, Enum.EasingStyle.Back)
end

local PARTY = {
	Color3.fromRGB(255, 190, 66),
	Color3.fromRGB(78, 172, 164),
	Color3.fromRGB(240, 132, 104),
	Color3.fromRGB(255, 251, 242),
}

-- Paper snippets from the top of the screen. Only for the really good moments.
function Kit.confetti(parent: Instance)
	for index = 1, 36 do
		local x = math.random()
		local bit = new("Frame", {
			Name = "Confetti",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(x, -0.06),
			Size = UDim2.fromOffset(math.random(7, 13), math.random(10, 18)),
			Rotation = math.random(0, 180),
			BackgroundColor3 = PARTY[index % #PARTY + 1],
			ZIndex = 20,
			Parent = parent,
		}, { Kit.corner(2) })
		local time = 1.4 + math.random() * 1.2
		local fall = Kit.tween(bit, time, {
			Position = UDim2.fromScale(x + (math.random() - 0.5) * 0.24, 1.08),
			Rotation = math.random(-540, 540),
		}, Enum.EasingStyle.Sine)
		fall.Completed:Connect(function()
			bit:Destroy()
		end)
	end
end

export type ButtonStyle = { color: Color3?, textColor: Color3?, size: number?, font: Font?, radius: number? }

-- Every button: hover on a mouse, press on touch, focus for a gamepad.
function Kit.button(text: string, props: Props, style: ButtonStyle?, onClick: (() -> ())?): TextButton
	local look: ButtonStyle = style or {}
	local base = look.color or Kit.Color.raised
	local merged: Props = {
		Text = text,
		TextSize = look.size or 18,
		TextColor3 = look.textColor or Kit.Color.text,
		FontFace = look.font or Kit.Font.bold,
		BackgroundColor3 = base,
		Selectable = true,
	}
	for key, value in props do
		merged[key] = value
	end
	local button: TextButton = new("TextButton", merged, { Kit.corner(look.radius or 11) })
	-- a darker lip along the bottom: it looks like something you can push
	local height = button.Size.Y.Offset
	if base ~= Kit.Color.paper and base ~= Kit.Color.paperLine and height >= 36 then
		local lip = 1 - 4 / height
		local shadow = Color3.fromRGB(196, 196, 204)
		new("UIGradient", {
			Name = "Lip",
			Rotation = 90,
			Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1)),
				ColorSequenceKeypoint.new(lip, Color3.new(1, 1, 1)),
				ColorSequenceKeypoint.new(lip + 0.004, shadow),
				ColorSequenceKeypoint.new(1, shadow),
			}),
			Parent = button,
		})
	end
	local scale = new("UIScale", { Scale = 1, Parent = button })
	local function shade(amount: number)
		if button:GetAttribute("Disabled") then
			return
		end
		local current = button:GetAttribute("Base") or base
		Kit.tween(button, 0.12, { BackgroundColor3 = (current :: Color3):Lerp(Color3.new(1, 1, 1), amount) })
	end
	button.MouseEnter:Connect(function()
		shade(0.12)
	end)
	button.MouseLeave:Connect(function()
		shade(0)
		Kit.tween(scale, 0.12, { Scale = 1 })
	end)
	button.MouseButton1Down:Connect(function()
		Kit.tween(scale, 0.06, { Scale = 0.96 })
	end)
	button.MouseButton1Up:Connect(function()
		Kit.tween(scale, 0.12, { Scale = 1 })
	end)
	if onClick then
		button.Activated:Connect(function()
			if not button:GetAttribute("Disabled") then
				if Kit.onClickSound then
					Kit.onClickSound()
				end
				onClick()
			end
		end)
	end
	return button
end
Kit.onClickSound = nil :: (() -> ())?

function Kit.setButton(button: TextButton, enabled: boolean, color: Color3?)
	button:SetAttribute("Disabled", not enabled)
	if color then
		button:SetAttribute("Base", color)
		button.BackgroundColor3 = color
	end
	button.TextTransparency = if enabled then 0 else 0.55
	button.BackgroundTransparency = if enabled then 0 else 0.5
end

function Kit.clear(parent: Instance)
	for _, child in parent:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
end

-- ── Screens ─────────────────────────────────────────────────────────────────

local player = Players.LocalPlayer
local scales: { UIScale } = {}
local BASE_HEIGHT = 560

local function currentScale(): number
	local camera = workspace.CurrentCamera
	local size = if camera then camera.ViewportSize else Vector2.new(1280, 720)
	return math.clamp(math.min(size.Y / BASE_HEIGHT, size.X / 1140), 0.56, 1.6)
end
Kit.scale = currentScale

-- Real pixels taken by the Roblox menu and chat buttons in the top left corner.
local TOP_LEFT = 156
function Kit.topLeft(): number
	return TOP_LEFT / currentScale()
end

-- A ScreenGui whose content is laid out for a 640 px high screen. Returns the
-- root frame: it always fills the screen, whatever the scale.
function Kit.screen(name: string, order: number): (ScreenGui, Frame)
	local gui: ScreenGui = new("ScreenGui", {
		Name = name,
		ResetOnSpawn = false,
		DisplayOrder = order,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		-- the notch is avoided; Roblox's own buttons are handled by TOP_LEFT
		ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets,
	})
	local scale: UIScale = new("UIScale", { Scale = currentScale() })
	local root: Frame = new("Frame", {
		Name = "Root",
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1 / scale.Scale, 1 / scale.Scale),
		Parent = gui,
	}, { scale })
	table.insert(scales, scale)
	gui.Parent = player:WaitForChild("PlayerGui")
	return gui, root
end

local listeners: { () -> () } = {}

-- Runs now and whenever the window changes size.
function Kit.onRescale(run: () -> ())
	table.insert(listeners, run)
	run()
end

local function rescale()
	local value = currentScale()
	for _, scale in scales do
		scale.Scale = value
		local root = scale.Parent
		if root and root:IsA("Frame") then
			root.Size = UDim2.fromScale(1 / value, 1 / value)
		end
	end
	for _, run in listeners do
		run()
	end
end

local camera = workspace.CurrentCamera
if camera then
	camera:GetPropertyChangedSignal("ViewportSize"):Connect(rescale)
end

-- Soft shadow along the top or bottom edge, so text reads on any background.
function Kit.scrim(parent: Instance, edge: "Top" | "Bottom", height: number, strength: number): Frame
	local top = edge == "Top"
	return new("Frame", {
		Name = "Scrim",
		AnchorPoint = Vector2.new(0, if top then 0 else 1),
		Position = UDim2.fromScale(0, if top then 0 else 1),
		Size = UDim2.new(1, 0, 0, height),
		BackgroundColor3 = Kit.Color.ink,
		ZIndex = 0,
		Parent = parent,
	}, {
		new("UIGradient", {
			Rotation = 90,
			Transparency = NumberSequence.new(if top then 1 - strength else 1, if top then 1 else 1 - strength),
		}),
	})
end

-- A word you can press. `dot` marks something new behind it.
function Kit.link(text: string, props: Props, dot: boolean?, onClick: () -> ()): TextButton
	local merged: Props = {
		Text = text,
		TextSize = 18,
		FontFace = Kit.Font.bold,
		BackgroundTransparency = 1,
		TextStrokeTransparency = 0.75,
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromOffset(0, 40),
		Selectable = true,
	}
	for key, value in props do
		merged[key] = value
	end
	local button: TextButton = new("TextButton", merged, { Kit.pad(12, 0) })
	button.MouseEnter:Connect(function()
		button.TextColor3 = Kit.Color.amber
	end)
	button.MouseLeave:Connect(function()
		button.TextColor3 = Kit.Color.text
	end)
	button.Activated:Connect(function()
		if Kit.onClickSound then
			Kit.onClickSound()
		end
		onClick()
	end)
	if dot then
		new("Frame", {
			Name = "Dot",
			AnchorPoint = Vector2.new(0, 0),
			Position = UDim2.new(1, 1, 0, 7),
			Size = UDim2.fromOffset(8, 8),
			BackgroundColor3 = Kit.Color.amber,
			Parent = button,
		}, { Kit.corner(4) })
	end
	return button
end

-- A sheet of paper over the dimmed game, with a title and a close button.
function Kit.modal(name: string, title: string, size: Vector2, onClose: () -> ()): (ScreenGui, Frame, TextLabel)
	local gui, root = Kit.screen(name, 30)
	gui.Enabled = false
	local shade: TextButton = new("TextButton", {
		Name = "Shade",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Kit.Color.ink,
		BackgroundTransparency = 0.45,
		Selectable = false,
		Parent = root,
	})
	-- tapping next to the sheet puts it away
	shade.Activated:Connect(function()
		onClose()
	end)
	local sheet: Frame = new("Frame", {
		Name = "Sheet",
		Active = true,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(size.X, size.Y),
		BackgroundColor3 = Kit.Color.paper,
		Parent = root,
	}, { Kit.corner(20) })
	local heading = Kit.label(title, 30, {
		Name = "Title",
		FontFace = Kit.Font.title,
		TextColor3 = Kit.Color.paperInk,
		Position = UDim2.fromOffset(28, 16),
		Size = UDim2.new(1, -110, 0, 40),
		Parent = sheet,
	})
	Kit.button("✕", {
		Name = "Close",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -14, 0, 14),
		Size = UDim2.fromOffset(44, 44),
		Parent = sheet,
	}, { color = Kit.Color.paper, textColor = Kit.Color.paperInk, size = 20 }, onClose)
	local body: Frame = new("Frame", {
		Name = "Body",
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(28, 68),
		Size = UDim2.new(1, -56, 1, -88),
		Parent = sheet,
	})
	-- the sheet is laid down, not switched on
	gui:GetPropertyChangedSignal("Enabled"):Connect(function()
		if gui.Enabled then
			sheet.Position = UDim2.new(0.5, 0, 0.5, 26)
			Kit.tween(sheet, 0.18, { Position = UDim2.fromScale(0.5, 0.5) })
		end
	end)
	return gui, body, heading
end

function Kit.scroll(props: Props, gap: number?): ScrollingFrame
	local merged: Props = {
		BackgroundTransparency = 1,
		ScrollBarThickness = 5,
		ScrollBarImageColor3 = Kit.Color.paperMuted,
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollingDirection = Enum.ScrollingDirection.Y,
	}
	for key, value in props do
		merged[key] = value
	end
	return new("ScrollingFrame", merged, { Kit.list(gap or 8) })
end

-- Key hints only make sense for people with a keyboard in front of them.
function Kit.hasKeyboard(): boolean
	local input = game:GetService("UserInputService")
	return input.KeyboardEnabled and not input.TouchEnabled
end

-- Gamepad players need a selected button when a menu opens.
function Kit.focus(object: GuiObject)
	if
		GuiService:IsTenFootInterface()
		or game:GetService("UserInputService"):GetLastInputType() == Enum.UserInputType.Gamepad1
	then
		GuiService.SelectedObject = object
	end
end

return Kit
