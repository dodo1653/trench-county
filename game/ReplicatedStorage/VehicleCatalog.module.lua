-- VehicleCatalog: cars sold at RBX Motors. Shared by CarDealership (server) and CarDealershipUI (client).
-- Our own cars: Blender bodies (rbxfun-assets/blender) on the CarSim rig. phys = real-world figures; sound = engine sheet. Fictional marques only.
local Catalog = {}

Catalog.Items = {
	-- Bowling Green C7 Stingray Z51 (real figures: 1,496 kg, 6.2 l V8 460 hp / 630 Nm, 7-speed manual, eLSD, 245/35 R19 + 285/30 R20). Base mesh CC-BY, see rbxfun-assets/CREDITS.md
	{ id = "bowling_c7", body = "C7", finish = "rosso", sound = "v12", tank = 18.5, dash = "super", steeringScale = 1.0, ambient = Color3.fromRGB(255, 70, 50), phys = { scale = 1.65, massKg = 1496, frontWeight = 0.50, rollCenter = 0.1, drive = "RWD", lsd = 150, clutchCap = 1.7,
	  tyre = { radius = 0.335, mu = 1.2, slipAngle = 0.11, slipRatio = 0.1, inertia = 1.35, rolling = 0.012 },
	  brakes = { torque = 9600, bias = 0.62, handbrake = 2500 },
	  engine = { idle = 700, redline = 6500, limiter = 6600, inertia = 0.2, friction = 20, frictionRpm = 0.005, starter = 75,
	    torque = { { 0, 250 }, { 1000, 450 }, { 2000, 540 }, { 3000, 590 }, { 4600, 630 }, { 5300, 615 }, { 6000, 560 }, { 6600, 500 } } },
	  gearbox = { ratios = { [-1] = -2.88, 2.29, 1.61, 1.21, 1.00, 0.81, 0.67, 0.49 }, final = 3.42, shiftTime = 0.16, efficiency = 0.9 },
	  suspension = { freqF = 1.8, freqR = 1.95, zetaBump = 0.3, zetaRebound = 0.5, top = 0.15, droop = 0.11, arbF = 34000, arbR = 22000 },
	  aero = { cda = 0.62, cla = 0.28 }, steer = { lock = 33 } },
	  name = "Bowling Green C7 Stingray", price = 85000,  paint = Color3.fromRGB(150, 18, 16),  caliper = Color3.fromRGB(170, 20, 18), rim = Color3.fromRGB(26, 26, 28),
	  maxSpeed = 96,  torque = 54000, desc = "Front-mid 6.2 litre V8, 460 hp, seven-speed manual. Long bonnet, short tail, all American." },
	-- Goteborg 240 GL: the boxy Swedish saloon (real 240 GL figures: 1,300 kg, B230F 2.3 l four, 185 Nm, M46 4-speed + overdrive, 185/70 R14). Base mesh CC-BY, see rbxfun-assets/CREDITS.md
	{ id = "goteborg_gl", body = "V240", finish = "rosso", sound = "i4", tank = 15.8, dash = "80s", steeringScale = 1.0, ambient = Color3.fromRGB(255, 150, 60), phys = { scale = 1.65, massKg = 1300, frontWeight = 0.53, rollCenter = 0.08, drive = "RWD", lsd = 30, clutchCap = 1.4,
	  tyre = { radius = 0.315, mu = 1.0, slipAngle = 0.13, slipRatio = 0.12, inertia = 1.0, rolling = 0.014 },
	  brakes = { torque = 5200, bias = 0.66, handbrake = 2000 },
	  engine = { idle = 800, redline = 5500, limiter = 5800, inertia = 0.16, friction = 16, frictionRpm = 0.005, starter = 60,
	    torque = { { 0, 110 }, { 1000, 150 }, { 2000, 175 }, { 2750, 185 }, { 3500, 182 }, { 4500, 170 }, { 5400, 150 }, { 5800, 135 } } },
	  gearbox = { ratios = { [-1] = -3.68, 4.03, 2.16, 1.37, 1.00, 0.79 }, final = 3.73, shiftTime = 0.22, efficiency = 0.9 },
	  suspension = { freqF = 1.35, freqR = 1.5, zetaBump = 0.27, zetaRebound = 0.42, top = 0.17, droop = 0.15, arbF = 18000, arbR = 8000 },
	  aero = { cda = 0.84, cla = 0.0 }, steer = { lock = 34 } },
	  name = "Goteborg 240 GL",        price = 5000,  paint = Color3.fromRGB(110, 22, 20),   caliper = Color3.fromRGB(40, 40, 42),
	  maxSpeed = 70,  torque = 30000, desc = "The boxy Swedish saloon. 2.3 litre four, four speeds and an overdrive. Built like a safe, runs forever." },
	-- Goteborg 240 Turbo (real 240 Turbo figures: 1,350 kg, B21ET 2.1 l turbo four, 240 Nm, M46 + overdrive, five-spoke alloys)
	{ id = "goteborg_turbo", body = "V240T", finish = "argento", sound = "i4", tank = 15.8, dash = "80s", steeringScale = 1.0, ambient = Color3.fromRGB(255, 150, 60), phys = { scale = 1.65, massKg = 1350, frontWeight = 0.54, rollCenter = 0.08, drive = "RWD", lsd = 60, clutchCap = 1.5,
	  tyre = { radius = 0.315, mu = 1.05, slipAngle = 0.125, slipRatio = 0.115, inertia = 1.05, rolling = 0.013 },
	  brakes = { torque = 5800, bias = 0.65, handbrake = 2100 },
	  engine = { idle = 850, redline = 5800, limiter = 6000, inertia = 0.16, friction = 16, frictionRpm = 0.005, starter = 60,
	    torque = { { 0, 120 }, { 1000, 150 }, { 2000, 185 }, { 3000, 230 }, { 3750, 240 }, { 4500, 232 }, { 5200, 210 }, { 6000, 180 } },
	    turbo = { spool = 2600, full = 3600, lag = 0.8, share = 0.35 } },
	  gearbox = { ratios = { [-1] = -3.68, 4.03, 2.16, 1.37, 1.00, 0.79 }, final = 3.54, shiftTime = 0.2, efficiency = 0.9 },
	  suspension = { freqF = 1.45, freqR = 1.6, zetaBump = 0.28, zetaRebound = 0.45, top = 0.16, droop = 0.14, arbF = 21000, arbR = 10000 },
	  aero = { cda = 0.82, cla = 0.0 }, steer = { lock = 34 } },
	  name = "Goteborg 240 Turbo",     price = 8000,  paint = Color3.fromRGB(150, 152, 156), caliper = Color3.fromRGB(40, 40, 42), rim = Color3.fromRGB(176, 178, 182),
	  maxSpeed = 78,  torque = 36000, desc = "The brick with a turbo. Boost arrives late and all at once; five-spoke alloys, a little lower." },
	-- G82-generation twin-turbo straight-six coupe (real M4 Competition figures: 1,725 kg, 650 Nm, 8-speed, RWD). Base mesh CC-BY, see rbxfun-assets/CREDITS.md
	{ id = "strada_s", body = "M4", finish = "graphite", sound = "i6t", tank = 15.3, dash = "super", steeringScale = 1.0, ambient = Color3.fromRGB(255, 132, 44), phys = { scale = 1.65, massKg = 1725, frontWeight = 0.535, rollCenter = 0.1, drive = "RWD", lsd = 160, clutchCap = 1.7,
	  tyre = { radius = 0.34, mu = 1.2, slipAngle = 0.11, slipRatio = 0.1, inertia = 1.4, rolling = 0.012 },
	  brakes = { torque = 10000, bias = 0.62, handbrake = 2600 },
	  engine = { idle = 800, redline = 7200, limiter = 7300, inertia = 0.17, friction = 20, frictionRpm = 0.005, starter = 70,
	    torque = { { 0, 280 }, { 1000, 420 }, { 2000, 590 }, { 2750, 650 }, { 5500, 650 }, { 6250, 580 }, { 7000, 500 }, { 7300, 460 } },
	    turbo = { spool = 1800, full = 2750, lag = 0.4, share = 0.45 } },
	  gearbox = { ratios = { [-1] = -3.46, 5.00, 3.20, 2.14, 1.72, 1.31, 1.00, 0.82, 0.64 }, final = 3.15, shiftTime = 0.09, efficiency = 0.9 },
	  suspension = { freqF = 1.9, freqR = 2.1, zetaBump = 0.3, zetaRebound = 0.5, top = 0.16, droop = 0.12, arbF = 36000, arbR = 26000 },
	  aero = { cda = 0.65, cla = 0.2 }, steer = { lock = 33 } },  name = "Bavaria G82 Competition",       price = 65000,   paint = Color3.fromRGB(58, 60, 64),   caliper = Color3.fromRGB(170, 30, 30),
	  maxSpeed = 85,  torque = 42000, desc = "Munich's twin-turbo straight-six coupe, 503 hp, 8-speed. Tall grille, laser lights, carbon roof." },
	-- 90s twin-turbo straight-six GT (real-car figures: 1,510 kg, 431 Nm, Getrag 6-speed, 235/45 R17 + 255/40 R17)
	{ id = "strada_gt", body = "GT", finish = "rosso", sound = "i6t", tank = 18.5, dash = "90s", ambient = Color3.fromRGB(40, 110, 255), phys = { scale = 1.65, massKg = 1510, frontWeight = 0.53, rollCenter = 0.1, drive = "RWD", lsd = 130, clutchCap = 1.6,
	  tyre = { radius = 0.322, mu = 1.16, slipAngle = 0.115, slipRatio = 0.105, inertia = 1.25, rolling = 0.012 },
	  brakes = { torque = 7400, bias = 0.64, handbrake = 2400 },
	  engine = { idle = 800, redline = 6800, limiter = 7000, inertia = 0.19, friction = 18, frictionRpm = 0.005, starter = 70,
	    torque = { { 0, 140 }, { 1000, 240 }, { 2000, 330 }, { 3000, 400 }, { 4000, 431 }, { 4800, 425 }, { 5600, 405 }, { 6400, 370 }, { 7000, 330 } },
	    turbo = { spool = 2400, full = 3700, lag = 0.55, share = 0.42 } },
	  gearbox = { ratios = { [-1] = -3.28, 3.83, 2.36, 1.69, 1.31, 1.00, 0.79 }, final = 3.27, shiftTime = 0.17, efficiency = 0.9 },
	  suspension = { freqF = 1.85, freqR = 2.05, zetaBump = 0.3, zetaRebound = 0.5, top = 0.17, droop = 0.13, arbF = 32000, arbR = 20000 },
	  aero = { cda = 0.63, cla = 0.2 }, steer = { lock = 33 } },
	  name = "Strada GT",      price = 30000,   paint = Color3.fromRGB(150, 16, 14),   caliper = Color3.fromRGB(170, 20, 18),
	  maxSpeed = 95,  torque = 50000, desc = "Twin-turbo straight six, big wing, quad round tails. The 90s hero." },
	-- R34-generation RB26 twin-turbo straight-six AWD coupe (real V-Spec II figures: 1,560 kg, 392 Nm, Getrag 6-speed, ATTESA AWD, 245/40 R18). Base mesh CC-BY, see rbxfun-assets/CREDITS.md
	{ id = "kaze_rs", body = "R34", finish = "graphite", sound = "i6t", tank = 17.2, dash = "90s", steeringScale = 1.0, ambient = Color3.fromRGB(255, 150, 60), phys = { scale = 1.65, massKg = 1560, frontWeight = 0.56, rollCenter = 0.1, drive = "AWD", frontSplit = 0.35, lsd = 140, clutchCap = 1.7,
	  tyre = { radius = 0.347, mu = 1.18, slipAngle = 0.11, slipRatio = 0.1, inertia = 1.35, rolling = 0.012 },
	  brakes = { torque = 8800, bias = 0.62, handbrake = 2600 },
	  engine = { idle = 900, redline = 8000, limiter = 8100, inertia = 0.17, friction = 18, frictionRpm = 0.005, starter = 70,
	    torque = { { 0, 150 }, { 1000, 220 }, { 2000, 290 }, { 3000, 350 }, { 4400, 392 }, { 5500, 388 }, { 6800, 355 }, { 7600, 320 }, { 8100, 290 } },
	    turbo = { spool = 2800, full = 4000, lag = 0.5, share = 0.45 } },
	  gearbox = { ratios = { [-1] = -3.28, 3.83, 2.36, 1.69, 1.31, 1.00, 0.79 }, final = 3.55, shiftTime = 0.15, efficiency = 0.88 },
	  suspension = { freqF = 1.9, freqR = 2.0, zetaBump = 0.3, zetaRebound = 0.5, top = 0.16, droop = 0.12, arbF = 32000, arbR = 24000 },
	  aero = { cda = 0.66, cla = 0.3 }, steer = { lock = 33 } },
	  name = "Kanagawa R34 V-Spec II",        price = 50000,  paint = Color3.fromRGB(92, 94, 98),   caliper = Color3.fromRGB(170, 20, 18), rim = Color3.fromRGB(24, 24, 26),
	  maxSpeed = 98,  torque = 52000, desc = "The RB26 twin-turbo straight six, ATTESA all-wheel drive, Getrag 6-speed. The tuner legend." },
	-- rear-engined twin-turbo flat-six coupe (real figures: 1,640 kg, 800 Nm, 8-speed, 255/35 R20 + 315/30 R21). Base mesh CC-BY, see rbxfun-assets/CREDITS.md
	{ id = "toro_v12", body = "Toro9", finish = "giallo", sound = "i6t", tank = 17.7, dash = "super", steeringScale = 1.0, phys = { scale = 1.65, massKg = 1640, frontWeight = 0.38, rollCenter = 0.11, drive = "AWD", frontSplit = 0.3, lsd = 150, clutchCap = 1.7,
	  tyre = { radius = 0.354, mu = 1.26, slipAngle = 0.105, slipRatio = 0.1, inertia = 1.45, rolling = 0.012 },
	  brakes = { torque = 11000, bias = 0.60, handbrake = 2600 },
	  engine = { idle = 850, redline = 7000, limiter = 7200, inertia = 0.17, friction = 20, frictionRpm = 0.005, starter = 75,
	    torque = { { 0, 300 }, { 1000, 450 }, { 2000, 700 }, { 2500, 800 }, { 4000, 800 }, { 5000, 760 }, { 6000, 720 }, { 6750, 680 }, { 7200, 600 } },
	    turbo = { spool = 2000, full = 2600, lag = 0.35, share = 0.45 } },
	  gearbox = { ratios = { [-1] = -4.0, 4.89, 3.17, 2.27, 1.72, 1.36, 1.10, 0.86, 0.71 }, final = 3.19, shiftTime = 0.08, efficiency = 0.9 },
	  suspension = { freqF = 2.0, freqR = 2.3, zetaBump = 0.32, zetaRebound = 0.52, top = 0.16, droop = 0.12, arbF = 40000, arbR = 30000 },
	  aero = { cda = 0.66, cla = 0.6 }, steer = { lock = 32 } },
	  name = "Zuffen 992 Turbo S",   price = 250000,  paint = Color3.fromRGB(240, 172, 10),  caliper = Color3.fromRGB(20, 20, 22),
	  maxSpeed = 115, torque = 64000, desc = "Rear-engined 3.8 twin-turbo flat six, 641 hp, all-wheel drive. Wide hips, light bar, the one everyone knows." },
	{ id = "toro_nero", hidden = true, body = "Toro9", finish = "nero", sound = "i6t", tank = 17.7, dash = "super", steeringScale = 1.0, phys = { scale = 1.65, massKg = 1640, frontWeight = 0.38, rollCenter = 0.11, drive = "AWD", frontSplit = 0.3, lsd = 150, clutchCap = 1.7,
	  tyre = { radius = 0.354, mu = 1.26, slipAngle = 0.105, slipRatio = 0.1, inertia = 1.45, rolling = 0.012 },
	  brakes = { torque = 11000, bias = 0.60, handbrake = 2600 },
	  engine = { idle = 850, redline = 7000, limiter = 7200, inertia = 0.17, friction = 20, frictionRpm = 0.005, starter = 75,
	    torque = { { 0, 300 }, { 1000, 450 }, { 2000, 700 }, { 2500, 800 }, { 4000, 800 }, { 5000, 760 }, { 6000, 720 }, { 6750, 680 }, { 7200, 600 } },
	    turbo = { spool = 2000, full = 2600, lag = 0.35, share = 0.45 } },
	  gearbox = { ratios = { [-1] = -4.0, 4.89, 3.17, 2.27, 1.72, 1.36, 1.10, 0.86, 0.71 }, final = 3.19, shiftTime = 0.08, efficiency = 0.9 },
	  suspension = { freqF = 2.0, freqR = 2.3, zetaBump = 0.32, zetaRebound = 0.52, top = 0.16, droop = 0.12, arbF = 40000, arbR = 30000 },
	  aero = { cda = 0.66, cla = 0.6 }, steer = { lock = 32 } },
	  name = "Zuffen 992 Turbo S Nero",    price = 400000,  paint = Color3.fromRGB(18, 18, 20),   caliper = Color3.fromRGB(214, 170, 74),
	  maxSpeed = 120, torque = 68000, desc = "Black on black. Executive spec." },
	{ id = "toro_oro", hidden = true, body = "Toro9", finish = "oro", sound = "i6t", tank = 17.7, dash = "super", steeringScale = 1.0, phys = { scale = 1.65, massKg = 1640, frontWeight = 0.38, rollCenter = 0.11, drive = "AWD", frontSplit = 0.3, lsd = 150, clutchCap = 1.7,
	  tyre = { radius = 0.354, mu = 1.26, slipAngle = 0.105, slipRatio = 0.1, inertia = 1.45, rolling = 0.012 },
	  brakes = { torque = 11000, bias = 0.60, handbrake = 2600 },
	  engine = { idle = 850, redline = 7000, limiter = 7200, inertia = 0.17, friction = 20, frictionRpm = 0.005, starter = 75,
	    torque = { { 0, 300 }, { 1000, 450 }, { 2000, 700 }, { 2500, 800 }, { 4000, 800 }, { 5000, 760 }, { 6000, 720 }, { 6750, 680 }, { 7200, 600 } },
	    turbo = { spool = 2000, full = 2600, lag = 0.35, share = 0.45 } },
	  gearbox = { ratios = { [-1] = -4.0, 4.89, 3.17, 2.27, 1.72, 1.36, 1.10, 0.86, 0.71 }, final = 3.19, shiftTime = 0.08, efficiency = 0.9 },
	  suspension = { freqF = 2.0, freqR = 2.3, zetaBump = 0.32, zetaRebound = 0.52, top = 0.16, droop = 0.12, arbF = 40000, arbR = 30000 },
	  aero = { cda = 0.66, cla = 0.6 }, steer = { lock = 32 } },
	  name = "Zuffen 992 Turbo S Oro",     price = 1000000, paint = Color3.fromRGB(214, 170, 74),  caliper = Color3.fromRGB(20, 20, 22),
	  maxSpeed = 125, torque = 72000, desc = "Gold. The trade paid off.", prestige = true },
}

-- old dealership ids (pre-rebuild saves) -> new cars
Catalog.Legacy = { SportsCar = "strada_s", LuxurySedan = "strada_gt", LuxurySUV = "strada_gt" }

-- not sold: development vehicles (spawned by devs only)
Catalog.Dev = {
}

local byId = {}
for i, c in ipairs(Catalog.Items) do c.order = i; byId[c.id] = c end
Catalog.ById = byId
function Catalog.Get(id) return byId[id] end

return Catalog
