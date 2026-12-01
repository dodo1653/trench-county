-- MapHUD (StarterPlayerScripts, 2026-10-21, user: a plain minimap above the health bar, Harrison County's shape, the
-- smoothness of the leaked GTA 6 minimap; M opens the map with landmarks; "not flashy, not AI sloppy: cinematic,
-- practical, nice").
-- The map image is ours: rbxfun-assets/ui/minimap.py draws it from the game itself (Studio samples the ground, roads
-- come from TownTerrain's centre lines, buildings from their collider footprints) at 2 px per stud, flat muted colours,
-- anti-aliased; four 960 x 560 tiles cover X -320..640, Z -280..280 (north = -Z = up).
-- Minimap: a rounded panel the width of the health panel, sitting right on top of it. North-up like Harrison's (N at the
-- top); the map glides under you, your arrow turns, the zoom pulls out as you drive faster. Place icons ride the map.
-- Map (M): north-up, wheel zooms at the cursor, drag pans (both glide), landmarks and street names, x / M / Escape close.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local CAS = game:GetService("ContextActionService")
local player = Players.LocalPlayer
local pg = player:WaitForChild("PlayerGui")

-- 2026-10-21: the whole island (north shore, West End, both seas): X -1840..640, Z -900..300 in 5 x 3 tiles of 992 x 800
-- (ui/minimap.py; the town-only first version covered X -320..640, Z -280..280 in 2 x 2)
local X0, Z0, WS, HS = -1840, -900, 2480, 1200    -- map bounds in studs
local PX = 2                                      -- image px per stud
local TNX, TNY = 5, 3
local TILES = {
	{ "rbxassetid://112972159950147", 0, 0 }, { "rbxassetid://93536506056460", 1, 0 }, { "rbxassetid://135716543556109", 2, 0 }, { "rbxassetid://89135502262405", 3, 0 }, { "rbxassetid://118142019729423", 4, 0 },
	{ "rbxassetid://128436023920634", 0, 1 }, { "rbxassetid://72266294560722", 1, 1 }, { "rbxassetid://92218373253107", 2, 1 }, { "rbxassetid://130203546610520", 3, 1 }, { "rbxassetid://103453685367259", 4, 1 },
	{ "rbxassetid://109179071971092", 0, 2 }, { "rbxassetid://131918620397697", 1, 2 }, { "rbxassetid://79870294189771", 2, 2 }, { "rbxassetid://79729062195835", 3, 2 }, { "rbxassetid://93926360398322", 4, 2 } }
-- ui/map_icons.py: 4 x 3 cells of 96 px: 0 house, 1 gun, 2 fuel, 3 coffee, 4 bank, 5 hanger, 6 car, 7 wrench, 8 spade,
-- 9 diamond, 10 tree, 11 dot
local PLACES = {   -- name, x, z, icon, house?
	{ "Trench Cafe", 6, -49, 3 }, { "RBX Savings & Trust", 74, -66, 4 }, { "Greys", -105, -40, 5 }, { "Liberty Arms", -140, 58, 1 },
	{ "VELLANO", -205, 95, 6 }, { "Filling Station", -203, -21, 2 }, { "Town Green", -8, 51, 10 },
	{ "MERIDIAN", 494, -7, 2 }, { "MONARCH", 420, 185, 8 }, { "AUREUM", 472, 179, 9 }, { "Halloran Garage", 303, 185, 7 },
	{ "Crescent Cottage", -142, -165, 0, true }, { "Brick Townhouse", 49, -391, 0, true }, { "Hillside Modern", 90, -144, 0, true },
	{ "Glass House", -72, -199, 0, true }, { "Summit Estate", -223, -111, 0, true },
	{ "North Shore Beach", -34, -552, 11 }, { "Lookout", -1612, -494, 11 }, { "West End", -1520, 110, 11 },
}
local STREETS = {
	{ "Main Street", -258, 44, -10 }, { "Hill Road", 24, -137, -42 }, { "The Crescent", -125, -121, -43 },
	{ "Northgate", 297, -36, 9 }, { "Avenue", 352, 100, 87 }, { "Market Row", 402, 133, 5 },
	{ "North Road", 13, -279, 84 }, { "Coast Road", -333, -488, 6 }, { "Coast Road", -1131, -484, -3 }, { "Ridgeway", -665, -193, 88 },
	{ "Highway", -902, 74, 6 }, { "Seafront", -1700, -60, 89 }, { "West Main", -1460, 74, -1 }, { "Broad Street", -1553, -205, 75 },
}

local function corner(p, r) local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, r); c.Parent = p; return c end
local function new(class, props, parent)
	local o = Instance.new(class)
	for k, v in pairs(props) do o[k] = v end
	o.Parent = parent
	return o
end
local ICONS = "rbxassetid://96231751540663"
local function icon(parent, i, size)
	return new("ImageLabel", { Name = "Icon", BackgroundTransparency = 1, Image = ICONS, ImageRectSize = Vector2.new(96, 96),
		ImageRectOffset = Vector2.new((i % 4) * 96, math.floor(i / 4) * 96), AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(size, size) }, parent)
end
local ARROW = "rbxassetid://135994280151747"
local OFF = Color3.fromRGB(26, 61, 82)   -- 2026-10-21: the colourful map's deep-sea edge
local PANEL = Color3.fromRGB(14, 15, 18)
local INK = Color3.fromRGB(236, 236, 232)
local DIM = Color3.fromRGB(150, 156, 158)

local function mapLayer(parent, scale)
	-- the four tiles in one frame; scale = px per stud on screen
	local f = new("Frame", { Name = "Map", BackgroundColor3 = OFF, BorderSizePixel = 0, Size = UDim2.fromOffset(WS * scale, HS * scale) }, parent)
	for _, t in ipairs(TILES) do
		new("ImageLabel", { Name = "Tile", BackgroundTransparency = 1, Image = t[1], ScaleType = Enum.ScaleType.Stretch,
			Size = UDim2.fromScale(1 / TNX, 1 / TNY), Position = UDim2.fromScale(t[2] / TNX, t[3] / TNY), ResampleMode = Enum.ResamplerMode.Default }, f)
	end
	return f
end

local function root()
	local c = player.Character
	return c and c:FindFirstChild("HumanoidRootPart")
end
local function vehicleOf()
	local c = player.Character
	local hum = c and c:FindFirstChildOfClass("Humanoid")
	local seat = hum and hum.SeatPart
	if not seat or seat.Name == "ChairSeat" then return nil end
	local m = seat:FindFirstAncestorOfClass("Model")
	while m and not m:GetAttribute("CarId") do m = m:FindFirstAncestorOfClass("Model") end
	return m, seat
end
local function lerpAngle(a, b, t)
	local d = (b - a + 180) % 360 - 180
	return a + d * t
end

------------------------------------------------------------------ minimap
local gui = new("ScreenGui", { Name = "MapHUD", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 4 }, pg)
local mini = new("Frame", { Name = "Minimap", AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 28, 1, -84),
	Size = UDim2.fromOffset(300, 190), BackgroundColor3 = PANEL, BackgroundTransparency = 0.25, BorderSizePixel = 0 }, gui)
corner(mini, 6)
-- north-up like Harrison's (N fixed at the top): flat image tiles in a clipped frame stay pin sharp; the map glides
-- under you and only your arrow turns
local clip = new("Frame", { Name = "Clip", BackgroundColor3 = OFF, BorderSizePixel = 0, Position = UDim2.fromOffset(3, 3),
	Size = UDim2.new(1, -6, 1, -6), ClipsDescendants = true }, mini)
local miniMap = mapLayer(clip, 1)
for _, pl in ipairs(PLACES) do
	local ic = icon(miniMap, pl[4], pl[5] and 14 or 17)
	ic.Position = UDim2.fromScale((pl[2] - X0) / WS, (pl[3] - Z0) / HS)
	ic.ImageTransparency = pl[5] and 0.15 or 0
end
-- a soft vignette inside the edge so the map settles into the panel instead of ending hard
for _, spec in ipairs({ { 0, 0, 1, 0.16, 90 }, { 0, 0.84, 1, 0.16, -90 }, { 0, 0, 0.12, 1, 0 }, { 0.88, 0, 0.12, 1, 180 } }) do
	local e = new("Frame", { BackgroundColor3 = PANEL, BorderSizePixel = 0, Position = UDim2.fromScale(spec[1], spec[2]), Size = UDim2.fromScale(spec[3], spec[4]) }, clip)
	new("UIGradient", { Rotation = spec[5], Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.55), NumberSequenceKeypoint.new(1, 1) }) }, e)
end
local arrow = new("ImageLabel", { Name = "You", BackgroundTransparency = 1, Image = ARROW, AnchorPoint = Vector2.new(0.5, 0.5),
	Size = UDim2.fromOffset(20, 20), ZIndex = 5 }, clip)
local north = new("TextLabel", { Name = "N", BackgroundColor3 = PANEL, BackgroundTransparency = 0.15, AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.new(0.5, 0, 0, 3), Size = UDim2.fromOffset(16, 16), Text = "N", Font = Enum.Font.SourceSansBold, TextSize = 12, TextColor3 = INK, ZIndex = 6 }, mini)
corner(north, 8)

local state = { heading = 0, zoom = 0.62, x = 0, z = 0, ready = false }
local function placeMini(dt)
	-- sit on top of the health panel, same width, whatever the screen scale
	local combat = pg:FindFirstChild("CombatHud")
	local hp
	if combat then
		for _, f in ipairs(combat:GetChildren()) do
			if f:IsA("Frame") and f.AnchorPoint == Vector2.new(0, 1) and f.AbsolutePosition.X < 200 then
				for _, t in ipairs(f:GetChildren()) do if t:IsA("TextLabel") and t.Text == "HEALTH" then hp = f end end
			end
		end
	end
	if hp then
		local w = hp.AbsoluteSize.X
		mini.Size = UDim2.fromOffset(w, math.floor(w * 0.68))   -- health panel is 220 wide now (user 2026-10-21: too wide)
		local inset = game:GetService("GuiService"):GetGuiInset()   -- AbsolutePosition starts under the top bar
		mini.Position = UDim2.fromOffset(hp.AbsolutePosition.X, hp.AbsolutePosition.Y + inset.Y - 10)
		mini.AnchorPoint = Vector2.new(0, 1)
	end
	local r = root()
	if not r then return end
	local car, seat = vehicleOf()
	-- zoom: walking ~200 studs across, pulling out to ~370 with speed
	local speed = (car and car.PrimaryPart and car.PrimaryPart.AssemblyLinearVelocity.Magnitude) or r.AssemblyLinearVelocity.Magnitude
	local across = 200 + math.clamp((speed - 10) / 110, 0, 1) * 170
	local p = r.Position
	if not state.ready then state.zoom, state.x, state.z, state.ready = across, p.X, p.Z, true end
	state.zoom += (across - state.zoom) * (1 - math.exp(-dt * 1.6))   -- zoom breathes slowly (studs across)
	local kp = 1 - math.exp(-dt * 14)                                     -- position: glides, never jitters
	state.x += (p.X - state.x) * kp; state.z += (p.Z - state.z) * kp
	local w, h = math.max(clip.AbsoluteSize.X, 1), math.max(clip.AbsoluteSize.Y, 1)
	local z = w / state.zoom                                              -- px per stud
	-- in a car the view leads a little the way you drive, on foot you stay just below centre
	local vel = (car and car.PrimaryPart and car.PrimaryPart.AssemblyLinearVelocity) or Vector3.zero
	state.lx = (state.lx or 0) + ((vel.X * 0.6) - (state.lx or 0)) * (1 - math.exp(-dt * 2))
	state.lz = (state.lz or 0) + ((vel.Z * 0.6) - (state.lz or 0)) * (1 - math.exp(-dt * 2))
	local cx, cz = state.x + state.lx, state.z + state.lz
	miniMap.Size = UDim2.fromOffset(WS * z, HS * z)
	miniMap.Position = UDim2.fromOffset(w / 2 - (cx - X0) * z, h * 0.5 - (cz - Z0) * z)
	arrow.Position = UDim2.fromOffset(w / 2 + (p.X - cx) * z, h * 0.5 + (p.Z - cz) * z)
	local face = (car and car.PrimaryPart and car.PrimaryPart.CFrame.LookVector) or r.CFrame.LookVector
	arrow.Rotation = math.deg(math.atan2(face.Z, face.X)) + 90
end

------------------------------------------------------------------ the map (M)
local big = new("ScreenGui", { Name = "TownMap", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 45, Enabled = false }, pg)
local shade = new("Frame", { BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 1, BorderSizePixel = 0, Size = UDim2.fromScale(1, 1) }, big)
local sheet = new("Frame", { Name = "Sheet", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.52), Size = UDim2.fromScale(0.86, 0.8),
	BackgroundColor3 = PANEL, BackgroundTransparency = 0.1, BorderSizePixel = 0 }, big)
corner(sheet, 8)
local view = new("Frame", { Name = "View", BackgroundColor3 = OFF, BorderSizePixel = 0, Position = UDim2.fromOffset(6, 40), Size = UDim2.new(1, -12, 1, -46), ClipsDescendants = true }, sheet)
corner(view, 5)
local bigMap = mapLayer(view, 1)
local marks = new("Frame", { Name = "Marks", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1) }, bigMap)
local title = new("TextLabel", { BackgroundTransparency = 1, Position = UDim2.fromOffset(18, 8), Size = UDim2.fromOffset(300, 24), Text = "TRENCH COUNTY",
	Font = Enum.Font.SourceSansSemibold, TextSize = 16, TextColor3 = INK, TextXAlignment = Enum.TextXAlignment.Left }, sheet)
new("TextLabel", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -52, 0, 8), Size = UDim2.fromOffset(320, 24),
	Text = "Scroll to zoom   ·   Drag to move", Font = Enum.Font.SourceSans, TextSize = 14, TextColor3 = DIM, TextXAlignment = Enum.TextXAlignment.Right }, sheet)
local close = new("TextButton", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -10, 0, 8), Size = UDim2.fromOffset(26, 24), Text = "x",
	Font = Enum.Font.SourceSansSemibold, TextSize = 20, TextColor3 = DIM, BackgroundTransparency = 1, AutoButtonColor = false }, sheet)
close.MouseEnter:Connect(function() close.TextColor3 = INK end)
close.MouseLeave:Connect(function() close.TextColor3 = DIM end)

-- landmarks: a small ring + the name; houses dimmer; streets as quiet letter-spaced captions along the road
local labels = {}
for _, pl in ipairs(PLACES) do
	local holder = new("Frame", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0), Size = UDim2.fromOffset(200, 44) }, marks)
	local ic = icon(holder, pl[4], pl[5] and 20 or 24)
	ic.Position = UDim2.new(0.5, 0, 0, 0)
	new("TextLabel", { BackgroundTransparency = 1, Position = UDim2.fromOffset(0, pl[5] and 12 or 14), Size = UDim2.new(1, 0, 0, 16), Text = pl[1],
		Font = pl[5] and Enum.Font.SourceSans or Enum.Font.SourceSansSemibold, TextSize = pl[5] and 13 or 15,
		TextColor3 = pl[5] and DIM or INK, TextStrokeColor3 = PANEL, TextStrokeTransparency = 0.35 }, holder)
	table.insert(labels, { holder, pl[2], pl[3] })
end
for _, st in ipairs(STREETS) do
	local l = new("TextLabel", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(220, 16),
		Text = st[1]:upper():gsub(".", "%0 "):sub(1, -2), Font = Enum.Font.SourceSans, TextSize = 11, Rotation = st[4],
		TextColor3 = Color3.fromRGB(196, 200, 202), TextTransparency = 0.15, TextStrokeColor3 = Color3.fromRGB(60, 64, 68), TextStrokeTransparency = 0.5 }, marks)
	table.insert(labels, { l, st[2], st[3] })
end
local me = new("ImageLabel", { BackgroundTransparency = 1, Image = ARROW, AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(24, 24), ZIndex = 5 }, bigMap)

local bigState = { zoom = 1, want = 1, cx = 160, cz = 0, wcx = 160, wcz = 0, open = false, drag = nil }
local function fitZoom()   -- the smallest zoom that still fills the window (no empty strips)
	return math.max(view.AbsoluteSize.X / WS, view.AbsoluteSize.Y / HS)
end
local clampCentre
local function placeBig(dt)
	if bigState.init then
		-- first frame after opening: the window has its real size now
		if view.AbsoluteSize.X < 10 then return end
		bigState.init = false
		local fz = fitZoom()
		local r = root()
		bigState.want = fz * 1.35
		bigState.zoom = fz * 1.15
		bigState.wcx, bigState.wcz = r and r.Position.X or 160, r and r.Position.Z or 0
		clampCentre()
		bigState.cx, bigState.cz = bigState.wcx, bigState.wcz
	end
	local k = 1 - math.exp(-dt * 10)
	bigState.zoom += (bigState.want - bigState.zoom) * k
	bigState.cx += (bigState.wcx - bigState.cx) * k
	bigState.cz += (bigState.wcz - bigState.cz) * k
	local z = bigState.zoom
	local vw, vh = view.AbsoluteSize.X, view.AbsoluteSize.Y
	bigMap.Size = UDim2.fromOffset(WS * z, HS * z)
	bigMap.Position = UDim2.fromOffset(vw / 2 - (bigState.cx - X0) * z, vh / 2 - (bigState.cz - Z0) * z)
	for _, l in ipairs(labels) do l[1].Position = UDim2.fromOffset((l[2] - X0) * z, (l[3] - Z0) * z) end
	local r = root()
	if r then
		me.Position = UDim2.fromOffset((r.Position.X - X0) * z, (r.Position.Z - Z0) * z)
		local car = vehicleOf()
		local face = (car and car.PrimaryPart and car.PrimaryPart.CFrame.LookVector) or r.CFrame.LookVector
		me.Rotation = math.deg(math.atan2(face.Z, face.X)) + 90
	end
end
clampCentre = function()
	local z = bigState.want
	local hw, hh = view.AbsoluteSize.X / 2 / z, view.AbsoluteSize.Y / 2 / z
	local function c(v, lo, hi) if lo > hi then return (lo + hi) / 2 end return math.clamp(v, lo, hi) end
	bigState.wcx = c(bigState.wcx, X0 + hw, X0 + WS - hw)
	bigState.wcz = c(bigState.wcz, Z0 + hh, Z0 + HS - hh)
end
local onWheel   -- defined below with the other input handlers
local function setOpen(on)
	if bigState.open == on then return end
	bigState.open = on
	if on then
		big.Enabled = true
		bigState.init = true
		CAS:BindActionAtPriority("TownMapWheel", onWheel, false, Enum.ContextActionPriority.High.Value + 100, Enum.UserInputType.MouseWheel)
		shade.BackgroundTransparency = 1
		sheet.Position = UDim2.fromScale(0.5, 0.54)
		TweenService:Create(shade, TweenInfo.new(0.35, Enum.EasingStyle.Quad), { BackgroundTransparency = 0.45 }):Play()
		TweenService:Create(sheet, TweenInfo.new(0.45, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { Position = UDim2.fromScale(0.5, 0.52) }):Play()
	else
		CAS:UnbindAction("TownMapWheel")
		TweenService:Create(shade, TweenInfo.new(0.2, Enum.EasingStyle.Quad), { BackgroundTransparency = 1 }):Play()
		task.delay(0.12, function() if not bigState.open then big.Enabled = false end end)
	end
end
_G.TCMapOpen = function(on) setOpen(on == nil and not bigState.open or on) end
close.Activated:Connect(function() setOpen(false) end)

view.InputBegan:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		bigState.drag = { start = Vector2.new(input.Position.X, input.Position.Y), cx = bigState.wcx, cz = bigState.wcz }
	end
end)
UIS.InputChanged:Connect(function(input)
	if not bigState.open then return end
	if bigState.drag and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
		local d = Vector2.new(input.Position.X, input.Position.Y) - bigState.drag.start
		bigState.wcx = bigState.drag.cx - d.X / bigState.want
		bigState.wcz = bigState.drag.cz - d.Y / bigState.want
		clampCentre()
	end
end)
-- the wheel belongs to the map while it is open: bound above the camera's own scroll action and sunk, so the
-- camera never zooms behind it
onWheel = function(_, state, input)
	if state ~= Enum.UserInputState.Change then return Enum.ContextActionResult.Sink end
	do
		local m = UIS:GetMouseLocation()
		local vp, vs = view.AbsolutePosition, view.AbsoluteSize
		local fz = fitZoom()
		local old = bigState.want
		local new_ = math.clamp(old * (input.Position.Z > 0 and 1.25 or 0.8), fz, fz * 5)
		-- zoom about the point under the cursor
		local inset = game:GetService("GuiService"):GetGuiInset()
		local mx, my = m.X - vp.X - vs.X / 2, m.Y - inset.Y - vp.Y - vs.Y / 2
		local wx, wz = bigState.wcx + mx / old, bigState.wcz + my / old
		bigState.want = new_
		bigState.wcx, bigState.wcz = wx - mx / new_, wz - my / new_
		clampCentre()
	end
	return Enum.ContextActionResult.Sink
end
UIS.InputEnded:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then bigState.drag = nil end
end)
UIS.InputBegan:Connect(function(input, gp)
	if gp or UIS:GetFocusedTextBox() then return end
	if input.KeyCode == Enum.KeyCode.M then
		setOpen(not bigState.open)
	elseif input.KeyCode == Enum.KeyCode.Escape and bigState.open then
		setOpen(false)
	end
end)

------------------------------------------------------------------ frame loop
local function hidden()
	local w = pg:FindFirstChild("Welcome")
	if w and w.Enabled then return true end
	local term = pg:FindFirstChild("PulseTerminal")
	if term and term.Enabled then return true end
	local hud = pg:FindFirstChild("BloxHud")
	if hud and not hud.Enabled then return true end
	local combat = pg:FindFirstChild("CombatHud")
	if combat and not combat.Enabled then return true end
	return false
end
RunService.RenderStepped:Connect(function(dt)
	local hide = hidden()
	mini.Visible = not hide
	if hide and bigState.open then setOpen(false) end
	if mini.Visible then placeMini(dt) end
	if big.Enabled then placeBig(dt) end
end)
