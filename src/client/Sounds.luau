--!strict
-- Every sound of the game. These ship with Roblox itself, so they always
-- load. Replace an id with your own upload to give the game its own sound.

local SoundService = game:GetService("SoundService")

local Sounds = {}

local LIBRARY: { [string]: { id: string, volume: number, pitch: number? } } = {
	click = { id = "rbxasset://sounds/clickfast.wav", volume = 0.35 },
	paper = { id = "rbxasset://sounds/pageturn.wav", volume = 0.5 },
	stamp = { id = "rbxasset://sounds/collide.wav", volume = 0.7, pitch = 0.75 },
	good = { id = "rbxasset://sounds/electronicpingshort.wav", volume = 0.4, pitch = 1.3 },
	bad = { id = "rbxasset://sounds/bass.wav", volume = 0.6, pitch = 0.7 },
	alarm = { id = "rbxasset://sounds/electronicpingshort.wav", volume = 0.7, pitch = 0.6 },
	next = { id = "rbxasset://sounds/SWITCH3.wav", volume = 0.4 },
	shot = { id = "rbxasset://sounds/Rocket shot.wav", volume = 0.35, pitch = 2.4 },
	taser = { id = "rbxasset://sounds/Rubber band sling shot.wav", volume = 0.6, pitch = 1.7 },
	reload = { id = "rbxasset://sounds/unsheath.wav", volume = 0.4 },
	win = { id = "rbxasset://sounds/victory.wav", volume = 0.4 },
}

local cache: { [string]: Sound } = {}

function Sounds.play(name: string)
	local spec = LIBRARY[name]
	if not spec then
		return
	end
	local sound = cache[name]
	if not sound then
		sound = Instance.new("Sound")
		sound.Name = name
		sound.SoundId = spec.id
		sound.Volume = spec.volume
		sound.PlaybackSpeed = spec.pitch or 1
		sound.Parent = SoundService
		cache[name] = sound
	end
	sound.TimePosition = 0
	sound:Play()
end

-- A sound at a place in the world.
function Sounds.playAt(name: string, parent: Instance)
	local spec = LIBRARY[name]
	if not spec then
		return
	end
	local sound = Instance.new("Sound")
	sound.SoundId = spec.id
	sound.Volume = spec.volume
	sound.PlaybackSpeed = spec.pitch or 1
	sound.RollOffMaxDistance = 260
	sound.Parent = parent
	sound:Play()
	sound.Ended:Once(function()
		sound:Destroy()
	end)
end

return Sounds
