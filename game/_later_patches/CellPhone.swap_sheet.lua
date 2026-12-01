-- ============ WALLET: SWAP SHEET ($ <-> ROL) ============
-- 2026-10-20 (user): swapping $ and ROL happens on the phone. The wallet's Swap button opens this sheet; the HUD's
-- swap chip and _G.bloxfunOpenPhoneSwap open the phone straight onto it. The rate is the live ROL/$ (Server oracle),
-- the swap itself is the server's ConvertCurrency. Own function scope: the main chunk is near Luau's local limit.
;(function()
	local GOTHAM_B = Enum.Font.GothamBold
	local BG = Color3.fromRGB(13, 13, 16)
	local CARD = WALLET_CARD or Color3.fromRGB(22, 23, 28)
	local BTN = Color3.fromRGB(28, 30, 36)
	local ACC = WALLET_ACCENT or Color3.fromRGB(182, 245, 105)
	local DIMC = WALLET_TEXT_DIM or Color3.fromRGB(150, 158, 170)
	local TXT = Color3.fromRGB(240, 242, 246)
	local RED = Color3.fromRGB(255, 120, 130)
	local GREEN = WALLET_GREEN or Color3.fromRGB(120, 240, 170)

	local rate = phoneRolUsd or 110
	local dollars, rol = 0, playerMoney or 0
	local fromDollars = true        -- paying $ for ROL (the usual first swap)
	local busy = false

	local function money(n) -- $1,234.56
		n = math.max(0, n or 0)
		local whole = math.floor(n)
		local cents = math.floor((n - whole) * 100 + 0.5)
		if cents >= 100 then whole += 1; cents -= 100 end
		local s = tostring(whole):reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", "")
		return "$" .. s .. string.format(".%02d", cents)
	end
	local function rolText(n)
		n = math.max(0, n or 0)
		if n >= 1000 then return string.format("%.2f", n) end
		if n >= 1 then return string.format("%.4f", n):gsub("0+$", ""):gsub("%.$", "") end
		return string.format("%.6f", n):gsub("0+$", ""):gsub("%.$", "")
	end
	local function corner(p, r) local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, r); c.Parent = p end
	local function label(parent, text, size, color, font, xa)
		local l = Instance.new("TextLabel")
		l.BackgroundTransparency = 1; l.Text = text; l.TextSize = size; l.TextColor3 = color; l.Font = font or GOTHAM_B
		l.TextXAlignment = xa or Enum.TextXAlignment.Left; l.Parent = parent
		return l
	end

	local sheet = Instance.new("Frame")
	sheet.Name = "SwapSheet"
	sheet.Size = UDim2.new(1, 0, 1, -40)
	sheet.Position = UDim2.new(0, 0, 1, 0)
	sheet.BackgroundColor3 = BG
	sheet.BorderSizePixel = 0
	sheet.Visible = false
	sheet.ZIndex = 20
	sheet.Parent = walletScreen
	corner(sheet, 22)
	do local s = Instance.new("UIStroke"); s.Color = Color3.fromRGB(44, 46, 54); s.Thickness = 1; s.Transparency = 0.2; s.Parent = sheet end

	local grab = Instance.new("Frame")
	grab.Size = UDim2.new(0, 34, 0, 4); grab.Position = UDim2.new(0.5, -17, 0, 7)
	grab.BackgroundColor3 = Color3.fromRGB(70, 72, 80); grab.BorderSizePixel = 0; grab.ZIndex = 21; grab.Parent = sheet
	corner(grab, 2)

	local title = label(sheet, "Swap", 16, TXT)
	title.Size = UDim2.new(1, -60, 0, 22); title.Position = UDim2.new(0, 16, 0, 18); title.ZIndex = 21

	local close = Instance.new("TextButton")
	close.Size = UDim2.new(0, 26, 0, 26); close.Position = UDim2.new(1, -36, 0, 16)
	close.BackgroundColor3 = BTN; close.Text = "\u{00D7}"; close.TextColor3 = TXT; close.Font = GOTHAM_B; close.TextSize = 16
	close.AutoButtonColor = false; close.BorderSizePixel = 0; close.ZIndex = 21; close.Parent = sheet
	corner(close, 13)

	local function card(y, caption)
		local c = Instance.new("Frame")
		c.Size = UDim2.new(1, -20, 0, 70); c.Position = UDim2.new(0, 10, 0, y)
		c.BackgroundColor3 = CARD; c.BorderSizePixel = 0; c.ZIndex = 21; c.Parent = sheet
		corner(c, 14)
		local cap = label(c, caption, 10, DIMC, Enum.Font.GothamMedium)
		cap.Size = UDim2.new(0.5, 0, 0, 14); cap.Position = UDim2.new(0, 12, 0, 9); cap.ZIndex = 22
		local chip = Instance.new("Frame")
		chip.Size = UDim2.new(0, 58, 0, 26); chip.Position = UDim2.new(1, -68, 0, 32)
		chip.BackgroundColor3 = BTN; chip.BorderSizePixel = 0; chip.ZIndex = 22; chip.Parent = c
		corner(chip, 13)
		local dot = Instance.new("Frame")
		dot.Size = UDim2.new(0, 16, 0, 16); dot.Position = UDim2.new(0, 5, 0.5, -8); dot.BorderSizePixel = 0; dot.ZIndex = 23; dot.Parent = chip
		corner(dot, 8)
		local dotTxt = label(dot, "", 9, BG, GOTHAM_B, Enum.TextXAlignment.Center)
		dotTxt.Size = UDim2.fromScale(1, 1); dotTxt.ZIndex = 24
		local cur = label(chip, "", 12, TXT)
		cur.Size = UDim2.new(1, -26, 1, 0); cur.Position = UDim2.new(0, 25, 0, 0); cur.ZIndex = 23
		local foot = label(c, "", 10, DIMC, Enum.Font.GothamMedium, Enum.TextXAlignment.Right)
		foot.Size = UDim2.new(0.62, -12, 0, 14); foot.Position = UDim2.new(0.38, 0, 0, 9); foot.ZIndex = 22
		return c, dot, dotTxt, cur, foot
	end

	local payCard, payDot, payDotTxt, payCur, payFoot = card(50, "You pay")
	local amountBox = Instance.new("TextBox")
	amountBox.Size = UDim2.new(1, -90, 0, 30); amountBox.Position = UDim2.new(0, 12, 0, 30)
	amountBox.BackgroundTransparency = 1; amountBox.Text = ""; amountBox.PlaceholderText = "0"
	amountBox.PlaceholderColor3 = Color3.fromRGB(90, 94, 104); amountBox.TextColor3 = TXT
	amountBox.Font = GOTHAM_B; amountBox.TextSize = 24; amountBox.TextXAlignment = Enum.TextXAlignment.Left
	amountBox.ClearTextOnFocus = false; amountBox.ZIndex = 22; amountBox.Parent = payCard

	local flip = Instance.new("TextButton")
	flip.Size = UDim2.new(0, 34, 0, 34); flip.Position = UDim2.new(0.5, -17, 0, 124 - 17)
	flip.BackgroundColor3 = BTN; flip.Text = "\u{21C5}"; flip.TextColor3 = ACC; flip.Font = GOTHAM_B; flip.TextSize = 16
	flip.AutoButtonColor = false; flip.BorderSizePixel = 0; flip.ZIndex = 25; flip.Parent = sheet
	corner(flip, 17)
	do local s = Instance.new("UIStroke"); s.Color = BG; s.Thickness = 4; s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border; s.Parent = flip end

	local getCard, getDot, getDotTxt, getCur, getFoot = card(128, "You receive")
	local outLabel = label(getCard, "0", 24, TXT)
	outLabel.Size = UDim2.new(1, -90, 0, 30); outLabel.Position = UDim2.new(0, 12, 0, 30); outLabel.ZIndex = 22
	outLabel.TextTruncate = Enum.TextTruncate.AtEnd

	-- quick amounts
	local quick = {}
	for i, q in ipairs({ { "25%", 0.25 }, { "50%", 0.5 }, { "Max", 1 } }) do
		local b = Instance.new("TextButton")
		b.Size = UDim2.new(1 / 3, -8, 0, 26); b.Position = UDim2.new((i - 1) / 3, 4 + (i == 1 and 6 or i == 3 and -6 or 0), 0, 210)
		b.BackgroundColor3 = BTN; b.Text = q[1]; b.TextColor3 = TXT; b.Font = Enum.Font.GothamMedium; b.TextSize = 11
		b.AutoButtonColor = false; b.BorderSizePixel = 0; b.ZIndex = 21; b.Parent = sheet
		corner(b, 13)
		quick[b] = q[2]
	end

	local rateLine = label(sheet, "", 10, DIMC, Enum.Font.GothamMedium, Enum.TextXAlignment.Center)
	rateLine.Size = UDim2.new(1, -20, 0, 14); rateLine.Position = UDim2.new(0, 10, 0, 246); rateLine.ZIndex = 21

	local go = Instance.new("TextButton")
	go.Size = UDim2.new(1, -20, 0, 42); go.Position = UDim2.new(0, 10, 0, 268)
	go.BackgroundColor3 = ACC; go.Text = "Swap"; go.TextColor3 = Color3.fromRGB(10, 14, 8); go.Font = GOTHAM_B; go.TextSize = 14
	go.AutoButtonColor = false; go.BorderSizePixel = 0; go.ZIndex = 21; go.Parent = sheet
	corner(go, 21)

	local status = label(sheet, "", 10, DIMC, Enum.Font.GothamMedium, Enum.TextXAlignment.Center)
	status.Size = UDim2.new(1, -24, 0, 30); status.Position = UDim2.new(0, 12, 0, 318); status.ZIndex = 21
	status.TextWrapped = true

	local note = label(sheet, "Trade memecoins with ROL at any PC.\nSpend $ around town.", 10, Color3.fromRGB(96, 100, 110), Enum.Font.GothamMedium, Enum.TextXAlignment.Center)
	note.Size = UDim2.new(1, -24, 0, 30); note.Position = UDim2.new(0, 12, 1, -44); note.ZIndex = 21

	local function parse()
		local t = amountBox.Text:gsub("[,%$%s]", "")
		local n = tonumber(t)
		if not n or n ~= n or n <= 0 then return nil end
		return n
	end
	local function setChip(dot, dotTxt, cur, isDollar)
		dot.BackgroundColor3 = isDollar and Color3.fromRGB(236, 190, 96) or ACC
		dotTxt.Text = isDollar and "$" or "R"
		cur.Text = isDollar and "USD" or "ROL"
	end
	local function refresh()
		setChip(payDot, payDotTxt, payCur, fromDollars)
		setChip(getDot, getDotTxt, getCur, not fromDollars)
		payFoot.Text = "Balance " .. (fromDollars and money(dollars) or (rolText(rol) .. " ROL"))
		getFoot.Text = "Balance " .. (fromDollars and (rolText(rol) .. " ROL") or money(dollars))
		rateLine.Text = "1 ROL = " .. money(rate)
		local n = parse()
		if n then
			outLabel.Text = fromDollars and rolText(n / rate) or money(n * rate):sub(2)
			outLabel.TextColor3 = TXT
		else
			outLabel.Text = "0"; outLabel.TextColor3 = Color3.fromRGB(90, 94, 104)
		end
		local have = fromDollars and dollars or rol
		local ok = n and n <= have + 1e-9
		go.BackgroundColor3 = ok and ACC or BTN
		go.TextColor3 = ok and Color3.fromRGB(10, 14, 8) or DIMC
		go.Text = busy and "Swapping..." or (n and not ok) and ("Not enough " .. (fromDollars and "$" or "ROL")) or "Swap"
	end
	local function pull()
		local ok, data = pcall(function() return GameEvents.GetPlayerData:InvokeServer() end)
		if ok and data then
			dollars = data.dollars or dollars
			rol = data.money or rol
			rate = data.rolUsdPrice or rate
		end
		refresh()
	end

	local open = false
	local function show(on)
		if on == open then return end
		open = on
		if on then
			status.Text = ""
			sheet.Visible = true
			sheet.Position = UDim2.new(0, 0, 1, 0)
			TweenService:Create(sheet, TweenInfo.new(0.32, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { Position = UDim2.new(0, 0, 0, 40) }):Play()
			refresh()
			task.spawn(pull)
		else
			amountBox:ReleaseFocus()
			local tw = TweenService:Create(sheet, TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Position = UDim2.new(0, 0, 1, 0) })
			tw:Play()
			tw.Completed:Connect(function() if not open then sheet.Visible = false end end)
		end
	end

	amountBox:GetPropertyChangedSignal("Text"):Connect(function()
		local clean = amountBox.Text:gsub("[^%d%.,]", "")
		if clean ~= amountBox.Text then amountBox.Text = clean return end
		refresh()
	end)
	flip.MouseButton1Click:Connect(function()
		local n = parse()
		fromDollars = not fromDollars
		if n then amountBox.Text = fromDollars and string.format("%.2f", n * rate) or rolText(n / rate) end
		status.Text = ""
		refresh()
	end)
	for b, share in pairs(quick) do
		b.MouseButton1Click:Connect(function()
			local have = fromDollars and dollars or rol
			if have <= 0 then return end
			local v = have * share
			if fromDollars then
				amountBox.Text = string.format("%.2f", math.floor(v * 100) / 100)
			else
				amountBox.Text = share == 1 and tostring(v) or rolText(v)
			end
		end)
	end
	close.MouseButton1Click:Connect(function() show(false) end)
	go.MouseButton1Click:Connect(function()
		if busy then return end
		local n = parse()
		if not n then status.TextColor3 = DIMC; status.Text = "Type an amount first." return end
		local have = fromDollars and dollars or rol
		if n > have + 1e-9 then return end
		n = math.min(n, have)
		busy = true; refresh()
		local dir = fromDollars and "to_rol" or "to_dollars"
		local ok, res = pcall(function() return GameEvents.ConvertCurrency:InvokeServer(dir, n) end)
		busy = false
		if ok and res and res.ok then
			local gotText = fromDollars and (rolText(n / (res.rolUsdPrice or rate)) .. " ROL") or money(n * (res.rolUsdPrice or rate))
			local paidText = fromDollars and money(n) or (rolText(n) .. " ROL")
			dollars = res.dollars or dollars; rol = res.money or rol; rate = res.rolUsdPrice or rate
			status.TextColor3 = GREEN
			status.Text = "Swapped " .. paidText .. " for " .. gotText .. "."
			amountBox.Text = ""
			if _G.bloxfunAfterTrade then pcall(_G.bloxfunAfterTrade) end
		else
			local err = ok and res and res.err or "network"
			if ok and res then dollars = res.dollars or dollars; rol = res.money or rol; rate = res.rolUsdPrice or rate end
			status.TextColor3 = RED
			status.Text = (err == "insufficient_dollars" and "Not enough $.") or (err == "insufficient_rol" and "Not enough ROL.") or "Swap failed. Try again."
		end
		refresh()
	end)

	GameEvents.RolPriceUpdate.OnClientEvent:Connect(function(p)
		if type(p) == "number" and p > 0 then rate = p; if open then refresh() end end
	end)
	GameEvents.UpdateStats.OnClientEvent:Connect(function(m, _, _, d)
		if type(m) == "number" then rol = m end
		if type(d) == "number" then dollars = d end
		if open then refresh() end
	end)
	walletScreen:GetPropertyChangedSignal("Visible"):Connect(function()
		if not walletScreen.Visible then show(false); sheet.Visible = false; open = false end
	end)

	_G.bloxfunWalletSwap = function() show(true) end
	-- open the phone (if needed), go to the wallet and pull the sheet up
	_G.bloxfunOpenPhoneSwap = function(direction)
		if direction == "to_dollars" then fromDollars = false elseif direction == "to_rol" then fromDollars = true end
		local wasOpen = isPhoneOpen
		if not isPhoneOpen then togglePhone() end
		task.delay(wasOpen and 0 or 0.45, function()
			if not isPhoneOpen then return end
			showApp("wallet")
			task.delay(0.15, function() show(true) end)
		end)
	end
end)()

