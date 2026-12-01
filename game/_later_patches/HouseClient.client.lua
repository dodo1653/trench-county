-- HouseClient (2026-10-20): the owner's side of the houses (HouseService, BuildScripts.Homes).
--   * the Lock blockers in each doorway are solid for everyone but the house's owner (set locally: your client moves
--     your character and your car, so only you pass)
--   * house prompts (coffee, bed, fire, the PC) only show for the owner
--   * lying on a bed: Space gets you up
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local CS = game:GetService("CollectionService")
local UIS = game:GetService("UserInputService")
local player = Players.LocalPlayer
local HouseAction = RS:WaitForChild("GameEvents"):WaitForChild("HouseAction", 30)

local function houseOf(inst)
	local h = inst
	while h and not (h:IsA("Model") and h:GetAttribute("Homes")) do h = h.Parent end
	return h
end
local function mine(h) return h and h:GetAttribute("Owner") == player.UserId end

local function applyLock(part)
	local h = houseOf(part)
	part.CanCollide = not mine(h)
end
local function applyPrompt(pr)
	local h = houseOf(pr)
	if h then pr.Enabled = mine(h) end
end
local function refresh(h)
	for _, d in ipairs(h:GetDescendants()) do
		if CS:HasTag(d, "HouseLock") then applyLock(d)
		elseif d:IsA("ProximityPrompt") and (CS:HasTag(d, "HousePrompt") or d.Name == "PCPrompt") then applyPrompt(d) end
	end
end
local hooked = {}
local function hookHouse(h)
	if hooked[h] or not h:IsA("Model") or not h:GetAttribute("Homes") then return end
	hooked[h] = true
	h:GetAttributeChangedSignal("Owner"):Connect(function() refresh(h) end)
	h.DescendantAdded:Connect(function(d)
		if CS:HasTag(d, "HouseLock") then applyLock(d)
		elseif d:IsA("ProximityPrompt") then task.defer(applyPrompt, d) end
	end)
	refresh(h)
end
task.spawn(function()
	local world = workspace:WaitForChild("World", 60)
	local root = world and world:WaitForChild("Houses", 60)
	if not root then return end
	for _, h in ipairs(root:GetChildren()) do hookHouse(h) end
	root.ChildAdded:Connect(function(h) task.defer(hookHouse, h) end)
	-- streaming can bring a house in late, and HouseService sets Owner after a moment
	while true do
		task.wait(5)
		for _, h in ipairs(root:GetChildren()) do if hooked[h] then refresh(h) else hookHouse(h) end end
	end
end)

UIS.InputBegan:Connect(function(input, gp)
	if gp or input.KeyCode ~= Enum.KeyCode.Space then return end
	local ch = player.Character
	if ch and ch:GetAttribute("LyingDown") and HouseAction then HouseAction:FireServer("getup") end
end)
