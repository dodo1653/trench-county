-- ClusterKit: backlit instrument clusters drawn on a car's GaugePanel SurfaceGui, one style per car era.
--   ClusterKit.build(surfaceGui, style, spec) -> cluster with cluster.update(state)
--   style: "80s" (amber-lit pair), "90s" (white-lit three-dial with a centre tach), "super" (big tach + digital speed)
--   state: { rpm, mph, fuel (0..1), temp (0..1), gear, signal ("left"/"right"/"hazard"/nil), beam, handbrake, engine, odo }
local K = {}

local GOTHAM = "rbxasset://fonts/families/GothamSSm.json"
local MONO = "rbxasset://fonts/families/RobotoMono.json"

local THEMES = {
	["80s"] = { face = Color3.fromRGB(10, 9, 8), ink = Color3.fromRGB(255, 150, 46), needle = Color3.fromRGB(255, 96, 40), red = Color3.fromRGB(255, 60, 40), rim = Color3.fromRGB(40, 38, 36), font = GOTHAM },
	["90s"] = { face = Color3.fromRGB(8, 8, 9), ink = Color3.fromRGB(236, 240, 255), needle = Color3.fromRGB(255, 84, 40), red = Color3.fromRGB(255, 50, 50), rim = Color3.fromRGB(70, 72, 78), font = GOTHAM },
	["super"] = { face = Color3.fromRGB(6, 6, 8), ink = Color3.fromRGB(230, 236, 245), needle = Color3.fromRGB(255, 200, 40), red = Color3.fromRGB(255, 50, 50), rim = Color3.fromRGB(150, 120, 60), font = GOTHAM },
}

local function frame(parent, props)
	local f = Instance.new("Frame"); f.BorderSizePixel = 0
	for k, v in pairs(props) do f[k] = v end
	f.Parent = parent; return f
end
local function round(f, r) local c = Instance.new("UICorner"); c.CornerRadius = r or UDim.new(1, 0); c.Parent = f; return f end
local function text(parent, t, props)
	local l = Instance.new("TextLabel"); l.BackgroundTransparency = 1; l.Text = t; l.TextScaled = true
	for k, v in pairs(props) do l[k] = v end
	l.Parent = parent; return l
end

-- a round backlit dial; returns set(value)
local function dial(parent, th, o)
	local root = frame(parent, { Name = o.name, BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = o.pos, Size = o.size, ZIndex = 2 })
	Instance.new("UIAspectRatioConstraint").Parent = root
	round(frame(root, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = th.rim, ZIndex = 2 }))
	local face = round(frame(root, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.94, 0.94), BackgroundColor3 = th.face, ZIndex = 3 }))
	local g = Instance.new("UIGradient"); g.Color = ColorSequence.new(Color3.fromRGB(46, 46, 50), Color3.fromRGB(0, 0, 0)); g.Rotation = 90; g.Parent = face
	local start, sweep = o.start or -135, o.sweep or 270
	local span = o.max - o.min
	local function ang(v) return start + (math.clamp(v, o.min, o.max) - o.min) / span * sweep end
	local steps = math.floor(span / o.minor + 0.5)
	for i = 0, steps do
		local v = o.min + i * o.minor
		local major = math.abs((v - o.min) / o.major - math.floor((v - o.min) / o.major + 0.5)) < 1e-3
		local hold = frame(face, { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Rotation = ang(v), ZIndex = 4 })
		local hot = o.red and v >= o.red
		frame(hold, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.045), Size = major and UDim2.fromScale(0.018, 0.09) or UDim2.fromScale(0.009, 0.05),
			BackgroundColor3 = hot and th.red or th.ink, ZIndex = 5 })
		if major and o.label then
			local a = math.rad(ang(v))
			text(face, o.label(v), { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5 + math.sin(a) * 0.30, 0.5 - math.cos(a) * 0.30),
				Size = UDim2.fromScale(0.2, 0.11), TextColor3 = hot and th.red or th.ink, FontFace = Font.new(th.font, Enum.FontWeight.Medium), ZIndex = 5 })
		end
	end
	if o.red then             -- red band along the rim
		for i = 0, 20 do
			local v = o.red + (o.max - o.red) * i / 20
			local hold = frame(face, { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Rotation = ang(v), ZIndex = 4 })
			frame(hold, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.025), Size = UDim2.fromScale(0.03, 0.03), BackgroundColor3 = th.red, BackgroundTransparency = 0.2, ZIndex = 4 })
		end
	end
	if o.title then text(face, o.title, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.68), Size = UDim2.fromScale(0.34, 0.08), TextColor3 = th.ink, TextTransparency = 0.25, FontFace = Font.new(th.font, Enum.FontWeight.Bold), ZIndex = 5 }) end
	local digital
	if o.digital then digital = text(face, "0", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.80), Size = UDim2.fromScale(0.36, 0.12), TextColor3 = th.ink, FontFace = Font.new(MONO, Enum.FontWeight.Bold), ZIndex = 5 }) end
	local nh = frame(face, { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Rotation = ang(o.min), ZIndex = 6 })
	frame(nh, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 0.56), Size = UDim2.fromScale(0.022, 0.46), BackgroundColor3 = th.needle, ZIndex = 7 })
	round(frame(face, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.12, 0.12), BackgroundColor3 = Color3.fromRGB(20, 20, 22), ZIndex = 8 }))
	return function(v, dig) nh.Rotation = ang(v); if digital and dig then digital.Text = dig end end
end

-- small tell-tale lamp
local function lamp(parent, pos, size, color, label)
	local l = text(parent, label, { AnchorPoint = Vector2.new(0.5, 0.5), Position = pos, Size = size, TextColor3 = color, TextTransparency = 1,
		FontFace = Font.new(GOTHAM, Enum.FontWeight.Heavy), ZIndex = 9 })
	return function(on) l.TextTransparency = on and 0 or 0.92 end
end

function K.build(sg, style, spec)
	sg:ClearAllChildren()
	local th = THEMES[style] or THEMES["90s"]
	local bg = frame(sg, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(4, 4, 5) })
	local redK = (spec and spec.engine.redline or 7000) / 1000
	local maxK = math.ceil(((spec and spec.engine.limiter or 7500) + 600) / 1000)
	local c = { dials = {}, lamps = {} }
	local tachO = { name = "Tach", min = 0, max = maxK, major = 1, minor = 0.5, red = redK, label = function(v) return tostring(math.floor(v)) end, title = "x1000 r/min" }
	if style == "80s" then
		c.dials.speed = dial(bg, th, { name = "Speedo", pos = UDim2.fromScale(0.29, 0.5), size = UDim2.fromScale(0.5, 0.96), min = 0, max = 160, major = 20, minor = 10, label = function(v) return tostring(v) end, title = "MPH" })
		tachO.pos = UDim2.fromScale(0.71, 0.5); tachO.size = UDim2.fromScale(0.5, 0.96)
		c.dials.tach = dial(bg, th, tachO)
		c.dials.fuel = dial(bg, th, { name = "Fuel", pos = UDim2.fromScale(0.5, 0.80), size = UDim2.fromScale(0.16, 0.34), min = 0, max = 1, major = 0.5, minor = 0.25, start = -60, sweep = 120,
			label = function(v) return v == 0 and "E" or v == 1 and "F" or "" end })
	elseif style == "super" then
		tachO.pos = UDim2.fromScale(0.5, 0.5); tachO.size = UDim2.fromScale(0.62, 1.1); tachO.digital = true; tachO.title = nil
		c.dials.tach = dial(bg, th, tachO)
		c.gear = text(bg, "N", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.36), Size = UDim2.fromScale(0.12, 0.3), TextColor3 = th.needle, FontFace = Font.new(GOTHAM, Enum.FontWeight.Heavy), ZIndex = 9 })
		c.dials.fuel = dial(bg, th, { name = "Fuel", pos = UDim2.fromScale(0.13, 0.55), size = UDim2.fromScale(0.2, 0.62), min = 0, max = 1, major = 0.5, minor = 0.25, start = -60, sweep = 120,
			label = function(v) return v == 0 and "E" or v == 1 and "F" or "" end })
		c.dials.temp = dial(bg, th, { name = "Temp", pos = UDim2.fromScale(0.87, 0.55), size = UDim2.fromScale(0.2, 0.62), min = 0, max = 1, major = 0.5, minor = 0.25, start = -60, sweep = 120,
			label = function(v) return v == 0 and "C" or v == 1 and "H" or "" end })
	else -- 90s: speedo left, big tach centre, fuel + temp stacked right
		c.dials.speed = dial(bg, th, { name = "Speedo", pos = UDim2.fromScale(0.17, 0.55), size = UDim2.fromScale(0.36, 0.80), min = 0, max = 180, major = 20, minor = 10, label = function(v) return v % 40 == 0 and tostring(v) or "" end, title = "MPH" })
		tachO.pos = UDim2.fromScale(0.525, 0.5); tachO.size = UDim2.fromScale(0.5, 1.0)
		c.dials.tach = dial(bg, th, tachO)
		c.dials.fuel = dial(bg, th, { name = "Fuel", pos = UDim2.fromScale(0.845, 0.30), size = UDim2.fromScale(0.2, 0.5), min = 0, max = 1, major = 0.5, minor = 0.25, start = -60, sweep = 120,
			label = function(v) return v == 0 and "E" or v == 1 and "F" or "" end })
		c.dials.temp = dial(bg, th, { name = "Temp", pos = UDim2.fromScale(0.845, 0.76), size = UDim2.fromScale(0.2, 0.5), min = 0, max = 1, major = 0.5, minor = 0.25, start = -60, sweep = 120,
			label = function(v) return v == 0 and "C" or v == 1 and "H" or "" end })
	end
	-- tell-tales along the top edge, indicator arrows either side, LCD odometer
	c.lamps.left = lamp(bg, UDim2.fromScale(0.035, 0.12), UDim2.fromScale(0.05, 0.16), Color3.fromRGB(70, 230, 110), "<")
	c.lamps.right = lamp(bg, UDim2.fromScale(0.965, 0.12), UDim2.fromScale(0.05, 0.16), Color3.fromRGB(70, 230, 110), ">")
	c.lamps.beam = lamp(bg, UDim2.fromScale(0.035, 0.88), UDim2.fromScale(0.05, 0.12), Color3.fromRGB(90, 150, 255), "HI")
	c.lamps.brake = lamp(bg, UDim2.fromScale(0.965, 0.88), UDim2.fromScale(0.06, 0.12), Color3.fromRGB(255, 60, 50), "(!)")
	c.lamps.oil = lamp(bg, UDim2.fromScale(0.035, 0.5), UDim2.fromScale(0.05, 0.1), Color3.fromRGB(255, 60, 50), "OIL")
	c.odo = text(bg, "000000", { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(style == "80s" and 0.71 or 0.5, 0.97), Size = UDim2.fromScale(0.14, 0.09),
		TextColor3 = th.ink, TextTransparency = 0.15, FontFace = Font.new(MONO, Enum.FontWeight.Bold), BackgroundTransparency = 0, BackgroundColor3 = Color3.fromRGB(14, 14, 12), ZIndex = 9 })
	local shown = { rpm = 0, mph = 0 }
	function c.update(s, dt)
		local k = math.min(1, (dt or 1 / 60) * 14)
		shown.rpm += (s.rpm - shown.rpm) * k
		shown.mph += (s.mph - shown.mph) * math.min(1, (dt or 1 / 60) * 8)
		c.dials.tach(shown.rpm / 1000, tostring(math.floor(shown.mph + 0.5)))
		if c.dials.speed then c.dials.speed(shown.mph) end
		if c.dials.fuel then c.dials.fuel(s.fuel or 1) end
		if c.dials.temp then c.dials.temp(s.temp or 0.5) end
		if c.gear then c.gear.Text = s.gear == -1 and "R" or s.gear == 0 and "N" or tostring(s.gear) end
		local blink = (os.clock() * 1.5) % 1 < 0.5
		c.lamps.left((s.signal == "left" or s.signal == "hazard") and blink)
		c.lamps.right((s.signal == "right" or s.signal == "hazard") and blink)
		c.lamps.beam(s.beam == true)
		c.lamps.brake(s.handbrake == true)
		c.lamps.oil(not s.engine)
		c.odo.Text = string.format("%06d", math.floor(s.odo or 0) % 1000000)
	end
	return c
end

return K
