-- DriveClient: drives CarSim cars (see ReplicatedStorage.CarSim, ServerScriptService.VehicleService).
--   * the driver's client runs the physics (network owner) and reports rpm/steer/gear to the server
--   * period gauge cluster (walnut + brass), dashboard gauges in the car for the cockpit view
--   * chase camera and a cockpit camera with G-force head motion, vibration, free look and look-to-apex
--   * every car in view: wheels spin/steer/travel, steering wheel turns, lights, the driver's hands on the wheel
-- Keys: I ignition, W/S throttle/brake, A/D steer, E/Q gear up/down, LeftShift clutch, Space handbrake,
--       L lamps, H horn, V view, C look back, K clutch assist, J ABS, R right the car, F get out
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local CAS = game:GetService("ContextActionService")
local CS = game:GetService("CollectionService")
local PPS = game:GetService("ProximityPromptService")
local GameEvents = RS:WaitForChild("GameEvents")
local Sim = require(RS:WaitForChild("CarSim"))
local K = require(RS:WaitForChild("GaugeKit"))
local Catalog = require(RS:WaitForChild("VehicleCatalog"))
local CarState = GameEvents:WaitForChild("CarState")
local CarAction = GameEvents:WaitForChild("CarAction")
local Bank = require(RS:WaitForChild("SoundBank"))   -- our synthesized sound sheets

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera
local STUD = Sim.STUD
local MPH = 2.23694

local lampSetup, lampNight, lampClearRef   -- car lamp effects (defined further down, used by the per-car visual update)
local settings = { clutchAssist = true, abs = true, tc = true, view = "chase", fov = 62, parkBrake = false, cruise = nil, signal = nil }

------------------------------------------------------------------ helpers
local specCache = {}
local function itemFor(model)
	local id = model:GetAttribute("CarId") or ""
	return Catalog.Get(id) or (Catalog.Dev and Catalog.Dev[id])
end
local function specFor(model)
	local id = model:GetAttribute("CarId") or ""
	if not specCache[id] then
		local item = itemFor(model)
		specCache[id] = Sim.spec(item and item.phys or nil)
	end
	return specCache[id]
end
local function lerpAngle(a, b, t) return a + ((b - a + math.pi) % (2 * math.pi) - math.pi) * t end
local function approach(v, target, up, down, dt)
	if target > v then return math.min(target, v + up * dt) else return math.max(target, v - down * dt) end
end
local function maxSteer(spec, wheelbase, v)
	local lock = math.rad(spec.steer.lock)
	local a = math.max(lock * math.clamp(1 - v / 42, 0, 1), math.atan(wheelbase * 9.81 / math.max(v, 1) ^ 2) + spec.tyre.slipAngle * 0.9)
	return math.min(a, lock)
end

------------------------------------------------------------------ HUD: walnut cluster with brass trim
local gui = Instance.new("ScreenGui")
gui.Name = "DriveHUD"; gui.ResetOnSpawn = false; gui.IgnoreGuiInset = true; gui.DisplayOrder = 5; gui.Enabled = false
gui.Parent = player:WaitForChild("PlayerGui")

local panel = Instance.new("Frame"); panel.Name = "Cluster"; panel.AnchorPoint = Vector2.new(1, 1); panel.Position = UDim2.new(1, -22, 1, -22)
panel.Size = UDim2.fromOffset(520, 214); panel.BackgroundColor3 = Color3.fromRGB(70, 42, 26); panel.BorderSizePixel = 0; panel.Parent = gui
do
	local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, 18); c.Parent = panel
	local st = Instance.new("UIStroke"); st.Color = Color3.fromRGB(150, 116, 62); st.Thickness = 2; st.Parent = panel
	-- figured walnut: irregular bands of light and dark grain
	local kp, x = {}, 0
	local rng = Random.new(7)
	while x < 1 do
		table.insert(kp, ColorSequenceKeypoint.new(x, Color3.fromRGB(rng:NextInteger(150, 255), rng:NextInteger(140, 230), rng:NextInteger(130, 210))))
		x += rng:NextNumber(0.04, 0.11)
	end
	table.insert(kp, ColorSequenceKeypoint.new(1, Color3.fromRGB(200, 180, 160)))
	if #kp > 20 then for i = #kp - 1, 20, -1 do table.remove(kp, i) end end
	K.grad(panel, ColorSequence.new(kp), 4)
	local sheen = Instance.new("Frame"); sheen.Size = UDim2.fromScale(1, 1); sheen.BackgroundColor3 = Color3.new(1, 1, 1); sheen.BorderSizePixel = 0; sheen.ZIndex = 0; sheen.Parent = panel
	local c2 = Instance.new("UICorner"); c2.CornerRadius = UDim.new(0, 18); c2.Parent = sheen
	K.grad(sheen, nil, 90, NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.86), NumberSequenceKeypoint.new(0.35, 1), NumberSequenceKeypoint.new(1, 0.7) })).Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.new(0, 0, 0))
	local shadow = Instance.new("Frame"); shadow.AnchorPoint = Vector2.new(0.5, 0.5); shadow.Position = UDim2.new(0.5, 0, 0.5, 6); shadow.Size = UDim2.new(1, 14, 1, 14)
	shadow.BackgroundColor3 = Color3.new(); shadow.BackgroundTransparency = 0.6; shadow.BorderSizePixel = 0; shadow.ZIndex = -1; shadow.Parent = panel
	local c3 = Instance.new("UICorner"); c3.CornerRadius = UDim.new(0, 22); c3.Parent = shadow
end
local tach = K.dial(panel, { name = "Tach", size = UDim2.fromOffset(190, 190), position = UDim2.fromOffset(12, 12), min = 0, max = 9, major = 1, minor = 0.25,
	labelEvery = 1, red = 7.5, title = "RPM", subtitle = "x 1000" })
local speedo = K.dial(panel, { name = "Speedo", size = UDim2.fromOffset(190, 190), position = UDim2.fromOffset(318, 12), min = 0, max = 180, major = 20, minor = 5,
	labelEvery = 20, title = "MPH" })
local fuel = K.dial(panel, { name = "Fuel", size = UDim2.fromOffset(84, 84), position = UDim2.fromOffset(218, 10), min = 0, max = 1, major = 0.5, minor = 0.125,
	start = -60, sweep = 120, labelEvery = 0.5, format = function(v) return v == 0 and "E" or v == 1 and "F" or "½" end, title = "FUEL", small = true })
-- odometer drum inside the speedometer
local odo = Instance.new("TextLabel"); odo.Name = "Odo"; odo.AnchorPoint = Vector2.new(0.5, 0.5); odo.Position = UDim2.fromScale(0.5, 0.8); odo.Size = UDim2.fromScale(0.36, 0.085)
odo.BackgroundColor3 = Color3.fromRGB(18, 16, 14); odo.BorderSizePixel = 0; odo.Font = Enum.Font.RobotoMono; odo.TextScaled = true; odo.TextColor3 = Color3.fromRGB(222, 214, 196)
odo.Text = "000.0"; odo.ZIndex = 6; odo.Parent = speedo.face
-- engraved brass gear plate
local plate = Instance.new("Frame"); plate.Name = "GearPlate"; plate.AnchorPoint = Vector2.new(0.5, 0); plate.Position = UDim2.fromOffset(260, 104); plate.Size = UDim2.fromOffset(62, 52)
plate.BackgroundColor3 = Color3.new(1, 1, 1); plate.BorderSizePixel = 0; plate.Parent = panel
do
	local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, 6); c.Parent = plate
	local st = Instance.new("UIStroke"); st.Color = Color3.fromRGB(70, 52, 26); st.Thickness = 1.5; st.Parent = plate
	K.grad(plate, ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(214, 180, 112)), ColorSequenceKeypoint.new(0.5, Color3.fromRGB(150, 116, 60)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(196, 160, 96)) }), 70)
end
local gearText = Instance.new("TextLabel"); gearText.BackgroundTransparency = 1; gearText.Size = UDim2.fromScale(1, 1); gearText.Font = Enum.Font.Antique
gearText.TextScaled = true; gearText.TextColor3 = Color3.fromRGB(34, 24, 12); gearText.Text = "N"; gearText.Parent = plate
local gpad = Instance.new("UIPadding"); gpad.PaddingTop = UDim.new(0, 5); gpad.PaddingBottom = UDim.new(0, 5); gpad.Parent = gearText
local lamps = {
	oil = K.lamp(panel, "OilLamp", Color3.fromRGB(230, 50, 40), UDim2.fromOffset(222, 176), UDim2.fromOffset(16, 16), "OIL"),
	brake = K.lamp(panel, "BrakeLamp", Color3.fromRGB(230, 50, 40), UDim2.fromOffset(248, 176), UDim2.fromOffset(16, 16), "BRAKE"),
	lights = K.lamp(panel, "BeamLamp", Color3.fromRGB(70, 210, 110), UDim2.fromOffset(274, 176), UDim2.fromOffset(16, 16), "LAMPS"),
	clutch = K.lamp(panel, "ClutchLamp", Color3.fromRGB(240, 170, 50), UDim2.fromOffset(300, 176), UDim2.fromOffset(16, 16), "AUTO"),
}
-- messages and the key card, in the same period type
local function serif(text, size, italic)
	local l = Instance.new("TextLabel"); l.BackgroundTransparency = 1; l.Text = text; l.TextSize = size; l.TextColor3 = Color3.fromRGB(232, 222, 198)
	l.FontFace = Font.new(Font.fromEnum(Enum.Font.Garamond).Family, Enum.FontWeight.Regular, italic and Enum.FontStyle.Italic or Enum.FontStyle.Normal)
	l.TextStrokeTransparency = 0.6; l.TextStrokeColor3 = Color3.new(); return l
end
local msg = serif("", 18, true); msg.AnchorPoint = Vector2.new(0.5, 0); msg.Position = UDim2.new(0.5, 0, 0, 120); msg.Size = UDim2.fromOffset(700, 30); msg.Parent = gui
local keycard = serif("I  ignition     W S  throttle / brake     E Q  gears     Shift  clutch     Space  handbrake     L  lamps     V  view     F  get out", 17, false)
keycard.AnchorPoint = Vector2.new(1, 1); keycard.Position = UDim2.new(1, -24, 1, -244); keycard.Size = UDim2.fromOffset(800, 22); keycard.TextXAlignment = Enum.TextXAlignment.Right
keycard.Parent = nil   -- the controls strip took too much screen
local msgUntil = 0
local function say(text, secs) msg.Text = text; msgUntil = os.clock() + (secs or 3) end

------------------------------------------------------------------ minimal gauge: a thin arc in the corner, big speed, gear (the old cluster stays hidden)
panel.Visible = false
local mini = Instance.new("Frame"); mini.Name = "MiniGauge"; mini.AnchorPoint = Vector2.new(1, 1); mini.Position = UDim2.new(1, -44, 1, -40)
mini.Size = UDim2.fromOffset(180, 180); mini.BackgroundTransparency = 1; mini.Parent = gui
local ARC0, ARC1, SEGS, R = -150, 95, 60, 86          -- degrees clockwise from 12 o'clock; opens toward the lower right
local segs = {}
local segLen = R * math.rad((ARC1 - ARC0) / SEGS) + 1.2
for i = 0, SEGS - 1 do
	local holder = Instance.new("Frame"); holder.BackgroundTransparency = 1; holder.Size = UDim2.fromScale(1, 1)
	holder.Rotation = ARC0 + (ARC1 - ARC0) * (i + 0.5) / SEGS; holder.Parent = mini
	local seg = Instance.new("Frame"); seg.AnchorPoint = Vector2.new(0.5, 0); seg.Position = UDim2.new(0.5, 0, 0.5, -R)
	seg.Size = UDim2.fromOffset(segLen, 2); seg.BorderSizePixel = 0; seg.BackgroundColor3 = Color3.new(1, 1, 1); seg.BackgroundTransparency = 0.72; seg.Parent = holder
	segs[i + 1] = seg
end
local function radial(angle, inner, outer, width, color, parent)
	local holder = Instance.new("Frame"); holder.BackgroundTransparency = 1; holder.Size = UDim2.fromScale(1, 1); holder.Rotation = angle; holder.Parent = parent or mini
	local t = Instance.new("Frame"); t.AnchorPoint = Vector2.new(0.5, 0); t.Position = UDim2.new(0.5, 0, 0.5, -outer)
	t.Size = UDim2.fromOffset(width, outer - inner); t.BorderSizePixel = 0; t.BackgroundColor3 = color; t.Parent = holder
	return holder, t
end
radial(ARC0, R - 9, R + 2, 2, Color3.new(1, 1, 1)); radial(ARC1, R - 9, R + 2, 2, Color3.new(1, 1, 1))
local marker = radial(ARC0, R + 3, R + 15, 2, Color3.fromRGB(226, 52, 60))
local function txt(size, y, weight, transp)
	local l = Instance.new("TextLabel"); l.BackgroundTransparency = 1; l.AnchorPoint = Vector2.new(0.5, 0.5); l.Position = UDim2.new(0.5, 0, 0.5, y)
	l.Size = UDim2.fromOffset(120, size + 4); l.TextSize = size; l.TextColor3 = Color3.new(1, 1, 1); l.TextTransparency = transp or 0
	l.FontFace = Font.new("rbxasset://fonts/families/GothamSSm.json", weight or Enum.FontWeight.Regular); l.Text = ""; l.Parent = mini
	return l
end
local mSpeed = txt(38, -24, Enum.FontWeight.Medium)
local mUnit = txt(11, -2, Enum.FontWeight.Medium, 0.1); mUnit.Text = "MPH"
local div = Instance.new("Frame"); div.AnchorPoint = Vector2.new(0.5, 0.5); div.Position = UDim2.new(0.5, 0, 0.5, 9); div.Size = UDim2.fromOffset(84, 2)
div.BorderSizePixel = 0; div.BackgroundColor3 = Color3.new(1, 1, 1); div.Parent = mini
local mGear = txt(26, 30, Enum.FontWeight.Regular)
local mKmh = txt(15, 54, Enum.FontWeight.Regular, 0.05)
local mKmhU = txt(8, 66, Enum.FontWeight.Medium, 0.2); mKmhU.Text = "KM/H"
local mFlags = txt(9, 82, Enum.FontWeight.Medium, 0.15); mFlags.TextColor3 = Color3.fromRGB(230, 120, 110)
local fuelBack = Instance.new("Frame"); fuelBack.AnchorPoint = Vector2.new(1, 0.5); fuelBack.Position = UDim2.new(1, 6, 0.5, 64)
fuelBack.Size = UDim2.fromOffset(34, 2); fuelBack.BorderSizePixel = 0; fuelBack.BackgroundColor3 = Color3.new(1, 1, 1); fuelBack.BackgroundTransparency = 0.75; fuelBack.Parent = mini
local fuelFill = Instance.new("Frame"); fuelFill.Size = UDim2.fromScale(1, 1); fuelFill.BorderSizePixel = 0; fuelFill.BackgroundColor3 = Color3.new(1, 1, 1); fuelFill.Parent = fuelBack
local fuelLbl = Instance.new("TextLabel"); fuelLbl.BackgroundTransparency = 1; fuelLbl.AnchorPoint = Vector2.new(1, 1); fuelLbl.Position = UDim2.new(1, 0, 0, -1)
fuelLbl.Size = UDim2.fromOffset(34, 10); fuelLbl.TextSize = 8; fuelLbl.TextColor3 = Color3.new(1, 1, 1); fuelLbl.TextTransparency = 0.3; fuelLbl.Text = "FUEL"
fuelLbl.TextXAlignment = Enum.TextXAlignment.Right; fuelLbl.FontFace = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Medium); fuelLbl.Parent = fuelBack
local function updateMini(mph, rpm, redline, limit, gear, fuelFrac, pending, handbrake)
	local frac = math.clamp(rpm / limit, 0, 1)
	local lit = math.floor(frac * SEGS + 0.5)
	local redFrom = math.floor(redline / limit * SEGS)
	for i, seg in ipairs(segs) do
		local on = i <= lit
		seg.BackgroundTransparency = on and 0.05 or 0.72
		seg.BackgroundColor3 = (i > redFrom and on) and Color3.fromRGB(230, 70, 70) or Color3.new(1, 1, 1)
	end
	marker.Rotation = ARC0 + (ARC1 - ARC0) * frac
	mSpeed.Text = tostring(math.floor(mph + 0.5))
	mGear.Text = gear == -1 and "R" or gear == 0 and (pending and "-" or "N") or tostring(gear)
	mKmh.Text = tostring(math.floor(mph * 1.60934 + 0.5))
	fuelFill.Size = UDim2.fromScale(math.clamp(fuelFrac, 0, 1), 1)
	fuelFill.BackgroundColor3 = fuelFrac < 0.12 and Color3.fromRGB(230, 90, 80) or Color3.new(1, 1, 1)
	local f = {}
	if not settings.tc then f[#f + 1] = "TC OFF" end
	if not settings.abs then f[#f + 1] = "ABS OFF" end
	if not settings.clutchAssist then f[#f + 1] = "MANUAL CLUTCH" end
	if handbrake then f[#f + 1] = "BRAKE" end
	mFlags.Text = table.concat(f, "  ")
end
keycard.TextSize = 14; keycard.Position = UDim2.new(1, -24, 1, -232)

------------------------------------------------------------------ HUD plate (bottom centre): indicators, speed, rev bar, status pills, fuel, gear
mini.Visible = false
local GOTHAM = "rbxasset://fonts/families/GothamSSm.json"
local plateScale = Instance.new("UIScale")
local plate = Instance.new("Frame"); plate.Name = "Plate"; plate.AnchorPoint = Vector2.new(0.5, 1); plate.Position = UDim2.new(0.5, 0, 1, -16)
plate.Size = UDim2.fromOffset(300, 126); plate.BackgroundColor3 = Color3.fromRGB(12, 13, 16); plate.BackgroundTransparency = 0.3; plate.BorderSizePixel = 0; plate.Parent = gui
do local st = Instance.new("UIStroke"); st.Color = Color3.new(1, 1, 1); st.Transparency = 0.9; st.Parent = plate end   -- same glass as the top HUD cards (2026-10-21)
plateScale.Parent = plate
do local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, 8); c.Parent = plate end
local function pl(text, size, weight, pos, anchor, parent)
	local l = Instance.new("TextLabel"); l.BackgroundTransparency = 1; l.Text = text; l.TextSize = size; l.TextColor3 = Color3.new(1, 1, 1)
	l.FontFace = Font.new(GOTHAM, weight); l.AnchorPoint = anchor or Vector2.new(0.5, 0.5); l.Position = pos; l.Size = UDim2.fromOffset(160, size + 4)
	l.Parent = parent or plate; return l
end
local pSpeed = pl("0", 44, Enum.FontWeight.Heavy, UDim2.new(0.5, 0, 0, 30))
local pUnit = pl("MPH", 11, Enum.FontWeight.Medium, UDim2.new(0.5, 0, 0, 56)); pUnit.TextTransparency = 0.25
-- indicator arrows: shaft + chevron, drawn with frames
local function arrow(dir, x)
	local holder = Instance.new("Frame"); holder.BackgroundTransparency = 1; holder.AnchorPoint = Vector2.new(0.5, 0.5)
	holder.Position = UDim2.new(0.5, x, 0, 26); holder.Size = UDim2.fromOffset(30, 22); holder.Parent = plate
	local parts = {}
	local shaft = Instance.new("Frame"); shaft.AnchorPoint = Vector2.new(0.5, 0.5); shaft.Position = UDim2.fromScale(0.5 + dir * -0.08, 0.5)
	shaft.Size = UDim2.fromOffset(18, 5); shaft.BorderSizePixel = 0; shaft.Parent = holder; table.insert(parts, shaft)
	for _, s in ipairs({ -1, 1 }) do
		local bar = Instance.new("Frame"); bar.AnchorPoint = Vector2.new(0.5, 0.5); bar.Position = UDim2.new(0.5 + dir * 0.22, 0, 0.5, s * 4)
		bar.Size = UDim2.fromOffset(13, 5); bar.Rotation = -45 * s * dir; bar.BorderSizePixel = 0; bar.Parent = holder; table.insert(parts, bar)
	end
	return parts
end
local leftArrow, rightArrow = arrow(-1, -96), arrow(1, 96)
-- rev bar
local revBack = Instance.new("Frame"); revBack.AnchorPoint = Vector2.new(0.5, 0); revBack.Position = UDim2.new(0.5, 0, 0, 66); revBack.Size = UDim2.new(1, -36, 0, 3)
revBack.BackgroundColor3 = Color3.new(1, 1, 1); revBack.BackgroundTransparency = 0.82; revBack.BorderSizePixel = 0; revBack.Parent = plate
local revFill = Instance.new("Frame"); revFill.Size = UDim2.fromScale(0, 1); revFill.BorderSizePixel = 0; revFill.BackgroundColor3 = Color3.new(1, 1, 1); revFill.Parent = revBack
-- status pills
local pillRow = Instance.new("Frame"); pillRow.BackgroundTransparency = 1; pillRow.AnchorPoint = Vector2.new(0.5, 0); pillRow.Position = UDim2.new(0.5, 0, 0, 75)
pillRow.Size = UDim2.new(1, -28, 0, 16); pillRow.Parent = plate
local pl2 = Instance.new("UIListLayout"); pl2.FillDirection = Enum.FillDirection.Horizontal; pl2.HorizontalAlignment = Enum.HorizontalAlignment.Center
pl2.Padding = UDim.new(0, 5); pl2.SortOrder = Enum.SortOrder.LayoutOrder; pl2.Parent = pillRow
local pills = {}
for i, name in ipairs({ "HAZ", "P", "CRUISE", "LOCK", "LIGHTS", "TC" }) do
	local p = Instance.new("TextLabel"); p.LayoutOrder = i; p.AutomaticSize = Enum.AutomaticSize.X; p.Size = UDim2.fromOffset(0, 16); p.Text = name
	p.TextSize = 10; p.FontFace = Font.new(GOTHAM, Enum.FontWeight.Bold); p.BackgroundColor3 = Color3.new(1, 1, 1); p.BackgroundTransparency = 0.9
	p.TextColor3 = Color3.new(1, 1, 1); p.TextTransparency = 0.6; p.BorderSizePixel = 0; p.Parent = pillRow
	local pad = Instance.new("UIPadding"); pad.PaddingLeft = UDim.new(0, 6); pad.PaddingRight = UDim.new(0, 6); pad.Parent = p
	local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(1, 0); c.Parent = p
	pills[name] = p
end
-- fuel (left) and gear (right) along the bottom
-- fuel gauge (2026-10-21, user: "enhance the gas bar"): E .. F with 12 segments, the level in %, amber under a quarter,
-- red and blinking under 10 %; the old thin bar (fuelF) is kept unparented so the update code still has it
local fuelUI = {}
do
	local BS = "rbxasset://fonts/families/BuilderSans.json"
	local row = Instance.new("Frame"); row.Name = "Fuel"; row.BackgroundTransparency = 1; row.AnchorPoint = Vector2.new(0, 1)
	row.Position = UDim2.new(0, 16, 1, -10); row.Size = UDim2.fromOffset(190, 18); row.Parent = plate
	local function txt(t, x, w, size, weight, tr)
		local l = Instance.new("TextLabel"); l.BackgroundTransparency = 1; l.Text = t; l.TextSize = size; l.TextColor3 = Color3.new(1, 1, 1)
		l.FontFace = Font.new(BS, weight); l.TextTransparency = tr or 0; l.Position = UDim2.fromOffset(x, 0); l.Size = UDim2.fromOffset(w, 18)
		l.TextXAlignment = Enum.TextXAlignment.Left; l.Parent = row; return l
	end
	txt("E", 0, 10, 12, Enum.FontWeight.Bold, 0.45)
	local segs = {}
	for i = 1, 12 do
		local f = Instance.new("Frame"); f.BorderSizePixel = 0; f.AnchorPoint = Vector2.new(0, 0.5)
		f.Position = UDim2.new(0, 12 + (i - 1) * 9, 0.5, 0); f.Size = UDim2.fromOffset(7, 9); f.Parent = row
		local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, 2); c.Parent = f
		segs[i] = f
	end
	txt("F", 12 + 12 * 9 + 2, 10, 12, Enum.FontWeight.Bold, 0.45)
	local pctL = txt("100%", 12 + 12 * 9 + 16, 44, 13, Enum.FontWeight.SemiBold)
	fuelUI.set = function(frac)
		frac = math.clamp(frac, 0, 1)
		local col = frac < 0.1 and Color3.fromRGB(236, 96, 86) or frac < 0.25 and Color3.fromRGB(255, 176, 60) or Color3.fromRGB(236, 236, 230)
		local blink = frac < 0.1 and (os.clock() * 2) % 1 < 0.5
		local lit = math.ceil(frac * 12 - 0.001)
		for i, f in ipairs(segs) do
			f.BackgroundColor3 = col
			f.BackgroundTransparency = (i <= lit) and (blink and 0.55 or 0.05) or 0.86
		end
		pctL.Text = math.floor(frac * 100 + 0.5) .. "%"
		pctL.TextColor3 = col
	end
end
local fuelF = Instance.new("Frame")
local gearL = pl("N", 24, Enum.FontWeight.Heavy, UDim2.new(1, -30, 1, -19)); gearL.Size = UDim2.fromOffset(40, 26)
local gearT = pl("GEAR", 9, Enum.FontWeight.Bold, UDim2.new(1, -66, 1, -14)); gearT.Size = UDim2.fromOffset(30, 12); gearT.TextTransparency = 0.3

-- controls list (right): keycaps like a sim, shown for the first seconds of a drive (F2 toggles)
local CONTROLS = { { "Engine", "I" }, { "Headlights", "L" }, { "Shift Up", "E" }, { "Shift Down", "Q" }, { "Clutch", "Shift" }, { "Handbrake", "Space" },
	{ "Parking Brake", "G" }, { "Cruise", "U" }, { "Indicators", "Z  X" }, { "Hazards", "B" }, { "Horn", "H" }, { "Lock", "O" }, { "Camera", "V" }, { "Exit Vehicle", "F" } }
local ctl = Instance.new("Frame"); ctl.Name = "Controls"; ctl.AnchorPoint = Vector2.new(1, 1); ctl.Position = UDim2.new(1, -16, 1, -150)
ctl.Size = UDim2.fromOffset(220, 0); ctl.AutomaticSize = Enum.AutomaticSize.Y; ctl.BackgroundTransparency = 1; ctl.Parent = gui
local ctlScale = Instance.new("UIScale"); ctlScale.Parent = ctl
local cl = Instance.new("UIListLayout"); cl.Padding = UDim.new(0, 4); cl.HorizontalAlignment = Enum.HorizontalAlignment.Right; cl.SortOrder = Enum.SortOrder.LayoutOrder; cl.Parent = ctl
for i, row in ipairs(CONTROLS) do
	local r = Instance.new("Frame"); r.LayoutOrder = i; r.BackgroundTransparency = 1; r.Size = UDim2.fromOffset(220, 22); r.Parent = ctl
	local rl = Instance.new("UIListLayout"); rl.FillDirection = Enum.FillDirection.Horizontal; rl.HorizontalAlignment = Enum.HorizontalAlignment.Right
	rl.VerticalAlignment = Enum.VerticalAlignment.Center; rl.Padding = UDim.new(0, 8); rl.SortOrder = Enum.SortOrder.LayoutOrder; rl.Parent = r
	local key = Instance.new("TextLabel"); key.LayoutOrder = 2; key.AutomaticSize = Enum.AutomaticSize.X
	key.Size = UDim2.fromOffset(22, 22); key.BackgroundColor3 = Color3.fromRGB(240, 240, 242); key.TextColor3 = Color3.fromRGB(14, 14, 16); key.Text = row[2]
	key.TextSize = 13; key.FontFace = Font.new(GOTHAM, Enum.FontWeight.Bold); key.BorderSizePixel = 0; key.Parent = r
	local kp = Instance.new("UIPadding"); kp.PaddingLeft = UDim.new(0, 6); kp.PaddingRight = UDim.new(0, 6); kp.Parent = key
	local kc = Instance.new("UICorner"); kc.CornerRadius = UDim.new(0, 4); kc.Parent = key
	local lab = Instance.new("TextLabel"); lab.LayoutOrder = 1; lab.AutomaticSize = Enum.AutomaticSize.X; lab.Size = UDim2.fromOffset(0, 20)
	lab.BackgroundTransparency = 1; lab.Text = row[1]; lab.TextSize = 15; lab.TextColor3 = Color3.new(1, 1, 1); lab.TextXAlignment = Enum.TextXAlignment.Right
	lab.FontFace = Font.new(GOTHAM, Enum.FontWeight.Medium); lab.TextStrokeTransparency = 0.7; lab.Parent = r
end
local ctlUntil = 0
local function lit(p, on, col)
	p.BackgroundTransparency = on and 0.05 or 0.9
	p.BackgroundColor3 = on and (col or Color3.fromRGB(80, 200, 120)) or Color3.new(1, 1, 1)
	p.TextTransparency = on and 0 or 0.6
	p.TextColor3 = on and Color3.fromRGB(12, 12, 14) or Color3.new(1, 1, 1)
end
local function blinkOn() return (os.clock() * 1.5) % 1 < 0.5 end
local function updatePlate(mph, rpm, limit, gear, pending, fuelFrac, model)
	local vp = camera.ViewportSize
	plateScale.Scale = math.clamp(math.min(vp.X / 1600, vp.Y / 900), 0.75, 1.15)
	ctlScale.Scale = plateScale.Scale * 0.92
	pSpeed.Text = tostring(math.floor(mph + 0.5))
	pSpeed.TextColor3 = mph > 100 and Color3.fromRGB(236, 120, 130) or Color3.new(1, 1, 1)
	local f = math.clamp(rpm / limit, 0, 1)
	revFill.Size = UDim2.fromScale(f, 1)
	revFill.BackgroundColor3 = f > 0.9 and Color3.fromRGB(236, 90, 90) or Color3.new(1, 1, 1)
	gearL.Text = gear == -1 and "R" or gear == 0 and (pending and "-" or "N") or tostring(gear)
	fuelF.Size = UDim2.fromScale(math.clamp(fuelFrac, 0, 1), 1)
	fuelF.BackgroundColor3 = fuelFrac < 0.12 and Color3.fromRGB(236, 90, 80) or Color3.fromRGB(255, 176, 60)
	if fuelUI.set then fuelUI.set(fuelFrac) end
	local sig = settings.signal
	local on = blinkOn()
	for _, p in ipairs(leftArrow) do p.BackgroundColor3 = ((sig == "left" or sig == "hazard") and on) and Color3.fromRGB(90, 220, 120) or Color3.fromRGB(70, 70, 74) end
	for _, p in ipairs(rightArrow) do p.BackgroundColor3 = ((sig == "right" or sig == "hazard") and on) and Color3.fromRGB(90, 220, 120) or Color3.fromRGB(70, 70, 74) end
	lit(pills.HAZ, sig == "hazard" and on, Color3.fromRGB(255, 176, 60))
	lit(pills.P, settings.parkBrake, Color3.fromRGB(236, 90, 90))
	lit(pills.CRUISE, settings.cruise ~= nil)
	lit(pills.LOCK, model and model:GetAttribute("Locked") == true)
	lit(pills.LIGHTS, model and model:GetAttribute("Lights") == true, Color3.fromRGB(110, 170, 255))
	lit(pills.TC, settings.tc)
	ctl.Visible = false   -- 2026-10-21: the driving keys show in KeyHints (one Harrison-style list for the whole game)
end

------------------------------------------------------------------ dashboard gauges inside the car (cockpit view)
local ClusterKit = require(RS:WaitForChild("ClusterKit"))
local dash = nil
local function buildDash(model)
	dash = nil
	local gp = model:FindFirstChild("GaugePanel", true)
	local sg = gp and gp:FindFirstChild("DashGauges")
	if not sg then return end
	local item = itemFor(model)
	dash = ClusterKit.build(sg, item and item.dash or "90s", specFor(model))
end

------------------------------------------------------------------ head unit: a period radio (80s / 90s LCD) or a touchscreen (00s), lit with the ignition
local unit = nil
local fpHide      -- first-person gloves teardown (defined with the gloves below)
local UMONO = Font.new("rbxasset://fonts/families/RobotoMono.json", Enum.FontWeight.Bold)
local USANS = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Medium)
local function buildUnit(model)
	unit = nil
	local hu = model:FindFirstChild("HeadUnit")
	local sg = hu and hu:FindFirstChild("Display")
	if not sg then return end
	sg:ClearAllChildren()
	local item = itemFor(model)
	local style = item and item.dash or "90s"
	local bg = Instance.new("Frame"); bg.Size = UDim2.fromScale(1, 1); bg.BorderSizePixel = 0; bg.Visible = false; bg.Parent = sg
	local function lbl(text, size, pos, col, font, align)
		local l = Instance.new("TextLabel"); l.BackgroundTransparency = 1; l.Text = text; l.TextScaled = true; l.Size = size; l.Position = pos
		l.TextColor3 = col; l.FontFace = font; l.TextXAlignment = align or Enum.TextXAlignment.Center; l.Parent = bg
		return l
	end
	unit = { bg = bg, style = style, t = 0 }
	if style == "00s" then
		bg.BackgroundColor3 = Color3.fromRGB(10, 14, 24)
		local g = Instance.new("UIGradient"); g.Color = ColorSequence.new(Color3.fromRGB(44, 74, 140), Color3.fromRGB(8, 10, 18)); g.Rotation = 60; g.Parent = bg
		unit.clock = lbl("12:00", UDim2.fromScale(0.3, 0.15), UDim2.fromScale(0.05, 0.05), Color3.new(1, 1, 1), USANS, Enum.TextXAlignment.Left)
		local names = { "Maps", "Music", "Phone", "Car" }
		local cols = { Color3.fromRGB(60, 170, 110), Color3.fromRGB(230, 70, 90), Color3.fromRGB(70, 190, 100), Color3.fromRGB(80, 130, 230) }
		for i = 1, 4 do
			local t = Instance.new("Frame"); t.Size = UDim2.fromScale(0.15, 0.32); t.Position = UDim2.fromScale(0.07 + (i - 1) * 0.23, 0.29)
			t.BackgroundColor3 = cols[i]; t.BorderSizePixel = 0; t.Parent = bg
			local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0.22, 0); c.Parent = t
			lbl(names[i], UDim2.fromScale(0.2, 0.09), UDim2.fromScale(0.045 + (i - 1) * 0.23, 0.65), Color3.fromRGB(220, 224, 232), USANS)
		end
		local bar = Instance.new("Frame"); bar.Size = UDim2.fromScale(1, 0.16); bar.Position = UDim2.fromScale(0, 0.84); bar.BackgroundColor3 = Color3.new(0, 0, 0)
		bar.BackgroundTransparency = 0.45; bar.BorderSizePixel = 0; bar.Parent = bg
		unit.now = lbl("RBX FM   Night Drive", UDim2.fromScale(0.9, 0.1), UDim2.fromScale(0.05, 0.87), Color3.fromRGB(210, 214, 226), USANS, Enum.TextXAlignment.Left)
	else
		local amber = style == "80s"
		local col = amber and Color3.fromRGB(255, 160, 60) or Color3.fromRGB(110, 225, 255)
		bg.BackgroundColor3 = amber and Color3.fromRGB(16, 9, 2) or Color3.fromRGB(2, 10, 16)
		unit.freq = lbl("FM 98.7", UDim2.fromScale(0.6, 0.6), UDim2.fromScale(0.04, 0.06), col, UMONO, Enum.TextXAlignment.Left)
		unit.clock = lbl("12:00", UDim2.fromScale(0.3, 0.38), UDim2.fromScale(0.66, 0.08), col, UMONO, Enum.TextXAlignment.Right)
		lbl("ST", UDim2.fromScale(0.1, 0.24), UDim2.fromScale(0.04, 0.72), col, UMONO, Enum.TextXAlignment.Left)
		unit.bars = {}
		for i = 1, 10 do
			local b = Instance.new("Frame"); b.AnchorPoint = Vector2.new(0, 1); b.Position = UDim2.fromScale(0.24 + i * 0.065, 0.95)
			b.Size = UDim2.fromScale(0.04, 0.2); b.BackgroundColor3 = col; b.BorderSizePixel = 0; b.Parent = bg
			unit.bars[i] = b
		end
	end
end
local function updateUnit(dt, on)
	if not unit then return end
	unit.bg.Visible = on
	if not on then return end
	unit.t += dt
	local ct = game:GetService("Lighting").ClockTime
	if unit.clock then unit.clock.Text = string.format("%02d:%02d", math.floor(ct) % 24, math.floor((ct % 1) * 60)) end
	if unit.bars and unit.t > 0.09 then
		unit.t = 0
		for i, b in ipairs(unit.bars) do
			b.Size = UDim2.fromScale(0.04, math.clamp(0.12 + (math.noise(os.clock() * 3, i * 1.7) + 0.5) * 0.4 + math.random() * 0.2, 0.06, 0.62))
		end
	end
end

------------------------------------------------------------------ state
local car, sim, role, seatPart
local inp = { throttle = 0, brake = 0, handbrake = 0, steer = 0, clutchPedal = 0, assist = true, abs = true }
local lookState = { yaw = 0, pitch = 0, idle = 0, back = 0, apex = 0 }
local head = { pos = Vector3.zero, vel = Vector3.zero, roll = 0, pitch = 0 }
local lastVel, accSmooth = nil, Vector3.zero
local chase = { heading = nil, orbit = 0, pitch = 0.2, idle = 0, pos = nil }
local needles = { rpm = 0, speed = 0, fuel = 1 }
local trip = 0
local sendAcc, filterAcc, upsideTime = 0, 0, 0
local hiddenHead = false

-- In the cockpit the driver doesn't see their own head, hair, torso or arms (the blocky R6 shoulders filled the
-- bottom of the screen and long hair hung over the windscreen). Roblox's camera code resets
-- LocalTransparencyModifier every frame, so this is re-applied every frame while in the cockpit.
local FP_HIDE = { Head = true, Torso = true, HumanoidRootPart = true }   -- the driver's own arms stay visible on the wheel (user's choice)
local function setHeadHidden(hidden)
	local char = player.Character
	if not char then return end
	for _, d in ipairs(char:GetDescendants()) do
		if d:IsA("BasePart") and (FP_HIDE[d.Name] or d:FindFirstAncestorOfClass("Accessory")) then
			d.LocalTransparencyModifier = hidden and 1 or 0
		elseif d:IsA("Decal") and d.Parent and d.Parent.Name == "Head" then
			d.LocalTransparencyModifier = hidden and 1 or 0
		end
	end
	hiddenHead = hidden
end

local function sinkAction() return Enum.ContextActionResult.Sink end

local function leave()
	if sim then sim:idle() end
	if unit then unit.bg.Visible = false; unit = nil end
	fpHide()
	local bh = player.PlayerGui:FindFirstChild("BloxHud")
	local pill = bh and bh:FindFirstChild("BottomActionBar", true)
	if pill and pill:GetAttribute("WasVisible") ~= nil then pill.Visible = pill:GetAttribute("WasVisible"); pill:SetAttribute("WasVisible", nil) end
	settings.cruise, settings.signal, settings.parkBrake = nil, nil, settings.parkBrake
	sim, car, role, seatPart = nil, nil, nil, nil
	gui.Enabled = false
	CAS:UnbindAction("RBXDriveSink")
	PPS.Enabled = true
	player:SetAttribute("Driving", nil)
	camera.CameraType = Enum.CameraType.Custom
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if hum then
		camera.CameraSubject = hum
	end
	camera.FieldOfView = 70
	UIS.MouseBehavior = Enum.MouseBehavior.Default
	UIS.MouseIconEnabled = true
	setHeadHidden(false)
end

local enterHold = nil   -- { cf = camera CFrame when Drive was pressed, at = os.clock() }
PPS.PromptTriggered:Connect(function(prompt)
	if prompt.Name ~= "DrivePrompt" then return end
	enterHold = { cf = camera.CFrame, fov = camera.FieldOfView, at = os.clock() }
	camera.CameraType = Enum.CameraType.Scriptable
	camera.CFrame = enterHold.cf
	task.delay(1.2, function()
		-- never seated (taken, locked, ...): hand the camera back untouched
		if enterHold and os.clock() - enterHold.at >= 1.1 and not car then
			enterHold = nil
			camera.CameraType = Enum.CameraType.Custom
		end
	end)
end)
RunService:BindToRenderStep("RBXDriveEnterHold", Enum.RenderPriority.Camera.Value + 1, function()
	if enterHold and not car then camera.CFrame = enterHold.cf end
end)

local function enterDriver(model, seat)
	car, role, seatPart = model, "driver", seat
	sim = Sim.new(model, specFor(model))
	-- 2026-10-19 (user): you start the engine yourself with I; it is only already running if it was left on
	if (model:GetAttribute("Fuel") or 1) > 0 and not model:GetAttribute("Wrecked") and model:GetAttribute("EngineOn") then
		sim.engine.on = true; sim.engine.omega = sim.spec.engine.idle * math.pi / 30
	else
		task.delay(0.8, function() if sim and car == model and not sim.engine.on then say("Press I to start the engine.", 3) end end)
	end
	for k in pairs(inp) do if type(inp[k]) == "number" then inp[k] = 0 end end
	chase.heading, chase.pos, chase.orbit = nil, nil, 0
	lookState.yaw, lookState.pitch = 0, 0
	-- getting in must not whip the view round: start the camera exactly where it is and let it ease behind the car
	do
		local root = model.PrimaryPart
		local startCF = (enterHold and os.clock() - enterHold.at < 2) and enterHold.cf or camera.CFrame
		enterHold = nil
		local camLook = startCF.LookVector
		local flat = root and Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
		if root and flat.Magnitude > 0.1 and Vector3.new(camLook.X, 0, camLook.Z).Magnitude > 0.1 then
			local carHeading = math.atan2(-flat.X, -flat.Z)
			local camHeading = math.atan2(-camLook.X, -camLook.Z)
			chase.heading = carHeading
			chase.orbit = math.atan2(math.sin(camHeading - carHeading), math.cos(camHeading - carHeading))
			chase.pitch = math.clamp(math.asin(math.clamp(-camLook.Y, -1, 1)), -0.1, 0.9)
			chase.pos = startCF.Position
			chase.startCF = startCF
			camera.CFrame = startCF
			chase.idle = 0
			chase.glide = os.clock()
			lookState.yaw = math.clamp(chase.orbit, -2.4, 2.4)
			lookState.idle = 0
		end
	end
	head.pos, head.vel = Vector3.zero, Vector3.zero
	lastVel = nil
	gui.Enabled = true
	PPS.Enabled = false
	player:SetAttribute("Driving", true)
	camera.CameraType = Enum.CameraType.Scriptable
	CAS:BindActionAtPriority("RBXDriveSink", sinkAction, false, Enum.ContextActionPriority.High.Value + 100, Enum.KeyCode.Space, Enum.KeyCode.ButtonA)
	buildDash(model)
	buildUnit(model)

	say((itemFor(model) and itemFor(model).name or "Car") .. ". Press I to start.", 5)
	ctlUntil = os.clock() + 15
	local bh = player.PlayerGui:FindFirstChild("BloxHud")
	local pill = bh and bh:FindFirstChild("BottomActionBar", true)
	if pill then pill:SetAttribute("WasVisible", pill.Visible); pill.Visible = false end
	settings.cruise, settings.signal = nil, nil
end

local function enterPassenger(model, seat)
	car, role, seatPart = model, "passenger", seat
	PPS.Enabled = false
end

local function hookCharacter(char)
	local hum = char:WaitForChild("Humanoid")
	hum.Seated:Connect(function(active, seat)
		if active and seat and seat.Parent and CS:HasTag(seat.Parent, "RBXCar") then
			if seat.Name == "DriverSeat" then enterDriver(seat.Parent, seat) else enterPassenger(seat.Parent, seat) end
		elseif car then
			leave()
		end
	end)
	hum.Died:Connect(function() if car then leave() end end)
end
if player.Character then task.spawn(hookCharacter, player.Character) end
player.CharacterAdded:Connect(hookCharacter)

------------------------------------------------------------------ input
UIS.InputChanged:Connect(function(input, processed)
	if processed or not car or role ~= "driver" or settings.view ~= "cockpit" then return end
	if input.UserInputType == Enum.UserInputType.MouseWheel then
		settings.fov = math.clamp(settings.fov - input.Position.Z * 3, 45, 80)
	end
end)

-- on foot: O locks / unlocks your nearest car (within 30 studs)
UIS.InputBegan:Connect(function(input, processed)
	if processed or car or input.KeyCode ~= Enum.KeyCode.O then return end
	local hrp = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not hrp then return end
	local best, bestD = nil, 30
	for _, m in ipairs(workspace:GetChildren()) do
		if m:IsA("Model") and m:GetAttribute("Owner") == player.UserId and m.PrimaryPart then
			local dist = (m.PrimaryPart.Position - hrp.Position).Magnitude
			if dist < bestD then best, bestD = m, dist end
		end
	end
	if best then CarAction:FireServer("lock", best) end
end)

UIS.InputBegan:Connect(function(input, processed)
	if processed or not car then return end
	local kc = input.KeyCode
	if kc == Enum.KeyCode.F or kc == Enum.KeyCode.ButtonY then CarAction:FireServer("exit", car) return end
	if role ~= "driver" or not sim then return end
	if kc == Enum.KeyCode.E or kc == Enum.KeyCode.ButtonR1 then
		if not sim:shift(1, settings.clutchAssist) and not settings.clutchAssist then say("Hold the clutch to change gear.", 2) end
	elseif kc == Enum.KeyCode.Q or kc == Enum.KeyCode.ButtonL1 then
		if not sim:shift(-1, settings.clutchAssist) and not settings.clutchAssist then say("Hold the clutch to change gear.", 2) end
	elseif kc == Enum.KeyCode.I or kc == Enum.KeyCode.ButtonSelect then
		if sim.engine.on then sim:stop() else sim:start() end
	elseif kc == Enum.KeyCode.L then CarAction:FireServer("lights", car)
	elseif kc == Enum.KeyCode.Z or kc == Enum.KeyCode.X or kc == Enum.KeyCode.B then
		local want = kc == Enum.KeyCode.Z and "left" or kc == Enum.KeyCode.X and "right" or "hazard"
		settings.signal = settings.signal ~= want and want or nil
		settings.signalPeak = 0
		CarAction:FireServer("signal", car, settings.signal or "off")
	elseif kc == Enum.KeyCode.U then
		if settings.cruise then settings.cruise = nil; say("Cruise off.", 1.5)
		elseif sim.gear > 0 and sim.fwdSpeed > 5 then settings.cruise = sim.fwdSpeed; say(string.format("Cruise set: %d mph.", math.floor(sim.fwdSpeed * MPH + 0.5)), 2) end
	elseif kc == Enum.KeyCode.G then
		settings.parkBrake = not settings.parkBrake
	elseif kc == Enum.KeyCode.O then CarAction:FireServer("lock", car)
	elseif kc == Enum.KeyCode.F2 then ctlUntil = (os.clock() < ctlUntil) and 0 or math.huge
	elseif kc == Enum.KeyCode.H then CarAction:FireServer("horn", car)
	elseif kc == Enum.KeyCode.V or kc == Enum.KeyCode.DPadUp then
		settings.view = settings.view == "chase" and "cockpit" or "chase"
	elseif kc == Enum.KeyCode.K then
		settings.clutchAssist = not settings.clutchAssist
		say(settings.clutchAssist and "Clutch assist on." or "Clutch assist off. Shift holds the clutch.", 2.5)
	elseif kc == Enum.KeyCode.T then
		settings.tc = not settings.tc
		say(settings.tc and "Traction control on." or "Traction control off. Careful.", 2)
	elseif kc == Enum.KeyCode.J then
		settings.abs = not settings.abs
		say(settings.abs and "ABS on." or "ABS off.", 2)
	elseif kc == Enum.KeyCode.R then CarAction:FireServer("flip", car)
	end
end)

local function readInput(dt)
	local kb = UIS.KeyboardEnabled
	local function down(...) for _, k in ipairs({ ... }) do if UIS:IsKeyDown(k) then return true end end return false end
	local thrT = down(Enum.KeyCode.W, Enum.KeyCode.Up) and 1 or 0
	local brkT = down(Enum.KeyCode.S, Enum.KeyCode.Down) and 1 or 0
	local steerT = (down(Enum.KeyCode.D, Enum.KeyCode.Right) and 1 or 0) - (down(Enum.KeyCode.A, Enum.KeyCode.Left) and 1 or 0)
	local hb = down(Enum.KeyCode.Space) and 1 or 0
	local clutchT = down(Enum.KeyCode.LeftShift) and 1 or 0
	local analogSteer = nil
	for _, st in ipairs(UIS:GetGamepadState(Enum.UserInputType.Gamepad1)) do
		if st.KeyCode == Enum.KeyCode.ButtonR2 and st.Position.Z > 0.05 then thrT = math.max(thrT, st.Position.Z) end
		if st.KeyCode == Enum.KeyCode.ButtonL2 and st.Position.Z > 0.05 then brkT = math.max(brkT, st.Position.Z) end
		if st.KeyCode == Enum.KeyCode.Thumbstick1 and math.abs(st.Position.X) > 0.08 then analogSteer = st.Position.X end
		if st.KeyCode == Enum.KeyCode.ButtonA and st.Position.Z > 0.5 then hb = 1 end
		if st.KeyCode == Enum.KeyCode.ButtonB and st.Position.Z > 0.5 then clutchT = 1 end
	end
	-- cruise: hold the set speed until the driver brakes, clutches or takes over the throttle
	if settings.cruise and sim then
		if brkT > 0 or clutchT > 0 or sim.gear <= 0 or sim.fwdSpeed < 3 then
			settings.cruise = nil; say("Cruise off.", 1.5)
		elseif thrT == 0 then
			thrT = math.clamp((settings.cruise - sim.fwdSpeed) * 0.35 + 0.15, 0, 1)
		end
	end
	inp.throttle = approach(inp.throttle, thrT, 7, 10, dt)
	inp.brake = approach(inp.brake, brkT, 6, 10, dt)
	if settings.parkBrake then hb = 1 end
	-- indicators cancel themselves once the turn is done
	if settings.signal == "left" or settings.signal == "right" then
		local dirSteer = (settings.signal == "left" and -1 or 1) * inp.steer
		settings.signalPeak = math.max(settings.signalPeak or 0, dirSteer)
		if settings.signalPeak > 0.45 and math.abs(inp.steer) < 0.08 then
			settings.signal = nil; CarAction:FireServer("signal", car, "off")
		end
	end
	inp.handbrake = hb
	inp.clutchPedal = approach(inp.clutchPedal, clutchT, 6, 3.2, dt)
	if analogSteer then
		inp.steer = analogSteer
	else
		local spd = sim and math.abs(sim.fwdSpeed) or 0
		local rate = 2.4 * (1 - math.min(spd / 70, 0.45))
		if steerT == 0 then inp.steer = approach(inp.steer, 0, 3.6, 3.6, dt)
		elseif steerT * inp.steer < 0 then inp.steer = approach(inp.steer, steerT, 5.5, 5.5, dt)
		else inp.steer = approach(inp.steer, steerT, rate, rate, dt) end
	end
	inp.assist, inp.abs, inp.tc = settings.clutchAssist, settings.abs, settings.tc
end

------------------------------------------------------------------ physics (driver only)
RunService.PreSimulation:Connect(function(dt)
	if role ~= "driver" or not sim or not car or not car.Parent then return end
	-- throttle with the engine off only reminds you of the key (it no longer cranks it: user 2026-10-19)
	if not sim.engine.on and sim.engine.cranking <= 0 and (inp.throttle or 0) > 0.3 and os.clock() - (settings.keyHint or 0) > 4 then
		settings.keyHint = os.clock(); say("The engine is off. Press I to start it.", 2.5)
	end
	sim:step(dt, inp)
	local events = sim.events
	sim.events = {}
	for _, ev in ipairs(events) do
		local n = ev[1]
		if n == "crank" then Bank.play("carfx", "starter", car.PrimaryPart, 0.75)
		elseif n == "shift" then Bank.play("carfx", "shift", car.PrimaryPart, 0.5)
		elseif n == "stall" then say("Stalled.", 2)
		elseif n == "nostart" then say((car:GetAttribute("Fuel") or 1) <= 0 and "The tank is empty." or "It won't catch. Try again.", 2.5)
		elseif n == "empty" then say("Out of fuel.", 4)
		elseif n == "grind" then say("Grrrk.", 1)
		end
	end
	filterAcc += dt
	if filterAcc > 2 then filterAcc = 0; sim:refreshFilter() end
	sendAcc += dt
	if sendAcc >= 1 / 15 then
		sendAcc = 0
		local rs = 0
		for _, w in ipairs(sim.wheels) do if w.contact and w.slip > rs then rs = w.slip end end
		CarState:FireServer(car, { sim.rpm, sim.throttleOut or 0, inp.brake, inp.steer, sim.gear, sim.engine.on, inp.handbrake > 0, rs, sim.boost or 0 })
	end
	trip += math.abs(sim.fwdSpeed) * dt / 1609.34
end)

------------------------------------------------------------------ visuals for every car nearby
local vis = {}   -- [model] = cache
local fpHands     -- first-person gloves (defined below)
local tyreFx      -- defined below (smoke + skid marks)
local function visFor(model)
	local v = vis[model]
	if v then return v end
	local root = model.PrimaryPart
	if not root then return nil end
	v = { spec = specFor(model), motors = {}, uprights = {}, spin = {}, len = {}, hubs = {} }
	v.stud = STUD / (v.spec.scale or 1)
	for _, n in ipairs(Sim.WHEELS) do
		v.motors[n] = root:FindFirstChild("WheelMotor_" .. n)
		v.uprights[n] = root:FindFirstChild("UprightMotor_" .. n)
		local a = root:FindFirstChild("Wheel" .. n)
		v.hubs[n] = a and a.Position
		v.spin[n], v.len[n] = 0, v.spec.suspension.top
	end
	v.wheelbase = (v.hubs.FL and v.hubs.RL) and math.abs(v.hubs.FL.Z - v.hubs.RL.Z) * v.stud or 2.6
	v.sw = root:FindFirstChild("SteeringMotor")
	v.brakeLights, v.headLights, v.glows = {}, {}, {}
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") and d.Name == "Glow" then table.insert(v.glows, d) end
		if d:IsA("BasePart") and d.Name == "BrakeLight" then table.insert(v.brakeLights, d) end
		if d:IsA("BasePart") and d.Name == "Headlight" then table.insert(v.headLights, d) end
	end
	model.DescendantAdded:Connect(function(d)   -- with streaming, lamps can arrive after the car is first seen
		if not d:IsA("BasePart") then return end
		if d.Name == "Headlight" then table.insert(v.headLights, d)
		elseif d.Name == "BrakeLight" then table.insert(v.brakeLights, d)
		elseif d.Name == "Glow" then table.insert(v.glows, d) return
		else return end
		if lampClearRef then lampClearRef(v) end
	end)
	v.params = RaycastParams.new(); v.params.FilterType = Enum.RaycastFilterType.Exclude
	v.params.FilterDescendantsInstances = { model }
	vis[model] = v
	model.AncestryChanged:Connect(function()
		if not model:IsDescendantOf(workspace) then
			if v.fx then for _, f in pairs(v.fx) do f.att:Destroy() end end
			vis[model] = nil
		end
	end)
	return v
end

-- first-person hands: gloves (ReplicatedStorage.FPGloves, sculpted in Blender: gloves.py) gripping the rim at 10 and 2,
-- with slim jacket sleeves running back toward the shoulders. Local parts under the camera: only the driver sees them.
local fp = nil
local function fpParts()
	if fp then return fp end
	local src = RS:FindFirstChild("FPGloves")
	if not src then return nil end
	fp = { L = src.GloveL:Clone(), R = src.GloveR:Clone() }
	for _, side in ipairs({ "L", "R" }) do
		fp[side].Parent = camera
		local sl = Instance.new("Part"); sl.Name = "Sleeve" .. side; sl.Shape = Enum.PartType.Cylinder; sl.Anchored = true
		sl.CanCollide = false; sl.CanQuery = false; sl.CanTouch = false; sl.CastShadow = false
		sl.Material = Enum.Material.Fabric; sl.Color = Color3.fromRGB(32, 32, 36); sl.Size = Vector3.new(1.4, 0.36, 0.36); sl.Parent = camera
		fp["S" .. side] = sl
	end
	return fp
end
fpHide = function()
	if not fp then return end
	for _, p in pairs(fp) do p.Parent = nil end
	fp = nil
end
fpHands = function(base, rimR, follow, torso)
	local h = fpParts()
	if not h then return end
	local D = -base.LookVector                              -- toward the driver along the column
	for side, ang in pairs({ L = math.rad(62), R = math.rad(-62) }) do
		local rf = base * CFrame.Angles(0, 0, ang + follow)
		local rad = rf.UpVector
		local P = (rf * CFrame.new(0, rimR, 0)).Position
		local frame = CFrame.fromMatrix(P, rad:Cross(D), D)  -- X along the rim, Y toward the driver, Z into the wheel
		local g = h[side]
		g.CFrame = frame * CFrame.new(-g:GetAttribute("Origin"))
		-- sleeve from the cuff back toward the shoulder
		local cuff = P + D * 0.78 - rad * 0.2
		local joint = torso:FindFirstChild(side == "L" and "Left Shoulder" or "Right Shoulder")
		local shoulder = joint and (torso.CFrame * joint.C0).Position or (cuff + D * 1.5)
		local dir = (shoulder - cuff)
		if dir.Magnitude > 0.05 then
			local len = math.min(dir.Magnitude, 1.6)
			local mid = cuff + dir.Unit * len / 2
			local s = h["S" .. side]
			s.Size = Vector3.new(len, 0.36, 0.36)
			s.CFrame = CFrame.lookAt(mid, mid + dir.Unit) * CFrame.Angles(0, math.rad(90), 0)
		end
	end
end

-- Arm poses are applied in Stepped: the Animator rewrites every Motor6D.Transform (the sit pose holds the arms out
-- straight) after RenderStepped, so a pose written there never reached the screen. Stepped runs after animation.
local pendingArm = {}
RunService.Stepped:Connect(function()
	local now = os.clock()
	for j, e in pairs(pendingArm) do
		if now - e.t > 0.25 or not j.Parent then pendingArm[j] = nil else j.Transform = e.cf end
	end
end)

-- First person: put the hand ON the rim. An R6 arm only reaches ~1.5 studs from the shoulder and the rim is ~2.5 away,
-- so the arm is laid along the shoulder->grip line with its hand at the grip (the shoulder end is off-screen
-- and the torso is hidden in the cockpit). Only the driver's own view uses this; everyone else sees aimArm.
local function reachArm(torso, joint, grip, side)
	if not joint or not joint.Part1 then return end
	local shoulder = (torso.CFrame * joint.C0).Position + torso.CFrame.RightVector * (side * 2.0) - torso.CFrame.UpVector * 2.2   -- arms rise from the lower corners
	local d = grip - shoulder
	if d.Magnitude < 0.05 then return end
	local up = -d.Unit
	local back = -torso.CFrame.LookVector
	local z = (back - up * back:Dot(up))
	if z.Magnitude < 1e-3 then z = torso.CFrame.RightVector:Cross(up) end
	z = z.Unit
	local x = up:Cross(z)
	local rot = CFrame.fromMatrix(Vector3.zero, x, up, z)
	local armCF = CFrame.new(grip - rot:VectorToWorldSpace(Vector3.new(0, -0.9, 0))) * rot   -- the hand wraps the rim tube
	pendingArm[joint] = { cf = joint.C0:Inverse() * torso.CFrame:Inverse() * armCF * joint.C1, t = os.clock() }
end

-- R6 arm pose: aim the arm from the shoulder to a world point
local function aimArm(torso, joint, target, side)
	if not joint or not joint.Part1 then return end
	local shoulder = (torso.CFrame * joint.C0).Position
	local d = target - shoulder
	if d.Magnitude < 0.05 then return end
	local up = -d.Unit
	local back = -torso.CFrame.LookVector
	local z = (back - up * back:Dot(up))
	if z.Magnitude < 1e-3 then z = torso.CFrame.RightVector:Cross(up) end
	z = z.Unit
	local x = up:Cross(z)
	local rot = CFrame.fromMatrix(Vector3.zero, x, up, z)
	local j = joint.C1.Position
	local armCF = CFrame.new(shoulder - rot:VectorToWorldSpace(j)) * rot
	pendingArm[joint] = { cf = joint.C0:Inverse() * torso.CFrame:Inverse() * armCF * joint.C1, t = os.clock() }
end

------------------------------------------------------------------ tyre smoke and skid marks
local marks = workspace:FindFirstChild("SkidMarks") or Instance.new("Folder")
marks.Name = "SkidMarks"; marks.Parent = workspace
local markList = {}
local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local function smokeEmitter(parent)
	local pe = Instance.new("ParticleEmitter")
	pe.Name = "TyreSmoke"; pe.Texture = SMOKE
	pe.Color = ColorSequence.new(Color3.fromRGB(214, 214, 218), Color3.fromRGB(188, 188, 192))
	pe.LightEmission = 0; pe.LightInfluence = 1
	pe.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.4), NumberSequenceKeypoint.new(0.4, 6), NumberSequenceKeypoint.new(1, 12) })
	pe.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.62), NumberSequenceKeypoint.new(0.25, 0.7), NumberSequenceKeypoint.new(1, 1) })
	pe.Lifetime = NumberRange.new(2.4, 4.2)
	pe.Speed = NumberRange.new(1, 5); pe.SpreadAngle = Vector2.new(60, 60)
	pe.Acceleration = Vector3.new(0, 1.4, 0); pe.Drag = 1.1
	pe.Rotation = NumberRange.new(0, 360); pe.RotSpeed = NumberRange.new(-25, 25)
	pe.EmissionDirection = Enum.NormalId.Top
	pe.Rate = 0; pe.LockedToPart = false
	pe.Parent = parent
	return pe
end
tyreFx = function(v, n, pos, slip, dt)
	v.fx = v.fx or {}
	local f = v.fx[n]
	if not f then
		local a = Instance.new("Attachment"); a.Name = "Smoke" .. n; a.Parent = workspace.Terrain
		f = { att = a, pe = smokeEmitter(a), last = nil, acc = 0 }
		v.fx[n] = f
	end
	f.att.WorldPosition = pos
	local sliding = slip > 1.45
	f.pe.Rate = sliding and math.clamp((slip - 1.45) * 55, 4, 110) or 0
	-- marks: short dark strips laid while the patch is sliding
	f.acc += dt
	if sliding and slip > 1.7 then
		if f.last and f.acc > 0.04 then
			local d = pos - f.last
			if d.Magnitude > 0.3 and d.Magnitude < 12 then
				local p = Instance.new("Part")
				p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.CastShadow = false
				p.Material = Enum.Material.SmoothPlastic; p.Color = Color3.fromRGB(16, 16, 16)
				p.Transparency = math.clamp(0.75 - (slip - 1.7) * 0.12, 0.45, 0.75)
				p.Size = Vector3.new(1.0, 0.02, d.Magnitude + 0.1)
				p.CFrame = CFrame.lookAt(f.last + d / 2 - Vector3.new(0, 0.04, 0), pos - Vector3.new(0, 0.04, 0))
				p.Parent = marks
				table.insert(markList, p)
				if #markList > 600 then local old = table.remove(markList, 1); if old then old:Destroy() end end
				f.last = pos; f.acc = 0
			elseif d.Magnitude >= 12 then f.last = pos end
		elseif not f.last then f.last = pos end
	else
		f.last = nil
	end
end

local function updateCar(model, dt, camPos)
	local root = model.PrimaryPart
	if not root then return end
	if (root.Position - camPos).Magnitude > 260 then return end
	local v = visFor(model)
	if not v then return end
	local mine = model == car and role == "driver" and sim
	local spec = v.spec
	local STUD = v.stud
	local susp, r = spec.suspension, spec.tyre.radius
	local cf = root.CFrame
	local fwd = root.AssemblyLinearVelocity:Dot(cf.LookVector) * STUD
	local steerIn = mine and inp.steer or (model:GetAttribute("Steer") or 0)
	local steerAngle = mine and sim.steerAngle or steerIn * maxSteer(spec, v.wheelbase, math.abs(fwd))
	for _, n in ipairs(Sim.WHEELS) do
		local m6 = v.motors[n]
		if m6 and v.hubs[n] then
			local len, spin, st
			if mine then
				local w = sim[n]
				len, spin, st = w.len, w.spin, w.steer
			else
				local mount = cf * (v.hubs[n] + Vector3.new(0, susp.top / STUD, 0))
				local hit = workspace:Raycast(mount, -cf.UpVector * ((susp.top + susp.droop + r) / STUD), v.params)
				local target = hit and math.max(hit.Distance * STUD - r, 0) or susp.top + susp.droop
				v.len[n] += (target - v.len[n]) * math.min(1, dt * 20)
				len = v.len[n]
				local braking = (model:GetAttribute("Handbrake") and n:sub(1, 1) == "R")
				if not braking then v.spin[n] += fwd / r * dt end
				spin = v.spin[n]
				st = n:sub(1, 1) == "F" and steerAngle or 0
			end
			-- tyre smoke + skid marks: own car from the sim, other cars from the replicated slip (rear axle)
			local slip = mine and (sim[n].contact and sim[n].slip or 0) or (n:sub(1, 1) == "R" and (model:GetAttribute("Slip") or 0) or 0)
			local touching = len < susp.top + susp.droop - 0.01
			local patch = cf * (v.hubs[n] + Vector3.new(0, (susp.top - len - r) / STUD + 0.05, 0))
			tyreFx(v, n, patch, touching and math.abs(fwd) + math.abs(slip) > 2 and slip or 0, dt)
			local travel = CFrame.new(0, (susp.top - len) / STUD, 0) * CFrame.Angles(0, -st, 0)
			m6.Transform = travel * CFrame.Angles(-spin, 0, 0)
			if v.uprights[n] then v.uprights[n].Transform = travel end   -- calipers steer and travel, never spin
		end
	end
	-- the rim turns with the front wheels: full lock = 170 degrees, so the hands stay on the wheel the whole way
	v.swRot = -math.clamp(steerAngle / math.rad(spec.steer.lock), -1, 1) * math.rad(170)
	if v.sw then v.sw.Transform = CFrame.Angles(0, 0, v.swRot) end
	-- lamps (2026-10-19): headlamps glow and throw soft rays down the road, tails light with the headlamps (brighter
	-- under braking), indicators blink a visible amber with the relay's tick / tock
	local braking = (mine and inp.brake or (model:GetAttribute("Brake") or 0)) > 0.05
	local lit = model:GetAttribute("Lights") == true
	local L = v.lampFx or lampSetup(model, v, root)
	for _, p in ipairs(v.brakeLights) do
		p.Color = braking and Color3.fromRGB(255, 40, 30) or (lit and Color3.fromRGB(150, 16, 14) or Color3.fromRGB(150, 20, 18))
		p.Material = (braking or lit) and Enum.Material.Neon or Enum.Material.SmoothPlastic
		local g = p:FindFirstChild("Glow")
		if g then g.Enabled = braking or lit; g.Brightness = braking and 2 or 0.7; g.Range = braking and 10 or 7 end
	end
	for _, f in ipairs(L.tails) do
		f.bb.Enabled = braking or lit
		f.bb.Size = braking and UDim2.fromScale(2.6, 2.6) or UDim2.fromScale(1.7, 1.7)
		f.img.ImageTransparency = braking and 0.15 or 0.45
	end
	local night = lampNight()
	for _, e in ipairs(L.heads) do
		e.flare.bb.Enabled = lit
		e.spill.Enabled = lit
		for _, r in ipairs(e.rays) do
			r.beam.Enabled = lit
			if lit and math.abs((r.night or -1) - night) > 0.04 then
				r.night = night
				local alpha = (1 - r.t0) * (0.35 + 0.65 * night)   -- fainter by day, full in the dark and the rain
				r.beam.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1 - alpha), NumberSequenceKeypoint.new(0.35, 1 - alpha * 0.55), NumberSequenceKeypoint.new(1, 1) })
			end
		end
	end
	local running = (mine and sim.engine.on) or (not mine and model:GetAttribute("EngineOn") == true)
	local seated = model:FindFirstChild("DriverSeat") and model.DriverSeat.Occupant ~= nil
	if v.cabin == nil then
		local cl = root:FindFirstChild("CabinLight"); v.cabin = cl and cl:FindFirstChildOfClass("PointLight") or false
		local gp = model:FindFirstChild("GaugePanel"); v.backlight = gp and gp:FindFirstChild("Backlight") or false
	end
	if v.cabin then v.cabin.Brightness = seated and (running and 0.55 or 0.3) or 0; v.cabin.Enabled = seated end
	if v.backlight then v.backlight.Enabled = running end
	if running ~= v.glowOn then
		v.glowOn = running
		for _, p in ipairs(v.glows) do p.Transparency = running and 0.25 or 1 end
	end
	local sig = model:GetAttribute("Signal")
	local on = sig ~= nil and blinkOn()
	for _, e in ipairs(L.sigs) do
		local show = on and (sig == "hazard" or sig == e.side)
		e.light.Enabled = show; e.flare.bb.Enabled = show
	end
	if v.amberPart then v.amberPart.Material = (on and sig == "hazard") and Enum.Material.Neon or Enum.Material.Glass end
	if sig and on ~= v.sigWas then
		-- the flasher relay: "tick" as the lamps come on, "tock" as they go off (loud in your own car, faint in others')
		if v.sigWas ~= nil then Bank.play("carfx2", on and "tick" or "tock", root, mine and 0.55 or 0.18) end
		v.sigWas = on
	end
	if not sig then v.sigWas = nil end
	for _, p in ipairs(v.headLights) do
		p.Material = lit and Enum.Material.Neon or Enum.Material.Glass
		local bm = p:FindFirstChild("Beam"); if bm then bm.Enabled = lit end
	end
	-- the driver's hands follow the wheel rim (10 and 2)
	local ds = model:FindFirstChild("DriverSeat")
	local hum = ds and ds.Occupant
	local sw = model:FindFirstChild("SteeringWheel")
	local hub = sw and sw.PrimaryPart
	if hum and hub and v.sw then
		local torso = hum.Parent:FindFirstChild("Torso")
		if torso then
			local base = root.CFrame * v.sw.C0                     -- the wheel's rest frame (no steering rotation)
			local rimR = sw:GetAttribute("RimRadius") or 0.62
			local follow = math.clamp(v.swRot or 0, -1.6, 1.6)     -- the hands ride the rim for a quarter turn, then it slides through them
			local gripL = (base * CFrame.Angles(0, 0, math.rad(68) + follow) * CFrame.new(0, rimR, 0.06)).Position     -- 10 and 2, as in the
			local gripR = (base * CFrame.Angles(0, 0, math.rad(-68) + follow) * CFrame.new(0, rimR, 0.06)).Position    -- reference cockpit
			if model == car and role == "driver" and settings.view == "cockpit" then
				reachArm(torso, torso:FindFirstChild("Left Shoulder"), gripL, -1)
				reachArm(torso, torso:FindFirstChild("Right Shoulder"), gripR, 1)
			else
				aimArm(torso, torso:FindFirstChild("Left Shoulder"), gripL, -1)
				aimArm(torso, torso:FindFirstChild("Right Shoulder"), gripR, 1)
			end
			-- first person: sculpted driving gloves on the rim (the blocky R6 arms are hidden from the driver's own eye)
			-- (sculpted first-person gloves exist in ReplicatedStorage.FPGloves / fpHands, but the user keeps their own hands)
		end
	end
end

------------------------------------------------------------------ car lamps (client-side effects on every car, 2026-10-19)
local GLOW_IMG = "rbxassetid://107528166645058"   -- textures/vfx.py soft glow (uploaded + granted)
local function flareAt(att, size, color, name)
	local bb = Instance.new("BillboardGui"); bb.Name = name; bb.Size = UDim2.fromScale(size, size); bb.LightInfluence = 0; bb.Brightness = 2
	bb.MaxDistance = 300; bb.Enabled = false; bb.Adornee = att; bb.Parent = att
	local im = Instance.new("ImageLabel"); im.Name = "Img"; im.BackgroundTransparency = 1; im.Size = UDim2.fromScale(1, 1); im.Image = GLOW_IMG
	im.ImageColor3 = color; im.ImageTransparency = 0.2; im.Parent = bb
	return { bb = bb, img = im }
end
-- 1 in the dark (and brighter in the rain), ~0.3 at overcast midday
lampNight = function()
	local t = game:GetService("Lighting").ClockTime
	local d = (t > 6.2 and t < 18.2) and math.clamp(math.min(t - 6.2, 18.2 - t) / 1.6, 0, 1) or 0
	local wet = workspace:GetAttribute("Weather") == "Rain" and 0.35 or 0
	return math.clamp(1 - d + wet, 0, 1)
end
local function lampClear(v)
	if v.lampFx then for _, o in ipairs(v.lampFx.made) do o:Destroy() end end
	v.lampFx = nil
end
lampClearRef = lampClear
lampSetup = function(model, v, root)
	local L = { heads = {}, tails = {}, sigs = {}, made = {} }
	v.lampFx = L
	local function mk(class, parent)
		local o = Instance.new(class); o.Parent = parent; table.insert(L.made, o); return o
	end
	local WARM = Color3.fromRGB(255, 244, 224)
	for _, hl in ipairs(v.headLights) do
		local e = { rays = {} }
		local a0 = mk("Attachment", hl); a0.Name = "LampOrigin"; a0.Position = Vector3.new(0, 0, -0.12)
		local a1 = mk("Attachment", hl); a1.Name = "LampThrow"; a1.Position = Vector3.new(0, -1.8, -36)
		for _, r in ipairs({ { 0.55, 7.5, 0.84 }, { 1.0, 15, 0.92 } }) do   -- a brighter core inside a wide soft cone
			local bm = mk("Beam", nil); bm.Name = "LampRay"; bm.Attachment0 = a0; bm.Attachment1 = a1; bm.Width0 = r[1]; bm.Width1 = r[2]
			bm.FaceCamera = true; bm.Segments = 12; bm.LightEmission = 1; bm.LightInfluence = 0; bm.Color = ColorSequence.new(WARM)
			bm.Enabled = false; bm.Parent = hl
			table.insert(e.rays, { beam = bm, t0 = r[3] })
		end
		e.flare = flareAt(a0, 3.4, WARM, "LampFlare")
		local main = hl:FindFirstChild("Beam")
		if main then main.Brightness = 4.2; main.Range = 90; main.Angle = 50; main.Shadows = true end
		local spill = mk("SpotLight", nil); spill.Name = "Spill"; spill.Face = Enum.NormalId.Front; spill.Angle = 120; spill.Range = 26
		spill.Brightness = 1.1; spill.Color = WARM; spill.Shadows = false; spill.Enabled = false; spill.Parent = hl
		e.spill = spill
		table.insert(L.heads, e)
	end
	local back = -root.CFrame.LookVector
	for _, p in ipairs(v.brakeLights) do
		for _, sx in ipairs({ -0.4, 0.4 }) do
			local a = mk("Attachment", p); a.Name = "TailGlow"
			a.WorldPosition = (p.CFrame * CFrame.new(sx * p.Size.X, 0, 0)).Position + back * (math.min(p.Size.Z, 1.2) / 2 + 0.2)
			table.insert(L.tails, flareAt(a, 1.7, Color3.fromRGB(255, 40, 30), "TailFlare"))
		end
	end
	-- indicators: a visible amber glow and a little light at each corner
	local cf = root.CFrame
	local function corner(pos, side)
		local a = mk("Attachment", root); a.Name = "Indicator"; a.WorldPosition = pos
		local l = Instance.new("PointLight"); l.Color = Color3.fromRGB(255, 150, 30); l.Range = 9; l.Brightness = 3; l.Enabled = false; l.Parent = a
		table.insert(L.sigs, { light = l, flare = flareAt(a, 1.8, Color3.fromRGB(255, 158, 40), "IndicatorFlare"), side = side })
	end
	for _, h in ipairs(v.headLights) do
		corner((h.CFrame * CFrame.new(0, -0.5, -0.45)).Position, cf:PointToObjectSpace(h.Position).X < 0 and "left" or "right")
	end
	local rear = v.brakeLights[1]
	if rear then
		for _, sx in ipairs({ -1, 1 }) do
			local pos = (rear.CFrame * CFrame.new(sx * rear.Size.X * 0.44, 0, 0)).Position + back * (math.min(rear.Size.Z, 1.2) / 2 + 0.25)
			corner(pos, cf:PointToObjectSpace(pos).X < 0 and "left" or "right")
		end
	end
	for _, d in ipairs(model:GetDescendants()) do if d:IsA("BasePart") and d.Name == "Amber" then v.amberPart = d end end
	return L
end

------------------------------------------------------------------ engine audio (every car in earshot)
-- Each car plays its own engine sheet (catalog `sound`: i4 / i6t / v12, rbxfun-assets/sound/engines.mjs): 8 rpm steps x
-- on/off-load loops, equal-power crossfade between the nearest two, pitched to the exact rpm, load blended with the throttle,
-- with a slow random wander so a held rpm never sounds like a loop. On top (carfx sheet): turbo spool and blow-off,
-- overrun pops with a flame from the tailpipe, road roar with speed, tyre squeal, horn.
local stepCache = {}
local audio = {}
local FIRE = "rbxasset://textures/particles/fire_main.dds"
local function flameAt(att)
	local pe = Instance.new("ParticleEmitter"); pe.Name = "Backfire"; pe.Texture = FIRE
	pe.Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(150, 190, 255)), ColorSequenceKeypoint.new(0.25, Color3.fromRGB(255, 176, 70)), ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 90, 30)) })
	pe.LightEmission = 1; pe.LightInfluence = 0
	pe.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.55), NumberSequenceKeypoint.new(1, 0.08) })
	pe.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(1, 1) })
	pe.Lifetime = NumberRange.new(0.05, 0.11); pe.Speed = NumberRange.new(14, 24); pe.SpreadAngle = Vector2.new(9, 9)
	pe.EmissionDirection = Enum.NormalId.Back; pe.Rate = 0; pe.Parent = att
	local l = Instance.new("PointLight"); l.Name = "BackfireLight"; l.Color = Color3.fromRGB(255, 150, 70); l.Range = 9; l.Brightness = 4; l.Enabled = false; l.Parent = att
	return pe, l
end
local function audioFor(model)
	local a = audio[model]
	if a ~= nil then return a end
	local root = model.PrimaryPart
	local item = itemFor(model)
	local sheet = "car_" .. ((item and item.sound) or "v12")
	if not Bank.ids[sheet] then sheet = "car" end
	stepCache[sheet] = stepCache[sheet] or Bank.engineSteps(sheet)
	local spec = specFor(model)
	a = { sounds = {}, load = 0, rpm = 0, vol = 0, steps = stepCache[sheet], sheet = sheet, seed = math.random() * 100,
		peak = 0, popsLeft = 0, popAt = 0, boostPeak = 0, spec = spec, turbo = spec.engine.turbo ~= nil,
		popRpm = spec.engine.redline * 0.5, popMax = (item and item.sound == "i6t") and 6 or 4 }
	for _, st in ipairs(a.steps) do
		for _, nm in ipairs({ st.on, st.off }) do
			local snd = Bank.make(sheet, nm, root, { Volume = 0, RollOffMinDistance = 12, RollOffMaxDistance = 260 })
			if not snd then audio[model] = false; return false end
			local eq = Instance.new("EqualizerSoundEffect"); eq.Name = "Cabin"; eq.LowGain = 4; eq.MidGain = 0; eq.HighGain = -9; eq.Enabled = false; eq.Parent = snd
			a.sounds[nm] = snd
		end
	end
	a.skid = Bank.make("carfx", "skid", root, { Volume = 0 }) or Bank.make("car", "skid", root, { Volume = 0 })
	a.road = Bank.make("carfx", "road", root, { Volume = 0, RollOffMinDistance = 6, RollOffMaxDistance = 90 })
	if a.turbo then a.spool = Bank.make("carfx", "spool", root, { Volume = 0, RollOffMaxDistance = 140 }) end
	a.exhaust = root:FindFirstChild("Exhaust") or root
	if a.exhaust:IsA("Attachment") then a.flame, a.flash = flameAt(a.exhaust) end
	audio[model] = a
	model.AncestryChanged:Connect(function() if not model:IsDescendantOf(workspace) then audio[model] = nil end end)
	return a
end
local function loop(snd, vol, pitch)
	if not snd then return end
	snd.Volume = vol
	if pitch then snd.PlaybackSpeed = pitch end
	if vol > 0.004 then if not snd.IsPlaying then snd:Play() end elseif snd.IsPlaying then snd:Stop() end
end
local function updateAudio(model, dt, dist)
	local a = audioFor(model)
	if not a then return end
	local steps = a.steps
	local mine = model == car and role == "driver" and sim
	local rpm = mine and sim.rpm or (model:GetAttribute("RPM") or 0)
	local thr = mine and (sim.throttleOut or 0) or (model:GetAttribute("Throttle") or 0)
	local on = mine and sim.engine.on or model:GetAttribute("EngineOn") == true
	local boost = mine and (sim.boost or 0) or (model:GetAttribute("Boost") or 0)
	local root = model.PrimaryPart
	local v = vis[model]
	local spd = root.AssemblyLinearVelocity.Magnitude * (v and v.stud or STUD)
	local audible = dist < 280
	a.vol = approach(a.vol, (on and audible) and 1 or 0, 4, 3, dt)   -- fade in on start, out on stop
	a.load += (thr - a.load) * math.min(1, dt * 10)
	a.rpm += (rpm - a.rpm) * math.min(1, dt * 18)
	local r = math.max(a.rpm, 300)
	local i = 1
	while i < #steps and steps[i + 1].rpm < r do i += 1 end
	local lo, hi = steps[i], steps[math.min(i + 1, #steps)]
	local w = hi.rpm > lo.rpm and math.clamp((r - lo.rpm) / (hi.rpm - lo.rpm), 0, 1) or 0
	local wLo, wHi = math.cos(w * math.pi / 2), math.sin(w * math.pi / 2)    -- equal power: no dip between steps
	local inside = mine and settings.view == "cockpit"
	local master = a.vol * (inside and 0.85 or 1)
	if inside ~= a.inside then
		a.inside = inside
		for _, snd in pairs(a.sounds) do local eq = snd:FindFirstChild("Cabin"); if eq then eq.Enabled = inside end end
	end
	local t = os.clock()
	local wander = 1 + math.noise(t * 0.6, a.seed) * 0.012 + math.noise(t * 3.1, a.seed + 9) * 0.004
	for k, st in ipairs(steps) do
		local weight = (k == i and wLo) or (st == hi and hi ~= lo and wHi) or 0
		local pitch = math.clamp(r / st.rpm * wander, 0.5, 2)
		loop(a.sounds[st.on], weight * (0.28 + 0.72 * a.load) * master * 0.9, pitch)
		loop(a.sounds[st.off], weight * (1 - a.load) * master * 0.6, pitch)
	end
	-- overrun: lift off from load at high rpm and the exhaust crackles a few times
	a.peak = math.max(a.peak * (1 - dt * 1.5), thr)
	if on and thr < 0.08 and a.peak > 0.6 and rpm > a.popRpm and a.popsLeft == 0 then
		a.popsLeft = math.random(2, a.popMax); a.popAt = t + math.random() * 0.08; a.peak = 0
	end
	if thr > 0.3 then a.popsLeft = 0 end
	if a.popsLeft > 0 and t >= a.popAt and audible then
		a.popsLeft -= 1
		a.popAt = t + 0.05 + math.random() * 0.17
		Bank.play("carfx", "pop" .. math.random(1, 3), a.exhaust, (0.45 + math.random() * 0.45) * a.vol, 0.85 + math.random() * 0.3)
		if a.flame and math.random() < 0.7 then
			a.flame:Emit(math.random(3, 6))
			a.flash.Enabled = true
			task.delay(0.05, function() a.flash.Enabled = false end)
		end
	end
	-- turbo: spool whistle under boost, a blow-off sigh when you lift with pressure in the pipes
	if a.turbo then
		a.boostPeak = math.max(a.boostPeak * (1 - dt * 2), boost)
		loop(a.spool, master * boost * (0.15 + 0.3 * a.load), 0.75 + boost * 0.55 + math.clamp(r / a.spec.engine.redline, 0, 1) * 0.35)
		if thr < 0.15 and a.boostPeak > 0.45 and audible then
			Bank.play("carfx", "bov", root, 0.35 + 0.45 * a.boostPeak * a.vol, 0.95 + math.random() * 0.1)
			a.boostPeak = 0
		end
	end
	-- road roar with speed (whether or not the engine runs)
	loop(a.road, math.clamp(spd / 38, 0, 1) ^ 1.3 * 0.42 * (audible and 1 or 0), 0.8 + math.clamp(spd / 70, 0, 0.6))
	-- tyre squeal (own car from the sim, other cars from the replicated slip)
	if a.skid then
		local slip = 0
		if mine then for _, w2 in ipairs(sim.wheels) do if w2.contact then slip = math.max(slip, w2.slip) end end
		else slip = model:GetAttribute("Slip") or 0 end
		local sv = (spd > 3 and audible) and math.clamp((slip - 1.1) * 0.8, 0, 0.6) or 0
		a.skid.Volume += (sv - a.skid.Volume) * math.min(1, dt * 8)
		if a.skid.Volume > 0.01 and not a.skid.IsPlaying then a.skid:Play() elseif a.skid.Volume <= 0.01 and a.skid.IsPlaying then a.skid:Stop() end
	end
	-- horn (anyone's)
	local hornAt = model:GetAttribute("Horn")
	if hornAt and hornAt ~= a.horn then a.horn = hornAt; Bank.play("carfx", "horn", root, 0.8) end
end

------------------------------------------------------------------ cameras
local function cockpitCamera(dt)
	local root = car.PrimaryPart
	local eye = root:FindFirstChild("DriverEye")
	if not eye then return false end
	local STUD = sim and sim.stud or STUD
	local cf = root.CFrame
	local vel = root.AssemblyLinearVelocity
	local acc = lastVel and (vel - lastVel) / math.max(dt, 1 / 240) or Vector3.zero
	lastVel = vel
	local accL = cf:VectorToObjectSpace(acc) * STUD
	accL = Vector3.new(math.clamp(accL.X, -30, 30), math.clamp(accL.Y, -30, 30), math.clamp(accL.Z, -30, 30))
	accSmooth = accSmooth:Lerp(accL, math.min(1, dt * 9))
	-- the head is a mass on a spring: pushed back under power, forward under braking, out in corners
	local target = Vector3.new(-accSmooth.X * 0.0045, -accSmooth.Y * 0.0016, -accSmooth.Z * 0.0055)
	target = Vector3.new(math.clamp(target.X, -0.3, 0.3), math.clamp(target.Y, -0.15, 0.15), math.clamp(target.Z, -0.3, 0.3))
	local k = 140
	local c = 2 * 0.55 * math.sqrt(k)
	head.vel += ((target - head.pos) * k - head.vel * c) * dt
	head.pos += head.vel * dt
	head.roll += (math.clamp(-accSmooth.X * 0.0022, -0.035, 0.035) - head.roll) * math.min(1, dt * 4)
	head.pitch += (-accSmooth.Z * 0.0013 - head.pitch) * math.min(1, dt * 6)
	-- engine and road vibration
	local t = os.clock()
	local spec = sim and sim.spec
	local amp = 0
	if sim and sim.engine.on then amp = 0.0025 + 0.0075 * math.clamp(sim.rpm / spec.engine.redline, 0, 1) end
	local road = math.min(vel.Magnitude * STUD / 45, 1) * 0.006
	local vib = Vector3.new(math.noise(t * 38, 1.3) * amp + math.noise(t * 17, 7.1) * road, math.noise(t * 43, 4.2) * amp + math.noise(t * 19, 2.2) * road, 0)
	-- free look with the mouse; recentres when you let go; looks into the corner on its own
	local delta = UIS:GetMouseDelta()
	if delta.Magnitude > 0.5 then lookState.idle = 0 else lookState.idle += dt end
	lookState.yaw = math.clamp(lookState.yaw - delta.X * 0.0032, -2.4, 2.4)
	lookState.pitch = math.clamp(lookState.pitch - delta.Y * 0.0032, -0.75, 0.5)
	if lookState.idle > 2.5 then
		lookState.yaw += (0 - lookState.yaw) * math.min(1, dt * 1.1)
		lookState.pitch += (0 - lookState.pitch) * math.min(1, dt * 1.1)
	end
	local yawRate = cf:VectorToObjectSpace(root.AssemblyAngularVelocity).Y
	-- a subtle glance into the corner once moving (a big swing made the wheel seem to lean in the view)
	local moving = math.clamp((vel.Magnitude * STUD - 4) / 10, 0, 1)
	local apexT = math.clamp(yawRate * 0.06, -0.12, 0.12) * moving
	lookState.apex += (apexT - lookState.apex) * math.min(1, dt * 1.6)
	local backT = UIS:IsKeyDown(Enum.KeyCode.C) and math.pi or 0
	lookState.back += (backT - lookState.back) * math.min(1, dt * 10)
	local seat = CFrame.new(0, -0.24, 0.22) * CFrame.Angles(math.rad(-4), 0, 0)   -- head height, a touch behind the eye point (looks 4 deg down: road over the dash)
	camera.CFrame = cf * eye.CFrame * seat * CFrame.new(head.pos + vib)
		* CFrame.Angles(0, lookState.yaw + lookState.apex + lookState.back, 0) * CFrame.Angles(lookState.pitch + head.pitch, 0, head.roll)
	-- getting in: glide from where you were standing into the driver's eye (no cut)
	local g = os.clock() - (chase.glide or 0)
	if g < 0.55 and chase.startCF then
		local a = g / 0.55
		a = a * a * (3 - 2 * a)
		camera.CFrame = chase.startCF:Lerp(camera.CFrame, a)
	end
	camera.FieldOfView += ((settings.fov + math.min(vel.Magnitude * STUD * 0.05, 3)) - camera.FieldOfView) * math.min(1, dt * 3)
	UIS.MouseBehavior = Enum.MouseBehavior.LockCenter
	UIS.MouseIconEnabled = false
	setHeadHidden(true)          -- every frame: the default camera scripts keep un-hiding the character
	return true
end

local camParams = RaycastParams.new(); camParams.FilterType = Enum.RaycastFilterType.Exclude
local function chaseCamera(dt)
	local root = car.PrimaryPart
	local cf = root.CFrame
	local flat = Vector3.new(cf.LookVector.X, 0, cf.LookVector.Z)
	if flat.Magnitude < 0.1 then flat = Vector3.new(0, 0, -1) end
	local heading = math.atan2(-flat.X, -flat.Z)
	-- follow the direction of travel a little too, so a slide reads as a slide instead of the camera swinging with the nose
	local v = root.AssemblyLinearVelocity * Vector3.new(1, 0, 1)
	if v.Magnitude > 12 and v.Unit:Dot(flat.Unit) > 0.2 then
		heading = lerpAngle(heading, math.atan2(-v.X, -v.Z), 0.3 * math.clamp((v.Magnitude - 12) / 20, 0, 1))
	end
	chase.heading = chase.heading and lerpAngle(chase.heading, heading, math.min(1, dt * 4)) or heading
	local rmb = UIS:IsMouseButtonPressed(Enum.UserInputType.MouseButton2)
	UIS.MouseBehavior = rmb and Enum.MouseBehavior.LockCurrentPosition or Enum.MouseBehavior.Default
	UIS.MouseIconEnabled = not rmb
	if rmb then
		local d = UIS:GetMouseDelta()
		chase.orbit -= d.X * 0.006
		chase.pitch = math.clamp(chase.pitch + d.Y * 0.004, -0.1, 0.9)
		chase.idle = 0
	else
		chase.idle += dt
		if chase.idle > 1.2 then
			chase.orbit = lerpAngle(chase.orbit, 0, math.min(1, dt * 1.6))
			chase.pitch += (0.15 - chase.pitch) * math.min(1, dt * 2)
		end
	end
	if UIS:IsKeyDown(Enum.KeyCode.C) then chase.orbit = lerpAngle(chase.orbit, math.pi, math.min(1, dt * 10)) end
	local spd = root.AssemblyLinearVelocity.Magnitude * (sim and sim.stud or STUD)
	local dist = 25 + math.min(spd * 0.07, 7)
	local yaw = chase.heading + chase.orbit
	local focus = root.Position + Vector3.new(0, 3.2, 0) + flat * 3
	local dir = Vector3.new(math.sin(yaw) * math.cos(chase.pitch), math.sin(chase.pitch), math.cos(yaw) * math.cos(chase.pitch))
	local want = focus + dir * dist
	camParams.FilterDescendantsInstances = { car, player.Character }
	local hit = workspace:Raycast(focus, want - focus, camParams)
	if hit then want = hit.Position - dir * 0.6 end
	chase.pos = chase.pos and chase.pos:Lerp(want, math.min(1, dt * ((os.clock() - (chase.glide or 0)) < 1.2 and 5 or 14))) or want
	camera.CFrame = CFrame.lookAt(chase.pos, focus)
	camera.FieldOfView += ((60 + math.min(spd * 0.12, 8)) - camera.FieldOfView) * math.min(1, dt * 3)
	if hiddenHead then setHeadHidden(false) end
	fpHide()
end

RunService:BindToRenderStep("RBXDriveCamera", Enum.RenderPriority.Camera.Value + 2, function(dt)
	if role == "driver" and car and car.PrimaryPart then
		readInput(dt)
		camera.CameraType = Enum.CameraType.Scriptable
		local cockpit = settings.view == "cockpit" and cockpitCamera(dt)
		if not cockpit then chaseCamera(dt) end
		-- cluster (hidden in the cockpit when the car has its own gauges)
		panel.Visible = false
		needles.rpm += (sim.rpm / 1000 - needles.rpm) * math.min(1, dt * 16)
		needles.speed += (math.abs(sim.fwdSpeed) * MPH - needles.speed) * math.min(1, dt * 10)
		needles.fuel += ((car:GetAttribute("Fuel") or 1) - needles.fuel) * math.min(1, dt * 2)
		updateMini(needles.speed, sim.rpm, sim.spec.engine.redline, sim.spec.engine.limiter, sim.gear, needles.fuel, sim.pendingGear ~= nil, inp.handbrake > 0)
		updatePlate(needles.speed, sim.rpm, sim.spec.engine.limiter, sim.gear, sim.pendingGear ~= nil, needles.fuel, car)
		if dash then
			dash.update({ rpm = sim.rpm, mph = math.abs(sim.fwdSpeed) * MPH, fuel = car:GetAttribute("Fuel") or 1,
				temp = sim.engine.on and math.clamp(0.42 + 0.12 * sim.rpm / sim.spec.engine.redline, 0, 1) or 0.15, gear = sim.gear,
				signal = settings.signal, beam = car:GetAttribute("Lights") == true, handbrake = inp.handbrake > 0,
				engine = sim.engine.on, odo = 48210 + trip }, dt)
		end
		updateUnit(dt, sim.engine.on or (sim.engine.cranking or 0) > 0)
		gearText.Text = sim.gear == -1 and "R" or sim.gear == 0 and (sim.pendingGear and "·" or "N") or tostring(sim.gear)
		odo.Text = string.format("%05.1f", trip % 1000)
		lamps.oil.set(not sim.engine.on)
		lamps.brake.set(inp.handbrake > 0)
		lamps.lights.set(car:GetAttribute("Lights") == true)
		lamps.clutch.set(settings.clutchAssist)
		if os.clock() > msgUntil then msg.Text = "" end
		-- upside down?
		if car.PrimaryPart.CFrame.UpVector.Y < 0.3 then
			upsideTime += dt
			if upsideTime > 2 then say("Press R to right the car.", 0.5) end
		else
			upsideTime = 0
		end
	end
	-- every car in range
	local camPos = camera.CFrame.Position
	for _, m in ipairs(CS:GetTagged("RBXCar")) do
		if m:IsDescendantOf(workspace) then
			updateCar(m, dt, camPos)
			local root = m.PrimaryPart
			if root then updateAudio(m, dt, (root.Position - camPos).Magnitude) end
		end
	end
end)

print("[DriveClient] ready")
