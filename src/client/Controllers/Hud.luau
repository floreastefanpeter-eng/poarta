--!strict
-- Always visible: time, today's goal, money. Everything else (city, streak,
-- notices, posts) shows up when it matters and leaves again.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SocialService = game:GetService("SocialService")
local StarterGui = game:GetService("StarterGui")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.Config.GameConfig)
local Locale = require(Shared.Locale)
local Net = require(Shared.Net)
local Progression = require(Shared.Config.Progression)
local Kit = require(script.Parent.Parent.UI.Kit)
local Sounds = require(script.Parent.Parent.Sounds)
local Store = require(script.Parent.Parent.Store)
local Inspect = require(script.Parent.Inspect)

local new = Kit.new
local Color = Kit.Color

local Hud = {}
-- filled by the other controllers so the menu bar can open them
Hud.open = {} :: { [string]: () -> () }

local root: Frame
local barrier: Frame -- the time left, as a barrier arm across the top edge
local clockTime: TextLabel
local clockNote: TextLabel
local goalLabel: TextLabel
local cashLabel: TextLabel
local rankLabel: TextLabel
local rankBar: Frame
local streakLabel: TextLabel
local city: Frame
local menu: Frame
local posts: Frame
local low: Frame -- shade behind the posts and the traveler's status line
local notices: Frame
local banner: TextLabel
local health: Frame
local shownCash: number? = nil

local CITY = { "security", "economy", "health", "trust" }
local DANGER = 30

local function drawProfile()
	local profile = Store.profile
	if not profile then
		return
	end
	local before = shownCash
	shownCash = profile.cash
	cashLabel.Text = Locale.number(profile.cash) .. " ¤"
	if before and before ~= profile.cash then
		cashLabel.TextColor3 = if profile.cash > before then Color.goodText else Color.badText
		if profile.cash > before then
			Sounds.play("cash")
		end
		Kit.tween(cashLabel, 1.2, { TextColor3 = Color.text })
	end
	rankLabel.Text = Locale.t("rank." .. Progression.Ranks[profile.rank].id)
	Kit.tween(rankBar, 0.4, { Size = UDim2.fromScale(math.max(0.02, profile.progress), 1) })
end

-- The city only speaks up when something changed or is about to break.
local shownCity: { [string]: number } = {}
local cityUntil: { [string]: number } = {}

local function drawCity()
	local state = Store.city
	Kit.clear(city)
	if not state then
		return
	end
	for index, stat in CITY do
		local value = math.floor(state.stats[stat] or 0)
		local before = shownCity[stat] or value
		if before ~= value then
			cityUntil[stat] = os.clock() + 6
			task.delay(6.1, drawCity)
		end
		shownCity[stat] = value
		local low = value < DANGER
		if low or (cityUntil[stat] or 0) > os.clock() then
			local color = if low then Color.badText elseif value < 50 then Color.warnText else Color.goodText
			local row = new("Frame", {
				Name = stat,
				Size = UDim2.new(1, 0, 0, 26),
				BackgroundColor3 = Color.ink,
				BackgroundTransparency = 0.14,
				LayoutOrder = index,
				Parent = city,
			}, { Kit.corner(12), Kit.pad(12, 0) })
			Kit.label(Locale.t("city." .. stat), 15, {
				Size = UDim2.new(1, -96, 1, 0),
				TextXAlignment = Enum.TextXAlignment.Right,
				Parent = row,
			})
			new("Frame", {
				AnchorPoint = Vector2.new(1, 0.5),
				Position = UDim2.fromScale(1, 0.5),
				Size = UDim2.fromOffset(86, 6),
				BackgroundColor3 = Color.line,
				Parent = row,
			}, {
				Kit.corner(3),
				new("Frame", { Size = UDim2.fromScale(value / 100, 1), BackgroundColor3 = color }, { Kit.corner(3) }),
			})
		end
	end
end

local function drawPhase()
	local phase = Store.phase
	if not phase then
		return
	end
	local shift = phase.phase == "Shift"
	clockNote.Text = if shift
		then Locale.f("ui.day", { n = phase.day }) .. (if phase.night then "  ·  " .. Locale.t("ui.night") else "")
		else Locale.t("phase." .. phase.phase)
	barrier.Visible = shift
end

local shownChance: number? = nil

-- The one thing worth working for: the guard's goal, the traveler's chance.
local function drawGoal()
	local goal = Store.goal
	local phase = Store.phase
	if Store.role() == "Traveler" then
		local chance = Store.chance()
		local before = shownChance
		shownChance = chance
		goalLabel.Visible = chance ~= nil and phase ~= nil and phase.phase == "Shift"
		if chance then
			goalLabel.Text = Locale.f("draw.hud", { n = chance })
			goalLabel.TextColor3 = Color.text
			if before and chance > before then
				goalLabel.TextColor3 = Color.goodText
				Kit.tween(goalLabel, 2, { TextColor3 = Color.text })
			end
		end
		return
	end
	goalLabel.Visible = goal ~= nil and phase ~= nil and phase.phase == "Shift"
	if goal then
		goalLabel.Text = if goal.done
			then "✓ " .. Locale.f("goal." .. goal.id, { n = goal.target })
			else `{Locale.f("goal." .. goal.id, { n = goal.target })}  {goal.progress}/{goal.target}`
		goalLabel.TextColor3 = if goal.done then Color.goodText else Color.text
	end
end

local function drawStreak()
	local streak = Players.LocalPlayer:GetAttribute("Streak")
	local value = if typeof(streak) == "number" then streak else 0
	streakLabel.Visible = value >= 2
	streakLabel.Text = "×" .. value
	if value >= 2 then
		streakLabel.TextSize = 38
		Kit.tween(streakLabel, 0.25, { TextSize = 28 })
	end
end

-- ── Menu: plain words, a dot when there is something new ────────────────────

local function shopHasNews(): boolean
	local profile = Store.profile
	if profile then
		for id, item in Progression.Items do
			if not profile.items[id] and profile.rank >= item.rank and profile.cash >= item.price then
				return true
			end
		end
	end
	return false
end

local function dailyOpen(): boolean
	local profile = Store.profile
	return profile ~= nil and profile.daily.day ~= math.floor(workspace:GetServerTimeNow() / 86400)
end

local lastMenu = ""

-- Friends make this game: they are the ones worth fooling. Roblox shows its own
-- window with the player's friends; nobody is ever invited without it.
local invitable = false

function Hud.canInvite(): boolean
	return invitable
end

function Hud.invite()
	pcall(function()
		SocialService:PromptGameInvite(Players.LocalPlayer)
	end)
end

local SPEAKER = { all = "🔊", effects = "🔉", off = "🔇" }

local function nextSound()
	local profile = Store.profile
	local current = if profile then profile.settings.sound or "all" else "all"
	local index = table.find(Sounds.MODES, current) or 1
	local mode = Sounds.MODES[index % #Sounds.MODES + 1]
	Sounds.setMode(mode) -- at once; the server only remembers it
	Net.fire("SetSetting", "sound", mode)
	Hud.notice(Locale.t("ui.sound." .. mode), "good")
end

local function drawMenu()
	local daily = Store.daily ~= nil and (Store.daily.stage == "Playing" or Store.daily.stage == "Verdict")
	local post = Store.station() ~= nil
	local free = not post and not daily
	local shopNews, dailyNews = free and shopHasNews(), free and dailyOpen()
	local sound = if Store.profile then Store.profile.settings.sound or "all" else "all"
	local signature = `{daily}{post}{shopNews}{dailyNews}{sound}{invitable}`
	if signature == lastMenu then
		return
	end
	lastMenu = signature
	Kit.clear(menu)
	Kit.link(Locale.t("ui.rules"), { LayoutOrder = 1, Parent = menu }, false, function()
		Inspect.toggleOrders()
	end)
	if free then
		Kit.link(Locale.t("ui.shop"), { LayoutOrder = 2, Parent = menu }, shopNews, function()
			Hud.open.Shop()
		end)
		Kit.link(Locale.t("ui.daily"), { LayoutOrder = 3, Parent = menu }, dailyNews, function()
			Hud.open.Daily()
		end)
	elseif daily then
		Kit.link(Locale.t("daily.quit"), { LayoutOrder = 2, Parent = menu }, false, function()
			Net.fire("Daily", "Quit")
		end)
	else
		Kit.link(Locale.t("ui.leave"), { LayoutOrder = 2, Parent = menu }, false, function()
			Net.fire("LeaveStation")
		end)
	end
	if free and invitable then
		Kit.link(Locale.t("ui.invite"), { LayoutOrder = 8, Parent = menu }, false, Hud.invite)
	end
	Kit.link(SPEAKER[sound] or SPEAKER.all, { Name = "Sound", LayoutOrder = 9, Parent = menu }, false, nextSound)
end

-- ── Posts (guard) and lines (traveler) ──────────────────────────────────────

local stationFolder: Instance? = nil

local function drawPosts()
	Kit.clear(posts)
	local phase = Store.phase
	local role = Store.role()
	local traveler = Store.traveler
	local folder = stationFolder
	posts.Visible = false
	if not phase or not folder or Store.case ~= nil then
		return
	end
	local guard = role == "Guard"
		and Store.station() == nil
		and not Store.drawing()
		and (phase.phase == "Shift" or phase.phase == "Briefing")
	local line = role == "Traveler"
		and phase.phase == "Shift"
		and traveler ~= nil
		and traveler.status == "Outside"
		and traveler.untilTime == nil
	if not guard and not line then
		return
	end
	posts.Visible = true
	Kit.label(Locale.t(if guard then "ui.openPost" else "ui.joinLine"), 24, {
		Size = UDim2.fromOffset(300, 32),
		TextXAlignment = Enum.TextXAlignment.Center,
		FontFace = Kit.Font.title,
		LayoutOrder = 1,
		Parent = posts,
	})
	local row = new("Frame", {
		Size = UDim2.fromOffset(0, 62),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundTransparency = 1,
		LayoutOrder = 2,
		Parent = posts,
	}, { Kit.list(8, true, "Center") })
	for index, id in { "BoothA", "BoothB", "VehicleA" } do
		local station = folder:FindFirstChild(id)
		if station and (guard or station:GetAttribute("Kind") == "Pedestrian") then
			local open = station:GetAttribute("Open") == true
			local occupied = station:GetAttribute("OperatorId") ~= nil
			local usable = if guard then not occupied else open
			local detail = if guard
				then (if occupied then tostring(station:GetAttribute("OperatorName")) else Locale.t("ui.closed"))
				else (if open
					then Locale.f("ui.waitingCount", { n = station:GetAttribute("Waiting") :: number })
					else Locale.t("ui.closed"))
			local button = Kit.button("", {
				Size = UDim2.fromOffset(164, 62),
				LayoutOrder = index,
				Parent = row,
			}, { color = if usable then Color.amber else Color.panel }, function()
				Net.fire(if guard then "Operate" else "JoinQueue", id)
			end)
			local ink = if usable then Color.ink else Color.text
			Kit.label(Locale.t("ui." .. id), 24, {
				Position = UDim2.fromOffset(0, 6),
				Size = UDim2.new(1, 0, 0, 30),
				FontFace = Kit.Font.title,
				TextXAlignment = Enum.TextXAlignment.Center,
				TextColor3 = ink,
				Parent = button,
			})
			Kit.label(detail, 15, {
				Position = UDim2.fromOffset(4, 35),
				Size = UDim2.new(1, -8, 0, 20),
				TextTruncate = Enum.TextTruncate.AtEnd,
				TextXAlignment = Enum.TextXAlignment.Center,
				TextColor3 = ink,
				Parent = button,
			})
			Kit.setButton(button, usable)
		end
	end
end

-- ── Notices ─────────────────────────────────────────────────────────────────

local TONES: { [string]: Color3 } = { good = Color.goodText, bad = Color.badText, warn = Color.warnText }
local order = 0

function Hud.notice(text: string, tone: string)
	order += 1
	local card: Frame = new("CanvasGroup", {
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = Color.ink,
		BackgroundTransparency = 0.06,
		GroupTransparency = 1,
		LayoutOrder = order,
		Parent = notices,
	}, {
		Kit.corner(12),
		new("Frame", {
			Size = UDim2.new(0, 6, 1, 0),
			BackgroundColor3 = TONES[tone] or Color.text,
		}),
		new("Frame", {
			Size = UDim2.new(1, 0, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			BackgroundTransparency = 1,
		}, { Kit.pad(18, 9), Kit.paragraph(text, 16) }),
	})
	Kit.tween(card, 0.18, { GroupTransparency = 0 })
	-- two at most: older ones make room
	local cards = {}
	for _, child in notices:GetChildren() do
		if child:IsA("CanvasGroup") then
			table.insert(cards, child)
		end
	end
	table.sort(cards, function(a: any, b: any)
		return a.LayoutOrder < b.LayoutOrder
	end)
	for index = 1, #cards - 2 do
		cards[index]:Destroy()
	end
	task.delay(4.5, function()
		if card.Parent then
			Kit.tween(card, 0.3, { GroupTransparency = 1 }).Completed:Wait()
			card:Destroy()
		end
	end)
end

-- Big words across the screen for a new phase or an alarm.
function Hud.banner(text: string, color: Color3?)
	if Store.phase and Store.phase.phase == "Report" then
		return -- it is in the newspaper already
	end
	if Store.case then
		-- somebody is standing at the window: keep the view clear
		Hud.notice(text, "bad")
		return
	end
	banner.Text = text
	banner.TextColor3 = color or Color.text
	banner.TextTransparency = 1
	banner.TextStrokeTransparency = 1
	Kit.tween(banner, 0.25, { TextTransparency = 0, TextStrokeTransparency = 0.5 })
	task.delay(3, function()
		if banner.Text == text then
			Kit.tween(banner, 0.5, { TextTransparency = 1, TextStrokeTransparency = 1 })
		end
	end)
end

local function build()
	local _, frame = Kit.screen("Hud", 5)
	root = frame
	Kit.scrim(root, "Top", 110, 0.35)
	low = Kit.scrim(root, "Bottom", 200, 0.3)

	barrier = new("Frame", {
		Name = "Barrier",
		Size = UDim2.new(1, 0, 0, 5),
		BackgroundTransparency = 1,
		ClipsDescendants = true,
		Visible = false,
		Parent = root,
	})
	for index = 0, 27 do
		new("Frame", {
			Position = UDim2.fromOffset(index * 60, 0),
			Size = UDim2.new(0, 60, 1, 0),
			BackgroundColor3 = if index % 2 == 0 then Color.bad else Color.text,
			Parent = barrier,
		})
	end

	-- time, top left
	local clock = new("Frame", {
		Position = UDim2.fromOffset(12, 10),
		Size = UDim2.fromOffset(330, 74),
		BackgroundTransparency = 1,
		Parent = root,
	}, { Kit.list(5) })
	local time = new("Frame", {
		Size = UDim2.fromOffset(0, 40),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundColor3 = Color.ink,
		BackgroundTransparency = 0.14,
		LayoutOrder = 1,
		Parent = clock,
	}, { Kit.corner(14), Kit.pad(14, 0), Kit.list(8, true, "Left", "Center") })
	clockTime = Kit.label("0:00", 28, {
		Size = UDim2.fromOffset(56, 40),
		FontFace = Kit.Font.title,
		LayoutOrder = 1,
		Parent = time,
	})
	clockNote = Kit.label("", 16, {
		Size = UDim2.fromOffset(0, 40),
		AutomaticSize = Enum.AutomaticSize.X,
		LayoutOrder = 2,
		Parent = time,
	})
	goalLabel = Kit.chip(
		Kit.label("", 16, {
			Name = "Goal",
			Size = UDim2.fromOffset(0, 28),
			FontFace = Kit.Font.bold,
			LayoutOrder = 2,
			Visible = false,
			Parent = clock,
		}),
		12
	)

	-- money and rank, top right
	local wallet = new("Frame", {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -14, 0, 10),
		Size = UDim2.fromOffset(152, 68),
		BackgroundColor3 = Color.ink,
		BackgroundTransparency = 0.14,
		Parent = root,
	}, { Kit.corner(16) })
	cashLabel = Kit.label("0 ¤", 28, {
		Position = UDim2.fromOffset(14, 3),
		Size = UDim2.new(1, -28, 0, 36),
		FontFace = Kit.Font.title,
		TextXAlignment = Enum.TextXAlignment.Right,
		Parent = wallet,
	})
	rankLabel = Kit.label("", 15, {
		Position = UDim2.fromOffset(14, 36),
		Size = UDim2.new(1, -28, 0, 18),
		TextXAlignment = Enum.TextXAlignment.Right,
		Parent = wallet,
	})
	local track = new("Frame", {
		Position = UDim2.new(0, 14, 1, -10),
		Size = UDim2.new(1, -28, 0, 5),
		BackgroundColor3 = Color.line,
		Parent = wallet,
	}, { Kit.corner(3) })
	rankBar = new(
		"Frame",
		{ Size = UDim2.fromScale(0, 1), BackgroundColor3 = Color.amber, Parent = track },
		{ Kit.corner(3) }
	)
	streakLabel = Kit.chip(
		Kit.label("", 28, {
			Name = "Streak",
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -174, 0, 10),
			Size = UDim2.fromOffset(0, 40),
			FontFace = Kit.Font.title,
			TextColor3 = Color.ink,
			TextXAlignment = Enum.TextXAlignment.Center,
			Visible = false,
			Parent = root,
		}),
		12
	)
	streakLabel.BackgroundColor3 = Color.amber
	streakLabel.BackgroundTransparency = 0
	city = new("Frame", {
		Name = "City",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -14, 0, 84),
		Size = UDim2.fromOffset(206, 116),
		BackgroundTransparency = 1,
		Parent = root,
	}, { Kit.list(3) })

	menu = new("Frame", {
		Name = "Menu",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 30, 0, 10), -- the clock is wider than the wallet
		Size = UDim2.fromOffset(0, 40),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundColor3 = Color.ink,
		BackgroundTransparency = 0.14,
		Parent = root,
	}, { Kit.corner(14), Kit.pad(6, 0), Kit.list(4, true, "Center") })
	posts = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -72),
		Size = UDim2.fromOffset(0, 124),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundColor3 = Color.ink,
		BackgroundTransparency = 0.14,
		Visible = false,
		Parent = root,
	}, { Kit.corner(20), Kit.pad(16, 10), Kit.list(6, false, "Center") })

	Kit.onRescale(function()
		clock.Position = UDim2.fromOffset(Kit.topLeft(), 10)
	end)

	-- only while hurt
	health = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -170),
		Size = UDim2.fromOffset(260, 12),
		BackgroundColor3 = Color.ink,
		BackgroundTransparency = 0.3,
		Visible = false,
		Parent = root,
	}, {
		Kit.corner(6),
		new(
			"Frame",
			{ Name = "Fill", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color.badText },
			{ Kit.corner(6) }
		),
	})

	-- notices sit above every other screen
	local _, top = Kit.screen("Notices", 60)
	notices = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 60),
		Size = UDim2.fromOffset(400, 200),
		BackgroundTransparency = 1,
		Parent = top,
	}, { Kit.list(6, false, "Center") })
	banner = Kit.label("", 44, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.42),
		Size = UDim2.new(0.9, 0, 0, 60),
		TextXAlignment = Enum.TextXAlignment.Center,
		FontFace = Kit.Font.title,
		TextTransparency = 1,
		TextStrokeTransparency = 1,
		Parent = top,
	})
end

local function watchHealth(character: Model)
	local humanoid = character:WaitForChild("Humanoid", 10) :: Humanoid?
	if humanoid then
		local function update()
			local share = math.clamp(humanoid.Health / math.max(1, humanoid.MaxHealth), 0, 1)
			health.Visible = share < 0.99
			Kit.tween(health:FindFirstChild("Fill") :: Frame, 0.15, { Size = UDim2.fromScale(share, 1) })
		end
		humanoid.HealthChanged:Connect(update)
		update()
	end
end

-- Roblox's own player list would tell the guards who is a traveler.
local function hideCoreGui()
	for _, kind in { Enum.CoreGuiType.PlayerList, Enum.CoreGuiType.Health, Enum.CoreGuiType.EmotesMenu } do
		StarterGui:SetCoreGuiEnabled(kind, false)
	end
end

-- At the booth the middle belongs to the traveler: notices step aside.
local function placeNotices()
	local side = Store.station() ~= nil
	notices.AnchorPoint = Vector2.new(if side then 1 else 0.5, 0)
	notices.Position = if side then UDim2.new(1, -14, 0, 86) else UDim2.new(0.5, 0, 0, 60)
	notices.Size = UDim2.fromOffset(if side then 330 else 400, 200)
	low.Visible = not side and not Store.drawing()
	-- a traveler's papers hang in the same corner
	local reading = Store.traveler ~= nil
		and Store.role() == "Traveler"
		and (Store.phase ~= nil and Store.phase.phase == "Shift")
		and table.find({ "Outside", "Queued", "Called" }, Store.traveler.status) ~= nil
	city.Visible = (not side or Store.case == nil) and not reading
end

local function redrawAll()
	drawPhase()
	drawGoal()
	drawStreak()
	placeNotices()
	drawProfile()
	drawCity()
	drawMenu()
	drawPosts()
end

function Hud.start()
	build()
	hideCoreGui()
	local player = Players.LocalPlayer
	if player.Character then
		task.spawn(watchHealth, player.Character)
	end
	player.CharacterAdded:Connect(watchHealth)
	Store.on({ "station" }, function()
		StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, Store.station() == nil)
	end)
	Store.on({ "profile" }, function()
		drawProfile()
		drawMenu()
	end)
	Store.on({ "goal", "phase", "odds", "role" }, function()
		drawGoal()
		placeNotices()
	end)
	player:GetAttributeChangedSignal("Streak"):Connect(drawStreak)
	Store.on({ "city" }, drawCity)
	Store.on({ "phase" }, function()
		drawPhase()
		drawPosts()
		local phase = Store.phase
		if phase and phase.phase == "Report" then
			banner.Text = ""
		end
		if phase and phase.phase == "Briefing" then
			-- first the draw (see Menus), then the day
			task.delay(GameConfig.Roles.DrawSeconds + 0.5, function()
				if Store.phase ~= phase then
					return
				end
				drawPosts()
				Hud.banner(
					Locale.f("ui.day", { n = phase.day })
						.. (if phase.night then "  ·  " .. Locale.t("ui.night") else ""),
					Color.amber
				)
				if Store.role() == "Guard" then
					Inspect.toggleOrders(true)
				end
			end)
		elseif phase and phase.phase == "Shift" then
			Inspect.toggleOrders(false)
			Sounds.play("next")
		end
	end)
	Store.on({ "role", "station", "case", "traveler", "daily" }, function()
		placeNotices()
		drawMenu()
		drawPosts()
	end)
	Net.listen("Notice", function(key: string, tone: string, params: any)
		Hud.notice(Locale.t(key, params), tone)
		Sounds.play(if tone == "good" then "good" elseif tone == "bad" then "bad" else "click")
	end)

	task.spawn(function()
		local folder = workspace:WaitForChild("Map"):WaitForChild("Stations")
		stationFolder = folder
		for _, station in folder:GetChildren() do
			for _, name in { "Open", "OperatorId", "Waiting" } do
				station:GetAttributeChangedSignal(name):Connect(drawPosts)
			end
		end
		drawPosts()
	end)

	-- some accounts may not send invitations; then there is no button
	task.spawn(function()
		local ok, can = pcall(function()
			return SocialService:CanSendGameInviteAsync(player)
		end)
		invitable = ok and can == true
		drawMenu()
		Store.Changed:fire("invite")
	end)

	local last = -1
	RunService.Heartbeat:Connect(function()
		local left = Store.secondsLeft()
		local seconds = math.ceil(left)
		if seconds ~= last then
			last = seconds
			clockTime.Text = string.format("%d:%02d", seconds // 60, seconds % 60)
			local ending = seconds <= 15 and barrier.Visible
			clockTime.TextColor3 = if ending then Color.badText else Color.text
			barrier.Size = UDim2.new(math.clamp(left / GameConfig.Phases.Shift, 0, 1), 0, 0, 5)
		end
	end)
	redrawAll()
end

return Hud
