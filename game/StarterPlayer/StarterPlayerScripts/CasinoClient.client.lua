-- CasinoClient v2 (2026-10-17): MONARCH's game panels + world VFX, played with CHIPS (casino-only, free daily,
-- never bought, never cashed out; see CasinoService). What every player sees:
--   * chips plaque (top centre) only inside the casino, with a rolling count
--   * slots: real reel strips that scroll, settle one by one with a small bounce, win pulse + chip burst
--   * roulette: chips tossed onto the board; in 3D the ball runs the rim against the wheel, spirals in, bounces and drops
--     into the winning pocket, then rides it
--   * blackjack: cards dealt from the shoe with a flip in the panel, and real cards dealt and flipped on the felt in 3D
-- Server rules: ServerScriptService.CasinoService.
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local HttpService = game:GetService("HttpService")
local player = Players.LocalPlayer
local GameEvents = RS:WaitForChild("GameEvents")
local Action = GameEvents:WaitForChild("CasinoAction")
local Open = GameEvents:WaitForChild("CasinoOpen")
local SoundBank = require(RS:WaitForChild("SoundBank"))
local SoundService = game:GetService("SoundService")
-- sound: ui(name) plays flat for this player (panel actions), at(part, name) plays positionally for everyone nearby
local function ui(name, vol, pitch) return SoundBank.play("casino", name, SoundService, vol or 0.5, pitch) end
local function at(part, name, vol, pitch) if part then return SoundBank.play("casino", name, part, vol or 0.5, pitch) end end
local function loopAt(parent, name, vol) local snd = SoundBank.make("casino", name, parent, { Volume = vol or 0.4 }); if snd then snd:Play() end; return snd end
local function seatedAt(model)
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	return hum and hum.SeatPart and hum.SeatPart:IsDescendantOf(model)
end

local ICON = {
	seven = 94805876799479, bar = 99391834215288, bar2 = 87452173523253, bell = 128528400591860,
	cherry = 101434483138118, diamond = 101426598738797, coin = 92340081745681,
}
local CHIP_ICON = "rbxassetid://138757324824588"
local SUIT = { [1] = 126921471196537, [2] = 74116074334934, [3] = 95817415552208, [4] = 107674594902193 } -- spade heart diamond club
local RANKS = { "A", "2", "3", "4", "5", "6", "7", "8", "9", "10", "J", "Q", "K" }
local SYMS = { "cherry", "bell", "bar", "bar2", "coin", "diamond", "seven" }
local WHEEL = { 0, 32, 15, 19, 4, 21, 2, 25, 17, 34, 6, 27, 13, 36, 11, 30, 8, 23, 10, 5, 24, 16, 33, 1, 20, 14, 31, 9, 22, 18, 29, 7, 28, 12, 35, 3, 26 }
local SANS = "rbxasset://fonts/families/BuilderSans.json"
local F_BOLD = Font.new(SANS, Enum.FontWeight.Bold)
local F_MED = Font.new(SANS, Enum.FontWeight.Medium)
local F_MONO = Font.new("rbxasset://fonts/families/BuilderMono.json", Enum.FontWeight.Medium)
local F_SERIF = Font.new("rbxasset://fonts/families/Merriweather.json", Enum.FontWeight.Bold)
local BG = Color3.fromRGB(14, 16, 20)
local LINE = Color3.fromRGB(44, 46, 52)
local TEXT = Color3.fromRGB(226, 228, 232)
local MUTED = Color3.fromRGB(140, 146, 158)
local GOLD = Color3.fromRGB(214, 176, 104)
local FELT = Color3.fromRGB(16, 70, 40)
local CARD = Color3.fromRGB(246, 242, 234)
local BACK = Color3.fromRGB(110, 24, 32)
local RED = {}
for _, n in ipairs({ 1, 3, 5, 7, 9, 12, 14, 16, 18, 19, 21, 23, 25, 27, 30, 32, 34, 36 }) do RED[n] = true end

local function fmt(n)
	local s = tostring(math.floor(n or 0))
	return s:reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", "")
end
local function new(class, props, parent)
	local o = Instance.new(class)
	for k, v in pairs(props) do o[k] = v end
	o.Parent = parent
	return o
end
local function corner(o, r) return new("UICorner", { CornerRadius = UDim.new(0, r or 8) }, o) end
local function stroke(o, c, t, th) return new("UIStroke", { Color = c or LINE, Thickness = th or 1, Transparency = t or 0, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, o) end
local function label(parent, text, font, size, color, pos, sz, align)
	return new("TextLabel", { BackgroundTransparency = 1, Text = text, FontFace = font, TextSize = size, TextColor3 = color, Position = pos, Size = sz,
		TextXAlignment = align or Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd }, parent)
end
local function tween(o, t, props, style, dir)
	local tw = TweenService:Create(o, TweenInfo.new(t, style or Enum.EasingStyle.Quint, dir or Enum.EasingDirection.Out), props)
	tw:Play()
	return tw
end
local function button(parent, text, pos, sz, primary)
	local b = new("TextButton", { AutoButtonColor = false, Text = text, FontFace = F_BOLD, TextSize = 15, Position = pos, Size = sz,
		BackgroundColor3 = primary and GOLD or Color3.fromRGB(28, 30, 36), TextColor3 = primary and Color3.fromRGB(20, 16, 10) or TEXT }, parent)
	corner(b, 8)
	if not primary then stroke(b, LINE) end
	local sc = new("UIScale", {}, b)
	b.MouseEnter:Connect(function() tween(b, 0.12, { BackgroundTransparency = 0.1 }) end)
	b.MouseLeave:Connect(function() tween(b, 0.12, { BackgroundTransparency = 0 }) end)
	b.MouseButton1Down:Connect(function() tween(sc, 0.08, { Scale = 0.95 }) end)
	b.MouseButton1Up:Connect(function() tween(sc, 0.18, { Scale = 1 }, Enum.EasingStyle.Back) end)
	return b
end

local gui = new("ScreenGui", { Name = "Casino", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 40 }, player:WaitForChild("PlayerGui"))

-- ======================================================================= chips plaque (casino only)
local plaque = new("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, -60), Size = UDim2.fromOffset(190, 40), BackgroundColor3 = BG, BackgroundTransparency = 0.08, Visible = false }, gui)
corner(plaque, 20); stroke(plaque, GOLD, 0.6)
new("ImageLabel", { BackgroundTransparency = 1, Image = CHIP_ICON, Position = UDim2.fromOffset(8, 6), Size = UDim2.fromOffset(28, 28) }, plaque)
local plaqueAmt = label(plaque, "0", F_MONO, 17, TEXT, UDim2.fromOffset(42, 0), UDim2.new(1, -96, 1, 0))
label(plaque, "CHIPS", F_BOLD, 12, GOLD, UDim2.new(1, -56, 0, 0), UDim2.fromOffset(46, 40), Enum.TextXAlignment.Right)
local shownChips = 0
local chipsTarget = 0
local function setChips(n) chipsTarget = n or chipsTarget end
RunService.RenderStepped:Connect(function(dt)
	if math.abs(shownChips - chipsTarget) > 0.5 then
		shownChips += (chipsTarget - shownChips) * math.min(1, dt * 8)
		if math.abs(shownChips - chipsTarget) < 1 then shownChips = chipsTarget end
		plaqueAmt.Text = fmt(shownChips)
	end
end)
player:GetAttributeChangedSignal("Chips"):Connect(function() setChips(player:GetAttribute("Chips")) end)
setChips(player:GetAttribute("Chips") or 0); shownChips = chipsTarget; plaqueAmt.Text = fmt(shownChips)
local inside = false
local function insideCasino()
	local hrp = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	local casino = workspace:FindFirstChild("World") and workspace.World:FindFirstChild("Monarch")
	local vol = casino and casino:FindFirstChild("InteriorVolume")
	if not hrp or not vol then return false end
	local l = vol.CFrame:PointToObjectSpace(hrp.Position)
	local h = vol.Size / 2 + Vector3.new(2, 2, 2)
	return math.abs(l.X) < h.X and math.abs(l.Y) < h.Y and math.abs(l.Z) < h.Z
end
task.spawn(function()
	while true do
		task.wait(0.3)
		local now = insideCasino()
		if now ~= inside then
			inside = now
			if now then plaque.Visible = true; tween(plaque, 0.35, { Position = UDim2.new(0.5, 0, 0, 62) })
			else tween(plaque, 0.3, { Position = UDim2.new(0.5, 0, 0, -60) }, Enum.EasingStyle.Quint, Enum.EasingDirection.In) end
		end
	end
end)

-- ======================================================================= panel shell
local panel = new("Frame", { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, 360), Size = UDim2.fromOffset(660, 340), BackgroundColor3 = BG, BackgroundTransparency = 0.04, Visible = false, ClipsDescendants = false }, gui)
corner(panel, 12); local panelStroke = stroke(panel, Color3.fromRGB(255, 255, 255), 0.92)
local title = label(panel, "MONARCH", F_SERIF, 14, GOLD, UDim2.fromOffset(18, 12), UDim2.fromOffset(260, 18))
local sub = label(panel, "", F_MED, 13, MUTED, UDim2.fromOffset(18, 30), UDim2.fromOffset(360, 16))
local leave = button(panel, "Leave", UDim2.new(1, -72, 0, 10), UDim2.fromOffset(58, 28))
local status = label(panel, "", F_BOLD, 16, TEXT, UDim2.new(0, 18, 1, -36), UDim2.new(1, -36, 0, 24), Enum.TextXAlignment.Center)
local body = new("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 56), Size = UDim2.new(1, 0, 1, -100) }, panel)
local fx = new("Frame", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 20 }, panel)   -- flying chips live here
local views = {}
local current, currentModel
local busy = false
local function say(text, color) status.Text = text or ""; status.TextColor3 = color or TEXT end

local CHIPS = { 100, 500, 1000, 5000, 25000 }
local chip = 1000
local chipRow = new("Frame", { BackgroundTransparency = 1, Position = UDim2.new(0, 18, 1, -72), Size = UDim2.new(1, -36, 0, 32) }, panel)
local chipButtons = {}
for i, v in ipairs(CHIPS) do
	local b = button(chipRow, "", UDim2.fromOffset((i - 1) * 78, 0), UDim2.fromOffset(72, 32))
	new("ImageLabel", { BackgroundTransparency = 1, Image = CHIP_ICON, Position = UDim2.fromOffset(6, 5), Size = UDim2.fromOffset(22, 22) }, b)
	label(b, v >= 1000 and ((v / 1000) .. "K") or tostring(v), F_BOLD, 13, TEXT, UDim2.fromOffset(32, 0), UDim2.new(1, -36, 1, 0))
	chipButtons[v] = b
	b.MouseButton1Click:Connect(function()
		chip = v
		for cv, cb in pairs(chipButtons) do cb:FindFirstChildOfClass("UIStroke").Color = cv == chip and GOLD or LINE end
	end)
end
for cv, cb in pairs(chipButtons) do cb:FindFirstChildOfClass("UIStroke").Color = cv == chip and GOLD or LINE end

-- a chip that flies along an arc from one GUI point to another (absolute pixels), then vanishes / lands
local function flyChip(from, to, dur, keep)
	local c = new("ImageLabel", { BackgroundTransparency = 1, Image = CHIP_ICON, AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(26, 26), ZIndex = 30 }, gui)
	local t0 = os.clock()
	dur = dur or 0.35
	local conn
	conn = RunService.RenderStepped:Connect(function()
		local t = math.min(1, (os.clock() - t0) / dur)
		local e = 1 - (1 - t) ^ 3
		local p = from:Lerp(to, e) - Vector2.new(0, math.sin(t * math.pi) * 60)
		c.Position = UDim2.fromOffset(p.X, p.Y)
		c.Rotation = (1 - e) * 220
		if t >= 1 then
			conn:Disconnect()
			ui("chip", 0.45, 0.95 + math.random() * 0.1)
			if keep then return end
			tween(c, 0.15, { ImageTransparency = 1, Size = UDim2.fromOffset(18, 18) }).Completed:Connect(function() c:Destroy() end)
		end
	end)
	return c
end
local function centreOf(g) return g.AbsolutePosition + g.AbsoluteSize / 2 + Vector2.new(0, game:GetService("GuiService"):GetGuiInset().Y * 0) end
-- win burst: a handful of chips spray up from a point and fall away
local function burst(at, n)
	for k = 1, n or 12 do
		local c = new("ImageLabel", { BackgroundTransparency = 1, Image = CHIP_ICON, AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(20, 20), ZIndex = 30 }, gui)
		local vx, vy = (math.random() - 0.5) * 420, -260 - math.random() * 240
		local t0 = os.clock()
		local spin = (math.random() - 0.5) * 900
		local conn
		conn = RunService.RenderStepped:Connect(function()
			local t = os.clock() - t0
			local p = at + Vector2.new(vx * t, vy * t + 700 * t * t)
			c.Position = UDim2.fromOffset(p.X, p.Y); c.Rotation = spin * t
			c.ImageTransparency = math.clamp((t - 0.6) / 0.4, 0, 1)
			if t > 1 then conn:Disconnect(); c:Destroy() end
		end)
	end
end
local function glow()
	panelStroke.Color = GOLD; panelStroke.Transparency = 0.1
	tween(panelStroke, 1.2, { Transparency = 0.92 })
	task.delay(1.2, function() panelStroke.Color = Color3.fromRGB(255, 255, 255) end)
end

-- ======================================================================= slots
do
	local v = new("Frame", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Visible = false }, body)
	views.slots = v
	local SYM = 104
	local strips = {}
	for i = 1, 3 do
		local win = new("Frame", { Position = UDim2.new(0.5, (i - 2) * 132 - 60, 0, 4), Size = UDim2.fromOffset(120, 132), BackgroundColor3 = Color3.fromRGB(236, 230, 216), ClipsDescendants = true }, v)
		corner(win, 10); stroke(win, GOLD, 0.25)
		local strip = new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, SYM * 30) }, win)
		local imgs = {}
		for k = 1, 30 do
			imgs[k] = new("ImageLabel", { BackgroundTransparency = 1, Image = "rbxassetid://" .. ICON[SYMS[math.random(1, #SYMS)]], Position = UDim2.new(0.1, 0, 0, (k - 1) * SYM + 10), Size = UDim2.new(0.8, 0, 0, SYM - 20) }, strip)
		end
		-- curved-drum shading top and bottom
		local shade = new("Frame", { BackgroundColor3 = Color3.new(0, 0, 0), Size = UDim2.fromScale(1, 1), BackgroundTransparency = 0, ZIndex = 3 }, win)
		new("UIGradient", { Rotation = 90, Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(0.25, 1), NumberSequenceKeypoint.new(0.75, 1), NumberSequenceKeypoint.new(1, 0.35) }) }, shade)
		strip.Position = UDim2.fromOffset(0, -(SYM * 28) + 14)   -- show symbol 29 centred
		strips[i] = { strip = strip, imgs = imgs, win = win }
	end
	local payline = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, 4 + 66), Size = UDim2.fromOffset(410, 2), BackgroundColor3 = GOLD, BackgroundTransparency = 1, ZIndex = 5 }, v)
	local spin = button(v, "SPIN", UDim2.new(0.5, -70, 0, 146), UDim2.fromOffset(140, 34), true)
	spin.MouseButton1Click:Connect(function()
		if busy then return end
		busy = true
		say("")
		payline.BackgroundTransparency = 1
		flyChip(centreOf(chipButtons[chip]), centreOf(spin), 0.3)
		local res = Action:InvokeServer("spin", chip)
		if not res or not res.ok then busy = false; say(res and res.err or "Try again", Color3.fromRGB(226, 120, 120)); return end
		local spinSnd = loopAt(SoundService, "reel_spin", 0.35)
		for i = 1, 3 do
			task.delay(1.0 + i * 0.38 - 0.12, function() ui("reel_stop", 0.55, 0.95 + i * 0.04); if i == 3 and spinSnd then spinSnd:Destroy() end end)
		end
		for i = 1, 3 do
			local s = strips[i]
			-- refill the strip: random symbols, the result at index 4, then reset to the bottom and roll up to it
			for k = 1, 30 do s.imgs[k].Image = "rbxassetid://" .. ICON[SYMS[math.random(1, #SYMS)]] end
			s.imgs[4].Image = "rbxassetid://" .. ICON[res.reels[i]]
			s.strip.Position = UDim2.fromOffset(0, -(SYM * 28) + 14)
			local dur = 1.0 + i * 0.38
			tween(s.strip, dur, { Position = UDim2.fromOffset(0, -(SYM * 3) + 14) }, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
		end
		task.delay(1.0 + 3 * 0.38 + 0.05, function()
			busy = false
			if res.win > 0 then
				say("Win " .. fmt(res.win) .. " chips", GOLD)
				ui("win", 0.5)
				payline.BackgroundTransparency = 0.1
				for i = 1, 3 do
					local sc = new("UIScale", {}, strips[i].imgs[4])
					tween(sc, 0.18, { Scale = 1.15 }, Enum.EasingStyle.Quad).Completed:Connect(function() tween(sc, 0.4, { Scale = 1 }, Enum.EasingStyle.Back) end)
				end
				glow()
				burst(centreOf(strips[2].win), math.clamp(math.floor(res.win / chip) * 3, 6, 22))
			else
				say("No win", MUTED)
			end
			setChips(res.balance)
		end)
	end)
end

-- ======================================================================= roulette (panel)
do
	local v = new("Frame", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Visible = false }, body)
	views.roulette = v
	local board = new("Frame", { Position = UDim2.fromOffset(18, 0), Size = UDim2.new(1, -36, 0, 146), BackgroundColor3 = FELT }, v)
	corner(board, 8)
	new("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(200, 200, 200)) }, board)
	local bets, stacks, cells = {}, {}, {}
	local function stackUpdate(key)
		local cellBtn = cells[key]
		local st = stacks[key]
		if not st then
			st = new("ImageLabel", { BackgroundTransparency = 1, Image = CHIP_ICON, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(22, 22), ZIndex = 4 }, cellBtn)
			new("TextLabel", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), FontFace = F_BOLD, TextSize = 9, TextColor3 = Color3.fromRGB(30, 20, 10), ZIndex = 5, Name = "Amt" }, st)
			stacks[key] = st
		end
		local a = bets[key] or 0
		st.Amt.Text = a >= 1000 and ((math.floor(a / 100) / 10) .. "K") or tostring(a)
		st.Visible = a > 0
	end
	local function cell(key, text, x, y, w, h, col)
		local b = new("TextButton", { AutoButtonColor = false, Text = text, FontFace = F_BOLD, TextSize = 13, TextColor3 = Color3.fromRGB(240, 236, 224),
			Position = UDim2.fromScale(x, y), Size = UDim2.fromScale(w, h), BackgroundColor3 = col or FELT, BackgroundTransparency = col and 0 or 1 }, board)
		stroke(b, Color3.fromRGB(220, 210, 180), 0.55)
		cells[key] = b
		b.MouseButton1Click:Connect(function()
			if busy then return end
			bets[key] = (bets[key] or 0) + chip
			flyChip(centreOf(chipButtons[chip]), centreOf(b), 0.32)
			task.delay(0.3, function() stackUpdate(key) end)
		end)
	end
	local cw, rh = 1 / 13, 0.6 / 3
	cell("n0", "0", 0, 0, cw, 0.6, Color3.fromRGB(20, 110, 50))
	for n = 1, 36 do
		local col = math.floor((n - 1) / 3)
		local row = 2 - ((n - 1) % 3)
		cell("n" .. n, tostring(n), cw * (col + 1), row * rh, cw, rh, RED[n] and Color3.fromRGB(150, 22, 30) or Color3.fromRGB(18, 18, 20))
	end
	for k, key in ipairs({ "d1", "d2", "d3" }) do cell(key, ({ "1st 12", "2nd 12", "3rd 12" })[k], cw * (1 + (k - 1) * 4), 0.6, cw * 4, 0.2) end
	for k, key in ipairs({ "low", "even", "red", "black", "odd", "high" }) do
		cell(key, ({ "1-18", "EVEN", "RED", "BLACK", "ODD", "19-36" })[k], cw * (1 + (k - 1) * 2), 0.8, cw * 2, 0.2,
			key == "red" and Color3.fromRGB(150, 22, 30) or (key == "black" and Color3.fromRGB(18, 18, 20) or nil))
	end
	local disc = new("TextLabel", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0, 70, 0, 172), Size = UDim2.fromOffset(0, 0), Text = "", FontFace = F_BOLD, TextSize = 18, TextColor3 = Color3.new(1, 1, 1), BackgroundColor3 = Color3.fromRGB(150, 22, 30) }, v)
	corner(disc, 20); stroke(disc, GOLD, 0.2)
	local clear = button(v, "Clear", UDim2.new(1, -244, 0, 156), UDim2.fromOffset(90, 32))
	local spin = button(v, "SPIN", UDim2.new(1, -144, 0, 156), UDim2.fromOffset(126, 32), true)
	local function clearBets()
		bets = {}
		for k in pairs(stacks) do stackUpdate(k) end
	end
	clear.MouseButton1Click:Connect(function() if not busy then clearBets() end end)
	spin.MouseButton1Click:Connect(function()
		if busy then return end
		if next(bets) == nil then say("Place chips on the board", MUTED) return end
		busy = true
		disc.Size = UDim2.fromOffset(0, 0)
		say("No more bets", MUTED)
		ui("chip_stack", 0.5)
		local res = Action:InvokeServer("roulette", bets)
		if not res or not res.ok then busy = false; say(res and res.err or "Try again", Color3.fromRGB(226, 120, 120)); return end
		task.delay(5.4, function()
			busy = false
			local col = res.number == 0 and "GREEN" or (res.red and "RED" or "BLACK")
			disc.Text = tostring(res.number)
			disc.BackgroundColor3 = res.number == 0 and Color3.fromRGB(20, 110, 50) or (res.red and Color3.fromRGB(150, 22, 30) or Color3.fromRGB(18, 18, 20))
			tween(disc, 0.35, { Size = UDim2.fromOffset(40, 40) }, Enum.EasingStyle.Back)
			-- winning cells flash, losing stacks fade away
			for key, st in pairs(stacks) do
				if st.Visible then
					local won = false
					if key == "n" .. res.number then won = true
					elseif res.number ~= 0 then
						local n = res.number
						won = (key == "red" and RED[n]) or (key == "black" and not RED[n]) or (key == "odd" and n % 2 == 1) or (key == "even" and n % 2 == 0)
							or (key == "low" and n <= 18) or (key == "high" and n >= 19) or (key == "d1" and n <= 12) or (key == "d2" and n >= 13 and n <= 24) or (key == "d3" and n >= 25)
					end
					if won then
						local sc = new("UIScale", {}, st); tween(sc, 0.25, { Scale = 1.4 }, Enum.EasingStyle.Back)
					else
						tween(st, 0.5, { ImageTransparency = 1 })
					end
				end
			end
			if res.win > 0 then say(string.format("%d %s  -  win %s chips", res.number, col, fmt(res.win)), GOLD); glow(); burst(centreOf(disc), 14); ui("win", 0.5)
			else say(string.format("%d %s", res.number, col), MUTED) end
			setChips(res.balance)
			task.delay(1.6, function()
				for _, st in pairs(stacks) do st.ImageTransparency = 0; local sc = st:FindFirstChildOfClass("UIScale"); if sc then sc:Destroy() end end
				clearBets()
			end)
		end)
	end)
end

-- ======================================================================= cards (shared look for the panel and the felt)
local function drawFace(frame, c)
	for _, ch in ipairs(frame:GetChildren()) do if not ch:IsA("UICorner") and not ch:IsA("UIStroke") then ch:Destroy() end end
	if not c or c.r == 0 then
		frame.BackgroundColor3 = BACK
		local inner = new("Frame", { Position = UDim2.fromScale(0.1, 0.07), Size = UDim2.fromScale(0.8, 0.86), BackgroundTransparency = 1 }, frame)
		stroke(inner, GOLD, 0.35); corner(inner, 3)
		local lat = new("Frame", { Position = UDim2.fromScale(0.2, 0.15), Size = UDim2.fromScale(0.6, 0.7), BackgroundColor3 = Color3.fromRGB(150, 36, 46), Rotation = 0 }, frame)
		corner(lat, 3)
		new("UIGradient", { Rotation = 45, Color = ColorSequence.new(Color3.fromRGB(170, 44, 54), Color3.fromRGB(110, 24, 32)) }, lat)
		return
	end
	frame.BackgroundColor3 = CARD
	local red = c.s == 2 or c.s == 3
	local col = red and Color3.fromRGB(190, 30, 40) or Color3.fromRGB(20, 20, 24)
	new("TextLabel", { BackgroundTransparency = 1, Text = RANKS[c.r], FontFace = F_SERIF, TextScaled = true, TextColor3 = col, Position = UDim2.fromScale(0.06, 0.03), Size = UDim2.fromScale(0.42, 0.24), TextXAlignment = Enum.TextXAlignment.Left }, frame)
	new("ImageLabel", { BackgroundTransparency = 1, Image = "rbxassetid://" .. SUIT[c.s], Position = UDim2.fromScale(0.08, 0.27), Size = UDim2.fromScale(0.22, 0.16) }, frame)
	new("ImageLabel", { BackgroundTransparency = 1, Image = "rbxassetid://" .. SUIT[c.s], Position = UDim2.fromScale(0.3, 0.42), Size = UDim2.fromScale(0.44, 0.32), ScaleType = Enum.ScaleType.Fit }, frame)
	local br = new("TextLabel", { BackgroundTransparency = 1, Text = RANKS[c.r], FontFace = F_SERIF, TextScaled = true, TextColor3 = col, Position = UDim2.fromScale(0.52, 0.73), Size = UDim2.fromScale(0.42, 0.24), TextXAlignment = Enum.TextXAlignment.Right }, frame)
	br.Rotation = 180
end

-- ======================================================================= blackjack (panel)
do
	local v = new("Frame", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Visible = false }, body)
	views.blackjack = v
	local felt = new("Frame", { Position = UDim2.fromOffset(18, 0), Size = UDim2.new(1, -36, 0, 146), BackgroundColor3 = FELT, ClipsDescendants = true }, v)
	corner(felt, 8)
	new("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(190, 190, 190)) }, felt)
	local shoe = new("Frame", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -10, 0, 8), Size = UDim2.fromOffset(46, 60), BackgroundColor3 = Color3.fromRGB(60, 40, 30) }, felt)
	corner(shoe, 5); stroke(shoe, Color3.new(0, 0, 0), 0.5)
	local dLabel = label(felt, "Dealer", F_MED, 12, Color3.fromRGB(200, 214, 204), UDim2.fromOffset(12, 6), UDim2.fromOffset(160, 16))
	local pLabel = label(felt, "You", F_MED, 12, Color3.fromRGB(200, 214, 204), UDim2.fromOffset(12, 76), UDim2.fromOffset(160, 16))
	local shown = { dealer = {}, hand = {} }
	local rows = { dealer = 22, hand = 92 }
	local W, H = 38, 52
	local function dealCard(rowKey, i, c, delay)
		task.delay(delay, function()
			local card = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(W, H), BackgroundColor3 = BACK, ZIndex = 3 }, felt)
			corner(card, 4); stroke(card, Color3.new(0, 0, 0), 0.6)
			drawFace(card, nil)
			local from = shoe.AbsolutePosition - felt.AbsolutePosition + Vector2.new(0, 30)
			card.Position = UDim2.fromOffset(from.X, from.Y); card.Rotation = -25
			local to = Vector2.new(190 + (i - 1) * (W + 6), rows[rowKey] + H / 2)
			ui("card_slide", 0.5, 0.95 + math.random() * 0.1)
			tween(card, 0.32, { Position = UDim2.fromOffset(to.X, to.Y), Rotation = (math.random() - 0.5) * 4 }, Enum.EasingStyle.Quart)
			shown[rowKey][i] = { frame = card, c = { r = 0, s = 0 } }
			if c.r > 0 then
				task.delay(0.34, function()
					ui("card_flip", 0.45)
					tween(card, 0.1, { Size = UDim2.fromOffset(0, H) }, Enum.EasingStyle.Quad, Enum.EasingDirection.In).Completed:Wait()
					drawFace(card, c); shown[rowKey][i].c = c
					tween(card, 0.12, { Size = UDim2.fromOffset(W, H) }, Enum.EasingStyle.Quad)
				end)
			end
		end)
	end
	local function flipTo(entry, c, delay)
		task.delay(delay, function()
			ui("card_flip", 0.45)
			tween(entry.frame, 0.1, { Size = UDim2.fromOffset(0, H) }, Enum.EasingStyle.Quad, Enum.EasingDirection.In).Completed:Wait()
			drawFace(entry.frame, c); entry.c = c
			tween(entry.frame, 0.12, { Size = UDim2.fromOffset(W, H) }, Enum.EasingStyle.Quad)
		end)
	end
	local function clearCards()
		for _, k in ipairs({ "dealer", "hand" }) do for _, e in ipairs(shown[k]) do e.frame:Destroy() end shown[k] = {} end
	end
	-- bring the panel in line with a server view, animating only what changed
	local function sync(res)
		local d = 0
		for i, c in ipairs(res.hand) do
			if not shown.hand[i] then dealCard("hand", i, c, d); d += 0.28 end
		end
		for i, c in ipairs(res.dealer) do
			local e = shown.dealer[i]
			if not e then dealCard("dealer", i, c, d); d += 0.28
			elseif e.c.r == 0 and c.r > 0 then flipTo(e, c, d); d += 0.25 end
		end
		return d
	end
	local deal = button(v, "DEAL", UDim2.new(0, 18, 0, 156), UDim2.fromOffset(110, 32), true)
	local hit = button(v, "HIT", UDim2.new(0, 136, 0, 156), UDim2.fromOffset(90, 32))
	local stand = button(v, "STAND", UDim2.new(0, 234, 0, 156), UDim2.fromOffset(90, 32))
	local double = button(v, "DOUBLE", UDim2.new(0, 332, 0, 156), UDim2.fromOffset(100, 32))
	local betStack = new("ImageLabel", { BackgroundTransparency = 1, Image = CHIP_ICON, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(120, 118), Size = UDim2.fromOffset(30, 30), Visible = false, ZIndex = 4 }, felt)
	local betAmt = label(felt, "", F_BOLD, 12, GOLD, UDim2.fromOffset(100, 134), UDim2.fromOffset(60, 14), Enum.TextXAlignment.Center)
	local function show(res, isDeal)
		if not res or not res.ok then say(res and res.err or "Try again", Color3.fromRGB(226, 120, 120)); return end
		if isDeal then clearCards() end
		local d = sync(res)
		betStack.Visible = true; betAmt.Text = fmt(res.bet)
		task.delay(d + 0.2, function()
			pLabel.Text = "You  " .. tostring(res.total)
			dLabel.Text = res.dealerTotal and ("Dealer  " .. res.dealerTotal) or "Dealer"
			local playing = not res.done
			hit.Visible, stand.Visible, double.Visible = playing, playing, playing and #res.hand == 2
			deal.Visible = not playing
			if res.done then
				local good = res.result == "win" or res.result == "blackjack"
				local msg = ({ win = "You win " .. fmt(res.payout) .. " chips", blackjack = "Blackjack  " .. fmt(res.payout) .. " chips", push = "Push", lose = "Dealer wins", bust = "Bust" })[res.result] or ""
				say(msg, good and GOLD or MUTED)
				if good then
					glow(); burst(centreOf(betStack), 14); ui("win", 0.5)
					tween(betStack, 0.4, { Position = UDim2.fromOffset(120, 160) }, Enum.EasingStyle.Quad)
				elseif res.result ~= "push" then
					tween(betStack, 0.4, { Position = UDim2.fromOffset(500, 10), ImageTransparency = 1 }, Enum.EasingStyle.Quad)
				end
				task.delay(0.5, function() betStack.Visible = false; betStack.ImageTransparency = 0; betStack.Position = UDim2.fromOffset(120, 118); betAmt.Text = "" end)
				if res.balance then setChips(res.balance) end
			else
				say("")
			end
		end)
	end
	views.bjReset = function()
		clearCards(); hit.Visible, stand.Visible, double.Visible = false, false, false; deal.Visible = true; pLabel.Text = "You"; dLabel.Text = "Dealer"
		betStack.Visible = false; betAmt.Text = ""
	end
	local function act(name, arg, isDeal)
		if busy then return end
		busy = true
		if isDeal then flyChip(centreOf(chipButtons[chip]), centreOf(betStack), 0.3) end
		local res = Action:InvokeServer(name, arg)
		show(res, isDeal)
		task.delay(0.6, function() busy = false end)
	end
	deal.MouseButton1Click:Connect(function() act("bj_deal", chip, true) end)
	hit.MouseButton1Click:Connect(function() act("bj_hit") end)
	stand.MouseButton1Click:Connect(function() act("bj_stand") end)
	double.MouseButton1Click:Connect(function() act("bj_double") end)
end

-- ======================================================================= open / close
local NAMES = { slots = "Slots", roulette = "Roulette", blackjack = "Blackjack" }
local SUBS = { slots = "Three of a kind pays up to 250x", roulette = "Single zero  -  straight up pays 35 to 1", blackjack = "Dealer stands on 17  -  blackjack pays 3 to 2" }
local function close()
	if not panel.Visible then return end
	current, currentModel = nil, nil
	tween(panel, 0.25, { Position = UDim2.new(0.5, 0, 1, 360) }, Enum.EasingStyle.Quint, Enum.EasingDirection.In).Completed:Connect(function()
		if not current then panel.Visible = false end
	end)
end
local function openGame(kind, model)
	-- blackjack is played from the slim bet bar now (CasinoTablesClient), the big panel stays closed (2026-10-21, user)
	if kind == "blackjack" and _G.TCCasinoBar then _G.TCCasinoBar("blackjack", model) return end
	if kind == "chips" then setChips(player:GetAttribute("Chips")); burst(plaque.AbsolutePosition + plaque.AbsoluteSize / 2, 16) return end
	current, currentModel = kind, model
	for k, vw in pairs(views) do if typeof(vw) == "Instance" then vw.Visible = k == kind end end
	if kind == "blackjack" and views.bjReset then views.bjReset() end
	title.Text = "MONARCH  " .. string.upper(NAMES[kind] or "")
	sub.Text = SUBS[kind] or ""
	say("")
	local st = Action:InvokeServer("state")
	if st and st.balance then setChips(st.balance) end
	if st and st.canClaim then say("Collect your free daily chips at the cashier", GOLD) end
	panel.Visible = true
	panel.Position = UDim2.new(0.5, 0, 1, 360)
	tween(panel, 0.35, { Position = UDim2.new(0.5, 0, 1, -24) })
end
Open.OnClientEvent:Connect(openGame)
leave.MouseButton1Click:Connect(function()
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if hum then hum.Sit = false; hum.Jump = true end
	close()
end)
RunService.Heartbeat:Connect(function()
	if panel.Visible and current then
		local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		if not hum or not hum.SeatPart or (currentModel and not hum.SeatPart:IsDescendantOf(currentModel)) then close() end
	end
end)

-- ======================================================================= world VFX (every player)
local function hookSlot(model)
	local scr = model:FindFirstChild("Screen")
	if not scr then return end
	local sg = new("SurfaceGui", { Name = "SlotScreen", Adornee = scr, Face = Enum.NormalId.Front, SizingMode = Enum.SurfaceGuiSizingMode.FixedSize,
		CanvasSize = Vector2.new(300, 300), LightInfluence = 0, Brightness = 1, MaxDistance = 80, ResetOnSpawn = false }, player.PlayerGui)
	local bg = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(30, 10, 14) }, sg)
	new("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.fromRGB(60, 18, 24), Color3.fromRGB(16, 6, 8)) }, bg)
	label(bg, "MONARCH", F_SERIF, 26, GOLD, UDim2.fromOffset(0, 18), UDim2.new(1, 0, 0, 30), Enum.TextXAlignment.Center)
	local strips = {}
	for i = 1, 3 do
		local win = new("Frame", { Position = UDim2.fromOffset(14 + (i - 1) * 94, 96), Size = UDim2.fromOffset(84, 110), BackgroundColor3 = Color3.fromRGB(236, 230, 216), ClipsDescendants = true }, bg)
		corner(win, 8)
		local strip = new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 110 * 12) }, win)
		local imgs = {}
		for k = 1, 12 do imgs[k] = new("ImageLabel", { BackgroundTransparency = 1, Position = UDim2.new(0.1, 0, 0, (k - 1) * 110 + 15), Size = UDim2.new(0.8, 0, 0, 80), Image = "rbxassetid://" .. ICON[SYMS[math.random(1, #SYMS)]] }, strip) end
		strip.Position = UDim2.fromOffset(0, -110 * 2)
		strips[i] = { strip = strip, imgs = imgs }
	end
	local winBar = new("TextLabel", { BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 222), Size = UDim2.new(1, 0, 0, 40), Text = "", FontFace = F_BOLD, TextSize = 30, TextColor3 = GOLD }, bg)
	local function render(animate)
		local r = model:GetAttribute("Reels")
		if not r then return end
		local syms = {}
		for sym in r:gmatch("[^,]+") do table.insert(syms, sym) end
		winBar.Text = ""
		for i = 1, 3 do
			local s = strips[i]
			for k = 1, 12 do s.imgs[k].Image = "rbxassetid://" .. ICON[SYMS[math.random(1, #SYMS)]] end
			s.imgs[2].Image = "rbxassetid://" .. ICON[syms[i] or "cherry"]
			if animate then
				s.strip.Position = UDim2.fromOffset(0, -110 * 10)
				tween(s.strip, 1.0 + i * 0.38, { Position = UDim2.fromOffset(0, -110) }, Enum.EasingStyle.Back)
			else
				s.strip.Position = UDim2.fromOffset(0, -110)
			end
		end
		if animate and syms[1] == syms[2] and syms[2] == syms[3] then
			task.delay(2.2, function() winBar.Text = "WINNER"; tween(winBar, 1.5, { TextTransparency = 1 }).Completed:Connect(function() winBar.Text = ""; winBar.TextTransparency = 0 end) end)
		end
	end
	model:GetAttributeChangedSignal("SpinAt"):Connect(function()
		render(true)
		if not seatedAt(model) then
			local snd = loopAt(scr, "reel_spin", 0.3)
			for i = 1, 3 do task.delay(1.0 + i * 0.38 - 0.12, function() at(scr, "reel_stop", 0.4); if i == 3 and snd then snd:Destroy() end end) end
		end
	end)
	render(false)
end

local function hookRoulette(model)
	local rotor = model:FindFirstChild("Rotor")
	local centre = rotor and rotor:GetAttribute("Centre")
	if not centre then return end
	local base = {}
	for _, p in ipairs(rotor:GetDescendants()) do if p:IsA("BasePart") then base[p] = centre:ToObjectSpace(p.CFrame) end end
	local ball = new("Part", { Name = "RouletteBall", Shape = Enum.PartType.Ball, Size = Vector3.new(0.14, 0.14, 0.14), Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false,
		Material = Enum.Material.SmoothPlastic, Color = Color3.fromRGB(240, 238, 232), CastShadow = true }, workspace)
	local angle = 0
	local pocketIndex = 1
	local function rotorCF(a) return centre * CFrame.Angles(0, a, 0) end
	local function pocketPos(a, idx)
		local pa = 2 * math.pi * (idx - 1) / 37
		return rotorCF(a) * Vector3.new(-math.cos(pa) * 1.04, 0.2, math.sin(pa) * 1.04)
	end
	local function setAngle(a) local rot = rotorCF(a); for p, rel in pairs(base) do p.CFrame = rot * rel end end
	local mode = "idle"      -- idle: wheel turns slowly, ball rests in its pocket
	local spinT0, spinStart, ballA0 = 0, 0, 0
	local DUR, SPINS = 5.2, math.pi * 2 * 6
	RunService.Heartbeat:Connect(function(dt)
		if mode == "idle" then
			angle += dt * 0.25
			setAngle(angle)
			ball.Position = pocketPos(angle, pocketIndex)
			return
		end
		local t = os.clock() - spinT0
		local u = math.min(1, t / DUR)
		angle = spinStart + SPINS * (1 - (1 - u) ^ 3)
		setAngle(angle)
		-- ball: runs the outer track against the wheel, slows, spirals in, bounces, settles
		local runT = 3.4
		local free
		do
			local k = math.min(t, runT) / runT
			local ba = ballA0 - math.pi * 2 * 7 * (1 - (1 - k) ^ 2) - (t > runT and (t - runT) * 2.2 or 0)
			local r = t < runT and 1.42 or 1.42 - math.min(1, (t - runT) / 0.9) * 0.3
			local h = t < runT and 0.34 or 0.34 - math.min(1, (t - runT) / 0.9) * 0.1
			free = centre * Vector3.new(math.cos(ba) * r, h, math.sin(ba) * r)
		end
		local target = pocketPos(angle, pocketIndex)
		local s = math.clamp((t - runT - 0.5) / 1.0, 0, 1)
		s = s * s * (3 - 2 * s)
		local hop = (t > runT + 0.4 and t < runT + 1.6) and math.abs(math.sin((t - runT) * 11)) * 0.12 * (1 - s) or 0
		ball.Position = free:Lerp(target, s) + Vector3.new(0, hop, 0)
		if u >= 1 then mode = "idle" end
	end)
	model:GetAttributeChangedSignal("SpinAt"):Connect(function()
		local n = model:GetAttribute("Result")
		for i, num in ipairs(WHEEL) do if num == n then pocketIndex = i end end
		spinT0, spinStart = os.clock(), angle
		local rel = centre:PointToObjectSpace(ball.Position)
		ballA0 = math.atan2(rel.Z, rel.X)
		mode = "spin"
		local roll = loopAt(ball, "ball_roll", 0.35)
		task.delay(3.4, function() if roll then roll:Destroy() end; at(ball, "ball_drop", 0.5) end)
	end)
	local n0 = model:GetAttribute("Result")
	if n0 then for i, num in ipairs(WHEEL) do if num == n0 then pocketIndex = i end end end
end

-- blackjack: real cards on the felt for every player's hand
local function hookBlackjack(model)
	local frame = model:GetAttribute("Frame")
	if not frame then return end
	local FELT_Y = 2.95 + 0.015
	local shoePos = (frame * CFrame.new(-1.95, 3.5, 0.45)).Position
	local centre = (frame * CFrame.new(0, FELT_Y, 0.6)).Position
	local dealerBase = frame * CFrame.new(0.9, FELT_Y, 1.3)
	local hands = {}   -- [userId] = { cards = { {part, c} }, dealer = { {part, c} }, n }
	local folder = new("Folder", { Name = "Cards" }, workspace)
	local function makeCard()
		local p = new("Part", { Name = "Card", Size = Vector3.new(0.84, 0.02, 1.18),   -- bigger + brighter so they read from the stool (2026-10-21)
		 Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, Material = Enum.Material.SmoothPlastic, Color = CARD, CastShadow = true }, folder)
		local face = new("SurfaceGui", { Face = Enum.NormalId.Top, SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud, PixelsPerStud = 160, LightInfluence = 0.15, Brightness = 1.25 }, p)
		local ff = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = CARD }, face); corner(ff, 8)
		local back = new("SurfaceGui", { Face = Enum.NormalId.Bottom, SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud, PixelsPerStud = 160, LightInfluence = 0.55, Brightness = 1 }, p)
		local bf = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = BACK }, back); corner(bf, 8)
		drawFace(bf, nil)
		return p, ff
	end
	-- slide a card from the shoe to its spot, face down, then turn it over if it's an up card
	local function deal(entry, toCF, faceUp, delay, audible)
		task.delay(delay, function()
			local p = entry.part
			if audible then at(p, "card_slide", 0.4) end
			local startCF = CFrame.new(shoePos) * (toCF - toCF.Position) * CFrame.Angles(0, 0, math.pi)
			local endDown = toCF * CFrame.Angles(0, 0, math.pi)
			local t0 = os.clock()
			local conn
			conn = RunService.Heartbeat:Connect(function()
				local t = math.min(1, (os.clock() - t0) / 0.38)
				local e = 1 - (1 - t) ^ 3
				p.CFrame = startCF:Lerp(endDown, e) + Vector3.new(0, math.sin(t * math.pi) * 0.35, 0)
				if t >= 1 then
					conn:Disconnect()
					if faceUp then
						local f0 = os.clock()
						local c2
						c2 = RunService.Heartbeat:Connect(function()
							local f = math.min(1, (os.clock() - f0) / 0.22)
							p.CFrame = toCF * CFrame.new(0, math.sin(f * math.pi) * 0.25, 0) * CFrame.Angles(0, 0, math.pi * (1 - f))
							if f >= 1 then c2:Disconnect() end
						end)
					end
				end
			end)
		end)
	end
	local function flip(entry, toCF)
		local p = entry.part
		local f0 = os.clock()
		local c2
		c2 = RunService.Heartbeat:Connect(function()
			local f = math.min(1, (os.clock() - f0) / 0.25)
			p.CFrame = toCF * CFrame.new(0, math.sin(f * math.pi) * 0.25, 0) * CFrame.Angles(0, 0, math.pi * (1 - f))
			if f >= 1 then c2:Disconnect() end
		end)
	end
	local function clearHand(uid)
		local h = hands[uid]
		if not h then return end
		for _, list in ipairs({ h.cards, h.dealer }) do for _, e in ipairs(list) do e.part:Destroy() end end
		hands[uid] = nil
	end
	local function update(attr)
		local uid = attr:match("^BJ_(%-?%d+)$")
		if not uid then return end
		local raw = model:GetAttribute(attr)
		if not raw then clearHand(uid) return end
		local ok, st = pcall(HttpService.JSONDecode, HttpService, raw)
		if not ok then return end
		local h = hands[uid]
		if h and (st.n < h.n or #st.hand < #h.cards) then clearHand(uid); h = nil end
		if not h then h = { cards = {}, dealer = {}, n = 0 }; hands[uid] = h end
		h.n = st.n
		local seat = Vector3.new(st.seat[1], centre.Y, st.seat[2])
		local toPlayer = (seat - centre).Unit
		local side = toPlayer:Cross(Vector3.yAxis)
		local spot = centre:Lerp(seat, 0.5)
		local d = 0
		for i, c in ipairs(st.hand) do
			if not h.cards[i] then
				local part = makeCard()
				local pos = spot + side * ((i - 1) * 0.52 - 0.3) + toPlayer * ((i - 1) * -0.05)
				local cf = CFrame.lookAt(pos, pos + toPlayer) * CFrame.Angles(0, math.rad((math.random() - 0.5) * 8), 0)
				local entry = { part = part, c = c, cf = cf }
				drawFace(part.SurfaceGui.Frame, c)
				h.cards[i] = entry
				deal(entry, cf, true, d, uid ~= tostring(player.UserId)); d += 0.3
			end
		end
		for i, c in ipairs(st.dealer) do
			local e = h.dealer[i]
			local cf = dealerBase * CFrame.new(-(i - 1) * 0.92, 0, 0) * CFrame.Angles(0, math.pi, 0)
			if not e then
				local part = makeCard()
				e = { part = part, c = c, cf = cf }
				h.dealer[i] = e
				if c.r > 0 then drawFace(part.SurfaceGui.Frame, c) end
				deal(e, cf, c.r > 0, d, uid ~= tostring(player.UserId)); d += 0.3
			elseif e.c.r == 0 and c.r > 0 then
				drawFace(e.part.SurfaceGui.Frame, c); e.c = c
				task.delay(d, function() flip(e, e.cf) end); d += 0.3
			end
		end
	end
	model.AttributeChanged:Connect(update)
	for name in pairs(model:GetAttributes()) do update(name) end
end

task.spawn(function()
	local world = workspace:WaitForChild("World")
	local casino = world:WaitForChild("Monarch", 60)
	if not casino then return end
	for _, m in ipairs(casino:WaitForChild("Games"):GetChildren()) do
		local kind = m:GetAttribute("Game")
		if kind == "slots" then hookSlot(m) elseif kind == "roulette" then hookRoulette(m) elseif kind == "blackjack" then hookBlackjack(m) end
	end
end)
