--!strict
-- Ranks and the equipment shop.

export type RankSpec = { id: string, xp: number, weapons: { string } }
export type ItemSpec = {
	id: string,
	price: number,
	rank: number,
	kind: "Tool" | "Weapon" | "Style" | "Smuggling",
	order: number,
}

local Progression = {}

Progression.Ranks = {
	{ id = "cadet", xp = 0, weapons = { "Taser" } },
	{ id = "guard", xp = 200, weapons = { "Taser" } },
	{ id = "corporal", xp = 600, weapons = { "Taser" } },
	{ id = "sergeant", xp = 1400, weapons = { "Taser" } },
	{ id = "lieutenant", xp = 3000, weapons = { "Taser" } },
	{ id = "captain", xp = 6000, weapons = { "Taser" } },
	{ id = "chief", xp = 12000, weapons = { "Taser" } },
} :: { RankSpec }

Progression.Items = {
	UVLamp = { id = "UVLamp", price = 150, rank = 1, kind = "Tool", order = 1 },
	Registry = { id = "Registry", price = 300, rank = 2, kind = "Tool", order = 2 },
	StressMeter = { id = "StressMeter", price = 450, rank = 2, kind = "Tool", order = 3 },
	SearchDog = { id = "SearchDog", price = 900, rank = 3, kind = "Tool", order = 4 },
	-- for travelers, see Config/Smuggling
	HiddenPocket = { id = "HiddenPocket", price = 350, rank = 1, kind = "Smuggling", order = 9 },
	DoubleLining = { id = "DoubleLining", price = 600, rank = 2, kind = "Smuggling", order = 10 },
	SecretPhone = { id = "SecretPhone", price = 800, rank = 2, kind = "Smuggling", order = 11 },
	Pistol = { id = "Pistol", price = 600, rank = 2, kind = "Weapon", order = 5 },
	Carbine = { id = "Carbine", price = 1800, rank = 4, kind = "Weapon", order = 6 },
	UniformWinter = { id = "UniformWinter", price = 400, rank = 1, kind = "Style", order = 7 },
	UniformParade = { id = "UniformParade", price = 1200, rank = 4, kind = "Style", order = 8 },
} :: { [string]: ItemSpec }

function Progression.rankFor(xp: number): number
	local rank = 1
	for index, spec in Progression.Ranks do
		if xp >= spec.xp then
			rank = index
		end
	end
	return rank
end

-- Progress inside the current rank, 0..1 (1 at the last rank).
function Progression.progress(xp: number): number
	local rank = Progression.rankFor(xp)
	local current = Progression.Ranks[rank]
	local following = Progression.Ranks[rank + 1]
	if not following then
		return 1
	end
	return math.clamp((xp - current.xp) / (following.xp - current.xp), 0, 1)
end

function Progression.sortedItems(): { ItemSpec }
	local list: { ItemSpec } = {}
	for _, item in Progression.Items do
		table.insert(list, item)
	end
	table.sort(list, function(a: ItemSpec, b: ItemSpec)
		return a.order < b.order
	end)
	return list
end

return Progression
