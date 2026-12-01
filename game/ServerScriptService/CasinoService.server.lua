-- CasinoService (2026-10-17): MONARCH's games, server-authoritative, played with CHIPS (data.chips), never $.
-- CHIPS are a closed, free currency: everyone collects DAILY_CHIPS at the cashier cage once per day; they can't be
-- bought (no Robux, no $, no ROL) and never convert back into anything of value. That keeps the games clear of
-- Roblox's rules on chance games with Robux-bought currency. Player attribute "Chips" mirrors the balance.
--   slots     : 3 weighted reels, ~90% return to player
--   roulette  : European single zero (straight 35:1, red/black/odd/even/low/high 1:1, dozens 2:1)
--   blackjack : 6-deck shoe, dealer stands on all 17s, blackjack pays 3:2, double on the first two cards
-- A game is played from its seat: the prompt (tag "CasinoGame") seats you, CasinoOpen opens the client UI,
-- and every CasinoAction call checks that you're still seated at that game.
local CASINO_ENABLED = true
local DAILY_CHIPS = 10000
local Players = game:GetService("Players")
local CS = game:GetService("CollectionService")
local RS = game:GetService("ReplicatedStorage")
local GameEvents = RS:WaitForChild("GameEvents")
local Action = GameEvents:WaitForChild("CasinoAction")
local Open = GameEvents:WaitForChild("CasinoOpen")
local rng = Random.new()

local function pdata(p) local all = _G.BloxfunPlayerData; return all and all[p.UserId] end
local function pushStats(p, data)
	local rank = _G.RBXfunRankOf and _G.RBXfunRankOf(data) or "Newcomer"
	GameEvents.UpdateStats:FireClient(p, data.money, data.points, rank, data.dollars)
end
local function notify(p, t) GameEvents.Notification:FireClient(p, t, Color3.fromRGB(150, 156, 166)) end

-- which game model a player is seated at
local function seatedGame(p)
	local hum = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
	local seat = hum and hum.SeatPart
	if not seat then return nil end
	local m = seat:FindFirstAncestorOfClass("Model")
	while m and not m:GetAttribute("Game") do m = m.Parent and m.Parent:FindFirstAncestorOfClass("Model") end
	return m
end

-- prompts: sit the player at a free seat of that game, then open the UI
local function hookPrompt(pr)
	pr.Triggered:Connect(function(p)
		local model = pr:FindFirstAncestorOfClass("Model")
		while model and not model:GetAttribute("Game") do model = model.Parent and model.Parent:FindFirstAncestorOfClass("Model") end
		local hum = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
		if not model or not hum or hum.Health <= 0 then return end
		if hum.SeatPart and hum.SeatPart:IsDescendantOf(model) then Open:FireClient(p, model:GetAttribute("Game"), model) return end
		local best, bestD
		for _, s in ipairs(model:GetDescendants()) do
			if s:IsA("Seat") and not s.Occupant then
				local d = (s.Position - hum.RootPart.Position).Magnitude
				if not bestD or d < bestD then best, bestD = s, d end
			end
		end
		if not best then notify(p, "Every seat is taken") return end
		best:Sit(hum)
		task.wait(0.2)
		Open:FireClient(p, model:GetAttribute("Game"), model)
	end)
end
for _, pr in ipairs(CS:GetTagged("CasinoGame")) do hookPrompt(pr) end
CS:GetInstanceAddedSignal("CasinoGame"):Connect(hookPrompt)

-- chip helpers (chips only; $ is never touched by the casino)
local function syncChips(p, data) p:SetAttribute("Chips", math.floor(data.chips or 0)) end
local function take(p, data, amount)
	if (data.chips or 0) < amount then return false end
	data.chips -= amount
	syncChips(p, data)
	return true
end
local function pay(p, data, amount)
	if amount > 0 then data.chips = (data.chips or 0) + amount end
	syncChips(p, data)
end
local function today() return os.date("!%Y-%m-%d") end
local function claimDaily(p, data)
	if data.chipsDay == today() then return false end
	data.chipsDay = today()
	data.chips = (data.chips or 0) + DAILY_CHIPS
	syncChips(p, data)
	return true
end
-- cashier cage prompt: collect the day's free chips
local function hookCashier(pr)
	pr.Triggered:Connect(function(p)
		local data = pdata(p)
		if not data then return end
		if claimDaily(p, data) then
			GameEvents.Notification:FireClient(p, "Collected 10,000 chips", Color3.fromRGB(214, 176, 104))
			Open:FireClient(p, "chips", nil)
		else
			notify(p, "Your chips for today are collected. Come back tomorrow")
		end
	end)
end
for _, pr in ipairs(CS:GetTagged("CasinoCashier")) do hookCashier(pr) end
CS:GetInstanceAddedSignal("CasinoCashier"):Connect(hookCashier)
local function watchPlayer(p)
	task.spawn(function()
		for _ = 1, 30 do local data = pdata(p); if data then syncChips(p, data) return end task.wait(1) end
	end)
end
Players.PlayerAdded:Connect(watchPlayer)
for _, p in ipairs(Players:GetPlayers()) do watchPlayer(p) end

-- ======================================================================= slots
local SLOT_BETS = { [100] = true, [500] = true, [1000] = true, [5000] = true, [25000] = true }
local SYMBOLS = { { "cherry", 6 }, { "bell", 5 }, { "bar", 5 }, { "bar2", 4 }, { "coin", 3 }, { "diamond", 2 }, { "seven", 1 } }
local TOTAL_W = 0; for _, s in ipairs(SYMBOLS) do TOTAL_W += s[2] end
local TRIPLE = { cherry = 5, bell = 10, bar = 12, bar2 = 20, coin = 40, diamond = 80, seven = 250 }
local function reel()
	local r = rng:NextNumber() * TOTAL_W
	for _, s in ipairs(SYMBOLS) do r -= s[2]; if r <= 0 then return s[1] end end
	return "cherry"
end
local function slotPayout(a, b, c)
	if a == b and b == c then return TRIPLE[a] end
	local cherries = (a == "cherry" and 1 or 0) + (b == "cherry" and 1 or 0) + (c == "cherry" and 1 or 0)
	if cherries == 2 then return 2 end
	local function isBar(x) return x == "bar" or x == "bar2" end
	if isBar(a) and isBar(b) and isBar(c) then return 5 end
	if cherries == 1 then return 0.25 end
	return 0
end

-- ======================================================================= roulette
local RED = {}
for _, n in ipairs({ 1, 3, 5, 7, 9, 12, 14, 16, 18, 19, 21, 23, 25, 27, 30, 32, 34, 36 }) do RED[n] = true end
local function rouleWins(key, n)
	if key:sub(1, 1) == "n" then return tonumber(key:sub(2)) == n, 35 end
	if n == 0 then return false, 0 end
	if key == "red" then return RED[n] == true, 1 end
	if key == "black" then return not RED[n], 1 end
	if key == "odd" then return n % 2 == 1, 1 end
	if key == "even" then return n % 2 == 0, 1 end
	if key == "low" then return n <= 18, 1 end
	if key == "high" then return n >= 19, 1 end
	if key == "d1" then return n <= 12, 2 end
	if key == "d2" then return n >= 13 and n <= 24, 2 end
	if key == "d3" then return n >= 25, 2 end
	return false, 0
end
local spinning = {}   -- [model] = true while the wheel turns

-- ======================================================================= blackjack
local tables = {}     -- [player] = { shoe, hand, dealer, bet, done }
local function newShoe()
	local shoe = {}
	for _ = 1, 6 do for s = 1, 4 do for r = 1, 13 do table.insert(shoe, { r = r, s = s }) end end end
	for i = #shoe, 2, -1 do local j = rng:NextInteger(1, i); shoe[i], shoe[j] = shoe[j], shoe[i] end
	return shoe
end
local function draw(t)
	if #t.shoe < 20 then t.shoe = newShoe() end
	return table.remove(t.shoe)
end
local function total(hand)
	local sum, aces = 0, 0
	for _, c in ipairs(hand) do
		local v = c.r >= 10 and 10 or c.r
		if c.r == 1 then aces += 1; v = 11 end
		sum += v
	end
	while sum > 21 and aces > 0 do sum -= 10; aces -= 1 end
	return sum
end
local function bjView(t, reveal)
	local dealer = {}
	for i, c in ipairs(t.dealer) do dealer[i] = (reveal or i == 1) and c or { r = 0, s = 0 } end
	return { hand = t.hand, dealer = dealer, total = total(t.hand), dealerTotal = reveal and total(t.dealer) or nil, bet = t.bet, done = t.done }
end
local function bjSettle(p, data, t)
	-- dealer plays out, then pay
	local pt = total(t.hand)
	local result, payout = "lose", 0
	if pt > 21 then result = "bust"
	else
		while total(t.dealer) < 17 do table.insert(t.dealer, draw(t)) end
		local dt = total(t.dealer)
		if dt > 21 or pt > dt then result = "win"; payout = t.bet * 2
		elseif pt == dt then result = "push"; payout = t.bet end
	end
	t.done = true
	pay(p, data, payout)
	local v = bjView(t, true); v.result = result; v.payout = payout; v.balance = data.chips
	return v
end

-- 3D cards: the table model carries "BJ_<userId>" = JSON { seat = {x, z}, hand, dealer, reveal, result, n }
local HttpService = game:GetService("HttpService")
local function publishBJ(model, p, v)
	local hum = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
	local seat = hum and hum.SeatPart
	if not model or not seat then return end
	local t = tables[p]
	t.n = (t.n or 0) + 1
	model:SetAttribute("BJ_" .. p.UserId, HttpService:JSONEncode({
		seat = { seat.Position.X, seat.Position.Z }, hand = v.hand, dealer = v.dealer, reveal = v.dealerTotal ~= nil,
		result = v.result, n = t.n,
	}))
end
local function clearBJ(p)
	for _, m in ipairs(workspace:GetDescendants()) do
		if m:IsA("Model") and m:GetAttribute("Game") == "blackjack" and m:GetAttribute("BJ_" .. p.UserId) then m:SetAttribute("BJ_" .. p.UserId, nil) end
	end
end

-- ======================================================================= remote
Action.OnServerInvoke = function(p, action, a1, a2)
	local data = pdata(p)
	if not data then return { ok = false, err = "Loading" } end
	if not CASINO_ENABLED then return { ok = false, err = "The casino is closed" } end
	local model = seatedGame(p)
	local kind = model and model:GetAttribute("Game")
	if action == "state" then syncChips(p, data); return { ok = true, balance = data.chips or 0, canClaim = data.chipsDay ~= today() } end

	if action == "spin" then
		if kind ~= "slots" then return { ok = false, err = "Sit at a machine" } end
		local bet = tonumber(a1)
		if not SLOT_BETS[bet] then return { ok = false, err = "Invalid bet" } end
		if not take(p, data, bet) then return { ok = false, err = "Not enough chips" } end
		local r = { reel(), reel(), reel() }
		local win = math.floor(bet * slotPayout(r[1], r[2], r[3]) + 0.5)
		pay(p, data, win)
		model:SetAttribute("Reels", table.concat(r, ","))
		model:SetAttribute("SpinAt", os.clock())
		return { ok = true, reels = r, win = win, balance = data.chips }
	end

	if action == "roulette" then
		if kind ~= "roulette" then return { ok = false, err = "Sit at the table" } end
		if spinning[model] then return { ok = false, err = "The wheel is turning" } end
		if type(a1) ~= "table" then return { ok = false, err = "No bets" } end
		local bets, sum = {}, 0
		for key, amt in pairs(a1) do
			amt = tonumber(amt)
			if type(key) == "string" and amt and amt >= 100 and amt == math.floor(amt) and (key:match("^n%d+$") or key:match("^[a-z]+%d?$")) then
				bets[key] = amt; sum += amt
			end
		end
		if sum <= 0 then return { ok = false, err = "No bets" } end
		if sum > 100000 then return { ok = false, err = "Table limit is $100,000" } end
		if not take(p, data, sum) then return { ok = false, err = "Not enough chips" } end
		local n = rng:NextInteger(0, 36)
		local win = 0
		for key, amt in pairs(bets) do
			local ok, mult = rouleWins(key, n)
			if ok then win += amt * (mult + 1) end
		end
		spinning[model] = true
		model:SetAttribute("Result", n)
		model:SetAttribute("SpinAt", workspace:GetServerTimeNow())
		task.delay(5.5, function() spinning[model] = nil; pay(p, data, win) end)   -- paid when the ball lands
		return { ok = true, number = n, red = RED[n] == true, win = win, balance = (data.chips or 0) + win }
	end

	if action:sub(1, 3) == "bj_" then
		local v = (function()
		if kind ~= "blackjack" then return { ok = false, err = "Sit at the table" } end
		local t = tables[p]
		if action == "bj_deal" then
			if t and not t.done then return { ok = false, err = "Finish this hand first" } end
			local bet = tonumber(a1)
			if not bet or bet < 100 or bet > 50000 or bet ~= math.floor(bet) then return { ok = false, err = "Bets are $100 to $50,000" } end
			if not take(p, data, bet) then return { ok = false, err = "Not enough chips" } end
			t = { shoe = t and t.shoe or newShoe(), bet = bet, done = false }
			tables[p] = t
			t.hand = { draw(t), draw(t) }; t.dealer = { draw(t), draw(t) }
			if total(t.hand) == 21 then   -- natural
				local dt = total(t.dealer)
				t.done = true
				local payout = dt == 21 and bet or math.floor(bet * 2.5)
				pay(p, data, payout)
				local v = bjView(t, true); v.result = dt == 21 and "push" or "blackjack"; v.payout = payout; v.balance = data.chips; v.ok = true
				return v
			end
			local v = bjView(t, false); v.ok = true; v.balance = data.chips; return v
		end
		if not t or t.done then return { ok = false, err = "Deal a hand first" } end
		if action == "bj_hit" then
			table.insert(t.hand, draw(t))
			if total(t.hand) > 21 then local v = bjSettle(p, data, t); v.ok = true; return v end
			local v = bjView(t, false); v.ok = true; v.balance = data.chips; return v
		elseif action == "bj_stand" then
			local v = bjSettle(p, data, t); v.ok = true; return v
		elseif action == "bj_double" then
			if #t.hand ~= 2 then return { ok = false, err = "Double on your first two cards" } end
			if not take(p, data, t.bet) then return { ok = false, err = "Not enough chips" } end
			t.bet *= 2
			table.insert(t.hand, draw(t))
			local v = bjSettle(p, data, t); v.ok = true; return v
		end
		end)()
		if v and v.ok and v.hand then publishBJ(model, p, v) end
		return v or { ok = false, err = "Unknown action" }
	end
	return { ok = false, err = "Unknown action" }
end

Players.PlayerRemoving:Connect(function(p) tables[p] = nil; clearBJ(p) end)
-- leaving the seat clears your cards from the felt
task.spawn(function()
	while true do
		task.wait(1)
		for p, t in pairs(tables) do
			local m = seatedGame(p)
			if not m or m:GetAttribute("Game") ~= "blackjack" then
				if t.done ~= nil then clearBJ(p) end
				if t.done then tables[p] = { shoe = t.shoe, done = true } end
			end
		end
	end
end)
print("[CasinoService] ready")
