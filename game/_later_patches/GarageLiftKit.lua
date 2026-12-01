-- GarageLiftKit (ServerScriptService module, 2026-10-19): runs Halloran Garage's two-post lift (World.Garage.Lift from
-- BuildScripts.GarageLift) for GarageService.
--   K.up(car)        roll the car onto the lift (axle midpoint on the lift centre, nose in or out, whichever is nearer),
--                    swing the arms under the sills, raise it Travel studs. Returns false if the lift is taken or blocked.
--   K.down(car)      lower it, fold the arms, hand the car back (unanchored to its driver, or left parked).
--   K.work(car, kind, colour)   sparks + wrench clicks ("repair") or a paint mist ("paint") while it hangs there
--   K.holds(car)     true while that car is on the lift
-- The car is anchored while it's on the lift and carries the attribute OnLift (VehicleService leaves it alone).
local RunService = game:GetService("RunService")
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local SoundBank = require(RS:WaitForChild("SoundBank"))

local K = {}
local st = { phase = "down", car = nil, h = 0, a = 0, base = nil }

local function model()
	local w = workspace:FindFirstChild("World"); local g = w and w:FindFirstChild("Garage")
	return g and g:FindFirstChild("Lift")
end

local function pose(m, h, a)
	local F, travel = m:GetAttribute("Frame"), m:GetAttribute("Travel")
	local R = CFrame.new(0, h * travel, 0)
	for _, p in ipairs(m:GetChildren()) do
		if p:IsA("BasePart") then
			local L = p:GetAttribute("Local")
			if p.Name == "LiftCarriage" then
				p.CFrame = F * R * L
			elseif p.Name:match("^LiftArm") then
				local P = CFrame.new(p:GetAttribute("Pin"))
				p.CFrame = F * R * P * CFrame.Angles(0, p:GetAttribute("Rest") * (1 - a), 0) * P:Inverse() * L
			end
		end
	end
end

local function ease(t) return t * t * (3 - 2 * t) end

-- run fn(alpha) every frame for `dur` seconds (eased)
local function animate(dur, fn)
	local t0 = os.clock()
	while true do
		local t = math.clamp((os.clock() - t0) / dur, 0, 1)
		fn(ease(t))
		if t >= 1 then break end
		RunService.Heartbeat:Wait()
	end
end

local function hum(m, on)
	local post = m:FindFirstChild("LiftUnit")
	if not post then return end
	local s = post:FindFirstChild("Hum")
	if on and not s then
		s = SoundBank.make("casino", "fuel_flow", post, { Volume = 0.45, PlaybackSpeed = 0.55 })
		if s then s.Name = "Hum"; s.Looped = true; s:Play() end
	elseif not on and s then
		s:Destroy()
	end
end

local function wheelMid(root)
	local sum, n = Vector3.zero, 0
	for _, w in ipairs({ "WheelFL", "WheelFR", "WheelRL", "WheelRR" }) do
		local a = root:FindFirstChild(w)
		if a and a:IsA("Attachment") then sum += a.WorldPosition; n += 1 end
	end
	return n > 0 and sum / n or root.Position
end

local function forwardOf(root)
	local fl = root:FindFirstChild("WheelFL")
	local sz = (fl and fl.Position.Z > 0) and 1 or -1
	local f = root.CFrame:VectorToWorldSpace(Vector3.new(0, 0, sz))
	return Vector3.new(f.X, 0, f.Z).Unit
end

local function blocked(m, car)
	local F, C = m:GetAttribute("Frame"), m:GetAttribute("Centre")
	local centre = F * C
	for _, other in ipairs(game:GetService("CollectionService"):GetTagged("RBXCar")) do
		if other ~= car and other.Parent == workspace then
			local p = other:GetPivot().Position
			if (Vector3.new(p.X, centre.Y, p.Z) - centre).Magnitude < 13 then return true end
		end
	end
	return false
end

function K.holds(car) return st.car == car and st.phase ~= "down" end

function K.up(car)
	local m = model()
	if not m or not car or not car.Parent then return false end
	if st.car == car and st.phase ~= "down" then return true end
	if st.phase ~= "down" or blocked(m, car) then return false end
	local root = car.PrimaryPart
	if not root then return false end
	st.phase, st.car = "moving", car
	car:SetAttribute("OnLift", true)
	root.AssemblyLinearVelocity = Vector3.zero; root.AssemblyAngularVelocity = Vector3.zero
	root.Anchored = true
	local F, C, travel = m:GetAttribute("Frame"), m:GetAttribute("Centre"), m:GetAttribute("Travel")
	-- target: axle midpoint on the lift centre, along the bay (nose in or out, whichever is closer to how it stands)
	local fwd = forwardOf(root)
	local bay = F:VectorToWorldSpace(Vector3.zAxis); bay = Vector3.new(bay.X, 0, bay.Z).Unit
	if fwd:Dot(bay) < 0 then bay = -bay end
	local yaw = math.atan2(fwd:Cross(bay).Y, fwd:Dot(bay))
	local start = root.CFrame
	local rot = CFrame.fromAxisAngle(Vector3.yAxis, yaw) * start.Rotation
	local midLocal = start:PointToObjectSpace(wheelMid(root))
	local centre = F * C
	local pos = centre - rot:VectorToWorldSpace(midLocal)
	local target = CFrame.new(Vector3.new(pos.X, start.Position.Y, pos.Z)) * rot
	if (target.Position - start.Position).Magnitude > 0.3 or math.abs(yaw) > 0.02 then
		local dist = (target.Position - start.Position).Magnitude
		animate(math.clamp(dist / 9, 0.8, 2.6), function(a) if root.Parent then root.CFrame = start:Lerp(target, a) end end)
	end
	st.base = target
	-- arms under the sills, then up
	animate(1.0, function(a) pose(m, 0, a) end)
	hum(m, true)
	animate(3.2, function(a)
		pose(m, a, 1)
		if root.Parent then root.CFrame = target + Vector3.new(0, a * travel, 0) end
	end)
	hum(m, false)
	st.phase = "up"
	return true
end

function K.down(car)
	local m = model()
	if not m or st.car ~= car then return end
	local t0 = os.clock()
	while st.phase == "moving" and os.clock() - t0 < 12 do task.wait(0.1) end
	if st.phase ~= "up" then return end
	st.phase = "moving"
	local root = car.PrimaryPart
	local travel = m:GetAttribute("Travel")
	hum(m, true)
	animate(3.0, function(a)
		pose(m, 1 - a, 1)
		if root and root.Parent and st.base then root.CFrame = st.base + Vector3.new(0, (1 - a) * travel, 0) end
	end)
	hum(m, false)
	animate(1.0, function(a) pose(m, 0, 1 - a) end)
	if car.Parent then
		car:SetAttribute("OnLift", nil)
		local seat = car:FindFirstChild("DriverSeat", true)
		local hum_ = seat and seat.Occupant
		local driver = hum_ and Players:GetPlayerFromCharacter(hum_.Parent)
		if root and driver then
			root.Anchored = false
			pcall(function() root:SetNetworkOwner(driver) end)
		end   -- no driver: it stays anchored, parked (as VehicleService leaves empty cars)
	end
	st.phase, st.car, st.base = "down", nil, nil
end

-- effects while the car hangs on the lift
function K.work(car, kind, colour)
	if st.car ~= car then return end
	local t0 = os.clock()
	while st.phase == "moving" and os.clock() - t0 < 12 do task.wait(0.1) end
	if st.phase ~= "up" then return end
	local root = car.PrimaryPart
	local cf, size = car:GetBoundingBox()
	local box = Instance.new("Part")
	box.Name = "LiftFx"; box.Anchored = true; box.CanCollide = false; box.CanQuery = false; box.CanTouch = false
	box.Transparency = 1; box.CFrame = cf; box.Size = size; box.Parent = workspace
	local pe = Instance.new("ParticleEmitter")
	pe.Shape = Enum.ParticleEmitterShape.Box; pe.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
	if kind == "paint" then
		pe.Texture = "rbxasset://textures/particles/smoke_main.dds"
		pe.Color = ColorSequence.new(colour or Color3.new(1, 1, 1))
		pe.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(0.5, 0.75), NumberSequenceKeypoint.new(1, 1) })
		pe.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.2), NumberSequenceKeypoint.new(1, 4.5) })
		pe.Lifetime = NumberRange.new(1.2, 2.2); pe.Speed = NumberRange.new(0.5, 1.6); pe.Rate = 70
		pe.LightInfluence = 0.8; pe.Drag = 1.5
	else
		pe.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		pe.Color = ColorSequence.new(Color3.fromRGB(255, 196, 110), Color3.fromRGB(255, 120, 40))
		pe.LightEmission = 1; pe.LightInfluence = 0
		pe.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.34), NumberSequenceKeypoint.new(1, 0) })
		pe.Lifetime = NumberRange.new(0.25, 0.6); pe.Speed = NumberRange.new(6, 14); pe.SpreadAngle = Vector2.new(40, 40)
		pe.Acceleration = Vector3.new(0, -40, 0); pe.Rate = 0; pe.EmissionDirection = Enum.NormalId.Bottom
	end
	pe.Parent = box
	local hiss
	if kind == "paint" then
		hiss = SoundBank.make("casino", "fuel_flow", box, { Volume = 0.5, PlaybackSpeed = 1.5 })
		if hiss then hiss.Looped = true; hiss:Play() end
		task.wait(2.6)
	else
		for _ = 1, 7 do                                   -- bursts of sparks with a ratchet clatter
			pe:Emit(48)
			for _ = 1, 4 do SoundBank.play("carfx2", "tick", box, 0.6, 1.7 + math.random() * 0.3); task.wait(0.06) end
			task.wait(0.18)
		end
	end
	pe.Enabled = false
	if hiss then hiss:Destroy() end
	game:GetService("Debris"):AddItem(box, 2.5)
end

-- a car stored / despawned / wrecked on the lift: put the lift back down
task.spawn(function()
	while true do
		task.wait(1)
		if st.car and st.phase ~= "moving" and not st.car:IsDescendantOf(workspace) then
			local m = model()
			if m then pose(m, 0, 0); hum(m, false) end
			st.phase, st.car, st.base = "down", nil, nil
		end
	end
end)

Players.PlayerRemoving:Connect(function(p)
	local car = st.car
	if car and car:GetAttribute("Owner") == p.UserId then task.spawn(K.down, car) end
end)

return K
