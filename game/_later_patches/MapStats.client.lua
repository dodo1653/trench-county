-- StarterPlayerScripts.MapStats (2026-10-23, user: Harrison County's stack beside the minimap): a small column to the
-- right of MapHUD's minimap, bottom-aligned with it: cash, bank savings, ROLANA and the in-game time, each an icon and a
-- white figure with a soft outline (the key hints' manner). Icons are the HUD's own: the CASH card's green $, the Tab
-- list's silver-blue bank, the ROLANA card's mark (BloxHud MoneyGlyph clone) and a clock in the same weight.
-- Numbers: player attributes Cash / Bank / ROL (Server, every 2 s); time: Lighting.ClockTime. It follows the minimap and
-- hides whenever the minimap does.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Lighting = game:GetService("Lighting")
local player = Players.LocalPlayer
local pg = player:WaitForChild("PlayerGui")

local BS = "rbxasset://fonts/families/BuilderSans.json"
local FIG = Font.new(BS, Enum.FontWeight.Bold)
local INK = Color3.fromRGB(240, 240, 236)
local ROW, ICON, GAP = 22, 16, 10

local function new(class, props, parent)
	local o = Instance.new(class)
	for k, v in pairs(props) do o[k] = v end
	if parent then o.Parent = parent end
	return o
end
local function comma(n)
	n = math.floor(tonumber(n) or 0)
	local s = tostring(math.abs(n)):reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", "")
	return (n < 0 and "-" or "") .. s
end

local gui = new("ScreenGui", { Name = "MapStats", ResetOnSpawn = false, IgnoreGuiInset = false, DisplayOrder = 4 }, pg)   -- AbsolutePosition space (below the top bar)
local col = new("Frame", { Name = "Column", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0, 1), Size = UDim2.fromOffset(150, ROW * 4), Visible = false }, gui)
local colScale = new("UIScale", { Scale = 1 }, col)   -- follows the HUD scale (the health panel / minimap grow with the screen)
new("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, VerticalAlignment = Enum.VerticalAlignment.Bottom, Padding = UDim.new(0, 0) }, col)

local function row(order)
	local r = new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, ROW), LayoutOrder = order }, col)
	local icon = new("Frame", { Name = "Icon", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 0, 0.5, 0), Size = UDim2.fromOffset(ICON, ICON) }, r)
	local t = new("TextLabel", { BackgroundTransparency = 1, Text = "", FontFace = FIG, TextSize = 16, TextColor3 = INK, TextXAlignment = Enum.TextXAlignment.Left,
		Position = UDim2.fromOffset(ICON + 8, 0), Size = UDim2.new(1, -(ICON + 8), 1, 0) }, r)
	new("UIStroke", { Color = Color3.new(0, 0, 0), Transparency = 0.55, Thickness = 1.2 }, t)
	return icon, t
end

local cashIcon, cashT = row(1)
local bankIcon, bankT = row(2)
local rolIcon, rolT = row(3)
local timeIcon, timeT = row(4)

-- $ (the CASH card's green, until the card's own glyph is found)
local cashFallback = new("TextLabel", { BackgroundTransparency = 1, Text = "$", FontFace = FIG, TextSize = 18, TextColor3 = Color3.fromRGB(150, 204, 162),
	Size = UDim2.fromScale(1, 1) }, cashIcon)
new("UIStroke", { Color = Color3.new(0, 0, 0), Transparency = 0.6, Thickness = 1 }, cashFallback)
-- bank: the Tab list's symmetric silver-blue glyph, at 16 px (pediment / three columns / base, whole pixels)
do
	local TOP, MID, BASE = Color3.fromRGB(198, 220, 244), Color3.fromRGB(160, 190, 228), Color3.fromRGB(128, 162, 210)
	local g = new("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 0), Size = UDim2.fromOffset(15, 15) }, bankIcon)
	local function px(x, y, w, h, c) new("Frame", { BackgroundColor3 = c, BorderSizePixel = 0, Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h) }, g) end
	px(6, 0, 3, 1, TOP); px(4, 1, 7, 1, TOP); px(2, 2, 11, 1, TOP); px(0, 3, 15, 2, TOP)
	px(1, 6, 3, 6, MID); px(6, 6, 3, 6, MID); px(11, 6, 3, 6, MID)
	px(0, 13, 15, 2, BASE)
end
-- clock: a ring and two hands in the figures' white
do
	local face = new("Frame", { BackgroundTransparency = 1, Size = UDim2.fromOffset(15, 15) }, timeIcon)
	new("UICorner", { CornerRadius = UDim.new(1, 0) }, face)
	new("UIStroke", { Color = INK, Thickness = 1.6, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, face)
	new("Frame", { BackgroundColor3 = INK, BorderSizePixel = 0, Position = UDim2.fromOffset(7, 3), Size = UDim2.fromOffset(1.6, 5) }, face)    -- hour hand (up)
	new("Frame", { BackgroundColor3 = INK, BorderSizePixel = 0, Position = UDim2.fromOffset(7, 7), Size = UDim2.fromOffset(4, 1.6) }, face)    -- minute hand (right)
end

-- the HUD's own $ and ROLANA mark
task.spawn(function()
	local gotCash, gotMark = false, false
	for _ = 1, 120 do
		local hud = pg:FindFirstChild("BloxHud")
		if hud then
			if not gotMark then
				local g = hud:FindFirstChild("MoneyGlyph", true)
				if g then
					local m = g:Clone()
					for _, d in ipairs(m:GetDescendants()) do if d:IsA("LuaSourceContainer") then d:Destroy() end end
					m.AnchorPoint = Vector2.new(0, 0); m.Position = UDim2.fromScale(0, 0); m.Size = UDim2.fromScale(1, 1); m.Visible = true
					m.Parent = rolIcon
					gotMark = true
				end
			end
			if not gotCash then
				local pf = hud:FindFirstChild("PointsFrame")
				local d = pf and pf:FindFirstChild("DollarGlyph", true)
				if d then
					local m = d:Clone()
					for _, x in ipairs(m:GetDescendants()) do if x:IsA("LuaSourceContainer") then x:Destroy() end end
					m.AnchorPoint = Vector2.new(0, 0); m.Position = UDim2.fromScale(0, 0); m.Size = UDim2.fromScale(1, 1); m.Visible = true
					if m:IsA("TextLabel") then m.TextXAlignment = Enum.TextXAlignment.Center end
					cashFallback:Destroy()
					m.Parent = cashIcon
					gotCash = true
				end
			end
		end
		if gotCash and gotMark then return end
		task.wait(0.5)
	end
end)

local function clock()
	local t = Lighting.ClockTime % 24
	local h, m = math.floor(t), math.floor((t % 1) * 60)
	local ap = h >= 12 and "PM" or "AM"
	local h12 = h % 12; if h12 == 0 then h12 = 12 end
	return string.format("%d:%02d %s", h12, m, ap)
end
local function refresh()
	cashT.Text = "$" .. comma(player:GetAttribute("Cash"))
	bankT.Text = "$" .. comma(player:GetAttribute("Bank"))
	rolT.Text = string.format("%.2f ROL", tonumber(player:GetAttribute("ROL")) or 0)
	timeT.Text = clock()
end
refresh()
for _, a in ipairs({ "Cash", "Bank", "ROL" }) do player:GetAttributeChangedSignal(a):Connect(refresh) end
task.spawn(function() while true do task.wait(1) refresh() end end)

-- follow the minimap and the health panel under it: just right of them, bottom-aligned with the health bar, scaled with
-- them (user 2026-10-23: on another monitor the column came out smaller than the minimap). CombatClient's health panel is
-- 220 design px wide and scales with the screen (its CombatHud UIScale); the minimap copies its width.
local healthPanel
local function findHealth()
	if healthPanel and healthPanel.Parent then return healthPanel end
	local ch = pg:FindFirstChild("CombatHud")
	if not ch then return nil end
	for _, f in ipairs(ch:GetChildren()) do
		if f:IsA("Frame") then
			for _, l in ipairs(f:GetChildren()) do
				if l:IsA("TextLabel") and l.Text == "HEALTH" then healthPanel = f; return f end
			end
		end
	end
	return nil
end
RunService.RenderStepped:Connect(function()
	local hud = pg:FindFirstChild("MapHUD")
	local mini = hud and hud:FindFirstChild("Minimap")
	local on = mini ~= nil and hud.Enabled and mini.Visible and mini.AbsoluteSize.X > 0
	col.Visible = on
	if not on then return end
	local hp = findHealth()
	local hpOn = hp and hp.Visible and hp.AbsoluteSize.X > 0
	local s = math.clamp((hpOn and hp.AbsoluteSize.X or mini.AbsoluteSize.X) / 220, 0.5, 2)
	colScale.Scale = s
	local right = math.max(mini.AbsolutePosition.X + mini.AbsoluteSize.X, hpOn and (hp.AbsolutePosition.X + hp.AbsoluteSize.X) or 0)
	local bottom = hpOn and (hp.AbsolutePosition.Y + hp.AbsoluteSize.Y) or (mini.AbsolutePosition.Y + mini.AbsoluteSize.Y)
	col.Position = UDim2.fromOffset(right + GAP * s, bottom)
end)
