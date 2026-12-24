--!strict
-- Short sounds. Everything longer (music, crowd, birds, rain) is in
-- Controllers/Ambience.
--
-- Ids starting with rbxasset ship with Roblox. The others come from the free
-- Creator Store catalogs of Pro Sound Effects and APM Music, which Roblox
-- licenses for use inside experiences. `backup` plays if one ever fails to load.

local ContentProvider = game:GetService("ContentProvider")
local SoundService = game:GetService("SoundService")

local Sounds = {}

type Spec = { id: string, volume: number, pitch: number?, backup: string? }

local LIBRARY: { [string]: Spec } = {
	click = { id = "rbxasset://sounds/clickfast.wav", volume = 0.35 },
	paper = { id = "rbxasset://sounds/pageturn.wav", volume = 0.5 },
	-- Envelope Slam Down 16: a stuffed envelope smacked on a hard counter
	stamp = { id = "rbxassetid://9114348888", volume = 0.9, backup = "rbxasset://sounds/collide.wav" },
	good = { id = "rbxasset://sounds/electronicpingshort.wav", volume = 0.4, pitch = 1.3 },
	bad = { id = "rbxasset://sounds/bass.wav", volume = 0.6, pitch = 0.7 },
	alarm = { id = "rbxasset://sounds/electronicpingshort.wav", volume = 0.7, pitch = 0.6 },
	next = { id = "rbxasset://sounds/SWITCH3.wav", volume = 0.4 },
	shot = { id = "rbxasset://sounds/Rocket shot.wav", volume = 0.35, pitch = 2.4 },
	taser = { id = "rbxasset://sounds/Rubber band sling shot.wav", volume = 0.6, pitch = 1.7 },
	reload = { id = "rbxasset://sounds/unsheath.wav", volume = 0.4 },
	-- Acoustic Sunshine Transition 08: perky piano, shaker and guitar, 7 s
	win = { id = "rbxassetid://9040232209", volume = 0.55, backup = "rbxasset://sounds/victory.wav" },
	-- Cash Drop 1: bills on a felt table
	cash = { id = "rbxassetid://9113726379", volume = 0.8, backup = "rbxasset://sounds/electronicpingshort.wav" },
	-- Sheet Movement 3: dry cloth, for things that go into and out of pockets
	cloth = { id = "rbxassetid://9119069142", volume = 0.7, pitch = 1.35, backup = "rbxasset://sounds/pageturn.wav" },
	-- Sneaky Schemes, Hit 1 and 2: two notes in the key of the shift music
	tip = { id = "rbxassetid://9045118821", volume = 0.6, backup = "rbxasset://sounds/SWITCH3.wav" },
	caught = { id = "rbxassetid://9045118824", volume = 0.6, backup = "rbxasset://sounds/bass.wav" },
}

-- One volume knob for each kind of sound.
local groups: { [string]: SoundGroup } = {}
local function group(name: string): SoundGroup
	local found = groups[name]
	if not found then
		found = Instance.new("SoundGroup")
		found.Name = name
		found.Volume = 1
		found.Parent = SoundService
		groups[name] = found
	end
	return found
end
Sounds.group = group

local cache: { [string]: Sound } = {}

local function make(name: string, spec: Spec): Sound
	local sound = Instance.new("Sound")
	sound.Name = name
	sound.SoundId = spec.id
	sound.Volume = spec.volume
	sound.PlaybackSpeed = spec.pitch or 1
	sound.SoundGroup = group("Effects")
	return sound
end

-- Ids go away sometimes. Whatever does not load is replaced by its backup, or
-- stays silent; the game never waits for a sound.
function Sounds.preload(sounds: { Sound }, onFail: ((Sound) -> ())?)
	task.spawn(function()
		for _, sound in sounds do
			pcall(function()
				ContentProvider:PreloadAsync({ sound }, function(_, status: Enum.AssetFetchStatus)
					if status ~= Enum.AssetFetchStatus.Success and onFail then
						onFail(sound)
					end
				end)
			end)
		end
	end)
end

function Sounds.start()
	local all = {}
	for name, spec in LIBRARY do
		local sound = make(name, spec)
		sound.Parent = SoundService
		cache[name] = sound
		table.insert(all, sound)
	end
	Sounds.preload(all, function(sound)
		local spec = LIBRARY[sound.Name]
		if spec and spec.backup then
			spec.id = spec.backup
			sound.SoundId = spec.backup
		end
	end)
end

function Sounds.play(name: string)
	local sound = cache[name]
	if sound then
		sound.TimePosition = 0
		sound:Play()
	end
end

-- A sound at a place in the world.
function Sounds.playAt(name: string, parent: Instance)
	local spec = LIBRARY[name]
	if not spec then
		return
	end
	local sound = make(name, spec)
	sound.RollOffMaxDistance = 260
	sound.Parent = parent
	sound:Play()
	sound.Ended:Once(function()
		sound:Destroy()
	end)
end

-- ── The player's choice ─────────────────────────────────────────────────────

Sounds.MODES = { "all", "effects", "off" }

function Sounds.setMode(mode: string)
	group("Music").Volume = if mode == "all" then 1 else 0
	group("Ambience").Volume = if mode == "off" then 0 else 1
	group("Effects").Volume = if mode == "off" then 0 else 1
end

return Sounds
