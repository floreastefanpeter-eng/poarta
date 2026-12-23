--!strict
-- Buying equipment and choosing a uniform.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)
local Progression = require(Shared.Config.Progression)
local Combat = require(script.Parent.Combat)
local Duty = require(script.Parent.Duty)
local PlayerData = require(script.Parent.PlayerData)

local Shop = {}

local function buy(player: Player, id: string)
	local item = Progression.Items[id]
	local profile = PlayerData.get(player)
	if not item or not profile or profile.items[id] then
		return
	end
	if PlayerData.rank(player) < item.rank then
		Duty.notice(player, "shop.rankTooLow", "warn")
		return
	end
	if profile.cash < item.price then
		Duty.notice(player, "shop.noMoney", "warn")
		return
	end
	PlayerData.update(player, function(data)
		data.cash -= item.price
		data.items[id] = true
		if item.kind == "Style" then
			data.equipped.Style = id
		end
	end)
	if item.kind == "Weapon" and player:GetAttribute("Role") == "Guard" then
		Combat.give(player, Combat.guardLoadout(player))
	end
end

local function equip(player: Player, id: string)
	if id ~= "Standard" then
		local item = Progression.Items[id]
		if not item or item.kind ~= "Style" or not PlayerData.owns(player, id) then
			return
		end
	end
	PlayerData.update(player, function(data)
		data.equipped.Style = id
	end)
end

local SETTINGS: { [string]: { [string]: boolean } } = {
	locale = { en = true, ro = true },
	music = { on = true, off = true },
	tutorial = { done = true },
}

function Shop.start()
	Net.on("Buy", buy)
	Net.on("Equip", equip)
	Net.on("SetSetting", function(player, name: string, value: string)
		local allowed = SETTINGS[name]
		if allowed and allowed[value] then
			PlayerData.update(player, function(data)
				if name == "tutorial" then
					data.tutorialDone = true
				else
					data.settings[name] = value
				end
			end)
		end
	end)
end

return Shop
