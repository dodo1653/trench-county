-- PulseSocial (2026-10-20, user): creator fees, linked posts and dev info for the Pulse terminal.
--   Creator fees (pump.fun style): every buy and sell by someone else on a coin you launched pays you a cut of the
--   trade (Server ROYALTY_RATE, 0.5 %). It piles up per coin and you claim it as ROL from the terminal's
--   "Creator fees" tab, where it is shown in $ at the live ROL price. While you are in the same server it accrues in
--   your save (data.creatorFees); otherwise (offline, another server) it goes to a DataStore ledger that the claim
--   drains, so a creator never misses fees. Bot volume pays nothing (it would mint ROL from nothing).
--   Linked posts: before launching, the creator picks one of their own posts from the phone's Tweet app
--   (GameEvents.LinkPost); the launch takes it (_G.RBXTakeLinkedPost) and the coin carries it for good, with the dev's
--   display name, verified badge, Roblox join date and friend count (_G.RBXDevInfo) for the embed on Pulse rows.
-- Server.server.lua exports: _G.RBXGetTweet, _G.RBXTokenSnapshot, _G.RBXTokensBy, _G.RBXRolUsd; uses _G.BloxfunPlayerData.
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local DataStoreService = game:GetService("DataStoreService")

local events = RS:WaitForChild("GameEvents")
local function remote(class, name)
	local r = events:FindFirstChild(name)
	if not r then r = Instance.new(class); r.Name = name; r.Parent = events end
	return r
end
local LinkPost = remote("RemoteEvent", "LinkPost")
local CreatorFees = remote("RemoteFunction", "CreatorFees")
local Notify = events:WaitForChild("Notification")

local store
pcall(function() store = DataStoreService:GetDataStore("CreatorFeesV1") end)

local function pdata(uid)
	local all = _G.BloxfunPlayerData
	return all and all[uid]
end

---------------------------------------------------------------- dev info (cached per player)
local devCache = {}
local function friendCount(uid)
	local ok, pages = pcall(function() return Players:GetFriendsAsync(uid) end)
	if not ok or not pages then return nil end
	local n = 0
	while true do
		n += #pages:GetCurrentPage()
		if pages.IsFinished or n >= 1000 then break end
		local ok2 = pcall(function() pages:AdvanceToNextPageAsync() end)
		if not ok2 then break end
	end
	return n
end
_G.RBXDevInfo = function(plr)
	local c = devCache[plr.UserId]
	if c and os.clock() - c.at < 600 then return c.info end
	local info = {
		display = plr.DisplayName,
		verified = plr.HasVerifiedBadge == true,
		joined = os.time() - (plr.AccountAge or 0) * 86400,
		friends = friendCount(plr.UserId),
	}
	devCache[plr.UserId] = { at = os.clock(), info = info }
	return info
end

---------------------------------------------------------------- linked posts
local pendingPost = {}   -- [player] = { post = {...}, at = os.clock() }
LinkPost.OnServerEvent:Connect(function(plr, index)
	if index == nil or index == false then pendingPost[plr] = nil return end
	index = tonumber(index)
	local tw = index and _G.RBXGetTweet and _G.RBXGetTweet(index)
	if not tw or tw.author ~= plr.UserId then
		Notify:FireClient(plr, "You can only link your own posts.", Color3.fromRGB(255, 120, 90))
		return
	end
	local info = _G.RBXDevInfo(plr)
	pendingPost[plr] = { at = os.clock(), post = {
		index = tw.index, text = tw.text, time = tw.time, author = plr.UserId, handle = plr.Name,
		display = info.display, verified = info.verified, joined = info.joined, friends = info.friends,
	} }
end)
_G.RBXTakeLinkedPost = function(plr)
	local p = pendingPost[plr]
	pendingPost[plr] = nil
	if p and os.clock() - p.at < 1800 then return p.post end
	return nil
end
Players.PlayerRemoving:Connect(function(p) pendingPost[p] = nil end)

---------------------------------------------------------------- creator fees: the offline ledger
local pending = {}   -- [uid] = { [symbol] = rol } not yet written to the store
_G.RBXCreatorFeeOffline = function(uid, symbol, rol)
	if type(uid) ~= "number" or uid <= 0 or rol <= 0 then return end
	pending[uid] = pending[uid] or {}
	pending[uid][symbol] = (pending[uid][symbol] or 0) + rol
end
local function flush()
	if not store then return end
	local batch = pending
	pending = {}
	for uid, fees in pairs(batch) do
		local ok = pcall(function()
			store:UpdateAsync("u_" .. uid, function(old)
				old = type(old) == "table" and old or { fees = {}, total = 0 }
				old.fees = old.fees or {}
				for sym, v in pairs(fees) do
					old.fees[sym] = (old.fees[sym] or 0) + v
					old.total = (old.total or 0) + v
				end
				return old
			end)
		end)
		if not ok then   -- keep it for the next flush
			pending[uid] = pending[uid] or {}
			for sym, v in pairs(fees) do pending[uid][sym] = (pending[uid][sym] or 0) + v end
		end
		task.wait(0.2)
	end
end
task.spawn(function() while true do task.wait(45); flush() end end)
game:BindToClose(flush)

-- what the ledger holds for this player (read, or read-and-empty when claiming)
local function ledger(uid, take)
	local fees = {}
	if pending[uid] then for s, v in pairs(pending[uid]) do fees[s] = v end end
	if take then pending[uid] = nil end
	if not store then return fees end
	local ok, val = pcall(function()
		if take then
			local got
			store:UpdateAsync("u_" .. uid, function(old)
				got = type(old) == "table" and old.fees or {}
				return { fees = {}, total = 0 }
			end)
			return got
		end
		local v = store:GetAsync("u_" .. uid)
		return type(v) == "table" and v.fees or {}
	end)
	if ok and type(val) == "table" then
		for s, v in pairs(val) do fees[s] = (fees[s] or 0) + (tonumber(v) or 0) end
	elseif take then
		-- the store refused: give back what we took from memory
		for s, v in pairs(fees) do _G.RBXCreatorFeeOffline(uid, s, v) end
		return {}
	end
	return fees
end

---------------------------------------------------------------- the terminal tab
local lastCall = {}
CreatorFees.OnServerInvoke = function(plr, action, symbol)
	local now = os.clock()
	if lastCall[plr] and now - lastCall[plr] < 0.5 then return { ok = false, err = "slow" } end
	lastCall[plr] = now
	local data = pdata(plr.UserId)
	if not data then return { ok = false, err = "no_data" } end
	data.creatorFees = data.creatorFees or {}
	data.creatorFeesLifetime = data.creatorFeesLifetime or {}
	local rate = _G.RBXRolUsd and _G.RBXRolUsd() or 110

	if action == "claim" then
		-- everything from the ledger lands in the save first (and counts toward lifetime), then the claim takes
		-- one coin or all of it
		local off = ledger(plr.UserId, true)
		for sym, v in pairs(off) do
			if v > 0 then
				data.creatorFees[sym] = (data.creatorFees[sym] or 0) + v
				data.creatorFeesLifetime[sym] = (data.creatorFeesLifetime[sym] or 0) + v
			end
		end
		local total = 0
		if type(symbol) == "string" and symbol ~= "" then
			total = data.creatorFees[symbol] or 0
			data.creatorFees[symbol] = nil
		else
			for _, v in pairs(data.creatorFees) do total += v end
			data.creatorFees = {}
		end
		if total <= 0 then return { ok = false, err = "nothing" } end
		data.money = (data.money or 0) + total
		data.creatorFeesClaimed = (data.creatorFeesClaimed or 0) + total
		local rank = _G.RBXfunRankOf and _G.RBXfunRankOf(data) or "Newcomer"
		events.UpdateStats:FireClient(plr, data.money, data.points, rank, data.dollars)
		Notify:FireClient(plr, string.format("Claimed %.4f ROL in creator fees ($%.2f).", total, total * rate), Color3.fromRGB(80, 255, 120))
		return { ok = true, rol = total, usd = total * rate }
	end

	-- "get": every coin you launched, with what it owes you
	local off = ledger(plr.UserId, false)
	local coins = (_G.RBXTokensBy and _G.RBXTokensBy(plr.UserId)) or {}
	local rows, unclaimed, lifetime = {}, 0, 0
	local seen = {}
	for _, snap in ipairs(coins) do
		local sym = snap.symbol
		seen[sym] = true
		local u = (data.creatorFees[sym] or 0) + (off[sym] or 0)
		local life = (data.creatorFeesLifetime[sym] or 0) + (off[sym] or 0)
		unclaimed += u; lifetime += life
		table.insert(rows, {
			symbol = sym, name = snap.name, iconSeed = snap.iconSeed, iconHue = snap.iconHue, iconHue2 = snap.iconHue2,
			marketCap = snap.marketCap, volume24h = snap.volume24h, phase = snap.phase, launchedAt = snap.launchedAt,
			unclaimed = u, lifetime = life,
		})
	end
	for sym, v in pairs(data.creatorFees) do if not seen[sym] then unclaimed += v end end
	table.sort(rows, function(a, b)
		if (a.unclaimed > 0) ~= (b.unclaimed > 0) then return a.unclaimed > 0 end
		return (a.launchedAt or 0) > (b.launchedAt or 0)
	end)
	return { ok = true, rows = rows, unclaimed = unclaimed, lifetime = lifetime,
		claimed = data.creatorFeesClaimed or 0, rolUsd = rate, rate = 0.005 }
end
Players.PlayerRemoving:Connect(function(p) lastCall[p] = nil end)
print("[PulseSocial] ready")
