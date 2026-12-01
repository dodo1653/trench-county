-- TradeToasts (2026-10-20, user: "make this feel more alive"): a small card slides in at the top right whenever a real
-- player (never a bot) buys a coin. Buys on coins you launched always show (gold "bought your coin"); everyone else's
-- are paced so the screen never floods. Clicking a card opens that coin: on the terminal's coin page if the terminal is
-- up (at a PC or from T), otherwise on the phone's RBXfun app. Pulse palette, the buyer's Roblox headshot, the coin's
-- head icon, no emoji.
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local player = Players.LocalPlayer
local pg = player:WaitForChild("PlayerGui")
local events = RS:WaitForChild("GameEvents")
local Trade = events:WaitForChild("TradeOccurred")

local NAVY = Color3.fromRGB(11, 18, 32)
local LINE = Color3.fromRGB(30, 42, 68)
local TEXT = Color3.fromRGB(226, 232, 242)
local DIM = Color3.fromRGB(118, 128, 150)
local TEAL = Color3.fromRGB(78, 216, 190)
local GOLD = Color3.fromRGB(255, 201, 51)
local BS = "rbxasset://fonts/families/BuilderSans.json"
local BOLD = Font.new(BS, Enum.FontWeight.Bold)
local MED = Font.new(BS, Enum.FontWeight.Medium)

local CoinHead
pcall(function() CoinHead = require(RS:WaitForChild("CoinHead", 10)) end)
local SoundBank
pcall(function() SoundBank = require(RS:WaitForChild("SoundBank", 10)) end)

local rolUsd = 110
events:WaitForChild("RolPriceUpdate").OnClientEvent:Connect(function(p) if type(p) == "number" and p > 0 then rolUsd = p end end)

local gui = Instance.new("ScreenGui")
gui.Name = "TradeToasts"; gui.ResetOnSpawn = false; gui.DisplayOrder = 60; gui.IgnoreGuiInset = true
gui.Parent = pg
local stack = Instance.new("Frame")
stack.Name = "Stack"; stack.AnchorPoint = Vector2.new(1, 0); stack.Position = UDim2.new(1, -22, 0, 152)
stack.Size = UDim2.fromOffset(318, 400); stack.BackgroundTransparency = 1; stack.Parent = gui
do
	local l = Instance.new("UIListLayout"); l.SortOrder = Enum.SortOrder.LayoutOrder; l.Padding = UDim.new(0, 8)
	l.HorizontalAlignment = Enum.HorizontalAlignment.Right; l.Parent = stack
end
local scale = Instance.new("UIScale"); scale.Parent = stack
local function fit()
	local cam = workspace.CurrentCamera
	scale.Scale = cam and math.clamp(cam.ViewportSize.Y / 1080, 0.75, 1.15) or 1
end
fit()
workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(fit)

local function money(n)
	if n >= 1e6 then return string.format("$%.2fM", n / 1e6) elseif n >= 1e4 then return string.format("$%.1fK", n / 1e3) end
	return string.format("$%.2f", n)
end
local function clean(sym) return (tostring(sym or ""):gsub("[\u{200B}\u{2060}]", "")) end

-- open the coin where it makes sense: the terminal if it is up, otherwise the phone
local function openCoin(symbol)
	local term = pg:FindFirstChild("PulseTerminal")
	if term and term.Enabled and _G.bloxfunOpenCoin then
		_G.bloxfunOpenCoin(symbol)
	elseif _G.bloxfunPhoneOpenCoin then
		_G.bloxfunPhoneOpenCoin(symbol)
	elseif _G.bloxfunOpenCoin then
		_G.bloxfunOpenCoin(symbol)
	end
end

local order = 0
local live = {}
local function dismiss(card)
	if not card.Parent or card:GetAttribute("Gone") then return end
	card:SetAttribute("Gone", true)
	local tw = TweenService:Create(card.Body, TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { GroupTransparency = 1, Position = UDim2.fromOffset(40, 0) })
	tw:Play()
	tw.Completed:Connect(function() card:Destroy() end)
	for i, c in ipairs(live) do if c == card then table.remove(live, i) break end end
end

local function toast(p, mine)
	order += 1
	local card = Instance.new("Frame")
	card.Name = "Toast"; card.Size = UDim2.fromOffset(318, 64); card.BackgroundTransparency = 1; card.LayoutOrder = -order
	card.Parent = stack
	local body = Instance.new("CanvasGroup")
	body.Name = "Body"; body.Size = UDim2.fromScale(1, 1); body.BackgroundColor3 = NAVY; body.BackgroundTransparency = 0.04
	body.GroupTransparency = 1; body.Position = UDim2.fromOffset(40, 0); body.Parent = card
	do
		local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, 12); c.Parent = body
		local s = Instance.new("UIStroke"); s.Color = mine and GOLD or LINE; s.Transparency = mine and 0.35 or 0; s.Parent = body
		local bar = Instance.new("Frame"); bar.Size = UDim2.new(0, 3, 1, -20); bar.Position = UDim2.fromOffset(0, 10)
		bar.BackgroundColor3 = mine and GOLD or TEAL; bar.BorderSizePixel = 0; bar.Parent = body
	end
	local av = Instance.new("ImageLabel")
	av.Size = UDim2.fromOffset(38, 38); av.Position = UDim2.fromOffset(14, 13); av.BackgroundColor3 = Color3.fromRGB(20, 28, 46)
	av.Image = ("rbxthumb://type=AvatarHeadShot&id=%d&w=150&h=150"):format(p.uid or 1); av.Parent = body
	do local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(1, 0); c.Parent = av end
	local l1 = Instance.new("TextLabel")
	l1.BackgroundTransparency = 1; l1.Position = UDim2.fromOffset(62, 12); l1.Size = UDim2.new(1, -124, 0, 20); l1.RichText = true
	l1.FontFace = MED; l1.TextSize = 16; l1.TextColor3 = TEXT; l1.TextXAlignment = Enum.TextXAlignment.Left; l1.TextTruncate = Enum.TextTruncate.AtEnd
	local who = tostring(p.who or "someone")
	l1.Text = mine and ('<b>%s</b> bought <font color="#ffc933">your coin</font>'):format(who)
		or ('<b>%s</b> bought <font color="#4ed8be">$%s</font>'):format(who, clean(p.symbol))
	l1.Parent = body
	local l2 = Instance.new("TextLabel")
	l2.BackgroundTransparency = 1; l2.Position = UDim2.fromOffset(62, 33); l2.Size = UDim2.new(1, -124, 0, 18); l2.RichText = true
	l2.FontFace = MED; l2.TextSize = 14; l2.TextColor3 = DIM; l2.TextXAlignment = Enum.TextXAlignment.Left; l2.TextTruncate = Enum.TextTruncate.AtEnd
	local sol = tonumber(p.sol) or 0
	l2.Text = (mine and ("$" .. clean(p.symbol) .. "  \u{00B7}  ") or "") .. ("%.3f ROL  \u{00B7}  %s"):format(sol, money(sol * rolUsd))
	l2.Parent = body
	local icon = Instance.new("Frame")
	icon.AnchorPoint = Vector2.new(1, 0.5); icon.Position = UDim2.new(1, -14, 0.5, 0); icon.Size = UDim2.fromOffset(38, 38)
	icon.BackgroundColor3 = Color3.fromRGB(20, 28, 46); icon.ClipsDescendants = true; icon.Parent = body
	do local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, 9); c.Parent = icon end
	local snap = p.snapshot or {}
	if CoinHead then pcall(CoinHead.render, icon, snap.iconSeed, snap.iconHue, snap.iconHue2) end
	local hit = Instance.new("TextButton")
	hit.BackgroundTransparency = 1; hit.Text = ""; hit.Size = UDim2.fromScale(1, 1); hit.ZIndex = 5; hit.Parent = body
	local hovering = false
	hit.MouseEnter:Connect(function() hovering = true; TweenService:Create(body, TweenInfo.new(0.12), { BackgroundColor3 = Color3.fromRGB(16, 26, 46) }):Play() end)
	hit.MouseLeave:Connect(function() hovering = false; TweenService:Create(body, TweenInfo.new(0.12), { BackgroundColor3 = NAVY }):Play() end)
	hit.MouseButton1Click:Connect(function()
		openCoin(p.symbol)
		dismiss(card)
	end)
	TweenService:Create(body, TweenInfo.new(0.35, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { GroupTransparency = 0, Position = UDim2.fromOffset(0, 0) }):Play()
	table.insert(live, card)
	while #live > 3 do dismiss(live[1]) end
	if mine and SoundBank and SoundBank.play then pcall(SoundBank.play, "casino", "glint", nil, 0.25) end
	task.spawn(function()
		local t = 0
		while t < (mine and 8 or 5.5) do
			task.wait(0.1)
			if not hovering then t += 0.1 end
			if not card.Parent then return end
		end
		dismiss(card)
	end)
end

-- pace: your own coins always; other buys at most one every 6 s (the newest wins)
local lastOther = 0
local pending
Trade.OnClientEvent:Connect(function(p)
	if type(p) ~= "table" or p.side ~= "buy" or p.bot or not p.uid then return end
	if p.uid == player.UserId then return end
	local snap = p.snapshot or {}
	local mine = snap.launcher == player.UserId
	if mine then toast(p, true) return end
	local now = os.clock()
	if now - lastOther >= 6 then
		lastOther = now
		toast(p, false)
	else
		local first = pending == nil
		pending = p
		if first then
			task.delay(6 - (now - lastOther), function()
				local q = pending; pending = nil
				if q then lastOther = os.clock(); toast(q, false) end
			end)
		end
	end
end)
