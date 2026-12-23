--!strict
-- The guard's desk: papers at the bottom, conversation on the left, tools and
-- the three stamps on the right. The middle stays free: that is where the
-- traveler stands, behind the glass.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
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

local gui: ScreenGui
local desk: ScrollingFrame
local log: ScrollingFrame
local logPanel: Frame
local side: Frame
local askGrid: Frame
local toolGrid: Frame
local verdicts: Frame
local person: Frame
local vehicleBar: Frame
local busyLabel: TextLabel
local leaveButton: TextButton
local emptyLabel: TextLabel
local orders: { gui: ScreenGui, body: Frame, title: TextLabel }

local uvMode = false
local busyUntil = 0
local waiting = false
local lastCase: string? = nil
local lastDocs = ""
local lastLog = 0

local function isBusy(): boolean
	return waiting or os.clock() < busyUntil
end

-- ── Orders, seals and wanted posters ────────────────────────────────────────

function Inspect.ruleText(rule: Types.Rule): string
	local format = if rule.id == "originBanned" then "origin" elseif rule.id == "goodsBanned" then "goods" else "text"
	local param = rule.param
	return Locale.t(
		"rule." .. rule.id,
		if param
			then {
				param = {
					format = format,
					value = if tonumber(param) then Locale.number(tonumber(param) :: number) else param,
				},
			}
			else nil
	)
end

local function buildOrders()
	local body = orders.body
	orders.title.Text = Locale.t("ui.rules")
	Kit.clear(body)
	local day, rules, wanted = Store.orders()
	local narrow = 0.36

	local left = Kit.scroll({ Size = UDim2.new(narrow, -10, 1, 0), Parent = body }, 10)
	Kit.label(Locale.t("ui.ordersTitle") .. "  ·  " .. Locale.f("ui.day", { n = day }), 18, {
		FontFace = Kit.Font.bold,
		TextColor3 = Color.amber,
		Parent = left,
	})
	for _, rule in rules do
		new("Frame", {
			Size = UDim2.new(1, -8, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			BackgroundColor3 = Color.raised,
			Parent = left,
		}, {
			Kit.corner(6),
			Kit.pad(10, 8),
			Kit.paragraph(Inspect.ruleText(rule), 17, { FontFace = Kit.Font.bold }),
		})
	end
	Kit.paragraph(Locale.t("rule.base"), 16, { TextColor3 = Color.muted, Size = UDim2.new(1, -8, 0, 0), Parent = left })
	Kit.paragraph(
		Locale.t("rule.cargo"),
		16,
		{ TextColor3 = Color.muted, Size = UDim2.new(1, -8, 0, 0), Parent = left }
	)

	local middle = Kit.scroll({
		Position = UDim2.new(narrow, 6, 0, 0),
		Size = UDim2.new(0.24, -12, 1, 0),
		Parent = body,
	}, 8)
	Kit.label(Locale.t("ui.seals"), 18, { FontFace = Kit.Font.bold, TextColor3 = Color.amber, Parent = middle })
	local Documents = require(Shared.Config.Documents)
	for _, kind in Documents.Order do
		local spec = Documents.Specs[kind]
		local row = new("Frame", {
			Size = UDim2.new(1, -8, 0, 58),
			BackgroundColor3 = spec.paper,
			Parent = middle,
		}, { Kit.corner(6) })
		DocumentCard.seal(spec.seal, 44, { Position = UDim2.fromOffset(9, 7), Parent = row })
		Kit.label(Locale.t("doc." .. kind), 15, {
			Position = UDim2.fromOffset(64, 0),
			Size = UDim2.new(1, -70, 1, 0),
			TextWrapped = true,
			TextColor3 = spec.ink,
			FontFace = Kit.Font.bold,
			Parent = row,
		})
	end

	local right = Kit.scroll({ Position = UDim2.new(0.6, 4, 0, 0), Size = UDim2.new(0.4, -4, 1, 0), Parent = body }, 8)
	Kit.label(Locale.t("ui.wanted"), 18, { FontFace = Kit.Font.bold, TextColor3 = Color.amber, Parent = right })
	for _, entry in wanted do
		local poster = new("Frame", {
			Size = UDim2.new(1, -8, 0, 112),
			BackgroundColor3 = Color.paper,
			Parent = right,
		}, { Kit.corner(4) })
		Portrait.new(entry.appearance, {
			Position = UDim2.fromOffset(8, 8),
			Size = UDim2.fromOffset(84, 96),
			Parent = poster,
		}, { photo = true })
		Kit.label(entry.name, 19, {
			Position = UDim2.fromOffset(104, 10),
			Size = UDim2.new(1, -112, 0, 24),
			TextColor3 = Color.paperInk,
			FontFace = Kit.Font.typed,
			TextScaled = true,
			Parent = poster,
		})
		Kit.label(Locale.value("crime", entry.crime), 16, {
			Position = UDim2.fromOffset(104, 38),
			Size = UDim2.new(1, -112, 0, 22),
			TextColor3 = Color.bad,
			FontFace = Kit.Font.bold,
			Parent = poster,
		})
		Kit.label(Locale.f("ui.reward", { n = entry.reward }), 15, {
			Position = UDim2.fromOffset(104, 62),
			Size = UDim2.new(1, -112, 0, 20),
			TextColor3 = Color.paperInk,
			Parent = poster,
		})
	end
	Kit.paragraph(
		Locale.t("ui.wantedNote"),
		15,
		{ TextColor3 = Color.muted, Size = UDim2.new(1, -8, 0, 0), Parent = right }
	)
end

function Inspect.toggleOrders(open: boolean?)
	local show = if open ~= nil then open else not orders.gui.Enabled
	if show then
		buildOrders()
	end
	orders.gui.Enabled = show
end

-- ── Desk ────────────────────────────────────────────────────────────────────

local function drawDocuments(view: Types.CaseView)
	-- rebuilding viewports is the expensive part: only when something changed
	local parts = { view.id, tostring(uvMode), Locale.get(), tostring(Tutorial.step()) }
	for _, doc in view.documents do
		table.insert(parts, doc.kind .. tostring(view.uv[doc.id]))
	end
	local flags = {}
	for flag in view.flags do
		table.insert(flags, flag)
	end
	table.sort(flags)
	local signature = table.concat(parts, "|") .. table.concat(flags, ",")
	if signature == lastDocs then
		return
	end
	lastDocs = signature

	local keep = desk.CanvasPosition
	Kit.clear(desk)
	for index, doc in view.documents do
		local result: string? = nil
		if view.uv[doc.id] then
			-- the finding in the log is the source of the truth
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
	desk.CanvasPosition = keep
end

local function drawLog(view: Types.CaseView)
	if lastLog == #view.log and lastCase == view.id and log:GetAttribute("Bribe") == view.bribe then
		return
	end
	lastLog = #view.log
	log:SetAttribute("Bribe", view.bribe)
	Kit.clear(log)
	for index, entry in view.log do
		local color = if entry.alert
			then Color.badText
			elseif entry.kind == "Question" then Color.muted
			elseif entry.kind == "Finding" then Color.warnText
			else Color.text
		local prefix = if entry.kind == "Question" then "— " else ""
		Kit.paragraph(prefix .. Locale.t(entry.key, entry.params), 17, {
			TextColor3 = color,
			FontFace = if entry.kind == "Finding" then Kit.Font.bold else Kit.Font.body,
			LayoutOrder = index,
			Size = UDim2.new(1, -8, 0, 0),
			Parent = log,
		})
	end
	local bribe = view.bribe
	if bribe and #view.log > 1 then
		Kit.paragraph(Locale.t("bribe.offer", { value = { format = "text", value = bribe .. " ¤" } }), 17, {
			TextColor3 = Color.warnText,
			LayoutOrder = 100,
			Size = UDim2.new(1, -8, 0, 0),
			Parent = log,
		})
		Kit.button(Locale.t("bribe.take"), {
			Size = UDim2.fromOffset(170, 34),
			LayoutOrder = 101,
			Parent = log,
		}, { color = Color.raised, textColor = Color.warnText, size = 16 }, function()
			Net.fire("Flag", "bribe")
		end)
	end
	task.defer(function()
		log.CanvasPosition = Vector2.new(0, 1e5)
	end)
end

local function drawPerson(view: Types.CaseView)
	Kit.clear(person)
	Portrait.new(view.appearance, {
		Size = UDim2.new(1, 0, 1, -38),
		BackgroundColor3 = Color3.fromRGB(92, 104, 112),
		Parent = person,
	}, { angle = 10 })
	local flagged = view.flags.person == true
	Kit.button(Locale.t("ui.wantedFlag"), {
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.new(1, 0, 0, 36),
		TextWrapped = true,
		Parent = person,
	}, { color = if flagged then Color.bad else Color.raised, size = 13 }, function()
		Net.fire("Flag", "person")
	end)

	Kit.clear(vehicleBar)
	local vehicle = view.vehicle
	vehicleBar.Visible = vehicle ~= nil
	if vehicle then
		local rows = {
			{ "vehicle.weight", Locale.t("ui.scale"), Locale.value("kg", vehicle.measuredWeight) },
			{ "vehicle.plate", Locale.t("field.plate"), vehicle.plate },
			{ "vehicle.model", Locale.t("ui.model"), Locale.t("vehicle." .. vehicle.model) },
		}
		for index, row in rows do
			local marked = view.flags[row[1]] == true
			local chip = Kit.button("", {
				Size = UDim2.new(1, 0, 0, 44),
				LayoutOrder = index,
				Parent = vehicleBar,
			}, { color = if marked then Color.bad else Color.ink }, function()
				Net.fire("Flag", row[1])
			end)
			Kit.label(row[2], 12, {
				Position = UDim2.fromOffset(10, 4),
				Size = UDim2.new(1, -20, 0, 14),
				TextColor3 = Color.muted,
				Parent = chip,
			})
			Kit.label(row[3], 18, {
				Position = UDim2.fromOffset(10, 18),
				Size = UDim2.new(1, -20, 0, 22),
				FontFace = Kit.Font.mono,
				TextColor3 = Color.warnText,
				TextScaled = true,
				Parent = chip,
			})
		end
	end
end

local function askedSet(view: Types.CaseView): { [string]: boolean }
	local asked = {}
	for _, entry in view.log do
		if entry.kind == "Question" then
			asked[string.sub(entry.key, 10)] = true
		end
	end
	return asked
end

local TOOLS = {
	{ id = "Search", label = "ui.search", item = nil },
	{ id = "UV", label = "ui.uv", item = "UVLamp" },
	{ id = "Stress", label = "ui.stress", item = "StressMeter" },
	{ id = "Registry", label = "ui.registry", item = "Registry" },
}

local function drawActions(view: Types.CaseView?)
	Kit.clear(askGrid)
	Kit.clear(toolGrid)
	local busy = isBusy()
	local asked = if view then askedSet(view) else {}
	for index, question in if view then view.questions else {} do
		local button = Kit.button(
			Locale.t("ask." .. question),
			{ LayoutOrder = index, Parent = askGrid },
			{ size = 16 },
			function()
				Net.fire("Ask", question)
			end
		)
		Kit.setButton(button, not busy and not asked[question])
	end
	local profile = Store.profile
	local daily = Store.daily ~= nil and Store.daily.stage == "Playing"
	for index, tool in TOOLS do
		local owned = tool.item == nil or daily or (profile ~= nil and profile.items[tool.item] == true)
		local done = view ~= nil
			and (
				(tool.id == "Search" and view.searched)
				or (tool.id == "Stress" and view.stressReading ~= nil)
				or (tool.id == "Registry" and view.registry ~= nil)
			)
		local button = Kit.button((if owned then "" else "🔒 ") .. Locale.t(tool.label), {
			LayoutOrder = index,
			Parent = toolGrid,
		}, { size = 16, color = if tool.id == "UV" and uvMode then Color3.fromRGB(104, 70, 220) else nil }, function()
			if tool.id == "UV" then
				uvMode = not uvMode
				Inspect.refresh()
			else
				Net.fire("Action", tool.id, nil)
			end
		end)
		Kit.setButton(button, view ~= nil and owned and not done and not busy)
	end
	for _, child in verdicts:GetChildren() do
		if child:IsA("TextButton") then
			Kit.setButton(child, view ~= nil and not busy)
		end
	end
end

function Inspect.refresh()
	local view = Store.case
	local daily = Store.daily ~= nil and (Store.daily.stage == "Playing" or Store.daily.stage == "Verdict")
	local atPost = Store.station() ~= nil
	gui.Enabled = atPost or (daily and view ~= nil)
	leaveButton.Visible = atPost
	if not gui.Enabled then
		uvMode = false
		Inspect.toggleOrders(false)
		return
	end

	emptyLabel.Visible = view == nil
	person.Visible = view ~= nil
	logPanel.Visible = view ~= nil
	if view then
		if lastCase ~= view.id then
			uvMode = false
			Sounds.play("paper")
			lastDocs = ""
			lastLog = -1
			desk.CanvasPosition = Vector2.zero
		end
		drawDocuments(view)
		drawLog(view)
		drawPerson(view)
		lastCase = view.id
	else
		lastCase = nil
		lastDocs = ""
		lastLog = -1
		uvMode = false
		waiting = false
		Kit.clear(desk)
		vehicleBar.Visible = false
	end
	drawActions(view)
	busyLabel.Text = if waiting
		then Locale.t("ui.waiting")
		elseif uvMode then Locale.t("ui.uvPick")
		elseif view then Locale.t("ui.flagHint")
		else ""
end

local function buildSide()
	Kit.clear(side)
	Kit.label(Locale.t("ui.questions"), 14, { TextColor3 = Color.muted, LayoutOrder = 1, Parent = side })
	askGrid = new("Frame", {
		Size = UDim2.new(1, 0, 0, 122),
		BackgroundTransparency = 1,
		LayoutOrder = 2,
		Parent = side,
	}, {
		new("UIGridLayout", {
			CellSize = UDim2.new(0.5, -3, 0, 36),
			CellPadding = UDim2.fromOffset(6, 6),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	})
	Kit.label(Locale.t("ui.tools"), 14, { TextColor3 = Color.muted, LayoutOrder = 3, Parent = side })
	toolGrid = new("Frame", {
		Size = UDim2.new(1, 0, 0, 78),
		BackgroundTransparency = 1,
		LayoutOrder = 4,
		Parent = side,
	}, {
		new("UIGridLayout", {
			CellSize = UDim2.new(0.5, -3, 0, 36),
			CellPadding = UDim2.fromOffset(6, 6),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	})
	verdicts = new("Frame", {
		Size = UDim2.new(1, 0, 0, 190),
		BackgroundTransparency = 1,
		LayoutOrder = 5,
		Parent = side,
	}, { Kit.list(7) })
	for index, entry in
		{
			{ "Approve", "ui.approve", Color.good },
			{ "Deny", "ui.deny", Color3.fromRGB(168, 112, 26) },
			{ "Arrest", "ui.arrest", Color.bad },
		}
	do
		local verdict = entry[1] :: string
		Kit.button(Locale.t(entry[2] :: string), {
			Name = verdict,
			Size = UDim2.new(1, 0, 0, 56),
			LayoutOrder = index,
			Parent = verdicts,
		}, { color = entry[3] :: Color3, size = 25, font = Kit.Font.title }, function()
			Sounds.play("stamp")
			Net.fire("Decide", verdict)
		end)
	end
	leaveButton = Kit.button(Locale.t("ui.leave"), {
		Size = UDim2.new(1, 0, 0, 34),
		LayoutOrder = 6,
		Parent = side,
	}, { size = 15, textColor = Color.muted }, function()
		Net.fire("LeaveStation")
	end)
end

local function build()
	local root: Frame
	gui, root = Kit.screen("Inspect", 10)
	gui.Enabled = false

	-- desk
	local deskHeight = DocumentCard.Size.Y + 24
	local table_ = new("Frame", {
		Name = "Desk",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 12, 1, -10),
		Size = UDim2.new(1, -286, 0, deskHeight),
		BackgroundColor3 = Color3.fromRGB(58, 44, 34),
		BackgroundTransparency = 0.12,
		Parent = root,
	}, { Kit.corner(8), Kit.stroke(Color3.fromRGB(24, 18, 14)) })
	desk = new("ScrollingFrame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ScrollBarThickness = 5,
		ScrollBarImageColor3 = Color.paper,
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.X,
		ScrollingDirection = Enum.ScrollingDirection.X,
		Parent = table_,
	}, { Kit.list(10, true), Kit.pad(12, 10) })
	emptyLabel = Kit.label(Locale.t("ui.nobody"), 20, {
		Size = UDim2.fromScale(1, 1),
		TextXAlignment = Enum.TextXAlignment.Center,
		TextColor3 = Color.muted,
		Parent = table_,
	})
	busyLabel = Kit.label("", 16, {
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 16, 1, -(deskHeight + 14)),
		Size = UDim2.new(1, -300, 0, 22),
		TextColor3 = Color.warnText,
		TextStrokeTransparency = 0.6,
		Parent = root,
	})

	-- conversation
	logPanel = new("Frame", {
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 12, 1, -(deskHeight + 42)),
		Size = UDim2.fromOffset(318, 180),
		BackgroundColor3 = Color.ink,
		BackgroundTransparency = 0.2,
		Parent = root,
	}, { Kit.corner(8) })
	log = Kit.scroll({ Position = UDim2.fromOffset(12, 10), Size = UDim2.new(1, -18, 1, -20), Parent = logPanel }, 7)

	person = new("Frame", {
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 340, 1, -(deskHeight + 42)),
		Size = UDim2.fromOffset(122, 162),
		BackgroundTransparency = 1,
		Parent = root,
	})
	vehicleBar = new("Frame", {
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 472, 1, -(deskHeight + 42)),
		Size = UDim2.fromOffset(140, 146),
		BackgroundTransparency = 1,
		Parent = root,
	}, { Kit.list(6) })

	side = new("Frame", {
		Name = "Side",
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -12, 1, -10),
		Size = UDim2.fromOffset(250, 508),
		BackgroundColor3 = Color.panel,
		BackgroundTransparency = 0.06,
		Parent = root,
	}, { Kit.corner(8), Kit.stroke(Color.line, 1, 0.4), Kit.pad(12, 10), Kit.list(7) })
	buildSide()

	local ordersGui, body, title = Kit.modal("Orders", "", Vector2.new(900, 520), function()
		Inspect.toggleOrders(false)
	end)
	orders = { gui = ordersGui, body = body, title = title }
end

function Inspect.start()
	build()
	Store.on({ "case", "station", "daily", "profile" }, Inspect.refresh)
	Tutorial.Changed:connect(Inspect.refresh)
	Store.on({ "locale" }, function()
		buildSide()
		emptyLabel.Text = Locale.t("ui.nobody")
		lastDocs = ""
		lastLog = -1
		Inspect.refresh()
	end)
	Net.listen("Busy", function(action: string, seconds: number)
		if action == "Ask" then
			waiting = seconds < 0
			Inspect.refresh()
			return
		end
		busyUntil = os.clock() + seconds
		Inspect.refresh()
		busyLabel.Text = Locale.t("ui.busy." .. action)
		task.delay(seconds + 0.05, Inspect.refresh)
	end)
end

return Inspect
