-- HALLORAN GARAGE (2026-10-18, rebuilt as an old working garage): the mechanic shop in the new town (NewTownAvenue,
-- west side, opposite MONARCH). Blender: rbxfun-assets/blender/garage.py (markers below are its Garage.json, embedded so
-- the build needs no HTTP). Drive in through the barn doors and stop anywhere inside: GarageUI pops a small work card
-- (repair, respray body / wheels / calipers). On foot: the "Service" prompts at the office desk and the post by the door.
-- Server: GarageService. Rebuild: require(game.ServerStorage.BuildScripts.Garage:Clone())()
local MARKERS = game:GetService("HttpService"):JSONDecode([=[{"colliders": [{"name": "ground", "min": [-36.4, -27.95, -2.0], "max": [36.4, 59.800000000000004, 0.3]}, {"name": "front", "min": [-31.85, 0.0, 0.0], "max": [-11.700000000000001, 1.56, 27.0]}, {"name": "front", "min": [11.700000000000001, 0.0, 0.0], "max": [31.85, 1.56, 27.0]}, {"name": "frontHead", "min": [-11.700000000000001, 0.0, 18.0], "max": [11.700000000000001, 1.56, 27.0]}, {"name": "doorLeaf", "min": [-23.66, -1.8199999999999998, 0.0], "max": [-11.959999999999999, -1.04, 14.4]}, {"name": "doorLeaf", "min": [11.959999999999999, -1.8199999999999998, 0.0], "max": [23.66, -1.04, 14.4]}, {"name": "side", "min": [-31.980000000000004, 0.0, 0.0], "max": [-30.419999999999998, 59.800000000000004, 16.0]}, {"name": "side", "min": [30.419999999999998, 0.0, 0.0], "max": [31.980000000000004, 59.800000000000004, 16.0]}, {"name": "back", "min": [-31.200000000000003, 58.5, 0.0], "max": [31.200000000000003, 59.800000000000004, 24.0]}, {"name": "roof", "min": [-32.5, 0.0, 16.0], "max": [32.5, 61.1, 25.0]}, {"name": "dropCloth", "min": [3.25, 41.989999999999995, 0.0], "max": [20.150000000000002, 42.510000000000005, 9.2]}, {"name": "dropCloth", "min": [19.89, 29.900000000000002, 0.0], "max": [20.41, 42.25, 9.2]}, {"name": "compressor", "min": [25.090000000000003, 8.19, 0.0], "max": [28.21, 15.209999999999999, 4.4]}, {"name": "paintShelf", "min": [28.080000000000002, 16.900000000000002, 0.0], "max": [30.16, 27.3, 7.5]}, {"name": "bench", "min": [-29.64, 55.12, 0.0], "max": [-5.2, 58.5, 4.0]}, {"name": "engine", "min": [-26.78, 42.12, 0.0], "max": [-22.619999999999997, 46.28, 4.8]}, {"name": "tyres", "min": [-29.64, 5.720000000000001, 0.0], "max": [-25.479999999999997, 9.879999999999999, 4.1]}, {"name": "tyres", "min": [-29.64, 10.4, 0.0], "max": [-25.479999999999997, 14.559999999999999, 3.1499999999999995]}, {"name": "tyres", "min": [24.7, 31.72, 0.0], "max": [28.860000000000003, 35.88, 5.05]}, {"name": "drum", "min": [-29.510000000000005, 50.57, 0.0], "max": [-26.650000000000002, 53.43000000000001, 3.6999999999999997]}, {"name": "drum", "min": [-26.520000000000003, 52.13, 0.0], "max": [-23.66, 54.99000000000001, 3.6999999999999997]}, {"name": "drum", "min": [26.13, 51.87, 0.0], "max": [28.990000000000002, 54.730000000000004, 3.6999999999999997]}, {"name": "office", "min": [15.600000000000001, 48.75, 0.0], "max": [15.990000000000002, 58.5, 11.0]}, {"name": "office", "min": [20.28, 48.75, 0.0], "max": [30.419999999999998, 49.14, 11.0]}, {"name": "desk", "min": [22.1, 53.300000000000004, 0.0], "max": [29.380000000000003, 56.68000000000001, 3.5999999999999996]}, {"name": "cabinet", "min": [28.6, 50.7, 0.0], "max": [30.290000000000003, 53.300000000000004, 5.5]}, {"name": "post", "min": [-18.720000000000002, 5.2, 0.0], "max": [-17.68, 6.24, 16.0]}], "points": {"sign": {"pos": [0.0, -0.078, 20.0], "w": 22.1, "h": 2.6}, "spotA": {"pos": [-13.0, 32.5, 0.3], "w": 13.0, "d": 28.6}, "spotB": {"pos": [11.700000000000001, 27.95, 0.3], "w": 15.600000000000001, "d": 24.7}, "desk": {"pos": [25.480000000000004, 51.480000000000004, 4.4]}, "post": {"pos": [-17.16, 5.720000000000001, 5.0]}, "bay": {"pos": [0.0, 31.200000000000003, 0.3], "w": 59.800000000000004, "d": 54.6}, "interior": {"pos": [0.0, 29.900000000000002, 12.15], "w": 60.839999999999996, "d": 56.94, "h": 23.7}, "lot": {"pos": [0.0, 0.0, 0.0], "w": 62.400000000000006, "d": 59.800000000000004}}, "lists": {"outsideLights": [{"pos": [-7.800000000000001, -2.3400000000000003, 21.7]}, {"pos": [7.800000000000001, -2.3400000000000003, 21.7]}], "seats": [{"pos": [25.35, 51.480000000000004, 2.4], "facing": "+y"}], "officeLights": [{"pos": [25.35, 53.300000000000004, 9.4]}], "pendants": [{"pos": [-13.0, 20.8, 10.6]}, {"pos": [-13.0, 42.9, 10.6]}, {"pos": [11.700000000000001, 19.5, 10.6]}, {"pos": [11.700000000000001, 35.1, 10.6]}, {"pos": [-16.900000000000002, 55.9, 10.6]}, {"pos": [0.0, 9.1, 10.6]}, {"pos": [18.2, 45.5, 10.6]}], "pitLight": [{"pos": [-13.0, 32.5, 1.2]}]}}]=])
local GROUPS = game:GetService("HttpService"):JSONDecode([=[{"Brick": {"tex": "plaster", "tile": 6.0, "tint": [0.84, 0.8, 0.72], "metal": 0.0, "alpha": 1.0, "emit": null}, "BrickDark": {"tex": "brick", "tile": 6.0, "tint": [0.92, 0.8, 0.7], "metal": 0.0, "alpha": 1.0, "emit": null}, "Concrete": {"tex": "concrete", "tile": 8.0, "tint": [0.66, 0.64, 0.6], "metal": 0.0, "alpha": 1.0, "emit": null}, "Iron": {"tex": "brushed", "tile": 3.0, "tint": [0.52, 0.52, 0.5], "metal": 0.6, "alpha": 1.0, "emit": null}, "Steel": {"tex": "paint", "tile": 2.0, "tint": [0.03, 0.03, 0.032], "metal": 0.0, "alpha": 1.0, "emit": null}, "Timber": {"tex": "oak", "tile": 6.0, "tint": [1.0, 0.9, 0.74], "metal": 0.0, "alpha": 1.0, "emit": null}, "Board": {"tex": "plaster", "tile": 6.0, "tint": [0.78, 0.74, 0.66], "metal": 0.0, "alpha": 1.0, "emit": null}, "Wash": {"tex": "plaster", "tile": 6.0, "tint": [0.88, 0.86, 0.8], "metal": 0.0, "alpha": 1.0, "emit": null}, "Door": {"tex": "oak", "tile": 6.0, "tint": [0.92, 0.84, 0.7], "metal": 0.0, "alpha": 1.0, "emit": null}, "Glass": {"tex": null, "tile": 4.0, "tint": [0.05, 0.06, 0.065], "metal": 0.0, "alpha": 0.3, "emit": null}, "Skylight": {"tex": null, "tile": 4.0, "tint": [0.55, 0.58, 0.55], "metal": 0.0, "alpha": 0.55, "emit": null}, "Canvas": {"tex": "canvas", "tile": 4.0, "tint": [0.7, 0.66, 0.56], "metal": 0.0, "alpha": 1.0, "emit": null}, "Green": {"tex": "paint", "tile": 2.0, "tint": [0.05, 0.09, 0.06], "metal": 0.0, "alpha": 1.0, "emit": null}, "Rust": {"tex": "paint", "tile": 2.0, "tint": [0.16, 0.07, 0.04], "metal": 0.0, "alpha": 1.0, "emit": null}, "Rubber": {"tex": null, "tile": 4.0, "tint": [0.02, 0.02, 0.022], "metal": 0.0, "alpha": 1.0, "emit": null}, "Enamel": {"tex": "paint", "tile": 2.0, "tint": [0.84, 0.82, 0.74], "metal": 0.0, "alpha": 1.0, "emit": null}, "Bulb": {"tex": null, "tile": 4.0, "tint": [1.0, 0.86, 0.62], "metal": 0.0, "alpha": 1.0, "emit": [1.0, 0.82, 0.55]}, "Stain": {"tex": null, "tile": 4.0, "tint": [0.05, 0.045, 0.04], "metal": 0.0, "alpha": 0.7, "emit": null}, "Ref": {"tex": null, "tile": 1.0, "tint": [1, 0, 1], "metal": 0.0, "alpha": 1.0, "emit": null}}]=])
return function()
	local SS = game:GetService("ServerStorage")
	local CS = game:GetService("CollectionService")
	local B = require(SS.RBXBuilder:Clone())
	local TL = require(SS.BuildScripts.TownLayout:Clone())
	local K = require(SS.MeshKit:Clone())
	local MAT = Enum.Material
	local world = workspace.World
	local old = world:FindFirstChild("Garage"); if old then old:Destroy() end
	local lot = TL.lot("NewTownAvenue", 184, 1, 48, 0)   -- setback = avenue half-width 20 + the 28 forecourt (garage 1.3x, 2026-10-21; was 41.5)
	local F = K.frames(lot)
	-- cut into the slope: clear everything above ground level over the building, the yards and the forecourt (the
	-- concrete runs down to -4, so nothing shows underneath and the forecourt meets the road with no step)
	workspace.Terrain:FillBlock(F.W(0, 30, 14.3), Vector3.new(82, 29.4, 66), Enum.Material.Air)
	workspace.Terrain:FillBlock(F.W(0, -14, 7.8), Vector3.new(82, 16.4, 28), Enum.Material.Air)
	-- the road in front stays whole (an earlier cut left a dip there): asphalt back up to road level
	workspace.Terrain:FillBlock(F.W(0, -30, -1.5), Vector3.new(82, 3, 4), Enum.Material.Asphalt)
	K.pave(F, -40, 40, -25, 64)
	-- looks come from the export (garage.py groups: texture, tint, metal, alpha, emit); only the Roblox material is chosen here
	local MATS = { Brick = MAT.Plaster, BrickDark = MAT.Brick, Concrete = MAT.Concrete, Iron = MAT.Metal, Steel = MAT.Metal, Timber = MAT.Wood,
		Board = MAT.WoodPlanks, Wash = MAT.Plaster, Door = MAT.WoodPlanks, Glass = MAT.Glass, Skylight = MAT.SmoothPlastic, Canvas = MAT.Fabric,
		Green = MAT.SmoothPlastic, Rust = MAT.CorrodedMetal, Rubber = MAT.Rubber, Enamel = MAT.SmoothPlastic, Bulb = MAT.Neon, Stain = MAT.SmoothPlastic }
	local LOOK = {}
	for name, g in pairs(GROUPS) do
		-- timber reads best as Roblox's own wood in a pale pine colour (the oak texture went dark red-brown in the gloom)
		local NOTEX = { Timber = true, Door = true }
		local l = { not NOTEX[name] and g.tex or nil, g.tint, g.metal >= 0.9 and 1 or (g.metal >= 0.5 and 0.6 or 0), MATS[name] or MAT.SmoothPlastic }
		if g.alpha and g.alpha < 1 then l.glass = 1 - g.alpha end
		if g.emit then l.neon = Color3.new(g.emit[1], g.emit[2], g.emit[3]) end
		LOOK[name] = l
	end
	local shop = B.model(world, "Garage")
	local shell = B.model(shop, "Shell")
	for _, t in ipairs(SS.GarageAssets:GetChildren()) do K.place(t, shell, lot, LOOK[t.Name]) end
	local list = {}
	for _, c in ipairs(MARKERS.colliders) do table.insert(list, { c.min[1], c.min[2], c.min[3], c.max[1], c.max[2], c.max[3] }) end
	K.colliders(B.folder(shop, "Colliders"), F, list)
	local P = MARKERS.points
	local function at(key) local p = P[key].pos; return p[1], p[2], p[3] end
	local function inv(name, size, cf)
		return B.part(shop, name, size, cf, Color3.new(), MAT.SmoothPlastic, { Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false })
	end
	-- the name, painted on the brick years ago (lit by the gooseneck lamps, not glowing)
	do
		local x, y, z = at("sign")
		local sign = inv("Sign", Vector3.new(P.sign.w, P.sign.h, 0.05), F.facing(x, y, z, 0, -1))
		local g = Instance.new("SurfaceGui"); g.Face = Enum.NormalId.Front; g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud; g.PixelsPerStud = 40; g.LightInfluence = 0.7; g.Parent = sign
		local t = Instance.new("TextLabel"); t.BackgroundTransparency = 1; t.Size = UDim2.fromScale(1, 0.8); t.Position = UDim2.fromScale(0, 0.1)
		t.Text = "HALLORAN  GARAGE"; t.TextScaled = true; t.TextColor3 = Color3.fromRGB(222, 210, 182); t.TextTransparency = 0.12
		t.FontFace = Font.new("rbxasset://fonts/families/Merriweather.json", Enum.FontWeight.Bold); t.Parent = g
	end
	-- the service zone: the whole workshop floor (stop a car anywhere inside)
	do
		local x, y, z = at("bay")
		local zp = B.part(shop, "ServiceBay", Vector3.new(P.bay.w, 14, P.bay.d), F.W(x, y, z + 7), Color3.new(), MAT.SmoothPlastic,
			{ Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false })
		zp:SetAttribute("Bay", "workshop")
		CS:AddTag(zp, "GarageBay")
	end
	for _, key in ipairs({ "desk", "post" }) do
		local x, y, z = at(key)
		local pp = inv("Prompt_" .. key, Vector3.new(1, 1, 1), F.W(x, y, z))
		local pr = B.prompt(pp, "Service", "Halloran Garage", 10)
		pr.Name = "GaragePrompt"; pr.RequiresLineOfSight = false; pr.HoldDuration = 0.25
		CS:AddTag(pr, "GaragePrompt")
	end
	-- lights: warm enamel pendants, a lamp down in the pit, the office lamp, gooseneck lamps outside (night)
	local WARM = Color3.fromRGB(255, 206, 150)
	for _, l in ipairs(MARKERS.lists.pendants) do
		local a = inv("Pendant", Vector3.new(0.2, 0.2, 0.2), F.W(l.pos[1], l.pos[2], l.pos[3]))
		B.spotLight(a, Enum.NormalId.Bottom, WARM, 2.4, 26, 125, true)
		B.pointLight(a, WARM, 0.45, 16)
	end
	for _, l in ipairs(MARKERS.lists.pitLight) do
		local a = inv("PitLight", Vector3.new(0.2, 0.2, 0.2), F.W(l.pos[1], l.pos[2], l.pos[3]))
		B.pointLight(a, WARM, 0.4, 6)
	end
	for _, l in ipairs(MARKERS.lists.officeLights) do
		local a = inv("OfficeLight", Vector3.new(0.2, 0.2, 0.2), F.W(l.pos[1], l.pos[2], l.pos[3]))
		B.spotLight(a, Enum.NormalId.Bottom, WARM, 1.2, 14, 110, false)
	end
	for _, l in ipairs(MARKERS.lists.outsideLights) do
		local a = inv("Gooseneck", Vector3.new(0.2, 0.2, 0.2), F.W(l.pos[1], l.pos[2], l.pos[3]))
		B.spotLight(a, Enum.NormalId.Bottom, WARM, 1.1, 16, 100, false); B.tag(a, "NightLight")
	end
	for _, s in ipairs(MARKERS.lists.seats) do
		local seat = Instance.new("Seat"); seat.Name = "Seat"; seat.Anchored = true; seat.Transparency = 1; seat.Size = Vector3.new(2, 0.3, 2)
		local p = F.WP(s.pos[1], s.pos[2], s.pos[3] + 0.15); seat.CFrame = CFrame.lookAt(p, p + F.dir(0, 1)); seat.Parent = shop
	end
	-- a shallow concrete ramp from the road onto the forecourt (no lip for low cars)
	do
		local w = Instance.new("WedgePart"); w.Name = "ForecourtRamp"; w.Anchored = true; w.Material = MAT.Concrete; w.Color = Color3.fromRGB(168, 164, 156)
		w.Size = Vector3.new(72, 0.3, 3); w.TopSurface = Enum.SurfaceType.Smooth
		local p = F.WP(0, -29.5, 0.15); w.CFrame = CFrame.lookAt(p, p + F.dir(0, -1)); w.Parent = shop   -- high end (local +Z) at the forecourt
	end
	-- concrete side yards between the walls and the retaining walls
	for _, side in ipairs({ -1, 1 }) do
		B.part(shop, "Yard", Vector3.new(5.6, 4.3, 90), F.W(side * 34.4, 17, -1.85), Color3.fromRGB(168, 164, 156), MAT.Concrete)
	end
	-- brick retaining walls where the yard is cut into the hill (each segment as high as the slope beside it)
	do
		local rp = RaycastParams.new(); rp.FilterType = Enum.RaycastFilterType.Include; rp.FilterDescendantsInstances = { workspace.Terrain }
		local walls = B.folder(shop, "RetainingWalls")
		local base = F.WP(0, 0, 0).Y
		for _, side in ipairs({ -1, 1 }) do
			for y = -20, 60, 4 do
				local probe = F.WP(side * 37.7, y + 2, 0)
				local hit = workspace:Raycast(Vector3.new(probe.X, base + 80, probe.Z), Vector3.new(0, -160, 0), rp)
				local h = hit and (hit.Position.Y - base) or 0
				if h > 1.2 then
					local hh = math.min(h + 0.6, 26)
					local w = B.part(walls, "RetainingWall", Vector3.new(1.4, hh + 4, 4.05), F.W(side * 37, y + 2, (hh - 4) / 2), Color3.fromRGB(196, 186, 170), MAT.Brick)
					w.CanCollide = true
					B.part(walls, "Coping", Vector3.new(1.8, 0.35, 4.05), F.W(side * 37, y + 2, hh + 0.17), Color3.fromRGB(112, 110, 104), MAT.Concrete)
				end
			end
		end
	end
	do
		local x, y, z = at("interior")
		local vol = B.part(shop, "InteriorVolume", Vector3.new(P.interior.w, P.interior.h, P.interior.d), F.W(x, y, z), Color3.new(), MAT.SmoothPlastic,
			{ Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false })
		B.tag(vol, "InteriorVolume"); B.tag(vol, "SafeZone")
		require(SS.TerrainFix:Clone()).underBox(vol.CFrame, vol.Size, 1.5)
	end
	return shop
end
