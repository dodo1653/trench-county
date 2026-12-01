-- RBXBuilder: edit-time construction toolkit for the RBXfun city.
-- Used from Studio (command bar / MCP) to build the world; not required at runtime.
-- Conventions: ground (road top) is Y=0, sidewalks/lots top at Y=LOT (0.68).
-- Building-local frames: origin = footprint centre at lot level, front faces -Z.

local B = {}

B.LOT = 0.68

local M = Enum.Material
B.M = M

-- Palette (tuned to read well under the Future lighting + ColorCorrection stack)
B.C = {
	limestone   = Color3.fromRGB(214, 203, 182),
	limestoneDk = Color3.fromRGB(176, 164, 142),
	stucco      = Color3.fromRGB(232, 228, 219),
	stuccoWarm  = Color3.fromRGB(226, 214, 196),
	charcoal    = Color3.fromRGB(38, 40, 44),
	graphite    = Color3.fromRGB(58, 61, 66),
	steel       = Color3.fromRGB(122, 126, 132),
	blackMetal  = Color3.fromRGB(22, 23, 26),
	brass       = Color3.fromRGB(196, 158, 92),
	gold        = Color3.fromRGB(226, 183, 88),
	glassDark   = Color3.fromRGB(28, 44, 56),
	glassBlue   = Color3.fromRGB(96, 136, 160),
	glassClear  = Color3.fromRGB(190, 214, 224),
	walnut      = Color3.fromRGB(92, 60, 38),
	oak         = Color3.fromRGB(168, 124, 82),
	marbleWhite = Color3.fromRGB(236, 234, 230),
	marbleBlack = Color3.fromRGB(30, 30, 34),
	brickRed    = Color3.fromRGB(138, 72, 56),
	brickDark   = Color3.fromRGB(78, 52, 46),
	green       = Color3.fromRGB(25, 166, 75),
	greenDk     = Color3.fromRGB(13, 122, 52),
	teal        = Color3.fromRGB(78, 216, 190),
	white       = Color3.fromRGB(245, 245, 242),
	leather     = Color3.fromRGB(46, 34, 28),
	fabric      = Color3.fromRGB(52, 54, 60),
	planter     = Color3.fromRGB(70, 72, 76),
	soil        = Color3.fromRGB(58, 44, 34),
	leaf        = Color3.fromRGB(64, 104, 58),
}

-- ---------------------------------------------------------------- primitives
local function apply(p, props)
	if props then
		for k, v in pairs(props) do
			if k ~= "tag" and k ~= "tags" and k ~= "attrs" then p[k] = v end
		end
		if props.attrs then for k, v in pairs(props.attrs) do p:SetAttribute(k, v) end end
	end
end

function B.part(parent, name, size, cf, color, material, props)
	local p = Instance.new("Part")
	p.Name = name or "Part"
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Color = color or B.C.stucco
	p.Material = material or M.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	apply(p, props)
	p.Parent = parent
	return p
end

function B.wedge(parent, name, size, cf, color, material, props)
	local p = Instance.new("WedgePart")
	p.Name = name or "Wedge"
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Color = color or B.C.stucco
	p.Material = material or M.SmoothPlastic
	apply(p, props)
	p.Parent = parent
	return p
end

-- Vertical cylinder centred at cf (height along Y)
function B.cyl(parent, name, diameter, height, cf, color, material, props)
	local p = B.part(parent, name or "Cylinder", Vector3.new(height, diameter, diameter), cf * CFrame.Angles(0, 0, math.rad(90)), color, material, props)
	p.Shape = Enum.PartType.Cylinder
	return p
end

-- Horizontal cylinder along local X
function B.cylX(parent, name, diameter, length, cf, color, material, props)
	local p = B.part(parent, name or "Cylinder", Vector3.new(length, diameter, diameter), cf, color, material, props)
	p.Shape = Enum.PartType.Cylinder
	return p
end

function B.ball(parent, name, d, cf, color, material, props)
	local p = B.part(parent, name or "Ball", Vector3.new(d, d, d), cf, color, material, props)
	p.Shape = Enum.PartType.Ball
	return p
end

function B.model(parent, name)
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = parent
	return m
end

function B.folder(parent, name)
	local f = parent:FindFirstChild(name)
	if f then return f end
	f = Instance.new("Folder")
	f.Name = name
	f.Parent = parent
	return f
end

-- Detail parts: no shadows, no collision, no queries (cheap trims/ornament)
B.DETAIL = { CastShadow = false, CanCollide = false, CanQuery = false, CanTouch = false }
B.NOCOLLIDE = { CanCollide = false, CanTouch = false }

function B.merge(a, b)
	local t = {}
	if a then for k, v in pairs(a) do t[k] = v end end
	if b then for k, v in pairs(b) do t[k] = v end end
	return t
end

-- ---------------------------------------------------------------- glass
function B.glass(parent, name, size, cf, tint, transparency, props)
	local p = B.part(parent, name or "Glass", size, cf, tint or B.C.glassBlue, M.Glass, B.merge({
		Transparency = transparency or 0.55,
		Reflectance = 0.2,
		CastShadow = false,
	}, props))
	return p
end

-- ---------------------------------------------------------------- walls
-- Builds a wall centred on `cf` (cf = bottom-centre of the wall, wall runs along
-- local X, thickness along local Z). openings = { {x=, y=, w=, h=}, ... } where
-- x is the opening centre offset along the wall and y its bottom height.
function B.wall(parent, name, cf, length, height, thick, openings, color, material, props)
	openings = openings or {}
	local xs = { -length / 2, length / 2 }
	for _, o in ipairs(openings) do
		table.insert(xs, math.clamp(o.x - o.w / 2, -length / 2, length / 2))
		table.insert(xs, math.clamp(o.x + o.w / 2, -length / 2, length / 2))
	end
	table.sort(xs)
	local parts = {}
	local function emit(x0, x1, y0, y1)
		if x1 - x0 < 0.01 or y1 - y0 < 0.01 then return end
		local p = B.part(parent, name or "Wall", Vector3.new(x1 - x0, y1 - y0, thick),
			cf * CFrame.new((x0 + x1) / 2, (y0 + y1) / 2, 0), color, material, props)
		table.insert(parts, p)
	end
	for i = 1, #xs - 1 do
		local x0, x1 = xs[i], xs[i + 1]
		if x1 - x0 > 0.01 then
			local mid = (x0 + x1) / 2
			local spans = {}
			for _, o in ipairs(openings) do
				if mid > o.x - o.w / 2 and mid < o.x + o.w / 2 then
					table.insert(spans, { o.y, math.min(o.y + o.h, height) })
				end
			end
			table.sort(spans, function(a, b) return a[1] < b[1] end)
			local y = 0
			for _, s in ipairs(spans) do
				emit(x0, x1, y, s[1])
				y = math.max(y, s[2])
			end
			emit(x0, x1, y, height)
		end
	end
	return parts
end

-- A framed window that sits inside a wall opening. cf = centre of the opening
-- (in the wall plane), w/h = opening size, depth = wall thickness.
-- opts: cols, rows, frame (thickness), frameColor, tint, transparency, sill, inset
function B.window(parent, cf, w, h, depth, opts)
	opts = opts or {}
	local ft = opts.frame or 0.35
	local fc = opts.frameColor or B.C.blackMetal
	local fm = opts.frameMaterial or M.Metal
	local inset = opts.inset or 0
	local gcf = cf * CFrame.new(0, 0, inset)
	B.glass(parent, "WindowGlass", Vector3.new(w, h, 0.2), gcf, opts.tint, opts.transparency, opts.glassProps)
	local fd = math.min(depth, opts.frameDepth or 0.6)
	-- outer frame
	B.part(parent, "Frame", Vector3.new(w, ft, fd), gcf * CFrame.new(0, h / 2 - ft / 2, 0), fc, fm, B.DETAIL)
	B.part(parent, "Frame", Vector3.new(w, ft, fd), gcf * CFrame.new(0, -h / 2 + ft / 2, 0), fc, fm, B.DETAIL)
	B.part(parent, "Frame", Vector3.new(ft, h, fd), gcf * CFrame.new(-w / 2 + ft / 2, 0, 0), fc, fm, B.DETAIL)
	B.part(parent, "Frame", Vector3.new(ft, h, fd), gcf * CFrame.new(w / 2 - ft / 2, 0, 0), fc, fm, B.DETAIL)
	local cols, rows = opts.cols or 1, opts.rows or 1
	local mt = opts.mullion or ft * 0.7
	for i = 1, cols - 1 do
		local x = -w / 2 + w * i / cols
		B.part(parent, "Mullion", Vector3.new(mt, h, fd * 0.8), gcf * CFrame.new(x, 0, 0), fc, fm, B.DETAIL)
	end
	for j = 1, rows - 1 do
		local y = -h / 2 + h * j / rows
		B.part(parent, "Transom", Vector3.new(w, mt, fd * 0.8), gcf * CFrame.new(0, y, 0), fc, fm, B.DETAIL)
	end
	if opts.sill then
		B.part(parent, "Sill", Vector3.new(w + 0.8, 0.35, depth + 0.6), cf * CFrame.new(0, -h / 2 - 0.175 + 0.04, -0.3), -- sill top sits just above the opening (not coplanar with the wall)
			opts.sillColor or B.C.limestone, opts.sillMaterial or M.Limestone, B.DETAIL)
	end
end

-- ---------------------------------------------------------------- trims
-- A horizontal band (cornice/stringcourse) around a rectangular footprint.
-- cf = footprint centre at the band's centre height. sx/sz footprint, proj = projection.
function B.band(parent, name, cf, sx, sz, height, proj, color, material, props)
	props = B.merge(B.DETAIL, props)
	B.part(parent, name, Vector3.new(sx + proj * 2, height, proj), cf * CFrame.new(0, 0, -sz / 2 - proj / 2), color, material, props)
	B.part(parent, name, Vector3.new(sx + proj * 2, height, proj), cf * CFrame.new(0, 0, sz / 2 + proj / 2), color, material, props)
	B.part(parent, name, Vector3.new(proj, height, sz), cf * CFrame.new(-sx / 2 - proj / 2, 0, 0), color, material, props)
	B.part(parent, name, Vector3.new(proj, height, sz), cf * CFrame.new(sx / 2 + proj / 2, 0, 0), color, material, props)
end

-- ---------------------------------------------------------------- lights
function B.pointLight(part, color, brightness, range, shadows)
	local l = Instance.new("PointLight")
	l.Color = color or Color3.fromRGB(255, 214, 170)
	l.Brightness = brightness or 1
	l.Range = range or 12
	l.Shadows = shadows == true
	l.Parent = part
	return l
end

function B.spotLight(part, face, color, brightness, range, angle, shadows)
	local l = Instance.new("SpotLight")
	l.Face = face or Enum.NormalId.Bottom
	l.Color = color or Color3.fromRGB(255, 214, 170)
	l.Brightness = brightness or 1
	l.Range = range or 16
	l.Angle = angle or 90
	l.Shadows = shadows == true
	l.Parent = part
	return l
end

function B.surfaceLight(part, face, color, brightness, range, angle)
	local l = Instance.new("SurfaceLight")
	l.Face = face or Enum.NormalId.Bottom
	l.Color = color or Color3.fromRGB(255, 220, 180)
	l.Brightness = brightness or 1
	l.Range = range or 14
	l.Angle = angle or 110
	l.Shadows = false
	l.Parent = part
	return l
end

-- Recessed ceiling downlight: a thin neon disc + spot light below the ceiling plane.
function B.downlight(parent, cf, color, brightness, range)
	local d = B.cyl(parent, "Downlight", 1.2, 0.1, cf, Color3.fromRGB(255, 236, 210), M.Neon, B.DETAIL)
	local holder = B.part(parent, "DownlightEmitter", Vector3.new(0.2, 0.2, 0.2), cf * CFrame.new(0, -0.15, 0), Color3.new(1, 1, 1), M.SmoothPlastic, B.merge(B.DETAIL, { Transparency = 1 }))
	B.spotLight(holder, Enum.NormalId.Bottom, color or Color3.fromRGB(255, 220, 180), brightness or 1.2, range or 16, 100, false)
	return d
end

-- ---------------------------------------------------------------- signage
-- SurfaceGui text on a part face. opts: font (Enum.Font or Font), color, scaled, size,
-- stroke, glow (lightinfluence 0 + brightness), align, bg
function B.text(part, face, text, opts)
	opts = opts or {}
	local g = Instance.new("SurfaceGui")
	g.Face = face or Enum.NormalId.Front
	g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	g.PixelsPerStud = opts.pps or 50
	g.LightInfluence = opts.glow and 0 or (opts.lightInfluence or 1)
	if opts.glow then g.Brightness = opts.brightness or 2 end
	g.AlwaysOnTop = false
	g.Parent = part
	local t = Instance.new("TextLabel")
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundTransparency = opts.bg and 0 or 1
	if opts.bg then t.BackgroundColor3 = opts.bg end
	t.Text = text
	t.RichText = opts.rich == true
	if typeof(opts.font) == "Font" then t.FontFace = opts.font else t.Font = opts.font or Enum.Font.GothamBold end
	t.TextColor3 = opts.color or Color3.new(1, 1, 1)
	t.TextXAlignment = opts.xAlign or Enum.TextXAlignment.Center
	t.TextYAlignment = opts.yAlign or Enum.TextYAlignment.Center
	t.TextWrapped = opts.wrap == true
	-- TextScaled last: toggling TextWrapped afterwards would reset it
	if opts.textSize then
		t.TextScaled = false; t.TextSize = opts.textSize
	else
		t.TextScaled = opts.scaled ~= false
	end
	if opts.stroke then
		t.TextStrokeTransparency = opts.strokeTransparency or 0.6
		t.TextStrokeColor3 = opts.stroke
	end
	if opts.padding then
		local pad = Instance.new("UIPadding")
		pad.PaddingLeft = UDim.new(opts.padding, 0); pad.PaddingRight = UDim.new(opts.padding, 0)
		pad.PaddingTop = UDim.new(opts.padding, 0); pad.PaddingBottom = UDim.new(opts.padding, 0)
		pad.Parent = t
	end
	t.Parent = g
	return t, g
end

-- (no external assets: everything in the world is built from parts by these helpers)

-- ---------------------------------------------------------------- utils
function B.tag(inst, tagName)
	game:GetService("CollectionService"):AddTag(inst, tagName)
	return inst
end

function B.yaw(deg) return CFrame.Angles(0, math.rad(deg), 0) end

function B.prompt(parent, action, object, dist, hold)
	local p = Instance.new("ProximityPrompt")
	p.ActionText = action or "Interact"
	p.ObjectText = object or ""
	p.MaxActivationDistance = dist or 10
	p.HoldDuration = hold or 0
	p.RequiresLineOfSight = false
	p.KeyboardKeyCode = Enum.KeyCode.E
	p.Parent = parent
	return p
end

return B
