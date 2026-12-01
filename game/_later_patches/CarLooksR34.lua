-- CarLooksR34: looks for the Kaze RS (kaze_rs slot; base mesh CC-BY "GTR-r34" by ARjun.JS, see rbxfun-assets/CREDITS.md).
-- Built by rbxfun-assets/blender/r34_conv.py. No baked maps: fragmented sources bake into noise, so every look is a flat
-- tint over the shared roughness/metal maps (the paint, rim and caliper tints come from the builder / catalog / garage).
-- Keys are look names; LookKey keeps "<set>/<look>" for reference.
local CMI = require(game.ServerStorage.CarMeshImport)
local M = {}
local T = CMI.T
local function rgb(r, g, b) return Color3.fromRGB(r, g, b) end

M.LOOKS = {
	Paint = { tint = rgb(90, 92, 96), rough = T.r6, metal = T.m25 },   -- no flake normal map: source UVs
	Carbon = { tint = rgb(30, 31, 33), rough = T.r12, metal = T.m0 },
	Black = { tint = rgb(18, 18, 19), rough = T.r30, metal = T.m0 },
	BlackTrim = { tint = rgb(14, 14, 15), rough = T.r45, metal = T.m0 },
	Grille = { tint = rgb(26, 26, 27), rough = T.r60, metal = T.m45 },
	Under = { tint = rgb(16, 16, 16), rough = T.r85, metal = T.m0 },
	Satin = { tint = rgb(150, 150, 152), rough = T.r45, metal = T.m45 },
	Exhaust = { tint = rgb(120, 116, 112), rough = T.r30, metal = T.m100 },
	Mirror = { tint = rgb(190, 196, 204), rough = T.r6, metal = T.m100 },
	LampChrome = { tint = rgb(170, 172, 176), rough = T.r12, metal = T.m100 },
	Rim = { tint = rgb(22, 22, 24), rough = T.r30, metal = T.m45 },
	Tire = { tint = rgb(24, 24, 25), rough = T.r85, metal = T.m0 },
	Disc = { tint = rgb(120, 118, 116), rough = T.r45, metal = T.m100 },
	Caliper = { tint = rgb(170, 20, 18), rough = T.r30, metal = T.m0 },
	-- the cabin: lifted so it reads in the gloom (a single 34/255 black made it a void), each surface its own finish
	CabinBlack = { tint = rgb(52, 52, 55), rough = T.r75, metal = T.m0 },
	CabinTrim = { tint = rgb(62, 62, 65), rough = T.r75, metal = T.m0 },
	Dash = { tint = rgb(62, 62, 65), rough = T.r75, metal = T.m0 },          -- grained charcoal plastic
	Seat = { tint = rgb(80, 80, 84), rough = T.r85, metal = T.m0 },          -- grey cloth buckets
	Carpet = { tint = rgb(42, 42, 44), rough = T.r85, metal = T.m0 },
	Headliner = { tint = rgb(132, 130, 126), rough = T.r85, metal = T.m0 },
	DoorCard = { tint = rgb(72, 72, 75), rough = T.r75, metal = T.m0 },
	GaugeFace = { tint = rgb(10, 10, 12), rough = T.r45, metal = T.m0 },
	Wheel = { tint = rgb(52, 52, 54), rough = T.r45, metal = T.m0 },        -- leather rim
}
M.PLAIN = {
	Glass = CMI.PLAIN.Glass, Plate = CMI.PLAIN.Plate, TailLens = CMI.PLAIN.TailLens,
	Lens = { Material = Enum.Material.SmoothPlastic, Color = rgb(205, 210, 216), Transparency = 0.86, Reflectance = 0.3 },
	Tail = { Material = Enum.Material.SmoothPlastic, Color = rgb(150, 20, 18) },        -- DriveClient lights it when braking
	Amber = { Material = Enum.Material.SmoothPlastic, Color = rgb(214, 96, 16), Reflectance = 0.15 },
}
M.CABIN_SETS = { Cabin = true, Steering = true }
M.PRECISE_HITS = { Paint = true, Glass = true, Tire = true, Carbon = true, Lens = true, Tail = true }

-- set: which export set the part came from (Body*, Cabin, Plate, WheelF ...)
function M.finishPart(p, set)
	local nm = p.Name:gsub("%.%d+$", "")
	local look = nm:gsub("%d+$", "")
	local key = (set:match("^Body") and "Body" or set == "Plate" and "Body" or set) .. "/" .. look
	p.Name = nm
	p:SetAttribute("Look", look)
	p:SetAttribute("LookKey", key)
	p.Anchored = true; p.CanCollide = false; p.CastShadow = true
	p.RenderFidelity = M.CABIN_SETS[set] and Enum.RenderFidelity.Automatic or Enum.RenderFidelity.Precise
	p.CollisionFidelity = M.PRECISE_HITS[look] and Enum.CollisionFidelity.PreciseConvexDecomposition or Enum.CollisionFidelity.Box
	M.apply(p)
end

function M.apply(p)
	local look = p:GetAttribute("Look")
	for _, c in p:GetChildren() do if c:IsA("SurfaceAppearance") then c:Destroy() end end
	local pl = M.PLAIN[look]
	if pl then for k, v in pairs(pl) do p[k] = v end return end
	local L = M.LOOKS[look]
	if not L then warn("CarLooksR34: no look for " .. tostring(look)) return end
	local sa = Instance.new("SurfaceAppearance")
	sa.ColorMap = T.white
	sa.Color = L.tint
	sa.RoughnessMap = L.rough; sa.MetalnessMap = L.metal
	if L.normal then sa.NormalMap = L.normal end
	sa.Parent = p
	p.Material = Enum.Material.SmoothPlastic; p.Color = Color3.new(1, 1, 1)
end

function M.relook(root)
	local n = 0
	for _, p in ipairs(root:GetDescendants()) do
		if p:IsA("MeshPart") and p:GetAttribute("LookKey") then M.apply(p); n += 1 end
	end
	return n
end

function M.place(m, expect, set)
	local link = m:FindFirstChildOfClass("PackageLink"); if link then link:Destroy() end
	local any
	for _, p in m:GetDescendants() do if p:IsA("BasePart") then any = p break end end
	local R = CFrame.Angles(0, math.pi, 0) * any.CFrame.Rotation:Inverse()
	for _, p in m:GetDescendants() do if p:IsA("BasePart") then p.CFrame = R * p.CFrame end end
	local c = CMI.aabb(m)
	for _, p in m:GetDescendants() do if p:IsA("BasePart") then
		p.CFrame = p.CFrame + (expect - c)
		M.finishPart(p, set)
	end end
	m.WorldPivot = CFrame.new()
	return m
end

return M
