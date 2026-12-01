-- ServerScriptService.Funnels (2026-10-24, user: "setup funnels for the game"). Roblox's own funnel analytics
-- (Creator Hub > Analytics > Funnels), logged with AnalyticsService:
--   Onboarding (new players only, each step once ever, always in order):
--     1 Joined, 2 Past the welcome screen, 3 Opened trading, 4 Got ROL, 5 First buy, 6 First sell, 7 First purchase in town
--     A step that happens early waits for the ones before it (a phone swap before the first terminal visit logs both,
--     in order, once trading is opened); progress is saved in data.funnels, so it carries across sessions.
--   Trading (once per play session): 1 Opened trading, 2 Opened a coin, 3 Bought, 4 Sold
--   Launch (once per play session): 1 Opened the launch form, 2 Launched a coin, 3 Someone else bought it
--   Car (once per play session): 1 Opened the car book, 2 Bought a car, 3 Drove their own car
--   Store (every time "Add funds" opens): 1 Opened the store, 2 Purchase prompt, 3 Purchased
-- What the server sees itself: trades (wrapping _G.RBXTrade, which the TradeCoin remote, the sniper and the soapbox
-- all go through), ROL in the wallet, launches (tokens), purchases (owned-item tables in the save), Robux purchases,
-- the welcome screen's IntroDone, a seat in your own car. What only the client sees (a window opening) comes from
-- StarterPlayerScripts.FunnelClient over GameEvents.FunnelStep, whitelisted and once per name per session.
local Players = game:GetService("Players")
local AnalyticsService = game:GetService("AnalyticsService")
local HttpService = game:GetService("HttpService")
local MarketplaceService = game:GetService("MarketplaceService")
local RS = game:GetService("ReplicatedStorage")
local GE = RS:WaitForChild("GameEvents")

local remote = GE:FindFirstChild("FunnelStep")
if not remote then remote = Instance.new("RemoteEvent"); remote.Name = "FunnelStep"; remote.Parent = GE end

local api
repeat api = _G.RBXMarketApi; if not api then task.wait(0.5) end until api
local function dataOf(p) return api.playerData[p.UserId] end

local ONBOARDING = { "Joined", "Past the welcome screen", "Opened trading", "Got ROL", "First buy", "First sell", "First purchase in town" }
local FUNNELS = {
	Trading = { "Opened trading", "Opened a coin", "Bought", "Sold" },
	Launch = { "Opened the launch form", "Launched a coin", "Someone else bought it" },
	Car = { "Opened the car book", "Bought a car", "Drove their own car" },
	Store = { "Opened the store", "Purchase prompt", "Purchased" },
}
-- event -> { onboarding step, funnel, funnel step }
local EVENTS = {
	joined = { 1 }, welcome = { 2 },
	trading_open = { 3, "Trading", 1 }, coin_open = { nil, "Trading", 2 },
	got_rol = { 4 }, buy = { 5, "Trading", 3, "started" }, sell = { 6, "Trading", 4, "started" },
	purchase = { 7 },
	launch_open = { nil, "Launch", 1 }, launched = { nil, "Launch", 2, "all" }, launch_bought = { nil, "Launch", 3 },
	carbook_open = { nil, "Car", 1 }, car_bought = { 7, "Car", 2, "all" }, car_drove = { nil, "Car", 3 },
	store_open = { nil, "Store", 1 }, store_prompt = { nil, "Store", 2 }, store_bought = { nil, "Store", 3, "all" },
}
local CLIENT_OK = { trading_open = true, coin_open = true, launch_open = true, carbook_open = true, store_open = true, store_prompt = true }

local state = {}   -- player -> { sessions = { funnel = id }, steps = { funnel = { step = true } }, seen = {}, ... }

local IS_STUDIO = game:GetService("RunService"):IsStudio()
local function log(fn, ...)
	if IS_STUDIO then print("[Funnels]", select(2, ...)) end   -- Studio: shows each step in the output
	local ok, err = pcall(fn, AnalyticsService, ...)
	if not ok then warn("[Funnels]", err) end
end

local function onboarding(player, st, step)
	local d = dataOf(player)
	if not d or not st.onbNew then return end
	d.funnels = d.funnels or {}
	local f = d.funnels
	f.done = f.done or {}
	f.done[tostring(step)] = true
	f.onb = f.onb or 0
	while f.done[tostring(f.onb + 1)] and f.onb < #ONBOARDING do
		f.onb += 1
		log(AnalyticsService.LogOnboardingFunnelStepEvent, player, f.onb, ONBOARDING[f.onb])
	end
end

-- fill: "all" = this step can only be reached through the earlier ones (buying a car needs the car book), so they are
-- logged first if the window report was missed; "started" = fill only when step 1 was seen (a buy from the phone needs a
-- coin page but a sniper buy needs no window at all, so a run that never opened trading is left out)
local function funnelStep(player, st, name, step, fill)
	local steps = st.steps[name]
	if not steps then steps = {}; st.steps[name] = steps end
	if steps[step] then return end
	if step > 1 and not steps[step - 1] then
		if not (fill == "all" or (fill == "started" and steps[1])) then return end
		for s = 1, step - 1 do if not steps[s] then funnelStep(player, st, name, s) end end
	end
	steps[step] = true
	st.sessions[name] = st.sessions[name] or HttpService:GenerateGUID(false)
	log(AnalyticsService.LogFunnelStepEvent, player, name, st.sessions[name], step, FUNNELS[name][step])
end

local function event(player, ev)
	local st = state[player]
	local def = EVENTS[ev]
	if not st or not def then return end
	if _G.RBXTutorialEvent then task.spawn(_G.RBXTutorialEvent, player, ev) end   -- the first-time guide (Tutorial)
	if def[1] then onboarding(player, st, def[1]) end
	if def[2] then
		if def[2] == "Store" and def[3] == 1 then st.sessions.Store = nil; st.steps.Store = nil end   -- every opening is a new run
		funnelStep(player, st, def[2], def[3], def[4])
	end
end
_G.RBXFunnel = event

remote.OnServerEvent:Connect(function(player, ev)
	if type(ev) ~= "string" or not CLIENT_OK[ev] then return end
	local st = state[player]
	if not st then return end
	local now = os.clock()
	if now - (st.lastClient or 0) < 0.25 then return end
	st.lastClient = now
	event(player, ev)
end)

-- the welcome screen's "continue" (IntroService keeps the same remote)
local introDone = GE:WaitForChild("IntroDone", 30)
if introDone then introDone.OnServerEvent:Connect(function(p) event(p, "welcome") end) end

-- trades: everything goes through _G.RBXTrade (the TradeCoin remote looks it up on every call)
task.spawn(function()
	local orig
	repeat orig = _G.RBXTrade; if not orig then task.wait(0.5) end until orig
	_G.RBXTrade = function(player, symbol, action, amount, ...)
		local d = typeof(player) == "Instance" and dataOf(player)
		local before = d and d.portfolio and type(symbol) == "string" and d.portfolio[symbol] or 0
		local res = table.pack(orig(player, symbol, action, amount, ...))
		if d then
			local after = d.portfolio and d.portfolio[symbol] or 0
			if action == "buy" and after > before then
				event(player, "buy")
				local t = api.tokens[symbol]
				local dev = t and t.launcher and Players:GetPlayerByUserId(t.launcher)
				if dev and dev ~= player then event(dev, "launch_bought") end
			elseif action == "sell" and after < before then
				event(player, "sell")
			end
		end
		return table.unpack(res, 1, res.n)
	end
end)

-- Robux store: a purchase from the store card counts (RobuxShop grants it; this only logs)
MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, _, bought) if bought then event(player, "store_bought") end end)
MarketplaceService.PromptProductPurchaseFinished:Connect(function(userId, _, bought)
	local p = bought and Players:GetPlayerByUserId(userId)
	if p then event(p, "store_bought") end
end)

-- what the save shows: ROL, launches, purchases; and a seat in your own car
local OWNED = { "ownedCars", "ownedVehicles", "ownedWeapons", "ownedClothing", "ownedLuxury" }
local function count(t) local n = 0; if type(t) == "table" then for _ in pairs(t) do n += 1 end end return n end
local function owned(d)
	local n = 0
	for _, k in ipairs(OWNED) do n += count(d[k]) end
	return n
end
local function launches(uid, since)   -- coins this player launched since joining (old coins load from the registry later)
	local n = 0
	for _, t in pairs(api.tokens) do if t.launcher == uid and (tonumber(t.launchedAt) or 0) >= since then n += 1 end end
	return n
end
local function cars(d) return count(d.ownedCars) + count(d.ownedVehicles) end
local function houses(p)
	local n = 0
	for k, v in pairs(p:GetAttributes()) do if k:match("^OwnsHouse_") and v then n += 1 end end
	return n
end

local function watch(player)
	local st = { sessions = {}, steps = {}, joinedAt = os.clock() }
	state[player] = st
	local d
	for _ = 1, 60 do d = dataOf(player); if d then break end; task.wait(1) end
	if not d or not player.Parent then return end
	d.funnels = d.funnels or {}
	if d.funnels.v ~= 2 then
		-- only a brand-new save takes part in onboarding (Server marks it introPending until the welcome screen is passed);
		-- not FirstJoin, which Studio's ForceIntro also sets
		d.funnels.v = 2
		d.funnels.new = d.introPending == true
	end
	st.onbNew = d.funnels.new == true
	event(player, "joined")
	local since = os.time() - 5
	local base = { rol = d.money or 0, owned = owned(d), cars = cars(d), launches = launches(player.UserId, since), houses = houses(player) }
	while player.Parent do
		task.wait(2)
		d = dataOf(player)
		if not d then continue end
		if (d.money or 0) > base.rol + 1e-9 or (base.rol > 0 and not st.rolSeen) then
			st.rolSeen = true
			event(player, "got_rol")
		end
		base.rol = math.min(base.rol, d.money or 0)
		local o, c, h, l = owned(d), cars(d), houses(player), launches(player.UserId, since)
		if c > base.cars then event(player, "car_bought") end
		if o > base.owned or h > base.houses then event(player, "purchase") end
		if l > base.launches then event(player, "launched") end
		base.owned, base.cars, base.houses, base.launches = o, c, h, l
		-- driving: seated in the driver's seat of a car you own
		local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		local seat = hum and hum.SeatPart
		if seat and seat:IsA("VehicleSeat") then
			local car = seat:FindFirstAncestorWhichIsA("Model")
			while car and car.Parent and car.Parent:IsA("Model") do car = car.Parent end
			local owner = car and (car:GetAttribute("OwnerId") or car:GetAttribute("Owner") or car:GetAttribute("OwnerUserId"))
			if owner == player.UserId or owner == player.Name then event(player, "car_drove") end
		end
	end
end
Players.PlayerAdded:Connect(function(p) task.spawn(watch, p) end)
for _, p in ipairs(Players:GetPlayers()) do task.spawn(watch, p) end
Players.PlayerRemoving:Connect(function(p) state[p] = nil end)
