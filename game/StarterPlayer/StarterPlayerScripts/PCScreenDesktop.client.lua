-- PCScreenDesktop (2026-10-21, user: "instead of showing the Pulse physically in the real world, show the TrenchOS
-- desktop itself"): every cafe / house PC monitor shows the TrenchOS desktop (StarterPlayerScripts.PCDesktop) in
-- miniature: the same wallpaper, top bar with the time, the phone's app icons, a clock and live top movers. Replaces
-- PCScreenPulse (kept, disabled). Client-side: one SurfaceGui per Screen in PlayerGui; the server's idle desktop is
-- hidden locally. Data: GetMarketData on start, then MarketUpdate (the whole market) and RolPriceUpdate.
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local player = Players.LocalPlayer
local GameEvents = RS:WaitForChild("GameEvents")
local CoinHead = require(RS:WaitForChild("CoinHead"))

local TEXT = Color3.fromRGB(236, 236, 232)
local DIM = Color3.fromRGB(146, 151, 160)
local UP, DOWN = Color3.fromRGB(78, 216, 190), Color3.fromRGB(242, 109, 126)
local BS = "rbxasset://fonts/families/BuilderSans.json"
local F = Font.new(BS, Enum.FontWeight.Regular)
local FM = Font.new(BS, Enum.FontWeight.Medium)
local FB = Font.new(BS, Enum.FontWeight.Bold)
local ICONS = {
	{ "TC Terminal", "rbxassetid://72956329495475" }, { "Posts", "rbxassetid://73768610645913" },
	{ "Messages", "rbxassetid://79134038082818" }, { "Wallet", "rbxassetid://78762156630005" },
}
local GLYPHS = "rbxassetid://107938901302960"
local W, H = 420, 232

local market, rolUsd = {}, 110
local baseMC
local function change(t)
	if not baseMC then pcall(function() baseMC = require(RS:WaitForChild("BondingCurve")).marketCap(0, 0) end) end
	if not baseMC or baseMC <= 0 then return 0 end
	return ((tonumber(t.marketCap) or 0) / baseMC - 1) * 100
end
local function short(n)
	if n >= 1e6 then return string.format("$%.2fM", n / 1e6) elseif n >= 1e3 then return string.format("$%.1fK", n / 1e3) end
	return string.format("$%d", math.floor(n + 0.5))
end

local function new(class, props, parent)
	local o = Instance.new(class)
	for k, v in pairs(props) do o[k] = v end
	o.Parent = parent
	return o
end
local function corner(o, r) new("UICorner", { CornerRadius = UDim.new(0, r) }, o) end
local function label(parent, t, font, size, color, x, y, w, h, align)
	return new("TextLabel", { BackgroundTransparency = 1, Text = t, FontFace = font, TextSize = size, TextColor3 = color,
		Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h), TextXAlignment = align or Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd }, parent)
end

local screens = {}
local function buildScreen(part)
	local idle = part:FindFirstChildOfClass("SurfaceGui")
	if idle then idle.Enabled = false end
	local gui = new("SurfaceGui", { Name = "TrenchOSScreen", Adornee = part, Face = Enum.NormalId.Front, SizingMode = Enum.SurfaceGuiSizingMode.FixedSize,
		CanvasSize = Vector2.new(W, H), LightInfluence = 0, Brightness = 1.1, MaxDistance = 90, ResetOnSpawn = false }, player:WaitForChild("PlayerGui"))
	local root = new("Frame", { Size = UDim2.fromOffset(W, H), BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0 }, gui)
	new("UIGradient", { Rotation = 35, Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(30, 46, 52)),
		ColorSequenceKeypoint.new(0.55, Color3.fromRGB(18, 24, 30)), ColorSequenceKeypoint.new(1, Color3.fromRGB(12, 14, 18)) }) }, root)
	-- top bar
	local top = new("Frame", { BackgroundColor3 = Color3.fromRGB(10, 11, 14), BackgroundTransparency = 0.25, BorderSizePixel = 0, Size = UDim2.fromOffset(W, 14) }, root)
	new("ImageLabel", { BackgroundTransparency = 1, Image = GLYPHS, ImageRectSize = Vector2.new(128, 128), ImageRectOffset = Vector2.new(6 * 128, 0),
		ImageColor3 = TEXT, Size = UDim2.fromOffset(8, 8), Position = UDim2.fromOffset(6, 3) }, top)
	label(top, "TrenchOS", FB, 8, TEXT, 17, 0, 60, 14)
	local topTime = label(top, "", FM, 8, DIM, W - 90, 0, 84, 14, Enum.TextXAlignment.Right)
	-- app tiles
	for i, a in ipairs(ICONS) do
		local x = 14 + ((i - 1) % 2) * 62
		local y = 24 + math.floor((i - 1) / 2) * 66
		new("ImageLabel", { BackgroundTransparency = 1, Image = a[2], Size = UDim2.fromOffset(40, 40), Position = UDim2.fromOffset(x + 9, y) }, root)
		label(root, a[1], FM, 8, TEXT, x, y + 44, 58, 10, Enum.TextXAlignment.Center)
	end
	local note = new("Frame", { BackgroundColor3 = Color3.fromRGB(236, 230, 214), Size = UDim2.fromOffset(40, 40), Position = UDim2.fromOffset(23, 156) }, root)
	corner(note, 10)
	new("ImageLabel", { BackgroundTransparency = 1, Image = GLYPHS, ImageRectSize = Vector2.new(128, 128), ImageRectOffset = Vector2.new(4 * 128, 0),
		ImageColor3 = Color3.fromRGB(60, 52, 40), Size = UDim2.fromOffset(24, 24), Position = UDim2.fromOffset(8, 8) }, note)
	label(root, "README.TXT", FM, 8, TEXT, 14, 200, 58, 10, Enum.TextXAlignment.Center)
	-- clock widget
	local function widget(x, y, w, h)
		local f = new("Frame", { BackgroundColor3 = Color3.fromRGB(16, 18, 22), BackgroundTransparency = 0.18, Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h) }, root)
		corner(f, 8)
		new("UIStroke", { Color = Color3.new(1, 1, 1), Transparency = 0.92 }, f)
		return f
	end
	local wc = widget(150, 22, 258, 62)
	local clock = label(wc, "", FB, 30, TEXT, 10, 6, 140, 34)
	local day = label(wc, "", FM, 9, DIM, 12, 42, 160, 12)
	-- top movers widget
	local wm = widget(150, 92, 258, 128)
	label(wm, "Top movers", FM, 8, DIM, 10, 5, 120, 12)
	local rows = {}
	for i = 1, 4 do
		local r = new("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(8, 20 + (i - 1) * 26), Size = UDim2.fromOffset(242, 24) }, wm)
		local ic = new("Frame", { BackgroundTransparency = 1, Size = UDim2.fromOffset(20, 20), Position = UDim2.fromOffset(0, 2), ClipsDescendants = true }, r)
		corner(ic, 5)
		local sym = label(r, "", FB, 10, TEXT, 26, 0, 120, 12)
		local mc = label(r, "", F, 8, DIM, 26, 12, 120, 10)
		local ch = new("TextLabel", { BackgroundColor3 = UP, Text = "", FontFace = FB, TextSize = 9, TextColor3 = Color3.fromRGB(10, 24, 20),
			Position = UDim2.fromOffset(190, 4), Size = UDim2.fromOffset(52, 16) }, r)
		corner(ch, 4)
		rows[i] = { r = r, ic = ic, sym = sym, mc = mc, ch = ch, seed = nil }
	end
	screens[part] = { gui = gui, topTime = topTime, clock = clock, day = day, rows = rows }
end

local function paint()
	local arr = {}
	for k, t in pairs(market) do if type(t) == "table" then table.insert(arr, { t.symbol or k, t, change(t) }) end end
	table.sort(arr, function(a, b) return a[3] > b[3] end)
	for part, e in pairs(screens) do
		if not part.Parent then e.gui:Destroy(); screens[part] = nil; continue end
		e.topTime.Text = os.date("%a %d %b  %H:%M")
		e.clock.Text = os.date("%H:%M")
		e.day.Text = os.date("%A, %d %B")
		for i, row in ipairs(e.rows) do
			local m = arr[i]
			row.r.Visible = m ~= nil
			if m then
				row.sym.Text = "$" .. tostring(m[1])
				row.mc.Text = "MC " .. short((tonumber(m[2].marketCap) or 0) * rolUsd)
				row.ch.Text = (m[3] >= 0 and "+" or "") .. string.format("%.1f%%", m[3])
				row.ch.BackgroundColor3 = m[3] >= 0 and UP or DOWN
				if row.seed ~= m[2].iconSeed then
					row.seed = m[2].iconSeed
					for _, c in ipairs(row.ic:GetChildren()) do if not c:IsA("UICorner") then c:Destroy() end end
					pcall(CoinHead.render, row.ic, m[2].iconSeed, m[2].iconHue, m[2].iconHue2)
				end
			end
		end
	end
end

local function scan()
	local world = workspace:FindFirstChild("World")
	local cafe = world and world:FindFirstChild("InternetCafe")
	local lists = {}
	local pcs = cafe and cafe:FindFirstChild("PCStations")
	if pcs then table.insert(lists, pcs) end
	local houses = world and world:FindFirstChild("Houses")
	if houses then for _, h in ipairs(houses:GetChildren()) do local hp = h:FindFirstChild("PCStations"); if hp then table.insert(lists, hp) end end end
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
	while true do task.wait(15); scan(); paint() end
end)
