-- PhoneService: the 3D phone (ServerStorage.PhoneModel, rbxfun-assets/blender/phone.py) sits in a player's right
-- hand while their phone UI is open, so everyone sees them on it. Hidden while they hold a tool (guns / heals
-- own the hands) or drive. Character attribute "PhoneOut" drives the arm pose (StarterPlayerScripts.PhonePose).
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local ev = RS:WaitForChild("GameEvents"):WaitForChild("PhoneHold")
local TEMPLATE = game:GetService("ServerStorage"):WaitForChild("PhoneModel")
-- grip in Right Arm space for the PhonePose arm angle (fitted on an R6 rig: screen faces the eyes)
local GRIP = CFrame.new(-0.028, -1.252, -0.315) * CFrame.fromEulerAnglesXYZ(0.9313, 0.7249, -2.6177)

local want = {}
local lastToggle = {}

local function refresh(plr)
	local char = plr.Character
	if not char then return end
	local arm = char:FindFirstChild("Right Arm")
	local hum = char:FindFirstChildOfClass("Humanoid")
	local cur = char:FindFirstChild("HeldPhone")
	local driving = plr:GetAttribute("Driving") or (hum and hum.SeatPart and hum.SeatPart:IsA("VehicleSeat"))
	local show = want[plr] and arm and hum and hum.Health > 0 and not char:FindFirstChildOfClass("Tool") and not driving
	if show and not cur then
		local m = TEMPLATE:Clone()
		m.Name = "HeldPhone"
		local w = Instance.new("Weld")
		w.Part0 = arm; w.Part1 = m.PrimaryPart; w.C0 = GRIP; w.Parent = m.PrimaryPart
		m.Parent = char
		char:SetAttribute("PhoneOut", true)
	elseif not show then
		if cur then cur:Destroy() end
		char:SetAttribute("PhoneOut", nil)
	end
end

ev.OnServerEvent:Connect(function(plr, on)
	local now = os.clock()
	if lastToggle[plr] and now - lastToggle[plr] < 0.1 then return end
	lastToggle[plr] = now
	want[plr] = on == true
	refresh(plr)
end)

local function hookCharacter(plr, char)
	want[plr] = false
	char.ChildAdded:Connect(function(c) if c:IsA("Tool") then refresh(plr) end end)
	char.ChildRemoved:Connect(function(c) if c:IsA("Tool") then task.defer(refresh, plr) end end)
	local hum = char:WaitForChild("Humanoid", 10)
	if hum then
		hum.Seated:Connect(function() task.defer(refresh, plr) end)
		hum.Died:Connect(function() want[plr] = false; refresh(plr) end)
	end
end
local function hookPlayer(plr)
	plr.CharacterAdded:Connect(function(c) hookCharacter(plr, c) end)
	plr:GetAttributeChangedSignal("Driving"):Connect(function() refresh(plr) end)
	if plr.Character then hookCharacter(plr, plr.Character) end
end
Players.PlayerAdded:Connect(hookPlayer)
for _, p in ipairs(Players:GetPlayers()) do hookPlayer(p) end
Players.PlayerRemoving:Connect(function(p) want[p] = nil; lastToggle[p] = nil end)
