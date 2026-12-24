--!strict
-- Screens between the action: the draw of the guards, the equipment shop, the
-- newspaper after the shift, and the daily challenge.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Players = game:GetService("Players")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Calendar = require(Shared.Util.Calendar)
local GameConfig = require(Shared.Config.GameConfig)
local Locale = require(Shared.Locale)
local Net = require(Shared.Net)
local Progression = require(Shared.Config.Progression)
local Types = require(Shared.Types)
local Kit = require(script.Parent.Parent.UI.Kit)
local Portrait = require(script.Parent.Parent.UI.Portrait)
local Sounds = require(script.Parent.Parent.Sounds)
local Store = require(script.Parent.Parent.Store)
local Hud = require(script.Parent.Hud)
local TravelerView = require(script.Parent.TravelerView)

local new = Kit.new
local Color = Kit.Color

local Menus = {}

local player = Players.LocalPlayer

-- ── The draw ────────────────────────────────────────────────────────────────
-- Between shifts: everybody's chance to be a guard. Then a light runs over the
-- names and stops at the ones who got the job.

local roleGui: ScreenGui
local roleRoot: Frame

local LOOKS: { [string]: Types.Appearance } = {
	Guard = {
		skin = 2,
		hair = "Short",
		hairColor = 1,
		beard = "None",
		glasses = false,
		hat = "Cap",
		jacket = 1,
		pants = 1,
		shoes = 1,
		backpack = false,
		top = "Tee",
		print = "None",
		bottom = "Pants",
		face = "Tough",
	},
	Traveler = {
		skin = 3,
		hair = "Side",
		hairColor = 2,
		beard = "Full",
		glasses = true,
		hat = "Beanie",
		jacket = 4,
		pants = 1,
		shoes = 1,
		backpack = true,
		top = "Hoodie",
		print = "Bolt",
		bottom = "Joggers",
		face = "Smirk",
	},
}
local ROWS = 6
local drawToken = 0
local drawnPhase: Store.Phase? = nil

local function oddsRow(parent: Instance, order: number, row: any): Frame
	local mine = row.id == player.UserId
	local frame: Frame = new("Frame", {
		Name = "Row",
		Size = UDim2.new(1, 0, 0, 28),
		BackgroundColor3 = Color.amber,
		BackgroundTransparency = 1,
		LayoutOrder = order,
		Parent = parent,
	}, { Kit.corner(10) })
	local font = if mine then Kit.Font.bold else Kit.Font.body
	Kit.label(row.name, 17, {
		Name = "Player",
		Position = UDim2.fromOffset(10, 0),
		Size = UDim2.new(0.5, -10, 1, 0),
		FontFace = font,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Parent = frame,
	})
	new("Frame", {
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.new(0.5, -64, 0, 8),
		BackgroundColor3 = Color.line,
		Parent = frame,
	}, {
		Kit.corner(4),
		new("Frame", {
			Size = UDim2.fromScale(math.max(0.03, row.chance / 100), 1),
			BackgroundColor3 = if mine then Color.amber else Color.muted,
		}, { Kit.corner(4) }),
	})
	Kit.label(row.chance .. "%", 17, {
		Name = "Chance",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -10, 0, 0),
		Size = UDim2.new(0, 46, 1, 0),
		TextXAlignment = Enum.TextXAlignment.Right,
		FontFace = font,
		Parent = frame,
	})
	return frame
end

-- The rows that fit: the drawn guards, yourself, then the best chances.
local function visibleRows(odds: Store.Odds): { any }
	local list = table.clone(odds.rows)
	local function score(row: any): number
		return (if row.picked then 1000 else 0) + (if row.id == player.UserId then 500 else 0) + row.chance
	end
	table.sort(list, function(a: any, b: any)
		return score(a) > score(b)
	end)
	local shown = table.move(list, 1, math.min(ROWS, #list), 1, {})
	table.sort(shown, function(a: any, b: any)
		return if a.chance == b.chance then a.id < b.id else a.chance > b.chance
	end)
	return shown
end

local function light(row: Frame, on: boolean)
	row.BackgroundTransparency = if on then 0 else 1
	for _, name in { "Player", "Chance" } do
		(row:FindFirstChild(name) :: TextLabel).TextColor3 = if on then Color.ink else Color.text
	end
end

-- Left side: a big number while waiting, the face of your role afterwards.
local function drawMine(parent: Frame, odds: Store.Odds, role: string?)
	Kit.clear(parent)
	if role then
		local key = if role == "Guard" then "draw.guard" else "draw.traveler"
		local guard = role == "Guard"
		local ink = if guard then Color.ink else Color.text
		local card = new("Frame", {
			Name = role,
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = if guard then Color.amber else Color.panel,
			ClipsDescendants = true,
			Parent = parent,
		}, { Kit.corner(16) })
		Portrait.new(LOOKS[role], {
			AnchorPoint = Vector2.new(1, 1),
			Position = UDim2.new(1, -2, 1, 0),
			Size = UDim2.fromOffset(130, 158),
			BackgroundTransparency = 1,
			Parent = card,
		}, { angle = -14 })
		Kit.label(Locale.t(key), 32, {
			Position = UDim2.fromOffset(18, 14),
			Size = UDim2.new(1, -36, 0, 40),
			FontFace = Kit.Font.title,
			TextColor3 = ink,
			Parent = card,
		})
		Kit.paragraph(Locale.t(key .. ".desc"), 17, {
			Position = UDim2.fromOffset(18, 60),
			Size = UDim2.new(1, -150, 0, 0),
			TextColor3 = ink,
			Parent = card,
		})
		return
	end
	local chance = Store.chance()
	Kit.label((chance or 100) .. "%", 84, {
		Name = "Mine",
		Size = UDim2.new(1, 0, 0, 96),
		FontFace = Kit.Font.title,
		TextColor3 = Color.amber,
		Parent = parent,
	})
	Kit.label(Locale.t("draw.mine"), 19, {
		Position = UDim2.fromOffset(2, 94),
		Size = UDim2.new(1, 0, 0, 26),
		FontFace = Kit.Font.bold,
		Parent = parent,
	})
	Kit.label(Locale.t(if chance then "draw.up" else "draw.alone"), 16, {
		Position = UDim2.fromOffset(2, 128),
		TextColor3 = if chance then Color.goodText else Color.text,
		Parent = parent,
	})
	if chance then
		Kit.label(Locale.t("draw.down"), 16, {
			Position = UDim2.fromOffset(2, 150),
			TextColor3 = Color.badText,
			Parent = parent,
		})
	end
end

local function drawRoles()
	local phase = Store.phase
	local odds = Store.odds
	local daily = Store.daily ~= nil and Store.daily.stage ~= "Closed" and Store.daily.stage ~= "Board"
	local waiting = phase ~= nil and phase.phase == "Intermission"
	local drawing = phase ~= nil and phase.phase == "Briefing" and odds ~= nil and odds.drawn
	if phase and phase.phase == "Briefing" and drawnPhase == phase then
		return -- already running or over
	end
	drawnPhase = if drawing then phase else nil
	drawToken += 1
	local token = drawToken
	Kit.clear(roleRoot)
	roleGui.Enabled = odds ~= nil and (waiting or drawing) and not daily
	if not roleGui.Enabled or not odds then
		return
	end
	local alone = #odds.rows <= 1
	local holder = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -22),
		Size = UDim2.fromOffset(816, 270),
		BackgroundColor3 = Color.ink,
		BackgroundTransparency = 0.08,
		Parent = roleRoot,
	}, { Kit.corner(24), Kit.pad(28, 20) })
	Kit.label(Locale.t("draw.title"), 28, {
		Size = UDim2.new(1, 0, 0, 38),
		FontFace = Kit.Font.title,
		Parent = holder,
	})
	local left: Frame = new("Frame", {
		Position = UDim2.fromOffset(0, 48),
		Size = UDim2.fromOffset(360, 178),
		BackgroundTransparency = 1,
		Parent = holder,
	})
	drawMine(left, odds, nil)
	local right = new("Frame", {
		Name = "Odds",
		Position = UDim2.fromOffset(390, 48),
		Size = UDim2.fromOffset(370, 178),
		BackgroundTransparency = 1,
		Visible = not alone,
		Parent = holder,
	}, { Kit.list(2) })
	if alone and Hud.canInvite() then
		local company = new("Frame", {
			Name = "Company",
			Position = UDim2.fromOffset(390, 48),
			Size = UDim2.fromOffset(370, 178),
			BackgroundTransparency = 1,
			Parent = holder,
		})
		Kit.paragraph(Locale.t("draw.invite"), 19, {
			Position = UDim2.fromOffset(0, 18),
			Parent = company,
		})
		Kit.button(Locale.t("ui.inviteFriends"), {
			Name = "Invite",
			Position = UDim2.fromOffset(0, 84),
			Size = UDim2.fromOffset(240, 54),
			Parent = company,
		}, { color = Color.amber, textColor = Color.ink, size = 21 }, Hud.invite)
	end
	local rows = visibleRows(odds)
	local frames = {}
	for index, row in rows do
		frames[index] = oddsRow(right, index, row)
	end
	if not drawing then
		return
	end

	local mine = "Traveler"
	for _, row in odds.rows do
		if row.id == player.UserId and row.picked then
			mine = "Guard"
		end
	end
	task.spawn(function()
		-- the light slows down before it stops
		if not alone then
			local started = os.clock()
			local index = 0
			while os.clock() - started < 2.4 do
				index = index % #frames + 1
				for other, frame in frames do
					light(frame, other == index)
				end
				Sounds.play("click")
				task.wait(0.07 + 0.09 * (os.clock() - started))
				if token ~= drawToken then
					return
				end
			end
		end
		for index, row in rows do
			light(frames[index], row.picked)
		end
		drawMine(left, odds, mine)
		Kit.pop(left:FindFirstChild(mine) :: Frame)
		if mine == "Guard" then
			Kit.confetti(roleRoot)
		end
		Sounds.play(if mine == "Guard" then "win" else "stamp")
		task.wait(GameConfig.Roles.DrawSeconds - 2.4)
		if token == drawToken then
			roleGui.Enabled = false
		end
	end)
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
	local list = Kit.scroll({ Size = UDim2.fromScale(1, 1), Parent = shopBody }, 0)
	for index, item in Progression.sortedItems() do
		local owned = profile.items[item.id] == true
		local locked = profile.rank < item.rank
		local style = item.kind == "Style"
		local worn = style and profile.equipped.Style == item.id
		local canBuy = not owned and not locked and profile.cash >= item.price
		local row = new("Frame", {
			Name = item.id,
			Size = UDim2.new(1, -12, 0, 64),
			BackgroundTransparency = 1,
			LayoutOrder = index,
			Parent = list,
		})
		new("Frame", {
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.fromScale(0, 1),
			Size = UDim2.new(1, 0, 0, 1),
			BackgroundColor3 = Color.paperLine,
			Parent = row,
		})
		Kit.label(Locale.t("item." .. item.id), 20, {
			Position = UDim2.fromOffset(0, 9),
			Size = UDim2.new(1, -170, 0, 26),
			FontFace = Kit.Font.bold,
			TextColor3 = Color.paperInk,
			Parent = row,
		})
		Kit.label(
			if locked and not owned
				then Locale.f("shop.needRank", { rank = Locale.t("rank." .. Progression.Ranks[item.rank].id) })
				else Locale.t("item." .. item.id .. ".desc"),
			16,
			{
				Position = UDim2.fromOffset(0, 34),
				Size = UDim2.new(1, -170, 0, 22),
				TextColor3 = Color.paperMuted,
				TextTruncate = Enum.TextTruncate.AtEnd,
				Parent = row,
			}
		)
		local text = if not owned
			then Locale.number(item.price) .. " ¤"
			elseif worn then Locale.t("shop.wearing")
			elseif style then Locale.t("shop.wear")
			else Locale.t("shop.owned")
		-- only what can be pressed right now looks like a button
		local active = canBuy or (owned and style)
		local button = Kit.button(text, {
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, 0, 0.5, 0),
			Size = UDim2.fromOffset(148, 44),
			Parent = row,
		}, {
			color = if canBuy then Color.amber elseif active then Color.panel else Color.paper,
			textColor = if canBuy then Color.ink elseif active then Color.text else Color.paperMuted,
			size = 19,
		}, function()
			if owned then
				Net.fire("Equip", if worn then "Standard" else item.id)
			else
				Net.fire("Buy", item.id)
			end
		end)
		button:SetAttribute("Disabled", not active)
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
		BackgroundTransparency = 0.25,
		Selectable = false,
		Parent = reportRoot,
	})
	local paper: Frame = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(820, 520),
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
		Size = UDim2.fromOffset(440, 344),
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
		Size = UDim2.fromOffset(1, 338),
		BackgroundColor3 = ink,
		Parent = paper,
	})
	local right: Frame = new("Frame", {
		Position = UDim2.fromOffset(508, 106),
		Size = UDim2.fromOffset(284, 344),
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
		entry("report.correct", `{report.correct} / {report.processed}`, Color.good)
		entry("report.streak", tostring(report.bestStreak))
		if report.fines > 0 then
			entry("report.fines", "-" .. Locale.number(report.fines) .. " ¤", Color.bad)
		end
		if report.bribes > 0 then
			entry("report.bribes", Locale.number(report.bribes) .. " ¤")
		end
	else
		entry("report.missions", tostring(report.missionsDone), Color.good)
		local profile = Store.profile
		if profile and (profile.stats.bestHaul or 0) > 0 then
			entry("report.haul", Locale.number(profile.stats.bestHaul) .. " ¤")
		end
	end
	entry("report.pay", Locale.number(report.cash) .. " ¤")
	entry("XP", "+" .. report.xp)
	local chance = Store.chance()
	if chance then
		entry("report.chance", chance .. "%")
	end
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
local dailyBarLabel: TextLabel
local verdictLabel: TextLabel

local function boardList(parent: Instance, rows: { { name: string, points: number } }, order: number)
	Kit.label(
		Locale.t("daily.board"),
		17,
		{ FontFace = Kit.Font.bold, TextColor3 = Color.paperMuted, LayoutOrder = order, Parent = parent }
	)
	if #rows == 0 then
		Kit.label(
			Locale.t("daily.emptyBoard"),
			16,
			{ TextColor3 = Color.paperInk, LayoutOrder = order + 1, Parent = parent }
		)
	end
	for index, row in rows do
		local mine = row.name == player.Name
		Kit.label(`{index}.  {row.name}`, 17, {
			LayoutOrder = order + index,
			TextColor3 = Color.paperInk,
			FontFace = if mine then Kit.Font.bold else Kit.Font.body,
			Parent = parent,
		})
		local label = parent:GetChildren()[#parent:GetChildren()] :: GuiObject
		Kit.label(tostring(row.points), 17, {
			TextXAlignment = Enum.TextXAlignment.Right,
			FontFace = Kit.Font.typed,
			TextColor3 = Color.paperInk,
			Size = UDim2.new(1, -8, 1, 0),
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
	dailyBarLabel.Visible = stage == "Playing" or stage == "Verdict"
	verdictLabel.Visible = false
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
		verdictLabel.TextColor3 = if good then Color.good elseif state.grade == "Partial" then Color.warn else Color.bad
		-- first the stamp, then the truth
		task.delay(0.6, function()
			verdictLabel.Visible = Store.daily == state
			if verdictLabel.Visible then
				Kit.pop(verdictLabel)
			end
		end)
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
				TextColor3 = Color.paperInk,
				LayoutOrder = 1,
				Parent = list,
			})
			if not state.scored then
				Kit.label(
					Locale.t("daily.practice"),
					16,
					{ TextColor3 = Color.paperMuted, LayoutOrder = 2, Parent = list }
				)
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
			Kit.paragraph(Locale.t("daily.intro"), 18, { TextColor3 = Color.paperInk, LayoutOrder = 1, Parent = list })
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
	shopGui, shopBody, shopTitle = Kit.modal("Shop", "", Vector2.new(660, 500), function()
		shopGui.Enabled = false
	end)
	reportGui, reportRoot = Kit.screen("Report", 45)
	reportGui.Enabled = false
	dailyGui, dailyBody, dailyTitle = Kit.modal("Daily", "", Vector2.new(480, 480), function()
		dailyGui.Enabled = false
	end)
	local top: Frame
	_, top = Kit.screen("DailyBar", 14)
	dailyBarLabel = Kit.label("", 17, {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 56),
		Size = UDim2.fromOffset(400, 32),
		TextXAlignment = Enum.TextXAlignment.Center,
		TextColor3 = Color.warnText,
		FontFace = Kit.Font.bold,
		Visible = false,
		Parent = top,
	})
	Kit.chip(dailyBarLabel)
	verdictLabel = Kit.label("", 38, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.45),
		Size = UDim2.fromOffset(620, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 0,
		BackgroundColor3 = Color.paper,
		FontFace = Kit.Font.title,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Center,
		Visible = false,
		Parent = top,
	})
	Kit.corner(20).Parent = verdictLabel
	Kit.pad(24, 16).Parent = verdictLabel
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
	Store.on({ "phase", "daily", "odds", "invite" }, drawRoles)
	Store.on({ "profile" }, drawShop)
	Store.on({ "daily" }, drawDaily)
	Store.on({ "phase" }, function()
		local phase = Store.phase
		if phase and phase.phase == "Intermission" then
			reportGui.Enabled = false -- make room for the draw
		elseif phase and phase.phase == "Briefing" then
			reportGui.Enabled = false
			shopGui.Enabled = false
		end
	end)
	Net.listen("Report", drawReport)
end

return Menus
