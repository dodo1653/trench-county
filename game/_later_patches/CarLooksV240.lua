-- CarLooksV240: looks for the Goteborg 240 GL / Turbo (bodies V240 / V240T; base mesh CC-BY "Volvo 240 styled sedan car
-- downloadable" by Libau Media / robinmikart, see rbxfun-assets/CREDITS.md). Built by rbxfun-assets/blender/v240_conv.py.
-- Flat looks like CarLooksR34; the cabin's Cabin* parts get the Strada S baked atlases from BuildScripts.Vehicles M.TEX.
local CMI = require(game.ServerStorage.CarMeshImport)
local M = {}
local T = CMI.T
local function rgb(r, g, b) return Color3.fromRGB(r, g, b) end
local LAMPS = "rbxassetid://96869224886784"

M.LOOKS = {
	Paint = { tint = rgb(120, 22, 20), rough = T.r6, metal = T.m25 },
	Black = { tint = rgb(20, 20, 21), rough = T.r45, metal = T.m0 },        -- bumpers, rubbers, grille slats
	Chrome = { tint = rgb(196, 198, 202), rough = T.r6, metal = T.m100 },
	Rim = { tint = rgb(150, 152, 156), rough = T.r30, metal = T.m100 },
	Cover = { tint = rgb(176, 178, 180), rough = T.r30, metal = T.m25 },    -- the GL's plastic wheel covers
	Tire = { tint = rgb(24, 24, 25), rough = T.r85, metal = T.m0 },
	Disc = { tint = rgb(96, 94, 92), rough = T.r45, metal = T.m100 },
	Caliper = { tint = rgb(40, 40, 42), rough = T.r45, metal = T.m25 },
	-- head and tail lamps carry the source's photo atlas (real lenses, no badges): a flat lens read as one black block
	Lens = { map = LAMPS, tint = rgb(255, 255, 255), rough = T.r6, metal = T.m0 },
	Tail = { map = LAMPS, tint = rgb(255, 255, 255), rough = T.r6, metal = T.m0 },
	-- the cabin (the Cabin* atlases come from the builder; these are the rest, lifted so they read in the gloom)
	CabTrim = { tint = rgb(58, 58, 61), rough = T.r75, metal = T.m0 },
	CabMetal = { tint = rgb(120, 120, 124), rough = T.r30, metal = T.m45 },
	Button = { tint = rgb(30, 30, 32), rough = T.r45, metal = T.m0 },
	Carpet = { tint = rgb(40, 40, 42), rough = T.r85, metal = T.m0 },
	Parcel = { tint = rgb(46, 46, 48), rough = T.r85, metal = T.m0 },
	SeatRear = { tint = rgb(62, 62, 66), rough = T.r85, metal = T.m0 },
	DoorCard = { tint = rgb(62, 62, 65), rough = T.r75, metal = T.m0 },
	Headliner = { tint = rgb(132, 130, 126), rough = T.r85, metal = T.m0 },
	CabinDash = { tint = rgb(56, 56, 58), rough = T.r75, metal = T.m0 },
	CabinDoorL = { tint = rgb(62, 62, 65), rough = T.r75, metal = T.m0 },
	CabinDoorR = { tint = rgb(62, 62, 65), rough = T.r75, metal = T.m0 },
	CabinRoof = { tint = rgb(132, 130, 126), rough = T.r85, metal = T.m0 },
	CabinSeatL = { tint = rgb(70, 70, 74), rough = T.r85, metal = T.m0 },
	CabinSeatR = { tint = rgb(70, 70, 74), rough = T.r85, metal = T.m0 },
}
M.PLAIN = {
	Glass = CMI.PLAIN.Glass, Plate = CMI.PLAIN.Plate, PlateF = CMI.PLAIN.Plate,
	Screen = { Material = Enum.Material.SmoothPlastic, Color = rgb(8, 9, 10) },
}
M.CABIN_SETS = { Cabin = true, Steering = true }
M.PRECISE_HITS = { Paint = true, Glass = true, Tire = true, Lens = true, Tail = true }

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
	if not L then warn("CarLooksV240: no look for " .. tostring(look)) return end
	local sa = Instance.new("SurfaceAppearance")
	sa.ColorMap = L.map or T.white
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
