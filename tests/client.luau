--!nocheck
-- The real client connected to the real server: every screen is opened and
-- every button that matters is pressed. With a folder as the first argument
-- the screens are also written as JSON for tools/preview/ui.py.

local H = require("./harness")
local Check = require("./check")
local process = require("@lune/process")
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local roblox = require("@lune/roblox")
local test, equal, truthy = Check.test, Check.equal, Check.truthy

math.randomseed(4)
local out = process.args[1]
local width, height = tonumber(process.args[2] or "1280"), tonumber(process.args[3] or "720")
H.viewport = roblox.Vector2.new(width, height)
H.keyboard = height > 500 -- small screens are phones
H.load("build/Poarta.rbxl")
local server = H.startServer()
local function system(name)
	return server.require(H.get("ServerScriptService/Server/Systems/" .. name))
end
local State, PlayerData, Duty = system("State"), system("PlayerData"), system("Duty")
local Evaluator = server.require(H.get("ServerScriptService/Server/Logic/Evaluator"))

print("client")

local player
local function clean(what)
	if #H.errors > 0 then
		local list = H.errors
		H.errors = {}
		error((what or "errors") .. ":\n" .. table.concat(list, "\n"), 2)
	end
end

local function gui(name)
	return player:FindFirstChildOfClass("PlayerGui"):FindFirstChild(name)
end

-- ── Export for the picture tool ─────────────────────────────────────────────

local KEEP = {
	"Visible",
	"Enabled",
	"BackgroundTransparency",
	"BackgroundColor3",
	"Position",
	"Size",
	"AnchorPoint",
	"Rotation",
	"LayoutOrder",
	"ZIndex",
	"Text",
	"TextSize",
	"TextColor3",
	"TextTransparency",
	"TextXAlignment",
	"TextYAlignment",
	"TextWrapped",
	"TextScaled",
	"TextTruncate",
	"FontFace",
	"CornerRadius",
	"Color",
	"Thickness",
	"Transparency",
	"PaddingLeft",
	"PaddingRight",
	"PaddingTop",
	"PaddingBottom",
	"Padding",
	"FillDirection",
	"HorizontalAlignment",
	"VerticalAlignment",
	"SortOrder",
	"CellSize",
	"CellPadding",
	"Scale",
	"MaxSize",
	"AutomaticSize",
	"ClipsDescendants",
	"GroupTransparency",
	"DisplayOrder",
	"TextStrokeTransparency",
	"CanvasPosition",
}

local function plain(value)
	local kind = typeof(value)
	if kind == "Color3" then
		return { value.R * 255, value.G * 255, value.B * 255 }
	elseif kind == "UDim2" then
		return { value.X.Scale, value.X.Offset, value.Y.Scale, value.Y.Offset }
	elseif kind == "UDim" then
		return { value.Scale, value.Offset }
	elseif kind == "Vector2" then
		return { value.X, value.Y }
	elseif kind == "EnumItem" then
		return value.Name
	elseif kind == "Font" then
		return value.Family .. (if value.Weight.Name == "Bold" then "|bold" else "")
	elseif kind == "NumberSequence" then
		local keys = {}
		for _, key in value.Keypoints do
			table.insert(keys, { key.Time, key.Value })
		end
		return keys
	elseif kind == "ColorSequence" then
		local keys = {}
		for _, key in value.Keypoints do
			table.insert(keys, { key.Time, { key.Value.R, key.Value.G, key.Value.B } })
		end
		return keys
	elseif kind == "string" or kind == "number" or kind == "boolean" then
		return value
	end
	return nil
end

local function bust(viewport)
	local parts = {}
	for _, part in viewport:GetDescendants() do
		if part:IsA("BasePart") then
			local x, y, z, a, b, c, d, e, f, g, h, i = part.CFrame:GetComponents()
			local mesh = part:FindFirstChildOfClass("SpecialMesh")
			table.insert(parts, {
				s = if mesh then "Ball" elseif part.Shape.Name == "Cylinder" then "Cylinder" else "Block",
				p = { x, y, z },
				r = { a, b, c, d, e, f, g, h, i },
				z = { part.Size.X, part.Size.Y, part.Size.Z },
				c = { part.Color.R, part.Color.G, part.Color.B },
			})
		end
	end
	local camera = viewport:FindFirstChildOfClass("Camera")
	local at, look = camera.CFrame.Position, camera.CFrame.LookVector
	return { parts = parts, from = { at.X, at.Y, at.Z }, look = { look.X, look.Y, look.Z }, fov = camera.FieldOfView }
end

local function dump(item)
	local node = { class = item.ClassName, name = item.Name, children = {} }
	for _, key in KEEP do
		local ok, value = pcall(function()
			return item[key]
		end)
		if ok and value ~= nil and not H.isInstance(value) then
			node[key] = plain(value)
		end
	end
	if item.ClassName == "ViewportFrame" then
		node.bust = bust(item)
		return node
	end
	for _, child in item:GetChildren() do
		table.insert(node.children, dump(child))
	end
	return node
end

local function shot(name)
	if not out then
		return
	end
	local screens = {}
	for _, item in player:FindFirstChildOfClass("PlayerGui"):GetChildren() do
		if item:IsA("ScreenGui") and item.Enabled then
			table.insert(screens, dump(item))
		end
	end
	fs.writeFile(`{out}/{name}.json`, serde.encode("json", { width = width, height = height, screens = screens }))
end

-- ── Helpers ─────────────────────────────────────────────────────────────────

local function visible(item)
	local current = item
	while current and not current:IsA("ScreenGui") do
		if current:IsA("GuiObject") and not current.Visible then
			return false
		end
		current = current.Parent
	end
	return current ~= nil and current.Enabled
end

local function press(button)
	truthy(button, "button exists")
	truthy(visible(button), "button is visible")
	truthy(not button:GetAttribute("Disabled"), "button is enabled")
	H.signal(button, "Activated"):Fire()
	H.advance(0.3)
end

local function withText(root, text)
	for _, item in root:GetDescendants() do
		if (item:IsA("TextButton") or item:IsA("TextLabel")) and item.Text == text then
			return if item:IsA("TextButton") then item else item.Parent
		end
	end
	return nil
end

local function waitPhase(phase)
	for _ = 1, 4000 do
		if State.phase == phase then
			H.advance(1)
			return
		end
		H.advance(0.25)
	end
	error("phase " .. phase .. " never came")
end

local Locale, client
local function t(key)
	return Locale.t(key)
end

-- ── Tests ───────────────────────────────────────────────────────────────────

test("the client starts without errors and announces itself", function()
	player = H.join("Stefan", 77)
	H.internals(player).props.LocaleId = "ro-ro" -- the game is English for everybody
	H.brokenSounds["rbxassetid://9113726379"] = true -- the cash sound is gone one day
	client = H.startClient(player)
	H.advance(3)
	clean()
	Locale = client.require(H.get("ReplicatedStorage/Shared/Locale"))
	equal(player:GetAttribute("Role"), "Guard")
	truthy(gui("Hud"), "HUD")
end)

-- Sets who the draw will favour.
local function rig(who, guard)
	PlayerData.update(who, function(profile)
		profile.guardWeight = if guard then 14 else 1
	end)
end

test("between shifts: alone the gate is yours, with others you see your chance", function()
	waitPhase("Intermission")
	truthy(gui("Roles").Enabled)
	truthy(withText(gui("Roles"), "100%"))
	truthy(withText(gui("Roles"), t("draw.alone")))
	clean()
end)

test("alone on a server there is a button to invite friends", function()
	shot("01-alone")
	press(gui("Roles"):FindFirstChild("Invite", true))
	press(withText(gui("Hud"), t("ui.invite")))
	equal(H.invites, 2)
	clean()
end)

test("sound: one button for everything, no music, silence, and it is remembered", function()
	local SoundService = H.game:GetService("SoundService")
	local function volumes()
		return `{SoundService.Music.Volume} {SoundService.Effects.Volume} {SoundService.Ambience.Volume}`
	end
	equal(volumes(), "1 1 1")
	press(gui("Hud"):FindFirstChild("Sound", true))
	equal(volumes(), "0 1 1")
	H.advance(0.5)
	equal(PlayerData.get(player).settings.sound, "effects")
	press(gui("Hud"):FindFirstChild("Sound", true))
	equal(volumes(), "0 0 0")
	H.advance(0.5)
	press(gui("Hud"):FindFirstChild("Sound", true))
	H.advance(0.5)
	equal(volumes(), "1 1 1")
	equal(SoundService.cash.SoundId, "rbxasset://sounds/electronicpingshort.wav", "a lost sound has a backup")
	equal(SoundService.stamp.SoundId, "rbxassetid://9114348888")
	truthy(SoundService.pause.Volume > 0, "music between shifts")
	clean()
end)

test("every place has its own sound", function()
	local Ambience = client.require(H.get("StarterPlayer/StarterPlayerScripts/Client/Controllers/Ambience"))
	local V = roblox.Vector3.new
	local hall = Ambience.levels(V(-51, 5, 30), 12, false)
	local stop = Ambience.levels(V(-36, 8, 170), 12, false)
	local city = Ambience.levels(V(0, 8, -120), 22, false)
	local rain = Ambience.levels(V(-36, 8, 170), 12, true)
	equal(hall.hall, 1)
	truthy(hall.birds < stop.birds, "birds stay outside")
	equal(stop.hall, 0)
	truthy(city.crickets > 0 and city.birds == 0, "night")
	truthy(city.traffic > stop.traffic)
	truthy(rain.rain == 1 and rain.birds == 0)
end)

test("the shop: buy the lamp, refuse what is too expensive", function()
	press(withText(gui("Hud"), t("ui.shop")))
	truthy(gui("Shop").Enabled)
	local lamp = withText(gui("Shop"), "150 ¤")
	truthy(lamp:GetAttribute("Disabled"), "too poor")
	PlayerData.update(player, function(profile)
		profile.cash = 1240
		profile.xp = 760
	end)
	H.advance(0.5)
	press(withText(gui("Shop"), "150 ¤"))
	truthy(PlayerData.owns(player, "UVLamp"))
	press(withText(gui("Shop"), "300 ¤"))
	press(withText(gui("Shop"), "450 ¤"))
	shot("02-shop")
	press(gui("Shop"):FindFirstChild("Close", true))
	equal(gui("Shop").Enabled, false)
	clean()
end)

test("the briefing opens the orders", function()
	waitPhase("Briefing")
	truthy(gui("Roles").Enabled, "the draw first")
	H.advance(4)
	truthy(gui("Roles"):FindFirstChild("Guard", true), "the role is revealed")
	H.advance(2)
	equal(gui("Roles").Enabled, false)
	truthy(gui("Orders").Enabled)
	clean()
end)

test("opening a booth from the HUD", function()
	waitPhase("Shift")
	equal(gui("Orders").Enabled, false)
	shot("03-guard-hud")
	press(withText(gui("Hud"), t("ui.BoothA")))
	H.advance(0.5)
	equal(player:GetAttribute("Station"), "BoothA")
	truthy(gui("Inspect").Enabled)
	clean()
end)

local function currentCase()
	return system("Inspection").current(player)
end

local function waitCase()
	for _ = 1, 200 do
		local open = currentCase()
		if open and not open.session.decided then
			H.advance(0.4)
			return open
		end
		H.advance(0.25)
	end
	error("no traveler came")
end

test("a full inspection with the real buttons", function()
	local open = waitCase()
	local inspect = gui("Inspect")
	truthy(inspect:FindFirstChild("Note", true), "first-time hints")
	shot("04-inspection")
	local cells = inspect:FindFirstChild("Cells", true)
	press(withText(cells, t("ask.purpose")))
	H.advance(4)
	press(withText(cells, t("ask.stay")))
	H.advance(4)
	press(withText(inspect, t("ui.uv")))
	-- the lamp lies over the first document now
	local desk = inspect:FindFirstChild("Desk", true)
	local card = desk:FindFirstChild("Passport", true)
	local cover
	for _, item in card:GetChildren() do
		if item:IsA("TextButton") and item.ZIndex == 5 then
			cover = item
		end
	end
	press(cover)
	H.advance(1.5)
	truthy(open.session.uv.Passport, "seal checked")
	press(withText(inspect, t("ui.stress")))
	H.advance(2)
	press(withText(inspect, t("ui.search")))
	H.advance(6.5)
	truthy(open.session.searched)
	truthy(withText(inspect, t("ui.search")):GetAttribute("Disabled"), "searched once")
	shot("05-inspection-done")
	for _ = 1, 5 do
		press(withText(inspect, t("tutorial.next")))
	end
	H.advance(0.5)
	equal(inspect:FindFirstChild("Note", true), nil)
	equal(PlayerData.get(player).tutorialDone, true)
	press(inspect:FindFirstChild("Approve", true))
	H.advance(0.5)
	truthy(open.session.decided)
	clean()
end)

test("marking a field shows the mark", function()
	local open = waitCase()
	local row = gui("Inspect"):FindFirstChild("Passport", true)
	for _, item in row:GetChildren() do
		if item:IsA("TextButton") then
			press(item)
			break
		end
	end
	H.advance(0.3)
	local count = 0
	for _ in open.session.flags do
		count += 1
	end
	equal(count, 1)
	press(gui("Inspect"):FindFirstChild("Deny", true))
	H.advance(1)
	clean()
end)

test("keyboard: a digit asks, J K L stamp, W does nothing", function()
	local open = waitCase()
	local function key(name)
		H.signal(H.game:GetService("UserInputService"), "InputBegan")
			:Fire({ KeyCode = roblox.Enum.KeyCode[name] }, false)
		H.advance(0.3)
	end
	key("W")
	equal(open.session.decided, false, "walking keys are harmless")
	key("One")
	H.advance(4)
	local cells = gui("Inspect"):FindFirstChild("Cells", true)
	truthy(withText(cells, t("ask.purpose")):GetAttribute("Disabled"), "asked once")
	truthy(#withText(cells, t("ask.purpose")):GetChildren() >= 3, "the answer stands in the cell")
	key("K")
	truthy(open.session.decided)
	shot("17-stamped")
	truthy(gui("Stamped"):FindFirstChild("Stamp", true), "the stamp is on the paper")
	local said = player:FindFirstChildOfClass("PlayerGui"):FindFirstChild("Reaction")
	truthy(said, "the traveler answers back")
	H.advance(3.2)
	equal(gui("Stamped"):FindFirstChild("Stamp", true), nil, "papers returned")
	clean()
end)

test("goal of the shift and streak: told with the pay, not before", function()
	Duty.reset()
	Duty.assignGoal(player)
	H.advance(0.2)
	local goal = H.last(player, "Goal")
	equal(goal.progress, 0)
	truthy(gui("Hud"):FindFirstChild("Goal", true).Visible, "goal is shown")
	local cash = PlayerData.get(player).cash
	local shown = 0
	for _ = 1, 12 do
		local open = waitCase()
		local problems = Evaluator.problems(open.session.case, State.ctx)
		local best = Evaluator.best(problems)
		for _, problem in problems do
			local flag = Evaluator.flagId(problem)
			if flag then
				H.fire(player, "Flag", flag)
				H.advance(0.3)
			end
		end
		local before = H.last(player, "Goal").progress
		H.fire(player, "Decide", best)
		H.advance(0.3)
		equal(H.last(player, "Goal").progress, before, "no hint right after the stamp")
		H.advance(12)
		shown = math.max(shown, player:GetAttribute("Streak") or 0)
		if shown == 3 then
			shot("18-streak")
		end
		if H.last(player, "Goal").done then
			break
		end
	end
	truthy(shown >= 2, "streak grows")
	truthy(H.last(player, "Goal").done, "goal reached")
	truthy(PlayerData.get(player).cash > cash + 60, "goal is paid")
	truthy(gui("Hud"):FindFirstChild("Streak", true).Visible)
	clean()
end)

test("a tip lies on the desk and rings", function()
	local open = waitCase()
	system("TipLine").consider(open.session.case.appearance, player:GetAttribute("Station"), 100)
	H.advance(5)
	local tip = gui("Inspect"):FindFirstChild("Tip", true)
	truthy(tip, "the note")
	truthy(string.find(tip:GetChildren()[3].Text, " top") or string.find(tip:GetChildren()[2].Text, " top"))
	shot("26-tip")
	clean()
end)

test("orders can be read during an inspection", function()
	waitCase()
	press(withText(gui("Hud"), t("ui.rules")))
	truthy(gui("Orders").Enabled)
	shot("06-orders")
	press(gui("Orders"):FindFirstChild("Close", true))
	clean()
end)

test("vehicles show scale, plate and model", function()
	press(withText(gui("Hud"), t("ui.leave")))
	H.advance(0.5)
	press(withText(gui("Hud"), t("ui.VehicleA")))
	local Generator = server.require(H.get("ServerScriptService/Server/Logic/CaseGenerator"))
	truthy(Generator)
	waitCase()
	local found = false
	for _ = 1, 8 do
		local open = waitCase()
		if #open.session.case.documents >= 3 then
			found = true
			break
		end
		press(gui("Inspect"):FindFirstChild("Approve", true))
		H.advance(1)
	end
	truthy(found, "a cargo vehicle")
	shot("07-vehicle")
	clean()
end)

test("notices and the city react", function()
	Duty.incident("explosion", "Kess Varro")
	Duty.notice(player, "notice.caught", "good", { cash = { format = "cash", value = 50 } })
	H.advance(0.5)
	shot("08-alarm")
	clean()
end)

test("the newspaper after the shift", function()
	waitPhase("Report")
	H.advance(1.2)
	truthy(gui("Report").Enabled)
	shot("09-report")
	press(withText(gui("Report"), t("ui.close")))
	equal(gui("Report").Enabled, false)
	clean()
end)

test("daily challenge from start to result", function()
	waitPhase("Intermission")
	press(withText(gui("Hud"), t("ui.daily")))
	H.advance(0.5)
	truthy(gui("Daily").Enabled)
	shot("10-daily")
	-- keep the briefing from interrupting: another guard takes the shift
	press(withText(gui("Daily"), t("daily.start")))
	H.advance(0.5)
	truthy(currentCase(), "first traveler")
	truthy(gui("Inspect").Enabled)
	shot("11-daily-playing")
	press(gui("Inspect"):FindFirstChild("Approve", true))
	H.advance(0.4)
	shot("12-daily-verdict")
	H.advance(3)
	press(withText(gui("Hud"), t("daily.quit")))
	H.advance(0.5)
	equal(currentCase(), nil)
	clean()
end)

local crowd = {}

test("the draw with five players: percentages, then the light, then your role", function()
	for index, name in { "Mara_K", "teo2011", "Ilinca", "BlueRook" } do
		local other = H.join(name, 80 + index)
		H.fire(other, "Ready")
		H.advance(1)
		table.insert(crowd, other)
		PlayerData.update(other, function(profile)
			profile.guardWeight = ({ 5, 3.5, 1, 14 })[index]
		end)
	end
	PlayerData.update(player, function(profile)
		profile.guardWeight = 3
	end)
	waitPhase("Report")
	waitPhase("Intermission")
	truthy(gui("Roles").Enabled)
	local mine
	for _, row in H.last(player, "Odds").rows do
		if row.id == player.UserId then
			mine = row.chance
		end
	end
	truthy(mine > 0 and mine < 100)
	equal(gui("Roles"):FindFirstChild("Mine", true).Text, mine .. "%")
	shot("19-odds")
	-- one place each for two of the others, so that we travel
	rig(player, false)
	rig(crowd[1], true)
	H.advance(0.5)
	local picked
	repeat
		waitPhase("Briefing")
		picked = false
		for _, row in H.last(player, "Odds").rows do
			picked = picked or (row.id == player.UserId and row.picked)
		end
		if picked then
			waitPhase("Intermission")
			rig(player, false)
		end
	until not picked
	equal(withText(gui("Hud"), t("ui.BoothA")), nil, "nothing under the draw")
	equal(gui("Traveler").Enabled, false)
	shot("20-drawing")
	H.advance(3)
	truthy(gui("Roles"):FindFirstChild("Traveler", true), "a traveler this time")
	shot("21-drawn")
	H.advance(3)
	equal(gui("Roles").Enabled, false)
	equal(player:GetAttribute("Role"), "Traveler")
	clean()
end)

local MapRefs = system("MapRefs")
local Smuggling = server.require(H.get("ReplicatedStorage/Shared/Config/Smuggling"))

local function pocketsOf(root)
	local count = 0
	for _, item in root:FindFirstChild("Pockets", true):GetChildren() do
		if item:IsA("TextButton") and item.Text ~= "" then
			count += 1
		end
	end
	return count
end

local function markers()
	local count = 0
	for _, item in player:FindFirstChildOfClass("PlayerGui"):GetChildren() do
		if item.Name == "Goal" and item.Enabled then
			count += 1
		end
	end
	return count
end

test("the traveler's side: pockets, line, question, body search, payday", function()
	waitPhase("Shift")
	equal(player:GetAttribute("Role"), "Traveler")
	truthy(gui("Traveler").Enabled)
	local guard
	for _, other in crowd do
		if other:GetAttribute("Role") == "Guard" then
			guard = other
		end
	end
	H.fire(guard, "Operate", "BoothA")
	H.advance(1)
	truthy(string.find(gui("Hud"):FindFirstChild("Goal", true).Text, "%%"), "chance on the HUD")
	local mission = gui("Traveler"):FindFirstChild("Mission", true)
	equal(pocketsOf(mission), 1, "something to start with")
	press(mission:FindFirstChild("goldBars", true))
	press(mission:FindFirstChild("stolenArt", true))
	equal(pocketsOf(mission), 3)
	truthy(mission:FindFirstChild("rareEgg", true):GetAttribute("Disabled"), "full")
	shot("13-traveler")
	press(mission:FindFirstChild("Pocket1", true))
	equal(pocketsOf(mission), 2, "tapping takes it out")
	press(mission:FindFirstChild("spyRadio", true))
	press(withText(gui("Hud"), t("ui.BoothA")))
	H.advance(1)
	shot("13b-queued")
	for _ = 1, 120 do
		local state = H.last(player, "Traveler")
		if state.status == "Called" then
			break
		end
		local open = system("Inspection").current(guard)
		if open and not open.session.decided then
			H.fire(guard, "Decide", "Deny")
		end
		H.advance(1.1)
	end
	equal(H.last(player, "Traveler").status, "Called")
	shot("14-called")
	H.teleport(player, MapRefs.stations()[1].window.Position)
	H.advance(1)
	H.fire(guard, "Ask", "stay")
	H.advance(0.6)
	local question = gui("Question")
	local truth = system("Inspection").current(guard).session.case.answers.stay
	shot("15-question")
	press(withText(question, Locale.value("days", truth)))
	H.advance(0.5)

	H.fire(guard, "Action", "Search", nil)
	H.advance(0.1)
	truthy(gui("Search").Enabled, "the search is on the screen")
	local input = H.signal(H.game:GetService("UserInputService"), "InputBegan")
	for index = 1, 3 do
		local payload = H.last(player, "Search")
		equal(payload.index, index)
		local marker = gui("Search"):FindFirstChild("Marker", true)
		-- press as soon as the marker on the screen is in the green
		for _ = 1, 60 do
			H.advance(0.03)
			if math.abs(marker.Position.X.Scale - payload.center) < payload.width / 2 - 0.01 then
				break
			end
		end
		if index == 2 then
			local SoundService = H.game:GetService("SoundService")
			truthy(SoundService.tense.Volume > 0 and SoundService.calm.Volume == 0, "tense music at the window")
			shot("16-search")
		end
		if index < 3 then
			input:Fire({ KeyCode = roblox.Enum.KeyCode.Space }, false)
			H.advance(0.15)
			equal(H.last(player, "Search").results[index], "hidden", "pocket " .. index)
			truthy(withText(gui("Search"), t("search.hidden")))
		end
		while H.last(player, "Search") and H.last(player, "Search").index == index do
			H.advance(0.05)
		end
		if index == 3 then
			break
		end
	end
	H.advance(0.3)
	equal(gui("Search").Enabled, false)
	local open = system("Inspection").current(guard)
	equal(open.session.found, "spyRadio", "the one nobody pressed for")
	equal(#H.last(player, "Traveler").pockets, 2, "two are safe")

	local cash = PlayerData.get(player).cash
	H.fire(guard, "Decide", "Approve")
	H.advance(1)
	equal(H.last(player, "Traveler").status, "Passed")
	truthy(PlayerData.get(player).cash > cash)
	truthy(
		withText(gui("Traveler"), Locale.f("status.Passed", { n = Locale.number(H.last(player, "Traveler").earned) }))
	)
	equal(markers(), 0, "nowhere to go")
	-- the gate opens for a stamped traveler only
	local gate = H.game:GetService("CollectionService"):GetTagged("Gate")[1]
	equal(gate.CanCollide, false)
	shot("22-passed")
	H.advance(3)
	equal(H.last(player, "Traveler").status, "Outside")
	H.advance(0.5)
	shot("24-done")
	clean()
end)

test("the newspaper of a traveler shows the best haul and the next chance", function()
	waitPhase("Report")
	H.advance(1.2)
	truthy(gui("Report").Enabled)
	truthy(withText(gui("Report"), t("report.haul")))
	truthy(withText(gui("Report"), t("report.chance")))
	shot("25-report-traveler")
	press(withText(gui("Report"), t("ui.close")))
	clean()
end)

test("weapons: draw, fire, run dry, reload", function()
	waitPhase("Intermission")
	for _, other in crowd do
		H.leave(other)
	end
	H.advance(1)
	waitPhase("Shift")
	equal(player:GetAttribute("Role"), "Guard", "alone again")
	system("Combat").give(player, { "Pistol" })
	local tool = player:FindFirstChildOfClass("Backpack").Pistol
	tool.Parent = player.Character
	H.advance(0.2)
	truthy(gui("Weapon").Enabled)
	for _ = 1, 13 do
		H.signal(tool, "Activated"):Fire()
		H.signal(tool, "Deactivated"):Fire()
		H.advance(0.3)
	end
	H.advance(3)
	local label
	for _, item in gui("Weapon"):GetDescendants() do
		if item:IsA("TextLabel") and string.find(item.Text, "/") then
			label = item.Text
		end
	end
	equal(label, "12 / 12", "reloaded")
	clean()
end)

test("night, storm and blackout change the world", function()
	local Lighting = H.game:GetService("Lighting")
	local lens = H.game:GetService("CollectionService"):GetTagged("NightLight")[1]
	Lighting.ClockTime = 12
	H.advance(0.5)
	local function lit()
		for _, child in lens:GetChildren() do
			if child:IsA("Light") then
				return child.Enabled
			end
		end
	end
	equal(lit(), false, "off at noon")
	Lighting.ClockTime = 22
	H.advance(0.5)
	equal(lit(), true, "on at night")
	H.game:GetService("Workspace"):SetAttribute("Blackout", true)
	H.advance(0.5)
	equal(lit(), false, "power cut")
	H.game:GetService("Workspace"):SetAttribute("Blackout", nil)
	H.game:GetService("Workspace"):SetAttribute("Weather", "Storm")
	H.advance(25)
	H.game:GetService("Workspace"):SetAttribute("Weather", nil)
	H.advance(1)
	clean()
end)

Check.finish("client")
