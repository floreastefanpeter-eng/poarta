--!strict
-- The guard's desk. Three things, in the order they are used:
--   the person (a face and what they say),
--   what you can find out (a row of cells: press one, it becomes the answer),
--   the papers, with three stamps next to them.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Calendar = require(Shared.Util.Calendar)
local Documents = require(Shared.Config.Documents)
local Locale = require(Shared.Locale)
local Net = require(Shared.Net)
local Types = require(Shared.Types)
local DocumentCard = require(script.Parent.Parent.UI.DocumentCard)
local Kit = require(script.Parent.Parent.UI.Kit)
local Portrait = require(script.Parent.Parent.UI.Portrait)
local Sounds = require(script.Parent.Parent.Sounds)
local Store = require(script.Parent.Parent.Store)
local Tutorial = require(script.Parent.Tutorial)

local new = Kit.new
local Color = Kit.Color

local Inspect = {}

local MARGIN = 12
local COLUMN = 144 -- the stamps
local CELL = 48
local DESK = DocumentCard.Size.Y
local FACE = 92

local gui: ScreenGui
local deskFrame: Frame
local desk: ScrollingFrame
local cells: Frame
local facts: Frame -- scale, plate and model of a vehicle
local today: Frame
local tips: Frame -- what an anonymous caller said
local stamps: Frame
local face: Frame
local speech: Frame
local emptyLabel: TextLabel
local overlay: Frame -- stamped papers on their way back
local orders: { gui: ScreenGui, body: Frame, title: TextLabel }

local uvMode = false
local busyUntil = 0
local busyAction: string? = nil
local waiting = false
local lastCase: string? = nil
local lastDocs = ""
local lastFace = ""
local stamped: Frame? = nil
local shortcuts: { [Enum.KeyCode]: () -> () } = {}

local DIGITS = {
	Enum.KeyCode.One,
	Enum.KeyCode.Two,
	Enum.KeyCode.Three,
	Enum.KeyCode.Four,
	Enum.KeyCode.Five,
	Enum.KeyCode.Six,
	Enum.KeyCode.Seven,
	Enum.KeyCode.Eight,
	Enum.KeyCode.Nine,
}

-- J K L: next to each other on every keyboard, and never a movement key. A
-- guard who tries to walk must not turn somebody away by accident.
local VERDICTS = {
	{ id = "Approve", label = "ui.approve", color = Color.good, key = Enum.KeyCode.J, letter = "J" },
	{ id = "Deny", label = "ui.deny", color = Color.warn, key = Enum.KeyCode.K, letter = "K" },
	{ id = "Arrest", label = "ui.arrest", color = Color.bad, key = Enum.KeyCode.L, letter = "L" },
}

local TOOLS = {
	{ id = "Search", label = "ui.search", item = nil },
	{ id = "UV", label = "ui.uv", item = "UVLamp" },
	{ id = "Stress", label = "ui.stress", item = "StressMeter" },
	{ id = "Registry", label = "ui.registry", item = "Registry" },
}

local function isBusy(): boolean
	return waiting or os.clock() < busyUntil
end

-- ── Orders, seals and wanted posters ────────────────────────────────────────

function Inspect.ruleText(rule: Types.Rule): string
	local format = if rule.id == "originBanned" then "origin" elseif rule.id == "goodsBanned" then "goods" else "text"
	local param = rule.param
	if not param then
		return Locale.t("rule." .. rule.id)
	end
	local number = tonumber(param)
	return Locale.t("rule." .. rule.id, {
		param = { format = format, value = if number then Locale.number(number) else param },
	})
end

local function column(x: number, width: number, title: string): ScrollingFrame
	local list = Kit.scroll({
		Position = UDim2.fromScale(x, 0),
		Size = UDim2.new(width, -18, 1, 0),
		Parent = orders.body,
	}, 10)
	Kit.label(title, 16, { FontFace = Kit.Font.bold, TextColor3 = Color.paperMuted, Parent = list })
	return list
end

local function buildOrders()
	Kit.clear(orders.body)
	local day, rules, wanted = Store.orders()
	orders.title.Text = Locale.t("ui.ordersTitle")
	local ink = Color.paperInk

	-- what is special today comes first and is the only loud thing here
	local left = column(0, 0.37, Calendar.format(Calendar.ofShift(day)))
	for index, rule in rules do
		new("Frame", {
			Size = UDim2.new(1, -10, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			BackgroundColor3 = Color.amber,
			LayoutOrder = index,
			Parent = left,
		}, {
			Kit.corner(11),
			Kit.pad(12, 9),
			Kit.paragraph(Inspect.ruleText(rule), 18, { FontFace = Kit.Font.bold, TextColor3 = Color.ink }),
		})
	end
	for index, key in { "rule.base", "rule.cargo", "rule.search" } do
		Kit.paragraph(Locale.t(key), 17, {
			TextColor3 = ink,
			Size = UDim2.new(1, -10, 0, 0),
			LayoutOrder = 20 + index,
			Parent = left,
		})
	end

	local middle = column(0.37, 0.27, Locale.t("ui.seals"))
	for _, kind in Documents.Order do
		local spec = Documents.Specs[kind]
		local row = new("Frame", { Size = UDim2.new(1, -10, 0, 52), BackgroundTransparency = 1, Parent = middle })
		DocumentCard.seal(spec.seal, 44, { Position = UDim2.fromOffset(4, 4), Parent = row })
		Kit.label(Locale.t("doc." .. kind), 17, {
			Position = UDim2.fromOffset(62, 0),
			Size = UDim2.new(1, -62, 1, 0),
			TextWrapped = true,
			TextColor3 = ink,
			Parent = row,
		})
	end

	local right = column(0.64, 0.36, Locale.t("ui.wanted"))
	for _, entry in wanted do
		local row = new("Frame", { Size = UDim2.new(1, -10, 0, 96), BackgroundTransparency = 1, Parent = right })
		Portrait.new(entry.appearance, { Size = UDim2.fromOffset(84, 96), Parent = row }, { photo = true })
		Kit.label(entry.name, 20, {
			Position = UDim2.fromOffset(98, 8),
			Size = UDim2.new(1, -98, 0, 26),
			TextColor3 = ink,
			FontFace = Kit.Font.typed,
			TextTruncate = Enum.TextTruncate.AtEnd,
			Parent = row,
		})
		Kit.label(Locale.value("crime", entry.crime), 17, {
			Position = UDim2.fromOffset(98, 36),
			Size = UDim2.new(1, -98, 0, 22),
			TextColor3 = Color.bad,
			FontFace = Kit.Font.bold,
			TextTruncate = Enum.TextTruncate.AtEnd,
			Parent = row,
		})
		Kit.label(Locale.f("ui.reward", { n = entry.reward }), 16, {
			Position = UDim2.fromOffset(98, 60),
			Size = UDim2.new(1, -98, 0, 20),
			TextColor3 = Color.paperMuted,
			Parent = row,
		})
	end
	Kit.paragraph(Locale.t("ui.wantedNote"), 16, {
		TextColor3 = Color.paperMuted,
		Size = UDim2.new(1, -10, 0, 0),
		Parent = right,
	})
end

function Inspect.toggleOrders(open: boolean?)
	local show = if open ~= nil then open else not orders.gui.Enabled
	if show then
		buildOrders()
	end
	orders.gui.Enabled = show
end

-- ── Cells ───────────────────────────────────────────────────────────────────

type CellOptions = {
	parent: Instance,
	order: number,
	width: number,
	caption: string,
	value: string?, -- known: the cell is a slip of paper
	alert: boolean?,
	marked: boolean?,
	active: boolean?, -- UV lamp in hand
	pending: number?, -- seconds until the answer; 0 = unknown
	enabled: boolean?,
	letter: string?,
	onClick: (() -> ())?,
}

local function cell(options: CellOptions): TextButton
	local known = options.value ~= nil
	local color = if options.alert or options.marked
		then Color.bad
		elseif options.active then Color.uv
		elseif known then Color.paper
		else Color.panel
	local button = Kit.button("", {
		Size = UDim2.fromOffset(options.width, CELL),
		LayoutOrder = options.order,
		Parent = options.parent,
	}, { color = color, radius = 11 }, options.onClick)
	local light = known and not options.alert and not options.marked
	local value = options.value
	if value then
		Kit.label(options.caption, 13, {
			Position = UDim2.fromOffset(10, 5),
			Size = UDim2.new(1, -14, 0, 16),
			TextColor3 = if light then Color.paperMuted else Color.text,
			Parent = button,
		})
		Kit.label(value, 18, {
			Position = UDim2.fromOffset(10, 20),
			Size = UDim2.new(1, -16, 0, 23),
			FontFace = Kit.Font.typed,
			TextColor3 = if light then Color.paperInk else Color.text,
			TextScaled = true,
			Parent = button,
		})
	else
		Kit.label(options.caption, 17, {
			Position = UDim2.fromOffset(4, 0),
			Size = UDim2.new(1, -8, 1, 0),
			TextXAlignment = Enum.TextXAlignment.Center,
			FontFace = Kit.Font.bold,
			TextTransparency = if options.enabled == false and not options.pending then 0.55 else 0,
			Parent = button,
		})
		if options.letter and options.enabled ~= false and Kit.hasKeyboard() then
			Kit.label(options.letter, 12, {
				Position = UDim2.fromOffset(6, 3),
				Size = UDim2.fromOffset(12, 14),
				TextColor3 = Color.muted,
				Parent = button,
			})
		end
	end
	button:SetAttribute("Disabled", options.enabled == false)
	local pending = options.pending
	if pending then
		local bar = new("Frame", {
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.new(0, 4, 1, -3),
			Size = UDim2.new(0, 0, 0, 3),
			BackgroundColor3 = Color.amber,
			Parent = button,
		}, { Kit.corner(2) })
		Kit.tween(bar, if pending > 0 then pending else 6, { Size = UDim2.new(1, -8, 0, 3) }, Enum.EasingStyle.Linear)
	end
	return button
end

-- Question → the value the traveler gave, read from the conversation.
local function readLog(view: Types.CaseView): ({ [string]: string }, string?, Types.LogEntry?)
	local answers: { [string]: string } = {}
	local open: string? = nil
	local last: Types.LogEntry? = nil
	for _, entry in view.log do
		if entry.kind == "Question" then
			open = string.sub(entry.key, 10)
		else
			last = entry
			if entry.kind == "Answer" and open then
				local param = entry.params and entry.params.value
				answers[open] = if param then Locale.value(param.format, param.value) else "?"
				open = nil
			end
		end
	end
	return answers, open, last
end

local function toolResult(view: Types.CaseView, id: string): (string?, boolean)
	if id == "Search" and view.searched then
		for _, entry in view.log do
			if entry.key == "finding.contraband" and entry.params then
				return Locale.value("contraband", entry.params.item.value), true
			end
		end
		return Locale.t("cell.clean"), false
	elseif id == "Stress" and view.stressReading then
		return view.stressReading .. "%", view.stressReading >= 60
	elseif id == "Registry" and view.registry then
		return Locale.t("cell.registry." .. view.registry), view.registry == "wanted"
	end
	return nil, false
end

local function drawCells(view: Types.CaseView)
	Kit.clear(cells)
	table.clear(shortcuts)
	local answers, open = readLog(view)
	local busy = isBusy()
	local profile = Store.profile
	local daily = Store.daily ~= nil and Store.daily.stage == "Playing"

	-- tools you do not own are simply not there
	local tools = {}
	for _, tool in TOOLS do
		if tool.item == nil or daily or (profile ~= nil and profile.items[tool.item] == true) then
			table.insert(tools, tool)
		end
	end
	local count = #view.questions + #tools
	local available = 4 * DocumentCard.Size.X + 30 -- as wide as four documents
	local width = math.min(124, math.floor((available - (count - 1) * 8 - 12) / count))

	local index = 0
	local function add(options: CellOptions)
		index += 1
		options.order = index
		options.letter = tostring(index)
		local click = options.onClick
		if click and options.enabled ~= false and DIGITS[index] then
			shortcuts[DIGITS[index]] = click
		end
		return cell(options)
	end

	for _, question in view.questions do
		local answer = answers[question]
		add({
			parent = cells,
			order = 0,
			width = width,
			caption = Locale.t("ask." .. question),
			value = answer,
			enabled = answer == nil and not busy and open == nil,
			pending = if open == question then 0 else nil,
			onClick = function()
				Net.fire("Ask", question)
			end,
		})
	end
	-- a gap between asking and checking
	new("Frame", {
		Size = UDim2.fromOffset(4, CELL),
		BackgroundTransparency = 1,
		LayoutOrder = 19,
		Parent = cells,
	})
	for _, tool in tools do
		local value, alert = toolResult(view, tool.id)
		local uvDone = tool.id == "UV"
		if uvDone then
			for _, doc in view.documents do
				uvDone = uvDone and view.uv[doc.id] == true
			end
		end
		local button = add({
			parent = cells,
			order = 0,
			width = width,
			caption = Locale.t(tool.label),
			value = value,
			alert = alert,
			active = tool.id == "UV" and uvMode,
			enabled = value == nil and not uvDone and not busy,
			pending = if busyAction == tool.id and busy then busyUntil - os.clock() else nil,
			onClick = function()
				if tool.id == "UV" then
					uvMode = not uvMode
					Inspect.refresh()
				else
					Net.fire("Action", tool.id, nil)
				end
			end,
		})
		button.LayoutOrder = 20 + index
	end
	if Tutorial.step() == 3 then
		for _, child in cells:GetChildren() do
			if child:IsA("TextButton") and child.LayoutOrder <= #view.questions then
				Kit.stroke(Color.amber, 2).Parent = child
			end
		end
	end

	Kit.clear(facts)
	local vehicle = view.vehicle
	if vehicle then
		for order, row in
			{
				{ "vehicle.model", Locale.t("ui.model"), Locale.t("vehicle." .. vehicle.model) },
				{ "vehicle.plate", Locale.t("field.plate"), vehicle.plate },
				{ "vehicle.weight", Locale.t("ui.scale"), Locale.value("kg", vehicle.measuredWeight) },
			}
		do
			cell({
				parent = facts,
				order = order,
				width = 118,
				caption = row[2],
				value = row[3],
				marked = view.flags[row[1]] == true,
				onClick = function()
					Net.fire("Flag", row[1])
				end,
			})
		end
	end
end

-- ── Tips ────────────────────────────────────────────────────────────────────

-- Notes from the guard room. Nobody says whom they mean: compare it yourself.
local function drawTips()
	Kit.clear(tips)
	local station = Store.station()
	local now = workspace:GetServerTimeNow()
	local shown = 0
	for index = #Store.tips, 1, -1 do
		local tip = Store.tips[index]
		if tip.station == station and tip.untilTime > now and shown < 2 then
			shown += 1
			new("Frame", {
				Name = "Tip",
				Size = UDim2.new(1, 0, 0, 34),
				BackgroundColor3 = Color.amber,
				LayoutOrder = -shown,
				Parent = tips,
			}, {
				Kit.corner(11),
				Kit.label(Locale.t("tip.label"), 15, {
					Position = UDim2.fromOffset(10, 0),
					Size = UDim2.new(0, 34, 1, 0),
					FontFace = Kit.Font.bold,
					TextColor3 = Color.ink,
				}),
				Kit.label(Locale.value("clue", tip.clues[1]) .. ", " .. Locale.value("clue", tip.clues[2]), 18, {
					Position = UDim2.fromOffset(46, 0),
					Size = UDim2.new(1, -54, 1, 0),
					FontFace = Kit.Font.typed,
					TextColor3 = Color.ink,
					TextTruncate = Enum.TextTruncate.AtEnd,
				}),
			})
			task.delay(tip.untilTime - now + 0.1, drawTips)
		end
	end
end

-- ── The person ──────────────────────────────────────────────────────────────

local function drawPerson(view: Types.CaseView)
	local marked = view.flags.person == true
	local hint = Tutorial.step() == 2
	local signature = view.id .. tostring(marked) .. tostring(hint)
	if signature ~= lastFace then
		lastFace = signature
		Kit.clear(face)
		local round = UDim.new(1, 0)
		local button: TextButton = new("TextButton", {
			Name = "Person",
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = Color3.fromRGB(148, 160, 166),
			Parent = face,
		}, {
			new("UICorner", { CornerRadius = round }),
			Kit.stroke(if marked then Color.bad elseif hint then Color.amber else Color.paper, if marked then 5 else 3),
		})
		Portrait.new(view.appearance, {
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			Parent = button,
		}, { angle = 8 })
		local view_ = button:FindFirstChildOfClass("ViewportFrame")
		if view_ then
			new("UICorner", { CornerRadius = round, Parent = view_ })
		end
		button.Activated:Connect(function()
			Sounds.play("click")
			Net.fire("Flag", "person")
		end)
	end

	-- one line: the last thing that was said or found
	Kit.clear(speech)
	local _, open, last = readLog(view)
	local text = if uvMode
		then Locale.t("ui.uvPick")
		elseif open then "…"
		elseif last then Locale.t(last.key, last.params)
		else ""
	local spoken = not uvMode and (open ~= nil or last == nil or last.kind ~= "Finding")
	local alert = last ~= nil and last.alert == true and not uvMode and open == nil
	new("Frame", {
		Name = "Bubble",
		-- short lines get a short bubble, long ones wrap
		Size = UDim2.fromOffset(math.clamp(#text * 9 + 30, 56, 390), 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = if spoken then Color.paper elseif alert then Color.bad else Color.panel,
		LayoutOrder = 1,
		Parent = speech,
	}, {
		Kit.corner(16),
		Kit.pad(16, 10),
		Kit.paragraph(text, 18, { TextColor3 = if spoken then Color.paperInk else Color.text }),
	})
	local bribe = view.bribe
	if bribe and #view.log > 1 and not uvMode then
		Kit.button(Locale.f("bribe.take", { value = bribe .. " ¤" }), {
			Name = "Bribe",
			Size = UDim2.fromOffset(190, 38),
			LayoutOrder = 2,
			Parent = speech,
		}, { color = Color.panel, textColor = Color.warnText, size = 17 }, function()
			Net.fire("Flag", "bribe")
		end)
	end
end

-- ── Papers ──────────────────────────────────────────────────────────────────

local function drawDocuments(view: Types.CaseView)
	-- rebuilding viewports is the expensive part: only when something changed
	local parts = { view.id, tostring(uvMode), tostring(Tutorial.step()) }
	for _, doc in view.documents do
		table.insert(parts, doc.kind .. tostring(view.uv[doc.id]))
	end
	local flags = {}
	for flag in view.flags do
		if flag ~= "person" then
			table.insert(flags, flag)
		end
	end
	table.sort(flags)
	local signature = table.concat(parts, "|") .. table.concat(flags, ",")
	if signature == lastDocs then
		return
	end
	lastDocs = signature

	Kit.clear(desk)
	for index, doc in view.documents do
		local result: string? = nil
		if view.uv[doc.id] then
			result = "ok"
			for _, entry in view.log do
				if entry.key == "finding.uvFake" and entry.params and entry.params.doc.value == doc.kind then
					result = "fake"
				end
			end
		end
		local card = DocumentCard.new(doc, {
			flags = view.flags,
			uvResult = result,
			onFlag = function(flag)
				Sounds.play("click")
				Net.fire("Flag", flag)
			end,
			onTap = if uvMode and not view.uv[doc.id]
				then function(docId)
					uvMode = false
					Net.fire("Action", "UV", docId)
					Inspect.refresh()
				end
				else nil,
		})
		card.LayoutOrder = index
		card.Parent = desk
	end
	if Tutorial.step() > 0 then
		local note = Tutorial.note(DocumentCard.Size)
		note.LayoutOrder = 50
		note.Parent = desk
	end
end

-- The stamp comes down the moment the button is pressed …
local function slam(verdict: string)
	if stamped then
		stamped:Destroy()
	end
	local spec = VERDICTS[1]
	for _, entry in VERDICTS do
		if entry.id == verdict then
			spec = entry
		end
	end
	local mark: Frame = new("Frame", {
		Name = "Stamp",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0, MARGIN + DocumentCard.Size.X, 1, -(MARGIN + DESK * 0.42)),
		Size = UDim2.fromOffset(250, 78),
		BackgroundColor3 = Color.paper,
		BackgroundTransparency = 0.15,
		Rotation = -13,
		Parent = overlay,
	}, {
		Kit.corner(14),
		Kit.stroke(spec.color, 6),
		new("UIScale", { Scale = 2.2 }),
		Kit.label(Locale.t(spec.label), 46, {
			Size = UDim2.fromScale(1, 1),
			TextXAlignment = Enum.TextXAlignment.Center,
			TextColor3 = spec.color,
			FontFace = Kit.Font.title,
		}),
	})
	Kit.tween(mark:FindFirstChildOfClass("UIScale") :: UIScale, 0.1, { Scale = 1 })
	stamped = mark
	task.delay(1.5, function()
		if stamped == mark then
			stamped = nil
			mark:Destroy()
		end
	end)
end

-- … and the papers go back to the traveler once the server has agreed.
local function returnPapers()
	local mark = stamped
	if not mark then
		return
	end
	stamped = nil
	local ghost: CanvasGroup = new("CanvasGroup", {
		Name = "Returned",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 0, 1, 0),
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Parent = overlay,
	})
	local pile = new("Frame", {
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, MARGIN, 1, -MARGIN),
		Size = UDim2.new(1, 0, 0, DESK),
		BackgroundTransparency = 1,
		Parent = ghost,
	}, { Kit.list(10, true) })
	for _, card in desk:GetChildren() do
		if card:IsA("Frame") and card.Name ~= "Note" then
			card.Parent = pile
		end
	end
	mark.Parent = ghost
	task.delay(0.35, function()
		Kit.tween(ghost, 0.3, { Position = UDim2.new(0, 0, 1, -150), GroupTransparency = 1 }, Enum.EasingStyle.Quad)
		task.wait(0.35)
		ghost:Destroy()
		Inspect.refresh()
	end)
end

local function drawStamps(view: Types.CaseView?)
	local enabled = view ~= nil and not isBusy()
	for _, entry in VERDICTS do
		local button = stamps:FindFirstChild(entry.id) :: TextButton
		button:SetAttribute("Disabled", not enabled)
		button.BackgroundTransparency = if enabled then 0 else 0.55
		button.TextTransparency = if enabled then 0 else 0.5
		local ring = button:FindFirstChildOfClass("UIStroke")
		if ring then
			ring.Transparency = if Tutorial.step() == 5 then 0 else 1
		end
	end
end

-- ── Putting it together ─────────────────────────────────────────────────────

local function decide(verdict: string)
	if Store.case and not isBusy() and not stamped then
		Sounds.play("stamp")
		slam(verdict)
		Net.fire("Decide", verdict)
	end
end

function Inspect.refresh()
	local view = Store.case
	local atPost = Store.station() ~= nil
	local before = lastCase
	if not view and before then
		returnPapers()
	end
	gui.Enabled = atPost or view ~= nil
	if not gui.Enabled then
		uvMode = false
		lastCase = nil
		Kit.clear(desk)
		return
	end

	emptyLabel.Visible = view == nil and overlay:FindFirstChild("Returned") == nil
	face.Visible = view ~= nil
	speech.Visible = view ~= nil
	cells.Visible = view ~= nil
	facts.Visible = view ~= nil and view.vehicle ~= nil
	today.Visible = view ~= nil
	stamps.Visible = view ~= nil
	if view then
		local fresh = before ~= view.id
		if fresh then
			uvMode = false
			busyAction = nil
			lastDocs = ""
			lastFace = ""
			desk.CanvasPosition = Vector2.zero
			Sounds.play("paper")
			Kit.clear(today)
			cell({
				parent = today,
				order = 1,
				width = COLUMN,
				caption = Locale.t("ui.today"),
				value = Calendar.format(Calendar.ofShift((Store.orders()))),
				enabled = false,
			})
			-- the papers are pushed through the slot
			deskFrame.Position = UDim2.new(0, MARGIN, 1, DESK * 0.5)
			Kit.tween(deskFrame, 0.22, { Position = UDim2.new(0, MARGIN, 1, -MARGIN) })
		end
		drawDocuments(view)
		drawPerson(view)
		drawCells(view)
		lastCase = view.id
	else
		lastCase = nil
		lastDocs = ""
		uvMode = false
		waiting = false
		table.clear(shortcuts)
		Kit.clear(desk)
	end
	drawStamps(view)
end

local function build()
	local root: Frame
	gui, root = Kit.screen("Inspect", 10)
	gui.Enabled = false
	Kit.scrim(root, "Bottom", 420, 0.4)

	deskFrame = new("Frame", {
		Name = "Desk",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, MARGIN, 1, -MARGIN),
		Size = UDim2.new(1, -(COLUMN + MARGIN * 3), 0, DESK),
		BackgroundTransparency = 1,
		Parent = root,
	})
	desk = new("ScrollingFrame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ScrollBarThickness = 0,
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.X,
		ScrollingDirection = Enum.ScrollingDirection.X,
		Parent = deskFrame,
	}, { Kit.list(10, true) })
	emptyLabel = Kit.chip(
		Kit.label(Locale.t("ui.nobody"), 20, {
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.new(0.5, 0, 1, -60),
			Size = UDim2.fromOffset(500, 40),
			TextXAlignment = Enum.TextXAlignment.Center,
			Parent = root,
		}),
		20
	)

	stamps = new("Frame", {
		Name = "Stamps",
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -MARGIN, 1, -MARGIN),
		Size = UDim2.fromOffset(COLUMN, DESK),
		BackgroundTransparency = 1,
		Parent = root,
	}, { Kit.list(10) })
	for index, entry in VERDICTS do
		local button = Kit.button(Locale.t(entry.label), {
			Name = entry.id,
			Size = UDim2.new(1, 0, 0, math.floor((DESK - 20) / 3)),
			LayoutOrder = index,
			Parent = stamps,
		}, { color = entry.color, size = 28, font = Kit.Font.title, radius = 14 }, function()
			decide(entry.id)
		end)
		Kit.stroke(Color.amber, 3, 1).Parent = button
		if Kit.hasKeyboard() then
			Kit.label(entry.letter, 13, {
				Position = UDim2.fromOffset(9, 5),
				Size = UDim2.fromOffset(14, 16),
				TextTransparency = 0.2,
				Parent = button,
			})
		end
	end

	local above = MARGIN + DESK + 10
	cells = new("Frame", {
		Name = "Cells",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, MARGIN, 1, -above),
		Size = UDim2.new(1, -(COLUMN + MARGIN * 3), 0, CELL),
		BackgroundTransparency = 1,
		Parent = root,
	}, { Kit.list(8, true) })
	today = new("Frame", {
		Name = "Today",
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -MARGIN, 1, -above),
		Size = UDim2.fromOffset(COLUMN, CELL),
		BackgroundTransparency = 1,
		Parent = root,
	})
	facts = new("Frame", {
		Name = "Facts",
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -MARGIN, 1, -(above + CELL + 10)),
		Size = UDim2.fromOffset(400, CELL),
		BackgroundTransparency = 1,
		Parent = root,
	}, { Kit.list(8, true, "Right") })
	tips = new("Frame", {
		Name = "Tips",
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -MARGIN, 1, -(above + CELL + 10)),
		Size = UDim2.fromOffset(330, 74),
		BackgroundTransparency = 1,
		Parent = root,
	}, { Kit.list(6, false, "Right", "Bottom") })
	face = new("Frame", {
		Name = "Face",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, MARGIN + 3, 1, -(above + CELL + 12)),
		Size = UDim2.fromOffset(FACE, FACE),
		BackgroundTransparency = 1,
		Parent = root,
	})
	speech = new("Frame", {
		Name = "Speech",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, MARGIN + FACE + 16, 1, -(above + CELL + 12)),
		Size = UDim2.fromOffset(390, 140),
		BackgroundTransparency = 1,
		Parent = root,
	}, { Kit.list(6, false, "Left", "Bottom") })

	local _, overlayRoot = Kit.screen("Stamped", 11)
	overlay = overlayRoot

	local ordersGui, body, title = Kit.modal("Orders", "", Vector2.new(920, 500), function()
		Inspect.toggleOrders(false)
	end)
	orders = { gui = ordersGui, body = body, title = title }
end

function Inspect.start()
	build()
	Store.on({ "case", "station", "daily", "profile" }, Inspect.refresh)
	local heard = 0
	Store.on({ "tips", "station" }, function()
		drawTips()
		local newest = Store.tips[#Store.tips]
		if newest and newest.id > heard then
			heard = newest.id
			if newest.station == Store.station() then
				Sounds.play("next")
			end
		end
	end)
	Tutorial.Changed:connect(Inspect.refresh)
	Net.listen("Busy", function(action: string, seconds: number)
		if action == "Ask" then
			waiting = seconds < 0
			Inspect.refresh()
			return
		end
		busyAction = action
		busyUntil = os.clock() + seconds
		Inspect.refresh()
		task.delay(seconds + 0.05, Inspect.refresh)
	end)
	UserInputService.InputBegan:Connect(function(input, processed)
		if processed then
			return
		end
		if input.KeyCode == Enum.KeyCode.Tab then
			Inspect.toggleOrders()
		elseif gui.Enabled and not orders.gui.Enabled then
			local action = shortcuts[input.KeyCode]
			if action then
				action()
				return
			end
			for _, entry in VERDICTS do
				if entry.key == input.KeyCode then
					decide(entry.id)
				end
			end
		end
	end)
end

return Inspect
