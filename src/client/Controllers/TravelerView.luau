--!strict
-- What a player traveler sees: the quest, the papers to memorise, the
-- questions at the window, and the way through the city.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.Config.GameConfig)
local Locale = require(Shared.Locale)
local Net = require(Shared.Net)
local Types = require(Shared.Types)
local DocumentCard = require(script.Parent.Parent.UI.DocumentCard)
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
local papers: ScrollingFrame
local question: Frame
local alarmLabel: TextLabel
local holdBar: Frame
local markers: { { part: Part, gui: BillboardGui, label: TextLabel } } = {}
local papersOpen = true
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

local function questText(mission: Store.Mission): string
	local riddle = mission.riddle
	if riddle then
		return "“" .. Locale.t("riddle." .. riddle) .. "”"
	end
	return Locale.f(`quest.{mission.id}.{mission.step}`, { n = mission.left })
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
	elseif state.status == "Approved" or state.status == "Wanted" then
		local deadline = state.mission.deadline
		local text = questText(state.mission)
		return if deadline then `{text}  ·  {math.max(0, math.ceil(deadline - now))} s` else text
	end
	return Locale.f("status." .. state.status, { n = state.queuePosition })
end

local function bonusText(mission: Store.Mission): string
	local bonus = mission.bonus
	local mark = if bonus.state == "won" then "✓ " elseif bonus.state == "lost" then "✕ " else ""
	return mark .. Locale.f("bonus." .. bonus.id, { n = GameConfig.Traveler.SwiftSeconds })
end

-- The quest is a note in your pocket: why you came, what could give you away
-- and what it pays. In the city it folds down to how far you got.
local function drawCard(state: Store.TravelerState)
	Kit.clear(card)
	local mission = state.mission
	local order = 0
	local function line(text: string, size: number, color: Color3, font: Font?)
		order += 1
		Kit.paragraph(text, size, {
			TextColor3 = color,
			FontFace = font or Kit.Font.body,
			LayoutOrder = order,
			Parent = card,
		})
	end
	local inCity = state.status == "Approved" or state.status == "Wanted"
	local kind = Locale.t("mission." .. mission.kind .. ".title")
	line(
		if inCity then Locale.f("mission.step", { i = mission.step, n = mission.steps }) else kind,
		15,
		Color.paperMuted,
		Kit.Font.bold
	)
	line(Locale.t(`quest.{mission.id}.title`), 28, Color.paperInk, Kit.Font.title)
	if state.status == "Outside" then
		line(Locale.t(`quest.{mission.id}.brief`), 17, Color.paperInk)
		for index, problem in state.problems do
			if index <= 2 then
				local text = if problem.code == "contraband"
					then Locale.t(
						"mission.hiding",
						{ item = { format = "contraband", value = state.contraband or "" } }
					)
					else TravelerView.problemText(problem)
				line(text, 17, Color.bad, Kit.Font.bold)
			end
		end
		if #state.problems == 0 then
			line(Locale.t("mission.clean"), 17, Color.good, Kit.Font.bold)
		end
	end
	local bonusColor = if mission.bonus.state == "won"
		then Color.good
		elseif mission.bonus.state == "lost" then Color.bad
		else Color.paperMuted
	line(Locale.f("mission.bonus", { text = bonusText(mission) }), 16, bonusColor)
	if state.status == "Outside" then
		local pay = Locale.t("mission.pay", { cash = { format = "cash", value = mission.pay } })
		if mission.new then
			local extra = math.floor(mission.pay * GameConfig.Traveler.FirstTimeShare)
			pay ..= ", " .. Locale.t("mission.first", { cash = { format = "cash", value = extra } })
		end
		line(pay, 17, Color.good, Kit.Font.bold)
		if mission.kind ~= "clean" then
			line(Locale.t("mission.tip"), 15, Color.paperMuted)
		end
	end
end

-- Standing at the right place long enough: a bar fills above the text.
local function drawHold(mission: Store.Mission?)
	local hold = mission and mission.hold
	holdBar.Visible = hold ~= nil
	if hold then
		local done = math.clamp((workspace:GetServerTimeNow() - hold.from) / hold.seconds, 0, 1)
		local fill = holdBar:FindFirstChild("Fill") :: Frame
		fill.Size = UDim2.fromScale(done, 1)
		Kit.tween(fill, hold.seconds * (1 - done), { Size = UDim2.fromScale(1, 1) }, Enum.EasingStyle.Linear)
	end
end

local function placeMarkers(points: { Vector3 })
	for index, item in markers do
		local at = points[index]
		item.gui.Enabled = at ~= nil
		if at then
			item.part.Position = at + Vector3.new(0, 5, 0)
		end
	end
end

local function refresh()
	local state = Store.traveler
	local visible = Store.role() == "Traveler" and state ~= nil and Store.case == nil
	-- the draw of the next shift needs the screen for itself
	visible = visible and Store.phase ~= nil and not Store.drawing()
	gui.Enabled = visible
	if not visible or not state then
		placeMarkers({})
		return
	end
	local inCity = state.status == "Approved" or state.status == "Wanted"
	drawCard(state)
	drawHold(if inCity then state.mission else nil)
	-- the papers only change with a new identity
	local name = state.documents[1].fields.name
	if shownName ~= name then
		shownName = name
		Kit.clear(papers)
		for index, doc in state.documents do
			local paper = DocumentCard.new(doc, {})
			paper.LayoutOrder = index
			paper.Parent = papers
		end
		papersOpen = true
	end
	-- at the window you have to know them by heart
	local canRead = state.status == "Outside" or state.status == "Queued" or state.status == "Called"
	papersButton.Visible = canRead
	papers.Visible = canRead and papersOpen and state.status ~= "Called"
	papersButton.Text = Locale.t(if papers.Visible then "traveler.hidePapers" else "traveler.papers")
	card.Visible = state.status ~= "Inspected"
	alarmLabel.Visible = state.status == "Wanted"
	statusLabel.Text = statusText(state)
	statusLabel.TextColor3 = if state.status == "Cell"
		then Color.badText
		elseif state.status == "Called" or state.status == "Inspected" then Color.warnText
		else Color.text

	local points = if inCity then state.mission.points else {}
	if state.status == "Called" and state.station then
		local station = (workspace :: any).Map.Stations:FindFirstChild(state.station)
		local window = station and station:FindFirstChild("Window") :: BasePart?
		if window then
			points = { window.Position }
		end
	end
	placeMarkers(points)
end

local ask: (topic: string?, options: { Types.FieldValue }?, seconds: number?) -> ()
function ask(topic: string?, options: { Types.FieldValue }?, seconds: number?)
	Kit.clear(question)
	question.Visible = topic ~= nil
	if not topic or not options then
		return
	end
	Sounds.play("next")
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

local MARKERS = 4 -- the most places a quest step can have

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
		Position = UDim2.fromOffset(14, 80),
		Size = UDim2.fromOffset(290, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = Color.paper,
		Parent = root,
	}, { Kit.corner(4), Kit.pad(16, 12), Kit.list(6) })
	statusLabel = Kit.label("", 24, {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -28),
		Size = UDim2.fromOffset(640, 34),
		TextXAlignment = Enum.TextXAlignment.Center,
		FontFace = Kit.Font.bold,
		TextStrokeTransparency = 0.45,
		Parent = root,
	})
	papersButton = Kit.button("", {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -14, 0, 80),
		Size = UDim2.fromOffset(232, 40),
		Parent = root,
	}, { color = Color.panel, size = 17 }, function()
		papersOpen = not papers.Visible
		refresh()
	end)
	papers = new("ScrollingFrame", {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -14, 0, 128),
		Size = UDim2.new(0, 232, 1, -142),
		BackgroundTransparency = 1,
		ScrollBarThickness = 0,
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		Parent = root,
	}, { Kit.list(10) })

	local _, top = Kit.screen("Question", 40)
	question = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -72),
		Size = UDim2.fromOffset(620, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = Color.paper,
		Visible = false,
		Parent = top,
	}, { Kit.corner(6), Kit.pad(20, 14), Kit.list(8) })

	alarmLabel = Kit.label(Locale.t("status.alarm"), 20, {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -84),
		Size = UDim2.fromOffset(640, 28),
		TextXAlignment = Enum.TextXAlignment.Center,
		FontFace = Kit.Font.bold,
		TextColor3 = Color.badText,
		TextStrokeTransparency = 0.45,
		Visible = false,
		Parent = root,
	})
	holdBar = new("Frame", {
		Name = "Hold",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -66),
		Size = UDim2.fromOffset(260, 10),
		BackgroundColor3 = Color.line,
		Visible = false,
		Parent = root,
	}, {
		Kit.corner(5),
		new(
			"Frame",
			{ Name = "Fill", BackgroundColor3 = Color.amber, Size = UDim2.fromScale(0, 1) },
			{ Kit.corner(5) }
		),
	})
	for _ = 1, MARKERS do
		table.insert(markers, newMarker())
	end
end

function TravelerView.start()
	build()
	Store.on({ "traveler", "role", "phase", "case" }, refresh)
	Net.listen("Question", ask)
	local elapsed = 0
	RunService.Heartbeat:Connect(function(delta)
		elapsed += delta
		if elapsed < 0.25 or not gui.Enabled then
			return
		end
		elapsed = 0
		local state = Store.traveler
		if state then
			if state.untilTime or state.mission.deadline then
				statusLabel.Text = statusText(state)
			end
			local character = Players.LocalPlayer.Character
			local head = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if head then
				for _, item in markers do
					if item.gui.Enabled then
						-- 1 stud ≈ 0.28 m
						item.label.Text = math.floor((item.part.Position - head.Position).Magnitude * 0.28) .. " m"
					end
				end
			end
		end
	end)
end

return TravelerView
