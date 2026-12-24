--!strict
-- What you hear all the time: music, and the place you are standing in.
--
-- The shift has one tune in two arrangements of the same length (Sneaky
-- Schemes, APM Music). Both play at once; the fuller one is only turned up
-- while something is at stake, so the music gets nervous together with you.

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)
local Kit = require(script.Parent.Parent.UI.Kit)
local Sounds = require(script.Parent.Parent.Sounds)
local Store = require(script.Parent.Parent.Store)

local Ambience = {}

local MUSIC = {
	-- Keeping it Carefree (f): between shifts
	pause = { id = "rbxassetid://9038380638", volume = 0.28 },
	-- Sneaky Schemes, pizzicato and light percussion: the everyday shift
	calm = { id = "rbxassetid://9045117678", volume = 0.2 },
	-- Sneaky Schemes without the melody: you are being looked at
	tense = { id = "rbxassetid://9045117358", volume = 0.34 },
}
local REST = 35 -- seconds of quiet after the shift tune, or it wears out
local ALERT = 20 -- how long an alarm keeps the music tense

-- Loops of Pro Sound Effects.
local PLACES = {
	hall = { id = "rbxassetid://9112821092", volume = 0.3 }, -- voices and steps in a big hall
	birds = { id = "rbxassetid://9112742473", volume = 0.3 },
	crickets = { id = "rbxassetid://9112764040", volume = 0.22 },
	traffic = { id = "rbxassetid://9112772102", volume = 0.2 },
	rain = { id = "rbxassetid://9112853422", volume = 0.45 },
}

-- The arrivals hall and everything on the city side of the wall.
local HALL = { min = Vector3.new(-74, -5, -18), max = Vector3.new(-28, 17, 54) }

local music: { [string]: Sound } = {}
local places: { [string]: Sound } = {}
local alertUntil = 0
local playing: string? = nil -- "pause" | "shift"

local function build(list: { [string]: { id: string, volume: number } }, group: string, looped: boolean)
	local made: { [string]: Sound } = {}
	for name, spec in list do
		local sound = Instance.new("Sound")
		sound.Name = name
		sound.SoundId = spec.id
		sound.Volume = 0
		sound.Looped = looped
		sound.SoundGroup = Sounds.group(group)
		sound.Parent = SoundService
		made[name] = sound
	end
	return made
end

local function fade(sound: Sound, volume: number, seconds: number)
	Kit.tween(sound, seconds, { Volume = volume }, Enum.EasingStyle.Linear)
end

-- ── Music ───────────────────────────────────────────────────────────────────

function Ambience.isTense(): boolean
	if os.clock() < alertUntil then
		return true
	end
	local traveler = Store.traveler
	return Store.role() == "Traveler"
		and traveler ~= nil
		and (traveler.status == "Called" or traveler.status == "Inspected")
end

local wasTense = false
local token = 0

local function mix(seconds: number)
	local tense = Ambience.isTense()
	wasTense = tense
	fade(music.calm, if playing == "shift" and not tense then MUSIC.calm.volume else 0, seconds)
	fade(music.tense, if playing == "shift" and tense then MUSIC.tense.volume else 0, seconds)
	fade(music.pause, if playing == "pause" then MUSIC.pause.volume else 0, seconds)
end

-- Both arrangements from the first bar, so that they stay together.
local function playShift()
	token += 1
	local mine = token
	for _, name in { "calm", "tense" } do
		music[name].TimePosition = 0
		music[name]:Play()
	end
	music.calm.Ended:Once(function()
		task.wait(REST)
		if mine == token and playing == "shift" then
			playShift()
		end
	end)
end

local function chooseMusic()
	local phase = Store.phase
	local want = if not phase then nil elseif phase.phase == "Shift" then "shift" else "pause"
	if Store.daily and Store.daily.stage == "Playing" then
		want = "shift"
	end
	if want ~= playing then
		playing = want
		if want == "shift" then
			playShift()
		else
			token += 1
			if want == "pause" then
				music.pause.TimePosition = 0
				music.pause:Play()
			end
		end
		mix(2.5)
	elseif Ambience.isTense() ~= wasTense then
		mix(if wasTense then 3 else 0.6)
	end
end

-- ── Places ──────────────────────────────────────────────────────────────────

local function inside(position: Vector3): boolean
	return position.X > HALL.min.X
		and position.X < HALL.max.X
		and position.Y < HALL.max.Y
		and position.Z > HALL.min.Z
		and position.Z < HALL.max.Z
end

-- How loud each place is for somebody standing there, 0 to 1.
function Ambience.levels(position: Vector3, clock: number, storm: boolean): { [string]: number }
	local indoors = inside(position)
	local night = clock < 6.4 or clock > 18.4
	local outdoors = if indoors then 0.22 else 1 -- through the glass
	-- the crowd is heard from the door on
	local door = math.clamp(1 - (position.Z - HALL.max.Z) / 30, 0, 0.35)
	local city = math.clamp((-18 - position.Z) / 40, 0, 1)
	return {
		hall = if indoors then 1 elseif position.Z > HALL.max.Z then door else 0,
		birds = if night or storm then 0 else outdoors,
		crickets = if night and not storm then outdoors else 0,
		traffic = math.max(city, 0.25) * outdoors,
		rain = if storm then (if indoors then 0.4 else 1) else 0,
	}
end

local function listen()
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local levels =
		Ambience.levels(camera.CFrame.Position, Lighting.ClockTime, workspace:GetAttribute("Weather") == "Storm")
	for name, level in levels do
		local sound = places[name]
		if level > 0 and not sound.IsPlaying then
			sound:Play()
		end
		fade(sound, PLACES[name].volume * level, 1.2)
	end
end

function Ambience.start()
	music = build(MUSIC, "Music", false)
	music.pause.Looped = true
	places = build(PLACES, "Ambience", true)
	local all = {}
	for _, list in { music, places } do
		for _, sound in list do
			table.insert(all, sound)
		end
	end
	Sounds.preload(all)

	Store.on({ "phase", "traveler", "role", "daily" }, chooseMusic)
	Net.listen("WorldEvent", function(kind: string)
		if kind == "raid" or kind == "runner" or kind == "blackout" then
			alertUntil = os.clock() + ALERT
			chooseMusic()
			task.delay(ALERT + 0.1, chooseMusic)
		end
	end)
	Store.on({ "profile" }, function()
		local profile = Store.profile
		Sounds.setMode(if profile then profile.settings.sound or "all" else "all")
	end)
	task.spawn(function()
		while Players.LocalPlayer.Parent do
			listen()
			task.wait(1)
		end
	end)
	chooseMusic()
end

return Ambience
