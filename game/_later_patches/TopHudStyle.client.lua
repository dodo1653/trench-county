-- TopHudStyle (StarterPlayerScripts, 2026-10-21, user: "enhance the top HUD rolana and $, rank ui cards, keep the same
-- rolana icon"): restyles Client's BloxHud chips in place (Client keeps writing the numbers into the same labels).
-- Quiet two-line cards: a small dim caption over a white figure, smoked glass with a hairline edge, no gold trim or
-- gradients. ROLANA keeps its Solana-style mark (SolMark bars), CASH a plain $, RANK a small dot tinted by tier.
-- The swap button between the money cards becomes a small round hairline button.
-- 2026-10-23 (user): CASH / swap / ROLANA sit in one row right ABOVE the minimap, exactly its width, and scale with it
-- (the minimap follows the health panel, which grows with the screen); the toasts (Client) stack above the row
-- (PlayerGui attribute HudStackTop), and the Tab player list has the top right to itself.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local player = Players.LocalPlayer
local pg = player:WaitForChild("PlayerGui")

local BG = Color3.fromRGB(12, 13, 16)
local EDGE = Color3.fromRGB(255, 255, 255)
local INK = Color3.fromRGB(242, 242, 238)
local CAP = Color3.fromRGB(142, 148, 154)
local H = 40
local VALUE_FONT = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Bold)
local CAP_FONT = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.SemiBold)
local TIER = {
	Newcomer = Color3.fromRGB(150, 154, 158), Trader = Color3.fromRGB(128, 190, 150), Shark = Color3.fromRGB(116, 164, 214),
	Whale = Color3.fromRGB(96, 196, 204), Mogul = Color3.fromRGB(216, 182, 108), Executive = Color3.fromRGB(236, 206, 128),
}

-- the row above the minimap, in design px at the minimap's own design width (220 = CombatClient's health panel)
local DESIGN = 220
local RH = 36                    -- card height
local CWC, CWR, SW, GAP = 84, 112, 20, 2   -- CASH, ROLANA (it also holds the "+"), swap, gaps: 84 + 2 + 20 + 2 + 112 = 220
local LIFT = 6                   -- space between the row and the minimap

local function card(f, width, x)
	f.Size = UDim2.fromOffset(width, H)
	f.Position = UDim2.new(x.scale, x.offset, 0, 16)
	f.BackgroundColor3 = BG
	f.BackgroundTransparency = 0.32
	for _, c in ipairs(f:GetChildren()) do
		if c:IsA("UIGradient") then c:Destroy() end
		if c:IsA("UICorner") then c.CornerRadius = UDim.new(0, 6) end
		if c:IsA("UIStroke") then c.Color = EDGE; c.Transparency = 0.9; c.Thickness = 1 end
	end
end
local function caption(f, text, x)
	local c = f:FindFirstChild("Caption") or Instance.new("TextLabel")
	c.Name = "Caption"; c.BackgroundTransparency = 1
	c.Position = UDim2.fromOffset(x, 5); c.Size = UDim2.new(1, -x - 8, 0, 10)
	c.FontFace = CAP_FONT; c.TextSize = 9; c.TextColor3 = CAP; c.TextXAlignment = Enum.TextXAlignment.Left
	c.Text = text
	c.Parent = f
	return c
end
local function value(l, x)
	l.Position = UDim2.fromOffset(x, 14); l.Size = UDim2.new(1, -x - 6, 0, 18)
	l.FontFace = VALUE_FONT; l.TextSize = 16; l.TextColor3 = INK
	l.TextXAlignment = Enum.TextXAlignment.Left; l.TextYAlignment = Enum.TextYAlignment.Center
	-- long figures shrink to fit the narrower card instead of running under the + / off the edge
	l.TextScaled = true
	local k = l:FindFirstChildOfClass("UITextSizeConstraint") or Instance.new("UITextSizeConstraint")
	k.MaxTextSize = 16; k.MinTextSize = 8; k.Parent = l
end
local function scaler(f)
	local u = f:FindFirstChild("HudScale") or Instance.new("UIScale")
	u.Name = "HudScale"; u.Parent = f
	return u
end

local function style(hud)
	local money, points, job, swap = hud:FindFirstChild("MoneyFrame"), hud:FindFirstChild("PointsFrame"), hud:FindFirstChild("JobFrame"), hud:FindFirstChild("SwapBtn")
	if not (money and points and job and swap) then return false end
	-- ROLANA (right card of the row)
	card(money, CWR, { scale = 0, offset = 0 })
	money.Size = UDim2.fromOffset(CWR, RH)
	local glyph = money:FindFirstChild("MoneyGlyph")
	if glyph then glyph.Size = UDim2.fromOffset(16, 16); glyph.Position = UDim2.new(0, 10, 0.5, -8) end
	caption(money, "ROLANA", 32)
	value(money.MoneyLabel, 32)
	if money:FindFirstChild("MoneySuffix") then money.MoneySuffix.Visible = false end
	-- CASH (left card)
	card(points, CWC, { scale = 0, offset = 0 })
	points.Size = UDim2.fromOffset(CWC, RH)
	local dollar = points:FindFirstChild("DollarGlyph")
	if dollar then
		dollar.Size = UDim2.fromOffset(16, 16); dollar.Position = UDim2.new(0, 10, 0.5, -8)
		dollar.FontFace = VALUE_FONT; dollar.TextSize = 17; dollar.TextColor3 = Color3.fromRGB(150, 204, 162)
	end
	caption(points, "CASH", 30)
	value(points.PointsLabel, 30)
	if points:FindFirstChild("PointsSuffix") then points.PointsSuffix.Visible = false end
	-- RANK (top left)
	card(job, 168, { scale = 0, offset = 20 })
	local dot = job:FindFirstChild("Dot")
	if dot then dot.Size = UDim2.fromOffset(8, 8); dot.Position = UDim2.new(0, 14, 0.5, -4) end
	local rankLabel
	for _, c in ipairs(job:GetChildren()) do
		if c:IsA("TextLabel") and c.Name ~= "Caption" then
			if c.Text == "RANK" then c.Visible = false else rankLabel = c end
		end
	end
	caption(job, "RANK", 32)
	if rankLabel then
		value(rankLabel, 32)
		rankLabel.TextTruncate = Enum.TextTruncate.AtEnd
		local function tint() if dot then dot.BackgroundColor3 = TIER[rankLabel.Text] or TIER.Newcomer end end
		tint()
		rankLabel:GetPropertyChangedSignal("Text"):Connect(tint)
	end
	-- the swap button: a small round hairline button between CASH and ROLANA
	swap.Size = UDim2.fromOffset(SW, SW)
	swap.BackgroundColor3 = BG; swap.BackgroundTransparency = 0.32
	swap.TextColor3 = Color3.fromRGB(206, 208, 210); swap.TextSize = 12
	for _, c in ipairs(swap:GetChildren()) do
		if c:IsA("UIGradient") then c:Destroy() end
		if c:IsA("UICorner") then c.CornerRadius = UDim.new(1, 0) end
		if c:IsA("UIStroke") then c.Color = EDGE; c.Transparency = 0.86; c.Thickness = 1 end
	end
	swap.MouseEnter:Connect(function() TweenService:Create(swap, TweenInfo.new(0.15), { TextColor3 = Color3.fromRGB(236, 206, 128) }):Play() end)
	swap.MouseLeave:Connect(function() TweenService:Create(swap, TweenInfo.new(0.2), { TextColor3 = Color3.fromRGB(206, 208, 210) }):Play() end)
	-- RANK is gone from the HUD (user 2026-10-23); kept, only hidden, and held hidden if anything shows it again
	job.Visible = false
	job:GetPropertyChangedSignal("Visible"):Connect(function() if job.Visible then job.Visible = false end end)

	-- follow the minimap: the row's left edge on the minimap's, its width the minimap's, LIFT above it
	local sMoney, sPoints, sSwap = scaler(money), scaler(points), scaler(swap)
	for _, f in ipairs({ money, points, swap }) do f.AnchorPoint = Vector2.new(0, 0); f.Position = UDim2.fromOffset(-2000, 0) end   -- off screen until the minimap is up
	local origin = hud:FindFirstChild("HudOrigin") or Instance.new("Frame")   -- where (0, 0) of BloxHud sits on screen
	origin.Name = "HudOrigin"; origin.BackgroundTransparency = 1; origin.Size = UDim2.fromOffset(0, 0)
	origin.Position = UDim2.fromOffset(0, 0); origin.Parent = hud
	local lastTop
	RunService.RenderStepped:Connect(function()
		local mg = pg:FindFirstChild("MapHUD")
		local mini = mg and mg:FindFirstChild("Minimap")
		if not (mini and mg.Enabled and mini.Visible and mini.AbsoluteSize.X > 0) then return end
		local s = mini.AbsoluteSize.X / DESIGN
		local o = origin.AbsolutePosition
		local x0 = mini.AbsolutePosition.X - o.X
		local topAbs = mini.AbsolutePosition.Y - (LIFT + RH) * s
		local y0 = topAbs - o.Y
		sMoney.Scale, sPoints.Scale, sSwap.Scale = s, s, s
		points.Position = UDim2.fromOffset(math.floor(x0 + 0.5), math.floor(y0 + 0.5))
		swap.Position = UDim2.fromOffset(math.floor(x0 + (CWC + GAP) * s + 0.5), math.floor(y0 + (RH - SW) / 2 * s + 0.5))
		money.Position = UDim2.fromOffset(math.floor(x0 + (CWC + GAP + SW + GAP) * s + 0.5), math.floor(y0 + 0.5))
		-- the toasts stack above this row (Client reads it)
		if not lastTop or math.abs(lastTop - topAbs) > 0.5 then
			lastTop = topAbs
			pg:SetAttribute("HudStackTop", topAbs)
		end
	end)
	return true
end

local hud = pg:WaitForChild("BloxHud", 60)
if hud then
	for _ = 1, 40 do
		if style(hud) then break end
		task.wait(0.25)
	end
end
