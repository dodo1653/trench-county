-- Town Green: the small park south of Main Street (spawn point). Natural, not a plaza.
-- Rebuild: require(game.ServerStorage.BuildScripts.TownGreen:Clone())()
return function()
	local SS = game:GetService("ServerStorage")
	local B = require(SS.RBXBuilder:Clone())
	local TT = require(SS.BuildScripts.TownTerrain:Clone())
	local M, C = B.M, B.C
	local world = workspace.World
	local old = world:FindFirstChild("TownGreen"); if old then old:Destroy() end
	local g = B.model(world, "TownGreen")
	local T = workspace.Terrain
	local D_ = B.DETAIL
	local rng = Random.new(808)

	local rp = RaycastParams.new()
	rp.FilterType = Enum.RaycastFilterType.Include
	rp.FilterDescendantsInstances = { T }
	local function groundY(x, z)
		local r = workspace:Raycast(Vector3.new(x, 40, z), Vector3.new(0, -80, 0), rp)
		return r and r.Position.Y or 0
	end

	-- gravel footpath (terrain painted to Ground underneath so grass doesn't poke through)
	local path = TT.sampleSpline({ { -44, 21 }, { -36, 34 }, { -38, 48 }, { -30, 72 }, { -8, 78 }, { 8, 64 }, { 2, 44 }, { 14, 30 }, { 26, 21 } }, 2.5)
	local pathFolder = B.folder(g, "Path")
	for i = 1, #path - 1 do
		local a, b = path[i], path[i + 1]
		local ya, yb = groundY(a.X, a.Y), groundY(b.X, b.Y)
		local zf = (i % 4) * 0.04 -- stagger overlapping path pieces (no z-fighting)
		local pa, pb = Vector3.new(a.X, ya + 0.08 + zf, a.Y), Vector3.new(b.X, yb + 0.08 + zf, b.Y)
		local len = (pb - pa).Magnitude + 1.2
		B.part(pathFolder, "Gravel", Vector3.new(5, 0.2, len), CFrame.lookAt((pa + pb) / 2, pb), Color3.fromRGB(122, 116, 106), M.Pebble, { CastShadow = false })
		local mn = Vector3.new(math.min(a.X, b.X) - 4, -4, math.min(a.Y, b.Y) - 4)
		local mx = Vector3.new(math.max(a.X, b.X) + 4, 4, math.max(a.Y, b.Y) + 4)
		T:ReplaceMaterial(Region3.new(mn, mx):ExpandToGrid(4), 4, Enum.Material.Grass, Enum.Material.Ground)
		T:ReplaceMaterial(Region3.new(mn, mx):ExpandToGrid(4), 4, Enum.Material.LeafyGrass, Enum.Material.Ground)
	end

	-- cast-iron park benches facing the pond / path
	local IRON = Color3.fromRGB(28, 30, 30)
	local SLAT = Color3.fromRGB(86, 62, 44)
	local function bench(x, z, faceX, faceZ)
		local y = groundY(x, z)
		local o = CFrame.lookAt(Vector3.new(x, y, z), Vector3.new(faceX, y, faceZ))
		local m = B.model(g, "Bench")
		for _, sx in ipairs({ -2.6, 2.6 }) do
			B.part(m, "Frame", Vector3.new(0.3, 1.8, 2.0), o * CFrame.new(sx, 0.9, 0), IRON, M.Metal)
			B.part(m, "BackFrame", Vector3.new(0.3, 2.0, 0.3), o * CFrame.new(sx, 2.6, 0.9) * CFrame.Angles(math.rad(12), 0, 0), IRON, M.Metal, D_)
			B.part(m, "Arm", Vector3.new(0.3, 0.25, 1.9), o * CFrame.new(sx, 2.6, -0.05), IRON, M.Metal, D_)
		end
		for k = 0, 3 do
			B.part(m, "Seat", Vector3.new(5.6, 0.18, 0.42), o * CFrame.new(0, 1.85, -0.75 + k * 0.5), SLAT, M.Wood, k == 0 and nil or D_)
		end
		for k = 0, 2 do
			B.part(m, "Back", Vector3.new(5.6, 0.36, 0.14), o * CFrame.new(0, 2.4 + k * 0.5, 0.95 + k * 0.1) * CFrame.Angles(math.rad(12), 0, 0), SLAT, M.Wood, D_)
		end
		local seat = Instance.new("Seat")
		seat.Name = "BenchSeat"; seat.Anchored = true; seat.Transparency = 1; seat.CanCollide = false
		seat.Size = Vector3.new(4.5, 0.3, 1.6)
		seat.CFrame = o * CFrame.new(0, 1.95, -0.2)
		seat.Parent = m
	end
	bench(-35, 52, -22, 60)
	bench(-22, 75, -22, 60)
	bench(2, 60, -22, 60)
	bench(18, 30, 18, 0)

	-- lantern posts along the path
	local function lantern(x, z)
		local y = groundY(x, z)
		local m = B.model(g, "Lantern")
		B.cyl(m, "Base", 1.1, 1.0, CFrame.new(x, y + 0.5, z), IRON, M.Metal)
		B.cyl(m, "Post", 0.4, 9, CFrame.new(x, y + 5, z), IRON, M.Metal)
		B.part(m, "Cap", Vector3.new(1.6, 0.4, 1.6), CFrame.new(x, y + 11.3, z), IRON, M.Metal, D_)
		local glass = B.part(m, "LanternGlass", Vector3.new(1.1, 1.5, 1.1), CFrame.new(x, y + 10.3, z), Color3.fromRGB(255, 214, 160), M.Glass, B.merge(D_, { Transparency = 0.25 }))
		B.part(m, "LanternBase", Vector3.new(1.3, 0.3, 1.3), CFrame.new(x, y + 9.45, z), IRON, M.Metal, D_)
		local l = B.pointLight(glass, Color3.fromRGB(255, 200, 140), 0.9, 18)
		B.tag(glass, "NightLight")
	end
	lantern(-37, 40); lantern(-32, 70); lantern(5, 70); lantern(8, 38)

	-- memorial stone
	local my = groundY(-14, 36)
	B.part(g, "MemorialBase", Vector3.new(6, 1.2, 4), CFrame.new(-14, my + 0.6, 36), Color3.fromRGB(96, 94, 90), M.Granite)
	local stone = B.part(g, "MemorialStone", Vector3.new(4.4, 5, 1.6), CFrame.new(-14, my + 3.7, 36) * CFrame.Angles(0, math.rad(8), 0), Color3.fromRGB(110, 108, 104), M.Granite)
	B.text(stone, Enum.NormalId.Back, "IN MEMORY OF THOSE\nWHO HELD\n—\nEST. 2026", { font = Enum.Font.Bodoni, color = Color3.fromRGB(58, 56, 52), pps = 40, wrap = true, padding = 0.1 })

	-- (players spawn inside Trench Cafe now)
	-- the green is a safe zone
	local safe = B.part(g, "SafeZone", Vector3.new(84, 30, 60), CFrame.new(-8, 12, 54), Color3.new(), M.SmoothPlastic, { Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false })
	B.tag(safe, "SafeZone")
	return g
end
