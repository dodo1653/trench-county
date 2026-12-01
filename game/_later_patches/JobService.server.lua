-- JobService (ServerScriptService, 2026-10-19): quick starter jobs next to spawn, so a broke new player can earn their
-- first $ before swapping to ROL and trading. No NPCs. Two jobs:
--   BARISTA (Trench Cafe; clock in at the end of the counter, by the "Barista wanted" chalkboard): orders print at the
--     till ("Flat white - Table 2", "Latte - Takeaway"). Grind at the grinder, pull the shot (the drink is now in your
--     hand), steam milk at the wand (milk drinks), then carry it to the table / the takeaway spot and serve it: the cup
--     is set down there and anyone can pick it up and drink it. $25 an order, +$2..5 if it's out quickly.
--   SWEEPER (the green council cart outside the cafe): you get a push broom. Litter turns up on the pavements around
--     the cafe; sweep it into your bag (broom in hand). A full bag is 5 pieces: tip it into the cart for $25.
-- Items: the drink and the broom are Tools (attr JobItem = "drink" / "broom", HoldPose for StarterPlayerScripts.CaseArm);
-- their look rides on the right arm while held. Backspace drops them (WeaponService calls _G.RBXJobDrop); anyone can
-- pick them up. Drinks: click to sip (4 sips, +4 health each), then it's an empty cup (dropping one leaves litter).
-- Prompts are server prompts tagged "JobPrompt" (Job / Step / Dest); StarterPlayerScripts.JobClient shows only the one
-- you need and draws the shift card. Remotes: GameEvents.JobUpdate / JobAction. Stats saved in data.jobStats.
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local SS = game:GetService("ServerStorage")
local CS = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local GameEvents = RS:WaitForChild("GameEvents")
local SoundBank = require(RS:WaitForChild("SoundBank"))

local PAY_ORDER, PAY_BAG, BAG_SIZE = 25, 25, 5
local LITTER_MAX, LITTER_RADIUS = 14, 150
local SIPS = 4

local function remote(class, name)
	local r = GameEvents:FindFirstChild(name)
	if not r then r = Instance.new(class); r.Name = name; r.Parent = GameEvents end
	return r
end
local Update = remote("RemoteEvent", "JobUpdate")
local Action = remote("RemoteFunction", "JobAction")

local function pdata(p) local all = _G.BloxfunPlayerData; return all and all[p.UserId] end
local function pushStats(p, data)
	local rank = _G.RBXfunRankOf and _G.RBXfunRankOf(data) or "Newcomer"
	GameEvents.UpdateStats:FireClient(p, data.money, data.points, rank, data.dollars)
end
local function notify(p, text) GameEvents.Notification:FireClient(p, text, Color3.fromRGB(150, 156, 166)) end

-- ---------------------------------------------------------------- places (the cafe's Blender frame -> world)
local cafe = workspace:WaitForChild("World"):WaitForChild("InternetCafe")
local function cafeFrame()
	local tpl = SS:WaitForChild("CafeAssets"):WaitForChild("Shell")
	for _, t in ipairs(tpl:GetChildren()) do
		local w = cafe:WaitForChild("Shell"):FindFirstChild(t.Name)
		if w and w:IsA("BasePart") and t:GetAttribute("Local") then return w.CFrame * t:GetAttribute("Local"):Inverse() end
	end
end
local F = cafeFrame()
local function W(x, y, z) return F * Vector3.new(-x, z, y) end          -- blender (x, y, z) -> world point
local FACE = F.Rotation                                                   -- the cafe's orientation (props use it too)

local folder = workspace:FindFirstChild("Jobs") or Instance.new("Folder")
folder.Name = "Jobs"; folder:ClearAllChildren(); folder.Parent = workspace

local function anchor(name, pos, parent)
	local a = Instance.new("Part")
	a.Name = name; a.Size = Vector3.new(0.4, 0.4, 0.4); a.Transparency = 1
	a.Anchored = true; a.CanCollide = false; a.CanQuery = false; a.CanTouch = false
	a.CFrame = CFrame.new(pos); a.Parent = parent or folder
	return a
end
local function prompt(parent, action, object, hold, attrs)
	local pr = Instance.new("ProximityPrompt")
	pr.ActionText = action; pr.ObjectText = object; pr.HoldDuration = hold or 0
	pr.MaxActivationDistance = 7; pr.RequiresLineOfSight = false; pr.KeyboardKeyCode = Enum.KeyCode.E
	for k, v in pairs(attrs or {}) do pr:SetAttribute(k, v) end
	pr.Parent = parent
	CS:AddTag(pr, "JobPrompt")
	-- short-range job prompts skip line of sight: the camera slips into the cafe's invisible wall colliders near the
	-- counter, which hid them (PromptPolicy turns LOS on a frame later, so this runs after it)
	task.delay(0.25, function() if pr.Parent then pr.RequiresLineOfSight = false end end)
	return pr
end

-- props from ServerStorage.JobAssets (MeshParts with Local CFrames, prefix picks the prop), placed exactly at cf
local Assets = SS:WaitForChild("JobAssets")
local function prop(prefix, cf, parent, loose)
	local m = Instance.new("Model"); m.Name = prefix
	for _, t in ipairs(Assets:GetChildren()) do
		if t.Name:sub(1, #prefix) == prefix then
			local p = t:Clone()
			p.CFrame = cf * t:GetAttribute("Local")
			if loose then p.Anchored = false; p.Massless = true; p.CanCollide = false; p.CanQuery = false end
			p.Parent = m
		end
	end
	m.WorldPivot = cf
	m.Parent = parent or folder
	return m
end

-- ---------------------------------------------------------------- items (Tools whose look rides on the right arm)
local HOLD = {
	-- arm-space CFrame of the prop's origin (the arm is posed by CaseArm: broom 0.5 rad forward, cup 1.2 rad forward)
	broom = CFrame.new(0, -1.0, 0) * CFrame.Angles(math.rad(38), 0, 0),
	cup = CFrame.new(0, -1.12, -0.18) * CFrame.Angles(math.rad(-69), 0, 0),
}
local DRINK_VISUAL = { Cup = "Cup", Takeaway = "Takeaway" }

local function attachVisual(tool)
	local char = tool.Parent
	local arm = char and char:FindFirstChild("Right Arm")
	local vis = tool:FindFirstChild("Visual")
	if not arm or not vis then return end
	local hold = HOLD[tool:GetAttribute("HoldPose")] or HOLD.cup
	for _, part in ipairs(vis:GetChildren()) do
		if part:IsA("BasePart") then
			for _, w in ipairs(part:GetChildren()) do if w:IsA("Weld") then w:Destroy() end end
			part.Anchored = false; part.Massless = true; part.CanCollide = false; part.CanQuery = false; part.CanTouch = false
			local w = Instance.new("Weld"); w.Part0 = arm; w.Part1 = part
			w.C0 = hold * (part:GetAttribute("Local") or CFrame.new()); w.Parent = part
		end
	end
end

local function makeTool(name, kind, visualPrefix, attrs)
	local t = Instance.new("Tool")
	t.Name = name; t.RequiresHandle = false; t.CanBeDropped = false; t.ToolTip = name
	t:SetAttribute("JobItem", kind)
	t:SetAttribute("HoldPose", kind == "broom" and "broom" or "cup")
	for k, v in pairs(attrs or {}) do t:SetAttribute(k, v) end
	local vis = prop(visualPrefix, CFrame.new(), t, true)
	vis.Name = "Visual"
	for _, p in ipairs(vis:GetChildren()) do
		local tpl = Assets:FindFirstChild(p.Name)
		if tpl then p:SetAttribute("Local", tpl:GetAttribute("Local")) end
	end
	t.Equipped:Connect(function() attachVisual(t) end)
	return t
end

local function give(player, tool)
	local bp = player:FindFirstChildOfClass("Backpack")
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	tool.Parent = bp
	if hum and hum.Health > 0 then hum:EquipTool(tool) end
end

local function heldOrOwned(player, test)
	for _, c in ipairs({ player.Character, player:FindFirstChildOfClass("Backpack") }) do
		if c then for _, t in ipairs(c:GetChildren()) do if t:IsA("Tool") and test(t) then return t end end end
	end
end
local function holding(player, test)
	local c = player.Character
	if not c then return nil end
	for _, t in ipairs(c:GetChildren()) do if t:IsA("Tool") and test(t) then return t end end
end

local DRINKS = {
	{ name = "Espresso", milk = false }, { name = "Double espresso", milk = false }, { name = "Americano", milk = false },
	{ name = "Flat white", milk = true }, { name = "Latte", milk = true }, { name = "Cappuccino", milk = true },
	{ name = "Cortado", milk = true },
}

local function makeDrink(drinkName, cupKind, attrs)
	local t = makeTool(drinkName, "drink", DRINK_VISUAL[cupKind] or "Cup", attrs)
	t:SetAttribute("Cup", cupKind)
	t:SetAttribute("Sips", 0)
	t.Activated:Connect(function()
		local char = t.Parent
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if not hum or t:GetAttribute("Sipping") or (t:GetAttribute("Sips") or 0) >= SIPS then return end
		t:SetAttribute("Sipping", true); char:SetAttribute("Sipping", true)
		task.delay(1.6, function()   -- lift (~0.3 s), sip, lower: CaseArm blends the pose on every client
			if t.Parent then t:SetAttribute("Sipping", nil) end
			if char.Parent then char:SetAttribute("Sipping", nil) end
		end)
		local n = (t:GetAttribute("Sips") or 0) + 1
		t:SetAttribute("Sips", n)
		hum.Health = math.min(hum.MaxHealth, hum.Health + 4)
		if n >= SIPS then
			task.delay(1.0, function()
				if not t.Parent then return end
				local vis = t:FindFirstChild("Visual")
				local coffee = vis and vis:FindFirstChild("CupCoffee")
				if coffee then coffee:Destroy() end
				t.Name = "Empty cup"; t.ToolTip = "Empty cup"
				t:SetAttribute("Empty", true)
			end)
		end
	end)
	return t
end

-- something on the ground (or a table) that anyone can pick up
local function pickable(model, label, onTake, life)
	local cf, size = model:GetBoundingBox()
	local a = anchor("PickupAnchor", cf.Position + Vector3.new(0, size.Y / 2 + 0.5, 0), model)
	local pp = Instance.new("ProximityPrompt")
	pp.ActionText = "Pick up"; pp.ObjectText = label; pp.HoldDuration = 0.2; pp.MaxActivationDistance = 7
	pp.KeyboardKeyCode = Enum.KeyCode.E; pp.RequiresLineOfSight = false; pp.Parent = a
	local taken = false
	pp.Triggered:Connect(function(player)
		if taken then return end
		local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		if not hum or hum.Health <= 0 then return end
		taken = true
		model:Destroy()
		onTake(player)
	end)
	if life then Debris:AddItem(model, life) end
end

local function groundSpot(char)
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not root then return end
	local flat = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
	flat = flat.Magnitude > 0.1 and flat.Unit or Vector3.new(0, 0, -1)
	local rp = RaycastParams.new(); rp.FilterType = Enum.RaycastFilterType.Exclude; rp.FilterDescendantsInstances = { char, folder }
	local hit = workspace:Raycast(root.Position + flat * 2.4 + Vector3.new(0, 2, 0), Vector3.new(0, -14, 0), rp)
	return hit and hit.Position or (root.Position + flat * 2.4 - Vector3.new(0, 3, 0)), flat
end

-- ---------------------------------------------------------------- BARISTA places
local BAR = {
	clock = W(19.3, 26.0, 4.6),
	grind = W(11.3, 24.5, 5.8), shot = W(8.8, 24.5, 5.8), milk = W(10.4, 24.5, 6.4),
}
local TABLES = {
	{ name = "Table 1", pos = W(13.5, 4.5, 2.9) }, { name = "Table 2", pos = W(17.6, 9.5, 2.9) },
	{ name = "Table 3", pos = W(13.5, 13.5, 2.9) }, { name = "Table 4", pos = W(-6.5, -2.6, 2.9) },
	{ name = "Table 5", pos = W(-14.0, -2.6, 2.9) },
	{ name = "Takeaway", pos = W(6.4, 21.6, 4.6), takeaway = true },
}
do
	-- table tops: the visible marble (the TableTop part's top), not the collision hull a raycast finds 0.2 lower
	local tops = {}
	for _, d in ipairs(cafe:GetDescendants()) do
		if d:IsA("BasePart") and d.Name:find("TableTop") then table.insert(tops, d) end
	end
	local rp = RaycastParams.new(); rp.FilterType = Enum.RaycastFilterType.Exclude; rp.FilterDescendantsInstances = { folder }
	for _, t in ipairs(TABLES) do
		local best, bd
		for _, top in ipairs(tops) do
			local d = (Vector3.new(top.Position.X, 0, top.Position.Z) - Vector3.new(t.pos.X, 0, t.pos.Z)).Magnitude
			if d < 3 and (not bd or d < bd) then best, bd = top, d end
		end
		if best then
			t.pos = Vector3.new(best.Position.X, best.Position.Y + best.Size.Y / 2, best.Position.Z)
		else
			local hit = workspace:Raycast(t.pos + Vector3.new(0, 4, 0), Vector3.new(0, -8, 0), rp)
			if hit then t.pos = hit.Position + Vector3.new(0, 0.02, 0) end
		end
	end
end
-- the two chalkboards are where you sign on: the prompt sits right on each board's face
local SIGN_IN = CFrame.new(W(18.6, 18.6, 1.0)) * FACE * CFrame.Angles(0, math.rad(-18), 0)
local SIGN_OUT = CFrame.new(W(12.6, -3.2, 0.0)) * FACE * CFrame.Angles(0, math.rad(14), 0)
do
	local r = workspace:Raycast(SIGN_OUT.Position + Vector3.new(0, 6, 0), Vector3.new(0, -12, 0))
	if r then SIGN_OUT = SIGN_OUT + Vector3.new(0, r.Position.Y - SIGN_OUT.Position.Y, 0) end
end
local clockBar = anchor("BaristaClock", (SIGN_IN * CFrame.new(0, 2.4, -1.0)).Position)
prompt(clockBar, "Work the counter", "Barista wanted", 0.4, { Job = "barista", Step = "clock" })
prompt(anchor("BaristaClockOut", (SIGN_OUT * CFrame.new(0, 2.4, -1.0)).Position), "Work the counter", "Barista wanted", 0.4, { Job = "barista", Step = "clock" })
prompt(anchor("Grinder", BAR.grind), "Grind beans", "Grinder", 1.4, { Job = "barista", Step = "grind" })
prompt(anchor("Espresso", BAR.shot), "Pull the shot", "Espresso machine", 2.6, { Job = "barista", Step = "shot" })
prompt(anchor("SteamWand", BAR.milk), "Steam the milk", "Steam wand", 1.8, { Job = "barista", Step = "milk" })
for i, t in ipairs(TABLES) do
	t.anchor = anchor("Serve_" .. i, t.pos + Vector3.new(0, 0.9, 0))
	prompt(t.anchor, t.takeaway and "Put it out" or "Serve", t.name, 0.3, { Job = "barista", Step = "serve", Dest = i })
end
-- chalkboards: one inside by the counter end (with the pay), one on the pavement by the door (no prices outside)
local function chalkboard(name, cf, lines)
	local sign = prop("Sign", cf)
	sign.Name = name
	for _, p in ipairs(sign:GetChildren()) do p.CanCollide = false end
	-- the chalk face: the front board, leaning back 13 degrees (blender signFront (0, -0.416, 1.8))
	local face = Instance.new("Part")
	face.Name = "ChalkFace"; face.Size = Vector3.new(1.6, 3.3, 0.02); face.Transparency = 1
	face.Anchored = true; face.CanCollide = false; face.CanQuery = false; face.CanTouch = false
	face.CFrame = cf * CFrame.new(0, 1.8, -0.47) * CFrame.Angles(math.rad(13), 0, 0)
	face.Parent = sign
	local sg = Instance.new("SurfaceGui"); sg.Face = Enum.NormalId.Front; sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	sg.PixelsPerStud = 90; sg.LightInfluence = 0.75; sg.Parent = face
	local chalk = Font.new("rbxasset://fonts/families/PatrickHand.json")
	for _, l in ipairs(lines) do
		local t = Instance.new("TextLabel"); t.BackgroundTransparency = 1; t.Text = l[1]; t.FontFace = chalk; t.TextSize = l[4]
		t.TextColor3 = Color3.fromRGB(232, 230, 220); t.TextTransparency = 0.1; t.Position = UDim2.fromScale(0, l[2]); t.Size = UDim2.fromScale(1, l[3])
		t.Parent = sg
	end
	return sign
end
chalkboard("WantedSign", SIGN_IN, {
	{ "Barista", 0.06, 0.16, 56 }, { "wanted", 0.2, 0.12, 40 }, { "~", 0.33, 0.06, 34 },
	{ "ask behind", 0.42, 0.09, 28 }, { "the counter", 0.5, 0.09, 28 }, { "$25 an order", 0.66, 0.1, 32 }, { "+ tips", 0.76, 0.08, 26 },
})
chalkboard("PavementSign", SIGN_OUT, {
	{ "Trench", 0.06, 0.13, 46 }, { "Cafe", 0.18, 0.13, 46 }, { "~", 0.31, 0.06, 32 },
	{ "coffee", 0.4, 0.09, 30 }, { "all day", 0.48, 0.09, 30 }, { "Barista wanted", 0.64, 0.09, 28 }, { "ask inside", 0.73, 0.08, 26 },
})

-- ---------------------------------------------------------------- SWEEPER places
local CART_CF = CFrame.new(W(25.5, -7.0, 0.56)) * FACE * CFrame.Angles(0, math.rad(200), 0)
do
	local p = CART_CF.Position
	local r = workspace:Raycast(p + Vector3.new(0, 20, 0), Vector3.new(0, -40, 0))
	if r then CART_CF = CFrame.new(Vector3.new(p.X, r.Position.Y, p.Z)) * CART_CF.Rotation end
	local cart = prop("Cart", CART_CF)
	cart.Name = "SweeperCart"
	local plate = Instance.new("Part")
	plate.Name = "Plate"; plate.Size = Vector3.new(1.6, 0.62, 0.04); plate.Color = Color3.fromRGB(28, 60, 44); plate.Material = Enum.Material.SmoothPlastic
	plate.Anchored = true; plate.CanCollide = false; plate.CanQuery = false; plate.CanTouch = false
	plate.CFrame = CART_CF * CFrame.new(0, 2.65, -0.83); plate.Parent = cart
	local sg = Instance.new("SurfaceGui"); sg.Face = Enum.NormalId.Front; sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	sg.PixelsPerStud = 120; sg.LightInfluence = 0.8; sg.Parent = plate
	local rim = Instance.new("Frame"); rim.BackgroundTransparency = 1; rim.Position = UDim2.fromOffset(5, 5); rim.Size = UDim2.new(1, -10, 1, -10); rim.Parent = sg
	local st = Instance.new("UIStroke"); st.Color = Color3.fromRGB(226, 216, 190); st.Thickness = 2; st.Parent = rim
	local function txt(t, y, h, size, font)
		local l = Instance.new("TextLabel"); l.BackgroundTransparency = 1; l.Text = t; l.TextSize = size; l.FontFace = font
		l.TextColor3 = Color3.fromRGB(226, 216, 190); l.Position = UDim2.fromScale(0, y); l.Size = UDim2.fromScale(1, h); l.Parent = sg
	end
	txt("STREET CLEANING", 0.14, 0.42, 26, Font.fromEnum(Enum.Font.Antique))
	txt("sweepers wanted", 0.54, 0.32, 20, Font.new("rbxasset://fonts/families/Guru.json", Enum.FontWeight.Regular, Enum.FontStyle.Italic))
end
local clockSweep = anchor("SweeperClock", CART_CF.Position + Vector3.new(0, 3.2, 0))
prompt(clockSweep, "Sweep the streets", "Council cart", 0.4, { Job = "sweeper", Step = "clock" })
prompt(anchor("CartEmpty", CART_CF.Position + Vector3.new(0, 4.2, 0)), "Tip the bag in", "Council cart", 0.8, { Job = "sweeper", Step = "empty" })

-- ---------------------------------------------------------------- state
local shift = {}
local function send(p)
	local s = shift[p]
	local d = pdata(p)
	local st = { job = s and s.job or nil, earned = s and s.earned or 0, dollars = d and d.dollars or 0 }
	if s and s.job == "barista" then
		local o = s.order
		st.order = o and { no = o.no, drink = o.drink.name, dest = TABLES[o.dest].name, destIndex = o.dest, takeaway = TABLES[o.dest].takeaway == true,
			milk = o.drink.milk, step = o.step, wait = o.readyAt and math.max(0, o.readyAt - os.clock()) or nil } or nil
		st.orders = s.orders or 0
	elseif s and s.job == "sweeper" then
		st.bag = s.bag or 0; st.bagSize = BAG_SIZE; st.bags = s.bags or 0
		st.hasBroom = heldOrOwned(p, function(t) return t:GetAttribute("JobItem") == "broom" end) ~= nil
	end
	local step = st.order and st.order.step or nil
	if st.job == "sweeper" then step = (st.bag or 0) >= BAG_SIZE and "empty" or "sweep" end
	p:SetAttribute("Job", st.job); p:SetAttribute("JobStep", step)
	Update:FireClient(p, st)
end

local function pay(p, amount, why)
	local d = pdata(p)
	local s = shift[p]
	if not d or not s then return end
	d.dollars = (d.dollars or 0) + amount
	d.jobStats = type(d.jobStats) == "table" and d.jobStats or {}
	local js = d.jobStats[s.job] or { earned = 0, count = 0 }
	js.earned = (js.earned or 0) + amount; js.count = (js.count or 0) + 1
	d.jobStats[s.job] = js
	s.earned = (s.earned or 0) + amount
	pushStats(p, d)
	notify(p, string.format("%s  +$%d", why, amount))
end

local orderNo = math.random(10, 60)
local function newOrder(p)
	local s = shift[p]
	if not s or s.job ~= "barista" then return end
	orderNo += 1
	s.order = { no = orderNo, drink = DRINKS[math.random(#DRINKS)], dest = math.random(#TABLES), step = "grind", printed = os.clock() }
	pcall(function() SoundBank.play("carfx2", "tick", clockBar, 0.5, 2.2) end)   -- the ticket printer
	send(p)
end
local function queueOrder(p, delay)
	local s = shift[p]
	if not s then return end
	s.order = { waiting = true, readyAt = os.clock() + delay, step = "wait", no = 0, drink = DRINKS[1], dest = 1 }
	send(p)
	task.delay(delay, function() if shift[p] == s and s.job == "barista" and s.order and s.order.waiting then newOrder(p) end end)
end

local function isOrderDrink(p, t)
	local s = shift[p]
	return t:GetAttribute("JobItem") == "drink" and s and s.order and t:GetAttribute("OrderNo") == s.order.no and t:GetAttribute("Barista") == p.UserId
end

-- uniforms: welded to the torso over whatever you wear (models are in R6 Torso space)
local UNIFORM = { barista = { "Apron", "CapBarista" }, sweeper = { "Vest", "CapSweeper" } }
local function undress(p)
	local old = p.Character and p.Character:FindFirstChild("JobUniform")
	if old then old:Destroy() end
end
local function dress(p, job)
	local char = p.Character
	local torso = char and char:FindFirstChild("Torso")
	if not torso then return end
	undress(p)
	local m = Instance.new("Model"); m.Name = "JobUniform"
	for _, prefix in ipairs(UNIFORM[job] or {}) do
		for _, t in ipairs(Assets:GetChildren()) do
			if t.Name:sub(1, #prefix) == prefix then
				local part = t:Clone()
				part.Anchored = false; part.Massless = true; part.CanCollide = false; part.CanQuery = false; part.CanTouch = false
				part.CFrame = torso.CFrame * t:GetAttribute("Local")
				local w = Instance.new("Weld"); w.Part0 = torso; w.Part1 = part; w.C0 = t:GetAttribute("Local"); w.Parent = part
				part.Parent = m
			end
		end
	end
	m.Parent = char
end

local function startShift(p, job)
	if shift[p] then return end
	local s = { job = job, started = os.clock(), earned = 0, orders = 0, bag = 0, bags = 0 }
	shift[p] = s
	dress(p, job)
	if job == "barista" then
		notify(p, "On shift at Trench Cafe. Orders print at the till.")
		queueOrder(p, 3)
	else
		notify(p, "On the streets. Sweep up litter around the cafe; a full bag pays $25 at the cart.")
		if not heldOrOwned(p, function(t) return t:GetAttribute("JobItem") == "broom" end) then
			give(p, makeTool("Push broom", "broom", "Broom", { IssuedTo = p.UserId }))
		end
	end
	send(p)
end

local function endShift(p, quiet)
	local s = shift[p]
	if not s then return end
	shift[p] = nil
	-- hand back the broom; an unserved order drink goes back behind the counter (it's removed)
	for _, c in ipairs({ p.Character, p:FindFirstChildOfClass("Backpack") }) do
		if c then
			for _, t in ipairs(c:GetChildren()) do
				if t:IsA("Tool") and ((s.job == "sweeper" and t:GetAttribute("JobItem") == "broom") or (t:GetAttribute("OrderNo") and t:GetAttribute("Barista") == p.UserId)) then t:Destroy() end
			end
		end
	end
	undress(p)
	if not quiet then notify(p, string.format("Clocked out. Earned $%d this shift.", s.earned or 0)) end
	p:SetAttribute("Job", nil); p:SetAttribute("JobStep", nil)
	Update:FireClient(p, { job = nil })
end

-- ---------------------------------------------------------------- litter
local litterFolder = Instance.new("Folder"); litterFolder.Name = "Litter"; litterFolder.Parent = folder
local KINDS = { "PaperBall", "Flyer", "Can", "Takeaway" }
local function litterAt(pos, kind)
	local cf = CFrame.new(pos) * CFrame.Angles(0, math.random() * 6.28, 0)
	if kind == "Takeaway" then cf = cf * CFrame.new(0, 0.2, 0) * CFrame.Angles(0, 0, math.rad(90)) end   -- a cup on its side
	local m = prop(kind, cf, litterFolder)
	m.Name = "Litter"
	local a = anchor("LitterSpot", pos + Vector3.new(0, 0.8, 0), m)
	prompt(a, "Sweep up", "Litter", 0.9, { Job = "sweeper", Step = "sweep", Litter = true })
	return m
end
local sidewalks = {}
do
	local sw = workspace.World:FindFirstChild("Streetscape") and workspace.World.Streetscape:FindFirstChild("Sidewalks")
	if sw then
		for _, part in ipairs(sw:GetChildren()) do
			if part:IsA("BasePart") and (part.Position - F.Position).Magnitude < LITTER_RADIUS then table.insert(sidewalks, part) end
		end
	end
end
local function spawnLitter()
	if #sidewalks == 0 or #litterFolder:GetChildren() >= LITTER_MAX then return end
	for _ = 1, 8 do
		local sw = sidewalks[math.random(#sidewalks)]
		local h = sw.Size / 2
		local top = sw.CFrame:PointToWorldSpace(Vector3.new((math.random() * 2 - 1) * (h.X - 1.2), h.Y, (math.random() * 2 - 1) * (h.Z - 1.2)))
		local r = workspace:Raycast(top + Vector3.new(0, 12, 0), Vector3.new(0, -14, 0))
		if r and r.Instance == sw then litterAt(r.Position, KINDS[math.random(#KINDS)]); return end
	end
end
task.spawn(function()
	for _ = 1, LITTER_MAX - 4 do spawnLitter() end
	while true do task.wait(math.random(8, 16)); spawnLitter() end
end)

-- ---------------------------------------------------------------- serving + dropping
local function setDown(t, pos, life)
	-- a drink set down on a table / counter / the ground: the real cup, upright, anyone can pick it up
	local kind = t:GetAttribute("Cup") or "Cup"
	local name, sips, empty = t.Name, t:GetAttribute("Sips") or 0, t:GetAttribute("Empty")
	t:Destroy()
	local cup = prop(DRINK_VISUAL[kind] or "Cup", CFrame.new(pos) * FACE * CFrame.Angles(0, math.random() * 6.28, 0))
	cup.Name = name
	if empty then local c = cup:FindFirstChild("CupCoffee"); if c then c:Destroy() end end
	pickable(cup, name, function(taker)
		local d = makeDrink(name, kind, {})
		d:SetAttribute("Sips", sips)
		if empty then
			d:SetAttribute("Empty", true)
			local c = d.Visual:FindFirstChild("CupCoffee"); if c then c:Destroy() end
		end
		give(taker, d)
	end, life)
end

_G.RBXJobDrop = function(player, tool)
	if not tool or not tool:IsA("Tool") or not tool:GetAttribute("JobItem") then return false end
	local ground, flat = groundSpot(player.Character)
	if not ground then return false end
	local kind = tool:GetAttribute("JobItem")
	if kind == "broom" then
		tool:Destroy()
		local cf = CFrame.new(ground + Vector3.new(0, 0.25, 0)) * CFrame.Angles(0, math.atan2(-flat.X, -flat.Z) + math.rad(80), 0) * CFrame.Angles(math.rad(-90), 0, 0)
		local m = prop("Broom", cf * CFrame.new(0, 2.0, 0))
		m.Name = "Push broom"
		pickable(m, "Push broom", function(taker)
			give(taker, makeTool("Push broom", "broom", "Broom", {}))
			if shift[taker] then send(taker) end
		end, 600)
		if shift[player] then send(player) end
		return true
	end
	-- a drink: an order drink dropped by its barista means pulling that shot again
	local s = shift[player]
	if isOrderDrink(player, tool) then
		s.order.step = "shot"
		notify(player, "Dropped the order: pull it again.")
	end
	if tool:GetAttribute("Empty") and tool:GetAttribute("Cup") == "Takeaway" then
		tool:Destroy()
		litterAt(ground, "Takeaway")            -- an empty paper cup on the pavement is litter
	else
		setDown(tool, ground, 300)
	end
	if s then send(player) end
	return true
end

-- ---------------------------------------------------------------- prompts
local function onPrompt(pr, p)
	local job, step = pr:GetAttribute("Job"), pr:GetAttribute("Step")
	local s = shift[p]
	if step == "clock" then
		if s and s.job == job then endShift(p) elseif not s then startShift(p, job)
		else notify(p, "Clock out of your other job first.") end
		return
	end
	if not s or s.job ~= job then return end
	if job == "sweeper" then
		if step == "sweep" then
			if (s.bag or 0) >= BAG_SIZE then notify(p, "Your bag's full: tip it into the cart."); return end
			if not holding(p, function(t) return t:GetAttribute("JobItem") == "broom" end) then notify(p, "You need the broom in your hands."); return end
			local m = pr.Parent and pr.Parent.Parent
			if m and m.Name == "Litter" and m.Parent == litterFolder then
				m:Destroy()
				s.bag = (s.bag or 0) + 1
				pcall(function() SoundBank.play("carfx2", "tock", p.Character and p.Character:FindFirstChild("HumanoidRootPart"), 0.4, 0.7) end)
				if s.bag >= BAG_SIZE then notify(p, "Bag full. Tip it into the cart for $" .. PAY_BAG .. ".") end
				send(p)
			end
		elseif step == "empty" and (s.bag or 0) >= BAG_SIZE then
			s.bag = 0; s.bags = (s.bags or 0) + 1
			pay(p, PAY_BAG, "Bag tipped in")
			send(p)
		end
		return
	end
	local o = s.order
	if not o or o.waiting or o.step ~= step then return end
	local at = pr.Parent
	if step == "grind" then
		pcall(function() local snd = SoundBank.play("damage", "rim_scrape", at, 0.25, 2.4) if snd then Debris:AddItem(snd, 1.2) end end)
		o.step = "shot"
	elseif step == "shot" then
		pcall(function() local snd = SoundBank.play("casino", "fuel_flow", at, 0.35, 0.7) if snd then Debris:AddItem(snd, 2.5) end end)
		local cupKind = TABLES[o.dest].takeaway and "Takeaway" or "Cup"
		local old = heldOrOwned(p, function(t) return isOrderDrink(p, t) end)
		if old then old:Destroy() end
		give(p, makeDrink(o.drink.name, cupKind, { OrderNo = o.no, Barista = p.UserId }))
		o.step = o.drink.milk and "milk" or "serve"
	elseif step == "milk" then
		if not holding(p, function(t) return isOrderDrink(p, t) end) then notify(p, "Hold the cup to steam the milk into it."); return end
		pcall(function() local snd = SoundBank.play("casino", "fuel_flow", at, 0.4, 1.6) if snd then Debris:AddItem(snd, 1.8) end end)
		o.step = "serve"
	elseif step == "serve" then
		if pr:GetAttribute("Dest") ~= o.dest then return end
		local t = holding(p, function(x) return isOrderDrink(p, x) end)
		if not t then notify(p, "Bring the drink in your hands."); return end
		t:SetAttribute("OrderNo", nil); t:SetAttribute("Barista", nil)
		local dest = TABLES[o.dest]
		setDown(t, dest.pos + Vector3.new(math.random() * 0.6 - 0.3, 0, math.random() * 0.6 - 0.3), 120)
		s.orders = (s.orders or 0) + 1
		local quick = os.clock() - o.printed < 45
		pay(p, PAY_ORDER + (quick and math.random(2, 5) or 0), string.format("Order %d served%s", o.no, quick and " (tip)" or ""))
		s.order = nil
		queueOrder(p, math.random(12, 22))
		return
	end
	send(p)
end
local function hook(pr)
	if pr:IsA("ProximityPrompt") then pr.Triggered:Connect(function(p) onPrompt(pr, p) end) end
end
for _, pr in ipairs(CS:GetTagged("JobPrompt")) do hook(pr) end
CS:GetInstanceAddedSignal("JobPrompt"):Connect(hook)

Action.OnServerInvoke = function(p, what)
	if what == "quit" then endShift(p); return { ok = true } end
	if what == "state" then send(p); return { ok = true } end
	return { ok = false }
end
local function onPlayer(p)
	-- a new, broke player gets pointed at the two jobs once
	task.spawn(function()
		task.wait(12)
		while p.Parent and p:GetAttribute("IntroPending") ~= false do task.wait(1) end   -- not over the first-join story
		task.wait(4)
		local d = p.Parent and pdata(p)
		if d and not d.jobStats and (d.dollars or 0) <= 400 and (d.money or 0) < 1 then
			notify(p, "Short on cash? Trench Cafe needs a barista (ask behind the counter), or grab a broom from the green cart outside.")
		end
	end)
	p.CharacterAdded:Connect(function()
		-- a re-spawned sweeper on shift gets a broom again
		task.wait(0.6)
		local s = shift[p]
		if s and s.job == "sweeper" and not heldOrOwned(p, function(t) return t:GetAttribute("JobItem") == "broom" end) then
			local t = makeTool("Push broom", "broom", "Broom", { IssuedTo = p.UserId }); t.Parent = p:FindFirstChildOfClass("Backpack")
		end
		if s then dress(p, s.job); send(p) end
	end)
end
Players.PlayerAdded:Connect(onPlayer)
for _, p in ipairs(Players:GetPlayers()) do onPlayer(p) end
Players.PlayerRemoving:Connect(function(p) shift[p] = nil end)
print("[JobService] ready: barista + sweeper")
