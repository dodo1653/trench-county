-- PulseChatClient (2026-10-20, user): the public "Trench Chat" in the Pulse terminal, docked as a slim column on the
-- left of the window (no tab; the boards make room for it), closable down to a thin strip. In the terminal's own palette (navy panels, blue accent, gold for your own name),
-- no emoji. Server: ServerScriptService.PulseChat (filtered, rate limited, every server).
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local StarterGui = game:GetService("StarterGui")
local player = Players.LocalPlayer
local pg = player:WaitForChild("PlayerGui")
local events = RS:WaitForChild("GameEvents")
local Chat = events:WaitForChild("PulseChat", 30)
local History = events:WaitForChild("PulseChatHistory", 30)
if not Chat or not History then return end

local term = pg:WaitForChild("PulseTerminal", 60)
local win = term and term:WaitForChild("Terminal", 30)
local tabBar = win and win:WaitForChild("TabBar", 30)
local proto = tabBar and tabBar:WaitForChild("Tab_royalties", 30)
if not proto then return end

local NAVY = Color3.fromRGB(11, 18, 32)
local PANEL = Color3.fromRGB(14, 23, 40)
local LINE = Color3.fromRGB(30, 42, 68)
local TEXT = Color3.fromRGB(214, 220, 232)
local DIM = Color3.fromRGB(118, 128, 150)
local BLUE = Color3.fromRGB(86, 122, 226)
local TEAL = Color3.fromRGB(78, 216, 190)
local GOLD = Color3.fromRGB(255, 201, 51)
local BS = "rbxasset://fonts/families/BuilderSans.json"
local BOLD = Font.new(BS, Enum.FontWeight.Bold)
local SEMI = Font.new(BS, Enum.FontWeight.SemiBold)
local MED = Font.new(BS, Enum.FontWeight.Medium)
local FAINT_ = Color3.fromRGB(78, 88, 110)
local NAME_COLORS = {
	Color3.fromRGB(122, 162, 247), Color3.fromRGB(78, 216, 190), Color3.fromRGB(242, 109, 126), Color3.fromRGB(196, 160, 98),
	Color3.fromRGB(171, 140, 245), Color3.fromRGB(110, 200, 120), Color3.fromRGB(240, 150, 90), Color3.fromRGB(120, 190, 230),
}

local function corner(p, r) local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, r); c.Parent = p end
local function stroke(p, col, t) local s = Instance.new("UIStroke"); s.Color = col; s.Transparency = t or 0; s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border; s.Parent = p; return s end
local function label(parent, text, font, size, color)
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1; l.Text = text; l.FontFace = font; l.TextSize = size; l.TextColor3 = color
	l.TextXAlignment = Enum.TextXAlignment.Left; l.Parent = parent
	return l
end

-- docked (2026-10-20, user: no tab, always there on the side, not taking much room, closable; on the left): a slim
-- column on the left of the window; the Pulse / Portfolio / History / Royalties / Creator fees panels give up that much width.
-- Closing it leaves a thin "CHAT" strip with an unread dot; clicking the strip opens it again.
local W, STRIP = 320, 34
local drawer = Instance.new("Frame")
drawer.Name = "ChatDock"; drawer.AnchorPoint = Vector2.new(0, 0); drawer.Position = UDim2.new(0, 12, 0, 142)
drawer.Size = UDim2.new(0, W, 1, -154); drawer.BackgroundColor3 = Color3.fromRGB(10, 14, 23); drawer.BorderSizePixel = 0; drawer.ZIndex = 3
drawer.Parent = win
corner(drawer, 10); stroke(drawer, LINE, 0)
local strip = Instance.new("TextButton")
strip.Name = "ChatStrip"; strip.AnchorPoint = Vector2.new(0, 0); strip.Position = UDim2.new(0, 12, 0, 142)
strip.Size = UDim2.new(0, STRIP, 1, -154); strip.BackgroundColor3 = Color3.fromRGB(10, 14, 23); strip.AutoButtonColor = false; strip.Text = ""
strip.ZIndex = 3; strip.Visible = false; strip.Parent = win
corner(strip, 10); stroke(strip, LINE, 0)
do
	local t = label(strip, "Chat", SEMI, 12, DIM); t.AnchorPoint = Vector2.new(0.5, 0.5); t.Position = UDim2.fromScale(0.5, 0.5)
	t.Size = UDim2.fromOffset(160, 16); t.Rotation = -90; t.TextXAlignment = Enum.TextXAlignment.Center; t.ZIndex = 4
	strip.MouseEnter:Connect(function() t.TextColor3 = TEXT end)
	strip.MouseLeave:Connect(function() t.TextColor3 = DIM end)
end
local dot = Instance.new("Frame")
dot.Name = "Unread"; dot.Size = UDim2.fromOffset(8, 8); dot.AnchorPoint = Vector2.new(0.5, 0); dot.Position = UDim2.new(0.5, 0, 0, 14)
dot.BackgroundColor3 = TEAL; dot.BorderSizePixel = 0; dot.Visible = false; dot.ZIndex = 5; dot.Parent = strip
corner(dot, 4)
local fade = Instance.new("CanvasGroup")
fade.Name = "Body"; fade.Size = UDim2.fromScale(1, 1); fade.BackgroundTransparency = 1; fade.ZIndex = 8; fade.Parent = drawer

-- quiet (2026-10-20, user: the first version read flashy / AI-generic): one dim "Chat" line, a text-only collapse
-- mark, hairlines, a plain input (Enter sends), names in one muted tone, no accent bars or filled buttons
local head = Instance.new("Frame")
head.Size = UDim2.new(1, 0, 0, 40); head.BackgroundTransparency = 1; head.ZIndex = 9; head.Parent = fade
do
	local t = label(head, "Chat", SEMI, 14, DIM); t.Position = UDim2.fromOffset(16, 0); t.Size = UDim2.new(1, -60, 1, 0); t.ZIndex = 9
	local rule = Instance.new("Frame"); rule.Size = UDim2.new(1, -24, 0, 1); rule.Position = UDim2.new(0, 12, 1, -1)
	rule.BackgroundColor3 = LINE; rule.BackgroundTransparency = 0.3; rule.BorderSizePixel = 0; rule.ZIndex = 9; rule.Parent = head
end
local close = Instance.new("TextButton")
close.Size = UDim2.fromOffset(28, 28); close.AnchorPoint = Vector2.new(1, 0.5); close.Position = UDim2.new(1, -8, 0, 20)
close.BackgroundTransparency = 1; close.Text = "\u{2039}"; close.FontFace = MED; close.TextSize = 22; close.TextColor3 = FAINT_
close.AutoButtonColor = false; close.ZIndex = 9; close.Parent = fade
close.MouseEnter:Connect(function() close.TextColor3 = TEXT end)
close.MouseLeave:Connect(function() close.TextColor3 = FAINT_ end)

local list = Instance.new("ScrollingFrame")
list.Name = "Messages"; list.Position = UDim2.fromOffset(0, 40); list.Size = UDim2.new(1, 0, 1, -40 - 50)
list.BackgroundTransparency = 1; list.BorderSizePixel = 0; list.ScrollBarThickness = 2; list.ScrollBarImageColor3 = LINE
list.CanvasSize = UDim2.new(); list.AutomaticCanvasSize = Enum.AutomaticSize.Y; list.ZIndex = 9; list.Parent = fade
do
	local lay = Instance.new("UIListLayout"); lay.SortOrder = Enum.SortOrder.LayoutOrder; lay.Padding = UDim.new(0, 8); lay.Parent = list
	local pad = Instance.new("UIPadding"); pad.PaddingLeft = UDim.new(0, 16); pad.PaddingRight = UDim.new(0, 14)
	pad.PaddingTop = UDim.new(0, 10); pad.PaddingBottom = UDim.new(0, 10); pad.Parent = list
end
local empty = label(list, "No messages yet", MED, 12, FAINT_)
empty.Size = UDim2.new(1, 0, 0, 18); empty.LayoutOrder = -1; empty.ZIndex = 9

local foot = Instance.new("Frame")
foot.AnchorPoint = Vector2.new(0, 1); foot.Position = UDim2.new(0, 0, 1, 0); foot.Size = UDim2.new(1, 0, 0, 50)
foot.BackgroundTransparency = 1; foot.ZIndex = 9; foot.Parent = fade
do
	local rule = Instance.new("Frame"); rule.Size = UDim2.new(1, -24, 0, 1); rule.Position = UDim2.fromOffset(12, 0)
	rule.BackgroundColor3 = LINE; rule.BackgroundTransparency = 0.3; rule.BorderSizePixel = 0; rule.ZIndex = 9; rule.Parent = foot
end
local box = Instance.new("TextBox")
box.Position = UDim2.fromOffset(10, 9); box.Size = UDim2.new(1, -20, 0, 32); box.BackgroundColor3 = NAVY; box.BackgroundTransparency = 0.2
box.Text = ""; box.PlaceholderText = "Message"; box.PlaceholderColor3 = FAINT_
box.FontFace = MED; box.TextSize = 13; box.TextColor3 = TEXT; box.TextXAlignment = Enum.TextXAlignment.Left
box.ClearTextOnFocus = false; box.ZIndex = 9; box.Parent = foot
corner(box, 5)
local boxStroke = stroke(box, LINE, 0.5)
do local p = Instance.new("UIPadding"); p.PaddingLeft = UDim.new(0, 10); p.PaddingRight = UDim.new(0, 40); p.Parent = box end
local count = label(foot, "", MED, 10, FAINT_)
count.AnchorPoint = Vector2.new(1, 0.5); count.Position = UDim2.new(1, -18, 0, 25); count.Size = UDim2.fromOffset(40, 10)
count.TextXAlignment = Enum.TextXAlignment.Right; count.ZIndex = 10
local send = Instance.new("TextButton")   -- Enter sends; kept as a hidden hook for the submit wiring
send.Visible = false; send.Parent = foot

-- messages
local blocked = {}
local function refreshBlocked()
	local ok, ids = pcall(function() return StarterGui:GetCore("GetBlockedUserIds") end)
	if ok and type(ids) == "table" then blocked = {}; for _, id in ipairs(ids) do blocked[id] = true end end
end
refreshBlocked()

local order = 0
local rows = {}
local function ago(t)
	local d = math.max(0, os.time() - (t or os.time()))
	if d < 45 then return "now" elseif d < 3600 then return math.floor(d / 60 + 0.5) .. "m" elseif d < 86400 then return math.floor(d / 3600) .. "h" end
	return math.floor(d / 86400) .. "d"
end
local function nearBottom()
	return list.CanvasPosition.Y + list.AbsoluteWindowSize.Y >= list.AbsoluteCanvasSize.Y - 40
end
local function addRow(msg)
	if type(msg) ~= "table" or type(msg.text) ~= "string" then return end
	if msg.uid and blocked[msg.uid] then return end
	local stick = nearBottom()
	empty.Visible = false
	order += 1
	local row = Instance.new("Frame")
	row.BackgroundTransparency = 1; row.Size = UDim2.new(1, 0, 0, 0); row.AutomaticSize = Enum.AutomaticSize.Y
	row.LayoutOrder = order; row.ZIndex = 9; row.Parent = list
	if msg.system then
		local l = label(row, msg.text, MED, 12, DIM); l.Size = UDim2.new(1, 0, 0, 0); l.AutomaticSize = Enum.AutomaticSize.Y; l.TextWrapped = true; l.ZIndex = 9
	else
		local mine = msg.uid == player.UserId
		local name = label(row, msg.name or msg.display or "?", SEMI, 12, mine and Color3.fromRGB(196, 170, 110) or DIM)
		name.Size = UDim2.new(1, -40, 0, 14); name.TextTruncate = Enum.TextTruncate.AtEnd; name.ZIndex = 9
		local time = label(row, ago(msg.t), MED, 10, FAINT_)
		time.AnchorPoint = Vector2.new(1, 0); time.Position = UDim2.new(1, 0, 0, 1); time.Size = UDim2.fromOffset(40, 14)
		time.TextXAlignment = Enum.TextXAlignment.Right; time.ZIndex = 9
		local body = label(row, msg.text, MED, 13, Color3.fromRGB(196, 202, 214))
		body.Position = UDim2.fromOffset(0, 16); body.Size = UDim2.new(1, 0, 0, 0); body.AutomaticSize = Enum.AutomaticSize.Y
		body.TextWrapped = true; body.ZIndex = 9
		rows[row] = { time = time, t = msg.t }
	end
	-- keep the room to the last 120 lines on screen
	local kids = {}
	for _, c in ipairs(list:GetChildren()) do if c:IsA("Frame") then table.insert(kids, c) end end
	if #kids > 120 then
		table.sort(kids, function(a, b) return a.LayoutOrder < b.LayoutOrder end)
		for i = 1, #kids - 120 do rows[kids[i]] = nil; kids[i]:Destroy() end
	end
	if stick then task.defer(function() list.CanvasPosition = Vector2.new(0, math.max(0, list.AbsoluteCanvasSize.Y)) end) end
end

local open = true
local loaded = false
local PANELS = { "PulsePanel", "PortfolioPanel", "HistoryPanel", "RoyaltyPanel", "CreatorFeesPanel" }
local function width() return open and W or STRIP end
local applying = false
local function layout()
	applying = true
	local want = UDim2.new(1, -24 - width() - 8, 1, -154)
	local at = UDim2.new(0, 12 + width() + 8, 0, 142)
	for _, name in ipairs(PANELS) do
		local p = win:FindFirstChild(name)
		if p and p.Size ~= want then p.Size = want end
		if p and p.Position ~= at then p.Position = at end
	end
	applying = false
end
local hooked = {}
local function hookPanels()
	for _, name in ipairs(PANELS) do
		local p = win:FindFirstChild(name)
		if p and not hooked[p] then
			hooked[p] = true
			p:GetPropertyChangedSignal("Size"):Connect(function() if not applying then task.defer(layout) end end)
			p:GetPropertyChangedSignal("Position"):Connect(function() if not applying then task.defer(layout) end end)
		end
	end
	layout()
end
hookPanels()
win.ChildAdded:Connect(function() task.defer(hookPanels) end)
local function loadHistory()
	if loaded then return end
	loaded = true
	task.spawn(function()
		local ok, log = pcall(function() return History:InvokeServer() end)
		if ok and type(log) == "table" then for _, m in ipairs(log) do addRow(m) end end
		task.defer(function() list.CanvasPosition = Vector2.new(0, list.AbsoluteCanvasSize.Y) end)
	end)
end
local function show(on)
	open = on
	if on then dot.Visible = false else box:ReleaseFocus() end
	drawer.Visible = on
	strip.Visible = not on
	layout()
	if on then
		fade.GroupTransparency = 1
		TweenService:Create(fade, TweenInfo.new(0.2), { GroupTransparency = 0 }):Play()
		loadHistory()
	end
end
strip.MouseButton1Click:Connect(function() show(true) end)
close.MouseButton1Click:Connect(function() show(false) end)

-- the chat starts closed (user 2026-10-21): just the slim strip, every time the terminal opens

show(false)

term:GetPropertyChangedSignal("Enabled"):Connect(function() if term.Enabled then show(false); loadHistory(); layout() else box:ReleaseFocus() end end)
if term.Enabled then loadHistory() end

local lastSent = 0
local function submit()
	local text = box.Text:gsub("^%s+", ""):gsub("%s+$", "")
	if text == "" then return end
	if os.clock() - lastSent < 1.5 then return end
	lastSent = os.clock()
	Chat:FireServer(text)
	box.Text = ""
end
send.MouseButton1Click:Connect(submit)
box.FocusLost:Connect(function(enter) if enter then submit(); task.defer(function() box:CaptureFocus() end) end end)
box.Focused:Connect(function() boxStroke.Color = Color3.fromRGB(70, 86, 120) end)
box.FocusLost:Connect(function() boxStroke.Color = LINE end)
box:GetPropertyChangedSignal("Text"):Connect(function()
	if utf8.len(box.Text) and utf8.len(box.Text) > 200 then box.Text = box.Text:sub(1, utf8.offset(box.Text, 201) - 1) end
	local n = utf8.len(box.Text) or 0
	count.Text = n > 150 and (n .. "/200") or ""
end)

Chat.OnClientEvent:Connect(function(msg)
	if not loaded then return end   -- the history call when the terminal first opens brings it in
	addRow(msg)
	if not open then dot.Visible = true end
end)

-- times tick over
task.spawn(function()
	while true do
		task.wait(30)
		refreshBlocked()
		for _, r in pairs(rows) do if r.time.Parent then r.time.Text = ago(r.t) end end
	end
end)
