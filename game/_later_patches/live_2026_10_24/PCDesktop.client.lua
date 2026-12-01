-- PCDesktop / TrenchOS (2026-10-21, user: "make the PC a full desktop where you launch the apps you have on the phone,
-- post from the PC, link your post in the terminal, launch, do everything"; second pass: "not mad old, aesthetic, clean,
-- a little more modern, not flashy / AI sloppy; apps like the phone apps; my own smooth mouse pointer; premium clicks;
-- an X top right that closes the PC without standing me up; big icons, little empty space; monitor borders so it's
-- obvious I'm sat at a PC").
-- The screen sits in a graphite monitor bezel over the blurred room. On it: a top bar (TrenchOS, date, time, X), big app
-- tiles on the left and live widgets on the right (clock, wallet, top movers, latest posts). Apps open as dark rounded
-- windows styled like the phone's: Terminal (the real Pulse terminal, fitted to the screen), Posts, Messages, Wallet
-- and README.TXT. Same remotes as the phone (PhoneGetTweets / PhoneTweet / LinkPost, PhoneGetMessages / PhoneMessage,
-- GetPlayerData / ConvertCurrency / GetMarketData), so everything is shared with the phone.
-- TerminalImmersion calls _G.TCDesktopEnter() after the start-up lines and _G.TCDesktopLeave() when the PC closes.
-- Closing (X / Esc) keeps you seated; E opens the PC again, Space stands you up.
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local UIS = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local TextService = game:GetService("TextService")

local player = Players.LocalPlayer
local pg = player:WaitForChild("PlayerGui")
local GE = RS:WaitForChild("GameEvents")
local term = pg:WaitForChild("PulseTerminal", 60)
if not term then return end
local termRoot = term:WaitForChild("Terminal", 30)

------------------------------------------------------------------ look (the phone's palette and type)
local BG = Color3.fromRGB(12, 13, 16)
local PANEL = Color3.fromRGB(19, 21, 26)
local CARD = Color3.fromRGB(27, 30, 36)
local CARD2 = Color3.fromRGB(34, 37, 44)
local TEXT = Color3.fromRGB(236, 236, 232)
local DIM = Color3.fromRGB(146, 151, 160)
local FAINT = Color3.fromRGB(92, 97, 106)
local ACCENT = Color3.fromRGB(78, 216, 190)
local BLUE = Color3.fromRGB(29, 155, 240)
local PINK = Color3.fromRGB(249, 24, 128)
local UP, DOWN = Color3.fromRGB(78, 216, 190), Color3.fromRGB(242, 109, 126)
local BS = "rbxasset://fonts/families/BuilderSans.json"
local F = Font.new(BS, Enum.FontWeight.Regular)
local FM = Font.new(BS, Enum.FontWeight.Medium)
local FB = Font.new(BS, Enum.FontWeight.Bold)
local MONO = Font.new("rbxasset://fonts/families/RobotoMono.json")
local IMG = {   -- the phone's own app icons (CellPhone), plus our notebook glyph for README
	terminal = "rbxassetid://72956329495475", posts = "rbxassetid://73768610645913", messages = "rbxassetid://79134038082818",
	wallet = "rbxassetid://78762156630005", heart = "rbxassetid://121853764148307",
}
local GLYPHS = "rbxassetid://107938901302960"     -- ui/out/trenchos_icons.png: 4 = notebook, 6 = pc
local POINTER = "rbxassetid://86676093038930"     -- ui/pc_pointer.py
local SND = { click = "rbxassetid://76148021947921", soft = "rbxassetid://95681818982883", open = "rbxassetid://113715965551785" }
local ASPECT = 1.72   -- a little wider than 16:10 (user 2026-10-21: wider so it reads bigger)
local W0, H0 = math.floor(720 * ASPECT), 720   -- the screen's design canvas

------------------------------------------------------------------ helpers
local function new(class, props, parent)
	local o = Instance.new(class)
	if o:IsA("GuiButton") then o:SetAttribute("BloxSfxBound", true) end   -- Client's old click sound skips our buttons
	for k, v in pairs(props) do o[k] = v end
	if parent then o.Parent = parent end
	return o
end
local function corner(o, r) new("UICorner", { CornerRadius = UDim.new(0, r) }, o) end
local function stroke(o, t, c) return new("UIStroke", { Color = c or Color3.new(1, 1, 1), Transparency = t or 0.92, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, o) end
local function label(parent, t, font, size, color, props)
	local l = new("TextLabel", { BackgroundTransparency = 1, Text = t, FontFace = font, TextSize = size, TextColor3 = color,
		TextXAlignment = Enum.TextXAlignment.Left, ZIndex = parent.ZIndex + 1 }, nil)
	for k, v in pairs(props or {}) do l[k] = v end
	l.Parent = parent
	return l
end
local sounds = {}
local function play(kind)
	local s = sounds[kind]
	if s then s.TimePosition = 0; s:Play() end
end
local function pill(parent, t, props, onClick, color)
	local b = new("TextButton", { AutoButtonColor = false, BackgroundColor3 = color or CARD2, Text = t, FontFace = FM, TextSize = 14,
		TextColor3 = TEXT, ZIndex = parent.ZIndex + 1 }, nil)
	for k, v in pairs(props or {}) do b[k] = v end
	corner(b, 8)
	b.Parent = parent
	local base = b.BackgroundColor3
	b.MouseEnter:Connect(function() b.BackgroundColor3 = base:Lerp(Color3.new(1, 1, 1), 0.08) end)
	b.MouseLeave:Connect(function() b.BackgroundColor3 = base end)
	if onClick then b.MouseButton1Click:Connect(function() play("click"); onClick() end) end
	return b
end
local function input(parent, props, placeholder, multi)
	local box = new("TextBox", { BackgroundColor3 = CARD, Text = "", PlaceholderText = placeholder or "", PlaceholderColor3 = FAINT,
		FontFace = F, TextSize = 15, TextColor3 = TEXT, ClearTextOnFocus = false, MultiLine = multi == true, TextWrapped = multi == true,
		TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = multi and Enum.TextYAlignment.Top or Enum.TextYAlignment.Center,
		ZIndex = parent.ZIndex + 1 }, nil)
	for k, v in pairs(props or {}) do box[k] = v end
	corner(box, 10)
	new("UIPadding", { PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 12), PaddingTop = UDim.new(0, multi and 10 or 0), PaddingBottom = UDim.new(0, multi and 10 or 0) }, box)
	local st = stroke(box, 0.9)
	box.Focused:Connect(function() st.Color = ACCENT; st.Transparency = 0.4 end)
	box.FocusLost:Connect(function() st.Color = Color3.new(1, 1, 1); st.Transparency = 0.9 end)
	box.Parent = parent
	return box
end
local function list(parent, props, pad)
	local sf = new("ScrollingFrame", { BackgroundTransparency = 1, BorderSizePixel = 0, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollBarThickness = 4, ScrollBarImageColor3 = Color3.fromRGB(90, 96, 106), ScrollingDirection = Enum.ScrollingDirection.Y, ZIndex = parent.ZIndex + 1 }, nil)
	for k, v in pairs(props or {}) do sf[k] = v end
	new("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, pad or 8) }, sf)
	sf.Parent = parent
	return sf
end
local function avatar(parent, uid, size, props)
	local a = new("ImageLabel", { BackgroundColor3 = CARD2, Image = "rbxthumb://type=AvatarHeadShot&id=" .. tostring(uid) .. "&w=150&h=150",
		Size = UDim2.fromOffset(size, size), ZIndex = parent.ZIndex + 1 }, nil)
	for k, v in pairs(props or {}) do a[k] = v end
	new("UICorner", { CornerRadius = UDim.new(1, 0) }, a)
	a.Parent = parent
	return a
end
local function ago(t)
	local d = os.time() - (tonumber(t) or os.time())
	if d < 60 then return "now" elseif d < 3600 then return math.floor(d / 60) .. "m" elseif d < 86400 then return math.floor(d / 3600) .. "h" end
	return math.floor(d / 86400) .. "d"
end
local function num(n, dec)
	n = tonumber(n) or 0
	local s = string.format("%." .. (dec or 2) .. "f", math.abs(n))
	local int, frac = s:match("^(%d+)(.*)$")
	int = int:reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", "")
	return (n < 0 and "-" or "") .. int .. frac
end
local function short(n)
	n = tonumber(n) or 0
	if n >= 1e6 then return string.format("%.2fM", n / 1e6) elseif n >= 1e3 then return string.format("%.1fK", n / 1e3) end
	return string.format("%.0f", n)
end
local function toast(t) if _G.TCToast then _G.TCToast(t) end end
local function esc(s) return (tostring(s or "")):gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;") end

------------------------------------------------------------------ the monitor
local gui = new("ScreenGui", { Name = "TrenchOS", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 41,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling, Enabled = false }, pg)
for k, id in pairs(SND) do sounds[k] = new("Sound", { SoundId = id, Volume = k == "open" and 0.35 or 0.45 }, gui) end
local monitor = new("Frame", { Name = "Monitor", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
	BackgroundColor3 = Color3.fromRGB(22, 23, 26), BorderSizePixel = 0 }, gui)
local monCorner = new("UICorner", { CornerRadius = UDim.new(0, 18) }, monitor)
stroke(monitor, 0.9)
new("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.fromRGB(46, 48, 53), Color3.fromRGB(26, 27, 30)) }, monitor)
-- a soft shadow behind the monitor (a sibling under it: children always draw over their parent)
monitor.ZIndex = 2
local shadow = new("ImageLabel", { Name = "MonitorShadow", AnchorPoint = Vector2.new(0.5, 0.5), BackgroundTransparency = 1,
	Image = "rbxasset://textures/ui/TopBar/iconShadow.png", ImageColor3 = Color3.new(0, 0, 0), ImageTransparency = 0.25,
	ScaleType = Enum.ScaleType.Slice, SliceCenter = Rect.new(10, 10, 54, 54), ZIndex = 1 }, gui)
local chin = new("Frame", { Name = "Chin", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, 30), ZIndex = 2 }, monitor)
local brand = label(chin, "TRENCH", FB, 12, Color3.fromRGB(110, 112, 118), { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.fromOffset(120, 16), TextXAlignment = Enum.TextXAlignment.Center })
local led = new("Frame", { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -26, 0.5, 0), Size = UDim2.fromOffset(5, 5),
	BackgroundColor3 = Color3.fromRGB(90, 200, 140), BorderSizePixel = 0, ZIndex = 3 }, chin)
corner(led, 3)
local screen = new("Frame", { Name = "Screen", BackgroundColor3 = BG, BorderSizePixel = 0, ClipsDescendants = true, ZIndex = 3 }, monitor)
corner(screen, 6)
local canvas = new("Frame", { Name = "Canvas", BackgroundTransparency = 1, Size = UDim2.fromOffset(W0, H0), ZIndex = 4 }, screen)
local canvasScale = new("UIScale", {}, canvas)
-- wallpaper: a deep, quiet gradient (no pattern), a soft light from the top left
local wall = new("Frame", { Name = "Wallpaper", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0, ZIndex = 4 }, canvas)
new("UIGradient", { Rotation = 35, Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(30, 46, 52)),
	ColorSequenceKeypoint.new(0.55, Color3.fromRGB(18, 24, 30)), ColorSequenceKeypoint.new(1, Color3.fromRGB(12, 14, 18)) }) }, wall)
local SCREEN_RECT = { x = 0, y = 0, w = 0, h = 0, s = 1 }
local fitTerminal
local maximised = false   -- user 2026-10-23: maximise / restore the PC screen (top bar button or double-click the bar)
local maxT = 0   -- 0 = the monitor on the desk, 1 = maximised; animated in between (user 2026-10-24)
local function layout()
	local vp = workspace.CurrentCamera.ViewportSize
	local t = maxT
	local function L(a, b) return a + (b - a) * t end
	-- on the desk: the monitor fills most of the window (user 2026-10-21: bigger, readable while trading) and sits high,
	-- so a strip of the desk and keyboard still shows underneath. Maximised: the screen is the whole window; the canvas
	-- keeps its design height and widens (or grows taller) to fill it.
	local H = math.min(vp.Y * 0.915, vp.X * 0.97 / ASPECT)
	local W = H * ASPECT
	local bez0 = math.max(8, math.floor(H * 0.015))
	local chin0 = math.floor(bez0 * 1.9)
	local top0 = math.floor(vp.Y * 0.006)
	local x, y = L(vp.X / 2 - W / 2, 0), L(top0 + bez0, 0)
	local w, h = L(W, vp.X), L(H, vp.Y)
	local bez, chinH = L(bez0, 0), L(chin0, 0)
	local sc = L(H / H0, math.min(vp.Y / H0, vp.X / W0))
	local mw, mh = w + bez * 2, h + bez + chinH
	monitor.Size = UDim2.fromOffset(mw, mh)
	monitor.Position = UDim2.fromOffset(x - bez + mw / 2, y - bez + mh / 2)
	shadow.Visible = t < 0.999
	shadow.ImageTransparency = L(0.25, 1)
	shadow.Position = UDim2.fromOffset(x - bez + mw / 2, y - bez + mh / 2 + 14)
	shadow.Size = UDim2.fromOffset(mw + 120, mh + 120)
	monCorner.CornerRadius = UDim.new(0, math.floor(L(bez0 * 1.2, 0)))
	chin.Visible = t < 0.999
	chin.Size = UDim2.new(1, 0, 0, chinH)
	brand.TextTransparency = math.clamp(t * 2.5, 0, 1)
	led.BackgroundTransparency = math.clamp(t * 2.5, 0, 1)
	screen.Position = UDim2.fromOffset(bez, bez)
	screen.Size = UDim2.fromOffset(w, h)
	canvasScale.Scale = sc
	canvas.Size = UDim2.fromOffset(w / sc, h / sc)
	SCREEN_RECT = { x = x, y = y, w = w, h = h, s = sc }
	if fitTerminal then fitTerminal() end
end
layout()
workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(layout)

------------------------------------------------------------------ top bar (TrenchOS, date, time, X)
local top = new("Frame", { Name = "TopBar", BackgroundColor3 = Color3.fromRGB(10, 11, 14), BackgroundTransparency = 0.25, BorderSizePixel = 0,
	Size = UDim2.new(1, 0, 0, 34), ZIndex = 50 }, canvas)
local tcIcon = new("ImageLabel", { BackgroundTransparency = 1, Image = GLYPHS, ImageRectSize = Vector2.new(128, 128), ImageRectOffset = Vector2.new(6 * 128, 0),
	ImageColor3 = TEXT, Size = UDim2.fromOffset(18, 18), Position = UDim2.fromOffset(14, 8), ZIndex = 51 }, top)
label(top, "TrenchOS", FB, 15, TEXT, { Position = UDim2.fromOffset(40, 0), Size = UDim2.fromOffset(120, 34) })
local dateL = label(top, "", FM, 14, DIM, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -100, 0, 0), Size = UDim2.fromOffset(260, 34), TextXAlignment = Enum.TextXAlignment.Right })
local closePC = new("TextButton", { Name = "ClosePC", AutoButtonColor = false, Text = "\u{00D7}", FontFace = FB, TextSize = 20, TextColor3 = TEXT,
	BackgroundColor3 = CARD2, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12, 0.5, 0), Size = UDim2.fromOffset(34, 24), ZIndex = 52 }, top)
corner(closePC, 7)
closePC.MouseEnter:Connect(function() closePC.BackgroundColor3 = Color3.fromRGB(196, 64, 64) end)
closePC.MouseLeave:Connect(function() closePC.BackgroundColor3 = CARD2 end)
-- maximise / restore (drawn glyphs: one square = maximise, two overlapped = restore)
local maxBtn = new("TextButton", { Name = "MaxPC", AutoButtonColor = false, Text = "", BackgroundColor3 = CARD2,
	AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -52, 0.5, 0), Size = UDim2.fromOffset(34, 24), ZIndex = 52 }, top)
corner(maxBtn, 7)
local function sq(parent, x, y, s, z)
	local f = new("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(s, s), ZIndex = z }, parent)
	new("UIStroke", { Color = TEXT, Thickness = 1.4, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, f)
	new("UICorner", { CornerRadius = UDim.new(0, 2) }, f)
	return f
end
local glyphMax = sq(maxBtn, 12, 7, 10, 53)
local glyphRestore = new("Frame", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 53, Visible = false }, maxBtn)
sq(glyphRestore, 14, 5, 8, 53)
local front = sq(glyphRestore, 11, 9, 8, 54); front.BackgroundTransparency = 0; front.BackgroundColor3 = CARD2
maxBtn.MouseEnter:Connect(function() maxBtn.BackgroundColor3 = Color3.fromRGB(58, 62, 72); front.BackgroundColor3 = maxBtn.BackgroundColor3 end)
maxBtn.MouseLeave:Connect(function() maxBtn.BackgroundColor3 = CARD2; front.BackgroundColor3 = CARD2 end)
local maxAnim = 0
local function setMaximised(on)
	maximised = on
	glyphMax.Visible = not on; glyphRestore.Visible = on
	maxAnim += 1
	local my, from, to, t0 = maxAnim, maxT, on and 1 or 0, os.clock()
	if not gui.Enabled then maxT = to; layout(); return end
	-- the screen grows out of the monitor (or settles back into it): bezel, chin and shadow melt away as it goes
	task.spawn(function()
		while my == maxAnim do
			local a = math.min(1, (os.clock() - t0) / 0.34)
			maxT = from + (to - from) * game:GetService("TweenService"):GetValue(a, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
			layout()
			if a >= 1 then break end
			game:GetService("RunService").RenderStepped:Wait()
		end
	end)
end
_G.TCDesktopMaximise = function(on) if on == nil then on = not maximised end; setMaximised(on) end
maxBtn.MouseButton1Click:Connect(function() play("soft"); setMaximised(not maximised) end)
-- double-click the top bar (outside the buttons) toggles it too
local lastBarClick = 0
top.InputBegan:Connect(function(io)
	if io.UserInputType ~= Enum.UserInputType.MouseButton1 then return end
	local p = io.Position
	for _, btn in ipairs({ maxBtn, closePC }) do
		local q, s = btn.AbsolutePosition, btn.AbsoluteSize
		if p.X >= q.X and p.X <= q.X + s.X and p.Y >= q.Y and p.Y <= q.Y + s.Y then return end
	end
	local now = os.clock()
	if now - lastBarClick < 0.35 then lastBarClick = 0; setMaximised(not maximised) else lastBarClick = now end
end)

------------------------------------------------------------------ windows
local area = new("Frame", { Name = "Area", BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 34), Size = UDim2.new(1, 0, 1, -34), ZIndex = 5 }, canvas)
-- while the terminal is open over the desktop, this swallows clicks that fall through the terminal's empty spots
-- (2026-10-23, user: a random click landed on an app tile / widget under it, and opening that app hid the terminal)
local termShield = new("TextButton", { Name = "TerminalShield", Text = "", AutoButtonColor = false, BackgroundTransparency = 1,
	Size = UDim2.fromScale(1, 1), ZIndex = 10000, Visible = false }, area)
local windows = {}
local pendingChat, onMessagesOpen, msgSelect   -- a message notification opens Messages on its chat (end of file)
local zTop = 100
local refreshRunning
local function focus(id)
	local w = windows[id]; if not w then return end
	zTop += 30
	w.frame.ZIndex = zTop
	for wid, o in pairs(windows) do o.titleL.TextColor3 = (wid == id) and TEXT or DIM end
end
local function closeWindow(id)
	local w = windows[id]; if not w then return end
	if w.onClose then w.onClose() end
	w.frame:Destroy(); windows[id] = nil
	if refreshRunning then refreshRunning() end
end
local function minimize(id)
	local w = windows[id]; if not w then return end
	w.min = true; w.frame.Visible = false
	if refreshRunning then refreshRunning() end
end
local function makeWindow(id, title, image, w, h, imageRect)
	local n = 0; for _ in pairs(windows) do n += 1 end
	local frame = new("Frame", { Name = "Window_" .. id, BackgroundColor3 = PANEL, BorderSizePixel = 0, Size = UDim2.fromOffset(w, h),
		Position = UDim2.fromOffset(math.floor((W0 - w) / 2) + n * 24, math.floor((H0 - 34 - h) / 2) + n * 18), ZIndex = zTop + 30 }, area)
	zTop += 30
	corner(frame, 12); stroke(frame, 0.9)
	-- swallows clicks on the window's empty spots (2026-10-24, user: a click inside Posts / Messages / Wallet fell through to the
	-- desktop and opened another app). Everything else in the window sits above it.
	local shield = new("TextButton", { Name = "ClickShield", Text = "", AutoButtonColor = false, BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1),
		ZIndex = frame.ZIndex }, frame)
	shield.MouseButton1Down:Connect(function() focus(id) end)
	local bar = new("Frame", { Name = "TitleBar", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 42), ZIndex = frame.ZIndex + 1 }, frame)
	local ic = new("ImageLabel", { BackgroundTransparency = 1, Image = image, Size = UDim2.fromOffset(22, 22), Position = UDim2.fromOffset(14, 10), ZIndex = bar.ZIndex + 1 }, bar)
	if imageRect then ic.ImageRectSize = Vector2.new(128, 128); ic.ImageRectOffset = imageRect; ic.ImageColor3 = TEXT end
	corner(ic, 6)
	local titleL = label(bar, title, FB, 16, TEXT, { Position = UDim2.fromOffset(44, 0), Size = UDim2.new(1, -140, 1, 0) })
	local function round(t, x, onClick, hover)
		local b = new("TextButton", { AutoButtonColor = false, Text = t, FontFace = FB, TextSize = 16, TextColor3 = DIM, BackgroundColor3 = CARD,
			AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, x, 0.5, 0), Size = UDim2.fromOffset(26, 26), ZIndex = bar.ZIndex + 1 }, bar)
		new("UICorner", { CornerRadius = UDim.new(1, 0) }, b)
		b.MouseEnter:Connect(function() b.BackgroundColor3 = hover; b.TextColor3 = TEXT end)
		b.MouseLeave:Connect(function() b.BackgroundColor3 = CARD; b.TextColor3 = DIM end)
		b.MouseButton1Click:Connect(function() play("soft"); onClick() end)
	end
	round("\u{00D7}", -12, function() closeWindow(id) end, Color3.fromRGB(196, 64, 64))
	round("\u{2013}", -44, function() minimize(id) end, CARD2)
	new("Frame", { BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.94, BorderSizePixel = 0, Position = UDim2.fromOffset(0, 42), Size = UDim2.new(1, 0, 0, 1), ZIndex = frame.ZIndex + 1 }, frame)
	local body = new("Frame", { Name = "Body", BackgroundTransparency = 1, Position = UDim2.fromOffset(16, 54), Size = UDim2.new(1, -32, 1, -68), ZIndex = frame.ZIndex + 1 }, frame)
	bar.InputBegan:Connect(function(io)
		if io.UserInputType ~= Enum.UserInputType.MouseButton1 and io.UserInputType ~= Enum.UserInputType.Touch then return end
		focus(id)
		local start, origin = io.Position, frame.Position
		local mc, ec
		mc = UIS.InputChanged:Connect(function(m)
			if m.UserInputType == Enum.UserInputType.MouseMovement or m.UserInputType == Enum.UserInputType.Touch then
				local d = (m.Position - start) / SCREEN_RECT.s
				frame.Position = UDim2.fromOffset(math.clamp(origin.X.Offset + d.X, -w + 80, W0 - 80), math.clamp(origin.Y.Offset + d.Y, 0, H0 - 34 - 60))
			end
		end)
		ec = UIS.InputEnded:Connect(function(e) if e.UserInputType == io.UserInputType then mc:Disconnect(); ec:Disconnect() end end)
	end)
	frame.InputBegan:Connect(function(io) if io.UserInputType == Enum.UserInputType.MouseButton1 then focus(id) end end)
	-- open: a short settle-in
	local sc = new("UIScale", { Scale = 0.96 }, frame)
	TweenService:Create(sc, TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	windows[id] = { frame = frame, titleL = titleL }
	focus(id)
	play("open")
	return body, windows[id]
end

------------------------------------------------------------------ the terminal, fitted to the screen
local termOpen = false
local closeBtn, minBtn
local atPC = false
local function termScale()
	return termRoot and termRoot:FindFirstChild("ResponsiveScale")
end
fitTerminal = function()
	if not termRoot then return end
	local rs = termScale()
	if atPC then
		local r = SCREEN_RECT
		local topPx = 34 * r.s
		local w, h = r.w - 16 * r.s, r.h - topPx - 12 * r.s
		local s = math.clamp(math.min(w / 1500, h / 800), 0.45, 1.6)
		if rs then rs.Scale = s end
		termRoot.AnchorPoint = Vector2.new(0.5, 0.5)
		termRoot.Position = UDim2.fromOffset(r.x + r.w / 2, r.y + topPx + (r.h - topPx) / 2)
		termRoot.Size = UDim2.fromOffset(math.floor(w / s), math.floor(h / s))
	else
		-- Client's own fit (94 % x 92 % of the viewport, centred)
		local vp = workspace.CurrentCamera.ViewportSize
		local s = math.clamp(math.min(vp.X / 1500, vp.Y / 800), 0.6, 1.6)
		if rs then rs.Scale = s end
		termRoot.AnchorPoint = Vector2.new(0.5, 0.5)
		termRoot.Position = UDim2.fromScale(0.5, 0.5)
		termRoot.Size = UDim2.fromOffset(math.floor(vp.X * 0.94 / s), math.floor(vp.Y * 0.92 / s))
	end
end
-- Client refits on viewport changes: put the screen fit back after it
if termRoot then
	local guard = false
	termRoot:GetPropertyChangedSignal("Size"):Connect(function()
		if atPC and not guard then guard = true; task.defer(function() fitTerminal(); guard = false end) end
	end)
end
local function findClose()
	if closeBtn and closeBtn.Parent then return closeBtn end
	for _, d in ipairs(termRoot:GetDescendants()) do
		if d:IsA("TextButton") and d.Text == "\u{00D7}" and d.Parent and d.Parent.Parent == termRoot then closeBtn = d break end
	end
	return closeBtn
end
local function showTerminal(on)
	termOpen = on
	termShield.Visible = on
	if termRoot then termRoot.Visible = on end
	term.DisplayOrder = on and 42 or 40
	if on then play("open") end
	if refreshRunning then refreshRunning() end
end
local function terminalChrome(pc)
	local cb = findClose()
	if not cb then return end
	cb.Visible = not pc
	if not minBtn then
		minBtn = cb:Clone()
		minBtn.Name = "ToDesktop"; minBtn.Text = "\u{2013}"
		minBtn:SetAttribute("BloxSfxBound", true)
		for _, c in ipairs(minBtn:GetChildren()) do if not c:IsA("UICorner") and not c:IsA("UIStroke") then c:Destroy() end end
		minBtn.Parent = cb.Parent
		minBtn.MouseButton1Click:Connect(function() play("soft"); showTerminal(false) end)
	end
	minBtn.Visible = pc
end

------------------------------------------------------------------ data shared by the apps and the widgets
local bal = { money = 0, dollars = 0, rate = 110, portfolio = {} }
local market = {}            -- symbol -> snapshot
local tweets = {}            -- index -> tweet
local msgs = {}              -- list
local listeners = { wallet = {}, market = {}, posts = {}, msgs = {} }
local function emit(kind) for _, f in pairs(listeners[kind]) do task.spawn(f) end end
local function loadBalances()
	local ok, d = pcall(function() return GE.GetPlayerData:InvokeServer() end)
	if ok and type(d) == "table" then
		bal.money = d.money or 0; bal.dollars = d.dollars or 0; bal.rate = d.rolUsdPrice or bal.rate; bal.portfolio = d.portfolio or {}
	end
	emit("wallet")
end
local function loadMarket()
	local ok, mkt = pcall(function() return GE.GetMarketData:InvokeServer() end)
	if ok and type(mkt) == "table" then
		market = {}
		for k, t in pairs(mkt) do
			if type(t) == "table" then local sym = t.symbol or (type(k) == "string" and k); if sym then market[sym] = t end end
		end
	end
	emit("market")
end
local function loadTweets()
	local ok, res = pcall(function() return GE.PhoneGetTweets:InvokeServer() end)
	if ok and type(res) == "table" then
		tweets = {}
		for _, tw in pairs(res) do if type(tw) == "table" and tw.index then tweets[tw.index] = tw end end
	end
	emit("posts")
end
local function loadMsgs()
	local ok, res = pcall(function() return GE.PhoneGetMessages:InvokeServer() end)
	if ok and type(res) == "table" then msgs = res end
	table.sort(msgs, function(a, b) return (a.time or 0) < (b.time or 0) end)
	emit("msgs")
end
GE.UpdateStats.OnClientEvent:Connect(function(m, _, _, d) if m then bal.money = m end; if d then bal.dollars = d end; emit("wallet") end)
GE.RolPriceUpdate.OnClientEvent:Connect(function(p) if tonumber(p) then bal.rate = tonumber(p); emit("wallet") end end)
GE.MarketUpdate.OnClientEvent:Connect(function(snap)
	if type(snap) ~= "table" then return end
	if snap.symbol then market[snap.symbol] = snap else market = snap end   -- the server sends the whole market map
	if atPC then emit("market") end
end)
GE.PhoneTweet.OnClientEvent:Connect(function(action, data)
	if type(data) ~= "table" then return end
	if action == "new" and data.index then tweets[data.index] = data
	elseif action == "like" and data.index and tweets[data.index] then tweets[data.index].likes = data.likes end
	emit("posts")
end)
GE.PhoneMessage.OnClientEvent:Connect(function(m)
	if type(m) ~= "table" then return end
	for _, x in ipairs(msgs) do if (m.id and x.id == m.id) or (not m.id and x.time == m.time and x.from == m.from and x.text == m.text) then return end end
	table.insert(msgs, m)
	emit("msgs")
end)
local function sortedTweets()
	local arr = {}
	for _, tw in pairs(tweets) do table.insert(arr, tw) end
	table.sort(arr, function(a, b) return (a.time or 0) > (b.time or 0) end)
	return arr
end
local baseMC
local function change(t)
	local mc = tonumber(t.marketCap) or 0
	if not baseMC then pcall(function() baseMC = require(RS:WaitForChild("BondingCurve")).marketCap(0, 0) end) end
	local base = baseMC or 0
	if base <= 0 then return 0 end
	return (mc / base - 1) * 100
end

------------------------------------------------------------------ apps
local apps = {}
local README = [[WELCOME TO THE TRENCHES

This PC runs the Pulse terminal, where Trench County trades memecoins. A memecoin is a token with no product behind it: its price is whatever people will pay. Players launch coins, players buy and sell them, and every trade moves the price.

MONEY: $ AND ROL
- $ is cash: cars, houses, guns, clothes.
- ROL (Rolana) is what coins trade in. Its $ price follows the real SOL price.
- Swap between them in Wallet here, or on your phone.
- Broke? The cafe and the street sweeper pay $25 a go.

HOW A COIN'S PRICE MOVES
Every coin starts on a bonding curve with a supply of 1,000,000,000 tokens. Each ROL that goes in buys fewer tokens than the last, so the price climbs as buyers arrive and falls as they sell.
- 1 ROL into a brand new coin buys about 3.5% of the supply.
- The same 1 ROL buys far less once the coin has run up.
- At 85 ROL in the curve the coin graduates to a pool and keeps trading there.
DEV and T10 on each row are shares of the full supply.

MAKING MONEY
Buy early, sell higher. Profit is what you sell for minus what you paid. Coins can also go to zero: devs and early buyers can sell into you. Take profit on the way up and never put in more than you are happy to lose.

THE PULSE COLUMNS
Fresh Launches: just went live.
Final Stretch: close to graduating.
Graduated: made it to the pool.
Click a row for its chart, trades and holders.

LAUNCHING YOUR OWN COIN
1. Write a post first (Posts) about your coin: the joke, the story, the $TICKER.
2. Open Terminal and press Launch.
3. Name, ticker, keep the generated head or choose an image.
4. Link your post so traders see your story on every row. (In Posts, "Link to my next coin" does the same.)
5. Optional: buy your own coin at launch (the dev buy).
Launching costs 0.5 ROL.

BULLPOSTING
- Post about your coin with its $TICKER: posts that mention a ticker mark the coin as trending.
- Talk in Trench Chat on the left of the terminal.
- Message people in Messages.
- Every trade other players make on your coin pays you a 0.5% creator fee. Claim it under Creator fees.

FROM ZERO TO MILLIONS
A coin's market cap only grows while real players keep buying. Keep posting, keep it fun, keep your holders in. Bots trade small and never carry a coin on their own.

KEYS
Click an app to open it. Drag a title bar to move a window. X at the top right (or Esc) closes the PC; you stay seated. E opens it again, Space stands you up.]]
apps.readme = function()
	local body = makeWindow("readme", "README.TXT", GLYPHS, 640, 600, Vector2.new(4 * 128, 0))
	local card = new("Frame", { BackgroundColor3 = CARD, Size = UDim2.fromScale(1, 1), ZIndex = body.ZIndex + 1 }, body)
	corner(card, 10)
	local sf = list(card, { Size = UDim2.new(1, -12, 1, -12), Position = UDim2.fromOffset(6, 6) })
	new("UIPadding", { PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 12), PaddingTop = UDim.new(0, 10), PaddingBottom = UDim.new(0, 14) }, sf)
	label(sf, README, MONO, 14, Color3.fromRGB(214, 216, 212), { TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top,
		Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LineHeight = 1.15 })
end

apps.posts = function()
	local body, w = makeWindow("posts", "Posts", IMG.posts, 560, 640)
	-- compose, like the phone's: your avatar, the box, a count and a blue Post pill
	local comp = new("Frame", { BackgroundColor3 = CARD, Size = UDim2.new(1, 0, 0, 132), ZIndex = body.ZIndex + 1 }, body)
	corner(comp, 12)
	avatar(comp, player.UserId, 40, { Position = UDim2.fromOffset(12, 12) })
	local box = input(comp, { Position = UDim2.fromOffset(62, 10), Size = UDim2.new(1, -74, 0, 72), BackgroundColor3 = CARD2 }, "What's happening in the trenches?", true)
	local count = label(comp, "0 / 280", F, 13, FAINT, { Position = UDim2.fromOffset(64, 92), Size = UDim2.fromOffset(120, 30) })
	box:GetPropertyChangedSignal("Text"):Connect(function()
		if #box.Text > 280 then box.Text = box.Text:sub(1, 280) end
		count.Text = #box.Text .. " / 280"
	end)
	local post = pill(comp, "Post", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 90), Size = UDim2.fromOffset(84, 32), FontFace = FB }, function()
		local t = box.Text:gsub("^%s+", ""):gsub("%s+$", "")
		if #t == 0 then return end
		GE.PhoneTweet:FireServer("post", t)
		box.Text = ""
	end, BLUE)
	post:FindFirstChildOfClass("UICorner").CornerRadius = UDim.new(1, 0)
	local feed = list(body, { Position = UDim2.fromOffset(0, 144), Size = UDim2.new(1, 0, 1, -144) }, 8)
	local function render()
		if not feed.Parent then return end
		for _, c in ipairs(feed:GetChildren()) do if c:IsA("Frame") or c:IsA("TextLabel") then c:Destroy() end end
		local width = 560 - 32 - 76
		local all = sortedTweets()
		if #all == 0 then
			label(feed, "No posts in this town yet. Write the first one.", F, 15, DIM, { Size = UDim2.new(1, 0, 0, 60), TextXAlignment = Enum.TextXAlignment.Center })
		end
		for i, tw in ipairs(all) do
			if i > 50 then break end
			local h = TextService:GetTextSize(tw.text or "", 15, Enum.Font.SourceSans, Vector2.new(width, 2000)).Y
			local row = new("Frame", { BackgroundColor3 = CARD, Size = UDim2.new(1, -6, 0, h + 78), LayoutOrder = i, ZIndex = feed.ZIndex + 1 }, feed)
			corner(row, 12)
			avatar(row, tw.author, 40, { Position = UDim2.fromOffset(12, 12) })
			label(row, string.format('<b>%s</b>  <font color="#8a8f99">@%s · %s</font>', esc(tw.authorName), esc(tostring(tw.authorName or ""):lower()), ago(tw.time)),
				F, 15, TEXT, { RichText = true, Position = UDim2.fromOffset(64, 10), Size = UDim2.new(1, -76, 0, 20) })
			label(row, tw.text or "", F, 15, TEXT, { TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top, Position = UDim2.fromOffset(64, 32), Size = UDim2.new(1, -76, 0, h + 4) })
			local like = new("TextButton", { AutoButtonColor = false, BackgroundTransparency = 1, Text = "", Position = UDim2.new(0, 60, 1, -34), Size = UDim2.fromOffset(80, 26), ZIndex = row.ZIndex + 1 }, row)
			new("ImageLabel", { BackgroundTransparency = 1, Image = IMG.heart, ImageColor3 = (tw.likes or 0) > 0 and PINK or DIM, Size = UDim2.fromOffset(16, 16), Position = UDim2.fromOffset(4, 5), ZIndex = like.ZIndex + 1 }, like)
			label(like, tostring(tw.likes or 0), FM, 14, DIM, { Position = UDim2.fromOffset(26, 0), Size = UDim2.fromOffset(50, 26) })
			like.MouseButton1Click:Connect(function() play("soft"); GE.PhoneTweet:FireServer("like", tw.index) end)
			if tw.author == player.UserId then
				pill(row, "Link to my next coin", { AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -12, 1, -10), Size = UDim2.fromOffset(150, 26), TextSize = 13 }, function()
					local lp = GE:FindFirstChild("LinkPost")
					if lp then lp:FireServer(tw.index); toast("Post linked to your next launch") end
				end)
			end
		end
	end
	listeners.posts.window = render
	w.onClose = function() listeners.posts.window = nil end
	task.spawn(loadTweets)
end

apps.messages = function()
	local body, w = makeWindow("messages", "Messages", IMG.messages, 760, 560)
	local side = new("Frame", { BackgroundColor3 = CARD, Size = UDim2.new(0, 240, 1, 0), ZIndex = body.ZIndex + 1 }, body)
	corner(side, 12)
	local convos = list(side, { Position = UDim2.fromOffset(6, 52), Size = UDim2.new(1, -12, 1, -58) }, 4)
	local main = new("Frame", { BackgroundColor3 = CARD, Position = UDim2.fromOffset(252, 0), Size = UDim2.new(1, -252, 1, 0), ZIndex = body.ZIndex + 1 }, body)
	corner(main, 12)
	local head = label(main, "Pick a conversation", FB, 16, TEXT, { Position = UDim2.fromOffset(56, 0), Size = UDim2.new(1, -70, 0, 50) })
	local headAv = avatar(main, 0, 32, { Position = UDim2.fromOffset(14, 9), Visible = false })
	new("Frame", { BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.94, BorderSizePixel = 0, Position = UDim2.fromOffset(0, 50), Size = UDim2.new(1, 0, 0, 1), ZIndex = main.ZIndex + 1 }, main)
	local thread = list(main, { Position = UDim2.fromOffset(10, 58), Size = UDim2.new(1, -20, 1, -116) }, 6)
	local box = input(main, { AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 10, 1, -10), Size = UDim2.new(1, -110, 0, 38), BackgroundColor3 = CARD2 }, "Message")
	local with = pendingChat
	pendingChat = nil
	if onMessagesOpen then onMessagesOpen() end
	local function convoOf(m) return m.from == player.UserId and m.to or m.from end
	local function nameOf(uid)
		for _, m in ipairs(msgs) do if m.from == uid then return m.fromName end; if m.to == uid then return m.toName end end
		local p = Players:GetPlayerByUserId(uid)
		return p and p.Name or "Player"
	end
	local function render()
		if not convos.Parent then return end
		local last, preview = {}, {}
		for _, m in ipairs(msgs) do local o = convoOf(m); if (m.time or 0) >= (last[o] or 0) then last[o] = m.time or 0; preview[o] = m.text end end
		if with and not last[with] then last[with] = os.time(); preview[with] = "" end
		local order = {}
		for uid, t in pairs(last) do table.insert(order, { uid, t }) end
		table.sort(order, function(a, b) return a[2] > b[2] end)
		for _, c in ipairs(convos:GetChildren()) do if c:IsA("TextButton") then c:Destroy() end end
		for i, e in ipairs(order) do
			local uid = e[1]
			local b = new("TextButton", { AutoButtonColor = false, Text = "", BackgroundColor3 = uid == with and CARD2 or CARD, Size = UDim2.new(1, 0, 0, 58), LayoutOrder = i, ZIndex = convos.ZIndex + 1 }, convos)
			corner(b, 10)
			avatar(b, uid, 40, { Position = UDim2.fromOffset(8, 9) })
			label(b, nameOf(uid), FB, 15, TEXT, { Position = UDim2.fromOffset(58, 8), Size = UDim2.new(1, -100, 0, 20) })
			label(b, ago(e[2]), F, 12, FAINT, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -8, 0, 9), Size = UDim2.fromOffset(40, 18), TextXAlignment = Enum.TextXAlignment.Right })
			label(b, preview[uid] or "", F, 13, DIM, { Position = UDim2.fromOffset(58, 30), Size = UDim2.new(1, -66, 0, 18), TextTruncate = Enum.TextTruncate.AtEnd })
			b.MouseButton1Click:Connect(function() play("soft"); with = uid; render() end)
		end
		for _, c in ipairs(thread:GetChildren()) do if c:IsA("Frame") then c:Destroy() end end
		head.Text = with and nameOf(with) or "Pick a conversation"
		headAv.Visible = with ~= nil
		if with then headAv.Image = "rbxthumb://type=AvatarHeadShot&id=" .. tostring(with) .. "&w=150&h=150" end
		local k = 0
		for _, m in ipairs(msgs) do
			if with and convoOf(m) == with then
				k += 1
				local mine = m.from == player.UserId
				-- the bubble sizes itself around the text in the font it is drawn in (2026-10-22: measuring with SourceSans
				-- while drawing BuilderSans clipped wrapped words)
				local row = new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = k, ZIndex = thread.ZIndex + 1 }, thread)
				local bub = new("Frame", { BackgroundColor3 = mine and BLUE or CARD2, AnchorPoint = Vector2.new(mine and 1 or 0, 0),
					Position = UDim2.new(mine and 1 or 0, mine and -6 or 0, 0, 0), Size = UDim2.fromOffset(0, 0), AutomaticSize = Enum.AutomaticSize.XY, ZIndex = row.ZIndex + 1 }, row)
				corner(bub, 14)
				new("UIPadding", { PaddingLeft = UDim.new(0, 13), PaddingRight = UDim.new(0, 13), PaddingTop = UDim.new(0, 8), PaddingBottom = UDim.new(0, 9) }, bub)
				local tl = label(bub, m.text or "", F, 15, TEXT, { TextWrapped = true, Size = UDim2.fromOffset(0, 0), AutomaticSize = Enum.AutomaticSize.XY, LineHeight = 1.08 })
				new("UISizeConstraint", { MaxSize = Vector2.new(340, math.huge) }, tl)
			end
		end
		task.defer(function() thread.CanvasPosition = Vector2.new(0, 1e6) end)
	end
	local function send()
		local t = box.Text:gsub("^%s+", ""):gsub("%s+$", "")
		if #t == 0 or not with then return end
		GE.PhoneMessage:FireServer(with, t)
		box.Text = ""
	end
	local sendB = pill(main, "Send", { AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -10, 1, -10), Size = UDim2.fromOffset(84, 38), FontFace = FB }, send, BLUE)
	box.FocusLost:Connect(function(enter) if enter then send() end end)
	label(side, "Chats", FB, 18, TEXT, { Position = UDim2.fromOffset(14, 0), Size = UDim2.fromOffset(100, 48) })
	pill(side, "New", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -10, 0, 10), Size = UDim2.fromOffset(64, 28), TextSize = 13 }, function()
		local old = main:FindFirstChild("Picker"); if old then old:Destroy() return end
		local pick = new("Frame", { Name = "Picker", BackgroundColor3 = PANEL, Position = UDim2.fromOffset(10, 58), Size = UDim2.new(1, -20, 1, -116), ZIndex = main.ZIndex + 20 }, main)
		corner(pick, 10); stroke(pick, 0.88)
		label(pick, "New message to", FB, 15, TEXT, { Position = UDim2.fromOffset(14, 0), Size = UDim2.new(1, -28, 0, 40) })
		local pl = list(pick, { Position = UDim2.fromOffset(8, 40), Size = UDim2.new(1, -16, 1, -48) }, 4)
		local k = 0
		for _, p in ipairs(Players:GetPlayers()) do
			if p ~= player then
				k += 1
				local b = new("TextButton", { AutoButtonColor = false, Text = "", BackgroundColor3 = CARD, Size = UDim2.new(1, 0, 0, 48), LayoutOrder = k, ZIndex = pl.ZIndex + 1 }, pl)
				corner(b, 10)
				avatar(b, p.UserId, 34, { Position = UDim2.fromOffset(8, 7) })
				label(b, string.format('<b>%s</b>  <font color="#8a8f99">@%s</font>', esc(p.DisplayName), esc(p.Name)), F, 15, TEXT, { RichText = true, Position = UDim2.fromOffset(52, 0), Size = UDim2.new(1, -60, 1, 0) })
				b.MouseButton1Click:Connect(function() play("soft"); with = p.UserId; pick:Destroy(); render() end)
			end
		end
		if k == 0 then label(pl, "Nobody else is online right now.", F, 14, DIM, { Size = UDim2.new(1, 0, 0, 30) }) end
	end)
	listeners.msgs.window = render
	msgSelect = function(uid) with = uid; if onMessagesOpen then onMessagesOpen() end; render() end
	w.onClose = function() listeners.msgs.window = nil; msgSelect = nil end
	task.spawn(loadMsgs)
end

apps.wallet = function()
	local body, w = makeWindow("wallet", "Wallet", IMG.wallet, 520, 640)
	-- balance card (the phone's Wallet widget, bigger)
	local card = new("Frame", { BackgroundColor3 = CARD, Size = UDim2.new(1, 0, 0, 120), ZIndex = body.ZIndex + 1 }, body)
	corner(card, 12)
	label(card, "ROLANA", FM, 12, DIM, { Position = UDim2.fromOffset(16, 12), Size = UDim2.fromOffset(200, 16) })
	local rolL = label(card, "", FB, 34, TEXT, { Position = UDim2.fromOffset(16, 28), Size = UDim2.new(1, -32, 0, 40) })
	local usdL = label(card, "", FM, 14, DIM, { Position = UDim2.fromOffset(16, 68), Size = UDim2.new(0.5, 0, 0, 18) })
	label(card, "CASH", FM, 12, DIM, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -16, 0, 12), Size = UDim2.fromOffset(200, 16), TextXAlignment = Enum.TextXAlignment.Right })
	local cashL = label(card, "", FB, 22, TEXT, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -16, 0, 30), Size = UDim2.fromOffset(240, 28), TextXAlignment = Enum.TextXAlignment.Right })
	local rateL = label(card, "", F, 13, FAINT, { Position = UDim2.fromOffset(16, 92), Size = UDim2.new(1, -150, 0, 18) })
	-- Robux top-up (RobuxStore, 2026-10-21)
	pill(card, "Add funds", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -16, 0, 84), Size = UDim2.fromOffset(110, 28), TextSize = 13, FontFace = FB }, function()
		if _G.TCOpenStore then _G.TCOpenStore("rol") end
	end)
	-- swap sheet: You pay / You receive, flip, 25 / 50 / Max
	local swap = new("Frame", { BackgroundColor3 = CARD, Position = UDim2.fromOffset(0, 132), Size = UDim2.new(1, 0, 0, 218), ZIndex = body.ZIndex + 1 }, body)
	corner(swap, 12)
	label(swap, "Swap", FB, 16, TEXT, { Position = UDim2.fromOffset(16, 6), Size = UDim2.fromOffset(100, 30) })
	local dir = "to_rol"
	local payCap = label(swap, "You pay", FM, 12, DIM, { Position = UDim2.fromOffset(16, 40), Size = UDim2.fromOffset(200, 14) })
	local amount = input(swap, { Position = UDim2.fromOffset(16, 58), Size = UDim2.new(1, -120, 0, 42), BackgroundColor3 = CARD2, TextSize = 20, FontFace = FB }, "0")
	local payUnit = label(swap, "$", FB, 16, TEXT, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -16, 0, 58), Size = UDim2.fromOffset(90, 42), TextXAlignment = Enum.TextXAlignment.Center })
	local getCap = label(swap, "You receive", FM, 12, DIM, { Position = UDim2.fromOffset(16, 108), Size = UDim2.fromOffset(200, 14) })
	local getL = label(swap, "0", FB, 20, TEXT, { Position = UDim2.fromOffset(16, 124), Size = UDim2.new(1, -120, 0, 30) })
	local getUnit = label(swap, "ROL", FB, 16, TEXT, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -16, 0, 120), Size = UDim2.fromOffset(90, 36), TextXAlignment = Enum.TextXAlignment.Center })
	local function refresh()
		if not card.Parent then return end
		rolL.Text = num(bal.money, 2) .. " ROL"
		usdL.Text = "$ " .. num(bal.money * bal.rate) .. " in ROL"
		cashL.Text = "$ " .. num(bal.dollars)
		rateL.Text = "1 ROL = $ " .. num(bal.rate) .. (dir == "to_rol" and "   (live SOL price)" or "   \u{00B7}   $2 swap fee")
		payUnit.Text = dir == "to_rol" and "$" or "ROL"
		getUnit.Text = dir == "to_rol" and "ROL" or "$"
		local n = tonumber(amount.Text) or 0
		getL.Text = dir == "to_rol" and num(n / bal.rate, 4) or num(math.max(0, n * bal.rate - 2), 2)   -- $2 fee on ROL -> $
	end
	amount:GetPropertyChangedSignal("Text"):Connect(refresh)
	pill(swap, "\u{21C5}", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -16, 0, 8), Size = UDim2.fromOffset(40, 28), TextSize = 16 }, function()
		dir = dir == "to_rol" and "to_dollars" or "to_rol"; amount.Text = ""; refresh()
	end)
	local function frac(f)
		local have = dir == "to_rol" and bal.dollars or bal.money
		amount.Text = string.format(dir == "to_rol" and "%.2f" or "%.4f", math.floor(have * f * 10000) / 10000)
	end
	pill(swap, "25%", { Position = UDim2.fromOffset(16, 170), Size = UDim2.fromOffset(60, 32) }, function() frac(0.25) end)
	pill(swap, "50%", { Position = UDim2.fromOffset(82, 170), Size = UDim2.fromOffset(60, 32) }, function() frac(0.5) end)
	pill(swap, "Max", { Position = UDim2.fromOffset(148, 170), Size = UDim2.fromOffset(60, 32) }, function() frac(1) end)
	pill(swap, "Swap", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -16, 0, 170), Size = UDim2.fromOffset(120, 32), FontFace = FB, TextColor3 = Color3.fromRGB(10, 26, 22) }, function()
		local n = tonumber(amount.Text)
		if not n or n <= 0 then return end
		local ok, res = pcall(function() return GE.ConvertCurrency:InvokeServer(dir, n) end)
		if ok and type(res) == "table" and res.ok then
			bal.dollars = res.dollars or bal.dollars; bal.money = res.money or bal.money; bal.rate = res.rolUsdPrice or bal.rate
			amount.Text = ""; toast("Swap done"); emit("wallet")
		else
			toast("Swap failed: " .. (tostring(ok and type(res) == "table" and res.err or "try again"):gsub("_", " ")))
		end
		refresh()
	end, ACCENT)
	-- holdings
	local hold = new("Frame", { BackgroundColor3 = CARD, Position = UDim2.fromOffset(0, 362), Size = UDim2.new(1, 0, 1, -362), ZIndex = body.ZIndex + 1 }, body)
	corner(hold, 12)
	label(hold, "Coins you hold", FB, 16, TEXT, { Position = UDim2.fromOffset(16, 4), Size = UDim2.fromOffset(200, 34) })
	local hl = list(hold, { Position = UDim2.fromOffset(8, 40), Size = UDim2.new(1, -16, 1, -46) }, 2)
	local function renderHold()
		if not hl.Parent then return end
		for _, c in ipairs(hl:GetChildren()) do if c:IsA("Frame") or c:IsA("TextLabel") then c:Destroy() end end
		local rows = {}
		for sym, amt in pairs(bal.portfolio or {}) do
			amt = tonumber(amt) or 0
			if amt > 0 then table.insert(rows, { sym, amt * ((market[sym] and market[sym].price) or 0) }) end
		end
		table.sort(rows, function(a, b) return a[2] > b[2] end)
		for i, r in ipairs(rows) do
			local row = new("Frame", { BackgroundColor3 = i % 2 == 0 and CARD or CARD2, BackgroundTransparency = i % 2 == 0 and 1 or 0.5, Size = UDim2.new(1, 0, 0, 36), LayoutOrder = i, ZIndex = hl.ZIndex + 1 }, hl)
			corner(row, 8)
			local ic = new("Frame", { BackgroundTransparency = 1, Size = UDim2.fromOffset(26, 26), Position = UDim2.fromOffset(8, 5), ZIndex = row.ZIndex + 1, ClipsDescendants = true }, row)
			local snap = market[r[1]]
			if snap then pcall(function() require(RS:WaitForChild("CoinHead")).render(ic, snap.iconSeed, snap.iconHue, snap.iconHue2) end) end
			label(row, "$" .. r[1], FB, 15, TEXT, { Position = UDim2.fromOffset(42, 0), Size = UDim2.new(0.4, 0, 1, 0) })
			label(row, num(r[2], 3) .. " ROL", FM, 14, TEXT, { Position = UDim2.new(0.42, 0, 0, 0), Size = UDim2.new(0.3, 0, 1, 0), TextXAlignment = Enum.TextXAlignment.Right })
			label(row, "$ " .. num(r[2] * bal.rate), F, 14, DIM, { Position = UDim2.new(0.72, 0, 0, 0), Size = UDim2.new(0.26, 0, 1, 0), TextXAlignment = Enum.TextXAlignment.Right })
		end
		if #rows == 0 then label(hl, "No coins yet. Buy some on Terminal.", F, 14, DIM, { Size = UDim2.new(1, 0, 0, 30), Position = UDim2.fromOffset(8, 0) }) end
	end
	listeners.wallet.window = function() refresh(); renderHold() end
	listeners.market.window = renderHold
	w.onClose = function() listeners.wallet.window = nil; listeners.market.window = nil end
	refresh()
	task.spawn(function() loadBalances(); loadMarket() end)
end

-- Trenches (2026-10-22): calls + follows, holder rooms, the sniper, print & merch (ServerScriptService.TrenchLife)
apps.trenches = function()
	local body, w = makeWindow("trenches", "Trenches", "rbxassetid://132034499852046", 940, 610, Vector2.new(0, 384))
	local TL = GE:WaitForChild("TrenchLifeFn", 5)
	if not TL then label(body, "Trenches is starting up. Try again in a moment.", F, 15, DIM, { Size = UDim2.new(1, 0, 0, 30) }); return end
	local function ask(...)
		local args = table.pack(...)
		local ok, res = pcall(function() return TL:InvokeServer(table.unpack(args, 1, args.n)) end)
		return ok and type(res) == "table" and res or nil
	end
	local CH = require(RS:WaitForChild("CoinHead"))
	local function coinIcon(parent, h, size, pos)
		local f = new("Frame", { BackgroundTransparency = 1, Size = UDim2.fromOffset(size, size), Position = pos, ClipsDescendants = true, ZIndex = parent.ZIndex + 1 }, parent)
		corner(f, math.floor(size / 4))
		if h then pcall(function() CH.render(f, h.seed, h.h1, h.h2) end) end
		return f
	end
	local function usd(n) return "$" .. short(n) end
	local function card(parent, x, y, wd, ht, title)
		local f = new("Frame", { BackgroundColor3 = CARD, Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(wd, ht), ZIndex = parent.ZIndex + 1 }, parent)
		corner(f, 12)
		if title then label(f, title, FB, 15, TEXT, { Position = UDim2.fromOffset(16, 6), Size = UDim2.new(1, -32, 0, 30) }) end
		return f
	end
	local function clearList(l) for _, c in ipairs(l:GetChildren()) do if c:IsA("GuiObject") then c:Destroy() end end end
	local function ticker(d) return "$" .. string.upper(tostring(d or "")) end

	-- tabs: text with an underline under the current one
	local tabs = new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 34), ZIndex = body.ZIndex + 1 }, body)
	new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 22), SortOrder = Enum.SortOrder.LayoutOrder }, tabs)
	new("Frame", { BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.93, BorderSizePixel = 0, Position = UDim2.fromOffset(0, 34), Size = UDim2.new(1, 0, 0, 1), ZIndex = body.ZIndex + 1 }, body)
	local page = new("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 48), Size = UDim2.new(1, 0, 1, -48), ZIndex = body.ZIndex + 1 }, body)
	local tabBtns, render = {}, {}
	local function openTab(id)
		for k, b in pairs(tabBtns) do b.TextColor3 = k == id and TEXT or DIM; b.Line.Visible = k == id end
		for _, c in ipairs(page:GetChildren()) do c:Destroy() end
		_G.TCRoomMessage = nil
		render[id]()
	end
	for i, t in ipairs({ { "calls", "Calls" }, { "rooms", "Holders" }, { "sniper", "Sniper" }, { "merch", "Print & Merch" } }) do
		local b = new("TextButton", { AutoButtonColor = false, BackgroundTransparency = 1, Text = t[2], FontFace = FB, TextSize = 16, TextColor3 = DIM,
			AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 34), LayoutOrder = i, ZIndex = tabs.ZIndex + 1 }, tabs)
		new("Frame", { Name = "Line", BackgroundColor3 = ACCENT, BorderSizePixel = 0, AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 0, 1, 1), Size = UDim2.new(1, 0, 0, 2), Visible = false, ZIndex = b.ZIndex + 1 }, b)
		b.MouseButton1Click:Connect(function() play("soft"); openTab(t[1]) end)
		tabBtns[t[1]] = b
	end

	------------------------------------------------------------ Calls
	render.calls = function()
		local lead = card(page, 0, 0, 430, 494, "Top callers")
		local mineL = label(lead, "", F, 13, DIM, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -16, 0, 6), Size = UDim2.fromOffset(220, 30), TextXAlignment = Enum.TextXAlignment.Right })
		label(lead, "Score = average peak multiple of a caller's last 10 calls.", F, 12, FAINT, { Position = UDim2.fromOffset(16, 32), Size = UDim2.new(1, -32, 0, 16) })
		local ll = list(lead, { Position = UDim2.fromOffset(8, 56), Size = UDim2.new(1, -16, 1, -64) }, 4)
		local make = card(page, 442, 0, 466, 246, "Make a call")
		local search = input(make, { Position = UDim2.fromOffset(16, 40), Size = UDim2.new(1, -170, 0, 34), BackgroundColor3 = CARD2 }, "Search a ticker")
		local callBtn
		local coinsL = list(make, { Position = UDim2.fromOffset(8, 82), Size = UDim2.new(1, -16, 1, -90) }, 2)
		local feedC = card(page, 442, 258, 466, 236, "Latest calls")
		local fl = list(feedC, { Position = UDim2.fromOffset(8, 40), Size = UDim2.new(1, -16, 1, -48) }, 2)
		local picked
		local data
		local function followPill(parent, uid, on)
			local b
			b = pill(parent, on and "Following" or "Follow", { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -8, 0.5, 0), Size = UDim2.fromOffset(86, 28), TextSize = 13 }, function()
				on = not on
				local r = ask("follow", uid, on)
				if r and r.ok then b.Text = on and "Following" or "Follow" else on = not on; toast(r and r.err or "Try again") end
			end, on and CARD or CARD2)
		end
		local function renderCoins()
			if not coinsL.Parent then return end
			clearList(coinsL)
			local q = string.lower(search.Text or "")
			local arr = {}
			for sym, t in pairs(market) do
				local d = (sym:gsub("\226\128\139", ""):gsub("\226\129\160", ""))
				if q == "" or string.find(string.lower(d), q, 1, true) then table.insert(arr, { sym, t, d }) end
			end
			table.sort(arr, function(a, b) return (tonumber(a[2].volume24h) or 0) > (tonumber(b[2].volume24h) or 0) end)
			for i = 1, math.min(25, #arr) do
				local sym, t, d = arr[i][1], arr[i][2], arr[i][3]
				local row = new("TextButton", { AutoButtonColor = false, Text = "", BackgroundColor3 = sym == picked and CARD2 or CARD, Size = UDim2.new(1, -6, 0, 38), LayoutOrder = i, ZIndex = coinsL.ZIndex + 1 }, coinsL)
				corner(row, 8)
				coinIcon(row, { seed = t.iconSeed, h1 = t.iconHue, h2 = t.iconHue2 }, 28, UDim2.fromOffset(6, 5))
				label(row, ticker(d), FB, 15, TEXT, { Position = UDim2.fromOffset(44, 0), Size = UDim2.new(0.5, 0, 1, 0) })
				label(row, "MC " .. usd((tonumber(t.marketCap) or 0) * bal.rate), FM, 13, DIM, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -10, 0, 0), Size = UDim2.fromOffset(120, 38), TextXAlignment = Enum.TextXAlignment.Right })
				row.MouseButton1Click:Connect(function() play("soft"); picked = sym; callBtn.Text = "Call " .. ticker(d); renderCoins() end)
			end
		end
		callBtn = pill(make, "Pick a coin", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -16, 0, 40), Size = UDim2.fromOffset(136, 34), FontFace = FB, TextColor3 = Color3.fromRGB(10, 26, 22) }, function()
			if not picked then return end
			local r = ask("call", picked)
			if r and r.ok then toast("Called. Your followers were told."); task.spawn(function() data = ask("calls_get"); if data and lead.Parent then render.callsData() end end)
			else toast(r and r.err or "Try again") end
		end, ACCENT)
		search:GetPropertyChangedSignal("Text"):Connect(renderCoins)
		render.callsData = function()
			clearList(ll); clearList(fl)
			mineL.Text = data.score and ("Your score %.1fx"):format(data.score) or "Make 2 calls to get a score"
			for i, e in ipairs(data.leaders or {}) do
				local row = new("Frame", { BackgroundColor3 = CARD2, BackgroundTransparency = i % 2 == 0 and 1 or 0.4, Size = UDim2.new(1, -6, 0, 48), LayoutOrder = i, ZIndex = ll.ZIndex + 1 }, ll)
				corner(row, 8)
				label(row, tostring(i), FB, 15, i <= 3 and Color3.fromRGB(255, 201, 51) or DIM, { Position = UDim2.fromOffset(10, 0), Size = UDim2.fromOffset(22, 48) })
				avatar(row, e.uid, 34, { Position = UDim2.fromOffset(36, 7) })
				label(row, e.name or "?", FB, 15, TEXT, { Position = UDim2.fromOffset(80, 6), Size = UDim2.new(1, -190, 0, 20) })
				label(row, ("%.1fx avg peak"):format(e.score or 0), F, 13, DIM, { Position = UDim2.fromOffset(80, 24), Size = UDim2.new(1, -190, 0, 18) })
				if e.uid ~= player.UserId then followPill(row, e.uid, e.following) end
			end
			if #(data.leaders or {}) == 0 then label(ll, "No callers on the board yet. Make two calls to get on it.", F, 14, DIM, { Size = UDim2.new(1, 0, 0, 40), TextWrapped = true }) end
			for i, c in ipairs(data.feed or {}) do
				local row = new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, -6, 0, 44), LayoutOrder = i, ZIndex = fl.ZIndex + 1 }, fl)
				avatar(row, c.uid, 30, { Position = UDim2.fromOffset(4, 7) })
				label(row, ('%s <font color="#9297a0">called</font> %s'):format(esc(c.name), esc(ticker(c.d))), F, 14, TEXT, { RichText = true, Position = UDim2.fromOffset(42, 4), Size = UDim2.new(1, -150, 0, 18) })
				local x = c.now and ("now %.2fx"):format(c.now) or "gone"
				label(row, ("at %s  \u{00B7}  %s  \u{00B7}  %s"):format(usd(c.mcAt), x, ago(c.t)), F, 12, (c.now or 0) >= 1 and UP or DOWN, { Position = UDim2.fromOffset(42, 22), Size = UDim2.new(1, -150, 0, 16) })
				if c.uid ~= player.UserId then followPill(row, c.uid, c.following) end
			end
			if #(data.feed or {}) == 0 then label(fl, "No calls in this server yet.", F, 14, DIM, { Size = UDim2.new(1, 0, 0, 30) }) end
		end
		renderCoins()
		task.spawn(function() data = ask("calls_get"); if data and lead.Parent then render.callsData() end end)
		task.spawn(loadMarket)
		listeners.market.trenches = renderCoins
	end

	------------------------------------------------------------ Holders
	render.rooms = function()
		local side = card(page, 0, 0, 280, 494, "Holder chats")
		local rl = list(side, { Position = UDim2.fromOffset(8, 40), Size = UDim2.new(1, -16, 1, -48) }, 4)
		local main = card(page, 292, 0, 616, 494)
		local head = label(main, "Pick a coin", FB, 16, TEXT, { Position = UDim2.fromOffset(16, 0), Size = UDim2.new(1, -32, 0, 46) })
		new("Frame", { BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.94, BorderSizePixel = 0, Position = UDim2.fromOffset(0, 46), Size = UDim2.new(1, 0, 0, 1), ZIndex = main.ZIndex + 1 }, main)
		local thread = list(main, { Position = UDim2.fromOffset(10, 54), Size = UDim2.new(1, -20, 1, -112) }, 6)
		local box = input(main, { AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 10, 1, -10), Size = UDim2.new(1, -110, 0, 38), BackgroundColor3 = CARD2 }, "Message holders")
		local room, msgsR = nil, {}
		local function bubble(m, k)
			local mine = m.uid == player.UserId
			local row = new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = k, ZIndex = thread.ZIndex + 1 }, thread)
			local col = new("Frame", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(mine and 1 or 0, 0), Position = UDim2.new(mine and 1 or 0, mine and -6 or 0, 0, 0),
				Size = UDim2.fromOffset(0, 0), AutomaticSize = Enum.AutomaticSize.XY, ZIndex = row.ZIndex + 1 }, row)
			new("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 2), HorizontalAlignment = mine and Enum.HorizontalAlignment.Right or Enum.HorizontalAlignment.Left }, col)
			if not mine then label(col, m.name or "", FM, 12, DIM, { Size = UDim2.fromOffset(0, 14), AutomaticSize = Enum.AutomaticSize.X, LayoutOrder = 1 }) end
			local bub = new("Frame", { BackgroundColor3 = mine and BLUE or CARD2, Size = UDim2.fromOffset(0, 0), AutomaticSize = Enum.AutomaticSize.XY, LayoutOrder = 2, ZIndex = col.ZIndex + 1 }, col)
			corner(bub, 14)
			new("UIPadding", { PaddingLeft = UDim.new(0, 13), PaddingRight = UDim.new(0, 13), PaddingTop = UDim.new(0, 8), PaddingBottom = UDim.new(0, 9) }, bub)
			local tl = label(bub, m.text or "", F, 15, TEXT, { TextWrapped = true, Size = UDim2.fromOffset(0, 0), AutomaticSize = Enum.AutomaticSize.XY })
			new("UISizeConstraint", { MaxSize = Vector2.new(380, math.huge) }, tl)
		end
		local function renderThread()
			if not thread.Parent then return end
			clearList(thread)
			for i, m in ipairs(msgsR) do bubble(m, i) end
			if #msgsR == 0 and room then label(thread, "No messages yet. Say something to the other holders.", F, 14, DIM, { Size = UDim2.new(1, 0, 0, 30) }) end
			task.defer(function() thread.CanvasPosition = Vector2.new(0, 1e6) end)
		end
		_G.TCRoomMessage = function(key, m)
			if key ~= room or type(m) ~= "table" then return end
			for _, x in ipairs(msgsR) do if x.id and x.id == m.id then return end end
			table.insert(msgsR, m); renderThread()
		end
		local function openRoom(r)
			local res = ask("room_open", r.sym)
			if not (res and res.ok) then toast(res and res.err or "Holders only"); return end
			room = r.sym; msgsR = res.msgs or {}
			head.Text = ticker(r.d) .. " holders"
			renderThread()
		end
		local function send()
			local t = box.Text:gsub("^%s+", ""):gsub("%s+$", "")
			if #t == 0 or not room then return end
			box.Text = ""
			local r = ask("room_send", room, t)
			if not (r and r.ok) then toast(r and r.err or "Could not send") end
		end
		pill(main, "Send", { AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -10, 1, -10), Size = UDim2.fromOffset(84, 38), FontFace = FB }, send, BLUE)
		box.FocusLost:Connect(function(enter) if enter then send() end end)
		task.spawn(function()
			local res = ask("rooms_get")
			if not (res and side.Parent) then return end
			for i, r in ipairs(res.rooms or {}) do
				local b = new("TextButton", { AutoButtonColor = false, Text = "", BackgroundColor3 = CARD2, BackgroundTransparency = 0.4, Size = UDim2.new(1, -6, 0, 52), LayoutOrder = i, ZIndex = rl.ZIndex + 1 }, rl)
				corner(b, 10)
				coinIcon(b, r.head, 36, UDim2.fromOffset(8, 8))
				label(b, ticker(r.d), FB, 15, TEXT, { Position = UDim2.fromOffset(52, 7), Size = UDim2.new(1, -60, 0, 20) })
				label(b, r.dev and "You launched it" or ("You hold %.2f%%"):format(r.pct or 0), F, 12, DIM, { Position = UDim2.fromOffset(52, 27), Size = UDim2.new(1, -60, 0, 16) })
				b.MouseButton1Click:Connect(function() play("soft"); openRoom(r) end)
			end
			if #(res.rooms or {}) == 0 then
				label(rl, "Hold at least 0.1 % of a coin (1M tokens), or launch one, to get into its holder chat.", F, 14, DIM, { Size = UDim2.new(1, -8, 0, 80), TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top })
			end
		end)
	end

	------------------------------------------------------------ Sniper
	render.sniper = function()
		local c = card(page, 0, 0, 908, 494, "Sniper")
		label(c, "Buys fresh launches the moment they appear, by your rules. Fresh coins rug often: keep sizes small.", F, 14, DIM,
			{ Position = UDim2.fromOffset(16, 36), Size = UDim2.new(1, -32, 0, 20) })
		local cfg = { on = false, maxMc = 5000, amt = 0.1, cap = 3 }
		local state = label(c, "", FB, 28, TEXT, { Position = UDim2.fromOffset(16, 76), Size = UDim2.fromOffset(300, 36) })
		local toggle
		local fields = {}
		local function row(y, cap, key, hint)
			label(c, cap, FM, 14, TEXT, { Position = UDim2.fromOffset(16, y), Size = UDim2.fromOffset(300, 20) })
			label(c, hint, F, 12, FAINT, { Position = UDim2.fromOffset(16, y + 20), Size = UDim2.fromOffset(360, 16) })
			fields[key] = input(c, { Position = UDim2.fromOffset(400, y), Size = UDim2.fromOffset(200, 36), BackgroundColor3 = CARD2, TextSize = 18, FontFace = FB }, "")
		end
		row(140, "Max market cap ($)", "maxMc", "Only coins launched below this.")
		row(196, "Buy size (ROL)", "amt", "Each snipe spends this much ROL.")
		row(252, "Max buys per 10 minutes", "cap", "A ceiling, so a flood of launches can't drain you.")
		local recent = label(c, "", F, 14, DIM, { Position = UDim2.fromOffset(16, 320), Size = UDim2.fromOffset(500, 20) })
		local function paint()
			state.Text = cfg.on and "Sniper is on" or "Sniper is off"
			state.TextColor3 = cfg.on and UP or DIM
			toggle.Text = cfg.on and "Turn off" or "Turn on"
			fields.maxMc.Text = tostring(cfg.maxMc); fields.amt.Text = tostring(cfg.amt); fields.cap.Text = tostring(cfg.cap)
		end
		local function save(on)
			local r = ask("sniper_set", { on = on, maxMc = tonumber(fields.maxMc.Text), amt = tonumber(fields.amt.Text), cap = tonumber(fields.cap.Text) })
			if r and r.ok then cfg = r.cfg; paint(); toast(cfg.on and "Sniper armed" or "Sniper saved") else toast("Could not save") end
		end
		toggle = pill(c, "Turn on", { Position = UDim2.fromOffset(400, 76), Size = UDim2.fromOffset(120, 36), FontFace = FB }, function() save(not cfg.on) end, CARD2)
		pill(c, "Save", { Position = UDim2.fromOffset(530, 76), Size = UDim2.fromOffset(70, 36), FontFace = FB, TextColor3 = Color3.fromRGB(10, 26, 22) }, function() save(cfg.on) end, ACCENT)
		paint()
		task.spawn(function()
			local r = ask("sniper_get")
			if r and c.Parent then cfg = r.cfg; paint(); recent.Text = ("%d snipe%s in the last 10 minutes"):format(r.recent or 0, r.recent == 1 and "" or "s") end
		end)
	end

	------------------------------------------------------------ Print & Merch
	render.merch = function()
		local side = card(page, 0, 0, 300, 494, "Your coins")
		local cl = list(side, { Position = UDim2.fromOffset(8, 40), Size = UDim2.new(1, -16, 1, -48) }, 4)
		local picked, info
		local status = {}
		local prods = {
			{ id = "posters", name = "Posters", sub = "Five posters with the coin's head. Face a wall and press P to put one up. Up for 15 minutes." },
			{ id = "print", name = "Chest print", sub = "The coin's head and ticker printed on your chest, on every outfit.", remove = "remove_print" },
			{ id = "plate", name = "Vanity plate", sub = "Your car's number plate reads the ticker instead of your name.", remove = "remove_plate" },
		}
		local buttons = {}
		local function refreshButtons()
			for _, p in ipairs(prods) do
				local b = buttons[p.id]
				if b then b.Text = picked and ("Buy  \u{00B7}  $" .. num(info and info.prices[p.id] or 0, 0)) or "Pick a coin" end
				local s = status[p.id]
				if s and info then
					if p.id == "posters" then s.Text = (info.posters or 0) > 0 and ("%d left%s"):format(info.posters, info.posterSym and (" of " .. ticker((info.posterSym:gsub("\226\128\139", ""):gsub("\226\129\160", "")))) or "") or "None left"
					elseif p.id == "print" then s.Text = info.print and ("Wearing " .. ticker(info.print)) or "Not wearing one"
					else s.Text = info.plate and ("Plate reads " .. ticker(info.plate)) or "Plate shows your name" end
				end
			end
		end
		for i, p in ipairs(prods) do
			local c = card(page, 312, (i - 1) * 168, 596, 158, p.name)
			label(c, p.sub, F, 14, DIM, { Position = UDim2.fromOffset(16, 36), Size = UDim2.new(1, -32, 0, 40), TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top })
			status[p.id] = label(c, "", FM, 14, TEXT, { Position = UDim2.fromOffset(16, 78), Size = UDim2.new(1, -32, 0, 20) })
			buttons[p.id] = pill(c, "Pick a coin", { Position = UDim2.fromOffset(16, 108), Size = UDim2.fromOffset(190, 36), FontFace = FB, TextColor3 = Color3.fromRGB(10, 26, 22) }, function()
				if not picked then return end
				local r = ask("buy", p.id, picked)
				if r and r.ok then toast(p.name .. " done"); info = ask("merch_get") or info; refreshButtons() else toast(r and r.err or "Try again") end
			end, ACCENT)
			if p.remove then
				pill(c, "Remove", { Position = UDim2.fromOffset(216, 108), Size = UDim2.fromOffset(100, 36) }, function()
					local r = ask("buy", p.remove)
					if r and r.ok then toast(r.note or "Removed"); info = ask("merch_get") or info; refreshButtons() end
				end)
			end
		end
		task.spawn(function()
			info = ask("merch_get")
			if not (info and side.Parent) then return end
			for i, c in ipairs(info.coins or {}) do
				local b = new("TextButton", { AutoButtonColor = false, Text = "", BackgroundColor3 = CARD2, BackgroundTransparency = 0.4, Size = UDim2.new(1, -6, 0, 48), LayoutOrder = i, ZIndex = cl.ZIndex + 1 }, cl)
				corner(b, 10)
				coinIcon(b, c.head, 32, UDim2.fromOffset(8, 8))
				label(b, ticker(c.d), FB, 15, TEXT, { Position = UDim2.fromOffset(50, 0), Size = UDim2.new(0.55, 0, 1, 0) })
				label(b, usd(c.mc), FM, 13, DIM, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -10, 0, 0), Size = UDim2.fromOffset(80, 48), TextXAlignment = Enum.TextXAlignment.Right })
				b.MouseButton1Click:Connect(function()
					play("soft"); picked = c.sym
					for _, o in ipairs(cl:GetChildren()) do if o:IsA("TextButton") then o.BackgroundTransparency = 0.4 end end
					b.BackgroundTransparency = 0
					refreshButtons()
				end)
			end
			if #(info.coins or {}) == 0 then label(cl, "Buy or launch a coin first.", F, 14, DIM, { Size = UDim2.new(1, 0, 0, 30) }) end
			refreshButtons()
		end)
	end

	w.onClose = function() _G.TCRoomMessage = nil; listeners.market.trenches = nil end
	openTab("calls")
end

apps.terminal = function() showTerminal(true) end

------------------------------------------------------------------ desktop: big app tiles + widgets
local APPS = {
	{ id = "terminal", label = "Terminal", image = IMG.terminal },
	{ id = "posts", label = "Posts", image = IMG.posts },
	{ id = "messages", label = "Messages", image = IMG.messages },
	{ id = "wallet", label = "Wallet", image = IMG.wallet },
	{ id = "trenches", label = "Trenches", sheet = "rbxassetid://132034499852046", rect = Vector2.new(0, 384) },   -- rocket from ui/out/coin_glyphs.png
	{ id = "readme", label = "README.TXT", glyph = 4 },
}
local running = {}
local function openApp(id)
	local w = windows[id]
	if w then
		w.min = false; w.frame.Visible = true; focus(id); play("soft")
	elseif apps[id] then
		apps[id]()
	end
	if id ~= "terminal" and termOpen then showTerminal(false) end
	if refreshRunning then refreshRunning() end
end
local grid = new("Frame", { Name = "Apps", BackgroundTransparency = 1, Position = UDim2.fromOffset(40, 30), Size = UDim2.fromOffset(450, 620), ZIndex = 6 }, area)
new("UIGridLayout", { CellSize = UDim2.fromOffset(136, 150), CellPadding = UDim2.fromOffset(14, 14), SortOrder = Enum.SortOrder.LayoutOrder }, grid)
for i, a in ipairs(APPS) do
	local b = new("TextButton", { Name = a.id, AutoButtonColor = false, Text = "", BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 1, LayoutOrder = i, ZIndex = 7 }, grid)
	corner(b, 16)
	local tile = new("ImageLabel", { BackgroundColor3 = a.glyph and Color3.fromRGB(236, 230, 214) or CARD, BackgroundTransparency = a.glyph and 0 or 1,
		Image = a.image or GLYPHS, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 10), Size = UDim2.fromOffset(92, 92), ZIndex = 8 }, b)
	corner(tile, 22)
	if a.glyph then
		tile.Image = ""
		new("ImageLabel", { BackgroundTransparency = 1, Image = GLYPHS, ImageRectSize = Vector2.new(128, 128), ImageRectOffset = Vector2.new(a.glyph * 128, 0),
			ImageColor3 = Color3.fromRGB(60, 52, 40), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(56, 56), ZIndex = 9 }, tile)
	end
	if a.sheet then   -- a white glyph on a deep green tile (Trenches)
		tile.Image = ""; tile.BackgroundTransparency = 0; tile.BackgroundColor3 = Color3.new(1, 1, 1)
		new("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.fromRGB(44, 118, 102), Color3.fromRGB(16, 46, 42)) }, tile)
		new("ImageLabel", { BackgroundTransparency = 1, Image = a.sheet, ImageRectSize = Vector2.new(128, 128), ImageRectOffset = a.rect,
			ImageColor3 = Color3.fromRGB(240, 240, 234), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(58, 58), ZIndex = 9 }, tile)
	end
	label(b, a.label, FM, 15, TEXT, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 110), Size = UDim2.new(1, 0, 0, 20), TextXAlignment = Enum.TextXAlignment.Center })
	local dot = new("Frame", { BackgroundColor3 = TEXT, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 134), Size = UDim2.fromOffset(5, 5), Visible = false, ZIndex = 9 }, b)
	corner(dot, 3)
	running[a.id] = dot
	b.MouseEnter:Connect(function() b.BackgroundTransparency = 0.94 end)
	b.MouseLeave:Connect(function() b.BackgroundTransparency = 1 end)
	b.MouseButton1Click:Connect(function() play("click"); openApp(a.id) end)
end
refreshRunning = function()
	for id, dot in pairs(running) do dot.Visible = (id == "terminal" and termOpen) or windows[id] ~= nil end
end

-- fresh launches, under the app tiles
local wFresh = new("Frame", { Name = "FreshLaunches", BackgroundColor3 = Color3.fromRGB(16, 18, 22), BackgroundTransparency = 0.18, Position = UDim2.fromOffset(40, 360),
	Size = UDim2.fromOffset(436, 280), ZIndex = 7 }, area)
corner(wFresh, 16); stroke(wFresh, 0.92)
label(wFresh, "Fresh launches", FM, 13, DIM, { Position = UDim2.fromOffset(18, 12), Size = UDim2.new(1, -36, 0, 16) })
local freshRows = {}
for i = 1, 4 do
	local r = new("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(14, 38 + (i - 1) * 56), Size = UDim2.new(1, -28, 0, 50), ZIndex = 8 }, wFresh)
	local ic = new("Frame", { BackgroundTransparency = 1, Size = UDim2.fromOffset(40, 40), Position = UDim2.fromOffset(0, 5), ZIndex = 9, ClipsDescendants = true }, r)
	local sym = label(r, "", FB, 16, TEXT, { Position = UDim2.fromOffset(52, 6), Size = UDim2.new(1, -150, 0, 20) })
	local sub = label(r, "", F, 13, DIM, { Position = UDim2.fromOffset(52, 26), Size = UDim2.new(1, -150, 0, 16), TextTruncate = Enum.TextTruncate.AtEnd })
	local mc = label(r, "", FB, 15, TEXT, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 6), Size = UDim2.fromOffset(100, 20), TextXAlignment = Enum.TextXAlignment.Right })
	local age = label(r, "", F, 13, FAINT, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 26), Size = UDim2.fromOffset(100, 16), TextXAlignment = Enum.TextXAlignment.Right })
	freshRows[i] = { r = r, ic = ic, sym = sym, sub = sub, mc = mc, age = age }
end
local wFreshBtn = new("TextButton", { BackgroundTransparency = 1, Text = "", Size = UDim2.fromScale(1, 1), ZIndex = 20 }, wFresh)
wFreshBtn.MouseButton1Click:Connect(function() play("click"); openApp("terminal") end)
-- the official coin ($TC, user 2026-10-24: not a Pulse row, only here on the desktop home screen): its own card under Fresh
-- launches, shown only while RealCoins carries it (ReplicatedStorage.HomeSymbol); click = its chart in the Terminal
local GOLD_SOFT = Color3.fromRGB(214, 176, 96)
local wHome = new("TextButton", { Name = "OfficialCoin", AutoButtonColor = false, Text = "", BackgroundColor3 = Color3.fromRGB(16, 18, 22), BackgroundTransparency = 0.18,
	Position = UDim2.fromOffset(40, 588), Size = UDim2.fromOffset(436, 94), ZIndex = 7, Visible = false }, area)
corner(wHome, 16); stroke(wHome, 0.92)
local homeIc = new("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(16, 15), Size = UDim2.fromOffset(64, 64), ZIndex = 8, ClipsDescendants = true }, wHome)
local homeSym = label(wHome, "", FB, 20, TEXT, { Position = UDim2.fromOffset(94, 15), Size = UDim2.fromOffset(190, 24) })
local homeName = label(wHome, "", F, 14, DIM, { Position = UDim2.fromOffset(94, 39), Size = UDim2.fromOffset(190, 18) })
label(wHome, "Official coin", FM, 12, GOLD_SOFT, { Position = UDim2.fromOffset(94, 59), Size = UDim2.fromOffset(190, 16) })
local homeMc = label(wHome, "", FB, 18, TEXT, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -18, 0, 22), Size = UDim2.fromOffset(150, 22), TextXAlignment = Enum.TextXAlignment.Right })
local homeCh = label(wHome, "", FB, 13, UP, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -18, 0, 48), Size = UDim2.fromOffset(150, 18), TextXAlignment = Enum.TextXAlignment.Right })
wHome.MouseEnter:Connect(function() if RS:GetAttribute("HomeSymbol") then wHome.BackgroundTransparency = 0.08 end end)
wHome.MouseLeave:Connect(function() wHome.BackgroundTransparency = 0.18 end)
wHome.MouseButton1Click:Connect(function()
	local sym = RS:GetAttribute("HomeSymbol")
	if not sym then return end
	play("click"); openApp("terminal")
	task.delay(0.15, function() if _G.bloxfunOpenCoin then _G.bloxfunOpenCoin(sym) end end)
end)

-- widgets column
local wcol = new("Frame", { Name = "Widgets", BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -40, 0, 30), Size = UDim2.fromOffset(592, 620), ZIndex = 6 }, area)
local function widget(x, y, w, h, title)
	local f = new("Frame", { BackgroundColor3 = Color3.fromRGB(16, 18, 22), BackgroundTransparency = 0.18, Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h), ZIndex = 7 }, wcol)
	corner(f, 16); stroke(f, 0.92)
	if title then label(f, title, FM, 13, DIM, { Position = UDim2.fromOffset(18, 12), Size = UDim2.new(1, -36, 0, 16) }) end
	return f
end
-- clock
local wClock = widget(0, 0, 592, 150)
local clockL = label(wClock, "", FB, 76, TEXT, { Position = UDim2.fromOffset(22, 14), Size = UDim2.fromOffset(330, 90) })
local dayL = label(wClock, "", FM, 18, DIM, { Position = UDim2.fromOffset(26, 100), Size = UDim2.fromOffset(330, 26) })
local greet = label(wClock, "", F, 16, DIM, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -22, 0, 22), Size = UDim2.fromOffset(240, 60),
	TextXAlignment = Enum.TextXAlignment.Right, TextYAlignment = Enum.TextYAlignment.Top, TextWrapped = true })
avatar(wClock, player.UserId, 48, { AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -22, 1, -18) })
-- wallet
local wWallet = widget(0, 164, 288, 196, "Wallet")
local wRol = label(wWallet, "", FB, 30, TEXT, { Position = UDim2.fromOffset(18, 34), Size = UDim2.new(1, -36, 0, 38) })
local wRolUsd = label(wWallet, "", F, 14, DIM, { Position = UDim2.fromOffset(18, 72), Size = UDim2.new(1, -36, 0, 18) })
label(wWallet, "Cash", FM, 13, DIM, { Position = UDim2.fromOffset(18, 102), Size = UDim2.fromOffset(100, 16) })
local wCash = label(wWallet, "", FB, 20, TEXT, { Position = UDim2.fromOffset(18, 118), Size = UDim2.new(1, -36, 0, 26) })
pill(wWallet, "Open Wallet", { Position = UDim2.new(0, 18, 1, -44), Size = UDim2.new(1, -36, 0, 30), TextSize = 13 }, function() openApp("wallet") end)
-- top movers
local wMovers = widget(304, 164, 288, 196, "Top movers")
local moverRows = {}
for i = 1, 4 do
	local r = new("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(14, 34 + (i - 1) * 38), Size = UDim2.new(1, -28, 0, 34), ZIndex = 8 }, wMovers)
	local ic = new("Frame", { BackgroundTransparency = 1, Size = UDim2.fromOffset(28, 28), Position = UDim2.fromOffset(0, 3), ZIndex = 9, ClipsDescendants = true }, r)
	local sym = label(r, "", FB, 15, TEXT, { Position = UDim2.fromOffset(36, 0), Size = UDim2.new(1, -110, 0, 18) })
	local mc = label(r, "", F, 12, DIM, { Position = UDim2.fromOffset(36, 17), Size = UDim2.new(1, -110, 0, 15) })
	local ch = new("TextLabel", { BackgroundColor3 = UP, Text = "", FontFace = FB, TextSize = 13, TextColor3 = Color3.fromRGB(10, 24, 20), AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, 0, 0.5, 0), Size = UDim2.fromOffset(70, 22), ZIndex = 9 }, r)
	corner(ch, 6)
	moverRows[i] = { r = r, ic = ic, sym = sym, mc = mc, ch = ch }
end
local wMoversBtn = new("TextButton", { BackgroundTransparency = 1, Text = "", Size = UDim2.fromScale(1, 1), ZIndex = 20 }, wMovers)
wMoversBtn.MouseButton1Click:Connect(function() play("click"); openApp("terminal") end)
-- latest posts
local wPosts = widget(0, 374, 592, 236, "Latest posts")
local postRows = {}
for i = 1, 3 do
	local r = new("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(16, 36 + (i - 1) * 64), Size = UDim2.new(1, -32, 0, 58), ZIndex = 8 }, wPosts)
	local av = avatar(r, 0, 36, { Position = UDim2.fromOffset(0, 4) })
	local who = label(r, "", F, 14, TEXT, { RichText = true, Position = UDim2.fromOffset(48, 2), Size = UDim2.new(1, -48, 0, 18) })
	local txt = label(r, "", F, 14, Color3.fromRGB(206, 208, 212), { Position = UDim2.fromOffset(48, 20), Size = UDim2.new(1, -48, 0, 36), TextWrapped = true,
		TextYAlignment = Enum.TextYAlignment.Top, TextTruncate = Enum.TextTruncate.AtEnd })
	postRows[i] = { r = r, av = av, who = who, txt = txt }
end
local noPosts = label(wPosts, "Nobody has posted yet. Start the conversation.", F, 15, DIM, { Position = UDim2.fromOffset(18, 40), Size = UDim2.new(1, -36, 0, 60), Visible = false })
local wPostsBtn = new("TextButton", { BackgroundTransparency = 1, Text = "", Size = UDim2.fromScale(1, 1), ZIndex = 20 }, wPosts)
wPostsBtn.MouseButton1Click:Connect(function() play("click"); openApp("posts") end)
-- Rolana network status (2026-10-24, user: show that the real tech is working; shown as "Rolana", never the real name): a slim line under the widgets with the network's
-- live figures, read by our relay (RealCoins writes them onto ReplicatedStorage every 30 s). The slot counts on locally
-- between reads at Solana's ~400 ms per slot.
do
	local wSol = widget(0, 620, 592, 32)
	local dot = new("Frame", { BackgroundColor3 = FAINT, AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 16, 0.5, 0), Size = UDim2.fromOffset(7, 7), ZIndex = 9 }, wSol)
	new("UICorner", { CornerRadius = UDim.new(1, 0) }, dot)
	label(wSol, "Rolana", FM, 13, TEXT, { Position = UDim2.fromOffset(31, 0), Size = UDim2.new(0, 120, 1, 0) })   -- the network's in-game name (user 2026-10-24)
	local figs = label(wSol, "", F, 13, DIM, { RichText = true, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -16, 0, 0), Size = UDim2.new(1, -170, 1, 0),
		TextXAlignment = Enum.TextXAlignment.Right, TextTruncate = Enum.TextTruncate.AtEnd })
	local SEP = '<font color="#5c616a">   \u{00B7}   </font>'
	local function b(s) return '<font color="#ececE8">' .. s .. '</font>' end
	task.spawn(function()
		while true do
			task.wait(gui.Enabled and 0.4 or 2)
			if gui.Enabled then
				local at = RS:GetAttribute("SolStatusAt")
				local fresh = at and os.time() - at < 120
				if not fresh then
					figs.Text = "waiting for the network"
					dot.BackgroundColor3 = FAINT
				else
					local tps, slot = RS:GetAttribute("SolTps"), RS:GetAttribute("SolSlot")
					local parts = {}
					if tps then table.insert(parts, b(num(tps, 0)) .. " TPS") end
					if slot then table.insert(parts, "slot " .. b(num(slot + math.floor((os.time() - at + 10) * 2.5), 0))) end
					table.insert(parts, "pump.fun " .. b(num(RS:GetAttribute("PumpLaunches1h") or 0, 0)) .. " new / h")
					table.insert(parts, b(num(RS:GetAttribute("PumpGrads24h") or 0, 0)) .. " graduated")
					figs.Text = table.concat(parts, SEP)
					dot.BackgroundColor3 = RS:GetAttribute("PumpLive") and UP or Color3.fromRGB(230, 180, 90)
				end
			end
		end
	end)
end

local function renderWidgets()
	wRol.Text = num(bal.money, 2) .. " ROL"
	wRolUsd.Text = "$ " .. num(bal.money * bal.rate) .. "  at $ " .. num(bal.rate) .. " / ROL"
	wCash.Text = "$ " .. num(bal.dollars)
	-- movers: biggest change since launch among coins still on the curve or graduated
	local arr = {}
	local homeSymbol = RS:GetAttribute("HomeSymbol")
	for sym, t in pairs(market) do if sym ~= homeSymbol then table.insert(arr, { sym, t, change(t) }) end end
	table.sort(arr, function(a, b) return a[3] > b[3] end)
	for i, row in ipairs(moverRows) do
		local e = arr[i]
		row.r.Visible = e ~= nil
		if e then
			row.sym.Text = "$" .. e[1]
			row.mc.Text = "MC $" .. short((tonumber(e[2].marketCap) or 0) * bal.rate)
			row.ch.Text = (e[3] >= 0 and "+" or "") .. string.format("%.1f%%", e[3])
			row.ch.BackgroundColor3 = e[3] >= 0 and UP or DOWN
			if row.ic:GetAttribute("Seed") ~= e[2].iconSeed then
				row.ic:SetAttribute("Seed", e[2].iconSeed)
				pcall(function() require(RS:WaitForChild("CoinHead")).render(row.ic, e[2].iconSeed, e[2].iconHue, e[2].iconHue2) end)
			end
		end
	end
	local tw = sortedTweets()
	noPosts.Visible = #tw == 0
	-- fresh launches: the newest coins
	local fresh = {}
	for sym, t in pairs(market) do if sym ~= homeSymbol then table.insert(fresh, { sym, t }) end end
	table.sort(fresh, function(a, b) return (tonumber(a[2].launchedAt) or 0) > (tonumber(b[2].launchedAt) or 0) end)
	for i, row in ipairs(freshRows) do
		local e = fresh[i]
		row.r.Visible = e ~= nil
		if e then
			row.sym.Text = "$" .. e[1]
			row.sub.Text = tostring(e[2].name or "") .. (e[2].launcherName and ("  ·  by " .. e[2].launcherName) or "")
			row.mc.Text = "$" .. short((tonumber(e[2].marketCap) or 0) * bal.rate)
			row.age.Text = ago(e[2].launchedAt) .. " old"
			if row.ic:GetAttribute("Seed") ~= e[2].iconSeed then
				row.ic:SetAttribute("Seed", e[2].iconSeed)
				pcall(function() require(RS:WaitForChild("CoinHead")).render(row.ic, e[2].iconSeed, e[2].iconHue, e[2].iconHue2) end)
			end
		end
	end
	do   -- the official coin's card (Fresh launches gives up its fourth row for it)
		-- before launch (no HomeMint, user 2026-10-24: "visible in public but not tradeable") the card still shows $TC with its
		-- logo, "Soon" and "on pump.fun" in place of the figures; it is not a coin entry, so there is nothing to trade
		local h = homeSymbol and market[homeSymbol]
		wHome.Visible = true
		wHome.Active = h ~= nil; wHome.AutoButtonColor = false
		wFresh.Size = UDim2.fromOffset(436, 214)
		freshRows[4].r.Visible = false
		if not h then
			homeSym.Text = "$TC"
			homeName.Text = "Trench County"
			homeMc.Text = "Soon"
			homeCh.Text = "on pump.fun"
			homeCh.TextColor3 = DIM
			if homeIc:GetAttribute("Seed") ~= -1 then
				homeIc:SetAttribute("Seed", -1)
				pcall(function() local CH = require(RS:WaitForChild("CoinHead")); CH.render(homeIc, CH.HOME_SEED) end)
			end
		end
		if h then
			homeSym.Text = "$" .. tostring(homeSymbol):gsub("[\226][\128\129][\139\160]", "")
			homeName.Text = tostring(h.name or "")
			homeMc.Text = "MC $" .. short((tonumber(h.marketCap) or 0) * bal.rate)
			local ch = change(h)
			homeCh.Text = (ch >= 0 and "+" or "") .. string.format("%.1f%%", ch)
			homeCh.TextColor3 = ch >= 0 and UP or DOWN
			if homeIc:GetAttribute("Seed") ~= h.iconSeed then
				homeIc:SetAttribute("Seed", h.iconSeed)
				pcall(function() require(RS:WaitForChild("CoinHead")).render(homeIc, h.iconSeed, h.iconHue, h.iconHue2) end)
			end
		end
	end
	for i, row in ipairs(postRows) do
		local t = tw[i]
		row.r.Visible = t ~= nil
		if t then
			row.av.Image = "rbxthumb://type=AvatarHeadShot&id=" .. tostring(t.author) .. "&w=150&h=150"
			row.who.Text = string.format('<b>%s</b>  <font color="#8a8f99">· %s</font>', esc(t.authorName), ago(t.time))
			row.txt.Text = t.text or ""
		end
	end
end
listeners.wallet.widgets = renderWidgets
listeners.market.widgets = renderWidgets
listeners.posts.widgets = renderWidgets
task.spawn(function()
	while true do
		local now = os.date("*t")
		clockL.Text = os.date("%H:%M")
		dayL.Text = os.date("%A, %d %B")
		dateL.Text = os.date("%a %d %b   %H:%M")
		greet.Text = (now.hour < 12 and "Good morning" or now.hour < 18 and "Good afternoon" or "Good evening") .. ",\n" .. player.DisplayName
		task.wait(5)
	end
end)

------------------------------------------------------------------ pointer
local pgui = new("ScreenGui", { Name = "TrenchOSPointer", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 200, Enabled = false }, pg)
local pointer = new("ImageLabel", { BackgroundTransparency = 1, Image = POINTER, Size = UDim2.fromOffset(32, 32), AnchorPoint = Vector2.new(8 / 64, 6 / 64), ZIndex = 10 }, pgui)
local pScale = new("UIScale", {}, pointer)
local ppos = Vector2.zero
local pointerConn
local function pointerOn(on)
	pgui.Enabled = on
	UIS.MouseIconEnabled = not on
	if pointerConn then pointerConn:Disconnect(); pointerConn = nil end
	if on then
		ppos = UIS:GetMouseLocation()
		pointerConn = RunService.RenderStepped:Connect(function(dt)
			UIS.MouseIconEnabled = false   -- other scripts may turn the system cursor back on
			local m = UIS:GetMouseLocation()
			ppos = ppos:Lerp(m, 1 - math.exp(-dt * 45))   -- a touch of glide, no lag
			pointer.Position = UDim2.fromOffset(ppos.X, ppos.Y)
		end)
	end
end
UIS.InputBegan:Connect(function(io)
	if pgui.Enabled and io.UserInputType == Enum.UserInputType.MouseButton1 then
		TweenService:Create(pScale, TweenInfo.new(0.06), { Scale = 0.88 }):Play()
	end
end)
UIS.InputEnded:Connect(function(io)
	if pgui.Enabled and io.UserInputType == Enum.UserInputType.MouseButton1 then
		TweenService:Create(pScale, TweenInfo.new(0.1), { Scale = 1 }):Play()
	end
end)

------------------------------------------------------------------ closing / reopening (you stay seated)
-- (the "Press E to use the PC · Space to stand up" hint was removed, user 2026-10-21: E still reopens it silently)
local function seatedAtPC()
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	local seat = hum and hum.SeatPart
	return seat ~= nil and seat.Name == "ChairSeat"
end
local function closePCNow()
	play("soft")
	if term.Enabled and _G.bloxfunCloseTerminal then _G.bloxfunCloseTerminal() end
end
closePC.MouseButton1Click:Connect(closePCNow)
_G.TCDesktopClose = closePCNow
UIS.InputBegan:Connect(function(io, processed)
	if processed or io.KeyCode ~= Enum.KeyCode.E then return end
	if seatedAtPC() and not term.Enabled and _G.bloxfunOpenTerminal then _G.bloxfunOpenTerminal() end
end)

------------------------------------------------------------------ enter / leave
local seenReadme = false
_G.TCDesktopEnter = function()
	atPC = true
	closePC.BackgroundColor3 = CARD2
	layout()
	gui.Enabled = true
	local bd = term:FindFirstChild("Backdrop"); if bd then bd.Visible = false end   -- the monitor replaces the dimmed backdrop
	showTerminal(false)
	terminalChrome(true)
	fitTerminal()
	pointerOn(true)
	refreshRunning()
	task.spawn(function() loadBalances(); loadMarket(); loadTweets() end)
	-- README.TXT no longer opens by itself (user 2026-10-21): it waits on the desktop
end
_G.TCDesktopLeave = function()
	atPC = false
	gui.Enabled = false
	pointerOn(false)
	terminalChrome(false)
	term.DisplayOrder = 40
	local bd = term:FindFirstChild("Backdrop"); if bd then bd.Visible = true end
	termOpen = false
	termShield.Visible = false
	if termRoot then termRoot.Visible = true end
	fitTerminal()
end

------------------------------------------------------------------ message notifications (2026-10-23, user)
-- A DM while you sit at a PC: a banner slides in at the top right of the TrenchOS screen (over the terminal too: its own
-- ScreenGui above both) with the sender's headshot, name and message for ~5 s; click it to open Messages on that chat.
-- The Messages tile carries a gold unread count until the app is opened.
do
	local ngui = new("ScreenGui", { Name = "TrenchOSNotify", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 46, ZIndexBehavior = Enum.ZIndexBehavior.Sibling }, pg)
	local holder = new("Frame", { BackgroundTransparency = 1, Size = UDim2.fromOffset(0, 0) }, ngui)
	local hscale = new("UIScale", {}, holder)
	local tile = grid:FindFirstChild("messages")
	local badge
	if tile then
		badge = new("TextLabel", { Name = "Unread", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -16, 0, 4), Size = UDim2.fromOffset(28, 28),
			BackgroundColor3 = Color3.fromRGB(255, 201, 51), TextColor3 = Color3.fromRGB(22, 17, 4), FontFace = FB, TextSize = 15, Text = "", Visible = false, ZIndex = 40 }, tile)
		corner(badge, 14)
	end
	local unread = 0
	local function setUnread(n) unread = n; if badge then badge.Visible = n > 0; badge.Text = n > 9 and "9+" or tostring(n) end end
	onMessagesOpen = function() setUnread(0) end
	local token, current = 0, nil
	local function hide(my)
		if my ~= token or not current then return end
		local c = current
		TweenService:Create(c, TweenInfo.new(0.28, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Position = UDim2.fromOffset(420, 0), GroupTransparency = 1 }):Play()
		task.delay(0.3, function() if c.Parent then c:Destroy() end; if current == c then current = nil end end)
	end
	local function show(m)
		token += 1
		local my = token
		if current then current:Destroy(); current = nil end
		local r = SCREEN_RECT
		hscale.Scale = r.s
		holder.Position = UDim2.fromOffset(r.x + r.w - 18 * r.s, r.y + 46 * r.s)   -- under the top bar, at the screen's right edge
		local card = new("CanvasGroup", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromOffset(420, 0), Size = UDim2.fromOffset(372, 92),
			BackgroundColor3 = Color3.fromRGB(26, 28, 34), GroupTransparency = 1 }, holder)
		corner(card, 18); stroke(card, 0.86)
		new("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(205, 208, 214)) }, card)
		local ic = new("ImageLabel", { BackgroundTransparency = 1, Image = IMG.messages, Size = UDim2.fromOffset(16, 16), Position = UDim2.fromOffset(14, 12) }, card)
		corner(ic, 4)
		label(card, "MESSAGES", FB, 11, DIM, { Position = UDim2.fromOffset(38, 9), Size = UDim2.fromOffset(160, 20) })
		label(card, "now", F, 12, FAINT, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -14, 0, 9), Size = UDim2.fromOffset(60, 20), TextXAlignment = Enum.TextXAlignment.Right })
		avatar(card, m.from, 40, { Position = UDim2.fromOffset(14, 38) })
		label(card, m.fromName or "Message", FB, 15, TEXT, { Position = UDim2.fromOffset(64, 36), Size = UDim2.new(1, -78, 0, 20), TextTruncate = Enum.TextTruncate.AtEnd })
		label(card, m.text or "", F, 14, DIM, { Position = UDim2.fromOffset(64, 56), Size = UDim2.new(1, -78, 0, 20), TextTruncate = Enum.TextTruncate.AtEnd })
		local hit = new("TextButton", { BackgroundTransparency = 1, Text = "", Size = UDim2.fromScale(1, 1), ZIndex = 20 }, card)
		hit:SetAttribute("BloxSfxBound", true)
		hit.MouseButton1Click:Connect(function()
			play("click")
			token += 1
			card:Destroy(); if current == card then current = nil end
			if msgSelect then
				openApp("messages"); msgSelect(m.from)
			else
				pendingChat = m.from; openApp("messages")
			end
		end)
		current = card
		TweenService:Create(card, TweenInfo.new(0.42, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { Position = UDim2.fromOffset(0, 0), GroupTransparency = 0 }):Play()
		play("soft")
		task.delay(5, function() hide(my) end)
	end
	local lastKey
	GE.PhoneMessage.OnClientEvent:Connect(function(m)
		if type(m) ~= "table" or m.from == player.UserId then return end
		local key = tostring(m.id or "") .. "|" .. tostring(m.time) .. "|" .. tostring(m.from) .. "|" .. tostring(m.text)
		if key == lastKey then return end
		lastKey = key
		if listeners.msgs.window then return end   -- Messages is open: the chat list already shows it
		setUnread(unread + 1)
		if atPC then show(m) end
	end)
end
