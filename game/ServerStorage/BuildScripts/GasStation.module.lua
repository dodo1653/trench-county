-- Meridian filling station: a 1930s brick "cottage" station with a gabled porte-cochere over the pumps,
-- built in the same heritage language as VELLANO and Liberty Arms. Contracts used by FuelService:
--   World.GasStation.Pumps.Pump_N { Body (+Attachment HoseAnchor), Holster (PumpId, prompt "FuelPrompt"),
--   Nozzle (Model, PrimaryPart "Grip" with Tip/HoseEnd + HolsterWeld), Dial (SurfaceGui "DialGui": "Sale"/"Gallons"),
--   HoseLoop parts (the hanging hose, hidden while the nozzle is out) }
-- Rebuild: require(game.ServerStorage.BuildScripts.GasStation:Clone())()
return function()
	local SS = game:GetService("ServerStorage")
	local B = require(SS.RBXBuilder:Clone())
	local TL = require(SS.BuildScripts.TownLayout:Clone())
	local E = Enum.Material
	local world = workspace.World
	local old = world:FindFirstChild("GasStation"); if old then old:Destroy() end
	local gs = B.model(world, "GasStation")
	local D_ = B.DETAIL
	local cf = TL.lot("MainStreet", 245, -1, 28.0, 0)   -- +z runs away from the street
	local rng = Random.new(1957)
	local function L(x, y, z) return cf * CFrame.new(x, y, z) end
	local function P(parent, n, size, x, y, z, col, mat, props, rot)
		return B.part(parent, n, size, L(x, y, z) * (rot or CFrame.new()), col, mat, props)
	end
	local function rodW(parent, n, a, b, d, col, mat, props)   -- round rod between two world points
		return B.cylX(parent, n, d, (b - a).Magnitude, CFrame.lookAt((a + b) / 2, b) * CFrame.Angles(0, math.rad(90), 0), col, mat, props or D_)
	end
	local BRICK = Color3.fromRGB(112, 64, 50)
	local BRICK_DK = Color3.fromRGB(78, 48, 40)
	local STONE = Color3.fromRGB(160, 152, 136)
	local SLATE = Color3.fromRGB(50, 52, 56)
	local TRIM = Color3.fromRGB(200, 192, 172)      -- cream paintwork
	local GREEN = Color3.fromRGB(34, 50, 42)        -- coach green joinery
	local TIMBER = Color3.fromRGB(56, 40, 30)
	local OXBLOOD = Color3.fromRGB(118, 30, 28)
	local ENAMEL = Color3.fromRGB(210, 202, 182)
	local CHROME = Color3.fromRGB(176, 178, 182)
	local IRON = Color3.fromRGB(30, 31, 33)
	local ASPHALT = Color3.fromRGB(60, 60, 62)
	local CONC = Color3.fromRGB(116, 114, 108)
	local GLASS = Color3.fromRGB(64, 70, 70)
	local WARM = Color3.fromRGB(255, 208, 156)
	local RUBBER = Color3.fromRGB(20, 20, 22)
	local ROT = cf - cf.Position
	local function sash(parent, wcf, w, h, depth)
		B.window(parent, wcf, w, h, depth, { frame = 0.28, frameColor = TRIM, rows = 3, cols = 3, mullion = 0.1, tint = GLASS, transparency = 0.42, sill = true, sillColor = STONE })
	end
	local function lantern(parent, pos, brightness, range)   -- iron-capped glass lantern, lit at night
		B.part(parent, "LanternCap", Vector3.new(1.3, 0.3, 1.3), CFrame.new(pos + Vector3.new(0, 0.85, 0)) * ROT, IRON, E.Metal, D_)
		B.cyl(parent, "LanternFinial", 0.25, 0.6, CFrame.new(pos + Vector3.new(0, 1.3, 0)), IRON, E.Metal, D_)
		B.part(parent, "LanternGlass", Vector3.new(1.0, 1.4, 1.0), CFrame.new(pos) * ROT, Color3.fromRGB(236, 214, 170), E.Glass, B.merge(D_, { Transparency = 0.35 }))
		B.part(parent, "LanternBase", Vector3.new(1.2, 0.2, 1.2), CFrame.new(pos - Vector3.new(0, 0.8, 0)) * ROT, IRON, E.Metal, D_)
		local mantle = B.ball(parent, "Mantle", 0.45, CFrame.new(pos), WARM, E.Neon, D_)
		B.pointLight(mantle, WARM, brightness, range, true)
		B.tag(mantle, "NightLight")
		return mantle
	end

	-- ===================================================================== forecourt
	local fc = B.model(gs, "Forecourt")
	-- 2026-10-19: resized for our 1.65x cars (~22 x 10.4 studs): ~20.6 clear each side of the island (car + room to open
	-- the door and stand at the pump), the service bay moved 18 west to make room, forecourt widened to x -30..45
	P(fc, "Asphalt", Vector3.new(75, 0.3, 38), 7.5, 0.15, 9, ASPHALT, E.Asphalt)                    -- x -30..45, z -10..28
	P(fc, "ServiceApron", Vector3.new(48, 0.04, 21), -4, 0.32, 18.5, CONC, E.Concrete, D_)          -- under the canopy
	P(fc, "BayApron", Vector3.new(22, 0.34, 2.4), 32, 0.17, 29.1, CONC, E.Concrete)
	for i = 1, 7 do   -- patched asphalt and oil where cars stand
		P(fc, "Patch", Vector3.new(rng:NextNumber(3, 7), 0.02, rng:NextNumber(2, 5)), rng:NextNumber(-26, 40), 0.305 + i * 0.001, rng:NextNumber(-7, 6),
			Color3.fromRGB(48, 48, 50), E.Asphalt, B.merge(D_, { Transparency = 0.2 }))
	end
	for i = 1, 8 do
		local x = ({ -16, 8 })[i % 2 + 1] + rng:NextNumber(-1.2, 1.2)     -- where cars stand in each lane
		B.cyl(fc, "OilStain", rng:NextNumber(1.0, 2.2), 0.02, L(x, 0.345 + i * 0.002, rng:NextNumber(11, 22)), Color3.fromRGB(26, 24, 22), E.SmoothPlastic, B.merge(D_, { Transparency = 0.55 }))
	end
	for _, k in ipairs({ { -30.25, -10, 28 }, { 45.25, -10, 30.3 } }) do
		P(fc, "Kerb", Vector3.new(0.5, 0.5, k[3] - k[2]), k[1], 0.25, (k[2] + k[3]) / 2, STONE, E.Concrete)
	end
	local HEDGE = Color3.fromRGB(44, 56, 36)
	P(fc, "Hedge", Vector3.new(2.6, 3.4, 48), -32.8, 1.5, 20, HEDGE, E.LeafyGrass)
	P(fc, "Hedge", Vector3.new(2.6, 3.4, 52), 48.4, 1.5, 22, HEDGE, E.LeafyGrass)
	P(fc, "Hedge", Vector3.new(78.6, 3.4, 2.6), 7.8, 1.5, 47.8, HEDGE, E.LeafyGrass)

	-- ===================================================================== office (brick cottage, slate roof)
	local bd = B.model(gs, "Office")
	local OX0, OX1, OZ0, OZ1 = -25, 3, 28, 44
	local GF, EAVE, T = 1.0, 11, 1.0
	local OW, OD = OX1 - OX0, OZ1 - OZ0
	local ocx, ozc = (OX0 + OX1) / 2, (OZ0 + OZ1) / 2
	P(bd, "Plinth", Vector3.new(OW + 0.4, 1.4, OD + 0.4), ocx, 0.3, ozc, BRICK_DK, E.Brick)
	local fops = { { x = 0, y = 0, w = 4, h = 8 }, { x = -7, y = 2.2, w = 5.4, h = 5.6 }, { x = 7, y = 2.2, w = 5.4, h = 5.6 } }
	B.wall(bd, "FrontWall", L(ocx, GF, OZ0 + T / 2), OW, EAVE - GF, T, fops, BRICK, E.Brick)
	B.wall(bd, "BackWall", L(ocx, GF, OZ1 - T / 2), OW, EAVE - GF, T, { { x = -6, y = 2.2, w = 4, h = 5.6 } }, BRICK, E.Brick)
	B.wall(bd, "SideWall", L(OX0 + T / 2, GF, ozc) * CFrame.Angles(0, math.rad(90), 0), OD - 2 * T, EAVE - GF, T, { { x = 0, y = 2.2, w = 4, h = 5.6 } }, BRICK, E.Brick)
	B.wall(bd, "SideWall", L(OX1 - T / 2, GF, ozc) * CFrame.Angles(0, math.rad(90), 0), OD - 2 * T, EAVE - GF, T, {}, BRICK, E.Brick)
	for _, x in ipairs({ ocx - 7, ocx + 7 }) do
		sash(bd, L(x, GF + 2.2 + 2.8, OZ0 + T / 2), 5.4, 5.6, T)
		P(bd, "Lintel", Vector3.new(6.4, 0.7, T + 0.2), x, GF + 2.2 + 5.6 + 0.35, OZ0 + T / 2, STONE, E.Limestone, D_)
	end
	sash(bd, L(ocx - 6, GF + 5.0, OZ1 - T / 2), 4, 5.6, T)
	P(bd, "Lintel", Vector3.new(5, 0.7, T + 0.2), ocx - 6, GF + 8.15, OZ1 - T / 2, STONE, E.Limestone, D_)
	sash(bd, L(OX0 + T / 2, GF + 5.0, ozc) * CFrame.Angles(0, math.rad(90), 0), 4, 5.6, T)
	P(bd, "Lintel", Vector3.new(T + 0.2, 0.7, 5), OX0 + T / 2, GF + 8.15, ozc, STONE, E.Limestone, D_)
	-- front door: coach-green, glazed upper half, fanlight
	P(bd, "DoorLower", Vector3.new(3.8, 4.0, 0.25), ocx, GF + 2.0, OZ0 + 0.7, GREEN, E.Wood)
	for _, y in ipairs({ GF + 1.0, GF + 3.0 }) do P(bd, "DoorPanel", Vector3.new(3.0, 1.4, 0.06), ocx, y, OZ0 + 0.55, Color3.fromRGB(42, 60, 50), E.Wood, D_) end
	B.window(bd, L(ocx, GF + 4.0 + 1.6, OZ0 + 0.7), 3.8, 3.2, 0.25, { frame = 0.28, frameColor = GREEN, rows = 2, cols = 2, mullion = 0.1, tint = GLASS, transparency = 0.4 })
	P(bd, "DoorHandle", Vector3.new(0.12, 0.5, 0.15), ocx + 1.4, GF + 3.6, OZ0 + 0.5, Color3.fromRGB(150, 120, 64), E.Metal, D_)
	B.window(bd, L(ocx, GF + 7.2 + 0.4, OZ0 + T / 2), 4, 0.8, T, { frame = 0.22, frameColor = TRIM, cols = 3, tint = GLASS, transparency = 0.4 })
	P(bd, "Lintel", Vector3.new(5, 0.7, T + 0.2), ocx, GF + 8.35, OZ0 + T / 2, STONE, E.Limestone, D_)
	P(bd, "DoorStep", Vector3.new(5, 0.35, 1.2), ocx, GF + 0.12, OZ0 - 0.55, STONE, E.Limestone)
	-- stone quoins on the street corner
	for k = 0, 7 do
		local y, long = GF + 0.55 + k * 1.22, k % 2 == 0
		P(bd, "Quoin", Vector3.new(long and 1.7 or 1.0, 0.95, 0.12), OX0 + (long and 0.85 or 0.5), y, OZ0 - 0.06, STONE, E.Limestone, D_)
		P(bd, "Quoin", Vector3.new(0.12, 0.95, long and 1.0 or 1.7), OX0 - 0.06, y, OZ0 + (long and 0.5 or 0.85), STONE, E.Limestone, D_)
	end
	-- steep slate roof, ridge parallel to the street; brick gables and a chimney stack
	local RISE, half = 8, OD / 2
	local slope = math.atan2(RISE, half)
	local plen = math.sqrt(half * half + RISE * RISE) + 1.4
	P(bd, "RoofFront", Vector3.new(OW + 1.6, 0.5, plen), ocx, EAVE + RISE / 2 + 0.25, OZ0 + half / 2 - 0.35, SLATE, E.Slate, nil, CFrame.Angles(-slope, 0, 0))
	P(bd, "RoofBack", Vector3.new(OW + 1.6, 0.5, plen), ocx, EAVE + RISE / 2 + 0.25, OZ1 - half / 2 + 0.35, SLATE, E.Slate, nil, CFrame.Angles(slope, 0, 0))
	P(bd, "Ridge", Vector3.new(OW + 1.8, 0.45, 0.8), ocx, EAVE + RISE + 0.6, ozc, Color3.fromRGB(40, 41, 44), E.Slate, D_)
	for _, x in ipairs({ OX0 + T / 2, OX1 - T / 2 }) do
		B.wedge(bd, "Gable", Vector3.new(T, RISE, half), L(x, EAVE + RISE / 2, OZ0 + half / 2), BRICK, E.Brick)
		B.wedge(bd, "Gable", Vector3.new(T, RISE, half), L(x, EAVE + RISE / 2, OZ1 - half / 2) * CFrame.Angles(0, math.pi, 0), BRICK, E.Brick)
	end
	local chx = OX0 + 2.4
	P(bd, "Chimney", Vector3.new(2.6, RISE + 5, 2.2), chx, EAVE + (RISE + 5) / 2, ozc, BRICK, E.Brick)
	P(bd, "ChimneyCap", Vector3.new(3.1, 0.45, 2.7), chx, EAVE + RISE + 5.2, ozc, STONE, E.Limestone, D_)
	for _, px in ipairs({ -0.6, 0.6 }) do B.cyl(bd, "ChimneyPot", 0.7, 1.4, L(chx + px, EAVE + RISE + 6.1, ozc), Color3.fromRGB(140, 78, 54), E.Brick, D_) end
	P(bd, "Soot", Vector3.new(2.64, 2.2, 2.24), chx, EAVE + RISE + 3.8, ozc, Color3.fromRGB(20, 18, 18), E.SmoothPlastic, B.merge(D_, { Transparency = 0.55 }))
	for _, z in ipairs({ OZ0 - 0.55, OZ1 + 0.55 }) do
		P(bd, "Gutter", Vector3.new(OW + 1.4, 0.4, 0.45), ocx, EAVE - 0.1, z, IRON, E.Metal, D_)
	end
	P(bd, "Downpipe", Vector3.new(0.35, EAVE - 0.4, 0.35), OX0 + 0.3, (EAVE - 0.4) / 2 + 0.1, OZ0 - 0.55, IRON, E.Metal, D_)
	P(bd, "Downpipe", Vector3.new(0.35, EAVE - 0.4, 0.35), OX0 + 0.3, (EAVE - 0.4) / 2 + 0.1, OZ1 + 0.55, IRON, E.Metal, D_)
	for k = 1, 3 do
		P(bd, "Streak", Vector3.new(rng:NextNumber(0.8, 1.8), rng:NextNumber(2.5, 4.5), 0.04), ocx + rng:NextNumber(-12, 12), EAVE - rng:NextNumber(2, 3.5), OZ1 + 0.03,
			Color3.fromRGB(26, 22, 20), E.SmoothPlastic, B.merge(D_, { Transparency = 0.75 }))
	end
	-- interior: quarry tiles, counter with a brass till, shelves of oil cans, one warm pendant
	local oi = B.model(gs, "OfficeInterior")
	P(oi, "Floor", Vector3.new(OW - 2 * T, 0.1, OD - 2 * T), ocx, GF + 0.05, ozc, Color3.fromRGB(100, 52, 40), E.Slate, D_)
	P(oi, "Ceiling", Vector3.new(OW - 2 * T, 0.2, OD - 2 * T), ocx, EAVE - 0.5, ozc, Color3.fromRGB(150, 142, 126), E.Plaster, { CastShadow = false })
	P(oi, "Counter", Vector3.new(8, 3.4, 2), ocx + 5, GF + 1.7, ozc + 1, TIMBER, E.Wood)
	P(oi, "CounterTop", Vector3.new(8.4, 0.2, 2.4), ocx + 5, GF + 3.5, ozc + 1, Color3.fromRGB(70, 50, 36), E.Wood, D_)
	P(oi, "Till", Vector3.new(1.5, 1.0, 1.3), ocx + 7, GF + 4.1, ozc + 1, Color3.fromRGB(138, 108, 58), E.Metal, D_)
	P(oi, "TillTop", Vector3.new(1.3, 0.7, 0.5), ocx + 7, GF + 4.9, ozc + 1.3, Color3.fromRGB(138, 108, 58), E.Metal, D_)
	for r = 0, 2 do
		P(oi, "Shelf", Vector3.new(10, 0.2, 1.4), ocx - 4, GF + 2 + r * 2.2, OZ1 - T - 0.8, TIMBER, E.Wood, D_)
		for k = 0, 7 do
			B.cyl(oi, "OilCan", 0.7, 1.2, L(ocx - 8.2 + k * 1.2, GF + 2.75 + r * 2.2, OZ1 - T - 0.8),
				({ OXBLOOD, Color3.fromRGB(34, 52, 82), Color3.fromRGB(150, 120, 44) })[(k + r) % 3 + 1], E.Metal, D_)
		end
	end
	-- 2026-10-20 (user: too dark in there): three pendants along the room instead of one
	for _, dx in ipairs({ -8.5, 0, 8.5 }) do
		B.cyl(oi, "PendantFlex", 0.06, 2.0, L(ocx + dx, EAVE - 1.6, ozc), IRON, E.Metal, D_)
		B.cyl(oi, "PendantShade", 1.4, 0.35, L(ocx + dx, EAVE - 2.7, ozc), Color3.fromRGB(30, 52, 42), E.SmoothPlastic, D_)
		local ob = B.ball(oi, dx < 0 and "PendantBulbW" or dx > 0 and "PendantBulbE" or "PendantBulb", 0.4, L(ocx + dx, EAVE - 2.95, ozc), WARM, E.Neon, D_)
		B.pointLight(ob, WARM, 1.5, 18, true)
	end
	local kvol = P(oi, "InteriorVolume", Vector3.new(OW - 2 * T, EAVE - GF, OD - 2 * T), ocx, (GF + EAVE) / 2, ozc, Color3.new(), E.SmoothPlastic, { Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false })
	B.tag(kvol, "InteriorVolume")

	-- ===================================================================== porte-cochere over the pumps
	local cp = B.model(gs, "Canopy")
	-- widened 2026-10-17 so the 1.45x cars fit: two ~14.6-stud lanes either side of the island
	local CX, CHALF, CEAVE, CRISE = -4, 24, 13, 6.5     -- 2026-10-19: wider (was -11, 18) so the lanes fit our cars
	local cslope = math.atan2(CRISE, CHALF)
	local cplen = math.sqrt(CHALF * CHALF + CRISE * CRISE) + 1.4
	local CZ0, CZ1 = 7.0, 31.0     -- front overhang .. closed gable over the office's front slope
	for _, s in ipairs({ -1, 1 }) do
		P(cp, "CanopyRoof", Vector3.new(cplen, 0.5, CZ1 - CZ0), CX + s * (CHALF / 2 + 0.35), CEAVE + CRISE / 2 + 0.25, (CZ0 + CZ1) / 2, SLATE, E.Slate, nil, CFrame.Angles(0, 0, -s * cslope))
		P(cp, "Bargeboard", Vector3.new(cplen, 0.8, 0.25), CX + s * (CHALF / 2 + 0.35), CEAVE + CRISE / 2 - 0.25, CZ0 + 0.1, TRIM, E.Wood, D_, CFrame.Angles(0, 0, -s * cslope))
		local x = CX + s * (CHALF - 0.8)
		P(cp, "PierBase", Vector3.new(2.4, 1.0, 2.4), x, 0.8, 9, STONE, E.Limestone)
		P(cp, "Pier", Vector3.new(1.8, 11.2, 1.8), x, 1.3 + 5.6, 9, BRICK, E.Brick)
		P(cp, "PierCap", Vector3.new(2.4, 0.5, 2.4), x, 12.5, 9, STONE, E.Limestone, D_)
		P(cp, "WallPlate", Vector3.new(0.9, 1.0, CZ1 - 0.5 - 9.45), x, 13.25, (9.45 + CZ1 - 0.5) / 2, TIMBER, E.Wood, D_)
		P(cp, "BackPier", Vector3.new(1.4, 12.0, 1.4), x, 6.5 + 0.7, CZ1 - 1.2, BRICK, E.Brick)
		rodW(cp, "Brace", L(x, 10.6, 9).Position, L(x - s * 2.0, 12.75, 9).Position, 0.45, TIMBER, E.Wood)
	end
	P(cp, "RidgeCap", Vector3.new(0.8, 0.45, CZ1 - 0.5 - CZ0), CX, CEAVE + CRISE + 0.55, (CZ0 + CZ1 - 0.5) / 2, Color3.fromRGB(40, 41, 44), E.Slate, D_)
	P(cp, "Finial", Vector3.new(0.35, 1.6, 0.35), CX, CEAVE + CRISE + 1.2, CZ0 + 0.2, TRIM, E.Wood, D_)
	P(cp, "TieBeam", Vector3.new(2 * CHALF, 1.0, 0.9), CX, 13.25, 9, TIMBER, E.Wood)
	P(cp, "TieBeamBack", Vector3.new(2 * CHALF, 1.0, 0.9), CX, 13.25, CZ1 - 1.2, TIMBER, E.Wood)
	P(cp, "Ceiling", Vector3.new(2 * CHALF - 2.5, 0.2, CZ1 - 1.7 - 9.5), CX, 12.85, (9.5 + CZ1 - 1.7) / 2, Color3.fromRGB(70, 52, 38), E.WoodPlanks, { CastShadow = false })
	for _, z in ipairs({ 14.5, 20.5, 26.0 }) do P(cp, "CeilingBeam", Vector3.new(2 * CHALF - 2.5, 0.6, 0.6), CX, 12.5, z, TIMBER, E.Wood, D_) end
	-- boarded gable with the station's one name
	for _, gz in ipairs({ 9.0, CZ1 - 1.2 }) do
		for _, s in ipairs({ -1, 1 }) do
			B.wedge(cp, "GableBoarding", Vector3.new(0.3, CRISE, CHALF), L(CX + s * CHALF / 2, CEAVE + CRISE / 2, gz) * CFrame.Angles(0, math.rad(s < 0 and 90 or -90), 0), TIMBER, E.Wood)
		end
		for dx = -(CHALF - 1.5), CHALF - 1.5, 1.0 do
			local h = CRISE * (1 - math.abs(dx) / CHALF) - 0.9
			if h > 0.3 then P(cp, "Batten", Vector3.new(0.14, h, 0.1), CX + dx, 13.75 + h / 2, gz < 20 and 8.8 or gz + 0.2, Color3.fromRGB(44, 32, 24), E.Wood, D_) end
		end
	end
	P(cp, "NameBoardEdge", Vector3.new(8.4, 1.9, 0.12), CX, 15.25, 8.68, OXBLOOD, E.SmoothPlastic, D_)
	local board = P(cp, "NameBoard", Vector3.new(8.0, 1.5, 0.12), CX, 15.25, 8.6, ENAMEL, E.SmoothPlastic, D_)
	local _, ng = B.text(board, Enum.NormalId.Front, "MERIDIAN", { font = Enum.Font.Bodoni, color = OXBLOOD, pps = 40, padding = 0.12 })
	if ng then ng.LightInfluence = 0.6 end
	local g0 = L(CX, 17.4, 8.75).Position
	local g1 = L(CX, 17.9, 7.4).Position
	rodW(cp, "Gooseneck", g0, g1, 0.14, IRON, E.Metal)
	B.cyl(cp, "GooseShade", 0.9, 0.3, CFrame.new(g1 - Vector3.new(0, 0.2, 0)), Color3.fromRGB(30, 52, 42), E.SmoothPlastic, D_)
	local gb = B.ball(cp, "GooseBulb", 0.3, CFrame.new(g1 - Vector3.new(0, 0.42, 0)), WARM, E.Neon, D_)
	B.spotLight(gb, Enum.NormalId.Bottom, WARM, 2.4, 14, 70, false); B.tag(gb, "NightLight")
	for _, x in ipairs({ CX - 12, CX + 12 }) do   -- over the middle of each lane
		for _, z in ipairs({ 12.0, 19.0, 26.0 }) do
			B.cyl(cp, "PendantRod", 0.08, 2.0, L(x, 11.75, z), IRON, E.Metal, D_)
			B.cyl(cp, "PendantCap", 0.6, 0.4, L(x, 10.75, z), Color3.fromRGB(30, 52, 42), E.SmoothPlastic, D_)
			B.cyl(cp, "PendantShade", 2.0, 0.28, L(x, 10.45, z), Color3.fromRGB(30, 52, 42), E.SmoothPlastic, D_)
			B.cyl(cp, "PendantLining", 1.8, 0.04, L(x, 10.3, z), Color3.fromRGB(220, 214, 200), E.SmoothPlastic, D_)
			local bulb = B.ball(cp, "PendantBulb", 0.5, L(x, 10.1, z), WARM, E.Neon, D_)
			B.pointLight(bulb, WARM, 1.8, 30, true)
			local dl = B.spotLight(bulb, Enum.NormalId.Bottom, WARM, 2.2, 20, 120, false)   -- a pool of light on the forecourt (2026-10-20)
			if dl then dl.Name = "Downlight" end
			B.tag(bulb, "NightLight")
		end
	end

	-- ===================================================================== pump island + period pumps
	local isl = B.model(gs, "Island")
	P(isl, "IslandCurb", Vector3.new(3.4, 0.7, 16), CX, 0.65, 16.5, STONE, E.Concrete)
	P(isl, "IslandTop", Vector3.new(3.0, 0.06, 15.6), CX, 1.03, 16.5, Color3.fromRGB(100, 96, 90), E.Concrete, D_)
	for _, s in ipairs({ -1, 1 }) do
		B.cyl(isl, "IslandEnd", 3.4, 0.7, L(CX, 0.65, 16.5 + s * 8), STONE, E.Concrete)
		B.cyl(isl, "EndPost", 0.55, 2.6, L(CX, 2.3, 16.5 + s * 8.8), TRIM, E.Metal)
		B.cyl(isl, "EndPostBand", 0.58, 0.5, L(CX, 2.9, 16.5 + s * 8.8), IRON, E.Metal, D_)
	end
	B.cyl(isl, "Bucket", 0.9, 0.9, L(CX + 0.6, 1.5, 16), Color3.fromRGB(90, 92, 90), E.Metal, D_)
	rodW(isl, "Squeegee", L(CX + 0.6, 1.6, 16).Position, L(CX + 0.9, 3.3, 16.4).Position, 0.1, TIMBER, E.Wood)
	B.cyl(isl, "WaterCan", 0.8, 1.1, L(CX - 0.6, 1.6, 16.2), Color3.fromRGB(70, 82, 70), E.Metal, D_)

	local pumps = B.folder(gs, "Pumps")
	local function pump(i, z, yaw)
		local p = B.model(pumps, "Pump_" .. i)
		local o = L(CX, 1.06, z) * CFrame.Angles(0, yaw, 0)    -- front (-z local) faces its lane
		local function S(n, size, px, py, pz, col, mat, props, rot) return B.part(p, n, size, o * CFrame.new(px, py, pz) * (rot or CFrame.new()), col, mat, props) end
		local function lp(x, y, zz) return (o * CFrame.new(x, y, zz)).Position end
		S("Plinth", Vector3.new(2.5, 0.3, 2.0), 0, 0.15, 0, IRON, E.Metal)
		local body = S("Body", Vector3.new(2.2, 5.2, 1.1), 0, 2.9, 0, OXBLOOD, E.SmoothPlastic)
		S("BodyCore", Vector3.new(1.6, 5.2, 1.7), 0, 2.9, 0, OXBLOOD, E.SmoothPlastic, D_)
		for _, cx in ipairs({ -0.8, 0.8 }) do
			for _, cz in ipairs({ -0.55, 0.55 }) do B.cyl(p, "BodyCorner", 0.6, 5.2, o * CFrame.new(cx, 2.9, cz), OXBLOOD, E.SmoothPlastic, D_) end
		end
		B.cylX(p, "Crown", 2.2, 1.66, o * CFrame.new(0, 5.0, 0) * CFrame.Angles(0, math.pi / 2, 0), OXBLOOD, E.SmoothPlastic, D_)
		S("CrownTrim", Vector3.new(1.9, 0.1, 0.04), 0, 5.5, -0.87, CHROME, E.Metal, D_)
		S("DialBezel", Vector3.new(1.9, 1.5, 0.05), 0, 4.4, -0.87, CHROME, E.Metal, D_)
		local dial = S("Dial", Vector3.new(1.7, 1.3, 0.05), 0, 4.4, -0.9, Color3.fromRGB(232, 226, 208), E.SmoothPlastic, D_)
		local g = Instance.new("SurfaceGui"); g.Face = Enum.NormalId.Front; g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud; g.PixelsPerStud = 60; g.LightInfluence = 0.6; g.Name = "DialGui"; g.Parent = dial
		local function row(y, label, name)
			local l = Instance.new("TextLabel"); l.BackgroundTransparency = 1; l.Position = UDim2.fromScale(0.06, y); l.Size = UDim2.fromScale(0.4, 0.36)
			l.Text = label; l.Font = Enum.Font.Garamond; l.TextScaled = true; l.TextColor3 = Color3.fromRGB(70, 60, 50); l.TextXAlignment = Enum.TextXAlignment.Left; l.Parent = g
			local v = Instance.new("TextLabel"); v.Name = name; v.BackgroundColor3 = Color3.fromRGB(24, 22, 20); v.BorderSizePixel = 0; v.Position = UDim2.fromScale(0.48, y); v.Size = UDim2.fromScale(0.46, 0.36)
			v.Text = name == "Sale" and "0.00" or "0.0"; v.Font = Enum.Font.RobotoMono; v.TextScaled = true; v.TextColor3 = Color3.fromRGB(236, 230, 214); v.Parent = g
		end
		row(0.08, "Sale", "Sale"); row(0.56, "Gallons", "Gallons")
		S("DoorFrame", Vector3.new(1.75, 2.6, 0.03), 0, 1.95, -0.865, CHROME, E.Metal, D_)
		S("DoorPanel", Vector3.new(1.6, 2.45, 0.04), 0, 1.95, -0.88, ENAMEL, E.SmoothPlastic, D_)
		B.cylX(p, "Roundel", 0.95, 0.03, o * CFrame.new(0, 2.15, -0.905) * CFrame.Angles(0, math.pi / 2, 0), OXBLOOD, E.SmoothPlastic, D_)
		B.cylX(p, "RoundelInner", 0.62, 0.03, o * CFrame.new(0, 2.15, -0.915) * CFrame.Angles(0, math.pi / 2, 0), ENAMEL, E.SmoothPlastic, D_)
		S("BackPanel", Vector3.new(1.6, 3.6, 0.04), 0, 3.0, 0.88, ENAMEL, E.SmoothPlastic, D_)
		B.cylX(p, "CrankBoss", 0.4, 0.12, o * CFrame.new(-1.16, 3.6, 0), CHROME, E.Metal, D_)
		S("CrankArm", Vector3.new(0.08, 0.7, 0.12), -1.24, 3.35, 0, CHROME, E.Metal, D_)
		B.cylX(p, "HoseOutlet", 0.36, 0.2, o * CFrame.new(1.18, 1.95, 0.4), CHROME, E.Metal, D_)
		B.cyl(p, "GlobeBase", 0.9, 0.3, o * CFrame.new(0, 6.25, 0), CHROME, E.Metal, D_)
		local globe = B.ball(p, "Globe", 1.5, o * CFrame.new(0, 7.1, 0), Color3.fromRGB(238, 232, 220), E.Glass, B.merge(D_, { Transparency = 0.12 }))
		B.cyl(p, "GlobeBand", 1.56, 0.3, o * CFrame.new(0, 7.1, 0) * CFrame.Angles(math.pi / 2, 0, 0), OXBLOOD, E.SmoothPlastic, D_)
		B.cyl(p, "GlobeFace", 1.0, 0.32, o * CFrame.new(0, 7.1, 0) * CFrame.Angles(math.pi / 2, 0, 0), ENAMEL, E.SmoothPlastic, D_)
		B.pointLight(globe, Color3.fromRGB(255, 232, 200), 1.3, 12)
		B.tag(globe, "NightLight")
		local holster = S("Holster", Vector3.new(0.5, 0.9, 0.7), 1.38, 3.2, -0.3, IRON, E.Metal, D_)
		holster:SetAttribute("PumpId", i)
		local pr = B.prompt(holster, "Take nozzle", "Pump " .. i, 7)
		pr.Name = "FuelPrompt"
		pr.RequiresLineOfSight = false
		local ha = Instance.new("Attachment"); ha.Name = "HoseAnchor"; ha.Position = Vector3.new(1.2, 1.95 - 2.9, 0.4); ha.Parent = body
		local nz = Instance.new("Model"); nz.Name = "Nozzle"; nz.Parent = p
		local loose = { Anchored = false, CanCollide = false, Massless = true, CastShadow = false }
		local grip = B.part(nz, "Grip", Vector3.new(0.32, 0.9, 0.42), o * CFrame.new(1.45, 3.25, -0.3) * CFrame.Angles(math.rad(-15), 0, 0), RUBBER, E.Rubber, { Anchored = false, CanCollide = false, Massless = true })
		B.part(nz, "Body", Vector3.new(0.34, 0.45, 0.9), grip.CFrame * CFrame.new(0, 0.5, -0.25), CHROME, E.Metal, loose)
		B.part(nz, "Spout", Vector3.new(0.12, 0.12, 1.0), grip.CFrame * CFrame.new(0, 0.58, -1.15) * CFrame.Angles(math.rad(-12), 0, 0), CHROME, E.Metal, loose)
		B.part(nz, "Lever", Vector3.new(0.1, 0.12, 0.6), grip.CFrame * CFrame.new(0, -0.05, -0.3), CHROME, E.Metal, loose)
		B.part(nz, "Guard", Vector3.new(0.08, 0.5, 0.08), grip.CFrame * CFrame.new(0, 0.1, -0.62), CHROME, E.Metal, loose)
		nz.PrimaryPart = grip
		for _, d in ipairs(nz:GetChildren()) do
			if d ~= grip and d:IsA("BasePart") then local w = Instance.new("WeldConstraint"); w.Part0 = grip; w.Part1 = d; w.Parent = d end
		end
		local tip = Instance.new("Attachment"); tip.Name = "Tip"; tip.Position = Vector3.new(0, 0.7, -1.6); tip.Parent = grip
		local hoseEnd = Instance.new("Attachment"); hoseEnd.Name = "HoseEnd"; hoseEnd.Position = Vector3.new(0, -0.45, 0); hoseEnd.Parent = grip
		local hw = Instance.new("WeldConstraint"); hw.Name = "HolsterWeld"; hw.Part0 = holster; hw.Part1 = grip; hw.Parent = grip
		local a, c, b = lp(1.28, 1.95, 0.4), lp(1.5, -0.4, 0.1), lp(1.45, 2.75, -0.3)
		local prev = a
		for k = 1, 8 do
			local t = k / 8
			local q = a * (1 - t) ^ 2 + c * 2 * t * (1 - t) + b * t * t
			rodW(p, "HoseLoop", prev, q, 0.24, RUBBER, E.Rubber)
			prev = q
		end
		return p
	end
	-- four pumps, two per lane, staggered so their bodies sit back to back along the island
	pump(1, 10.6, math.rad(90))
	pump(2, 14.4, math.rad(-90))
	pump(3, 18.6, math.rad(90))
	pump(4, 22.4, math.rad(-90))

	-- ===================================================================== service bay (brick, parapet, folding timber doors)
	local bay = B.model(gs, "ServiceBay")
	local BX0, BX1, BZ0, BZ1, BH = 21, 43, 30, 46, 11.7   -- moved 18 west (2026-10-19) for the wider canopy
	local bcx, bcz = (BX0 + BX1) / 2, (BZ0 + BZ1) / 2
	P(bay, "Floor", Vector3.new(BX1 - BX0, 0.34, BZ1 - BZ0), bcx, 0.17, bcz, CONC, E.Concrete)
	B.wall(bay, "BayFront", L(bcx, 0, BZ0 + T / 2), BX1 - BX0, BH, T, { { x = -5.5, y = 0, w = 8, h = 8.4 }, { x = 5.5, y = 0, w = 8, h = 8.4 } }, BRICK, E.Brick)
	B.wall(bay, "BaySide", L(BX1 - T / 2, 0, bcz) * CFrame.Angles(0, math.rad(90), 0), BZ1 - BZ0 - 2 * T, BH, T, { { x = 0, y = 3.4, w = 5, h = 4.4 } }, BRICK, E.Brick)
	B.wall(bay, "BayBack", L(bcx, 0, BZ1 - T / 2), BX1 - BX0, BH, T, {}, BRICK, E.Brick)
	B.wall(bay, "BaySideL", L(BX0 + T / 2, 0, bcz) * CFrame.Angles(0, math.rad(90), 0), BZ1 - BZ0 - 2 * T, BH, T, {}, BRICK, E.Brick)   -- free-standing now
	sash(bay, L(BX1 - T / 2, 3.4 + 2.2, bcz) * CFrame.Angles(0, math.rad(90), 0), 5, 4.4, T)
	P(bay, "Roof", Vector3.new(BX1 - BX0 - 2 * T, 0.4, BZ1 - BZ0 - 2 * T), bcx, BH - 1.3, bcz, Color3.fromRGB(40, 40, 42), E.Slate)
	P(bay, "Coping", Vector3.new(BX1 - BX0 + 0.4, 0.4, T + 0.4), bcx, BH + 0.2, BZ0 + T / 2, STONE, E.Limestone, D_)
	P(bay, "Coping", Vector3.new(BX1 - BX0 + 0.4, 0.4, T + 0.4), bcx, BH + 0.2, BZ1 - T / 2, STONE, E.Limestone, D_)
	P(bay, "Coping", Vector3.new(T + 0.4, 0.4, BZ1 - BZ0), BX1 - T / 2, BH + 0.2, bcz, STONE, E.Limestone, D_)
	P(bay, "StringCourse", Vector3.new(BX1 - BX0 + 0.2, 0.5, 0.25), bcx, 9.6, BZ0 - 0.1, STONE, E.Limestone, D_)
	for _, dx in ipairs({ -5.5, 5.5 }) do
		local x = bcx + dx
		P(bay, "Lintel", Vector3.new(8.8, 0.8, T + 0.2), x, 8.8, BZ0 + T / 2, STONE, E.Limestone, D_)
		for leaf = 0, 3 do
			local lx = x - 3 + leaf * 2
			P(bay, "DoorLeaf", Vector3.new(1.96, 8.3, 0.3), lx, 4.5, BZ0 + 0.65, GREEN, E.Wood)
			for _, y in ipairs({ 1.9, 4.4 }) do P(bay, "LeafPanel", Vector3.new(1.4, 2.0, 0.06), lx, y, BZ0 + 0.47, Color3.fromRGB(42, 60, 50), E.Wood, D_) end
			B.glass(bay, "LeafGlass", Vector3.new(1.4, 1.8, 0.08), L(lx, 7.0, BZ0 + 0.47), GLASS, 0.35)
			P(bay, "LeafRail", Vector3.new(1.96, 0.18, 0.1), lx, 7.0, BZ0 + 0.45, GREEN, E.Wood, D_)
		end
		P(bay, "DoorHandle", Vector3.new(0.12, 0.7, 0.15), x + 0.25, 4.0, BZ0 + 0.43, IRON, E.Metal, D_)
		local w0 = L(x, 10.7, BZ0).Position
		local w1 = L(x, 11.0, BZ0 - 1.7).Position
		rodW(bay, "Gooseneck", w0, w1, 0.14, IRON, E.Metal)
		B.cyl(bay, "GooseShade", 1.2, 0.35, CFrame.new(w1 - Vector3.new(0, 0.2, 0)), Color3.fromRGB(30, 52, 42), E.SmoothPlastic, D_)
		local lb = B.ball(bay, "GooseBulb", 0.35, CFrame.new(w1 - Vector3.new(0, 0.45, 0)), WARM, E.Neon, D_)
		B.spotLight(lb, Enum.NormalId.Bottom, WARM, 2.6, 26, 110, true); B.tag(lb, "NightLight")
	end
	P(bay, "Downpipe", Vector3.new(0.35, BH - 0.4, 0.35), BX1 - 0.3, (BH - 0.4) / 2, BZ0 - 0.25, IRON, E.Metal, D_)

	-- ===================================================================== yard: lamps, air & water, tyres, bench
	local yd = B.model(gs, "Yard")
	for _, x in ipairs({ -34.5, 46.5 }) do   -- both lamps stand clear of the lanes (the west one used to sit in the left lane's entrance); the east one clear of the Crescent
		local LIFT = 6   -- 2026-10-19: forecourt lantern ~16.5 up (a 4 m post at our 1.65x car scale)
		P(yd, "LampPlinth", Vector3.new(1.1, 1.0, 1.1), x, 0.5, -7.5, IRON, E.Metal)
		B.cyl(yd, "LampColumn", 0.42, 8.6 + LIFT, L(x, 1.0 + (8.6 + LIFT) / 2, -7.5), IRON, E.Metal)
		B.cyl(yd, "LampCollar", 0.7, 0.3, L(x, 2.2, -7.5), IRON, E.Metal, D_)
		lantern(yd, L(x, 10.5 + LIFT, -7.5).Position, 1.6, 40)
	end
	P(yd, "AirPost", Vector3.new(1.0, 4.2, 0.8), -29.4, 2.4, -4, OXBLOOD, E.Metal)
	P(yd, "AirCap", Vector3.new(1.2, 0.3, 1.0), -29.4, 4.6, -4, IRON, E.Metal, D_)
	B.cylX(yd, "AirGauge", 0.75, 0.12, L(-28.95, 3.8, -4) * CFrame.Angles(0, 0, 0), ENAMEL, E.SmoothPlastic, D_)
	B.cylX(yd, "HoseCoil", 1.2, 0.3, L(-28.9, 2.1, -4) * CFrame.Angles(0, 0, 0), RUBBER, E.Rubber, D_)
	for k = 0, 3 do
		B.cylX(yd, "Tyre", 2.4, 0.85, L(44.6, 0.73 + k * 0.86, 27.2) * CFrame.Angles(0, 0, math.pi / 2) * CFrame.Angles(math.rad(rng:NextNumber(-8, 8)), 0, 0), RUBBER, E.Rubber)
	end
	-- bench moved out of the left fuel lane (cars 22 studs long need the whole lane up to the office)
	P(yd, "BenchSeat", Vector3.new(5, 0.25, 1.4), -31, 2.05, 26.6, TIMBER, E.Wood)
	P(yd, "BenchBack", Vector3.new(5, 1.2, 0.2), -31, 2.9, 27.2, TIMBER, E.Wood, D_)
	for _, x in ipairs({ -33.2, -28.8 }) do P(yd, "BenchEnd", Vector3.new(0.2, 1.8, 1.4), x, 1.2, 26.7, IRON, E.Metal, D_) end
	return gs
end
