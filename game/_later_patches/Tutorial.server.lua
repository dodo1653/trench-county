-- ServerScriptService.Tutorial (2026-10-24, user: "people are beginners: a UI telling you what to do exactly in gameplay if
-- it's your first time"). A guided first session after the intro, shown by StarterPlayerScripts.TutorialClient.
-- Only for brand-new saves (Server marks them introPending) or in Studio with workspace attribute ForceTutorial = true.
-- Progress lives in the save (data.tutorial = { s = step } / { done = true }), so leaving and coming back resumes it.
-- Steps (texts live in the client):
--   1 Welcome (Next)          2 Get some ROL (a swap)        3 Open the market (trading opens)
--   4 Pick a coin (a coin page or a buy)   5 Buy a little (a buy)   6 Sell it (a sell)
--   7 Back to cash (Next)     8 Short on money? (Next)       9 Spend it (Finish)
-- A step is done by what the player really does, told by Funnels (_G.RBXTutorialEvent: got_rol / trading_open /
-- coin_open / buy / sell): doing a later step first skips ahead. Next / Finish / Skip come from the client. Each step
-- reached is also logged as a Roblox funnel ("Tutorial") to see where beginners drop off.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local AnalyticsService = game:GetService("AnalyticsService")
local HttpService = game:GetService("HttpService")
local GE = game:GetService("ReplicatedStorage"):WaitForChild("GameEvents")

local remote = GE:FindFirstChild("Tutorial")
if not remote then remote = Instance.new("RemoteEvent"); remote.Name = "Tutorial"; remote.Parent = GE end

local api
repeat api = _G.RBXMarketApi; if not api then task.wait(0.5) end until api

local STEPS = {
	{ name = "Welcome", ack = true },
	-- each step lists every action that proves it (a buy proves the market was open and a coin picked; opening the market
	-- does not prove you have ROL, so it never skips the swap)
	{ name = "Get some ROL", ev = { got_rol = true, buy = true, sell = true } },
	{ name = "Open the market", ev = { trading_open = true, coin_open = true, buy = true, sell = true } },
	{ name = "Pick a coin", ev = { coin_open = true, buy = true, sell = true } },
	{ name = "Buy a little", ev = { buy = true, sell = true } },
	{ name = "Sell it", ev = { sell = true } },
	{ name = "Back to cash", ack = true },
	{ name = "Short on money", ack = true },
	{ name = "Spend it", ack = true },
}
local IS_STUDIO = RunService:IsStudio()
local function mark(player, what) if IS_STUDIO then player:SetAttribute("TutorialDebug", what) end end   -- Studio: where it is
local live = {}   -- player -> { started = bool, session = guid }

local function tut(player)
	local d = api.playerData[player.UserId]
	return d and d.tutorial, d
end
local function push(player)
	local t = tut(player)
	local st = live[player]
	if not t or not st or not st.started then return end
	if t.done then remote:FireClient(player, { done = true }) return end
	remote:FireClient(player, { step = t.s, total = #STEPS })
end
local function reach(player, s)
	local t = tut(player)
	local st = live[player]
	if not t or t.done or not st then return end
	if s > #STEPS then
		t.done, t.s = true, nil
		pcall(AnalyticsService.LogFunnelStepEvent, AnalyticsService, player, "Tutorial", st.session, #STEPS + 1, "Finished")
	else
		t.s = s
		pcall(AnalyticsService.LogFunnelStepEvent, AnalyticsService, player, "Tutorial", st.session, s, STEPS[s].name)
	end
	push(player)
end

-- what the player did (Funnels calls this for every event it sees)
_G.RBXTutorialEvent = function(player, ev)
	local t = tut(player)
	local st = live[player]
	if not t or t.done or not t.s or not st or not st.started then return end
	-- the current step and any that follow it which the same action proves; never past a card waiting for Next
	local k = t.s
	while k <= #STEPS and not STEPS[k].ack and STEPS[k].ev and STEPS[k].ev[ev] do k += 1 end
	if k > t.s then reach(player, k) end
end

remote.OnServerEvent:Connect(function(player, what)
	local t = tut(player)
	local st = live[player]
	if not t or not st then return end
	if what == "ready" then push(player) return end
	if t.done then return end
	if what == "ack" and t.s and STEPS[t.s] and STEPS[t.s].ack then
		local now = os.clock()
		if now - (st.lastAck or 0) < 0.4 then return end
		st.lastAck = now
		reach(player, t.s + 1)
	elseif what == "skip" then
		t.done, t.s, t.skipped = true, nil, true
		pcall(AnalyticsService.LogCustomEvent, AnalyticsService, player, "TutorialSkipped")
		push(player)
	end
end)

local function start(player)
	local st = live[player]
	local t = tut(player)
	if not st or st.started or not t or t.done then return end
	st.started = true
	if t.s == 1 or not t.s then t.s = t.s or 1 end
	pcall(AnalyticsService.LogFunnelStepEvent, AnalyticsService, player, "Tutorial", st.session, t.s, STEPS[t.s].name)
	push(player)
end

-- The save table can be swapped after joining (Server fills in defaults, then the loaded save replaces them), so nothing
-- is decided from the first table seen: while the welcome screen / intro runs we only watch for signs of a brand-new
-- save (introPending, which Server sets and IntroService clears when the intro is passed; FirstJoin live), and the
-- decision is made on whatever save is current once the intro is over.
local function join(player)
	local st = { session = HttpService:GenerateGUID(false) }
	live[player] = st
	mark(player, "joined")
	local seenIntro = false
	for tries = 1, 1200 do
		if not player.Parent then return end
		local d = api.playerData[player.UserId]
		if d and d.introPending == true then st.isNew = true end
		if not IS_STUDIO and player:GetAttribute("FirstJoin") == true then st.isNew = true end
		local pending = player:GetAttribute("IntroPending")
		if pending == true then seenIntro = true end
		if d and pending == false then break end
		if d and pending == nil and not seenIntro and tries > 240 then break end   -- no welcome screen at all (2 min)
		task.wait(0.5)
	end
	task.wait(1.5)
	local d = api.playerData[player.UserId]
	if not d or not player.Parent then return end
	if IS_STUDIO and workspace:GetAttribute("ForceTutorial") == true then
		d.tutorial = { s = 1, forced = true, v = 1 }
	elseif d.tutorial and (d.tutorial.forced or d.tutorial.v ~= 1) then
		d.tutorial = { done = true, old = true, v = 1 }   -- Studio test runs never carry over into real play
	elseif d.tutorial == nil then
		-- a brand-new save takes the tutorial; everyone who played before it existed does not
		d.tutorial = st.isNew and { s = 1, v = 1 } or { done = true, old = true, v = 1 }
	end
	mark(player, "decided " .. (d.tutorial.done and "done" or ("step " .. tostring(d.tutorial.s))))
	if d.tutorial.done then return end
	start(player)
	mark(player, "started " .. tostring(st.started))
end
Players.PlayerAdded:Connect(function(p) task.spawn(join, p) end)
for _, p in ipairs(Players:GetPlayers()) do task.spawn(join, p) end
Players.PlayerRemoving:Connect(function(p) live[p] = nil end)
