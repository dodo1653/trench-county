-- StarterPlayerScripts.FunnelClient (2026-10-24, user: funnels). Tells ServerScriptService.Funnels when a window that only
-- the client sees opens: trading (the Pulse terminal, the PC desktop or the phone's trading app), a coin page, the launch
-- form, the car book, the "Add funds" store and its purchase prompt. Each name goes once per opening; the server keeps
-- what counts (once per session, whitelisted). Other scripts can report too: _G.TCFunnel("store_prompt").
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local MarketplaceService = game:GetService("MarketplaceService")
local player = Players.LocalPlayer
local pg = player:WaitForChild("PlayerGui")
local remote = RS:WaitForChild("GameEvents"):WaitForChild("FunnelStep", 60)
if not remote then return end

local function send(ev) pcall(function() remote:FireServer(ev) end) end
_G.TCFunnel = send

local function shown(g)
	while g and g:IsA("GuiObject") do
		if not g.Visible then return false end
		g = g.Parent
	end
	return g == nil or not g:IsA("LayerCollector") or g.Enabled
end

-- found once, looked up again if the gui is rebuilt
local cache = {}
local function find(key, fn)
	local inst = cache[key]
	if inst and inst.Parent then return inst end
	inst = fn()
	cache[key] = inst
	return inst
end
local function terminal() return pg:FindFirstChild("PulseTerminal") end
local function coinPage()
	return find("coin", function()
		local t = terminal()
		return t and t:FindFirstChild("CoinDetail", true)
	end)
end
local function launchForm()   -- Client's launch modal: an unnamed 540 x 620 frame in the terminal
	return find("launch", function()
		local t = terminal()
		local win = t and t:FindFirstChild("Terminal")
		for _, f in ipairs(win and win:GetChildren() or {}) do
			if f:IsA("Frame") and f.Size.X.Offset == 540 and f.Size.Y.Offset == 620 then return f end
		end
		return nil
	end)
end
local function phoneApp() return find("phone", function() return pg:FindFirstChild("BloxFunScreen", true) end) end

local was = {}
local function edge(key, on, ev)
	if on and not was[key] then send(ev) end
	was[key] = on
end

task.spawn(function()
	while true do
		task.wait(0.5)
		local term = terminal()
		local os_ = pg:FindFirstChild("TrenchOS")
		local app = phoneApp()
		local trading = (term and term.Enabled) or (os_ and os_.Enabled) or (app and shown(app))
		edge("trading", trading == true, "trading_open")
		local cp = coinPage()
		edge("coin", (term and term.Enabled and cp and shown(cp)) == true, "coin_open")
		local lf = launchForm()
		edge("launch", (term and term.Enabled and lf and shown(lf)) == true, "launch_open")
		local book = pg:FindFirstChild("CarDealershipUI")
		edge("book", (book and book.Enabled) == true, "carbook_open")
		local store = pg:FindFirstChild("TCStore")
		edge("store", (store and store.Enabled) == true, "store_open")
	end
end)

-- a Robux purchase prompt shown from anywhere in the game (the store card, the HUD "+")
for _, sig in ipairs({ "PromptGamePassPurchaseRequested", "PromptProductPurchaseRequested", "PromptPurchaseRequested" }) do
	pcall(function() MarketplaceService[sig]:Connect(function() send("store_prompt") end) end)
end
