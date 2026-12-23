--!strict
-- Small deterministic generator (mulberry32). The same seed gives the same
-- travelers on every server, which is what the daily challenge relies on.

local Rng = {}
Rng.__index = Rng

export type Rng = typeof(setmetatable({} :: { state: number }, Rng))

local function mul32(a: number, b: number): number
	local aHigh = bit32.rshift(a, 16)
	local aLow = bit32.band(a, 0xFFFF)
	local high = bit32.band(aHigh * b, 0xFFFF)
	return bit32.band(high * 65536 + aLow * b, 0xFFFFFFFF)
end

function Rng.new(seed: number): Rng
	return setmetatable({ state = bit32.band(math.floor(seed), 0xFFFFFFFF) }, Rng)
end

-- [0, 1)
function Rng.next(self: Rng): number
	self.state = bit32.band(self.state + 0x6D2B79F5, 0xFFFFFFFF)
	local t = self.state
	t = mul32(bit32.bxor(t, bit32.rshift(t, 15)), bit32.bor(t, 1))
	t = bit32.bxor(t, bit32.band(t + mul32(bit32.bxor(t, bit32.rshift(t, 7)), bit32.bor(t, 61)), 0xFFFFFFFF))
	return bit32.bxor(t, bit32.rshift(t, 14)) / 4294967296
end

function Rng.int(self: Rng, low: number, high: number): number
	return low + math.floor(self:next() * (high - low + 1))
end

function Rng.chance(self: Rng, probability: number): boolean
	return self:next() < probability
end

function Rng.pick<T>(self: Rng, list: { T }): T
	return list[self:int(1, #list)]
end

-- Picks an element different from `except` (falls back to it if alone).
function Rng.pickOther<T>(self: Rng, list: { T }, except: T): T
	local others: { T } = {}
	for _, item in list do
		if item ~= except then
			table.insert(others, item)
		end
	end
	if #others == 0 then
		return except
	end
	return self:pick(others)
end

function Rng.shuffle<T>(self: Rng, list: { T }): { T }
	local copy = table.clone(list)
	for i = #copy, 2, -1 do
		local j = self:int(1, i)
		copy[i], copy[j] = copy[j], copy[i]
	end
	return copy
end

-- weights: { key = weight }. Keys are sorted so the result is deterministic.
function Rng.weighted(self: Rng, weights: { [string]: number }): string
	local keys: { string } = {}
	local total = 0
	for key, weight in weights do
		table.insert(keys, key)
		total += weight
	end
	table.sort(keys)
	local roll = self:next() * total
	for _, key in keys do
		roll -= weights[key]
		if roll < 0 then
			return key
		end
	end
	return keys[#keys]
end

return Rng
