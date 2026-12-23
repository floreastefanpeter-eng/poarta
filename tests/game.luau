--!nocheck
-- The real server with simulated players: whole shifts, a player traveler,
-- the alarm, weapons, saving, and people leaving at the worst moment.

local H = require("./harness")
local Check = require("./check")
local test, equal, truthy = Check.test, Check.equal, Check.truthy
local roblox = require("@lune/roblox")
local Vector3 = roblox.Vector3

math.randomseed(11)
H.load("build/Poarta.rbxl")
local server = H.startServer()
local function system(name)
	return server.require(H.get("ServerScriptService/Server/Systems/" .. name))
end
local function logic(name)
	return server.require(H.get("ServerScriptService/Server/Logic/" .. name))
end
local State, Stations, Travelers = system("State"), system("Stations"), system("Travelers")
local PlayerData, Duty, Events, Combat = system("PlayerData"), system("Duty"), system("Events"), system("Combat")
local Evaluator = logic("Evaluator")
local function shared(name)
	return server.require(H.get("ReplicatedStorage/Shared/" .. name))
end
local GameConfig = shared("Config/GameConfig")
local MapRefs = system("MapRefs")

local function clean(what)
	if #H.errors > 0 then
		local list = H.errors
		H.errors = {}
		error((what or "errors") .. ":\n" .. table.concat(list, "\n"), 2)
	end
end

local function advanceUntil(condition, limit, what)
	local started = H.now()
	while not condition() do
		if H.now() - started > limit then
			error("timed out: " .. (what or "condition"), 2)
		end
		H.advance(0.25)
	end
end

local function waitPhase(phase)
	advanceUntil(function()
		return State.phase == phase
	end, 700, "phase " .. phase)
	H.advance(1)
end

-- Makes `player` a guard or a traveler for the next shift, through the draw.
local function rig(player, guard)
	PlayerData.update(player, function(profile)
		profile.guardWeight = if guard then 14 else 1
	end)
end

-- Plays the open case of `guard`. `skill`: chance to choose the right verdict.
local handled = 0
local function playCase(guard, skill)
	local open = system("Inspection").current(guard)
	if not open or open.session.decided then
		return false
	end
	local case = open.session.case
	local best = Evaluator.best(Evaluator.problems(case, State.ctx))
	for _, question in open.session:questions() do
		if math.random() < 0.4 then
			H.fire(guard, "Ask", question)
			H.advance(4)
		end
	end
	if best == "Arrest" or math.random() < 0.2 then
		H.fire(guard, "Action", "Search", nil)
		H.advance(6.3)
		for _, problem in Evaluator.problems(case, State.ctx) do
			local flag = Evaluator.flagId(problem)
			if flag then
				H.fire(guard, "Flag", flag)
			end
		end
	end
	local verdict = if math.random() < skill then best else ({ "Approve", "Deny", "Arrest" })[math.random(1, 3)]
	H.advance(0.3)
	H.fire(guard, "Decide", verdict)
	H.advance(0.5)
	handled += if open.session.decided then 1 else 0
	return true
end

local Smuggling = server.require(H.get("ReplicatedStorage/Shared/Config/Smuggling"))

-- Presses the button when the marker is in (or out of) the green.
local function hide(player, well)
	local payload = H.last(player, "Search")
	if not payload or not payload.index or payload.results[payload.index] then
		return
	end
	for step = 0, 200 do
		local at = step * 0.01
		local inside = math.abs(Smuggling.marker(at, payload.speed) - payload.center) < payload.width / 2
		if inside == well then
			H.advance(at)
			H.fire(player, "Hide", at)
			return
		end
	end
end

local function pack(player, goods)
	local state = H.last(player, "Traveler")
	for _, id in table.clone(state.pockets) do
		H.fire(player, "Pack", "drop", id)
		H.advance(0.2)
	end
	for _, id in goods do
		H.fire(player, "Pack", "add", id)
		H.advance(0.2)
	end
	equal(#H.last(player, "Traveler").pockets, #goods, "packed")
end

-- Gets `player` to the window of booth A, where `guard` works.
local function toWindow(player, guard)
	H.fire(guard, "Operate", "BoothA")
	H.advance(0.5)
	H.fire(player, "JoinQueue", "BoothA")
	H.advance(0.5)
	for _ = 1, 80 do
		if H.last(player, "Traveler").status == "Called" then
			break
		end
		if not playCase(guard, 1) then
			H.advance(0.5)
		end
	end
	equal(H.last(player, "Traveler").status, "Called")
	H.teleport(player, MapRefs.stations()[1].window.Position)
	H.advance(1)
	equal(H.last(player, "Traveler").status, "Inspected")
end

print("game")

local anna, bogdan

test("the map fulfils its contract", function()
	equal(#MapRefs.stations(), 3)
	for _, station in MapRefs.stations() do
		truthy(#station.queue >= 4, station.id)
		truthy(station.folder:FindFirstChild("Camera"), "camera of " .. station.id)
	end
	for _, id in
		{
			"bakery",
			"clinic",
			"workshop",
			"safehouse",
			"warehouse",
			"powerstation",
			"townhall",
			"square",
			"home",
			"terminal",
		}
	do
		truthy(MapRefs.inZone("City", MapRefs.destination(id).Position), id .. " lies in the city")
	end
	for _, prefix in { "TravelerSpawn", "GuardSpawn", "Cell" } do
		for _, at in MapRefs.points(prefix) do
			equal(
				MapRefs.inZone("City", at.Position + Vector3.new(0, 3, 0)),
				prefix == "GuardSpawn" and at.Position.Z < -21,
				prefix
			)
		end
	end
end)

test("a player joins, gets a profile, a role and a character", function()
	anna = H.join("Anna", 101)
	H.advance(1)
	equal(anna:GetAttribute("Role"), nil, "no role before the client is ready")
	H.fire(anna, "Ready")
	H.advance(2)
	equal(anna:GetAttribute("Role"), "Guard", "the first player guards the gate")
	truthy(anna.Character, "character")
	truthy(H.last(anna, "Profile"), "profile sent")
	truthy(H.last(anna, "Phase"), "phase sent")
	clean()
end)

test("a full shift alone: travelers come, are judged, and the report arrives", function()
	waitPhase("Shift")
	equal(anna:GetAttribute("Role"), "Guard")
	truthy(anna:FindFirstChildOfClass("Backpack"):FindFirstChild("Taser"), "taser issued")
	H.fire(anna, "Operate", "BoothA")
	H.advance(0.5)
	equal(anna:GetAttribute("Station"), "BoothA")
	local started = H.now()
	while State.phase == "Shift" do
		if not playCase(anna, 0.85) then
			H.advance(0.5)
		end
	end
	clean("during the shift")
	truthy(handled >= 12, `only {handled} travelers in {H.now() - started} seconds`)
	print(`        {handled} travelers judged in one shift`)
	H.advance(2)
	local report = H.last(anna, "Report")
	truthy(report, "report")
	equal(report.processed, handled)
	equal(report.processed, report.correct + report.partial + report.wrong)
	truthy(PlayerData.get(anna).xp > 0, "experience")
	equal(PlayerData.get(anna).day, 1, "one shift behind her")
	equal(anna:GetAttribute("Station"), nil)
	H.advance(30) -- the last ones are still walking out
	equal(#H.game:GetService("Workspace").Npcs:GetChildren(), 0, "NPCs cleaned up")
	clean()
end)

test("vehicles queue, stop at the window and leave", function()
	waitPhase("Shift")
	H.fire(anna, "Operate", "VehicleA")
	advanceUntil(function()
		return system("Inspection").current(anna) ~= nil
	end, 40, "first vehicle")
	local view = H.last(anna, "Case")
	truthy(view.vehicle, "vehicle data")
	for verdict = 1, 3 do
		advanceUntil(function()
			local open = system("Inspection").current(anna)
			return open and not open.session.decided
		end, 60, "vehicle " .. verdict)
		H.fire(anna, "Decide", ({ "Approve", "Deny", "Arrest" })[verdict])
		H.advance(2)
	end
	clean()
end)

test("a guard who walks away mid-inspection can come back to it", function()
	advanceUntil(function()
		return system("Inspection").current(anna) ~= nil
	end, 60, "traveler")
	local id = system("Inspection").current(anna).session.case.id
	H.fire(anna, "LeaveStation")
	H.advance(1)
	equal(anna:GetAttribute("Station"), nil)
	equal(system("Inspection").current(anna), nil)
	H.fire(anna, "Operate", "VehicleA")
	H.advance(1)
	equal(system("Inspection").current(anna).session.case.id, id, "same traveler")
	clean()
end)

test("a second player becomes a traveler and passes the booth honestly", function()
	bogdan = H.join("Bogdan", 202)
	H.fire(bogdan, "Ready")
	H.advance(3)
	equal(bogdan:GetAttribute("Role"), "Traveler")
	local state = H.last(bogdan, "Traveler")
	truthy(state and #state.documents >= 1, "papers")
	equal(state.status, "Outside")

	H.fire(bogdan, "JoinQueue", "BoothA")
	H.advance(0.5)
	equal(H.last(bogdan, "Traveler").status, "Outside", "nobody works at booth A")
	H.fire(anna, "Operate", "BoothA")
	H.advance(1)
	H.fire(bogdan, "JoinQueue", "BoothA")
	H.advance(0.5)
	equal(H.last(bogdan, "Traveler").status, "Queued")

	-- the guard clears the line until it is his turn
	for _ = 1, 60 do
		if H.last(bogdan, "Traveler").status == "Called" then
			break
		end
		if not playCase(anna, 1) then
			H.advance(0.5)
		end
	end
	equal(H.last(bogdan, "Traveler").status, "Called")
	H.teleport(bogdan, MapRefs.stations()[1].window.Position)
	H.advance(1)
	equal(H.last(bogdan, "Traveler").status, "Inspected")
	clean()
end)

test("the guard's question reaches the player and the chosen answer comes back", function()
	local open = system("Inspection").current(anna)
	truthy(open, "case open")
	H.fire(anna, "Ask", "purpose")
	H.advance(1)
	local _, message = H.last(bogdan, "Question")
	equal(message.args[1], "purpose")
	local options = message.args[2]
	equal(#options, 3)
	local truth = Evaluator.documentedAnswer(open.session.case, "purpose") or open.session.case.answers.purpose
	local index = table.find(options, truth)
	truthy(index, "the truth is among the options")
	H.fire(bogdan, "AnswerQuestion", index)
	H.advance(1)
	local view = H.last(anna, "Case")
	equal(view.log[#view.log].kind, "Answer")
	equal(view.isPlayer, nil, "the guard cannot tell a player from an NPC")
	clean()
end)

test("a wrong answer becomes a contradiction", function()
	local open = system("Inspection").current(anna)
	H.fire(anna, "Ask", "origin")
	H.advance(1)
	local _, message = H.last(bogdan, "Question")
	local truth = open.session.case.answers.origin
	for index, option in message.args[2] do
		if option ~= truth then
			H.fire(bogdan, "AnswerQuestion", index)
			break
		end
	end
	H.advance(1)
	local found = false
	for _, problem in Evaluator.problems(open.session.case, State.ctx) do
		found = found or problem.code == "contradiction"
	end
	truthy(found)
	clean()
end)

test("let in: paid at once, and back in line as somebody else", function()
	local before = PlayerData.get(bogdan).cash
	local weight = PlayerData.get(bogdan).guardWeight
	local passport = H.last(bogdan, "Traveler").documents[1].fields.number
	equal(#H.last(bogdan, "Traveler").pockets, 1, "something to start with")
	H.fire(anna, "Decide", "Approve")
	H.advance(1)
	local state = H.last(bogdan, "Traveler")
	equal(state.status, "Passed")
	equal(state.earned, 35)
	equal(bogdan:GetAttribute("Stamped"), true)
	truthy(PlayerData.get(bogdan).guardWeight > weight, "closer to the gate")
	truthy(PlayerData.get(bogdan).cash >= before + 35, "paid")
	equal(PlayerData.get(bogdan).stats.missions, 1)
	-- running off into the city changes nothing
	H.teleport(bogdan, Vector3.new(0, 0, -100))
	H.advance(GameConfig.Traveler.PassedSeconds)
	state = H.last(bogdan, "Traveler")
	equal(state.status, "Outside", "the next run")
	truthy(state.documents[1].fields.number ~= passport, "a new identity")
	equal(#state.pockets, 1, "packed again")
	equal(MapRefs.inZone("City", bogdan.Character.HumanoidRootPart.Position), false, "outside the wall")
	equal(bogdan:GetAttribute("Stamped"), nil)
	equal(PlayerData.get(bogdan).stats.missions, 1, "paid once")
	clean()
end)

test("through the drain: alarm, taser, handcuffs, cell, new papers", function()
	H.teleport(bogdan, Vector3.new(-144, 0, -40))
	H.advance(2)
	equal(bogdan:GetAttribute("Wanted"), nil, "a moment to turn back")
	H.advance(4)
	equal(bogdan:GetAttribute("Wanted"), true, "alarm")

	H.fire(anna, "LeaveStation")
	H.advance(0.5)
	local taser = anna:FindFirstChildOfClass("Backpack"):FindFirstChild("Taser")
	truthy(taser, "taser in the backpack")
	taser.Parent = anna.Character
	H.teleport(anna, Vector3.new(-144, 0, -20))
	H.advance(0.2)
	local head = anna.Character.Head.Position
	local chest = bogdan.Character.UpperTorso.Position
	H.fire(anna, "Fire", head, (chest - head).Unit)
	H.advance(0.2)
	truthy(Combat.isStunned(bogdan.Character), "stunned")
	local xp = PlayerData.get(anna).xp
	local prompt = bogdan.Character:FindFirstChild("CuffPrompt", true)
	truthy(prompt, "handcuffs prompt")
	H.signal(prompt, "Triggered"):Fire(anna)
	H.advance(0.5)
	equal(H.last(bogdan, "Traveler").status, "Cell")
	truthy(PlayerData.get(anna).xp >= xp + 25, "reward")
	H.advance(GameConfig.Cell.PlayerSeconds + 1)
	equal(H.last(bogdan, "Traveler").status, "Outside")
	clean()
end)

test("through the drain: reach the buyer or stay hidden, for less money", function()
	local function crawl()
		H.teleport(bogdan, Vector3.new(-144, 0, -40))
		H.advance(6)
		equal(H.last(bogdan, "Traveler").status, "Wanted")
	end
	crawl()
	local full = H.last(bogdan, "Traveler").pay
	H.teleport(bogdan, H.last(bogdan, "Traveler").buyer)
	H.advance(1)
	equal(H.last(bogdan, "Traveler").status, "Passed")
	equal(H.last(bogdan, "Traveler").earned, math.floor(full * GameConfig.Traveler.LoudShare))
	H.advance(GameConfig.Traveler.PassedSeconds)
	equal(H.last(bogdan, "Traveler").status, "Outside")
	crawl()
	H.advance(GameConfig.Traveler.EscapeSeconds + 1)
	equal(bogdan:GetAttribute("Wanted"), nil, "they gave up")
	H.advance(GameConfig.Traveler.PassedSeconds + 1)
	equal(H.last(bogdan, "Traveler").status, "Outside", "never a walk through the city")
	clean()
end)

test("cheating clients get nowhere", function()
	local cash = PlayerData.get(bogdan).cash
	H.fire(bogdan, "Buy", "Carbine")
	H.fire(bogdan, "Buy", "Nonsense")
	H.fire(bogdan, "Buy", 12)
	H.fire(bogdan, "Operate", "BoothB") -- not a guard
	H.fire(bogdan, "Decide", "Approve") -- no open case
	H.fire(bogdan, "Fire", Vector3.new(0 / 0, 0, 0), Vector3.new(0, 0, 1))
	H.fire(bogdan, "Fire", Vector3.new(0, 5, 0), Vector3.new(0, 0, 1)) -- no weapon
	H.fire(bogdan, "SetSetting", "cash", "99999")
	H.fire(bogdan, "Ask", string.rep("x", 5000))
	H.fire(bogdan, "Decide")
	for _ = 1, 500 do
		H.fire(bogdan, "Flag", "person")
	end
	H.advance(1)
	equal(PlayerData.get(bogdan).cash, cash)
	equal(bogdan:GetAttribute("Station"), nil)
	equal(PlayerData.owns(bogdan, "Carbine"), false)
	clean()
end)

test("shooting an innocent NPC costs money and does no harm", function()
	H.fire(anna, "Operate", "BoothB")
	H.advance(9)
	H.fire(anna, "LeaveStation")
	H.advance(0.5)
	local victim = H.game:GetService("Workspace").Npcs:FindFirstChild("Traveler")
	truthy(victim, "a traveler")
	PlayerData.update(anna, function(profile)
		profile.cash = 500
		profile.items.Pistol = true
	end)
	Combat.give(anna, { "Pistol" })
	anna:FindFirstChildOfClass("Backpack").Pistol.Parent = anna.Character
	H.teleport(anna, victim.HumanoidRootPart.Position + Vector3.new(0, -3, 12))
	H.advance(0.1)
	local head = anna.Character.Head.Position
	H.fire(anna, "Fire", head, (victim.UpperTorso.Position - head).Unit)
	H.advance(0.3)
	equal(PlayerData.get(anna).cash, 470)
	equal(victim:FindFirstChildOfClass("Humanoid").Health, 100)
	clean()
end)

test("clothes fit the rig, also when it is dressed in the middle of a step", function()
	local Npcs, Looks = system("Npcs"), logic("Looks")
	local Appearance = shared("Appearance")
	local rng = shared("Util/Rng").new(77)
	local look = Looks.appearance(rng)
	local model = Npcs.spawn(look, roblox.CFrame.new(0, 0, 200), "Model")
	local arm = model.LeftUpperArm
	equal(arm.Transparency, 1, "the rig is hidden")

	-- every piece of the arm, seen from the arm
	local function sleeves()
		local list = {}
		for _, item in model:GetChildren() do
			local weld = item.Name == "LookPiece" and item:FindFirstChildOfClass("WeldConstraint")
			if weld and weld.Part0 == arm then
				table.insert(list, arm.CFrame:ToObjectSpace(item.CFrame))
			end
		end
		return list
	end
	local still = sleeves()
	truthy(#still >= 2, "arm and sleeve")
	arm.CFrame = arm.CFrame * roblox.CFrame.Angles(1.1, 0, 0.2) + Vector3.new(0, 0.3, -0.4)
	Appearance.dress(model, look)
	local moving = sleeves()
	equal(#moving, #still, "dressed again, not twice")
	for index, offset in still do
		truthy((offset.Position - moving[index].Position).Magnitude < 0.001, "same place on the arm")
	end

	-- light enough for a crowd, and only the big pieces throw shadows
	local most, shadows = 0, 0
	for _ = 1, 200 do
		local pieces = Appearance.figure(Looks.appearance(rng)):GetChildren()
		most = math.max(most, #pieces)
		local count = 0
		for _, piece in pieces do
			count += if piece.CastShadow then 1 else 0
		end
		shadows = math.max(shadows, count)
	end
	print(`        at most {most} pieces a person, {shadows} with shadows`)
	truthy(most <= 100, "pieces: " .. most)
	truthy(shadows <= 40, "shadows: " .. shadows)
	Npcs.remove(model)
	clean()
end)

test("every event runs and cleans up after itself", function()
	for _, id in { "runner", "storm", "blackout", "inspection", "raid" } do
		if State.endsAt - H.game:GetService("Workspace"):GetServerTimeNow() < 120 then
			waitPhase("Report")
			waitPhase("Shift")
		end
		Events.trigger(id)
		H.advance(30)
		clean(id)
		if id == "blackout" then
			equal(State.blackout, true)
		end
		H.advance(80)
		clean(id)
	end
	equal(State.blackout, false)
	equal(State.inspection, false)
end)

test("a raider can be shot", function()
	if State.phase ~= "Shift" or State.endsAt - H.game:GetService("Workspace"):GetServerTimeNow() < 120 then
		waitPhase("Report")
		waitPhase("Shift")
	end
	local guard = if anna:GetAttribute("Role") == "Guard" then anna else bogdan
	Combat.give(guard, { "Carbine" })
	guard:FindFirstChildOfClass("Backpack").Carbine.Parent = guard.Character
	Events.trigger("raid")
	H.advance(2)
	local raider = H.game:GetService("Workspace").Npcs:FindFirstChild("Raider")
	truthy(raider)
	local humanoid = raider:FindFirstChildOfClass("Humanoid")
	for _ = 1, 40 do
		if humanoid.Health <= 0 then
			break
		end
		H.teleport(guard, raider.HumanoidRootPart.Position + Vector3.new(0, -3, 14))
		local head = guard.Character.Head.Position
		H.fire(guard, "Fire", head, (raider.UpperTorso.Position - head).Unit)
		H.advance(0.15)
	end
	equal(humanoid.Health, 0)
	clean()
end)

test("the draw: shown to everybody, guards start over, travelers climb", function()
	waitPhase("Intermission")
	local function chanceOf(player)
		for _, row in H.last(player, "Odds").rows do
			if row.id == player.UserId then
				return row.chance
			end
		end
	end
	rig(anna, false)
	rig(bogdan, false)
	waitPhase("Briefing")
	local odds = H.last(anna, "Odds")
	equal(#odds.rows, 2)
	equal(odds.drawn, true)
	equal(odds.rows[1].chance, 50, "same weight, same chance")
	truthy(odds.rows[1].picked ~= odds.rows[2].picked, "one guard for two players")
	waitPhase("Shift")
	local guard = if anna:GetAttribute("Role") == "Guard" then anna else bogdan
	local other = if guard == anna then bogdan else anna
	equal(other:GetAttribute("Role"), "Traveler")
	equal(PlayerData.get(guard).guardWeight, GameConfig.Roles.GuardWeight, "starts over")
	H.fire(other, "JoinQueue", "BoothA") -- closed, so this does not count
	H.advance(1)
	local before = chanceOf(other)
	H.fire(guard, "Operate", "BoothA")
	H.advance(1)
	H.fire(other, "JoinQueue", "BoothA")
	H.advance(1)
	truthy(chanceOf(other) > before, "taking part raises the chance")
	truthy(chanceOf(other) > chanceOf(guard))
	equal(chanceOf(other) + chanceOf(guard), 100)
	waitPhase("Report")
	equal(PlayerData.get(other).guardWeight, 1 + GameConfig.Roles.ShiftWeight, "kept for the next draw")
	waitPhase("Intermission")
	rig(other, true)
	-- a client cannot ask for a role any more
	equal(H.game:GetService("ReplicatedStorage").Remotes:FindFirstChild("SetRole"), nil)
	waitPhase("Shift")
	clean()
end)

test("the body search: hide everything and walk in", function()
	local guard = if anna:GetAttribute("Role") == "Guard" then anna else bogdan
	local other = if guard == anna then bogdan else anna
	pack(other, { "fireworks", "forgedMoney" })
	H.fire(other, "Pack", "add", "nonsense")
	H.fire(other, "Pack", "add", "rareEgg")
	H.fire(other, "Pack", "add", "rareEgg")
	H.advance(0.3)
	equal(#H.last(other, "Traveler").pockets, 3, "three pockets, not more")
	H.fire(other, "Pack", "drop", "rareEgg")
	H.advance(0.3)
	toWindow(other, guard)
	H.fire(other, "Pack", "drop", "fireworks")
	H.advance(0.2)
	equal(#H.last(other, "Traveler").pockets, 2, "too late to throw things away")
	local started = H.now()
	H.fire(guard, "Action", "Search", nil)
	H.advance(0.1)
	equal(other.Character.HumanoidRootPart.Anchored, true, "hands up")
	hide(other, true)
	H.advance(3 - (H.now() - started) + 0.2)
	equal(H.last(other, "Search").results[1], "hidden")
	hide(other, true)
	H.advance(4)
	equal(other.Character.HumanoidRootPart.Anchored, false)
	local open = system("Inspection").current(guard)
	equal(open.session.searched, true)
	equal(open.session.found, nil, "nothing found")
	local view = H.last(guard, "Case")
	equal(view.log[#view.log].key, "finding.clean")
	local cash = PlayerData.get(other).cash
	H.fire(guard, "Decide", "Approve")
	H.advance(1)
	equal(H.last(other, "Traveler").status, "Passed")
	H.advance(GameConfig.Traveler.PassedSeconds)
	truthy(PlayerData.get(other).cash >= cash + 85, "paid for both")
	truthy(PlayerData.get(other).stats.bestHaul >= 85)
	truthy(H.last(other, "Traveler").chain >= 1, "a chain begins")
	equal(#H.last(other, "Traveler").pockets, 2, "packed again")
	clean()
end)

test("the body search: a slip, an arrest, and no cheating", function()
	local guard = if anna:GetAttribute("Role") == "Guard" then anna else bogdan
	local other = if guard == anna then bogdan else anna
	if State.endsAt - H.game:GetService("Workspace"):GetServerTimeNow() < 150 then
		rig(guard, true)
		rig(other, false)
		waitPhase("Report")
		waitPhase("Shift")
		guard = if anna:GetAttribute("Role") == "Guard" then anna else bogdan
		other = if guard == anna then bogdan else anna
	end
	pack(other, { "goldBars" })
	toWindow(other, guard)
	H.fire(guard, "Action", "Search", nil)
	H.advance(0.1)
	-- claims to have pressed at the perfect moment, which is still to come
	local payload = H.last(other, "Search")
	H.fire(other, "Hide", (2 - payload.center) / payload.speed)
	H.advance(7)
	local open = system("Inspection").current(guard)
	equal(open.session.found, "goldBars", "found")
	equal(#H.last(other, "Traveler").pockets, 0, "and taken away")
	H.fire(guard, "Decide", "Arrest")
	H.advance(1)
	equal(H.last(other, "Traveler").status, "Cell")
	equal(H.last(other, "Traveler").chain, 0)
	clean()
end)

test("tips reach guards only, and a search without a reason costs money", function()
	local guard = if anna:GetAttribute("Role") == "Guard" then anna else bogdan
	local other = if guard == anna then bogdan else anna
	local TipLine = system("TipLine")
	local look = Travelers.has(other) and H.last(other, "Traveler").appearance
	truthy(look)
	TipLine.consider(look, "BoothB", 100)
	H.advance(5)
	local tips = H.last(guard, "Tips")
	equal(#tips[#tips].clues, 2)
	equal(TipLine.fits(look), true)
	local received = H.last(other, "Tips")
	truthy(received == nil or #received == 0, "travelers hear nothing")
	H.advance(GameConfig.Tips.Lifetime + 1)
	equal(TipLine.fits(look), false, "old news")

	-- wait for somebody honest without a backpack
	for _ = 1, 160 do
		if State.phase ~= "Shift" then
			waitPhase("Shift")
			guard = if anna:GetAttribute("Role") == "Guard" then anna else bogdan
		end
		if not Stations.operatedBy(guard) then
			H.fire(guard, "Operate", "BoothA")
		end
		local open = system("Inspection").current(guard)
		if open and not open.session.decided then
			local case = open.session.case
			if not case.contraband and not TipLine.fits(case.appearance) and not open.session:searchReason() then
				H.fire(guard, "Action", "Search", nil)
				H.advance(6.3)
				local _, message = H.last(guard, "Notice")
				local complained = false
				for index = #H.sent, math.max(1, #H.sent - 40), -1 do
					local item = H.sent[index]
					complained = complained or (item.name == "Notice" and item.args[1] == "notice.complaint")
				end
				truthy(message)
				truthy(complained, "complaint")
				clean()
				return
			end
			H.fire(guard, "Decide", "Deny")
		end
		H.advance(1)
	end
	error("nobody honest came")
end)

test("when the only guard leaves, someone else takes over", function()
	local guard = if anna:GetAttribute("Role") == "Guard" then anna else bogdan
	local other = if guard == anna then bogdan else anna
	H.fire(guard, "Operate", "BoothA")
	H.advance(12)
	H.leave(guard)
	H.advance(3)
	equal(other:GetAttribute("Role"), "Guard")
	equal(Stations.operatedBy(guard), nil)
	clean()
end)

test("progress is saved on leaving and loaded again", function()
	local gone = if anna.Parent then bogdan else anna
	local id = gone.UserId
	H.advance(5)
	local again = H.join("Back", id)
	H.advance(3)
	local profile = PlayerData.get(again)
	truthy(profile, "profile loaded")
	truthy(profile.xp > 0, "experience survived")
	H.leave(again)
	H.advance(3)
	clean()
end)

test("a profile locked by another server is never opened", function()
	local key = "u_555"
	local serde = require("@lune/serde")
	local store = H.data[GameConfig.Save.StoreName]
	store[key] = serde.encode("json", {
		data = { version = 1, cash = 9000, xp = 5000 },
		lock = { server = "someone-else", at = 1_800_000_000 + math.floor(H.now()) + 1000 },
	})
	local player = H.join("Locked", 555)
	H.advance(60)
	truthy(H.kickMessage(player), "kicked instead of starting from zero")
	equal(serde.decode("json", store[key]).data.cash, 9000, "old data untouched")
	clean()
end)

test("when the data service is down nobody starts with an empty profile", function()
	H.dataFails = true
	local player = H.join("Unlucky", 777)
	H.advance(30)
	H.dataFails = false
	truthy(H.kickMessage(player))
	H.advance(20)
	clean()
end)

test("daily challenge: ten travelers, a score, the board, only once", function()
	local player = H.join("Daily", 900)
	H.fire(player, "Ready")
	H.advance(3)
	if player:GetAttribute("Role") == "Guard" then
		waitPhase("Intermission")
	end
	H.fire(player, "Daily", "Start")
	H.advance(1)
	equal(H.last(player, "DailyState").stage, "Playing")
	local Daily = logic("Daily")
	local ctx = Daily.build(Daily.dayNumber(1_800_000_000 + math.floor(H.now())))
	for _ = 1, 10 do
		local open = system("Inspection").current(player)
		truthy(open, "case")
		local best = Evaluator.best(Evaluator.problems(open.session.case, ctx))
		if best == "Arrest" then
			H.fire(player, "Action", "Search", nil)
			H.advance(4.4)
			H.fire(player, "Action", "Registry", nil)
			H.advance(2.2)
			for _, doc in open.session.case.documents do
				H.fire(player, "Action", "UV", doc.id)
				H.advance(1.2)
			end
		end
		H.fire(player, "Decide", best)
		H.advance(3)
	end
	local result = H.last(player, "DailyState")
	equal(result.stage, "Result")
	equal(result.scored, true)
	for _, item in result.results do
		equal(item.grade, "Correct", item.name)
	end
	truthy(result.points >= 1000, "points " .. result.points)
	equal(result.board[1].points, result.points, "on the board")
	H.advance(2)
	H.fire(player, "Daily", "Start")
	H.advance(1)
	H.fire(player, "Daily", "Quit")
	H.advance(1)
	equal(PlayerData.get(player).daily.points, result.points)
	clean()
	H.leave(player)
end)

test("the city can fall, and the next shift starts with a new one", function()
	waitPhase("Shift")
	Duty.changeCity({ security = -500 })
	H.advance(2)
	equal(State.phase, "Report")
	waitPhase("Shift")
	truthy(State.city.stats.security > 50)
	clean()
end)

test("eight players for two hours: nothing breaks, nobody gets stuck", function()
	local crowd = {}
	for index = 1, 8 do
		local player = H.join("P" .. index, 1000 + index)
		table.insert(crowd, player)
		H.fire(player, "Ready")
		H.advance(1)
	end
	local started = H.now()
	local judged, shifts, missions = 0, 0, 0
	system("Travelers").Delivered:connect(function()
		missions += 1
	end)
	local lastPhase = State.phase
	while H.now() - started < 7200 do
		if State.phase ~= lastPhase then
			lastPhase = State.phase
			if lastPhase == "Report" then
				shifts += 1
			end
		end
		for index, player in crowd do
			if State.phase == "Shift" then
				if player:GetAttribute("Role") == "Guard" then
					if not Stations.operatedBy(player) then
						H.fire(player, "Operate", Stations.list()[(index % 3) + 1])
					else
						local open = system("Inspection").current(player)
						if open and not open.session.decided and H.now() >= open.busyUntil and math.random() < 0.25 then
							H.fire(player, "Decide", ({ "Approve", "Approve", "Deny", "Arrest" })[math.random(1, 4)])
							judged += 1
						elseif open and math.random() < 0.1 then
							H.fire(player, "Action", "Search", nil)
						elseif open and math.random() < 0.2 then
							local questions = open.session:questions()
							H.fire(player, "Ask", questions[math.random(1, #questions)])
						end
					end
				else
					local state = H.last(player, "Traveler")
					if state and player.Character and player.Character.Parent then
						if state.status == "Outside" and not state.untilTime then
							if math.random() < 0.5 then
								H.fire(player, "Pack", "add", Smuggling.Goods[math.random(1, 6)].id)
							end
							if math.random() < 0.05 then
								H.teleport(player, Vector3.new(-144, 0, -50)) -- the drain
							else
								H.fire(player, "JoinQueue", ({ "BoothA", "BoothB" })[math.random(1, 2)])
							end
						elseif state.status == "Called" and state.station then
							local folder = H.game:GetService("Workspace").Map.Stations:FindFirstChild(state.station)
							H.teleport(player, folder.Window.Position)
						elseif state.status == "Inspected" then
							H.fire(player, "Hide", math.random() * 1.5)
							H.fire(player, "AnswerQuestion", math.random(1, 3))
						elseif state.status == "Wanted" then
							H.teleport(player, state.buyer)
						end
					end
				end
			end
		end
		H.sent = table.move(H.sent, math.max(1, #H.sent - 600), #H.sent, 1, {})
		H.advance(1)
		-- somebody rage-quits, somebody new arrives
		if math.random() < 0.0015 then
			local index = math.random(1, #crowd)
			H.leave(crowd[index])
			H.advance(2)
			local fresh = H.join("N" .. math.floor(H.now()), 5000 + math.floor(H.now()))
			crowd[index] = fresh
			H.fire(fresh, "Ready")
		end
		if #H.errors > 0 then
			clean("after " .. math.floor(H.now() - started) .. " s")
		end
	end
	print(`        {shifts} shifts, {judged} decisions, {missions} deliveries`)
	truthy(shifts >= 12, "shifts keep coming: " .. shifts)
	truthy(judged > 250, "decisions: " .. judged)
	truthy(missions > 40, "deliveries: " .. missions)
	local npcs = #H.game:GetService("Workspace").Npcs:GetChildren()
	truthy(npcs < 40, "NPCs left in the world: " .. npcs)
	for _, player in crowd do
		truthy(player.Character and player.Character.Parent, player.Name .. " has a body")
	end
end)

test("the server closes only after everybody is saved", function()
	truthy(H.close(), "BindToClose finished")
	for _, player in H.players do
		local raw = H.data[GameConfig.Save.StoreName]["u_" .. player.UserId]
		truthy(raw, player.Name .. " saved")
		truthy(not string.find(raw, '"lock"'), "lock released")
	end
	clean()
end)

if H.warnings then
	local seen = {}
	for _, line in H.warnings do
		if not seen[line] and not string.find(line, "502") then
			seen[line] = true
			print("  warning: " .. line)
		end
	end
end
Check.finish("game")
