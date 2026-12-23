--!strict
-- Anchored vehicles that drive along marker paths. The server decides where a
-- vehicle is and when it arrives; clients draw the smooth motion in between.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Appearance = require(Shared.Appearance)
local Types = require(Shared.Types)
local World = require(Shared.Config.World)
local Npcs = require(script.Parent.Npcs)

local Vehicles = {}

local moveTokens: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any

function Vehicles.spawn(info: Types.VehicleInfo, driver: Types.Appearance, at: CFrame): Model
	local source = (ReplicatedStorage :: any).Assets.Vehicles:FindFirstChild(info.model) :: Model
	local model = source:Clone()
	model.Name = "Vehicle"
	local paint = World.PaintColors[info.color]
	for _, item in model:GetDescendants() do
		if item:IsA("BasePart") then
			if item:HasTag("Paint") then
				item.Color = paint
			end
		elseif item:IsA("TextLabel") and item.Name == "PlateText" then
			item.Text = info.plate
		end
	end
	local seat = model:FindFirstChild("DriverSeat", true)
	if seat and seat:IsA("BasePart") then
		local bust = Appearance.bust(driver)
		bust.Name = "Driver"
		local root = model.PrimaryPart :: BasePart
		for _, piece in bust:GetChildren() do
			if piece:IsA("BasePart") then
				piece.CFrame = seat.CFrame * piece.CFrame
				-- like the rest of the car: carried by the anchored root
				local weld = Instance.new("Weld")
				weld.Part0 = root
				weld.Part1 = piece
				weld.C0 = root.CFrame:Inverse() * piece.CFrame
				weld.Parent = piece
				piece.Massless = true
				piece.Anchored = false
			end
		end
		bust.Parent = model
	end
	model:PivotTo(at)
	CollectionService:AddTag(model, "MovingVehicle")
	model.Parent = Npcs.folder()
	return model
end

-- Yields until the vehicle has arrived. Returns false when interrupted.
function Vehicles.drive(model: Model, path: { CFrame }, speed: number): boolean
	local token = (moveTokens[model] or 0) + 1
	moveTokens[model] = token
	for index, target in path do
		local from = model:GetPivot()
		local distance = (target.Position - from.Position).Magnitude
		if distance > 0.5 then
			local duration = distance / speed
			-- brake at the last point, pull away gently at the first
			local ease = if #path == 1
				then "InOut"
				elseif index == 1 then "In"
				elseif index == #path then "Out"
				else "Linear"
			if ease ~= "Linear" then
				duration *= 1.35
			end
			model:SetAttribute("Ease", ease)
			model:SetAttribute("MoveTo", target)
			model:SetAttribute("MoveTime", duration)
			model:SetAttribute("MoveFrom", from)
			-- written last: clients start the animation when this changes
			model:SetAttribute("MoveStart", workspace:GetServerTimeNow())
			task.wait(duration)
			if moveTokens[model] ~= token or not model.Parent then
				return false
			end
			model:PivotTo(target)
		end
	end
	return true
end

function Vehicles.remove(model: Model)
	moveTokens[model] = nil
	model:Destroy()
end

return Vehicles
