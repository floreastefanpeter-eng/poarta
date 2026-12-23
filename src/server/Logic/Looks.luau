--!strict
-- Random names, faces, plates and numbers.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Rng = require(Shared.Util.Rng)
local Types = require(Shared.Types)
local World = require(Shared.Config.World)

type Rng = Rng.Rng

local Looks = {}

local LETTERS = "ABCDEFGHJKLMNPRSTVXZ"

local function letter(rng: Rng): string
	local index = rng:int(1, #LETTERS)
	return string.sub(LETTERS, index, index)
end

function Looks.name(rng: Rng, female: boolean): string
	local first = rng:pick(if female then World.FemaleNames else World.MaleNames)
	return first .. " " .. rng:pick(World.LastNames)
end

function Looks.isFemale(name: string): boolean
	return table.find(World.FemaleNames, string.split(name, " ")[1]) ~= nil
end

-- Pass a name to get a face that goes with it.
function Looks.appearance(rng: Rng, name: string?): Types.Appearance
	local female = if name then Looks.isFemale(name) else rng:chance(0.5)
	return {
		skin = rng:int(1, #World.SkinTones),
		hair = rng:pick(if female then World.FemaleHair else World.MaleHair),
		hairColor = rng:int(1, #World.HairColors),
		beard = if female then "None" else rng:pick(World.Beards),
		glasses = rng:chance(0.2),
		hat = rng:pick(World.Hats),
		jacket = rng:int(1, #World.JacketColors),
		pants = rng:int(1, #World.PantsColors),
		shoes = rng:int(1, #World.ShoeColors),
		backpack = rng:chance(0.4),
		top = rng:pick(World.Tops),
		print = rng:pick(World.Prints),
		bottom = rng:pick(World.Bottoms),
		face = rng:pick(World.Faces),
	}
end

-- A photo of the same person: only hat and glasses may differ.
function Looks.photoOf(appearance: Types.Appearance): Types.Appearance
	local photo = table.clone(appearance)
	photo.hat = "None"
	photo.backpack = false
	photo.face = "Flat" -- nobody smiles in a passport
	return photo
end

-- A photo that is visibly NOT this person. Two features change when it is easy.
function Looks.wrongPhoto(rng: Rng, appearance: Types.Appearance, difficulty: number, female: boolean): Types.Appearance
	local styles = if female then World.FemaleHair else World.MaleHair
	local photo = Looks.photoOf(appearance)
	local changes = if rng:chance(difficulty) then 1 else 2
	local options =
		rng:shuffle(if female then { "hair", "hairColor", "skin" } else { "hair", "hairColor", "beard", "skin" })
	for index = 1, changes do
		local feature = options[index]
		if feature == "hair" then
			photo.hair = rng:pickOther(styles, photo.hair)
		elseif feature == "hairColor" then
			-- a bald person has no visible hair color
			if photo.hair == "Bald" then
				photo.hair = rng:pickOther(styles, "Bald")
			else
				photo.hairColor = 1 + (photo.hairColor + rng:int(1, #World.HairColors - 2)) % #World.HairColors
			end
		elseif feature == "beard" then
			photo.beard = rng:pickOther({ "None", "Full", "Moustache", "Goatee" }, photo.beard)
		else
			photo.skin = 1 + (photo.skin + 1 + rng:int(0, 2)) % #World.SkinTones
		end
	end
	return photo
end

function Looks.number(rng: Rng): string
	return string.format("%s%s-%06d", letter(rng), letter(rng), rng:int(100000, 999999))
end

function Looks.plate(rng: Rng): string
	return string.format("%s%s %03d %s", letter(rng), letter(rng), rng:int(100, 999), letter(rng))
end

-- Changes one character that a careful reader can spot.
function Looks.typo(rng: Rng, text: string): string
	local positions: { number } = {}
	for index = 1, #text do
		if string.match(string.sub(text, index, index), "%w") then
			table.insert(positions, index)
		end
	end
	local at = rng:pick(positions)
	local old = string.sub(text, at, at)
	local new = old
	if string.match(old, "%d") then
		new = tostring((tonumber(old) :: number + rng:int(1, 8)) % 10)
	else
		local pool = if string.match(old, "%u") then "ABDEGKLMNPRSTV" else "aeioulnrst"
		while new == old do
			local index = rng:int(1, #pool)
			new = string.sub(pool, index, index)
		end
	end
	return string.sub(text, 1, at - 1) .. new .. string.sub(text, at + 1)
end

return Looks
