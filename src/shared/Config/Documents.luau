--!strict
-- What every document looks like and which fields it carries.

local Types = require(script.Parent.Parent.Types)

export type FieldSpec = { name: string, format: string }
export type DocumentSpec = {
	fields: { FieldSpec },
	seal: Types.Seal,
	paper: Color3,
	ink: Color3,
	hasPhoto: boolean,
}

local Documents = {}

Documents.SealColors = {
	Color3.fromRGB(172, 38, 42), -- red
	Color3.fromRGB(28, 92, 160), -- blue
	Color3.fromRGB(26, 122, 78), -- green
	Color3.fromRGB(124, 62, 150), -- violet
	Color3.fromRGB(196, 118, 20), -- amber
}

Documents.Glyphs = { "★", "◆", "▲", "■", "●" }

Documents.Specs = {
	Passport = {
		fields = {
			{ name = "name", format = "text" },
			{ name = "born", format = "date" },
			{ name = "origin", format = "origin" },
			{ name = "number", format = "text" },
			{ name = "expires", format = "date" },
		},
		seal = { glyph = "★", color = 2, rings = 2 },
		paper = Color3.fromRGB(222, 242, 240),
		ink = Color3.fromRGB(22, 104, 112),
		hasPhoto = true,
	},
	EntryPermit = {
		fields = {
			{ name = "name", format = "text" },
			{ name = "number", format = "text" },
			{ name = "purpose", format = "purpose" },
			{ name = "stay", format = "days" },
			{ name = "expires", format = "date" },
		},
		seal = { glyph = "◆", color = 1, rings = 1 },
		paper = Color3.fromRGB(255, 240, 210),
		ink = Color3.fromRGB(168, 66, 50),
		hasPhoto = false,
	},
	WorkPermit = {
		fields = {
			{ name = "name", format = "text" },
			{ name = "job", format = "job" },
			{ name = "expires", format = "date" },
		},
		seal = { glyph = "■", color = 5, rings = 1 },
		paper = Color3.fromRGB(234, 244, 214),
		ink = Color3.fromRGB(78, 106, 36),
		hasPhoto = false,
	},
	HealthCertificate = {
		fields = {
			{ name = "name", format = "text" },
			{ name = "status", format = "status" },
			{ name = "expires", format = "date" },
		},
		seal = { glyph = "●", color = 3, rings = 2 },
		paper = Color3.fromRGB(244, 252, 246),
		ink = Color3.fromRGB(22, 92, 66),
		hasPhoto = false,
	},
	CargoManifest = {
		fields = {
			{ name = "name", format = "text" },
			{ name = "plate", format = "text" },
			{ name = "goods", format = "goods" },
			{ name = "weight", format = "kg" },
			{ name = "expires", format = "date" },
		},
		seal = { glyph = "▲", color = 4, rings = 1 },
		paper = Color3.fromRGB(246, 230, 246),
		ink = Color3.fromRGB(112, 60, 128),
		hasPhoto = false,
	},
} :: { [string]: DocumentSpec }

Documents.Order = { "Passport", "EntryPermit", "WorkPermit", "HealthCertificate", "CargoManifest" }

function Documents.formatOf(kind: string, field: string): string
	local spec = Documents.Specs[kind]
	if spec then
		for _, entry in spec.fields do
			if entry.name == field then
				return entry.format
			end
		end
	end
	return "text"
end

return Documents
