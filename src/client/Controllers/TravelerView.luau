--!strict
-- What a player traveler sees: the pockets, the papers to memorise, the
-- questions at the window, the body search, and the payday.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Calendar = require(Shared.Util.Calendar)
local Locale = require(Shared.Locale)
local Net = require(Shared.Net)
local Smuggling = require(Shared.Config.Smuggling)
local Types = require(Shared.Types)
local Portrait = require(script.Parent.Parent.UI.Portrait)
local Kit = require(script.Parent.Parent.UI.Kit)
local Sounds = require(script.Parent.Parent.Sounds)
local Store = require(script.Parent.Parent.Store)

local new = Kit.new
local Color = Kit.Color

local TravelerView = {}

local gui: ScreenGui
local card: Frame
local statusLabel: TextLabel
local papersButton: TextButton
local papers: Frame
local question: Frame
local marker: { part: Part, gui: BillboardGui, label: TextLabel } -- over the window
local papersOpen = true
local wasPassed = false
local shownName: Types.FieldValue? = nil

local ANSWER_FORMATS = {
	purpose = "purpose",
	stay = "days",
	origin = "origin",
	born = "number",
	job = "job",
	goods = "goods",
}

function TravelerView.problemText(problem: Types.Problem): string
	local param = problem.param
	local format = "text"
	if problem.code == "missing" then
		format = "doc"
	elseif problem.code == "originBanned" then
		format = "origin"
	elseif problem.code == "goodsBanned" then
		format = "goods"
	elseif problem.code == "contraband" then
		format = "contraband"
	elseif problem.code == "wanted" then
		format = "crime"
	end
	return Locale.t("problem." .. problem.code, {
		doc = { format = "doc", value = problem.doc or "" },
		param = { format = format, value = param or "" },
	})
end

local function statusText(state: Store.TravelerState): string
	local now = workspace:GetServerTimeNow()
	local left = if state.untilTime then math.max(0, math.ceil(state.untilTime - now)) else 0
	local phase = Store.phase
	if not phase or phase.phase ~= "Shift" then
		return Locale.t("status.Waiting")
	elseif state.status == "Outside" and state.untilTime then
		return Locale.f("status.NewPapers", { n = left })
	elseif state.status == "Cell" then
		return Locale.f("status.Cell", { n = left })
	elseif state.status == "Passed" then
		return Locale.f("status.Passed", { n = Locale.number(state.earned or 0) })
	end
	return Locale.f("status." .. state.status, { n = state.queuePosition })
end

-- A row of pockets. Also used by the body search, with a mark on each.
local POCKET = 54
local PAPERS = 252 -- width of the sheet with your answers

local function pocketRow(
	parent: Instance,
	order: number,
	pockets: { string },
	capacity: number,
	onDrop: ((string) -> ())?
)
	local row = new("Frame", {
		Name = "Pockets",
		Size = UDim2.new(1, 0, 0, POCKET),
		BackgroundTransparency = 1,
		LayoutOrder = order,
		Parent = parent,
	}, { Kit.list(8, true) })
	for index = 1, capacity do
		local id = pockets[index]
		local good = if id then Smuggling.good(id) else nil
		local slot = Kit.button(if good then good.icon else "", {
			Name = "Pocket" .. index,
			Size = UDim2.fromOffset(POCKET, POCKET),
			LayoutOrder = index,
			Parent = row,
		}, { color = if good then Color.panel else Color.paperLine, size = 30, radius = 14 }, function()
			if good and onDrop then
				onDrop(good.id)
			end
		end)
		slot:SetAttribute("Disabled", good == nil or onDrop == nil)
	end
	return row
end

-- What is on sale at the bus stop. The little bar shows how easy it is to
-- hide: the same green you have to hit during a search.
local function goodRow(order: number, good: Smuggling.Good, full: boolean, items: { [string]: boolean })
	local button = Kit.button("", {
		Name = good.id,
		Size = UDim2.new(1, 0, 0, 38),
		LayoutOrder = order,
		Parent = card,
	}, { color = Color.paper, radius = 10 }, function()
		Sounds.play("cloth")
		Net.fire("Pack", "add", good.id)
	end)
	button:SetAttribute("Disabled", full)
	local faded = if full then 0.5 else 0
	Kit.label(good.icon, 22, { Size = UDim2.new(0, 32, 1, 0), TextTransparency = faded, Parent = button })
	Kit.label(Locale.t("good." .. good.id), 17, {
		Position = UDim2.fromOffset(34, 0),
		Size = UDim2.new(1, -150, 1, 0),
		TextColor3 = Color.paperInk,
		FontFace = Kit.Font.bold,
		TextTransparency = faded,
		Parent = button,
	})
	local bar = new("Frame", {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -56, 0.5, 0),
		Size = UDim2.fromOffset(56, 8),
		BackgroundColor3 = Color.paperMuted,
		BackgroundTransparency = faded,
		Parent = button,
	}, { Kit.corner(4) })
	new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 0),
		Size = UDim2.fromScale(Smuggling.zone(good.id, items), 1),
		BackgroundColor3 = Color.good,
		BackgroundTransparency = faded,
		Parent = bar,
	})
	Kit.label(good.pay .. " ¤", 17, {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromScale(1, 0),
		Size = UDim2.new(0, 50, 1, 0),
		TextXAlignment = Enum.TextXAlignment.Right,
		TextColor3 = Color.paperInk,
		TextTransparency = faded,
		Parent = button,
	})
end

local function drawCard(state: Store.TravelerState)
	Kit.clear(card)
	local outside = state.status == "Outside" and not state.untilTime
	local canDrop = outside or state.status == "Queued" or state.status == "Called"
	local function line(order: number, text: string, color: Color3, size: number?)
		Kit.paragraph(text, size or 17, {
			TextColor3 = color,
			FontFace = Kit.Font.bold,
			LayoutOrder = order,
			Parent = card,
		})
	end
	Kit.label(Locale.t("pack.title"), 28, {
		FontFace = Kit.Font.title,
		TextColor3 = Color.paperInk,
		LayoutOrder = 1,
		Parent = card,
	})
	pocketRow(
		card,
		2,
		state.pockets,
		if outside then state.capacity else math.max(1, #state.pockets),
		if canDrop
			then function(id)
				Sounds.play("cloth")
				Net.fire("Pack", "drop", id)
			end
			else nil
	)
	if outside then
		local profile = Store.profile
		local items = if profile then profile.items else {}
		local full = #state.pockets >= state.capacity
		for index, good in Smuggling.Goods do
			goodRow(2 + index, good, full, items)
		end
	elseif canDrop and #state.pockets > 0 then
		line(10, Locale.t("pack.drop"), Color.paperMuted, 15)
	end
	if #state.pockets == 0 then
		line(20, Locale.t("pack.empty"), Color.paperMuted)
		return
	end
	line(20, Locale.f("pack.pay", { n = Locale.number(state.pay) }), Color.good)
	if state.chain > 0 then
		local percent = math.min(state.chain, Smuggling.ChainMax) * Smuggling.ChainStep * 100
		line(21, Locale.f("pack.chain", { n = state.chain, p = math.floor(percent + 0.5) }), Color.good, 15)
	end
	if canDrop then
		line(22, Locale.f("pack.risk", { n = state.risk }), if state.risk >= 50 then Color.bad else Color.warn)
	end
end

-- ── The body search ─────────────────────────────────────────────────────────

local search: { gui: ScreenGui, panel: Frame, marker: Frame?, from: number, speed: number, stopped: number, armed: boolean }

local function press()
	if search.gui.Enabled and search.armed then
		search.armed = false
		-- how long this player has been looking at the marker
		local elapsed = os.clock() - search.from
		search.stopped = Smuggling.marker(elapsed, search.speed)
		if search.marker then
			search.marker.Position = UDim2.fromScale(search.stopped, 0.5)
		end
		Net.fire("Hide", elapsed)
	end
end

local function drawSearch(payload: any)
	if payload and not search.gui.Enabled then
		Sounds.play("caught")
	end
	search.gui.Enabled = payload ~= nil
	statusLabel.Visible = payload == nil
	search.armed = false
	search.marker = nil
	if not payload then
		return
	end
	local panel = search.panel
	Kit.clear(panel)
	Kit.label(Locale.t("search.title"), 30, {
		FontFace = Kit.Font.title,
		TextColor3 = Color.paperInk,
		TextXAlignment = Enum.TextXAlignment.Center,
		LayoutOrder = 1,
		Parent = panel,
	})
	if #payload.pockets == 0 then
		Kit.label(Locale.t("search.nothing"), 19, {
			TextColor3 = Color.paperMuted,
			TextXAlignment = Enum.TextXAlignment.Center,
			LayoutOrder = 2,
			Parent = panel,
		})
		return
	end
	local row = pocketRow(panel, 2, payload.pockets, #payload.pockets)
	local list = row:FindFirstChildOfClass("UIListLayout")
	if list then
		list.HorizontalAlignment = Enum.HorizontalAlignment.Center
	end
	local index = payload.index
	for at = 1, #payload.pockets do
		local slot = row:FindFirstChild("Pocket" .. at) :: TextButton
		local result = payload.results[at]
		if result then
			slot.BackgroundColor3 = if result == "hidden" then Color.good else Color.bad
			slot.Text = if result == "hidden" then "✓" else "✕"
			slot.TextColor3 = Color.text
		elseif at == index then
			Kit.stroke(Color.amber, 4).Parent = slot
		else
			slot.TextTransparency = 0.5
		end
	end
	local result = payload.results[index]
	local track = new("Frame", {
		Name = "Track",
		Size = UDim2.new(1, 0, 0, 34),
		BackgroundColor3 = Color.panel,
		LayoutOrder = 3,
		Parent = panel,
	}, {
		Kit.corner(12),
		new("Frame", {
			Name = "Zone",
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.fromScale(payload.center, 0),
			Size = UDim2.fromScale(payload.width, 1),
			BackgroundColor3 = Color.good,
		}),
	})
	local pointer = new("Frame", {
		Name = "Marker",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(if result then search.stopped else 0, 0.5),
		Size = UDim2.new(0, 6, 1, 12),
		BackgroundColor3 = Color.amber,
		ZIndex = 3,
		Parent = track,
	}, { Kit.corner(3) })
	if result then
		Kit.label(Locale.t("search." .. result), 22, {
			FontFace = Kit.Font.bold,
			TextColor3 = if result == "hidden" then Color.good else Color.bad,
			TextXAlignment = Enum.TextXAlignment.Center,
			LayoutOrder = 4,
			Parent = panel,
		})
		Sounds.play(if result == "hidden" then "cloth" else "bad")
		return
	end
	search.marker = pointer
	search.stopped = 0
	search.from = os.clock()
	search.speed = payload.speed
	search.armed = true
	local hint = new("Frame", {
		Size = UDim2.new(1, 0, 0, 30),
		BackgroundTransparency = 1,
		LayoutOrder = 4,
		Parent = panel,
	}, { Kit.list(10, true, "Center", "Center") })
	Kit.label(Locale.t(if Kit.hasKeyboard() then "search.key" else "search.tap"), 17, {
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromOffset(0, 28),
		BackgroundTransparency = 0,
		BackgroundColor3 = Color.panel,
		TextColor3 = Color.text,
		FontFace = Kit.Font.bold,
		LayoutOrder = 1,
		Parent = hint,
	})
	local key = hint:FindFirstChildOfClass("TextLabel") :: TextLabel
	Kit.corner(8).Parent = key
	Kit.pad(12, 0).Parent = key
	Kit.label(Locale.t("search.hint"), 18, {
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromOffset(0, 28),
		TextColor3 = Color.paperInk,
		LayoutOrder = 2,
		Parent = hint,
	})
end

-- What a guard may ask, in one look: the answers from all your papers on one
-- sheet. It has to fit on a phone without scrolling.
local ASKED = { "purpose", "stay", "origin", "born", "job" }

local function drawPapers(documents: { Types.Document })
	Kit.clear(papers)
	new("Frame", {
		Size = UDim2.new(1, 0, 0, 38),
		BackgroundColor3 = Color.panel,
		Parent = papers,
	}, { Kit.corner(16) })
	new("Frame", {
		Position = UDim2.fromOffset(0, 20),
		Size = UDim2.new(1, 0, 0, 18),
		BackgroundColor3 = Color.panel,
		Parent = papers,
	})
	Kit.label(Locale.t("traveler.learn"), 20, {
		Position = UDim2.fromOffset(16, 0),
		Size = UDim2.new(1, -32, 0, 38),
		FontFace = Kit.Font.title,
		Parent = papers,
	})
	local passport = documents[1]
	if passport.photo then
		Portrait.new(passport.photo, {
			Position = UDim2.fromOffset(14, 50),
			Size = UDim2.fromOffset(66, 76),
			Parent = papers,
		}, { photo = true })
	end
	Kit.label(Locale.t("field.name"), 14, {
		Position = UDim2.fromOffset(92, 60),
		Size = UDim2.new(1, -104, 0, 18),
		TextColor3 = Color.paperMuted,
		Parent = papers,
	})
	Kit.label(tostring(passport.fields.name), 21, {
		Position = UDim2.fromOffset(92, 80),
		Size = UDim2.new(1, -104, 0, 28),
		FontFace = Kit.Font.typed,
		TextColor3 = Color.paperInk,
		TextScaled = true,
		Parent = papers,
	})
	local y = 138
	for _, topic in ASKED do
		for _, doc in documents do
			local value = doc.fields[topic]
			if value ~= nil then
				if topic == "born" then
					value = Calendar.year(value :: number)
				end
				new("Frame", {
					Position = UDim2.fromOffset(14, y),
					Size = UDim2.new(1, -28, 0, 1),
					BackgroundColor3 = Color.paperLine,
					Parent = papers,
				})
				Kit.label(Locale.t("ask." .. topic), 16, {
					Position = UDim2.fromOffset(14, y),
					Size = UDim2.new(0, 84, 0, 42),
					TextColor3 = Color.paperMuted,
					Parent = papers,
				})
				Kit.label(Locale.value((ANSWER_FORMATS :: any)[topic], value), 21, {
					Position = UDim2.fromOffset(98, y + 7),
					Size = UDim2.new(1, -112, 0, 28),
					FontFace = Kit.Font.typed,
					TextColor3 = Color.paperInk,
					TextXAlignment = Enum.TextXAlignment.Right,
					TextScaled = true,
					Parent = papers,
				})
				y += 42
				break
			end
		end
	end
	papers.Size = UDim2.fromOffset(PAPERS, y + 8)
end

local function pointAt(at: Vector3?)
	marker.gui.Enabled = at ~= nil
	if at then
		marker.part.Position = at + Vector3.new(0, 5, 0)
	end
end

local function refresh()
	local state = Store.traveler
	local visible = Store.role() == "Traveler" and state ~= nil and Store.case == nil
	-- the draw of the next shift needs the screen for itself
	visible = visible and Store.phase ~= nil and not Store.drawing()
	gui.Enabled = visible
	if not visible or not state then
		pointAt(nil)
		return
	end
	local passed = state.status == "Passed"
	drawCard(state)
	-- the papers only change with a new identity
	local name = state.documents[1].fields.name
	if shownName ~= name then
		shownName = name
		drawPapers(state.documents)
		papersOpen = true
	end
	-- at the window you have to know them by heart
	local canRead = state.status == "Outside" or state.status == "Queued" or state.status == "Called"
	papersButton.Visible = canRead
	papers.Visible = canRead and papersOpen and state.status ~= "Called"
	papersButton.Text = Locale.t(if papers.Visible then "traveler.hidePapers" else "traveler.papers")
	card.Visible = state.status ~= "Inspected" and state.status ~= "Cell" and not passed
	statusLabel.Text = statusText(state)
	-- the best moment of the run gets the biggest words
	statusLabel.FontFace = if passed then Kit.Font.title else Kit.Font.bold
	if passed and not wasPassed then
		statusLabel.Size = UDim2.fromOffset(0, 78)
		Kit.pop(statusLabel, 0.5)
		Kit.confetti(gui:FindFirstChild("Root") :: Frame)
		Sounds.play("win")
	elseif not passed then
		statusLabel.Size = UDim2.fromOffset(0, 44)
	end
	statusLabel.TextSize = if passed then 44 else 22
	statusLabel.BackgroundColor3 = if passed then Color.good else Color.ink
	statusLabel.BackgroundTransparency = if passed then 0 else 0.14
	wasPassed = passed
	statusLabel.TextColor3 = if state.status == "Cell"
		then Color.badText
		elseif passed then Color.text
		elseif state.status == "Called" or state.status == "Inspected" then Color.warnText
		else Color.text

	local goal: Vector3? = nil
	if state.status == "Called" and state.station then
		local station = (workspace :: any).Map.Stations:FindFirstChild(state.station)
		local window = station and station:FindFirstChild("Window") :: BasePart?
		if window then
			goal = window.Position
		end
	end
	pointAt(goal)
end

local ask: (topic: string?, options: { Types.FieldValue }?, seconds: number?) -> ()
function ask(topic: string?, options: { Types.FieldValue }?, seconds: number?)
	Kit.clear(question)
	question.Visible = topic ~= nil
	if not topic or not options then
		return
	end
	Sounds.play("next")
	Kit.pop(question)
	Kit.label(Locale.t("question." .. topic), 30, {
		FontFace = Kit.Font.title,
		TextColor3 = Color.paperInk,
		TextXAlignment = Enum.TextXAlignment.Center,
		LayoutOrder = 1,
		Parent = question,
	})
	local row = new("Frame", {
		Size = UDim2.new(1, 0, 0, 58),
		BackgroundTransparency = 1,
		LayoutOrder = 2,
		Parent = question,
	}, { Kit.list(10, true) })
	local first: TextButton? = nil
	for index, option in options do
		local button = Kit.button(Locale.value((ANSWER_FORMATS :: any)[topic], option), {
			Size = UDim2.new(1 / #options, -(10 * (#options - 1)) / #options, 1, 0),
			LayoutOrder = index,
			Parent = row,
		}, { size = 21 }, function()
			Net.fire("AnswerQuestion", index)
			ask(nil)
		end)
		first = first or button
	end
	local bar = new("Frame", {
		Size = UDim2.new(1, 0, 0, 5),
		BackgroundColor3 = Color.bad,
		LayoutOrder = 3,
		Parent = question,
	}, { Kit.corner(3) })
	Kit.tween(bar, seconds or 8, { Size = UDim2.new(0, 0, 0, 5) }, Enum.EasingStyle.Linear)
	Kit.label(Locale.t("traveler.answerNow"), 16, {
		TextColor3 = Color.paperMuted,
		TextXAlignment = Enum.TextXAlignment.Center,
		LayoutOrder = 4,
		Parent = question,
	})
	if first then
		Kit.focus(first)
	end
end

local function newMarker()
	local part = Instance.new("Part")
	part.Name = "GoalMarker"
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.Transparency = 1
	part.Size = Vector3.one
	part.Parent = workspace
	local billboard: BillboardGui = new("BillboardGui", {
		Name = "Goal",
		Size = UDim2.fromOffset(150, 54),
		AlwaysOnTop = true,
		Adornee = part,
		Enabled = false,
		ResetOnSpawn = false,
		Parent = Players.LocalPlayer:WaitForChild("PlayerGui"),
	})
	local label = Kit.label("", 18, {
		Size = UDim2.new(1, 0, 0, 24),
		TextXAlignment = Enum.TextXAlignment.Center,
		FontFace = Kit.Font.bold,
		TextStrokeTransparency = 0.3,
		Parent = billboard,
	})
	new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0, 38),
		Size = UDim2.fromOffset(16, 16),
		Rotation = 45,
		BackgroundColor3 = Color.amber,
		Parent = billboard,
	})
	return { part = part, gui = billboard, label = label }
end

local function build()
	local root: Frame
	gui, root = Kit.screen("Traveler", 8)
	gui.Enabled = false
	card = new("Frame", {
		Name = "Mission",
		Position = UDim2.fromOffset(14, 90),
		Size = UDim2.fromOffset(300, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = Color.paper,
		Parent = root,
	}, { Kit.corner(16), Kit.pad(16, 12), Kit.list(4) })
	statusLabel = Kit.chip(
		Kit.label("", 24, {
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.new(0.5, 0, 1, -14),
			Size = UDim2.fromOffset(640, 44),
			TextXAlignment = Enum.TextXAlignment.Center,
			FontFace = Kit.Font.bold,
			Parent = root,
		}),
		22
	)
	papersButton = Kit.button("", {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -14, 0, 90),
		Size = UDim2.fromOffset(PAPERS, 40),
		Parent = root,
	}, { color = Color.panel, size = 17 }, function()
		papersOpen = not papers.Visible
		refresh()
	end)
	papers = new("Frame", {
		Name = "Papers",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -14, 0, 138),
		Size = UDim2.fromOffset(PAPERS, 320),
		BackgroundColor3 = Color.paper,
		Parent = root,
	}, { Kit.corner(16) })

	local _, top = Kit.screen("Question", 40)
	question = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -72),
		Size = UDim2.fromOffset(620, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = Color.paper,
		Visible = false,
		Parent = top,
	}, { Kit.corner(20), Kit.pad(22, 16), Kit.list(8) })

	local searchGui, searchRoot = Kit.screen("Search", 41)
	searchGui.Enabled = false
	Kit.scrim(searchRoot, "Bottom", 420, 0.5)
	-- the whole screen is the button: no aiming while the clock runs
	local tap: TextButton = new("TextButton", {
		Name = "Tap",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Text = "",
		Selectable = false,
		Parent = searchRoot,
	})
	tap.InputBegan:Connect(function(input)
		if
			input.UserInputType == Enum.UserInputType.Touch
			or input.UserInputType == Enum.UserInputType.MouseButton1
		then
			press()
		end
	end)
	search = {
		gui = searchGui,
		panel = new("Frame", {
			Name = "Panel",
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.new(0.5, 0, 1, -40),
			Size = UDim2.fromOffset(620, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			BackgroundColor3 = Color.paper,
			Parent = searchRoot,
		}, { Kit.corner(20), Kit.pad(24, 18), Kit.list(12) }),
		marker = nil,
		from = 0,
		speed = 0,
		stopped = 0,
		armed = false,
	}
	marker = newMarker()
end

function TravelerView.start()
	build()
	Store.on({ "traveler", "role", "phase", "case" }, refresh)
	Store.on({ "profile" }, function()
		if gui.Enabled then
			refresh() -- a new pocket from the shop
		end
	end)
	Net.listen("Question", ask)
	Net.listen("Search", drawSearch)
	UserInputService.InputBegan:Connect(function(input)
		if input.KeyCode == Enum.KeyCode.Space or input.KeyCode == Enum.KeyCode.ButtonA then
			press()
		end
	end)
	RunService.Heartbeat:Connect(function()
		local item = search.marker
		if item and search.armed then
			item.Position = UDim2.fromScale(Smuggling.marker(os.clock() - search.from, search.speed), 0.5)
		end
	end)
	local elapsed = 0
	RunService.Heartbeat:Connect(function(delta)
		elapsed += delta
		if elapsed < 0.25 or not gui.Enabled then
			return
		end
		elapsed = 0
		local state = Store.traveler
		if state then
			if state.untilTime then
				statusLabel.Text = statusText(state)
			end
			local character = Players.LocalPlayer.Character
			local head = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if head and marker.gui.Enabled then
				-- 1 stud ≈ 0.28 m
				marker.label.Text = math.floor((marker.part.Position - head.Position).Magnitude * 0.28) .. " m"
			end
		end
	end)
end

return TravelerView
