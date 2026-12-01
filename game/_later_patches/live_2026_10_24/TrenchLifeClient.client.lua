-- StarterPlayerScripts.TrenchLifeClient (2026-10-22): the client half of ServerScriptService.TrenchLife.
--   * alert cards (top centre, smoked glass like the top HUD cards): whale buys, graduations, rugs, follows, calls,
--     sniper fills; click one to open the coin (terminal if up, else the phone's RBXfun app)
--   * P places a poster on the wall you face (while you have posters)
--   * the soapbox: a coin picker when you go live, and a one-tap buy card for everyone near a live shiller
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local UIS = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local player = Players.LocalPlayer
local pg = player:WaitForChild("PlayerGui")
local GE = RS:WaitForChild("GameEvents")
local EV = GE:WaitForChild("TrenchLife")
local FN = GE:WaitForChild("TrenchLifeFn")
local CoinHead = require(RS:WaitForChild("CoinHead"))

local BS = "rbxasset://fonts/families/BuilderSans.json"
local F, FM, FB = Font.new(BS, Enum.FontWeight.Regular), Font.new(BS, Enum.FontWeight.Medium), Font.new(BS, Enum.FontWeight.Bold)
local GLASS = Color3.fromRGB(12, 13, 16)
local TEXT, DIM = Color3.fromRGB(240, 240, 236), Color3.fromRGB(156, 162, 172)
local KIND = {
	whale = Color3.fromRGB(255, 201, 51), grad = Color3.fromRGB(78, 216, 190), rug = Color3.fromRGB(242, 109, 126),
	follow = Color3.fromRGB(120, 170, 255), call = Color3.fromRGB(120, 170, 255), snipe = Color3.fromRGB(78, 216, 190),
	chainwhale = Color3.fromRGB(255, 201, 51), chaingrad = Color3.fromRGB(78, 216, 190),   -- real money on Solana (RealCoins)
}

local function new(class, props, parent)
	local o = Instance.new(class)
	for k, v in pairs(props) do o[k] = v end
	if parent then o.Parent = parent end
	return o
end
local function corner(o, r) new("UICorner", { CornerRadius = UDim.new(0, r) }, o) end
local function hair(o, t) new("UIStroke", { Color = Color3.new(1, 1, 1), Transparency = t or 0.86, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, o) end
local function money(n)
	n = tonumber(n) or 0
	if n >= 1e6 then return ("$%.2fM"):format(n / 1e6) elseif n >= 1e3 then return ("$%.1fK"):format(n / 1e3) end
	return ("$%.0f"):format(n)
end
local function head(parent, h, size, pos)
	local f = new("Frame", { BackgroundTransparency = 1, Size = UDim2.fromOffset(size, size), Position = pos, ClipsDescendants = true, ZIndex = parent.ZIndex + 1 }, parent)
	corner(f, math.floor(size / 4))
	if h then pcall(function() CoinHead.render(f, h.seed, h.h1, h.h2) end) end
	return f
end
local function openCoin(sym)
	local term = pg:FindFirstChild("PulseTerminal")
	if term and term.Enabled and _G.bloxfunOpenCoin then _G.bloxfunOpenCoin(sym)
	elseif _G.bloxfunPhoneOpenCoin then _G.bloxfunPhoneOpenCoin(sym)
	elseif _G.bloxfunOpenCoin then _G.bloxfunOpenCoin(sym) end
end
local function hidden()
	local w = pg:FindFirstChild("Welcome")
	return w and w.Enabled
end

local gui = new("ScreenGui", { Name = "TrenchLife", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 30, ZIndexBehavior = Enum.ZIndexBehavior.Sibling }, pg)
local scale = new("UIScale", {}, gui)
local function rescale()
	local vp = workspace.CurrentCamera.ViewportSize
	scale.Scale = math.clamp(math.min(vp.X / 1920, vp.Y / 1080) * 1.05, 0.7, 1.1)
end
rescale(); workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(rescale)

------------------------------------------------------------------ alerts
local stack = new("Frame", { Name = "Alerts", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 86), Size = UDim2.fromOffset(440, 300) }, gui)
new("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 8), HorizontalAlignment = Enum.HorizontalAlignment.Center }, stack)
local order = 0
local function lines(a)
	local T = "$" .. string.upper(a.d or "")
	if a.kind == "whale" then return ("%s aped %.2f ROL into %s"):format(a.who or "Someone", a.sol or 0, T), "Whale buy  \u{00B7}  MC " .. money(a.mc)
	elseif a.kind == "grad" then return T .. " graduated", (a.name or "") .. "  \u{00B7}  MC " .. money(a.mc)
	elseif a.kind == "rug" then return (a.who or "The dev") .. " rugged " .. T, "The dev dumped their bag. You still hold it."
	elseif a.kind == "follow" then return ("%s %s %.2f ROL of %s"):format(a.who or "", a.side == "sell" and "sold" or "bought", a.sol or 0, T), "Someone you follow  \u{00B7}  MC " .. money(a.mc)
	elseif a.kind == "call" then return (a.who or "") .. " called " .. T, "Someone you follow  \u{00B7}  MC " .. money(a.mc)
	elseif a.kind == "chainwhale" then return ("%.1f ROL just went into %s"):format(a.sol or 0, T), "A real buy on pump.fun  \u{00B7}  MC " .. money(a.mc)
	elseif a.kind == "chaingrad" then return T .. " graduated on pump.fun", (a.name or "") .. "  \u{00B7}  MC " .. money(a.mc)
	elseif a.kind == "snipe" then return ("Sniper bought %.2f ROL of %s"):format(a.sol or 0, T), "Fresh launch  \u{00B7}  MC " .. money(a.mc) end
	return T, ""
end
local function showAlert(a)
	if hidden() then return end
	order += 1
	local kids = {}
	for _, c in ipairs(stack:GetChildren()) do if c:IsA("GuiObject") then table.insert(kids, c) end end
	if #kids >= 3 then table.sort(kids, function(x, y) return x.LayoutOrder < y.LayoutOrder end); kids[1]:Destroy() end
	local holder = new("Frame", { BackgroundTransparency = 1, Size = UDim2.fromOffset(440, 58), LayoutOrder = order }, stack)
	local card = new("TextButton", { AutoButtonColor = false, Text = "", BackgroundColor3 = GLASS, BackgroundTransparency = 0.18, Size = UDim2.fromScale(1, 1),
		Position = UDim2.fromOffset(0, -14) }, holder)
	card:SetAttribute("BloxSfxBound", true)
	corner(card, 12); hair(card)
	local bar = new("Frame", { BackgroundColor3 = KIND[a.kind] or TEXT, BorderSizePixel = 0, Position = UDim2.fromOffset(0, 12), Size = UDim2.new(0, 3, 1, -24) }, card)
	corner(bar, 2)
	head(card, a.head, 38, UDim2.fromOffset(14, 10))
	local l1, l2 = lines(a)
	new("TextLabel", { BackgroundTransparency = 1, Text = l1, FontFace = FB, TextSize = 16, TextColor3 = TEXT, TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd, Position = UDim2.fromOffset(62, 9), Size = UDim2.new(1, -76, 0, 20) }, card)
	new("TextLabel", { BackgroundTransparency = 1, Text = l2, FontFace = F, TextSize = 13, TextColor3 = DIM, TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd, Position = UDim2.fromOffset(62, 30), Size = UDim2.new(1, -76, 0, 18) }, card)
	card.Activated:Connect(function() if a.sym then openCoin(a.sym) end; holder:Destroy() end)
	card.BackgroundTransparency = 1
	TweenService:Create(card, TweenInfo.new(0.35, Enum.EasingStyle.Quint), { Position = UDim2.fromOffset(0, 0), BackgroundTransparency = 0.18 }):Play()
	task.delay(a.kind == "rug" and 9 or 6, function()
		if not holder.Parent then return end
		TweenService:Create(card, TweenInfo.new(0.4), { BackgroundTransparency = 1, Position = UDim2.fromOffset(0, -10) }):Play()
		for _, d in ipairs(card:GetDescendants()) do
			if d:IsA("TextLabel") then TweenService:Create(d, TweenInfo.new(0.3), { TextTransparency = 1 }):Play()
			elseif d:IsA("ImageLabel") then TweenService:Create(d, TweenInfo.new(0.3), { ImageTransparency = 1 }):Play() end
		end
		task.wait(0.42)
		holder:Destroy()
	end)
end

------------------------------------------------------------------ posters: P on the wall you face
UIS.InputBegan:Connect(function(input, gp)
	if gp or input.KeyCode ~= Enum.KeyCode.P then return end
	if (player:GetAttribute("Posters") or 0) <= 0 or UIS:GetFocusedTextBox() then return end
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not hum or hum.SeatPart then return end
	local cam = workspace.CurrentCamera
	local ray = cam:ViewportPointToRay(cam.ViewportSize.X / 2, cam.ViewportSize.Y / 2)
	local rp = RaycastParams.new(); rp.FilterType = Enum.RaycastFilterType.Exclude; rp.FilterDescendantsInstances = { char }
	local hit = workspace:Raycast(ray.Origin, ray.Direction * 80, rp)
	local headP = char:FindFirstChild("Head")
	if not hit or not headP or (hit.Position - headP.Position).Magnitude > 14 then
		if _G.TCToast then _G.TCToast("Face a wall up close to put a poster up") end
		return
	end
	EV:FireServer("poster", hit.Position, hit.Normal)
end)

------------------------------------------------------------------ soapbox: picker
local pickGui = new("ScreenGui", { Name = "TrenchLifePicker", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 31, Enabled = false }, pg)
local pickScale = new("UIScale", { Scale = scale.Scale }, pickGui)
scale:GetPropertyChangedSignal("Scale"):Connect(function() pickScale.Scale = scale.Scale end)
local pick = new("Frame", { BackgroundColor3 = GLASS, BackgroundTransparency = 0.08, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(380, 420) }, pickGui)
corner(pick, 14); hair(pick)
new("TextLabel", { BackgroundTransparency = 1, Text = "Go live", FontFace = FB, TextSize = 20, TextColor3 = TEXT, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(20, 14), Size = UDim2.fromOffset(200, 26) }, pick)
new("TextLabel", { BackgroundTransparency = 1, Text = "Pick the coin you're shilling. Everyone near the soapbox gets a buy button.", FontFace = F, TextSize = 14, TextColor3 = DIM, TextWrapped = true,
	TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, Position = UDim2.fromOffset(20, 42), Size = UDim2.new(1, -40, 0, 38) }, pick)
local pickX = new("TextButton", { Text = "\u{00D7}", FontFace = FB, TextSize = 20, TextColor3 = DIM, BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -10, 0, 8), Size = UDim2.fromOffset(30, 30) }, pick)
pickX:SetAttribute("BloxSfxBound", true)
pickX.Activated:Connect(function() pickGui.Enabled = false end)
local pickList = new("ScrollingFrame", { BackgroundTransparency = 1, BorderSizePixel = 0, Position = UDim2.fromOffset(12, 88), Size = UDim2.new(1, -24, 1, -100), CanvasSize = UDim2.new(),
	AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollBarThickness = 4 }, pick)
new("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 4) }, pickList)
local function showPicker(list)
	for _, c in ipairs(pickList:GetChildren()) do if c:IsA("GuiObject") then c:Destroy() end end
	for i, c in ipairs(list) do
		local b = new("TextButton", { AutoButtonColor = false, Text = "", BackgroundColor3 = Color3.fromRGB(27, 30, 36), BackgroundTransparency = 0.3, Size = UDim2.new(1, -6, 0, 52), LayoutOrder = i }, pickList)
		b:SetAttribute("BloxSfxBound", true)
		corner(b, 10)
		head(b, c.head, 36, UDim2.fromOffset(10, 8))
		new("TextLabel", { BackgroundTransparency = 1, Text = "$" .. string.upper(c.d), FontFace = FB, TextSize = 16, TextColor3 = TEXT, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(56, 0), Size = UDim2.new(1, -150, 1, 0) }, b)
		new("TextLabel", { BackgroundTransparency = 1, Text = "MC " .. money(c.mc), FontFace = FM, TextSize = 14, TextColor3 = DIM, TextXAlignment = Enum.TextXAlignment.Right, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -14, 0, 0), Size = UDim2.fromOffset(100, 52) }, b)
		b.MouseEnter:Connect(function() b.BackgroundTransparency = 0 end)
		b.MouseLeave:Connect(function() b.BackgroundTransparency = 0.3 end)
		b.Activated:Connect(function()
			pickGui.Enabled = false
			local ok, res = pcall(function() return FN:InvokeServer("go_live", c.sym) end)
			if not (ok and type(res) == "table" and res.ok) and _G.TCToast then _G.TCToast(ok and type(res) == "table" and res.err or "Could not go live") end
		end)
	end
	pickGui.Enabled = true
end
UIS.InputBegan:Connect(function(input) if input.KeyCode == Enum.KeyCode.Escape and pickGui.Enabled then pickGui.Enabled = false end end)

------------------------------------------------------------------ soapbox: the buy card for people nearby
local live
local buy = new("Frame", { Name = "LiveCard", BackgroundColor3 = GLASS, BackgroundTransparency = 0.18, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -150),
	Size = UDim2.fromOffset(470, 64), Visible = false }, gui)
corner(buy, 14); hair(buy)
local buyAv = new("ImageLabel", { BackgroundColor3 = Color3.fromRGB(35, 38, 45), Size = UDim2.fromOffset(40, 40), Position = UDim2.fromOffset(12, 12) }, buy)
new("UICorner", { CornerRadius = UDim.new(1, 0) }, buyAv)
local liveDot = new("Frame", { BackgroundColor3 = Color3.fromRGB(242, 72, 72), Size = UDim2.fromOffset(9, 9), Position = UDim2.fromOffset(44, 10) }, buy)
new("UICorner", { CornerRadius = UDim.new(1, 0) }, liveDot)
local buyT = new("TextLabel", { BackgroundTransparency = 1, Text = "", FontFace = FB, TextSize = 15, TextColor3 = TEXT, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd,
	Position = UDim2.fromOffset(64, 12), Size = UDim2.fromOffset(200, 20) }, buy)
local buyS = new("TextLabel", { BackgroundTransparency = 1, Text = "", FontFace = F, TextSize = 13, TextColor3 = DIM, TextXAlignment = Enum.TextXAlignment.Left,
	Position = UDim2.fromOffset(64, 32), Size = UDim2.fromOffset(200, 18) }, buy)
for i, amt in ipairs({ 0.1, 0.5, 1 }) do
	local b = new("TextButton", { AutoButtonColor = false, Text = (amt < 1 and tostring(amt) or "1") .. " ROL", FontFace = FB, TextSize = 14, TextColor3 = Color3.fromRGB(10, 26, 22),
		BackgroundColor3 = Color3.fromRGB(78, 216, 190), AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12 - (3 - i) * 66, 0.5, 0), Size = UDim2.fromOffset(60, 34) }, buy)
	b:SetAttribute("BloxSfxBound", true)
	corner(b, 9)
	b.MouseEnter:Connect(function() b.BackgroundColor3 = Color3.fromRGB(120, 232, 210) end)
	b.MouseLeave:Connect(function() b.BackgroundColor3 = Color3.fromRGB(78, 216, 190) end)
	b.Activated:Connect(function() if live then GE.TradeCoin:FireServer(live.sym, "buy", amt) end end)
end
local function renderLive()
	if not live then return end
	buyAv.Image = "rbxthumb://type=AvatarHeadShot&id=" .. tostring(live.uid) .. "&w=150&h=150"
	buyT.Text = live.name .. " is shilling $" .. string.upper(live.d)
	buyS.Text = ("MC %s  \u{00B7}  %d watching"):format(money(live.mc or 0), live.viewers or 0)
end
RunService.Heartbeat:Connect(function()
	local show = false
	if live and live.uid ~= player.UserId and not hidden() then
		local r = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		local term = pg:FindFirstChild("PulseTerminal")
		show = r ~= nil and (r.Position - live.pos).Magnitude < 45 and not (term and term.Enabled)
	end
	buy.Visible = show
end)

------------------------------------------------------------------ server events
EV.OnClientEvent:Connect(function(kind, a, b)
	if kind == "alert" and type(a) == "table" then showAlert(a)
	elseif kind == "pick_live" and type(a) == "table" then showPicker(a)
	elseif kind == "live" and type(a) == "table" then live = a; renderLive()
	elseif kind == "live_upd" and type(a) == "table" and live then live.viewers = a.viewers; live.mc = a.mc; renderLive()
	elseif kind == "live_end" then live = nil
	elseif kind == "room" and _G.TCRoomMessage then _G.TCRoomMessage(a, b)     -- TrenchOS Trenches > Holders
	end
end)

------------------------------------------------------------------ source badges (2026-10-22, user): where a coin lives
-- On the corner of every coin icon on Pulse (rows + the coin page): a pump.fun pill for live coins from the real chain
-- (RealCoins, snapshot.live), a gold "TC" for coins launched in Trench County. Pure UI shapes, no images.
local function badge(parent, live, z)
	local old = parent:FindFirstChild("SrcBadge")
	if old and old:GetAttribute("Live") == live then return old end
	if old then old:Destroy() end
	local b = new("Frame", { Name = "SrcBadge", BackgroundColor3 = Color3.fromRGB(16, 18, 22), Size = UDim2.fromOffset(20, 20), ZIndex = z or 20 }, nil)
	b:SetAttribute("Live", live)
	corner(b, 6)
	new("UIStroke", { Color = Color3.fromRGB(70, 76, 88), Transparency = 0.2, Thickness = 1 }, b)
	if live then
		local pill = new("Frame", { BackgroundColor3 = Color3.new(1, 1, 1), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(15, 7), Rotation = -45, ZIndex = b.ZIndex + 1 }, b)
		new("UICorner", { CornerRadius = UDim.new(1, 0) }, pill)
		new("UIGradient", { Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(94, 214, 132)), ColorSequenceKeypoint.new(0.499, Color3.fromRGB(94, 214, 132)),
			ColorSequenceKeypoint.new(0.501, Color3.fromRGB(246, 246, 242)), ColorSequenceKeypoint.new(1, Color3.fromRGB(246, 246, 242)) }) }, pill)
		new("UIStroke", { Color = Color3.fromRGB(10, 12, 14), Thickness = 1 }, pill)
	else
		new("TextLabel", { BackgroundTransparency = 1, Text = "TC", FontFace = FB, TextSize = 10, TextColor3 = Color3.fromRGB(255, 201, 51),
			Size = UDim2.fromScale(1, 1), ZIndex = b.ZIndex + 1 }, b)
	end
	b.Parent = parent
	return b
end
local liveOf = {}
local function noteMarket(snap)
	if type(snap) ~= "table" then return end
	for sym, s in pairs(snap) do if type(s) == "table" then liveOf[s.symbol or sym] = s.live == true end end
end
task.spawn(function()
	local ok, m = pcall(function() return GE:WaitForChild("GetMarketData", 20):InvokeServer() end)
	if ok then noteMarket(m) end
end)
GE:WaitForChild("MarketUpdate").OnClientEvent:Connect(noteMarket)
-- Pulse rows: wrap the card hook (PulseExtras sets it; Client calls it at the end of placeCard)
task.spawn(function()
	for _ = 1, 120 do
		local f = _G.bloxfunOnCard
		if f and not _G.TCBadgeWrapped then
			_G.TCBadgeWrapped = true
			_G.bloxfunOnCard = function(card, snap)
				f(card, snap)
				if typeof(card) == "Instance" and type(snap) == "table" then   -- the official coin ($TC, RealCoins HomeSymbol) is not a Pulse row: it lives on the PC desktop (user 2026-10-24)
					local home = RS:GetAttribute("HomeSymbol")
					if home ~= nil and snap.symbol == home then
						card.Visible = false
						if not card:GetAttribute("HomeHeld") then   -- Client's search filter re-shows rows right after this hook
							card:SetAttribute("HomeHeld", true)
							card:GetPropertyChangedSignal("Visible"):Connect(function()
								if card.Visible and card.Name == RS:GetAttribute("HomeSymbol") then card.Visible = false end
							end)
						end
					end
				end
				if typeof(card) == "Instance" and type(snap) == "table" and snap.devSold then   -- live coin: the dev sold half their bag or more (read on Solana)
					local chips = card:FindFirstChild("Chips")
					if chips and chips:IsA("TextLabel") and not chips.Text:find(">SOLD<", 1, true) then
						-- in place of the dev's % (appended text ran into the "by <dev>" line)
						chips.Text = chips.Text:gsub('<font color="#%x+">[%d%.]+%%</font>', '<font color="#f26d7e">SOLD</font>', 1)
					end
				end
				if typeof(card) == "Instance" and type(snap) == "table" then
					local b = badge(card, snap.live == true, 30)
					if _G.TCHoldSource then _G.TCHoldSource(card) end
					if card.Visible and _G.TCShowSrc then
						local home = RS:GetAttribute("HomeSymbol")
						if (snap.live == true and not (_G.TCShowSrc and _G.TCShowSrc.pump)) or (snap.live ~= true and not (_G.TCShowSrc and _G.TCShowSrc.tc)) or (home and card.Name == home) then card.Visible = false end
					end
					b.Position = UDim2.fromOffset(14 + 54 - 15, 16 + 54 - 15)   -- over the icon's bottom-right corner
				end
			end
			return
		end
		task.wait(0.5)
	end
end)
-- the coin page header icon (Client marks it with RenderedSymbol)
task.spawn(function()
	local term = pg:WaitForChild("PulseTerminal", 60)
	if not term then return end
	local icon
	while true do
		task.wait(0.4)
		if term.Enabled then
			if not (icon and icon.Parent) then
				icon = nil
				for _, d in ipairs(term:GetDescendants()) do
					if d:IsA("GuiObject") and d:GetAttribute("RenderedSymbol") ~= nil then icon = d; break end
				end
			end
			local sym = icon and icon:GetAttribute("RenderedSymbol")
			if icon and sym and icon.Parent then
				local b = badge(icon.Parent, liveOf[sym] == true, icon.ZIndex + 5)
				b.AnchorPoint = Vector2.new(1, 1)
				-- the header icon is sized and placed in offsets: sit on its bottom-right corner
				b.Position = UDim2.new(icon.Position.X.Scale, icon.Position.X.Offset + icon.Size.X.Offset + 5, icon.Position.Y.Scale, icon.Position.Y.Offset + icon.Size.Y.Offset + 5)
				b.Visible = icon.Visible
			end
		end
	end
end)

------------------------------------------------------------------ show / hide pump.fun and TC coins on Pulse (2026-10-22, user)
-- Two toggles left of the terminal's search bar. They ride on Client's search filter (_G.bloxfunApplyTerminalSearch),
-- which every placeCard calls, so a hidden source stays hidden as rows arrive. Rows are in UIListLayouts: no gaps.
local showSrc = { pump = true, tc = true }
-- 2026-10-24 (user: the toggles stopped working): every live price tick re-places rows and Client's search filter switches
-- them all back on, so a row whose source is off (or the official coin) is held hidden whenever it turns visible
local function srcHidden(card)
	local home = RS:GetAttribute("HomeSymbol")
	if home and card.Name == home then return true end
	local b = card:FindFirstChild("SrcBadge")
	if not b then return false end
	local live = b:GetAttribute("Live") == true
	return (live and not showSrc.pump) or (not live and not showSrc.tc)
end
local function holdCard(card)
	if not card:IsA("GuiObject") or card:GetAttribute("SrcHeld") then return end
	card:SetAttribute("SrcHeld", true)
	card:GetPropertyChangedSignal("Visible"):Connect(function()
		if card.Visible and srcHidden(card) then card.Visible = false end
	end)
end
_G.TCHoldSource = holdCard
_G.TCShowSrc = showSrc
local function applySource()
	local term = pg:FindFirstChild("PulseTerminal")
	if not term then return end
	for _, col in ipairs(term:GetDescendants()) do
		if col:IsA("ScrollingFrame") and col:GetAttribute("Lane") ~= nil then
			for _, card in ipairs(col:GetChildren()) do
				if card:IsA("GuiObject") then
					holdCard(card)
					if card.Visible and srcHidden(card) then card.Visible = false end
				end
			end
		end
	end
end
task.spawn(function()
	for _ = 1, 120 do
		local f = _G.bloxfunApplyTerminalSearch
		if f and not _G.TCSourceWrapped then
			_G.TCSourceWrapped = true
			_G.bloxfunApplyTerminalSearch = function(...) f(...); applySource() end
			return
		end
		task.wait(0.5)
	end
end)
local function refilter()
	if _G.bloxfunApplyTerminalSearch then pcall(_G.bloxfunApplyTerminalSearch) else applySource() end
end
task.spawn(function()
	local term = pg:WaitForChild("PulseTerminal", 60)
	if not term then return end
	local box
	for _ = 1, 60 do
		for _, d in ipairs(term:GetDescendants()) do
			if d:IsA("TextBox") and tostring(d.PlaceholderText):lower():find("search", 1, true) then box = d; break end
		end
		if box then break end
		task.wait(1)
	end
	if not box then return end
	local bar = box.Parent        -- the search bar frame
	local host = bar.Parent
	local wrap = new("Frame", { Name = "SourceFilter", BackgroundTransparency = 1, ZIndex = bar.ZIndex }, host)
	new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 6), HorizontalAlignment = Enum.HorizontalAlignment.Right,
		VerticalAlignment = Enum.VerticalAlignment.Center, SortOrder = Enum.SortOrder.LayoutOrder }, wrap)
	local function toggle(key, label, order)
		local b = new("TextButton", { Name = "Src_" .. key, AutoButtonColor = false, Text = "", BackgroundColor3 = Color3.fromRGB(18, 26, 44),
			AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.new(0, 0, 1, 0), LayoutOrder = order, ZIndex = bar.ZIndex + 1 }, wrap)
		b:SetAttribute("BloxSfxBound", true)
		corner(b, 8)
		local st = new("UIStroke", { Color = Color3.fromRGB(46, 62, 96), Thickness = 1 }, b)
		new("UIPadding", { PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 10) }, b)
		new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 6), VerticalAlignment = Enum.VerticalAlignment.Center }, b)
		local ic = badge(b, key == "pump", b.ZIndex + 1)
		ic.Size = UDim2.fromOffset(20, 20); ic.LayoutOrder = 1
		local lab = new("TextLabel", { BackgroundTransparency = 1, Text = label, FontFace = FB, TextSize = 13, TextColor3 = Color3.fromRGB(220, 228, 244),
			AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.new(0, 0, 1, 0), LayoutOrder = 2, ZIndex = b.ZIndex + 1 }, b)
		local function paint()
			local on = showSrc[key]
			lab.TextColor3 = on and Color3.fromRGB(220, 228, 244) or Color3.fromRGB(96, 106, 126)
			st.Color = on and (key == "pump" and Color3.fromRGB(94, 214, 132) or Color3.fromRGB(255, 201, 51)) or Color3.fromRGB(46, 62, 96)
			ic.BackgroundTransparency = on and 0 or 0.6
			for _, d in ipairs(ic:GetDescendants()) do
				if d:IsA("GuiObject") then d.BackgroundTransparency = on and 0 or 0.6 end
				if d:IsA("TextLabel") then d.TextTransparency = on and 0 or 0.6 end
			end
		end
		b.Activated:Connect(function()
			showSrc[key] = not showSrc[key]
			if not showSrc.pump and not showSrc.tc then showSrc[key == "pump" and "tc" or "pump"] = true end   -- never hide everything
			paint(); refilter()
			_G.TCSourcePaint()
		end)
		return paint
	end
	local p1 = toggle("pump", "pump.fun", 1)
	local p2 = toggle("tc", "Trench County", 2)
	_G.TCSourcePaint = function() p1(); p2() end
	p1(); p2()
	-- sit just left of the search bar, same height, whatever its anchor
	game:GetService("RunService").Heartbeat:Connect(function()
		if not term.Enabled then return end
		local s, o = 1, host                    -- the terminal works in design units under a UIScale
		while o do local u = o:FindFirstChildOfClass("UIScale"); if u then s *= u.Scale end; o = o.Parent end
		if s <= 0 then return end
		wrap.AnchorPoint = Vector2.new(1, 0)
		wrap.Size = UDim2.fromOffset(330, bar.AbsoluteSize.Y / s)
		local x = (bar.AbsolutePosition.X - host.AbsolutePosition.X) / s - 10
		local y = (bar.AbsolutePosition.Y - host.AbsolutePosition.Y) / s
		wrap.Position = UDim2.fromOffset(x, y)
		wrap.Visible = bar.Visible and box.Visible
	end)
end)

------------------------------------------------------------------ player info card (2026-10-22, user: off the nametag, on a click)
-- Click (or tap) another player while not holding a tool: a smoked-glass card on the right with their rank, dev record
-- (launches, graduated, rugs, a recent rug), caller score, realised P&L, best coins and a Follow button. x / Escape close.
local profGui = new("ScreenGui", { Name = "TrenchProfile", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 29, Enabled = false }, pg)
local profScale = new("UIScale", { Scale = scale.Scale }, profGui)
scale:GetPropertyChangedSignal("Scale"):Connect(function() profScale.Scale = scale.Scale end)
local pc = new("Frame", { BackgroundColor3 = GLASS, BackgroundTransparency = 0.12, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -28, 0.46, 0),
	Size = UDim2.fromOffset(360, 0), AutomaticSize = Enum.AutomaticSize.Y }, profGui)
corner(pc, 16); hair(pc)
new("UIPadding", { PaddingLeft = UDim.new(0, 18), PaddingRight = UDim.new(0, 18), PaddingTop = UDim.new(0, 16), PaddingBottom = UDim.new(0, 18) }, pc)
new("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 12) }, pc)
local function lbl(parent, t, font, size, color, props)
	local l = new("TextLabel", { BackgroundTransparency = 1, Text = t, FontFace = font, TextSize = size, TextColor3 = color, TextXAlignment = Enum.TextXAlignment.Left,
		Size = UDim2.new(1, 0, 0, size + 4), TextTruncate = Enum.TextTruncate.AtEnd }, nil)
	for k, v in pairs(props or {}) do l[k] = v end
	l.Parent = parent
	return l
end
-- header
local ph = new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 64), LayoutOrder = 1 }, pc)
local pav = new("ImageLabel", { BackgroundColor3 = Color3.fromRGB(35, 38, 45), Size = UDim2.fromOffset(64, 64) }, ph)
new("UICorner", { CornerRadius = UDim.new(1, 0) }, pav)
local pname = lbl(ph, "", FB, 20, TEXT, { Position = UDim2.fromOffset(78, 6), Size = UDim2.new(1, -110, 0, 24) })
local phandle = lbl(ph, "", F, 14, DIM, { Position = UDim2.fromOffset(78, 30), Size = UDim2.new(1, -110, 0, 18) })
local prank = new("TextLabel", { BackgroundColor3 = Color3.fromRGB(255, 201, 51), BackgroundTransparency = 0.82, Text = "", FontFace = FB, TextSize = 12,
	TextColor3 = Color3.fromRGB(255, 214, 110), AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 18), Position = UDim2.fromOffset(78, 48) }, ph)
corner(prank, 5); new("UIPadding", { PaddingLeft = UDim.new(0, 7), PaddingRight = UDim.new(0, 7) }, prank)
local px = new("TextButton", { Text = "\u{00D7}", FontFace = FB, TextSize = 22, TextColor3 = DIM, BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, 6, 0, -6), Size = UDim2.fromOffset(30, 30) }, ph)
px:SetAttribute("BloxSfxBound", true)
-- the rug banner
local prug = new("TextLabel", { BackgroundColor3 = Color3.fromRGB(242, 109, 126), BackgroundTransparency = 0.8, Text = "", FontFace = FB, TextSize = 14,
	TextColor3 = Color3.fromRGB(255, 160, 170), Size = UDim2.new(1, 0, 0, 30), LayoutOrder = 2 }, pc)
corner(prug, 8)
-- stats: 3 x 2
local grid = new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 120), LayoutOrder = 3 }, pc)
new("UIGridLayout", { CellSize = UDim2.new(1 / 3, -6, 0, 56), CellPadding = UDim2.fromOffset(8, 8), SortOrder = Enum.SortOrder.LayoutOrder }, grid)
local stat = {}
for i, k in ipairs({ { "launches", "Launches" }, { "grads", "Graduated" }, { "rugs", "Rugs" }, { "caller", "Caller score" }, { "calls", "Calls" }, { "pnl", "Realised P&L" } }) do
	local c = new("Frame", { BackgroundColor3 = Color3.fromRGB(27, 30, 36), BackgroundTransparency = 0.2, LayoutOrder = i }, grid)
	corner(c, 10)
	stat[k[1]] = lbl(c, "", FB, 18, TEXT, { Position = UDim2.fromOffset(10, 8), Size = UDim2.new(1, -16, 0, 22) })
	lbl(c, k[2], F, 11, DIM, { Position = UDim2.fromOffset(10, 31), Size = UDim2.new(1, -16, 0, 14) })
end
-- best coins
local pbestT = lbl(pc, "Best coins", FM, 13, DIM, { LayoutOrder = 4 })
local pbest = new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 5 }, pc)
new("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 6) }, pbest)
-- follow
local pfollow = new("TextButton", { AutoButtonColor = false, Text = "Follow", FontFace = FB, TextSize = 15, TextColor3 = Color3.fromRGB(10, 26, 22),
	BackgroundColor3 = Color3.fromRGB(78, 216, 190), Size = UDim2.new(1, 0, 0, 38), LayoutOrder = 6 }, pc)
pfollow:SetAttribute("BloxSfxBound", true)
corner(pfollow, 10)
local profUid, profFollowing
local function closeProfile() profGui.Enabled = false; profUid = nil end
local function paintFollow()
	pfollow.Text = profFollowing and "Following" or "Follow"
	pfollow.BackgroundColor3 = profFollowing and Color3.fromRGB(34, 37, 44) or Color3.fromRGB(78, 216, 190)
	pfollow.TextColor3 = profFollowing and TEXT or Color3.fromRGB(10, 26, 22)
end
px.Activated:Connect(closeProfile)
pfollow.Activated:Connect(function()
	if not profUid then return end
	local want = not profFollowing
	local ok, r = pcall(function() return FN:InvokeServer("follow", profUid, want) end)
	if ok and type(r) == "table" and r.ok then profFollowing = want; paintFollow()
	elseif _G.TCToast then _G.TCToast(ok and type(r) == "table" and r.err or "Try again") end
end)
local function openProfile(uid)
	local ok, r = pcall(function() return FN:InvokeServer("profile", uid) end)
	if not (ok and type(r) == "table" and r.ok) then return end
	profUid, profFollowing = uid, r.following
	pav.Image = "rbxthumb://type=AvatarHeadShot&id=" .. uid .. "&w=150&h=150"
	pname.Text = r.display or r.name
	phandle.Text = "@" .. tostring(r.name)
	prank.Text = string.upper(tostring(r.rank or ""))
	prank.Visible = (r.rank or "") ~= ""
	prug.Visible = r.rugged ~= nil
	prug.Text = r.rugged and ("Rugged $" .. string.upper(r.rugged) .. " recently") or ""
	stat.launches.Text = tostring(r.launches or 0)
	stat.grads.Text = tostring(r.grads or 0); stat.grads.TextColor3 = (r.grads or 0) > 0 and Color3.fromRGB(78, 216, 190) or TEXT
	stat.rugs.Text = tostring(r.rugs or 0); stat.rugs.TextColor3 = (r.rugs or 0) > 0 and Color3.fromRGB(242, 109, 126) or TEXT
	stat.caller.Text = r.caller and ("%.1fx"):format(r.caller) or "\u{2014}"; stat.caller.TextColor3 = r.caller and Color3.fromRGB(255, 201, 51) or TEXT
	stat.calls.Text = tostring(r.calls or 0)
	local pnl = tonumber(r.pnl) or 0
	stat.pnl.Text = (pnl >= 0 and "+" or "-") .. money(math.abs(pnl) * (r.rate or 120))
	stat.pnl.TextColor3 = pnl >= 0 and Color3.fromRGB(78, 216, 190) or Color3.fromRGB(242, 109, 126)
	for _, c in ipairs(pbest:GetChildren()) do if c:IsA("GuiObject") then c:Destroy() end end
	pbestT.Visible = #(r.top or {}) > 0
	for i, c in ipairs(r.top or {}) do
		local row = new("TextButton", { AutoButtonColor = false, Text = "", BackgroundColor3 = Color3.fromRGB(27, 30, 36), BackgroundTransparency = 0.25, Size = UDim2.new(1, 0, 0, 40), LayoutOrder = i }, pbest)
		row:SetAttribute("BloxSfxBound", true)
		corner(row, 9)
		head(row, c.head, 28, UDim2.fromOffset(7, 6))
		lbl(row, "$" .. string.upper(c.d or ""), FB, 15, TEXT, { Position = UDim2.fromOffset(44, 10), Size = UDim2.new(0.5, 0, 0, 20) })
		lbl(row, "MC " .. money(c.mc) .. (c.grad and "  \u{00B7}  GRAD" or ""), FM, 13, c.grad and Color3.fromRGB(78, 216, 190) or DIM,
			{ AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -10, 0, 11), Size = UDim2.fromOffset(150, 18), TextXAlignment = Enum.TextXAlignment.Right })
		row.Activated:Connect(function() openCoin(c.sym) end)
	end
	pfollow.Visible = not r.me
	paintFollow()
	profGui.Enabled = true
end
UIS.InputBegan:Connect(function(input, gp)
	if input.KeyCode == Enum.KeyCode.Escape and profGui.Enabled then closeProfile(); return end
	if gp then return end
	if input.UserInputType ~= Enum.UserInputType.MouseButton1 and input.UserInputType ~= Enum.UserInputType.Touch then return end
	local char = player.Character
	if not char or char:FindFirstChildOfClass("Tool") then return end      -- holding a gun / item: the click is theirs
	if hidden() then return end
	local cam = workspace.CurrentCamera
	local pos = input.UserInputType == Enum.UserInputType.Touch and Vector2.new(input.Position.X, input.Position.Y) or UIS:GetMouseLocation()
	if UIS.MouseBehavior == Enum.MouseBehavior.LockCenter then pos = cam.ViewportSize / 2 end
	local ray = cam:ViewportPointToRay(pos.X, pos.Y)
	local rp = RaycastParams.new(); rp.FilterType = Enum.RaycastFilterType.Exclude; rp.FilterDescendantsInstances = { char }
	local hit = workspace:Raycast(ray.Origin, ray.Direction * 250, rp)
	local m = hit and hit.Instance:FindFirstAncestorOfClass("Model")
	while m and not m:FindFirstChildOfClass("Humanoid") do m = m:FindFirstAncestorOfClass("Model") end
	local who = m and Players:GetPlayerFromCharacter(m)
	if who and who ~= player then task.spawn(openProfile, who.UserId) end
end)
Players.PlayerRemoving:Connect(function(p) if profUid == p.UserId then closeProfile() end end)

------------------------------------------------------------------ open positions strip (2026-10-23, user)
-- The Pulse terminal's top strip used to be a "LIVE" tape of everyone's buys and sells (mostly bots). It now shows your own
-- open positions: coin head + source badge, $TICKER, what the bag pays if you sell it all now (the curve / pool's real
-- sell quote, not tokens x spot price), and P&L against what you paid. Click one to open the coin. Client's tape (TickerFlow)
-- keeps running underneath, hidden, not deleted.
do
	local BC = require(RS:WaitForChild("BondingCurve"))
	local UP, DOWN, GOLD = Color3.fromRGB(78, 216, 190), Color3.fromRGB(242, 109, 126), Color3.fromRGB(255, 201, 51)
	local MONO = Font.new("rbxasset://fonts/families/RobotoMono.json", Enum.FontWeight.Medium)
	local mkt, port, basis = {}, {}, {}
	local strip, flow, sumLbl, emptyLbl
	local chips = {}            -- symbol -> { btn, val, pnl }
	local dirty, lastDraw = true, 0

	local function sellQuote(s, amt)
		if s.phase == "curve" then return BC.solOut(s.realSol or 0, s.tokensSold or 0, amt, s.live == true) end
		return BC.lpSolOut(s.lpSol or 0, s.lpTokens or 0, amt)
	end
	local function rol(n)
		if n >= 100 then return ("%.0f"):format(n) elseif n >= 10 then return ("%.1f"):format(n) elseif n >= 0.01 then return ("%.2f"):format(n) end
		return ("%.3f"):format(n)
	end
	local function pct(p)
		if p ~= p or p == math.huge then return "" end
		local a = math.abs(p * 100)
		return (p >= 0 and "+" or "-") .. (a >= 1000 and ("%.0fx"):format(p + 1) or a >= 100 and ("%.0f%%"):format(a) or ("%.1f%%"):format(a))
	end
	local function show(sym)
		local s = mkt[sym]
		local raw = sym:gsub("\226\128\139", ""):gsub("\226\129\160", "")
		return s and s.symbol and s.symbol:gsub("\226\128\139", ""):gsub("\226\129\160", "") or raw
	end

	local function loadPlayer()
		local ok, d = pcall(function() return GE.GetPlayerData:InvokeServer() end)
		if ok and type(d) == "table" then port = d.portfolio or {}; basis = d.costBasis or {}; dirty = true end
	end
	local function loadMarket()
		local ok, m = pcall(function() return GE.GetMarketData:InvokeServer() end)
		if ok and type(m) == "table" then
			mkt = {}
			for k, s in pairs(m) do if type(s) == "table" then mkt[s.symbol or k] = s end end
			dirty = true
		end
	end

	local function build()
		if strip and strip.Parent then return true end
		local term = pg:FindFirstChild("PulseTerminal")
		local ts = term and term:FindFirstChild("TickerStrip", true)
		if not ts then return false end
		strip = ts
		local tf = ts:FindFirstChild("TickerFlow")
		if tf then tf.Visible = false end
		for _, c in ipairs(ts:GetChildren()) do
			if c:IsA("TextLabel") and c.Text:find("LIVE") then c.Visible = false end
		end
		new("TextLabel", { Name = "PosLabel", BackgroundTransparency = 1, Text = "POSITIONS", FontFace = FB, TextSize = 11, TextColor3 = DIM,
			TextXAlignment = Enum.TextXAlignment.Left, Size = UDim2.new(0, 80, 1, 0), Position = UDim2.fromOffset(12, 0) }, ts)
		flow = new("Frame", { Name = "PositionsFlow", BackgroundTransparency = 1, ClipsDescendants = true,
			Size = UDim2.new(1, -96 - 200, 1, 0), Position = UDim2.fromOffset(90, 0) }, ts)
		new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, SortOrder = Enum.SortOrder.LayoutOrder,
			VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 6) }, flow)
		emptyLbl = new("TextLabel", { BackgroundTransparency = 1, Text = "No open positions. Buy a coin and it shows here.", FontFace = F, TextSize = 12,
			TextColor3 = DIM, TextTransparency = 0.25, TextXAlignment = Enum.TextXAlignment.Left, Size = UDim2.new(1, 0, 1, 0), LayoutOrder = 1e6 }, flow)
		sumLbl = new("TextLabel", { Name = "PosTotal", BackgroundTransparency = 1, RichText = true, Text = "", FontFace = MONO, TextSize = 12, TextColor3 = TEXT,
			TextXAlignment = Enum.TextXAlignment.Right, AnchorPoint = Vector2.new(1, 0), Size = UDim2.new(0, 200, 1, 0), Position = UDim2.new(1, -12, 0, 0) }, ts)
		chips = {}
		return true
	end

	local function chipFor(sym, s)
		local c = chips[sym]
		if c and c.btn.Parent then return c end
		local btn = new("TextButton", { Name = "Pos", Text = "", AutoButtonColor = false, BackgroundColor3 = Color3.fromRGB(20, 28, 44),
			BackgroundTransparency = 0.15, Size = UDim2.fromOffset(0, 20), AutomaticSize = Enum.AutomaticSize.X }, flow)
		corner(btn, 6)
		local st = new("UIStroke", { Color = Color3.new(1, 1, 1), Transparency = 0.9, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, btn)
		new("UIPadding", { PaddingLeft = UDim.new(0, 3), PaddingRight = UDim.new(0, 8) }, btn)
		new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, SortOrder = Enum.SortOrder.LayoutOrder,
			VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 6) }, btn)
		local hold = new("Frame", { BackgroundTransparency = 1, Size = UDim2.fromOffset(16, 16), LayoutOrder = 1 }, btn)
		local ic = head(hold, { seed = s.iconSeed, h1 = s.iconHue, h2 = s.iconHue2 }, 16, UDim2.fromOffset(0, 0))
		local b = badge(hold, s.live == true, (ic.ZIndex or 1) + 3)
		new("UIScale", { Scale = 0.55 }, b)
		b.AnchorPoint = Vector2.new(0.5, 0.5); b.Position = UDim2.fromOffset(15, 15)
		new("TextLabel", { BackgroundTransparency = 1, Text = "$" .. show(sym), FontFace = FB, TextSize = 12, TextColor3 = TEXT,
			AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 20), LayoutOrder = 2 }, btn)
		local val = new("TextLabel", { BackgroundTransparency = 1, Text = "", FontFace = MONO, TextSize = 11, TextColor3 = TEXT,
			AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 20), LayoutOrder = 3 }, btn)
		local pnl = new("TextLabel", { BackgroundTransparency = 1, Text = "", FontFace = MONO, TextSize = 11, TextColor3 = UP,
			AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 20), LayoutOrder = 4 }, btn)
		btn.MouseEnter:Connect(function() st.Transparency = 0.7; btn.BackgroundTransparency = 0 end)
		btn.MouseLeave:Connect(function() st.Transparency = 0.9; btn.BackgroundTransparency = 0.15 end)
		btn.MouseButton1Click:Connect(function() openCoin(sym) end)
		c = { btn = btn, val = val, pnl = pnl }
		chips[sym] = c
		return c
	end

	local function draw()
		if not build() then return end
		local rows, totV, totB = {}, 0, 0
		for sym, amt in pairs(port) do
			local s = mkt[sym]
			if s and type(amt) == "number" and amt >= 1 then
				local v = sellQuote(s, amt)
				if v >= 0.0005 then
					local b = tonumber(basis[sym]) or 0
					table.insert(rows, { sym = sym, s = s, v = v, b = b })
					totV += v; totB += b
				end
			end
		end
		table.sort(rows, function(a, b) return a.v > b.v end)
		local keep = {}
		for i, r in ipairs(rows) do
			keep[r.sym] = true
			local c = chipFor(r.sym, r.s)
			c.btn.LayoutOrder = i
			c.val.Text = rol(r.v) .. " ROL"
			if r.b > 0 then
				local p = r.v / r.b - 1
				c.pnl.Text = pct(p); c.pnl.TextColor3 = p >= 0 and UP or DOWN; c.pnl.Visible = true
			else
				c.pnl.Visible = false
			end
		end
		for sym, c in pairs(chips) do if not keep[sym] then c.btn:Destroy(); chips[sym] = nil end end
		emptyLbl.Visible = #rows == 0
		if #rows == 0 then
			sumLbl.Text = ""
		else
			local p = totB > 0 and (totV / totB - 1) or 0
			local hex = p >= 0 and "4ed8be" or "f26d7e"
			sumLbl.Text = ("<font color='#9ca2ac'>%d open</font>  %s ROL  <font color='#%s'>%s</font>"):format(#rows, rol(totV), hex, totB > 0 and pct(p) or "")
		end
	end

	-- your own trades change the portfolio: Client gets UpdateStats after every buy / sell
	local pending = false
	local function reloadSoon()
		if pending then return end
		pending = true
		task.delay(0.4, function() pending = false; loadPlayer() end)
	end
	GE:WaitForChild("UpdateStats").OnClientEvent:Connect(reloadSoon)
	GE:WaitForChild("TradeOccurred").OnClientEvent:Connect(function(t)
		if type(t) == "table" and t.symbol and type(t.snapshot) == "table" then mkt[t.symbol] = t.snapshot; dirty = true end
		if type(t) == "table" and t.uid == player.UserId then reloadSoon() end
	end)
	GE:WaitForChild("MarketUpdate").OnClientEvent:Connect(function(snap)
		if type(snap) ~= "table" then return end
		if snap.symbol then mkt[snap.symbol] = snap else
			for k, s in pairs(snap) do if type(s) == "table" then mkt[s.symbol or k] = s end end
		end
		dirty = true
	end)
	task.spawn(function()
		loadMarket(); loadPlayer()
		local n = 0
		while true do
			task.wait(0.5)
			n += 1
			if n % 60 == 0 then loadPlayer() end     -- a slow resync (sniper fills, restored live coins)
			-- drawn even while the terminal is shut (cheap: chips are reused), so it is current the moment the PC opens it
			if (dirty and os.clock() - lastDraw > 1) or os.clock() - lastDraw > 3 then
				dirty = false; lastDraw = os.clock()
				pcall(draw)
			end
		end
	end)
end

-- the Tab player board opens this card by user id (2026-10-23)
_G.TCOpenProfile = function(uid) task.spawn(openProfile, uid) end
