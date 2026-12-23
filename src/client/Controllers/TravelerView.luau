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

local function drawCard(state: Store.TravelerState)
	Kit.clear(card)
	local mission = state.mission
	Kit.label(Locale.t("mission." .. mission.id .. ".title"), 24, {
		FontFace = Kit.Font.title,
		TextColor3 = Color.amber,
		LayoutOrder = 1,
		Parent = card,
	})
	Kit.paragraph(
		Locale.t("mission." .. mission.id .. ".brief", {
			contraband = { format = "contraband", value = state.contraband or "" },
		}),
		16,
		{ LayoutOrder = 2, Parent = card }
	)
	Kit.label(Locale.f("mission.goal", { place = Locale.t("destination." .. mission.destination) }), 16, {
		FontFace = Kit.Font.bold,
		LayoutOrder = 3,
		Parent = card,
	})
	Kit.label(Locale.t("mission.pay", { cash = { format = "cash", value = mission.pay } }), 16, {
		TextColor3 = Color.goodText,
		LayoutOrder = 4,
		Parent = card,
	})
	if #state.problems > 0 then
		Kit.label(Locale.t("mission.wrong"), 14, { TextColor3 = Color.muted, LayoutOrder = 5, Parent = card })
		for index, problem in state.problems do
			if index <= 3 then
				Kit.paragraph("• " .. TravelerView.problemText(problem), 15, {
					TextColor3 = Color.badText,
					LayoutOrder = 5 + index,
					Parent = card,
				})
			end
		end
	end
	if mission.id ~= "clean" then
		Kit.paragraph(Locale.t("mission.tip"), 14, { TextColor3 = Color.muted, LayoutOrder = 20, Parent = card })
	end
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
	if shownRun == nil or shownRun.name ~= state.documents[1].fields.name or shownRun.locale ~= Locale.get() then
		shownRun = { name = key[1].fields.name, locale = Locale.get() }
		drawCard(state)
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
	papersButton.Text = Locale.t("traveler.papers")
	papers.Visible = canRead and papersOpen and state.status ~= "Called"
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

local function ask(topic: string?, options: { Types.FieldValue }?, seconds: number?)
	Kit.clear(question)
	question.Visible = topic ~= nil
	if not topic or not options then
		return
	end
	Sounds.play("next")
	Kit.label(Locale.t("question." .. topic), 26, {
		FontFace = Kit.Font.title,
		TextXAlignment = Enum.TextXAlignment.Center,
		LayoutOrder = 1,
		Parent = question,
	})
	Kit.label(Locale.t("traveler.answerNow"), 15, {
		TextColor3 = Color.muted,
		TextXAlignment = Enum.TextXAlignment.Center,
		LayoutOrder = 2,
		Parent = question,
	})
	local first: TextButton? = nil
	for index, option in options do
		local button = Kit.button(Locale.value((ANSWER_FORMATS :: any)[topic], option), {
			Size = UDim2.new(1, 0, 0, 52),
			LayoutOrder = 2 + index,
			Parent = question,
		}, { size = 21 }, function()
			Net.fire("AnswerQuestion", index)
			ask(nil)
		end)
		first = first or button
	end
	local bar = new("Frame", {
		Size = UDim2.new(1, 0, 0, 5),
		BackgroundColor3 = Color.amber,
		LayoutOrder = 10,
		Parent = question,
	}, { Kit.corner(3) })
	Kit.tween(bar, seconds or 8, { Size = UDim2.new(0, 0, 0, 5) }, Enum.EasingStyle.Linear)
	if first then
		Kit.focus(first)
	end
end

local function build()
	local root: Frame
	gui, root = Kit.screen("Traveler", 8)
	gui.Enabled = false
	card = new("Frame", {
		Position = UDim2.fromOffset(12, 108),
		Size = UDim2.fromOffset(300, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = Color.panel,
		BackgroundTransparency = 0.08,
		Parent = root,
	}, { Kit.corner(8), Kit.pad(14, 12), Kit.list(6) })
	statusLabel = Kit.label("", 21, {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -34),
		Size = UDim2.fromOffset(620, 30),
		TextXAlignment = Enum.TextXAlignment.Center,
		FontFace = Kit.Font.bold,
		TextStrokeTransparency = 0.45,
		Parent = root,
	})
	papersButton = Kit.button("", {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -12, 0, 108),
		Size = UDim2.fromOffset(150, 38),
		Parent = root,
	}, { color = Color.panel }, function()
		papersOpen = not papersOpen
		refresh()
	end)
	papers = new("ScrollingFrame", {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -12, 0, 152),
		Size = UDim2.new(0, 252, 1, -290),
		BackgroundColor3 = Color.ink,
		BackgroundTransparency = 0.45,
		ScrollBarThickness = 5,
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		Parent = root,
	}, { Kit.list(10), Kit.pad(8, 8), Kit.corner(8) })

	local _, top = Kit.screen("Question", 40)
	question = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.56),
		Size = UDim2.fromOffset(420, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = Color.panel,
		Visible = false,
		Parent = top,
	}, { Kit.corner(10), Kit.stroke(Color.amber, 2), Kit.pad(18, 16), Kit.list(8) })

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
	Store.on({ "traveler", "role", "phase", "locale", "case" }, refresh)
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
