-- CarMeshImport: turns an inserted FBX car model (MCP insert_asset) back into a template in model space and bakes the
-- PBR looks into its MeshParts (SurfaceAppearance maps can only be set in Edit / by plugins, never at runtime).
-- Inserts are re-centred and turned to face the camera, so: undo the turn (Roblox FBX parts carry a 180° yaw), then
-- move the box centre to where Blender says it is (`expect`, Roblox axes, studs).
local M = {}
local IMG = function(id) return "rbxassetid://" .. id end
M.T = {
	white = IMG(93926326014309), paintN = IMG(129228968681899), plasticN = IMG(138650818787069),
	tyreFN = IMG(95927650271266), tyreFC = IMG(111317726233354), tyreRN = IMG(139425889077704), tyreRC = IMG(132539113427960),
	disc = IMG(82413276162400), m0 = IMG(113482356070239), m25 = IMG(114867499552731), m45 = IMG(84080248545088), m100 = IMG(82081622901745),
	r6 = IMG(129633774599353), r12 = IMG(79851574306607), r30 = IMG(139799839395238), r45 = IMG(132266519635700),
	r60 = IMG(82809858834032), r75 = IMG(88443289634730), r85 = IMG(134278956306580),
}
local function rgb(r, g, b) return Color3.fromRGB(r, g, b) end
M.SA = {
	Paint = { rgb(150, 18, 16), "m25", "r6", "paintN" },
	Gloss = { rgb(8, 8, 9), "m0", "r6" },
	Trim = { rgb(18, 18, 19), "m0", "r75", "plasticN" },
	Under = { rgb(10, 10, 10), "m0", "r85", "plasticN" },
	Liner = { rgb(14, 14, 15), "m0", "r85", "plasticN" },
	Lining = { rgb(12, 12, 13), "m0", "r85", "plasticN" },
	Grille = { rgb(16, 16, 17), "m0", "r60", "plasticN" },
	Housing = { rgb(22, 22, 24), "m0", "r45", "plasticN" },
	Radiator = { rgb(32, 32, 34), "m45", "r60" },
	Chrome = { rgb(150, 150, 156), "m100", "r12" },
	LampChrome = { rgb(80, 82, 88), "m100", "r30" },
	Reflector = { rgb(120, 120, 126), "m100", "r30" },
	Mirror = { rgb(150, 155, 160), "m100", "r6" },
	Damper = { rgb(40, 40, 42), "m45", "r45" },
	Wiper = { rgb(14, 14, 15), "m0", "r60", "plasticN" },
	Rim = { rgb(140, 142, 146), "m100", "r30" },
	Lip = { rgb(165, 165, 170), "m100", "r12" },
	RimDark = { rgb(30, 30, 32), "m45", "r45" },
	Lug = { rgb(150, 150, 156), "m100", "r12" },
	Cap = { rgb(22, 22, 24), "m45", "r30" },
	DiscHat = { rgb(40, 40, 42), "m45", "r60" },
	Caliper = { rgb(170, 20, 18), "m0", "r30" },
	Spring = { rgb(30, 80, 170), "m25", "r30" },
	Rod = { rgb(150, 150, 156), "m100", "r12" },
	Arm = { rgb(25, 25, 27), "m45", "r60" },
}
M.PLAIN = {
	Glass = { Material = Enum.Material.SmoothPlastic, Color = rgb(20, 26, 32), Transparency = 0.42, Reflectance = 0.3 },   -- tinted, reflective; Roblox Glass hid the cabin and crack decals
	Lens = { Material = Enum.Material.Glass, Color = rgb(210, 214, 220), Transparency = 0.75 },
	Projector = { Material = Enum.Material.Glass, Color = rgb(24, 27, 31), Transparency = 0.25 },
	Amber = { Material = Enum.Material.SmoothPlastic, Color = rgb(210, 104, 18), Reflectance = 0.15 },
	DRL = { Material = Enum.Material.Neon, Color = rgb(255, 246, 232) },
	Tail = { Material = Enum.Material.SmoothPlastic, Color = rgb(150, 16, 14), Reflectance = 0.15 },
	-- Roblox Glass hides what is behind it: the smoked outer lens is a faint reflective film instead
	TailLens = { Material = Enum.Material.SmoothPlastic, Color = rgb(110, 14, 12), Transparency = 0.82, Reflectance = 0.35 },
	Reverse = { Material = Enum.Material.SmoothPlastic, Color = rgb(205, 208, 214), Reflectance = 0.2 },
	Plate = { Material = Enum.Material.SmoothPlastic, Color = rgb(226, 226, 220) },
}
M.RENAME = { TailRed = "Tail", TailClear = "Reverse" }   -- TailLens stays its own (smoked outer cover)

function M.finishPart(p, tag)
	local nm = p.Name:gsub("%.%d+$", "")
	local base = nm:gsub("%d+$", "")
	base = M.RENAME[base] or base
	nm = M.RENAME[nm] or nm
	p.Name = nm
	p:SetAttribute("Look", base)
	p.RenderFidelity = Enum.RenderFidelity.Precise
	p.CollisionFidelity = Enum.CollisionFidelity.Box
	p.Anchored = true; p.CanCollide = false; p.CastShadow = true
	for _, c in p:GetChildren() do if c:IsA("SurfaceAppearance") then c:Destroy() end end
	local T = M.T
	if base == "Tire" or base == "Disc" then
		local sa = Instance.new("SurfaceAppearance")
		if base == "Tire" then
			sa.ColorMap = tag == "R" and T.tyreRC or T.tyreFC; sa.NormalMap = tag == "R" and T.tyreRN or T.tyreFN
			sa.MetalnessMap = T.m0; sa.RoughnessMap = T.r85
		else
			sa.ColorMap = T.disc; sa.MetalnessMap = T.m100; sa.RoughnessMap = T.r45
		end
		sa.Parent = p; p.Material = Enum.Material.SmoothPlastic; p.Color = Color3.new(1, 1, 1)
		return
	end
	local s = M.SA[base]
	if s then
		local sa = Instance.new("SurfaceAppearance")
		sa.ColorMap = T.white; sa.Color = s[1]; sa.MetalnessMap = T[s[2]]; sa.RoughnessMap = T[s[3]]
		if s[4] then sa.NormalMap = T[s[4]] end
		sa.Parent = p; p.Material = Enum.Material.SmoothPlastic; p.Color = Color3.new(1, 1, 1)
		return
	end
	local pl = M.PLAIN[base]
	if pl then for k, v in pairs(pl) do p[k] = v end return end
	warn("CarMeshImport: no look for " .. p.Name)
end

local function aabb(m)
	local mn, mx = Vector3.new(1e9, 1e9, 1e9), Vector3.new(-1e9, -1e9, -1e9)
	for _, p in m:GetDescendants() do if p:IsA("BasePart") then
		local cf, h = p.CFrame, p.Size / 2
		for _, sx in {-1, 1} do for _, sy in {-1, 1} do for _, sz in {-1, 1} do
			local w = cf:PointToWorldSpace(Vector3.new(sx * h.X, sy * h.Y, sz * h.Z))
			mn = mn:Min(w); mx = mx:Max(w)
		end end end
	end end
	return (mn + mx) / 2, mx - mn
end
M.aabb = aabb

-- place an inserted model back in template space; tag = "F"/"R" for wheel/caliper sets (tyre maps), nil for bodies
function M.place(m, expect, tag)
	local link = m:FindFirstChildOfClass("PackageLink"); if link then link:Destroy() end
	local any
	for _, p in m:GetDescendants() do if p:IsA("BasePart") then any = p break end end
	local R = CFrame.Angles(0, math.pi, 0) * any.CFrame.Rotation:Inverse()
	for _, p in m:GetDescendants() do if p:IsA("BasePart") then p.CFrame = R * p.CFrame end end
	local c = aabb(m)
	for _, p in m:GetDescendants() do if p:IsA("BasePart") then
		p.CFrame = p.CFrame + (expect - c)
		M.finishPart(p, tag)
	end end
	m.WorldPivot = CFrame.new()
	return m
end

return M
