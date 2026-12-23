--!nocheck
local process = require("@lune/process")

local Check = { passed = 0, failed = 0 }

function Check.test(name, body)
	local ok, message = xpcall(body, function(err)
		return tostring(err) .. "\n" .. debug.traceback()
	end)
	if ok then
		Check.passed += 1
		print("  ok    " .. name)
	else
		Check.failed += 1
		print("  FAIL  " .. name .. "\n" .. message)
	end
end

function Check.equal(actual, expected, what)
	if actual ~= expected then
		error(`{what or "value"}: expected {tostring(expected)}, got {tostring(actual)}`, 2)
	end
end

function Check.truthy(value, what)
	if not value then
		error((what or "value") .. " should be true", 2)
	end
end

function Check.finish(suite)
	print(`{suite}: {Check.passed} passed, {Check.failed} failed`)
	if Check.failed > 0 then
		process.exit(1)
	end
end

return Check
