-- PCScreenPulse: the Trench Cafe monitors show the live RBXfun Pulse (same three columns, coin heads,
-- palette and type as the terminal) instead of a static chart. Client-side: one SurfaceGui per screen in
-- PlayerGui (Adornee = World.InternetCafe.PCStations.Station_N.Screen); the server's idle desktop is hidden locally.
-- Data: GetMarketData on start, then the MarketUpdate broadcast (every 5 s) and RolPriceUpdate for $ caps.
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local player = Players.LocalPlayer
local GameEvents = RS:WaitForChild("GameEvents")
local CoinHead = require(RS:WaitForChild("CoinHead"))

local NAVY = Color3.fromRGB(11, 18, 32)
local PANEL = Color3.fromRGB(14, 23, 40)
local LINE = Color3.fromRGB(30, 42, 68)
local TEXT = Color3.fromRGB(226, 232, 244)
local MUTED = Color3.fromRGB(118, 128, 150)
local UP = Color3.fromRGB(78, 216, 190)
local AMBER = Color3.fromRGB(232, 186, 64)
local BLUE = Color3.fromRGB(86, 122, 226)
local GOLD = Color3.fromRGB(255, 201, 51)
local SANS = "rbxasset://fonts/families/BuilderSans.json"
local MONO = "rbxasset://fonts/families/BuilderMono.json"
local F_HEAVY = Font.new(SANS, Enum.FontWeight.ExtraBold)
local F_BOLD = Font.new(SANS, Enum.FontWeight.Bold)
local F_MED = Font.new(SANS, Enum.FontWeight.Medium)
local F_MONO = Font.new(MONO, Enum.FontWeight.Medium)

local W, H = 420, 232          -- design canvas (pixels) for a 3.18 x 1.76 stud panel
local ROWS = 4
local COLS = {
	{ key = "new", title = "FRESH LAUNCHES", color = BLUE },
	{ key = "stretch", title = "FINAL STRETCH", color = AMBER },
	{ key = "grad", title = "GRADUATED", color = UP },
}

local market, rolUsd = {}, 110

local function fmtUsd(v)
	v = v or 0
	if v >= 1e9 then return string.format("$%.2fB", v / 1e9) end
	if v >= 1e6 then return string.format("$%.2fM", v / 1e6) end
	if v >= 1e3 then return string.format("$%.1fK", v / 1e3) end
	return string.format("$%d", math.floor(v + 0.5))
end
local function fmtAge(t)
	if not t then return "" end
	local s = math.max(0, os.time() - t)
	if s < 60 then return s .. "s" end
	if s < 3600 then return math.floor(s / 60) .. "m" end
	if s < 86400 then return math.floor(s / 3600) .. "h" end
	return math.floor(s / 86400) .. "d"
end

local function label(parent, text, font, size, color, x, y, w, h, align)
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1; t.Text = text; t.FontFace = font; t.TextSize = size; t.TextColor3 = color
	t.Position = UDim2.fromOffset(x, y); t.Size = UDim2.fromOffset(w, h)
	t.TextXAlignment = align or Enum.TextXAlignment.Left; t.TextTruncate = Enum.TextTruncate.AtEnd
	t.Parent = parent
	return t
end
local function box(parent, color, x, y, w, h, name)
	local f = Instance.new("Frame")
	f.Name = name or "Box"; f.BackgroundColor3 = color; f.BorderSizePixel = 0
	f.Position = UDim2.fromOffset(x, y); f.Size = UDim2.fromOffset(w, h); f.Parent = parent
	return f
end

-- one screen ------------------------------------------------------------------------------------------
local screens = {}   -- [screenPart] = { gui, cols = { {rows} }, rolLabel }
local function buildScreen(part)
	local idle = part:FindFirstChildOfClass("SurfaceGui")
	if idle then idle.Enabled = false end
	local gui = Instance.new("SurfaceGui")
	gui.Name = "PulseScreen"; gui.Adornee = part; gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize; gui.CanvasSize = Vector2.new(W, H)
	gui.LightInfluence = 0; gui.Brightness = 1.15; gui.MaxDistance = 90; gui.ResetOnSpawn = false
	gui.Parent = player:WaitForChild("PlayerGui")
	local root = box(gui, NAVY, 0, 0, W, H, "Root")
	-- window chrome: brand, Pulse tab, ROL price
	box(root, PANEL, 0, 0, W, 20, "Top")
	box(root, LINE, 0, 20, W, 1, "TopLine")
	label(root, "TC Terminal", F_HEAVY, 13, TEXT, 8, 2, 90, 16)
	label(root, "Pulse", F_BOLD, 12, TEXT, 104, 2, 40, 16)   -- moved right of the longer "TC Terminal" brand (2026-10-21)
	box(root, BLUE, 104, 18, 30, 2, "TabLine")
	local rol = label(root, "", F_MONO, 11, GOLD, W - 110, 3, 102, 15, Enum.TextXAlignment.Right)
	local colW = math.floor((W - 4 * 4) / 3)
	local entry = { gui = gui, rol = rol, cols = {} }
	for ci, col in ipairs(COLS) do
		local x = 4 + (ci - 1) * (colW + 4)
		local panel = box(root, PANEL, x, 25, colW, H - 29, "Col" .. ci)
		local corner = Instance.new("UICorner"); corner.CornerRadius = UDim.new(0, 4); corner.Parent = panel
		box(panel, col.color, 6, 7, 5, 5, "Dot"):SetAttribute("_", 1)
		label(panel, col.title, F_HEAVY, 10, TEXT, 15, 3, colW - 40, 13)
		local count = label(panel, "", F_MONO, 10, MUTED, colW - 30, 3, 24, 13, Enum.TextXAlignment.Right)
		box(panel, LINE, 0, 18, colW, 1, "HeadLine")
		local rows = {}
		local rowH = math.floor((H - 29 - 20) / ROWS)
		for r = 1, ROWS do
			local y = 19 + (r - 1) * rowH
			local row = box(panel, PANEL, 0, y, colW, rowH, "Row" .. r)
			row.BackgroundTransparency = 1
			local isz = math.min(rowH - 16, 28)
			local icon = box(row, PANEL, 5, math.floor((rowH - isz) / 2) - 2, isz, isz, "Icon")
			local ic = Instance.new("UICorner"); ic.CornerRadius = UDim.new(0, 4); ic.Parent = icon
			icon.ClipsDescendants = true
			local tx = isz + 10
			local ticker = label(row, "", F_BOLD, 11, TEXT, tx, 5, colW - tx - 44, 14)
			local mc = label(row, "", F_BOLD, 11, TEXT, colW - 46, 5, 41, 14, Enum.TextXAlignment.Right)
			local name = label(row, "", F_MED, 10, MUTED, tx, 19, colW - tx - 36, 12)
			local age = label(row, "", F_MONO, 10, MUTED, colW - 36, 19, 31, 12, Enum.TextXAlignment.Right)
			local barBg = box(row, LINE, tx, rowH - 9, colW - tx - 8, 3, "BarBg")
			local bar = box(barBg, col.color, 0, 0, 0, 3, "Bar")
			if r < ROWS then box(row, LINE, 4, rowH - 1, colW - 8, 1, "Sep").BackgroundTransparency = 0.4 end
			rows[r] = { row = row, icon = icon, ticker = ticker, mc = mc, name = name, age = age, bar = bar, barBg = barBg, sym = nil }
		end
		local empty = label(panel, "Nothing here yet", F_MED, 10, MUTED, 0, 50, colW, 14, Enum.TextXAlignment.Center)
		entry.cols[ci] = { rows = rows, count = count, empty = empty }
	end
	screens[part] = entry
	return entry
end

local function sortedColumns()
	local lists = { new = {}, stretch = {}, grad = {} }
	for _, t in pairs(market) do
		if t.phase == "migrated" then table.insert(lists.grad, t)
		elseif (t.progress or 0) >= 0.5 then table.insert(lists.stretch, t)
		else table.insert(lists.new, t) end
	end
	table.sort(lists.new, function(a, b) return (a.launchedAt or 0) > (b.launchedAt or 0) end)
	table.sort(lists.stretch, function(a, b) return (a.progress or 0) > (b.progress or 0) end)
	table.sort(lists.grad, function(a, b) return (a.marketCap or 0) > (b.marketCap or 0) end)
	return lists
end

local function paint()
	local lists = sortedColumns()
	for part, e in pairs(screens) do
		if not part.Parent then e.gui:Destroy(); screens[part] = nil; continue end
		e.rol.Text = string.format("ROL $%.2f", rolUsd)
		for ci, col in ipairs(COLS) do
			local list = lists[col.key]
			local c = e.cols[ci]
			c.count.Text = tostring(#list)
			c.empty.Visible = #list == 0
			for r, slot in ipairs(c.rows) do
				local t = list[r]
				slot.row.Visible = t ~= nil
				if t then
					if slot.sym ~= t.symbol then
						slot.sym = t.symbol
						for _, ch in ipairs(slot.icon:GetChildren()) do if not ch:IsA("UICorner") then ch:Destroy() end end
						pcall(CoinHead.render, slot.icon, t.iconSeed, t.iconHue, t.iconHue2)
					end
					slot.ticker.Text = "$" .. tostring(t.symbol or "?")
					slot.name.Text = tostring(t.name or "")
					slot.mc.Text = fmtUsd((t.marketCap or 0) * rolUsd)
					slot.age.Text = fmtAge(t.launchedAt)
					local p = math.clamp(t.progress or 0, 0, 1)
					slot.barBg.Visible = t.phase ~= "migrated"
					slot.bar.Size = UDim2.new(p, 0, 1, 0)
				end
			end
		end
	end
end

-- discover screens (and any rebuilt cafe) -------------------------------------------------------------
local function scan()
	local world = workspace:FindFirstChild("World")
	local cafe = world and world:FindFirstChild("InternetCafe")
	local lists = {}
	local pcs = cafe and cafe:FindFirstChild("PCStations")
	if pcs then table.insert(lists, pcs) end
	local housePCs = world and world:FindFirstChild("Houses")   -- each house's own PC (2026-10-20)
	if housePCs then for _, h in ipairs(housePCs:GetChildren()) do local hp = h:FindFirstChild("PCStations"); if hp then table.insert(lists, hp) end end end
	for _, l in ipairs(lists) do
		for _, st in ipairs(l:GetChildren()) do
			local scr = st:FindFirstChild("Screen")
			if scr and scr:IsA("BasePart") and not screens[scr] then buildScreen(scr) end
		end
	end
end

GameEvents:WaitForChild("MarketUpdate").OnClientEvent:Connect(function(snap)
	if type(snap) == "table" then market = snap end
	scan(); paint()
end)
local rp = GameEvents:FindFirstChild("RolPriceUpdate")
if rp then rp.OnClientEvent:Connect(function(v) if type(v) == "number" then rolUsd = v end end) end
task.spawn(function()
	local ok, snap = pcall(function() return GameEvents:WaitForChild("GetMarketData"):InvokeServer() end)
	if ok and type(snap) == "table" then market = snap end
	scan(); paint()
	-- ages tick even between broadcasts
	while true do
		task.wait(15)
		scan(); paint()
	end
end)
