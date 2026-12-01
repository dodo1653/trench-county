-- Trenches (2026-10-22): calls + follows, holder rooms, the sniper, print & merch (ServerScriptService.TrenchLife)
apps.trenches = function()
	local body, w = makeWindow("trenches", "Trenches", IMG.terminal, 940, 610)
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
