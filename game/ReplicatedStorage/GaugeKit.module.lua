-- GaugeKit: period analogue instruments drawn with plain GUI objects (works in ScreenGuis and SurfaceGuis).
-- K.dial(parent, opts) -> { set = function(value), root = Frame }
--   opts: name, size (UDim2), position, anchor, min, max, major, minor, labelEvery, format(v), red (value where the red
--         band starts), start (deg, 0 = 12 o'clock, clockwise), sweep (deg), title, subtitle, face, small (bool)
local K = {}

local INK = Color3.fromRGB(26, 22, 18)
local RED = Color3.fromRGB(168, 30, 24)
local SERIF = Enum.Font.Garamond

local function corner(f) local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0.5, 0); c.Parent = f end
local function circle(parent, name, scale, color, z, y)
	local f = Instance.new("Frame"); f.Name = name; f.AnchorPoint = Vector2.new(0.5, 0.5); f.Position = UDim2.fromScale(0.5, y or 0.5)
	f.Size = UDim2.fromScale(scale, scale); f.BackgroundColor3 = color; f.BorderSizePixel = 0; f.ZIndex = z; f.Parent = parent
	corner(f)
	return f
end
local function grad(parent, colors, rotation, transparency)
	local g = Instance.new("UIGradient")
	if colors then g.Color = colors end
	if transparency then g.Transparency = transparency end
	g.Rotation = rotation or 0
	g.Parent = parent
	return g
end
K.circle, K.grad = circle, grad

-- brushed chrome ring
function K.chrome(f, rot)
	return grad(f, ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(236, 236, 238)), ColorSequenceKeypoint.new(0.42, Color3.fromRGB(126, 128, 132)),
		ColorSequenceKeypoint.new(0.58, Color3.fromRGB(92, 94, 98)), ColorSequenceKeypoint.new(1, Color3.fromRGB(214, 214, 218)) }), rot or 45)
end

function K.dial(parent, o)
	local root = Instance.new("Frame"); root.Name = o.name or "Dial"; root.BackgroundTransparency = 1
	root.Size = o.size; root.Position = o.position or UDim2.new(); root.AnchorPoint = o.anchor or Vector2.zero; root.ZIndex = 1; root.Parent = parent
	Instance.new("UIAspectRatioConstraint").Parent = root
	local shadow = circle(root, "Shadow", 1.03, Color3.new(), 1, 0.515); shadow.BackgroundTransparency = 0.5
	local bezel = circle(root, "Bezel", 1, Color3.new(1, 1, 1), 2); K.chrome(bezel)
	circle(root, "Ring", 0.925, Color3.fromRGB(16, 15, 14), 3)
	local face = circle(root, "Face", 0.885, o.face or Color3.fromRGB(228, 218, 192), 4)
	grad(face, ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(190, 178, 150)), 90)
	local start, sweep = o.start or -135, o.sweep or 270
	local span = o.max - o.min
	local function angleOf(v) return start + (math.clamp(v, o.min, o.max) - o.min) / span * sweep end
	-- ticks
	local steps = math.floor(span / o.minor + 0.5)
	for i = 0, steps do
		local v = o.min + i * o.minor
		local isMajor = math.abs(((v - o.min) / o.major) - math.floor((v - o.min) / o.major + 0.5)) < 1e-3
		local holder = Instance.new("Frame"); holder.BackgroundTransparency = 1; holder.Size = UDim2.fromScale(1, 1); holder.Rotation = angleOf(v); holder.ZIndex = 5; holder.Parent = face
		local t = Instance.new("Frame"); t.BorderSizePixel = 0; t.AnchorPoint = Vector2.new(0.5, 0); t.Position = UDim2.fromScale(0.5, 0.03)
		t.Size = isMajor and UDim2.fromScale(o.small and 0.03 or 0.016, 0.085) or UDim2.fromScale(o.small and 0.016 or 0.008, 0.05)
		t.BackgroundColor3 = (o.red and v >= o.red) and RED or INK
		t.ZIndex = 6; t.Parent = holder
		if isMajor and o.labelEvery and math.abs(((v - o.min) / o.labelEvery) - math.floor((v - o.min) / o.labelEvery + 0.5)) < 1e-3 then
			local a = math.rad(angleOf(v))
			local rr = o.small and 0.27 or 0.31
			local l = Instance.new("TextLabel"); l.BackgroundTransparency = 1; l.AnchorPoint = Vector2.new(0.5, 0.5)
			l.Position = UDim2.fromScale(0.5 + math.sin(a) * rr, 0.5 - math.cos(a) * rr)
			l.Size = UDim2.fromScale(o.small and 0.22 or 0.17, o.small and 0.14 or 0.105)
			l.Text = o.format and o.format(v) or tostring(v); l.Font = SERIF; l.TextScaled = true
			l.TextColor3 = (o.red and v >= o.red) and RED or INK; l.ZIndex = 6; l.Parent = face
		end
	end
	-- red band along the rim from the redline
	if o.red then
		local steps2 = 24
		for i = 0, steps2 do
			local v = o.red + (o.max - o.red) * i / steps2
			local holder = Instance.new("Frame"); holder.BackgroundTransparency = 1; holder.Size = UDim2.fromScale(1, 1); holder.Rotation = angleOf(v); holder.ZIndex = 5; holder.Parent = face
			local t = Instance.new("Frame"); t.BorderSizePixel = 0; t.AnchorPoint = Vector2.new(0.5, 0); t.Position = UDim2.fromScale(0.5, 0.012)
			t.Size = UDim2.fromScale(0.03, 0.022); t.BackgroundColor3 = RED; t.ZIndex = 6; t.Parent = holder
		end
	end
	local function caption(text, y, h, italic)
		if not text then return end
		local l = Instance.new("TextLabel"); l.BackgroundTransparency = 1; l.AnchorPoint = Vector2.new(0.5, 0.5); l.Position = UDim2.fromScale(0.5, y)
		l.Size = UDim2.fromScale(0.5, h); l.Text = text; l.TextScaled = true; l.TextColor3 = INK; l.ZIndex = 6; l.Parent = face
		l.FontFace = Font.new(Font.fromEnum(SERIF).Family, Enum.FontWeight.Regular, italic and Enum.FontStyle.Italic or Enum.FontStyle.Normal)
		return l
	end
	caption(o.title, o.small and 0.7 or 0.66, o.small and 0.11 or 0.075)
	caption(o.subtitle, 0.76, 0.055, true)
	-- needle with a counterweight tail, centre boss, glass glare
	local nh = Instance.new("Frame"); nh.Name = "NeedleHolder"; nh.BackgroundTransparency = 1; nh.Size = UDim2.fromScale(1, 1); nh.ZIndex = 8; nh.Parent = face
	local needle = Instance.new("Frame"); needle.Name = "Needle"; needle.BorderSizePixel = 0; needle.AnchorPoint = Vector2.new(0.5, 0.86)
	needle.Position = UDim2.fromScale(0.5, 0.5); needle.Size = UDim2.fromScale(o.small and 0.035 or 0.02, 0.5); needle.BackgroundColor3 = Color3.fromRGB(196, 54, 30)
	needle.ZIndex = 8; needle.Parent = nh
	grad(needle, ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(150, 150, 150)), 0)
	local nshadow = needle:Clone(); nshadow.Name = "NeedleShadow"; nshadow.BackgroundColor3 = Color3.new(); nshadow.BackgroundTransparency = 0.7
	nshadow.Position = UDim2.fromScale(0.508, 0.512); nshadow.ZIndex = 7; nshadow.Parent = nh
	local boss = circle(face, "Boss", o.small and 0.16 or 0.11, Color3.new(1, 1, 1), 9); K.chrome(boss, 135)
	circle(boss, "BossCap", 0.6, Color3.fromRGB(20, 20, 20), 10)
	local glass = circle(face, "Glass", 1, Color3.new(1, 1, 1), 11)
	grad(glass, nil, 125, NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.72), NumberSequenceKeypoint.new(0.38, 0.92), NumberSequenceKeypoint.new(0.5, 1), NumberSequenceKeypoint.new(1, 1) }))
	local self = { root = root, face = face }
	function self.set(v)
		local a = angleOf(v)
		nh.Rotation = a
	end
	self.set(o.min)
	return self
end

-- a small round warning lamp: K.lamp(parent, name, color, position, size)
function K.lamp(parent, name, color, position, size, label)
	local f = Instance.new("Frame"); f.Name = name; f.BackgroundTransparency = 1; f.Size = size; f.Position = position; f.AnchorPoint = Vector2.new(0.5, 0.5); f.Parent = parent
	Instance.new("UIAspectRatioConstraint").Parent = f
	local rim = circle(f, "Rim", 1, Color3.new(1, 1, 1), 2); K.chrome(rim)
	local lens = circle(f, "Lens", 0.74, color, 3)
	grad(lens, ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(110, 110, 110)), 120)
	if label then
		local l = Instance.new("TextLabel"); l.BackgroundTransparency = 1; l.AnchorPoint = Vector2.new(0.5, 0); l.Position = UDim2.fromScale(0.5, 1.08)
		l.Size = UDim2.fromScale(2.4, 0.55); l.Text = label; l.TextScaled = true; l.Font = SERIF; l.TextColor3 = Color3.fromRGB(196, 186, 160); l.ZIndex = 3; l.Parent = f
	end
	local on = color
	local off = Color3.new(on.R * 0.22, on.G * 0.22, on.B * 0.22)
	local t = {}
	function t.set(state) lens.BackgroundColor3 = state and on or off end
	t.set(false)
	return t
end

return K
