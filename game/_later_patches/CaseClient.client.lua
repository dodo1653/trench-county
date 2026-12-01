-- CaseClient: the cash in your briefcase. Hold the case (hotbar) and click to open it: the case opens in your hands for
-- everyone to see and a small ledger card lets you put cash in or take it out. Click again, put the case away, press
-- Escape or the x to close.
-- Server: LuxuryService (GameEvents.CaseCash: state / open / put / take).
-- 2026-10-19 restyle (user: the dark rounded card read as generic): a printed ledger slip on heavy stock, the same family
-- as the gunsmith card, the garage card and the fuel ticket: ink rules, serif type, the amount written on a line,
-- quick amounts as ink links, two stamped buttons.
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local UIS = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local player = Players.LocalPlayer
local CaseCash = RS:WaitForChild("GameEvents"):WaitForChild("CaseCash")

local STOCK = Color3.fromRGB(226, 218, 200)
local STOCK_DK = Color3.fromRGB(206, 196, 174)
local INK = Color3.fromRGB(38, 32, 28)
local INK_SOFT = Color3.fromRGB(104, 94, 82)
local RED = Color3.fromRGB(132, 36, 28)
local GREEN_INK = Color3.fromRGB(46, 74, 52)
local F_HEAD = Font.fromEnum(Enum.Font.Antique)
local F_BODY = Font.fromEnum(Enum.Font.Garamond)
local F_ITAL = Font.new("rbxasset://fonts/families/Guru.json", Enum.FontWeight.Regular, Enum.FontStyle.Italic)
local F_BODY_B = Font.new("rbxasset://fonts/families/Merriweather.json", Enum.FontWeight.Bold)
local W, H = 360, 250

local function new(class, props, parent)
	local o = Instance.new(class)
	for k, v in pairs(props) do o[k] = v end
	o.Parent = parent
	return o
end
local function money(n)
	local s = tostring(math.floor(n or 0)):reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", "")
	return "$" .. s
end
local function text(parent, str, font, size, color, pos, sz, xa)
	return new("TextLabel", { BackgroundTransparency = 1, Text = str, FontFace = font, TextSize = size, TextColor3 = color, Position = pos, Size = sz,
		TextXAlignment = xa or Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd }, parent)
end
local function rule(parent, y, inset, alpha)
	return new("Frame", { BackgroundColor3 = INK, BorderSizePixel = 0, Position = UDim2.fromOffset(inset or 20, y), Size = UDim2.new(1, -(inset or 20) * 2, 0, 1),
		BackgroundTransparency = alpha or 0.3 }, parent)
end
local function stamp(parent, label, color, pos, size)
	local b = new("TextButton", { AutoButtonColor = false, BackgroundTransparency = 1, Text = label, FontFace = F_HEAD, TextSize = 17, TextColor3 = color,
		Position = pos, Size = size }, parent)
	local s = new("UIStroke", { Color = color, Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, b)
	local inner = new("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(3, 3), Size = UDim2.new(1, -6, 1, -6) }, b)
	new("UIStroke", { Color = color, Thickness = 0.8, Transparency = 0.35 }, inner)
	b.MouseEnter:Connect(function() s.Thickness = 3 end)
	b.MouseLeave:Connect(function() s.Thickness = 2 end)
	return b
end

-- ---------------------------------------------------------------- the slip
local gui = new("ScreenGui", { Name = "CaseCash", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 30, Enabled = false }, player:WaitForChild("PlayerGui"))
local card = new("Frame", { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -36, 0.55, 0), Size = UDim2.fromOffset(W, H),
	BackgroundColor3 = STOCK, BorderSizePixel = 0 }, gui)
local scale = new("UIScale", {}, card)
local function rescale()
	local vp = workspace.CurrentCamera.ViewportSize
	scale.Scale = math.clamp(math.min(vp.X / 1500, vp.Y / 860) * 1.35, 0.85, 1.3)   -- readable on small windows
end
rescale(); workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(rescale)
new("UIGradient", { Rotation = 90, Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, STOCK), ColorSequenceKeypoint.new(0.75, STOCK), ColorSequenceKeypoint.new(1, STOCK_DK) }) }, card)
for i, inset in ipairs({ 7, 10 }) do
	local f = new("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(inset, inset), Size = UDim2.new(1, -inset * 2, 1, -inset * 2) }, card)
	new("UIStroke", { Color = INK, Thickness = i == 1 and 1.3 or 0.6, Transparency = 0.1 }, f)
end
text(card, "CASH LEDGER", F_HEAD, 13, INK_SOFT, UDim2.fromOffset(20, 16), UDim2.fromOffset(200, 16))
local title = text(card, "", F_BODY_B, 19, INK, UDim2.fromOffset(20, 32), UDim2.new(1, -70, 0, 24))
local closeX = new("TextButton", { Name = "CloseX", Text = "\u{00D7}", FontFace = F_BODY, TextSize = 28, TextColor3 = INK, BackgroundTransparency = 1, AutoButtonColor = false,
	AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -14, 0, 10), Size = UDim2.fromOffset(28, 28), ZIndex = 5 }, card)
closeX.MouseEnter:Connect(function() closeX.TextColor3 = RED end)
closeX.MouseLeave:Connect(function() closeX.TextColor3 = INK end)
rule(card, 62)

-- what is inside, and how full the case is (a ruled gauge with ink ticks)
local inside = text(card, "", F_BODY, 16, INK, UDim2.fromOffset(20, 70), UDim2.new(1, -40, 0, 20))
local gauge = new("Frame", { BackgroundColor3 = STOCK_DK, BorderSizePixel = 0, Position = UDim2.fromOffset(20, 94), Size = UDim2.new(1, -40, 0, 8) }, card)
new("UIStroke", { Color = INK, Thickness = 1, Transparency = 0.15 }, gauge)
local fill = new("Frame", { BackgroundColor3 = GREEN_INK, BorderSizePixel = 0, Size = UDim2.fromScale(0, 1) }, gauge)
for k = 1, 9 do
	new("Frame", { BackgroundColor3 = INK, BackgroundTransparency = 0.55, BorderSizePixel = 0, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(k / 10, 1),
		Size = UDim2.new(0, 1, 0.5, 0), ZIndex = 2 }, gauge)
end

-- the amount, written on a line
text(card, "Amount", F_ITAL, 14, INK_SOFT, UDim2.fromOffset(20, 114), UDim2.fromOffset(80, 18))
local box = new("TextBox", { BackgroundTransparency = 1, Position = UDim2.fromOffset(88, 110), Size = UDim2.new(1, -108, 0, 26), Text = "", PlaceholderText = "$ 0",
	PlaceholderColor3 = INK_SOFT, FontFace = F_BODY_B, TextSize = 19, TextColor3 = INK, ClearTextOnFocus = false, TextXAlignment = Enum.TextXAlignment.Left }, card)
local boxLine = new("Frame", { BackgroundColor3 = INK, BorderSizePixel = 0, Position = UDim2.fromOffset(88, 136), Size = UDim2.new(1, -108, 0, 1), BackgroundTransparency = 0.2 }, card)
box.Focused:Connect(function() boxLine.BackgroundColor3 = RED end)
box.FocusLost:Connect(function() boxLine.BackgroundColor3 = INK end)
-- quick amounts as ink links
local quick = {}
local qx = 88
for _, q in ipairs({ { "10,000", 10000 }, { "100,000", 100000 }, { "All", "all" } }) do
	local b = new("TextButton", { AutoButtonColor = false, BackgroundTransparency = 1, Text = q[1], FontFace = F_BODY, TextSize = 15, TextColor3 = INK_SOFT,
		Position = UDim2.fromOffset(qx, 142), Size = UDim2.fromOffset(q[1] == "All" and 30 or 64, 18), TextXAlignment = Enum.TextXAlignment.Left }, card)
	local u = new("Frame", { BackgroundColor3 = INK_SOFT, BorderSizePixel = 0, Position = UDim2.new(0, 0, 1, -1), Size = UDim2.new(0, 0, 0, 1) }, b)
	b.MouseEnter:Connect(function() b.TextColor3 = RED; u.BackgroundColor3 = RED; u.Size = UDim2.new(0, b.TextBounds.X, 0, 1) end)
	b.MouseLeave:Connect(function() b.TextColor3 = INK_SOFT; u.Size = UDim2.new(0, 0, 0, 1) end)
	quick[#quick + 1] = { b = b, v = q[2] }
	qx += (q[1] == "All" and 30 or 64) + 14
end
local putBtn = stamp(card, "PUT IN", RED, UDim2.fromOffset(20, 178), UDim2.new(0.5, -26, 0, 38))
local takeBtn = stamp(card, "TAKE OUT", INK, UDim2.new(0.5, 6, 0, 178), UDim2.new(0.5, -26, 0, 38))
local status = text(card, "", F_ITAL, 14, RED, UDim2.new(0, 20, 1, -30), UDim2.new(1, -40, 0, 16))
local wallet = text(card, "", F_BODY, 14, INK_SOFT, UDim2.new(0, 20, 1, -30), UDim2.new(1, -40, 0, 16), Enum.TextXAlignment.Right)

-- ---------------------------------------------------------------- state
local st = { cash = 0, cap = 0, dollars = 0, name = "" }
local function render()
	title.Text = st.name ~= "" and st.name or "Your case"
	inside.Text = string.format("Inside  %s   of   %s", money(st.cash), money(st.cap))
	wallet.Text = "Wallet  " .. money(st.dollars)
	TweenService:Create(fill, TweenInfo.new(0.35, Enum.EasingStyle.Quint), { Size = UDim2.fromScale(st.cap > 0 and math.clamp(st.cash / st.cap, 0, 1) or 0, 1) }):Play()
end
local function amount(which)
	local t = box.Text:gsub("[^%d]", "")
	if box.Text:lower():find("all") then return which == "put" and math.max(0, math.min(st.dollars, st.cap - st.cash)) or st.cash end
	return tonumber(t) or 0
end
local busy = false
local function act(which)
	if busy then return end
	busy = true
	status.Text = ""
	local res = CaseCash:InvokeServer(which, amount(which))
	busy = false
	if res and res.ok then st = res; render(); box.Text = "" elseif res then status.Text = res.err or "" end
end
putBtn.MouseButton1Click:Connect(function() act("put") end)
takeBtn.MouseButton1Click:Connect(function() act("take") end)
for _, q in ipairs(quick) do
	q.b.MouseButton1Click:Connect(function() box.Text = q.v == "all" and "All" or money(q.v) end)
end

local open = false
local seq = 0   -- every open / close bumps it, so a slow "open" reply can't re-show a card that was closed meanwhile
local function setOpen(v)
	if not v then
		seq += 1
		local was = open or gui.Enabled
		open = false
		gui.Enabled = false   -- closing always closes, whatever state we thought we were in
		if was then task.spawn(function() CaseCash:InvokeServer("open", false) end) end
		return
	end
	if open then return end
	open = true
	seq += 1
	local mine = seq
	do
		local res = CaseCash:InvokeServer("open", true)
		if mine ~= seq then return end
		if not res or not res.ok then open = false; return end
		st = res; render()
		status.Text = ""
		gui.Enabled = true
		card.Position = UDim2.new(1, 420, 0.55, 0)
		TweenService:Create(card, TweenInfo.new(0.28, Enum.EasingStyle.Quint), { Position = UDim2.new(1, -36, 0.55, 0) }):Play()
	end
end
closeX.Activated:Connect(function() setOpen(false) end)

-- the case tool: click to open / close; putting it away closes
-- a plain table: a weak one loses Instance keys when Luau collects the proxy, so the tool got hooked again on every
-- equip and one click toggled the card twice (open, close, then the slow open reply re-showed it: the stuck card)
local hooked = {}
local lastClick = 0
local function hookTool(t)
	if hooked[t] or not t:IsA("Tool") or not t:GetAttribute("CaseId") then return end
	hooked[t] = true
	t.Destroying:Connect(function() hooked[t] = nil end)
	t.ToolTip = t.Name .. "  ·  click to open"
	t.Activated:Connect(function()
		if os.clock() - lastClick < 0.25 then return end
		lastClick = os.clock()
		setOpen(not (open or gui.Enabled))
	end)
	t.Unequipped:Connect(function() setOpen(false) end)
end
local function watch(container)
	if not container then return end
	for _, c in ipairs(container:GetChildren()) do hookTool(c) end
	container.ChildAdded:Connect(hookTool)
end
player.CharacterAdded:Connect(function(c) open = false; gui.Enabled = false; watch(c); watch(player:WaitForChild("Backpack")) end)
if player.Character then watch(player.Character) end
watch(player:WaitForChild("Backpack"))
UIS.InputBegan:Connect(function(input)
	if (open or gui.Enabled) and input.KeyCode == Enum.KeyCode.Escape then setOpen(false) end
end)
