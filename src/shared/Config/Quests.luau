--!strict
-- What player travelers do once they are in the city. Every quest belongs to
-- the reason they came: honest ones follow the purpose written in the papers,
-- the others follow the secret.
--
-- A step is finished at its places:
--   order = "all"    every place once, in any order (the default)
--   order = "find"   only one of the places is right, nobody knows which
--   order = "riddle" one place of the list, described by a riddle, no marker
-- hold: seconds to stay there · unseen: no guard may be near · limit: seconds
-- for the whole step, being late costs pay · carry: what everybody can see in
-- the player's hands. Texts: quest.<id>.* in the locale.

export type Step = {
	places: { string },
	order: string?,
	hold: number?,
	unseen: boolean?,
	limit: number?,
	carry: string?,
}

export type Quest = {
	kind: string, -- clean, refugee, smuggler, spy
	purpose: string?, -- for honest travelers
	pay: number,
	steps: { Step },
}

local Quests = {}

Quests.List = {
	-- work
	firstday = {
		kind = "clean",
		purpose = "work",
		pay = 80,
		steps = {
			{ places = { "workshop" } },
			{ places = { "warehouse" }, hold = 2 },
			{ places = { "powerstation" }, hold = 6, carry = "crate" },
		},
	},
	deliveries = {
		kind = "clean",
		purpose = "work",
		pay = 80,
		steps = {
			{ places = { "bakery" }, hold = 2 },
			{ places = { "clinic", "townhall", "home" }, limit = 75, carry = "bread" },
		},
	},
	-- family
	birthday = {
		kind = "clean",
		purpose = "family",
		pay = 65,
		steps = {
			{ places = { "bakery" }, hold = 2 },
			{ places = { "home" }, limit = 20, carry = "cake" },
		},
	},
	-- transit
	lastbus = {
		kind = "clean",
		purpose = "transit",
		pay = 65,
		steps = {
			{ places = { "townhall" }, hold = 2 },
			{ places = { "terminal" }, limit = 30 },
		},
	},
	-- tourism
	postcards = {
		kind = "clean",
		purpose = "tourism",
		pay = 70,
		steps = {
			{ places = { "townhall", "square", "bakery" }, hold = 3 },
			{ places = { "terminal" } },
		},
	},
	-- something is wrong with the papers
	shelter = {
		kind = "refugee",
		pay = 80,
		steps = {
			{ places = { "clinic" }, hold = 4 },
			{ places = { "safehouse" } },
		},
	},
	sister = {
		kind = "refugee",
		pay = 90,
		steps = {
			{ places = { "square", "clinic", "terminal", "home" }, order = "find", hold = 1.5 },
			{ places = { "safehouse" } },
		},
	},
	-- smugglers
	deaddrop = {
		kind = "smuggler",
		pay = 125,
		steps = {
			{ places = { "warehouse" }, hold = 4, unseen = true },
			{ places = { "square" }, hold = 3 },
		},
	},
	buyers = {
		kind = "smuggler",
		pay = 140,
		steps = {
			{ places = { "safehouse", "terminal", "workshop" }, hold = 2, unseen = true },
			{ places = { "home" } },
		},
	},
	-- spies
	blueprints = {
		kind = "spy",
		pay = 140,
		steps = {
			{ places = { "powerstation" }, hold = 5, unseen = true },
			{ places = { "safehouse" }, hold = 4 },
		},
	},
	bug = {
		kind = "spy",
		pay = 135,
		steps = {
			{ places = { "townhall" }, hold = 4, unseen = true },
			{ places = { "square" }, hold = 6 },
		},
	},
	letters = {
		kind = "spy",
		pay = 155,
		steps = {
			{ places = { "bakery", "clinic", "workshop", "townhall" }, order = "riddle", hold = 1 },
			{ places = { "square", "terminal", "powerstation", "warehouse" }, order = "riddle", hold = 1 },
			{ places = { "home", "safehouse" }, order = "riddle", hold = 1 },
		},
	},
} :: { [string]: Quest }

Quests.Count = 0
for _ in Quests.List do
	Quests.Count += 1
end

-- One extra wish per journey, on top of the quest.
Quests.Bonuses = { "quiet", "flawless", "unsearched", "swift" }

Quests.Props = {
	crate = { size = Vector3.new(1.7, 1.2, 1.2), color = Color3.fromRGB(134, 100, 62), material = "WoodPlanks" },
	bread = { size = Vector3.new(1.5, 1, 1.1), color = Color3.fromRGB(196, 148, 86), material = "Fabric" },
	cake = { size = Vector3.new(1.2, 0.8, 1.2), color = Color3.fromRGB(240, 214, 220), material = "SmoothPlastic" },
} :: { [string]: { size: Vector3, color: Color3, material: string } }

return Quests
