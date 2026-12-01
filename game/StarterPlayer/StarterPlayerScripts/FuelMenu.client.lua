-- FuelMenu (StarterPlayerScripts, 2026-10-19): the little fuel ticket that drops down from the top of the screen when
-- you take a nozzle off a pump (the printed-card style of the garage / gunsmith cards, smaller). Before the nozzle goes
-- in, pick how much with a key: 1 fill up, 2 ten gallons, 3 five gallons, 4 two gallons (prices for the car beside
-- you). The pick goes to FuelService (GameEvents.FuelChoice) and NozzleClient's cap prompt. Once the nozzle is in, the
-- same card turns into a progress bar (gallons, sale, gallon ticks) fed by the car's FuelGallons / FuelSale /
-- FuelTarget / FuelState attributes. It slides back up when the nozzle is hung up.
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local CS = game:GetService("CollectionService")
local player = Players.LocalPlayer
local GameEvents = RS:WaitForChild("GameEvents")
local FuelChoice = GameEvents:WaitForChild("FuelChoice")

local STOCK = Color3.fromRGB(226, 218, 200)
local STOCK_DK = Color3.fromRGB(206, 196, 174)
local INK = Color3.fromRGB(38, 32, 28)
local INK_SOFT = Color3.fromRGB(104, 94, 82)
local RED = Color3.fromRGB(132, 36, 28)
local F_HEAD = Font.fromEnum(Enum.Font.Antique)
local F_BODY = Font.fromEnum(Enum.Font.Garamond)
local F_ITAL = Font.new("rbxasset://fonts/families/Guru.json", Enum.FontWeight.Regular, Enum.FontStyle.Italic)   -- Garamond's family
local F_BODY_B = Font.new("rbxasset://fonts/families/Merriweather.json", Enum.FontWeight.Bold)
local W = 300
local H_MENU, H_PROG = 236, 172
local REACH = 24   -- hose reach (FuelService HOSE 20 + slack): which car the prices are for
local CHOICES = {
	{ key = Enum.KeyCode.One, label = "Fill up", gal = nil },
	{ key = Enum.KeyCode.Two, label = "10 gallons", gal = 10 },
	{ key = Enum.KeyCode.Three, label = "5 gallons", gal = 5 },
	{ key = Enum.KeyCode.Four, label = "2 gallons", gal = 2 },
}

local function new(class, props, parent)
	local o = Instance.new(class)
	for k, v in pairs(props) do o[k] = v end
	o.Parent = parent
	return o
end
local function text(parent, str, font, size, color, pos, sz, xa)
	return new("TextLabel", { BackgroundTransparency = 1, Text = str, FontFace = font, TextSize = size, TextColor3 = color, Position = pos, Size = sz,
		TextXAlignment = xa or Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd }, parent)
end

-- ---------------------------------------------------------------- the card
local gui = new("ScreenGui", { Name = "FuelMenu", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 38, Enabled = true }, player:WaitForChild("PlayerGui"))
local holder = new("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, -H_MENU - 40), Size = UDim2.fromOffset(W, H_MENU),
	BackgroundTransparency = 1, Visible = false }, gui)
local scale = new("UIScale", {}, holder)
local function rescale()
	local vp = workspace.CurrentCamera.ViewportSize
	scale.Scale = math.clamp(math.min(vp.X / 1500, vp.Y / 860), 0.65, 1.05)
end
rescale(); workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(rescale)
local card = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = STOCK, BorderSizePixel = 0, ClipsDescendants = true }, holder)
new("UIGradient", { Rotation = 90, Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, STOCK), ColorSequenceKeypoint.new(0.7, STOCK), ColorSequenceKeypoint.new(1, STOCK_DK) }) }, card)
for i, inset in ipairs({ 7, 10 }) do
	local f = new("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(inset, inset), Size = UDim2.new(1, -inset * 2, 1, -inset * 2) }, card)
	new("UIStroke", { Color = INK, Thickness = i == 1 and 1.3 or 0.6, Transparency = 0.1 }, f)
end
local title = text(card, "FUEL", F_HEAD, 20, INK, UDim2.fromOffset(20, 15), UDim2.fromOffset(160, 24))
local pumpLbl = text(card, "", F_BODY, 15, INK_SOFT, UDim2.new(1, -164, 0, 18), UDim2.fromOffset(120, 18), Enum.TextXAlignment.Right)
-- close (top right): hides the ticket until the next step (pick-up / pumping / done); keys 1-4 bring it back
local closeX = new("TextButton", { Text = "\u{00D7}", FontFace = F_BODY, TextSize = 26, TextColor3 = INK, BackgroundTransparency = 1, AutoButtonColor = false,
	AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -14, 0, 9), Size = UDim2.fromOffset(26, 26), ZIndex = 5 }, card)
closeX.MouseEnter:Connect(function() closeX.TextColor3 = RED end)
closeX.MouseLeave:Connect(function() closeX.TextColor3 = INK end)
local sub = text(card, "", F_ITAL, 14, INK_SOFT, UDim2.fromOffset(21, 39), UDim2.new(1, -42, 0, 16))
new("Frame", { BackgroundColor3 = INK, BorderSizePixel = 0, Position = UDim2.fromOffset(18, 60), Size = UDim2.new(1, -36, 0, 1), BackgroundTransparency = 0.3 }, card)

-- the choices
local menu = new("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(18, 66), Size = UDim2.new(1, -36, 0, 4 * 34) }, card)
local rows = {}
for i, c in ipairs(CHOICES) do
	local row = new("TextButton", { AutoButtonColor = false, Text = "", BackgroundColor3 = STOCK_DK, BackgroundTransparency = 1, BorderSizePixel = 0,
		Position = UDim2.fromOffset(0, (i - 1) * 34), Size = UDim2.new(1, 0, 0, 32) }, menu)
	local mark = new("Frame", { BackgroundColor3 = RED, BorderSizePixel = 0, Position = UDim2.fromOffset(0, 5), Size = UDim2.fromOffset(3, 22), Visible = false }, row)
	local badge = new("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(10, 6), Size = UDim2.fromOffset(20, 20) }, row)
	local bs = new("UIStroke", { Color = INK, Thickness = 1, Transparency = 0.15 }, badge)
	local bk = text(badge, tostring(i), F_BODY_B, 12, INK, UDim2.fromScale(0, 0), UDim2.fromScale(1, 1), Enum.TextXAlignment.Center)
	local lbl = text(row, c.label, F_BODY, 17, INK, UDim2.fromOffset(40, 0), UDim2.new(0.5, -40, 1, 0))
	local amt = text(row, "", F_BODY_B, 12, INK, UDim2.new(0.5, 0, 0, 0), UDim2.new(0.5, -6, 1, 0), Enum.TextXAlignment.Right)
	rows[i] = { row = row, mark = mark, badge = bs, key = bk, label = lbl, amt = amt }
end
local hint = text(card, "", F_ITAL, 14, INK_SOFT, UDim2.new(0, 21, 1, -34), UDim2.new(1, -42, 0, 16))

-- the progress bar
local prog = new("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(18, 68), Size = UDim2.new(1, -36, 0, 60), Visible = false }, card)
local galLbl = text(prog, "", F_BODY_B, 15, INK, UDim2.fromOffset(2, 0), UDim2.new(0.6, 0, 0, 20))
local saleLbl = text(prog, "", F_BODY_B, 15, RED, UDim2.new(0.5, 0, 0, 0), UDim2.new(0.5, -2, 0, 20), Enum.TextXAlignment.Right)
local bar = new("Frame", { BackgroundColor3 = STOCK_DK, BorderSizePixel = 0, Position = UDim2.fromOffset(2, 26), Size = UDim2.new(1, -4, 0, 14) }, prog)
new("UIStroke", { Color = INK, Thickness = 1, Transparency = 0.1 }, bar)
local fill = new("Frame", { BackgroundColor3 = INK, BorderSizePixel = 0, Size = UDim2.fromScale(0, 1) }, bar)
new("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.fromRGB(70, 60, 52), INK) }, fill)
local ticks = new("Frame", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 2 }, bar)
local pctLbl = text(prog, "", F_BODY, 13, INK_SOFT, UDim2.fromOffset(2, 42), UDim2.new(1, -4, 0, 16))

-- ---------------------------------------------------------------- state
local shown, mode = false, nil
local dismissed, stateKey = false, nil
local pick = 1
local shownFill = 0
local function setPick(i, send)
	pick = i
	local c = CHOICES[i]
	player:SetAttribute("FuelChoice", c.gal)            -- NozzleClient's cap prompt reads this
	if send then FuelChoice:FireServer(c.gal or "full") end
	for j, r in ipairs(rows) do
		local on = j == i
		r.row.BackgroundTransparency = on and 0.35 or 1
		r.mark.Visible = on
		r.label.TextColor3 = on and RED or INK
		r.label.FontFace = on and F_BODY_B or F_BODY
		r.label.TextSize = on and 15 or 17
	end
end
for i, r in ipairs(rows) do r.row.Activated:Connect(function() setPick(i, true) end) end

local function slide(show, height)
	if height then holder.Size = UDim2.fromOffset(W, height) end
	if show == shown then return end
	shown = show
	if show then
		holder.Visible = true
		holder.Position = UDim2.new(0.5, 0, 0, -holder.Size.Y.Offset - 40)
		TweenService:Create(holder, TweenInfo.new(0.38, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Position = UDim2.new(0.5, 0, 0, 14) }):Play()
	else
		local t = TweenService:Create(holder, TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Position = UDim2.new(0.5, 0, 0, -holder.Size.Y.Offset - 40) })
		t:Play()
		t.Completed:Connect(function() if not shown then holder.Visible = false end end)
	end
end

local function money(n) return string.format("$%.2f", n) end
local function show(height) slide(not dismissed, height) end
closeX.Activated:Connect(function() dismissed = true; slide(false) end)

-- the car whose filler is nearest (within hose reach) and the cap my nozzle is in
local function nearestCap(pos)
	local best, bd
	for _, cap in ipairs(CS:GetTagged("FuelCap")) do
		if cap:IsDescendantOf(workspace) then
			local d = (cap.Position - pos).Magnitude
			if d < REACH and (not bd or d < bd) then best, bd = cap, d end
		end
	end
	return best
end
local function myCap()
	for _, cap in ipairs(CS:GetTagged("FuelCap")) do
		if cap:GetAttribute("NozzleUser") == player.UserId and cap:IsDescendantOf(workspace) then return cap end
	end
end
local function carName(car)
	local id = car and car:GetAttribute("CarId")
	local ok, Catalog = pcall(require, RS:FindFirstChild("VehicleCatalog"))
	local item = ok and Catalog and Catalog.Get and id and Catalog.Get(id)
	return item and item.name or "Car"
end

local function drawTicks(target)
	ticks:ClearAllChildren()
	local n = math.floor(target)
	if n < 2 or n > 40 then return end
	for g = 1, n - 1 do
		local big = g % 5 == 0
		new("Frame", { BackgroundColor3 = INK, BackgroundTransparency = big and 0.35 or 0.65, BorderSizePixel = 0, AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.fromScale(g / target, 1), Size = UDim2.new(0, 1, big and 0.7 or 0.4, 0), ZIndex = 2 }, ticks)
	end
end

local wasCarrying, lastTarget = false, nil
local acc = 0
RunService.Heartbeat:Connect(function(dt)
	-- ease the bar towards the live fill
	if mode == "prog" then
		local want = fill:GetAttribute("Want") or 0
		shownFill += (want - shownFill) * math.min(1, dt * 8)
		fill.Size = UDim2.fromScale(math.clamp(shownFill, 0, 1), 1)
	end
	acc += dt
	if acc < 0.1 then return end
	acc = 0
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local carrying = char and char:GetAttribute("CarryingNozzle") == true
	if carrying and not wasCarrying then setPick(1, false) end   -- a fresh pick-up starts on "Fill up" (server too)
	wasCarrying = carrying
	local price = (char and char:GetAttribute("NozzlePrice")) or 3.49
	local pumpNo = char and char:GetAttribute("NozzlePump")
	pumpLbl.Text = pumpNo and pumpNo > 0 and ("Pump " .. pumpNo) or ""
	local cap = myCap()
	local capCar = cap and cap:FindFirstAncestorOfClass("Model")
	local key = (cap and ("prog" .. tostring(capCar and capCar:GetAttribute("FuelState")))) or (carrying and "menu") or nil
	if key ~= stateKey then stateKey = key; dismissed = false end   -- a new step shows the ticket again
	if cap then
		-- pumping (or done): the progress card
		local car = cap:FindFirstAncestorOfClass("Model")
		local st = car and car:GetAttribute("FuelState") or "filling"
		local gal = car and car:GetAttribute("FuelGallons") or 0
		local sale = car and car:GetAttribute("FuelSale") or 0
		local target = car and car:GetAttribute("FuelTarget") or 0
		local p = car and car:GetAttribute("FuelPrice") or price
		if mode ~= "prog" then
			mode = "prog"; menu.Visible = false; prog.Visible = true; shownFill = 0
		end
		if target ~= lastTarget then lastTarget = target; drawTicks(target) end
		title.Text = (st == "filling" and "PUMPING") or (st == "declined" and "CARD DECLINED") or (st == "stopped" and "STOPPED") or "FILLED"
		title.TextColor3 = st == "declined" and RED or INK
		sub.Text = string.format("%s  ·  %s per gallon", carName(car), money(p))
		galLbl.Text = string.format("%.1f  /  %.1f gal", gal, target)
		saleLbl.Text = money(sale)
		fill:SetAttribute("Want", target > 0 and gal / target or 1)
		pctLbl.Text = string.format("Tank %d%%", math.floor((car and car:GetAttribute("Fuel") or 0) * 100 + 0.5))
		hint.Text = st == "filling" and "E  stop the pump" or "E  take the nozzle out, then hang it up"
		show(H_PROG)
	elseif carrying then
		-- nozzle in hand: pick the amount
		if mode ~= "menu" then
			mode = "menu"; menu.Visible = true; prog.Visible = false; lastTarget = nil
		end
		title.Text = "FUEL"; title.TextColor3 = INK
		local near = root and nearestCap(root.Position)
		local car = near and near:FindFirstAncestorOfClass("Model")
		local need = car and math.max(0, (1 - (car:GetAttribute("Fuel") or 0)) * (car:GetAttribute("TankGallons") or 18)) or nil
		sub.Text = car and string.format("%s  ·  tank %d%%  ·  %s per gallon", carName(car), math.floor((car:GetAttribute("Fuel") or 0) * 100 + 0.5), money(price))
			or string.format("%s per gallon", money(price))
		for i, c in ipairs(CHOICES) do
			local r = rows[i]
			if need then
				local g = c.gal and math.min(c.gal, need) or need
				r.amt.Text = need < 0.05 and "full" or string.format("%.1f gal   %s", g, money(g * price))
			else
				r.amt.Text = c.gal and money(c.gal * price) or "to the brim"
			end
			local dim = need and c.gal and c.gal > need + 0.05
			r.amt.TextColor3 = dim and INK_SOFT or INK
		end
		hint.Text = "Press 1 to 4, then put the nozzle in the filler"
		show(H_MENU)
	else
		mode = nil
		slide(false)
	end
end)

UIS.InputBegan:Connect(function(input, gp)
	if gp or mode ~= "menu" then return end
	for i, c in ipairs(CHOICES) do
		if input.KeyCode == c.key then setPick(i, true); dismissed = false; return end
	end
end)
setPick(1, false)
