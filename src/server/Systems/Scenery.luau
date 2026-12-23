--!strict
-- Hills on the horizon. Terrain cannot be written into the map file by our
-- tools, so the server adds it when it starts.

local Scenery = {}

-- x, z, radius, how much of the ball stays above the ground
local HILLS = {
	{ -330, 60, 130, 46 },
	{ -360, 210, 150, 62 },
	{ -300, 360, 140, 50 },
	{ -170, 430, 130, 40 },
	{ -20, 480, 150, 44 },
	{ 130, 440, 130, 38 },
	{ 270, 380, 150, 58 },
	{ 360, 240, 160, 70 },
	{ 340, 80, 130, 44 },
	{ -420, 330, 170, 84 },
	{ 430, 380, 180, 92 },
}

function Scenery.start()
	local terrain = workspace.Terrain
	for _, hill in HILLS do
		local radius = hill[3]
		terrain:FillBall(Vector3.new(hill[1], hill[4] - radius, hill[2]), radius, Enum.Material.Grass)
		task.wait() -- one hill per frame keeps the start smooth
	end
end

return Scenery
