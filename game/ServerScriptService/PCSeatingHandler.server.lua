local GameEvents = game.ReplicatedStorage:WaitForChild("GameEvents")
local PCStations = game.Workspace:FindFirstChild("World") and game.Workspace.World:FindFirstChild("InternetCafe") and game.Workspace.World.InternetCafe:FindFirstChild("PCStations")

if not PCStations then return end

-- the cafe's stations, then each house's own PC (BuildScripts.Homes, 2026-10-20)
local function findStation(id)
	local s = PCStations:FindFirstChild("Station_" .. tostring(id))
	if s then return s, nil end
	local hs = workspace:FindFirstChild("World") and workspace.World:FindFirstChild("Houses")
	if hs then
		for _, h in ipairs(hs:GetChildren()) do
			local pcs = h:FindFirstChild("PCStations")
			local st = pcs and pcs:FindFirstChild("Station_" .. tostring(id))
			if st then return st, h end
		end
	end
	return nil
end

local function getChairSeat(station)
	-- Find the chair folder (named Chair1, Chair2, etc.)
	for _, child in station:GetChildren() do
		if child:IsA("Folder") and child.Name:find("Chair") then
			local seat = child:FindFirstChild("ChairSeat")
			if seat then return seat end
		end
	end
	-- Fallback: direct child named ChairSeat
	return station:FindFirstChild("ChairSeat")
end

local function getMonitor(station)
	return station:FindFirstChild("Monitor")
end

-- Teleport player to chair and sit them facing the monitor
GameEvents.SitAtPC.OnServerEvent:Connect(function(player, stationId)
	local character = player.Character
	if not character then return end

	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then return end

	local hrp = character:FindFirstChild("HumanoidRootPart")
	if not hrp then return end

	local station, house = findStation(stationId)
	if not station then return end
	if house and house:GetAttribute("Owner") ~= player.UserId then return end

	local chairSeat = getChairSeat(station)
	if not chairSeat then return end

	local monitor = getMonitor(station)

	-- Calculate the position: on top of the chair seat
	local seatPos = chairSeat.Position + Vector3.new(0, 2.5, 0)

	-- Calculate facing direction toward the monitor
	local lookTarget = monitor and monitor.Position or (chairSeat.Position + Vector3.new(-1, 0, 0))
	local lookDir = (lookTarget - seatPos)
	lookDir = Vector3.new(lookDir.X, 0, lookDir.Z) -- flatten to horizontal

	if lookDir.Magnitude > 0.01 then
		lookDir = lookDir.Unit
	else
		lookDir = Vector3.new(-1, 0, 0)
	end

	-- Teleport the character to the chair, facing the monitor
	hrp.CFrame = CFrame.new(seatPos, seatPos + lookDir)

	-- Sit: a real Seat welds the character in place (a bare humanoid.Sit stands back up)
	if chairSeat:IsA("Seat") then
		chairSeat:Sit(humanoid)
	else
		humanoid.Sit = true
	end
end)

-- When leaving, just stand up
GameEvents.LeavePC.OnServerEvent:Connect(function(player)
	local character = player.Character
	if not character then return end

	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.Sit = false
	end
end)