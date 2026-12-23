--!strict
-- What a player traveler sees: the secret mission, the papers to memorise,
-- the questions at the window, and the way to the goal.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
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
local marker: BillboardGui
local markerLabel: TextLabel
local markerPart: Part
local papersOpen = true
local shownRun: any = nil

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
	local place = Locale.t("destination." .. state.mission.destination)
	local left = if state.untilTime then math.max(0, math.ceil(state.untilTime - workspace:GetServerTimeNow())) else 0
	local phase = Store.phase
	if not phase or phase.phase ~= "Shift" then
		return Locale.t("status.Waiting")
	elseif state.status == "Outside" and state.untilTime then
		return Locale.f("status.NewPapers", { n = left })
	elseif state.status == "Cell" then
		return Locale.f("status.Cell", { n = left })
	end
	return Locale.f("status." .. state.status, { n = state.queuePosition, place = place })
end

-- The mission is a note in your pocket: who you are, where to, and what could
-- give you away. In line it folds down to the first two lines.
local function drawCard(state: Store.TravelerState, folded: boolean)
	Kit.clear(card)
	local mission = state.mission
	local ink = Color.paperInk
	Kit.label(Locale.t("mission." .. mission.id .. ".title"), 28, {
		FontFace = Kit.Font.title,
		TextColor3 = ink,
		LayoutOrder = 1,
		Parent = card,
	})
	Kit.label(`{Locale.f("mission.goal", { place = Locale.t("destination." .. mission.destination) })}`, 17, {
		FontFace = Kit.Font.bold,
		TextColor3 = ink,
		LayoutOrder = 2,
		Parent = card,
	})
	if folded then
		return
	end
	Kit.paragraph(
		Locale.t("mission." .. mission.id .. ".brief", {
			contraband = { format = "contraband", value = state.contraband or "" },
		}),
		17,
		{ TextColor3 = ink, LayoutOrder = 3, Parent = card }
	)
	for index, problem in state.problems do
		if index <= 2 then
			Kit.paragraph(TravelerView.problemText(problem), 17, {
				TextColor3 = Color.bad,
				FontFace = Kit.Font.bold,
				LayoutOrder = 3 + index,
				Parent = card,
			})
		end
	end
	if mission.id ~= "clean" then
		Kit.paragraph(Locale.t("mission.tip"), 15, { TextColor3 = Color.paperMuted, LayoutOrder = 20, Parent = card })
	end
	Kit.label(Locale.t("mission.pay", { cash = { format = "cash", value = mission.pay } }), 17, {
		TextColor3 = Color.good,
		FontFace = Kit.Font.bold,
		LayoutOrder = 21,
		Parent = card,
	})
end

local function refresh()
	local state = Store.traveler
	local visible = Store.role() == "Traveler" and state ~= nil and Store.case == nil
	gui.Enabled = visible
	marker.Enabled = visible and state ~= nil and (state.status == "Approved" or state.status == "Wanted")
	if not visible or not state then
		return
	end
	-- documents and card only change with a new identity
	local key = state.documents
	local folded = state.status ~= "Outside"
	local fresh = shownRun == nil or shownRun.name ~= key[1].fields.name
	if fresh or shownRun.folded ~= folded then
		drawCard(state, folded)
	end
	if fresh then
		Kit.clear(papers)
		for index, doc in state.documents do
			local paper = DocumentCard.new(doc, {})
			paper.LayoutOrder = index
			paper.Parent = papers
		end
		papersOpen = true
	end
	shownRun = { name = key[1].fields.name, folded = folded }
	-- at the window you have to know them by heart
	local canRead = state.status == "Outside" or state.status == "Queued" or state.status == "Called"
	papersButton.Visible = canRead
	papers.Visible = canRead and papersOpen and state.status ~= "Called"
	papersButton.Text = Locale.t(if papers.Visible then "traveler.hidePapers" else "traveler.papers")
	card.Visible = state.status ~= "Inspected"
	statusLabel.Text = statusText(state)
	statusLabel.TextColor3 = if state.status == "Wanted" or state.status == "Cell"
		then Color.badText
		elseif state.status == "Approved" then Color.goodText
		elseif state.status == "Called" or state.status == "Inspected" then Color.warnText
		else Color.text

	local goal = state.mission.position
	if state.status == "Called" and state.station then
		local station = (workspace :: any).Map.Stations:FindFirstChild(state.station)
		local window = station and station:FindFirstChild("Window") :: BasePart?
		if window then
			goal = window.Position
			marker.Enabled = true
		end
	end
	markerPart.Position = goal + Vector3.new(0, 5, 0)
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

	markerPart = Instance.new("Part")
	markerPart.Name = "GoalMarker"
	markerPart.Anchored = true
	markerPart.CanCollide = false
	markerPart.CanQuery = false
	markerPart.Transparency = 1
	markerPart.Size = Vector3.one
	markerPart.Parent = workspace
	marker = new("BillboardGui", {
		Name = "Goal",
		Size = UDim2.fromOffset(150, 54),
		AlwaysOnTop = true,
		Adornee = markerPart,
		Enabled = false,
		ResetOnSpawn = false,
		Parent = Players.LocalPlayer:WaitForChild("PlayerGui"),
	})
	markerLabel = Kit.label("", 18, {
		Size = UDim2.new(1, 0, 0, 24),
		TextXAlignment = Enum.TextXAlignment.Center,
		FontFace = Kit.Font.bold,
		TextStrokeTransparency = 0.3,
		Parent = marker,
	})
	new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0, 38),
		Size = UDim2.fromOffset(16, 16),
		Rotation = 45,
		BackgroundColor3 = Color.amber,
		Parent = marker,
	})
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
			if state.untilTime then
				statusLabel.Text = statusText(state)
			end
			local character = Players.LocalPlayer.Character
			local head = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if marker.Enabled and head then
				-- 1 stud ≈ 0.28 m
				local meters = math.floor((markerPart.Position - head.Position).Magnitude * 0.28)
				markerLabel.Text = meters .. " m"
			end
		end
	end)
end

return TravelerView
