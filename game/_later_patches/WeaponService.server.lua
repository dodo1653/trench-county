-- WeaponService: purchase, inventory, server-authoritative shooting, healing items, kill credit.
-- Ownership persists in playerData.ownedWeapons (guns) and playerData.consumables (bandage / medkit counts).
-- Guns are Tools holding a "Gun" model; on equip the server mounts Gun.Root to the Torso with a Motor6D
-- ("GunMotor") so everyone sees it; every client then poses arms + gun from the replicated AimPitch/Stance.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local CollectionService = game:GetService("CollectionService")

local GameEvents = ReplicatedStorage:WaitForChild("GameEvents")
local Catalog = require(ReplicatedStorage:WaitForChild("WeaponCatalog"))
local WeaponsFolder = ServerStorage:WaitForChild("Weapons")

local function remote(className, name)
	local r = GameEvents:FindFirstChild(name)
	if not r then r = Instance.new(className); r.Name = name; r.Parent = GameEvents end
	return r
end
local WeaponFire = remote("RemoteEvent", "WeaponFire")
local WeaponReload = remote("RemoteEvent", "WeaponReload")
local WeaponFx = remote("RemoteEvent", "WeaponFx")
local WeaponAmmo = remote("RemoteEvent", "WeaponAmmo")
local AimSync = remote("RemoteEvent", "AimSync")
local HealUse = remote("RemoteEvent", "HealUse")
local CombatFeed = remote("RemoteEvent", "CombatFeed")      -- (kind, data) to one player: "kill", "heal", "inventory"
local GetInventory = remote("RemoteFunction", "GetInventory")

local RED = Color3.fromRGB(255, 90, 80)
local GREEN = Color3.fromRGB(80, 255, 120)
local AMBER = Color3.fromRGB(255, 200, 80)

local function pdata(player)
	local all = _G.BloxfunPlayerData
	return all and all[player.UserId]
end
local function notify(player, text, color) GameEvents.Notification:FireClient(player, text, color) end
local function pushStats(player, data)
	local rank = _G.RBXfunRankOf and _G.RBXfunRankOf(data) or "Newcomer"
	GameEvents.UpdateStats:FireClient(player, data.money, data.points, rank, data.dollars)
end

------------------------------------------------------------------ safe zones
local SAFE_ZONES_ENABLED = false   -- user request 2026-10-17: off for now
local function inSafeZone(pos)
	if not SAFE_ZONES_ENABLED then return false end
	for _, v in ipairs(CollectionService:GetTagged("SafeZone")) do
		if v:IsA("BasePart") then
			local lp = v.CFrame:PointToObjectSpace(pos)
			local h = v.Size / 2
			if math.abs(lp.X) <= h.X and math.abs(lp.Y) <= h.Y and math.abs(lp.Z) <= h.Z then return true end
		end
	end
	return false
end

------------------------------------------------------------------ inventory
local function migrate(player, data)
	data.ownedWeapons = data.ownedWeapons or {}
	data.consumables = data.consumables or {}
	local refund = 0
	for id in pairs(data.ownedWeapons) do
		if not Catalog.Get(id) then
			local l = Catalog.Legacy[id]
			data.ownedWeapons[id] = nil
			if l and l.to then data.ownedWeapons[l.to] = true
			elseif l and l.refund then refund += l.refund end
		end
	end
	if refund > 0 then
		data.dollars = (data.dollars or 0) + refund
		notify(player, "Liberty Arms refunded $" .. refund .. " for retired guns", AMBER)
		pushStats(player, data)
	end
end

-- One gun is carried at a time (data.carriedGun). Other owned guns stay in your name at Liberty Arms:
-- using a gun you own there switches to it. false = carrying no gun (e.g. after dropping it).
local function carried(data)
	local c = data.carriedGun
	if c and data.ownedWeapons and data.ownedWeapons[c] then return c end
	if c == false then return nil end
	for _, item in ipairs(Catalog.Items) do
		if item.kind == "gun" and data.ownedWeapons and data.ownedWeapons[item.id] then data.carriedGun = item.id; return item.id end
	end
	return nil
end
local function inventoryOf(data)
	local inv = {}
	local gunId = carried(data)
	for _, item in ipairs(Catalog.Items) do
		if item.kind == "gun" and item.id == gunId then
			table.insert(inv, { id = item.id, count = 1 })
		elseif item.kind == "heal" then
			local n = data.consumables and data.consumables[item.id] or 0
			if n > 0 then table.insert(inv, { id = item.id, count = n }) end
		end
	end
	return inv
end

local function syncTools(player)
	local data = pdata(player)
	if not data then return end
	migrate(player, data)
	local backpack = player:FindFirstChildOfClass("Backpack")
	local char = player.Character
	if not backpack then return end
	local want = {}
	for _, e in ipairs(inventoryOf(data)) do want[e.id] = e.count end
	-- remove tools for things no longer held
	for _, container in ipairs({ backpack, char }) do
		if container then
			for _, t in ipairs(container:GetChildren()) do
				local id = t:IsA("Tool") and t:GetAttribute("WeaponId")
				if id and not want[id] then t:Destroy() end
			end
		end
	end
	for id, count in pairs(want) do
		local item = Catalog.Get(id)
		local has = backpack:FindFirstChild(item.name) or (char and char:FindFirstChild(item.name))
		if not has then
			local template = WeaponsFolder:FindFirstChild(item.name)
			if template then has = template:Clone(); has.Parent = backpack end
		end
		if has then has:SetAttribute("Count", count) end
	end
	CombatFeed:FireClient(player, "inventory", inventoryOf(data))
end
GetInventory.OnServerInvoke = function(player)
	local data = pdata(player)
	return data and inventoryOf(data) or {}
end

local function buy(player, id)
	local data = pdata(player)
	local item = Catalog.Get(id)
	if not data or not item then return end
	migrate(player, data)
	if item.kind == "gun" then
		if data.ownedWeapons[id] then
			if carried(data) == id then notify(player, "You're already carrying the " .. item.name .. ".", AMBER)
			else data.carriedGun = id; notify(player, "Now carrying the " .. item.name .. ".", GREEN) end
			syncTools(player); return
		end
	else
		if (data.consumables[id] or 0) >= item.stack then notify(player, "You can't carry more " .. item.name .. "s.", AMBER); return end
	end
	if (data.dollars or 0) < item.price then notify(player, "Need $" .. item.price .. " for the " .. item.name, RED); return false, "Not enough cash" end
	data.dollars -= item.price
	if item.kind == "gun" then data.ownedWeapons[id] = true; data.carriedGun = id else data.consumables[id] = (data.consumables[id] or 0) + 1 end
	syncTools(player)
	pushStats(player, data)
	notify(player, "Purchased: " .. item.name, GREEN)
	return true
end

-- Liberty Arms price card (StarterPlayerScripts.GunShopUI): the display prompts open it; buying happens there
local ShopFn = remote("RemoteFunction", "WeaponShop")
local ShopOpen = remote("RemoteEvent", "WeaponShopOpen")
local function shopState(player)
	local data = pdata(player)
	if not data then return { ok = false, err = "Loading" } end
	migrate(player, data)
	return { ok = true, dollars = data.dollars or 0, owned = data.ownedWeapons or {}, carried = carried(data), consumables = data.consumables or {} }
end
ShopFn.OnServerInvoke = function(player, action, id)
	if action == "buy" and type(id) == "string" and Catalog.Get(id) then
		local ok, err = buy(player, id)
		local st = shopState(player)
		if ok == false then st.err = err end
		return st
	end
	return shopState(player)
end

local function hookPrompt(prompt)
	if not prompt:IsA("ProximityPrompt") or prompt.Name ~= "WeaponPrompt" then return end
	local part = prompt.Parent
	prompt.ActionText = "Look"
	prompt.Triggered:Connect(function(player)
		local id = part and part:GetAttribute("WeaponId")
		if id then ShopOpen:FireClient(player, id) end
	end)
end
task.spawn(function()
	local world = workspace:WaitForChild("World")
	for _, d in ipairs(world:GetDescendants()) do hookPrompt(d) end
	world.DescendantAdded:Connect(hookPrompt)
end)

------------------------------------------------------------------ mounting (Torso -> Gun.Root)
local HOLD = {
	rifle = CFrame.new(0.55, 0.15, -1.15),
	pistol = CFrame.new(0.35, 0.35, -1.9),
	heal = CFrame.new(1.0, 0.15, -2.2),   -- held out at chest height, past the hand (it used to sit inside the arm)
}
local function motorFor(torso, tool)
	for _, m in ipairs(torso:GetChildren()) do
		if m:IsA("Motor6D") and m.Name == "GunMotor" and m.Part1 and m.Part1:IsDescendantOf(tool) then return m end
	end
end
local function mount(char, tool)
	local torso = char:FindFirstChild("Torso")
	local gun = tool:FindFirstChild("Gun")
	local root = gun and gun.PrimaryPart
	if not torso or not root then return end
	local item = Catalog.Get(tool:GetAttribute("WeaponId"))
	local m = motorFor(torso, tool) or Instance.new("Motor6D")
	m.Name = "GunMotor"
	m.Part0 = torso
	m.Part1 = root
	m.C0 = HOLD[item and (item.kind == "heal" and "heal" or item.hold) or "rifle"]
	m.C1 = CFrame.new()
	m.Parent = torso
end
local function unmount(char, tool)
	local torso = char:FindFirstChild("Torso")
	if not torso then return end
	for _, m in ipairs(torso:GetChildren()) do
		if m:IsA("Motor6D") and m.Name == "GunMotor" and (not m.Part1 or m.Part1:IsDescendantOf(tool) or not m.Part1:IsDescendantOf(char)) then m:Destroy() end
	end
end

------------------------------------------------------------------ aim / stance replication
local lastAim = {}
AimSync.OnServerEvent:Connect(function(player, pitch, stance)
	local now = os.clock()
	if lastAim[player] and now - lastAim[player] < 0.06 then return end
	lastAim[player] = now
	local char = player.Character
	if not char or type(pitch) ~= "number" then return end
	char:SetAttribute("AimPitch", math.clamp(pitch, -1.3, 1.3))
	if stance == "sprint" or stance == "crouch" or stance == "stand" or stance == "ads" then char:SetAttribute("Stance", stance) end
end)

------------------------------------------------------------------ shooting
local state = {}
local function st(player)
	local s = state[player]
	if not s then s = { last = 0, ammo = {}, reloading = {}, healing = nil }; state[player] = s end
	return s
end
local function equippedItem(player)
	local char = player.Character
	local tool = char and char:FindFirstChildOfClass("Tool")
	local id = tool and tool:GetAttribute("WeaponId")
	return id and Catalog.Get(id), tool
end

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.IgnoreWater = true
rayParams.CollisionGroup = "Bullet"   -- passes car collision hulls (VehicleService), hits the real bodywork

local VehicleDamage = require(game:GetService("ServerScriptService"):WaitForChild("VehicleDamage"))
local WindowDamage = require(game:GetService("ServerScriptService"):WaitForChild("WindowDamage"))   -- town windows (2026-10-19)
local PumpDamage = require(game:GetService("ServerScriptService"):WaitForChild("PumpDamage"))       -- fuel pumps blow up (2026-10-19)

local function credit(killer, victimModel)
	local data = pdata(killer)
	if data then
		data.points = (data.points or 0) + Catalog.KILL_POINTS
		pushStats(killer, data)
	end
	local vp = Players:GetPlayerFromCharacter(victimModel)
	CombatFeed:FireClient(killer, "kill", { name = vp and vp.DisplayName or victimModel.Name, points = Catalog.KILL_POINTS })
	if vp then CombatFeed:FireClient(vp, "killed", { by = killer.DisplayName }) end
end

VehicleDamage.onKill = function(killer, victimModel) credit(killer, victimModel) end

WeaponFire.OnServerEvent:Connect(function(player, id, origin, dirs)
	local item, tool = equippedItem(player)
	if not item or item.id ~= id or item.kind ~= "gun" then return end
	local data = pdata(player)
	if not data or not (data.ownedWeapons and data.ownedWeapons[id]) then return end
	if typeof(origin) ~= "Vector3" or type(dirs) ~= "table" or #dirs < 1 or #dirs > item.pellets then return end
	local char = player.Character
	local head = char and char:FindFirstChild("Head")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not head or not hum or hum.Health <= 0 then return end
	if (origin - head.Position).Magnitude > 9 then return end
	local s = st(player)
	local now = os.clock()
	if now - s.last < (60 / item.rpm) * 0.85 then return end
	if s.reloading[id] and now < s.reloading[id] then return end
	local ammo = s.ammo[id] or item.mag
	if ammo <= 0 then return end
	s.last = now
	s.ammo[id] = ammo - 1
	if inSafeZone(head.Position) then notify(player, "Weapons are disabled in safe zones.", AMBER); return end
	rayParams.FilterDescendantsInstances = { char }
	local aim = dirs[1]
	local hits = {}
	local maxSpread = math.rad(item.spread * 2 + 3)
	for _, d in ipairs(dirs) do
		if typeof(d) ~= "Vector3" or d.Magnitude < 0.5 then continue end
		d = d.Unit
		if math.acos(math.clamp(d:Dot(aim.Unit), -1, 1)) > maxSpread then d = aim.Unit end
		local r = workspace:Raycast(origin, d * item.range, rayParams)
		-- cars: bullet holes, tyres, smoke and fire (VehicleDamage); a round through a window carries on into the cabin
		if r and r.Instance then
			local vh0 = VehicleDamage.hit(player, r.Instance, r.Position, r.Normal, item, d)
			if vh0 and vh0.pass then
				local left = item.range - (r.Position - origin).Magnitude
				local p2 = RaycastParams.new(); p2.FilterType = Enum.RaycastFilterType.Exclude; p2.IgnoreWater = true; p2.CollisionGroup = "Bullet"
				p2.FilterDescendantsInstances = { char, r.Instance }
				local r2 = left > 0 and workspace:Raycast(r.Position + d * 0.05, d * left, p2)
				if r2 then
					if VehicleDamage.carOf(r2.Instance) and not r2.Instance:FindFirstAncestorOfClass("Model"):FindFirstChildOfClass("Humanoid") then
						VehicleDamage.hit(player, r2.Instance, r2.Position, r2.Normal, item, d)
					end
					r = r2
				end
			end
		end
		-- town windows: single panes shatter, big glazing cracks; the round carries on through the glass (2026-10-19)
		-- a pane inside an invisible wall collider (the cafe shopfront) is found by WindowDamage.behindCollider; once
		-- shattered it is an open hole the round flies through
		local skipped = { char }
		for _ = 1, 4 do
			if not (r and r.Instance) or VehicleDamage.carOf(r.Instance) then break end
			local through = WindowDamage.behindCollider(r, d)
			if through then table.insert(skipped, through.Collider); r = through end
			if not (through and through.Open) and not WindowDamage.hit(player, r.Instance, r.Position, r.Normal, d) then break end
			table.insert(skipped, r.Instance)
			local left = item.range - (r.Position - origin).Magnitude
			local pg = RaycastParams.new(); pg.FilterType = Enum.RaycastFilterType.Exclude; pg.IgnoreWater = true; pg.CollisionGroup = "Bullet"
			pg.FilterDescendantsInstances = skipped
			local rn = left > 0 and workspace:Raycast(r.Position + d * 0.05, d * left, pg)
			if not rn then r = nil; break end
			r = rn
		end
		-- fuel pumps: leak, catch fire, explode (PumpDamage)
		if r and r.Instance and not VehicleDamage.carOf(r.Instance) then PumpDamage.hit(player, r.Instance, r.Position, r.Normal, item) end
		local hitPos = r and r.Position or (origin + d * item.range)
		local victim = false
		if r and r.Instance then
			local model = r.Instance:FindFirstAncestorOfClass("Model")
			local vh = model and model:FindFirstChildOfClass("Humanoid")
			if not vh and model and model.Parent then
				model = model.Parent:IsA("Model") and model.Parent or model
				vh = model:FindFirstChildOfClass("Humanoid")
			end
			if vh and vh.Health > 0 and model ~= char then
				local vroot = model:FindFirstChild("HumanoidRootPart")
				if not (vroot and inSafeZone(vroot.Position)) then
					local dist = (hitPos - origin).Magnitude
					local falloff = math.clamp(1 - math.max(0, dist - item.range * 0.5) / item.range, 0.6, 1)
					local dmg = item.damage * falloff * (r.Instance.Name == "Head" and 1.6 or 1)
					local tag = vh:FindFirstChild("creator") or Instance.new("ObjectValue")
					tag.Name = "creator"; tag.Value = player; tag.Parent = vh
					local before = vh.Health
					vh:TakeDamage(dmg)
					victim = true
					if before > 0 and vh.Health <= 0 then credit(player, model) end
				end
			end
		end
		table.insert(hits, { hitPos, r and r.Normal or Vector3.yAxis, victim, r ~= nil })
	end
	WeaponFx:FireAllClients(player, id, origin, hits)
	WeaponAmmo:FireClient(player, id, s.ammo[id], item.mag)
end)

WeaponReload.OnServerEvent:Connect(function(player, id)
	local item = equippedItem(player)
	if not item or item.id ~= id or item.kind ~= "gun" then return end
	local s = st(player)
	if s.reloading[id] and os.clock() < s.reloading[id] then return end
	if (s.ammo[id] or item.mag) >= item.mag then return end
	s.reloading[id] = os.clock() + item.reload
	task.delay(item.reload, function()
		s.ammo[id] = item.mag
		if player.Parent then WeaponAmmo:FireClient(player, id, item.mag, item.mag) end
	end)
end)

------------------------------------------------------------------ healing
HealUse.OnServerEvent:Connect(function(player, id, action)
	local item, tool = equippedItem(player)
	local s = st(player)
	if action == "cancel" then s.healing = nil; return end
	if not item or item.id ~= id or item.kind ~= "heal" then return end
	local data = pdata(player)
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not data or not hum or hum.Health <= 0 then return end
	if (data.consumables[id] or 0) <= 0 then return end
	if hum.Health >= hum.MaxHealth then notify(player, "You're already at full health.", AMBER); return end
	if s.healing then return end
	local token = {}
	s.healing = token
	CombatFeed:FireClient(player, "healStart", { id = id, time = item.useTime })
	task.delay(item.useTime, function()
		if s.healing ~= token then return end
		s.healing = nil
		local still = char:FindFirstChild(item.name)
		if not still or hum.Health <= 0 then CombatFeed:FireClient(player, "healCancel", {}); return end
		data.consumables[id] = math.max(0, (data.consumables[id] or 0) - 1)
		hum.Health = math.min(hum.MaxHealth, hum.Health + item.heal)
		CombatFeed:FireClient(player, "healDone", { id = id, heal = item.heal })
		syncTools(player)
	end)
end)

------------------------------------------------------------------ dropping items and cash
-- Backspace drops what's in your hands; G drops cash. Drops lie on the ground with a "Pick up" prompt for anyone.
-- A gun changes owner when it's picked up; heal items drop one at a time; cash moves between wallets.
local DropItem = remote("RemoteEvent", "DropItem")
local dropsFolder = workspace:FindFirstChild("Drops") or Instance.new("Folder")
dropsFolder.Name = "Drops"; dropsFolder.Parent = workspace
local DROP_LIFE, MAX_DROPS = 600, 25
local lastDrop, dropCount = {}, {}
local dropParams = RaycastParams.new()
dropParams.FilterType = Enum.RaycastFilterType.Exclude

local function money(n)
	local s = tostring(math.floor(n))
	local out = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
	return "$" .. out:gsub("^,", "")
end

-- the spot on the ground in front of the player
local function dropSpot(char)
	local root = char:FindFirstChild("HumanoidRootPart")
	if not root then return nil end
	local flat = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
	flat = flat.Magnitude > 0.1 and flat.Unit or Vector3.new(0, 0, -1)
	local from = root.Position + flat * 2.6 + Vector3.new(0, 2, 0)
	dropParams.FilterDescendantsInstances = { char, dropsFolder }
	local hit = workspace:Raycast(from, Vector3.new(0, -14, 0), dropParams)
	return hit and hit.Position or (root.Position + flat * 2.6 - Vector3.new(0, 3, 0)), flat
end

-- lay a model on the ground (anchored, no collisions) and give it a pickup prompt
local function placeDrop(owner, model, ground, yaw, objectText, onTake, onExpire)
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") then d.Anchored = true; d.CanCollide = false; d.CanTouch = false; d.CanQuery = true end
	end
	model:PivotTo(CFrame.new(ground) * CFrame.Angles(0, yaw, 0) * model:GetPivot().Rotation)
	local cf, size = model:GetBoundingBox()
	model:PivotTo(model:GetPivot() + Vector3.new(0, ground.Y + 0.03 - (cf.Position.Y - size.Y / 2), 0))
	-- the prompt sits on an invisible anchor just above the item (open space, so it isn't hidden behind the mesh)
	local cf2, size2 = model:GetBoundingBox()
	local anchor = Instance.new("Part")
	anchor.Name = "PickupAnchor"; anchor.Size = Vector3.new(0.3, 0.3, 0.3); anchor.Transparency = 1
	anchor.Anchored = true; anchor.CanCollide = false; anchor.CanTouch = false; anchor.CanQuery = false
	anchor.CFrame = CFrame.new(cf2.Position + Vector3.new(0, size2.Y / 2 + 0.6, 0)); anchor.Parent = model
	local pp = Instance.new("ProximityPrompt")
	pp.Name = "PickupPrompt"; pp.ActionText = "Pick up"; pp.ObjectText = objectText
	pp.HoldDuration = 0.25; pp.MaxActivationDistance = 8; pp.KeyboardKeyCode = Enum.KeyCode.E; pp.Parent = anchor
	model.Parent = dropsFolder
	dropCount[owner] = (dropCount[owner] or 0) + 1
	local taken = false
	pp.Triggered:Connect(function(player)
		if taken then return end
		local char = player.Character
		local root = char and char:FindFirstChild("HumanoidRootPart")
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if not root or not hum or hum.Health <= 0 or (root.Position - anchor.Position).Magnitude > 12 then return end
		if onTake(player) then
			taken = true
			dropCount[owner] = math.max(0, (dropCount[owner] or 1) - 1)
			model:Destroy()
		end
	end)
	task.delay(DROP_LIFE, function()
		if not taken and model.Parent then
			taken = true; dropCount[owner] = math.max(0, (dropCount[owner] or 1) - 1)
			if onExpire then pcall(onExpire) end
			model:Destroy()
		end
	end)
end

-- a bundle of banknotes: a few slightly fanned notes under a paper band per brick
local function cashModel(amount)
	local m = Instance.new("Model"); m.Name = "Cash"
	local bricks = amount >= 10000 and 3 or (amount >= 1000 and 2 or 1)
	local root
	for b = 1, bricks do
		local base = CFrame.new((b - 1) * 0.08, (b - 1) * 0.2, (b - 1) * 0.05) * CFrame.Angles(0, math.rad((b - 1) * 9), 0)
		for k = 0, 3 do
			local p = Instance.new("Part")
			p.Name = "Note"; p.Size = Vector3.new(1.25, 0.045, 0.56); p.Material = Enum.Material.SmoothPlastic
			p.Color = k % 2 == 0 and Color3.fromRGB(122, 138, 108) or Color3.fromRGB(112, 128, 100)
			p.CFrame = base * CFrame.new(0, k * 0.046, 0) * CFrame.Angles(0, math.rad((k - 1.5) * 2.2), 0)
			p.Parent = m
			root = root or p
		end
		local band = Instance.new("Part")
		band.Name = "Band"; band.Size = Vector3.new(0.3, 0.2, 0.585); band.Material = Enum.Material.SmoothPlastic
		band.Color = Color3.fromRGB(196, 172, 120); band.CFrame = base * CFrame.new(0, 0.07, 0); band.Parent = m
	end
	m.PrimaryPart = root
	return m
end

local function dropEquipped(player, data)
	local item, tool = equippedItem(player)
	if not item or not tool then return end
	local char = player.Character
	local ground, flat = dropSpot(char)
	if not ground then return end
	local gun = tool:FindFirstChild("Gun")
	local visual = gun and gun:Clone()
	if not visual then return end
	for _, d in ipairs(visual:GetDescendants()) do if d:IsA("Attachment") or d:IsA("Motor6D") then d:Destroy() end end
	visual.Name = item.name
	-- lie on its side, muzzle across the player's path
	visual:PivotTo(CFrame.new() * CFrame.Angles(0, 0, math.rad(90)))
	local yaw = math.atan2(-flat.X, -flat.Z) + math.rad(math.random(60, 120))
	if item.kind == "gun" then
		data.ownedWeapons[item.id] = nil
		if data.carriedGun == item.id then data.carriedGun = false end
	else
		data.consumables[item.id] = math.max(0, (data.consumables[item.id] or 0) - 1)
	end
	syncTools(player)
	placeDrop(player, visual, ground, yaw, item.name, function(taker)
		local d = pdata(taker)
		if not d then return false end
		migrate(taker, d)
		if item.kind == "gun" then
			d.ownedWeapons[item.id] = true
			d.carriedGun = item.id
			notify(taker, "Picked up the " .. item.name, GREEN)
		else
			if (d.consumables[item.id] or 0) >= item.stack then notify(taker, "You can't carry more " .. item.name .. "s.", AMBER); return false end
			d.consumables[item.id] = (d.consumables[item.id] or 0) + 1
			notify(taker, "Picked up a " .. item.name, GREEN)
		end
		syncTools(taker)
		return true
	end)
end

local function dropCash(player, data, amount)
	amount = tonumber(amount)
	if not amount or amount ~= amount then return end
	amount = math.floor(amount)
	if amount < 1 then return end
	if amount > (data.dollars or 0) then notify(player, "You don't have " .. money(amount) .. ".", RED); return end
	local ground, flat = dropSpot(player.Character)
	if not ground then return end
	data.dollars -= amount
	pushStats(player, data)
	notify(player, "Dropped " .. money(amount), AMBER)
	placeDrop(player, cashModel(amount), ground, math.random() * math.pi * 2, money(amount), function(taker)
		local d = pdata(taker)
		if not d then return false end
		d.dollars = (d.dollars or 0) + amount
		pushStats(taker, d)
		notify(taker, "Picked up " .. money(amount), GREEN)
		return true
	end)
end

-- the carried briefcase: it goes down with whatever cash is inside; whoever picks it up gets the case and the money
-- (LuxuryService keeps the bookkeeping: until it changes hands the case and its cash stay in the owner's save)
local function dropCase(player)
	local L = _G.RBXLuxCase
	local ground, flat = dropSpot(player.Character)
	if not ground then return end
	local visual, name = L.drop(player)
	if not visual then return end
	for _, d in ipairs(visual:GetDescendants()) do
		if d:IsA("Attachment") or d:IsA("Motor6D") or d:IsA("JointInstance") or d:IsA("WeldConstraint") then d:Destroy() end
	end
	visual.Name = name
	visual:PivotTo(CFrame.new() * CFrame.Angles(0, 0, math.rad(90)))     -- on its side, like a dropped bag
	placeDrop(player, visual, ground, math.atan2(-flat.X, -flat.Z) + math.rad(math.random(60, 120)), name,
		function(taker) return L.pickup(taker, player) end,
		function() L.restore(player) end)
	L.placed(player, visual)
	notify(player, "Dropped your " .. name .. ".", AMBER)
end

DropItem.OnServerEvent:Connect(function(player, kind, amount)
	local now = os.clock()
	if lastDrop[player] and now - lastDrop[player] < 0.6 then return end
	local data = pdata(player)
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not data or not hum or hum.Health <= 0 or hum.Sit then return end
	if (dropCount[player] or 0) >= MAX_DROPS then notify(player, "Too many of your things are lying around.", AMBER); return end
	lastDrop[player] = now
	migrate(player, data)
	if kind == "item" then
		local held = char:FindFirstChildWhichIsA("Tool")
		if _G.RBXLuxCase and _G.RBXLuxCase.held(player) then dropCase(player)
		elseif held and held:GetAttribute("JobItem") and _G.RBXJobDrop then _G.RBXJobDrop(player, held)   -- drinks / brooms (JobService)
		else dropEquipped(player, data) end
	elseif kind == "cash" then dropCash(player, data, amount) end
end)

-- dying with cash on you (2026-10-19, user): 70 % of the wallet ($) falls where you died, for anyone to pick up.
-- Money in the bank and in a briefcase is safe; this is the reason to deposit.
local DEATH_DROP = 0.7
local function deathDrop(player, char)
	local data = pdata(player)
	if not data then return end
	local amount = math.floor((data.dollars or 0) * DEATH_DROP)
	if amount < 1 then return end
	local root = char:FindFirstChild("HumanoidRootPart") or char:FindFirstChild("Torso")
	if not root then return end
	dropParams.FilterDescendantsInstances = { char, dropsFolder }
	local hit = workspace:Raycast(root.Position + Vector3.new(0, 2, 0), Vector3.new(0, -14, 0), dropParams)
	local ground = hit and hit.Position or (root.Position - Vector3.new(0, 3, 0))
	data.dollars -= amount
	pushStats(player, data)
	notify(player, "You dropped " .. money(amount) .. " when you died. Cash in the bank is safe.", RED)
	placeDrop(player, cashModel(amount), ground, math.random() * math.pi * 2, money(amount), function(taker)
		local d = pdata(taker)
		if not d then return false end
		d.dollars = (d.dollars or 0) + amount
		pushStats(taker, d)
		notify(taker, "Picked up " .. money(amount), GREEN)
		return true
	end)
end

------------------------------------------------------------------ lifecycle
local function onCharacter(player, char)
	task.spawn(function()
		local hum = char:WaitForChild("Humanoid", 10)
		if hum then hum.Died:Once(function() pcall(deathDrop, player, char) end) end
	end)
	char.ChildAdded:Connect(function(c)
		if c:IsA("Tool") and c:GetAttribute("WeaponId") then mount(char, c) end
	end)
	char.ChildRemoved:Connect(function(c)
		if c:IsA("Tool") and c:GetAttribute("WeaponId") then
			unmount(char, c)
			local s = state[player]; if s then s.healing = nil end
		end
	end)
	task.wait(0.5)
	syncTools(player)
end
local function onPlayer(player)
	player.CharacterAdded:Connect(function(char) onCharacter(player, char) end)
	if player.Character then task.spawn(onCharacter, player, player.Character) end
	task.spawn(function()
		for _ = 1, 30 do
			if pdata(player) then syncTools(player) return end
			task.wait(1)
		end
	end)
end
Players.PlayerAdded:Connect(onPlayer)
for _, p in ipairs(Players:GetPlayers()) do onPlayer(p) end
Players.PlayerRemoving:Connect(function(p) state[p] = nil; lastAim[p] = nil; lastDrop[p] = nil; dropCount[p] = nil end)

print("[WeaponService] ready:", #Catalog.Items, "items")
