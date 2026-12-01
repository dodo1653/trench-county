-- KeyHints (StarterPlayerScripts, 2026-10-21, user: "make sure the controls are displayed like this for everything,
-- same HUD style", a Harrison County capture): one key list for the whole game, bottom right, right-aligned:
-- plain white words with a soft shadow, a white keycap after each ("Map [M]", "Mouse Lock [CTRL]", "Sprint [SHIFT]").
-- On foot it lists the on-foot keys; in a car the driving keys (DriveClient's own list is off). It sits above the ammo
-- panel while you're armed and hides while the phone, the terminal or the welcome screen / intro is up.
-- The old left-hand "[B] Phone / [T] Terminal" rows (Client's BottomActionBar, restyled by BottomBarTerminalFix) are
-- hidden: the Phone and Terminal rows here are clickable and do the same.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local player = Players.LocalPlayer
local pg = player:WaitForChild("PlayerGui")

local FOOT = {
	{ "Map", "M", click = "map" },
	{ "Phone", "B", click = "phone" },
	{ "Trading", "T", click = "terminal" },
	{ "Drop Cash", "G" },
	{ "Mouse Lock", "CTRL" },
	{ "Sprint", "SHIFT" },
}
local CAR = {
	{ "Map", "M", click = "map" },
	{ "Engine", "I" },
	{ "Headlights", "L" },
	{ "Shift Up", "E" },
	{ "Shift Down", "Q" },
	{ "Clutch", "SHIFT" },
	{ "Handbrake", "SPACE" },
	{ "Indicators", "Z", "X" },
	{ "Hazards", "B" },
	{ "Cruise", "U" },
	{ "Horn", "H" },
	{ "Lock", "O" },
	{ "Camera", "V" },
	{ "Exit Vehicle", "F" },
}

local ROW, CAP, GAP = 30, 30, 8

local gui = Instance.new("ScreenGui")
gui.Name = "KeyHints"; gui.ResetOnSpawn = false; gui.IgnoreGuiInset = true; gui.DisplayOrder = 6
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.Parent = pg

local stack = Instance.new("Frame")
stack.Name = "Stack"; stack.AnchorPoint = Vector2.new(1, 1); stack.Position = UDim2.new(1, -12, 1, -12)
stack.Size = UDim2.fromOffset(260, 0); stack.AutomaticSize = Enum.AutomaticSize.Y; stack.BackgroundTransparency = 1
stack.Parent = gui
local scale = Instance.new("UIScale"); scale.Parent = stack
local lay = Instance.new("UIListLayout")
lay.HorizontalAlignment = Enum.HorizontalAlignment.Right; lay.VerticalAlignment = Enum.VerticalAlignment.Bottom
lay.Padding = UDim.new(0, GAP); lay.SortOrder = Enum.SortOrder.LayoutOrder; lay.Parent = stack

local function keycap(parent, text, order)
	local wide = #text > 1
	local k = Instance.new("TextLabel")
	k.Name = "Key"; k.LayoutOrder = order
	k.Size = UDim2.fromOffset(wide and math.max(CAP, 12 + #text * 8) or CAP, CAP)
	k.BackgroundColor3 = Color3.fromRGB(250, 250, 250); k.BorderSizePixel = 0
	k.Font = Enum.Font.SourceSansBold; k.TextSize = wide and 13 or 21; k.TextColor3 = Color3.fromRGB(20, 20, 22)
	k.Text = text
	k.Parent = parent
	local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, 4); c.Parent = k
	local s = Instance.new("UIStroke"); s.Color = Color3.fromRGB(0, 0, 0); s.Transparency = 0.35; s.Thickness = 1.5
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border; s.Parent = k
	return k
end

local function click(what)
	if what == "map" then
		if _G.TCMapOpen then _G.TCMapOpen() end
	elseif what == "phone" then
		if _G.bloxfunTogglePhone then _G.bloxfunTogglePhone() end
	elseif what == "terminal" then
		if _G.bloxfunPhoneOpenApp then _G.bloxfunPhoneOpenApp("bloxfun") end   -- the trading app on the phone
	end
end

local current
local function build(list)
	if current == list then return end
	current = list
	for _, c in ipairs(stack:GetChildren()) do if c:IsA("GuiObject") then c:Destroy() end end
	for i, row in ipairs(list) do
		local r = Instance.new(row.click and "TextButton" or "Frame")
		r.Name = row[1]; r.LayoutOrder = i; r.BackgroundTransparency = 1; r.Size = UDim2.fromOffset(260, ROW)
		if r:IsA("TextButton") then
			r.Text = ""; r.AutoButtonColor = false
			r.Activated:Connect(function() click(row.click) end)
		end
		r.Parent = stack
		local h = Instance.new("UIListLayout")
		h.FillDirection = Enum.FillDirection.Horizontal; h.HorizontalAlignment = Enum.HorizontalAlignment.Right
		h.VerticalAlignment = Enum.VerticalAlignment.Center; h.Padding = UDim.new(0, 6); h.SortOrder = Enum.SortOrder.LayoutOrder
		h.Parent = r
		local lab = Instance.new("TextLabel")
		lab.Name = "Label"; lab.LayoutOrder = 1; lab.BackgroundTransparency = 1
		lab.AutomaticSize = Enum.AutomaticSize.X; lab.Size = UDim2.fromOffset(0, ROW)
		lab.Font = Enum.Font.SourceSans; lab.TextSize = 22; lab.TextColor3 = Color3.fromRGB(255, 255, 255)
		lab.TextStrokeColor3 = Color3.new(0, 0, 0); lab.TextStrokeTransparency = 0.72
		lab.Text = row[1] .. " "; lab.TextXAlignment = Enum.TextXAlignment.Right
		lab.Parent = r
		for j = 2, #row do keycap(r, row[j], j) end
		if row.click then
			r.MouseEnter:Connect(function() lab.TextColor3 = Color3.fromRGB(255, 226, 150) end)
			r.MouseLeave:Connect(function() lab.TextColor3 = Color3.fromRGB(255, 255, 255) end)
		end
	end
	-- a soft fade in when the list changes (on foot <-> car)
	for _, r in ipairs(stack:GetChildren()) do
		local lab = r:FindFirstChild("Label")
		if lab then
			lab.TextTransparency = 1
			TweenService:Create(lab, TweenInfo.new(0.35, Enum.EasingStyle.Quad), { TextTransparency = 0 }):Play()
		end
	end
end

local function inCar()
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local seat = hum and hum.SeatPart
	if not seat then return false end
	local m = seat:FindFirstAncestorOfClass("Model")
	while m and not m:GetAttribute("CarId") do m = m:FindFirstAncestorOfClass("Model") end
	return m ~= nil and seat.Name ~= "ChairSeat"
end

local function blocked()
	local w = pg:FindFirstChild("Welcome")
	if w and w.Enabled then return true end
	local term = pg:FindFirstChild("PulseTerminal")
	if term and term.Enabled then return true end
	local phone = pg:FindFirstChild("CellPhone")
	if phone and phone:GetAttribute("Open") then return true end
	local hud = pg:FindFirstChild("BloxHud")
	if hud and not hud.Enabled then return true end   -- cut-scenes / welcome hide the HUD
	return false
end

local acc = 0
RunService.Heartbeat:Connect(function(dt)
	acc += dt
	if acc < 0.15 then return end
	acc = 0
	local cam = workspace.CurrentCamera
	local vp = cam and cam.ViewportSize or Vector2.new(1920, 1080)
	scale.Scale = math.clamp(math.min(vp.X / 1920, vp.Y / 1080) * 1.05, 0.7, 1.1)
	local car = inCar()
	build(car and CAR or FOOT)
	-- on foot with a gun out, sit above the ammo panel
	local lift = 12
	local combat = pg:FindFirstChild("CombatHud")
	if not car and combat then
		for _, f in ipairs(combat:GetChildren()) do
			if f:IsA("Frame") and f.Visible and f.AnchorPoint == Vector2.new(1, 1) and f.AbsolutePosition.X > vp.X * 0.6 and f.AbsolutePosition.Y > vp.Y * 0.7 then
				lift = math.max(lift, (vp.Y - f.AbsolutePosition.Y) + 12)   -- UIScale does not scale the stack's own position
			end
		end
	end
	stack.Position = UDim2.new(1, -12, 1, -lift)
	stack.Visible = not blocked()
	-- the old left-hand hint rows are replaced by these
	local hud = pg:FindFirstChild("BloxHud")
	local bar = hud and hud:FindFirstChild("BottomActionBar")
	if bar and bar.Visible then bar.Visible = false end
end)
