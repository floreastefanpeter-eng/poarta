--!strict
-- Dates are plain day numbers everywhere; only this module knows about months.
-- (Howard Hinnant's civil-from-days algorithm.)

local Calendar = {}

-- Day 1 of the game is 12.03.2031.
Calendar.Epoch = 22349

function Calendar.fromCivil(year: number, month: number, day: number): number
	local y = if month <= 2 then year - 1 else year
	local era = math.floor(y / 400)
	local yoe = y - era * 400
	local mp = (month + 9) % 12
	local doy = math.floor((153 * mp + 2) / 5) + day - 1
	local doe = yoe * 365 + math.floor(yoe / 4) - math.floor(yoe / 100) + doy
	return era * 146097 + doe - 719468
end

function Calendar.toCivil(days: number): (number, number, number)
	local z = days + 719468
	local era = math.floor(z / 146097)
	local doe = z - era * 146097
	local yoe = math.floor((doe - math.floor(doe / 1460) + math.floor(doe / 36524) - math.floor(doe / 146096)) / 365)
	local doy = doe - (365 * yoe + math.floor(yoe / 4) - math.floor(yoe / 100))
	local mp = math.floor((5 * doy + 2) / 153)
	local day = doy - math.floor((153 * mp + 2) / 5) + 1
	local month = if mp < 10 then mp + 3 else mp - 9
	local year = yoe + era * 400 + (if month <= 2 then 1 else 0)
	return year, month, day
end

function Calendar.format(days: number): string
	local year, month, day = Calendar.toCivil(days)
	return string.format("%02d.%02d.%04d", day, month, year)
end

function Calendar.year(days: number): number
	return (Calendar.toCivil(days))
end

-- Game day number (1, 2, 3 …) → absolute day.
function Calendar.ofShift(shiftDay: number): number
	return Calendar.Epoch + shiftDay
end

return Calendar
