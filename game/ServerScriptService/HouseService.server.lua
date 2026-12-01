-- HouseService (2026-10-20, user: houses locked for everyone but the owner, your own PC, a coffee machine, your car in
-- your garage, beds and seats that work). Works on the houses BuildScripts.Homes makes (model attribute "Homes").
--   Ownership in a server: the save says which houses you bought (player attribute OwnsHouse_<n>, Server). Each house
--   in a server belongs to ONE owner: the first player here who owns it; when they leave it passes to the next owner
--   present. Model attributes Owner (userId) / OwnerName. Server's BuyHouse asks _G.RBXHouseTakenBy so nobody buys a
--   house someone else is living in here. The FOR SALE board hides while someone lives there.
--   Locks: the Lock blockers stay solid on the server; HouseClient makes them passable for the owner only (the owner's
--   client simulates their own character and car), so nobody else gets through the doors.
--   Doors: the front door swings open while the owner is near it; the garage door rises while the owner (or their car)
--   is near it.
--   Prompts (owner only, checked here): Make a coffee (a real drink, JobService), Lie down (on the bed; jump or the
--   prompt again to get up), Light the fire. The PC is a normal PC station (PCSeatingHandler checks the owner).
--   The garage: when the owner is in the server, their best car waits in bay 1 (CarDealership _G.RBXSpawnCarAt), unless
--   they already have a car out.
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local CS = game:GetService("CollectionService")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")

local events = RS:WaitForChild("GameEvents")
local Notify = events:WaitForChild("Notification")
local function remote(class, name)
	local r = events:FindFirstChild(name)
	if not r then r = Instance.new(class); r.Name = name; r.Parent = events end
	return r
end
local HouseAction = remote("RemoteEvent", "HouseAction")

local function houses()
	local out = {}
	local root = workspace:FindFirstChild("World") and workspace.World:FindFirstChild("Houses")
	if root then
		for _, h in ipairs(root:GetChildren()) do
			if h:GetAttribute("Homes") and h:GetAttribute("HouseId") then out[h:GetAttribute("HouseId")] = h end
		end
	end
	return out
end
local function houseOf(inst)
	local h = inst
	while h and not (h:IsA("Model") and h:GetAttribute("Homes")) do h = h.Parent end
	return h
end
local function notify(p, text, color) Notify:FireClient(p, text, color or Color3.fromRGB(230, 220, 200)) end

---------------------------------------------------------------- ownership
local owner = {}   -- [n] = Player
local function owns(p, n) return p:GetAttribute("OwnsHouse_" .. n) == true end

local carsFor = {}  -- [n] = car model spawned for the owner
local function parkCar(n, h, p)
	if carsFor[n] and carsFor[n].Parent then return end
	local spawnAt = _G.RBXSpawnCarAt
	local hasCar = _G.RBXHasCarOut
	if not spawnAt or (hasCar and hasCar(p)) then return end
	local bay = h:FindFirstChild("Bays") and h.Bays:FindFirstChild("Bay1")
	if not bay then return end
	local car = spawnAt(p, nil, bay.CFrame)
	if car then carsFor[n] = car end
end

local function setForSale(h, forSale)
	for _, name in ipairs({ "SignPost", "SignArm", "ForSale" }) do
		local part = h:FindFirstChild(name)
		if part then
			part.Transparency = forSale and 0 or 1
			part.CanCollide = forSale
			for _, g in ipairs(part:GetChildren()) do if g:IsA("SurfaceGui") then g.Enabled = forSale end end
		end
	end
	local bp = h:FindFirstChild("BuyPoint")
	local pr = bp and bp:FindFirstChildOfClass("ProximityPrompt")
	if pr then pr.Enabled = forSale end
end

local function recompute()
	for n, h in pairs(houses()) do
		local cur = owner[n]
		if not (cur and cur.Parent and owns(cur, n)) then
			cur = nil
			for _, p in ipairs(Players:GetPlayers()) do if owns(p, n) then cur = p break end end
		end
		if cur ~= owner[n] then
			owner[n] = cur
			if carsFor[n] and carsFor[n].Parent and (not cur or carsFor[n]:GetAttribute("Owner") ~= cur.UserId) then carsFor[n]:Destroy() end
			carsFor[n] = nil
			if cur then task.delay(2, function() if owner[n] == cur and cur.Parent then parkCar(n, h, cur) end end) end
		end
		h:SetAttribute("Owner", cur and cur.UserId or 0)
		h:SetAttribute("OwnerName", cur and cur.DisplayName or "")
		setForSale(h, cur == nil)
	end
end
_G.RBXHouseTakenBy = function(houseId, player)
	local n = tonumber(tostring(houseId):match("(%d+)$"))
	local cur = n and owner[n]
	if cur and cur ~= player and cur.Parent then return cur end
	return nil
end
local function hookPlayer(p)
	for n = 1, 5 do p:GetAttributeChangedSignal("OwnsHouse_" .. n):Connect(function() task.defer(recompute) end) end
	task.delay(3, recompute)
end
Players.PlayerAdded:Connect(hookPlayer)
for _, p in ipairs(Players:GetPlayers()) do hookPlayer(p) end
Players.PlayerRemoving:Connect(function() task.defer(recompute) end)

---------------------------------------------------------------- doors
local doorState = {}   -- [part] = { open = bool, lastNear = t }
local function rootOf(p)
	local ch = p and p.Character
	return ch and ch:FindFirstChild("HumanoidRootPart")
end
local function setDoor(part, open)
	local st = doorState[part] or {}
	doorState[part] = st
	if st.open == open then return end
	st.open = open
	local closed = part:GetAttribute("Closed")
	if not closed then return end
	local goal = closed
	if open then
		if CS:HasTag(part, "HouseGarageDoor") then
			local hgt = part:GetAttribute("Lift") or part.Size.Y
			goal = closed * CFrame.new(0, hgt / 2 - 0.2, hgt / 2) * CFrame.Angles(math.rad(90), 0, 0)
		else
			local hinge = part:GetAttribute("Hinge")
			local sw = part:GetAttribute("Swing") or 1
			if typeof(hinge) == "Vector3" then
				goal = CFrame.new(hinge) * CFrame.Angles(0, math.rad(95) * sw, 0) * CFrame.new(-hinge) * closed
			end
		end
	end
	part.CanCollide = false
	local tw = TweenService:Create(part, TweenInfo.new(open and 0.9 or 1.0, Enum.EasingStyle.Quad, Enum.EasingDirection.InOut), { CFrame = goal })
	tw:Play()
	-- 2026-10-21: a closed door is solid again (it used to stay walk-through after the first swing)
	if not open then tw.Completed:Connect(function(state) if state == Enum.PlaybackState.Completed and not st.open then part.CanCollide = true end end) end
	local pr = part:GetAttribute("PromptPart") and part.Parent:FindFirstChild(part:GetAttribute("PromptPart"))
	local prompt = pr and pr:FindFirstChildOfClass("ProximityPrompt")
	if prompt then prompt.ActionText = open and "Close" or "Open" end
end
local acc = 0
-- 2026-10-21 (user: "doors should never open automatically"): the owner opens and closes the front and garage
-- doors with E (prompts below); this proximity loop is kept but no longer connected
local _autoDoors = (function(dt)
	acc += dt
	if acc < 0.2 then return end
	acc = 0
	for n, h in pairs(houses()) do
		local p = owner[n]
		local r = rootOf(p)
		for _, part in ipairs(h:GetChildren()) do
			if part:IsA("BasePart") and (CS:HasTag(part, "HouseDoorLeaf") or CS:HasTag(part, "HouseGarageDoor")) then
				local closed = part:GetAttribute("Closed")
				local near = false
				if r and closed then
					local d = (r.Position - closed.Position).Magnitude
					near = CS:HasTag(part, "HouseGarageDoor") and d < 26 or d < 8
				end
				local st = doorState[part] or {}
				doorState[part] = st
				if near then st.lastNear = os.clock(); setDoor(part, true)
				elseif st.open and os.clock() - (st.lastNear or 0) > (CS:HasTag(part, "HouseGarageDoor") and 3 or 1.6) then setDoor(part, false) end
			end
		end
	end
end)

-- door prompts: an invisible anchor at each closed door's centre (it stays put while the leaf swings)
local function doorPrompts(h, n)
	for _, part in ipairs(h:GetChildren()) do
		if part:IsA("BasePart") and (CS:HasTag(part, "HouseDoorLeaf") or CS:HasTag(part, "HouseGarageDoor")) and not part:GetAttribute("PromptPart") then
			local closed = part:GetAttribute("Closed")
			if typeof(closed) == "CFrame" then
				local garage = CS:HasTag(part, "HouseGarageDoor")
				local a = Instance.new("Part")
				a.Name = part.Name .. "_Prompt"; a.Size = Vector3.new(1, 1, 1); a.Transparency = 1; a.Anchored = true
				a.CanCollide = false; a.CanQuery = false; a.CanTouch = false; a.CastShadow = false
				a.CFrame = closed * CFrame.new(0, garage and -closed.Position.Y + closed.Position.Y - part.Size.Y / 2 + 4 or -1, 0)
				a.Parent = h
				part:SetAttribute("PromptPart", a.Name)
				local pp = Instance.new("ProximityPrompt")
				pp.Name = garage and "GaragePrompt" or "HouseDoorPrompt"
				pp.ActionText = "Open"; pp.ObjectText = garage and "Garage" or "Front door"
				pp.KeyboardKeyCode = Enum.KeyCode.E; pp.HoldDuration = 0; pp.RequiresLineOfSight = false
				pp.MaxActivationDistance = garage and 16 or 8
				pp.Parent = a
				pp.Triggered:Connect(function(plr)
					if owner[n] ~= plr then notify(plr, "Locked.") return end
					local st = doorState[part] or {}
					setDoor(part, not st.open)
				end)
			end
		end
	end
end
task.spawn(function()
	task.wait(2)
	for n, h in pairs(houses()) do doorPrompts(h, n); for _, part in ipairs(h:GetChildren()) do if part:IsA("BasePart") and part:GetAttribute("PromptPart") and not (doorState[part] and doorState[part].open) then part.CanCollide = true end end end
end)

---------------------------------------------------------------- prompts
local lying = {}   -- [player] = bed part
local function getUp(p)
	local bed = lying[p]
	lying[p] = nil
	local ch = p.Character
	local hum = ch and ch:FindFirstChildOfClass("Humanoid")
	local r = ch and ch:FindFirstChild("HumanoidRootPart")
	if ch then ch:SetAttribute("LyingDown", nil) end
	if r then
		r.Anchored = false
		if bed then r.CFrame = CFrame.new(bed.Position + bed.CFrame.RightVector * (bed.Size.X / 2 + 2.5) + Vector3.new(0, 1.5, 0)) * (bed.CFrame - bed.Position) end
	end
	if hum then hum.PlatformStand = false; hum:ChangeState(Enum.HumanoidStateType.GettingUp) end
end
local function lieDown(p, bed)
	local ch = p.Character
	local hum = ch and ch:FindFirstChildOfClass("Humanoid")
	local r = ch and ch:FindFirstChild("HumanoidRootPart")
	if not hum or not r or hum.Health <= 0 then return end
	if hum.SeatPart then hum.Sit = false; task.wait(0.1) end
	local cf = bed.CFrame                                   -- LookVector: from the head of the bed to the foot
	local up = -cf.LookVector                               -- the body points its head at the headboard
	local back = -Vector3.yAxis                             -- face to the ceiling
	local right = up:Cross(back)
	local pos = bed.Position + Vector3.new(0, 1.05, 0) - cf.LookVector * 0.6
	r.Anchored = true
	hum.PlatformStand = true
	r.CFrame = CFrame.fromMatrix(pos, right, up, back)
	ch:SetAttribute("LyingDown", true)
	lying[p] = bed
end

local function onPrompt(prompt, p)
	local h = houseOf(prompt)
	if not h then return end
	local n = h:GetAttribute("HouseId")
	if owner[n] ~= p then notify(p, "This isn't your house.", Color3.fromRGB(255, 120, 90)) return end
	if prompt.Name == "CoffeePrompt" then
		if _G.RBXGiveHomeCoffee then
			local ok, msg = _G.RBXGiveHomeCoffee(p)
			if not ok and msg then notify(p, msg) end
		end
	elseif prompt.Name == "BedPrompt" then
		if lying[p] then getUp(p) else lieDown(p, prompt.Parent) end
	elseif prompt.Name == "SitPrompt" then
		-- house seats don't grab you when you bump them (CanTouch off): this prompt sits you; Space stands you up
		local seat = prompt.Parent
		local hum = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
		if hum and hum.Health > 0 and seat:IsA("Seat") and not seat.Occupant and not lying[p] then seat:Sit(hum) end
	elseif prompt.Name == "LightPrompt" then
		local on = h:GetAttribute("LightsOff") == true   -- they were off: turn them on
		h:SetAttribute("LightsOff", not on)
		local lights = h:FindFirstChild("Lights")
		if lights then
			for _, d in ipairs(lights:GetDescendants()) do
				if d:IsA("Light") then d.Enabled = on end
			end
		end
		local shell = h:FindFirstChild("Shell")
		for _, part in ipairs(shell and shell:GetChildren() or {}) do
			local base = part.Name:gsub("_%d+$", "")
			if part:IsA("BasePart") and (base == "Bulb" or base == "ShadeIn") then
				if not part:GetAttribute("OnColor") then part:SetAttribute("OnColor", part.Color); part:SetAttribute("OnMat", part.Material.Name) end
				if on then
					part.Color = part:GetAttribute("OnColor"); part.Material = Enum.Material[part:GetAttribute("OnMat")]
				else
					local c = part:GetAttribute("OnColor"); part.Color = Color3.new(c.R * 0.5, c.G * 0.48, c.B * 0.45); part.Material = Enum.Material.SmoothPlastic
				end
			end
		end
		prompt.ActionText = on and "Lights off" or "Lights on"
		local rocker = prompt.Parent.Parent:FindFirstChild("Rocker")
		if rocker then rocker.Color = on and Color3.fromRGB(226, 220, 204) or Color3.fromRGB(200, 194, 178) end
	elseif prompt.Name == "FirePrompt" then
		local fp = prompt.Parent
		local on = not fp:GetAttribute("On")
		fp:SetAttribute("On", on)
		for _, d in ipairs(fp:GetChildren()) do if d:IsA("Fire") or d:IsA("PointLight") then d.Enabled = on end end
		prompt.ActionText = on and "Put out the fire" or "Light the fire"
	end
end
local hookedPrompts = {}
local function hookPrompt(pr)
	if hookedPrompts[pr] or pr.Name == "PCPrompt" then return end
	hookedPrompts[pr] = true
	pr.Triggered:Connect(function(p) onPrompt(pr, p) end)
end
for _, pr in ipairs(CS:GetTagged("HousePrompt")) do hookPrompt(pr) end
CS:GetInstanceAddedSignal("HousePrompt"):Connect(hookPrompt)

HouseAction.OnServerEvent:Connect(function(p, action)
	if action == "getup" and lying[p] then getUp(p) end
end)
Players.PlayerRemoving:Connect(function(p) lying[p] = nil end)

task.delay(2, recompute)
task.spawn(function() while true do task.wait(10); recompute() end end)   -- also catches the BuyPoint prompt Server adds late
print("[HouseService] ready")
