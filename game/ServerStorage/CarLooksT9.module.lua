-- CarLooksT9: looks for the Toro 9 (toro_v12 slot; base mesh CC-BY "Porsche 911 with interior" by n.brizitskaya, see
-- rbxfun-assets/CREDITS.md). Every look is one source material, baked in Blender (rbxfun-assets/blender/p911_conv.py,
-- out/t9maps): colour x AO, roughness, metalness, normal. Paint's colour map is AO only; the builder tints it per car.
local CMI = require(game.ServerStorage.CarMeshImport)
local M = {}
local T = CMI.T
local function img(id) return "rbxassetid://" .. id end
local function rgb(r, g, b) return Color3.fromRGB(r, g, b) end
M.LOOKS = {
	Gloss = { plain = rgb(11, 11, 11), rough = T.r12, metal = T.m0, alpha = 1 },
	Seal = { color = img(91099849979182), rough = img(99206490780164), metal = T.m0, normal = nil },
	TrimExt = { color = img(131382074126842), rough = img(122503385893901), metal = T.m0, normal = nil },
	Glass = { plain = rgb(4, 44, 35), rough = T.r12, metal = T.m0, alpha = 0.255 },
	GlassEdge = { plain = rgb(48, 48, 48), rough = T.r85, metal = T.m0, alpha = 1 },
	BlackMetal = { plain = rgb(36, 36, 36), rough = T.r45, metal = T.m100, alpha = 1 },
	Mirror = { plain = rgb(169, 169, 169), rough = T.r12, metal = T.m100, alpha = 1 },
	CarbonInt = { color = img(117068690896797), rough = img(80181676601411), metal = T.m0, normal = nil },
	Paint = { color = img(92933758589602), rough = img(85683546757679), metal = T.m0, normal = nil },
	LampPattern = { color = img(105388484151812), rough = img(73639826796314), metal = T.m0, normal = img(109115263183401) },
	Frit = { plain = rgb(231, 231, 231), rough = T.r85, metal = T.m0, alpha = 1 },
	Under = { color = img(140412911753753), rough = img(121494726016138), metal = T.m0, normal = nil },
	Plate = { plain = rgb(231, 231, 231), rough = T.r85, metal = T.m0, alpha = 1 },
	Screen = { plain = rgb(39, 39, 39), rough = T.r6, metal = T.m0, alpha = 0.212 },
	Reflector = { color = img(100635141914503), rough = T.r45, metal = T.m100, normal = img(131067178109654) },
	Tail = { color = img(78978134789195), rough = img(100060593178886), metal = T.m0, normal = nil },
	ChromeInt = { plain = rgb(139, 139, 139), rough = T.r30, metal = T.m100, alpha = 1 },
	Lens = { plain = rgb(50, 50, 50), rough = T.r30, metal = T.m0, alpha = 0.2 },
	Exhaust = { color = img(117306782036781), rough = img(102022645352084), metal = img(72696865184257), normal = nil },
	LeatherTrim = { color = img(84958528717020), rough = img(91614580124864), metal = T.m0, normal = img(118637756152202) },
	Speaker = { plain = rgb(26, 26, 28), rough = T.r45, metal = T.m0, alpha = 1 },
	Upholstery = { color = img(104083921397091), rough = img(129969968362755), metal = T.m0, normal = img(84712193597201) },
	Belts = { color = img(78854491148435), rough = img(95991092967881), metal = T.m0, normal = img(110636864739301) },
	LampGrid = { color = img(80304955760351), rough = img(128754472018067), metal = T.m0, normal = img(98378513172161) },
	LampRing = { color = img(81089480118110), rough = img(123411412882803), metal = T.m0, normal = img(104772760201250) },
	Carpet = { color = img(122717294727546), rough = img(78476407224304), metal = T.m0, normal = img(105469912362551) },
	Leather = { color = img(110370614796360), rough = img(119503175461161), metal = T.m0, normal = img(130207538779206) },
	Seam = { color = img(78458460998528), rough = img(129181424242608), metal = T.m0, normal = img(118667824093631) },
	LeatherPerf = { color = img(86931666178051), rough = img(134529077082135), metal = T.m0, normal = img(85255392904815) },
	TrimInt = { color = img(85375394730713), rough = img(100028816176179), metal = T.m0, normal = nil },
	Grid = { plain = rgb(26, 26, 28), rough = T.r12, metal = T.m0, alpha = 1 },
	Chrome = { color = img(94797300561066), rough = img(92473820298040), metal = img(113846727383458), normal = nil },
	RimBlack = { color = img(130638229196474), rough = img(123708043392663), metal = img(129841997088359), normal = nil },
	Tire = { color = img(133592907583056), rough = img(140668169776201), metal = T.m0, normal = img(121804025816638) },
	Disc = { color = img(93900345700566), rough = img(96969552542001), metal = img(76190926060266), normal = nil },
	Brakes = { color = img(117928430747460), rough = img(77786354196084), metal = img(105240415050256), normal = nil },
}
-- hand-tuned over the bake
M.LOOKS.Paint.rough = T.r6; M.LOOKS.Paint.normal = T.paintN                       -- clear coat over a fine flake
M.PLAIN = {
	Glass = CMI.PLAIN.Glass,
	Plate = CMI.PLAIN.Plate,   -- the builder prints the owner's name on it
	Lens = { Material = Enum.Material.SmoothPlastic, Color = rgb(205, 210, 216), Transparency = 0.86, Reflectance = 0.3 },
	Screen = { Material = Enum.Material.SmoothPlastic, Color = rgb(6, 7, 9), Reflectance = 0.12 },
	Frit = { Material = Enum.Material.SmoothPlastic, Color = rgb(10, 10, 11) },
	Tail = { Material = Enum.Material.SmoothPlastic, Color = rgb(150, 20, 18) },   -- DriveClient lights it (Neon + colour) when braking
}
M.CABIN = { Belts = true, BlackMetal = true, CarbonInt = true, Carpet = true, ChromeInt = true, Grid = true, Leather = true, LeatherPerf = true,
	LeatherTrim = true, Screen = true, Seam = true, Speaker = true, TrimInt = true, Upholstery = true }
M.PRECISE_HITS = { Paint = true, Glass = true, Tire = true, TrimExt = true, Lens = true, Tail = true }

function M.finishPart(p)
	local nm = p.Name:gsub("%.%d+$", "")
	local base = nm:gsub("%d+$", "")
	local look = base:gsub("^Steer", "")
	if base == "Steering" then look = "Leather" end
	p.Name = nm
	p:SetAttribute("Look", look)
	p.Anchored = true; p.CanCollide = false; p.CastShadow = true
	p.RenderFidelity = M.CABIN[look] and Enum.RenderFidelity.Automatic or Enum.RenderFidelity.Precise
	p.CollisionFidelity = M.PRECISE_HITS[look] and Enum.CollisionFidelity.PreciseConvexDecomposition or Enum.CollisionFidelity.Box
	for _, c in p:GetChildren() do if c:IsA("SurfaceAppearance") then c:Destroy() end end
	local pl = M.PLAIN[look]
	if pl then for k, v in pairs(pl) do p[k] = v end return end
	local L = M.LOOKS[look]
	if not L then warn("CarLooksT9: no look for " .. p.Name) return end
	local sa = Instance.new("SurfaceAppearance")
	if L.color then sa.ColorMap = L.color else sa.ColorMap = T.white; sa.Color = L.plain end
	sa.RoughnessMap = L.rough; sa.MetalnessMap = L.metal
	if L.normal then sa.NormalMap = L.normal end
	if L.alpha and L.alpha < 1 then p.Transparency = 1 - L.alpha end
	sa.Parent = p
	p.Material = Enum.Material.SmoothPlastic; p.Color = Color3.new(1, 1, 1)
end

-- inserted FBX model -> template space (same undo-the-insert-turn as CarMeshImport), then looks
function M.place(m, expect)
	local link = m:FindFirstChildOfClass("PackageLink"); if link then link:Destroy() end
	local any
	for _, p in m:GetDescendants() do if p:IsA("BasePart") then any = p break end end
	local R = CFrame.Angles(0, math.pi, 0) * any.CFrame.Rotation:Inverse()
	for _, p in m:GetDescendants() do if p:IsA("BasePart") then p.CFrame = R * p.CFrame end end
	local c = CMI.aabb(m)
	for _, p in m:GetDescendants() do if p:IsA("BasePart") then
		p.CFrame = p.CFrame + (expect - c)
		M.finishPart(p)
	end end
	m.WorldPivot = CFrame.new()
	return m
end

-- re-apply the looks to every MeshPart already carrying a Look attribute (after new bakes are uploaded)
function M.relook(root)
	local n = 0
	for _, p in ipairs(root:GetDescendants()) do
		if p:IsA("MeshPart") and p:GetAttribute("Look") then
			local look = p:GetAttribute("Look")
			for _, c in p:GetChildren() do if c:IsA("SurfaceAppearance") then c:Destroy() end end
			local pl = M.PLAIN[look]
			if pl then
				for k, v in pairs(pl) do p[k] = v end
			elseif M.LOOKS[look] then
				local L = M.LOOKS[look]
				local sa = Instance.new("SurfaceAppearance")
				if L.color then sa.ColorMap = L.color else sa.ColorMap = T.white; sa.Color = L.plain end
				sa.RoughnessMap = L.rough; sa.MetalnessMap = L.metal
				if L.normal then sa.NormalMap = L.normal end
				sa.Parent = p
				p.Material = Enum.Material.SmoothPlastic; p.Color = Color3.new(1, 1, 1)
			end
			n += 1
		end
	end
	return n
end

return M
