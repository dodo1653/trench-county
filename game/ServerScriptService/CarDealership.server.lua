-- CarDealership: RBX Motors purchases + spawning. Remotes are unchanged from the original
-- (BuyCar / SpawnCar / DespawnCar / GetOwnedCars / HasSpawnedCar) so CarDealershipUI keeps working.
-- Cars are templates in ServerStorage.Vehicles (Roblox Supercar chassis), catalog in ReplicatedStorage.VehicleCatalog.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local GameEvents = ReplicatedStorage:WaitForChild("GameEvents")
local Catalog = require(ReplicatedStorage:WaitForChild("VehicleCatalog"))
local Templates = ServerStorage:WaitForChild("Vehicles")

local RED, GREEN, AMBER = Color3.fromRGB(255, 90, 80), Color3.fromRGB(80, 255, 120), Color3.fromRGB(255, 200, 80)

local function getOrCreateRemote(className, name)
	local existing = GameEvents:FindFirstChild(name)
	if existing then return existing end
	local r = Instance.new(className); r.Name = name; r.Parent = GameEvents
	return r
end
local BuyCar = getOrCreateRemote("RemoteEvent", "BuyCar")
local SpawnCar = getOrCreateRemote("RemoteEvent", "SpawnCar")
local DespawnCar = getOrCreateRemote("RemoteEvent", "DespawnCar")
local GetOwnedCars = getOrCreateRemote("RemoteFunction", "GetOwnedCars")
local HasSpawnedCar = getOrCreateRemote("RemoteFunction", "HasSpawnedCar")

local playerCars = {} -- [userId] = { model, carId }

local function pdata(player)
	return _G.BloxfunPlayerData and _G.BloxfunPlayerData[player.UserId]
end
local function notify(player, text, color)
	GameEvents.Notification:FireClient(player, text, color)
end
local function pushStats(player, d)
	local rank = _G.RBXfunRankOf and _G.RBXfunRankOf(d) or "Newcomer"
	GameEvents.UpdateStats:FireClient(player, d.money, d.points, rank, d.dollars)
end

-- migrate pre-rebuild car ids to the new lineup
local function migrate(d)
	d.ownedCars = d.ownedCars or {}
	for old, new in pairs(Catalog.Legacy) do
		if d.ownedCars[old] then d.ownedCars[old] = nil; d.ownedCars[new] = true end
	end
end

BuyCar.OnServerEvent:Connect(function(player, carId)
	local item = Catalog.Get(carId)
	local d = pdata(player)
	if not item or not d or item.hidden then return end
	migrate(d)
	if d.ownedCars[carId] then notify(player, "You already own the " .. item.name .. ".", AMBER) return end
	if (d.dollars or 0) < item.price then notify(player, "Need $" .. item.price .. " for the " .. item.name, RED) return end
	d.dollars -= item.price
	d.ownedCars[carId] = true
	pushStats(player, d)
	notify(player, "Purchased: " .. item.name .. ". Spawn it from the showroom.", GREEN)
end)

GetOwnedCars.OnServerInvoke = function(player)
	local d = pdata(player)
	if not d then return {} end
	migrate(d)
	local owned = {}
	for id in pairs(d.ownedCars) do
		local item = Catalog.Get(id)
		if item then table.insert(owned, { id = id, name = item.name, price = item.price }) end
	end
	return owned
end

local function despawn(player)
	local rec = playerCars[player.UserId]
	if rec then
		if rec.model and rec.model.Parent then rec.model:Destroy() end
		playerCars[player.UserId] = nil
	end
end

-- pick a free spawn bay (nothing parked on it)
local function freePad()
	local motors = workspace.World:FindFirstChild("RBXMotors")
	local pads = motors and motors:FindFirstChild("SpawnPads")
	if not pads then return nil end
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	local cars = {}
	for _, rec in pairs(playerCars) do if rec.model then table.insert(cars, rec.model) end end
	params.FilterDescendantsInstances = cars
	local list = pads:GetChildren()
	table.sort(list, function(a, b) return a.Name < b.Name end)
	for _, pad in ipairs(list) do
		if #cars == 0 or #workspace:GetPartBoundsInBox(pad.CFrame + Vector3.new(0, 3, 0), Vector3.new(pad.Size.X - 1, 6, pad.Size.Z - 1), params) == 0 then
			return pad
		end
	end
	return list[1]
end

SpawnCar.OnServerEvent:Connect(function(player, carId)
	local item = Catalog.Get(carId)
	local d = pdata(player)
	if not item or not d then return end
	migrate(d)
	if not d.ownedCars[carId] then notify(player, "You don't own this vehicle.", RED) return end
	local template = Templates:FindFirstChild(carId)
	if not template then return end
	despawn(player)
	local pad = freePad()
	if not pad then return end
	local car = template:Clone()
	car.Name = player.Name .. "_" .. carId
	car:SetAttribute("Owner", player.UserId)
	local bcf, size = car:GetBoundingBox()
	local rel = car:GetPivot():ToObjectSpace(bcf * CFrame.new(0, -size.Y / 2, 0))
	-- cars face out of the bay toward the lot exit
	car:PivotTo(pad.CFrame * CFrame.new(0, 0.6, 0) * CFrame.Angles(0, math.pi, 0) * rel:Inverse())
	if _G.RBXGarageApply then pcall(_G.RBXGarageApply, player, car, carId) end   -- the owner's respray from Halloran Garage
	car.Parent = workspace
	playerCars[player.UserId] = { model = car, carId = carId }
	notify(player, "Your " .. item.name .. " is waiting in the lot.", GREEN)
end)

DespawnCar.OnServerEvent:Connect(function(player)
	if playerCars[player.UserId] then
		despawn(player)
		notify(player, "Vehicle stored.", AMBER)
	end
end)

HasSpawnedCar.OnServerInvoke = function(player)
	local rec = playerCars[player.UserId]
	if rec and rec.model and rec.model.Parent then return true, rec.carId end
	return false, nil
end

Players.PlayerRemoving:Connect(despawn)

-- houses (HouseService, 2026-10-20): the owner's best car waits in their garage
_G.RBXHasCarOut = function(player)
	local rec = playerCars[player.UserId]
	return rec ~= nil and rec.model ~= nil and rec.model.Parent ~= nil
end
_G.RBXSpawnCarAt = function(player, carId, cf)
	local d = pdata(player)
	if not d then return nil end
	migrate(d)
	if not carId then
		local best, bp = nil, -1
		for id in pairs(d.ownedCars) do
			local it = Catalog.Get(id)
			if it and Templates:FindFirstChild(id) and (it.price or 0) > bp then best, bp = id, it.price or 0 end
		end
		carId = best
	end
	if not carId or not d.ownedCars[carId] then return nil end
	local template = Templates:FindFirstChild(carId)
	if not template then return nil end
	despawn(player)
	local car = template:Clone()
	car.Name = player.Name .. "_" .. carId
	car:SetAttribute("Owner", player.UserId)
	local bcf, size = car:GetBoundingBox()
	local rel = car:GetPivot():ToObjectSpace(bcf * CFrame.new(0, -size.Y / 2, 0))
	car:PivotTo(cf * CFrame.new(0, 0.6, 0) * CFrame.Angles(0, math.pi, 0) * rel:Inverse())
	if _G.RBXGarageApply then pcall(_G.RBXGarageApply, player, car, carId) end
	car.Parent = workspace
	playerCars[player.UserId] = { model = car, carId = carId }
	return car
end