-- NewTownStation (2026-10-17): the modern MERIDIAN on the corner of Main Street's east end, in the new town.
-- Static meshes from rbxfun-assets/blender/gas.py live in ServerStorage.StationAssets (each MeshPart has a "Local"
-- CFrame: X = -blender x, Y = blender z, Z = blender y). The working pumps follow the same contract as the old
-- station (Pumps/Pump_N { Body + HoseAnchor, Holster(PumpId, FuelPrompt), Dial/DialGui {Sale, Gallons}, Nozzle, HoseLoop }),
-- and the model is tagged "FuelStation" so FuelService hooks it.
-- Rebuild: require(game.ServerStorage.BuildScripts.NewTownStation:Clone())()
-- 2026-10-19: resized for our 1.65x cars (gas.py header): every position (colliders, pumps, lights, seats, sign, volumes)
-- now comes from the export's markers (out/Gas.json, embedded below by roblox/NewTownStation.template.lua).
local MARKERS = game:GetService("HttpService"):JSONDecode([=[{"colliders":[{"name":"wheelStop","min":[89.0,9.8,0],"max":[90.4,16.2,0.55]},{"name":"wheelStop","min":[89.0,23.8,0],"max":[90.4,30.2,0.55]},{"name":"wheelStop","min":[89.0,37.8,0],"max":[90.4,44.2,0.55]},{"name":"wheelStop","min":[89.0,51.8,0],"max":[90.4,58.2,0.55]},{"name":"wheelStop","min":[89.0,65.8,0],"max":[90.4,72.2,0.55]},{"name":"wheelStop","min":[89.0,79.8,0],"max":[90.4,86.2,0.55]},{"name":"wheelStop","min":[89.0,93.8,0],"max":[90.4,100.2,0.55]},{"name":"wheelStop","min":[89.0,107.8,0],"max":[90.4,114.2,0.55]},{"name":"column","min":[-2.85,12.75,0],"max":[-1.15,14.45,18.0]},{"name":"column","min":[-2.85,33.15,0],"max":[-1.15,34.85,18.0]},{"name":"column","min":[-2.85,53.55,0],"max":[-1.15,55.25,18.0]},{"name":"bollard","min":[-2.35,10.450000000000001,0],"max":[-1.65,11.15,3.3]},{"name":"bollard","min":[-2.35,56.85,0],"max":[-1.65,57.550000000000004,3.3]},{"name":"island","min":[-4.0,12.0,0],"max":[-0.0,56.0,0.55]},{"name":"column","min":[25.15,12.75,0],"max":[26.85,14.45,18.0]},{"name":"column","min":[25.15,33.15,0],"max":[26.85,34.85,18.0]},{"name":"column","min":[25.15,53.55,0],"max":[26.85,55.25,18.0]},{"name":"bollard","min":[25.65,10.450000000000001,0],"max":[26.35,11.15,3.3]},{"name":"bollard","min":[25.65,56.85,0],"max":[26.35,57.550000000000004,3.3]},{"name":"island","min":[24.0,12.0,0],"max":[28.0,56.0,0.55]},{"name":"dispenser","min":[-2.85,20.25,0],"max":[-1.15,23.75,7.3]},{"name":"dispenser","min":[-2.85,44.25,0],"max":[-1.15,47.75,7.3]},{"name":"dispenser","min":[25.15,20.25,0],"max":[26.85,23.75,7.3]},{"name":"dispenser","min":[25.15,44.25,0],"max":[26.85,47.75,7.3]},{"name":"fridges","min":[-12.399999999999999,114.5,0],"max":[9.0,117.0,8.85]},{"name":"gondola","min":[2.6,104.5,0],"max":[4.4,112.5,5.65]},{"name":"gondola","min":[-4.4,104.5,0],"max":[-2.6,112.5,5.65]},{"name":"counter","min":[-27.7,105.3,0],"max":[-16.8,107.7,4.1]},{"name":"wallW","min":[9.0,101.0,0],"max":[10.0,118.0,15.0]},{"name":"wallE","min":[-30.0,101.0,0],"max":[-29.0,118.0,15.0]},{"name":"wallB1","min":[-22.0,117.0,0],"max":[10.0,118.0,15.0]},{"name":"wallB2","min":[-30.0,117.0,0],"max":[-26.0,118.0,15.0]},{"name":"wallB3","min":[-26.0,117.0,8.95],"max":[-22.0,118.0,15.0]},{"name":"staffDoor","min":[-26.0,117.0,0],"max":[-22.0,118.0,8.95]},{"name":"frontW","min":[-8.0,101.0,0],"max":[10.0,102.0,15.0]},{"name":"frontE","min":[-30.0,101.0,0],"max":[-14.0,102.0,15.0]},{"name":"frontDoorHead","min":[-14.0,101.0,9.049999999999999],"max":[-8.0,102.0,15.0]},{"name":"roof","min":[-30.0,101.0,13.0],"max":[10.0,118.0,13.6]},{"name":"shopFloor","min":[-30.0,101.0,-0.5],"max":[10.0,118.0,0.5]},{"name":"deck","min":[36.0,98.0,-0.5],"max":[58.0,118.0,0.6]},{"name":"post","min":[57.1,98.30000000000001,0],"max":[57.699999999999996,98.9,10.6]},{"name":"post","min":[57.1,117.1,0],"max":[57.699999999999996,117.69999999999999,10.6]},{"name":"post","min":[36.3,98.30000000000001,0],"max":[36.9,98.9,10.6]},{"name":"post","min":[36.3,117.1,0],"max":[36.9,117.69999999999999,10.6]},{"name":"fireTable","min":[44.8,106.7,0],"max":[49.2,109.3,2.4]},{"name":"sofa","min":[43.0,101.5,0],"max":[51.0,104.5,1.6]},{"name":"sofa","min":[43.0,111.5,0],"max":[51.0,114.5,1.6]},{"name":"bench","min":[50.6,95.5,0],"max":[57.4,97.3,2.05]},{"name":"bench","min":[36.6,95.5,0],"max":[43.4,97.3,2.05]},{"name":"pole","min":[-35.7,2.3,0],"max":[-34.3,3.7,26.0]},{"name":"pole","min":[-35.7,85.3,0],"max":[-34.3,86.7,26.0]},{"name":"pole","min":[61.3,2.3,0],"max":[62.7,3.7,26.0]},{"name":"pole","min":[61.3,65.3,0],"max":[62.7,66.7,26.0]},{"name":"pole","min":[90.3,117.3,0],"max":[91.7,118.7,26.0]},{"name":"canopyRoof","min":[-30.0,6.0,18.0],"max":[54.0,62.0,20.8]}],"points":{"fasciaSign":{"pos":[12.0,5.95,19.0],"w":26.0,"h":1.6},"shopSign":{"pos":[-10.0,95.95,11.9],"w":12.0,"h":1.0},"shopInterior":{"pos":[-10.0,109.5,6.725],"w":38.0,"d":15.0,"h":12.55},"fire":{"pos":[47.0,108.0,2.5]},"lot":{"pos":[-0.0,0.0,0.0],"w":128.0,"d":120.0,"x0":-36.0,"x1":92.0}},"lists":{"canopyLights":[{"pos":[46.0,14.0,18.04]},{"pos":[46.0,26.0,18.04]},{"pos":[46.0,38.0,18.04]},{"pos":[46.0,50.0,18.04]},{"pos":[36.0,14.0,18.04]},{"pos":[36.0,26.0,18.04]},{"pos":[36.0,38.0,18.04]},{"pos":[36.0,50.0,18.04]},{"pos":[26.0,14.0,18.04]},{"pos":[26.0,26.0,18.04]},{"pos":[26.0,38.0,18.04]},{"pos":[26.0,50.0,18.04]},{"pos":[14.0,14.0,18.04]},{"pos":[14.0,26.0,18.04]},{"pos":[14.0,38.0,18.04]},{"pos":[14.0,50.0,18.04]},{"pos":[2.0,14.0,18.04]},{"pos":[2.0,26.0,18.04]},{"pos":[2.0,38.0,18.04]},{"pos":[2.0,50.0,18.04]},{"pos":[-10.0,14.0,18.04]},{"pos":[-10.0,26.0,18.04]},{"pos":[-10.0,38.0,18.04]},{"pos":[-10.0,50.0,18.04]},{"pos":[-22.0,14.0,18.04]},{"pos":[-22.0,26.0,18.04]},{"pos":[-22.0,38.0,18.04]},{"pos":[-22.0,50.0,18.04]}],"pumps":[{"pos":[-2.0,22.0,0.55],"side":1,"id":1},{"pos":[-2.0,22.0,0.55],"side":-1,"id":2},{"pos":[-2.0,46.0,0.55],"side":1,"id":3},{"pos":[-2.0,46.0,0.55],"side":-1,"id":4},{"pos":[26.0,22.0,0.55],"side":1,"id":5},{"pos":[26.0,22.0,0.55],"side":-1,"id":6},{"pos":[26.0,46.0,0.55],"side":1,"id":7},{"pos":[26.0,46.0,0.55],"side":-1,"id":8}],"overhangLights":[{"pos":[6.0,98.6,11.05]},{"pos":[-1.0,98.6,11.05]},{"pos":[-11.0,98.6,11.05]},{"pos":[-19.0,98.6,11.05]},{"pos":[-26.0,98.6,11.05]}],"shopLights":[{"pos":[4.0,109.3,12.7]},{"pos":[-5.0,109.3,12.7]},{"pos":[-14.0,109.3,12.7]},{"pos":[-23.0,109.3,12.7]}],"stools":[{"pos":[6.0,104.6,0.45]},{"pos":[2.6,104.6,0.45]},{"pos":[-0.8,104.6,0.45]},{"pos":[-4.2,104.6,0.45]}],"deckLights":[{"pos":[47.0,108.0,9.9]}],"sofaSeats":[{"pos":[49.5,103.15,2.3],"facing":1},{"pos":[47.0,103.15,2.3],"facing":1},{"pos":[44.5,103.15,2.3],"facing":1},{"pos":[49.5,112.85,2.3],"facing":-1},{"pos":[47.0,112.85,2.3],"facing":-1},{"pos":[44.5,112.85,2.3],"facing":-1}],"benchSeats":[{"pos":[55.7,96.4,2.05],"facing":-1},{"pos":[52.3,96.4,2.05],"facing":-1},{"pos":[41.7,96.4,2.05],"facing":-1},{"pos":[38.3,96.4,2.05],"facing":-1}],"poleLights":[{"pos":[-35.0,2.1,25.5]},{"pos":[-35.0,85.1,25.5]},{"pos":[62.0,2.1,25.5]},{"pos":[62.0,65.1,25.5]},{"pos":[91.0,117.1,25.5]}]}}]=])
return function()
	local SS = game:GetService("ServerStorage")
	local B = require(SS.RBXBuilder:Clone())
	local TL = require(SS.BuildScripts.TownLayout:Clone())
	local lib = SS.StationAssets
	local props = SS.CafeAssets.Props
	local world = workspace.World
	local MAT = Enum.Material
	local D_ = B.DETAIL
	local LOT_S, LOT_OFFSET = 898, 27

	local TEX = {
		brick = { c = 138538062675166, n = 97160404089601, r = 89918654288469 },
		brushed = { c = 129071540015215, n = 78829155882455, r = 94017449987286 },
		canvas = { c = 89961284995086, n = 77916950073610, r = 135094181821786 },
		concrete = { c = 102809169466927, n = 110316330643398, r = 132037267421319 },
		felt = { c = 126688463502783, n = 74445618309389, r = 113935763841379 },
		marble = { c = 102492744464400, n = 126768612893295, r = 128115524519328 },
		oak = { c = 117778179681052, n = 138945372119716, r = 104482934023334 },
		paint = { c = 79810921315902, n = 72738841850652, r = 72214709716618 },
		stone = { c = 126633859509667, n = 115366578033229, r = 124357251916875 },
		walnut = { c = 122709914593976, n = 129394055644136, r = 125186477398631 },
	}
	local METAL = { [1] = "rbxassetid://118176345028215", [0.6] = "rbxassetid://98164137543916" }
	local LOOK = {
		Concrete = { "concrete", { 0.92, 0.92, 0.9 }, 0, MAT.Concrete }, Asphalt = { "concrete", { 0.2, 0.2, 0.21 }, 0, MAT.Asphalt },
		Line = { nil, { 0.62, 0.61, 0.57 }, 0, MAT.SmoothPlastic }, Graphite = { "paint", { 0.03, 0.032, 0.036 }, 0, MAT.Metal },
		Panel = { "paint", { 0.5, 0.5, 0.49 }, 0, MAT.Metal }, Steel = { "brushed", { 0.16, 0.165, 0.175 }, 1, MAT.Metal },
		Glass = { nil, { 0.05, 0.06, 0.065 }, 0, MAT.Glass, glass = 0.62 }, Mullion = { nil, { 0.02, 0.02, 0.022 }, 0, MAT.Metal },
		Brick = { "brick", { 0.36, 0.33, 0.32 }, 0, MAT.Brick }, Timber = { "walnut", { 0.9, 0.85, 0.8 }, 0, MAT.Wood },
		Deck = { "oak", { 0.75, 0.72, 0.7 }, 0, MAT.WoodPlanks }, Led = { nil, { 1, 0.92, 0.8 }, 0, MAT.Neon, neon = Color3.fromRGB(236, 226, 206) },
		Screen = { nil, { 0.01, 0.012, 0.015 }, 0, MAT.Glass }, Rubber = { nil, { 0.015, 0.015, 0.015 }, 0, MAT.Rubber },
		Stone = { "stone", { 0.45, 0.44, 0.42 }, 0, MAT.Limestone }, Floor = { "marble", { 0.45, 0.45, 0.45 }, 0, MAT.Marble },
		Fridge = { nil, { 0.85, 0.88, 0.9 }, 0, MAT.Neon, neon = Color3.fromRGB(176, 186, 196) },
		GoodsA = { "paint", { 0.35, 0.08, 0.06 }, 0, MAT.SmoothPlastic }, GoodsB = { "paint", { 0.08, 0.14, 0.3 }, 0, MAT.SmoothPlastic },
		GoodsC = { "paint", { 0.62, 0.55, 0.38 }, 0, MAT.SmoothPlastic }, Cushion = { "canvas", { 0.16, 0.15, 0.14 }, 0, MAT.Fabric },
		Marble = { "marble", { 0.9, 0.9, 0.88 }, 0, MAT.Marble },
		-- cafe props reused (stools)
		StoolWood = { "walnut", { 0.7, 0.6, 0.55 }, 0, MAT.Wood }, StoolIron = { "brushed", { 0.03, 0.03, 0.032 }, 0.6, MAT.Metal },
		StoolLeather = { "canvas", { 0.09, 0.05, 0.03 }, 0, MAT.Leather },
	}
	local function srgb(t) return Color3.new(math.min(1, t[1] ^ (1 / 2.2)), math.min(1, t[2] ^ (1 / 2.2)), math.min(1, t[3] ^ (1 / 2.2))) end
	local function place(tpl, parent, frame)
		local p = tpl:Clone()
		p.CFrame = frame * p:GetAttribute("Local")
		p:SetAttribute("Local", nil)
		p.Anchored = true; p.CanCollide = false; p.CanTouch = false; p.CanQuery = false
		local look = LOOK[p.Name]
		if look then
			local tex, tint, metal, mat = look[1], look[2], look[3], look[4]
			p.Material = mat
			if tex then
				local sa = Instance.new("SurfaceAppearance")
				sa.ColorMap = "rbxassetid://" .. TEX[tex].c; sa.NormalMap = "rbxassetid://" .. TEX[tex].n; sa.RoughnessMap = "rbxassetid://" .. TEX[tex].r
				if metal > 0 then sa.MetalnessMap = METAL[metal] end
				sa.Color = srgb(tint); sa.Parent = p
			end
			p.Color = look.neon or srgb(tint)
			if look.glass then p.Transparency = look.glass; p.CastShadow = false end
			if look.neon then p.CastShadow = false end
		end
		p.Parent = parent
		return p
	end

	-- ---------------------------------------------------------------- site
	local old = world:FindFirstChild("NewTownStation"); if old then old:Destroy() end
	local lot = TL.lot("MainStreet", LOT_S, -1, LOT_OFFSET, 0)
	local rp = RaycastParams.new(); rp.FilterType = Enum.RaycastFilterType.Include; rp.FilterDescendantsInstances = { workspace.Terrain }
	local hit = workspace:Raycast(lot.Position + Vector3.new(0, 60, 0) + lot.LookVector * -30, Vector3.new(0, -140, 0), rp)
	local frame = lot * CFrame.new(0, (hit and hit.Position.Y or 0) - 0.02, 0)
	local function LP(x, y, z) return Vector3.new(-x, z, y) end
	local function WP(x, y, z) return frame * LP(x, y, z) end
	local function W(x, y, z) return frame * CFrame.new(LP(x, y, z)) end
	local function dirW(dx, dy) return frame:VectorToWorldSpace(LP(dx, dy, 0)) end
	local function facing(x, y, z, dx, dy) local p = WP(x, y, z); return CFrame.lookAt(p, p + dirW(dx, dy)) end   -- LookVector along blender (dx, dy)

	-- terrain: no grass poking through the slab, nothing above it
	do
		local cs = {}
		local L = MARKERS.points.lot
		for _, c in ipairs({ { L.x0 - 2, -2 }, { L.x1 + 2, -2 }, { L.x0 - 2, L.d + 2 }, { L.x1 + 2, L.d + 2 } }) do table.insert(cs, WP(c[1], c[2], 0)) end
		local mn, mx = cs[1], cs[1]
		for _, c in ipairs(cs) do mn = mn:Min(c); mx = mx:Max(c) end
		local r = Region3.new(Vector3.new(mn.X, mn.Y - 8, mn.Z), Vector3.new(mx.X, mx.Y + 4, mx.Z)):ExpandToGrid(4)
		for _, mat in ipairs({ MAT.Grass, MAT.LeafyGrass, MAT.Ground, MAT.Mud }) do workspace.Terrain:ReplaceMaterial(r, 4, mat, MAT.Concrete) end
		-- earthwork: the bigger lot cuts into the hill to the east and north. Nothing above the slab (to -0.45, under its
		-- bottom face), and a concrete retaining wall wherever the ground beyond an edge stands higher
		local L2 = MARKERS.points.lot
		local cx, cy = (L2.x0 + L2.x1) / 2, L2.d / 2
		workspace.Terrain:FillBlock(W(cx, cy, 37.0), Vector3.new(L2.x1 - L2.x0 + 2, 80, L2.d + 2), MAT.Air)   -- to -3: smooth terrain renders ~2 above its fill
		-- grade the hill round the back and sides into a bank (no quarry walls): within 56 studs of an edge the ground
		-- may rise at most 0.5 stud per stud away from the slab (starting just below it, so no lip at the edge)
		local BAND = 56
		for gx = L2.x0 - BAND, L2.x1 + BAND, 4 do
			for gy = -BAND, L2.d + BAND, 4 do
				local dx = math.max(L2.x0 - gx, gx - L2.x1, 0)
				local dy = math.max(gy - L2.d, -gy, 0)
				local d = math.sqrt(dx * dx + dy * dy)
				if d <= BAND then
					local hmax = math.max(-1.5, d * 0.5 - 2.5)
					workspace.Terrain:FillBlock(W(gx, gy, hmax + 40), Vector3.new(4.4, 80, 4.4), MAT.Air)
				end
			end
		end
	end

	local st = B.model(world, "NewTownStation")
	game:GetService("CollectionService"):AddTag(st, "FuelStation")
	local shell = B.model(st, "Structure")
	for _, t in ipairs(lib:GetChildren()) do place(t, shell, frame) end

	local COLLIDERS = {}
	for _, c in ipairs(MARKERS.colliders) do table.insert(COLLIDERS, { c.min[1], c.min[2], c.min[3], c.max[1], c.max[2], c.max[3] }) end
	task.wait(0.2)   -- terrain edits only show up to raycasts after a yield
	do
		local L3 = MARKERS.points.lot
		local walls = B.folder(st, "RetainingWalls")
		local trp = RaycastParams.new(); trp.FilterType = Enum.RaycastFilterType.Include; trp.FilterDescendantsInstances = { workspace.Terrain }
		local base = WP(0, 0, 0).Y
		local function edge(fromX, fromY, toX, toY, nx, ny)       -- (nx, ny) = outward normal
			local len = math.sqrt((toX - fromX) ^ 2 + (toY - fromY) ^ 2)
			local n = math.ceil(len / 4)
			for k = 0, n - 1 do
				local t = (k + 0.5) / n
				local x, y = fromX + (toX - fromX) * t, fromY + (toY - fromY) * t
				local probe = WP(x + nx * 2.5, y + ny * 2.5, 0)
				local hit = workspace:Raycast(Vector3.new(probe.X, base + 120, probe.Z), Vector3.new(0, -240, 0), trp)
				local h = hit and (hit.Position.Y - base) or 0
				if h > 0.8 then
					local hh = math.min(h + 0.4, 60)
					local seg = len / n + 0.05
					local wx, wy = x + nx * 1.6, y + ny * 1.6
					local w = B.part(walls, "RetainingWall", Vector3.new(ny ~= 0 and seg or 1.2, hh + 2, nx ~= 0 and seg or 1.2), W(wx, wy, (hh - 2) / 2),
						Color3.fromRGB(150, 148, 142), MAT.Concrete)
					w.CanCollide = true
					B.part(walls, "Coping", Vector3.new(ny ~= 0 and seg or 1.6, 0.3, nx ~= 0 and seg or 1.6), W(wx, wy, hh + 0.15), Color3.fromRGB(110, 108, 104), MAT.Concrete)
				end
			end
		end
		edge(L3.x1, 0, L3.x1, L3.d, 1, 0)          -- east
		edge(L3.x0, 0, L3.x0, L3.d, -1, 0)         -- west
		edge(L3.x0, L3.d, L3.x1, L3.d, 0, 1)       -- north (back)
	end
	local cols = B.folder(st, "Colliders")
	for _, c in ipairs(COLLIDERS) do
		B.part(cols, "Collider", Vector3.new(c[4] - c[1], c[6] - c[3], c[5] - c[2]), W((c[1] + c[4]) / 2, (c[2] + c[5]) / 2, (c[3] + c[6]) / 2), Color3.new(), MAT.SmoothPlastic,
			{ Transparency = 1, CanCollide = true, CanQuery = true, CanTouch = false, CastShadow = false })
	end
	-- the forecourt itself is walkable/drivable: one thin slab collider level with the concrete
	local LT = MARKERS.points.lot
	B.part(cols, "Slab", Vector3.new(LT.x1 - LT.x0, 0.4, LT.d), W((LT.x0 + LT.x1) / 2, LT.d / 2, -0.08), Color3.new(), MAT.Concrete, { Transparency = 1, CanCollide = true, CanQuery = true, CanTouch = false, CastShadow = false })

	-- ---------------------------------------------------------------- sign: one name on the canopy fascia
	local FS = MARKERS.points.fasciaSign
	local sign = B.part(shell, "FasciaSign", Vector3.new(FS.w, FS.h, 0.05), W(FS.pos[1], FS.pos[2] - 0.03, FS.pos[3]), Color3.new(), MAT.SmoothPlastic, B.merge(D_, { Transparency = 1 }))
	sign.CFrame = facing(FS.pos[1], FS.pos[2] - 0.03, FS.pos[3], 0, -1)
	do
		local g = Instance.new("SurfaceGui"); g.Face = Enum.NormalId.Front; g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud; g.PixelsPerStud = 50
		g.LightInfluence = 0.1; g.Brightness = 1.3; g.Parent = sign
		local t = Instance.new("TextLabel"); t.BackgroundTransparency = 1; t.Size = UDim2.fromScale(1, 0.8); t.Position = UDim2.fromScale(0, 0.1)
		t.Text = "M E R I D I A N"; t.TextScaled = true; t.TextColor3 = Color3.fromRGB(236, 226, 206)
		t.FontFace = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.Medium); t.Parent = g
	end

	-- ---------------------------------------------------------------- pumps (8: two faces per dispenser)
	local pumps = B.folder(st, "Pumps")
	local RUBBER = Color3.fromRGB(14, 14, 15)
	local CHROME = Color3.fromRGB(170, 172, 176)
	local function rod(parent, n, a, b, d, col, mat)
		return B.cylX(parent, n, d, (b - a).Magnitude, CFrame.lookAt((a + b) / 2, b) * CFrame.Angles(0, math.rad(90), 0), col, mat, D_)
	end
	local PUMPS = {}
	for _, m in ipairs(MARKERS.lists.pumps) do table.insert(PUMPS, { m.pos[1], m.pos[2], m.side, m.id }) end
	local Z0 = 0.55
	for _, P in ipairs(PUMPS) do
		local ix, dy, s, id = P[1], P[2], P[3], P[4]
		local fx = ix + s * 0.78
		local p = B.model(pumps, "Pump_" .. id)
		-- Body: invisible plate on the dispenser face (anchor for the hose and the bell sound)
		local body = B.part(p, "Body", Vector3.new(3.0, 4.2, 0.1), facing(fx - s * 0.06, dy, Z0 + 2.6, s, 0), Color3.new(), MAT.SmoothPlastic, B.merge(D_, { Transparency = 1 }))
		local ha = Instance.new("Attachment"); ha.Name = "HoseAnchor"; ha.Parent = body
		ha.WorldPosition = WP(fx + s * 0.12, dy + 1.05, Z0 + 4.45)
		-- digital display over the moulded screen
		local dial = B.part(p, "Dial", Vector3.new(1.5, 1.25, 0.02), facing(fx + s * 0.045, dy - 0.425, Z0 + 5.6, s, 0), Color3.fromRGB(6, 8, 10), MAT.SmoothPlastic, D_)
		do
			local g = Instance.new("SurfaceGui"); g.Name = "DialGui"; g.Face = Enum.NormalId.Front
			g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud; g.PixelsPerStud = 80; g.LightInfluence = 0; g.Brightness = 1.1; g.Parent = dial
			local bg = Instance.new("Frame"); bg.Name = "Bg"; bg.Size = UDim2.fromScale(1, 1); bg.BackgroundColor3 = Color3.fromRGB(8, 11, 14); bg.BorderSizePixel = 0; bg.Parent = g
			local mono = Font.new("rbxasset://fonts/families/BuilderMono.json", Enum.FontWeight.Medium)
			local sans = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Bold)
			local function row(y, labelText, name, init)
				local l = Instance.new("TextLabel"); l.BackgroundTransparency = 1; l.Position = UDim2.fromScale(0.07, y + 0.04); l.Size = UDim2.fromScale(0.3, 0.2)
				l.Text = labelText; l.FontFace = sans; l.TextScaled = true; l.TextColor3 = Color3.fromRGB(120, 130, 146); l.TextXAlignment = Enum.TextXAlignment.Left; l.Parent = g
				local v = Instance.new("TextLabel"); v.Name = name; v.BackgroundTransparency = 1; v.Position = UDim2.fromScale(0.36, y); v.Size = UDim2.fromScale(0.58, 0.3)
				v.Text = init; v.FontFace = mono; v.TextScaled = true; v.TextColor3 = Color3.fromRGB(236, 206, 150); v.TextXAlignment = Enum.TextXAlignment.Right; v.Parent = g
			end
			row(0.14, "SALE $", "Sale", "0.00"); row(0.56, "GAL", "Gallons", "0.0")
			local line = Instance.new("Frame"); line.Size = UDim2.new(0.86, 0, 0, 1); line.Position = UDim2.fromScale(0.07, 0.5); line.BackgroundColor3 = Color3.fromRGB(34, 40, 50); line.BorderSizePixel = 0; line.Parent = g
		end
		-- holster: invisible anchor just outside the moulded boot; LookVector points into the dispenser
		local hpos = WP(fx + s * 0.62, dy + 1.05, Z0 + 3.95)
		local holster = B.part(p, "Holster", Vector3.new(0.5, 0.9, 0.6), CFrame.lookAt(hpos, hpos - dirW(s, 0)), Color3.new(), MAT.SmoothPlastic, B.merge(D_, { Transparency = 1 }))
		holster:SetAttribute("PumpId", id)
		local pr = B.prompt(holster, "Take nozzle", "Pump " .. id, 7)
		pr.Name = "FuelPrompt"; pr.RequiresLineOfSight = false
		-- nozzle (unanchored, welded to the holster until taken)
		local nz = Instance.new("Model"); nz.Name = "Nozzle"; nz.Parent = p
		local loose = { Anchored = false, CanCollide = false, Massless = true, CastShadow = false }
		local grip = B.part(nz, "Grip", Vector3.new(0.3, 0.85, 0.4), holster.CFrame * CFrame.new(0.07, 0.05, 0) * CFrame.Angles(math.rad(-15), 0, 0), RUBBER, MAT.Rubber, { Anchored = false, CanCollide = false, Massless = true })
		B.part(nz, "Body", Vector3.new(0.32, 0.42, 0.85), grip.CFrame * CFrame.new(0, 0.48, -0.25), Color3.fromRGB(26, 28, 30), MAT.SmoothPlastic, loose)
		B.part(nz, "Spout", Vector3.new(0.11, 0.11, 0.95), grip.CFrame * CFrame.new(0, 0.55, -1.1) * CFrame.Angles(math.rad(-12), 0, 0), CHROME, MAT.Metal, loose)
		B.part(nz, "Lever", Vector3.new(0.09, 0.11, 0.55), grip.CFrame * CFrame.new(0, -0.05, -0.3), CHROME, MAT.Metal, loose)
		B.part(nz, "Guard", Vector3.new(0.07, 0.48, 0.07), grip.CFrame * CFrame.new(0, 0.1, -0.6), Color3.fromRGB(26, 28, 30), MAT.SmoothPlastic, loose)
		nz.PrimaryPart = grip
		for _, d in ipairs(nz:GetChildren()) do
			if d ~= grip and d:IsA("BasePart") then local w = Instance.new("WeldConstraint"); w.Part0 = grip; w.Part1 = d; w.Parent = d end
		end
		local tip = Instance.new("Attachment"); tip.Name = "Tip"; tip.Position = Vector3.new(0, 0.66, -1.5); tip.Parent = grip
		local hoseEnd = Instance.new("Attachment"); hoseEnd.Name = "HoseEnd"; hoseEnd.Position = Vector3.new(0, -0.42, 0); hoseEnd.Parent = grip
		local hw = Instance.new("WeldConstraint"); hw.Name = "HolsterWeld"; hw.Part0 = holster; hw.Part1 = grip; hw.Parent = grip
		-- resting hose: from the outlet over the boot, down in a loop to the island and back up to the grip
		local a = ha.WorldPosition
		local c = WP(fx + s * 1.1, dy + 1.6, Z0 + 0.4)
		local b = hoseEnd.WorldPosition
		local prev = a
		for k = 1, 10 do
			local t = k / 10
			local q = a * (1 - t) ^ 2 + c * 2 * t * (1 - t) + b * t * t
			rod(p, "HoseLoop", prev, q, 0.2, RUBBER, MAT.Rubber)
			prev = q
		end
	end

	-- ---------------------------------------------------------------- lights
	local lights = B.model(st, "Lights")
	local WARMW = Color3.fromRGB(255, 226, 190)
	local function lamp(name, x, y, z, kind, bright, range, angle)
		local a = B.part(lights, name, Vector3.new(0.2, 0.2, 0.2), facing(x, y, z, 0, 1), Color3.new(), MAT.SmoothPlastic, B.merge(D_, { Transparency = 1 }))
		if kind == "spot" then B.spotLight(a, Enum.NormalId.Bottom, WARMW, bright, range, angle or 100, true)
		else B.pointLight(a, WARMW, bright, range) end
		return a
	end
	local LS = MARKERS.lists
	for _, m in ipairs(LS.canopyLights) do lamp("CanopyLight", m.pos[1], m.pos[2], m.pos[3] - 0.05, "spot", 0.8, 24, 100) end
	for _, m in ipairs(LS.overhangLights) do lamp("Downlight", m.pos[1], m.pos[2], m.pos[3] - 0.05, "spot", 1.0, 16, 80) end
	for _, m in ipairs(LS.shopLights) do lamp("ShopLight", m.pos[1], m.pos[2], m.pos[3], "spot", 1.2, 18, 120) end
	for _, m in ipairs(LS.poleLights) do
		local l = lamp("PoleLight", m.pos[1], m.pos[2], m.pos[3] - 0.05, "spot", 0.9, 34, 100)
		B.tag(l, "NightLight")
	end
	for _, m in ipairs(LS.deckLights) do lamp("PergolaLight", m.pos[1], m.pos[2], m.pos[3] - 0.3, "point", 0.6, 16) end
	local SHOP = MARKERS.points.shopInterior.pos
	for k = 0, 4 do   -- cool light spilling out of the fridges
		local a = B.part(lights, "FridgeLight", Vector3.new(0.2, 0.2, 0.2), W(SHOP[1] - 19 + 0.4 + k * 4.2 + 2, SHOP[2] + 6, 4.5), Color3.new(), MAT.SmoothPlastic, B.merge(D_, { Transparency = 1 }))
		local pl = Instance.new("PointLight"); pl.Color = Color3.fromRGB(210, 228, 255); pl.Brightness = 0.5; pl.Range = 8; pl.Shadows = false; pl.Parent = a
	end
	-- gas fire table on the lounge deck (low, calm flame)
	do
		local FP = MARKERS.points.fire.pos
		local burner = B.part(lights, "FireBurner", Vector3.new(2.6, 0.1, 0.8), W(FP[1], FP[2], 2.46), Color3.fromRGB(20, 20, 20), MAT.Metal, B.merge(D_, { Transparency = 1 }))
		local f = Instance.new("Fire"); f.Size = 2.2; f.Heat = 2; f.Color = Color3.fromRGB(255, 150, 60); f.SecondaryColor = Color3.fromRGB(255, 90, 30); f.Parent = burner
		local pl = Instance.new("PointLight"); pl.Color = Color3.fromRGB(255, 160, 90); pl.Brightness = 1.2; pl.Range = 14; pl.Shadows = true; pl.Parent = burner
	end

	-- ---------------------------------------------------------------- seating
	local seats = B.model(st, "Seating")
	local function seat(x, y, z, dx, dy, size)
		local s = Instance.new("Seat"); s.Name = "Seat"; s.Anchored = true; s.Size = size or Vector3.new(2.2, 0.3, 2.2); s.Transparency = 1; s.CastShadow = false
		local p = WP(x, y, z - (size or Vector3.new(0, 0.3, 0)).Y / 2)
		s.CFrame = CFrame.lookAt(p, p + dirW(dx, dy)); s.Parent = seats
	end
	for _, m in ipairs(MARKERS.lists.sofaSeats) do seat(m.pos[1], m.pos[2], m.pos[3], 0, m.facing) end
	for _, m in ipairs(MARKERS.lists.benchSeats) do seat(m.pos[1], m.pos[2], m.pos[3], 0, m.facing, Vector3.new(2.2, 0.3, 1.6)) end
	for _, m in ipairs(MARKERS.lists.stools) do
		local x, y = m.pos[1], m.pos[2]
		local cfr = facing(x, y, 0.45, 0, -1)
		local mdl = B.model(seats, "Stool")
		for _, t in ipairs(props:GetChildren()) do if t.Name:sub(1, 5) == "Stool" then place(t, mdl, cfr) end end
		seat(x, y, 0.45 + 2.75, 0, -1, Vector3.new(1.2, 0.3, 1.2))
	end

	-- ---------------------------------------------------------------- volumes
	local SI = MARKERS.points.shopInterior
	local vol = B.part(st, "InteriorVolume", Vector3.new(SI.w, SI.h, SI.d), W(SI.pos[1], SI.pos[2], SI.pos[3]), Color3.new(), MAT.SmoothPlastic,
		{ Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false })
	B.tag(vol, "InteriorVolume")
	require(game:GetService("ServerStorage").TerrainFix:Clone()).underBox(vol.CFrame, vol.Size, 1.5)   -- no grass through the floor
	return st
end
