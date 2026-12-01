-- VehicleDamage (ServerScriptService, ModuleScript): cars take gunfire.
--   * body hits: bullet holes (decals that stay on the panel), health drain; the engine bay takes more
--   * glass hits: the first crack it, the next one shatters the glass (shards + a loud smash; the car's windows are one
--     mesh, so they go together); the bullet carries on into the cabin (WeaponService re-casts past the pane)
--   * crashes (2026-10-19): a hard hit costs health by how much speed it took off; a bad one shatters the glass, loudly
--   * tyres: one hit blows a tyre (CarSim drops that corner onto the rim and loses grip; the tyre deflates)
--   * health < 50 %: engine smoke, < 25 %: fire, which burns the car down until it explodes
--   * explosion: blast damage to nearby players (kill credit to the last shooter), the wreck jumps and burns, glass gone,
--     paint charred, tyres burnt off; the wreck clears after a while and the car goes back to its owner's garage
-- Clients render the effects (StarterPlayerScripts.VehicleFxClient) from GameEvents.VehicleFx and the car attributes:
--   Health / MaxHealth, Blown_FL..RR, Burning, Wrecked
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local CS = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local RunService = game:GetService("RunService")
local GameEvents = RS:WaitForChild("GameEvents")

local VD = {}
VD.MAX_HEALTH = 1500           -- 2026-10-19 (user): a bit more to blow a car up (was 1000)
VD.SMOKE_AT, VD.FIRE_AT = 0.5, 0.25
VD.BURN_RATE = 0.03            -- share of max health lost per second while on fire (~8 s from fire to explosion)
VD.BLAST_RADIUS, VD.BLAST_DAMAGE = 22, 130
VD.WRECK_TIME = 120            -- seconds before a wreck is cleared
VD.MAX_HOLES = 36
VD.onKill = nil                -- set by WeaponService: function(killer, victimModel)
VD.onBlast = nil               -- set by PumpDamage: function(pos, killer) (a car blast can set the pumps off)
VD.GLASS_HITS = 2              -- rounds into the glass before it shatters
VD.MPH_PER_STUD = 0.38         -- car speed: studs/s -> mph at our 1.65x car scale (0.28 m / 1.65 per stud)
VD.CRASH_MIN, VD.CRASH_BAD = 12, 28    -- speed (mph) lost in ~0.15 s: a knock that costs health / a bad crash (glass goes)
VD.CRASH_DAMAGE = 14           -- health per mph lost above 10

local IMG = function(id) return "rbxassetid://" .. id end
local TEX = { hole = IMG(76763670977670), crack = IMG(76245598628302) }

local Fx = GameEvents:FindFirstChild("VehicleFx") or Instance.new("RemoteEvent")
Fx.Name = "VehicleFx"; Fx.Parent = GameEvents

local function carOf(inst)
	local m = inst
	while m and m ~= workspace do
		if m:IsA("Model") and CS:HasTag(m, "RBXCar") then return m end
		m = m.Parent
	end
	return nil
end
VD.carOf = carOf

local function lookOf(part)
	local lk = part:GetAttribute("Look")
	if lk then return lk end
	local n = part.Name
	if n:find("Tire") then return "Tire" end
	if n:find("Glass") then return "Glass" end
	return n
end

local function ensure(car)
	if not car:GetAttribute("MaxHealth") then
		car:SetAttribute("MaxHealth", VD.MAX_HEALTH)
		car:SetAttribute("Health", VD.MAX_HEALTH)
	end
end

-- a decal stuck to the panel that was hit (moves with the car, everyone sees it)
local function mark(car, part, pos, normal, kind)
	local folder = car:FindFirstChild("Damage")
	if not folder then folder = Instance.new("Folder"); folder.Name = "Damage"; folder.Parent = car end
	local holes = folder:GetChildren()
	if #holes >= VD.MAX_HOLES then holes[1]:Destroy() end
	local size = kind == "glass" and (1.3 + math.random() * 0.6) or (0.48 + math.random() * 0.14)
	local p = Instance.new("Part")
	p.Name = kind == "glass" and "Crack" or "Hole"
	p.Size = Vector3.new(size, size, 0.05)
	p.Transparency = 1; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.Massless = true; p.CastShadow = false
	p.Anchored = false
	p.CFrame = CFrame.lookAt(pos + normal * 0.07, pos + normal * 2) * CFrame.Angles(0, 0, math.random() * math.pi * 2)
	local d = Instance.new("Decal")
	d.Texture = kind == "glass" and TEX.crack or TEX.hole
	d.Face = Enum.NormalId.Front
	d.Transparency = kind == "glass" and 0.15 or 0
	d.Parent = p
	local w = Instance.new("WeldConstraint"); w.Part0 = part; w.Part1 = p; w.Parent = p
	p.Parent = folder
end

local function tyreCorner(part)
	local m = part.Parent
	while m and m:IsA("Model") do
		local tag = m.Name:match("^Wheel_(%u%u)$")
		if tag then return tag, m end
		m = m.Parent
	end
	return nil
end

local lastShooter = {}         -- [car] = player (plain table: weak Instance keys get collected early here)
local burning = {}

local function blowTyre(car, corner, wheel, pos, player)
	if car:GetAttribute("Blown_" .. corner) then return end
	car:SetAttribute("Blown_" .. corner, true)
	-- the tyre deflates: the rubber collapses onto the rim (visual on every client via replication)
	for _, p in ipairs(wheel:GetDescendants()) do
		if p:IsA("BasePart") and lookOf(p) == "Tire" and not p:GetAttribute("FullSize") then
			p:SetAttribute("FullSize", p.Size)
			local s = p.Size
			-- local X is the axle; Y/Z are radial: the tyre sinks to ~70 % of its radius and bulges a little wider
			p.Size = Vector3.new(s.X * 1.1, s.Y * 0.8, s.Z * 0.8)
		end
	end
	Fx:FireAllClients("tyre", car, { pos = pos, corner = corner })
end

local function ignite(car)
	if burning[car] then return end
	burning[car] = true
	car:SetAttribute("Burning", true)
end

local function eject(car)
	for _, sn in ipairs({ "DriverSeat", "PassengerSeat" }) do
		local seat = car:FindFirstChild(sn)
		local hum = seat and seat.Occupant
		if hum then
			local w = seat:FindFirstChild("SeatWeld"); if w then w:Destroy() end
			hum.Sit = false
		end
	end
end

-- the car's glass shatters: every glass mesh goes (they're one piece per car), shards burst from each window, a loud
-- smash; rounds fly straight through afterwards. The garage puts it back (VD.repair).
local GLASS_LOOKS = { Glass = true, GlassEdge = true }
local function shatterGlass(car, pos, dir, loud)
	if car:GetAttribute("GlassBroken") then return end
	car:SetAttribute("GlassBroken", true)
	local zones = {}
	for _, p in ipairs(car:GetDescendants()) do
		if p:IsA("BasePart") and GLASS_LOOKS[lookOf(p)] then
			if p:GetAttribute("GlassT") == nil then p:SetAttribute("GlassT", p.Transparency) end
			p.Transparency = 1; p.CanQuery = false
			if lookOf(p) == "Glass" then
				-- where the windows are: windscreen, rear screen and the two sides of the glass mesh's box
				local cf, h = p.CFrame, p.Size / 2
				for _, off in ipairs({ Vector3.new(0, 0, -h.Z * 0.7), Vector3.new(0, 0, h.Z * 0.75), Vector3.new(-h.X * 0.95, 0, -h.Z * 0.1), Vector3.new(h.X * 0.95, 0, -h.Z * 0.1),
						Vector3.new(-h.X * 0.95, 0, h.Z * 0.35), Vector3.new(h.X * 0.95, 0, h.Z * 0.35) }) do
					table.insert(zones, cf:PointToWorldSpace(off))
				end
			end
		end
	end
	local d = car:FindFirstChild("Damage")
	if d then for _, c in ipairs(d:GetChildren()) do if c.Name == "Crack" then c:Destroy() end end end
	Fx:FireAllClients("shatter", car, { pos = pos, dir = dir, zones = zones, loud = loud })
end
VD.shatterGlass = shatterGlass

local function explode(car)
	if car:GetAttribute("Wrecked") then return end
	car:SetAttribute("Wrecked", true)
	car:SetAttribute("Health", 0)
	car:SetAttribute("EngineOn", false); car:SetAttribute("RPM", 0); car:SetAttribute("Throttle", 0)
	burning[car] = nil
	local root = car.PrimaryPart
	local pos = root and root.Position or car:GetPivot().Position
	local killer = lastShooter[car]
	-- the people inside don't make it
	for _, sn in ipairs({ "DriverSeat", "PassengerSeat" }) do
		local seat = car:FindFirstChild(sn)
		local hum = seat and seat.Occupant
		if hum then
			if killer and VD.onKill and hum.Health > 0 then
				local tag = hum:FindFirstChild("creator") or Instance.new("ObjectValue"); tag.Name = "creator"; tag.Value = killer; tag.Parent = hum
			end
			local before = hum.Health
			hum:TakeDamage(1e6)
			if killer and VD.onKill and before > 0 and hum.Parent then VD.onKill(killer, hum.Parent) end
		end
	end
	eject(car)
	-- blast: everyone close is hurt, through nothing but open air
	local params = RaycastParams.new(); params.FilterType = Enum.RaycastFilterType.Exclude; params.FilterDescendantsInstances = { car }
	for _, pl in ipairs(Players:GetPlayers()) do
		local ch = pl.Character
		local hrp = ch and ch:FindFirstChild("HumanoidRootPart")
		local hum = ch and ch:FindFirstChildOfClass("Humanoid")
		if hrp and hum and hum.Health > 0 then
			local d = (hrp.Position - pos).Magnitude
			if d < VD.BLAST_RADIUS then
				local block = workspace:Raycast(pos + Vector3.new(0, 2, 0), hrp.Position - pos - Vector3.new(0, 2, 0), params)
				local shielded = block and not block.Instance:IsDescendantOf(ch)
				local dmg = VD.BLAST_DAMAGE * (1 - d / VD.BLAST_RADIUS) ^ 1.3 * (shielded and 0.35 or 1)
				if killer and pl ~= killer then
					local tag = hum:FindFirstChild("creator") or Instance.new("ObjectValue"); tag.Name = "creator"; tag.Value = killer; tag.Parent = hum
				end
				local before = hum.Health
				hum:TakeDamage(dmg)
				if killer and VD.onKill and pl ~= killer and before > 0 and hum.Health <= 0 then VD.onKill(killer, ch) end
				-- knocked back by the blast
				local away = (hrp.Position - pos) * Vector3.new(1, 0, 1)
				if away.Magnitude < 0.1 then away = Vector3.new(1, 0, 0) end
				hrp.AssemblyLinearVelocity += away.Unit * (40 * (1 - d / VD.BLAST_RADIUS)) + Vector3.new(0, 25 * (1 - d / VD.BLAST_RADIUS), 0)
			end
		end
	end
	-- the shell: charred paint, glass gone, tyres burnt off, rims scorched
	for _, p in ipairs(car:GetDescendants()) do
		if p:IsA("BasePart") then
			local lk = lookOf(p)
			local sa = p:FindFirstChildOfClass("SurfaceAppearance")
			if lk == "Paint" or lk == "SteeringPaint" then
				if sa then sa.Color = Color3.fromRGB(34, 30, 28) else p.Color = Color3.fromRGB(34, 30, 28) end
				p.Material = sa and p.Material or Enum.Material.CorrodedMetal
			elseif lk == "Glass" or lk == "Lens" or lk == "Tail" or lk == "Amber" or lk == "Projector" or lk == "Reverse" or lk == "DRL" or lk == "TailLens" then
				p.Transparency = 1
			elseif lk == "Tire" then
				p.Transparency = 1
			elseif lk == "Rim" or lk == "Lip" or lk == "Chrome" or lk == "LampChrome" or lk == "Lug" then
				if sa then sa.Color = Color3.fromRGB(46, 42, 40) else p.Color = Color3.fromRGB(46, 42, 40) end
			elseif p:GetAttribute("Cabin") or lk:find("^Cabin") then
				if sa then sa.Color = Color3.fromRGB(30, 28, 26) end
			end
			if p.Name == "Crack" then p:Destroy() end
		elseif p:IsA("SpotLight") or p:IsA("PointLight") or p:IsA("SurfaceLight") then
			p.Enabled = false
		elseif p:IsA("ProximityPrompt") then
			p.Enabled = false
		end
	end
	Fx:FireAllClients("explode", car, { pos = pos })
	if VD.onBlast then task.spawn(VD.onBlast, pos, killer) end
	-- the wreck jumps on the blast, then sits on its floor
	if root then
		root.Anchored = false
		local f, t = root:FindFirstChild("SimForce"), root:FindFirstChild("SimTorque")
		if f then f.Force = Vector3.zero; f.Enabled = false end
		if t then t.Torque = Vector3.zero; t.Enabled = false end
		pcall(function() root:SetNetworkOwner(nil) end)
		root.AssemblyLinearVelocity = Vector3.new(math.random(-6, 6), 30 + math.random() * 8, math.random(-6, 6))
		root.AssemblyAngularVelocity = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 3
		task.delay(7, function()
			if root.Parent and root.AssemblyLinearVelocity.Magnitude < 3 then root.Anchored = true end
		end)
	end
	task.delay(VD.WRECK_TIME, function()
		if car.Parent then car:Destroy() end
	end)
end
VD.explode = explode

local function damage(car, amount, player)
	ensure(car)
	if car:GetAttribute("Wrecked") then return end
	if player then lastShooter[car] = player end
	local maxH = car:GetAttribute("MaxHealth")
	local h = math.max(0, car:GetAttribute("Health") - amount)
	car:SetAttribute("Health", h)
	if h <= 0 then explode(car)
	elseif h <= maxH * VD.FIRE_AT then ignite(car) end
end
VD.damage = damage

-- the car's collision hulls (body chunks, the glass mesh's Box / Hull fidelity) can bridge the window openings, so a
-- round aimed at a window lands on "bodywork". Look along the shot for the real glass (precise collision): if it is
-- within 2.5 studs of where the round landed (the Toro 9 seal hull sits ~2 out), it hit the window. Returns the glass hit or nil.
local function glassAlong(car, pos, dir)
	if not dir or car:GetAttribute("GlassBroken") then return nil end
	local list = {}
	for _, p in ipairs(car:GetDescendants()) do
		if p:IsA("BasePart") and lookOf(p) == "Glass" and p.CanQuery then table.insert(list, p) end
	end
	if #list == 0 then return nil end
	local params = RaycastParams.new(); params.FilterType = Enum.RaycastFilterType.Include; params.FilterDescendantsInstances = list
	local d = dir.Unit
	return workspace:Raycast(pos - d * 5, d * 7.5, params)
end

-- called by WeaponService for every bullet that strikes a car part. Returns { pass = true } when the round went
-- through a window (re-cast past it to reach whoever sits behind), or nil when it was not a car.
function VD.hit(player, part, pos, normal, item, dir)
	local car = carOf(part)
	if not car then return nil end
	ensure(car)
	local lk = lookOf(part)
	local corner, wheel = tyreCorner(part)
	local dmg = (item and item.damage or 25)
	if lk ~= "Glass" and not (corner and lk == "Tire") then
		local g = glassAlong(car, pos, dir)
		if g then part, pos, normal, lk = g.Instance, g.Position, g.Normal, "Glass" end
	end
	if corner and lk == "Tire" then
		blowTyre(car, corner, wheel, pos, player)
		damage(car, dmg * 0.2, player)
		return { kind = "tyre" }
	end
	if lk == "Glass" then
		local n = (car:GetAttribute("GlassHits") or 0) + 1
		car:SetAttribute("GlassHits", n)
		if n >= VD.GLASS_HITS then
			shatterGlass(car, pos, dir or -normal, false)
		else
			mark(car, part, pos, normal, "glass")
			Fx:FireAllClients("hit", car, { pos = pos, normal = normal, kind = "glass" })
		end
		damage(car, dmg * 0.15, player)
		return { kind = "glass", pass = true }
	end
	if not (corner and (lk == "Rim" or lk == "Lip" or lk == "RimDark")) then
		mark(car, part, pos, normal, "metal")
	end
	-- the engine bay (front third, above the axle line) and the fuel tank (rear, low) take more
	local root = car.PrimaryPart
	local mult = 1
	if root then
		local rel = root.CFrame:PointToObjectSpace(pos)
		local half = root.Size.Z / 2
		if rel.Z < -half * 0.45 then mult = 1.5 elseif rel.Z > half * 0.55 and rel.Y < 0.3 then mult = 1.25 end
	end
	damage(car, dmg * mult, player)
	Fx:FireAllClients("hit", car, { pos = pos, normal = normal, kind = "metal" })
	return { kind = "metal" }
end

-- crashes: the server watches every car's speed; losing a lot of it in a split second is a crash. The cost grows with
-- the speed lost; a bad one shatters the glass. Anchored cars (parked, on the lift) and wrecks are left alone.
local history = {}             -- [car] = { {t, v}, ... } the last ~0.3 s of velocity
local cooldown = {}
RunService.Heartbeat:Connect(function()
	local now = os.clock()
	for _, car in ipairs(CS:GetTagged("RBXCar")) do
		local root = car.PrimaryPart
		if not root or not car:IsDescendantOf(workspace) or root.Anchored or car:GetAttribute("Wrecked") or car:GetAttribute("OnLift") then
			history[car] = nil
			continue
		end
		local h = history[car]
		if not h then h = {}; history[car] = h end
		local v = root.AssemblyLinearVelocity
		table.insert(h, { now, v })
		while #h > 1 and now - h[1][1] > 0.3 do table.remove(h, 1) end
		local old
		for i = #h, 1, -1 do if now - h[i][1] >= 0.12 then old = h[i]; break end end
		if old and now - (cooldown[car] or 0) > 0.8 then
			local before, after = old[2], v
			-- what was lost: the change in velocity, counting a sudden stop or a bounce, not a fall (vertical counts less)
			local dv = (before - after) * Vector3.new(1, 0.5, 1)
			local lost = dv.Magnitude * VD.MPH_PER_STUD
			-- only a loss of speed is a crash (speeding up, or being shoved faster, isn't)
			if lost >= VD.CRASH_MIN and before.Magnitude * VD.MPH_PER_STUD >= VD.CRASH_MIN and after.Magnitude < before.Magnitude - 4 then
				cooldown[car] = now
				ensure(car)
				local bad = lost >= VD.CRASH_BAD
				local at = root.Position + (before.Magnitude > 1 and before.Unit * root.Size.Z * 0.45 or Vector3.zero)
				Fx:FireAllClients("crash", car, { pos = at, lost = lost, bad = bad })
				if bad then shatterGlass(car, at, before.Magnitude > 1 and before.Unit or root.CFrame.LookVector, true) end
				damage(car, (lost - 10) * VD.CRASH_DAMAGE, nil)
				table.clear(h)
			end
		end
	end
	for car in pairs(history) do if not car.Parent then history[car] = nil; cooldown[car] = nil end end
	for car in pairs(lastShooter) do if not car.Parent then lastShooter[car] = nil end end
end)

-- fire burns the car down
RunService.Heartbeat:Connect(function(dt)
	for car in pairs(burning) do
		if not car.Parent then burning[car] = nil
		else
			local maxH = car:GetAttribute("MaxHealth") or VD.MAX_HEALTH
			local h = (car:GetAttribute("Health") or maxH) - maxH * VD.BURN_RATE * dt
			if h <= 0 then explode(car) else car:SetAttribute("Health", h) end
		end
	end
end)


-- the garage (GarageService): put a damaged car right. A wreck can't be repaired (it is cleared and respawned instead).
function VD.repair(car)
	if not car or car:GetAttribute("Wrecked") then return false end
	burning[car] = nil
	car:SetAttribute("Burning", nil)
	local maxH = math.max(car:GetAttribute("MaxHealth") or 0, VD.MAX_HEALTH)
	car:SetAttribute("MaxHealth", maxH); car:SetAttribute("Health", maxH)
	for _, c in ipairs({ "FL", "FR", "RL", "RR" }) do car:SetAttribute("Blown_" .. c, nil) end
	for _, p in ipairs(car:GetDescendants()) do
		if p:IsA("BasePart") and p:GetAttribute("FullSize") then p.Size = p:GetAttribute("FullSize"); p:SetAttribute("FullSize", nil) end
		if p:IsA("BasePart") and p:GetAttribute("GlassT") ~= nil then           -- new glass
			p.Transparency = p:GetAttribute("GlassT"); p.CanQuery = true; p:SetAttribute("GlassT", nil)
		end
	end
	car:SetAttribute("GlassBroken", nil); car:SetAttribute("GlassHits", nil)
	local d = car:FindFirstChild("Damage"); if d then d:Destroy() end
	return true
end

-- what the garage shows: health share, blown tyres, holes/cracks, burning, wrecked
function VD.state(car)
	local maxH = car:GetAttribute("MaxHealth") or VD.MAX_HEALTH
	local blown = {}
	for _, c in ipairs({ "FL", "FR", "RL", "RR" }) do if car:GetAttribute("Blown_" .. c) then table.insert(blown, c) end end
	local d = car:FindFirstChild("Damage")
	return { health = (car:GetAttribute("Health") or maxH) / maxH, blown = blown, marks = d and #d:GetChildren() or 0,
		burning = car:GetAttribute("Burning") == true, wrecked = car:GetAttribute("Wrecked") == true }
end
return VD
