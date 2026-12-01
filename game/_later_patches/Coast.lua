-- BuildScripts.Coast (2026-10-21, user's reference: Harrison County's seafront): dresses ShoreRoad, the road along the
-- island's west edge (BuildScripts.Ocean is the sea): a steel W-beam guardrail on posts on the sea side, a concrete
-- coping along the top of the sea wall, double yellow centre line + white edge lines, and the town's street lamps on the
-- land side. Every piece follows the road by its arc length (TownLayout) and sits on the ground by raycast.
-- Run (after TownTerrain / Ocean): require(game.ServerStorage.BuildScripts.Coast:Clone())()
return function()
	local TL = require(game.ServerStorage.BuildScripts.TownLayout:Clone())
	local TT = TL.TT
	local road
	for _, r in ipairs(TT.ROADS) do if r.name == "ShoreRoad" then road = r end end
	assert(road, "ShoreRoad missing from TownTerrain")
	local path = TL.path("ShoreRoad")
	local len = path.length or 480
	local world = workspace.World
	local old = world:FindFirstChild("Coast"); if old then old:Destroy() end
	local m = Instance.new("Model"); m.Name = "Coast"
	local rp = RaycastParams.new(); rp.FilterType = Enum.RaycastFilterType.Include; rp.FilterDescendantsInstances = { workspace.Terrain }
	local function ground(p)
		local hit = workspace:Raycast(Vector3.new(p.X, 300, p.Z), Vector3.new(0, -600, 0), rp)
		return hit and hit.Position.Y or p.Y
	end
	local function part(name, size, cf, color, mat, collide)
		local p = Instance.new("Part"); p.Name = name; p.Anchored = true; p.Size = size; p.CFrame = cf; p.Color = color
		p.Material = mat or Enum.Material.SmoothPlastic; p.CanCollide = collide == true; p.CastShadow = collide == true
		p.TopSurface = Enum.SurfaceType.Smooth; p.BottomSurface = Enum.SurfaceType.Smooth; p.Parent = m
		return p
	end
	local function at(s, off)
		local f = TL.frame("ShoreRoad", math.clamp(s, 0, len))
		local look = Vector3.new(f.LookVector.X, 0, f.LookVector.Z).Unit
		local right = Vector3.new(-look.Z, 0, look.X)
		local p = Vector3.new(f.X, 0, f.Z) + right * off
		return Vector3.new(p.X, ground(p), p.Z), look, right
	end
	-- the sea is on the road's +right side when that side points west (x decreasing)
	local _, _, r0 = at(len / 2, 0)
	local seaSide = r0.X < 0 and 1 or -1
	local hw = road.hw
	local STEEL = Color3.fromRGB(168, 172, 174)
	local LINE_W, YEL = Color3.fromRGB(226, 226, 220), Color3.fromRGB(214, 168, 48)
	local SEG = 8
	for s = 0, len - SEG, SEG do
		-- guardrail: the W-beam spans from post to post along the sea edge
		local a = at(s, seaSide * (hw + 1.4))
		local b = at(s + SEG, seaSide * (hw + 1.4))
		local mid = (a + b) / 2
		local cf = CFrame.lookAt(mid, b)
		part("RailBeam", Vector3.new(0.25, 1.1, (b - a).Magnitude + 0.1), cf + Vector3.new(0, 2.6, 0), STEEL, Enum.Material.DiamondPlate, true)
		part("RailPost", Vector3.new(0.45, 3.2, 0.45), CFrame.new(a) * CFrame.new(0, 1.6, 0), Color3.fromRGB(120, 124, 126), Enum.Material.Metal, true)
		-- sea wall coping at the top of the bank
		local c0, c1 = at(s, seaSide * (hw + 4)), at(s + SEG, seaSide * (hw + 4))
		local cm = (c0 + c1) / 2
		part("Coping", Vector3.new(2.4, 1.2, (c1 - c0).Magnitude + 0.2), CFrame.lookAt(cm, c1) + Vector3.new(0, 0.2, 0), Color3.fromRGB(150, 146, 138), Enum.Material.Concrete, true)
		-- road paint: double yellow in the middle, white edge lines
		local function stripe(off, color, w)
			local p0, p1 = at(s, off), at(s + SEG, off)
			local pm = (p0 + p1) / 2
			part("Paint", Vector3.new(w, 0.05, (p1 - p0).Magnitude + 0.05), CFrame.lookAt(pm, p1) + Vector3.new(0, 0.07, 0), color, Enum.Material.SmoothPlastic, false)
		end
		stripe(-0.35, YEL, 0.3); stripe(0.35, YEL, 0.3)
		-- the edge line breaks where side streets join (WestMain meets the seafront at its west end)
		local here = at(s + SEG / 2, 0)
		local joint = false
		for _, r in ipairs(TT.ROADS) do
			if r.name ~= "ShoreRoad" then
				for _, e in ipairs({ r.pts[1], r.pts[#r.pts] }) do
					if (Vector3.new(e[1], 0, e[2]) - Vector3.new(here.X, 0, here.Z)).Magnitude < (r.hw + 10) then joint = true end
				end
			end
		end
		stripe(seaSide * (hw - 1), LINE_W, 0.35)
		if not joint then stripe(-seaSide * (hw - 1), LINE_W, 0.35) end
	end
	-- street lamps on the land side, using the town's own lamp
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

	if proto then
		for s = 20, len - 10, 64 do
			local p, look, right = at(s, -seaSide * (hw + 2.5))
			placeLamp(proto, m, p.X, p.Y, p.Z, right * seaSide)
		end
	end
	m.Parent = world
	return len
end
