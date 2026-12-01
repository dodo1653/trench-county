-- StarterPlayerScripts.PlayerBoard (2026-10-23, user: rework the Tab leaderboard with the real Rolana and $ icons; second
-- pass: the first card read as flashy, keep the original list's spot and plainness, no ranks).
-- Replaces Roblox's player list (CoreGui PlayerList off; the leaderstats folder stays) in the same place, top right, and
-- in the same quiet manner: one smoked-glass card (the top HUD cards' look), the name on the left, cash, bank savings and
-- ROL on the right under the HUD's own icons (the CASH card's green $, a silver-blue bank, the ROLANA mark). Tab toggles it.
-- Numbers: player attributes Cash / Bank / ROL / NetWorth (Server, every 2 s); rows sorted by net worth.
local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local StarterGui = game:GetService("StarterGui")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local player = Players.LocalPlayer
local pg = player:WaitForChild("PlayerGui")

local BS = "rbxasset://fonts/families/BuilderSans.json"
local FM, FS = Font.new(BS, Enum.FontWeight.Medium), Font.new(BS, Enum.FontWeight.SemiBold)
local INK, DIM = Color3.fromRGB(236, 236, 234), Color3.fromRGB(160, 164, 170)

for _ = 1, 20 do
	if pcall(function() StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, false) end) then break end
	task.wait(0.5)
end

local function new(class, props, parent)
	local o = Instance.new(class)
	for k, v in pairs(props) do o[k] = v end
	if parent then o.Parent = parent end
	return o
end
local function cash(n)
	n = math.floor(tonumber(n) or 0)
	if n >= 1e6 then return ("%.2fM"):format(n / 1e6) elseif n >= 1e5 then return ("%.0fK"):format(n / 1e3) end
	return (tostring(n):reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", ""))
end
local function rol(n)
	n = tonumber(n) or 0
	if n >= 1e4 then return ("%.1fK"):format(n / 1e3) elseif n >= 100 then return ("%.0f"):format(n) end
	return ("%.2f"):format(n)
end

------------------------------------------------------------------ the list (where Roblox's player list sat)
-- one smoked-glass card in the top HUD cards' style (user 2026-10-23: the colours have to read as one piece):
-- a hairline edge, hairline row dividers, bold names and figures (zero amounts dimmed); no row fills, so it reads as one
-- card (user 2026-10-23: a lifted own row looked like a second rectangle). Your own name is the brightest. Columns: name | cash | bank savings | ROL
local W, ROW, HEAD = 364, 28, 26          -- 364 = from the CASH card's left edge to the screen edge
-- each figure column shares one centre line with its icon (user 2026-10-23: numbers sat off their icons)
local COL_CASH, COL_BANK, COL_ROL = 196, 264, 326         -- column centres
local COL_W = 60
local FIG = Font.new(BS, Enum.FontWeight.Bold)            -- the HUD cards' figure face
local GLASS = Color3.fromRGB(12, 13, 16)
local ZERO = Color3.fromRGB(112, 116, 124)
local NAME = Color3.fromRGB(214, 216, 220)
local gui = new("ScreenGui", { Name = "PlayerBoard", ResetOnSpawn = false, IgnoreGuiInset = false, DisplayOrder = 22, Enabled = false }, pg)
local TOP = 16    -- px under Roblox's top bar (user 2026-10-23: 12 px from the very top was too high); the top right is the list's own now (user 2026-10-23: the CASH / ROLANA cards moved above the minimap)
local DOCK = 10   -- the panel runs this far past the right edge, so only its left corners show (docked, not floating)
local box = new("Frame", { Name = "List", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, DOCK, 0, TOP), Size = UDim2.fromOffset(W + DOCK, HEAD),
	BackgroundColor3 = GLASS, BackgroundTransparency = 0.06, BorderSizePixel = 0, ClipsDescendants = true }, gui)
new("UICorner", { CornerRadius = UDim.new(0, 8) }, box)
-- the whole card scales about its top right corner (0.8 was tried, user 2026-10-23: back to full size)
local SCALE = 1
new("UIScale", { Scale = SCALE }, box)
new("UIStroke", { Color = Color3.new(1, 1, 1), Transparency = 0.88, Thickness = 1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, box)
local layout = new("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 0) }, box)

-- header: the HUD cards' own icons in their own colours (user 2026-10-23: "the actual icons", not grey copies), right-
-- aligned over their columns, a hairline under them: the CASH card's green $, a bank, the ROLANA card's mark.
local header = new("Frame", { Name = "Header", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, HEAD), LayoutOrder = 0 }, box)
local function slot(col, w, h)
	h = h or 15
	return new("Frame", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0, 0), Position = UDim2.fromOffset(col - math.floor((w or 15) / 2), math.floor((HEAD - h) / 2)),
		Size = UDim2.fromOffset(w or 15, h) }, header)
end
local function adopt(src, parent)   -- a clean copy of a HUD icon filling its slot
	local m = src:Clone()
	for _, d in ipairs(m:GetDescendants()) do if d:IsA("LuaSourceContainer") then d:Destroy() end end
	m.AnchorPoint = Vector2.new(0, 0); m.Position = UDim2.fromScale(0, 0); m.Size = UDim2.fromScale(1, 1); m.Visible = true
	if m:IsA("TextLabel") then m.TextXAlignment = Enum.TextXAlignment.Center end
	m.Parent = parent
	return m
end
local cashSlot, markSlot = slot(COL_CASH), slot(COL_ROL)
-- fallback $ until the CASH card's own one is found (same green as TopHudStyle's)
local cashFallback = new("TextLabel", { BackgroundTransparency = 1, Text = "$", FontFace = Font.new(BS, Enum.FontWeight.Bold), TextSize = 16,
	TextColor3 = Color3.fromRGB(150, 204, 162), Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center }, cashSlot)
-- the bank: a symmetric 15 px pediment / three columns / base, whole pixels only, silver-blue with a soft top light
do
	local g = slot(COL_BANK)
	local function px(x, y, w, h, c) new("Frame", { BackgroundColor3 = c, BorderSizePixel = 0, Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h) }, g) end
	local TOP, MID, BASE = Color3.fromRGB(198, 220, 244), Color3.fromRGB(160, 190, 228), Color3.fromRGB(128, 162, 210)
	px(6, 0, 3, 1, TOP); px(4, 1, 7, 1, TOP); px(2, 2, 11, 1, TOP); px(0, 3, 15, 2, TOP)   -- pediment
	px(1, 6, 3, 6, MID); px(6, 6, 3, 6, MID); px(11, 6, 3, 6, MID)                         -- columns (centres 2.5 / 7.5 / 12.5)
	px(0, 13, 15, 2, BASE)                                                                 -- base
end
task.spawn(function()   -- the HUD cards' own icons, as they are (Client's BloxHud; TopHudStyle's CASH $)
	local gotCash, gotMark = false, false
	for _ = 1, 120 do
		local hud = pg:FindFirstChild("BloxHud")
		if hud then
			if not gotMark then
				local g = hud:FindFirstChild("MoneyGlyph", true)
				if g then adopt(g, markSlot); gotMark = true end
			end
			if not gotCash then
				local pf = hud:FindFirstChild("PointsFrame")
				if pf then
					for _, d in ipairs(pf:GetDescendants()) do
						if (d:IsA("TextLabel") and d.Text == "$") or (d:IsA("ImageLabel") and d.Name:lower():find("glyph")) then
							cashFallback:Destroy(); adopt(d, cashSlot); gotCash = true
							break
						end
					end
				end
			end
		end
		if gotCash and gotMark then return end
		task.wait(0.5)
	end
end)
new("Frame", { BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.9, BorderSizePixel = 0, AnchorPoint = Vector2.new(0, 1),
	Position = UDim2.new(0, 10, 1, 0), Size = UDim2.new(1, -20, 0, 1) }, header)

local rows = {}
local function figure(parent, col, width)
	return new("TextLabel", { BackgroundTransparency = 1, Text = "", FontFace = FIG, TextSize = 15, TextColor3 = INK, TextXAlignment = Enum.TextXAlignment.Center,
		AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromOffset(col, 0), Size = UDim2.fromOffset(width, ROW) }, parent)
end
local function rowFor(p)
	local r = rows[p]
	if r and r.f.Parent then return r end
	local mine = p == player
	local f = new("Frame", { Name = "Row", BackgroundTransparency = 1,
		BorderSizePixel = 0, Size = UDim2.new(1, 0, 0, ROW) }, box)
	local sep = new("Frame", { Name = "Sep", BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.95, BorderSizePixel = 0,
		Position = UDim2.fromOffset(10, 0), Size = UDim2.new(1, -20, 0, 1) }, f)
	local name = new("TextLabel", { BackgroundTransparency = 1, Text = p.DisplayName, FontFace = FIG, TextSize = 15,
		TextColor3 = mine and INK or NAME, TextXAlignment = Enum.TextXAlignment.Left,
		Position = UDim2.fromOffset(12, 0), Size = UDim2.fromOffset(COL_CASH - COL_W / 2 - 18, ROW), TextTruncate = Enum.TextTruncate.AtEnd }, f)
	r = { f = f, sep = sep, name = name, cash = figure(f, COL_CASH, COL_W), bank = figure(f, COL_BANK, COL_W), rol = figure(f, COL_ROL, COL_W) }
	rows[p] = r
	return r
end
local function setFig(l, text, n)
	l.Text = text
	l.TextColor3 = (tonumber(n) or 0) > 0 and INK or ZERO
end
local function refresh()
	local ps = Players:GetPlayers()
	table.sort(ps, function(a, b) return (tonumber(a:GetAttribute("NetWorth")) or 0) > (tonumber(b:GetAttribute("NetWorth")) or 0) end)
	for i, p in ipairs(ps) do
		local r = rowFor(p)
		r.f.LayoutOrder = i
		r.sep.Visible = i > 1
		setFig(r.cash, cash(p:GetAttribute("Cash")), p:GetAttribute("Cash"))
		setFig(r.bank, cash(p:GetAttribute("Bank")), p:GetAttribute("Bank"))
		setFig(r.rol, rol(p:GetAttribute("ROL")), p:GetAttribute("ROL"))
	end
	for p, r in pairs(rows) do if p.Parent ~= Players then r.f:Destroy(); rows[p] = nil end end
	box.Size = UDim2.fromOffset(W + DOCK, HEAD + #ps * ROW + 4)
end

------------------------------------------------------------------ always shown (user 2026-10-23: always, and it can't be hidden)
local open = false
local wanted = true   -- always; it only steps aside while a full-screen view (terminal, PC, welcome) covers the HUD
local function blocked()
	local term = pg:FindFirstChild("PulseTerminal"); if term and term.Enabled then return true end
	local w = pg:FindFirstChild("Welcome"); if w and w.Enabled then return true end
	local os_ = pg:FindFirstChild("TrenchOS"); if os_ and os_.Enabled then return true end
	local hud = pg:FindFirstChild("BloxHud"); if not (hud and hud.Enabled) then return true end
	return false
end
-- the top right corner is one block (user 2026-10-23): the CASH / swap / ROLANA cards on top, this list docked to the
-- screen's right edge right under them (its left edge on the CASH card's left edge), sliding out of the side.
-- it slides in from the right edge of the screen and back out (user 2026-10-23: pop up from the right, not just appear)
local IN = TweenInfo.new(0.32, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
local OUT = TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
local slide, slideSeq = nil, 0
local function show(on)
	if on == open then return end
	open = on
	slideSeq += 1
	local seq = slideSeq
	if slide then slide:Cancel() end
	local home = UDim2.new(1, DOCK, 0, TOP)        -- docked to the right edge, at the top
	local away = UDim2.new(1, W + DOCK + 24, 0, TOP) -- just past the right edge
	box.AnchorPoint = Vector2.new(1, 0)
	if on then
		refresh()
		if not gui.Enabled then box.Position = away end
		gui.Enabled = true
		slide = TweenService:Create(box, IN, { Position = home })
		slide:Play()
	else
		slide = TweenService:Create(box, OUT, { Position = away })
		slide:Play()
		slide.Completed:Connect(function(state)
			if state == Enum.PlaybackState.Completed and seq == slideSeq then gui.Enabled = false end
		end)
	end
end
-- (Tab used to toggle it; it no longer hides the list, user 2026-10-23)
_G.TCPlayerBoard = function() show(not blocked()) end
Players.PlayerAdded:Connect(function() if open then refresh() end end)
Players.PlayerRemoving:Connect(function() task.defer(function() if open then refresh() end end) end)
task.spawn(function()
	while true do
		task.wait(0.5)
		local want = wanted and not blocked()
		if want ~= open then show(want) elseif open then refresh() end
	end
end)
