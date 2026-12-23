--!strict
-- Screens between the action: choosing a side, the equipment shop, the
-- newspaper after the shift, and the daily challenge.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Players = game:GetService("Players")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Calendar = require(Shared.Util.Calendar)
local Locale = require(Shared.Locale)
local Net = require(Shared.Net)
local Progression = require(Shared.Config.Progression)
local Types = require(Shared.Types)
local Kit = require(script.Parent.Parent.UI.Kit)
local Sounds = require(script.Parent.Parent.Sounds)
local Store = require(script.Parent.Parent.Store)
local Hud = require(script.Parent.Hud)
local TravelerView = require(script.Parent.TravelerView)

local new = Kit.new
local Color = Kit.Color

local Menus = {}

local player = Players.LocalPlayer

-- ── Choosing a side ─────────────────────────────────────────────────────────

local roleGui: ScreenGui
local roleRoot: Frame

local function drawRoles()
	Kit.clear(roleRoot)
	local phase = Store.phase
	local daily = Store.daily ~= nil and Store.daily.stage ~= "Closed" and Store.daily.stage ~= "Board"
	roleGui.Enabled = phase ~= nil and phase.phase == "Intermission" and not daily
	if not roleGui.Enabled then
		return
	end
	local holder = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -30),
		Size = UDim2.fromOffset(620, 186),
		BackgroundTransparency = 1,
		Parent = roleRoot,
	})
	Kit.label(Locale.t("ui.chooseRole"), 24, {
		Size = UDim2.new(1, 0, 0, 32),
		FontFace = Kit.Font.title,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextStrokeTransparency = 0.5,
		Parent = holder,
	})
	local wish = player:GetAttribute("Wish")
	for index, entry in
		{
			{ "Guard", "ui.guard", Color3.fromRGB(44, 66, 102) },
			{ "Traveler", "ui.traveler", Color3.fromRGB(122, 76, 36) },
		}
	do
		local role = entry[1] :: string
		local key = entry[2] :: string
		local chosen = wish == role
		local button = Kit.button("", {
			Position = UDim2.new((index - 1) * 0.5, if index == 1 then 0 else 6, 0, 42),
			Size = UDim2.new(0.5, -6, 0, 140),
			Parent = holder,
		}, { color = entry[3] :: Color3, radius = 10 }, function()
			Net.fire("SetRole", role)
		end)
		if chosen then
			Kit.stroke(Color.amber, 3).Parent = button
		end
		Kit.label(Locale.t(key), 34, {
			Position = UDim2.fromOffset(20, 14),
			Size = UDim2.new(1, -40, 0, 42),
			FontFace = Kit.Font.title,
			Parent = button,
		})
		Kit.paragraph(Locale.t(key .. ".desc"), 17, {
			Position = UDim2.fromOffset(20, 60),
			Size = UDim2.new(1, -40, 0, 0),
			Parent = button,
		})
		if chosen then
			Kit.label(Locale.t("ui.chosen"), 15, {
				AnchorPoint = Vector2.new(1, 0),
				Position = UDim2.new(1, -18, 0, 22),
				Size = UDim2.fromOffset(90, 20),
				TextXAlignment = Enum.TextXAlignment.Right,
				TextColor3 = Color.amber,
				FontFace = Kit.Font.bold,
				Parent = button,
			})
		end
	end
end

-- ── Shop ────────────────────────────────────────────────────────────────────

local shopGui: ScreenGui
local shopBody: Frame
local shopTitle: TextLabel

local function drawShop()
	local profile = Store.profile
	if not shopGui.Enabled or not profile then
		return
	end
	shopTitle.Text = Locale.t("shop.title") .. "  ·  " .. Locale.number(profile.cash) .. " ¤"
	local old = shopBody:FindFirstChildOfClass("ScrollingFrame")
	local keep = if old then old.CanvasPosition else Vector2.zero
	Kit.clear(shopBody)
	local list = Kit.scroll({ Size = UDim2.fromScale(1, 1), Parent = shopBody }, 8)
	for index, item in Progression.sortedItems() do
		local owned = profile.items[item.id] == true
		local locked = profile.rank < item.rank
		local row = new("Frame", {
			Size = UDim2.new(1, -10, 0, 66),
			BackgroundColor3 = Color.raised,
			LayoutOrder = index,
			Parent = list,
		}, { Kit.corner(8) })
		Kit.label(Locale.t("item." .. item.id), 20, {
			Position = UDim2.fromOffset(16, 8),
			Size = UDim2.new(1, -190, 0, 26),
			FontFace = Kit.Font.bold,
			Parent = row,
		})
		Kit.label(
			if locked and not owned
				then Locale.f("shop.needRank", { rank = Locale.t("rank." .. Progression.Ranks[item.rank].id) })
				else Locale.t("item." .. item.id .. ".desc"),
			15,
			{
				Position = UDim2.fromOffset(16, 34),
				Size = UDim2.new(1, -190, 0, 22),
				TextColor3 = if locked and not owned then Color.warnText else Color.muted,
				TextTruncate = Enum.TextTruncate.AtEnd,
				Parent = row,
			}
		)
		local style = item.kind == "Style"
		local worn = style and profile.equipped.Style == item.id
		local text = if not owned
			then Locale.number(item.price) .. " ¤"
			elseif worn then Locale.t("shop.wearing")
			elseif style then Locale.t("shop.wear")
			else Locale.t("shop.owned")
		local canBuy = not owned and not locked and profile.cash >= item.price
		local button = Kit.button(text, {
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -12, 0.5, 0),
			Size = UDim2.fromOffset(140, 44),
			Parent = row,
		}, {
			color = if canBuy then Color.amber else Color.panel,
			textColor = if canBuy then Color.ink else Color.text,
		}, function()
			if owned then
				Net.fire("Equip", if worn then "Standard" else item.id)
			else
				Net.fire("Buy", item.id)
			end
		end)
		Kit.setButton(button, canBuy or (owned and style))
	end
	list.CanvasPosition = keep
end

-- ── The newspaper ───────────────────────────────────────────────────────────

local reportGui: ScreenGui
local reportRoot: Frame

local function drawReport(report: Types.ShiftReport)
	Kit.clear(reportRoot)
	reportGui.Enabled = true
	Sounds.play(if report.failed then "bad" else "paper")
	local ink = Color.paperInk
	local guard = report.role == "Guard"

	new("TextButton", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color.ink,
		BackgroundTransparency = 0.35,
		Selectable = false,
		Parent = reportRoot,
	})
	local paper: Frame = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(820, 560),
		Rotation = -7,
		BackgroundColor3 = Color.paper,
		Parent = reportRoot,
	}, { new("UIScale", { Scale = 0.4 }) })
	Kit.tween(paper, 0.45, { Rotation = -0.6 }, Enum.EasingStyle.Back)
	Kit.tween(paper:FindFirstChildOfClass("UIScale") :: UIScale, 0.45, { Scale = 1 }, Enum.EasingStyle.Back)

	local function rule(y: number, thickness: number)
		new("Frame", {
			Position = UDim2.fromOffset(28, y),
			Size = UDim2.new(1, -56, 0, thickness),
			BackgroundColor3 = ink,
			Parent = paper,
		})
	end
	Kit.label(Locale.t("report.paper"), 42, {
		Position = UDim2.fromOffset(28, 12),
		Size = UDim2.new(1, -56, 0, 52),
		FontFace = Kit.Font.serif,
		TextColor3 = ink,
		TextXAlignment = Enum.TextXAlignment.Center,
		Parent = paper,
	})
	rule(66, 3)
	Kit.label(Locale.f("report.edition", { date = Calendar.format(Calendar.ofShift(report.day)) }), 14, {
		Position = UDim2.fromOffset(28, 71),
		Size = UDim2.new(1, -56, 0, 20),
		TextColor3 = ink,
		TextXAlignment = Enum.TextXAlignment.Center,
		FontFace = Kit.Font.serif,
		Parent = paper,
	})
	rule(94, 1)

	-- left: what happened in the city because of the gate
	local left: Frame = new("Frame", {
		Position = UDim2.fromOffset(28, 106),
		Size = UDim2.fromOffset(440, 380),
		BackgroundTransparency = 1,
		ClipsDescendants = true,
		Parent = paper,
	}, { Kit.list(12) })
	local first = report.headlines[1]
	local main = if report.failed
		then Locale.f("report.failed", { stat = Locale.t("city." .. Menus.lowest(report.city)) })
		elseif first then Locale.t(first.key, first.params)
		else Locale.t("headline.none")
	Kit.paragraph(main, 32, {
		FontFace = Kit.Font.serif,
		TextColor3 = if report.failed then Color.bad else ink,
		LayoutOrder = 1,
		Parent = left,
	})
	for index = if report.failed then 1 else 2, 4 do
		local headline = report.headlines[index]
		if headline then
			Kit.paragraph("▪ " .. Locale.t(headline.key, headline.params), 17, {
				FontFace = Kit.Font.serif,
				TextColor3 = ink,
				LayoutOrder = 1 + index,
				Parent = left,
			})
		end
	end
	if guard then
		Kit.label(
			Locale.t("report.mistakes"),
			17,
			{ FontFace = Kit.Font.bold, TextColor3 = Color.bad, LayoutOrder = 10, Parent = left }
		)
		if #report.mistakes == 0 then
			Kit.paragraph(Locale.t("report.noMistakes"), 16, { TextColor3 = ink, LayoutOrder = 11, Parent = left })
		end
		for index, mistake in report.mistakes do
			if index <= 3 then
				local reason = if mistake.problem then ": " .. TravelerView.problemText(mistake.problem) else ""
				Kit.paragraph(`{mistake.name} — {Locale.t("report.should." .. mistake.best)}{reason}`, 15, {
					TextColor3 = ink,
					LayoutOrder = 10 + index,
					Parent = left,
				})
			end
		end
	end

	-- right: the ledger
	new("Frame", {
		Position = UDim2.fromOffset(488, 108),
		Size = UDim2.fromOffset(1, 376),
		BackgroundColor3 = ink,
		Parent = paper,
	})
	local right: Frame = new("Frame", {
		Position = UDim2.fromOffset(508, 106),
		Size = UDim2.fromOffset(284, 380),
		BackgroundTransparency = 1,
		Parent = paper,
	}, { Kit.list(5) })
	local line = 0
	local function entry(key: string, value: string, color: Color3?)
		line += 1
		local row = new(
			"Frame",
			{ Size = UDim2.new(1, 0, 0, 26), BackgroundTransparency = 1, LayoutOrder = line, Parent = right }
		)
		Kit.label(Locale.t(key), 17, { Size = UDim2.new(0.62, 0, 1, 0), TextColor3 = ink, Parent = row })
		Kit.label(value, 19, {
			Position = UDim2.fromScale(0.62, 0),
			Size = UDim2.fromScale(0.38, 1),
			TextXAlignment = Enum.TextXAlignment.Right,
			TextColor3 = color or ink,
			FontFace = Kit.Font.typed,
			Parent = row,
		})
	end
	if guard then
		entry("report.processed", tostring(report.processed))
		entry("report.correct", tostring(report.correct), Color.good)
		entry("report.wrong", tostring(report.wrong), Color.bad)
		entry("report.streak", tostring(report.bestStreak))
		if report.fines > 0 then
			entry("report.fines", "-" .. Locale.number(report.fines) .. " ¤", Color.bad)
		end
		if report.bribes > 0 then
			entry("report.bribes", Locale.number(report.bribes) .. " ¤")
		end
	else
		entry("report.missions", tostring(report.missionsDone), Color.good)
	end
	entry("report.pay", Locale.number(report.cash) .. " ¤")
	entry("XP", "+" .. report.xp)
	if report.caughtBribes then
		Kit.paragraph(Locale.t("report.audit"), 15, { TextColor3 = Color.bad, LayoutOrder = 40, Parent = right })
	end
	if report.promoted then
		Kit.paragraph(
			Locale.f("report.promoted", { rank = Locale.t("rank." .. Progression.Ranks[report.promoted].id) }),
			21,
			{ TextColor3 = Color.good, FontFace = Kit.Font.bold, LayoutOrder = 41, Parent = right }
		)
	end
	if guard and report.processed > 0 then
		-- the grade is stamped on the page
		local good = report.grade == "S" or report.grade == "A" or report.grade == "B"
		local color = if good then Color.good else Color.bad
		local stamp = new("Frame", {
			AnchorPoint = Vector2.new(1, 1),
			Position = UDim2.new(1, -44, 1, -66),
			Size = UDim2.fromOffset(112, 112),
			Rotation = 14,
			BackgroundTransparency = 1,
			Parent = paper,
		}, {
			new("UICorner", { CornerRadius = UDim.new(1, 0) }),
			Kit.stroke(color, 5),
			new("UIScale", { Scale = 2.4 }),
			Kit.label(report.grade, 66, {
				Size = UDim2.fromScale(1, 1),
				TextXAlignment = Enum.TextXAlignment.Center,
				TextColor3 = color,
				FontFace = Kit.Font.title,
			}),
		})
		stamp.Visible = false
		task.delay(0.8, function()
			if stamp.Parent then
				stamp.Visible = true
				Sounds.play("stamp")
				Kit.tween(stamp:FindFirstChildOfClass("UIScale"), 0.16, { Scale = 1 })
			end
		end)
	end
	local close = Kit.button(Locale.t("ui.close"), {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -16),
		Size = UDim2.fromOffset(180, 42),
		Parent = paper,
	}, { color = ink, textColor = Color.paper }, function()
		reportGui.Enabled = false
	end)
	Kit.focus(close)
end

function Menus.lowest(city: { [string]: number }): string
	local name, value = "security", math.huge
	for _, stat in { "security", "economy", "health", "trust" } do
		if (city[stat] or 100) < value then
			name, value = stat, city[stat] or 100
		end
	end
	return name
end

-- ── Daily challenge ─────────────────────────────────────────────────────────

local dailyGui: ScreenGui
local dailyBody: Frame
local dailyTitle: TextLabel
local dailyBar: Frame
local dailyBarLabel: TextLabel
local verdictLabel: TextLabel

local function boardList(parent: Instance, rows: { { name: string, points: number } }, order: number)
	Kit.label(
		Locale.t("daily.board"),
		17,
		{ FontFace = Kit.Font.bold, TextColor3 = Color.amber, LayoutOrder = order, Parent = parent }
	)
	if #rows == 0 then
		Kit.label(
			Locale.t("daily.emptyBoard"),
			16,
			{ TextColor3 = Color.muted, LayoutOrder = order + 1, Parent = parent }
		)
	end
	for index, row in rows do
		local mine = row.name == player.Name
		Kit.label(`{index}.  {row.name}`, 17, {
			LayoutOrder = order + index,
			TextColor3 = if mine then Color.amber else Color.text,
			Parent = parent,
		})
		local label = parent:GetChildren()[#parent:GetChildren()] :: GuiObject
		Kit.label(tostring(row.points), 17, {
			TextXAlignment = Enum.TextXAlignment.Right,
			FontFace = Kit.Font.mono,
			Size = UDim2.fromScale(1, 1),
			Parent = label,
		})
	end
end

local function drawDaily()
	local state = Store.daily
	if not state then
		return
	end
	local stage = state.stage
	dailyBar.Visible = stage == "Playing" or stage == "Verdict"
	verdictLabel.Visible = stage == "Verdict"
	dailyTitle.Text = Locale.t("daily.title")
	if stage == "Playing" then
		dailyGui.Enabled = false
		dailyBarLabel.Text = Locale.f("daily.progress", { i = state.index, n = state.count })
			.. "  ·  "
			.. Locale.f("daily.points", { n = state.points })
	elseif stage == "Verdict" then
		local good = state.grade == "Correct"
		Sounds.play(if good then "good" else "bad")
		local text = if good
			then Locale.f("daily.right", { n = state.gained })
			elseif state.grade == "Partial" then Locale.f("daily.partial", { n = state.gained })
			else Locale.t("daily.wrong")
		if state.problem and not good then
			text ..= "\n" .. TravelerView.problemText(state.problem)
		end
		if state.percentApproved then
			text ..= "\n" .. Locale.f("daily.percent", { n = state.percentApproved })
		end
		verdictLabel.Text = text
		verdictLabel.TextColor3 = if good
			then Color.goodText
			elseif state.grade == "Partial" then Color.warnText
			else Color.badText
	elseif stage == "Closed" then
		dailyGui.Enabled = false
	else
		dailyGui.Enabled = true
		Kit.clear(dailyBody)
		local list = Kit.scroll({ Size = UDim2.new(1, 0, 1, -58), Parent = dailyBody }, 6)
		if stage == "Result" then
			Sounds.play("win")
			Kit.label(Locale.f("daily.points", { n = state.points }), 44, {
				FontFace = Kit.Font.title,
				TextColor3 = Color.amber,
				LayoutOrder = 1,
				Parent = list,
			})
			if not state.scored then
				Kit.label(Locale.t("daily.practice"), 15, { TextColor3 = Color.muted, LayoutOrder = 2, Parent = list })
			end
			local marks = ""
			for _, result in state.results do
				marks ..= if result.grade == "Correct"
					then "🟩"
					elseif result.grade == "Partial" then "🟨"
					else "🟥"
			end
			Kit.label(marks, 26, { LayoutOrder = 3, Parent = list })
		else
			Kit.paragraph(Locale.t("daily.intro"), 18, { LayoutOrder = 1, Parent = list })
		end
		boardList(list, state.board or {}, 10)
		Kit.button(Locale.t("daily.start"), {
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.fromScale(0, 1),
			Size = UDim2.new(1, 0, 0, 48),
			Parent = dailyBody,
		}, { color = Color.amber, textColor = Color.ink, size = 20 }, function()
			dailyGui.Enabled = false
			Net.fire("Daily", "Start")
		end)
	end
end

local function build()
	local _
	roleGui, roleRoot = Kit.screen("Roles", 12)
	roleGui.Enabled = false
	shopGui, shopBody, shopTitle = Kit.modal("Shop", "", Vector2.new(640, 520), function()
		shopGui.Enabled = false
	end)
	reportGui, reportRoot = Kit.screen("Report", 45)
	reportGui.Enabled = false
	dailyGui, dailyBody, dailyTitle = Kit.modal("Daily", "", Vector2.new(480, 500), function()
		dailyGui.Enabled = false
	end)
	local top: Frame
	_, top = Kit.screen("DailyBar", 14)
	dailyBar = new("Frame", {
		Size = UDim2.fromOffset(340, 38),
		BackgroundColor3 = Color.panel,
		Visible = false,
		Parent = top,
	}, { Kit.corner(8), Kit.stroke(Color.amber) })
	Kit.onRescale(function()
		dailyBar.Position = UDim2.fromOffset(Kit.topLeft() + 306, 8)
	end)
	dailyBarLabel = Kit.label("", 17, {
		Position = UDim2.fromOffset(14, 0),
		Size = UDim2.new(1, -130, 1, 0),
		FontFace = Kit.Font.bold,
		Parent = dailyBar,
	})
	local quit = Kit.button("", {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -6, 0.5, 0),
		Size = UDim2.fromOffset(104, 30),
		Parent = dailyBar,
	}, { size = 14 }, function()
		Net.fire("Daily", "Quit")
	end)
	Store.on({ "locale", "daily" }, function()
		quit.Text = Locale.t("daily.quit")
	end)
	verdictLabel = Kit.label("", 30, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.45),
		Size = UDim2.fromOffset(640, 150),
		FontFace = Kit.Font.title,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextStrokeTransparency = 0.4,
		Visible = false,
		Parent = top,
	})
end

function Menus.start()
	build()
	Hud.open.Shop = function()
		shopGui.Enabled = not shopGui.Enabled
		drawShop()
	end
	Hud.open.Daily = function()
		if dailyGui.Enabled then
			dailyGui.Enabled = false
		else
			Net.fire("Daily", "Board")
		end
	end
	Store.on({ "phase", "locale", "daily" }, drawRoles)
	player:GetAttributeChangedSignal("Wish"):Connect(drawRoles)
	Store.on({ "profile", "locale" }, drawShop)
	Store.on({ "daily", "locale" }, drawDaily)
	Store.on({ "phase" }, function()
		local phase = Store.phase
		if phase and phase.phase == "Briefing" then
			reportGui.Enabled = false
			shopGui.Enabled = false
		end
	end)
	Net.listen("Report", drawReport)
end

return Menus
