-- CasinoTables (ServerScriptService, 2026-10-21): MONARCH's newer games, server-authoritative, CHIPS only (the same
-- free, never-bought, never-cashed-out casino currency as CasinoService: data.chips, player attribute "Chips").
--   baccarat : punto banco from a 6-deck shoe with the real third-card rules; Player 1:1, Banker 0.95:1, Tie 8:1
--              (Player / Banker bets push on a tie)
--   sicbo    : three dice; Small (4-10) 1:1, Big (11-17) 1:1, both lose on any triple; Any Triple 30:1
--   redblack : at the bar; stake once, guess the colour of the next card, every right guess doubles it, cash out any
--              time (10 steps max); a wrong guess loses the stake
--   crash    : one shared round for the whole casino on the wall screen: 9 s to bet, then the multiplier climbs
--              (e^(0.12 t)) until it crashes at a point drawn with a 3 % edge; cash out before it does
-- What the table shows (cards, dice, the card on the bar, the screen) is published as attributes for everyone's client
-- (StarterPlayerScripts.CasinoTablesClient); the prompts (tag "CasinoTable") seat you and open the bet bar.
local Players = game:GetService("Players")
local CS = game:GetService("CollectionService")
local HS = game:GetService("HttpService")
local RS = game:GetService("ReplicatedStorage")
local GameEvents = RS:WaitForChild("GameEvents")
local Remote = GameEvents:FindFirstChild("CasinoTable") or Instance.new("RemoteFunction")
Remote.Name = "CasinoTable"; Remote.Parent = GameEvents
local Open = GameEvents:FindFirstChild("CasinoTableOpen") or Instance.new("RemoteEvent")
Open.Name = "CasinoTableOpen"; Open.Parent = GameEvents

local MIN_BET, MAX_BET = 10, 10000
local function pdata(p) local all = _G.BloxfunPlayerData; return all and all[p.UserId] end
local function chips(p, data) p:SetAttribute("Chips", math.floor(data.chips or 0)) end
local function take(p, data, n)
	if (data.chips or 0) < n then return false end
	data.chips -= n; chips(p, data); return true
end
local function pay(p, data, n) if n > 0 then data.chips = (data.chips or 0) + n; chips(p, data) end end
local function bet(v) v = math.floor(tonumber(v) or 0); if v ~= v or v < 0 then return 0 end; return v end

---------------------------------------------------------------- shoes
local SUITS = { "S", "H", "D", "C" }
local function newShoe(decks)
	local t = {}
	for _ = 1, decks do for _, s in ipairs(SUITS) do for r = 1, 13 do table.insert(t, { r = r, s = s }) end end end
	for i = #t, 2, -1 do local j = math.random(i); t[i], t[j] = t[j], t[i] end
	return t
end
local shoes = {}
local function draw(key)
	local sh = shoes[key]
	if not sh or #sh < 30 then sh = newShoe(6); shoes[key] = sh end
	return table.remove(sh)
end

---------------------------------------------------------------- where everything is
local function gameModel(name)
	local m = workspace:FindFirstChild("World") and workspace.World:FindFirstChild("Monarch")
	if not m then return nil end
	return m:FindFirstChild(name, true)
end
local function seatedAt(p, model)
	local hum = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
	return hum and hum.SeatPart and model and hum.SeatPart:IsDescendantOf(model)
end
local function near(p, part, dist)
	local r = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
	return r and part and (r.Position - part.Position).Magnitude <= dist
end

---------------------------------------------------------------- prompts: seat you (tables) / open the bet bar
local function hook(pr)
	if pr:GetAttribute("Hooked") then return end
	pr:SetAttribute("Hooked", true)
	pr.Triggered:Connect(function(p)
		local kind = pr:GetAttribute("Game")
		local model = pr:FindFirstAncestorOfClass("Model")
		local hum = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
		if not hum or not model then return end
		if kind == "baccarat" or kind == "sicbo" then
			if not seatedAt(p, model) then
				local free
				for _, s in ipairs(model:GetDescendants()) do if s:IsA("Seat") and not s.Occupant then free = s break end end
				if not free then return end
				free:Sit(hum)
			end
		end
		local data = pdata(p); if data then chips(p, data) end
		Open:FireClient(p, kind, model)
	end)
end
for _, pr in ipairs(CS:GetTagged("CasinoTable")) do hook(pr) end
CS:GetInstanceAddedSignal("CasinoTable"):Connect(hook)

---------------------------------------------------------------- baccarat
local function bv(c) return c.r >= 10 and 0 or c.r end
local function btotal(h) local t = 0; for _, c in ipairs(h) do t += bv(c) end; return t % 10 end
local function baccarat(p, data, a)
	local model = gameModel("Baccarat_1")
	if not seatedAt(p, model) then return { ok = false, msg = "Sit at the table" } end
	local bp, bb, bt = bet(a.player), bet(a.banker), bet(a.tie)
	local stake = bp + bb + bt
	if stake < MIN_BET or math.max(bp, bb, bt) > MAX_BET then return { ok = false, msg = "Bet 10 to 10,000" } end
	if not take(p, data, stake) then return { ok = false, msg = "Not enough chips" } end
	local key = "bacc"
	local P, B = { draw(key), draw(key) }, { draw(key), draw(key) }
	local pt, bt0 = btotal(P), btotal(B)
	if pt < 8 and bt0 < 8 then
		local p3
		if pt <= 5 then p3 = draw(key); table.insert(P, p3) end
		local b = btotal(B)
		local drawB
		if not p3 then drawB = b <= 5
		else
			local v = bv(p3)
			drawB = b <= 2 or (b == 3 and v ~= 8) or (b == 4 and v >= 2 and v <= 7) or (b == 5 and v >= 4 and v <= 7) or (b == 6 and (v == 6 or v == 7))
		end
		if drawB then table.insert(B, draw(key)) end
	end
	local fp, fb = btotal(P), btotal(B)
	local outcome = fp > fb and "player" or fb > fp and "banker" or "tie"
	local back = 0
	if outcome == "player" then back = bp * 2
	elseif outcome == "banker" then back = math.floor(bb * 1.95)
	else back = bt * 9 + bp + bb end
	pay(p, data, back)
	model:SetAttribute("Deal", HS:JSONEncode({ p = P, b = B, pt = fp, bt = fb, o = outcome, n = os.clock(), u = p.UserId }))
	return { ok = true, player = P, banker = B, pt = fp, bt = fb, outcome = outcome, won = back - stake, balance = data.chips }
end

---------------------------------------------------------------- sic bo
local function sicbo(p, data, a)
	local model = gameModel("SicBo_1")
	if not seatedAt(p, model) then return { ok = false, msg = "Sit at the table" } end
	local bs, bg, btr = bet(a.small), bet(a.big), bet(a.triple)
	local stake = bs + bg + btr
	if stake < MIN_BET or math.max(bs, bg, btr) > MAX_BET then return { ok = false, msg = "Bet 10 to 10,000" } end
	if not take(p, data, stake) then return { ok = false, msg = "Not enough chips" } end
	local d = { math.random(6), math.random(6), math.random(6) }
	local sum = d[1] + d[2] + d[3]
	local triple = d[1] == d[2] and d[2] == d[3]
	local back = 0
	if not triple and sum <= 10 then back += bs * 2 end
	if not triple and sum >= 11 then back += bg * 2 end
	if triple then back += btr * 31 end
	pay(p, data, back)
	model:SetAttribute("Roll", HS:JSONEncode({ d = d, n = os.clock(), u = p.UserId }))
	return { ok = true, dice = d, sum = sum, triple = triple, won = back - stake, balance = data.chips }
end

---------------------------------------------------------------- red or black (bar)
local ladders = {}   -- [player] = { stake, step }
local function rbModel() return gameModel("RedBlack_1") end
local function redblack(p, data, a)
	local model = rbModel()
	local spot = model and model:FindFirstChild("CardSpot")
	if not near(p, spot, 9) then ladders[p] = nil; return { ok = false, msg = "Stand at the bar" } end
	local L = ladders[p]
	if a.action == "rb_start" then
		if L then return { ok = false, msg = "Finish this run first" } end
		local s = bet(a.bet)
		if s < MIN_BET or s > MAX_BET then return { ok = false, msg = "Bet 10 to 10,000" } end
		if not take(p, data, s) then return { ok = false, msg = "Not enough chips" } end
		ladders[p] = { stake = s, step = 0 }
		return { ok = true, stake = s, step = 0, balance = data.chips }
	elseif a.action == "rb_guess" then
		if not L then return { ok = false, msg = "Place a bet first" } end
		local c = draw("rb")
		local red = c.s == "H" or c.s == "D"
		local right = (a.colour == "red") == red
		model:SetAttribute("Card", HS:JSONEncode({ c = c, n = os.clock(), u = p.UserId }))
		if right then
			L.stake *= 2; L.step += 1
			if L.step >= 10 then pay(p, data, L.stake); ladders[p] = nil; return { ok = true, card = c, right = true, done = true, won = L.stake, balance = data.chips } end
			return { ok = true, card = c, right = true, stake = L.stake, step = L.step, balance = data.chips }
		end
		ladders[p] = nil
		return { ok = true, card = c, right = false, done = true, balance = data.chips }
	elseif a.action == "rb_cash" then
		if not L or L.step == 0 then return { ok = false, msg = "Win a guess first" } end
		pay(p, data, L.stake); ladders[p] = nil
		return { ok = true, cashed = L.stake, balance = data.chips }
	end
	return { ok = false }
end

---------------------------------------------------------------- crash (one shared round)
local K = 0.12
local round = { phase = "bet", bets = {}, start = 0, crashAt = 1 }
local history = {}
local function crashModel() return gameModel("Crash_1") end
local function now() return workspace:GetServerTimeNow() end
local function multAt(t) return math.floor(math.exp(K * math.max(t, 0)) * 100) / 100 end
task.spawn(function()
	while true do
		local m = crashModel()
		if m then
			round = { phase = "bet", bets = {}, start = 0, crashAt = 1 }
			m:SetAttribute("Phase", "bet"); m:SetAttribute("BetUntil", now() + 9); m:SetAttribute("Players", 0)
			task.wait(9)
			local u = math.random()
			round.crashAt = math.clamp(math.floor(0.97 / (1 - u) * 100) / 100, 1, 50)
			round.phase = "run"; round.start = now()
			m:SetAttribute("Start", round.start); m:SetAttribute("Phase", "run")
			while true do
				local mu = multAt(now() - round.start)
				if mu >= round.crashAt then break end
				task.wait(0.05)
			end
			round.phase = "crashed"
			m:SetAttribute("CrashAt", round.crashAt); m:SetAttribute("Phase", "crashed")
			table.insert(history, 1, round.crashAt); if #history > 8 then table.remove(history) end
			m:SetAttribute("History", HS:JSONEncode(history))
			task.wait(4)
		else
			task.wait(5)
		end
	end
end)
local function crash(p, data, a)
	local m = crashModel()
	if not near(p, m and m:FindFirstChild("Screen"), 40) then return { ok = false, msg = "Watch the screen to play" } end
	if a.action == "crash_bet" then
		if round.phase ~= "bet" then return { ok = false, msg = "Next round soon" } end
		if round.bets[p] then return { ok = false, msg = "Already in" } end
		local s = bet(a.bet)
		if s < MIN_BET or s > MAX_BET then return { ok = false, msg = "Bet 10 to 10,000" } end
		if not take(p, data, s) then return { ok = false, msg = "Not enough chips" } end
		round.bets[p] = { stake = s }
		local n = 0; for _ in pairs(round.bets) do n += 1 end
		m:SetAttribute("Players", n)
		return { ok = true, stake = s, balance = data.chips }
	elseif a.action == "crash_cash" then
		local b = round.bets[p]
		if round.phase ~= "run" or not b or b.out then return { ok = false } end
		local mu = multAt(now() - round.start)
		if mu >= round.crashAt then return { ok = false, msg = "Crashed" } end
		b.out = mu
		local back = math.floor(b.stake * mu)
		pay(p, data, back)
		return { ok = true, mult = mu, won = back - b.stake, balance = data.chips }
	end
	return { ok = false }
end

---------------------------------------------------------------- remote
Remote.OnServerInvoke = function(p, a)
	if type(a) ~= "table" then return { ok = false } end
	local data = pdata(p)
	if not data then return { ok = false, msg = "Loading" } end
	if a.action == "state" then chips(p, data); return { ok = true, balance = data.chips or 0 } end
	if a.action == "baccarat" then return baccarat(p, data, a) end
	if a.action == "sicbo" then return sicbo(p, data, a) end
	if a.action and a.action:sub(1, 3) == "rb_" then return redblack(p, data, a) end
	if a.action and a.action:sub(1, 6) == "crash_" then return crash(p, data, a) end
	return { ok = false }
end
Players.PlayerRemoving:Connect(function(p) ladders[p] = nil; round.bets[p] = nil end)
print("[CasinoTables] ready")
