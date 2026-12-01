-- TrenchCafe (2026-10-17): the small single-storey brick cafe modelled in Blender
-- (rbxfun-assets/blender/cafe.py = shell, pc.py = PC station, props.py = tables/chairs/stools/lights).
-- Meshes live in ServerStorage.CafeAssets {Shell, PC, Props}; each MeshPart has a "Local" CFrame in its Blender frame
-- mapped to Roblox as X = -blender x, Y = blender z (up), Z = blender y (into the lot / toward the monitor).
-- Tiling PBR sets come from rbxfun-assets/textures (texgen.py), uploaded as Images; UVs are world-space box maps.
-- Builds World.InternetCafe (name kept for scripts) with the same contracts as before:
--   PCStations.Station_N { InteractPoint, Screen, Monitor, ChairN/ChairSeat }, Spawns, Shell.MarketFacade ("Candles")
-- The previous (modern pavilion) cafe is kept in ServerStorage.Backup_2026_10_17_OldCafe; its builder is BuildScripts.InternetCafe.
-- Rebuild: require(game.ServerStorage.BuildScripts.TrenchCafe:Clone())()
return function()
	local SS = game:GetService("ServerStorage")
	local B = require(SS.RBXBuilder:Clone())
	local TL = require(SS.BuildScripts.TownLayout:Clone())
	local lib = SS.CafeAssets
	local world = workspace.World
	local MAT = Enum.Material

	local TEX = {
		brick = { c = 138538062675166, n = 97160404089601, r = 89918654288469 },
		brushed = { c = 129071540015215, n = 78829155882455, r = 94017449987286 },
		canvas = { c = 89961284995086, n = 77916950073610, r = 135094181821786 },
		felt = { c = 126688463502783, n = 74445618309389, r = 113935763841379 },
		marble = { c = 102492744464400, n = 126768612893295, r = 128115524519328 },
		oak = { c = 117778179681052, n = 138945372119716, r = 104482934023334 },
		paint = { c = 79810921315902, n = 72738841850652, r = 72214709716618 },
		plaster = { c = 126162574019659, n = 117876844100582, r = 92458848366497 },
		stone = { c = 126633859509667, n = 115366578033229, r = 124357251916875 },
		walnut = { c = 122709914593976, n = 129394055644136, r = 125186477398631 },
	}
	local METAL = { [1] = "rbxassetid://118176345028215", [0.6] = "rbxassetid://98164137543916" }
	-- group -> look: tex set, linear tint (as exported from Blender), metalness, Roblox material, extras
	local LOOK = {
		-- shell
		Brick = { "brick", { 1, 1, 1 }, 0, MAT.Brick }, Stone = { "stone", { 1, 1, 1 }, 0, MAT.Limestone },
		Joinery = { "paint", { 0.055, 0.12, 0.085 }, 0, MAT.Wood }, Sash = { "paint", { 0.78, 0.74, 0.64 }, 0, MAT.Wood },
		Glass = { nil, { 0.05, 0.06, 0.065 }, 0, MAT.Glass, glass = 0.62 },
		Iron = { "brushed", { 0.035, 0.035, 0.038 }, 0.6, MAT.Metal }, Brass = { "brushed", { 0.75, 0.55, 0.26 }, 1, MAT.Metal },
		Chrome = { "brushed", { 0.8, 0.8, 0.82 }, 1, MAT.Metal }, Canvas = { "canvas", { 0.07, 0.16, 0.11 }, 0, MAT.Fabric },
		Felt = { "felt", { 1, 1, 1 }, 0, MAT.Asphalt }, Oak = { "oak", { 1, 1, 1 }, 0, MAT.WoodPlanks },
		Beam = { "oak", { 0.45, 0.36, 0.3 }, 0, MAT.Wood }, Plaster = { "plaster", { 1, 1, 1 }, 0, MAT.Plaster },
		Marble = { "marble", { 1, 1, 1 }, 0, MAT.Marble }, Board = { nil, { 0.02, 0.022, 0.022 }, 0, MAT.Slate },
		Clay = { "stone", { 0.85, 0.45, 0.3 }, 0, MAT.Brick }, Pastry = { "stone", { 1.0, 0.62, 0.3 }, 0, MAT.SmoothPlastic },
		-- PC station
		Wood = { "walnut", { 1, 1, 1 }, 0, MAT.Wood }, Plastic = { nil, { 0.018, 0.018, 0.02 }, 0, MAT.SmoothPlastic },
		Shell = { nil, { 0.05, 0.05, 0.055 }, 0, MAT.SmoothPlastic }, Keys = { nil, { 0.03, 0.03, 0.032 }, 0, MAT.SmoothPlastic },
		Alu = { "brushed", { 0.16, 0.165, 0.175 }, 1, MAT.Metal }, Cloth = { "canvas", { 0.03, 0.032, 0.035 }, 0, MAT.Fabric },
		Ceramic = { nil, { 0.5, 0.48, 0.45 }, 0, MAT.SmoothPlastic, refl = 0.04 }, Coffee = { nil, { 0.06, 0.03, 0.015 }, 0, MAT.SmoothPlastic },
		Paper = { nil, { 0.42, 0.4, 0.34 }, 0, MAT.SmoothPlastic }, Cable = { nil, { 0.012, 0.012, 0.012 }, 0, MAT.Rubber },
		ChairFabric = { "canvas", { 0.06, 0.062, 0.066 }, 0, MAT.Fabric }, ChairFrame = { nil, { 0.02, 0.02, 0.022 }, 0, MAT.SmoothPlastic },
		ChairMetal = { "brushed", { 0.2, 0.2, 0.21 }, 1, MAT.Metal },
		-- props
		TableTop = { "marble", { 0.95, 0.94, 0.92 }, 0, MAT.Marble }, TableIron = { "brushed", { 0.03, 0.03, 0.032 }, 0.6, MAT.Metal },
		TableBrass = { "brushed", { 0.75, 0.55, 0.26 }, 1, MAT.Metal }, BentWood = { "walnut", { 0.55, 0.45, 0.4 }, 0, MAT.Wood },
		BentCane = { "canvas", { 0.55, 0.42, 0.26 }, 0, MAT.Fabric }, StoolWood = { "walnut", { 0.7, 0.6, 0.55 }, 0, MAT.Wood },
		StoolIron = { "brushed", { 0.03, 0.03, 0.032 }, 0.6, MAT.Metal }, StoolLeather = { "canvas", { 0.09, 0.05, 0.03 }, 0, MAT.Leather },
		PendShade = { "paint", { 0.05, 0.11, 0.08 }, 0, MAT.Metal }, PendInner = { nil, { 0.85, 0.83, 0.78 }, 0, MAT.SmoothPlastic },
		PendBrass = { "brushed", { 0.75, 0.55, 0.26 }, 1, MAT.Metal }, PendBulb = { nil, { 1, 0.8, 0.55 }, 0, MAT.Neon, neon = true },
		SconceBrass = { "brushed", { 0.75, 0.55, 0.26 }, 1, MAT.Metal }, SconceGlass = { nil, { 0.95, 0.9, 0.8 }, 0, MAT.Glass, glass = 0.35 },
		SconceBulb = { nil, { 1, 0.8, 0.55 }, 0, MAT.Neon, neon = true },
	}
	local function srgb(t) return Color3.new(t[1] ^ (1 / 2.2), t[2] ^ (1 / 2.2), t[3] ^ (1 / 2.2)) end
	local WARM = Color3.fromRGB(255, 196, 132)

	-- clone one template MeshPart into place with its look
	local function place(tpl, parent, frame, collide)
		local p = tpl:Clone()
		p.CFrame = frame * p:GetAttribute("Local")
		p:SetAttribute("Local", nil)
		p.Anchored = true
		p.CanCollide = collide == true
		p.CanTouch = false
		p.CanQuery = collide == true or p:GetAttribute("Breakable") == true   -- window panes (WindowGlass) take bullets
		local look = LOOK[p.Name]
		if look then
			local tex, tint, metal, mat = look[1], look[2], look[3], look[4]
			p.Material = mat
			if tex then
				local sa = Instance.new("SurfaceAppearance")
				sa.ColorMap = "rbxassetid://" .. TEX[tex].c
				sa.NormalMap = "rbxassetid://" .. TEX[tex].n
				sa.RoughnessMap = "rbxassetid://" .. TEX[tex].r
				if metal > 0 then sa.MetalnessMap = METAL[metal] end
				sa.Color = srgb(tint)
				sa.Parent = p
				p.Color = srgb(tint)
			else
				p.Color = look.neon and WARM or srgb(tint)
			end
			if look.glass then p.Transparency = look.glass; p.CastShadow = false end
			if look.refl then p.Reflectance = look.refl end
			if look.neon then p.CastShadow = false end
		end
		p.Parent = parent
		return p
	end

	-- ---------------------------------------------------------------- site
	local old = world:FindFirstChild("InternetCafe")
	local spawnTpl
	if old then
		local sp = old:FindFirstChild("Spawns")
		spawnTpl = sp and sp:FindFirstChildOfClass("SpawnLocation")
		spawnTpl = spawnTpl and spawnTpl:Clone()
		if not SS:FindFirstChild("Backup_2026_10_17_OldCafe") then
			local bk = Instance.new("Folder"); bk.Name = "Backup_2026_10_17_OldCafe"; bk.Parent = SS
			old:Clone().Parent = bk
		end
		old:Destroy()
	end
	local BASE = -0.05
	local lot = TL.lot("MainStreet", 438, -1, 28.6 + 5, 0)   -- 5-stud forecourt in front of the shopfront, under the awning
	local frame = lot * CFrame.new(0, BASE, 0)
	local function LP(x, y, z) return Vector3.new(-x, z, y) end                     -- blender -> lot-local
	local function W(x, y, z) return frame * CFrame.new(LP(x, y, z)) end            -- blender point -> world CFrame (lot-aligned)
	local function facing(x, y, z, F)                                                -- frame whose +Z points along blender dir F
		local p = LP(x, y, z)
		local f = LP(F[1], F[2], 0)
		return frame * CFrame.lookAt(p, p - f)
	end
	local DIRS = { ["-x"] = { -1, 0 }, ["+x"] = { 1, 0 }, ["-y"] = { 0, -1 }, ["+y"] = { 0, 1 } }

	local cafe = B.model(world, "InternetCafe")
	local shell = B.model(cafe, "Shell")
	local interior = B.model(cafe, "Interior")
	local terrace = B.model(cafe, "Terrace")
	for _, t in ipairs(lib.Shell:GetChildren()) do place(t, shell, frame, false) end

	-- invisible colliders (exported from cafe.py) + the back door leaf
	local COLLIDERS = {
		{ -22, 0, 0, -18.6, 1.2, 19 }, { 18.6, 0, 0, 22, 1.2, 19 }, { -22, 0, 0, -20.8, 34, 19 }, { 20.8, 0, 0, 22, 34, 19 },
		{ -22, 32.8, 0, 14, 34, 19 }, { 18, 32.8, 0, 22, 34, 19 }, { 14, 32.8, 9.6, 18, 34, 19 }, { 14, 32.8, 0, 18, 34, 9.6 },
		{ -18.6, 0, 12.6, 18.6, 1.2, 19 }, { -18.6, -0.3, 0, 2.4, 0.6, 12.6 }, { 10.6, -0.3, 0, 18.6, 0.6, 12.6 },
		{ 2.35, 0.6, 0, 2.85, 4, 10.8 }, { 10.15, 0.6, 0, 10.65, 4, 10.8 }, { -22, -0.4, 0, 22, 34, 1 }, { 5.25, 21.2, 0, 17.75, 24.2, 4.6 },
		{ -22, 0, 14.6, 22, 34, 15.4 },
	}
	local cols = B.folder(cafe, "Colliders")
	for _, c in ipairs(COLLIDERS) do
		local size = Vector3.new(c[4] - c[1], c[6] - c[3], c[5] - c[2])
		B.part(cols, "Collider", size, W((c[1] + c[4]) / 2, (c[2] + c[5]) / 2, (c[3] + c[6]) / 2), Color3.new(), MAT.SmoothPlastic,
			{ Transparency = 1, CanCollide = true, CanQuery = true, CanTouch = false, CastShadow = false })
	end

	-- ---------------------------------------------------------------- signs + market board
	local GOLD = Color3.fromRGB(214, 172, 96)
	local sign = B.part(shell, "FasciaSign", Vector3.new(30, 2.0, 0.05), W(0, -0.68, 13.92), Color3.new(), MAT.SmoothPlastic, B.merge(B.DETAIL, { Transparency = 1 }))
	do
		local g = Instance.new("SurfaceGui")
		g.Face = Enum.NormalId.Front; g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud; g.PixelsPerStud = 50
		g.LightInfluence = 0.35; g.Brightness = 1.15; g.Parent = sign
		local t = Instance.new("TextLabel")
		t.BackgroundTransparency = 1; t.Size = UDim2.fromScale(1, 0.86); t.Position = UDim2.fromScale(0, 0.07)
		t.Text = "TRENCH  CAFE"; t.TextScaled = true; t.TextColor3 = Color3.new(1, 1, 1)
		t.FontFace = Font.new("rbxasset://fonts/families/Merriweather.json", Enum.FontWeight.Bold)
		t.Parent = g
		local grad = Instance.new("UIGradient"); grad.Rotation = 90
		grad.Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(240, 210, 140)), ColorSequenceKeypoint.new(0.55, GOLD), ColorSequenceKeypoint.new(1, Color3.fromRGB(150, 108, 52)) })
		grad.Parent = t
		local st = Instance.new("UIStroke"); st.Color = Color3.fromRGB(28, 20, 10); st.Thickness = 2.5; st.Transparency = 0.15; st.Parent = t
	end
	local menu = B.part(interior, "MenuBoard", Vector3.new(9.6, 2.6, 0.05), W(13, 32.47 - 0.05, 12.1), Color3.new(), MAT.SmoothPlastic, B.merge(B.DETAIL, { Transparency = 1 }))
	do
		local g = Instance.new("SurfaceGui")
		g.Face = Enum.NormalId.Front; g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud; g.PixelsPerStud = 40
		g.LightInfluence = 0.6; g.Parent = menu
		local items = { { "ESPRESSO", "2.50" }, { "FLAT WHITE", "3.80" }, { "COLD BREW", "4.20" }, { "DEGEN SHOT", "6.90" } }
		for i, it in ipairs(items) do
			local col = (i - 1) % 2
			local row = math.floor((i - 1) / 2)
			for k, txt in ipairs(it) do
				local t = Instance.new("TextLabel")
				t.BackgroundTransparency = 1
				t.Size = UDim2.fromScale(k == 1 and 0.3 or 0.12, 0.3)
				t.Position = UDim2.fromScale(0.05 + col * 0.48 + (k == 1 and 0 or 0.3), 0.14 + row * 0.42)
				t.Text = txt; t.TextScaled = true; t.Font = Enum.Font.Kalam
				t.TextColor3 = Color3.fromRGB(224, 222, 210); t.TextXAlignment = k == 1 and Enum.TextXAlignment.Left or Enum.TextXAlignment.Right
				t.Parent = g
			end
		end
	end
	local facade = B.part(shell, "MarketFacade", Vector3.new(10.2, 5.4, 0.05), W(-12, 32.44 - 0.06, 10.6), Color3.fromRGB(6, 10, 10), MAT.SmoothPlastic, B.DETAIL)
	facade:SetAttribute("Candles", 30)

	-- ---------------------------------------------------------------- PC stations
	local pcs = B.folder(cafe, "PCStations")
	local STATIONS = {
		{ -20.6, 6, "-x" }, { -20.6, 12.4, "-x" }, { -20.6, 18.8, "-x" }, { -20.6, 25.2, "-x" },
		{ -5.2, 9, "-x" }, { -4.8, 9, "+x" }, { -5.2, 18, "-x" }, { -4.8, 18, "+x" },
	}
	local FF = 1.0
	local function idleDesktop(screen, id)
		local g = Instance.new("SurfaceGui")
		g.Face = Enum.NormalId.Front; g.LightInfluence = 0; g.Brightness = 1.2
		g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud; g.PixelsPerStud = 70
		g.Parent = screen
		local bg = Instance.new("Frame"); bg.Size = UDim2.fromScale(1, 1); bg.BackgroundColor3 = Color3.fromRGB(11, 18, 32); bg.BorderSizePixel = 0; bg.Parent = g
		local grad = Instance.new("UIGradient"); grad.Rotation = 90
		grad.Color = ColorSequence.new(Color3.fromRGB(14, 23, 40), Color3.fromRGB(9, 13, 22)); grad.Parent = bg
		local bar = Instance.new("Frame"); bar.Size = UDim2.new(1, 0, 0.09, 0); bar.BackgroundColor3 = Color3.fromRGB(14, 23, 40); bar.BorderSizePixel = 0; bar.Parent = bg
		local t = Instance.new("TextLabel"); t.BackgroundTransparency = 1; t.Size = UDim2.new(0.5, 0, 0.8, 0); t.Position = UDim2.fromScale(0.03, 0.1)
		t.Text = "RBXfun  Pulse"; t.FontFace = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Bold); t.TextScaled = true
		t.TextColor3 = Color3.fromRGB(200, 210, 228); t.TextXAlignment = Enum.TextXAlignment.Left; t.Parent = bar
		local line = Instance.new("Frame"); line.Size = UDim2.new(1, 0, 0, 1); line.Position = UDim2.fromScale(0, 0.09); line.BackgroundColor3 = Color3.fromRGB(30, 42, 68); line.BorderSizePixel = 0; line.Parent = bg
		local rng = Random.new(id * 31)
		local price = 0.5
		for i = 0, 21 do
			local open = price
			price = math.clamp(price + rng:NextNumber(-0.08, 0.1), 0.12, 0.85)
			local hi, lo = math.max(open, price), math.min(open, price)
			local c = Instance.new("Frame"); c.BorderSizePixel = 0
			c.BackgroundColor3 = price >= open and Color3.fromRGB(78, 216, 190) or Color3.fromRGB(242, 109, 126)
			c.Size = UDim2.new(0.026, 0, math.max(hi - lo, 0.012) * 0.66, 0)
			c.Position = UDim2.new(0.05 + i * 0.042, 0, 0.86 - hi * 0.66, 0)
			c.Parent = bg
		end
	end
	for id, s in ipairs(STATIONS) do
		local F = DIRS[s[3]]
		local st = Instance.new("Folder"); st.Name = "Station_" .. id; st.Parent = pcs
		local o = facing(s[1] - F[1] * 2.8, s[2] - F[2] * 2.8, FF, F)
		local chair = Instance.new("Folder"); chair.Name = "Chair" .. id; chair.Parent = st
		for _, t in ipairs(lib.PC:GetChildren()) do
			place(t, t.Name:match("^Chair") and chair or st, o, false)
		end
		-- screen (contract part, front face toward the user) + an invisible Monitor volume
		local scf = o * CFrame.new(0, 4.75, 2.05) * CFrame.Angles(math.rad(5), 0, 0)
		local screen = B.part(st, "Screen", Vector3.new(3.18, 1.76, 0.02), scf * CFrame.new(0, 0, -0.042), Color3.fromRGB(8, 10, 14), MAT.SmoothPlastic, B.DETAIL)
		idleDesktop(screen, id)
		B.part(st, "Monitor", Vector3.new(3.3, 1.9, 0.25), scf * CFrame.new(0, 0, 0.08), Color3.new(), MAT.SmoothPlastic, B.merge(B.DETAIL, { Transparency = 1 }))
		B.part(st, "DeskCollider", Vector3.new(5.6, 3.16, 2.8), o * CFrame.new(0, 1.58, 1.4), Color3.new(), MAT.SmoothPlastic,
			{ Transparency = 1, CanCollide = true, CanQuery = true, CanTouch = false, CastShadow = false })
		local seat = Instance.new("Seat")
		seat.Name = "ChairSeat"; seat.Anchored = true; seat.Size = Vector3.new(2.0, 0.4, 1.9)
		seat.CFrame = o * CFrame.new(0, 2.2 - 0.2, -1.3) * CFrame.Angles(0, math.pi, 0)
		seat.Transparency = 1; seat.CastShadow = false
		seat.TopSurface = Enum.SurfaceType.Smooth; seat.BottomSurface = Enum.SurfaceType.Smooth
		seat.Parent = chair
		B.part(st, "InteractPoint", Vector3.new(1, 1, 1), o * CFrame.new(0, 3.2, -0.6), Color3.new(), MAT.SmoothPlastic,
			{ Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false })
	end

	-- ---------------------------------------------------------------- props
	local P = lib.Props
	local function prop(prefix, parent, cfr, collide)
		local mdl = B.model(parent, prefix)
		for _, t in ipairs(P:GetChildren()) do
			if t.Name:sub(1, #prefix) == prefix then place(t, mdl, cfr, collide) end
		end
		return mdl
	end
	local function seatOn(parent, cfr, h, size)
		local s = Instance.new("Seat")
		s.Name = "Seat"; s.Anchored = true; s.Size = size; s.Transparency = 1; s.CastShadow = false
		s.CFrame = cfr * CFrame.new(0, h - size.Y / 2, 0) * CFrame.Angles(0, math.pi, 0)
		s.Parent = parent
	end
	local function tableSet(parent, x, y, z, chairsAlong)
		local t = prop("Table", parent, facing(x, y, z, { 0, 1 }), true)
		for _, sgn in ipairs({ -1, 1 }) do
			local d = chairsAlong == "y" and { 0, sgn } or { sgn, 0 }
			local cx, cy = x + d[1] * 1.75, y + d[2] * 1.75
			local cfr = facing(cx, cy, z, { -d[1], -d[2] })
			local ch = prop("Bent", t, cfr, false)
			seatOn(ch, cfr, 2.1, Vector3.new(1.4, 0.3, 1.4))
		end
	end
	tableSet(interior, 13.5, 4.5, FF, "x")
	tableSet(interior, 17.6, 9.5, FF, "y")
	tableSet(interior, 13.5, 13.5, FF, "x")
	-- two tables out front under the awning
	tableSet(terrace, -6.5, -2.6, 0, "x")
	tableSet(terrace, -14.0, -2.6, 0, "x")
	for _, x in ipairs({ 7.5, 10.5, 13.5, 16.0 }) do
		local cfr = facing(x, 20.1, FF, { 0, 1 })
		local s = prop("Stool", interior, cfr, false)
		seatOn(s, cfr, 2.75, Vector3.new(1.2, 0.3, 1.2))
	end
	-- lights
	local lights = B.model(cafe, "Lights")
	for _, p in ipairs({ { -12, 13.5 }, { -12, 22 }, { 0.5, 9 }, { 0.5, 18 }, { 11.5, 9 }, { 11.5, 22.8 }, { 11.5, 28.5 } }) do
		local mdl = prop("Pend", lights, facing(p[1], p[2], 13.6, { 0, 1 }), false)
		local bulb = mdl:FindFirstChild("PendBulb")
		if bulb then
			B.spotLight(bulb, Enum.NormalId.Bottom, WARM, 1.6, 22, 95, true)
			B.pointLight(bulb, WARM, 0.5, 9)
		end
	end
	for _, y in ipairs({ 5, 16, 28 }) do
		local mdl = prop("Sconce", lights, facing(20.6, y, 8.6, { 1, 0 }), false)
		local bulb = mdl:FindFirstChild("SconceBulb")
		if bulb then B.pointLight(bulb, WARM, 0.7, 11) end
	end
	-- pier lanterns outside (glazed boxes in the shell): a mantle + light each
	for _, x in ipairs({ -20.3, 20.3 }) do
		local mantle = B.ball(shell, "LanternMantle", 0.35, W(x, -1.0, 10.95), WARM, MAT.Neon, B.DETAIL)
		B.tag(mantle, "NightLight")
		B.pointLight(mantle, WARM, 1.1, 16)
	end

	-- ---------------------------------------------------------------- volumes + spawns
	local vol = B.part(cafe, "InteriorVolume", Vector3.new(41.6, 13.6, 31.6), W(0, 17, 7.8), Color3.new(), MAT.SmoothPlastic,
		{ Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false })
	B.tag(vol, "InteriorVolume"); B.tag(vol, "SafeZone")
	require(game:GetService("ServerStorage").TerrainFix:Clone()).underBox(vol.CFrame, vol.Size, 1.5)   -- no grass through the floor
	local spawns = B.folder(cafe, "Spawns")
	for _, p in ipairs({ { 4.5, 8.5 }, { 7.0, 8.5 }, { 9.5, 8.5 } }) do
		local s = spawnTpl and spawnTpl:Clone() or Instance.new("SpawnLocation")
		s.Anchored = true; s.Neutral = true; s.Transparency = 1; s.CanCollide = false; s.Duration = 0
		s.Size = Vector3.new(4, 0.2, 4)
		s.CFrame = W(p[1], p[2], FF + 0.1) * CFrame.Angles(0, math.pi, 0)
		s.Parent = spawns
	end
	return cafe
end
