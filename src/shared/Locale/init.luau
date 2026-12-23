--!strict
-- Text lookup. The server only sends keys and values; the words live here, on
-- the client. The game is in English. A translation would be a second table.

local Types = require(script.Parent.Types)
local Calendar = require(script.Parent.Util.Calendar)
local En = require(script.En)

local Locale = {}

function Locale.has(key: string): boolean
	return En[key] ~= nil
end

local function thousands(value: number): string
	local text = tostring(math.floor(math.abs(value) + 0.5))
	local out = ""
	while #text > 3 do
		out = "," .. string.sub(text, -3) .. out
		text = string.sub(text, 1, -4)
	end
	return (if value < 0 then "-" else "") .. text .. out
end
Locale.number = thousands

-- Formats that are looked up in the tables: "purpose" + "work" → "purpose.work".
local LOOKUPS = {
	purpose = true,
	origin = true,
	job = true,
	goods = true,
	status = true,
	doc = true,
	contraband = true,
	hidden = true,
	item = true,
	crime = true,
	clue = true,
	ui = true,
}

function Locale.value(format: string, value: Types.FieldValue): string
	if LOOKUPS[format] then
		return Locale.t(format .. "." .. tostring(value))
	elseif format == "date" and typeof(value) == "number" then
		return Calendar.format(value)
	elseif format == "days" then
		return Locale.t(if value == 1 then "unit.day" else "unit.days", { n = { format = "text", value = value } })
	elseif format == "kg" and typeof(value) == "number" then
		return thousands(value) .. " kg"
	elseif format == "cash" and typeof(value) == "number" then
		return (if value > 0 then "+" else "") .. thousands(value) .. " ¤"
	end
	return tostring(value)
end

function Locale.t(key: string, params: { [string]: Types.Param }?): string
	local text = En[key]
	if not text then
		return key
	end
	if params then
		text = string.gsub(text, "{(%w+)}", function(name: string): string
			local param = params[name]
			return if param then Locale.value(param.format, param.value) else ""
		end)
	end
	return text
end

-- Shorthand for plain text and number parameters.
function Locale.f(key: string, values: { [string]: string | number }): string
	local params: { [string]: Types.Param } = {}
	for name, value in values do
		params[name] = { format = "text", value = value }
	end
	return Locale.t(key, params)
end

return Locale
