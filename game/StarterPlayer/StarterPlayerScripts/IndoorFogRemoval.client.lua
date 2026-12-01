-- IndoorFogRemoval: clears outdoor fog/haze while the player is inside a building.
-- Interiors are marked by invisible parts tagged "InteriorVolume" (any size/rotation).
-- Re-applied every frame while inside so the server's day/night cycle can't fight it.
local Players = game:GetService("Players")
local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")
local CollectionService = game:GetService("CollectionService")

local player = Players.LocalPlayer

local function inside(pos)
	for _, v in ipairs(CollectionService:GetTagged("InteriorVolume")) do
		if v:IsA("BasePart") then
			local lp = v.CFrame:PointToObjectSpace(pos)
			local h = v.Size / 2
			if math.abs(lp.X) <= h.X and math.abs(lp.Y) <= h.Y and math.abs(lp.Z) <= h.Z then
				return true
			end
		end
	end
	return false
end

local wasInside = false
local accum = 0
RunService.RenderStepped:Connect(function(dt)
	accum += dt
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	if not hrp then return end
	if accum > 0.2 then
		accum = 0
		wasInside = inside(hrp.Position)
	end
	if wasInside then
		local atm = Lighting:FindFirstChildOfClass("Atmosphere")
		if atm then atm.Density = 0; atm.Haze = 0 end
		Lighting.FogEnd = 100000
	end
end)
