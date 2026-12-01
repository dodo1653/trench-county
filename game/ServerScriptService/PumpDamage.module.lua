-- PumpDamage (ServerScriptService, ModuleScript, 2026-10-19, user: "make the gas stations explode the same way" as cars).
-- Every fuel pump at both stations (World.GasStation.Pumps and every FuelStation-tagged model's Pumps) takes gunfire:
--   * health < 60 %: it leaks (fuel spray and vapour), < 30 %: it catches fire and burns down until it explodes
--   * explosion: a bigger blast than a car's (players hurt and knocked back, kill credit to the last shooter), it hits
--     every car close by (VehicleDamage) and the other pumps, so a station goes up in a chain; the pump is charred and
--     out of use, and is put back after REPAIR_TIME
--   * a car blowing up next to a pump hurts it too (VehicleDamage.onBlast)
-- A pump is found by where the round lands (its box, a little padded), because MERIDIAN's dispensers are merged
-- Blender meshes and colliders that sit outside the Pumps models. Clients draw the effects (VehicleFxClient): pumps are
-- tagged RBXPump and carry Health / MaxHealth / Burning / Wrecked / FxPos; one-shots go over GameEvents.VehicleFx.
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local CS = game:GetService("CollectionService")
local RunService = game:GetService("RunService")
local GameEvents = RS:WaitForChild("GameEvents")
local VD = require(script.Parent:WaitForChild("VehicleDamage"))

local PD = {}
PD.MAX_HEALTH = 900   -- user 2026-10-21: takes many more shots to start leaking / burning
PD.LEAK_AT, PD.FIRE_AT = 0.6, 0.3
PD.BURN_RATE = 0.005           -- share of max health lost per second on fire (~60 s from fire to the blast; user 2026-10-20: was ~7 s)
PD.BLAST_RADIUS, PD.BLAST_DAMAGE = 30, 150
PD.CHAIN_DAMAGE = 420          -- what the blast does to another pump at point blank (falls off with distance)
PD.CAR_DAMAGE = 1100           -- ... and to a car at point blank
PD.REPAIR_TIME = 240
local Fx = GameEvents:WaitForChild("VehicleFx")

local pumps = {}               -- [pump model] = { pos, lo, hi }
local lastShooter = {}
local burning = {}

local function boxOf(pump)
	local cf, size = pump:GetBoundingBox()
	-- MERIDIAN's pump models are only logic parts (Body is invisible and small): grow the box to the dispenser around it
	local bottom = cf.Position.Y - size.Y / 2
	local h = math.max(size.Y, 8)
	cf = CFrame.new(cf.Position.X, bottom + h / 2, cf.Position.Z) * cf.Rotation
	size = Vector3.new(math.max(size.X, 3.4), h, math.max(size.Z, 2.6)) + Vector3.new(1.2, 1.0, 1.2)
	return { cf = cf, size = size, pos = cf.Position }
end

local function register(pump)
	if pumps[pump] or not pump:IsA("Model") then return end
	local b = boxOf(pump)
	pumps[pump] = b
	pump:SetAttribute("MaxHealth", PD.MAX_HEALTH)
	pump:SetAttribute("Health", PD.MAX_HEALTH)
	pump:SetAttribute("FxPos", b.pos)
	CS:AddTag(pump, "RBXPump")
end
local function hookFolder(pf)
	if not pf then return end
	for _, p in ipairs(pf:GetChildren()) do register(p) end
	pf.ChildAdded:Connect(register)
end
task.spawn(function()
	local world = workspace:WaitForChild("World")
	local old = world:WaitForChild("GasStation", 30)
	if old then hookFolder(old:WaitForChild("Pumps", 15)) end
end)
for _, st in ipairs(CS:GetTagged("FuelStation")) do task.spawn(function() hookFolder(st:WaitForChild("Pumps", 15)) end) end
CS:GetInstanceAddedSignal("FuelStation"):Connect(function(st) task.spawn(function() hookFolder(st:WaitForChild("Pumps", 15)) end) end)

-- the pump whose (padded) box holds this point
function PD.pumpAt(pos)
	for pump, b in pairs(pumps) do
		if pump.Parent then
			local rel = b.cf:PointToObjectSpace(pos)
			local h = b.size / 2
			if math.abs(rel.X) <= h.X and math.abs(rel.Y) <= h.Y and math.abs(rel.Z) <= h.Z then return pump end
		end
	end
	return nil
end

local function prompt(pump)
	local h = pump:FindFirstChild("Holster")
	return h and h:FindFirstChild("FuelPrompt")
end

local explode
local function damage(pump, amount, player)
	if pump:GetAttribute("Wrecked") then return end
	if player then lastShooter[pump] = player end
	local maxH = pump:GetAttribute("MaxHealth") or PD.MAX_HEALTH
	local h = math.max(0, (pump:GetAttribute("Health") or maxH) - amount)
	pump:SetAttribute("Health", h)
	if h <= 0 then explode(pump)
	elseif h <= maxH * PD.FIRE_AT and not burning[pump] then
		burning[pump] = true
		pump:SetAttribute("Burning", true)
	end
end
PD.damage = damage

local function hurtPlayers(pos, radius, maxDmg, killer)
	for _, pl in ipairs(Players:GetPlayers()) do
		local ch = pl.Character
		local hrp = ch and ch:FindFirstChild("HumanoidRootPart")
		local hum = ch and ch:FindFirstChildOfClass("Humanoid")
		if hrp and hum and hum.Health > 0 then
			local d = (hrp.Position - pos).Magnitude
			if d < radius then
				local params = RaycastParams.new(); params.FilterType = Enum.RaycastFilterType.Exclude; params.FilterDescendantsInstances = { ch }
				local block = workspace:Raycast(pos + Vector3.new(0, 3, 0), hrp.Position - pos - Vector3.new(0, 3, 0), params)
				local shielded = block and block.Instance and block.Instance.CanCollide and not PD.pumpAt(block.Position)
				local dmg = maxDmg * (1 - d / radius) ^ 1.2 * (shielded and 0.35 or 1)
				if killer and pl ~= killer then
					local tag = hum:FindFirstChild("creator") or Instance.new("ObjectValue"); tag.Name = "creator"; tag.Value = killer; tag.Parent = hum
				end
				local before = hum.Health
				hum:TakeDamage(dmg)
				if killer and VD.onKill and pl ~= killer and before > 0 and hum.Health <= 0 then VD.onKill(killer, ch) end
				local away = (hrp.Position - pos) * Vector3.new(1, 0, 1)
				if away.Magnitude < 0.1 then away = Vector3.new(1, 0, 0) end
				hrp.AssemblyLinearVelocity += away.Unit * (55 * (1 - d / radius)) + Vector3.new(0, 30 * (1 - d / radius), 0)
			end
		end
	end
end

-- a blast at pos reaches the pumps and cars around it (used for pump blasts and, through VD.onBlast, car blasts)
local function blastWorld(pos, radius, killer, from)
	for other, b in pairs(pumps) do
		if other ~= from and other.Parent and not other:GetAttribute("Wrecked") then
			local d = (b.pos - pos).Magnitude
			if d < radius then
				-- a moment later, so a row of pumps goes up one after another
				task.delay(0.25 + d / 60, function() damage(other, PD.CHAIN_DAMAGE * (1 - d / radius), killer) end)
			end
		end
	end
	for _, car in ipairs(CS:GetTagged("RBXCar")) do
		local root = car.PrimaryPart
		if root and car:IsDescendantOf(workspace) and not car:GetAttribute("Wrecked") then
			local d = (root.Position - pos).Magnitude
			if d < radius then
				VD.damage(car, PD.CAR_DAMAGE * (1 - d / radius), killer)
				if d < radius * 0.6 then VD.shatterGlass(car, root.Position, (root.Position - pos).Unit, true) end
			end
		end
	end
end

explode = function(pump)
	if pump:GetAttribute("Wrecked") then return end
	pump:SetAttribute("Wrecked", true); pump:SetAttribute("Health", 0)
	burning[pump] = nil
	local b = pumps[pump]
	local pos = b and b.pos or pump:GetPivot().Position
	local killer = lastShooter[pump]
	local p = prompt(pump); if p then p.Enabled = false end
	hurtPlayers(pos, PD.BLAST_RADIUS, PD.BLAST_DAMAGE, killer)
	Fx:FireAllClients("explode", pump, { pos = pos, big = true })
	blastWorld(pos, PD.BLAST_RADIUS, killer, pump)
	-- the period pump (old station) is real parts: char it; MERIDIAN's dispensers are merged meshes (fire and smoke only)
	local saved = {}
	local nz = pump:FindFirstChild("Nozzle")
	for _, d in ipairs(pump:GetDescendants()) do
		if d:IsA("BasePart") and d.Transparency < 1 and d.Name ~= "Holster" and not (nz and d:IsDescendantOf(nz)) then
			saved[d] = { d.Color, d.Material, d.Transparency }
			if d.Name:find("Globe") or d.Name:find("Dial") then d.Transparency = 1
			else d.Color = Color3.fromRGB(32, 29, 27); d.Material = Enum.Material.CorrodedMetal end
		end
	end
	task.delay(PD.REPAIR_TIME, function()
		if not pump.Parent then return end
		for d, v in pairs(saved) do if d.Parent then d.Color, d.Material, d.Transparency = v[1], v[2], v[3] end end
		pump:SetAttribute("Wrecked", nil); pump:SetAttribute("Burning", nil)
		pump:SetAttribute("Health", pump:GetAttribute("MaxHealth") or PD.MAX_HEALTH)
		local pr = prompt(pump); if pr then pr.Enabled = true end
		lastShooter[pump] = nil
	end)
end
PD.explode = explode

-- called by WeaponService for a round that hit something that is not a car or a person
function PD.hit(player, part, pos, normal, item)
	if part:FindFirstAncestorOfClass("Model") and part:FindFirstAncestorOfClass("Model"):FindFirstChildOfClass("Humanoid") then return nil end
	local pump = PD.pumpAt(pos)
	if not pump then return nil end
	damage(pump, item and item.damage or 25, player)
	Fx:FireAllClients("hit", pump, { pos = pos, normal = normal, kind = "metal" })
	return pump
end

VD.onBlast = function(pos, killer) blastWorld(pos, 24, killer, nil) end

RunService.Heartbeat:Connect(function(dt)
	for pump in pairs(burning) do
		if not pump.Parent then burning[pump] = nil
		else
			local maxH = pump:GetAttribute("MaxHealth") or PD.MAX_HEALTH
			local h = (pump:GetAttribute("Health") or maxH) - maxH * PD.BURN_RATE * dt
			if h <= 0 then explode(pump) else pump:SetAttribute("Health", h) end
		end
	end
	for pump in pairs(lastShooter) do if not pump.Parent then lastShooter[pump] = nil end end
end)

return PD
