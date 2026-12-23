--!nocheck
-- lune run tests/run [suite]      (needs build/Poarta.rbxl, see tools/check.sh)

local process = require("@lune/process")

local suites = { "logic", "map", "game", "client" }
local only = process.args[1]
local failed = 0
for _, name in suites do
	if not only or only == name then
		-- one process each: the harness holds global state
		local result = process.exec("lune", { "run", "tests/" .. name }, { stdio = "inherit" })
		if not result.ok then
			failed += 1
		end
	end
end
if failed > 0 then
	print(failed .. " suite(s) failed")
	process.exit(1)
end
