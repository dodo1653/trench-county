-- NewTown (2026-10-17): street furniture for the roads out to the new town east of the hills, and the town's
-- empty streets (lots left open for later). Terrain/roads come from TownTerrain (Main Street's eastern run,
-- Northgate, NewTownAvenue, MarketRow); this adds paint, kerbs and lamps in the same style as Streetscape.
-- Rebuild: require(game.ServerStorage.BuildScripts.NewTown:Clone())()
return function()
	local SS = game:GetService("ServerStorage")
	local B = require(SS.RBXBuilder:Clone())
	local TL = require(SS.BuildScripts.TownLayout:Clone())
	local TT = require(SS.BuildScripts.TownTerrain:Clone())
	local M = B.M
	local world = workspace:FindFirstChild("World")
	local old = world:FindFirstChild("NewTown"); if old then old:Destroy() end
	local root = B.model(world, "NewTown")
	local paint = B.folder(root, "RoadPaint")
	local lamps = B.folder(root, "Lamps")
	local kerbs = B.folder(root, "Kerbs")
	local rayParams = RaycastParams.new()
	rayParams.FilterType = Enum.RaycastFilterType.Include
	rayParams.FilterDescendantsInstances = { workspace.Terrain }
	local function groundY(p)
		local r = workspace:Raycast(Vector3.new(p.X, p.Y + 40, p.Z), Vector3.new(0, -100, 0), rayParams)
		return r and r.Position.Y or p.Y
	end
	local inTown = function(x, z) return TT.inNewTown(x, z) or (TT.inWestTown ~= nil and TT.inWestTown(x, z)) end   -- the new town and West End
	local WHITE = Color3.fromRGB(196, 194, 186)
	local YELLOW = Color3.fromRGB(196, 168, 92)
	local CURB_COL = Color3.fromRGB(104, 104, 102)

	local insideOther -- set below once the road samples exist
	local function dashes(roadName, s0, s1, offset, dashLen, gap, width, color, transp, where)
		local P = TL.path(roadName)
		s1 = math.min(s1, P.length)
		local s = s0
		local rng = Random.new(math.floor(s0 * 7 + offset * 13 + #roadName))
		while s < s1 do
			local f = TL.frame(roadName, s + dashLen / 2)
			local pos = f.Position + f.RightVector * offset
			local ok = (where == nil or (where == "town") == inTown(pos.X, pos.Z)) and not (insideOther and insideOther(pos, roadName))
			if ok then
				local gy = groundY(pos)
				local tr = math.clamp((transp or 0.15) + rng:NextNumber(-0.05, 0.25), 0, 0.85)
				local at = Vector3.new(pos.X, gy + 0.07, pos.Z)
				B.part(paint, "Paint", Vector3.new(width, 0.05, dashLen), CFrame.lookAt(at, at + f.LookVector), color, M.SmoothPlastic, B.merge(B.DETAIL, { Transparency = tr }))
			end
			s += dashLen + gap
		end
	end

	-- Victorian cast-iron lantern post (the Main Street design)
	local IRON = Color3.fromRGB(26, 32, 28)
	local WARM = Color3.fromRGB(255, 196, 132)
	local LAMP_LIFT = 9.1      -- 2026-10-19: lantern ~20 studs up = a 4-4.5 m heritage post at our 1.65x car/road scale (was 4.8 on 2026-10-18)
	local function lamp(cf)
		local mdl = B.model(lamps, "StreetLamp")
		local function C(n, d, h, y, props) return B.cyl(mdl, n, d, h, cf * CFrame.new(0, y, 0), IRON, M.Metal, props) end
		B.part(mdl, "Plinth", Vector3.new(1.5, 2.2, 1.5), cf * CFrame.new(0, 1.1, 0), IRON, M.Metal)
		B.part(mdl, "Plinth45", Vector3.new(1.5, 2.2, 1.5), cf * CFrame.new(0, 1.1, 0) * CFrame.Angles(0, math.rad(45), 0), IRON, M.Metal)
		C("PlinthCap", 1.9, 0.3, 2.35, B.DETAIL); C("PlinthFoot", 2.0, 0.3, 0.15, B.DETAIL)
		C("Column", 0.56, 8.6 + LAMP_LIFT, 6.8 + LAMP_LIFT / 2)
		for k = 0, 7 do
			local ang = k * math.pi / 4
			B.part(mdl, "Flute", Vector3.new(0.12, 7.6 + LAMP_LIFT, 0.12), cf * CFrame.new(math.cos(ang) * 0.29, 6.6 + LAMP_LIFT / 2, math.sin(ang) * 0.29), IRON, M.Metal, B.DETAIL)
		end
		C("Collar", 0.8, 0.35, 11.2 + LAMP_LIFT, B.DETAIL); C("Collar2", 0.65, 0.2, 2.75, B.DETAIL)
		local arm = cf * CFrame.new(0, 11.6 + LAMP_LIFT, 0)
		B.part(mdl, "Arm", Vector3.new(0.22, 0.22, 2.6), arm * CFrame.new(0, 0.3, -1.3), IRON, M.Metal, B.DETAIL)
		B.part(mdl, "ArmBrace", Vector3.new(0.14, 0.14, 2.0), arm * CFrame.new(0, -0.35, -0.85) * CFrame.Angles(math.rad(-28), 0, 0), IRON, M.Metal, B.DETAIL)
		B.cylX(mdl, "Scroll", 0.8, 0.14, arm * CFrame.new(0, -0.1, -1.7) * CFrame.Angles(0, math.pi / 2, 0), IRON, M.Metal, B.DETAIL)
		local LC = arm * CFrame.new(0, -0.7, -2.6)
		B.part(mdl, "Hanger", Vector3.new(0.1, 0.7, 0.1), arm * CFrame.new(0, -0.05, -2.6), IRON, M.Metal, B.DETAIL)
		B.cyl(mdl, "LanternCap", 1.5, 0.35, LC * CFrame.new(0, 0.95, 0), IRON, M.Metal, B.DETAIL)
		B.cyl(mdl, "LanternCrown", 0.7, 0.4, LC * CFrame.new(0, 1.3, 0), IRON, M.Metal, B.DETAIL)
		B.ball(mdl, "Finial", 0.3, LC * CFrame.new(0, 1.6, 0), IRON, M.Metal, B.DETAIL)
		B.cyl(mdl, "LanternBase", 0.9, 0.25, LC * CFrame.new(0, -0.95, 0), IRON, M.Metal, B.DETAIL)
		for k = 0, 5 do
			local ang = k * math.pi / 3
			B.part(mdl, "LanternRib", Vector3.new(0.07, 1.8, 0.07), LC * CFrame.new(math.cos(ang) * 0.55, 0, math.sin(ang) * 0.55), IRON, M.Metal, B.DETAIL)
			B.glass(mdl, "LanternGlass", Vector3.new(0.6, 1.7, 0.05), LC * CFrame.Angles(0, -ang - math.pi / 2 - math.pi / 6, 0) * CFrame.new(0, 0, -0.48) * CFrame.Angles(math.rad(-6), 0, 0), Color3.fromRGB(255, 232, 196), 0.45)
		end
		local mantle = B.ball(mdl, "Mantle", 0.45, LC * CFrame.new(0, -0.1, 0), WARM, M.Neon, B.DETAIL)
		B.tag(mantle, "NightLight")
		B.spotLight(mantle, Enum.NormalId.Bottom, WARM, 3.4, 52, 130, true)
		B.pointLight(mantle, WARM, 1.2, 18)
		return mdl
	end

	-- keep lamps clear of other roads' asphalt (junctions)
	local samples = {}
	for _, r in ipairs(TT.ROADS) do
		local P = TL.path(r.name)
		local s = 0
		while s <= P.length do
			local f = TL.frame(r.name, s)
			table.insert(samples, { name = r.name, x = f.Position.X, z = f.Position.Z, hw = r.hw })
			s += 3
		end
	end
	insideOther = function(pos, self)
		for _, smp in ipairs(samples) do
			if smp.name ~= self then
				local dx, dz = smp.x - pos.X, smp.z - pos.Z
				local hw = smp.hw + 1
				if dx * dx + dz * dz < hw * hw then return true end
			end
		end
		return false
	end
	local function onOtherRoad(pos, self)
		for _, smp in ipairs(samples) do
			if smp.name ~= self then
				local dx, dz = smp.x - pos.X, smp.z - pos.Z
				local hw = smp.hw + 6
				if dx * dx + dz * dz < hw * hw then return true end
			end
		end
		return false
	end

	-- driveways: no kerb or lamp across a lot entrance (road, side, s0, s1)
	local DRIVEWAYS = { { "MainStreet", -1, 858, 938 }, { "NewTownAvenue", 1, 154, 214 } }   -- NewTownStation forecourt, Halloran Garage forecourt
	local function inDriveway(roadName, side, s)
		for _, d in ipairs(DRIVEWAYS) do if d[1] == roadName and d[2] == side and s >= d[3] and s <= d[4] then return true end end
		return false
	end
	local roads = {
		{ name = "MainStreet", s0 = 576, yellow = true },
		{ name = "Northgate", s0 = 30, yellow = true },
		{ name = "NewTownAvenue", s0 = 14 },
		{ name = "MarketRow", s0 = 12 },
		-- 2026-10-18: Main Street's western end past the dealership, the highway out west (no lamps on the open road)
		-- and West End's streets
		{ name = "MainStreet", s0 = 4, s1 = 160, yellow = true, lamps = false },
		{ name = "Highway", s0 = 6, yellow = true, lamps = false },
		{ name = "WestMain", s0 = 8, yellow = true },
		{ name = "WestBroad", s0 = 8 },
		{ name = "WestHigh", s0 = 8 },
	}
	for _, R in ipairs(roads) do
		local P = TL.path(R.name)
		local road = P.road
		local hw = road.hw
		local s1 = math.min(R.s1 or 1e9, P.length - 4)
		-- out of town: worn dashed white centre + solid edge lines
		if not R.yellow then dashes(R.name, R.s0, s1, 0, 5, 9, 0.35, WHITE, 0.25, "country") end   -- through roads keep their double yellow out of town too
		for _, side in ipairs({ -1, 1 }) do dashes(R.name, R.s0, s1, side * (hw - 1.2), 7.98, 0.02, 0.3, WHITE, 0.35, "country") end
		-- in town: double yellow on the through roads, dashed white on the side streets
		if R.yellow then
			dashes(R.name, R.s0, s1, -0.35, 3.98, 0.02, 0.3, YELLOW, 0.2)
			dashes(R.name, R.s0, s1, 0.35, 3.98, 0.02, 0.3, YELLOW, 0.2)
		else
			dashes(R.name, R.s0, s1, 0, 4, 8, 0.32, WHITE, 0.3, "town")
		end
		-- granite kerbs along the town sidewalks + lamps
		local s, seg = R.s0, 0
		while s < s1 do
			local sEnd = math.min(s + 4, s1)
			local f0, f1 = TL.frame(R.name, s), TL.frame(R.name, sEnd)
			for _, side in ipairs({ -1, 1 }) do
				local a, b = f0.Position + f0.RightVector * side * (hw + 0.29), f1.Position + f1.RightVector * side * (hw + 0.29)
				local mid = (a + b) / 2
				if inTown(mid.X, mid.Z) and not onOtherRoad(mid, R.name) and not inDriveway(R.name, side, s) then
					seg += 1
					local y = groundY(mid) + 0.25 + (seg % 2) * 0.05
					local cm = Vector3.new(mid.X, y, mid.Z)
					local len = (Vector3.new(b.X, 0, b.Z) - Vector3.new(a.X, 0, a.Z)).Magnitude + 0.4
					B.part(kerbs, "Curb", Vector3.new(0.7, 0.6, len), CFrame.lookAt(cm, cm + Vector3.new(b.X - a.X, 0, b.Z - a.Z)), CURB_COL, M.Granite, { CastShadow = false })
				end
			end
			s = sEnd
		end
		local spacing = 44
		if R.lamps == false then s1 = -1 end   -- skips the lamp loop below
		s = R.s0 + 12
		local k = 0
		while s < s1 - 8 do
			local f = TL.frame(R.name, s)
			local town = inTown(f.Position.X, f.Position.Z)
			for _, side in ipairs({ -1, 1 }) do
				-- in town: both sides, staggered; out of town: one side every other step
				local want = town and ((k + (side > 0 and 1 or 0)) % 2 == 0 or true) or (side < 0 and k % 2 == 0)
				if want and not inDriveway(R.name, side, s) then
					local pos = f.Position + f.RightVector * side * (hw + (town and 3.0 or 4.0))
					if not onOtherRoad(pos, R.name) then
						local gy = groundY(pos)
						pos = Vector3.new(pos.X, gy, pos.Z)
						lamp(CFrame.lookAt(pos, pos - f.RightVector * side))
					end
				end
			end
			k += 1
			s += spacing
		end
	end
	-- zebra crossings where the side streets meet the through roads
	local function crosswalk(roadName, s)
		local f = TL.frame(roadName, s)
		local hw = TL.path(roadName).road.hw
		for i = -math.floor((hw - 1.5) / 2.4), math.floor((hw - 1.5) / 2.4) do
			local pos = f.Position + f.RightVector * (i * 2.4)
			local gy = groundY(pos)
			B.part(paint, "Crosswalk", Vector3.new(1.3, 0.05, 7), CFrame.lookAt(Vector3.new(pos.X, gy + 0.07, pos.Z), Vector3.new(pos.X, gy + 0.07, pos.Z) + f.LookVector), WHITE, M.SmoothPlastic, B.merge(B.DETAIL, { Transparency = 0.25 }))
		end
	end
	-- crossings on every arm of each junction inside the town (found from where the centrelines meet)
	local inTownRoads = { "MainStreet", "Northgate", "NewTownAvenue", "MarketRow", "WestMain", "WestBroad", "WestHigh" }
	for _, rn in ipairs(inTownRoads) do
		local P = TL.path(rn)
		for _, on in ipairs(inTownRoads) do
			if on ~= rn then
				local OP = TL.path(on)
				local bestD, bestS = 1e9, nil
				for s = 0, P.length, 1 do
					local p = TL.frame(rn, s).Position
					for so = 0, OP.length, 2 do
						local q = TL.frame(on, so).Position
						local d = (p.X - q.X) ^ 2 + (p.Z - q.Z) ^ 2
						if d < bestD then bestD, bestS = d, s end
					end
				end
				if bestS and bestD < 9 then
					local jp = TL.frame(rn, bestS).Position
					if inTown(jp.X, jp.Z) then
						for _, dir in ipairs({ -1, 1 }) do
							local s = bestS + dir * (OP.road.hw + 7)
							if s > 4 and s < P.length - 4 then crosswalk(rn, s) end
						end
					end
				end
			end
		end
	end
	require(game:GetService("ServerStorage").PaintFix:Clone()).run({ workspace.World:FindFirstChild("NewTown") })   -- no overlapping road paint
	return root
end
