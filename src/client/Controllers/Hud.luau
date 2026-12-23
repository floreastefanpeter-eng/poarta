--!strict
-- Always visible: the clock of the shift, money and rank, the city meters,
-- notices, and the buttons that matter for the current role.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")

local Shared = ReplicatedStorage:WaitForChild("Shared")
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
local clockTitle: TextLabel
local clockTime: TextLabel
local dayLabel: TextLabel
local cashLabel: TextLabel
local rankLabel: TextLabel
local rankBar: Frame
local meters: Frame
local menu: Frame
local posts: Frame
local notices: Frame
local banner: TextLabel
local health: Frame
local shownCash: number? = nil

local CITY = { "security", "economy", "health", "trust" }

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
		Kit.tween(cashLabel, 1.2, { TextColor3 = Color.text })
	end
	rankLabel.Text = Locale.t("rank." .. Progression.Ranks[profile.rank].id)
	Kit.tween(rankBar, 0.4, { Size = UDim2.fromScale(math.max(0.02, profile.progress), 1) })
end

local function drawCity()
	local city = Store.city
	if not city then
		return
	end
	for _, stat in CITY do
		local row = meters:FindFirstChild(stat)
		local value = city.stats[stat] or 0
		if row then
			local label = row:FindFirstChild("Label") :: TextLabel
			label.Text = Locale.t("city." .. stat)
			local fill = (row:FindFirstChild("Track") :: Frame):FindFirstChild("Fill") :: Frame
			Kit.tween(fill, 0.5, {
				Size = UDim2.fromScale(value / 100, 1),
				BackgroundColor3 = if value < 25
					then Color.badText
					elseif value < 50 then Color.amber
					else Color.goodText,
			})
		end
	end
end

local function drawPhase()
	local phase = Store.phase
	if not phase then
		return
	end
	clockTitle.Text = Locale.t("phase." .. phase.phase)
	dayLabel.Text = Locale.f("ui.day", { n = phase.day })
		.. (if phase.night then "  ·  " .. Locale.t("ui.night") else "")
end

-- ── Menu bar ────────────────────────────────────────────────────────────────

local function drawMenu()
	Kit.clear(menu)
	local function item(order: number, label: string, action: () -> ())
		Kit.button(label, {
			Size = UDim2.fromOffset(0, 36),
			AutomaticSize = Enum.AutomaticSize.X,
			LayoutOrder = order,
			Parent = menu,
		}, { size = 16, color = Color.panel }, action).BackgroundTransparency =
			0.1
		local button = menu:GetChildren()[#menu:GetChildren()] :: Instance
		Kit.pad(12, 0).Parent = button
	end
	item(1, Locale.t("ui.rules"), function()
		Inspect.toggleOrders()
	end)
	if Store.station() == nil and Store.case == nil then
		item(2, Locale.t("ui.shop"), function()
			Hud.open.Shop()
		end)
		item(3, Locale.t("ui.daily"), function()
			Hud.open.Daily()
		end)
		item(4, if Locale.get() == "ro" then "EN" else "RO", function()
			Net.fire("SetSetting", "locale", if Locale.get() == "ro" then "en" else "ro")
		end)
	end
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
	local guard = role == "Guard" and Store.station() == nil and (phase.phase == "Shift" or phase.phase == "Briefing")
	local line = role == "Traveler"
		and phase.phase == "Shift"
		and traveler ~= nil
		and traveler.status == "Outside"
		and traveler.untilTime == nil
	if not guard and not line then
		return
	end
	posts.Visible = true
	Kit.label(Locale.t(if guard then "ui.openPost" else "ui.joinLine"), 17, {
		Size = UDim2.new(1, 0, 0, 22),
		TextXAlignment = Enum.TextXAlignment.Center,
		FontFace = Kit.Font.bold,
		TextStrokeTransparency = 0.6,
		LayoutOrder = 1,
		Parent = posts,
	})
	local row = new("Frame", {
		Size = UDim2.new(1, 0, 0, 62),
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
				Size = UDim2.fromOffset(150, 60),
				LayoutOrder = index,
				Parent = row,
			}, { color = if usable then Color.amber else Color.panel }, function()
				Net.fire(if guard then "Operate" else "JoinQueue", id)
			end)
			local ink = if usable then Color.ink else Color.muted
			Kit.label(Locale.t("ui." .. id), 20, {
				Position = UDim2.fromOffset(0, 8),
				Size = UDim2.new(1, 0, 0, 24),
				FontFace = Kit.Font.title,
				TextXAlignment = Enum.TextXAlignment.Center,
				TextColor3 = ink,
				Parent = button,
			})
			Kit.label(detail, 14, {
				Position = UDim2.fromOffset(4, 32),
				Size = UDim2.new(1, -8, 0, 20),
				TextTruncate = Enum.TextTruncate.AtEnd,
				TextXAlignment = Enum.TextXAlignment.Center,
				TextColor3 = ink,
				Parent = button,
			})
			Kit.setButton(button, usable)
			if not usable then
				button.BackgroundTransparency = 0.25
			end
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
		BackgroundColor3 = Color.panel,
		BackgroundTransparency = 0.05,
		GroupTransparency = 1,
		LayoutOrder = order,
		Parent = notices,
	}, {
		Kit.corner(6),
		Kit.pad(14, 9),
		Kit.paragraph(text, 17, {
			TextColor3 = TONES[tone] or Color.text,
			FontFace = Kit.Font.bold,
			TextXAlignment = Enum.TextXAlignment.Center,
		}),
	})
	Kit.tween(card, 0.18, { GroupTransparency = 0 })
	-- three at most: older ones make room
	local cards = {}
	for _, child in notices:GetChildren() do
		if child:IsA("CanvasGroup") then
			table.insert(cards, child)
		end
	end
	table.sort(cards, function(a: any, b: any)
		return a.LayoutOrder < b.LayoutOrder
	end)
	for index = 1, #cards - 3 do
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

	-- clock, top left
	local clock = new("Frame", {
		Position = UDim2.fromOffset(12, 8),
		Size = UDim2.fromOffset(218, 92),
		BackgroundColor3 = Color.panel,
		BackgroundTransparency = 0.1,
		Parent = root,
	}, { Kit.corner(8) })
	new("Frame", {
		Size = UDim2.new(0, 4, 1, -16),
		Position = UDim2.fromOffset(8, 8),
		BackgroundColor3 = Color.amber,
		Parent = clock,
	}, { Kit.corner(2) })
	clockTitle = Kit.label("", 14, {
		Position = UDim2.fromOffset(20, 8),
		Size = UDim2.new(1, -28, 0, 18),
		TextColor3 = Color.muted,
		Parent = clock,
	})
	clockTime = Kit.label("0:00", 32, {
		Position = UDim2.fromOffset(20, 24),
		Size = UDim2.new(1, -28, 0, 38),
		FontFace = Kit.Font.title,
		Parent = clock,
	})
	dayLabel =
		Kit.label("", 15, { Position = UDim2.fromOffset(20, 64), Size = UDim2.new(1, -28, 0, 20), Parent = clock })

	-- money and rank, top right
	local wallet = new("Frame", {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -12, 0, 8),
		Size = UDim2.fromOffset(196, 92),
		BackgroundColor3 = Color.panel,
		BackgroundTransparency = 0.1,
		Parent = root,
	}, { Kit.corner(8) })
	cashLabel = Kit.label("0 ¤", 26, {
		Position = UDim2.fromOffset(14, 8),
		Size = UDim2.new(1, -28, 0, 32),
		FontFace = Kit.Font.title,
		TextXAlignment = Enum.TextXAlignment.Right,
		Parent = wallet,
	})
	rankLabel = Kit.label("", 16, {
		Position = UDim2.fromOffset(14, 44),
		Size = UDim2.new(1, -28, 0, 20),
		TextXAlignment = Enum.TextXAlignment.Right,
		TextColor3 = Color.muted,
		Parent = wallet,
	})
	local track = new("Frame", {
		Position = UDim2.new(0, 14, 0, 74),
		Size = UDim2.new(1, -28, 0, 5),
		BackgroundColor3 = Color.raised,
		Parent = wallet,
	}, { Kit.corner(3) })
	rankBar = new(
		"Frame",
		{ Size = UDim2.fromScale(0, 1), BackgroundColor3 = Color.amber, Parent = track },
		{ Kit.corner(3) }
	)

	-- city meters
	meters = new("Frame", {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -218, 0, 8),
		Size = UDim2.fromOffset(214, 92),
		BackgroundColor3 = Color.panel,
		BackgroundTransparency = 0.1,
		Parent = root,
	}, { Kit.corner(8), Kit.pad(12, 8), Kit.list(3) })
	for index, stat in CITY do
		local row = new("Frame", {
			Name = stat,
			Size = UDim2.new(1, 0, 0, 16),
			BackgroundTransparency = 1,
			LayoutOrder = index,
			Parent = meters,
		})
		Kit.label("", 14, { Name = "Label", Size = UDim2.new(0.44, 0, 1, 0), TextColor3 = Color.muted, Parent = row })
		new("Frame", {
			Name = "Track",
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.fromScale(1, 0.5),
			Size = UDim2.new(0.54, 0, 0, 6),
			BackgroundColor3 = Color.raised,
			Parent = row,
		}, {
			Kit.corner(3),
			new(
				"Frame",
				{ Name = "Fill", Size = UDim2.fromScale(0.5, 1), BackgroundColor3 = Color.goodText },
				{ Kit.corner(3) }
			),
		})
	end

	menu = new("Frame", {
		Position = UDim2.fromOffset(240, 8),
		Size = UDim2.fromOffset(420, 36),
		BackgroundTransparency = 1,
		Parent = root,
	}, { Kit.list(6, true) })
	posts = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -72),
		Size = UDim2.fromOffset(500, 92),
		BackgroundTransparency = 1,
		Visible = false,
		Parent = root,
	}, { Kit.list(6, false, "Center") })

	Kit.onRescale(function()
		local left = Kit.topLeft()
		clock.Position = UDim2.fromOffset(left, 8)
		menu.Position = UDim2.fromOffset(left + 226, 8)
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
		Position = UDim2.new(0.5, 0, 0, 108),
		Size = UDim2.fromOffset(440, 200),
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

local function redrawAll()
	drawPhase()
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
	Store.on({ "profile" }, drawProfile)
	Store.on({ "city" }, drawCity)
	Store.on({ "locale" }, redrawAll)
	Store.on({ "phase" }, function()
		drawPhase()
		drawPosts()
		local phase = Store.phase
		if phase and phase.phase == "Briefing" then
			Hud.banner(
				Locale.f("ui.day", { n = phase.day }) .. (if phase.night then "  ·  " .. Locale.t("ui.night") else ""),
				Color.amber
			)
			if Store.role() == "Guard" then
				Inspect.toggleOrders(true)
			end
		elseif phase and phase.phase == "Shift" then
			Inspect.toggleOrders(false)
			Sounds.play("next")
		end
	end)
	Store.on({ "role", "station", "case", "traveler" }, function()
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

	local last = -1
	RunService.Heartbeat:Connect(function()
		local seconds = math.ceil(Store.secondsLeft())
		if seconds ~= last then
			last = seconds
			clockTime.Text = string.format("%d:%02d", seconds // 60, seconds % 60)
			clockTime.TextColor3 = if seconds <= 15
					and Store.phase
					and Store.phase.phase == "Shift"
				then Color.badText
				else Color.text
		end
	end)
	redrawAll()
end

return Hud
