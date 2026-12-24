--!strict
-- The only client script: state first, then the screens, then tell the server
-- that this player is ready.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Net = require(ReplicatedStorage:WaitForChild("Shared").Net)
local Kit = require(script.UI.Kit)
local Sounds = require(script.Sounds)
local Store = require(script.Store)
local Controllers = script.Controllers

Kit.onClickSound = function()
	Sounds.play("click")
end

Sounds.start()
Store.start()
require(Controllers.Inspect).start()
require(Controllers.Hud).start()
require(Controllers.TravelerView).start()
require(Controllers.Menus).start()
require(Controllers.Weapon).start()
require(Controllers.WorldFx).start()
require(Controllers.Ambience).start()

Net.fire("Ready")
