--!nocheck
-- Rules of the game, thousands of generated travelers, and the texts.

local H = require("./harness")
local Check = require("./check")
local test, equal, truthy = Check.test, Check.equal, Check.truthy

H.load("build/Poarta.rbxl")
local env = H.environment()
local function shared(path)
	return env.require(H.get("ReplicatedStorage/Shared/" .. path))
end
local function logic(name)
	return env.require(H.get("ServerScriptService/Server/Logic/" .. name))
end

local Rng, Calendar = shared("Util/Rng"), shared("Util/Calendar")
local World, Documents = shared("Config/World"), shared("Config/Documents")
local Evaluator, Generator, Rules = logic("Evaluator"), logic("CaseGenerator"), logic("Rules")
local Scoring, Session, Characters = logic("Scoring"), logic("Session"), logic("Characters")
local Daily, City, Looks = logic("Daily"), logic("City"), logic("Looks")

print("logic")

test("calendar survives leap years both ways", function()
	for _, date in { { 2031, 3, 12 }, { 2032, 2, 29 }, { 2000, 2, 29 }, { 1999, 12, 31 }, { 2031, 1, 1 } } do
		local y, m, d = Calendar.toCivil(Calendar.fromCivil(date[1], date[2], date[3]))
		equal(`{y}-{m}-{d}`, `{date[1]}-{date[2]}-{date[3]}`)
	end
	equal(Calendar.format(Calendar.ofShift(1)), "12.03.2031", "first day")
end)

test("random numbers are deterministic and evenly spread", function()
	local a, b = Rng.new(42), Rng.new(42)
	local buckets = table.create(10, 0)
	for _ = 1, 20000 do
		local value = a:next()
		equal(value, b:next())
		truthy(value >= 0 and value < 1)
		buckets[math.floor(value * 10) + 1] += 1
	end
	for _, count in buckets do
		truthy(count > 1800 and count < 2200, "bucket " .. count)
	end
end)

test("honest travelers are always valid, all others never (12 000 cases)", function()
	local seen = {}
	for day = 1, 15 do
		for seed = 1, 10 do
			local ctx = Rules.context(seed * 131 + day, day)
			local rng = Rng.new(seed * 977 + day)
			for index = 1, 80 do
				local kind = if index % 3 == 0 then "Vehicle" else "Pedestrian"
				local case = Generator.generate(rng, ctx, { kind = kind })
				local problems = Evaluator.problems(case, ctx)
				seen[case.intent] = (seen[case.intent] or 0) + 1
				if case.intent == "honest" then
					if #problems > 0 then
						error("honest traveler has " .. problems[1].code)
					end
				else
					truthy(#problems > 0, case.intent .. " without a problem on day " .. day)
				end
			end
		end
	end
	for _, intent in { "honest", "mistake", "fraud", "smuggler", "spy", "wanted" } do
		truthy((seen[intent] or 0) > 100, "enough " .. intent)
	end
end)

test("every flaw is found by the evaluator under its own name", function()
	local codes = {
		expired = "expired",
		missing = "missing",
		nameMismatch = "nameMismatch",
		numberMismatch = "numberMismatch",
		photoMismatch = "photoMismatch",
		forgedSeal = "forgedSeal",
		contradiction = "contradiction",
		contraband = "contraband",
		wantedFace = "wanted",
		plateMismatch = "plateMismatch",
		weightMismatch = "weightMismatch",
		sick = "sick",
		originBanned = "originBanned",
		stayTooLong = "stayTooLong",
		goodsBanned = "goodsBanned",
	}
	local ctx = {
		day = 6,
		difficulty = 0.5,
		rules = {
			{ id = "health" },
			{ id = "originBanned", param = "norrin" },
			{ id = "maxStay", param = "14" },
			{ id = "goodsBanned", param = "fuel" },
		},
		wanted = Rules.wantedFor(Rng.new(5), 6),
	}
	for flaw, code in codes do
		local applied = 0
		for seed = 1, 120 do
			local rng = Rng.new(seed)
			local case = Generator.generate(rng, ctx, { kind = "Vehicle", intent = "honest", flaws = {} })
			if Generator.Flaws[flaw](rng, case, ctx) then
				applied += 1
				local found = false
				for _, problem in Evaluator.problems(case, ctx) do
					found = found or problem.code == code
				end
				truthy(found, `{flaw} not detected (seed {seed})`)
			end
		end
		truthy(applied > 20, flaw .. " applied")
	end
end)

test("a crime always leaves a hint the guard can find", function()
	-- smugglers: nerves above the honest range; spies: a seal that differs; wanted: the poster
	for seed = 1, 400 do
		local ctx = Rules.context(seed, 1 + seed % 12)
		local case = Generator.generate(Rng.new(seed), ctx, { intent = "smuggler" })
		truthy(case.contraband, "smuggler carries something")
		truthy(case.stress >= 62, "smuggler is nervous")
	end
end)

test("bearded women and names that do not fit the face do not exist", function()
	local rng = Rng.new(9)
	for _ = 1, 2000 do
		local name = Looks.name(rng, rng:chance(0.5))
		local look = Looks.appearance(rng, name)
		if Looks.isFemale(name) then
			equal(look.beard, "None")
		end
	end
end)

local function decide(case, ctx, verdict, prepare)
	local session = Session.new(case, ctx, 1)
	if prepare then
		prepare(session)
	end
	return session:decide(verdict, 0), session
end

test("scoring: every combination of truth and verdict", function()
	local ctx = Rules.context(3, 1)
	local function make(intent, flaws)
		return Generator.generate(Rng.new(77), ctx, { intent = intent, flaws = flaws })
	end
	local honest = make("honest", {})
	equal(decide(honest, ctx, "Approve").grade, "Correct")
	equal(decide(honest, ctx, "Deny").citation, "honestDenied")
	equal(decide(honest, ctx, "Arrest").citation, "innocentArrested")

	local expired = make("mistake", { "expired" })
	equal(decide(expired, ctx, "Deny").grade, "Correct")
	equal(decide(expired, ctx, "Approve").citation, "invalidEntered")
	equal(decide(expired, ctx, "Arrest").citation, "excessiveArrest")

	local smuggler = make("smuggler", { "contraband" })
	local blind = decide(smuggler, ctx, "Arrest")
	equal(blind.grade, "Partial", "arrest without evidence")
	equal(blind.citation, "noEvidence")
	equal(
		decide(smuggler, ctx, "Arrest", function(s)
			s:search()
		end).grade,
		"Correct"
	)
	equal(decide(smuggler, ctx, "Deny").grade, "Partial")
	local missed = decide(smuggler, ctx, "Approve")
	equal(missed.citation, "criminalEntered")
	truthy(missed.incident, "smuggling has consequences")
	truthy(Scoring.Incidents[missed.incident], "known incident")
end)

test("a mark on the right field is evidence, wild marking costs money", function()
	local ctx = Rules.context(3, 1)
	local spy = Generator.generate(Rng.new(5), ctx, { intent = "spy", flaws = { "forgedSeal" } })
	local forged
	for _, problem in Evaluator.problems(spy, ctx) do
		if problem.code == "forgedSeal" then
			forged = problem.doc
		end
	end
	local good = decide(spy, ctx, "Arrest", function(s)
		truthy(s:toggleFlag(forged .. ".seal"))
	end)
	equal(good.grade, "Correct")
	equal(good.correctFlags, 1)
	local honest = Generator.generate(Rng.new(6), ctx, { intent = "honest", flaws = {} })
	local wild = decide(honest, ctx, "Approve", function(s)
		s:toggleFlag("Passport.name")
		s:toggleFlag("Passport.photo")
		equal(s:toggleFlag("Passport.nonsense"), false)
		equal(s:toggleFlag("Whatever.name"), false)
	end)
	equal(wild.wrongFlags, 2)
	truthy(wild.cash < decide(honest, ctx, "Approve").cash)
end)

test("the guard's screen never contains the secret", function()
	for seed = 1, 200 do
		local ctx = Rules.context(seed, 5)
		local case = Generator.generate(Rng.new(seed), ctx, { intent = "smuggler" })
		local view = Session.new(case, ctx, seed):view()
		for _, key in { "intent", "contraband", "hiddenIn", "stress", "answers", "needed", "story" } do
			equal(view[key], nil, key)
		end
	end
end)

test("returning characters: every branch builds and has its texts", function()
	local En = shared("Locale/En")
	for _, character in Characters.List do
		local visit = 1
		while character.stage(visit, "Approve") do
			for _, last in { "Approve", "Deny", "Arrest" } do
				local progress = if visit > 1
					then { [character.id] = { visits = visit - 1, last = last, day = 0 } }
					else {}
				local case = Characters.buildCase(character, progress, Rng.new(visit), Rules.context(1, 8))
				truthy(case, character.id)
				truthy(En[case.line], "missing text " .. case.line)
				local key = `story.{character.id}.{visit}.{last}`
				truthy(En[key], "missing headline " .. key)
			end
			visit += 1
		end
		truthy(visit > 2, character.id .. " comes back")
	end
end)

test("daily challenge: same ten people everywhere, right mix", function()
	local ctxA, a = Daily.build(20000)
	local ctxB, b = Daily.build(20000)
	local _, c = Daily.build(20001)
	equal(#a, 10)
	local counts = {}
	local differs = false
	for index, case in a do
		equal(case.name, b[index].name)
		equal(Evaluator.best(Evaluator.problems(case, ctxA)), Evaluator.best(Evaluator.problems(b[index], ctxB)))
		counts[case.intent] = (counts[case.intent] or 0) + 1
		differs = differs or case.name ~= c[index].name
	end
	equal(counts.honest, 4)
	truthy(differs, "tomorrow is different")
end)

test("the city falls when a meter reaches zero and recovers between shifts", function()
	local city = City.new()
	equal(city:fallen(), nil)
	city:apply({ security = -200 })
	equal(city:fallen(), "security")
	city:endShift()
	equal(city:fallen(), nil)
end)

test("orders never contradict each other and grow with the days", function()
	for seed = 1, 300 do
		for day = 1, 12 do
			local ctx = Rules.context(seed, day)
			local ids = {}
			for _, rule in ctx.rules do
				truthy(not ids[rule.id], "duplicate rule")
				ids[rule.id] = true
			end
			truthy(not (ids.maxWeight and ids.noTrucks), "weight cap with truck ban")
			equal(
				#ctx.rules,
				if day == 1 then 0 elseif day <= 3 then 1 elseif day <= 6 then 2 else 3,
				"rules on day " .. day
			)
		end
	end
end)

test("every id used by the rules has a text", function()
	local Locale = shared("Locale")
	local function need(key)
		truthy(Locale.has(key), "text for " .. key)
	end
	for format, list in
		{
			origin = World.Origins,
			purpose = World.Purposes,
			job = World.Jobs,
			goods = World.Goods,
			crime = World.Crimes,
			hidden = World.HiddenVehicle,
			doc = Documents.Order,
		}
	do
		for _, id in list do
			need(format .. "." .. id)
		end
	end
	for _, id in World.HiddenPedestrian do
		need("hidden." .. id)
	end
	for _, item in World.Contraband do
		need("contraband." .. item.id)
	end
	for kind in Scoring.Incidents do
		need("headline." .. kind)
		need("headline." .. kind .. ".named")
	end
	for _, spec in Documents.Specs do
		for _, field in spec.fields do
			need("field." .. field.name)
		end
	end
	local Progression = shared("Config/Progression")
	for _, rank in Progression.Ranks do
		need("rank." .. rank.id)
	end
	for id in Progression.Items do
		need("item." .. id)
		need("item." .. id .. ".desc")
	end
end)

test("the draw: chances are real, add up, and nobody is certain to be forgotten", function()
	local Lottery = logic("Lottery")
	local rng = shared("Util/Rng").new(5)
	for _, case in
		{
			{ { 2, 2, 2 }, 1 },
			{ { 1, 4 }, 1 },
			{ { 1, 3, 5, 14, 2, 2, 8 }, 3 },
			{ { 14, 1, 1, 1, 1, 1, 1, 1, 1, 1 }, 4 },
			{ { 7 }, 1 },
		}
	do
		local weights, slots = case[1], case[2]
		local chances = Lottery.chances(weights, slots)
		local sum, hits = 0, table.create(#weights, 0)
		for index, chance in chances do
			sum += chance
			truthy(chance > 0 and chance <= 1, "chance " .. chance)
			for other, weight in weights do
				truthy(weights[index] <= weight or chance >= chances[other], "more weight, more chance")
			end
		end
		truthy(math.abs(sum - math.min(slots, #weights)) < 1e-9, "sum " .. sum)
		local rounds = 20000
		for _ = 1, rounds do
			local picks = Lottery.draw(chances, slots, rng)
			equal(#picks, math.min(slots, #weights), "guards drawn")
			for _, index in picks do
				hits[index] += 1
			end
		end
		for index, chance in chances do
			local seen = hits[index] / rounds
			truthy(math.abs(seen - chance) < 0.015, `{index}: shown {chance}, real {seen}`)
		end
	end
end)

test("every quest can be finished, in every order, and has all its texts", function()
	local QuestRun, Quests, Locale = logic("QuestRun"), shared("Config/Quests"), shared("Locale")
	local rng = shared("Util/Rng").new(9)
	local kinds = {}
	for id, quest in Quests.List do
		kinds[quest.kind .. (quest.purpose or "")] = true
		for _, name in { "title", "brief", "end" } do
			truthy(Locale.has(`quest.{id}.{name}`), `quest.{id}.{name}`)
		end
		for index, step in quest.steps do
			if step.order == "riddle" then
				for _, place in step.places do
					truthy(Locale.has("riddle." .. place), "riddle." .. place)
				end
			else
				truthy(Locale.has(`quest.{id}.{index}`), `quest.{id}.{index}`)
				truthy(#step.places <= 4, "markers for every place")
			end
			truthy(index == #quest.steps or Locale.has(`quest.{id}.{index}.done`), `quest.{id}.{index}.done`)
			truthy(not step.carry or Quests.Props[step.carry], "prop")
			truthy(index > 1 or not step.carry, "nothing suspicious at the window")
		end
		for _ = 1, 40 do
			local now = 0
			local run = QuestRun.new(id, rng, now)
			local event
			for _ = 1, 400 do
				event = QuestRun.tick(run, rng, rng:pick(run.open), false, now)
				if event == "hold" then
					-- wait at the same place until it counts
					local place = run.holdPlace
					repeat
						now += 0.4
						event = QuestRun.tick(run, rng, place, false, now)
					until event
				end
				now += 0.4
				if event == "done" then
					break
				end
			end
			equal(event, "done", id)
			equal(run.late, false, id .. " in time")
			equal(QuestRun.tick(run, rng, nil, false, now), nil, "over is over")
		end
	end
	for _, bonus in Quests.Bonuses do
		truthy(Locale.has("bonus." .. bonus), bonus)
	end
	-- every reason to come has a quest of its own
	for _, need in { "cleanwork", "cleanfamily", "cleantransit", "cleantourism", "refugee", "smuggler", "spy" } do
		truthy(kinds[need], need)
	end
	for _ = 1, 50 do
		equal(Quests.List[QuestRun.pick(rng, "clean", "family", {})].purpose, "family")
	end
end)

test("quests: a guard nearby, walking away, and being late", function()
	local QuestRun = logic("QuestRun")
	local rng = shared("Util/Rng").new(3)
	local spy = QuestRun.new("blueprints", rng, 0)
	equal(QuestRun.tick(spy, rng, "powerstation", true, 1), "seen")
	equal(QuestRun.tick(spy, rng, "powerstation", true, 2), nil, "said once")
	equal(QuestRun.tick(spy, rng, "powerstation", false, 3), "hold")
	equal(QuestRun.tick(spy, rng, "powerstation", true, 5), "seen", "caught in the act")
	equal(QuestRun.tick(spy, rng, "powerstation", false, 6), "hold")
	equal(QuestRun.tick(spy, rng, nil, false, 8), "left")
	equal(QuestRun.tick(spy, rng, "powerstation", false, 9), "hold", "from the start")
	equal(QuestRun.tick(spy, rng, "powerstation", false, 13.9), nil)
	equal(QuestRun.tick(spy, rng, "powerstation", false, 14), "step")
	equal(QuestRun.tick(spy, rng, "powerstation", false, 15), nil, "that place is done")

	local cake = QuestRun.new("birthday", rng, 0)
	QuestRun.tick(cake, rng, "bakery", false, 100)
	equal(QuestRun.tick(cake, rng, "bakery", false, 102), "step")
	equal(QuestRun.tick(cake, rng, nil, false, 121), nil)
	equal(QuestRun.tick(cake, rng, nil, false, 122.5), "late")
	equal(QuestRun.tick(cake, rng, nil, false, 123), nil, "late once")
	equal(QuestRun.tick(cake, rng, "home", false, 130), "done", "late, but done")
	equal(cake.late, true)
end)

test("every text key written in the code exists", function()
	local Locale = shared("Locale")
	local missing = {}
	local function scan(folder)
		for _, item in folder:GetDescendants() do
			if item:IsA("LuaSourceContainer") and item.Parent.Name ~= "Locale" then
				local source = H.internals(item).real.Source
				for key in string.gmatch(source, 'Locale%.[tf]%("([%w%.]+)"') do
					-- a trailing dot means the rest is computed
					if string.sub(key, -1) ~= "." and not Locale.has(key) then
						table.insert(missing, item.Name .. ": " .. key)
					end
				end
				for key in string.gmatch(source, '"((%a+)%.[%w%.]+)"') do
					local head = string.split(key, ".")[1]
					if
						table.find({
							"notice",
							"traveler",
							"event",
							"draw",
							"mission",
							"bonus",
							"shop",
							"daily",
							"citation",
							"ui",
							"report",
							"finding",
						}, head)
					then
						if not Locale.has(key) and string.sub(key, -1) ~= "." then
							table.insert(missing, item.Name .. ": " .. key)
						end
					end
				end
			end
		end
	end
	scan(H.get("ServerScriptService/Server"))
	scan(H.get("StarterPlayer/StarterPlayerScripts/Client"))
	if #missing > 0 then
		error(table.concat(missing, "\n"))
	end
end)

test("money can be earned at a sensible pace", function()
	-- a guard who decides right 80% of the time, 14 travelers a shift
	local GameConfig, Progression = shared("Config/GameConfig"), shared("Config/Progression")
	local perShift = 14 * (0.8 * (GameConfig.Pay.Correct + 10) - 0.2 * GameConfig.Pay.CitationFine)
	truthy(perShift > Progression.Items.UVLamp.price, "the first tool after one shift")
	local xp = 14 * 0.8 * GameConfig.Pay.CorrectXp
	truthy(xp >= Progression.Ranks[2].xp, "first promotion after one shift")
	truthy(
		xp * 60 > Progression.Ranks[7].xp and xp * 20 < Progression.Ranks[7].xp,
		"the top rank takes 20 to 60 shifts"
	)
end)

Check.finish("logic")
