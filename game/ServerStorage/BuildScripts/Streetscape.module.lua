-- Streetscape: sidewalks, curbs, road paint, lamps and utility poles.
-- Rebuild: require(game.ServerStorage.BuildScripts.Streetscape:Clone())()
return function()
	local SS = game:GetService("ServerStorage")
	local B = require(SS.RBXBuilder:Clone())
	local TL = require(SS.BuildScripts.TownLayout:Clone())
	local M = B.M
	local world = workspace:FindFirstChild("World")
	local old = world:FindFirstChild("Streetscape"); if old then old:Destroy() end
	local root = B.model(world, "Streetscape")
	local walks = B.folder(root, "Sidewalks")
	local paint = B.folder(root, "RoadPaint")
	local lamps = B.folder(root, "Lamps")
	local poles = B.folder(root, "UtilityPoles")

	local rayParams = RaycastParams.new()
	rayParams.FilterType = Enum.RaycastFilterType.Include
	rayParams.FilterDescendantsInstances = { workspace.Terrain }
	local function groundY(p)
		local r = workspace:Raycast(Vector3.new(p.X, p.Y + 30, p.Z), Vector3.new(0, -80, 0), rayParams)
		return r and r.Position.Y or p.Y
	end

	local ROAD = "MainStreet"
	local HW, SW = TL.path("MainStreet").road.hw, 8   -- 20 since the 2026-10-17 widening (two lanes each way)
	local WALK_COL = Color3.fromRGB(138, 138, 136)
	local CURB_COL = Color3.fromRGB(104, 104, 102)

	-- sidewalk runs: {side, s0, s1}
	local runs = {
		{ -1, 282, 380 }, { -1, 404, 572 },
		{ 1, 248, 304 }, { 1, 327, 540 },
	}
	local STEP = 4
	local seg = 0
	for _, run in ipairs(runs) do
		local side, s0, s1 = run[1], run[2], run[3]
		local s = s0
		while s < s1 - 0.01 do
			seg += 1
			-- consecutive pieces overlap at bends: stagger their heights slightly so the
			-- overlapping top faces are never coplanar (that was the corner flicker)
			local zf = (seg % 2) * 0.06 -- big enough to survive depth precision at distance
			local sEnd = math.min(s + STEP, s1)
			local f0, f1 = TL.frame(ROAD, s), TL.frame(ROAD, sEnd)
			local function at(f, off) return f.Position + f.RightVector * side * off end
			-- sidewalk slab (centre of the 8-stud band)
			local a, b = at(f0, HW + SW / 2), at(f1, HW + SW / 2)
			local y = math.max(f0.Position.Y, f1.Position.Y)
			local mid = Vector3.new((a.X + b.X) / 2, y + 0.25 + zf, (a.Z + b.Z) / 2)
			local len = (Vector3.new(b.X, 0, b.Z) - Vector3.new(a.X, 0, a.Z)).Magnitude + 0.5
			local look = CFrame.lookAt(mid, mid + Vector3.new(b.X - a.X, 0, b.Z - a.Z))
			B.part(walks, "Sidewalk", Vector3.new(SW, 0.9, len), look * CFrame.new(0, -0.2, 0), WALK_COL, M.Concrete, { MaterialVariant = "", CastShadow = false })
			-- granite curb on the road edge
			local ca, cb = at(f0, HW + 0.29), at(f1, HW + 0.29)
			local cmid = Vector3.new((ca.X + cb.X) / 2, y + 0.3 + zf, (ca.Z + cb.Z) / 2)
			local clen = (Vector3.new(cb.X, 0, cb.Z) - Vector3.new(ca.X, 0, ca.Z)).Magnitude + 0.4
			B.part(walks, "Curb", Vector3.new(0.7, 0.8, clen), CFrame.lookAt(cmid, cmid + Vector3.new(cb.X - ca.X, 0, cb.Z - ca.Z)), CURB_COL, M.Granite, { CastShadow = false })
			s = sEnd
		end
	end

	-- road paint: worn dashed centre line through town, faded edge lines outside
	local function dashes(roadName, s0, s1, offset, dashLen, gap, width, color, transp)
		local P = TL.path(roadName)
		s1 = math.min(s1, P.length)
		local s = s0
		local rng = Random.new(math.floor(s0 * 7 + offset * 13))
		while s < s1 do
			local f = TL.frame(roadName, s + dashLen / 2)
			local pos = f.Position + f.RightVector * offset
			local gy = groundY(pos)
			local tr = math.clamp((transp or 0.15) + rng:NextNumber(-0.05, 0.25), 0, 0.85)
			local at = Vector3.new(pos.X, gy + 0.07, pos.Z)
			B.part(paint, "Paint", Vector3.new(width, 0.05, dashLen), CFrame.lookAt(at, at + f.LookVector), color, M.SmoothPlastic, B.merge(B.DETAIL, { Transparency = tr }))
			s += dashLen + gap
		end
	end
	local WHITE = Color3.fromRGB(196, 194, 186)
	local YELLOW = Color3.fromRGB(196, 168, 92)
	-- main street: double yellow through downtown, dashed white elsewhere
	local P = TL.path(ROAD)
	dashes(ROAD, 250, 574, -0.35, 3.98, 0.02, 0.3, YELLOW, 0.2)
	dashes(ROAD, 250, 574, 0.35, 3.98, 0.02, 0.3, YELLOW, 0.2)
	dashes(ROAD, 156, 244, 0, 5, 9, 0.35, WHITE, 0.25)
	-- one wide lane each way (the user asked for two lanes, not four): worn solid edge lines out of town only
	for _, side in ipairs({ -1, 1 }) do
		dashes(ROAD, 156, 246, side * (HW - 1.2), 7.98, 0.02, 0.3, WHITE, 0.35)
	end
	for _, rn in ipairs({ "HillRoad", "Crescent" }) do
		local road = TL.path(rn).road
		local stop = rn == "Crescent" and 26 or 8          -- the Crescent ends on Main Street: stop the paint at its kerb
		dashes(rn, 26, TL.path(rn).length - stop, 0, 4, 10, 0.3, WHITE, 0.4)
		-- solid edge lines follow the road's taper
		for _, side in ipairs({ -1, 1 }) do
			local s, len = 26, TL.path(rn).length - stop
			while s < len do
				local hw = TL.TT.hwAt(road, s)
				dashes(rn, s, math.min(s + 8, len), side * (hw - 1.2), 7.98, 0.02, 0.28, WHITE, 0.45)
				s += 8
			end
		end
	end

	-- crosswalks (zebra) across Main Street at s
	local function crosswalk(s)
		local f = TL.frame(ROAD, s)
		for i = -math.floor((HW - 1.5) / 2.4), math.floor((HW - 1.5) / 2.4) do
			local pos = f.Position + f.RightVector * (i * 2.4)
			local gy = groundY(pos)
			B.part(paint, "Crosswalk", Vector3.new(1.3, 0.05, 7), CFrame.lookAt(Vector3.new(pos.X, gy + 0.07, pos.Z), Vector3.new(pos.X, gy + 0.07, pos.Z) + f.LookVector), WHITE, M.SmoothPlastic, B.merge(B.DETAIL, { Transparency = 0.25 }))
		end
	end
	crosswalk(372); crosswalk(418); crosswalk(470)

	-- street lamps: Victorian cast-iron lantern posts (fluted plinth + column, scrolled bracket, hexagonal lantern)
	local IRON = Color3.fromRGB(26, 32, 28)
	local WARM = Color3.fromRGB(255, 196, 132)
	local LAMP_LIFT = 9.1      -- 2026-10-19: lantern ~20 studs up = a 4-4.5 m heritage post at our 1.65x car/road scale (was 4.8 on 2026-10-18)
	local function lamp(cf)
		local m = B.model(lamps, "StreetLamp")
		local function C(n, d, h, y, props)
			return B.cyl(m, n, d, h, cf * CFrame.new(0, y, 0), IRON, M.Metal, props)
		end
		-- octagonal plinth with mouldings
		B.part(m, "Plinth", Vector3.new(1.5, 2.2, 1.5), cf * CFrame.new(0, 1.1, 0), IRON, M.Metal)
		B.part(m, "Plinth45", Vector3.new(1.5, 2.2, 1.5), cf * CFrame.new(0, 1.1, 0) * CFrame.Angles(0, math.rad(45), 0), IRON, M.Metal)
		C("PlinthCap", 1.9, 0.3, 2.35, B.DETAIL)
		C("PlinthFoot", 2.0, 0.3, 0.15, B.DETAIL)
		-- tapered fluted column
		C("Column", 0.56, 8.6 + LAMP_LIFT, 6.8 + LAMP_LIFT / 2)
		for k = 0, 7 do
			local ang = k * math.pi / 4
			B.part(m, "Flute", Vector3.new(0.12, 7.6 + LAMP_LIFT, 0.12), cf * CFrame.new(math.cos(ang) * 0.29, 6.6 + LAMP_LIFT / 2, math.sin(ang) * 0.29), IRON, M.Metal, B.DETAIL)
		end
		C("Collar", 0.8, 0.35, 11.2 + LAMP_LIFT, B.DETAIL)
		C("Collar2", 0.65, 0.2, 2.75, B.DETAIL)
		-- scrolled bracket arm reaching over the pavement edge
		local arm = cf * CFrame.new(0, 11.6 + LAMP_LIFT, 0)
		B.part(m, "Arm", Vector3.new(0.22, 0.22, 2.6), arm * CFrame.new(0, 0.3, -1.3), IRON, M.Metal, B.DETAIL)
		B.part(m, "ArmBrace", Vector3.new(0.14, 0.14, 2.0), arm * CFrame.new(0, -0.35, -0.85) * CFrame.Angles(math.rad(-28), 0, 0), IRON, M.Metal, B.DETAIL)
		B.cylX(m, "Scroll", 0.8, 0.14, arm * CFrame.new(0, -0.1, -1.7) * CFrame.Angles(0, math.pi / 2, 0), IRON, M.Metal, B.DETAIL)
		-- hexagonal lantern hanging from the arm
		local LC = arm * CFrame.new(0, -0.7, -2.6)
		B.part(m, "Hanger", Vector3.new(0.1, 0.7, 0.1), arm * CFrame.new(0, -0.05, -2.6), IRON, M.Metal, B.DETAIL)
		B.cyl(m, "LanternCap", 1.5, 0.35, LC * CFrame.new(0, 0.95, 0), IRON, M.Metal, B.DETAIL)
		B.cyl(m, "LanternCrown", 0.7, 0.4, LC * CFrame.new(0, 1.3, 0), IRON, M.Metal, B.DETAIL)
		B.ball(m, "Finial", 0.3, LC * CFrame.new(0, 1.6, 0), IRON, M.Metal, B.DETAIL)
		B.cyl(m, "LanternBase", 0.9, 0.25, LC * CFrame.new(0, -0.95, 0), IRON, M.Metal, B.DETAIL)
		for k = 0, 5 do
			local ang = k * math.pi / 3
			B.part(m, "LanternRib", Vector3.new(0.07, 1.8, 0.07), LC * CFrame.new(math.cos(ang) * 0.55, 0, math.sin(ang) * 0.55), IRON, M.Metal, B.DETAIL)
			B.glass(m, "LanternGlass", Vector3.new(0.6, 1.7, 0.05), LC * CFrame.Angles(0, -ang - math.pi / 2 - math.pi / 6, 0) * CFrame.new(0, 0, -0.48) * CFrame.Angles(math.rad(-6), 0, 0), Color3.fromRGB(255, 232, 196), 0.45)
		end
		local mantle = B.ball(m, "Mantle", 0.45, LC * CFrame.new(0, -0.1, 0), WARM, M.Neon, B.DETAIL)
		B.tag(mantle, "NightLight")
		B.spotLight(mantle, Enum.NormalId.Bottom, WARM, 3.4, 52, 130, true)
		B.pointLight(mantle, WARM, 1.2, 18)
		return m
	end
	for _, run in ipairs(runs) do
		local side, s0, s1 = run[1], run[2], run[3]
		local s = s0 + 10 + (side > 0 and 18 or 0)
		while s < s1 - 6 do
			local f = TL.frame(ROAD, s)
			local pos = f.Position + f.RightVector * side * (HW + 1.6)
			pos = Vector3.new(pos.X, f.Position.Y + 0.55, pos.Z)
			-- arm points over the road
			lamp(CFrame.lookAt(pos, pos - f.RightVector * side))
			s += 44
		end
	end

	-- wooden utility poles with sagging lines along the out-of-town roads
	local WOOD = Color3.fromRGB(74, 62, 50)
	local function pole(pos, dir)
		local m = B.model(poles, "UtilityPole")
		local gy = groundY(pos)
		local cf = CFrame.lookAt(Vector3.new(pos.X, gy, pos.Z), Vector3.new(pos.X, gy, pos.Z) + dir)
			* CFrame.Angles(math.rad(Random.new(math.floor(pos.X)):NextNumber(-1.5, 1.5)), 0, 0)
		B.cyl(m, "Pole", 0.9, 26, cf * CFrame.new(0, 12, 0), WOOD, M.Wood)
		B.part(m, "CrossArm", Vector3.new(7, 0.45, 0.45), cf * CFrame.new(0, 23.5, 0), WOOD, M.Wood, B.DETAIL)
		local atts = {}
		for i, x in ipairs({ -3, -1.2, 1.2, 3 }) do
			local ins = B.cyl(m, "Insulator", 0.3, 0.5, cf * CFrame.new(x, 23.95, 0), Color3.fromRGB(70, 88, 84), M.Glass, B.DETAIL)
			local a = Instance.new("Attachment"); a.Name = "Wire" .. i; a.Parent = m:FindFirstChild("Pole"); a.WorldPosition = (cf * CFrame.new(x, 24.2, 0)).Position
			atts[i] = a
		end
		-- transformer can on some poles
		if math.floor(pos.X + pos.Z) % 3 == 0 then
			B.cyl(m, "Transformer", 1.5, 2.4, cf * CFrame.new(0, 19.5, 0.95), Color3.fromRGB(96, 100, 102), M.Metal, B.DETAIL)
		end
		return atts
	end
	local function wire(a0, a1)
		local beam = Instance.new("Beam")
		beam.Attachment0 = a0; beam.Attachment1 = a1
		beam.Width0 = 0.08; beam.Width1 = 0.08
		beam.Color = ColorSequence.new(Color3.fromRGB(20, 20, 22))
		beam.LightInfluence = 1
		beam.FaceCamera = true
		beam.Segments = 10
		beam.CurveSize0 = -2.2; beam.CurveSize1 = 2.2
		beam.Parent = a0.Parent
	end
	local function poleLine(roadName, s0, s1, side, spacing)
		local prev
		local s = s0
		while s <= s1 do
			local f = TL.frame(roadName, s)
			local hw = TL.path(roadName).road.hw
			local pos = f.Position + f.RightVector * side * (hw + 6)
			local atts = pole(pos, f.RightVector)
			if prev then for i = 1, 4 do wire(prev[i], atts[i]) end end
			prev = atts
			s += spacing
		end
	end
	-- (utility poles removed: compact map keeps only what's needed)
	require(game:GetService("ServerStorage").PaintFix:Clone()).run({ workspace.World:FindFirstChild("Streetscape") })   -- no overlapping road paint
	return root
end
