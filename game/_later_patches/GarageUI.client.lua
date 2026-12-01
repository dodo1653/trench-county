-- GarageUI: Halloran Garage's little work card (the Liberty Arms printed-card style, smaller): the car's condition
-- with one Repair button priced by the damage, and a respray section (body / wheels / calipers) with a swatch book and
-- a custom hue + shade strip. Picking a colour previews it on the car (locally) until you pay or leave.
-- It opens by itself when you stop your own car inside the workshop (and closes when you drive off), or from the
-- "Service" prompts (GameEvents.GarageOpen) on foot. Talks to GameEvents.GarageAction (GarageService).
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local CS = game:GetService("CollectionService")
local player = Players.LocalPlayer
local GameEvents = RS:WaitForChild("GameEvents")
local Action = GameEvents:WaitForChild("GarageAction")
local OpenEv = GameEvents:WaitForChild("GarageOpen")

local STOCK = Color3.fromRGB(226, 218, 200)
local STOCK_DK = Color3.fromRGB(206, 196, 174)
local INK = Color3.fromRGB(38, 32, 28)
local INK_SOFT = Color3.fromRGB(104, 94, 82)
local RED = Color3.fromRGB(132, 36, 28)
local F_HEAD = Font.fromEnum(Enum.Font.Antique)
local F_BODY = Font.fromEnum(Enum.Font.Garamond)
local F_BODY_B = Font.new("rbxasset://fonts/families/Merriweather.json", Enum.FontWeight.Bold)
local LOOKS = { paint = { Paint = true }, rim = { Rim = true }, caliper = { Caliper = true } }
local PART_NAME = { paint = "Body", rim = "Wheels", caliper = "Calipers" }
local W, H = 440, 372

local function new(class, props, parent)
	local o = Instance.new(class)
	for k, v in pairs(props) do o[k] = v end
	o.Parent = parent
	return o
end
local function text(parent, str, font, size, color, pos, sz, xa)
	return new("TextLabel", { BackgroundTransparency = 1, Text = str, FontFace = font, TextSize = size, TextColor3 = color, Position = pos, Size = sz,
		TextXAlignment = xa or Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd }, parent)
end
local function money(n)
	local s = tostring(math.floor(n)):reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", "")
	return "$" .. s
end
local function stampButton(parent, pos, size)
	local b = new("TextButton", { AutoButtonColor = false, BackgroundTransparency = 1, Text = "", FontFace = F_HEAD, TextSize = 16, TextColor3 = RED,
		Position = pos, Size = size }, parent)
	local s = new("UIStroke", { Color = RED, Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, b)
	b.MouseEnter:Connect(function() s.Thickness = 3 end)
	b.MouseLeave:Connect(function() s.Thickness = 2 end)
	return b
end
local function rule(parent, y)
	new("Frame", { BackgroundColor3 = INK, BorderSizePixel = 0, Position = UDim2.fromOffset(22, y), Size = UDim2.new(1, -44, 0, 1), BackgroundTransparency = 0.3 }, parent)
end

-- ---------------------------------------------------------------- the card
local gui = new("ScreenGui", { Name = "HalloranGarage", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 40, Enabled = false }, player:WaitForChild("PlayerGui"))
local card = new("CanvasGroup", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, 0), Size = UDim2.fromOffset(W, H),
	BackgroundColor3 = STOCK, BorderSizePixel = 0 }, gui)
local scale = new("UIScale", {}, card)
local function rescale()
	local vp = workspace.CurrentCamera.ViewportSize
	scale.Scale = math.clamp(math.min(vp.X / 1500, vp.Y / 860), 0.6, 1.05)
end
rescale(); workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(rescale)
-- the paper (its own frame: a UIGradient on the CanvasGroup itself would tint everything on the card)
local paper = new("Frame", { Name = "Paper", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0, ZIndex = 0 }, card)
new("UIGradient", { Rotation = 90, Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, STOCK), ColorSequenceKeypoint.new(0.7, STOCK), ColorSequenceKeypoint.new(1, STOCK_DK) }) }, paper)
for i, inset in ipairs({ 8, 11 }) do
	local f = new("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(inset, inset), Size = UDim2.new(1, -inset * 2, 1, -inset * 2) }, card)
	new("UIStroke", { Color = INK, Thickness = i == 1 and 1.4 or 0.7, Transparency = 0.1 }, f)
end
text(card, "HALLORAN GARAGE", F_HEAD, 22, INK, UDim2.fromOffset(22, 18), UDim2.fromOffset(280, 26))
local carLine = text(card, "", F_BODY, 15, INK_SOFT, UDim2.fromOffset(23, 43), UDim2.fromOffset(250, 18))
local cash = text(card, "", F_BODY_B, 12, INK, UDim2.new(1, -196, 0, 22), UDim2.fromOffset(150, 16), Enum.TextXAlignment.Right)
local close = new("TextButton", { Text = "×", FontFace = F_BODY, TextSize = 24, TextColor3 = INK, BackgroundTransparency = 1,
	Position = UDim2.new(1, -42, 0, 14), Size = UDim2.fromOffset(24, 24) }, card)
rule(card, 66)
local body = new("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(22, 74), Size = UDim2.new(1, -44, 1, -96) }, card)
local empty = text(card, "", F_BODY, 16, INK, UDim2.fromOffset(24, 84), UDim2.new(1, -48, 0, 60))
empty.TextWrapped = true; empty.TextYAlignment = Enum.TextYAlignment.Top

-- condition + repair
text(body, "Condition", F_BODY, 15, INK, UDim2.fromOffset(0, 0), UDim2.fromOffset(74, 18))
local segs = {}
for k = 1, 16 do
	segs[k] = new("Frame", { BorderSizePixel = 0, BackgroundColor3 = INK, Position = UDim2.fromOffset(78 + (k - 1) * 14, 4), Size = UDim2.fromOffset(10, 10) }, body)
end
local condVal = text(body, "", F_BODY_B, 13, INK, UDim2.new(1, -56, 0, 0), UDim2.fromOffset(56, 18), Enum.TextXAlignment.Right)
local faults = text(body, "", F_BODY, 14, INK_SOFT, UDim2.fromOffset(0, 22), UDim2.new(1, 0, 0, 18))
local repairBtn = stampButton(body, UDim2.fromOffset(0, 46), UDim2.new(1, 0, 0, 28))
new("Frame", { BackgroundColor3 = INK, BorderSizePixel = 0, Position = UDim2.fromOffset(0, 86), Size = UDim2.new(1, 0, 0, 1), BackgroundTransparency = 0.3 }, body)

-- respray
text(body, "Respray", F_HEAD, 16, INK, UDim2.fromOffset(0, 92), UDim2.fromOffset(90, 20))
local partBtns = {}
for i, which in ipairs({ "paint", "rim", "caliper" }) do
	local b = new("TextButton", { AutoButtonColor = false, BackgroundTransparency = 1, Text = PART_NAME[which], FontFace = F_BODY, TextSize = 15, TextColor3 = INK,
		Position = UDim2.fromOffset(110 + (i - 1) * 78, 92), Size = UDim2.fromOffset(72, 20), TextXAlignment = Enum.TextXAlignment.Left }, body)
	local u = new("Frame", { BackgroundColor3 = RED, BorderSizePixel = 0, Position = UDim2.new(0, 0, 1, -1), Size = UDim2.new(0, 0, 0, 2) }, b)
	partBtns[which] = { b = b, u = u }
end
local book = new("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 118), Size = UDim2.new(1, 0, 0, 46) }, body)
local swName = text(body, "", F_BODY, 14, INK, UDim2.fromOffset(0, 168), UDim2.fromOffset(200, 18))
local hueBar = new("TextButton", { AutoButtonColor = false, Text = "", BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0, Position = UDim2.fromOffset(0, 190), Size = UDim2.new(1, 0, 0, 10) }, body)
do
	local ks = {}
	for i = 0, 6 do table.insert(ks, ColorSequenceKeypoint.new(i / 6, Color3.fromHSV((i / 6) % 1, 0.75, 0.7))) end
	new("UIGradient", { Color = ColorSequence.new(ks) }, hueBar)
	new("UIStroke", { Color = INK, Thickness = 1, Transparency = 0.3 }, hueBar)
end
local shadeBar = new("TextButton", { AutoButtonColor = false, Text = "", BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0, Position = UDim2.fromOffset(0, 206), Size = UDim2.new(1, 0, 0, 10) }, body)
local shadeGrad = new("UIGradient", {}, shadeBar)
new("UIStroke", { Color = INK, Thickness = 1, Transparency = 0.3 }, shadeBar)
local hueMark = new("Frame", { BackgroundColor3 = INK, BorderSizePixel = 0, AnchorPoint = Vector2.new(0.5, 0), Size = UDim2.fromOffset(2, 16), Position = UDim2.fromOffset(0, -3) }, hueBar)
local shadeMark = new("Frame", { BackgroundColor3 = INK, BorderSizePixel = 0, AnchorPoint = Vector2.new(0.5, 0), Size = UDim2.fromOffset(2, 16), Position = UDim2.fromOffset(0, -3) }, shadeBar)
local paintBtn = stampButton(body, UDim2.fromOffset(0, 226), UDim2.new(1, 0, 0, 28))
local note = text(card, "", F_BODY, 13, RED, UDim2.new(0, 24, 1, -26), UDim2.new(1, -48, 0, 16))

-- ---------------------------------------------------------------- state
local st, part, pick, hue, shade = nil, "paint", nil, 0.02, 0.5
local orig, swBtns = {}, {}

local function partsOf(which)
	local out = {}
	local car = st and st.car
	if not car or not car.Parent then return out end
	for _, p in ipairs(car:GetDescendants()) do
		if p:IsA("BasePart") and LOOKS[which][p:GetAttribute("Look")] then table.insert(out, p) end
	end
	return out
end
local function tint(which, c)
	for _, p in ipairs(partsOf(which)) do
		local sa = p:FindFirstChildOfClass("SurfaceAppearance")
		if sa then sa.Color = c else p.Color = c end
	end
end
local function revertPreview() for which, c in pairs(orig) do tint(which, c) end end
local function c3(rgb) return Color3.fromRGB(rgb[1], rgb[2], rgb[3]) end
local function shadeOf(h, s)
	local base = Color3.fromHSV(h, 0.78, 0.72)
	if s < 0.5 then return Color3.new(0.04, 0.04, 0.045):Lerp(base, s / 0.5) end
	return base:Lerp(Color3.new(0.92, 0.91, 0.88), (s - 0.5) / 0.5)
end
local function strips()
	shadeGrad.Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.new(0.04, 0.04, 0.045)), ColorSequenceKeypoint.new(0.5, Color3.fromHSV(hue, 0.78, 0.72)),
		ColorSequenceKeypoint.new(1, Color3.new(0.92, 0.91, 0.88)) })
	hueMark.Position = UDim2.new(hue, 0, 0, -3); shadeMark.Position = UDim2.new(shade, 0, 0, -3)
end

local function renderBook()
	for _, b in ipairs(swBtns) do b:Destroy() end
	swBtns = {}
	local list = st and st.swatches and st.swatches[part] or {}
	for i, sw in ipairs(list) do
		local col, row = (i - 1) % 10, math.floor((i - 1) / 10)
		local b = new("TextButton", { AutoButtonColor = false, Text = "", BackgroundColor3 = Color3.fromRGB(sw[2], sw[3], sw[4]), BorderSizePixel = 0,
			Position = UDim2.fromOffset(col * 39.6, row * 24), Size = UDim2.fromOffset(34, 19) }, book)
		local s = new("UIStroke", { Color = INK, Thickness = 1, Transparency = 0.2 }, b)
		b.MouseButton1Click:Connect(function()
			pick = { name = sw[1], rgb = { sw[2], sw[3], sw[4] } }
			tint(part, c3(pick.rgb))
			for _, o in ipairs(swBtns) do local os = o:FindFirstChildOfClass("UIStroke"); os.Color = INK; os.Thickness = 1 end
			s.Color = RED; s.Thickness = 2.5
			swName.Text = pick.name
			note.Text = "Preview only. Click Apply to keep it."; paintBtn.TextTransparency = 0
		end)
		table.insert(swBtns, b)
	end
end

local function refresh()
	cash.Text = money(st and st.dollars or 0)
	note.Text = ""
	if not st or not st.ok then
		body.Visible = false; empty.Visible = true
		empty.Text = (st and st.err or "Drive your car into the workshop first.")
		carLine.Text = ""
		return
	end
	body.Visible = true; empty.Visible = false
	carLine.Text = st.carName
	local h = math.clamp(st.health or 1, 0, 1)
	local n = math.floor(h * 16 + 0.5)
	for k, sgm in ipairs(segs) do sgm.BackgroundTransparency = k <= n and 0.1 or 0.82 end
	condVal.Text = string.format("%d %%", math.floor(h * 100 + 0.5))
	local f = {}
	if h < 0.995 then table.insert(f, string.format("bodywork %d %% gone", math.floor((1 - h) * 100 + 0.5))) end
	if #(st.blown or {}) > 0 then table.insert(f, #st.blown .. (#st.blown == 1 and " flat tyre" or " flat tyres")) end
	if (st.marks or 0) > 0 then table.insert(f, st.marks .. " bullet holes") end
	if st.burning then table.insert(f, "on fire") end
	faults.Text = #f > 0 and table.concat(f, "  ·  ") or "Sound. Nothing needs doing."
	faults.TextColor3 = st.burning and RED or INK_SOFT
	if st.wrecked then repairBtn.Text = "BEYOND REPAIR"
	elseif (st.repairCost or 0) <= 0 then repairBtn.Text = "NOTHING TO FIX"
	else repairBtn.Text = "REPAIR  " .. money(st.repairCost) end
	for which, b in pairs(partBtns) do
		b.b.Visible = st.has and st.has[which] == true
		b.b.FontFace = which == part and F_BODY_B or F_BODY
		b.u.Size = which == part and UDim2.new(1, -8, 0, 2) or UDim2.new(0, 0, 0, 2)
	end
	paintBtn.Text = "APPLY  " .. string.upper(PART_NAME[part]) .. "  " .. money(st.prices and st.prices[part] or 0)
	paintBtn.TextTransparency = pick and 0 or 0.45
end

local function setPart(which)
	if st and st.has and not st.has[which] then return end
	if orig[part] then tint(part, orig[part]) end
	part, pick = which, nil
	swName.Text = ""
	renderBook(); refresh()
end
for which, b in pairs(partBtns) do b.b.MouseButton1Click:Connect(function() setPart(which) end) end

local dragging
local function fromStrip(bar, x) return math.clamp((x - bar.AbsolutePosition.X) / math.max(1, bar.AbsoluteSize.X), 0, 1) end
local function applyCustom()
	strips()
	local c = shadeOf(hue, shade)
	pick = { name = "Mixed to order", rgb = { math.floor(c.R * 255 + 0.5), math.floor(c.G * 255 + 0.5), math.floor(c.B * 255 + 0.5) } }
	swName.Text = pick.name
	note.Text = "Preview only. Click Apply to keep it."; paintBtn.TextTransparency = 0
	for _, o in ipairs(swBtns) do local os = o:FindFirstChildOfClass("UIStroke"); os.Color = INK; os.Thickness = 1 end
	tint(part, c)
end
for _, bar in ipairs({ hueBar, shadeBar }) do
	bar.InputBegan:Connect(function(io)
		if io.UserInputType == Enum.UserInputType.MouseButton1 or io.UserInputType == Enum.UserInputType.Touch then
			dragging = bar
			if bar == hueBar then hue = fromStrip(bar, io.Position.X) else shade = fromStrip(bar, io.Position.X) end
			applyCustom()
		end
	end)
end
UIS.InputChanged:Connect(function(io)
	if dragging and (io.UserInputType == Enum.UserInputType.MouseMovement or io.UserInputType == Enum.UserInputType.Touch) then
		if dragging == hueBar then hue = fromStrip(dragging, io.Position.X) else shade = fromStrip(dragging, io.Position.X) end
		applyCustom()
	end
end)
UIS.InputEnded:Connect(function(io)
	if io.UserInputType == Enum.UserInputType.MouseButton1 or io.UserInputType == Enum.UserInputType.Touch then dragging = nil end
end)

local function takeState(res)
	st = res
	orig = {}
	if st and st.ok and st.finish then for which, rgb in pairs(st.finish) do orig[which] = c3(rgb) end end
	if st and st.ok and st.has and not st.has[part] then part = "paint" end
	renderBook(); refresh()
end

local busy = false
repairBtn.MouseButton1Click:Connect(function()
	if busy or not st or not st.ok or st.wrecked or (st.repairCost or 0) <= 0 then return end
	busy = true
	local res = Action:InvokeServer("repair")
	busy = false
	if res and res.ok then takeState(res.state); note.Text = "Done. Good as she was."
	elseif res then note.Text = res.err or "" end
end)
paintBtn.MouseButton1Click:Connect(function()
	if busy or not st or not st.ok then return end
	if not pick then note.Text = "Pick a colour, then click Apply."; return end
	busy = true
	local from, to, which = orig[part], c3(pick.rgb), part
	local res = Action:InvokeServer("paint", part, pick.rgb)
	busy = false
	if res and res.ok then
		if from then                       -- the new coat goes on over a second and a half
			local v = Instance.new("Color3Value"); v.Value = from
			v.Changed:Connect(function(c) tint(which, c) end)
			local tw = TweenService:Create(v, TweenInfo.new(1.6, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), { Value = to })
			tw.Completed:Connect(function() tint(which, to); v:Destroy() end)
			tw:Play()
		end
		takeState(res.state)
		pick = nil; swName.Text = ""; paintBtn.TextTransparency = 0.45
		note.Text = "Fresh coat on."
	elseif res then note.Text = res.err or "" end
end)

-- ---------------------------------------------------------------- open / close
local openAt, openCar
local closing = false
local function hide()
	if not gui.Enabled or closing then return end
	closing = true
	revertPreview()
	if openCar then task.spawn(function() Action:InvokeServer("lift", false) end) end   -- down off the lift
	openCar = nil
	-- fades away (un-applied colours have already come off the car)
	local t = TweenService:Create(card, TweenInfo.new(0.4, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { GroupTransparency = 1, Position = UDim2.new(0.5, 0, 0.52, 0) })
	t.Completed:Connect(function() if closing then gui.Enabled = false; closing = false end end)
	t:Play()
end
local function open()
	local res = Action:InvokeServer("state")
	pick = nil; swName.Text = ""; hue, shade = 0.02, 0.5; strips()
	takeState(res)
	openCar = res and res.ok and res.car or nil
	if gui.Enabled and not closing then return end
	if openCar then task.spawn(function() Action:InvokeServer("lift", true) end) end   -- up on the lift while you choose
	closing = false
	gui.Enabled = true
	card.Position = UDim2.new(0.5, 0, 0.53, 0); card.GroupTransparency = 1   -- pops up in the middle
	TweenService:Create(card, TweenInfo.new(0.35, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { Position = UDim2.new(0.5, 0, 0.5, 0), GroupTransparency = 0 }):Play()
	local hrp = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	openAt = hrp and hrp.Position
end
close.MouseButton1Click:Connect(hide)
UIS.InputBegan:Connect(function(input)
	if gui.Enabled and input.KeyCode == Enum.KeyCode.Escape then hide() end
end)
OpenEv.OnClientEvent:Connect(open)

-- drive in and stop: the card comes up by itself (once per visit), and goes when the car leaves
local function inWorkshop(pos)
	for _, z in ipairs(CS:GetTagged("GarageBay")) do
		local rel = z.CFrame:PointToObjectSpace(pos)
		if math.abs(rel.X) <= z.Size.X / 2 and math.abs(rel.Y) <= z.Size.Y / 2 + 8 and math.abs(rel.Z) <= z.Size.Z / 2 then return true end
	end
	return false
end
local visited, acc = nil, 0
RunService.Heartbeat:Connect(function(dt)
	acc += dt
	if acc < 0.25 then return end
	acc = 0
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	local seat = hum and hum.SeatPart
	local car = seat and seat.Name == "DriverSeat" and seat:FindFirstAncestorOfClass("Model")
	while car and car.Parent ~= workspace do car = car.Parent:FindFirstAncestorOfClass("Model") end
	if car and car:GetAttribute("Owner") == player.UserId and inWorkshop(car:GetPivot().Position) then
		local speed = seat.AssemblyLinearVelocity.Magnitude
		if speed < 1.5 and visited ~= car and not gui.Enabled then visited = car; open() end
	else
		if visited and gui.Enabled and openCar == visited then hide() end
		visited = nil
	end
end)
RunService.RenderStepped:Connect(function()
	if not gui.Enabled then return end
	-- on foot: walk away and the card goes back on the hook (un-bought colours come off)
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if hum and hum.SeatPart then return end
	local hrp = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if openAt and hrp and ((hrp.Position - openAt).Magnitude > 24 or (not inWorkshop(hrp.Position) and (hrp.Position - openAt).Magnitude > 10)) then hide() end
end)
