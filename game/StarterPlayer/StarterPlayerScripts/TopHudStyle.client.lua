-- TopHudStyle (StarterPlayerScripts, 2026-10-21, user: "enhance the top HUD rolana and $, rank ui cards, keep the same
-- rolana icon"): restyles Client's BloxHud chips in place (Client keeps writing the numbers into the same labels).
-- Quiet two-line cards: a small dim caption over a white figure, smoked glass with a hairline edge, no gold trim or
-- gradients. ROLANA keeps its Solana-style mark (SolMark bars), CASH a plain $, RANK a small dot tinted by tier.
-- The swap button between the money cards becomes a small round hairline button.
local Players = game:GetService("Players")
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
	c.Position = UDim2.fromOffset(x, 6); c.Size = UDim2.new(1, -x - 10, 0, 11)
	c.FontFace = CAP_FONT; c.TextSize = 10; c.TextColor3 = CAP; c.TextXAlignment = Enum.TextXAlignment.Left
	c.Text = text
	c.Parent = f
	return c
end
local function value(l, x)
	l.Position = UDim2.fromOffset(x, 16); l.Size = UDim2.new(1, -x - 10, 0, 20)
	l.FontFace = VALUE_FONT; l.TextSize = 18; l.TextColor3 = INK
	l.TextXAlignment = Enum.TextXAlignment.Left; l.TextYAlignment = Enum.TextYAlignment.Center
	l.TextScaled = false
end

local function style(hud)
	local money, points, job, swap = hud:FindFirstChild("MoneyFrame"), hud:FindFirstChild("PointsFrame"), hud:FindFirstChild("JobFrame"), hud:FindFirstChild("SwapBtn")
	if not (money and points and job and swap) then return false end
	-- ROLANA (rightmost)
	card(money, 168, { scale = 1, offset = -188 })
	local glyph = money:FindFirstChild("MoneyGlyph")
	if glyph then glyph.Size = UDim2.fromOffset(18, 18); glyph.Position = UDim2.new(0, 13, 0.5, -9) end
	caption(money, "ROLANA", 42)
	value(money.MoneyLabel, 42)
	if money:FindFirstChild("MoneySuffix") then money.MoneySuffix.Visible = false end
	-- CASH
	card(points, 136, { scale = 1, offset = -364 })
	local dollar = points:FindFirstChild("DollarGlyph")
	if dollar then
		dollar.Size = UDim2.fromOffset(18, 18); dollar.Position = UDim2.new(0, 13, 0.5, -9)
		dollar.FontFace = VALUE_FONT; dollar.TextSize = 19; dollar.TextColor3 = Color3.fromRGB(150, 204, 162)
	end
	caption(points, "CASH", 40)
	value(points.PointsLabel, 40)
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
	swap.Size = UDim2.fromOffset(28, 28); swap.Position = UDim2.new(1, -222, 0, 22)
	swap.BackgroundColor3 = BG; swap.BackgroundTransparency = 0.32
	swap.TextColor3 = Color3.fromRGB(206, 208, 210); swap.TextSize = 15
	for _, c in ipairs(swap:GetChildren()) do
		if c:IsA("UIGradient") then c:Destroy() end
		if c:IsA("UICorner") then c.CornerRadius = UDim.new(1, 0) end
		if c:IsA("UIStroke") then c.Color = EDGE; c.Transparency = 0.86; c.Thickness = 1 end
	end
	swap.MouseEnter:Connect(function() TweenService:Create(swap, TweenInfo.new(0.15), { TextColor3 = Color3.fromRGB(236, 206, 128) }):Play() end)
	swap.MouseLeave:Connect(function() TweenService:Create(swap, TweenInfo.new(0.2), { TextColor3 = Color3.fromRGB(206, 208, 210) }):Play() end)
	return true
end

local hud = pg:WaitForChild("BloxHud", 60)
if hud then
	for _ = 1, 40 do
		if style(hud) then break end
		task.wait(0.25)
	end
end
