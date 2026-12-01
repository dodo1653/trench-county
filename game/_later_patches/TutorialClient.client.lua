-- StarterPlayerScripts.TutorialClient (2026-10-24, user: a guide for beginners after the intro, "a UI popping up
-- aesthetically telling you what to do exactly"). Draws ServerScriptService.Tutorial's steps as one card in the top HUD
-- cards' manner (smoked glass, hairline edge, BuilderSans): "Getting started  n / 9", a thin gold progress line, a title,
-- a plain sentence on exactly what to do, the key to press, and Next / Finish on the cards that wait for the player.
-- The swap button glows while a step needs it. A finished step shows a tick before the next one slides in.
-- Left side under the top bar; while the trading terminal / PC is open it moves to the bottom left, out of the way of
-- the buy / sell panel. Enter = Next. "Skip tutorial" ends it for good.
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UIS = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local player = Players.LocalPlayer
local pg = player:WaitForChild("PlayerGui")
local remote = RS:WaitForChild("GameEvents"):WaitForChild("Tutorial", 60)
if not remote then return end

local BS = "rbxasset://fonts/families/BuilderSans.json"
local BOLD = Font.new(BS, Enum.FontWeight.Bold)
local SEMI = Font.new(BS, Enum.FontWeight.SemiBold)
local MED = Font.new(BS, Enum.FontWeight.Medium)
local GLASS = Color3.fromRGB(12, 13, 16)
local INK = Color3.fromRGB(242, 242, 238)
local BODY = Color3.fromRGB(196, 200, 207)
local DIM = Color3.fromRGB(128, 134, 142)
local GOLD = Color3.fromRGB(236, 206, 128)
local GREEN = Color3.fromRGB(122, 206, 150)
local W = 340

-- what each step says (the server decides which step you are on)
local STEPS = {
	{ title = "Welcome to Trench County",
		body = "You start with $250 cash. You grow it by trading memecoins, then spend it around town. This guide walks you through your first trade, one step at a time.",
		button = "Let's go" },
	{ title = "Get some ROL",
		body = "Coins are bought with ROL, the town's crypto, not with cash. Click the glowing swap button between CASH and ROLANA, then swap about $100 into ROL.",
		glow = "swap" },
	{ title = "Open the market",
		body = "Press T to open the trading app on your phone. Want the big screen? Sit at any PC here in the cafe and press E.",
		keys = { { "T", "Trading app" }, { "E", "at a PC" } } },
	{ title = "Pick a coin",
		body = "Every row is a coin. Click one to open its chart. Coins marked pump.fun are real launches happening right now; TC coins were made by players here." },
	{ title = "Buy a little",
		body = "Choose a small amount (0.1 ROL is plenty for a first try) and press Buy. That coin is now in your bag." },
	{ title = "Sell it",
		body = "Prices move fast: your bag is worth more when the chart goes up and less when it drops. Press Sell (100% sells all of it) to cash out. Selling locks in your profit, or stops a loss." },
	{ title = "Back to cash",
		body = "ROL is for trading. To spend your winnings in town, swap ROL back into $ with the same swap button.",
		glow = "swap", button = "Next" },
	{ title = "Short on money?",
		body = "Clock in as a barista at the chalkboard by the counter, or sweep litter outside for the council. Each job pays $25, and you can trade it from there.",
		button = "Next" },
	{ title = "Spend it",
		body = "Cars at VELLANO, guns at Liberty Arms, suits at Greys, a house on the hill. Press M for the map to find them. Good luck in the trenches.",
		keys = { { "M", "Map" } }, button = "Finish" },
}

local function new(class, props, parent)
	local o = Instance.new(class)
	for k, v in pairs(props) do o[k] = v end
	if parent then o.Parent = parent end
	return o
end

local gui = new("ScreenGui", { Name = "TCTutorial", ResetOnSpawn = false, IgnoreGuiInset = false, DisplayOrder = 70, Enabled = false }, pg)
local holder = new("Frame", { Name = "Holder", BackgroundTransparency = 1, Size = UDim2.fromOffset(W, 10), AutomaticSize = Enum.AutomaticSize.Y,
	Position = UDim2.new(0, 24, 0, 96) }, gui)
local scale = new("UIScale", { Scale = 1 }, holder)
local card = new("CanvasGroup", { Name = "Card", BackgroundColor3 = GLASS, BackgroundTransparency = 0.1, BorderSizePixel = 0,
	Size = UDim2.new(1, 0, 0, 10), AutomaticSize = Enum.AutomaticSize.Y, GroupTransparency = 1 }, holder)
new("UICorner", { CornerRadius = UDim.new(0, 10) }, card)
new("UIStroke", { Color = Color3.new(1, 1, 1), Transparency = 0.88, Thickness = 1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, card)
new("UIPadding", { PaddingLeft = UDim.new(0, 18), PaddingRight = UDim.new(0, 18), PaddingTop = UDim.new(0, 14), PaddingBottom = UDim.new(0, 14) }, card)
new("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 8) }, card)

local head = new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 14), LayoutOrder = 1 }, card)
local kicker = new("TextLabel", { BackgroundTransparency = 1, Size = UDim2.new(1, -60, 1, 0), FontFace = BOLD, TextSize = 11, TextColor3 = DIM,
	TextXAlignment = Enum.TextXAlignment.Left, Text = "GETTING STARTED" }, head)
local count = new("TextLabel", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 0), Size = UDim2.new(0, 60, 1, 0),
	FontFace = SEMI, TextSize = 12, TextColor3 = DIM, TextXAlignment = Enum.TextXAlignment.Right, Text = "" }, head)
local track = new("Frame", { BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.9, BorderSizePixel = 0, Size = UDim2.new(1, 0, 0, 2), LayoutOrder = 2 }, card)
local fill = new("Frame", { BackgroundColor3 = GOLD, BorderSizePixel = 0, Size = UDim2.new(0, 0, 1, 0) }, track)
local titleRow = new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 26), LayoutOrder = 3 }, card)
local title = new("TextLabel", { BackgroundTransparency = 1, Size = UDim2.new(1, -30, 1, 0), FontFace = BOLD, TextSize = 21, TextColor3 = INK,
	TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Text = "" }, titleRow)
local tick = new("Frame", { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, 0, 0.5, 0), Size = UDim2.fromOffset(22, 22), BackgroundColor3 = GREEN,
	BackgroundTransparency = 1, BorderSizePixel = 0 }, titleRow)
new("UICorner", { CornerRadius = UDim.new(1, 0) }, tick)
local tickMark = new("TextLabel", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), FontFace = BOLD, TextSize = 14, TextColor3 = GLASS,
	TextTransparency = 1, Text = "\u{2713}" }, tick)
local body = new("TextLabel", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 10), AutomaticSize = Enum.AutomaticSize.Y, FontFace = MED, TextSize = 15,
	TextColor3 = BODY, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, LineHeight = 1.12,
	Text = "", LayoutOrder = 4 }, card)
local keysRow = new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 28), LayoutOrder = 5, Visible = false }, card)
new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 14), VerticalAlignment = Enum.VerticalAlignment.Center,
	SortOrder = Enum.SortOrder.LayoutOrder }, keysRow)
local foot = new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 34), LayoutOrder = 6 }, card)
local skip = new("TextButton", { BackgroundTransparency = 1, AutoButtonColor = false, Size = UDim2.new(0, 110, 1, 0), FontFace = MED, TextSize = 13,
	TextColor3 = DIM, TextXAlignment = Enum.TextXAlignment.Left, Text = "Skip tutorial" }, foot)
skip:SetAttribute("BloxSfxBound", true)
local nextBtn = new("TextButton", { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, 0, 0.5, 0), Size = UDim2.fromOffset(120, 32), AutoButtonColor = false,
	BackgroundColor3 = INK, BorderSizePixel = 0, FontFace = BOLD, TextSize = 15, TextColor3 = GLASS, Text = "Next", Visible = false }, foot)
new("UICorner", { CornerRadius = UDim.new(1, 0) }, nextBtn)
nextBtn:SetAttribute("BloxSfxBound", true)
local waiting = new("TextLabel", { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, 0, 0.5, 0), Size = UDim2.fromOffset(150, 20), BackgroundTransparency = 1,
	FontFace = SEMI, TextSize = 12, TextColor3 = GOLD, TextXAlignment = Enum.TextXAlignment.Right, Text = "Waiting for you", Visible = false }, foot)

local function keycap(parent, key, label, order)
	local f = new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(0, 0, 1, 0), AutomaticSize = Enum.AutomaticSize.X, LayoutOrder = order }, parent)
	new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 7), VerticalAlignment = Enum.VerticalAlignment.Center }, f)
	local cap = new("TextLabel", { BackgroundColor3 = INK, BorderSizePixel = 0, Size = UDim2.fromOffset(math.max(26, #key * 11 + 12), 26), FontFace = BOLD,
		TextSize = 14, TextColor3 = GLASS, Text = key }, f)
	new("UICorner", { CornerRadius = UDim.new(0, 5) }, cap)
	new("TextLabel", { BackgroundTransparency = 1, Size = UDim2.new(0, 0, 0, 26), AutomaticSize = Enum.AutomaticSize.X, FontFace = SEMI, TextSize = 14,
		TextColor3 = BODY, Text = label }, f)
end

-- the glow round a HUD element the step points at
local ring = new("Frame", { Name = "Glow", BackgroundTransparency = 1, Visible = false, AnchorPoint = Vector2.new(0.5, 0.5), ZIndex = 5 }, gui)
new("UICorner", { CornerRadius = UDim.new(1, 0) }, ring)
local ringStroke = new("UIStroke", { Color = GOLD, Thickness = 2, Transparency = 0.1 }, ring)
local function glowTarget(which)
	if which == "swap" then
		local hud = pg:FindFirstChild("BloxHud")
		local b = hud and hud:FindFirstChild("SwapBtn")
		if b and b.Visible and hud.Enabled and b.AbsoluteSize.X > 0 then return b end
	end
	return nil
end

-- ------------------------------------------------------------------ state
local current, total, finished = nil, #STEPS, false
local glowWhich = nil
local function setVisible(on)
	if on and not gui.Enabled then
		gui.Enabled = true
		card.GroupTransparency = 1
		TweenService:Create(card, TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { GroupTransparency = 0 }):Play()
	elseif not on and gui.Enabled then
		gui.Enabled = false
	end
end
local function fillStep(n)
	local s = STEPS[n]
	if not s then return end
	count.Text = ("%d / %d"):format(n, total)
	title.Text = s.title
	body.Text = s.body
	for _, c in ipairs(keysRow:GetChildren()) do if c:IsA("Frame") then c:Destroy() end end
	keysRow.Visible = s.keys ~= nil
	for i, k in ipairs(s.keys or {}) do keycap(keysRow, k[1], k[2], i) end
	nextBtn.Visible = s.button ~= nil
	nextBtn.Text = s.button or "Next"
	waiting.Visible = s.button == nil
	glowWhich = s.glow
	TweenService:Create(fill, TweenInfo.new(0.5, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { Size = UDim2.new((n - 1) / total, 0, 1, 0) }):Play()
end
local busy = 0
local function show(n)
	busy += 1
	local my = busy
	if current and n > current and STEPS[current] and not STEPS[current].button then
		-- you did it: a tick, the bar moves on, then the next card
		tick.BackgroundTransparency = 0; tickMark.TextTransparency = 0
		tick.Size = UDim2.fromOffset(10, 10)
		TweenService:Create(tick, TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Size = UDim2.fromOffset(22, 22) }):Play()
		TweenService:Create(fill, TweenInfo.new(0.5, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { Size = UDim2.new(current / total, 0, 1, 0) }):Play()
		waiting.Text = "Done"; waiting.TextColor3 = GREEN
		task.wait(1.1)
		if my ~= busy then return end
	end
	TweenService:Create(card, TweenInfo.new(0.18), { GroupTransparency = 1 }):Play()
	task.wait(0.18)
	if my ~= busy then return end
	tick.BackgroundTransparency = 1; tickMark.TextTransparency = 1
	waiting.Text = "Waiting for you"; waiting.TextColor3 = GOLD
	current = n
	fillStep(n)
	TweenService:Create(card, TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { GroupTransparency = 0 }):Play()
end
local function finish()
	finished = true
	busy += 1
	glowWhich = nil
	ring.Visible = false
	TweenService:Create(card, TweenInfo.new(0.3), { GroupTransparency = 1 }):Play()
	task.delay(0.35, function() gui.Enabled = false end)
end

remote.OnClientEvent:Connect(function(msg)
	if type(msg) ~= "table" then return end
	if msg.done then finish() return end
	if type(msg.step) ~= "number" then return end
	total = msg.total or total
	finished = false
	setVisible(true)
	if msg.step ~= current then task.spawn(show, msg.step) end
end)

local function ack()
	if finished or not current or not STEPS[current] or not STEPS[current].button then return end
	nextBtn.Active = false
	remote:FireServer("ack")
	task.delay(0.5, function() nextBtn.Active = true end)
end
nextBtn.MouseButton1Click:Connect(ack)
nextBtn.MouseEnter:Connect(function() TweenService:Create(nextBtn, TweenInfo.new(0.12), { BackgroundColor3 = GOLD }):Play() end)
nextBtn.MouseLeave:Connect(function() TweenService:Create(nextBtn, TweenInfo.new(0.15), { BackgroundColor3 = INK }):Play() end)
skip.MouseEnter:Connect(function() skip.TextColor3 = BODY end)
skip.MouseLeave:Connect(function() skip.TextColor3 = DIM end)
skip.MouseButton1Click:Connect(function() remote:FireServer("skip"); finish() end)
UIS.InputBegan:Connect(function(io, gp)
	if gp or UIS:GetFocusedTextBox() then return end
	if io.KeyCode == Enum.KeyCode.Return or io.KeyCode == Enum.KeyCode.KeypadEnter then ack() end
end)

-- ------------------------------------------------------------------ where it sits, when it shows, the glow
RunService.RenderStepped:Connect(function()
	if finished or not current then return end
	local vp = workspace.CurrentCamera.ViewportSize
	scale.Scale = math.clamp(vp.Y / 1080, 0.72, 1.25)
	local hud = pg:FindFirstChild("BloxHud")
	local term = pg:FindFirstChild("PulseTerminal")
	local os_ = pg:FindFirstChild("TrenchOS")
	local welcome = pg:FindFirstChild("Welcome")
	local big = (term and term.Enabled) or (os_ and os_.Enabled)
	local on = (big or (hud and hud.Enabled)) and not (welcome and welcome.Enabled)
	gui.Enabled = on == true
	if not on then ring.Visible = false return end
	-- on foot: left, under the top bar; at the terminal / PC: bottom left, clear of the buy / sell panel
	if big then
		holder.AnchorPoint = Vector2.new(0, 1)
		holder.Position = UDim2.new(0, 24, 1, -24)
	else
		holder.AnchorPoint = Vector2.new(0, 0)
		holder.Position = UDim2.new(0, 24, 0, math.floor(vp.Y * 0.12))
	end
	local target = glowWhich and glowTarget(glowWhich)
	if target and not big then
		local pad = 14
		local sz = target.AbsoluteSize + Vector2.new(pad, pad)
		ring.Size = UDim2.fromOffset(sz.X, sz.Y)
		ring.Position = UDim2.fromOffset(target.AbsolutePosition.X + target.AbsoluteSize.X / 2, target.AbsolutePosition.Y + target.AbsoluteSize.Y / 2)
		local t = os.clock() * 3
		ringStroke.Transparency = 0.15 + 0.45 * (0.5 + 0.5 * math.sin(t))
		ringStroke.Thickness = 2 + (0.5 + 0.5 * math.sin(t))
		ring.Visible = true
	else
		ring.Visible = false
	end
end)

-- ask for the current step until the server has answered (a slow save load can start it after our first ask)
task.spawn(function()
	for _ = 1, 40 do
		if current or finished then return end
		remote:FireServer("ready")
		task.wait(3)
	end
end)
