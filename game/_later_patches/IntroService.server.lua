-- IntroService (ServerScriptService, 2026-10-19): bookkeeping for the intro story. ReplicatedFirst.WelcomeScreen asks
-- every player on every join whether to watch it (user's call); the story itself is all client-side. This script only
-- keeps two player attributes: IntroPending is true from joining until the welcome screen fires GameEvents.IntroDone
-- (intro watched or declined), so JobService's job hint never lands on top of the welcome screen; FirstJoin is true for
-- a brand-new save (Server's loadPlayerData marks data.introPending, cleared on IntroDone).
-- (Studio: workspace attribute ForceIntro = true marks every playtest as a first join.)
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local GameEvents = RS:WaitForChild("GameEvents")

local Done = GameEvents:FindFirstChild("IntroDone")
if not Done then Done = Instance.new("RemoteEvent"); Done.Name = "IntroDone"; Done.Parent = GameEvents end

local function pdata(p) local all = _G.BloxfunPlayerData; return all and all[p.UserId] end

local function onPlayer(p)
	-- everyone is "pending" until the welcome screen reports back (asked on every join), so the job hint waits for it
	p:SetAttribute("IntroPending", true)
	p:SetAttribute("FirstJoin", nil)
	local t0 = os.clock()
	local d = pdata(p)
	while p.Parent and not d and os.clock() - t0 < 30 do task.wait(0.2); d = pdata(p) end
	if p.Parent then
		p:SetAttribute("FirstJoin", (d ~= nil and d.introPending == true) or (RunService:IsStudio() and workspace:GetAttribute("ForceIntro") == true))
	end
end
Players.PlayerAdded:Connect(onPlayer)
for _, p in ipairs(Players:GetPlayers()) do task.spawn(onPlayer, p) end

Done.OnServerEvent:Connect(function(p)
	local d = pdata(p)
	if d then d.introPending = nil end
	p:SetAttribute("IntroPending", false)
end)
