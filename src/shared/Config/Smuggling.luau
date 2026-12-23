--!strict
-- What a traveler can hide, how well, and how the body search works. Client
-- and server share the movement of the marker, so both see the same thing.

export type Good = {
	id: string,
	icon: string,
	pay: number,
	zone: number, -- width of the green part of the bar, 0..1
	heat: number, -- added to the risk of a tip-off, in percent
}

local Smuggling = {}

-- From easy and cheap to nerve-racking and expensive.
Smuggling.Goods = {
	{ id = "fireworks", icon = "🎆", pay = 35, zone = 0.3, heat = 6 },
	{ id = "forgedMoney", icon = "💵", pay = 50, zone = 0.25, heat = 9 },
	{ id = "rareEgg", icon = "🥚", pay = 65, zone = 0.21, heat = 11 },
	{ id = "stolenArt", icon = "🖼️", pay = 80, zone = 0.18, heat = 14 },
	{ id = "spyRadio", icon = "📻", pay = 100, zone = 0.15, heat = 18 },
	{ id = "goldBars", icon = "🪙", pay = 130, zone = 0.12, heat = 23 },
} :: { Good }

Smuggling.Pockets = 3
Smuggling.Risk = { Base = 12, Max = 85 } -- percent
Smuggling.Speed = 0.8 -- how many times per second the marker crosses the bar
Smuggling.SpeedStep = 0.12 -- faster with every pocket
Smuggling.ChainStep = 0.1 -- extra pay for every success in a row
Smuggling.ChainMax = 5

-- Equipment for travelers, see Progression.
Smuggling.ExtraPocket = 1 -- HiddenPocket
Smuggling.WiderZone = 1.3 -- DoubleLining
Smuggling.QuietShare = 0.6 -- SecretPhone: share of the risk that is left

local byId: { [string]: Good } = {}
for _, good in Smuggling.Goods do
	byId[good.id] = good
end

function Smuggling.good(id: string): Good?
	return byId[id]
end

function Smuggling.pockets(items: { [string]: boolean }): number
	return Smuggling.Pockets + (if items.HiddenPocket then Smuggling.ExtraPocket else 0)
end

function Smuggling.zone(id: string, items: { [string]: boolean }): number
	local good = byId[id]
	return (if good then good.zone else 0.2) * (if items.DoubleLining then Smuggling.WiderZone else 1)
end

-- Percent chance that somebody talks. Empty pockets give nothing to talk about.
function Smuggling.risk(load: { string }, items: { [string]: boolean }): number
	if #load == 0 then
		return 0
	end
	local risk = Smuggling.Risk.Base
	for _, id in load do
		local good = byId[id]
		risk += if good then good.heat else 0
	end
	if items.SecretPhone then
		risk *= Smuggling.QuietShare
	end
	return math.floor(math.min(risk, Smuggling.Risk.Max) + 0.5)
end

function Smuggling.pay(load: { string }, chain: number): number
	local sum = 0
	for _, id in load do
		local good = byId[id]
		sum += if good then good.pay else 0
	end
	return math.floor(sum * (1 + math.min(chain, Smuggling.ChainMax) * Smuggling.ChainStep) + 0.5)
end

function Smuggling.speed(round: number): number
	return Smuggling.Speed + (round - 1) * Smuggling.SpeedStep
end

-- Where the marker is after `seconds`: there and back again, 0..1.
function Smuggling.marker(seconds: number, speed: number): number
	local way = (seconds * speed) % 2
	return if way > 1 then 2 - way else way
end

return Smuggling
