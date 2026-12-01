-- RBX Savings & Trust (bank). Contract: World.Bank.TellerInteract (+ProximityPrompt "Bank"/"Teller").
-- Rebuild: require(game.ServerStorage.BuildScripts.Bank:Clone())()
return function()
	local SS = game:GetService("ServerStorage")
	local A = require(SS.BuildScripts.Archetypes:Clone())
	local TL = require(SS.BuildScripts.TownLayout:Clone())
	local B = A.B
	local M, C = B.M, B.C
	local world = workspace.World
	local old = world:FindFirstChild("Bank"); if old then old:Destroy() end
	local bank = B.model(world, "Bank")
	local shell = B.model(bank, "Shell")
	local det = B.model(bank, "Detail")
	local int = B.model(bank, "Interior")
	local D_ = B.DETAIL

	local W, D = 50, 54
	local STEPS = 6
	local cf = TL.lot("MainStreet", 506, -1, 28.0 + STEPS, 0)
	local STONE = Color3.fromRGB(176, 166, 148)
	local STONE_DK = Color3.fromRGB(132, 124, 110)
	local BRONZE = Color3.fromRGB(92, 72, 46)
	local FL = 3.2          -- banking hall floor height
	local HALL = 17         -- hall height above floor (realistic banking hall ~6 m)
	local ENT = FL + HALL   -- entablature start
	local TOP = ENT + 7.5
	local function P(parent, n, size, x, y, z, col, mat, props, rot)
		return B.part(parent, n, size, cf * CFrame.new(x, y, z) * (rot or CFrame.new()), col, mat, props)
	end

	-- rusticated base / podium
	P(shell, "Podium", Vector3.new(W + 1, FL + 3, D + 1), 0, (FL - 3) / 2, D / 2, STONE_DK, M.Limestone)
	for y = 0.9, FL - 0.4, 1.1 do
		P(det, "Rustication", Vector3.new(W + 1.1, 0.12, 0.1), 0, y, -0.52, Color3.fromRGB(96, 92, 86), M.Limestone, D_)
	end
	-- front steps
	for i = 1, 4 do
		local h = FL * i / 4
		local depth = STEPS * (5 - i) / 4
		P(shell, "Step", Vector3.new(22 - i * 0.6, h, depth), 0, h / 2, -depth / 2 - 0.5, STONE, M.Limestone)
	end
	-- cheek walls with bronze lamps
	for _, sx in ipairs({ -1, 1 }) do
		P(shell, "Cheek", Vector3.new(2, FL + 1.2, STEPS + 0.5), sx * 12, (FL + 1.2) / 2, -STEPS / 2 - 0.25, STONE_DK, M.Limestone)
		local post = P(det, "LampPost", Vector3.new(0.5, 4, 0.5), sx * 12, FL + 1.2 + 2, -STEPS + 0.6, BRONZE, M.Metal, D_)
		local globe = B.ball(det, "LampGlobe", 1.3, cf * CFrame.new(sx * 12, FL + 1.2 + 4.5, -STEPS + 0.6), Color3.fromRGB(255, 226, 180), M.Neon, D_)
		B.pointLight(globe, Color3.fromRGB(255, 206, 150), 0.9, 14)
		B.tag(globe, "NightLight")
	end

	-- front wall with door + 2 tall windows
	local doorW, doorH = 7, 12
	local winW, winH = 6, 13
	local winX = 12.1
	local ops = { { x = 0, y = 0, w = doorW, h = doorH }, { x = -winX, y = 3, w = winW, h = winH }, { x = winX, y = 3, w = winW, h = winH } }
	B.wall(shell, "FrontWall", cf * CFrame.new(0, FL, 0.75), W, TOP - FL, 1.5, ops, STONE, M.Limestone)
	-- engaged columns
	for _, x in ipairs({ -18.6, -5.6, 5.6, 18.6 }) do
		P(det, "ColumnPlinth", Vector3.new(3.2, 1.4, 3.2), x, FL + 0.7, -0.6, STONE, M.Limestone)
		B.cyl(det, "Column", 2.4, HALL - 2.6, cf * CFrame.new(x, FL + 1.4 + (HALL - 2.6) / 2, -0.7), STONE, M.Limestone)
		for k = 0, 5 do
			-- fluting hint: thin dark strips
			local a = math.rad(-75 + k * 30)
			B.part(det, "Flute", Vector3.new(0.12, HALL - 3.4, 0.12), cf * CFrame.new(x + math.sin(a) * 1.18, FL + 1.4 + (HALL - 2.6) / 2, -0.7 - math.cos(a) * 1.18), Color3.fromRGB(126, 120, 110), M.Limestone, D_)
		end
		P(det, "Capital", Vector3.new(3.2, 1.2, 3.2), x, FL + HALL - 0.6, -0.6, STONE, M.Limestone)
		P(det, "Abacus", Vector3.new(3.6, 0.4, 3.6), x, FL + HALL + 0.2, -0.6, STONE, M.Limestone, D_)
	end
	-- entablature: architrave, frieze with engraved name, cornice, attic
	P(det, "Architrave", Vector3.new(W + 0.8, 1.4, 0.8), 0, ENT + 0.7, -0.4, STONE, M.Limestone)
	local frieze = P(det, "Frieze", Vector3.new(W - 4, 3.0, 0.3), 0, ENT + 2.9, -0.15, STONE, M.Limestone, D_)
	B.text(frieze, Enum.NormalId.Front, "RBX SAVINGS & TRUST", { font = Enum.Font.Garamond, color = Color3.fromRGB(88, 80, 68), pps = 40, padding = 0.06 })
	P(det, "Cornice", Vector3.new(W + 3, 1.0, 2.6), 0, ENT + 4.9, -1.0, STONE, M.Limestone)
	P(det, "CorniceUnder", Vector3.new(W + 2, 0.5, 1.8), 0, ENT + 4.2, -0.7, STONE_DK, M.Limestone, D_)
	for i = 0, 24 do
		P(det, "Dentil", Vector3.new(0.7, 0.6, 0.6), -W / 2 + 1 + i * (W - 2) / 24, ENT + 3.9, -0.6, STONE, M.Limestone, D_)
	end
	P(det, "AtticCap", Vector3.new(W + 0.6, 0.5, 1.8), 0, TOP + 0.25, 0.4, STONE, M.Limestone, D_)
	-- window surrounds + glazing
	for _, sx in ipairs({ -1, 1 }) do
		local wcf = cf * CFrame.new(sx * winX, FL + 3 + winH / 2, 0.9)
		B.window(det, wcf, winW, winH, 1.5, { frame = 0.35, frameColor = BRONZE, cols = 2, rows = 4, tint = Color3.fromRGB(80, 92, 96), transparency = 0.45, sill = true, sillColor = STONE })
		P(det, "Keystone", Vector3.new(1.4, 1.8, 0.5), sx * winX, FL + 3 + winH + 0.6, -0.15, STONE_DK, M.Limestone, D_)
		P(det, "Surround", Vector3.new(0.6, winH + 1, 0.4), sx * winX - winW / 2 - 0.3, FL + 3 + winH / 2, -0.1, STONE_DK, M.Limestone, D_)
		P(det, "Surround", Vector3.new(0.6, winH + 1, 0.4), sx * winX + winW / 2 + 0.3, FL + 3 + winH / 2, -0.1, STONE_DK, M.Limestone, D_)
	end
	-- entrance: bronze sliding doors + transom with name plate
	local dh = doorH - 3
	for _, sgn in ipairs({ -1, 1 }) do
		local leaf = B.model(det, "DoorLeaf")
		local lcf = cf * CFrame.new(sgn * doorW / 4, FL + dh / 2, 1.0)
		B.window(leaf, lcf, doorW / 2, dh, 0.4, { frame = 0.5, frameColor = BRONZE, rows = 2, tint = Color3.fromRGB(96, 106, 108), transparency = 0.55 })
		for _, d in ipairs(leaf:GetDescendants()) do if d:IsA("BasePart") then d.CanCollide = d.Name == "WindowGlass" end end
		leaf.PrimaryPart = leaf:FindFirstChild("WindowGlass")
		leaf:SetAttribute("Group", "Bank_Entry")
		leaf:SetAttribute("Slide", Vector3.new(sgn * (doorW / 2 - 0.4), 0, 0))
		leaf:SetAttribute("Radius", 12)
		B.tag(leaf, "AutoDoor")
	end
	B.window(det, cf * CFrame.new(0, FL + dh + 1.5, 1.0), doorW, 3, 1.5, { frame = 0.4, frameColor = BRONZE, cols = 3, tint = Color3.fromRGB(96, 106, 108), transparency = 0.5 })
	P(det, "DoorHead", Vector3.new(doorW + 2, 1.2, 0.6), 0, FL + doorH + 0.6, -0.2, STONE_DK, M.Limestone, D_)
	P(det, "Threshold", Vector3.new(doorW, 0.2, 2), 0, FL + 0.14, 0.8, Color3.fromRGB(70, 66, 60), M.Granite, D_)

	-- side + back walls, roof
	for _, sx in ipairs({ -1, 1 }) do
		local scf = cf * CFrame.new(sx * (W / 2 - 0.75), FL, D / 2) * CFrame.Angles(0, math.rad(90), 0)
		local sops = { { x = -8, y = 4, w = 5, h = 11 }, { x = 8, y = 4, w = 5, h = 11 } }
		B.wall(shell, "SideWall", scf, D - 3, TOP - FL, 1.5, sops, STONE, M.Limestone)
		for _, o in ipairs(sops) do
			local wcf = scf * CFrame.new(o.x, o.y + o.h / 2, 0)
			B.window(det, wcf, o.w, o.h, 1.5, { frame = 0.3, frameColor = BRONZE, cols = 2, rows = 3, tint = Color3.fromRGB(80, 92, 96), transparency = 0.45 })
		end
		P(det, "QuoinCol", Vector3.new(1.0, TOP - FL, 1.0), sx * (W / 2 - 0.2), FL + (TOP - FL) / 2, 0.2, STONE_DK, M.Limestone, D_)
	end
	B.wall(shell, "BackWall", cf * CFrame.new(0, FL, D - 0.75), W, TOP - FL, 1.5, { { x = W / 2 - 6, y = 0, w = 4, h = 8 } }, STONE, M.Limestone)
	P(det, "BackDoor", Vector3.new(4, 8, 0.3), W / 2 - 6, FL + 4, D - 0.35, Color3.fromRGB(60, 62, 62), M.DiamondPlate)
	P(shell, "Roof", Vector3.new(W - 3, 0.8, D - 3), 0, FL + HALL + 1.5, D / 2, Color3.fromRGB(46, 46, 48), M.Slate)
P(shell, "Ceiling", Vector3.new(W - 3, 0.4, D - 3), 0, FL + HALL - 0.2, D / 2, Color3.fromRGB(104, 97, 86), M.Plaster, { CastShadow = false })

	-- ===== banking hall: chequered marble, mahogany dado, verde pilasters, coffered ceiling, brass =====
	local F = FL
	local IX, Z0, Z1 = W / 2 - 1.5, 1.5, D - 1.5      -- inner wall faces
	local CEIL = F + HALL - 0.4                        -- underside of the ceiling slab
	local TOPL = HALL - 0.4                            -- the same, relative to the floor
	local CZ = 33                                      -- teller counter line
	local WOOD = Color3.fromRGB(74, 40, 26)
	local WOOD_LT = Color3.fromRGB(88, 50, 32)
	local WOOD_DK = Color3.fromRGB(46, 25, 16)
	local MARBLE_LT = Color3.fromRGB(168, 160, 146)
	local MARBLE_DK = Color3.fromRGB(40, 46, 42)
	local BLACK_MARBLE = Color3.fromRGB(32, 32, 34)
	local LINING = Color3.fromRGB(124, 116, 101)
	local BEAM = Color3.fromRGB(132, 124, 108)
	local GILT = Color3.fromRGB(132, 104, 58)
	local LEATHER = Color3.fromRGB(76, 24, 22)
	local GREEN_GLASS = Color3.fromRGB(26, 92, 58)
	local STEEL = Color3.fromRGB(62, 64, 66)
	local WARM = Color3.fromRGB(255, 204, 148)
	local BRASS = Color3.fromRGB(128, 100, 56)        -- aged, not polished
	local LT, WH = 0.1, 2.8
	-- round rod between two lot-space points
	local function rod(n, a, b, d, col, mat, props)
		local wa, wb = (cf * CFrame.new(a)).Position, (cf * CFrame.new(b)).Position
		return B.cylX(int, n, d, (wb - wa).Magnitude, CFrame.lookAt((wa + wb) / 2, wb) * CFrame.Angles(0, math.rad(90), 0), col, mat, props or D_)
	end
	-- a frame on each inner wall face: u runs along the wall (z on the sides, x on the ends), d is the distance out into the room
	local WALLS = {
		L = { base = CFrame.new(-IX, F, 0) * CFrame.Angles(0, math.rad(-90), 0), sgn = 1 },
		R = { base = CFrame.new(IX, F, 0) * CFrame.Angles(0, math.rad(90), 0), sgn = -1 },
		F = { base = CFrame.new(0, F, Z0) * CFrame.Angles(0, math.rad(180), 0), sgn = -1 },
		B = { base = CFrame.new(0, F, Z1), sgn = 1 },
	}
	local function WL(wall, u, y, d) local w = WALLS[wall]; return w.base * CFrame.new(w.sgn * u, y, -d) end
	local function WP(wall, n, size, u, y, d, col, mat, props)
		return B.part(int, n, size, cf * WL(wall, u, y, d), col, mat, props)
	end

	local vol = P(int, "InteriorVolume", Vector3.new(W - 3, HALL, D - 3), 0, F + HALL / 2, D / 2, Color3.new(), M.SmoothPlastic, { Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false })
	B.tag(vol, "InteriorVolume"); B.tag(vol, "SafeZone")

	-- floor: verde bed, chequered marble field with a brass fillet, oak boards on the staff side, a runner to the counter
	P(int, "FloorBed", Vector3.new(W - 3, 0.1, D - 3), 0, F + 0.05, D / 2, MARBLE_DK, M.Marble, D_)
	local T, FX0, FZ0, NX, NZ = 2.75, -22, 3, 16, 10
	for i = 0, NX - 1 do
		for k = 0, NZ - 1 do
			if (i + k) % 2 == 0 then
				P(int, "FloorTile", Vector3.new(T, 0.03, T), FX0 + (i + 0.5) * T, F + 0.115, FZ0 + (k + 0.5) * T, MARBLE_LT, M.Marble, D_)
			end
		end
	end
	local fz1 = FZ0 + NZ * T
	P(int, "FloorFillet", Vector3.new(NX * T + 0.8, 0.03, 0.15), 0, F + 0.112, FZ0 - 0.4, BRASS, M.Metal, D_)
	P(int, "FloorFillet", Vector3.new(NX * T + 0.8, 0.03, 0.15), 0, F + 0.112, fz1 + 0.4, BRASS, M.Metal, D_)
	for _, sx in ipairs({ -1, 1 }) do
		P(int, "FloorFillet", Vector3.new(0.15, 0.03, fz1 - FZ0 + 0.8), sx * (NX * T / 2 + 0.4), F + 0.114, (FZ0 + fz1) / 2, BRASS, M.Metal, D_)
	end
	P(int, "StaffFloor", Vector3.new(W - 3, 0.04, Z1 - (CZ + 1.5)), 0, F + 0.12, (Z1 + CZ + 1.5) / 2, Color3.fromRGB(92, 62, 42), Enum.Material.WoodPlanks, D_)
	P(int, "RunnerBorder", Vector3.new(6.4, 0.04, 20), 0, F + 0.15, 12, Color3.fromRGB(56, 18, 18), M.Fabric, D_)
	P(int, "Runner", Vector3.new(5.4, 0.04, 19.4), 0, F + 0.16, 12, Color3.fromRGB(94, 26, 26), M.Fabric, D_)

	-- plaster lining over the stone, cut around every opening
	local function lining(wall, a0, a1, y0, y1)
		WP(wall, "Lining", Vector3.new(a1 - a0, y1 - y0, LT), (a0 + a1) / 2, (y0 + y1) / 2, LT / 2, LINING, M.Plaster, D_)
	end
	for _, s in ipairs({ "L", "R" }) do
		lining(s, Z0, 16.5, 0.1, TOPL); lining(s, 21.5, 32.5, 0.1, TOPL); lining(s, 37.5, Z1, 0.1, TOPL)
		for _, wz in ipairs({ 19, 35 }) do lining(s, wz - 2.5, wz + 2.5, 0.1, 4); lining(s, wz - 2.5, wz + 2.5, 15, TOPL) end
	end
	for _, r in ipairs({ { -IX, -15.1 }, { -9.1, -3.5 }, { 3.5, 9.1 }, { 15.1, IX } }) do lining("F", r[1], r[2], 0.1, TOPL) end
	lining("F", -3.5, 3.5, 12, TOPL)
	for _, r in ipairs({ { -15.1, -9.1 }, { 9.1, 15.1 } }) do lining("F", r[1], r[2], 0.1, 3); lining("F", r[1], r[2], 16, TOPL) end
	lining("B", -IX, 17, 0.1, TOPL); lining("B", 21, IX, 0.1, TOPL); lining("B", 17, 21, 8, TOPL)

	-- mahogany dado: skirting, fielded panels, moulded chair rail
	local function dado(wall, a0, a1)
		local len, mid = a1 - a0, (a0 + a1) / 2
		WP(wall, "DadoBoard", Vector3.new(len, WH - 0.1, 0.2), mid, 0.1 + (WH - 0.1) / 2, LT + 0.1, WOOD, M.Wood, D_)
		WP(wall, "Skirting", Vector3.new(len, 0.55, 0.32), mid, 0.375, LT + 0.16, WOOD_DK, M.Wood, D_)
		WP(wall, "ChairRail", Vector3.new(len, 0.22, 0.42), mid, WH + 0.01, LT + 0.21, WOOD_DK, M.Wood, D_)
		WP(wall, "RailBead", Vector3.new(len, 0.08, 0.3), mid, WH - 0.18, LT + 0.15, WOOD_DK, M.Wood, D_)
		local n = math.max(1, math.floor(len / 2.6 + 0.5))
		local pitch = len / n
		for i = 0, n - 1 do
			local u = a0 + (i + 0.5) * pitch
			WP(wall, "PanelBevel", Vector3.new(pitch - 0.55, 1.6, 0.04), u, 1.62, LT + 0.22, WOOD_DK, M.Wood, D_)
			WP(wall, "Panel", Vector3.new(pitch - 0.85, 1.3, 0.06), u, 1.62, LT + 0.24, WOOD_LT, M.Wood, D_)
		end
	end
	dado("L", Z0, 37.55); dado("R", Z0, Z1)
	dado("F", -IX + 0.52, -3.5); dado("F", 3.5, IX - 0.52)
	dado("B", -IX + 0.52, -6.9); dado("B", 6.9, 17); dado("B", 21, IX - 0.52)

	-- verde antico pilasters with gilt-necked capitals; brass tulip sconces on the side walls
	local function pilaster(wall, u, sconce)
		WP(wall, "PilasterPlinth", Vector3.new(2.3, 3.3, 0.75), u, 1.75, LT + 0.375, MARBLE_LT, M.Marble)
		WP(wall, "PilasterShaft", Vector3.new(1.7, 10.7, 0.5), u, 8.75, LT + 0.25, MARBLE_DK, M.Marble, D_)
		for k = -1, 1 do
			WP(wall, "Reed", Vector3.new(0.14, 10.1, 0.06), u + k * 0.5, 8.75, LT + 0.53, Color3.fromRGB(58, 66, 60), M.Marble, D_)
		end
		WP(wall, "CapitalGilt", Vector3.new(1.9, 0.18, 0.58), u, 14.1, LT + 0.29, GILT, M.Metal, D_)
		WP(wall, "Capital", Vector3.new(2.3, 0.85, 0.75), u, 14.6, LT + 0.375, MARBLE_LT, M.Marble, D_)
		if sconce then
			WP(wall, "SconcePlate", Vector3.new(0.55, 1.0, 0.08), u, 9.0, LT + 0.54, BRASS, M.Metal, D_)
			local p0 = WL(wall, u, 9.0, LT + 0.58).Position
			local p1 = WL(wall, u, 8.7, LT + 1.15).Position
			local p2 = WL(wall, u, 9.35, LT + 1.4).Position
			rod("SconceArm", p0, p1, 0.1, BRASS, M.Metal); rod("SconceArm", p1, p2, 0.1, BRASS, M.Metal)
			B.cyl(int, "SconceCup", 0.32, 0.14, cf * CFrame.new(p2), BRASS, M.Metal, D_)
			local tulip = B.ball(int, "SconceTulip", 0.62, cf * CFrame.new(p2 + Vector3.new(0, 0.38, 0)), Color3.fromRGB(240, 222, 196), M.Glass, B.merge(D_, { Transparency = 0.25 }))
			B.ball(int, "SconceBulb", 0.26, cf * CFrame.new(p2 + Vector3.new(0, 0.34, 0)), WARM, M.Neon, D_)
			B.pointLight(tulip, WARM, 0.55, 13)
		end
	end
	for _, s in ipairs({ "L", "R" }) do
		for _, z in ipairs({ 4.2, 13.6, 26.5 }) do pilaster(s, z, true) end
	end
	for _, x in ipairs({ -19.3, -6.3, 6.3, 19.3 }) do pilaster("F", x, false) end
	for _, x in ipairs({ -8.6, 8.6 }) do pilaster("B", x, false) end

	-- crown cornice on the sides and back; a slim band over the tall front windows
	local function cornice(wall, a0, a1)
		local len, mid = a1 - a0, (a0 + a1) / 2
		WP(wall, "Cornice", Vector3.new(len, TOPL - 15.3, 1.0), mid, (15.3 + TOPL) / 2, LT + 0.5, BEAM, M.Plaster, D_)
		WP(wall, "CorniceBed", Vector3.new(len, 0.3, 0.55), mid, 15.15, LT + 0.275, BEAM, M.Plaster, D_)
		WP(wall, "CorniceGilt", Vector3.new(len, 0.1, 0.62), mid, 15.27, LT + 0.31, GILT, M.Metal, D_)
	end
	cornice("L", Z0, Z1); cornice("R", Z0, Z1)
	cornice("B", -IX + LT + 1.0, IX - LT - 1.0)
	WP("F", "FrontBand", Vector3.new(2 * IX - 2.2, 0.5, 0.6), 0, TOPL - 0.25, LT + 0.3, BEAM, M.Plaster, D_)

	-- coffered ceiling: deep beams on a 6 x 8 grid with gilt soffit fillets, a moulded ring and rosette in every coffer
	local NXc, NZc, BD = 6, 8, 1.2
	local px, pz = 2 * IX / NXc, (Z1 - Z0) / NZc
	for i = 1, NXc - 1 do
		local x = -IX + i * px
		P(int, "Beam", Vector3.new(0.9, BD, Z1 - Z0), x, CEIL - BD / 2, (Z0 + Z1) / 2, BEAM, M.Plaster, D_)
		P(int, "BeamGilt", Vector3.new(0.28, 0.05, Z1 - Z0), x, CEIL - BD - 0.02, (Z0 + Z1) / 2, GILT, M.Metal, D_)
	end
	for k = 1, NZc - 1 do
		local z = Z0 + k * pz
		P(int, "Beam", Vector3.new(2 * IX, BD - 0.03, 0.9), 0, CEIL - (BD - 0.03) / 2, z, BEAM, M.Plaster, D_)
		P(int, "BeamGilt", Vector3.new(2 * IX, 0.05, 0.28), 0, CEIL - BD + 0.01, z, GILT, M.Metal, D_)
	end
	for i = 0, NXc - 1 do
		for k = 0, NZc - 1 do
			local x, z = -IX + (i + 0.5) * px, Z0 + (k + 0.5) * pz
			local ax, az = px - 3.3, pz - 3.3
			P(int, "CofferMould", Vector3.new(ax, 0.16, 0.22), x, CEIL - 0.08, z - az / 2, BEAM, M.Plaster, D_)
			P(int, "CofferMould", Vector3.new(ax, 0.16, 0.22), x, CEIL - 0.08, z + az / 2, BEAM, M.Plaster, D_)
			P(int, "CofferMould", Vector3.new(0.22, 0.15, az + 0.22), x - ax / 2, CEIL - 0.075, z, BEAM, M.Plaster, D_)
			P(int, "CofferMould", Vector3.new(0.22, 0.15, az + 0.22), x + ax / 2, CEIL - 0.075, z, BEAM, M.Plaster, D_)
			B.cyl(int, "Rosette", 1.1, 0.1, cf * CFrame.new(x, CEIL - 0.05, z), GILT, M.Metal, D_)
		end
	end

	-- two brass chandeliers hung from beam crossings over the public floor
	local function chandelier(x, z)
		local top = CEIL - BD
		B.cyl(int, "CeilingMedallion", 2.6, 0.12, cf * CFrame.new(x, top - 0.06, z), GILT, M.Metal, D_)
		B.cyl(int, "ChandelierChain", 0.12, top - (F + 11.2), cf * CFrame.new(x, (top + F + 11.2) / 2, z), BRASS, M.Metal, D_)
		B.ball(int, "ChandelierCrown", 0.8, cf * CFrame.new(x, F + 11.2, z), BRASS, M.Metal, D_)
		B.cyl(int, "ChandelierStem", 0.34, 2.6, cf * CFrame.new(x, F + 9.8, z), BRASS, M.Metal, D_)
		local bowl = B.ball(int, "ChandelierBowl", 1.3, cf * CFrame.new(x, F + 8.7, z), BRASS, M.Metal, D_)
		B.cyl(int, "ChandelierFinial", 0.3, 0.7, cf * CFrame.new(x, F + 7.95, z), BRASS, M.Metal, D_)
		B.ball(int, "ChandelierDrop", 0.36, cf * CFrame.new(x, F + 7.5, z), BRASS, M.Metal, D_)
		B.pointLight(bowl, WARM, 1.5, 38, true)
		for tier, spec in ipairs({ { n = 8, r = 2.3, y = F + 8.8 }, { n = 6, r = 1.35, y = F + 9.9 } }) do
			for j = 0, spec.n - 1 do
				local a = (j + (tier - 1) * 0.5) / spec.n * math.pi * 2
				local ex, ez = x + math.cos(a) * spec.r, z + math.sin(a) * spec.r
				local mid = Vector3.new(x + math.cos(a) * spec.r * 0.6, spec.y - 0.35, z + math.sin(a) * spec.r * 0.6)
				rod("ChandelierArm", Vector3.new(x, spec.y + 0.05, z), mid, 0.12, BRASS, M.Metal)
				rod("ChandelierArm", mid, Vector3.new(ex, spec.y, ez), 0.12, BRASS, M.Metal)
				B.cyl(int, "CandleCup", 0.42, 0.16, cf * CFrame.new(ex, spec.y + 0.08, ez), BRASS, M.Metal, D_)
				B.cyl(int, "Candle", 0.17, 0.55, cf * CFrame.new(ex, spec.y + 0.43, ez), Color3.fromRGB(232, 224, 206), M.SmoothPlastic, D_)
				B.ball(int, "CandleBulb", 0.2, cf * CFrame.new(ex, spec.y + 0.8, ez), WARM, M.Neon, D_)
				B.ball(int, "Crystal", 0.16, cf * CFrame.new(ex, spec.y - 0.2, ez), Color3.fromRGB(220, 224, 226), M.Glass, B.merge(D_, { Transparency = 0.3 }))
			end
		end
	end
	chandelier(0, Z0 + pz); chandelier(0, Z0 + 3 * pz)
	-- enamel pendants over the staff side
	for _, x in ipairs({ -IX + 1.5 * px, IX - 1.5 * px }) do
		local z = Z0 + 6.5 * pz
		B.cyl(int, "PendantRod", 0.08, CEIL - (F + 11.5), cf * CFrame.new(x, (CEIL + F + 11.5) / 2, z), BRASS, M.Metal, D_)
		B.cyl(int, "PendantCap", 0.6, 0.35, cf * CFrame.new(x, F + 11.45, z), Color3.fromRGB(30, 64, 48), M.SmoothPlastic, D_)
		B.cyl(int, "PendantShade", 1.9, 0.35, cf * CFrame.new(x, F + 11.1, z), Color3.fromRGB(30, 64, 48), M.SmoothPlastic, D_)
		local bulb = B.ball(int, "PendantBulb", 0.45, cf * CFrame.new(x, F + 10.85, z), WARM, M.Neon, D_)
		B.pointLight(bulb, WARM, 0.75, 20, true)
	end

	-- teller counter: panelled mahogany, black marble top, brass foot rail
	P(int, "Counter", Vector3.new(36, 4.2, 3), 0, F + 2.1, CZ, WOOD, M.Wood)
	P(int, "CounterPlinth", Vector3.new(36.4, 0.5, 3.3), 0, F + 0.35, CZ, WOOD_DK, M.Wood, D_)
	P(int, "CounterCornice", Vector3.new(36.3, 0.25, 3.25), 0, F + 4.08, CZ, WOOD_DK, M.Wood, D_)
	P(int, "CounterTop", Vector3.new(36.6, 0.35, 3.6), 0, F + 4.37, CZ, BLACK_MARBLE, M.Marble, D_)
	for i = -4, 4 do
		P(int, "CounterPanel", Vector3.new(3.2, 2.6, 0.1), i * 4, F + 2.25, CZ - 1.55, WOOD_DK, M.Wood, D_)
		P(int, "CounterPanelRaised", Vector3.new(2.5, 1.9, 0.06), i * 4, F + 2.25, CZ - 1.62, WOOD_LT, M.Wood, D_)
	end
	for i = -5, 4 do
		P(int, "CounterStile", Vector3.new(0.45, 3.3, 0.14), i * 4 + 2, F + 2.25, CZ - 1.57, WOOD, M.Wood, D_)
	end
	rod("FootRail", Vector3.new(-17.5, F + 0.75, CZ - 2.05), Vector3.new(17.5, F + 0.75, CZ - 2.05), 0.22, BRASS, M.Metal)
	for x = -17, 17, 5.666 do
		rod("FootRailBracket", Vector3.new(x, F + 0.75, CZ - 2.05), Vector3.new(x, F + 0.95, CZ - 1.6), 0.1, BRASS, M.Metal)
	end
	-- brass grille screen with three teller windows
	local GRILLE_H = 5
	for i = -17, 17, 1.0 do
		local isWindow = (math.abs(i) <= 2) or (math.abs(i - 11) <= 2) or (math.abs(i + 11) <= 2)
		if not isWindow then
			B.cyl(int, "GrilleBar", 0.18, GRILLE_H, cf * CFrame.new(i, F + 4.55 + GRILLE_H / 2, CZ), BRASS, M.Metal, D_)
		end
	end
	P(int, "GrilleTop", Vector3.new(36, 0.6, 0.6), 0, F + 4.55 + GRILLE_H + 0.3, CZ, BRASS, M.Metal, D_)
	for _, wx in ipairs({ -11, 0, 11 }) do
		P(int, "WindowArch", Vector3.new(4.6, 0.5, 0.6), wx, F + 8.2, CZ, BRASS, M.Metal, D_)
		local plate = P(int, "TellerPlate", Vector3.new(3, 0.6, 0.1), wx, F + 8.8, CZ - 0.35, Color3.fromRGB(28, 28, 30), M.SmoothPlastic, D_)
		B.text(plate, Enum.NormalId.Front, wx == 0 and "TELLER" or "DEPOSITS", { font = Enum.Font.Bodoni, color = C.gold, pps = 50 })
		P(int, "Glass", Vector3.new(3.8, 3.4, 0.1), wx, F + 6.3, CZ + 0.2, Color3.fromRGB(180, 200, 204), M.Glass, B.merge(D_, { Transparency = 0.75 }))
		P(int, "DealTray", Vector3.new(2, 0.15, 1.2), wx, F + 4.6, CZ - 1.2, BRASS, M.Metal, D_)
	end
	-- double-faced bracket clock over the centre window (stopped at ten past ten)
	local clockY = F + 11.55
	P(int, "ClockBracket", Vector3.new(0.6, 0.35, 0.5), 0, F + 10.3, CZ, BRASS, M.Metal, D_)
	local ccf = cf * CFrame.new(0, clockY, CZ) * CFrame.Angles(0, math.rad(90), 0)
	B.cylX(int, "ClockCase", 2.5, 0.6, ccf, BRASS, M.Metal, D_)
	B.cylX(int, "ClockFace", 2.1, 0.62, ccf, Color3.fromRGB(226, 218, 196), M.SmoothPlastic, D_)
	for _, s in ipairs({ -1, 1 }) do
		for h = 0, 11 do
			local a = h / 12 * math.pi * 2
			B.part(int, "ClockMark", Vector3.new(0.07, h % 3 == 0 and 0.26 or 0.16, 0.02), cf * CFrame.new(0, clockY, CZ + s * 0.315) * CFrame.Angles(0, 0, -s * a) * CFrame.new(0, 0.86, 0), Color3.fromRGB(30, 28, 26), M.SmoothPlastic, D_)
		end
		for _, hand in ipairs({ { a = 300, len = 0.55, w = 0.1 }, { a = 60, len = 0.82, w = 0.07 } }) do
			B.part(int, "ClockHand", Vector3.new(hand.w, hand.len, 0.02), cf * CFrame.new(0, clockY, CZ + s * 0.33) * CFrame.Angles(0, 0, -s * math.rad(hand.a)) * CFrame.new(0, hand.len / 2 - 0.08, 0), Color3.fromRGB(24, 22, 20), M.Metal, D_)
		end
	end
	-- teller (interaction point) at the centre window, customer side
	local teller = P(bank, "TellerInteract", Vector3.new(4, 4, 1), 0, F + 3, CZ - 2.5, Color3.new(), M.SmoothPlastic, { Transparency = 1, CanCollide = false, CanTouch = false })
	B.prompt(teller, "Bank", "Teller", 9)

	-- clerk desks behind the counter, each with a banker's lamp, ledger and chair
	for _, x in ipairs({ -12, 0, 12 }) do
		P(int, "ClerkDesk", Vector3.new(5, 3.2, 2.4), x, F + 1.6, CZ + 5, WOOD, M.Wood)
		P(int, "ClerkDeskTop", Vector3.new(5.4, 0.2, 2.8), x, F + 3.3, CZ + 5, WOOD_DK, M.Wood, D_)
		B.cyl(int, "LampBase", 0.7, 0.08, cf * CFrame.new(x - 1.3, F + 3.44, CZ + 4.7), BRASS, M.Metal, D_)
		B.cyl(int, "LampStem", 0.12, 0.45, cf * CFrame.new(x - 1.3, F + 3.68, CZ + 4.7), BRASS, M.Metal, D_)
		local shade = B.cylX(int, "BankerLampShade", 0.55, 1.4, cf * CFrame.new(x - 1.3, F + 4.05, CZ + 4.7), GREEN_GLASS, M.Glass, B.merge(D_, { Transparency = 0.12 }))
		B.pointLight(shade, WARM, 0.6, 8)
		P(int, "Ledger", Vector3.new(1.6, 0.15, 1.2), x + 1, F + 3.47, CZ + 4.8, Color3.fromRGB(90, 30, 28), M.Leather, D_)
		P(int, "ChairSeat", Vector3.new(1.8, 0.25, 1.7), x, F + 1.75, CZ + 7.2, WOOD, M.Wood, D_)
		P(int, "ChairBack", Vector3.new(1.8, 1.6, 0.2), x, F + 2.75, CZ + 8.0, WOOD, M.Wood, D_)
		for _, lx in ipairs({ -0.75, 0.75 }) do
			for _, lz in ipairs({ -0.7, 0.7 }) do
				B.cyl(int, "ChairLeg", 0.18, 1.55, cf * CFrame.new(x + lx, F + 0.88, CZ + 7.2 + lz), WOOD_DK, M.Wood, D_)
			end
		end
	end

	-- vault: steel surround, round door, hinges
	local vz = D - 1.6
	P(int, "VaultFrame", Vector3.new(13.6, 13.2, 0.4), 0, F + 6.7, Z1 - LT - 0.2, STEEL, M.Metal)
	B.cylX(int, "VaultRing", 12, 1.0, cf * CFrame.new(0, F + 6.5, vz) * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(110, 112, 114), M.Metal)
	B.cylX(int, "VaultDoor", 10.6, 1.2, cf * CFrame.new(0, F + 6.5, vz - 0.4) * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(150, 152, 154), M.DiamondPlate)
	B.cylX(int, "VaultHub", 2.2, 0.6, cf * CFrame.new(0, F + 6.5, vz - 1.2) * CFrame.Angles(0, math.rad(90), 0), BRASS, M.Metal, D_)
	for k = 0, 2 do
		P(int, "VaultSpoke", Vector3.new(0.4, 6, 0.4), 0, F + 6.5, vz - 1.5, BRASS, M.Metal, D_, CFrame.Angles(0, 0, math.rad(k * 60)))
	end
	for k = 0, 7 do
		local a = math.rad(k * 45)
		B.cylX(int, "VaultBolt", 0.7, 0.6, cf * CFrame.new(math.cos(a) * 4.2, F + 6.5 + math.sin(a) * 4.2, vz - 1.1) * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(90, 92, 94), M.Metal, D_)
	end
	for _, y in ipairs({ F + 3.4, F + 9.6 }) do
		B.cyl(int, "VaultHinge", 0.9, 1.5, cf * CFrame.new(6.0, y, vz - 1.0), Color3.fromRGB(92, 94, 96), M.Metal, D_)
		P(int, "VaultHingeStrap", Vector3.new(1.6, 0.7, 0.3), 5.0, y, vz - 0.95, Color3.fromRGB(92, 94, 96), M.Metal, D_)
	end

	-- safe-deposit wall (west, behind the counter, clear of the window)
	P(int, "DepositCabinet", Vector3.new(0.35, 9.4, 14.9), -IX + LT + 0.175, F + 5.2, 45, STEEL, M.Metal)
	P(int, "DepositCap", Vector3.new(0.75, 0.35, 15.2), -IX + LT + 0.375, F + 10.05, 45, WOOD_DK, M.Wood, D_)
	P(int, "DepositPlinth", Vector3.new(0.7, 0.45, 15.2), -IX + LT + 0.35, F + 0.32, 45, WOOD_DK, M.Wood, D_)
	for r = 0, 5 do
		for c = 0, 6 do
			local y, z = F + 1.6 + r * 1.45, 38.5 + c * 2.0
			P(int, "DepositBox", Vector3.new(0.3, 1.3, 1.9), -W / 2 + 1.95, y, z, Color3.fromRGB(170, 140, 84), M.Metal, D_)
			P(int, "BoxKey", Vector3.new(0.04, 0.14, 0.1), -W / 2 + 2.12, y, z, Color3.fromRGB(40, 36, 30), M.Metal, D_)
		end
	end
	-- oak filing cabinets (east, behind the counter)
	for c = 0, 3 do
		local z = 40.4 + c * 2.55
		P(int, "FilingCabinet", Vector3.new(2.2, 4.6, 2.45), IX - LT - 1.1, F + 2.4, z, WOOD, M.Wood)
		P(int, "FilingTop", Vector3.new(2.35, 0.12, 2.55), IX - LT - 1.15, F + 4.76, z, WOOD_DK, M.Wood, D_)
		for d = 0, 3 do
			local y = F + 1.05 + d * 1.05
			P(int, "Drawer", Vector3.new(0.06, 0.92, 2.1), IX - LT - 2.23, y, z, WOOD_LT, M.Wood, D_)
			P(int, "DrawerPull", Vector3.new(0.08, 0.1, 0.55), IX - LT - 2.29, y + 0.22, z, BRASS, M.Metal, D_)
			P(int, "CardHolder", Vector3.new(0.05, 0.18, 0.42), IX - LT - 2.27, y + 0.02, z, BRASS, M.Metal, D_)
		end
	end

	-- public floor: two double-sided writing desks either side of the runner
	for _, sx in ipairs({ -1, 1 }) do
		local x, z = sx * 9.5, 13.5
		P(int, "DeskPlinth", Vector3.new(2.8, 0.4, 6.0), x, F + 0.3, z, WOOD_DK, M.Wood)
		P(int, "DeskPedestal", Vector3.new(2.4, 2.8, 5.6), x, F + 1.9, z, WOOD, M.Wood)
		P(int, "DeskTop", Vector3.new(4.4, 0.26, 7.0), x, F + 3.43, z, BLACK_MARBLE, M.Marble)
		P(int, "DeskSpine", Vector3.new(0.45, 0.85, 6.4), x, F + 3.985, z, WOOD, M.Wood, D_)
		P(int, "DeskSpineCap", Vector3.new(0.6, 0.1, 6.6), x, F + 4.46, z, WOOD_DK, M.Wood, D_)
		for _, d in ipairs({ -1, 1 }) do
			for _, j in ipairs({ -1, 1 }) do
				P(int, "DeskPanel", Vector3.new(0.06, 1.9, 2.3), x + d * 1.23, F + 1.9, z + j * 1.35, WOOD_LT, M.Wood, D_)
				P(int, "Blotter", Vector3.new(1.3, 0.03, 2.4), x + d * 1.4, F + 3.575, z + j * 1.6, Color3.fromRGB(34, 58, 44), M.Leather, D_)
			end
			B.ball(int, "Inkwell", 0.3, cf * CFrame.new(x + d * 0.6, F + 3.7, z), Color3.fromRGB(20, 22, 26), M.Glass, D_)
			rod("Pen", Vector3.new(x + d * 0.6, F + 3.78, z + 0.05), Vector3.new(x + d * 0.85, F + 4.25, z + 0.35), 0.05, Color3.fromRGB(18, 18, 18), M.SmoothPlastic)
		end
		for _, j in ipairs({ -1, 1 }) do
			B.cyl(int, "LampBase", 0.5, 0.06, cf * CFrame.new(x, F + 4.54, z + j * 2.0), BRASS, M.Metal, D_)
			B.cyl(int, "LampStem", 0.1, 0.5, cf * CFrame.new(x, F + 4.82, z + j * 2.0), BRASS, M.Metal, D_)
			local shade = B.cylX(int, "BankerLampShade", 0.5, 1.1, cf * CFrame.new(x, F + 5.15, z + j * 2.0) * CFrame.Angles(0, math.rad(90), 0), GREEN_GLASS, M.Glass, B.merge(D_, { Transparency = 0.12 }))
			B.pointLight(shade, WARM, 0.45, 9)
		end
	end

	-- buttoned leather benches between the side pilasters
	local function bench(sx, z, len)
		local function BX(d) return sx * (IX - LT - d) end
		for _, dz in ipairs({ -len / 2 + 0.3, len / 2 - 0.3 }) do
			for _, d in ipairs({ 0.7, 2.1 }) do
				B.cyl(int, "BenchLeg", 0.26, 1.0, cf * CFrame.new(BX(d), F + 0.6, z + dz), WOOD_DK, M.Wood, D_)
			end
		end
		P(int, "BenchFrame", Vector3.new(1.8, 0.3, len), BX(1.4), F + 1.25, z, WOOD, M.Wood)
		P(int, "BenchSeat", Vector3.new(1.3, 0.3, len - 0.2), BX(1.6), F + 1.55, z, LEATHER, M.Leather, D_)
		P(int, "BenchBack", Vector3.new(0.4, 1.9, len - 0.2), BX(0.75), F + 2.35, z, LEATHER, M.Leather)
		P(int, "BenchRail", Vector3.new(0.5, 0.2, len), BX(0.75), F + 3.4, z, WOOD_DK, M.Wood, D_)
		for _, e in ipairs({ -1, 1 }) do
			P(int, "BenchArm", Vector3.new(1.8, 0.9, 0.25), BX(1.4), F + 1.85, z + e * (len / 2 - 0.12), WOOD, M.Wood, D_)
		end
		for _, y in ipairs({ F + 2.0, F + 2.75 }) do
			for bz = -len / 2 + 0.6, len / 2 - 0.5, 0.9 do
				B.ball(int, "Button", 0.12, cf * CFrame.new(BX(0.95), y, z + bz), Color3.fromRGB(52, 16, 14), M.Leather, D_)
			end
		end
	end
	for _, sx in ipairs({ -1, 1 }) do
		bench(sx, 8.9, 5.8); bench(sx, 20.0, 7.0)
	end

	-- brass stanchions with sagging velvet ropes form a lane to the centre window
	for _, sx in ipairs({ -1, 1 }) do
		local zs = { 22.6, 25.8, 29.0 }
		for j, z in ipairs(zs) do
			local x = sx * 2.7
			B.cyl(int, "StanchionBase", 1.0, 0.14, cf * CFrame.new(x, F + 0.2, z), BRASS, M.Metal, D_)
			B.cyl(int, "Stanchion", 0.2, 2.9, cf * CFrame.new(x, F + 1.7, z), BRASS, M.Metal, { CastShadow = false })
			B.ball(int, "StanchionTop", 0.38, cf * CFrame.new(x, F + 3.25, z), BRASS, M.Metal, D_)
			if j < #zs then
				local z2 = zs[j + 1]
				local prev = Vector3.new(x, F + 2.95, z)
				for s = 1, 4 do
					local t = s / 4
					local p = Vector3.new(x, F + 2.95 - 2 * t * (1 - t), z + (z2 - z) * t)
					rod("VelvetRope", prev, p, 0.2, Color3.fromRGB(104, 22, 28), M.Fabric)
					prev = p
				end
			end
		end
	end

	-- ATM set into the wall beside the entrance (outside)
	A.atm(cf * CFrame.new(-W / 2 - 3, 0.65, -STEPS + 2) * CFrame.Angles(0, 0, 0), "ATM_Bank")
	return bank
end
