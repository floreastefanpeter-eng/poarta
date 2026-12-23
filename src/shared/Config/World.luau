--!strict
-- The fictional world: places, names, goods, looks. No real countries on purpose.

local World = {}

World.Origins = { "norrin", "belmar", "tavosk", "ilvane", "quessa", "dorran" }
World.Purposes = { "work", "family", "transit", "trade", "tourism" }
World.Jobs = { "mechanic", "nurse", "cook", "builder", "electrician", "teacher" }
World.Goods = { "grain", "textiles", "furniture", "electronics", "medicine", "fuel" }

World.Contraband = {
	-- harm: which incident follows if it gets through
	{ id = "pistols", harm = "shooting", severity = 2 },
	{ id = "explosives", harm = "explosion", severity = 3 },
	{ id = "forgedMoney", harm = "inflation", severity = 1 },
	{ id = "stolenArt", harm = "blackmarket", severity = 1 },
	{ id = "spyRadio", harm = "sabotage", severity = 2 },
	{ id = "fireworks", harm = "blackmarket", severity = 1 },
	{ id = "rareEgg", harm = "blackmarket", severity = 1 },
	{ id = "goldBars", harm = "inflation", severity = 1 },
}

World.HiddenPedestrian = { "backpackLining", "coat", "shoes", "thermos" }
World.HiddenVehicle = { "falseFloor", "spareTire", "doorPanel", "fuelTank" }

World.Crimes = { "robbery", "arson", "escape", "smuggling", "fraud" }

World.MaleNames = {
	"Adrel",
	"Tobin",
	"Kess",
	"Oren",
	"Bram",
	"Corin",
	"Milo",
	"Teo",
	"Rurik",
	"Viktor",
	"Emil",
	"Stellan",
	"Ivo",
	"Caspian",
	"Dorin",
	"Radu",
	"Feliks",
	"Hugo",
	"Aron",
	"Matei",
	"Levin",
	"Osk",
}

World.FemaleNames = {
	"Mira",
	"Lena",
	"Sava",
	"Ilka",
	"Dalia",
	"Petra",
	"Yara",
	"Nadia",
	"Selma",
	"Anouk",
	"Roza",
	"Marta",
	"Leva",
	"Noemi",
	"Alma",
	"Greta",
	"Irena",
	"Elin",
	"Vera",
	"Tilda",
	"Ada",
	"Oana",
}

World.LastNames = {
	"Olen",
	"Varro",
	"Dorr",
	"Pax",
	"Halden",
	"Brisk",
	"Marrow",
	"Tesk",
	"Lunde",
	"Kovar",
	"Aldane",
	"Vey",
	"Strand",
	"Rook",
	"Calder",
	"Mosk",
	"Farrow",
	"Iver",
	"Nemeth",
	"Quill",
	"Sorel",
	"Thorne",
	"Ulric",
	"Wend",
	"Zeller",
	"Bastian",
	"Corvin",
	"Draga",
	"Ember",
	"Holt",
	"Jarek",
	"Lorne",
}

World.Vehicles = {
	Sedan = { cargo = false, weight = { 1250, 1600 }, goods = false },
	Hatchback = { cargo = false, weight = { 980, 1250 }, goods = false },
	Suv = { cargo = false, weight = { 1700, 2250 }, goods = false },
	Van = { cargo = true, weight = { 2100, 3100 }, goods = true },
	BoxTruck = { cargo = true, weight = { 4200, 7400 }, goods = true },
} :: { [string]: { cargo: boolean, weight: { number }, goods: boolean } }
World.VehicleNames = { "Sedan", "Hatchback", "Suv", "Van", "BoxTruck" }

World.PaintColors = {
	Color3.fromRGB(196, 198, 200),
	Color3.fromRGB(28, 30, 33),
	Color3.fromRGB(104, 22, 26),
	Color3.fromRGB(30, 52, 88),
	Color3.fromRGB(222, 220, 212),
	Color3.fromRGB(70, 82, 74),
	Color3.fromRGB(120, 96, 66),
	Color3.fromRGB(86, 90, 96),
}

World.SkinTones = {
	Color3.fromRGB(255, 219, 186),
	Color3.fromRGB(244, 194, 152),
	Color3.fromRGB(214, 156, 110),
	Color3.fromRGB(170, 114, 74),
	Color3.fromRGB(126, 82, 56),
	Color3.fromRGB(104, 68, 50),
}

World.HairColors = {
	Color3.fromRGB(34, 32, 38),
	Color3.fromRGB(92, 56, 34),
	Color3.fromRGB(152, 94, 48),
	Color3.fromRGB(246, 204, 104),
	Color3.fromRGB(206, 84, 40),
	Color3.fromRGB(206, 208, 214),
}

World.HairStyles = { "Bald", "Short", "Side", "Long", "Bun", "Curly", "Spiky", "Ponytail" }
World.MaleHair = { "Bald", "Short", "Side", "Curly", "Spiky", "Spiky", "Short" }
World.FemaleHair = { "Long", "Bun", "Curly", "Ponytail", "Ponytail", "Side" }
World.Beards = { "None", "None", "None", "Full", "Moustache", "Goatee" }
World.Hats = { "None", "None", "None", "Cap", "Beanie", "Bucket", "Headband", "Headphones" }

-- Clothes: a cut, a clean strong color, one accent. See Outfits.luau.
World.Tops = { "Hoodie", "Hoodie", "Tee", "Varsity", "Jersey", "Stripes", "Jacket", "Overalls" }
World.Prints = { "None", "Heart", "Bolt", "Smiley", "Star", "Band" }
World.Bottoms = { "Joggers", "Pants", "Shorts" }
World.Faces = { "Smile", "Smile", "Smirk", "Flat", "Grin", "Tough", "Worried" }

-- The texts "clue.jacket.<n>" name these colors: keep them in step.
World.JacketColors = {
	Color3.fromRGB(245, 128, 172), -- pink
	Color3.fromRGB(240, 238, 230), -- white
	Color3.fromRGB(52, 168, 98), -- green
	Color3.fromRGB(222, 56, 56), -- red
	Color3.fromRGB(250, 196, 48), -- yellow
	Color3.fromRGB(42, 44, 54), -- black
	Color3.fromRGB(44, 92, 226), -- blue
	Color3.fromRGB(134, 88, 214), -- purple
}
World.PantsColors = {
	Color3.fromRGB(46, 48, 58),
	Color3.fromRGB(238, 236, 228),
	Color3.fromRGB(70, 106, 168), -- denim
	Color3.fromRGB(206, 178, 132), -- sand
	false, -- the color of the top: a matching set
	false,
} :: { any }
World.ShoeColors = {
	Color3.fromRGB(244, 244, 240),
	Color3.fromRGB(38, 40, 48),
	Color3.fromRGB(222, 56, 56),
	Color3.fromRGB(44, 92, 226),
}
-- For drawstrings, prints, cuffs and caps.
World.AccentColors = {
	Color3.fromRGB(255, 214, 64),
	Color3.fromRGB(250, 250, 246),
	Color3.fromRGB(255, 122, 66),
	Color3.fromRGB(86, 214, 232),
	Color3.fromRGB(38, 40, 48),
}

return World
