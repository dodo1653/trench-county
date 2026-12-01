-- ServerScriptService.TrenchLife (2026-10-22, user: "add all of those"): the memecoin layer of the town.
--   * alerts: whale buys (>= WHALE_ROL) and graduations to everyone, rugs to the holders, buys / calls to followers,
--     sniper fills to the sniper (GameEvents.TrenchLife "alert"; StarterPlayerScripts.TrenchLifeClient draws them)
--   * dev record on every nametag: launches, graduations, rugs ("RUGGED $X" in red for 30 min after a rug). A rug = the
--     launcher's bag falls under 15 % of its peak within 6 h of launch (peak >= 1M tokens)
--   * calls + follows: call a coin from TrenchOS (Trenches > Calls); each call keeps its peak multiple; caller score =
--     mean of the capped peaks of the last 10 calls (2+ calls), global board in OrderedDataStore CallerScoreV1
--   * posters: bought in Trenches > Print & Merch (5 for $300), placed on walls with P, gone after 15 min
--   * soapbox on the town green: "Go live" shills one of your coins; players nearby get a one-tap buy card
--   * merch: a chest print of a coin on your torso ($1,500), a vanity plate "$TICKER" on your car ($2,500)
--   * holder rooms: a chat per coin for holders of >= 0.1 % of supply (or its dev), cross-server (MessagingService)
--   * sniper: rule-based auto-buys of fresh launches (max MC, size, max buys per 10 min), through _G.RBXTrade
-- Requests come through GameEvents.TrenchLifeFn (RemoteFunction). Market access: _G.RBXMarketApi (Server).
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local DSS = game:GetService("DataStoreService")
local TextService = game:GetService("TextService")
local MessagingService = game:GetService("MessagingService")
local TextChatService = game:GetService("TextChatService")
local HttpService = game:GetService("HttpService")

local GE = RS:WaitForChild("GameEvents")
local function remote(cls, name)
	local r = GE:FindFirstChild(name) or Instance.new(cls)
	r.Name = name; r.Parent = GE
	return r
end
local EV = remote("RemoteEvent", "TrenchLife")
local FN = remote("RemoteFunction", "TrenchLifeFn")

local api
repeat api = _G.RBXMarketApi; if not api then task.wait(0.5) end until api
local tokens = api.tokens
local CoinHead = require(RS:WaitForChild("CoinHead"))

local WHALE_ROL = 3
local ROOM_MIN = 1e6              -- 0.1 % of the 1B supply
local POSTER_PRICE, PRINT_PRICE, PLATE_PRICE = 300, 1500, 2500

local store = DSS:GetDataStore("TrenchLifeV1")
local board = DSS:GetOrderedDataStore("CallerScoreV1")

local function pdata(uid) return _G.BloxfunPlayerData and _G.BloxfunPlayerData[uid] end
local function rolUsd() return (_G.RBXRolUsd and _G.RBXRolUsd()) or 120 end
local function show(key) return (tostring(key):gsub("\226\128\139", ""):gsub("\226\129\160", "")) end
local function mcRol(t) local ok, p = pcall(api.tokenPrice, t); return ok and (p or 0) * 1e9 or 0 end
local function headOf(t) return { seed = t.iconSeed, h1 = t.iconHue, h2 = t.iconHue2 } end
local function stats(player, data)
	pcall(function() GE.UpdateStats:FireClient(player, data.money, data.points, _G.RBXfunRankOf and _G.RBXfunRankOf(data) or "", data.dollars) end)
end
local function notify(player, text, color) pcall(function() GE.Notification:FireClient(player, text, color or Color3.fromRGB(220, 220, 220)) end) end
local function holds(uid, key)
	local d = pdata(uid)
	local amt = d and d.portfolio and tonumber(d.portfolio[key]) or 0
	local t = tokens[key]
	return amt >= ROOM_MIN or (t and t.launcher == uid), amt
end
local nameCache = {}
local function nameOf(uid)
	if nameCache[uid] then return nameCache[uid] end
	local p = Players:GetPlayerByUserId(uid)
	if p then nameCache[uid] = p.Name; return p.Name end
	local ok, n = pcall(function() return Players:GetNameFromUserIdAsync(uid) end)
	nameCache[uid] = ok and n or "player"
	return nameCache[uid]
end
local function alert(target, a)
	if target == "all" then EV:FireAllClients("alert", a) else EV:FireClient(target, "alert", a) end
end
local function coinAlert(t, key, extra)
	local a = { sym = key, d = show(key), mc = mcRol(t) * rolUsd(), head = headOf(t) }
	for k, v in pairs(extra) do a[k] = v end
	return a
end

------------------------------------------------------------------ dev records + rugs
local devRugs = {}       -- uid -> rug count (players in this server)
local rugMark = {}       -- uid -> { sym, untilT }
local function loadDev(uid)
	local ok, v = pcall(function() return store:GetAsync("dev_" .. uid) end)
	devRugs[uid] = ok and type(v) == "table" and tonumber(v.rugs) or 0
end
local function recordRug(uid, key)
	devRugs[uid] = (devRugs[uid] or 0) + 1
	rugMark[uid] = { sym = show(key), untilT = os.time() + 1800 }
	task.spawn(function()
		pcall(function()
			store:UpdateAsync("dev_" .. uid, function(old)
				old = type(old) == "table" and old or { rugs = 0, list = {} }
				old.rugs = (old.rugs or 0) + 1
				old.list = old.list or {}
				table.insert(old.list, 1, { sym = show(key), t = os.time() })
				while #old.list > 20 do table.remove(old.list) end
				return old
			end)
		end)
	end)
end

------------------------------------------------------------------ calls + follows
local calls = {}         -- uid -> list of { sym, d, mcAt, t, peak } (newest first), loaded on join
local feed = {}          -- this server's latest calls { uid, name, sym, d, mcAt, t }
local lastCall = {}
local scoreDirty = {}
local function loadCalls(uid)
	local ok, v = pcall(function() return store:GetAsync("calls_" .. uid) end)
	calls[uid] = ok and type(v) == "table" and v or {}
end
local function saveCalls(uid)
	local list = calls[uid]; if not list then return end
	pcall(function() store:SetAsync("calls_" .. uid, list) end)
end
local function scoreOf(uid)
	local list = calls[uid]; if not list or #list < 2 then return nil end
	local sum, n = 0, 0
	for i = 1, math.min(10, #list) do sum += math.min(list[i].peak or 1, 20); n += 1 end
	return sum / n
end
local function followersOf(uid)
	local out = {}
	for _, p in ipairs(Players:GetPlayers()) do
		local d = pdata(p.UserId)
		if d and type(d.follows) == "table" and d.follows[tostring(uid)] then table.insert(out, p) end
	end
	return out
end

------------------------------------------------------------------ sniper
local snipes = {}        -- uid -> { times }
local function sniperOf(d)
	local s = type(d.sniper) == "table" and d.sniper or {}
	return { on = s.on == true, maxMc = tonumber(s.maxMc) or 5000, amt = tonumber(s.amt) or 0.1, cap = tonumber(s.cap) or 3 }
end
local function onLaunch(key, t)
	if not _G.RBXTrade then return end
	-- Studio test runs trade with the real save: workspace attribute NoSniper (Studio only) keeps the sniper still
	if game:GetService("RunService"):IsStudio() and workspace:GetAttribute("NoSniper") then return end
	local mcUsd = mcRol(t) * rolUsd()
	for _, p in ipairs(Players:GetPlayers()) do
		local d = pdata(p.UserId)
		if d and p.UserId ~= t.launcher then
			local s = sniperOf(d)
			if s.on and mcUsd <= s.maxMc and (d.money or 0) >= s.amt then
				local log = snipes[p.UserId] or {}; snipes[p.UserId] = log
				local now = os.time()
				for i = #log, 1, -1 do if now - log[i] > 600 then table.remove(log, i) end end
				if #log < s.cap then
					table.insert(log, now)
					task.delay(0.8 + math.random() * 1.6, function()
						if tokens[key] ~= t or not p.Parent then return end
						local before = d.portfolio and d.portfolio[key] or 0
						_G.RBXTrade(p, key, "buy", s.amt)
						if (d.portfolio and d.portfolio[key] or 0) > before then
							alert(p, coinAlert(t, key, { kind = "snipe", sol = s.amt }))
						end
					end)
				end
			end
		end
	end
end

------------------------------------------------------------------ the market watcher
local seen = setmetatable({}, { __mode = "k" })   -- token table -> state (token tables are plain tables, not Instances)
local graduates = {}
local function tkey(e) return tostring(e.time) .. ":" .. tostring(e.userId) .. ":" .. tostring(e.side) .. ":" .. string.format("%.6f", tonumber(e.sol) or 0) end
local CHAIN_WHALE, chainWhaleAt = 5, 0   -- a real buy this big on a live pump.fun coin is announced to everyone (one per 25 s)
local function onTrade(key, t, e)
	if e.chain then
		local sol = tonumber(e.sol) or 0
		if e.side == "buy" and sol >= CHAIN_WHALE and os.clock() - chainWhaleAt > 25 then
			chainWhaleAt = os.clock()
			alert("all", coinAlert(t, key, { kind = "chainwhale", sol = sol }))
		end
		return
	end
	local uid = tonumber(e.userId)
	if not uid or uid <= 0 then return end            -- bots are negative ids
	local sol = tonumber(e.sol) or 0
	if e.side == "buy" and sol >= WHALE_ROL then
		alert("all", coinAlert(t, key, { kind = "whale", who = e.userName or nameOf(uid), uid = uid, sol = sol }))
	end
	for _, f in ipairs(followersOf(uid)) do
		if f.UserId ~= uid then alert(f, coinAlert(t, key, { kind = "follow", who = e.userName or nameOf(uid), uid = uid, side = e.side, sol = sol })) end
	end
end
local function onGrad(key, t)
	table.insert(graduates, 1, { sym = key, d = show(key), name = t.name, t = os.time(), head = headOf(t) })
	while #graduates > 12 do table.remove(graduates) end
	alert("all", coinAlert(t, key, { kind = "grad", name = t.name }))
end
local function onRug(key, t)
	local uid = t.launcher
	recordRug(uid, key)
	local who = t.launcherName or nameOf(uid)
	for _, p in ipairs(Players:GetPlayers()) do
		local d = pdata(p.UserId)
		if p.UserId ~= uid and d and d.portfolio and (tonumber(d.portfolio[key]) or 0) > 0 then
			alert(p, coinAlert(t, key, { kind = "rug", who = who, uid = uid }))
		end
	end
end
task.spawn(function()
	while true do
		task.wait(1)
		local now = os.time()
		for key, t in pairs(tokens) do
			local s = seen[t]
			local rt = t.recentTrades
			if not s then
				s = { top = rt and rt[1] and tkey(rt[1]) or "", phase = t.phase, devPeak = 0, devLast = 0 }
				seen[t] = s
				local age = now - (tonumber(t.launchedAt) or 0)
				if age < (t.real and 120 or 25) then task.spawn(onLaunch, key, t) end
			elseif rt and rt[1] then
				local k1 = tkey(rt[1])
				if k1 ~= s.top then
					local new = {}
					for i = 1, #rt do
						if tkey(rt[i]) == s.top then break end
						table.insert(new, rt[i])
						if #new >= 10 then break end
					end
					s.top = k1
					for i = #new, 1, -1 do onTrade(key, t, new[i]) end
				end
			end
			if s.phase == "curve" and t.phase ~= "curve" and not t.real then onGrad(key, t) end
			if s.phase == "curve" and t.phase ~= "curve" and t.real then   -- a live coin finished its curve on pump.fun (rare: a few a day)
				alert("all", coinAlert(t, key, { kind = "chaingrad", name = t.name }))
			end
			s.phase = t.phase
			if t.launcher and not t.real then
				local amt = tonumber(t.holders[t.launcher]) or 0
				if amt > s.devPeak then s.devPeak = amt end
				if not s.rugged and s.devPeak >= 1e6 and amt < s.devPeak * 0.15 and s.devLast >= s.devPeak * 0.15
					and now - (tonumber(t.launchedAt) or 0) < 6 * 3600 then
					s.rugged = true
					onRug(key, t)
				end
				s.devLast = amt
			end
		end
	end
end)

------------------------------------------------------------------ dev record for the profile card (2026-10-22, user: off the nametag)
-- The record used to be a line under every nametag; it now shows when someone clicks a player (TrenchLifeClient card,
-- request "profile"). Old DevLine labels are removed and the nametag gets its original size back.
local function devStats(uid)
	local launches, grads, best = 0, 0, {}
	for key, t in pairs(tokens) do
		if t.launcher == uid and not t.real then
			launches += 1
			if t.phase ~= "curve" then grads += 1 end
			table.insert(best, { key, t, mcRol(t) })
		end
	end
	table.sort(best, function(x, y) return x[3] > y[3] end)
	local top = {}
	for i = 1, math.min(3, #best) do
		local e = best[i]
		table.insert(top, { sym = e[1], d = show(e[1]), head = headOf(e[2]), mc = e[3] * rolUsd(), grad = e[2].phase ~= "curve" })
	end
	return launches, grads, top
end
task.spawn(function()
	while true do
		for _, p in ipairs(Players:GetPlayers()) do
			local head = p.Character and p.Character:FindFirstChild("Head")
			local gui = head and head:FindFirstChild("Nametag")
			local l = gui and gui:FindFirstChild("DevLine")
			if l then l:Destroy(); gui.Size = UDim2.new(0, 140, 0, 36) end
		end
		task.wait(5)
	end
end)

------------------------------------------------------------------ call peaks + the global board
task.spawn(function()
	while true do
		task.wait(30)
		for _, p in ipairs(Players:GetPlayers()) do
			local list = calls[p.UserId]
			if list then
				local changed = false
				for i = 1, math.min(10, #list) do
					local c = list[i]
					local t = tokens[c.sym]
					if t and os.time() - (c.t or 0) < 7 * 86400 and (c.mcAt or 0) > 0 then
						local x = mcRol(t) / c.mcAt
						if x > (c.peak or 1) + 0.01 then c.peak = x; changed = true end
					end
				end
				if changed then scoreDirty[p.UserId] = true end
			end
		end
	end
end)
task.spawn(function()
	while true do
		task.wait(120)
		for uid in pairs(scoreDirty) do
			scoreDirty[uid] = nil
			saveCalls(uid)
			local sc = scoreOf(uid)
			if sc then pcall(function() board:SetAsync(tostring(uid), math.floor(sc * 100)) end) end
		end
	end
end)
local boardCache, boardAt = {}, 0
local function leaders()
	if os.clock() - boardAt < 60 then return boardCache end
	boardAt = os.clock()
	local ok, pages = pcall(function() return board:GetSortedAsync(false, 10) end)
	local out = {}
	if ok and pages then
		for _, e in ipairs(pages:GetCurrentPage()) do
			local uid = tonumber(e.key)
			if uid then table.insert(out, { uid = uid, name = nameOf(uid), score = e.value / 100, calls = calls[uid] and #calls[uid] or nil }) end
		end
	end
	boardCache = out
	return out
end

------------------------------------------------------------------ holder rooms (cross-server)
local rooms = {}         -- key -> list of { uid, name, text, t }
local lastSay = {}
local function roomPush(key, m)
	local r = rooms[key] or {}; rooms[key] = r
	table.insert(r, m)
	while #r > 60 do table.remove(r, 1) end
	for _, p in ipairs(Players:GetPlayers()) do
		if holds(p.UserId, key) then EV:FireClient(p, "room", key, m) end
	end
end
task.spawn(function()   -- off the main thread: SubscribeAsync can stall (it held up everything below it in a Studio test)
	pcall(function()
		MessagingService:SubscribeAsync("TrenchRooms", function(msg)
			local d = msg.Data
			if type(d) == "table" and d.s ~= game.JobId and type(d.k) == "string" and type(d.m) == "table" then roomPush(d.k, d.m) end
		end)
	end)
end)

------------------------------------------------------------------ posters
local posters = Instance.new("Folder"); posters.Name = "Posters"; posters.Parent = workspace
local PAPER = Color3.fromRGB(232, 226, 210)
local function posterGui(part, key, t)
	local g = Instance.new("SurfaceGui")
	g.Face = Enum.NormalId.Front; g.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize; g.CanvasSize = Vector2.new(260, 360)
	g.LightInfluence = 1; g.Parent = part
	local pad = Instance.new("Frame"); pad.BackgroundColor3 = PAPER; pad.BorderSizePixel = 0; pad.Size = UDim2.fromScale(1, 1); pad.Parent = g
	local rule = Instance.new("Frame"); rule.BackgroundColor3 = Color3.fromRGB(24, 24, 26); rule.BorderSizePixel = 0
	rule.Position = UDim2.fromOffset(14, 14); rule.Size = UDim2.new(1, -28, 1, -28); rule.BackgroundTransparency = 1; rule.Parent = pad
	local st = Instance.new("UIStroke"); st.Thickness = 3; st.Color = Color3.fromRGB(24, 24, 26); st.Parent = rule
	local ic = Instance.new("Frame"); ic.BackgroundTransparency = 1; ic.AnchorPoint = Vector2.new(0.5, 0); ic.Position = UDim2.new(0.5, 0, 0, 34)
	ic.Size = UDim2.fromOffset(176, 176); ic.ClipsDescendants = true; ic.Parent = pad
	pcall(function() CoinHead.render(ic, t.iconSeed, t.iconHue, t.iconHue2) end)
	local tk = Instance.new("TextLabel"); tk.BackgroundTransparency = 1; tk.Text = "$" .. string.upper(show(key)); tk.Font = Enum.Font.Antique
	tk.TextScaled = true; tk.TextColor3 = Color3.fromRGB(20, 20, 22); tk.Position = UDim2.fromOffset(24, 222); tk.Size = UDim2.new(1, -48, 0, 70); tk.Parent = pad
	local sub = Instance.new("TextLabel"); sub.BackgroundTransparency = 1; sub.Text = "on Pulse"; sub.Font = Enum.Font.Garamond; sub.TextSize = 24
	sub.TextColor3 = Color3.fromRGB(70, 66, 60); sub.Position = UDim2.fromOffset(24, 292); sub.Size = UDim2.new(1, -48, 0, 30); sub.Parent = pad
end
local function placePoster(player, pos, normal)
	if typeof(pos) ~= "Vector3" or typeof(normal) ~= "Vector3" then return end
	local left = player:GetAttribute("Posters") or 0
	local key = player:GetAttribute("PosterSym")
	local t = key and tokens[key]
	if left <= 0 or not t then return end
	local char = player.Character
	local head = char and char:FindFirstChild("Head")
	if not head or (head.Position - pos).Magnitude > 16 then return end
	local rp = RaycastParams.new(); rp.FilterType = Enum.RaycastFilterType.Exclude
	local ex = { posters, workspace:FindFirstChild("Drops") }
	for _, p in ipairs(Players:GetPlayers()) do if p.Character then table.insert(ex, p.Character) end end
	rp.FilterDescendantsInstances = ex
	local dir = pos - head.Position
	local hit = workspace:Raycast(head.Position, dir.Unit * (dir.Magnitude + 0.6), rp)
	if not hit or (hit.Position - pos).Magnitude > 0.8 or math.abs(hit.Normal.Y) > 0.35 then notify(player, "Posters go on walls."); return end
	local m = hit.Instance:FindFirstAncestorOfClass("Model")
	while m do
		if m:GetAttribute("CarId") or m:FindFirstChildOfClass("Humanoid") then notify(player, "Posters go on walls."); return end
		m = m:FindFirstAncestorOfClass("Model")
	end
	-- the player's own posters: at most 6 up; the town: at most 80 (oldest goes)
	local mine, all = {}, posters:GetChildren()
	for _, p in ipairs(all) do if p:GetAttribute("By") == player.UserId then table.insert(mine, p) end end
	if #mine >= 6 then mine[1]:Destroy() end
	if #all >= 80 then all[1]:Destroy() end
	local n = hit.Normal
	local part = Instance.new("Part")
	part.Name = "Poster"; part.Anchored = true; part.CanCollide = false; part.CanQuery = false; part.CanTouch = false
	part.Size = Vector3.new(2.6, 3.6, 0.04); part.Material = Enum.Material.SmoothPlastic; part.Color = PAPER
	part.CFrame = CFrame.lookAt(hit.Position + n * 0.05, hit.Position + n * 2) * CFrame.Angles(0, 0, math.rad(math.random(-30, 30) / 10))
	part:SetAttribute("By", player.UserId)
	posterGui(part, key, t)
	part.Parent = posters
	game:GetService("Debris"):AddItem(part, 900)
	player:SetAttribute("Posters", left - 1)
end

------------------------------------------------------------------ merch: chest print + vanity plate
local function applyPrint(player)
	local char = player.Character
	local torso = char and char:FindFirstChild("Torso")
	if not torso then return end
	local old = torso:FindFirstChild("CoinPrint"); if old then old:Destroy() end
	local d = pdata(player.UserId)
	local key = d and d.coinPrint
	local t = key and tokens[key]
	if not t then return end
	local g = Instance.new("SurfaceGui")
	g.Name = "CoinPrint"; g.Face = Enum.NormalId.Front; g.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize; g.CanvasSize = Vector2.new(200, 200)
	g.LightInfluence = 1; g.Parent = torso
	local ic = Instance.new("Frame"); ic.BackgroundTransparency = 1; ic.AnchorPoint = Vector2.new(0.5, 0); ic.Position = UDim2.new(0.5, 0, 0, 36)
	ic.Size = UDim2.fromOffset(92, 92); ic.ClipsDescendants = true; ic.Parent = g
	local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(1, 0); c.Parent = ic
	pcall(function() CoinHead.render(ic, t.iconSeed, t.iconHue, t.iconHue2) end)
	local tk = Instance.new("TextLabel"); tk.BackgroundTransparency = 1; tk.Text = "$" .. string.upper(show(key)); tk.Font = Enum.Font.GothamBlack
	tk.TextScaled = true; tk.TextColor3 = Color3.fromRGB(240, 238, 232); tk.TextStrokeTransparency = 0.6
	tk.AnchorPoint = Vector2.new(0.5, 0); tk.Position = UDim2.new(0.5, 0, 0, 132); tk.Size = UDim2.fromOffset(150, 30); tk.Parent = g
end
local function plateText(uid)
	local d = pdata(uid)
	local key = d and d.plateSym
	if not key or not tokens[key] then return nil end
	return ("$" .. string.upper(show(key)):gsub("[^%w]", "")):sub(1, 8)
end
task.spawn(function()
	while true do
		task.wait(3)
		for _, m in ipairs(workspace:GetChildren()) do
			local owner = m:IsA("Model") and m:GetAttribute("Owner")
			if owner and m:GetAttribute("CarId") ~= nil or (owner and m:FindFirstChild("Chassis")) then
				local text = plateText(owner)
				if text then
					for _, d in ipairs(m:GetDescendants()) do
						if d:IsA("TextLabel") and d.Name == "PlateText" and d.Text ~= text then d.Text = text end
					end
				end
			end
		end
	end
end)

------------------------------------------------------------------ the soapbox (shill stage)
local live            -- { player, key, t, untilT, tag }
local function soapbox() local tg = workspace:FindFirstChild("World") and workspace.World:FindFirstChild("TownGreen"); return tg and tg:FindFirstChild("Soapbox") end
local function endLive(reason)
	if not live then return end
	if live.tag then live.tag:Destroy() end
	local box = soapbox()
	local pr = box and box:FindFirstChild("Prompt", true)
	if pr then pr.ActionText = "Go live" end
	EV:FireAllClients("live_end", live.player.UserId)
	if reason and live.player.Parent then notify(live.player, reason) end
	live = nil
end
local function liveTag(player, key, t)
	local head = player.Character and player.Character:FindFirstChild("Head")
	if not head then return nil end
	local g = Instance.new("BillboardGui")
	g.Name = "LiveTag"; g.Size = UDim2.fromOffset(190, 46); g.StudsOffsetWorldSpace = Vector3.new(0, 4.4, 0); g.LightInfluence = 0
	g.MaxDistance = 120; g.Parent = head
	local f = Instance.new("Frame"); f.BackgroundColor3 = Color3.fromRGB(12, 13, 16); f.BackgroundTransparency = 0.2; f.Size = UDim2.fromScale(1, 1); f.Parent = g
	local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, 10); c.Parent = f
	local s = Instance.new("UIStroke"); s.Color = Color3.new(1, 1, 1); s.Transparency = 0.85; s.Parent = f
	local ic = Instance.new("Frame"); ic.BackgroundTransparency = 1; ic.Position = UDim2.fromOffset(7, 7); ic.Size = UDim2.fromOffset(32, 32); ic.ClipsDescendants = true; ic.Parent = f
	local ic2 = Instance.new("UICorner"); ic2.CornerRadius = UDim.new(0, 8); ic2.Parent = ic
	pcall(function() CoinHead.render(ic, t.iconSeed, t.iconHue, t.iconHue2) end)
	local dot = Instance.new("Frame"); dot.BackgroundColor3 = Color3.fromRGB(242, 72, 72); dot.Position = UDim2.fromOffset(48, 11); dot.Size = UDim2.fromOffset(7, 7); dot.Parent = f
	local dc = Instance.new("UICorner"); dc.CornerRadius = UDim.new(1, 0); dc.Parent = dot
	local a = Instance.new("TextLabel"); a.BackgroundTransparency = 1; a.RichText = true; a.Font = Enum.Font.GothamBold; a.TextSize = 13
	a.TextColor3 = Color3.fromRGB(240, 240, 236); a.TextXAlignment = Enum.TextXAlignment.Left
	a.Text = "LIVE  $" .. string.upper(show(key)); a.Position = UDim2.fromOffset(60, 4); a.Size = UDim2.new(1, -66, 0, 20); a.Parent = f
	local b = Instance.new("TextLabel"); b.Name = "Sub"; b.BackgroundTransparency = 1; b.Font = Enum.Font.GothamMedium; b.TextSize = 11
	b.TextColor3 = Color3.fromRGB(160, 166, 176); b.TextXAlignment = Enum.TextXAlignment.Left; b.Text = ""
	b.Position = UDim2.fromOffset(48, 24); b.Size = UDim2.new(1, -54, 0, 16); b.Parent = f
	return g
end
local function boxTop()
	local box = soapbox()
	local top = box and box:FindFirstChild("Top", true)
	return top and (top.CFrame * CFrame.new(0, top.Size.Y / 2, 0)) or nil
end
local function goLive(player, key)
	local t = tokens[key]
	if not t then return { ok = false, err = "Coin not found" } end
	local d = pdata(player.UserId)
	local amt = d and d.portfolio and tonumber(d.portfolio[key]) or 0
	if amt <= 0 and t.launcher ~= player.UserId then return { ok = false, err = "Hold the coin to shill it" } end
	if live and live.player ~= player then return { ok = false, err = "Someone is already live" } end
	local top = boxTop()
	local hrp = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not top or not hrp or (hrp.Position - top.Position).Magnitude > 14 then return { ok = false, err = "Stand by the soapbox" } end
	if live then endLive() end
	hrp.CFrame = CFrame.new(top.Position + Vector3.new(0, 3.05, 0)) * hrp.CFrame.Rotation   -- feet on the lid, facing the way you were
	live = { player = player, key = key, t = t, untilT = os.time() + 600, at = top.Position }
	live.tag = liveTag(player, key, t)
	local box = soapbox()
	local pr = box and box:FindFirstChild("Prompt", true)
	if pr then pr.ActionText = "Live now" end
	EV:FireAllClients("live", { uid = player.UserId, name = player.Name, sym = key, d = show(key), head = headOf(t), pos = top.Position })
	return { ok = true }
end
task.spawn(function()
	while true do
		task.wait(1)
		if live then
			local p = live.player
			local hrp = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
			if not p.Parent or not hrp then endLive()
			elseif (hrp.Position - live.at).Magnitude > 7 then endLive("You stepped off the soapbox: live ended.")
			elseif os.time() > live.untilT then endLive("Live ended (10 min).")
			elseif not tokens[live.key] then endLive()
			else
				local n = 0
				for _, o in ipairs(Players:GetPlayers()) do
					local r = o ~= p and o.Character and o.Character:FindFirstChild("HumanoidRootPart")
					if r and (r.Position - live.at).Magnitude < 45 then n += 1 end
				end
				local mc = mcRol(live.t) * rolUsd()
				local sub = live.tag and live.tag:FindFirstChild("Sub", true)
				if sub then sub.Text = ("%d watching  \u{00B7}  MC $%s"):format(n, mc >= 1e6 and ("%.2fM"):format(mc / 1e6) or ("%.1fK"):format(mc / 1e3)) end
				EV:FireAllClients("live_upd", { viewers = n, mc = mc })
			end
		end
	end
end)
local function hookSoapbox()
	local box = soapbox()
	local pr = box and box:FindFirstChild("Prompt", true)
	if not pr or pr:GetAttribute("Hooked") then return end
	pr:SetAttribute("Hooked", true)
	pr.ActionText = "Go live"
	pr.Triggered:Connect(function(player)
		if live and live.player == player then endLive("Live ended."); return end
		if live then notify(player, "Someone is live. Wait your turn."); return end
		local d = pdata(player.UserId)
		local list = {}
		for key, amt in pairs(d and d.portfolio or {}) do
			local t = tokens[key]
			if t and (tonumber(amt) or 0) > 0 then table.insert(list, { sym = key, d = show(key), head = headOf(t), mc = mcRol(t) * rolUsd() }) end
		end
		for key, t in pairs(tokens) do
			if t.launcher == player.UserId and not (d and d.portfolio and d.portfolio[key]) then table.insert(list, { sym = key, d = show(key), head = headOf(t), mc = mcRol(t) * rolUsd() }) end
		end
		table.sort(list, function(a, b) return a.mc > b.mc end)
		if #list == 0 then notify(player, "Hold or launch a coin to shill it."); return end
		EV:FireClient(player, "pick_live", list)
	end)
end
task.spawn(function() for _ = 1, 30 do hookSoapbox(); task.wait(2) end end)

------------------------------------------------------------------ players
Players.PlayerAdded:Connect(function(p)
	task.spawn(loadDev, p.UserId)
	task.spawn(loadCalls, p.UserId)
	p.CharacterAdded:Connect(function()
		task.wait(1.5)
		applyPrint(p)
	end)
end)
for _, p in ipairs(Players:GetPlayers()) do task.spawn(loadDev, p.UserId); task.spawn(loadCalls, p.UserId); task.spawn(applyPrint, p) end
Players.PlayerRemoving:Connect(function(p)
	if live and live.player == p then endLive() end
	if scoreDirty[p.UserId] then saveCalls(p.UserId) end
	calls[p.UserId] = nil; devRugs[p.UserId] = nil; snipes[p.UserId] = nil
end)

------------------------------------------------------------------ requests
local function coinRow(key, t) return { sym = key, d = show(key), head = headOf(t), mc = mcRol(t) * rolUsd(), name = t.name } end
local H = {}
function H.calls_get(p)
	local d = pdata(p.UserId) or {}
	local mine = {}
	for i, c in ipairs(calls[p.UserId] or {}) do
		if i > 10 then break end
		local t = tokens[c.sym]
		table.insert(mine, { d = c.d, sym = c.sym, mcAt = c.mcAt * rolUsd(), now = t and (mcRol(t) / math.max(c.mcAt, 1e-9)) or nil, peak = c.peak, t = c.t })
	end
	local fl = {}
	for _, c in ipairs(feed) do
		local t = tokens[c.sym]
		table.insert(fl, { uid = c.uid, name = c.name, d = c.d, sym = c.sym, mcAt = c.mcAt * rolUsd(), now = t and (mcRol(t) / math.max(c.mcAt, 1e-9)) or nil, t = c.t,
			head = t and headOf(t) or nil, following = type(d.follows) == "table" and d.follows[tostring(c.uid)] == true })
	end
	local lead = {}
	for _, e in ipairs(leaders()) do
		table.insert(lead, { uid = e.uid, name = e.name, score = e.score, following = type(d.follows) == "table" and d.follows[tostring(e.uid)] == true })
	end
	local following = {}
	for k in pairs(type(d.follows) == "table" and d.follows or {}) do table.insert(following, { uid = tonumber(k), name = nameOf(tonumber(k)) }) end
	return { leaders = lead, feed = fl, mine = mine, score = scoreOf(p.UserId), following = following,
		cooldown = math.max(0, 300 - (os.time() - (lastCall[p.UserId] or 0))) }
end
function H.call(p, key)
	local t = type(key) == "string" and tokens[key]
	if not t then return { ok = false, err = "Coin not found" } end
	if os.time() - (lastCall[p.UserId] or 0) < 300 then return { ok = false, err = "One call every 5 minutes" } end
	lastCall[p.UserId] = os.time()
	local list = calls[p.UserId] or {}; calls[p.UserId] = list
	local c = { sym = key, d = show(key), mcAt = mcRol(t), t = os.time(), peak = 1 }
	table.insert(list, 1, c)
	while #list > 30 do table.remove(list) end
	scoreDirty[p.UserId] = true
	table.insert(feed, 1, { uid = p.UserId, name = p.Name, sym = key, d = c.d, mcAt = c.mcAt, t = c.t })
	while #feed > 30 do table.remove(feed) end
	for _, f in ipairs(followersOf(p.UserId)) do alert(f, coinAlert(t, key, { kind = "call", who = p.Name, uid = p.UserId })) end
	return { ok = true }
end
function H.follow(p, uid, on)
	uid = tonumber(uid)
	local d = pdata(p.UserId)
	if not d or not uid or uid == p.UserId then return { ok = false } end
	d.follows = type(d.follows) == "table" and d.follows or {}
	local n = 0; for _ in pairs(d.follows) do n += 1 end
	if on and n >= 50 then return { ok = false, err = "Following 50 already" } end
	d.follows[tostring(uid)] = on and true or nil
	return { ok = true }
end
function H.rooms_get(p)
	local d = pdata(p.UserId) or {}
	local out, seenK = {}, {}
	for key, amt in pairs(d.portfolio or {}) do
		local t = tokens[key]
		if t and (tonumber(amt) or 0) >= ROOM_MIN then seenK[key] = true; local r = coinRow(key, t); r.pct = amt / 1e7; table.insert(out, r) end
	end
	for key, t in pairs(tokens) do
		if t.launcher == p.UserId and not seenK[key] then local r = coinRow(key, t); r.dev = true; table.insert(out, r) end
	end
	table.sort(out, function(a, b) return a.mc > b.mc end)
	return { rooms = out, min = ROOM_MIN }
end
function H.room_open(p, key)
	if type(key) ~= "string" or not holds(p.UserId, key) then return { ok = false, err = "Holders only" } end
	return { ok = true, msgs = rooms[key] or {} }
end
function H.room_send(p, key, text)
	if type(key) ~= "string" or type(text) ~= "string" or not holds(p.UserId, key) then return { ok = false, err = "Holders only" } end
	text = text:gsub("^%s+", ""):gsub("%s+$", ""):sub(1, 200)
	if #text == 0 then return { ok = false } end
	if os.clock() - (lastSay[p.UserId] or 0) < 1.2 then return { ok = false, err = "Slow down" } end
	lastSay[p.UserId] = os.clock()
	local okChat, can = pcall(function() return TextChatService:CanUserChatAsync(p.UserId) end)
	if okChat and can == false then return { ok = false, err = "Chat is off for your account" } end
	local ok, out = pcall(function()
		return TextService:FilterStringAsync(text, p.UserId, Enum.TextFilterContext.PublicChat):GetNonChatStringForBroadcastAsync()
	end)
	if not ok then return { ok = false, err = "Could not send" } end
	local m = { uid = p.UserId, name = p.Name, text = out, t = os.time(), id = HttpService:GenerateGUID(false) }
	roomPush(key, m)
	task.spawn(function() pcall(function() MessagingService:PublishAsync("TrenchRooms", { s = game.JobId, k = key, m = m }) end) end)
	return { ok = true }
end
function H.sniper_get(p)
	local d = pdata(p.UserId) or {}
	return { cfg = sniperOf(d), recent = #(snipes[p.UserId] or {}) }
end
function H.sniper_set(p, cfg)
	local d = pdata(p.UserId)
	if not d or type(cfg) ~= "table" then return { ok = false } end
	d.sniper = {
		on = cfg.on == true,
		maxMc = math.clamp(math.floor(tonumber(cfg.maxMc) or 5000), 500, 1000000),
		amt = math.clamp(math.floor((tonumber(cfg.amt) or 0.1) * 100 + 0.5) / 100, 0.01, 5),
		cap = math.clamp(math.floor(tonumber(cfg.cap) or 3), 1, 10),
	}
	return { ok = true, cfg = d.sniper }
end
-- instant trade presets (2026-10-23, user: an instant trade panel like Axiom's): three presets of four buy amounts (ROL)
-- and four sell percentages, kept in the save; StarterPlayerScripts.InstantTrade reads and edits them
local TP_DEFAULT = { { 0.1, 0.25, 0.5, 1 }, { 0.05, 0.1, 0.2, 0.5 }, { 0.5, 1, 2, 5 } }
local TP_SELL = { { 10, 25, 50, 100 }, { 10, 25, 50, 100 }, { 25, 50, 75, 100 } }
local function tpOf(d)
	local s = type(d.tradePresets) == "table" and d.tradePresets or {}
	local out = { active = math.clamp(math.floor(tonumber(s.active) or 1), 1, 3), sets = {} }
	for i = 1, 3 do
		local src = type(s.sets) == "table" and type(s.sets[i]) == "table" and s.sets[i] or {}
		local set = { buy = {}, sell = {} }
		for j = 1, 4 do
			local b = tonumber(type(src.buy) == "table" and src.buy[j]) or TP_DEFAULT[i][j]
			set.buy[j] = math.clamp(math.floor(b * 1000 + 0.5) / 1000, 0.01, 100)
			local v = tonumber(type(src.sell) == "table" and src.sell[j]) or TP_SELL[i][j]
			set.sell[j] = math.clamp(math.floor(v + 0.5), 1, 100)
		end
		out.sets[i] = set
	end
	return out
end
function H.tp_get(p) return tpOf(pdata(p.UserId) or {}) end
function H.tp_set(p, cfg)
	local d = pdata(p.UserId)
	if not d or type(cfg) ~= "table" then return { ok = false } end
	d.tradePresets = tpOf({ tradePresets = cfg })
	return { ok = true, cfg = d.tradePresets }
end
function H.merch_get(p)
	local d = pdata(p.UserId) or {}
	local mineK, out = {}, {}
	for key, amt in pairs(d.portfolio or {}) do
		local t = tokens[key]
		if t and (tonumber(amt) or 0) > 0 then mineK[key] = true; table.insert(out, coinRow(key, t)) end
	end
	for key, t in pairs(tokens) do if t.launcher == p.UserId and not mineK[key] then table.insert(out, coinRow(key, t)) end end
	table.sort(out, function(a, b) return a.mc > b.mc end)
	return { coins = out, posters = p:GetAttribute("Posters") or 0, posterSym = p:GetAttribute("PosterSym"),
		print = d.coinPrint and tokens[d.coinPrint] and show(d.coinPrint) or nil, plate = d.plateSym and tokens[d.plateSym] and show(d.plateSym) or nil,
		prices = { posters = POSTER_PRICE, print = PRINT_PRICE, plate = PLATE_PRICE } }
end
local function pay(p, price)
	local d = pdata(p.UserId)
	if not d or (d.dollars or 0) < price then return false end
	d.dollars -= price
	stats(p, d)
	return true
end
function H.buy(p, what, key)
	local t = type(key) == "string" and tokens[key]
	local d = pdata(p.UserId)
	if not d then return { ok = false } end
	if what == "remove_print" then d.coinPrint = nil; applyPrint(p); return { ok = true } end
	if what == "remove_plate" then d.plateSym = nil; return { ok = true, note = "Your next car spawn shows your name again" } end
	if not t then return { ok = false, err = "Pick a coin" } end
	if what == "posters" then
		if not pay(p, POSTER_PRICE) then return { ok = false, err = "Not enough cash" } end
		p:SetAttribute("Posters", (p:GetAttribute("Posters") or 0) + 5); p:SetAttribute("PosterSym", key)
		return { ok = true }
	elseif what == "print" then
		if not pay(p, PRINT_PRICE) then return { ok = false, err = "Not enough cash" } end
		d.coinPrint = key; applyPrint(p)
		return { ok = true }
	elseif what == "plate" then
		if not pay(p, PLATE_PRICE) then return { ok = false, err = "Not enough cash" } end
		d.plateSym = key
		return { ok = true }
	end
	return { ok = false }
end
function H.go_live(p, key) return goLive(p, key) end
-- the profile card (TrenchLifeClient: click a player)
function H.profile(p, uid)
	uid = tonumber(uid)
	local target = uid and Players:GetPlayerByUserId(uid)
	if not target then return { ok = false } end
	local d = pdata(uid) or {}
	local mine = pdata(p.UserId) or {}
	local launches, grads, top = devStats(uid)
	local mark = rugMark[uid]
	return { ok = true, uid = uid, name = target.Name, display = target.DisplayName,
		rank = _G.RBXfunRankOf and _G.RBXfunRankOf(d) or "", launches = launches, grads = grads, rugs = devRugs[uid] or 0,
		rugged = mark and mark.untilT > os.time() and mark.sym or nil, caller = scoreOf(uid), calls = calls[uid] and #calls[uid] or 0,
		pnl = tonumber(d.lifetimePnl) or 0, rate = rolUsd(), top = top, me = uid == p.UserId,
		following = type(mine.follows) == "table" and mine.follows[tostring(uid)] == true }
end
function H.graduates() return graduates end

FN.OnServerInvoke = function(player, action, ...)
	local h = H[action]
	if not h then return nil end
	local ok, res = pcall(h, player, ...)
	if not ok then warn("[TrenchLife] " .. tostring(action) .. ": " .. tostring(res)); return { ok = false, err = "Try again" } end
	return res
end
EV.OnServerEvent:Connect(function(player, action, a, b)
	if action == "poster" then placePoster(player, a, b) end
end)

------------------------------------------------------------------ the top-traders board on the town green (World.TownGreen.MarketBoard)
-- 2026-10-22 (user): instead of the market board, the best traders across every server: realised profit (data.lifetimePnl,
-- ROL) kept in OrderedDataStore TraderPnlV1 (x100, written every 2 min while it changes and when a player leaves).
-- Green enamel, brass, cream type as before; both faces of the board's Face part; refreshed every 60 s.
local pnlBoard = DSS:GetOrderedDataStore("TraderPnlV1")
local lastPnl = {}
local function writePnl(p)
	local d = pdata(p.UserId)
	local v = d and math.floor((tonumber(d.lifetimePnl) or 0) * 100)
	if not v or v == lastPnl[p.UserId] then return end
	lastPnl[p.UserId] = v
	pcall(function() pnlBoard:SetAsync(tostring(p.UserId), v) end)
end
task.spawn(function()
	task.wait(10)
	for _, p in ipairs(Players:GetPlayers()) do writePnl(p) end
	while true do task.wait(120); for _, p in ipairs(Players:GetPlayers()) do writePnl(p) end end
end)
Players.PlayerRemoving:Connect(writePnl)

local BOARD_BG, BOARD_GOLD, BOARD_CREAM = Color3.fromRGB(16, 38, 32), Color3.fromRGB(196, 160, 92), Color3.fromRGB(236, 228, 208)
local BOARD_DIM = Color3.fromRGB(150, 160, 146)
local function boardFace(part, face)
	local g = part:FindFirstChild("Leaders_" .. face.Name)
	if g then return g end
	for _, old in ipairs(part:GetChildren()) do if old:IsA("SurfaceGui") and old.Face == face then old:Destroy() end end
	g = Instance.new("SurfaceGui")
	g.Name = "Leaders_" .. face.Name; g.Face = face; g.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize; g.CanvasSize = Vector2.new(1200, 700)
	g.LightInfluence = 0.3; g.Brightness = 1.4; g.Parent = part
	local bg = Instance.new("Frame"); bg.Name = "BG"; bg.BackgroundColor3 = BOARD_BG; bg.BorderSizePixel = 0; bg.Size = UDim2.fromScale(1, 1); bg.Parent = g
	local rule = Instance.new("Frame"); rule.BackgroundTransparency = 1; rule.Position = UDim2.fromOffset(22, 22); rule.Size = UDim2.new(1, -44, 1, -44); rule.Parent = bg
	local st = Instance.new("UIStroke"); st.Color = BOARD_GOLD; st.Thickness = 3; st.Parent = rule
	local function txt(parent, name, t, font, size, color, x, y, w, h, align)
		local l = Instance.new("TextLabel"); l.Name = name; l.BackgroundTransparency = 1; l.Text = t; l.Font = font; l.TextSize = size; l.TextColor3 = color
		l.TextXAlignment = align or Enum.TextXAlignment.Left; l.Position = UDim2.fromOffset(x, y); l.Size = UDim2.fromOffset(w, h); l.TextTruncate = Enum.TextTruncate.AtEnd
		l.Parent = parent
		return l
	end
	txt(bg, "Title", "TOP TRADERS", Enum.Font.Garamond, 50, BOARD_GOLD, 60, 40, 600, 56)
	txt(bg, "Sub", "realised profit, every server", Enum.Font.Garamond, 26, BOARD_DIM, 62, 94, 600, 30)
	local div = Instance.new("Frame"); div.BackgroundColor3 = BOARD_GOLD; div.BorderSizePixel = 0; div.Position = UDim2.fromOffset(598, 150); div.Size = UDim2.fromOffset(2, 500); div.Parent = bg
	for i = 1, 10 do
		local col, rowI = (i <= 5) and 0 or 1, (i - 1) % 5
		local x, y = 60 + col * 560, 150 + rowI * 100
		local row = Instance.new("Frame"); row.Name = "Row" .. i; row.BackgroundTransparency = 1; row.Position = UDim2.fromOffset(x, y); row.Size = UDim2.fromOffset(520, 92); row.Parent = bg
		txt(row, "Rank", tostring(i), Enum.Font.Antique, i <= 3 and 46 or 38, i <= 3 and BOARD_GOLD or BOARD_DIM, 0, 14, 56, 60, Enum.TextXAlignment.Center)
		local av = Instance.new("ImageLabel"); av.Name = "Av"; av.BackgroundColor3 = Color3.fromRGB(28, 56, 48); av.Position = UDim2.fromOffset(66, 12); av.Size = UDim2.fromOffset(68, 68); av.Parent = row
		local ac = Instance.new("UICorner"); ac.CornerRadius = UDim.new(1, 0); ac.Parent = av
		local as = Instance.new("UIStroke"); as.Color = i <= 3 and BOARD_GOLD or Color3.fromRGB(60, 90, 80); as.Thickness = 2; as.Parent = av
		txt(row, "Who", "", Enum.Font.Garamond, 34, BOARD_CREAM, 150, 10, 360, 40)   -- not "Name": that is the Instance property
		txt(row, "Pnl", "", Enum.Font.Merriweather, 26, Color3.fromRGB(160, 214, 160), 150, 50, 360, 32)
	end
	txt(bg, "Empty", "No trades on the board yet.", Enum.Font.Garamond, 30, BOARD_DIM, 60, 300, 1080, 40, Enum.TextXAlignment.Center)
	return g
end
local function compact(n)
	if n >= 1e6 then return ("%.2fM"):format(n / 1e6) elseif n >= 1e3 then return ("%.1fK"):format(n / 1e3) end
	return ("%.1f"):format(n)
end
local leaderCache = {}
task.spawn(function()
	while true do
		local ok, pages = pcall(function() return pnlBoard:GetSortedAsync(false, 10) end)
		if ok and pages then
			local list = {}
			for _, e in ipairs(pages:GetCurrentPage()) do
				local uid = tonumber(e.key)
				if uid and e.value > 0 then table.insert(list, { uid = uid, name = nameOf(uid), pnl = e.value / 100 }) end
			end
			leaderCache = list
		end
		local tg = workspace:FindFirstChild("World") and workspace.World:FindFirstChild("TownGreen")
		local mb = tg and tg:FindFirstChild("MarketBoard")
		local face = mb and mb:FindFirstChild("Face")
		if face then
			local rate = rolUsd()
			for _, f in ipairs({ Enum.NormalId.Front, Enum.NormalId.Back }) do
				local bg = boardFace(face, f).BG
				bg.Empty.Visible = #leaderCache == 0
				for i = 1, 10 do
					local row, e = bg["Row" .. i], leaderCache[i]
					row.Visible = e ~= nil
					if e then
						row.Av.Image = "rbxthumb://type=AvatarHeadShot&id=" .. e.uid .. "&w=150&h=150"
						row.Who.Text = e.name
						row.Pnl.Text = ("+%s ROL  \u{00B7}  $%s"):format(compact(e.pnl), compact(e.pnl * rate))
					end
				end
			end
		end
		task.wait(60)
	end
end)
