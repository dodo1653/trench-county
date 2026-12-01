-- VehicleService: everything server-side for CarSim cars (models tagged "RBXCar").
--  * door prompts -> seats (driver seat is owner-only), network ownership to the driver
--  * the driver's client simulates; it reports rpm/steer/gear at ~15 Hz (CarState) and the server mirrors them as
--    attributes so every client can animate wheels, arms, lights and engine sound
--  * fuel is burned here from the reported throttle/rpm; FuelService refills the same "Fuel" attribute
--  * when nobody drives, the server brakes the car to a stop (handbrake) and then anchors it at rest
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local SS = game:GetService("ServerStorage")
local CS = game:GetService("CollectionService")
local RunService = game:GetService("RunService")
local GameEvents = RS:WaitForChild("GameEvents")
local Sim = require(RS:WaitForChild("CarSim"))
local Catalog = require(RS:WaitForChild("VehicleCatalog"))

local DEVS = { [469755235] = true }

local function remote(class, name)
	local r = GameEvents:FindFirstChild(name)
	if r then return r end
	r = Instance.new(class); r.Name = name; r.Parent = GameEvents
	return r
end
local CarState = remote("UnreliableRemoteEvent", "CarState")
local CarAction = remote("RemoteEvent", "CarAction")

local cars = {}   -- [model] = { sim, driver, settleUntil, lastState }

local PhysicsService = game:GetService("PhysicsService")
pcall(function() PhysicsService:RegisterCollisionGroup("CarBody") end)
pcall(function() PhysicsService:RegisterCollisionGroup("CarExit") end)
pcall(function() PhysicsService:CollisionGroupSetCollidable("CarExit", "CarBody", false) end)
-- the invisible collision hulls: exiting players pass them, and bullets (group "Bullet") fly through to the bodywork
pcall(function() PhysicsService:RegisterCollisionGroup("CarHull") end)
pcall(function() PhysicsService:RegisterCollisionGroup("Bullet") end)
pcall(function() PhysicsService:CollisionGroupSetCollidable("CarExit", "CarHull", false) end)
pcall(function() PhysicsService:CollisionGroupSetCollidable("Bullet", "CarHull", false) end)

local function setGroup(inst, group)
	for _, d in ipairs(inst:GetDescendants()) do
		if d:IsA("BasePart") then d.CollisionGroup = group end
	end
end

local function itemFor(model)
	local id = model:GetAttribute("CarId") or ""
	return Catalog.Get(id) or (Catalog.Dev and Catalog.Dev[id])
end
local function specFor(model)
	local item = itemFor(model)
	return Sim.spec(item and item.phys or nil)
end

local function notify(player, text, color)
	local n = GameEvents:FindFirstChild("Notification")
	if n then n:FireClient(player, text, color or Color3.fromRGB(255, 200, 80)) end
end

local function canDrive(player, model)
	-- cars are unlocked by default and ANYONE can drive them; once the owner locks it, only the owner can
	local owner = model:GetAttribute("Owner")
	return owner == nil or owner == player.UserId or model:GetAttribute("Locked") ~= true
end

local function park(model, rec)
	rec.sim = Sim.new(model, specFor(model))
	rec.settleUntil = os.clock() + 10
	rec.settleStart = os.clock()
	model:SetAttribute("Throttle", 0); model:SetAttribute("Brake", 0); model:SetAttribute("RPM", 0)
	model:SetAttribute("Slip", 0); model:SetAttribute("Boost", 0); model:SetAttribute("Signal", nil)
	model:SetAttribute("EngineOn", false); model:SetAttribute("Steer", 0)
end

local function seatOf(model, name) return model:FindFirstChild(name) end

local function setup(model)
	if cars[model] or not model:IsDescendantOf(workspace) then return end
	local root = model.PrimaryPart
	if not root then return end
	local rec = {}
	cars[model] = rec
	local item = itemFor(model)
	-- the owner's name on the number plate
	task.spawn(function()
		local owner = model:GetAttribute("Owner")
		if not owner then return end
		local ok, name = pcall(function() return game:GetService("Players"):GetNameFromUserIdAsync(owner) end)
		if not ok or not name then return end
		local text = string.upper(name):gsub("[^%w]", ""):sub(1, 8)
		for _, d in ipairs(model:GetDescendants()) do
			if d:IsA("TextLabel") and d.Name == "PlateText" then d.Text = text end
		end
	end)
	local driverSeat, passSeat = seatOf(model, "DriverSeat"), seatOf(model, "PassengerSeat")
	for _, s in ipairs({ driverSeat, passSeat }) do if s then s.CanTouch = false end end
	setGroup(model, "CarBody")
	for _, n in ipairs({ "Chassis", "CabinHull" }) do
		local h = model:FindFirstChild(n)
		if h then h.CollisionGroup = "CarHull" end
	end
	-- door prompts
	local function prompt(attName, action, seat)
		local att = root:FindFirstChild(attName)
		if not att or not seat then return end
		local p = Instance.new("ProximityPrompt"); p.Name = action .. "Prompt"; p.ActionText = action
		p.ObjectText = item and item.name or "Car"; p.HoldDuration = 0.2; p.MaxActivationDistance = 7; p.RequiresLineOfSight = false
		p.Style = Enum.ProximityPromptStyle.Default; p.Parent = att
		p.Triggered:Connect(function(player)
			local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
			if not hum or hum.Health <= 0 or hum.Sit then return end
			if seat.Occupant then notify(player, "That seat is taken.") return end
			if model:GetAttribute("Locked") and model:GetAttribute("Owner") ~= player.UserId then notify(player, "Car is locked") return end
			if seat == driverSeat and not canDrive(player, model) then notify(player, "Car is locked") return end
			-- turn the character to the seat's facing first: otherwise the client, which owns the car a moment later,
			-- keeps the character facing the camera and swings the whole car round to it
			local hrp = hum.Parent:FindFirstChild("HumanoidRootPart")
			if hrp then hrp.CFrame = CFrame.new(hrp.Position) * seat.CFrame.Rotation end
			seat:Sit(hum)
		end)
	end
	prompt("DoorL", "Drive", driverSeat)
	prompt("DoorR", "Ride", passSeat)
	if driverSeat then
		driverSeat:GetPropertyChangedSignal("Occupant"):Connect(function()
			local hum = driverSeat.Occupant
			if hum then
				local player = Players:GetPlayerFromCharacter(hum.Parent)
				if not player or not canDrive(player, model) then hum.Sit = false return end
				rec.driver = player
				rec.sim = nil
				rec.settleUntil = nil
				model:SetAttribute("Driver", player.UserId)
				-- let the seat weld settle on the anchored car before the driver's client takes it over (no swing on entry)
				task.delay(0.35, function()
					if driverSeat.Occupant == hum and root.Parent and not model:GetAttribute("OnLift") then   -- not while up on the garage lift
						root.Anchored = false
						pcall(function() root:SetNetworkOwner(player) end)
					end
				end)
			else
				rec.driver = nil
				model:SetAttribute("Driver", nil)
				if root.Parent and not model:GetAttribute("OnLift") then
					local f, t = root:FindFirstChild("SimForce"), root:FindFirstChild("SimTorque")
					if f then f.Force = Vector3.zero end
					if t then t.Torque = Vector3.zero end
					if root.AssemblyLinearVelocity.Magnitude < 2 and root.AssemblyAngularVelocity.Magnitude < 0.5 then
						root.AssemblyLinearVelocity = Vector3.zero; root.AssemblyAngularVelocity = Vector3.zero
						root.Anchored = true
						rec.sim, rec.settleUntil = nil, nil
						model:SetAttribute("Throttle", 0); model:SetAttribute("Brake", 0); model:SetAttribute("RPM", 0)
						model:SetAttribute("Slip", 0); model:SetAttribute("Boost", 0); model:SetAttribute("EngineOn", false)
					else
						root.Anchored = false
						pcall(function() root:SetNetworkOwner(nil) end)
						park(model, rec)
					end
				end
			end
		end)
	end
	-- a freshly spawned car settles onto its suspension and parks
	root.Anchored = false
	pcall(function() root:SetNetworkOwner(nil) end)
	park(model, rec)
	model.AncestryChanged:Connect(function()
		if not model:IsDescendantOf(workspace) then cars[model] = nil end
	end)
end

-- server-side settling of empty cars: brakes on, then anchor once still
RunService.PreSimulation:Connect(function(dt)
	for model, rec in pairs(cars) do
		if model:GetAttribute("Wrecked") then rec.settleUntil = nil; rec.sim = nil end
		local sim = rec.sim
		if rec.sim and rec.settleUntil and not rec.driver then
			local root = model.PrimaryPart
			if not root or root.Anchored then
				rec.settleUntil = nil
			else
				sim:step(dt, { throttle = 0, brake = 1, handbrake = 1, steer = 0, assist = true, abs = true })
				local still = root.AssemblyLinearVelocity.Magnitude < 0.25 and root.AssemblyAngularVelocity.Magnitude < 0.2
				if (still and os.clock() - rec.settleStart > 1.2) or os.clock() > rec.settleUntil then
					sim:idle()
					root.AssemblyLinearVelocity = Vector3.zero
					root.AssemblyAngularVelocity = Vector3.zero
					root.Anchored = true
					rec.settleUntil = nil
				end
			end
		end
	end
end)

-- driver -> server state (unreliable, ~15 Hz): { rpm, throttle, brake, steer, gear, engineOn, handbrake, rearSlip, boost }
CarState.OnServerEvent:Connect(function(player, model, st)
	local rec = typeof(model) == "Instance" and cars[model]
	if not rec or rec.driver ~= player or type(st) ~= "table" then return end
	local rpm = math.clamp(tonumber(st[1]) or 0, 0, 12000)
	local thr = math.clamp(tonumber(st[2]) or 0, 0, 1)
	local brk = math.clamp(tonumber(st[3]) or 0, 0, 1)
	local steer = math.clamp(tonumber(st[4]) or 0, -1, 1)
	local gear = math.clamp(math.floor(tonumber(st[5]) or 0), -1, 8)
	local on = st[6] == true
	model:SetAttribute("RPM", math.floor(rpm / 10) * 10)
	model:SetAttribute("Throttle", math.floor(thr * 100) / 100)
	model:SetAttribute("Brake", math.floor(brk * 100) / 100)
	model:SetAttribute("Steer", math.floor(steer * 100) / 100)
	model:SetAttribute("Gear", gear)
	model:SetAttribute("EngineOn", on)
	model:SetAttribute("Handbrake", st[7] == true)
	model:SetAttribute("Slip", math.floor(math.clamp(tonumber(st[8]) or 0, 0, 20) * 10) / 10)   -- tyre smoke for everyone
	model:SetAttribute("Boost", math.floor(math.clamp(tonumber(st[9]) or 0, 0, 1) * 100) / 100)
	-- fuel burn
	local now = os.clock()
	local dt = math.min(now - (rec.lastState or now), 0.5)
	rec.lastState = now
	if on and dt > 0 then
		local spec = rec.spec or specFor(model); rec.spec = spec
		local f = spec.fuel
		local gps = f.idleGps + (f.fullGps - f.idleGps) * thr * math.clamp(rpm / spec.engine.redline, 0.2, 1)
		local tank = model:GetAttribute("TankGallons") or 16
		model:SetAttribute("Fuel", math.max(0, (model:GetAttribute("Fuel") or 1) - gps * 3 * dt / tank))   -- x3 (user 2026-10-21: gas goes faster)
	end
end)

local function exitCar(player, model)
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	if not hum or not hrp then return end
	local driverSeat, passSeat = model:FindFirstChild("DriverSeat"), model:FindFirstChild("PassengerSeat")
	local side, seat
	if driverSeat and driverSeat.Occupant == hum then side, seat = "ExitL", driverSeat
	elseif passSeat and passSeat.Occupant == hum then side, seat = "ExitR", passSeat else return end
	local root = model.PrimaryPart
	local att = root and root:FindFirstChild(side)
	local target
	if att then
		local pos = att.WorldPosition
		local params = RaycastParams.new(); params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = { model, char }; params.RespectCanCollide = true
		if workspace:Raycast(root.Position + Vector3.new(0, 1, 0), pos - root.Position, params) then
			-- door side blocked (wall, another car): try the other side, then the roof
			local other = root:FindFirstChild(side == "ExitL" and "ExitR" or "ExitL")
			if other and not workspace:Raycast(root.Position + Vector3.new(0, 1, 0), other.WorldPosition - root.Position, params) then
				pos = other.WorldPosition
			else
				pos = root.Position + Vector3.new(0, 7, 0)
			end
		end
		local out = (pos - root.Position) * Vector3.new(1, 0, 1)
		if out.Magnitude > 0.1 then pos += out.Unit * 1.2 end
		local down = workspace:Raycast(pos + Vector3.new(0, 4, 0), Vector3.new(0, -14, 0), params)
		local standH = hrp.Size.Y / 2 + hum.HipHeight + (hum.RigType == Enum.HumanoidRigType.R6 and 2 or 0)
		if down then pos = Vector3.new(pos.X, down.Position.Y + standH + 0.05, pos.Z) end
		local flat = root.CFrame.LookVector * Vector3.new(1, 0, 1)
		if flat.Magnitude < 0.1 then flat = Vector3.new(0, 0, -1) end
		target = CFrame.lookAt(pos, pos + flat.Unit)
	end
	setGroup(char, "CarExit")
	local weld = seat:FindFirstChild("SeatWeld")
	if weld then weld:Destroy() end
	hum.Sit = false
	if target then
		hrp.CFrame = target
		local v = root.AssemblyLinearVelocity * Vector3.new(1, 0, 1)
		hrp.AssemblyLinearVelocity = v.Magnitude < 12 and Vector3.zero or v.Unit * math.min(v.Magnitude, 20)
		hrp.AssemblyAngularVelocity = Vector3.zero
	end
	task.delay(1.0, function()
		if char.Parent then setGroup(char, "Default") end
	end)
end

CarAction.OnServerEvent:Connect(function(player, action, model, arg)
	if action == "devspawn" then
		if not (DEVS[player.UserId] or RunService:IsStudio()) then return end
		local want = type(model) == "string" and model or "toro_v12"   -- CarAction:FireServer("devspawn", "strada_gt")
		local tpl = SS.Vehicles:FindFirstChild(want) or SS.Vehicles:FindFirstChild("toro_v12") or (SS:FindFirstChild("DevVehicles") and SS.DevVehicles:FindFirstChildWhichIsA("Model"))
		local hrp = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if not tpl or not hrp then return end
		for m in pairs(cars) do if m:GetAttribute("DevOf") == player.UserId then m:Destroy() end end
		local car = tpl:Clone()
		car:SetAttribute("Owner", player.UserId); car:SetAttribute("DevOf", player.UserId)
		local look = hrp.CFrame.LookVector * Vector3.new(1, 0, 1)
		local pos = hrp.Position + look.Unit * 12
		local ray = workspace:Raycast(pos + Vector3.new(0, 20, 0), Vector3.new(0, -60, 0))
		local ground = ray and ray.Position.Y or hrp.Position.Y - 3
		local bcf, size = car:GetBoundingBox()
		local rel = car:GetPivot():ToObjectSpace(bcf * CFrame.new(0, -size.Y / 2, 0))
		car:PivotTo(CFrame.lookAt(Vector3.new(pos.X, ground + 0.15, pos.Z), Vector3.new(pos.X, ground + 0.15, pos.Z) + look) * rel:Inverse())
		car.Name = player.Name .. "_" .. tpl.Name
		if _G.RBXGarageApply then pcall(_G.RBXGarageApply, player, car, want) end
		car.Parent = workspace
		return
	end
	if typeof(model) ~= "Instance" or not cars[model] then return end
	local rec = cars[model]
	if action == "exit" then
		exitCar(player, model)
	elseif action == "lights" and rec.driver == player then
		model:SetAttribute("Lights", not model:GetAttribute("Lights"))
	elseif action == "horn" and rec.driver == player then
		model:SetAttribute("Horn", os.clock())
	elseif action == "signal" and rec.driver == player then
		-- turn signals / hazards blink on every client (DriveClient)
		local mode = ({ left = "left", right = "right", hazard = "hazard" })[tostring(arg)]
		model:SetAttribute("Signal", mode)
	elseif action == "lock" and model:GetAttribute("Owner") == player.UserId then
		model:SetAttribute("Locked", not model:GetAttribute("Locked"))
		notify(player, model:GetAttribute("Locked") and "Car locked" or "Car unlocked", Color3.fromRGB(150, 156, 166))
	elseif action == "flip" and rec.driver == player then
		local root = model.PrimaryPart
		if root and root.CFrame.UpVector.Y < 0.3 and root.AssemblyLinearVelocity.Magnitude < 8 then
			local look = root.CFrame.LookVector * Vector3.new(1, 0, 1)
			if look.Magnitude < 0.1 then look = Vector3.new(0, 0, -1) end
			model:PivotTo(CFrame.lookAt(root.Position + Vector3.new(0, 4, 0), root.Position + Vector3.new(0, 4, 0) + look.Unit))
			root.AssemblyLinearVelocity = Vector3.zero; root.AssemblyAngularVelocity = Vector3.zero
		end
	end
end)

CS:GetInstanceAddedSignal("RBXCar"):Connect(function(m) task.defer(setup, m) end)
for _, m in ipairs(CS:GetTagged("RBXCar")) do task.defer(setup, m) end
workspace.DescendantAdded:Connect(function(d)
	if d:IsA("Model") and CS:HasTag(d, "RBXCar") then task.defer(setup, d) end
end)
print("[VehicleService] ready")
