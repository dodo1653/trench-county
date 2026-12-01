-- StarterPlayerScripts.InstantTrade (2026-10-23, user: an instant trade panel like Axiom's, cleaner and more premium).
-- Second pass (same day, user): the toggle lives on the coin's chart page only (where the chart's log / auto buttons were), never on
-- the Pulse columns; the panel shows only while a coin page is open (back to Pulse = it hides, open a coin = it is back);
-- no presets; darker, bolder, compact; resizable from the bottom-right grip; numbers from real per-coin totals.
--   header   grip · coin · Edit · ×                         (drag by the header)
--   BUY      four ROL amounts                    wallet ROL
--   SELL     four % of the bag                   bag · what it sells for now
--   footer   Bought · Sold · Holding · P&L (ROL spent / received on this coin, what the bag sells for, and the sum)
-- Trades go through the normal TradeCoin remote. Amounts: Edit turns the buttons into fields, saved in the player's save
-- (TrenchLife tp_get / tp_set, first preset). Bought / sold come from Server's data.coinFlow (GetPlayerData).
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local UIS = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local player = Players.LocalPlayer
local pg = player:WaitForChild("PlayerGui")
local GE = RS:WaitForChild("GameEvents")
local FN = GE:WaitForChild("TrenchLifeFn")
local BC = require(RS:WaitForChild("BondingCurve"))
local CoinHead = require(RS:WaitForChild("CoinHead"))

local BS = "rbxasset://fonts/families/BuilderSans.json"
local F, FB, FX = Font.new(BS, Enum.FontWeight.Medium), Font.new(BS, Enum.FontWeight.Bold), Font.new(BS, Enum.FontWeight.ExtraBold)
local MONO = Font.new("rbxasset://fonts/families/RobotoMono.json", Enum.FontWeight.Medium)
local MONOB = Font.new("rbxasset://fonts/families/RobotoMono.json", Enum.FontWeight.Bold)
local BG, HEAD, LINE = Color3.fromRGB(8, 10, 14), Color3.fromRGB(13, 16, 22), Color3.fromRGB(34, 40, 52)
local TEXT, DIM, FAINT = Color3.fromRGB(240, 243, 248), Color3.fromRGB(150, 158, 174), Color3.fromRGB(92, 100, 116)
local UP, DOWN, GOLD = Color3.fromRGB(64, 222, 168), Color3.fromRGB(255, 92, 112), Color3.fromRGB(255, 201, 51)

local function new(class, props, parent)
	local o = Instance.new(class)
	for k, v in pairs(props) do o[k] = v end
	if parent then o.Parent = parent end
	return o
end
local function corner(o, r) new("UICorner", { CornerRadius = UDim.new(0, r) }, o) end
local function stroke(o, c, t, th) return new("UIStroke", { Color = c or LINE, Transparency = t or 0, Thickness = th or 1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, o) end
local function lab(parent, text, font, size, color, props)
	local l = new("TextLabel", { BackgroundTransparency = 1, Text = text, FontFace = font, TextSize = size, TextColor3 = color, TextXAlignment = Enum.TextXAlignment.Left }, parent)
	for k, v in pairs(props or {}) do l[k] = v end
	return l
end
local function fmtTokens(n)
	if n >= 1e9 then return ("%.2fB"):format(n / 1e9) elseif n >= 1e6 then return ("%.1fM"):format(n / 1e6) elseif n >= 1e3 then return ("%.1fK"):format(n / 1e3) end
	return ("%.0f"):format(n)
end
local function rol(n)
	local a = math.abs(n)
	if a >= 100 then return ("%.0f"):format(n) elseif a >= 10 then return ("%.1f"):format(n) elseif a >= 0.01 or a == 0 then return ("%.2f"):format(n) end
	return ("%.3f"):format(n)
end
local function clean(sym) return (tostring(sym or ""):gsub("\226\128\139", ""):gsub("\226\129\160", "")) end

------------------------------------------------------------------ data
local presets = { active = 1, sets = { { buy = { 0.1, 0.25, 0.5, 1 }, sell = { 10, 25, 50, 100 } } } }
local mkt, port, basis, exitB, flow, money = {}, {}, {}, {}, {}, 0
local symbol = nil
local function loadPlayer()
	local ok, d = pcall(function() return GE.GetPlayerData:InvokeServer() end)
	if ok and type(d) == "table" then
		port = d.portfolio or {}; basis = d.costBasis or {}; exitB = d.exitBasis or {}; flow = d.coinFlow or {}; money = d.money or 0
	end
end
task.spawn(function()
	local ok, m = pcall(function() return GE.GetMarketData:InvokeServer() end)
	if ok and type(m) == "table" then for k, s in pairs(m) do if type(s) == "table" then mkt[s.symbol or k] = s end end end
	loadPlayer()
	local ok2, cfg = pcall(function() return FN:InvokeServer("tp_get") end)
	if ok2 and type(cfg) == "table" and type(cfg.sets) == "table" then presets = cfg end
end)
GE:WaitForChild("MarketUpdate").OnClientEvent:Connect(function(snap)
	if type(snap) ~= "table" then return end
	if snap.symbol then mkt[snap.symbol] = snap else for k, s in pairs(snap) do if type(s) == "table" then mkt[s.symbol or k] = s end end end
end)
local reloadPending = false
local function reloadSoon()
	if reloadPending then return end
	reloadPending = true
	task.delay(0.3, function() reloadPending = false; loadPlayer() end)
end
GE:WaitForChild("UpdateStats").OnClientEvent:Connect(function(m) if tonumber(m) then money = m end; reloadSoon() end)
GE:WaitForChild("TradeOccurred").OnClientEvent:Connect(function(t)
	if type(t) ~= "table" then return end
	if t.symbol and type(t.snapshot) == "table" then mkt[t.symbol] = t.snapshot end
	if t.uid == player.UserId then reloadSoon() end
end)
local function sellQuote(s, amt)
	if not s or amt <= 0 then return 0 end
	if s.phase == "curve" then return BC.solOut(s.realSol or 0, s.tokensSold or 0, amt, s.live == true) end
	return BC.lpSolOut(s.lpSol or 0, s.lpTokens or 0, amt)
end

------------------------------------------------------------------ the panel (design size 284 x 236, scaled by the window and the grip)
local W, H = 284, 250   -- 2026-10-24 (user: the P&L % was hard to read): the footer has a third line for it
local gui = new("ScreenGui", { Name = "InstantTrade", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 44, Enabled = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling }, pg)
local panel = new("CanvasGroup", { Name = "Panel", Size = UDim2.fromOffset(W, H), BackgroundColor3 = BG, GroupTransparency = 0, Active = true }, gui)   -- Active: clicks / drags stop here, not on the chart below
corner(panel, 12); stroke(panel, Color3.fromRGB(255, 255, 255), 0.86)
local uiScale = new("UIScale", {}, panel)

local header = new("Frame", { Name = "Header", BackgroundColor3 = HEAD, Size = UDim2.new(1, 0, 0, 36) }, panel)
new("Frame", { BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.92, BorderSizePixel = 0, Position = UDim2.new(0, 0, 1, -1), Size = UDim2.new(1, 0, 0, 1) }, header)
local grip = new("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(11, 12), Size = UDim2.fromOffset(9, 13) }, header)
for r = 0, 2 do for c = 0, 1 do local d = new("Frame", { BackgroundColor3 = FAINT, BorderSizePixel = 0, Position = UDim2.fromOffset(c * 5, r * 5), Size = UDim2.fromOffset(3, 3) }, grip); corner(d, 2) end end
local chipIcon = new("Frame", { BackgroundColor3 = LINE, Position = UDim2.fromOffset(28, 8), Size = UDim2.fromOffset(20, 20), ClipsDescendants = true }, header)
corner(chipIcon, 6)
local chipTk = lab(header, "", FX, 15, TEXT, { Position = UDim2.fromOffset(55, 0), Size = UDim2.new(1, -130, 1, 0), TextTruncate = Enum.TextTruncate.AtEnd })
local function headBtn(x, text, w)
	local b = new("TextButton", { AutoButtonColor = false, Text = text, FontFace = FB, TextSize = 13, TextColor3 = DIM, BackgroundColor3 = LINE, BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, x, 0.5, 0), Size = UDim2.fromOffset(w, 24) }, header)
	b:SetAttribute("BloxSfxBound", true)
	corner(b, 6)
	b.MouseEnter:Connect(function() b.BackgroundTransparency = 0.3; b.TextColor3 = TEXT end)
	b.MouseLeave:Connect(function() b.BackgroundTransparency = 1; b.TextColor3 = DIM end)
	return b
end
local editBtn = headBtn(-34, "Edit", 40)
local closeBtn = headBtn(-6, "\u{00D7}", 26)
closeBtn.TextSize = 20

local function side(y, title, color, fill, edge)
	local row = new("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(12, y), Size = UDim2.new(1, -24, 0, 18) }, panel)
	lab(row, title, FX, 13, color, { Size = UDim2.fromOffset(60, 18) })
	local info = lab(row, "", MONOB, 12, DIM, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.fromOffset(190, 18), TextXAlignment = Enum.TextXAlignment.Right, TextTruncate = Enum.TextTruncate.AtEnd })
	local grid = new("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(12, y + 22), Size = UDim2.new(1, -24, 0, 36) }, panel)
	new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 5), SortOrder = Enum.SortOrder.LayoutOrder }, grid)
	local btns = {}
	for i = 1, 4 do
		local b = new("TextButton", { AutoButtonColor = false, Text = "", FontFace = MONOB, TextSize = 15, TextColor3 = color, BackgroundColor3 = fill,
			Size = UDim2.new(0.25, -3.75, 1, 0), LayoutOrder = i }, grid)
		b:SetAttribute("BloxSfxBound", true)
		corner(b, 8)
		local st = stroke(b, edge, 0.15)
		local box = new("TextBox", { BackgroundTransparency = 1, Text = "", FontFace = MONOB, TextSize = 15, TextColor3 = GOLD, ClearTextOnFocus = false, Visible = false, Size = UDim2.fromScale(1, 1) }, b)
		b.MouseEnter:Connect(function() if b.Active then st.Color = color; st.Transparency = 0.2 end end)
		b.MouseLeave:Connect(function() st.Color = edge; st.Transparency = 0.15 end)
		btns[i] = { b = b, st = st, box = box, fill = fill }
	end
	return info, btns
end
local buyInfo, buyBtns = side(46, "BUY", UP, Color3.fromRGB(10, 30, 25), Color3.fromRGB(26, 84, 66))
local sellInfo, sellBtns = side(110, "SELL", DOWN, Color3.fromRGB(34, 12, 18), Color3.fromRGB(96, 30, 44))

local foot = new("Frame", { BackgroundColor3 = HEAD, Position = UDim2.new(0, 0, 1, -66), Size = UDim2.new(1, 0, 0, 66) }, panel)
new("Frame", { BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.92, BorderSizePixel = 0, Size = UDim2.new(1, 0, 0, 1) }, foot)
local fin = new("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(12, 8), Size = UDim2.new(1, -24, 1, -14) }, foot)
new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, SortOrder = Enum.SortOrder.LayoutOrder }, fin)
local stats = {}
-- click the P&L to show the footer in $ instead of ROL (and back) at the live ROL price (2026-10-24, user)
local usdMode, rolUsd = false, 110
GE:WaitForChild("RolPriceUpdate").OnClientEvent:Connect(function(p) if tonumber(p) then rolUsd = tonumber(p) end end)
local function usdFmt(n)
	n = math.abs(n)
	if n >= 1e6 then return ("$%.2fM"):format(n / 1e6) elseif n >= 1e4 then return ("$%.1fK"):format(n / 1e3) end
	return ("$%.2f"):format(n)
end
local pnlCap
for i, name in ipairs({ "BOUGHT", "SOLD", "HOLDING", "PNL" }) do
	local c = new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(0.25, 0, 1, 0), LayoutOrder = i }, fin)
	local right = i == 4
	local cap = lab(c, name, FB, 10, FAINT, { Size = UDim2.new(1, 0, 0, 13), TextXAlignment = right and Enum.TextXAlignment.Right or Enum.TextXAlignment.Left })
	if right then
		pnlCap = cap
		cap.RichText = true
		local hit = new("TextButton", { Name = "UnitToggle", Text = "", AutoButtonColor = false, BackgroundTransparency = 1, Size = UDim2.new(1, 0, 1, 18), ZIndex = 5 }, c)
		hit:SetAttribute("BloxSfxBound", true)
		hit.Activated:Connect(function() usdMode = not usdMode end)
	end
	stats[i] = lab(c, "-", MONOB, 13, TEXT, { Position = UDim2.fromOffset(0, 15), Size = UDim2.new(1, 0, 0, 16), TextXAlignment = right and Enum.TextXAlignment.Right or Enum.TextXAlignment.Left })
end
-- the P&L % under the P&L figure, bold and in its own line (it used to sit in 10 px over the "P&L" caption)
local pnlPct = lab(foot, "", MONOB, 13, UP, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -18, 0, 41), Size = UDim2.fromOffset(110, 16), TextXAlignment = Enum.TextXAlignment.Right, Visible = false })
-- resize grip (bottom-right)
local sizer = new("TextButton", { Name = "Resize", Text = "", AutoButtonColor = false, BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 1), Position = UDim2.fromScale(1, 1), Size = UDim2.fromOffset(16, 16), ZIndex = 5 }, panel)
sizer:SetAttribute("BloxSfxBound", true)
for i = 0, 2 do new("Frame", { BackgroundColor3 = FAINT, BorderSizePixel = 0, AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -3 - i * 4, 1, -3), Size = UDim2.fromOffset(2, 2 + i * 4), ZIndex = 6 }, sizer) end

------------------------------------------------------------------ behaviour
local open, editing = false, false
local function set() return presets.sets[presets.active] or presets.sets[1] end
local function paintButtons()
	local st = set()
	for i = 1, 4 do
		buyBtns[i].b.Text = editing and "" or rol(st.buy[i])
		buyBtns[i].box.Text = tostring(st.buy[i]); buyBtns[i].box.Visible = editing
		sellBtns[i].b.Text = editing and "" or (tostring(st.sell[i]) .. "%")
		sellBtns[i].box.Text = tostring(st.sell[i]); sellBtns[i].box.Visible = editing
	end
	editBtn.Text = editing and "Done" or "Edit"
	editBtn.TextColor3 = editing and GOLD or DIM
end
editBtn.MouseButton1Click:Connect(function()
	if editing then
		local st = set()
		for i = 1, 4 do
			local v = tonumber(buyBtns[i].box.Text); if v and v > 0 then st.buy[i] = math.clamp(math.floor(v * 1000 + 0.5) / 1000, 0.01, 100) end
			local p = tonumber((sellBtns[i].box.Text:gsub("%%", ""))); if p and p > 0 then st.sell[i] = math.clamp(math.floor(p + 0.5), 1, 100) end
		end
		task.spawn(function()
			local ok, res = pcall(function() return FN:InvokeServer("tp_set", presets) end)
			if ok and type(res) == "table" and type(res.cfg) == "table" then presets = res.cfg; paintButtons() end
		end)
	end
	editing = not editing
	paintButtons()
end)

local lastTrade = 0
local function flash(btn, color)
	btn.b.BackgroundColor3 = color
	TweenService:Create(btn.b, TweenInfo.new(0.4, Enum.EasingStyle.Quad), { BackgroundColor3 = btn.fill }):Play()
end
for i, btn in ipairs(buyBtns) do
	btn.b.MouseButton1Click:Connect(function()
		if editing or not symbol or os.clock() - lastTrade < 0.25 then return end
		local amt = set().buy[i]
		if money < amt then flash(btn, Color3.fromRGB(70, 20, 28)); return end
		lastTrade = os.clock()
		flash(btn, Color3.fromRGB(30, 110, 84))
		GE.TradeCoin:FireServer(symbol, "buy", amt)
	end)
end
for i, btn in ipairs(sellBtns) do
	btn.b.MouseButton1Click:Connect(function()
		if editing or not symbol or os.clock() - lastTrade < 0.25 then return end
		local held = tonumber(port[symbol]) or 0
		if held < 1 then return end
		local pct = set().sell[i]
		local amt = pct >= 100 and held or math.floor(held * pct / 100)
		if amt < 1 then return end
		lastTrade = os.clock()
		flash(btn, Color3.fromRGB(120, 32, 50))
		GE.TradeCoin:FireServer(symbol, "sell", amt)
	end)
end

-- drag by the header, resize by the grip (kept on screen; remembered for the session)
header.Active = true; sizer.Active = true
local pos, userScale = nil, 1
local mode, dragStart, posStart, scaleStart
header.InputBegan:Connect(function(io)
	if io.UserInputType == Enum.UserInputType.MouseButton1 or io.UserInputType == Enum.UserInputType.Touch then
		mode, dragStart, posStart = "move", Vector2.new(io.Position.X, io.Position.Y), pos
	end
end)
sizer.InputBegan:Connect(function(io)
	if io.UserInputType == Enum.UserInputType.MouseButton1 or io.UserInputType == Enum.UserInputType.Touch then
		mode, dragStart, scaleStart = "size", Vector2.new(io.Position.X, io.Position.Y), userScale
	end
end)
UIS.InputChanged:Connect(function(io)
	if not mode or not (io.UserInputType == Enum.UserInputType.MouseMovement or io.UserInputType == Enum.UserInputType.Touch) then return end
	local d = Vector2.new(io.Position.X, io.Position.Y) - dragStart
	if mode == "move" then pos = posStart + d
	else
		local base = uiScale.Scale / math.max(userScale, 0.01)    -- the window part of the scale
		userScale = math.clamp(scaleStart + (d.X / W + d.Y / H) / 2 / math.max(base, 0.01), 0.75, 1.6)
	end
end)
UIS.InputEnded:Connect(function(io)
	if io.UserInputType == Enum.UserInputType.MouseButton1 or io.UserInputType == Enum.UserInputType.Touch then mode = nil end
end)

-- the terminal: the coin page; the toggle takes the place of the chart's "log" / "auto" axis buttons (user, 2026-10-23:
-- they are hidden, not deleted; double-clicking the price axis still resets the scale)
local term, coinPage, pill
local function visibleChain(o)
	while o and o:IsA("GuiObject") do if not o.Visible then return false end; o = o.Parent end
	return true
end
local function paintPill()
	if not pill then return end
	pill.TextColor3 = open and TEXT or DIM
	local st = pill:FindFirstChildOfClass("UIStroke"); if st then st.Color = open and GOLD or LINE; st.Transparency = open and 0.1 or 0 end
	local dot = pill:FindFirstChild("Dot"); if dot then dot.BackgroundColor3 = open and GOLD or FAINT end
end
local function setOpen(on)
	open = on
	paintPill()
	if on then panel.GroupTransparency = 1; TweenService:Create(panel, TweenInfo.new(0.2, Enum.EasingStyle.Quad), { GroupTransparency = 0 }):Play() end
end
closeBtn.MouseButton1Click:Connect(function() setOpen(false) end)
_G.TCInstantTrade = function(on) if on == nil then on = not open end; setOpen(on) end

task.spawn(function()
	term = pg:WaitForChild("PulseTerminal", 120)
	if not term then return end
	local logB, autoB
	for _ = 1, 240 do
		coinPage = term:FindFirstChild("CoinDetail", true)
		logB = coinPage and coinPage:FindFirstChild("AxisLog", true)
		autoB = coinPage and coinPage:FindFirstChild("AxisAuto", true)
		if logB and autoB then break end
		task.wait(0.5)
	end
	if not (logB and autoB) then return end
	for _, b in ipairs({ logB, autoB }) do
		b.Visible = false
		b:GetPropertyChangedSignal("Visible"):Connect(function() if b.Visible then b.Visible = false end end)
	end
	pill = new("TextButton", { Name = "InstantTradePill", AutoButtonColor = false, Text = "Instant Trade", FontFace = FB, TextSize = 11, TextColor3 = DIM,
		BackgroundColor3 = Color3.fromRGB(12, 16, 26), AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -3, 1, -2), Size = UDim2.fromOffset(96, 18),
		ZIndex = autoB.ZIndex + 1 }, autoB.Parent)
	pill:SetAttribute("BloxSfxBound", true)
	corner(pill, 5); stroke(pill, LINE, 0)
	new("UIPadding", { PaddingLeft = UDim.new(0, 14), PaddingRight = UDim.new(0, 4) }, pill)
	local dot = new("Frame", { Name = "Dot", BackgroundColor3 = FAINT, AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, -8, 0.5, 0), Size = UDim2.fromOffset(5, 5), ZIndex = pill.ZIndex + 1 }, pill)
	corner(dot, 3)
	pill.MouseButton1Click:Connect(function() setOpen(not open) end)
	paintPill()
end)

-- coin + numbers, 8 times a second; the panel only shows while a coin page is open
local lastSym, coinIcon
task.spawn(function()
	while true do
		task.wait(0.12)
		local onPage = term ~= nil and term.Enabled and coinPage ~= nil and visibleChain(coinPage)
		gui.Enabled = open and onPage
		if not gui.Enabled then continue end
		if not (coinIcon and coinIcon.Parent) then
			coinIcon = nil
			for _, d in ipairs(coinPage:GetDescendants()) do if d:IsA("GuiObject") and d:GetAttribute("RenderedSymbol") ~= nil then coinIcon = d; break end end
		end
		symbol = coinIcon and coinIcon:GetAttribute("RenderedSymbol") or symbol
		local s = symbol and mkt[symbol]
		if symbol ~= lastSym then
			lastSym = symbol
			for _, c in ipairs(chipIcon:GetChildren()) do if not c:IsA("UICorner") then c:Destroy() end end
			if s then pcall(function() CoinHead.render(chipIcon, s.iconSeed, s.iconHue, s.iconHue2) end) end
		end
		chipTk.Text = symbol and ("$" .. clean(symbol)) or "-"
		local held = symbol and tonumber(port[symbol]) or 0
		local value = held >= 1 and sellQuote(s, held) or 0
		-- bought / sold: lifetime ROL in / out on this coin (Server data.coinFlow); older positions without a record fall back
		-- to the cost basis of what is still held and what the exits paid
		local f = symbol and flow[symbol]
		local bought = (f and (f.b or 0) > 0) and f.b or (symbol and tonumber(basis[symbol]) or 0)
		local sold = (f and (f.b or 0) > 0) and (f.s or 0) or (symbol and tonumber(exitB[symbol]) or 0)
		buyInfo.Text = rol(money) .. " ROL"
		sellInfo.Text = held >= 1 and (fmtTokens(held) .. "  ·  " .. rol(value) .. " ROL") or "no bag"
		local function fig(n) return usdMode and usdFmt(n * rolUsd) or rol(n) end
		stats[1].Text = fig(bought); stats[2].Text = fig(sold); stats[3].Text = fig(value)
		local active = bought > 0 or sold > 0
		local pnl = value + sold - bought
		if pnlCap then pnlCap.Text = 'PNL <font color="#8a94aa">\u{00B7} ' .. (usdMode and "$" or "ROL") .. '</font>' end
		stats[4].Text = active and (usdMode and ((pnl >= 0 and "+" or "-") .. usdFmt(pnl * rolUsd)) or ((pnl >= 0 and "+" or "") .. rol(pnl))) or "-"
		stats[4].TextColor3 = active and (pnl >= 0 and UP or DOWN) or TEXT
		pnlPct.Visible = active and bought > 0
		if bought > 0 then pnlPct.Text = ("%s%.1f%%"):format(pnl >= 0 and "+" or "", pnl / bought * 100); pnlPct.TextColor3 = pnl >= 0 and UP or DOWN end
		local can = symbol ~= nil
		for _, btn in ipairs(buyBtns) do btn.b.Active = can; btn.b.TextTransparency = can and 0 or 0.6 end
		for _, btn in ipairs(sellBtns) do btn.b.Active = can and held >= 1; btn.b.TextTransparency = (can and held >= 1) and 0 or 0.55 end
	end
end)

-- size and placement: scales with the window and the grip, starts over the chart, stays on screen
RunService.RenderStepped:Connect(function()
	if not gui.Enabled then return end
	local vp = workspace.CurrentCamera.ViewportSize
	local sc = math.clamp(vp.Y / 1080, 0.72, 1.25) * userScale
	uiScale.Scale = sc
	if not pos then pos = Vector2.new(vp.X * 0.46, vp.Y * 0.34) end
	local w, h = W * sc, H * sc
	pos = Vector2.new(math.clamp(pos.X, 8, math.max(8, vp.X - w - 8)), math.clamp(pos.Y, 8, math.max(8, vp.Y - h - 8)))
	panel.Position = UDim2.fromOffset(pos.X, pos.Y)
end)
paintButtons()
