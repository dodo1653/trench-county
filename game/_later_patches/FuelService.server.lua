-- FuelService: the Meridian pumps. Take the nozzle off the pump (it rides in your right hand on a hose),
-- walk it to a car, insert it into the fuel cap, wait while it fills (charged per gallon, live dial on the pump),
-- remove it and hang it back up. Cars: any model containing a part tagged "FuelCap"; the model carries
-- attributes Fuel (0..1) and TankGallons (default 18). The future car chassis reads Fuel.
local Players = game:GetService("Players")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local GameEvents = ReplicatedStorage:WaitForChild("GameEvents")

-- 2026-10-19: the nozzle is the Blender one (ServerStorage.NozzleKit): it hangs in a boot on the pump, the hose is
-- always a Beam, and in a car it opens the real fuel door and sits down the filler neck. The amount is picked on the
-- client's fuel menu (GameEvents.FuelChoice) before the nozzle goes in; the car's FuelTarget drives its progress bar.
local NozzleKit = require(game:GetService("ServerStorage"):WaitForChild("NozzleKit"))
local FuelChoice = GameEvents:FindFirstChild("FuelChoice")
if not FuelChoice then FuelChoice = Instance.new("RemoteEvent"); FuelChoice.Name = "FuelChoice"; FuelChoice.Parent = GameEvents end
local PRICE = 3.49        -- $ per gallon
local RATE = 0.4          -- gallons per second (a full 18 gal tank from empty takes ~45 s)
local HOSE = 20           -- studs of hose
local SoundBank = require(ReplicatedStorage:WaitForChild("SoundBank"))
local Sounds = { take = "nozzle_take", insert = "nozzle_insert", pumping = "pump_motor", click = "shutoff", hang = "nozzle_hang", bell = "pump_bell" }

local AMBER = Color3.fromRGB(255, 200, 80)
local GREEN = Color3.fromRGB(80, 255, 120)
local RED = Color3.fromRGB(255, 90, 80)
local function notify(p, t, c) GameEvents.Notification:FireClient(p, t, c) end
local function pdata(p) local all = _G.BloxfunPlayerData; return all and all[p.UserId] end
local function pushStats(p, data)
	local rank = _G.RBXfunRankOf and _G.RBXfunRankOf(data) or "Newcomer"
	GameEvents.UpdateStats:FireClient(p, data.money, data.points, rank, data.dollars)
end
-- our own synthesized sheet ("world"); silent until the sheet is uploaded
local function sfx(name, parent, looped)
	if not name or not parent then return nil end
	if looped then
		local s = SoundBank.make("world", name, parent, { Volume = 0.5, RollOffMaxDistance = 60 })
		if s then s:Play() end
		return s
	end
	return SoundBank.play("world", name, parent, 0.6)
end

local pumps = {}   -- [pump] = state
local function stateOf(pump)
	local s = pumps[pump]
	if not s then s = { mode = "holster", gallons = 0, sale = 0 }; pumps[pump] = s end
	return s
end
local function held(player)
	for pump, s in pairs(pumps) do if s.holder == player then return pump, s end end
end
local function setDial(pump, gal, sale)
	local dial = pump:FindFirstChild("Dial", true)
	local g = dial and dial:FindFirstChild("DialGui")
	if not g then return end
	g.Gallons.Text = string.format("%.1f", gal)
	g.Sale.Text = string.format("%.2f", sale)
end
local function promptOf(pump) local h = pump:FindFirstChild("Holster"); return h and h:FindFirstChild("FuelPrompt") end
-- the pump list (StarterPlayerScripts.PumpUI) reads these: Mode holster / hand / car, User, Auto
local function mark(pump, s)
	pump:SetAttribute("Mode", s.mode)
	pump:SetAttribute("User", s.holder and s.holder.UserId or nil)
	pump:SetAttribute("Auto", s.auto == true)
end
local function grip(pump) local nz = pump:FindFirstChild("Nozzle"); return nz and nz.PrimaryPart end

-- the hose: a weightless Beam from the pump's outlet to the nozzle's ferrule (dressed pumps keep it on all the time)
local function makeHose(pump, s)
	local g = grip(pump)
	local body = pump:FindFirstChild("Body")
	local a0, a1 = body and body:FindFirstChild("HoseAnchor"), g and g:FindFirstChild("HoseEnd")
	if not (a0 and a1) then return nil end
	a0.Axis = Vector3.new(0, -1, 0)
	if not g.Parent:GetAttribute("Dressed") then a1.Axis = Vector3.new(0, -1, 0) end   -- dressed: along the ferrule
	local hose = Instance.new("Beam")
	hose.Name = "Hose"; hose.Attachment0 = a0; hose.Attachment1 = a1
	hose.Width0, hose.Width1 = 0.2, 0.2; hose.FaceCamera = true; hose.Segments = 24
	hose.Color = ColorSequence.new(Color3.fromRGB(18, 18, 20)); hose.LightInfluence = 1; hose.Brightness = 1
	hose.Transparency = NumberSequence.new(0)
	hose.CurveSize0 = 1.4; hose.CurveSize1 = -1.0
	hose.Parent = body
	s.rope = hose
	return hose
end

local function clearWelds(g)
	for _, n in ipairs({ "HandWeld", "CapWeld" }) do local w = g:FindFirstChild(n); if w then w:Destroy() end end
end
local function toHand(pump, player)
	local s = stateOf(pump)
	local char = player.Character
	local arm = char and char:FindFirstChild("Right Arm")
	local g = grip(pump)
	if not arm or not g then return false end
	clearWelds(g)
	g.HolsterWeld.Enabled = false
	local w = Instance.new("Weld"); w.Name = "HandWeld"; w.Part0 = arm; w.Part1 = g
	w.C0 = g.Parent:GetAttribute("Dressed") and NozzleKit.HAND_C0 or CFrame.new(0, -1.05, -0.25) * CFrame.Angles(math.rad(-90), 0, 0)
	w.Parent = g
	if s.cap and s.cap.Parent then NozzleKit.closeFlap(s.cap) end
	s.mode = "hand"; s.holder = player; s.car = nil; s.cap = nil
	char:SetAttribute("CarryingNozzle", true)
	char:SetAttribute("NozzlePump", tonumber(pump.Name:match("%d+")) or 0)
	char:SetAttribute("NozzlePrice", PRICE)
	pcall(function() g:SetNetworkOwner(player) end)
	s.auto = nil
	mark(pump, s)
	return true
end
local function toHolster(pump)
	local s = stateOf(pump)
	local g = grip(pump)
	local dressed = g and g.Parent:GetAttribute("Dressed")
	if g then
		clearWelds(g)
		local holster = pump:FindFirstChild("Holster")
		g.CFrame = dressed and NozzleKit.holsterCF(pump) or holster.CFrame * CFrame.new(0.07, 0.05, 0) * CFrame.Angles(math.rad(-15), 0, 0)
		g.HolsterWeld.Enabled = true
		pcall(function() g:SetNetworkOwner(nil) end)
	end
	if s.rope and not dressed then s.rope:Destroy(); s.rope = nil end   -- the dressed pumps keep their hose on
	if s.loop then s.loop:Destroy(); s.loop = nil end
	for _, hl in ipairs(pump:GetChildren()) do if hl.Name == "HoseLoop" and hl:IsA("BasePart") and not hl:GetAttribute("Retired") then hl.Transparency = 0 end end
	if s.holder and s.holder.Character then s.holder.Character:SetAttribute("CarryingNozzle", nil); s.holder.Character:SetAttribute("NozzlePump", nil) end
	if s.cap and s.cap.Parent then s.cap:SetAttribute("NozzleUser", nil); NozzleKit.closeFlap(s.cap) end
	s.mode = "holster"; s.holder = nil; s.car = nil; s.cap = nil; s.auto = nil
	local pr = promptOf(pump); if pr then pr.ActionText = "Take nozzle" end
	mark(pump, s)
end

-- faint petrol vapour at the filler while the pump runs (barely there, like the real thing)
local function fumes(cap)
	local a = Instance.new("Attachment"); a.Name = "FuelFumes"; a.Parent = cap
	local pe = Instance.new("ParticleEmitter")
	pe.Texture = "rbxasset://textures/particles/smoke_main.dds"
	pe.Color = ColorSequence.new(Color3.fromRGB(205, 205, 200))
	pe.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.2, 0.9), NumberSequenceKeypoint.new(1, 1) })
	pe.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.15), NumberSequenceKeypoint.new(1, 0.9) })
	pe.Lifetime = NumberRange.new(1.0, 1.6); pe.Rate = 7; pe.Speed = NumberRange.new(0.3, 0.6)
	pe.SpreadAngle = Vector2.new(25, 25); pe.RotSpeed = NumberRange.new(-30, 30); pe.Rotation = NumberRange.new(0, 360)
	pe.EmissionDirection = Enum.NormalId.Top; pe.LightInfluence = 1; pe.Drag = 1.5
	pe.Parent = a
	return a
end

local function fuelLoop(pump, s, car, player, target)
	local cap = s.cap
	local tank = car:GetAttribute("TankGallons") or 18
	local free = car:GetAttribute("FreeFuel") == true
	if pump:FindFirstAncestor("NewTownStation") then
		s.loop = SoundBank.make("casino", "fuel_flow", cap, { Volume = 0.45, RollOffMaxDistance = 60 })
		if s.loop then s.loop:Play() end
	else
		s.loop = sfx(Sounds.pumping, cap, true)
	end
	local fx = fumes(cap)
	car:SetAttribute("FuelUser", player.UserId); car:SetAttribute("FuelGallons", 0); car:SetAttribute("FuelSale", 0)
	car:SetAttribute("FuelPrice", free and 0 or PRICE); car:SetAttribute("FuelPump", pump.Name:match("%d+") or "")
	local need = math.max(0, (1 - (car:GetAttribute("Fuel") or 0)) * tank)
	car:SetAttribute("FuelTarget", target and math.min(target, need) or need)   -- the client's progress bar runs to this
	car:SetAttribute("FuelState", "filling")
	-- no pop-up panel: the pump's own dial and the cap prompt show the sale (keybinds pick the amount)
	local endState = "stopped"
	while s.mode == "car" and s.car == car and car.Parent and not s.stopReq do
		local fuel = car:GetAttribute("Fuel") or 0
		if fuel >= 0.999 then
			if s.loop then s.loop:Destroy(); s.loop = nil end
			sfx(Sounds.click, cap)
			notify(player, string.format("Tank full: %.1f gal, $%.2f", s.gallons, s.sale), GREEN)
			endState = "full"
			break
		end
		if target and s.gallons >= target - 1e-3 then
			if s.loop then s.loop:Destroy(); s.loop = nil end
			sfx(Sounds.click, cap)
			notify(player, string.format("Pump stopped: %.1f gal, $%.2f", s.gallons, s.sale), GREEN)
			endState = "full"
			break
		end
		local dt = 0.2
		local gal = math.min(RATE * dt, (1 - fuel) * tank, target and (target - s.gallons) or math.huge)
		local cost = free and 0 or gal * PRICE
		local data = pdata(player)
		if cost > 0 then
			if not data or (data.dollars or 0) < cost then
				if s.loop then s.loop:Destroy(); s.loop = nil end
				notify(player, "Card declined: not enough cash.", RED)
				endState = "declined"
				break
			end
			data.dollars -= cost
		end
		car:SetAttribute("Fuel", math.min(1, fuel + gal / tank))
		local before = math.floor(s.gallons)
		s.gallons += gal; s.sale += cost
		if math.floor(s.gallons) > before then sfx(Sounds.bell, pump:FindFirstChild("Body")) end   -- the pump's bell rings every gallon
		setDial(pump, s.gallons, s.sale)
		car:SetAttribute("FuelGallons", s.gallons); car:SetAttribute("FuelSale", s.sale)
		local cp = cap:FindFirstChild("FuelCapPrompt")
		if cp then cp.ObjectText = string.format("Fuel %d%%", math.floor((car:GetAttribute("Fuel") or 0) * 100)) end
		task.wait(dt)
	end
	if s.loop then s.loop:Destroy(); s.loop = nil end
	if fx then fx:Destroy() end
	if s.stopReq and endState == "stopped" and s.sale > 0 then notify(player, string.format("Pump stopped: %.1f gal, $%.2f", s.gallons, s.sale), GREEN) end
	s.stopReq = nil
	if s.mode == "car" and s.car == car then s.waiting = true end   -- the nozzle stays in: the list offers the next pick
	if car.Parent then car:SetAttribute("FuelState", endState) end
	local data = pdata(player)
	if data then pushStats(player, data) end
	-- quick fills (Z / X / C on the pump list) hang the nozzle back up by themselves
	if s.auto and s.holder == player then
		s.auto = nil
		task.wait(0.6)
		if s.mode ~= "hand" and s.mode ~= "holster" then
			toHolster(pump)
			sfx(Sounds.hang, pump:FindFirstChild("Body"))
			if s.sale > 0 then notify(player, string.format("Paid $%.2f for %.1f gal", s.sale, s.gallons), GREEN) end
		end
	end
end

local function insert(pump, s, player, cap, target)
	local car = cap:FindFirstAncestorOfClass("Model")
	if not car then return end
	local pumpBody = pump:FindFirstChild("Body")
	if (cap.Position - pumpBody.Position).Magnitude > HOSE + 2 then notify(player, "The hose doesn't reach. Park closer to the pump.", AMBER); return end
	local g = grip(pump)
	clearWelds(g)
	local tip = g:FindFirstChild("Tip")
	-- open the fuel door and seat the spout down the filler neck (bodies without measured flaps: the old cap point)
	NozzleKit.openFlap(cap)
	local w = Instance.new("Weld"); w.Name = "CapWeld"; w.Part0 = cap; w.Part1 = g
	w.C0 = NozzleKit.neckC0(cap); w.C1 = tip and tip.CFrame or CFrame.new()
	w.Parent = g
	s.mode = "car"; s.car = car; s.cap = cap; s.user = player
	cap:SetAttribute("NozzleUser", player.UserId)
	target = target or s.choice
	if player.Character then player.Character:SetAttribute("CarryingNozzle", nil) end
	sfx(Sounds.insert, cap)
	s.gallons, s.sale = 0, 0
	setDial(pump, 0, 0)
	s.waiting = true; s.stopReq = nil
	car:SetAttribute("FuelUser", player.UserId); car:SetAttribute("FuelGallons", 0); car:SetAttribute("FuelSale", 0)
	car:SetAttribute("FuelPrice", car:GetAttribute("FreeFuel") and 0 or PRICE); car:SetAttribute("FuelTarget", nil)
	car:SetAttribute("FuelState", "ready")
	mark(pump, s)
end
-- start pumping into the car the nozzle sits in (target gallons, or nil = until full / stopped)
local function startFill(pump, s, player, target)
	if s.mode ~= "car" or not s.car then return end
	s.waiting = false; s.stopReq = nil
	s.gallons, s.sale = 0, 0
	setDial(pump, 0, 0)
	task.spawn(fuelLoop, pump, s, s.car, player, target)
end

-- BREAKAWAY: drive off (or get pushed) with the nozzle still in the tank and the hose snaps. The nozzle stays
-- stuck in the car with a cut hose stub (anyone can pull it out), and the pump gets a fresh nozzle.
local templates = {}   -- [pump] = clean holstered nozzle captured at hook time
local function breakaway(pump, s)
	local nz = pump:FindFirstChild("Nozzle")
	local g = grip(pump)
	local car, cap, user = s.car, s.cap, s.user
	if s.rope then s.rope:Destroy(); s.rope = nil end
	if s.loop then s.loop:Destroy(); s.loop = nil end
	sfx(Sounds.click, cap or pump:FindFirstChild("Body"))
	SoundBank.play("casino", "hose_snap", (g and g.Parent and g) or pump:FindFirstChild("Body"), 0.7)
	if nz and g and car and car.Parent then
		local hw = g:FindFirstChild("HolsterWeld"); if hw then hw:Destroy() end
		nz.Name = "StuckNozzle"
		local he = g:FindFirstChild("HoseEnd")
		local at = he and he.WorldPosition or g.Position
		local stub = Instance.new("Part")
		stub.Name = "HoseStub"; stub.Size = Vector3.new(0.22, 0.22, 1.5)
		stub.Color = Color3.fromRGB(18, 18, 20); stub.Material = Enum.Material.Rubber
		stub.CanCollide = false; stub.CanQuery = false; stub.CanTouch = false; stub.Massless = true; stub.CastShadow = false
		stub.CFrame = CFrame.new(at + Vector3.new(0.15, -0.7, 0)) * CFrame.Angles(math.rad(80), 0, math.rad(12))
		stub.Parent = nz
		local wc = Instance.new("WeldConstraint"); wc.Part0 = g; wc.Part1 = stub; wc.Parent = stub
		nz.Parent = car
		local pr = Instance.new("ProximityPrompt")
		pr.Name = "StuckNozzlePrompt"; pr.ActionText = "Remove nozzle"; pr.ObjectText = "Snapped hose"
		pr.KeyboardKeyCode = Enum.KeyCode.E; pr.MaxActivationDistance = 7; pr.RequiresLineOfSight = false
		pr.Parent = g
		pr.Triggered:Connect(function() nz:Destroy(); if cap and cap.Parent then NozzleKit.closeFlap(cap) end end)
	elseif nz then
		nz:Destroy()
	end
	if cap and cap.Parent then cap:SetAttribute("NozzleUser", nil) end
	local t = templates[pump]
	if t then t:Clone().Parent = pump end
	if s.rope then s.rope:Destroy(); s.rope = nil end
	if t and t:GetAttribute("Dressed") then makeHose(pump, s) end   -- the fresh nozzle gets its own hose
	for _, hl in ipairs(pump:GetChildren()) do if hl.Name == "HoseLoop" and hl:IsA("BasePart") then hl.Transparency = 0 end end
	s.mode = "holster"; s.holder = nil; s.car = nil; s.cap = nil; s.user = nil; s.auto = nil
	local pp = promptOf(pump); if pp then pp.ActionText = "Take nozzle" end
	mark(pump, s)
	if user and user.Parent then notify(user, "The hose snapped. The nozzle is still stuck in your car.", AMBER) end
end

-- pump prompts: take / hang up
local function hookPump(pump)
	local pr = promptOf(pump)
	if not pr then return end
	NozzleKit.dressPump(pump)   -- the Blender nozzle in its boot (no-op when the place already has it)
	if pump:FindFirstChild("Nozzle") and not templates[pump] then templates[pump] = pump.Nozzle:Clone() end
	if pump:FindFirstChild("Nozzle") and pump.Nozzle:GetAttribute("Dressed") then
		local old = pump:FindFirstChild("Body") and pump.Body:FindFirstChild("Hose")
		if old then old:Destroy() end
		makeHose(pump, stateOf(pump))
	end
	mark(pump, stateOf(pump))
	pr.Triggered:Connect(function(player)
		local s = stateOf(pump)
		local mine, ms = held(player)
		if s.mode == "holster" then
			if mine then notify(player, "You're already holding a nozzle.", AMBER); return end
			if not toHand(pump, player) then return end
			s.gallons, s.sale = 0, 0
			s.choice = nil   -- fill up unless the fuel menu says otherwise
			setDial(pump, 0, 0)
			-- the hose is purely visual (a Beam): it has no mass and never tugs on the player
			if not (s.rope and s.rope.Parent) then makeHose(pump, s) end
			for _, hl in ipairs(pump:GetChildren()) do if hl.Name == "HoseLoop" and hl:IsA("BasePart") then hl.Transparency = 1 end end
			pr.ActionText = "Hang up nozzle"
			sfx(Sounds.take, pump.Body)
		elseif s.holder == player and s.mode == "hand" then
			toHolster(pump)
			sfx(Sounds.hang, pump.Body)
			if s.sale > 0 then notify(player, string.format("Paid $%.2f for %.1f gal", s.sale, s.gallons), GREEN) end
		elseif s.holder == player and s.mode == "car" then
			notify(player, "Take the nozzle out of the car first.", AMBER)
		else
			notify(player, "Someone is using this pump.", AMBER)
		end
	end)
end

-- car fuel caps
local CAP_OPTIONS = { { "FuelCapPrompt", Enum.KeyCode.E, nil }, { "FuelCapPrompt10", Enum.KeyCode.R, 10 }, { "FuelCapPrompt5", Enum.KeyCode.T, 5 } }
local function hookCap(cap)
	if not cap:IsA("BasePart") then return end
	local car = cap:FindFirstAncestorOfClass("Model")
	cap:SetAttribute("Price", (car and car:GetAttribute("FreeFuel")) and 0 or PRICE)
	for i, opt in ipairs(CAP_OPTIONS) do
		local name, key, target = opt[1], opt[2], opt[3]
		local pr = cap:FindFirstChild(name) or Instance.new("ProximityPrompt")
		pr.Name = name; pr.KeyboardKeyCode = key; pr.MaxActivationDistance = 7; pr.RequiresLineOfSight = false
		pr.HoldDuration = 0; pr.UIOffset = Vector2.new(0, (i - 1) * -64)
		pr.ActionText = "Insert nozzle"; pr.ObjectText = ""
		pr.Enabled = false   -- NozzleClient shows these only to whoever carries the nozzle (or has it in this car)
		pr.Parent = cap
		pr.Triggered:Connect(function(player)
			local pump, st = held(player)
			if pump and st.mode == "car" and st.cap == cap then
				if name ~= "FuelCapPrompt" then return end
				-- stop and take my nozzle back out of this car
				toHand(pump, player)
				cap:SetAttribute("NozzleUser", nil)
				return
			elseif pump and st.mode == "hand" then
				insert(pump, st, player, cap, target)
				return
			elseif pump and st.mode == "car" then
				notify(player, "Your nozzle is in another car.", AMBER)
				return
			end
			for _, s2 in pairs(pumps) do
				if s2.mode == "car" and s2.cap == cap then notify(player, "That's someone else's pump.", AMBER); return end
			end
			notify(player, "Take a nozzle from a pump first.", AMBER)
		end)
	end
end

local station = workspace:WaitForChild("World"):WaitForChild("GasStation", 30)
if station then
	for _, pump in ipairs(station:WaitForChild("Pumps"):GetChildren()) do hookPump(pump) end
end
-- other stations (e.g. the new-town MERIDIAN) are tagged FuelStation and carry the same Pumps contract
local function hookStation(st)
	local pf = st:WaitForChild("Pumps", 15)
	if pf then for _, pump in ipairs(pf:GetChildren()) do hookPump(pump) end end
end
for _, st in ipairs(CollectionService:GetTagged("FuelStation")) do task.spawn(hookStation, st) end
CollectionService:GetInstanceAddedSignal("FuelStation"):Connect(function(st) task.spawn(hookStation, st) end)
for _, c in ipairs(CollectionService:GetTagged("FuelCap")) do hookCap(c) end
CollectionService:GetInstanceAddedSignal("FuelCap"):Connect(hookCap)

-- hose reach: the nozzle drops back onto the pump if you walk off with it; the hose sags with its length
task.spawn(function()
	while true do
		task.wait(0.1)
		for pump, s in pairs(pumps) do
			local anchor = pump:FindFirstChild("Body") and pump.Body:FindFirstChild("HoseAnchor")
			local g = grip(pump)
			if anchor and g and s.rope then
				local d = (g.Position - anchor.WorldPosition).Magnitude
				local sag = s.mode == "holster" and 1.6 or math.clamp(d * 0.4, 0.5, 7)   -- hung up: a loose loop
				s.rope.CurveSize0 = sag
				s.rope.CurveSize1 = -sag * 0.6
				if s.mode == "hand" and d > HOSE + 2 then
					local p = s.holder
					toHolster(pump)
					if p then notify(p, "The hose won't stretch that far. The nozzle went back on the pump.", AMBER) end
				elseif s.mode == "car" and d > HOSE + 2 then
					breakaway(pump, s)
				end
			elseif s.mode == "car" and (not s.car or not s.car.Parent) then
				toHolster(pump)   -- the car despawned with the nozzle in it
			end
		end
	end
end)

-- the fuel menu's pick (client: StarterPlayerScripts.FuelMenu): "full" or gallons; used when the nozzle goes in
FuelChoice.OnServerEvent:Connect(function(player, amount)
	local _, s = held(player)
	if not s then return end
	if amount == "full" then s.choice = nil; return end
	local g = tonumber(amount)
	if g and g == g then s.choice = math.clamp(math.floor(g + 0.5), 1, 40) end
end)

-- never leave a nozzle stranded
local function release(player)
	for pump, s in pairs(pumps) do if s.holder == player then toHolster(pump) end end
end
Players.PlayerRemoving:Connect(release)
Players.PlayerAdded:Connect(function(p)
	p.CharacterAdded:Connect(function(char)
		local h = char:WaitForChild("Humanoid", 10)
		if h then h.Died:Connect(function() release(p) end) end
	end)
end)
for _, p in ipairs(Players:GetPlayers()) do
	if p.Character then local h = p.Character:FindFirstChildOfClass("Humanoid"); if h then h.Died:Connect(function() release(p) end) end end
	p.CharacterAdded:Connect(function(char) local h = char:WaitForChild("Humanoid", 10); if h then h.Died:Connect(function() release(p) end) end end)
end
-- ============ QUICK FUEL (2026-10-21, user: the pump UI from Harrison County) ============
-- StarterPlayerScripts.PumpUI lists, beside you at a pump: Z fill to full / X fill to half (price for the car in reach),
-- C refuel at the pump price until you stop it, F take (or hang up) the nozzle by hand. Z / X / C put the nozzle
-- straight into the nearest car's filler and hang it back up when the fill ends.
local FuelQuick = GameEvents:FindFirstChild("FuelQuick")
if not FuelQuick then FuelQuick = Instance.new("RemoteEvent"); FuelQuick.Name = "FuelQuick"; FuelQuick.Parent = GameEvents end
local function capInReach(pump)
	local body = pump:FindFirstChild("Body")
	if not body then return nil end
	local best, bd
	for _, cap in ipairs(CollectionService:GetTagged("FuelCap")) do
		if cap:IsA("BasePart") and cap:IsDescendantOf(workspace) then
			local d = (cap.Position - body.Position).Magnitude
			if d <= HOSE and (not bd or d < bd) then
				local busy = false
				for _, s2 in pairs(pumps) do if s2.cap == cap and s2.mode == "car" then busy = true end end
				if not busy then best, bd = cap, d end
			end
		end
	end
	return best
end
FuelQuick.OnServerEvent:Connect(function(player, action, pump, mode)
	if typeof(pump) ~= "Instance" or not pumps[pump] then return end
	local char = player.Character
	local r = char and char:FindFirstChild("HumanoidRootPart")
	local body = pump:FindFirstChild("Body")
	if not r or not body or (r.Position - body.Position).Magnitude > HOSE + 12 then return end
	local s = stateOf(pump)
	local mine = held(player)
	if action == "take" then
		if s.mode ~= "holster" then return end
		if mine then notify(player, "You're already holding a nozzle.", AMBER); return end
		if not toHand(pump, player) then return end
		s.gallons, s.sale, s.choice = 0, 0, nil
		setDial(pump, 0, 0)
		if not (s.rope and s.rope.Parent) then makeHose(pump, s) end
		for _, hl in ipairs(pump:GetChildren()) do if hl.Name == "HoseLoop" and hl:IsA("BasePart") then hl.Transparency = 1 end end
		local pr = promptOf(pump); if pr then pr.ActionText = "Hang up nozzle" end
		sfx(Sounds.take, body)
	elseif action == "hang" then
		if s.holder ~= player or s.mode ~= "hand" then return end
		toHolster(pump)
		sfx(Sounds.hang, body)
		if s.sale > 0 then notify(player, string.format("Paid $%.2f for %.1f gal", s.sale, s.gallons), GREEN) end
	elseif action == "auto" then
		if s.mode ~= "holster" then notify(player, "Someone is using this pump.", AMBER); return end
		if mine then notify(player, "Hang up the nozzle you're holding first.", AMBER); return end
		local cap = capInReach(pump)
		if not cap then notify(player, "Park within reach of the hose.", AMBER); return end
		local car = cap:FindFirstAncestorOfClass("Model")
		if not car then return end
		local tank = car:GetAttribute("TankGallons") or 18
		local fuel = car:GetAttribute("Fuel") or 0
		local target
		if mode == "half" then
			target = (0.5 - fuel) * tank
			if target <= 0.05 then notify(player, "It's already over half a tank.", AMBER); return end
		elseif (1 - fuel) * tank <= 0.05 then
			notify(player, "The tank is already full.", AMBER); return
		end
		local g = grip(pump)
		if not g then return end
		clearWelds(g)
		g.HolsterWeld.Enabled = false
		if not (s.rope and s.rope.Parent) then makeHose(pump, s) end
		for _, hl in ipairs(pump:GetChildren()) do if hl.Name == "HoseLoop" and hl:IsA("BasePart") then hl.Transparency = 1 end end
		s.holder = player; s.auto = true; s.choice = nil
		sfx(Sounds.take, body)
		insert(pump, s, player, cap, target)
		startFill(pump, s, player, target)
		if player.Character then player.Character:SetAttribute("CarryingNozzle", nil) end
		local pr = promptOf(pump); if pr then pr.ActionText = "Hang up nozzle" end
	elseif action == "start" then
		-- the list's pick once the nozzle is in: Z full / X half / C refuel until stopped
		if s.holder ~= player or s.mode ~= "car" or not s.waiting or not s.car then return end
		local car = s.car
		local tank = car:GetAttribute("TankGallons") or 18
		local fuel = car:GetAttribute("Fuel") or 0
		if (1 - fuel) * tank <= 0.05 then notify(player, "The tank is already full.", AMBER); return end
		local target
		if mode == "half" then
			target = (0.5 - fuel) * tank
			if target <= 0.05 then notify(player, "It's already over half a tank.", AMBER); return end
		end
		startFill(pump, s, player, target)
	elseif action == "stop" then
		if s.holder == player and s.mode == "car" and not s.waiting then s.stopReq = true end
	elseif action == "remove" then
		if s.holder == player and s.mode == "car" then
			local cap = s.cap
			s.stopReq = true
			toHand(pump, player)
			if cap then cap:SetAttribute("NozzleUser", nil) end
		end
	end
end)

print("[FuelService] ready")
