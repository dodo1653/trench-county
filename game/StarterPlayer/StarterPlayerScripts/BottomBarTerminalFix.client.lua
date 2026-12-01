-- Bottom-left key hints: [B] Phone over [T] Terminal (restyles BloxHud.BottomActionBar, which Client builds).
-- 2026-10-20 (user): the gold icon tiles became plain key letters stacked above each other, Harrison County style:
-- a small dark keycap with the letter, the action written next to it. The rows are still Client's own buttons,
-- so a click does what it always did; B (CellPhone) and T (here) do the same from the keyboard.
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local WHITE = Color3.fromRGB(236, 236, 238)
local DIM = Color3.fromRGB(222, 222, 226)
local CAP = Color3.fromRGB(12, 12, 14)
local BOLD = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Bold)
local MED = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.SemiBold)
local KEY, ROW, GAP = 26, 30, 6

local function findBar()
	local hud = playerGui:FindFirstChild("BloxHud")
	return hud and hud:FindFirstChild("BottomActionBar")
end
local bar = findBar()
local t0 = os.clock()
while not bar and os.clock() - t0 < 30 do task.wait(0.25); bar = findBar() end
if not bar then return end

-- find the two buttons by their original glyphs (before we blank them)
local termBtn, phoneBtn
for _, child in ipairs(bar:GetChildren()) do
	if child:IsA("TextButton") then
		if child.Text == "$" then termBtn = child elseif child.Text == "\u{260E}" then phoneBtn = child end
	end
end
if not termBtn or not phoneBtn then return end

-- T opens / closes the terminal on foot (in a car T is traction control, at a PC the terminal is already up)
-- (Client's own tile handler checks a termGui local that is declared further down its file, so it never opens
-- anything: the terminal is opened here, with Client's animated open / close when they exist)
local function toggleTerminal()
	local term = playerGui:FindFirstChild("PulseTerminal")
	if not term then return end
	if term.Enabled then
		if _G.bloxfunCloseTerminal then _G.bloxfunCloseTerminal() else term.Enabled = false end
	else
		if _G.bloxfunOpenTerminal then _G.bloxfunOpenTerminal() else term.Enabled = true end
		local events = game:GetService("ReplicatedStorage"):FindFirstChild("GameEvents")
		local getMkt = events and events:FindFirstChild("GetMarketData")
		if getMkt and getMkt:IsA("RemoteFunction") then task.spawn(function() pcall(function() getMkt:InvokeServer() end) end) end
	end
end
termBtn.MouseButton1Click:Connect(toggleTerminal)
UserInputService.InputBegan:Connect(function(input, gp)
	if gp or input.KeyCode ~= Enum.KeyCode.T then return end
	if UserInputService:GetFocusedTextBox() then return end
	local ch = player.Character
	local hum = ch and ch:FindFirstChildOfClass("Humanoid")
	if hum and hum.SeatPart then return end
	if player:GetAttribute("CarryingNozzle") then return end
	-- 2026-10-21 (user): at a PC T still closes the terminal; standing in the world it opens the trading app on the
	-- phone instead of the public terminal (the old HUD tiles are hidden now, so their visibility no longer gates it)
	local term = playerGui:FindFirstChild("PulseTerminal")
	if term and term.Enabled then toggleTerminal() return end
	local w = playerGui:FindFirstChild("Welcome")
	if w and w.Enabled then return end
	if _G.bloxfunPhoneOpenApp then _G.bloxfunPhoneOpenApp("bloxfun") end
end)

-- the bar becomes an invisible holder in the bottom-left corner, above the health panel
for _, c in ipairs(bar:GetChildren()) do
	if c:IsA("UIListLayout") or c:IsA("UIGridLayout") or c:IsA("UIStroke") or c:IsA("UIGradient") or c:IsA("UICorner") or (c:IsA("ImageLabel") and c.Name == "Shadow") then c:Destroy() end
end
bar.AnchorPoint = Vector2.new(0, 1)
bar.Position = UDim2.new(0, 22, 1, -88)   -- flush with the health panel's left edge
bar.Size = UDim2.fromOffset(150, ROW * 2 + GAP)
bar.BackgroundTransparency = 1

local function styleRow(btn, y, key, caption)
	btn.Text = ""
	btn.AnchorPoint = Vector2.new(0, 0)
	btn.Position = UDim2.fromOffset(0, y)
	btn.Size = UDim2.fromOffset(150, ROW)
	btn.BackgroundTransparency = 1
	btn.AutoButtonColor = false
	-- Client's own hover handler lowers the transparency: the row has no box, so hold it at 1
	btn:GetPropertyChangedSignal("BackgroundTransparency"):Connect(function()
		if btn.BackgroundTransparency ~= 1 then btn.BackgroundTransparency = 1 end
	end)
	for _, c in ipairs(btn:GetChildren()) do
		if c:IsA("UICorner") or c:IsA("UIStroke") or c:IsA("UIGradient") or c:IsA("ImageLabel") or c:IsA("TextLabel") or c:IsA("Frame") then c:Destroy() end
	end
	local cap = Instance.new("Frame")
	cap.Name = "Keycap"; cap.AnchorPoint = Vector2.new(0, 0.5); cap.Position = UDim2.new(0, 0, 0.5, 0)
	cap.Size = UDim2.fromOffset(KEY, KEY); cap.BackgroundColor3 = CAP; cap.BackgroundTransparency = 0.25
	cap.Parent = btn
	local cc = Instance.new("UICorner"); cc.CornerRadius = UDim.new(0, 4); cc.Parent = cap
	local cs = Instance.new("UIStroke"); cs.Color = WHITE; cs.Thickness = 1; cs.Transparency = 0.55
	cs.ApplyStrokeMode = Enum.ApplyStrokeMode.Border; cs.Parent = cap
	local letter = Instance.new("TextLabel")
	letter.Name = "Key"; letter.BackgroundTransparency = 1; letter.Size = UDim2.fromScale(1, 1)
	letter.Text = key; letter.FontFace = BOLD; letter.TextSize = 15; letter.TextColor3 = WHITE; letter.Parent = cap
	local lbl = Instance.new("TextLabel")
	lbl.Name = "Caption"; lbl.BackgroundTransparency = 1; lbl.AnchorPoint = Vector2.new(0, 0.5)
	lbl.Position = UDim2.new(0, KEY + 9, 0.5, 0); lbl.Size = UDim2.new(1, -(KEY + 9), 1, 0)
	lbl.TextXAlignment = Enum.TextXAlignment.Left
	lbl.Text = caption; lbl.FontFace = MED; lbl.TextSize = 16; lbl.TextColor3 = DIM
	lbl.TextStrokeColor3 = Color3.new(0, 0, 0); lbl.TextStrokeTransparency = 0.45
	lbl.Parent = btn
	local tw = TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	btn.MouseEnter:Connect(function()
		TweenService:Create(cs, tw, { Transparency = 0.15 }):Play()
		TweenService:Create(cap, tw, { BackgroundTransparency = 0.15 }):Play()
		TweenService:Create(lbl, tw, { TextColor3 = WHITE }):Play()
	end)
	btn.MouseLeave:Connect(function()
		TweenService:Create(cs, tw, { Transparency = 0.55 }):Play()
		TweenService:Create(cap, tw, { BackgroundTransparency = 0.25 }):Play()
		TweenService:Create(lbl, tw, { TextColor3 = DIM }):Play()
	end)
end
styleRow(phoneBtn, 0, "B", "Phone")
styleRow(termBtn, ROW + GAP, "T", "Terminal")
-- (the STYLE tile was removed 2026-10-18: accessories are put on / taken off at Greys)

-- Client may re-add a layout later: keep the rows where we put them
bar.ChildAdded:Connect(function(child)
	if child:IsA("UIListLayout") or child:IsA("UIGridLayout") then task.defer(function() child:Destroy() end) end
end)
