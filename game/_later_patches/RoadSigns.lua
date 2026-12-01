-- BuildScripts.RoadSigns (2026-10-21, user: "more signs on the highway and high signs like GTA 6 showcasing landmarks"):
-- overhead gantries across the highway and Main Street (galvanised truss on two posts, green panels with a white
-- inset rule, white lettering and plain arrows; each side of a gantry speaks to the traffic coming at it) and
-- kerbside guide signs at the side-road mouths. Positions are road arc lengths (TownLayout), so they follow the roads.
-- Run: require(game.ServerStorage.BuildScripts.RoadSigns:Clone())()
local GREEN = Color3.fromRGB(16, 82, 52)
local STEEL = Color3.fromRGB(128, 132, 134)
local WHITE = Color3.fromRGB(240, 242, 238)
local FONT = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Bold)
local FONT2 = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.SemiBold)

-- road, s, panels facing traffic going +s ({title, sub, arrow}), panels facing traffic going -s
local GANTRIES = {
	{ "Highway", 70, { { "WEST END", "Highway West", "\u{2191}" } }, { { "DOWNTOWN", "Trench Cafe  \u{00B7}  Bank", "\u{2191}" }, { "VELLANO", "Motors", "\u{2197}" } } },
	{ "Highway", 880, { { "WEST END", "Next exit", "\u{2197}" } }, { { "TRENCH COUNTY", "Downtown  \u{00B7}  Market Row", "\u{2191}" } } },
	{ "MainStreet", 150, { { "DOWNTOWN", "Trench Cafe  \u{00B7}  Liberty Arms", "\u{2191}" }, { "HILL ROAD", "Residential", "\u{2196}" } }, { { "VELLANO", "Motors", "\u{2191}" }, { "HIGHWAY", "West End", "\u{2191}" } } },
	{ "MainStreet", 640, { { "MARKET ROW", "MONARCH  \u{00B7}  AUREUM", "\u{2191}" }, { "MERIDIAN", "Fuel", "\u{2197}" } }, { { "DOWNTOWN", "Trench Cafe  \u{00B7}  Bank", "\u{2191}" } } },
	{ "NorthHighwayW", 460, { { "WEST END", "Seafront  \u{00B7}  Broad St", "\u{2191}" } }, { { "TRENCH COUNTY", "Hill Road  \u{00B7}  Downtown", "\u{2191}" } } },
}
-- kerbside guide signs: road, s, side (+1 right of +s, -1 left), facing (+1 = for traffic going +s), title, sub, arrow
local GUIDES = {
	{ "HillRoad", 26, 1, 1, "HILL ROAD", "Homes", "\u{2191}" },
	{ "Crescent", 22, 1, 1, "THE CRESCENT", "Homes", "\u{2191}" },
	{ "NewTownAvenue", 30, 1, 1, "HALLORAN GARAGE", "Repairs  \u{00B7}  Respray", "\u{2191}" },
	{ "MarketRow", 26, 1, 1, "MONARCH", "Casino", "\u{2191}" },
	{ "Northgate", 78, 1, 1, "NEW TOWN", "MERIDIAN  \u{00B7}  Market Row", "\u{2191}" },
	-- 2026-10-21 the north shore roads
	{ "NorthLink", 25, 1, 1, "NORTH SHORE", "Coast road  \u{00B7}  Beach", "\u{2191}" },
	{ "NorthHighway", 70, 1, 1, "WEST END", "Coast road  \u{00B7}  Ridgeway", "\u{2191}" },
	{ "NorthHighway", 110, -1, -1, "HILL ROAD", "Homes  \u{00B7}  Downtown", "\u{2191}" },
	{ "NorthHighwayW", 60, -1, -1, "RIDGEWAY", "Highway  \u{00B7}  Downtown", "\u{2191}" },
	{ "NorthHighwayW", 860, 1, 1, "WEST END", "Seafront  \u{00B7}  Broad St", "\u{2191}" },
	{ "Ridgeway", 510, -1, -1, "NORTH SHORE", "Coast road", "\u{2191}" },
	{ "BroadLink", 310, -1, -1, "NORTH SHORE", "Coast road  \u{00B7}  Lookout", "\u{2191}" },
	{ "Highway", 140, 1, 1, "RIDGEWAY", "North Shore", "\u{2197}" },
	{ "Highway", 280, -1, -1, "RIDGEWAY", "North Shore", "\u{2196}" },
}

return function()
	local TL = require(game.ServerStorage.BuildScripts.TownLayout:Clone())
	local TT = TL.TT or require(game.ServerStorage.BuildScripts.TownTerrain:Clone())
	local world = workspace.World
	local old = world:FindFirstChild("RoadSigns"); if old then old:Destroy() end
	local root = Instance.new("Model"); root.Name = "RoadSigns"
	local rp = RaycastParams.new(); rp.FilterType = Enum.RaycastFilterType.Include; rp.FilterDescendantsInstances = { workspace.Terrain }
	local function ground(p)
		local hit = workspace:Raycast(p + Vector3.new(0, 80, 0), Vector3.new(0, -200, 0), rp)
		return hit and hit.Position.Y or p.Y
	end
	local function part(parent, name, size, cf, color, mat)
		local p = Instance.new("Part"); p.Name = name; p.Anchored = true; p.Size = size; p.CFrame = cf
		p.Color = color; p.Material = mat or Enum.Material.Metal; p.TopSurface = Enum.SurfaceType.Smooth; p.BottomSurface = Enum.SurfaceType.Smooth
		p.Parent = parent
		return p
	end
	local function hwOf(name, s)
		for _, r in ipairs(TT.ROADS) do if r.name == name then return TT.hwAt(r, s), (r.sw or 0) end end
		return 18, 0
	end
	-- one green panel facing -Z of cf (its Front face), lettering on a SurfaceGui
	local function panel(parent, cf, w, h, title, sub, arrow)
		local p = part(parent, "SignPanel", Vector3.new(w, h, 0.4), cf, GREEN, Enum.Material.SmoothPlastic)
		local g = Instance.new("SurfaceGui"); g.Face = Enum.NormalId.Front; g.PixelsPerStud = 40; g.LightInfluence = 0.35
		g.Brightness = 1.2; g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud; g.Parent = p
		local rule = Instance.new("Frame"); rule.BackgroundTransparency = 1; rule.Position = UDim2.fromOffset(14, 14); rule.Size = UDim2.new(1, -28, 1, -28); rule.Parent = g
		local st = Instance.new("UIStroke"); st.Color = WHITE; st.Thickness = 5; st.Parent = rule
		local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, 18); c.Parent = rule
		local function t(text, font, y, hgt, scale)
			local l = Instance.new("TextLabel"); l.BackgroundTransparency = 1; l.Text = text; l.FontFace = font; l.TextColor3 = WHITE
			l.TextScaled = true; l.Position = UDim2.new(0.06, 0, y, 0); l.Size = UDim2.new(scale or 0.7, 0, hgt, 0)
			l.TextXAlignment = Enum.TextXAlignment.Left; l.Parent = g
			return l
		end
		t(title, FONT, 0.16, 0.42)
		t(sub, FONT2, 0.6, 0.24)
		local a = Instance.new("TextLabel"); a.BackgroundTransparency = 1; a.Text = arrow or ""; a.FontFace = FONT; a.TextColor3 = WHITE
		a.TextScaled = true; a.AnchorPoint = Vector2.new(1, 0.5); a.Position = UDim2.new(0.95, 0, 0.5, 0); a.Size = UDim2.new(0.2, 0, 0.72, 0); a.Parent = g
		return p
	end
	-- 2026-10-21: posts must stand clear of every road's asphalt + 2 (a gantry post stood in Northgate's mouth, the
	-- guide signs' inner post half a stud inside the road edge): a sign that would land in a road slides along its own
	local corridor = {}
	for _, r in ipairs(TT.ROADS) do
		local pts, sa = TT.sampleSpline(r.pts, 2), 0
		for k, v in ipairs(pts) do
			if k > 1 then sa += (v - pts[k - 1]).Magnitude end
			if not r.keep or (sa >= r.keep[1] and sa <= r.keep[2]) then table.insert(corridor, { v, TT.hwAt(r, sa) + 2 }) end
		end
	end
	local function blocked(p)
		local q = Vector2.new(p.X, p.Z)
		for _, e in ipairs(corridor) do if (e[1] - q).Magnitude < e[2] then return true end end
		return false
	end
	local function clearS(name, s, offsets)
		for k = 0, 24 do
			local sk = s + (k % 2 == 0 and 1 or -1) * math.floor((k + 1) / 2) * 6
			local f = TL.frame(name, sk)
			local look = Vector3.new(f.LookVector.X, 0, f.LookVector.Z).Unit
			local right = Vector3.new(-look.Z, 0, look.X)
			local ok = true
			for _, o in ipairs(offsets(sk)) do if blocked(Vector3.new(f.X, 0, f.Z) + right * o) then ok = false break end end
			if ok then return sk end
		end
		return s
	end
	-- overhead gantries
	for i, gdef in ipairs(GANTRIES) do
		local name, s = gdef[1], gdef[2]
		s = clearS(name, s, function(sk) local hw, sw = hwOf(name, sk); local span = 2 * (hw + sw) + 6; return { -span / 2, span / 2 } end)
		local f = TL.frame(name, s)
		local hw, sw = hwOf(name, s)
		local look = Vector3.new(f.LookVector.X, 0, f.LookVector.Z).Unit
		local right = Vector3.new(-look.Z, 0, look.X)
		local c = Vector3.new(f.X, f.Y, f.Z)
		local m = Instance.new("Model"); m.Name = "Gantry_" .. name .. "_" .. s; m.Parent = root
		local span = 2 * (hw + sw) + 6
		local clear = 19
		local beamY = ground(c) + clear + 2.6
		local yaw = CFrame.lookAt(c, c + look)   -- -Z along +s
		for _, side in ipairs({ -1, 1 }) do
			local base = c + right * side * span / 2
			local gy = ground(base)
			local postH = beamY + 2.2 - gy
			part(m, "Post", Vector3.new(1.6, postH, 1.6), CFrame.new(base.X, gy + postH / 2, base.Z), STEEL)
			part(m, "Footing", Vector3.new(3, 1.2, 3), CFrame.new(base.X, gy + 0.3, base.Z), Color3.fromRGB(150, 148, 142), Enum.Material.Concrete)
		end
		-- the truss: two chords and diagonals
		local mid = (yaw - yaw.Position) + Vector3.new(c.X, beamY, c.Z)
		for _, dy in ipairs({ -1.8, 1.8 }) do
			part(m, "Chord", Vector3.new(span + 1.6, 0.5, 0.5), mid * CFrame.new(0, dy, 0), STEEL)
		end
		local k = 0
		for x = -span / 2 + 2, span / 2 - 2, 3.2 do
			k += 1
			local d = part(m, "Lattice", Vector3.new(0.25, 4.3, 0.25), mid * CFrame.new(x, 0, 0) * CFrame.Angles(0, 0, (k % 2 == 0) and 0.7 or -0.7), STEEL)
		end
		-- panels: one row facing traffic going +s (their front looks toward -s), one facing the other way
		local function row(list, facing)
			local n = #list
			if n == 0 then return end
			local w = math.min(26, (span - 4) / n - 2)
			for j, pdef in ipairs(list) do
				local x = (j - (n + 1) / 2) * (w + 2) * facing
				local cf = mid * CFrame.new(x, 0, 0.9 * facing)
				if facing == 1 then cf = cf * CFrame.Angles(0, math.pi, 0) end
				panel(m, cf, w, 8, pdef[1], pdef[2], pdef[3])
			end
		end
		row(gdef[3], 1)
		row(gdef[4], -1)
	end
	-- kerbside guide signs
	for _, gd in ipairs(GUIDES) do
		local name, s, side, facing = gd[1], gd[2], gd[3], gd[4]
		s = clearS(name, s, function(sk) local hw, sw = hwOf(name, sk); local b = side * (hw + sw + 6.5); return { b - 3.6, b + 3.6 } end)
		local f = TL.frame(name, s)
		local hw, sw = hwOf(name, s)
		local look = Vector3.new(f.LookVector.X, 0, f.LookVector.Z).Unit
		local right = Vector3.new(-look.Z, 0, look.X)
		local base = Vector3.new(f.X, f.Y, f.Z) + right * side * (hw + sw + 6.5)
		local gy = ground(base)
		local m = Instance.new("Model"); m.Name = "Guide_" .. name; m.Parent = root
		for _, o in ipairs({ -3.6, 3.6 }) do
			local pb = base + right * o * 0 + look:Cross(Vector3.yAxis) * 0 + (CFrame.lookAt(base, base - look * facing).RightVector * o)
			part(m, "Post", Vector3.new(0.5, 12, 0.5), CFrame.new(pb.X, gy + 6, pb.Z), STEEL)
		end
		local cf = CFrame.lookAt(Vector3.new(base.X, gy + 9.5, base.Z), Vector3.new(base.X, gy + 9.5, base.Z) - look * facing)
		-- the panel's Front (-Z) must face the oncoming driver: lookAt points -Z toward -look*facing, i.e. at them
		panel(m, cf, 11, 4.6, gd[5], gd[6], gd[7])
	end
	root.Parent = world
	return #GANTRIES, #GUIDES
end
