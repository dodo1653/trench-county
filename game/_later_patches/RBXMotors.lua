-- VELLANO (heritage car dealership in a converted 1920s brick motor works; model keeps the name RBXMotors).
-- Contracts used by CarDealership/CarDealershipUI:
--   ProximityPrompt "DealershipPrompt" (opens UI); World.RBXMotors.SpawnPads.<Pad> parts (14x23 bays).
-- 2026-10-19 resized for our 1.65x cars (~22 x 10.4 studs): five 14 x 23 forecourt bays (room to open the doors),
-- lamps moved to the front edge out of the bays, two 22-stud turntables (the front two rows of hall columns removed
-- so a car-sized turntable fits; the back row stays), lounge shifted clear of the remaining columns.
-- Display turntables carry a DisplayCar attribute; when ServerStorage.Vehicles has that template it is placed.
-- Layout (lot frame, road at -Z): brick showroom hall with a sawtooth roof, lower brick workshop wing,
-- cobbled forecourt; hedges and hill terraces at the back.
-- Rebuild: require(game.ServerStorage.BuildScripts.RBXMotors:Clone())()
return function()
	local SS = game:GetService("ServerStorage")
	local B = require(SS.RBXBuilder:Clone())
	local TL = require(SS.BuildScripts.TownLayout:Clone())
	local M = B.M
	local world = workspace.World
	local old = world:FindFirstChild("RBXMotors"); if old then old:Destroy() end
	local dm = B.model(world, "RBXMotors")
	local D_ = B.DETAIL
	local cf = TL.lot("MainStreet", 205, 1, 25, 0)
	local rng = Random.new(1928)
	local function L(x, y, z) return cf * CFrame.new(x, y, z) end
	local function P(parent, n, size, x, y, z, col, mat, props, rot)
		return B.part(parent, n, size, L(x, y, z) * (rot or CFrame.new()), col, mat, props)
	end

	local BRICK = Color3.fromRGB(118, 62, 48)
	local BRICK_DK = Color3.fromRGB(72, 44, 38)      -- engineering-brick plinth
	local BRICK_GAUGED = Color3.fromRGB(132, 70, 52) -- arches
	local WHITEWASH = Color3.fromRGB(198, 192, 182)
	local STONE = Color3.fromRGB(176, 168, 152)
	local IRON = Color3.fromRGB(24, 26, 26)
	local IRON_GREEN = Color3.fromRGB(38, 52, 44)
	local ENAMEL_GREEN = Color3.fromRGB(28, 54, 42)
	local GOLD = Color3.fromRGB(206, 170, 98)
	local BRASS = Color3.fromRGB(176, 140, 78)
	local OAK = Color3.fromRGB(122, 86, 56)
	local MAHOGANY = Color3.fromRGB(78, 40, 30)
	local OXBLOOD = Color3.fromRGB(86, 30, 30)
	local GLASS = Color3.fromRGB(96, 104, 106)
	local LAMP = Color3.fromRGB(255, 214, 160)
	local FY = 1.0

	-- ===== crest (brass rim, black enamel, gold chevron V); front faces local -Z =====
	local function crest(parent, ccf, s, rim)
		local function shield(w, h, th, col, mat, zoff, name)
			local top = h * 0.55
			local pt = h - top
			B.part(parent, name, Vector3.new(w, top, th), ccf * CFrame.new(0, h / 2 - top / 2, zoff), col, mat, D_)
			for _, sgn in ipairs({ 1, -1 }) do
				B.wedge(parent, name, Vector3.new(th, pt, w / 2),
					ccf * CFrame.new(sgn * w / 4, -h / 2 + pt / 2, zoff) * CFrame.Angles(0, sgn * -math.pi / 2, 0) * CFrame.Angles(0, 0, math.pi), col, mat, D_)
			end
		end
		shield(4.0 * s, 4.8 * s, 0.3 * s, rim or BRASS, M.Metal, 0, "CrestRim")
		shield(3.5 * s, 4.2 * s, 0.32 * s, Color3.fromRGB(16, 16, 18), M.SmoothPlastic, -0.02 * s, "CrestField")
		for _, sgn in ipairs({ 1, -1 }) do
			B.part(parent, "CrestChevron", Vector3.new(0.38 * s, 2.6 * s, 0.36 * s), ccf * CFrame.new(sgn * 0.52 * s, 0.25 * s, -0.04 * s) * CFrame.Angles(0, 0, -sgn * math.rad(22)), GOLD, M.Metal, D_)
		end
		B.part(parent, "CrestBar", Vector3.new(2.9 * s, 0.16 * s, 0.36 * s), ccf * CFrame.new(0, 1.55 * s, -0.04 * s), GOLD, M.Metal, D_)
	end

	-- gauged segmental brick arch + stone keystone over an opening (front face at local z = zf)
	local function arch(parent, wcf, cx, topY, w, zf)
		local r = 1.1
		local R = (w * w / 4 + r * r) / (2 * r)
		local yc = topY + r - R
		local half = math.asin((w / 2) / R)
		local n = math.max(5, math.floor(2 * half * R / 0.75))
		for i = 0, n - 1 do
			local th = -half + (i + 0.5) * (2 * half / n)
			local px, py = cx + (R + 0.8) * math.sin(th), yc + (R + 0.8) * math.cos(th)
			local isKey = i == math.floor(n / 2)
			B.part(parent, isKey and "Keystone" or "Voussoir", Vector3.new(isKey and 0.7 or 2 * half * R / n - 0.06, isKey and 1.7 or 1.6, 0.5),
				wcf * CFrame.new(px, py, zf - 0.2) * CFrame.Angles(0, 0, -th), isKey and Color3.fromRGB(146, 136, 120) or BRICK_GAUGED, isKey and M.Limestone or M.Brick, D_)
		end
	end

	-- steel-grid industrial window: recessed glass, black glazing bars, stone sill, a water stain under it
	local function steelWindow(parent, wcf, cx, y0, w, h, zf, cols, rows)
		B.window(parent, wcf * CFrame.new(cx, y0 + h / 2, zf + 0.5), w, h, 0.5,
			{ frame = 0.3, frameColor = IRON, cols = cols, rows = rows, mullion = 0.12, tint = GLASS, transparency = 0.62 })
		B.part(parent, "Sill", Vector3.new(w + 0.8, 0.4, 1.0), wcf * CFrame.new(cx, y0 - 0.2, zf - 0.15), STONE, M.Limestone, D_)
		B.part(parent, "Stain", Vector3.new(w * 0.6, 1.6 + rng:NextNumber() * 1.2, 0.04), wcf * CFrame.new(cx + rng:NextNumber(-0.5, 0.5), y0 - 1.4, zf - 0.03),
			Color3.fromRGB(40, 32, 30), M.SmoothPlastic, B.merge(D_, { Transparency = 0.78 }))
	end

	-- irregular ivy cluster climbing a wall (face toward local -Z of wcf)
	local function ivy(parent, wcf, x, y, w, h, zf)
		for i = 1, math.floor(w * h / 5) do
			local sx, sy = rng:NextNumber(1.2, 3.2), rng:NextNumber(1.0, 2.8)
			local px = x + rng:NextNumber(-w / 2, w / 2)
			local py = y + rng:NextNumber(0, h) * (1 - math.abs(px - x) / w * 0.6)
			B.part(parent, "Ivy", Vector3.new(sx, sy, 0.25 + rng:NextNumber() * 0.2), wcf * CFrame.new(px, py, zf - 0.15 - rng:NextNumber() * 0.12),
				Color3.fromRGB(44 + rng:NextInteger(-6, 6), 64 + rng:NextInteger(-8, 8), 38), M.LeafyGrass, D_)
		end
	end

	-- ===== forecourt =====
	local site = B.model(dm, "Forecourt")
	P(site, "Setts", Vector3.new(96, 0.3, 26), -3, 0.15, 11, Color3.fromRGB(98, 94, 90), M.Cobblestone)
	P(site, "BackPaving", Vector3.new(96, 0.3, 44), -3, 0.15, 46, Color3.fromRGB(92, 90, 86), M.Cobblestone)
	-- granite sett lines marking the bays (no paint)
	local pads = B.folder(dm, "SpawnPads")
	for i, x in ipairs({ -39, -25, 7, 21, 35 }) do   -- 14-wide bays either side of the walk to the door (x -14..0)
		B.part(pads, "Pad" .. i, Vector3.new(14, 0.05, 23), L(x, 0.33, 12), Color3.new(), M.SmoothPlastic, B.merge(D_, { Transparency = 1 }))
	end
	for _, x in ipairs({ -46, -32, -18, 0, 14, 28, 42 }) do
		P(site, "SettLine", Vector3.new(0.6, 0.04, 22), x, 0.32, 12, Color3.fromRGB(112, 108, 102), M.Granite, D_)
	end
	-- Victorian lantern posts along the front edge (out of the bays)
	for _, x in ipairs({ -49, -7, 44 }) do
		local base = L(x, 0.3, 0.8)
		B.cyl(site, "LampPlinth", 1.2, 0.8, base * CFrame.new(0, 0.4, 0), IRON_GREEN, M.Metal)
		local LIFT = 6   -- 2026-10-19: lantern ~16.7 up (a 4 m forecourt post at our 1.65x car scale)
		B.cyl(site, "LampPost", 0.42, 9 + LIFT, base * CFrame.new(0, 5.2 + LIFT / 2, 0), IRON_GREEN, M.Metal)
		B.cyl(site, "LampCollar", 0.7, 0.3, base * CFrame.new(0, 9.7 + LIFT, 0), IRON_GREEN, M.Metal, D_)
		local lantern = B.part(site, "Lantern", Vector3.new(1.2, 1.6, 1.2), base * CFrame.new(0, 10.7 + LIFT, 0), LAMP, M.Glass, B.merge(D_, { Transparency = 0.35 }))
		B.part(site, "LanternCap", Vector3.new(1.6, 0.35, 1.6), base * CFrame.new(0, 11.7 + LIFT, 0), IRON_GREEN, M.Metal, D_)
		B.pointLight(lantern, LAMP, 1.0, 24)
		B.tag(lantern, "NightLight")
	end
	-- stone troughs with box balls, and a bench
	for _, x in ipairs({ -12.6, -1.4 }) do
		P(site, "Trough", Vector3.new(2.4, 1.6, 2.4), x, 1.1, 23, STONE, M.Limestone)
		B.ball(site, "BoxBall", 2.4, L(x, 2.8, 23), Color3.fromRGB(46, 66, 40), M.LeafyGrass)
	end
	-- restored vintage fuel pump by the workshop
	do
		local fp = L(40.5, 0.3, 24)
		B.part(site, "PumpBase", Vector3.new(2.2, 0.6, 2.2), fp * CFrame.new(0, 0.3, 0), STONE, M.Limestone)
		B.cyl(site, "PumpBody", 1.5, 5.6, fp * CFrame.new(0, 3.4, 0), Color3.fromRGB(122, 26, 24), M.SmoothPlastic)
		B.cyl(site, "PumpBand", 1.6, 0.25, fp * CFrame.new(0, 5.6, 0), Color3.fromRGB(210, 200, 180), M.Metal, D_)
		B.cyl(site, "PumpNeck", 0.8, 0.6, fp * CFrame.new(0, 6.5, 0), Color3.fromRGB(122, 26, 24), M.SmoothPlastic, D_)
		local globe = B.ball(site, "PumpGlobe", 1.5, fp * CFrame.new(0, 7.5, 0), Color3.fromRGB(238, 232, 214), M.Glass, B.merge(D_, { Transparency = 0.15 }))
		B.pointLight(globe, LAMP, 0.4, 8)
		B.part(site, "PumpHose", Vector3.new(0.18, 3.2, 0.18), fp * CFrame.new(0.85, 3.2, 0), IRON, M.Rubber, D_)
		B.part(site, "PumpNozzle", Vector3.new(0.3, 0.9, 0.3), fp * CFrame.new(0.85, 4.6, -0.2), Color3.fromRGB(170, 170, 166), M.Metal, D_)
	end
	-- clipped boundary hedges and terraced stone against the hill
	P(site, "BoundaryHedge", Vector3.new(3, 6, 66), 46.5, 3.3, 34, Color3.fromRGB(46, 66, 40), M.LeafyGrass)
	P(site, "BoundaryHedge", Vector3.new(3, 6, 60), -52.5, 3.3, 37, Color3.fromRGB(46, 66, 40), M.LeafyGrass)
	for _, t in ipairs({ { 68, 4.5 }, { 73, 9 } }) do
		P(site, "TerraceWall", Vector3.new(98, t[2], 1.6), -3, t[2] / 2, t[1], Color3.fromRGB(88, 84, 78), M.Slate)
		P(site, "TerraceHedge", Vector3.new(96, 1.8, 2.4), -3, t[2] + 0.9, t[1] + 1.6, Color3.fromRGB(46, 66, 40), M.LeafyGrass)
	end

	-- ===== showroom hall =====
	local hall = B.model(dm, "Showroom")
	local X0, X1, Z0, Z1, H, T = -32, 18, 24, 62, 17, 1.4
	local CX, CZ, W, D = (X0 + X1) / 2, (Z0 + Z1) / 2, X1 - X0, Z1 - Z0
	P(hall, "Foundation", Vector3.new(W + 0.4, 2.9, D + 0.4), CX, -0.55, CZ, BRICK_DK, M.Brick)
	P(hall, "Floor", Vector3.new(W - 2 * T, 0.1, D - 2 * T), CX, FY - 0.05, CZ, OAK, M.WoodPlanks)

	-- front facade: 5 bays (centre = entrance), pilasters between
	local front = L(CX, FY, Z0)
	local bays = { -20, -10, 0, 10, 20 }
	local openings = {}
	for i, bx in ipairs(bays) do
		if i == 3 then table.insert(openings, { x = bx, y = 0, w = 7.5, h = 11 })
		else table.insert(openings, { x = bx, y = 2.2, w = 7, h = 10 }) end
	end
	B.wall(hall, "BrickFront", front, W, H, T, openings, BRICK, M.Brick)
	B.wall(hall, "LiningFront", front * CFrame.new(0, 0, T / 2 + 0.06), W - 2 * T, H - 0.5, 0.1, openings, WHITEWASH, M.Brick)
	B.part(hall, "PlinthCourse", Vector3.new(W + 0.3, 1.6, T + 0.3), front * CFrame.new(0, 0.8 - FY + 0.3, 0), BRICK_DK, M.Brick, D_)
	for _, px in ipairs({ -25, -15, -5, 5, 15, 25 }) do
		B.part(hall, "Pilaster", Vector3.new(1.4, H - 2.5, 0.6), front * CFrame.new(math.clamp(px, -W / 2 + 0.7, W / 2 - 0.7), (H - 2.5) / 2, -T / 2 - 0.3), BRICK, M.Brick, D_)
		B.part(hall, "PilasterCap", Vector3.new(1.8, 0.5, 0.9), front * CFrame.new(math.clamp(px, -W / 2 + 0.7, W / 2 - 0.7), H - 2.25, -T / 2 - 0.4), STONE, M.Limestone, D_)
	end
	for i, bx in ipairs(bays) do
		if i == 3 then
			-- entrance: black steel-framed glazed doors with a gridded transom
			arch(hall, front, bx, 11, 7.5, -T / 2)
			B.window(hall, front * CFrame.new(bx, 9.75, 0.2), 7.5, 2.5, 0.5, { frame = 0.25, frameColor = IRON, cols = 5, rows = 1, mullion = 0.12, tint = GLASS, transparency = 0.45 })
			for _, sgn in ipairs({ -1, 1 }) do
				local leaf = B.model(hall, "DoorLeaf")
				B.window(leaf, front * CFrame.new(bx + sgn * 1.875, 4.25, 0.2), 3.75, 8.5, 0.4, { frame = 0.3, frameColor = IRON, rows = 3, mullion = 0.12, tint = GLASS, transparency = 0.5 })
				for _, d in ipairs(leaf:GetDescendants()) do if d:IsA("BasePart") then d.CanCollide = d.Name == "WindowGlass" end end
				leaf.PrimaryPart = leaf:FindFirstChild("WindowGlass")
				leaf:SetAttribute("Group", "Vellano_Entry")
				leaf:SetAttribute("Slide", Vector3.new(sgn * 3.5, 0, 0))
				B.tag(leaf, "AutoDoor")
				B.part(leaf, "Handle", Vector3.new(0.12, 2.4, 0.12), front * CFrame.new(bx + sgn * 0.5, 4.2, -0.15), BRASS, M.Metal, D_)
			end
			B.part(hall, "Step", Vector3.new(9.5, FY - 0.3, 2.4), front * CFrame.new(bx, -(FY - 0.3) / 2 - 0.0, -T / 2 - 1.2), STONE, M.Limestone)
		else
			arch(hall, front, bx, 12.2, 7, -T / 2)
			steelWindow(hall, front, bx, 2.2, 7, 10, -T / 2, 4, 6)
		end
	end
	-- corbelled brick cornice + parapet with stone coping
	for k = 0, 2 do
		B.part(hall, "Corbel", Vector3.new(W + 0.4 + k * 0.5, 0.45, T + 0.3 + k * 0.3), front * CFrame.new(0, H - 2.4 + k * 0.45, -0.15 - k * 0.15), k == 1 and BRICK_GAUGED or BRICK, M.Brick, D_)
	end
	B.part(hall, "Coping", Vector3.new(W + 0.8, 0.45, T + 0.6), front * CFrame.new(0, H + 0.22, 0), STONE, M.Limestone, D_)
	-- raised centre parapet over the entrance with the enamel name panel
	B.part(hall, "CentreParapet", Vector3.new(16, 5, T), front * CFrame.new(0, H + 2.5, 0), BRICK, M.Brick)
	B.part(hall, "CentreCoping", Vector3.new(16.6, 0.5, T + 0.6), front * CFrame.new(0, H + 5.25, 0), STONE, M.Limestone, D_)
	for _, sx in ipairs({ -8.3, 8.3 }) do
		B.part(hall, "Finial", Vector3.new(1.2, 1.2, 1.2), front * CFrame.new(sx, H + 6.1, 0), STONE, M.Limestone, D_)
	end
	local panel = B.part(hall, "NamePanel", Vector3.new(12, 2.6, 0.2), front * CFrame.new(0, H + 2.5, -T / 2 - 0.1), ENAMEL_GREEN, M.SmoothPlastic, D_)
	B.part(hall, "NamePanelRim", Vector3.new(12.4, 3.0, 0.15), front * CFrame.new(0, H + 2.5, -T / 2 - 0.02), GOLD, M.Metal, D_)
	local _, ng = B.text(panel, Enum.NormalId.Front, "V E L L A N O", { font = Enum.Font.Garamond, color = GOLD, pps = 40, padding = 0.14 })
	ng.LightInfluence = 0.3; ng.Brightness = 1.2 -- gilded letters stay legible under the gloom
	for _, sx in ipairs({ -4.5, 0, 4.5 }) do
		local arm = front * CFrame.new(sx, H + 4.6, -T / 2)
		B.part(hall, "GooseneckArm", Vector3.new(0.14, 0.14, 1.6), arm * CFrame.new(0, 0, -0.8), IRON_GREEN, M.Metal, D_)
		local shade = B.cyl(hall, "GooseneckShade", 1.0, 0.45, arm * CFrame.new(0, -0.3, -1.6), ENAMEL_GREEN, M.Metal, D_)
		B.spotLight(shade, Enum.NormalId.Bottom, LAMP, 1.2, 8, 70, false)
		B.tag(shade, "NightLight")
	end
	-- blade sign: crest hanging from a wrought-iron bracket at the corner
	do
		local bcf = front * CFrame.new(-W / 2 + 0.7, 12.5, -T / 2) * CFrame.Angles(0, math.pi / 2, 0)
		B.part(hall, "BracketArm", Vector3.new(0.2, 0.2, 3.6), front * CFrame.new(-W / 2 + 0.7, 13.6, -T / 2 - 1.8), IRON, M.Metal, D_)
		B.part(hall, "BracketBrace", Vector3.new(0.14, 0.14, 2.6), front * CFrame.new(-W / 2 + 0.7, 12.7, -T / 2 - 0.9) * CFrame.Angles(math.rad(42), 0, 0), IRON, M.Metal, D_)
		for _, dz in ipairs({ -1.1, -2.9 }) do
			B.part(hall, "SignChain", Vector3.new(0.08, 0.6, 0.08), front * CFrame.new(-W / 2 + 0.7, 13.2, -T / 2 + dz), IRON, M.Metal, D_)
		end
		crest(hall, front * CFrame.new(-W / 2 + 0.7, 11.2, -T / 2 - 2.0) * CFrame.Angles(0, math.pi / 2, 0), 0.62)
		crest(hall, front * CFrame.new(-W / 2 + 0.7, 11.2, -T / 2 - 2.0) * CFrame.Angles(0, -math.pi / 2, 0), 0.62)
	end
	-- side + back walls (whitewashed inside), smaller windows
	local sideOpen = {}
	for _, z in ipairs({ -10, 0, 10 }) do table.insert(sideOpen, { x = z, y = 3.2, w = 5, h = 8 }) end
	for _, side in ipairs({ { X0, math.pi / 2 }, { X1, -math.pi / 2 } }) do
		local scf = L(side[1], FY, CZ) * CFrame.Angles(0, side[2], 0)
		B.wall(hall, "BrickSide", scf, D, H, T, sideOpen, BRICK, M.Brick)
		B.wall(hall, "LiningSide", scf * CFrame.new(0, 0, T / 2 + 0.06), D - 2 * T, H - 0.5, 0.1, sideOpen, WHITEWASH, M.Brick)
		B.part(hall, "PlinthCourse", Vector3.new(D + 0.3, 1.6, T + 0.3), scf * CFrame.new(0, 0.8 - FY + 0.3, 0), BRICK_DK, M.Brick, D_)
		B.part(hall, "Coping", Vector3.new(D + 0.8, 0.45, T + 0.6), scf * CFrame.new(0, H + 0.22, 0), STONE, M.Limestone, D_)
		for _, o in ipairs(sideOpen) do
			arch(hall, scf, o.x, o.y + o.h, o.w, -T / 2)
			steelWindow(hall, scf, o.x, o.y, o.w, o.h, -T / 2, 3, 5)
		end
	end
	local back = L(CX, FY, Z1) * CFrame.Angles(0, math.pi, 0)
	local backOpen = { { x = -15, y = 3.2, w = 5, h = 8 }, { x = 15, y = 3.2, w = 5, h = 8 } }
	B.wall(hall, "BrickBack", back, W, H, T, backOpen, BRICK, M.Brick)
	B.wall(hall, "LiningBack", back * CFrame.new(0, 0, T / 2 + 0.06), W - 2 * T, H - 0.5, 0.1, backOpen, WHITEWASH, M.Brick)
	for _, o in ipairs(backOpen) do steelWindow(hall, back, o.x, o.y, o.w, o.h, -T / 2, 3, 5) end
	-- ivy on the left corner and downpipes with hopper heads
	ivy(hall, front, -W / 2 + 2, 0, 5, 12, -T / 2 - 0.3)
	ivy(hall, L(X0, FY, CZ) * CFrame.Angles(0, math.pi / 2, 0), D / 2 - 3, 0, 6, 10, -T / 2)
	for _, px in ipairs({ -W / 2 + 0.3, W / 2 - 0.3 }) do
		B.part(hall, "Downpipe", Vector3.new(0.4, H, 0.4), front * CFrame.new(px, H / 2 - 0.5, -T / 2 - 0.35), IRON, M.Metal, D_)
		B.part(hall, "Hopper", Vector3.new(0.9, 0.8, 0.9), front * CFrame.new(px, H - 1.2, -T / 2 - 0.4), IRON, M.Metal, D_)
	end

	-- sawtooth roof with north-light glazing (teeth rise toward +Z)
	local RY = FY + H - 1.5
	local TD, TR = D / 4, 4
	for k = 0, 3 do
		local z0 = Z0 + k * TD
		B.wedge(hall, "RoofTooth", Vector3.new(W - 0.2, TR, TD), L(CX, RY + TR / 2, z0 + TD / 2), Color3.fromRGB(62, 62, 66), M.Slate)
		B.glass(hall, "NorthLight", Vector3.new(W - 2, TR - 0.6, 0.2), L(CX, RY + TR / 2, z0 + TD - 0.1), Color3.fromRGB(150, 158, 160), 0.55)
		P(hall, "RoofBeam", Vector3.new(W - 2 * T, 0.8, 0.8), CX, RY - 0.4, z0 + TD, IRON_GREEN, M.Metal, D_)
	end
	P(hall, "CeilingBoards", Vector3.new(W - 2 * T, 0.2, D - 2 * T), CX, RY - 0.05, CZ, Color3.fromRGB(150, 120, 88), M.WoodPlanks, { CastShadow = false, Transparency = 0.0 })
	-- cast-iron columns
	for _, x in ipairs({ -17, 3 }) do
		for k = 3, 3 do   -- back row only: the front rows stood where a car-sized turntable has to go
			local z = Z0 + k * TD
			B.cyl(hall, "Column", 0.7, RY - FY - 0.8, L(x, FY + (RY - FY - 0.8) / 2, z), IRON_GREEN, M.Metal)
			B.cyl(hall, "ColumnBase", 1.2, 0.6, L(x, FY + 0.3, z), IRON_GREEN, M.Metal, D_)
			P(hall, "ColumnCap", Vector3.new(1.4, 0.4, 1.4), x, RY - 1.0, z, IRON_GREEN, M.Metal, D_)
		end
	end
	local vol = P(hall, "InteriorVolume", Vector3.new(W - 2, H, D - 2), CX, FY + H / 2, CZ, Color3.new(), M.SmoothPlastic, { Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false })
	B.tag(vol, "InteriorVolume"); B.tag(vol, "SafeZone")

	-- ===== interior =====
	local int = B.model(dm, "Interior")
	local function pendant(x, z, drop)
		local y = RY - 0.2 - drop
		P(int, "PendantRod", Vector3.new(0.08, drop, 0.08), x, RY - 0.2 - drop / 2, z, IRON, M.Metal, D_)
		local shade = B.cyl(int, "PendantShade", 1.6, 0.8, L(x, y - 0.4, z), ENAMEL_GREEN, M.Metal, D_)
		local bulb = B.ball(int, "PendantBulb", 0.6, L(x, y - 0.9, z), LAMP, M.Neon, D_)
		B.spotLight(bulb, Enum.NormalId.Bottom, LAMP, 1.6, 20, 75, false)
	end
	local function turntable(x, z, dia, carId)
		local disc = B.cyl(int, "Turntable", dia, 0.25, L(x, FY + 0.125, z), Color3.fromRGB(104, 72, 46), M.WoodPlanks)
		disc:SetAttribute("DisplayCar", carId)
		B.cyl(int, "TurntableEdge", dia + 0.4, 0.16, L(x, FY + 0.08, z), BRASS, M.Metal, D_) -- top sits below the disc (no coplanar faces)
		pendant(x - 3, z, 6); pendant(x + 3, z, 6)
		return disc
	end
	turntable(-19.5, 37.5, 22, "toro_oro").Name = "HeroTurntable"   -- 22 across: a car on it, not over it
	turntable(4, 37.5, 22, "kaze_rs")
	-- rug + chesterfield lounge
	P(int, "Rug", Vector3.new(10, 0.06, 7), -24, FY + 0.03, 55, Color3.fromRGB(96, 34, 30), M.Fabric, D_)
	P(int, "RugBorder", Vector3.new(9, 0.07, 6), -24, FY + 0.04, 55, Color3.fromRGB(58, 40, 30), M.Fabric, D_)
	P(int, "RugField", Vector3.new(8, 0.08, 5), -24, FY + 0.05, 55, Color3.fromRGB(110, 46, 36), M.Fabric, D_)
	do
		local s = L(-24, FY, 58.4)
		B.part(int, "SofaSeat", Vector3.new(7, 1.2, 2.6), s * CFrame.new(0, 1.0, 0), OXBLOOD, M.Leather)
		B.part(int, "SofaBack", Vector3.new(7, 1.8, 0.7), s * CFrame.new(0, 2.2, 1.0), OXBLOOD, M.Leather, D_)
		for _, sx in ipairs({ -3.6, 3.6 }) do
			B.part(int, "SofaArm", Vector3.new(0.8, 1.6, 2.6), s * CFrame.new(sx, 1.6, 0), OXBLOOD, M.Leather, D_)
			B.cylX(int, "SofaArmRoll", 1.0, 1.0, s * CFrame.new(sx, 2.45, 0) * CFrame.Angles(0, math.pi / 2, 0), OXBLOOD, M.Leather, D_).Size = Vector3.new(2.6, 1.0, 1.0)
		end
		for bx = -3, 3, 1.5 do for by = 0, 1 do B.ball(int, "Button", 0.12, s * CFrame.new(bx, 1.8 + by * 0.6, 0.62), Color3.fromRGB(60, 22, 22), M.Leather, D_) end end
		B.part(int, "LowTable", Vector3.new(4, 0.3, 2), s * CFrame.new(0, 1.3, -3.4), MAHOGANY, M.Wood, D_)
		for _, lx in ipairs({ -1.7, 1.7 }) do for _, lz in ipairs({ -0.7, 0.7 }) do B.part(int, "TableLeg", Vector3.new(0.25, 1.1, 0.25), s * CFrame.new(lx, 0.6, -3.4 + lz), MAHOGANY, M.Wood, D_) end end
		B.part(int, "Decanter", Vector3.new(0.5, 0.8, 0.5), s * CFrame.new(-0.8, 1.85, -3.4), Color3.fromRGB(150, 96, 52), M.Glass, B.merge(D_, { Transparency = 0.3 }))
	end
	-- crest on the whitewashed back wall
	crest(int, L(-7, FY + 9, Z1 - T / 2 - 0.3), 1.1)
	-- wheel rack (timber) on the right wall
	for i = 0, 2 do for j = 0, 1 do
		local hub = L(X1 - T - 1.0, FY + 3.5 + j * 4.2, 34 + i * 5)
		B.cylX(int, "Tyre", 3.4, 1.2, hub, Color3.fromRGB(22, 22, 24), M.Rubber)
		B.cylX(int, "Rim", 2.4, 1.26, hub, Color3.fromRGB(176, 176, 172), M.Metal, D_)
		for k = 0, 7 do
			B.part(int, "Spoke", Vector3.new(1.3, 0.08, 1.1), hub * CFrame.Angles(k * math.pi / 8, 0, 0) * CFrame.new(0, 0, 0.55), Color3.fromRGB(196, 196, 192), M.Metal, D_)
		end
		B.cylX(int, "Spinner", 0.6, 1.4, hub, BRASS, M.Metal, D_)
	end end
	P(int, "WheelRack", Vector3.new(0.4, 9, 16), X1 - T - 0.3, FY + 5.5, 39, OAK, M.Wood, D_)
	-- mahogany sales desk with a banker's lamp (opens the dealership UI)
	do
		local deskCF = L(8, FY, 55)
		B.part(int, "SalesDesk", Vector3.new(7, 2.9, 3), deskCF * CFrame.new(0, 1.45, 0), MAHOGANY, M.Wood)
		B.part(int, "DeskTop", Vector3.new(7.4, 0.2, 3.4), deskCF * CFrame.new(0, 3.0, 0), Color3.fromRGB(34, 56, 40), M.Leather, D_)
		B.part(int, "LampBase", Vector3.new(0.9, 0.2, 0.6), deskCF * CFrame.new(-2.4, 3.2, 0.5), BRASS, M.Metal, D_)
		B.part(int, "LampStem", Vector3.new(0.12, 1.0, 0.12), deskCF * CFrame.new(-2.4, 3.7, 0.5), BRASS, M.Metal, D_)
		local shade = B.part(int, "LampShade", Vector3.new(1.4, 0.4, 0.6), deskCF * CFrame.new(-2.4, 4.25, 0.3), Color3.fromRGB(30, 92, 54), M.Glass, B.merge(D_, { Transparency = 0.2 }))
		B.pointLight(shade, LAMP, 0.6, 8)
		B.part(int, "Ledger", Vector3.new(1.2, 0.2, 0.9), deskCF * CFrame.new(1.2, 3.2, -0.3), Color3.fromRGB(60, 30, 26), M.Leather, D_)
		B.part(int, "CarKey", Vector3.new(0.3, 0.1, 0.55), deskCF * CFrame.new(2.4, 3.15, -0.6), Color3.fromRGB(16, 16, 18), M.SmoothPlastic, D_)
		B.part(int, "DeskChair", Vector3.new(2, 1.2, 2), deskCF * CFrame.new(0, 1.4, 2.8), OXBLOOD, M.Leather)
		B.part(int, "DeskChairBack", Vector3.new(2, 2, 0.4), deskCF * CFrame.new(0, 2.8, 3.6), OXBLOOD, M.Leather, D_)
		local promptPart = B.part(int, "DealershipPoint", Vector3.new(3, 3, 1), deskCF * CFrame.new(0, 3, -2.6), Color3.new(), M.SmoothPlastic, { Transparency = 1, CanCollide = false, CanTouch = false })
		local pp = B.prompt(promptPart, "Browse cars", "Vellano", 10)
		pp.Name = "DealershipPrompt"
	end
	-- glass display cabinet (watches) with a mahogany frame
	do
		local c = L(-1, FY, 58.6)
		B.part(int, "CabinetBase", Vector3.new(3.2, 3.2, 1.8), c * CFrame.new(0, 1.6, 0), MAHOGANY, M.Wood)
		B.glass(int, "CabinetGlass", Vector3.new(3.0, 2.4, 1.6), c * CFrame.new(0, 4.4, 0), Color3.fromRGB(214, 224, 226), 0.85)
		B.part(int, "CabinetTop", Vector3.new(3.3, 0.2, 1.9), c * CFrame.new(0, 5.7, 0), MAHOGANY, M.Wood, D_)
		for k = -1, 1 do
			B.cyl(int, "WatchCase", 0.55, 0.16, c * CFrame.new(k * 0.85, 3.32, 0), k == 0 and GOLD or Color3.fromRGB(196, 198, 202), M.Metal, D_)
			B.cyl(int, "WatchDial", 0.44, 0.18, c * CFrame.new(k * 0.85, 3.33, 0), k == 0 and Color3.fromRGB(16, 16, 18) or Color3.fromRGB(232, 228, 216), M.SmoothPlastic, D_)
			B.part(int, "WatchStrap", Vector3.new(0.3, 0.05, 1.2), c * CFrame.new(k * 0.85, 3.24, 0), Color3.fromRGB(60, 36, 24), M.Leather, D_)
		end
	end

	-- ===== workshop wing (closed service bays) =====
	local ws = B.model(dm, "Workshop")
	local WX0, WX1, WZ0, WZ1, WH = 18, 40, 30, 60, 12
	local wcx, wcz = (WX0 + WX1) / 2, (WZ0 + WZ1) / 2
	P(ws, "Foundation", Vector3.new(WX1 - WX0 + 0.4, 2.9, WZ1 - WZ0 + 0.4), wcx, -0.55, wcz, BRICK_DK, M.Brick)
	local wfront = L(wcx, FY - 0.7, WZ0)
	local doors = { { x = -5.5, y = 0, w = 8, h = 9 }, { x = 5.5, y = 0, w = 8, h = 9 } }
	B.wall(ws, "BrickFront", wfront, WX1 - WX0, WH, T, doors, Color3.fromRGB(104, 56, 44), M.Brick)
	for _, d in ipairs(doors) do
		arch(ws, wfront, d.x, d.h, d.w, -T / 2)
		for b = 0, 7 do
			B.part(ws, "DoorBoard", Vector3.new(0.95, d.h - 0.2, 0.3), wfront * CFrame.new(d.x - d.w / 2 + 0.5 + b * 1.0, (d.h - 0.2) / 2, 0.3), Color3.fromRGB(58, 70, 60), M.WoodPlanks)
		end
		for _, y in ipairs({ 2, 7 }) do
			B.part(ws, "Strap", Vector3.new(d.w - 0.4, 0.3, 0.1), wfront * CFrame.new(d.x, y, 0.1), IRON, M.Metal, D_)
		end
	end
	B.part(ws, "Coping", Vector3.new(WX1 - WX0 + 0.8, 0.45, T + 0.6), wfront * CFrame.new(0, WH + 0.22, 0), STONE, M.Limestone, D_)
	for _, side in ipairs({ { WX1, -math.pi / 2, WZ1 - WZ0 }, }) do
		local scf = L(side[1], FY - 0.7, wcz) * CFrame.Angles(0, side[2], 0)
		local hi = { { x = -8, y = 7, w = 4, h = 3 }, { x = 0, y = 7, w = 4, h = 3 }, { x = 8, y = 7, w = 4, h = 3 } }
		B.wall(ws, "BrickSide", scf, side[3], WH, T, hi, Color3.fromRGB(104, 56, 44), M.Brick)
		for _, o in ipairs(hi) do steelWindow(ws, scf, o.x, o.y, o.w, o.h, -T / 2, 3, 2) end
	end
	B.wall(ws, "BrickBack", L(wcx, FY - 0.7, WZ1) * CFrame.Angles(0, math.pi, 0), WX1 - WX0, WH, T, {}, Color3.fromRGB(104, 56, 44), M.Brick)
	P(ws, "Roof", Vector3.new(WX1 - WX0, 0.8, WZ1 - WZ0), wcx, FY - 0.7 + WH - 0.6, wcz, Color3.fromRGB(56, 56, 58), M.Slate)
	ivy(ws, wfront, (WX1 - WX0) / 2 - 1.5, 0, 4, 10, -T / 2)

	-- ===== display cars: placed when a template exists in ServerStorage.Vehicles =====
	local SHOW_DISPLAY_CARS = false   -- user 2026-10-17: no mock-up cars in the showroom
	local vehicles = SHOW_DISPLAY_CARS and SS:FindFirstChild("Vehicles") or nil
	for _, disc in ipairs(dm:GetDescendants()) do
		local id = disc:IsA("BasePart") and disc:GetAttribute("DisplayCar")
		local tpl = id and vehicles and vehicles:FindFirstChild(id)
		if tpl then
			local car = tpl:Clone()
			car.Name = "Display_" .. id
			for _, d in ipairs(car:GetDescendants()) do
				if d:IsA("BasePart") then d.Anchored = true end
				if d:IsA("Script") or d:IsA("LocalScript") or d:IsA("Constraint") then d:Destroy() end
				if d:IsA("Seat") or d:IsA("VehicleSeat") then d.Disabled = true end
			end
			local bcf, size = car:GetBoundingBox()
			local rel = car:GetPivot():ToObjectSpace(bcf * CFrame.new(0, -size.Y / 2, 0))
			car:PivotTo(disc.CFrame * CFrame.Angles(0, 0, -math.pi / 2) * CFrame.new(0, 0.13, 0) * CFrame.Angles(0, math.rad(35), 0) * rel:Inverse())
			car.Parent = dm
		end
	end
	return dm
end
