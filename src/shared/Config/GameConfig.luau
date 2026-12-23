--!strict
-- Balance numbers. Change the game here, not in the services.

return {
	-- Working names: change them here and the whole game follows.
	GameName = "Poarta",
	CityName = "Vardena",
	DefaultLocale = "en",

	Phases = {
		Intermission = 20,
		Briefing = 14,
		Shift = 420,
		Report = 20,
	},

	Roles = {
		MaxGuards = 4,
		PlayersPerGuard = 3, -- one guard for every 3 players
		-- Weights in the draw for the next shift. A traveler collects them, a
		-- guard starts over.
		StartWeight = 2,
		GuardWeight = 1, -- after a shift at the gate
		ShiftWeight = 2, -- for a shift as a traveler
		DeliveryWeight = 0.5, -- for every delivery
		MaxWeight = 14,
		DrawSeconds = 5, -- how long the draw is shown
	},

	Queue = {
		NpcTarget = 3, -- NPCs kept waiting at every open station
		NpcWithPlayers = 2, -- fewer while a player waits: runs should be short
		MaxLength = 6,
		SpawnInterval = 4,
		PlayerArriveTimeout = 25,
	},

	Actions = { -- seconds a guard spends on each check
		Search = 6,
		SearchDog = 4.2,
		UV = 1,
		Stress = 1.5,
		Registry = 2,
	},

	PlayerAnswerTime = 8,

	Pay = {
		Correct = 40,
		Partial = 15,
		CorrectXp = 20,
		PartialXp = 8,
		FlagBonus = 6,
		FlagPenalty = 4,
		CitationFine = 15,
		ComplaintFine = 15, -- searched without a reason, and found nothing
		NervousAt = 60, -- a stress reading that counts as a reason
		SevereFine = 35,
		StreakStep = 5, -- extra cash per consecutive correct decision
		StreakCap = 30,
		WantedReward = 60,
		CatchRunner = 50,
		DefeatRaider = 35,
	},

	CitationDelay = { 5, 11 },
	IncidentDelay = { 30, 75 },

	-- One small personal goal per shift, so every shift has a reason of its own.
	Goals = {
		{ id = "correct", target = 6, fromDay = 1, cash = 60, xp = 30 },
		{ id = "streak", target = 4, fromDay = 2, cash = 70, xp = 35 },
		{ id = "evidence", target = 4, fromDay = 2, cash = 70, xp = 35 },
		{ id = "arrests", target = 2, fromDay = 3, cash = 90, xp = 45 },
	},

	Tips = {
		Smuggler = 45, -- percent of NPC smugglers somebody calls about
		Innocent = 7, -- percent of honest people somebody calls about
		Delay = { 1, 4 }, -- seconds after they got in line
		Lifetime = 80,
		MaxOpen = 4,
	},

	Bribe = { AuditChance = 0.3, FineMultiplier = 3 },

	City = {
		Start = { security = 70, economy = 60, health = 70, trust = 60 },
		Drift = 1, -- pull back toward the start value, per shift
	},

	Cell = { PlayerSeconds = 25 },

	Traveler = {
		IllegalEntryGrace = 3, -- seconds inside the city without a stamp before the alarm
		EscapeSeconds = 45, -- stay free this long after the alarm and it counts
		Xp = 25,
		ReachRadius = 8,
		PassedSeconds = 3.5, -- time to enjoy it before the next run
		DeniedSeconds = 4,
		LoudShare = 0.6, -- pay while the alarm is still on
		EmptyPay = 20, -- for a walk with empty pockets
		HarmShare = 0.5, -- damage of one delivery, divided by the number of travelers
		StressPerItem = 7,
		PressTolerance = 0.6, -- seconds a slow connection may explain
		ResultSeconds = 0.35, -- how long "hidden" or "found" is shown
	},

	Events = {
		FirstAfter = 70,
		Interval = { 60, 105 },
	},

	Save = { Interval = 60, LockTimeout = 180, StoreName = "PoartaProfiles_v1" },
}
