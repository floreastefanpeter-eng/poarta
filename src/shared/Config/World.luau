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
	Color3.fromRGB(241, 206, 178),
	Color3.fromRGB(224, 178, 142),
	Color3.fromRGB(198, 146, 106),
	Color3.fromRGB(158, 108, 74),
	Color3.fromRGB(114, 76, 54),
	Color3.fromRGB(76, 52, 40),
}

World.HairColors = {
	Color3.fromRGB(28, 24, 22),
	Color3.fromRGB(74, 48, 32),
	Color3.fromRGB(128, 84, 48),
	Color3.fromRGB(206, 170, 108),
	Color3.fromRGB(142, 58, 32),
	Color3.fromRGB(168, 168, 166),
}

World.HairStyles = { "Bald", "Short", "Side", "Long", "Bun", "Curly" }
World.MaleHair = { "Bald", "Short", "Side", "Curly", "Short" }
World.FemaleHair = { "Long", "Bun", "Curly", "Side", "Short" }
World.Beards = { "None", "None", "None", "Full", "Moustache", "Goatee" }
World.Hats = { "None", "None", "None", "Cap", "Beanie" }

World.JacketColors = {
	Color3.fromRGB(52, 60, 72),
	Color3.fromRGB(96, 78, 58),
	Color3.fromRGB(64, 76, 58),
	Color3.fromRGB(112, 46, 42),
	Color3.fromRGB(142, 132, 114),
	Color3.fromRGB(40, 42, 46),
	Color3.fromRGB(70, 92, 116),
	Color3.fromRGB(122, 104, 48),
}
World.PantsColors = {
	Color3.fromRGB(44, 54, 76),
	Color3.fromRGB(38, 38, 40),
	Color3.fromRGB(92, 82, 66),
	Color3.fromRGB(70, 72, 76),
}
World.ShoeColors = {
	Color3.fromRGB(34, 28, 24),
	Color3.fromRGB(78, 54, 36),
	Color3.fromRGB(196, 194, 188),
}

return World
