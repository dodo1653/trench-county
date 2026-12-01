-- HALLORAN GARAGE (2026-10-18, rebuilt as an old working garage): the mechanic shop in the new town (NewTownAvenue,
-- west side, opposite MONARCH). Blender: rbxfun-assets/blender/garage.py (markers below are its Garage.json, embedded so
-- the build needs no HTTP). Drive in through the barn doors and stop anywhere inside: GarageUI pops a small work card
-- (repair, respray body / wheels / calipers). On foot: the "Service" prompts at the office desk and the post by the door.
-- Server: GarageService. Rebuild: require(game.ServerStorage.BuildScripts.Garage:Clone())()
local MARKERS = game:GetService("HttpService"):JSONDecode([=[__MARKERS__]=])
local GROUPS = game:GetService("HttpService"):JSONDecode([=[__GROUPS__]=])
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
