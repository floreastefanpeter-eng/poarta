--!strict
-- One document on the desk. Every field can be tapped to mark it.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Documents = require(Shared.Config.Documents)
local Locale = require(Shared.Locale)
local Types = require(Shared.Types)
local Kit = require(script.Parent.Kit)
local Portrait = require(script.Parent.Portrait)

local new = Kit.new

local DocumentCard = {}

DocumentCard.Size = Vector2.new(232, 304)

local MARK = Color3.fromRGB(206, 44, 38)

-- Ring stamp with a glyph; the shape, the color and the rings all matter.
function DocumentCard.seal(seal: Types.Seal, size: number, props: { [string]: any }): GuiObject
	local color = Documents.SealColors[seal.color] or Color3.new(0, 0, 0)
	local merged: { [string]: any } = {
		BackgroundTransparency = 1,
		Size = UDim2.fromOffset(size, size),
	}
	for key, value in props do
		merged[key] = value
	end
	local round = new("UICorner", { CornerRadius = UDim.new(1, 0) })
	local frame = new("Frame", merged, { round, Kit.stroke(color, 3, 0.1) })
	if seal.rings >= 2 then
		new("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.new(1, -14, 1, -14),
			BackgroundTransparency = 1,
			Parent = frame,
		}, { new("UICorner", { CornerRadius = UDim.new(1, 0) }), Kit.stroke(color, 2, 0.1) })
	end
	Kit.label(seal.glyph, math.floor(size * 0.42), {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(1, 1),
		TextXAlignment = Enum.TextXAlignment.Center,
		TextColor3 = color,
		FontFace = Kit.Font.bold,
		Parent = frame,
	})
	return frame
end

export type Handlers = {
	flags: { [string]: boolean }?,
	onFlag: ((flag: string) -> ())?,
	onTap: ((docId: string) -> ())?, -- UV lamp: the whole card is the target
	uvResult: string?, -- "ok" | "fake"
}

-- Fields that must agree between documents. Pointing at one lights up the
-- others, so the eye knows where to look. It never says whether they match.
local TWINS = { name = true, number = true, expires = true }
local TWIN_COLOR = Color3.fromRGB(255, 214, 84)

local function lightTwins(card: Instance, field: string, on: boolean)
	local desk = card.Parent
	if not desk then
		return
	end
	for _, other in desk:GetChildren() do
		local row = other:FindFirstChild("Field_" .. field)
		if row and row:IsA("TextButton") and not row:GetAttribute("Marked") then
			row.BackgroundColor3 = TWIN_COLOR
			row.BackgroundTransparency = if on then 0.45 else 1
		end
	end
end

function DocumentCard.new(doc: Types.Document, handlers: Handlers): Frame
	local spec = Documents.Specs[doc.kind]
	local size = DocumentCard.Size
	local flags = handlers.flags or {}
	local ink = spec.ink

	local card: Frame = new("Frame", {
		Name = doc.kind,
		Size = UDim2.fromOffset(size.X, size.Y),
		BackgroundColor3 = spec.paper,
	}, {
		Kit.corner(12),
		new("UIGradient", {
			Rotation = 70,
			Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(240, 237, 230)),
		}),
	})
	-- printed header band
	new("Frame", {
		Size = UDim2.new(1, 0, 0, 30),
		BackgroundColor3 = ink,
		Parent = card,
	}, { Kit.corner(12) })
	new("Frame", {
		Position = UDim2.fromOffset(0, 15),
		Size = UDim2.new(1, 0, 0, 15),
		BackgroundColor3 = ink,
		Parent = card,
	})
	Kit.label(string.upper(Locale.t("doc." .. doc.kind)), 16, {
		Position = UDim2.fromOffset(13, 0),
		Size = UDim2.new(1, -24, 0, 30),
		FontFace = Kit.Font.title,
		TextColor3 = spec.paper,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Parent = card,
	})

	-- a tappable area that can carry a red mark
	local function target(flag: string, props: { [string]: any }): TextButton
		props.BackgroundTransparency = 1
		props.Parent = card
		local button: TextButton = new("TextButton", props, { Kit.corner(4) })
		if flags[flag] then
			Kit.stroke(MARK, 2).Parent = button
			button.BackgroundColor3 = MARK
			button.BackgroundTransparency = 0.86
			button:SetAttribute("Marked", true)
		end
		if handlers.onFlag then
			local onFlag = handlers.onFlag
			button.Activated:Connect(function()
				onFlag(flag)
			end)
		else
			button.Interactable = false
		end
		return button
	end

	local y = 36
	local photo = doc.photo
	local rowHeight = 41
	for index, field in spec.fields do
		local beside = photo ~= nil and index <= 3
		local left = if beside then 100 else 6
		local row = target(doc.kind .. "." .. field.name, {
			Name = "Field_" .. field.name,
			Position = UDim2.fromOffset(left, y),
			Size = UDim2.new(1, -left - 6, 0, rowHeight - 2),
		})
		Kit.label(Locale.t("field." .. field.name), 14, {
			Position = UDim2.fromOffset(4, 1),
			Size = UDim2.new(1, -8, 0, 14),
			TextColor3 = ink,
			TextTransparency = 0.15,
			Parent = row,
		})
		if TWINS[field.name] then
			row.MouseEnter:Connect(function()
				lightTwins(card, field.name, true)
			end)
			row.MouseLeave:Connect(function()
				lightTwins(card, field.name, false)
			end)
		end
		local value = doc.fields[field.name]
		Kit.label(if value == nil then "" else Locale.value(field.format, value), 17, {
			Position = UDim2.fromOffset(4, 15),
			Size = UDim2.new(1, -8, 0, 23),
			FontFace = Kit.Font.typed,
			TextColor3 = Kit.Color.paperInk,
			TextScaled = true,
			Parent = row,
		})
		y += rowHeight
	end

	if photo then
		local holder = target("Passport.photo", {
			Position = UDim2.fromOffset(8, 38),
			Size = UDim2.fromOffset(88, 110),
		})
		Portrait.new(photo, {
			Position = UDim2.fromOffset(3, 3),
			Size = UDim2.new(1, -6, 1, -6),
			Parent = holder,
		}, { photo = true })
	end

	local sealHolder = target(doc.kind .. ".seal", {
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -8, 1, -8),
		Size = UDim2.fromOffset(62, 62),
	})
	DocumentCard.seal(doc.seal, 50, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Rotation = -9,
		Parent = sealHolder,
	})
	if handlers.uvResult then
		local fake = handlers.uvResult == "fake"
		new("TextLabel", {
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.new(0, 10, 1, -12),
			Size = UDim2.fromOffset(74, 26),
			BackgroundTransparency = 0,
			BackgroundColor3 = if fake then MARK else Kit.Color.good,
			Text = if fake then "UV ✕" else "UV ✓",
			TextSize = 16,
			FontFace = Kit.Font.bold,
			Parent = card,
		}, { Kit.corner(4) })
	end

	if handlers.onTap then
		local onTap = handlers.onTap
		local cover: TextButton = new("TextButton", {
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = Kit.Color.uv,
			BackgroundTransparency = 0.72,
			ZIndex = 5,
			Parent = card,
		}, { Kit.corner(12), Kit.stroke(Color3.fromRGB(150, 120, 255), 3) })
		cover.Activated:Connect(function()
			onTap(doc.id)
		end)
	end
	return card
end

return DocumentCard
