-- NozzleKit (ServerStorage, 2026-10-19): the Blender fuel nozzle and the open fuel flap (blender/nozzle.py ->
-- out/Nozzle.fbx). The meshes are this module's children; each carries its offset in its own frame as the "Local"
-- attribute (Ref-relative from the import). FuelService uses:
--   K.dressPump(pump)     swap the pump's primitive nozzle for the mesh one (keeps the Grip / Tip / HoseEnd contract),
--                         mount the boot by the holster, retire the static hose loops (the hose is always a Beam now)
--   K.holsterCF(pump)     where the Grip goes when the nozzle hangs in its boot
--   K.neckC0(cap)         CapWeld.C0: the filler neck on a car's FuelCap (the spout goes 6.5 cm down it)
--   K.openFlap(cap)       open fuel door + pocket + filler neck on the car's real flap (FuelCap attribute FlapBody,
--   K.closeFlap(cap)      set by BuildScripts.Vehicles from its FLAPS table)
local K = {}

-- nozzle frame (= the Grip part): origin in the handle, -Z towards the spout (out/Nozzle.json "frames")
K.TIP = CFrame.lookAt(Vector3.new(0, -0.09571, -1.13120), Vector3.new(0, -0.09571, -1.13120) + Vector3.new(0, -0.34202, -0.93969), Vector3.new(0, 0.93969, -0.34202))
K.HOSE_POS = Vector3.new(0, -0.25858, 0.64336)
K.HOSE_AXIS = Vector3.new(0, -0.66913, 0.74314)
-- in the hand: the arm points 20 degrees down; tilt the nozzle up a little so the spout reads level
K.HAND_C0 = CFrame.new(0, -1.05, -0.25) * CFrame.Angles(math.rad(-90), 0, 0) * CFrame.Angles(math.rad(14), 0, 0)
-- per-car flap pieces: size (studs), skin height at the neck and at each hinge edge (flap frame Z)
K.FLAPS = {
	M4 = { w = 1.08, h = 0.82, neckZ = 0.00005, hp = -0.0061, hn = -0.0063 },
	GT = { w = 0.59, h = 0.59, neckZ = 0.0, hp = -0.00039, hn = -0.00051 },
	Toro9 = { w = 0.98, h = 0.66, neckZ = -0.00082, hp = 0.0153, hn = 0.01378 },
	R34 = { w = 0.90, h = 0.98, neckZ = 0.00042, hp = 0.00358, hn = 0.00121 },
}
local NECK_TILT = math.rad(25)   -- filler necks run inward and down to the tank
local DOOR_OPEN = math.rad(82)

local function piece(name, cf, parent, weldTo)
	local t = script:FindFirstChild(name)
	if not t then return nil end
	local p = t:Clone()
	p.CFrame = cf * p:GetAttribute("Local")
	p.Anchored = false; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.Massless = true; p.CastShadow = true
	p.Parent = parent
	if weldTo then
		local w = Instance.new("WeldConstraint"); w.Part0 = weldTo; w.Part1 = p; w.Parent = p
	end
	return p
end

function K.dress(nz)
	if not nz or nz:GetAttribute("Dressed") then return end
	local g = nz.PrimaryPart or nz:FindFirstChild("Grip")
	if not g then return end
	for _, c in ipairs(nz:GetChildren()) do
		if c:IsA("BasePart") and c ~= g then c:Destroy() end
	end
	g.Transparency = 1; g.CanCollide = false; g.CanQuery = false; g.CanTouch = false
	for _, n in ipairs({ "NzBody", "NzGrip", "NzSteel", "NzRubber" }) do piece(n, g.CFrame, nz, g) end
	local tip = g:FindFirstChild("Tip"); if tip then tip.CFrame = K.TIP end
	local he = g:FindFirstChild("HoseEnd")
	if he then he.Position = K.HOSE_POS; he.Axis = K.HOSE_AXIS end
	nz:SetAttribute("Dressed", true)
end

-- the boot by the holster: the modern dispensers take the nozzle on their face, the period pumps on their side
local function bootCF(pump)
	if pump:FindFirstAncestor("NewTownStation") then
		return CFrame.new(0, 0.0, -0.2) * CFrame.Angles(math.rad(-35), 0, 0)
	end
	return CFrame.new(0.12, 0.0, 0) * CFrame.Angles(0, math.rad(90), 0) * CFrame.Angles(math.rad(-35), 0, 0)
end
function K.holsterCF(pump)
	local h = pump:FindFirstChild("Holster")
	return h.CFrame * bootCF(pump) * K.TIP:Inverse()
end

function K.dressPump(pump)
	local nz, h = pump:FindFirstChild("Nozzle"), pump:FindFirstChild("Holster")
	if not (nz and h) then return end
	K.dress(nz)
	if not pump:FindFirstChild("NozzleBoot") then
		local b = piece("Boot", h.CFrame * bootCF(pump), pump, nil)
		if b then b.Name = "NozzleBoot"; b.Anchored = true end
	end
	h.Transparency = 1
	for _, c in ipairs(pump:GetChildren()) do
		if c.Name == "HoseLoop" and c:IsA("BasePart") then c.Transparency = 1; c:SetAttribute("Retired", true) end
	end
	local g = nz.PrimaryPart
	local hw = g and g:FindFirstChild("HolsterWeld")
	if g then
		if hw then hw.Enabled = false end
		g.CFrame = K.holsterCF(pump)
		if hw then hw.Enabled = true end
	end
end

function K.neckC0(cap)
	local F = K.FLAPS[cap:GetAttribute("FlapBody") or ""]
	if not F then return CFrame.new() end
	local p = cap.CFrame:PointToWorldSpace(Vector3.new(0, 0, F.neckZ + 0.012))
	local n = cap.CFrame.LookVector                                   -- into the body
	local flat = Vector3.new(n.X, 0, n.Z)
	flat = flat.Magnitude > 1e-3 and flat.Unit or n
	local d = (flat * math.cos(NECK_TILT) - Vector3.yAxis * math.sin(NECK_TILT)).Unit
	return cap.CFrame:ToObjectSpace(CFrame.lookAt(p, p + d, Vector3.yAxis))
end

local function paintOf(car)
	for _, p in ipairs(car:GetDescendants()) do
		if p:IsA("BasePart") and p:GetAttribute("Look") == "Paint" then
			local sa = p:FindFirstChildOfClass("SurfaceAppearance")
			return sa and sa.Color or p.Color
		end
	end
	return Color3.fromRGB(120, 120, 124)
end

function K.openFlap(cap)
	local body = cap:GetAttribute("FlapBody")
	local F = K.FLAPS[body or ""]
	if not F or cap:FindFirstChild("OpenFlap") then return end
	local car = cap:FindFirstAncestorOfClass("Model")
	local m = Instance.new("Model"); m.Name = "OpenFlap"
	local cf = cap.CFrame
	piece("Floor" .. body, cf, m, cap)
	piece("Rim" .. body, cf, m, cap)
	local neck = cf * CFrame.new(0, 0, F.neckZ + 0.010)
	for _, n in ipairs({ "NeckCollar", "NeckRing", "NeckHole" }) do piece(n, neck, m, cap) end
	-- the door swings open on its forward edge
	local root = car and car.PrimaryPart
	local fwd = root and root.CFrame.LookVector or cf.RightVector
	local fs = cf.RightVector:Dot(fwd) >= 0 and 1 or -1
	local hx, hz = fs * F.w / 2, fs > 0 and F.hp or F.hn
	local swing = cf * CFrame.new(hx, 0, hz) * CFrame.Angles(0, fs * DOOR_OPEN, 0) * CFrame.new(-hx, 0, -hz)
	local door = piece("Door" .. body, swing, m, cap)
	if door then
		door.Color = paintOf(car); door.Material = Enum.Material.SmoothPlastic; door.Reflectance = 0.06
	end
	piece("FlapCap", swing * CFrame.new(0, 0, F.neckZ - 0.03) * CFrame.Angles(math.pi, 0, 0), m, cap)
	m.Parent = cap
end

function K.closeFlap(cap)
	local m = cap and cap:FindFirstChild("OpenFlap")
	if m then m:Destroy() end
end

return K
