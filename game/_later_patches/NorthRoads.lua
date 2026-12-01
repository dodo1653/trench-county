-- BuildScripts.NorthRoads (2026-10-21, user: "a road by the houses to another highway, roundabouts and more, to the town
-- by the ocean; ocean on that side too"): dresses the north roads that TownTerrain lays (NorthLink, NorthHighway,
-- NorthHighwayW, Ridgeway, WestLink, BroadLink, BeachRoad, LookoutRoad) and its three roundabouts (TT.ROUNDABOUTS):
-- double yellow + white edge lines, give-way lines where the arms meet a ring, ring edge lines broken at the mouths,
-- a granite kerb round each grass island with black-and-white chevron boards facing the arms, the town's street lamps
-- round the rings, and painted bays on the beach car park. Every piece sits on the terrain by raycast.
-- Run after TownTerrain / Ocean: require(game.ServerStorage.BuildScripts.NorthRoads:Clone())()
return function()
	local SS = game:GetService("ServerStorage")
	local TL = require(SS.BuildScripts.TownLayout:Clone())
	local TT = TL.TT or require(SS.BuildScripts.TownTerrain:Clone())
	local world = workspace.World
	local old = world:FindFirstChild("NorthRoads"); if old then old:Destroy() end
	local root = Instance.new("Model"); root.Name = "NorthRoads"
	local paintF = Instance.new("Folder"); paintF.Name = "RoadPaint"; paintF.Parent = root
	local rp = RaycastParams.new(); rp.FilterType = Enum.RaycastFilterType.Include; rp.FilterDescendantsInstances = { workspace.Terrain }
	local function ground(x, z)
		local hit = workspace:Raycast(Vector3.new(x, 300, z), Vector3.new(0, -600, 0), rp)
		return hit and hit.Position.Y or 0
	end
	local function part(parent, name, size, cf, color, mat, collide)
		local p = Instance.new("Part"); p.Name = name; p.Anchored = true; p.Size = size; p.CFrame = cf; p.Color = color
		p.Material = mat or Enum.Material.SmoothPlastic; p.CanCollide = collide == true; p.CastShadow = collide == true
		p.CanQuery = collide == true; p.CanTouch = false
		p.TopSurface = Enum.SurfaceType.Smooth; p.BottomSurface = Enum.SurfaceType.Smooth; p.Parent = parent
		return p
	end
	local WHITE, YELLOW = Color3.fromRGB(206, 204, 196), Color3.fromRGB(200, 166, 84)
	local KERB = Color3.fromRGB(110, 110, 108)
	local RINGS = {}
	for _, rb in ipairs(TT.ROUNDABOUTS) do
		local hw
		for _, r in ipairs(TT.ROADS) do if r.name == rb.name then hw = r.hw end end
		table.insert(RINGS, { rb = rb, hw = hw or 10 })
	end
	local function nearRing(x, z, pad)
		for _, R in ipairs(RINGS) do
			local d = math.sqrt((x - R.rb.x) ^ 2 + (z - R.rb.z) ^ 2)
			if d < R.rb.r + R.hw + (pad or 0) then return R, d end
		end
	end
	-- a painted stripe from a to b (world XZ), laid on the ground
	local function stripe(a, b, w, color, transp)
		local ya, yb = ground(a.X, a.Z), ground(b.X, b.Z)
		local A, Bv = Vector3.new(a.X, ya + 0.07, a.Z), Vector3.new(b.X, yb + 0.07, b.Z)
		local len = (Bv - A).Magnitude
		if len < 0.2 then return end
		local p = part(paintF, "Paint", Vector3.new(w, 0.05, len + 0.04), CFrame.lookAt((A + Bv) / 2, Bv), color, Enum.Material.SmoothPlastic, false)
		p.Transparency = transp or 0.2
	end
	-- road lines along a road: offset from the centre, dash / gap (gap 0 = solid), skipping the ring mouths
	local function lines(name, off, dash, gap, w, color, transp)
		local path = TL.path(name)
		local len = path.length
		local s = 2
		while s < len - 2 do
			local s1 = math.min(s + dash, len - 2)
			local f0, f1 = TL.frame(name, s), TL.frame(name, s1)
			local a = f0.Position + f0.RightVector * off
			local b = f1.Position + f1.RightVector * off
			if not nearRing(a.X, a.Z, 1.5) and not nearRing(b.X, b.Z, 1.5) then stripe(a, b, w, color, transp) end
			s = s1 + gap
		end
	end
	local THROUGH = { "NorthLink", "NorthHighway", "NorthHighwayW", "Ridgeway", "WestLink", "BroadLink" }
	for _, name in ipairs(THROUGH) do
		local road = TL.path(name).road
		lines(name, -0.35, 6, 0, 0.3, YELLOW, 0.2)
		lines(name, 0.35, 6, 0, 0.3, YELLOW, 0.2)
		lines(name, -(road.hw - 1), 8, 0, 0.35, WHITE, 0.3)
		lines(name, road.hw - 1, 8, 0, 0.35, WHITE, 0.3)
	end
	for _, name in ipairs({ "BeachRoad", "LookoutRoad" }) do lines(name, 0, 4, 8, 0.3, WHITE, 0.3) end
	-- give-way lines where each arm meets a ring: a double dashed line across the arm at the ring's outer edge
	local ARMS = {}
	for _, name in ipairs({ "NorthLink", "NorthHighway", "NorthHighwayW", "Ridgeway", "WestLink", "BroadLink", "BeachRoad", "LookoutRoad" }) do
		local path = TL.path(name)
		for _, s0 in ipairs({ 0, path.length }) do
			local f = TL.frame(name, s0)
			local R = nearRing(f.Position.X, f.Position.Z, 4)
			if R then
				local dir = s0 == 0 and 1 or -1
				-- walk out from the ring until just past its outer edge
				local s = s0
				for _ = 1, 200 do
					local p = TL.frame(name, s).Position
					if math.sqrt((p.X - R.rb.x) ^ 2 + (p.Z - R.rb.z) ^ 2) > R.rb.r + R.hw + 1.5 then break end
					s += dir * 0.5
				end
				local fe = TL.frame(name, s)
				local hw = path.road.hw
				for _, back in ipairs({ 0, 0.9 }) do
					local base = fe.Position + fe.LookVector * dir * back
					local x = -hw + 0.6
					while x < hw - 0.6 do
						stripe(base + fe.RightVector * x, base + fe.RightVector * math.min(x + 1.2, hw - 0.6), 0.3, WHITE, 0.2)
						x += 2.0
					end
				end
				local a = math.atan2(fe.Position.Z - R.rb.z, fe.Position.X - R.rb.x)
				table.insert(ARMS, { ring = R, angle = a, hw = hw })
			end
		end
	end
	-- the rings: outer edge line broken at the arm mouths, inner edge line, a granite kerb round the island,
	-- chevron boards facing each arm, four lamps outside the ring between the arms
	local proto
	for _, d in ipairs(world:GetDescendants()) do if d:IsA("Model") and d.Name == "StreetLamp" then proto = d break end end
	-- the town's lamp, stood upright on its foot at (x, groundY, z) with its arm pointing along dir (2026-10-21: the lamp
	-- model's pivot is turned on its side, so PivotTo(lookAt) laid the lamps flat)
	local function placeLamp(proto, parent, x, gy, z, dir)
		local foot = proto:FindFirstChild("Plinth", true) or proto:FindFirstChild("Column", true)
		local head = proto:FindFirstChild("LanternCap", true) or proto:FindFirstChild("Arm", true)
		local minY = math.huge
		for _, q in ipairs(proto:GetDescendants()) do
			if q:IsA("BasePart") then
				local c = { q.CFrame:GetComponents() }
				local ey = 0.5 * (math.abs(c[7]) * q.Size.X + math.abs(c[8]) * q.Size.Y + math.abs(c[9]) * q.Size.Z)
				minY = math.min(minY, q.Position.Y - ey)
			end
		end
		local f0 = Vector3.new(foot.Position.X, minY, foot.Position.Z)
		local a0 = Vector3.new(head.Position.X - foot.Position.X, 0, head.Position.Z - foot.Position.Z)
		local yaw0 = math.atan2(-a0.X, -a0.Z)
		local yaw1 = math.atan2(-dir.X, -dir.Z)
		local lamp = proto:Clone()
		lamp:PivotTo(CFrame.new(x, gy, z) * CFrame.Angles(0, yaw1 - yaw0, 0) * CFrame.new(-f0) * proto:GetPivot())
		lamp.Parent = parent
		return lamp
	end

	for _, R in ipairs(RINGS) do
		local rb, hw = R.rb, R.hw
		local m = Instance.new("Model"); m.Name = "Roundabout_" .. rb.name; m.Parent = root
		local function at(a, rad) return Vector3.new(rb.x + math.cos(a) * rad, 0, rb.z + math.sin(a) * rad) end
		local function inMouth(a, rad)
			for _, arm in ipairs(ARMS) do
				if arm.ring == R then
					local da = math.abs((a - arm.angle + math.pi) % (2 * math.pi) - math.pi)
					if da < math.asin(math.min((arm.hw + 4) / rad, 1)) then return true end
				end
			end
			return false
		end
		local N = 96
		for k = 0, N - 1 do
			local a0, a1 = k / N * 2 * math.pi, (k + 1) / N * 2 * math.pi
			local ro = rb.r + hw - 1
			if not inMouth((a0 + a1) / 2, ro) then stripe(at(a0, ro), at(a1, ro), 0.35, WHITE, 0.25) end
			local ri = rb.r - hw + 1
			stripe(at(a0, ri), at(a1, ri), 0.35, WHITE, 0.25)
			-- kerb on the island edge
			local rk = rb.r - hw - 0.4
			local p0, p1 = at(a0, rk), at(a1, rk)
			local y = ground((p0.X + p1.X) / 2, (p0.Z + p1.Z) / 2)
			local mid = Vector3.new((p0.X + p1.X) / 2, y + 0.25, (p0.Z + p1.Z) / 2)
			part(m, "Kerb", Vector3.new(0.8, 0.7, (p1 - p0).Magnitude + 0.15), CFrame.lookAt(mid, mid + (p1 - p0)), KERB, Enum.Material.Granite, true)
		end
		-- chevron boards on the island, one facing each arm (traffic turns right, counter-clockwise from above)
		for _, arm in ipairs(ARMS) do
			if arm.ring == R then
				local p = at(arm.angle, rb.r - hw - 3)
				local y = ground(p.X, p.Z)
				local out = Vector3.new(math.cos(arm.angle), 0, math.sin(arm.angle))
				local base = Vector3.new(p.X, y, p.Z)
				local board = part(m, "Chevron", Vector3.new(7, 1.8, 0.2), CFrame.lookAt(base + Vector3.new(0, 2.6, 0), base + Vector3.new(0, 2.6, 0) + out), Color3.fromRGB(16, 16, 18), Enum.Material.SmoothPlastic, true)
				for _, sx in ipairs({ -2.9, 2.9 }) do
					part(m, "ChevronPost", Vector3.new(0.25, 2.6, 0.25), CFrame.new(base + Vector3.new(0, 1.3, 0) + board.CFrame.RightVector * sx), Color3.fromRGB(120, 124, 126), Enum.Material.Metal, true)
				end
				local g = Instance.new("SurfaceGui"); g.Face = Enum.NormalId.Front; g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud; g.PixelsPerStud = 40; g.LightInfluence = 0.5; g.Parent = board
				local t = Instance.new("TextLabel"); t.BackgroundTransparency = 1; t.Size = UDim2.fromScale(1, 1); t.Text = ">  >  >  >"
				t.TextScaled = true; t.TextColor3 = Color3.fromRGB(236, 236, 230); t.FontFace = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Heavy); t.Parent = g
			end
		end
		if proto then
			for q = 0, 3 do
				local a = (q + 0.5) / 4 * 2 * math.pi
				-- step round until the lamp stands clear of every arm's asphalt + shoulder
				local function onArm(ang)
					local p = at(ang, rb.r + hw + 4)
					for _, r in ipairs(TT.ROADS) do
						if not r.ring then
							for _, v in ipairs(TT.sampleSpline(r.pts, 3)) do
								if (v - Vector2.new(p.X, p.Z)).Magnitude < r.hw + 3 then return true end
							end
						end
					end
					return false
				end
				local tries = 0
				while (inMouth(a, rb.r + hw + 4) or onArm(a)) and tries < 40 do a += 0.06; tries += 1 end
				if onArm(a) then continue end
				local p = at(a, rb.r + hw + 4)
				local y = ground(p.X, p.Z)
				placeLamp(proto, m, p.X, y, p.Z, Vector3.new(rb.x - p.X, 0, rb.z - p.Z).Unit)
			end
		end
	end
	-- the beach car park: painted bays along both long sides
	for _, pd in ipairs(TT.PADS) do
		if pd.name == "BeachPark" or pd.name == "Lookout" then
			local m = Instance.new("Model"); m.Name = pd.name; m.Parent = root
			local n = math.floor(pd.sx / 7)
			for i = 0, n do
				local x = pd.cx - pd.sx / 2 + 2 + i * 7
				for _, side in ipairs({ -1, 1 }) do
					local z0 = pd.cz + side * (pd.sz / 2 - 1)
					local z1 = pd.cz + side * (pd.sz / 2 - 9)
					stripe(Vector3.new(x, 0, z0), Vector3.new(x, 0, z1), 0.3, WHITE, 0.25)
				end
			end
			-- low timber bollards along the sea side
			local zs = pd.cz - pd.sz / 2 - 1
			for x = pd.cx - pd.sx / 2, pd.cx + pd.sx / 2, 4 do
				local y = ground(x, zs)
				part(m, "Bollard", Vector3.new(0.7, 2.2, 0.7), CFrame.new(x, y + 1.1, zs), Color3.fromRGB(92, 74, 56), Enum.Material.Wood, true)
			end
		end
	end
	root.Parent = world
	-- junctions with the older roads (Ridgeway meets the West End highway): no paint across the other road's asphalt
	local NORTH = { NorthLink = true, NorthHighway = true, NorthHighwayW = true, Ridgeway = true, WestLink = true, BroadLink = true, BeachRoad = true, LookoutRoad = true, R1 = true, R2 = true, R3 = true }
	local function corridor(names)
		local list = {}
		for _, r in ipairs(TT.ROADS) do
			if names(r.name) then for _, v in ipairs(TT.sampleSpline(r.pts, 2)) do table.insert(list, { v, r.hw }) end end
		end
		return list
	end
	local function inside(list, p, pad)
		for _, e in ipairs(list) do if (e[1] - Vector2.new(p.X, p.Z)).Magnitude < e[2] + pad then return true end end
		return false
	end
	local oldRoads = corridor(function(n) return n == "Highway" end)
	for _, p in ipairs(paintF:GetChildren()) do if inside(oldRoads, p.Position, 0.5) then p:Destroy() end end
	local northRoads = corridor(function(n) return n == "Ridgeway" end)
	local nt = world:FindFirstChild("NewTown")
	for _, p in ipairs(nt and nt:GetDescendants() or {}) do
		if p:IsA("BasePart") and p.Name == "Paint" and math.abs(p.Position.X + 630) < 80 and inside(northRoads, p.Position, 1) then p:Destroy() end
	end
	pcall(function() require(SS.PaintFix:Clone()).run({ root }) end)
	return #ARMS
end
