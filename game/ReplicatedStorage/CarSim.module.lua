-- CarSim: raycast-suspension car physics with a real drivetrain (engine -> clutch -> manual gearbox -> diff -> tyres).
-- It runs wherever the car is simulated: the driver's client (network owner), or the server while a parked car settles.
-- Everything inside is SI (m, kg, N, s); 1 stud = 0.35 m. Roblox forces are scaled by the assembly mass, so the car
-- behaves like its spec whatever the part densities, and Roblox's gravity is trimmed to a real 9.81 m/s^2.
--
-- Car template contract (built by BuildScripts.Vehicles, bodies from Blender):
--   Model (tag "RBXCar", attr CarId, Fuel 0..1, TankGallons)  PrimaryPart = Chassis
--   Chassis: Attachments WheelFL/FR/RL/RR at the hub centres (static ride height), DriverEye, DoorL, DoorR;
--            VectorForce "SimForce" + Torque "SimTorque" (world space)
--   Wheel_FL..RR: visual wheel assemblies on Motor6D "WheelMotor_XX" (clients set .Transform)
--   DriverSeat / PassengerSeat (Seat), optional SteeringWheel on Motor6D "SteeringMotor"
local Sim = {}
Sim.__index = Sim

local STUD = 0.35
local G = 9.81
local RHO = 1.225
local WHEELS = { "FL", "FR", "RL", "RR" }
Sim.STUD = STUD
Sim.WHEELS = WHEELS

-- defaults: a 1,450 kg rear-drive GT; catalog entries override any of these
Sim.DEFAULT = {
	scale = 1.45,   -- model size vs real life (1 stud = 0.35 m / scale for this car)
	massKg = 1450, frontWeight = 0.46, rollCenter = 0.14,
	suspension = { freqF = 1.9, freqR = 2.1, zetaBump = 0.3, zetaRebound = 0.5, top = 0.2, droop = 0.14, arbF = 30000, arbR = 20000 },
	tyre = { radius = 0.335, mu = 1.1, slipAngle = 0.12, slipRatio = 0.11, inertia = 1.3, rolling = 0.013,
		relaxLat = 0.3, relaxLong = 0.15, loadSens = 0.13 },   -- relaxation lengths (m): the patch needs some rolling to build slip
	brakes = { torque = 6200, bias = 0.66, handbrake = 2400 },
	engine = { idle = 850, redline = 7400, limiter = 7650, inertia = 0.2, friction = 16, frictionRpm = 0.005, starter = 70,
		torque = { { 0, 110 }, { 1000, 220 }, { 2500, 330 }, { 4000, 395 }, { 5500, 420 }, { 6800, 395 }, { 7800, 330 } } },
	gearbox = { ratios = { [-1] = -3.3, 3.45, 2.32, 1.72, 1.35, 1.09, 0.88 }, final = 3.73, shiftTime = 0.18, efficiency = 0.9 },
	drive = "RWD", frontSplit = 0.35, lsd = 90, clutchCap = 1.7,   -- frontSplit: AWD torque share to the front axle
	steer = { lock = 33 },
	aero = { cda = 0.64, cla = 0.22 },
	fuel = { idleGps = 0.0003, fullGps = 0.0045 },
}

local SURFACE = {
	[Enum.Material.Asphalt] = 1.0, [Enum.Material.Concrete] = 0.97, [Enum.Material.Pavement] = 0.97, [Enum.Material.Basalt] = 0.9,
	[Enum.Material.Slate] = 0.9, [Enum.Material.Cobblestone] = 0.82, [Enum.Material.Brick] = 0.85, [Enum.Material.Rock] = 0.8,
	[Enum.Material.Grass] = 0.62, [Enum.Material.LeafyGrass] = 0.6, [Enum.Material.Ground] = 0.6, [Enum.Material.Mud] = 0.45,
	[Enum.Material.Sand] = 0.55, [Enum.Material.Snow] = 0.35, [Enum.Material.Ice] = 0.15, [Enum.Material.Glacier] = 0.2,
	[Enum.Material.WoodPlanks] = 0.75, [Enum.Material.Wood] = 0.75,
}

local function merge(base, over)
	local t = {}
	for k, v in pairs(base) do t[k] = v end
	if over then
		for k, v in pairs(over) do
			if type(v) == "table" and type(base[k]) == "table" and k ~= "torque" and k ~= "ratios" then t[k] = merge(base[k], v) else t[k] = v end
		end
	end
	return t
end
function Sim.spec(over) return merge(Sim.DEFAULT, over) end

local function lerpTable(t, x)
	if x <= t[1][1] then return t[1][2] end
	for i = 2, #t do
		if x <= t[i][1] then
			local a, b = t[i - 1], t[i]
			return a[2] + (b[2] - a[2]) * (x - a[1]) / (b[1] - a[1])
		end
	end
	return t[#t][2]
end
Sim.lerpTable = lerpTable

-- normalised tyre curve: 1.0 at the peak slip (s = 1), ~0.8 when fully sliding
local function tyreCurve(s) return math.sin(1.28 * math.atan(2.07 * s)) end   -- slides keep ~92% of peak (was 81%)

function Sim.new(model, spec)
	local self = setmetatable({}, Sim)
	self.model, self.spec = model, spec
	self.stud = STUD / (spec.scale or 1)
	local STUD = self.stud
	local root = model.PrimaryPart
	self.root = root
	self.force = root:FindFirstChild("SimForce")
	self.torque = root:FindFirstChild("SimTorque")
	local susp, tyre = spec.suspension, spec.tyre
	self.wheels, self.driven = {}, {}
	local front = spec.frontWeight
	for _, n in ipairs(WHEELS) do
		local att = root:FindFirstChild("Wheel" .. n)
		local isFront = n:sub(1, 1) == "F"
		local corner = spec.massKg * (isFront and front or 1 - front) / 2
		local k = corner * (2 * math.pi * (isFront and susp.freqF or susp.freqR)) ^ 2
		local w = {
			name = n, front = isFront, left = n:sub(2, 2) == "L",
			hub = att.Position, k = k, free = susp.top + corner * G / k,
			cB = 2 * susp.zetaBump * math.sqrt(k * corner), cR = 2 * susp.zetaRebound * math.sqrt(k * corner),
			corner = corner, fzNom = corner * G,
			len = susp.top, lenPrev = susp.top, omega = 0, spin = 0, steer = 0, fz = 0,
			fx = 0, fy = 0, kappa = 0, slip = 0, contact = false, mu = 1, brakeT = 0, vLatF = 0, kappaF = 0,
			driven = spec.drive == "AWD" or (spec.drive == "RWD" and not isFront) or (spec.drive == "FWD" and isFront),
		}
		table.insert(self.wheels, w)
		if w.driven then table.insert(self.driven, w) end
		self[n] = w
	end
	self.wheelbase = math.abs(self.FL.hub.Z - self.RL.hub.Z) * STUD
	self.track = math.abs(self.FL.hub.X - self.FR.hub.X) * STUD
	self.maxTorque = 0
	for _, p in ipairs(spec.engine.torque) do self.maxTorque = math.max(self.maxTorque, p[2]) end
	self.nGears = #spec.gearbox.ratios
	self.gear, self.clutch, self.shiftTimer, self.pendingGear = 0, 0, 0, nil
	self.engine = { omega = 0, on = false, cranking = 0 }
	self.boost = 0   -- turbo: 0..1 of full boost, lags the throttle
	self.rpm, self.cut, self.stalled = 0, false, false
	self.speed, self.fwdSpeed, self.steerAngle = 0, 0, 0
	self.events = {}
	self.rayParams = RaycastParams.new()
	self.rayParams.FilterType = Enum.RaycastFilterType.Exclude
	self.rayParams.RespectCanCollide = true
	self:refreshFilter()
	return self
end

-- never ride on players or on the car itself
function Sim:refreshFilter()
	local list = { self.model }
	for _, p in ipairs(game:GetService("Players"):GetPlayers()) do
		if p.Character then table.insert(list, p.Character) end
	end
	self.rayParams.FilterDescendantsInstances = list
end

function Sim:emit(name, ...) table.insert(self.events, { name, ... }) end

-- ignition: crank the starter; the engine catches once it spins past ~350 rpm with fuel in the tank
function Sim:start()
	if self.engine.on then return end
	self.engine.cranking = 1.1
	self.stalled = false
	self:emit("crank")
end
function Sim:stop()
	if self.engine.on then self.engine.on = false; self:emit("off") end
end

-- sequential shift: dir = +1 / -1. With clutch assist the clutch is worked for you; without it you must hold the clutch.
function Sim:shift(dir, assist)
	local g = self.gear + dir
	if g < -1 or g > self.nGears then return false end
	if g == -1 and self.fwdSpeed > 1.5 then self:emit("grind"); return false end
	if not assist and g ~= 0 and self.clutch > 0.35 then self:emit("grind"); return false end
	if assist and g ~= 0 then
		self.pendingGear = g
		self.shiftTimer = self.spec.gearbox.shiftTime
		self.gear = 0
	else
		self.gear = g
	end
	self:emit("shift", g)
	return true
end

function Sim:_throttle(t, rpm)
	local en = self.spec.engine
	if rpm > en.limiter then self.cut = true elseif rpm < en.limiter - 260 then self.cut = false end
	if self.cut then return 0 end
	if self.engine.on and rpm < en.idle then t = math.max(t, math.clamp((en.idle - rpm) / 260, 0, 0.4)) end
	return t
end

function Sim:_tyre(w)
	if not w.contact then w.fx, w.fy, w.kappa, w.slip = 0, 0, 0, 0; return end
	local t = self.spec.tyre
	local vRef = math.max(math.abs(w.vLong), 3)
	local kappa = (w.omega * t.radius - w.vLong) / vRef
	-- longitudinal relaxation, per substep (h is the drivetrain substep)
	local h = self._h or 1 / 480
	w.kappaF += (kappa - w.kappaF) * math.min(1, math.max(math.abs(w.vLong), 1) * h / (t.relaxLong or 0.15))
	kappa = w.kappaF
	local sx, sy = kappa / t.slipRatio, (w.vLatF / vRef) / t.slipAngle
	local s = math.sqrt(sx * sx + sy * sy)
	w.kappa, w.slip = kappa, s
	if s < 1e-6 then w.fx, w.fy = 0, 0; return end
	local F = 1.2 * t.mu * w.mu * math.clamp(1 - (t.loadSens or 0.13) * (w.fz / w.fzNom - 1), 0.72, 1.12) * w.fz * tyreCurve(s)
	w.fx, w.fy = F * sx / s, -F * sy / s
end

-- inp = { throttle, brake, handbrake, steer (-1..1, already smoothed), clutchPedal (0..1), assist (clutch), abs }
function Sim:step(dt, inp)
	local root = self.root
	if not root or not root.Parent or root.Anchored or dt <= 0 then return end
	dt = math.min(dt, 1 / 30)
	local STUD = self.stud
	local s = self.spec
	local susp, tyre = s.suspension, s.tyre
	local r = tyre.radius
	local cf = root.CFrame
	local up, look, right = cf.UpVector, cf.LookVector, cf.RightVector
	local mass = root.AssemblyMass
	local scale = mass / s.massKg / STUD
	local vel = root.AssemblyLinearVelocity * STUD
	self.speed = vel.Magnitude
	self.fwdSpeed = vel:Dot(look)
	local fuel = self.model:GetAttribute("Fuel") or 1

	-- steering: speed-sensitive lock, Ackermann geometry
	local lock = math.rad(s.steer.lock)
	local v = math.abs(self.fwdSpeed)
	local maxA = math.max(lock * math.clamp(1 - v / 58, 0, 1), math.atan(self.wheelbase * G / math.max(v, 1) ^ 2) + tyre.slipAngle * 1.2)
	maxA = math.min(maxA, lock)
	local st = math.clamp(inp.steer or 0, -1, 1) * maxA
	self.steerAngle = st
	for _, w in ipairs(self.wheels) do
		if w.front and math.abs(st) > 1e-4 then
			local R = self.wheelbase / math.tan(math.abs(st))
			local inner = (st > 0) ~= w.left
			w.steer = math.atan(self.wheelbase / (R + (inner and -1 or 1) * self.track / 2)) * math.sign(st)
		else
			w.steer = 0
		end
	end

	-- suspension: one ray per corner along the strut
	local reach = (susp.top + susp.droop + r) / STUD
	local model = self.model
	for _, w in ipairs(self.wheels) do
		-- a shot-out tyre: the corner sits down on the rim, which grips badly and drags
		w.blown = model:GetAttribute("Blown_" .. w.name) == true
		local rw = w.blown and r * 0.72 or r
		local mount = cf * (w.hub + Vector3.new(0, susp.top / STUD, 0))
		local hit = workspace:Raycast(mount, -up * reach, self.rayParams)
		if hit then
			w.contact = true
			w.len = math.max(hit.Distance * STUD - rw, -0.05)
			w.p, w.n = hit.Position, hit.Normal
			w.mu = (SURFACE[hit.Material] or 0.9) * (w.blown and 0.4 or 1)
		else
			w.contact = false
			w.len = susp.top + susp.droop
		end
		if not self.seeded then w.lenPrev = w.len end
		-- a kerb or step changes the ray length in one frame: cap the damper speed so it never kicks the car up
		local lv = math.clamp((w.len - w.lenPrev) / dt, -2.5, 2.5)
		w.lenPrev = w.len
		local fz = w.k * (w.free - w.len) - (lv > 0 and w.cR or w.cB) * lv
		if w.len < 0.03 then fz += w.k * 4 * (0.03 - w.len) end     -- bump stop
		fz = math.min(fz, w.fzNom * 3.2)                              -- no corner ever pushes harder than ~3 g
		w.fzRaw = w.contact and fz or 0
	end
	self.seeded = true
	for _, pair in ipairs({ { self.FL, self.FR, susp.arbF }, { self.RL, self.RR, susp.arbR } }) do
		local a, b, k = pair[1], pair[2], pair[3]
		local d = k * (b.len - a.len)
		a.fzRaw += a.contact and d or 0
		b.fzRaw -= b.contact and d or 0
	end
	for _, w in ipairs(self.wheels) do
		w.fz = math.max(w.fzRaw, 0)
		if w.contact then
			local f = look * math.cos(w.steer) + right * math.sin(w.steer)
			f = (f - w.n * f:Dot(w.n)).Unit
			local rg = f:Cross(w.n)
			local pv = root:GetVelocityAtPosition(w.p) * STUD
			w.fwd, w.right = f, rg
			w.vLong, w.vLat = pv:Dot(f), pv:Dot(rg)
			-- lateral relaxation: slip angle builds over ~0.45 m of rolling (instant at speed, smooth when parking)
			w.vLatF += (w.vLat - w.vLatF) * math.min(1, math.max(math.abs(w.vLong), 1.5) * dt / (tyre.relaxLat or 0.45))
		else
			w.vLong, w.vLat, w.vLatF = 0, 0, 0
		end
	end

	-- engine start / stall / fuel
	local en, eng = s.engine, self.engine
	if eng.cranking > 0 then
		eng.cranking -= dt
		if eng.omega * 30 / math.pi > 350 and fuel > 0 then eng.on = true; eng.cranking = 0; self:emit("start") end
		if eng.cranking <= 0 and not eng.on then self:emit("nostart") end
	end
	if eng.on and fuel <= 0 then eng.on = false; self:emit("empty") end
	if self.model:GetAttribute("Wrecked") then eng.on = false; eng.cranking = 0 end

	-- clutch: assisted (auto-engage on launch and shifts, never stalls) or the player's pedal
	local ratio = self.gear ~= 0 and s.gearbox.ratios[self.gear] * s.gearbox.final or 0
	if self.shiftTimer > 0 then
		self.shiftTimer -= dt
		if self.shiftTimer <= s.gearbox.shiftTime * 0.5 and self.pendingGear then
			self.gear = self.pendingGear; self.pendingGear = nil
			ratio = s.gearbox.ratios[self.gear] * s.gearbox.final
			-- rev-match on the way down
			local wAvg = 0
			for _, w in ipairs(self.driven) do wAvg += w.omega end
			wAvg /= #self.driven
			local target = math.abs(wAvg * ratio)
			if target > eng.omega and eng.on then eng.omega = math.min(eng.omega + (target - eng.omega) * 0.85, en.limiter * math.pi / 30) end
		end
	end
	local target
	if inp.assist then
		if self.shiftTimer > 0 or self.gear == 0 then
			target = 0
		else
			local wAvg = 0
			for _, w in ipairs(self.driven) do wAvg += w.omega end
			wAvg /= #self.driven
			local gbRpm = math.abs(wAvg * ratio) * 30 / math.pi
			local rpm = eng.omega * 30 / math.pi
			local thr = inp.throttle or 0
			local launch = en.launch or math.max(en.idle * 2.5, en.redline * 0.52)
			if thr > 0.03 and math.abs(self.gear) <= 2 and math.abs(self.fwdSpeed) < 9 and gbRpm < launch * 0.92 then
				-- pulling away: slip the clutch and hold the engine near its launch rpm, like a good driver does
				local hold = en.idle * 1.05 + (launch - en.idle * 1.05) * thr
				target = math.clamp((rpm - hold * 0.8) / (hold * 0.35), 0, 1)
			elseif gbRpm > en.idle * 1.1 and rpm > en.idle * 0.9 then target = 1
			elseif thr > 0.03 then target = math.clamp((rpm - en.idle * 1.05) / 1500, 0, 1)
			else target = 0 end
		end
		self.clutch += math.clamp(target - self.clutch, -14 * dt, (self.shiftTimer > 0 and 14 or 5) * dt)
	else
		self.clutch = 1 - math.clamp(inp.clutchPedal or 0, 0, 1)
	end

	-- anti-stall: as the revs sag toward stalling the clutch slips open (like a modern car), so the engine keeps running
	if eng.on and ratio ~= 0 then
		local rpmNow = eng.omega * 30 / math.pi
		if rpmNow < en.idle * 0.9 then
			self.clutch = math.min(self.clutch, math.clamp((rpmNow - en.idle * 0.55) / (en.idle * 0.35), 0, 1))
		end
	end

	-- brakes per wheel (ABS backs off a locking wheel)
	local brake, hb = math.clamp(inp.brake or 0, 0, 1), math.clamp(inp.handbrake or 0, 0, 1)
	local bt = s.brakes.torque * brake
	for _, w in ipairs(self.wheels) do
		w.brakeT = bt * (w.front and s.brakes.bias or 1 - s.brakes.bias) / 2
		if not w.front then w.brakeT += s.brakes.handbrake * hb end
	end

	-- drivetrain, sub-stepped so the clutch and the tyres stay stable
	local N = 8
	local h = dt / N
	self._h = h
	-- turbo: boost follows load and revs with lag; without boost the engine makes only its off-boost share
	local turbo = en.turbo
	if turbo then
		local rpm0 = eng.omega * 30 / math.pi
		local want = eng.on and (inp.throttle or 0) * math.clamp((rpm0 - turbo.spool) / (turbo.full - turbo.spool), 0, 1) or 0
		self.boost += (want - self.boost) * math.min(1, dt / (want > self.boost and turbo.lag or 0.18))
	end
	local Iw, Ie = tyre.inertia, en.inertia
	local cap = s.clutchCap * self.maxTorque * self.clutch
	local nd = #self.driven
	for _, w in ipairs(self.wheels) do w.fxSum, w.fySum = 0, 0 end
	for _ = 1, N do
		for _, w in ipairs(self.wheels) do
			self:_tyre(w)
			w.fxSum += w.fx; w.fySum += w.fy
		end
		local rpm = eng.omega * 30 / math.pi
		local thr = self:_throttle(eng.on and (inp.throttle or 0) or 0, rpm)
		if inp.tc and thr > 0 then
			-- 2026-10-21 (user: "drifts the moment you accelerate"): watch the COMBINED slip of the driven tyres
			-- (sideways + spin, 1.0 = the grip limit) and keep them just under it, so some grip is always left for
			-- cornering; plus a stability cut when the driven axle starts sliding sideways (the tail stepping out)
			local comb, side, spin = 0, 0, 0
			for _, w in ipairs(self.driven) do
				if w.contact then
					comb = math.max(comb, w.slip or 0)
					spin = math.max(spin, w.kappa)
					side = math.max(side, math.abs(w.vLatF or 0) / math.max(math.abs(w.vLong or 0), 3) / s.tyre.slipAngle)
				end
			end
			local over = math.max(comb - 0.82, (spin - s.tyre.slipRatio * 0.9) / s.tyre.slipRatio, (side - 0.9) * 0.8)
			if over > 0 then thr *= math.clamp(1 - over * 2.2, 0.05, 1); self.tcActive = true else self.tcActive = false end
		end
		local Te = eng.on and thr * lerpTable(en.torque, rpm) or 0
		if turbo then Te *= 1 - turbo.share * (1 - self.boost) end
		if eng.cranking > 0 then Te += en.starter end
		local Tf = eng.omega > 0.5 and (en.friction + en.frictionRpm * rpm) or 0
		local Tcl = 0
		if ratio ~= 0 and cap > 0 then
			local wAvg = 0
			for _, w in ipairs(self.driven) do wAvg += w.omega end
			wAvg /= nd
			local Iref = Iw * nd / (ratio * ratio)
			local k = 0.8 / (1 / Ie + 1 / Iref) / h
			Tcl = math.clamp((eng.omega - wAvg * ratio) * k, -cap, cap)
		end
		eng.omega = math.max(eng.omega + (Te - Tf - Tcl) / Ie * h, 0)
		local Tdrive = Tcl * ratio * s.gearbox.efficiency
		local TwF, TwR = Tdrive / nd, Tdrive / nd
		if s.drive == "AWD" then TwF, TwR = Tdrive * (s.frontSplit or 0.35) / 2, Tdrive * (1 - (s.frontSplit or 0.35)) / 2 end
		-- viscous limited slip between the two wheels of each driven axle
		for _, pair in ipairs({ { self.RL, self.RR }, { self.FL, self.FR } }) do
			local a, b = pair[1], pair[2]
			if a.driven then
				local t = s.lsd * (a.omega - b.omega)
				a.lsdT, b.lsdT = -t, t
			else
				a.lsdT, b.lsdT = 0, 0
			end
		end
		for _, w in ipairs(self.wheels) do
			w.omega += ((w.driven and (w.front and TwF or TwR) or 0) - w.fx * r + w.lsdT) / Iw * h
			local Tb = w.brakeT
			if inp.abs and w.contact and w.kappa < -tyre.slipRatio * 1.3 and math.abs(w.vLong) > 2 then Tb *= 0.35 end
			if Tb > 0 then
				local dw = Tb / Iw * h
				if math.abs(w.omega) <= dw then w.omega = 0 else w.omega -= dw * math.sign(w.omega) end
			end
		end
	end
	local rpm = eng.omega * 30 / math.pi
	self.rpm = rpm
	if eng.on and rpm < 330 then eng.omega = 330 * math.pi / 30; self.rpm = 330 end   -- never stalls (anti-stall above)

	-- forces on the body
	local com = root.AssemblyCenterOfMass
	local F, T = Vector3.zero, Vector3.zero
	local mc = s.massKg / 4
	for _, w in ipairs(self.wheels) do
		w.spin += w.omega * dt
		if w.contact then
			local fx, fy = w.fxSum / N, w.fySum / N
			if math.abs(w.vLong) > 0.05 then fx -= (tyre.rolling + (w.blown and 0.09 or 0)) * w.fz * math.sign(w.vLong) end
			local limY = mc * math.abs(w.vLat) / dt
			fy = math.clamp(fy, -limY, limY)
			local limX = mc * math.abs(w.omega * r - w.vLong) / dt + mc * math.abs(w.vLong) / dt
			fx = math.clamp(fx, -limX, limX)
			local load = w.n * w.fz * scale
			local grip = (w.fwd * fx + w.right * fy) * scale
			local pGrip = w.p + up * (s.rollCenter / STUD)
			F += load + grip
			T += (w.p - com):Cross(load) + (pGrip - com):Cross(grip)
		end
	end
	-- hold-down: a wheel off the ground pulls the car back (kerbs, bumps and shoves no longer float it); ramps up
	-- with how many wheels are up, and damps any upward speed
	do
		local up_n = 0
		for _, w in ipairs(self.wheels) do if not w.contact then up_n += 1 end end
		if up_n > 0 then
			local vy = root.AssemblyLinearVelocity.Y
			F += Vector3.new(0, -mass * (G / STUD) * 0.35 * up_n - mass * math.max(vy, 0) * 2.5, 0)
		end
	end
	local vel2 = vel.Magnitude
	if vel2 > 0.1 then F += -vel * vel2 * 0.5 * RHO * s.aero.cda * scale end
	F += -up * 0.5 * RHO * s.aero.cla * self.fwdSpeed * self.fwdSpeed * scale
	F += Vector3.new(0, mass * (workspace.Gravity - G / STUD), 0)        -- real gravity
	if self.force then self.force.Force = F end
	if self.torque then self.torque.Torque = T end
	self.throttleOut = eng.on and (inp.throttle or 0) or 0
	return self
end

-- release the body (no forces) e.g. when the simulation hands over
function Sim:idle()
	if self.force then self.force.Force = Vector3.zero end
	if self.torque then self.torque.Torque = Vector3.zero end
end

function Sim:fuelUse(dt)
	if not self.engine.on then return 0 end
	local f = self.spec.fuel
	return (f.idleGps + (f.fullGps - f.idleGps) * (self.throttleOut or 0) * math.clamp(self.rpm / self.spec.engine.redline, 0.2, 1)) * dt
end

return Sim
