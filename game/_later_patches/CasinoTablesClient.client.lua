-- CasinoTablesClient (StarterPlayerScripts, 2026-10-21, user: more games, played physically, minimal UI, clearer):
-- the newer MONARCH games (server: ServerScriptService.CasinoTables).
-- UI: one slim bet bar at the bottom centre while you play: your chips, the chip size (Q / E), the bet spots (click or
-- 1 / 2 / 3 to put a chip on, right-click / X clears) and one action (Space). Everything else happens on the table:
-- baccarat cards slide out of the shoe onto the felt, Sic Bo dice tumble under the glass dome, the Red or Black card
-- flips on the bar, Crash runs on the big wall screen for the whole room.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local CAS = game:GetService("ContextActionService")
local HS = game:GetService("HttpService")
local RS = game:GetService("ReplicatedStorage")
local player = Players.LocalPlayer
local pg = player:WaitForChild("PlayerGui")
local GameEvents = RS:WaitForChild("GameEvents")
local Remote = GameEvents:WaitForChild("CasinoTable", 60)
local BJAction = GameEvents:WaitForChild("CasinoAction", 60)   -- blackjack stays on CasinoService
local OpenEv = GameEvents:WaitForChild("CasinoTableOpen", 60)
local SoundBank = require(RS:WaitForChild("SoundBank"))

local BS = "rbxasset://fonts/families/BuilderSans.json"
local F_B, F_S, F_M = Font.new(BS, Enum.FontWeight.Bold), Font.new(BS, Enum.FontWeight.SemiBold), Font.new(BS, Enum.FontWeight.Medium)
local INK, DIM, GOLD = Color3.fromRGB(240, 240, 236), Color3.fromRGB(150, 154, 158), Color3.fromRGB(232, 206, 140)
local RED, GREEN = Color3.fromRGB(226, 96, 88), Color3.fromRGB(120, 210, 150)
local CHIPS = { 10, 50, 100, 500, 1000, 5000 }

local function new(class, props, parent)
	local o = Instance.new(class); for k, v in pairs(props) do o[k] = v end; o.Parent = parent; return o
end
local function fmt(n)
	n = math.floor(n or 0)
	local s = tostring(math.abs(n)):reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", "")
	return (n < 0 and "-" or "") .. s
end
local function sfx(name, part, vol) pcall(function() if part then SoundBank.play("casino", name, part, vol or 0.5) else SoundBank.play("casino", name, game:GetService("SoundService"), vol or 0.45) end end) end
local function monarch() return workspace:FindFirstChild("World") and workspace.World:FindFirstChild("Monarch") end
local function model(name) local m = monarch(); return m and m:FindFirstChild(name, true) end

---------------------------------------------------------------- the bet bar
local gui = new("ScreenGui", { Name = "CasinoBetBar", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 30, Enabled = false }, pg)
local bar = new("Frame", { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -76), Size = UDim2.fromOffset(560, 62),
	BackgroundColor3 = Color3.fromRGB(12, 13, 16), BackgroundTransparency = 0.25, BorderSizePixel = 0 }, gui)
new("UICorner", { CornerRadius = UDim.new(0, 8) }, bar)
new("UIStroke", { Color = Color3.new(1, 1, 1), Transparency = 0.9 }, bar)
local scale = new("UIScale", {}, bar)
local title = new("TextLabel", { BackgroundTransparency = 1, Position = UDim2.fromOffset(14, 7), Size = UDim2.fromOffset(120, 14), FontFace = F_S, TextSize = 11,
	TextColor3 = DIM, TextXAlignment = Enum.TextXAlignment.Left, Text = "" }, bar)
local balance = new("TextLabel", { BackgroundTransparency = 1, Position = UDim2.fromOffset(14, 22), Size = UDim2.fromOffset(120, 22), FontFace = F_B, TextSize = 19,
	TextColor3 = INK, TextXAlignment = Enum.TextXAlignment.Left, Text = "0" }, bar)
local chipL = new("TextLabel", { BackgroundTransparency = 1, Position = UDim2.fromOffset(14, 43), Size = UDim2.fromOffset(120, 14), FontFace = F_M, TextSize = 11,
	TextColor3 = GOLD, TextXAlignment = Enum.TextXAlignment.Left, Text = "" }, bar)
local spotsF = new("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(140, 10), Size = UDim2.fromOffset(300, 42) }, bar)
new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 8), VerticalAlignment = Enum.VerticalAlignment.Center }, spotsF)
local action = new("TextButton", { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12, 0.5, 0), Size = UDim2.fromOffset(100, 40), AutoButtonColor = false,
	BackgroundColor3 = Color3.fromRGB(150, 36, 32), FontFace = F_B, TextSize = 15, TextColor3 = INK, Text = "DEAL" }, bar)
new("UICorner", { CornerRadius = UDim.new(0, 6) }, action)
local key = new("TextLabel", { AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -4, 1, -2), Size = UDim2.fromOffset(40, 10), BackgroundTransparency = 1,
	FontFace = F_M, TextSize = 9, TextColor3 = Color3.fromRGB(236, 200, 196), Text = "SPACE", TextXAlignment = Enum.TextXAlignment.Right }, action)
local result = new("TextLabel", { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 0, -8), Size = UDim2.fromOffset(560, 24), BackgroundTransparency = 1,
	FontFace = F_B, TextSize = 20, TextColor3 = INK, TextStrokeTransparency = 0.6, Text = "" }, bar)
local close = new("TextButton", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -2, 0, -22), Size = UDim2.fromOffset(20, 20), BackgroundTransparency = 1,
	FontFace = F_S, TextSize = 16, TextColor3 = DIM, Text = "x" }, bar)

local state = { kind = nil, model = nil, chip = 3, spots = {}, bets = {}, busy = false, rb = nil, crashIn = nil }
local function say(text, color)
	result.Text = text or ""; result.TextColor3 = color or INK
	result.TextTransparency = 0
	local t = os.clock(); state.sayAt = t
	task.delay(4, function() if state.sayAt == t then TweenService:Create(result, TweenInfo.new(0.6), { TextTransparency = 1 }):Play() end end)
end
local function chipValue() return CHIPS[state.chip] end
local function refresh()
	balance.Text = fmt(player:GetAttribute("Chips") or 0) .. "  chips"
	chipL.Text = "chip " .. fmt(chipValue()) .. "   Q / E"
	for i, s in ipairs(state.spots) do
		local v = state.bets[s.key] or 0
		s.amount.Text = v > 0 and fmt(v) or "-"
		s.btn.BackgroundTransparency = v > 0 and 0.05 or 0.55
	end
end
player:GetAttributeChangedSignal("Chips"):Connect(refresh)
local function spots(list)
	for _, c in ipairs(spotsF:GetChildren()) do if c:IsA("GuiObject") then c:Destroy() end end
	state.spots, state.bets = {}, {}
	for i, s in ipairs(list) do
		local b = new("TextButton", { Size = UDim2.fromOffset(92, 40), AutoButtonColor = false, Text = "", LayoutOrder = i,
			BackgroundColor3 = Color3.fromRGB(26, 70, 50), BackgroundTransparency = 0.55 }, spotsF)
		new("UICorner", { CornerRadius = UDim.new(0, 6) }, b)
		new("UIStroke", { Color = GOLD, Transparency = 0.6 }, b)
		new("TextLabel", { BackgroundTransparency = 1, Position = UDim2.fromOffset(8, 3), Size = UDim2.new(1, -16, 0, 16), FontFace = F_B, TextSize = 13,
			TextColor3 = INK, TextXAlignment = Enum.TextXAlignment.Left, Text = s.label }, b)
		new("TextLabel", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -6, 0, 4), Size = UDim2.fromOffset(14, 14), FontFace = F_M,
			TextSize = 10, TextColor3 = DIM, Text = tostring(i) }, b)
		local amt = new("TextLabel", { BackgroundTransparency = 1, Position = UDim2.fromOffset(8, 20), Size = UDim2.new(1, -16, 0, 16), FontFace = F_M, TextSize = 13,
			TextColor3 = GOLD, TextXAlignment = Enum.TextXAlignment.Left, Text = "-" }, b)
		local entry = { key = s.key, btn = b, amount = amt, onPress = s.onPress }
		b.MouseButton1Click:Connect(function() if entry.onPress then entry.onPress() else state.bets[s.key] = (state.bets[s.key] or 0) + chipValue(); sfx("chip"); refresh() end end)
		b.MouseButton2Click:Connect(function() state.bets[s.key] = nil; refresh() end)
		table.insert(state.spots, entry)
	end
	refresh()
end

---------------------------------------------------------------- world visuals
local SUIT = { S = "\u{2660}", H = "\u{2665}", D = "\u{2666}", C = "\u{2663}" }
local RANK = { "A", "2", "3", "4", "5", "6", "7", "8", "9", "10", "J", "Q", "K" }
local function cardPart(c, parent)
	local p = new("Part", { Name = "Card", Anchored = true, CanCollide = false, CanQuery = false, CastShadow = false, Size = Vector3.new(0.62, 0.02, 0.88),
		Color = Color3.fromRGB(244, 242, 236), Material = Enum.Material.SmoothPlastic }, parent)
	local g = new("SurfaceGui", { Face = Enum.NormalId.Top, PixelsPerStud = 200, SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud, LightInfluence = 1 }, p)
	local red = c.s == "H" or c.s == "D"
	local col = red and Color3.fromRGB(180, 30, 36) or Color3.fromRGB(20, 20, 24)
	new("TextLabel", { BackgroundTransparency = 1, Position = UDim2.fromScale(0.08, 0.05), Size = UDim2.fromScale(0.5, 0.26), TextScaled = true, FontFace = F_B,
		TextColor3 = col, TextXAlignment = Enum.TextXAlignment.Left, Text = RANK[c.r] }, g)
	new("TextLabel", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.58), Size = UDim2.fromScale(0.6, 0.4),
		TextScaled = true, FontFace = F_B, TextColor3 = col, Text = SUIT[c.s] }, g)
	return p
end
local visuals = Instance.new("Folder"); visuals.Name = "CasinoTableFx"; visuals.Parent = workspace
local function slide(p, from, to, delay)
	p.CFrame = from
	task.delay(delay, function()
		if p.Parent then TweenService:Create(p, TweenInfo.new(0.35, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), { CFrame = to }):Play(); sfx("card_slide", p, 0.45) end
	end)
end

-- baccarat: Player row in front of the players, Banker row behind it
local baccFx
local function showDeal(m)
	local raw = m:GetAttribute("Deal"); if not raw then return end
	local d = HS:JSONDecode(raw)
	if baccFx then baccFx:Destroy() end
	baccFx = Instance.new("Folder"); baccFx.Parent = visuals
	local felt = m:FindFirstChild("RouFelt")   -- X along the table, -Z toward the stools
	local top = felt.CFrame * CFrame.new(0, felt.Size.Y / 2 + 0.012, 0)
	local shoe = top * CFrame.new(felt.Size.X * 0.42, 0.25, -felt.Size.Z * 0.3)
	local k = 0
	for row, hand in ipairs({ d.p, d.b }) do
		for i, c in ipairs(hand) do
			local p = cardPart(c, baccFx)
			local rz = row == 1 and felt.Size.Z * 0.14 or -felt.Size.Z * 0.14   -- Player cards on the PLAYER box (nearest the stools)
			local target = top * CFrame.new((i - 2) * 0.72, 0.01 + i * 0.002, rz) * CFrame.Angles(0, (i == 3) and math.rad(90) or 0, 0)
			slide(p, shoe, target, k * 0.32)
			k += 1
		end
	end
	task.delay(12, function() if baccFx and baccFx.Parent and m:GetAttribute("Deal") == raw then baccFx:Destroy() end end)
end
-- sic bo: the dice tumble under the dome, then settle with the rolled faces up
local FACE = { [1] = CFrame.new(), [6] = CFrame.Angles(math.pi, 0, 0), [2] = CFrame.Angles(math.rad(90), 0, 0), [5] = CFrame.Angles(math.rad(-90), 0, 0),
	[3] = CFrame.Angles(0, 0, math.rad(90)), [4] = CFrame.Angles(0, 0, math.rad(-90)) }
local function pips(die)
	if die:GetAttribute("Pips") then return end
	die:SetAttribute("Pips", true)
	local faces = { [Enum.NormalId.Top] = 1, [Enum.NormalId.Bottom] = 6, [Enum.NormalId.Front] = 2, [Enum.NormalId.Back] = 5, [Enum.NormalId.Right] = 3, [Enum.NormalId.Left] = 4 }
	local LAYOUT = { [1] = { { 0.5, 0.5 } }, [2] = { { 0.27, 0.27 }, { 0.73, 0.73 } }, [3] = { { 0.25, 0.25 }, { 0.5, 0.5 }, { 0.75, 0.75 } },
		[4] = { { 0.28, 0.28 }, { 0.72, 0.28 }, { 0.28, 0.72 }, { 0.72, 0.72 } }, [5] = { { 0.26, 0.26 }, { 0.74, 0.26 }, { 0.5, 0.5 }, { 0.26, 0.74 }, { 0.74, 0.74 } },
		[6] = { { 0.28, 0.22 }, { 0.72, 0.22 }, { 0.28, 0.5 }, { 0.72, 0.5 }, { 0.28, 0.78 }, { 0.72, 0.78 } } }
	for face, v in pairs(faces) do
		local g = new("SurfaceGui", { Face = face, PixelsPerStud = 300, SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud, LightInfluence = 1 }, die)
		for _, pt in ipairs(LAYOUT[v]) do
			local dot = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(pt[1], pt[2]), Size = UDim2.fromScale(0.17, 0.17),
				BackgroundColor3 = (v == 1) and Color3.fromRGB(170, 30, 34) or Color3.fromRGB(24, 22, 22), BorderSizePixel = 0 }, g)
			new("UICorner", { CornerRadius = UDim.new(1, 0) }, dot)
		end
	end
end
local function showRoll(m)
	local raw = m:GetAttribute("Roll"); if not raw then return end
	local d = HS:JSONDecode(raw)
	local dome = m:FindFirstChild("Dome"); if not dome then return end
	sfx("ball_roll", dome, 0.5)
	for i = 1, 3 do
		local die = m:FindFirstChild("Die" .. i)
		if die then
			pips(die)
			local home = dome.CFrame * CFrame.new((i - 2) * 0.42, -0.08, (i == 2) and 0.2 or -0.1)
			local t0 = os.clock()
			local conn
			conn = RunService.RenderStepped:Connect(function()
				local t = os.clock() - t0
				if t > 1.1 then
					conn:Disconnect()
					local final = CFrame.new(home.Position) * CFrame.Angles(0, math.random() * math.pi * 2, 0) * FACE[d.d[i]]
					TweenService:Create(die, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { CFrame = final }):Play()
					return
				end
				local h = math.abs(math.sin(t * 9 + i)) * 0.35 * (1 - t / 1.1)
				die.CFrame = CFrame.new(home.Position + Vector3.new(math.sin(t * 7 + i * 2) * 0.18, h, math.cos(t * 6 + i) * 0.18)) * CFrame.Angles(t * 13 + i, t * 11, t * 9 + i * 2)
			end)
		end
	end
	task.delay(1.3, function() sfx("chip_stack", dome, 0.35) end)
end
-- red or black: the card flips on the bar
local rbCard
local function showCard(m)
	local raw = m:GetAttribute("Card"); if not raw then return end
	local d = HS:JSONDecode(raw)
	local spot = m:FindFirstChild("CardSpot"); if not spot then return end
	if rbCard then rbCard:Destroy() end
	rbCard = cardPart(d.c, visuals)
	local face = spot.CFrame * CFrame.new(-0.3, 0.02, -0.1)
	local shoe = m:FindFirstChild("Shoe")
	rbCard.CFrame = (shoe and shoe.CFrame or face) * CFrame.Angles(0, 0, math.pi)
	TweenService:Create(rbCard, TweenInfo.new(0.45, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), { CFrame = face }):Play()
	sfx("card_flip", spot, 0.5)
end
-- crash: the wall screen (drawn by every client from the round's attributes)
local screenGui, mult, phaseL, curve, hist
local function buildScreen(m)
	local scr = m:FindFirstChild("Screen"); if not scr or screenGui then return end
	screenGui = new("SurfaceGui", { Face = Enum.NormalId.Front, PixelsPerStud = 60, SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud, LightInfluence = 0, Brightness = 1.4 }, scr)
	new("TextLabel", { BackgroundTransparency = 1, Position = UDim2.fromScale(0.04, 0.05), Size = UDim2.fromScale(0.4, 0.09), TextScaled = true, FontFace = F_B,
		TextColor3 = DIM, TextXAlignment = Enum.TextXAlignment.Left, Text = "CRASH" }, screenGui)
	mult = new("TextLabel", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.36), Size = UDim2.fromScale(0.6, 0.26),
		TextScaled = true, FontFace = F_B, TextColor3 = INK, Text = "1.00x" }, screenGui)
	phaseL = new("TextLabel", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.55), Size = UDim2.fromScale(0.6, 0.08),
		TextScaled = true, FontFace = F_S, TextColor3 = DIM, Text = "" }, screenGui)
	curve = new("Frame", { BackgroundTransparency = 1, Position = UDim2.fromScale(0.06, 0.18), Size = UDim2.fromScale(0.88, 0.62) }, screenGui)
	hist = new("TextLabel", { BackgroundTransparency = 1, Position = UDim2.fromScale(0.04, 0.86), Size = UDim2.fromScale(0.92, 0.08), TextScaled = true, FontFace = F_M,
		TextColor3 = DIM, TextXAlignment = Enum.TextXAlignment.Left, RichText = true, Text = "" }, screenGui)
	for i = 1, 40 do new("Frame", { Name = "Seg" .. i, BorderSizePixel = 0, AnchorPoint = Vector2.new(0, 0.5), BackgroundColor3 = GREEN, Visible = false }, curve) end
end
local K = 0.12
local function crashMult(m)
	local t = workspace:GetServerTimeNow() - (m:GetAttribute("Start") or 0)
	return math.floor(math.exp(K * math.max(t, 0)) * 100) / 100, t
end
local function drawScreen(m)
	if not screenGui then buildScreen(m) end
	if not screenGui then return end
	local phase = m:GetAttribute("Phase")
	local raw = m:GetAttribute("History")
	if raw then
		local parts = {}
		for _, v in ipairs(HS:JSONDecode(raw)) do
			table.insert(parts, string.format('<font color="%s">%.2fx</font>', v >= 2 and "#78d296" or "#e26058", v))
		end
		hist.Text = table.concat(parts, "     ")
	end
	local mu, t = crashMult(m)
	if phase == "bet" then
		local left = math.max(0, (m:GetAttribute("BetUntil") or 0) - workspace:GetServerTimeNow())
		mult.Text = string.format("%.0fs", math.ceil(left)); mult.TextColor3 = DIM
		phaseL.Text = string.format("Next round  \u{00B7}  %d in", m:GetAttribute("Players") or 0)
		t = 0
	elseif phase == "run" then
		mult.Text = string.format("%.2fx", mu); mult.TextColor3 = INK; phaseL.Text = ""
	else
		mult.Text = string.format("%.2fx", m:GetAttribute("CrashAt") or 1); mult.TextColor3 = RED; phaseL.Text = "CRASHED"
		t = math.log(math.max(m:GetAttribute("CrashAt") or 1, 1)) / K
	end
	-- the curve: up to t seconds, scaled so it always fills the plot
	local span = math.max(t, 6)
	local top = math.exp(K * span)
	local prev
	for i = 1, 40 do
		local seg = curve["Seg" .. i]
		local tt = t * i / 40
		local x, y = tt / span, 1 - (math.exp(K * tt) - 1) / math.max(top - 1, 0.01)
		if prev and t > 0 then
			local dx, dy = (x - prev[1]) * curve.AbsoluteSize.X, (y - prev[2]) * curve.AbsoluteSize.Y
			seg.Visible = true
			seg.Position = UDim2.fromScale(prev[1], prev[2])
			seg.Size = UDim2.fromOffset(math.sqrt(dx * dx + dy * dy) + 1, 5)
			seg.Rotation = math.deg(math.atan2(dy, dx))
			seg.BackgroundColor3 = phase == "crashed" and RED or GREEN
		else
			seg.Visible = false
		end
		prev = { x, y }
	end
end

---------------------------------------------------------------- the games
local function call(a)
	if state.busy then return nil end
	state.busy = true
	local ok, r = pcall(function() return Remote:InvokeServer(a) end)
	state.busy = false
	if not ok or type(r) ~= "table" then return nil end
	if not r.ok and r.msg then say(r.msg, DIM) end
	refresh()
	return r.ok and r or nil
end
local GAMES = {}
GAMES.baccarat = {
	title = "BACCARAT", action = "DEAL",
	spots = { { key = "player", label = "Player" }, { key = "banker", label = "Banker" }, { key = "tie", label = "Tie 8:1" } },
	go = function()
		local b = state.bets
		local r = call({ action = "baccarat", player = b.player, banker = b.banker, tie = b.tie })
		if not r then return end
		task.delay(1.6, function()
			local word = r.outcome == "tie" and "Tie" or (r.outcome == "player" and "Player" or "Banker") .. " wins"
			say(string.format("%s  %d - %d   %s", word, r.pt, r.bt, r.won >= 0 and ("+" .. fmt(r.won)) or fmt(r.won)), r.won > 0 and GREEN or (r.won < 0 and RED or INK))
		end)
	end,
}
GAMES.sicbo = {
	title = "SIC BO", action = "ROLL",
	spots = { { key = "small", label = "Small" }, { key = "big", label = "Big" }, { key = "triple", label = "Triple 30:1" } },
	go = function()
		local b = state.bets
		local r = call({ action = "sicbo", small = b.small, big = b.big, triple = b.triple })
		if not r then return end
		task.delay(1.5, function()
			say(string.format("%d  %d  %d   =  %d%s   %s", r.dice[1], r.dice[2], r.dice[3], r.sum, r.triple and "  triple" or "", r.won >= 0 and ("+" .. fmt(r.won)) or fmt(r.won)),
				r.won > 0 and GREEN or RED)
		end)
	end,
}
local function rbSpots()
	if state.rb then
		spots({ { key = "red", label = "Red", onPress = function() GAMES.redblack.guess("red") end },
			{ key = "black", label = "Black", onPress = function() GAMES.redblack.guess("black") end } })
		action.Text = "CASH " .. fmt(state.rb.stake)
	else
		spots({})
		action.Text = "BET " .. fmt(chipValue())
	end
end
GAMES.redblack = {
	title = "RED OR BLACK", action = "BET",
	spots = {},
	go = function()
		if state.rb then
			local r = call({ action = "rb_cash" })
			if r then say("Cashed out  +" .. fmt(r.cashed), GREEN); state.rb = nil; rbSpots() end
		else
			local r = call({ action = "rb_start", bet = chipValue() })
			if r then state.rb = { stake = r.stake, step = 0 }; say("Red or black?  1 / 2", INK); rbSpots() end
		end
	end,
	guess = function(colour)
		if not state.rb then return end
		local r = call({ action = "rb_guess", colour = colour })
		if not r then return end
		task.delay(0.45, function()
			local name = (r.card.s == "H" or r.card.s == "D") and "Red" or "Black"
			if r.right and not r.done then
				state.rb = { stake = r.stake, step = r.step }
				say(string.format("%s  \u{00B7}  x%d  %s", name, 2 ^ r.step, fmt(r.stake)), GREEN)
			elseif r.right then
				state.rb = nil; say(name .. "  \u{00B7}  ten in a row  +" .. fmt(r.won), GREEN)
			else
				state.rb = nil; say(name .. "  \u{00B7}  lost", RED)
			end
			rbSpots()
		end)
	end,
}
GAMES.crash = {
	title = "CRASH", action = "JOIN",
	spots = {},
	go = function()
		local m = model("Crash_1"); if not m then return end
		local phase = m:GetAttribute("Phase")
		if phase == "bet" and not state.crashIn then
			local r = call({ action = "crash_bet", bet = chipValue() })
			if r then state.crashIn = { stake = r.stake, start = m:GetAttribute("BetUntil") }; say("In for " .. fmt(r.stake), INK) end
		elseif phase == "run" and state.crashIn and not state.crashIn.out then
			local r = call({ action = "crash_cash" })
			if r then state.crashIn.out = r.mult; say(string.format("Out at %.2fx  +%s", r.mult, fmt(r.won)), GREEN) end
		end
	end,
}

-- blackjack (CasinoService rules: 100..50,000, S17, 3:2) from the bar; the cards are the 3D ones on the felt
local function bjCall(...)
	if state.busy then return nil end
	state.busy = true
	local args = { ... }
	local ok, r = pcall(function() return BJAction:InvokeServer(table.unpack(args)) end)
	state.busy = false
	refresh()
	if not ok or type(r) ~= "table" then return nil end
	if not r.ok then say((tostring(r.err or "")):gsub("%$", ""), DIM) return nil end
	return r
end
local function bjShow(r)
	if r.done or r.result then
		state.bjLive = false
		local won = (r.payout or 0) - (r.bet or 0)
		local word = ({ win = "You win", blackjack = "Blackjack", push = "Push", lose = "Dealer wins", bust = "Bust" })[r.result] or ""
		task.delay(0.9, function()
			say(string.format("%s   %d  vs  %s   %s", word, r.total or 0, tostring(r.dealerTotal or "?"), won > 0 and ("+" .. fmt(won)) or (won < 0 and fmt(won) or "")),
				won > 0 and GREEN or (won < 0 and RED or INK))
		end)
	else
		state.bjLive = true
		say(string.format("You %d   \u{00B7}   1 Hit   2 Stand   3 Double", r.total or 0), INK)
	end
	GAMES.blackjack.sync()
end
GAMES.blackjack = {
	title = "BLACKJACK", action = "DEAL",
	spots = {},
	sync = function()
		if state.bjLive then
			spots({ { key = "hit", label = "Hit", onPress = function() local r = bjCall("bj_hit"); if r then bjShow(r) end end },
				{ key = "stand", label = "Stand", onPress = function() local r = bjCall("bj_stand"); if r then bjShow(r) end end },
				{ key = "double", label = "Double", onPress = function() local r = bjCall("bj_double"); if r then bjShow(r) end end } })
			action.Text = "STAND"
		else
			spots({})
			action.Text = "DEAL " .. fmt(math.max(chipValue(), 100))
		end
	end,
	go = function()
		if state.bjLive then
			local r = bjCall("bj_stand"); if r then bjShow(r) end
		else
			local r = bjCall("bj_deal", math.max(chipValue(), 100)); if r then bjShow(r) end
		end
	end,
}

local function open(kind, m)
	local g = GAMES[kind]; if not g then return end
	state.kind, state.model = kind, m
	title.Text = g.title
	action.Text = g.action
	spots(g.spots)
	if kind == "redblack" then rbSpots() end
	if kind == "blackjack" then state.bjLive = false; GAMES.blackjack.sync() end
	gui.Enabled = true
	pcall(function() Remote:InvokeServer({ action = "state" }) end)
	refresh()
end
local function shut()
	gui.Enabled = false
	state.kind, state.model = nil, nil
end
OpenEv.OnClientEvent:Connect(open)
_G.TCCasinoBar = open
close.MouseButton1Click:Connect(shut)
action.MouseButton1Click:Connect(function() local g = GAMES[state.kind]; if g then g.go() end end)

-- keys while the bar is up
local function onKey(_, st, input)
	if st ~= Enum.UserInputState.Begin or not gui.Enabled then return Enum.ContextActionResult.Pass end
	local kc = input.KeyCode
	if kc == Enum.KeyCode.Space then local g = GAMES[state.kind]; if g then g.go() end
	elseif kc == Enum.KeyCode.Q or kc == Enum.KeyCode.E then
		state.chip = math.clamp(state.chip + (kc == Enum.KeyCode.E and 1 or -1), 1, #CHIPS); refresh()
		if state.kind == "redblack" and not state.rb then rbSpots() end
		if state.kind == "blackjack" and not state.bjLive then GAMES.blackjack.sync() end
	elseif kc == Enum.KeyCode.X then state.bets = {}; refresh()
	elseif kc == Enum.KeyCode.Escape then shut(); return Enum.ContextActionResult.Pass
	else
		local n = ({ [Enum.KeyCode.One] = 1, [Enum.KeyCode.Two] = 2, [Enum.KeyCode.Three] = 3 })[kc]
		local s = n and state.spots[n]
		if s then
			if s.onPress then s.onPress() else state.bets[s.key] = (state.bets[s.key] or 0) + chipValue(); sfx("chip"); refresh() end
		else
			return Enum.ContextActionResult.Pass
		end
	end
	return Enum.ContextActionResult.Sink
end
gui:GetPropertyChangedSignal("Enabled"):Connect(function()
	if gui.Enabled then
		CAS:BindActionAtPriority("CasinoBetBar", onKey, false, 3000, Enum.KeyCode.Space, Enum.KeyCode.Q, Enum.KeyCode.E, Enum.KeyCode.X,
			Enum.KeyCode.One, Enum.KeyCode.Two, Enum.KeyCode.Three, Enum.KeyCode.Escape)
	else
		CAS:UnbindAction("CasinoBetBar")
	end
end)

-- leave the seat / walk away and the bar goes; the world visuals run for everyone all the time
local watched = {}
local function watch(m, attr, fn)
	if not m or watched[m] then return end
	watched[m] = true
	m:GetAttributeChangedSignal(attr):Connect(function() fn(m) end)
end
local acc = 0
RunService.Heartbeat:Connect(function(dt)
	watch(model("Baccarat_1"), "Deal", showDeal)
	watch(model("SicBo_1"), "Roll", showRoll)
	watch(model("RedBlack_1"), "Card", showCard)
	local cm = model("Crash_1")
	if cm then drawScreen(cm) end
	acc += dt
	if acc < 0.25 then return end
	acc = 0
	local vp = workspace.CurrentCamera.ViewportSize
	scale.Scale = math.clamp(vp.Y / 1080, 0.7, 1.1)
	if gui.Enabled and state.model then
		local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		local stay = true
		if state.kind == "baccarat" or state.kind == "sicbo" or state.kind == "blackjack" then
			stay = hum and hum.SeatPart and hum.SeatPart:IsDescendantOf(state.model)
		elseif root then
			local anchor = state.model:FindFirstChild("CardSpot") or state.model:FindFirstChild("Screen")
			stay = anchor and (root.Position - anchor.Position).Magnitude < (state.kind == "crash" and 40 or 9)
		end
		if not stay then shut() end
		if state.kind == "crash" and cm then
			local phase = cm:GetAttribute("Phase")
			if phase == "bet" and state.crashIn and state.crashIn.start ~= cm:GetAttribute("BetUntil") then state.crashIn = nil end
			if phase == "bet" then action.Text = state.crashIn and "IN" or ("JOIN " .. fmt(chipValue()))
			elseif phase == "run" then action.Text = (state.crashIn and not state.crashIn.out) and string.format("CASH %.2fx", crashMult(cm)) or "WAIT"
			else
				if state.crashIn and not state.crashIn.out and not state.crashIn.told then state.crashIn.told = true; say("Crashed  -" .. fmt(state.crashIn.stake), RED) end
				action.Text = "WAIT"
			end
		end
	end
end)
