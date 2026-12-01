-- WindowDamage (ServerScriptService, 2026-10-19): shooting the town's windows. Used by WeaponService for anything a round
-- hits that isn't a car (cars have VehicleDamage).
--   * single panes (B.window "WindowGlass", door / shop glazing, glass counters ...): the pane shatters: glass sound,
--     real shards falling out of it, the opening stays empty and the pane is put back after RESTORE seconds
--   * big merged glazing (one Blender mesh for a whole shopfront): a cracked bullet hole where it was hit, so a single
--     shot doesn't delete a building's windows
--   * lamps, screens and the like are left alone. The round always carries on through the glass (WeaponService re-casts).
local Debris = game:GetService("Debris")
local RS = game:GetService("ReplicatedStorage")
local SoundBank = require(RS:WaitForChild("SoundBank"))

local WD = {}
WD.RESTORE = 90          -- seconds before a shattered pane is glazed again
WD.MAX_CRACKS = 80
local CRACK = "rbxassetid://76245598628302"   -- textures/vfx.py glass crack (granted)
local SKIP = { "m4a1", "akm", "mp5", "glock", "m60", "chand", "scope", "sight", "bottle", "decanter", "goods", "tumbler", "vase", "lantern", "lamp", "sconce", "globe", "shade", "screen", "crystal", "slot", "led", "bulb", "fridge", "neon", "dial", "display", "lens", "mirror", "chandelier" }

local cracks = Instance.new("Folder"); cracks.Name = "GlassCracks"
local shardFolder = Instance.new("Folder"); shardFolder.Name = "GlassShards"

local function inWorld(part)
	local w = workspace:FindFirstChild("World")
	return w and part:IsDescendantOf(w)
end

WD.SHATTER_HITS = 2
function WD.isWindow(part)
	if not part or not part:IsA("BasePart") or not inWorld(part) then return false end
	if part:GetAttribute("Broken") then return false end
	if part:FindFirstAncestorWhichIsA("Tool") then return false end
	local m = part:FindFirstAncestorOfClass("Model")
	if m and m.Name:sub(1, 8) == "Display_" then return false end            -- guns / pieces on show in the shops
	local n = part.Name:lower()
	for _, s in ipairs(SKIP) do if n:find(s, 1, true) then return false end end
	-- by name only: glass, glazing, windows, skylights (wooden "...Panel" doors and lamp glass are not windows)
	local named = n:find("glass", 1, true) or n:find("glazing", 1, true) or n == "northlight" or n == "skylight"
		or (n:find("window", 1, true) and not n:find("light", 1, true) and not n:find("arch", 1, true))
	if not named then return false end
	if part.Transparency >= 0.97 then return false end
	if part:IsA("MeshPart") then return true end                              -- a building's merged glazing: cracks
	local sz = part.Size
	return math.min(sz.X, sz.Y, sz.Z) <= 0.8                                   -- a pane is thin
end

-- only merged Blender glazing cracks; every separate pane (Part) shatters, however big (the cafe's 20-stud shop window too)
local function isBig(part)
	local sz = part.Size
	return part:IsA("MeshPart") and math.max(sz.X, sz.Y, sz.Z) > 10
end

-- sounds come from where the glass was hit, on an attachment of their own (the pane goes invisible / is restored and a
-- merged mesh is huge), loud enough to carry down the street, and they live long enough for a client that has not
-- loaded the sheet yet to still hear them
local function glassSound(name, pos, volume)
	local a = Instance.new("Attachment")
	a.Name = "GlassSound"; a.WorldPosition = pos
	a.Parent = workspace.Terrain
	local s = SoundBank.make("glass", name, a, { Volume = volume })          -- sound/glass.py (2026-10-19)
	if s then
		s.RollOffMinDistance = 14; s.RollOffMaxDistance = 260
		s:Play()
	end
	Debris:AddItem(a, 5)
end

local paneCracks = {}             -- [pane] = { crack parts } (cleared when the pane shatters or comes back)
local function crack(part, pos, normal)
	if not cracks.Parent then cracks.Parent = workspace end
	local list = cracks:GetChildren()
	if #list >= WD.MAX_CRACKS then list[1]:Destroy() end
	local size = 1.4 + math.random() * 0.8
	local p = Instance.new("Part")
	p.Name = "Crack"; p.Size = Vector3.new(size, size, 0.04)
	p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.CastShadow = false; p.Transparency = 1
	p.CFrame = CFrame.lookAt(pos + normal * 0.03, pos + normal * 2) * CFrame.Angles(0, 0, math.random() * math.pi * 2)
	for _, face in ipairs({ Enum.NormalId.Front, Enum.NormalId.Back }) do   -- seen from inside and out
		local d = Instance.new("Decal"); d.Texture = CRACK; d.Face = face; d.Transparency = 0.1; d.Parent = p
	end
	p.Parent = cracks
	paneCracks[part] = paneCracks[part] or {}
	table.insert(paneCracks[part], p)
	Debris:AddItem(p, WD.RESTORE * 2)
end

local function shatter(part, pos, dir)
	if not shardFolder.Parent then shardFolder.Parent = workspace end
	local was = { Transparency = part.Transparency, CanCollide = part.CanCollide, CanQuery = part.CanQuery }
	part:SetAttribute("Broken", true)
	for _, c in ipairs(paneCracks[part] or {}) do if c.Parent then c:Destroy() end end
	paneCracks[part] = nil
	-- shards: thin wedges of the same glass, blown along the shot and falling
	local sz = part.Size
	local area = sz.X * sz.Y + sz.Y * sz.Z + sz.X * sz.Z
	local n = math.clamp(math.floor(area / 2), 6, 30)
	local cf = part.CFrame
	local half = sz / 2
	for i = 1, n do
		local s = Instance.new("WedgePart")
		s.Name = "Shard"; s.Material = Enum.Material.Glass; s.Color = part.Color
		s.Transparency = math.clamp(was.Transparency, 0.3, 0.75)
		s.Size = Vector3.new(0.05, 0.15 + math.random() * 0.45, 0.15 + math.random() * 0.45)
		s.CanCollide = true; s.CanQuery = false; s.CanTouch = false; s.Massless = false; s.CastShadow = false
		local local_ = Vector3.new((math.random() * 2 - 1) * half.X * 0.9, (math.random() * 2 - 1) * half.Y * 0.9, (math.random() * 2 - 1) * half.Z * 0.9)
		local at = cf:PointToWorldSpace(local_)
		at = at:Lerp(pos, 0.35)                 -- more of them near the hole
		s.CFrame = CFrame.new(at) * CFrame.Angles(math.random() * 6.28, math.random() * 6.28, math.random() * 6.28)
		s.Parent = shardFolder
		s.AssemblyLinearVelocity = dir.Unit * (6 + math.random() * 10) + Vector3.new((math.random() - 0.5) * 6, 2 + math.random() * 4, (math.random() - 0.5) * 6)
		s.AssemblyAngularVelocity = Vector3.new(math.random() * 10, math.random() * 10, math.random() * 10)
		Debris:AddItem(s, 6 + math.random() * 3)
	end
	part.Transparency = 1; part.CanCollide = false; part.CanQuery = false
	pcall(glassSound, math.max(sz.X, sz.Y, sz.Z) > 8 and "shatter_big" or "shatter_small", pos, 0.9)
	task.delay(WD.RESTORE, function()
		if not part.Parent then return end
		part.CanCollide = was.CanCollide; part.CanQuery = was.CanQuery
		part.Transparency = was.Transparency
		part:SetAttribute("Broken", nil)
		part:SetAttribute("Hits", nil)
	end)
end

-- Window panes inside invisible wall colliders (the cafe's shopfront collider wraps its glass): the collider took the
-- round before the glass could. behindCollider(result, dir) finds a breakable pane on the ray within a few studs of an
-- invisible collider hit and returns a hit on that pane instead (Collider = the wall to skip). A pane that is already
-- shattered is open air: WeaponService lets the round fly on through the hole.
local panes = {}
local function track(d) if d:IsA("BasePart") and d:GetAttribute("Breakable") then panes[d] = true end end
for _, d in ipairs(workspace:GetDescendants()) do track(d) end
workspace.DescendantAdded:Connect(track)
workspace.DescendantRemoving:Connect(function(d) panes[d] = nil end)

local function rayBox(part, o, d, maxT)   -- slab test in the pane's own frame; returns t, world normal
	local cf, h = part.CFrame, part.Size / 2
	local lo, ld = cf:PointToObjectSpace(o), cf:VectorToObjectSpace(d)
	local t0, t1, axis = -math.huge, math.huge, nil
	for _, k in ipairs({ "X", "Y", "Z" }) do
		local oo, dd, hh = lo[k], ld[k], h[k]
		if math.abs(dd) < 1e-9 then
			if oo < -hh or oo > hh then return nil end
		else
			local a, b = (-hh - oo) / dd, (hh - oo) / dd
			if a > b then a, b = b, a end
			if a > t0 then t0 = a; axis = k end
			if b < t1 then t1 = b end
			if t0 > t1 then return nil end
		end
	end
	if t1 < 0 or t0 > maxT then return nil end
	local n = Vector3.zero
	if axis then
		local v = Vector3.new(axis == "X" and 1 or 0, axis == "Y" and 1 or 0, axis == "Z" and 1 or 0)
		n = cf:VectorToWorldSpace(v)
		if n:Dot(d) > 0 then n = -n end
	end
	return math.max(t0, 0), n
end

function WD.behindCollider(r, dir)
	local inst = r and r.Instance
	if not inst or not inst:IsA("BasePart") or inst.Transparency < 0.97 or inst:GetAttribute("Breakable") then return nil end
	local d = dir.Unit
	local o = r.Position - d * 0.5
	local best, bt, bn
	for p in pairs(panes) do
		if p.Parent and (p.Position - r.Position).Magnitude < p.Size.Magnitude / 2 + 4 then
			local t, n = rayBox(p, o, d, 4.5)
			if t and (not bt or t < bt) then best, bt, bn = p, t, n end
		end
	end
	if not best then return nil end
	return { Instance = best, Position = o + d * bt, Normal = bn, Collider = inst, Open = best:GetAttribute("Broken") == true }
end

-- hit(player, part, pos, normal, dir) -> true when the part was glass (the caller lets the round carry on)
function WD.hit(player, part, pos, normal, dir)
	if not WD.isWindow(part) then return false end
	-- 2026-10-19 (user): one round doesn't take a window out. The first cracks it (a hole with a spider-web round it),
	-- the second shatters a pane; big merged glazing only ever cracks
	local hits = (part:GetAttribute("Hits") or 0) + 1
	part:SetAttribute("Hits", hits)
	if isBig(part) or hits < WD.SHATTER_HITS then
		crack(part, pos, normal)
		pcall(glassSound, "bullet_glass", pos, 0.8)
	else
		shatter(part, pos, dir)
	end
	return true
end

return WD
