-- ServerScriptService.RealCoins (2026-10-22, user: "every new pump.fun launch shown in our game"; "censor the names and use
-- random images").
-- Real pump.fun launches and their real price action, from our relay (rbxfun-assets/../trench-relay, see its README):
--   * the relay watches every launch and reads each coin's bonding curve on Solana; we poll GET <RelayUrl>/v1/feed
--   * a real coin becomes an ordinary entry in Server's `tokens` (same curve maths: on-chain vSol / vTok map 1:1 onto
--     BondingCurve's 30 + realSol / 1.073B - tokensSold), so Pulse, the coin page, charts, the phone and the PCs show it
--     with no client changes. Trading stays simulated ROL: a paper trade moves the price here for a moment and the next
--     feed update puts it back on the chain's price
--   * names go through Roblox's text filter (anything masked -> a made-up name), ASCII only; the image is a CoinHead from
--     a seed hashed from the mint, so every server shows the same head. No contract address, no links, launcher "anon"
--   * never saved with the game's own coins (Server persistToken skips `token.real`), no bots, no creator fees
--   * a player's real positions remember the mint (data.realMints[key] = { m = mint, n = name }); on join the coin is
--     brought back from the relay (/v1/coin), so holdings survive leaving and the relay restarting
-- Settings are attributes on this script: RelayUrl (empty = off), RealNames (false = every coin gets a made-up name),
-- MaxCoins (how many real coins Pulse carries at once, besides the ones players hold).
local Players = game:GetService("Players")
local HttpService = game:GetService("HttpService")
local TextService = game:GetService("TextService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local BondingCurve = require(ReplicatedStorage:WaitForChild("BondingCurve"))
local GameEvents = ReplicatedStorage:WaitForChild("GameEvents")

local function setting(name, default)
	local v = script:GetAttribute(name)
	if v == nil then return default end
	return v
end
if script:GetAttribute("RelayUrl") == nil then script:SetAttribute("RelayUrl", "") end
if script:GetAttribute("RealNames") == nil then script:SetAttribute("RealNames", true) end
if script:GetAttribute("MaxCoins") == nil then script:SetAttribute("MaxCoins", 36) end
if script:GetAttribute("ShowCA") == nil then script:SetAttribute("ShowCA", true) end   -- the real contract address on Pulse (user 2026-10-22)

-- the official coin (2026-10-24, user: "$TC" / "Trench County", not launched yet): HomeMint = its real contract address
-- (empty until launch day). Studio only: HomePreview = "auto" (the busiest live coin) or a mint dresses a live coin up as
-- the official one to see how it looks, with the CA hidden. The home coin keeps its own ticker / name (no text filter),
-- the launch image (CoinHead.HOME_SEED), is never pruned, and its key is published as ReplicatedStorage.HomeSymbol.
if script:GetAttribute("HomeMint") == nil then script:SetAttribute("HomeMint", "") end
if script:GetAttribute("HomeTicker") == nil then script:SetAttribute("HomeTicker", "TC") end
if script:GetAttribute("HomeName") == nil then script:SetAttribute("HomeName", "Trench County") end
if game:GetService("RunService"):IsStudio() and script:GetAttribute("HomePreview") == nil then script:SetAttribute("HomePreview", "") end

local api
repeat api = _G.RBXMarketApi; if not api then task.wait(0.5) end until api
local tokens = api.tokens

local INV = { "\u{200B}", "\u{2060}" }   -- zero-width in every UI font (Server's LaunchCoin uses the same marks)
local byMint = {}                       -- mint -> key in `tokens`
local seq, relayNow = 0, 0

local function url() return (tostring(setting("RelayUrl", "")):gsub("/+$", "")) end
local function get(path)
	local base = url()
	if base == "" then return nil end
	local ok, body = pcall(function() return HttpService:GetAsync(base .. path, true) end)
	if not ok then return nil end
	local ok2, d = pcall(function() return HttpService:JSONDecode(body) end)
	return ok2 and d or nil
end

-- ------------------------------------------------------------------ names and keys
local function hash(s, salt)
	local h = 5381 + (salt or 0)
	for i = 1, #s do h = (h * 33 + string.byte(s, i)) % 2147483647 end
	return h
end
local ADJ = { "Velvet", "Quiet", "Copper", "Lucky", "Rainy", "Midnight", "Paper", "Golden", "Lazy", "Brave", "Foggy", "Sleepy",
	"Wild", "Silver", "Tiny", "Cosmic", "Dusty", "Neon", "Salty", "Frozen", "Crimson", "Mellow", "Rusty", "Hollow" }
local NOUN = { "Otter", "Pigeon", "Toad", "Moth", "Badger", "Comet", "Lantern", "Raven", "Pebble", "Walrus", "Gecko", "Ferret",
	"Biscuit", "Cactus", "Marble", "Owl", "Kettle", "Goblin", "Puffin", "Turnip", "Hamster", "Anchor", "Beetle", "Mole" }
local function madeUp(mint)
	local h = hash(mint, 7)
	local a, n = ADJ[h % #ADJ + 1], NOUN[(h // #ADJ) % #NOUN + 1]
	return a .. " " .. n, n:upper():sub(1, 6)
end
local function ascii(s, maxLen)
	s = tostring(s or ""):gsub("[^\32-\126]", ""):gsub("%s+", " "):gsub("^%s+", ""):gsub("%s+$", "")
	return s:sub(1, maxLen)
end
local filterCache = {}   -- raw text -> filtered text (false = could not filter yet)
local function filtered(text)
	if text == "" then return "" end
	local hit = filterCache[text]
	if hit then return hit end
	local p = Players:GetPlayers()[1]
	if not p then return nil end
	local ok, out = pcall(function()
		return TextService:FilterStringAsync(text, p.UserId, Enum.TextFilterContext.PublicChat):GetNonChatStringForBroadcastAsync()
	end)
	if not ok or type(out) ~= "string" then return nil end
	filterCache[text] = out
	return out
end
-- Roblox's filter lets single crude words through in tickers ("CUMCHI" did on 2026-10-22): a name or ticker with a word
-- that STARTS with one of these gets a made-up name (word starts only, so "accumulate", "skill", "document" pass)
local BLOCK = { "cum", "sex", "porn", "nude", "nsfw", "rape", "nazi", "hitler", "nigg", "fag", "retard", "penis", "dick", "cock",
	"pussy", "boob", "tits", "slut", "whore", "fuck", "shit", "bitch", "cunt", "kkk", "pedo", "hentai", "onlyfans", "milf", "horny",
	"cocaine", "suicide", "isis", "terroris" }
local function crude(s)
	for word in string.lower(s or ""):gmatch("%a+") do
		for _, w in ipairs(BLOCK) do if word:sub(1, #w) == w then return true end end
	end
	return false
end
-- returns name, ticker (nil while the filter can't run: no players here yet)
local function cleanNames(c)
	local fakeName, fakeTicker = madeUp(c.id)
	if not setting("RealNames", true) then return fakeName, fakeTicker end
	local name, ticker = ascii(c.n, 32), ascii(c.s, 10):upper():gsub("[^%w]", "")
	if name == "" or ticker == "" or crude(name) or crude(ticker) then return fakeName, fakeTicker end
	local fn, ft = filtered(name), filtered(ticker)
	if fn == nil or ft == nil then return nil end
	if fn:find("#") or ft:find("#") then return fakeName, fakeTicker end
	return fn, ft
end
-- a key nobody uses: the ticker plus a zero-width tag hashed from the mint (same in every server)
local function keyFor(ticker, mint)
	for salt = 0, 9 do
		local h, tag = hash(mint, salt * 101), ""
		for _ = 1, 14 do tag ..= INV[h % 2 + 1]; h //= 2 end
		local key = ticker .. tag
		local t = tokens[key]
		if (not t and not api.knownTokenSymbols[key]) or (t and t.real and t.real.mint == mint) then return key end
	end
	return nil
end

-- ------------------------------------------------------------------ state
local function applyState(t, c)
	-- holders (2026-10-24, user: most live coins showed 0): the relay counts the coin's real holders on Solana (feed `h`);
	-- players here who hold it on paper are added on top
	if tonumber(c.h) then
		local here = 0
		for _, amt in pairs(t.holders or {}) do if amt and amt > 0 then here += 1 end end
		t.holderCount = math.max(0, math.floor(tonumber(c.h))) + here
	end
	if c.g then
		if t.phase ~= "migrated" then t.phase = "migrated"; t.graduatedAt = os.time() end
		t.realSol = BondingCurve.GRADUATION_TARGET
		t.tokensSold = BondingCurve.BONDING_SUPPLY
		t.lpTokens = BondingCurve.LP_TOKEN_RESERVE
		t.lpSol = (c.mc / 1e9) * t.lpTokens
	else
		t.phase = "curve"
		t.realSol = math.max(0, (c.v or 30) - BondingCurve.VIRTUAL_SOL)
		t.tokensSold = math.max(0, BondingCurve.VIRTUAL_TOKENS - (c.k or BondingCurve.VIRTUAL_TOKENS))
	end
end
-- real trades and safety stats (2026-10-24, user: "showcase that real tech is working"). From the relay, all read on Solana:
--   * tr: the coin's real buys / sells ({ ms, 1 = buy, sol, wallet or "" }), read off the bonding curve every 2 s (per wallet
--     when the relay has a PumpPortal key) -> the coin page's Trades tab, marked `chain` (userId 0, never a player)
--   * de: the dev's buys / sells -> t.devEvents (the chart's DB / DS tags)
--   * dp / ds / t10: the dev's bag as % of the supply, whether the dev sold half or more, the top 10 wallets' share
local function applyChain(t, c)
	if c.dp ~= nil then t.real.dp = tonumber(c.dp) end
	if c.ds ~= nil then t.real.ds = c.ds == 1 end
	if c.t10 ~= nil then t.real.t10 = tonumber(c.t10) end
	-- the dev's own buys / sells (DB / DS on the chart, like pump.fun's): { ms, 1 = buy, sol } from the dev's token account
	if type(c.de) == "table" and #c.de > 0 then   -- an empty list (a coin the relay picked up again later) keeps what we have
		local ev = {}
		for _, x in ipairs(c.de) do
			if type(x) == "table" and tonumber(x[1]) then
				table.insert(ev, { t = math.floor(x[1] / 1000), side = x[2] == 1 and "buy" or "sell", sol = tonumber(x[3]) or 0 })
			end
		end
		t.devEvents = ev
	end
	if type(c.tr) ~= "table" or #c.tr == 0 then return end
	t.recentTrades = t.recentTrades or {}
	local lastTr = t.real.lastTr or 0
	for _, x in ipairs(c.tr) do
		local ms = type(x) == "table" and tonumber(x[1]) or 0
		if ms > lastTr then
			lastTr = ms
			local w = type(x[4]) == "string" and x[4] ~= "" and x[4] or "on-chain"
			table.insert(t.recentTrades, 1, { userId = 0, userName = w, side = x[2] == 1 and "buy" or "sell", sol = tonumber(x[3]) or 0,
				time = math.floor(ms / 1000), chain = true })
		end
	end
	while #t.recentTrades > 30 do table.remove(t.recentTrades) end
	t.real.lastTr = lastTr
end
-- history from the relay's ticks ({ ms, mcSol, realSol }) as 1 s and 1 m candles
local function seedCandles(t, ticks)
	t.candles, t.candles1m, t.priceHistory = {}, {}, {}
	local function put(list, bucket, p, v, cap)
		local last = list[#list]
		if last and last.t == bucket then
			last.c = p; last.h = math.max(last.h, p); last.l = math.min(last.l, p); last.v += v
		else
			local o = last and last.c or p
			table.insert(list, { t = bucket, o = o, h = math.max(o, p), l = math.min(o, p), c = p, v = v })
			while #list > cap do table.remove(list, 1) end
		end
	end
	local prevR
	for _, k in ipairs(ticks or {}) do
		local sec, p = math.floor(k[1] / 1000), k[2] / 1e9
		local v = prevR and math.abs(k[3] - prevR) or 0
		prevR = k[3]
		put(t.candles, sec, p, v, api.candleHistory)
		put(t.candles1m, sec - sec % 60, p, v, api.candle1mHistory)
		table.insert(t.priceHistory, p)
	end
	while #t.priceHistory > 30 do table.remove(t.priceHistory, 1) end
	if #t.priceHistory == 0 then table.insert(t.priceHistory, api.tokenPrice(t)) end
end

-- real chart history (2026-10-23, user: proper chart history on live coins): the relay's /v1/history serves the coin's own
-- pump.fun candles (1 m since launch, the latest 1 s bars), loaded once when the coin appears here. Bars the relay ticks
-- or paper trades added after the history's last bar are kept on top.
local histQueue, histBusy = {}, 0
local function mergeHist(list, rows, cap)
	local out, lastT = {}, 0
	for _, k in ipairs(rows) do
		if type(k) == "table" and tonumber(k[1]) and tonumber(k[5]) and k[1] > lastT then
			table.insert(out, { t = k[1], o = k[2], h = k[3], l = k[4], c = k[5], v = k[6] or 0 })
			lastT = k[1]
		end
	end
	for _, c in ipairs(list or {}) do if c.t > lastT then table.insert(out, c) end end
	if #out > cap then out = table.move(out, #out - cap + 1, #out, 1, {}) end
	return out
end
local function loadHistory(t)
	local d = get("/v1/history?mint=" .. HttpService:UrlEncode(t.real.mint))
	if not d or type(d.m1) ~= "table" or tokens[t.symbol] ~= t then return false end
	if #d.m1 > 0 then t.candles1m = mergeHist(t.candles1m, d.m1, api.candle1mHistory) end
	if type(d.s1) == "table" and #d.s1 > 0 then t.candles = mergeHist(t.candles, d.s1, api.candleHistory) end
	local ph = {}
	for i = math.max(1, #t.candles - 29), #t.candles do table.insert(ph, t.candles[i].c) end
	if #ph > 0 then t.priceHistory = ph end
	t.real.hist = true
	return true
end
local function queueHistory(t) if not t.real.hist then histQueue[t] = true end end
local function pumpHistory()
	for t in pairs(histQueue) do
		if histBusy >= 3 then return end
		histQueue[t] = nil
		if tokens[t.symbol] == t and not t.real.hist then
			histBusy += 1
			task.spawn(function()
				local ok, done = pcall(loadHistory, t)
				histBusy -= 1
				if not (ok and done) then t.real.histTries = (t.real.histTries or 0) + 1; if t.real.histTries < 3 then histQueue[t] = true end end
			end)
		end
	end
end

local CoinHead = require(ReplicatedStorage:WaitForChild("CoinHead"))
local previewMint = nil   -- HomePreview "auto": the live coin picked to stand in
local function homeMint()
	local m = tostring(setting("HomeMint", ""))
	if m ~= "" then return m, false end
	if game:GetService("RunService"):IsStudio() then
		local p = tostring(setting("HomePreview", ""))
		if p == "auto" then return previewMint, true end
		if p ~= "" then return p, true end
	end
	return nil, false
end
local function isHome(mint) local m = homeMint(); return m ~= nil and mint == m end

local function create(c, key, name)
	local seed = hash(c.id, 3) % 2147483000 + 1
	if seed >= 2147479552 then seed -= 8192 end   -- stay clear of CoinHead's reserved picker range
	local home, preview = isHome(c.id), select(2, homeMint())
	if home then seed = CoinHead.HOME_SEED; name = tostring(setting("HomeName", "Trench County")) end
	local t = api.newToken({
		symbol = key, ca = (home and preview) and "" or (setting("ShowCA", true) and c.id or ""), name = name, launcher = nil,
		launcherName = home and "Trench County" or "anon",
		launchedAt = math.floor((c.t or os.time() * 1000) / 1000),
		iconSeed = seed, iconHue = (seed * 137) % 360, iconHue2 = (seed * 73 + 180) % 360, tweet = "",
	})
	t.real = { mint = c.id, r = c.r or 0, home = home or nil }
	if home then ReplicatedStorage:SetAttribute("HomeSymbol", key) end
	applyState(t, c)
	applyChain(t, c)
	seedCandles(t, c.ticks)
	local lt = c.ticks and c.ticks[#c.ticks]
	t.real.lastTick = lt and lt[1] or 0
	tokens[key] = t
	byMint[c.id] = key
	queueHistory(t)
	return t
end

-- a candle at a given second (2026-10-22, user: the 1s chart of live coins looked like a slower timeframe). Every price tick the
-- relay recorded becomes its own point at its own second, instead of one candle per poll stamped with the arrival time.
-- A point older than the last candle (a player's paper trade got in first) folds into that candle.
local function putCandle(list, bucket, p, v, cap)
	local last = list[#list]
	if last and last.t >= bucket then
		last.c = p
		if p > last.h then last.h = p end
		if p < last.l then last.l = p end
		last.v = (last.v or 0) + v
		return last, false
	end
	local o = last and last.c or p
	local cdl = { t = bucket, o = o, h = math.max(o, p), l = math.min(o, p), c = p, v = v }
	table.insert(list, cdl)
	while #list > cap do table.remove(list, 1) end
	return cdl, true
end
local function update(t, c)
	applyState(t, c)
	applyChain(t, c)
	local lastT, prevR = t.real.lastTick or 0, t.real.r or 0
	for _, k in ipairs(c.ticks or {}) do
		if k[1] > lastT then
			local sec, p, r = math.floor(k[1] / 1000), k[2] / 1e9, k[3]
			local vol = math.abs(r - prevR)
			prevR = r
			local cdl, isNew = putCandle(t.candles, sec, p, vol, api.candleHistory)
			t.candles1m = t.candles1m or {}
			putCandle(t.candles1m, sec - sec % 60, p, vol, api.candle1mHistory)
			GameEvents.CandleUpdate:FireAllClients(t.symbol, cdl, isNew)
			table.insert(t.priceHistory, p)
			while #t.priceHistory > 30 do table.remove(t.priceHistory, 1) end
			t.volume24h += vol
			t.volumeAllTime += vol
			lastT = k[1]
		end
	end
	t.real.lastTick, t.real.r = lastT, prevR
end

local function heldHere(t)
	for _, amt in pairs(t.holders) do if amt and amt > 0 then return true end end
	return false
end

-- Pulse carries the newest launches, the furthest along the curve and the latest graduates; coins someone here holds stay
local function prune()
	local curve, grads, n = {}, {}, 0
	for key, t in pairs(tokens) do
		if t.real then
			n += 1
			if t.phase == "curve" then table.insert(curve, t) else table.insert(grads, t) end
		end
	end
	local max = tonumber(setting("MaxCoins", 36)) or 36
	if n <= max then return false end
	local keep = {}
	table.sort(curve, function(a, b) return a.launchedAt > b.launchedAt end)
	for i = 1, math.min(#curve, math.floor(max * 0.4)) do keep[curve[i]] = true end
	table.sort(curve, function(a, b) return a.realSol > b.realSol end)
	for i = 1, math.min(#curve, math.floor(max * 0.35)) do keep[curve[i]] = true end
	table.sort(grads, function(a, b) return (a.graduatedAt or 0) > (b.graduatedAt or 0) end)
	for i = 1, math.min(#grads, math.floor(max * 0.25)) do keep[grads[i]] = true end
	local removed = false
	for key, t in pairs(tokens) do
		if t.real and not keep[t] and not heldHere(t) and not t.real.home then
			tokens[key] = nil
			byMint[t.real.mint] = nil
			removed = true
		end
	end
	return removed
end

-- ------------------------------------------------------------------ positions survive leaving
local function moveKey(data, from, to)
	for _, map in ipairs({ data.portfolio, data.costBasis, data.exitBasis, data.exitTokens }) do
		if map and map[from] then map[to] = (map[to] or 0) + map[from]; map[from] = nil end
	end
	data.realMints[to] = data.realMints[from]; data.realMints[from] = nil
end
local function restore(player)
	local data
	for _ = 1, 60 do
		data = api.playerData[player.UserId]
		if data then break end
		task.wait(1)
	end
	if not data or type(data.realMints) ~= "table" or not data.portfolio then return end
	for key, info in pairs(data.realMints) do
		local amt = data.portfolio[key]
		if not amt or amt <= 0 or type(info) ~= "table" or type(info.m) ~= "string" then
			data.realMints[key] = nil
		else
			local have = byMint[info.m]
			if not have then
				local c = get("/v1/coin?mint=" .. HttpService:UrlEncode(info.m))
				if c and c.id == info.m then
					local t0 = tokens[key]
					local useKey = (not t0 or (t0.real and t0.real.mint == info.m)) and key or keyFor((key:gsub("\226\128\139", ""):gsub("\226\129\160", "")), info.m)
					if useKey then create(c, useKey, info.n or key); have = useKey end
				end
			end
			if have and have ~= key then moveKey(data, key, have) end
			local t = have and tokens[have]
			if t and player.Parent then
				if not t.holders[player.UserId] then t.holderCount += 1 end
				t.holders[player.UserId] = data.portfolio[have]
				t.circulating += data.portfolio[have]
			end
		end
	end
end
Players.PlayerAdded:Connect(function(p) task.spawn(restore, p) end)
for _, p in ipairs(Players:GetPlayers()) do task.spawn(restore, p) end

-- remember the mint of every real coin a player holds (checked every cycle, so TradeCoin needs no hook)
local function rememberHoldings()
	for _, p in ipairs(Players:GetPlayers()) do
		local data = api.playerData[p.UserId]
		if data and data.portfolio then
			for key, amt in pairs(data.portfolio) do
				local t = tokens[key]
				if t and t.real and amt > 0 then
					data.realMints = data.realMints or {}
					local m = data.realMints[key]
					if not m or m.m ~= t.real.mint then data.realMints[key] = { m = t.real.mint, n = t.name } end
				end
			end
		end
	end
end

-- ------------------------------------------------------------------ the coin's linked X post (2026-10-24, user)
-- The relay reads the X post the dev linked in the coin's pump.fun metadata (feed flag `x`, text from GET /v1/social).
-- It becomes the coin's `post`, the same field a player's linked in-game post uses, so Pulse rows get the X button and
-- the hover card with no other changes (PulseExtras draws `post.x` posts with an initial instead of a Roblox avatar).
-- Family friendly (user: "if anything's censored, translate it to something family friendly"): mild swearing is swapped
-- for a soft word first (case kept), slurs are dropped, then the whole text still goes through Roblox's filter; whatever
-- it still masks becomes "...", and a post that comes back more than a quarter masked is not shown at all.
local FRIENDLY = {
	fuck = "heck", fucking = "freaking", fuckin = "freaking", fucked = "messed up", fucker = "goof", fuckers = "goofs",
	motherfucker = "goof", motherfucking = "freaking", fck = "heck", fk = "heck", fking = "freaking", fkn = "freaking", fucks = "hecks",
	shit = "stuff", shits = "stuff", shitty = "crummy", shitting = "messing", shitcoin = "memecoin", shitcoins = "memecoins",
	shitpost = "silly post", shitposting = "goofing around", bullshit = "nonsense", horseshit = "nonsense", holyshit = "wow",
	ass = "butt", asses = "butts", asshole = "jerk", assholes = "jerks", badass = "awesome", dumbass = "goof", jackass = "goof",
	bitch = "meanie", bitches = "folks", bitching = "moaning", bitchy = "grumpy",
	damn = "dang", damned = "darn", dammit = "dang it", goddamn = "gosh darn", goddamnit = "gosh darn it", hell = "heck",
	crap = "crud", crappy = "cruddy", piss = "bug", pissed = "mad", pissing = "bugging", bastard = "rascal", bastards = "rascals",
	dick = "jerk", dicks = "jerks", prick = "jerk", pricks = "jerks", douche = "jerk", douchebag = "jerk", twat = "goof", wanker = "goof",
	wtf = "what the heck", stfu = "hush", gtfo = "get out", lmfao = "lol", lmao = "lol", omfg = "omg", af = "so much", tf = "the heck",
	retard = "goof", retarded = "silly", retards = "goofs", slut = "", sluts = "", whore = "", whores = "", cunt = "", cunts = "",
	nigga = "", niggas = "", nigger = "", niggers = "", fag = "", fags = "", faggot = "", faggots = "", tranny = "",
	sex = "romance", sexy = "cute", porn = "", horny = "excited", nude = "", nudes = "", boobs = "", tits = "", pussy = "",
	cum = "", cock = "", penis = "", weed = "snacks", stoned = "sleepy", drunk = "tipsy", kys = "",
}
local function friendly(text)
	-- spelled with stars or symbols ("f*ck", "sh!t") first, then whole words
	text = text:gsub("[Ff][%*%#%$@!]+[Cc]?[Kk]", "heck"):gsub("[Ss][Hh][%*%#%$@!1][Tt]", "stuff"):gsub("[Bb][%*%#%$@!][Tt][Cc][Hh]", "meanie")
	text = text:gsub("[%a']+", function(w)
		local key = w:lower():gsub("'", "")
		local rep = FRIENDLY[key]
		if rep == nil then return w end
		if rep == "" then return "" end
		if #w > 1 and w:upper() == w then return rep:upper() end
		if w:sub(1, 1):match("%u") then return rep:sub(1, 1):upper() .. rep:sub(2) end
		return rep
	end)
	return (text:gsub("%s+", " "):gsub("^%s+", ""):gsub("%s+$", ""))
end
-- returns the clean text, or nil while the filter can't run, or false when too much of it is masked
local function cleanText(text, maxLen, raw)
	text = tostring(text or "")
	if not raw then text = friendly(text) end
	text = text:sub(1, maxLen or 400)
	if text == "" then return "" end
	local out = filtered(text)
	if out == nil then return nil end
	local masked = 0
	for run in out:gmatch("#+") do masked += #run end
	if masked > #out * 0.25 then return false end
	out = out:gsub("[%w_]*#+[%w_#]*", "\u{2026}"):gsub("\u{2026}[%s%p]*\u{2026}", "\u{2026}")
	return (out:gsub("%s+", " "):gsub("^%s+", ""):gsub("%s+$", ""))
end
local tweetBusy = 0
local function loadTweet(t)
	local d = get("/v1/social?mint=" .. HttpService:UrlEncode(t.real.mint))
	if not d then return false end
	local tw = d.tweet
	if type(tw) ~= "table" then return true end   -- no X link at all: nothing to show
	if tw.kind == "gone" or tw.kind == "profile" or tw.kind == "community" then
		-- a linked post X no longer shows (deleted / private / suspended), or a profile / community link: the X button
		-- still shows (like pump.fun's icon), the card says what it is (2026-10-24, user)
		local handle = tostring(tw.handle or ""):gsub("[^%w_]", ""):sub(1, 15)
		local h2 = handle ~= "" and cleanText(handle, 15, true) or ""
		if h2 == nil then return false end
		if h2 == false then h2 = "" end
		t.post = {
			x = true, kind = tw.kind, display = h2 ~= "" and h2 or "X", handle = h2, verified = false, time = t.launchedAt, likes = 0, replies = 0,
			text = tw.kind == "gone" and "This post is no longer available on X." or (tw.kind == "community" and "Linked an X community." or "Linked an X profile."),
		}
		return true
	end
	local text = cleanText(tw.text, 400)
	local name = cleanText(tw.name, 50)
	local handle = tostring(tw.handle or ""):gsub("[^%w_]", ""):sub(1, 15)
	local h2 = ""
	if handle ~= "" then h2 = cleanText(handle, 15, true) end   -- a real @handle is never reworded, only filtered
	if text == nil or name == nil or h2 == nil then return false end   -- no player to filter for yet: try again later
	if text == false or (text == "" and not tw.media) then return true end
	if name == false or name == "" then name = (h2 ~= false and h2 ~= "") and h2 or "X user" end
	t.post = {
		x = true, text = text ~= "" and text or "(photo)", display = name, handle = (h2 ~= false) and h2 or "",
		verified = tw.verified == true, time = tonumber(tw.t) and tw.t > 0 and tw.t or t.launchedAt,
		likes = tonumber(tw.likes) or 0, replies = tonumber(tw.replies) or 0, media = tw.media == true,
	}
	return true
end
local function pumpTweets(feedCoins)
	for _, c in ipairs(feedCoins) do
		if tweetBusy >= 2 then return end
		local key = byMint[c.id]
		local t = key and tokens[key]
		if c.x == 1 and t and t.real and not t.real.xDone and (t.real.xTries or 0) < 3 then
			t.real.xDone = true
			tweetBusy += 1
			task.spawn(function()
				local ok, done = pcall(loadTweet, t)
				tweetBusy -= 1
				if not (ok and done) then t.real.xDone = nil; t.real.xTries = (t.real.xTries or 0) + 1 end
			end)
		end
	end
end
local xSeen = {}   -- mint -> feed coin with the post flag (coins created after the flag arrived pick it up from here)

-- ------------------------------------------------------------------ Solana status (2026-10-24, user: real tech on show)
-- The relay's /v1/status every 30 s onto ReplicatedStorage attributes, for the TrenchOS "Solana" widget: SolTps, SolSlot,
-- PumpLaunches1h, PumpGrads24h, PumpTracked, PumpLive (the relay's pump.fun socket is up), SolStatusAt (os.time of the read)
task.spawn(function()
	while true do
		if url() ~= "" and #Players:GetPlayers() > 0 then
			local d = get("/v1/status")
			if type(d) == "table" then
				if tonumber(d.tps) then ReplicatedStorage:SetAttribute("SolTps", tonumber(d.tps)) end
				if tonumber(d.slot) then ReplicatedStorage:SetAttribute("SolSlot", tonumber(d.slot)) end
				ReplicatedStorage:SetAttribute("PumpLaunches1h", tonumber(d.launches1h) or 0)
				ReplicatedStorage:SetAttribute("PumpGrads24h", tonumber(d.grads24h) or 0)
				ReplicatedStorage:SetAttribute("PumpTracked", tonumber(d.tracked) or 0)
				ReplicatedStorage:SetAttribute("PumpLive", d.live == true)
				ReplicatedStorage:SetAttribute("SolStatusAt", os.time())
			end
		end
		task.wait(30)
	end
end)

-- ------------------------------------------------------------------ the loop
local pending = {}   -- mint -> feed coin waiting for the text filter (no players yet)
local homeTried = 0
task.spawn(function()
	local lastPin = 0
	while true do
		task.wait(3)
		if url() == "" or #Players:GetPlayers() == 0 then continue end
		local d = get("/v1/feed?since=" .. seq .. "&t=" .. relayNow)
		if d and (tonumber(d.seq) or 0) < seq then
			seq, relayNow, d = 0, 0, nil   -- the relay restarted: take everything again next round
		end
		if d and type(d.coins) == "table" then
			seq, relayNow = tonumber(d.seq) or seq, tonumber(d.now) or relayNow
			for _, c in ipairs(d.coins) do
				local key = byMint[c.id]
				local t = key and tokens[key]
				if t and t.real then update(t, c) else pending[c.id] = c end
				if c.x == 1 then xSeen[c.id] = xSeen[c.id] or { id = c.id, x = 1 } end
			end
			for _, mint in ipairs(d.dropped or {}) do pending[mint] = nil end
		end
		-- the pending queue (2026-10-22: it used to retry every waiting coin each round; when the text filter failed or was
		-- throttled the queue grew, every round hammered the filter, and no new coins got through at all)
		local queue = {}
		for mint, c in pairs(pending) do
			c._at = c._at or os.clock()
			if os.clock() - c._at > 90 then pending[mint] = nil else table.insert(queue, c) end
		end
		table.sort(queue, function(a, b) return (a.t or 0) > (b.t or 0) end)
		for i = 13, #queue do pending[queue[i].id] = nil end          -- keep the 12 newest; older ones are stale anyway
		local tries = 0
		for i = 1, math.min(12, #queue) do
			local c = queue[i]
			local name, ticker
			if isHome(c.id) then name, ticker = tostring(setting("HomeName", "Trench County")), tostring(setting("HomeTicker", "TC"))
			elseif (c._fails or 0) >= 2 then name, ticker = madeUp(c.id)
			elseif tries < 8 then
				tries += 1
				name, ticker = cleanNames(c)
				if not name then c._fails = (c._fails or 0) + 1 end
			end
			if name then
				pending[c.id] = nil
				local key = keyFor(ticker, c.id)
				if key then create(c, key, name) end
			end
		end
		do   -- the official coin
			local m, preview = homeMint()
			if preview and setting("HomePreview", "") == "auto" and not previewMint then
				-- stand-in: the busiest live coin on the curve that nobody here holds; it leaves Pulse as itself
				local best, bestV
				for key, t in pairs(tokens) do
					if t.real and t.phase == "curve" and not heldHere(t) and (t.volume24h or 0) > (bestV or -1) then best, bestV = key, t.volume24h or 0 end
				end
				if best then
					previewMint = tokens[best].real.mint
					byMint[previewMint] = nil; tokens[best] = nil
					m = previewMint
				end
			end
			if not m then
				if ReplicatedStorage:GetAttribute("HomeSymbol") then ReplicatedStorage:SetAttribute("HomeSymbol", nil) end
			elseif not byMint[m] and not pending[m] and os.clock() - (homeTried or 0) > 20 then
				homeTried = os.clock()
				local c = get("/v1/coin?mint=" .. HttpService:UrlEncode(m))
				if c and c.id == m then
					local key = keyFor(tostring(setting("HomeTicker", "TC")), m)
					if key then create(c, key, tostring(setting("HomeName", "Trench County"))) end
				end
			end
		end
		prune()
		pumpHistory()
		do   -- linked X posts, two at a time
			local list = {}
			for mint, c in pairs(xSeen) do
				local key = byMint[mint]
				if not key or not tokens[key] then
					c._age = (c._age or 0) + 1
					if c._age > 40 then xSeen[mint] = nil end   -- never made it onto Pulse here (about 2 minutes)
				elseif tokens[key].real.xDone then xSeen[mint] = nil
				else table.insert(list, c) end
			end
			pumpTweets(list)
		end
		rememberHoldings()
		-- keep coins players here hold pinned on the relay (it stops tracking a quiet coin otherwise)
		if os.clock() - lastPin > 600 then
			lastPin = os.clock()
			for _, t in pairs(tokens) do
				if t.real and (heldHere(t) or t.real.home) then task.spawn(get, "/v1/coin?mint=" .. HttpService:UrlEncode(t.real.mint)) end
			end
		end
	end
end)
