-- Trench Cafe (trading HQ, modern pavilion; folder name kept as InternetCafe for scripts). Keeps the contracts used by Client/Server/PCSeatingHandler:
--   World.InternetCafe.PCStations.Station_N { InteractPoint, Screen, Monitor, ChairN/ChairSeat }
-- Rebuild: require(game.ServerStorage.BuildScripts.InternetCafe:Clone())()
return function()
	local SS = game:GetService("ServerStorage")
	local A = require(SS.BuildScripts.Archetypes:Clone())
	local TL = require(SS.BuildScripts.TownLayout:Clone())
	local B = A.B
	local M, C = B.M, B.C
	local world = workspace.World
	local old = world:FindFirstChild("InternetCafe"); if old then old:Destroy() end

	local W, D = 56, 50
	local SET = 8 -- building front is set back from the sidewalk to make room for the terrace
	local cf = TL.lot("MainStreet", 438, -1, 28.6 + SET, 0) -- the central lot, facing the town green
	local cafe = B.model(world, "InternetCafe")
	local info = { floorY = 0.7, gfH = 14 }
	local shell = B.model(cafe, "Shell")
	local D2 = B.DETAIL
	local function Q(parent, n, size, x, y, z, col, mat, props, rot)
		return B.part(parent, n, size, cf * CFrame.new(x, y, z) * (rot or CFrame.new()), col, mat, props)
	end
	local STONE = Color3.fromRGB(46, 46, 48)      -- dark honed basalt
	local CONC = Color3.fromRGB(176, 172, 164)    -- light board-formed concrete
	local STEEL = Color3.fromRGB(20, 20, 22)
	local WALNUT = Color3.fromRGB(64, 44, 31)
	local BRASS = Color3.fromRGB(198, 160, 98)
	local GF = info.floorY + 0.2                  -- finished floor
	local TOPY = GF + info.gfH                    -- underside of the roof slab

	-- plinth + floor slab
	Q(shell, "Plinth", Vector3.new(W + 1, 3.4, D + 1), 0, info.floorY - 1.7, D / 2, Color3.fromRGB(58, 58, 60), M.Granite)
	Q(shell, "Floor", Vector3.new(W, 0.2, D), 0, info.floorY + 0.1, D / 2, Color3.fromRGB(96, 94, 90), M.Concrete)

	-- left: tall stone feature wall (front panel + side wall), rises above the roof
	local FIN_H = 48
	local FZ = -7.6 -- front face of the tower (proud of the trading-floor glass)
	Q(shell, "FeatureWall", Vector3.new(17, TOPY - GF + 0.4, 2.2), -W / 2 + 8.5, GF + (TOPY - GF + 0.4) / 2 - 0.2, -0.4, STONE, M.Slate)
	Q(shell, "FinTower", Vector3.new(17, FIN_H - (TOPY - GF), 10), -W / 2 + 8.5, TOPY + (FIN_H - (TOPY - GF)) / 2 - 0.2, FZ + 5, STONE, M.Slate)
	Q(shell, "FinSoffit", Vector3.new(16.6, 0.1, 7.4), -W / 2 + 8.5, TOPY - 0.27, FZ + 3.7, Color3.fromRGB(86, 62, 44), M.WoodPlanks, D2)
	for _, x in ipairs({ -W / 2 + 3, -W / 2 + 8.5, -W / 2 + 14 }) do
		B.downlight(shell, cf * CFrame.new(x, TOPY - 0.4, FZ + 2.5), Color3.fromRGB(255, 210, 160), 1.0, 14)
	end
	Q(shell, "FeatureCap", Vector3.new(17.4, 0.5, 10.4), -W / 2 + 8.5, GF + FIN_H + 0.05, FZ + 5, Color3.fromRGB(30, 30, 32), M.Metal, D2)
	Q(shell, "SideWallW", Vector3.new(1.2, TOPY - GF, D - 1), -W / 2 + 0.6, GF + (TOPY - GF) / 2, D / 2 + 0.5, STONE, M.Slate)
	-- brushed-brass lettering near the top of the fin (reads from anywhere on Main Street)
	local sign = Q(shell, "SignLetters", Vector3.new(15, 2.6, 0.06), -W / 2 + 8.5, GF + FIN_H - 5, FZ - 0.04, Color3.new(), M.SmoothPlastic, B.merge(D2, { Transparency = 1 }))
	local _, sg = B.text(sign, Enum.NormalId.Front, "T R E N C H   C A F E", { font = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.Medium), color = BRASS, pps = 40, padding = 0.02 })
	sg.LightInfluence = 0.4; sg.Brightness = 1.2
	local halo = Q(shell, "SignLight", Vector3.new(14, 0.1, 0.4), -W / 2 + 8.5, GF + FIN_H - 2.2, FZ - 0.25, Color3.fromRGB(255, 220, 170), M.Neon, B.merge(D2, { Transparency = 0.3 }))
	B.spotLight(halo, Enum.NormalId.Bottom, Color3.fromRGB(255, 214, 160), 1.6, 12, 70, false)
	B.tag(halo, "NightLight")
	-- live market wall: a framed LED screen on the fin (animated candles, no text; driven by the MarketFacade client script)
	Q(shell, "MarketWallFrame", Vector3.new(13.6, 15.6, 0.5), -W / 2 + 8.5, GF + 27, FZ - 0.2, Color3.fromRGB(14, 14, 16), M.Metal, D2)
	local facade = Q(shell, "MarketFacade", Vector3.new(13, 15, 0.1), -W / 2 + 8.5, GF + 27, FZ - 0.48, Color3.fromRGB(6, 10, 10), M.SmoothPlastic, D2)
	facade:SetAttribute("Candles", 36)

	-- front: floor-to-ceiling glazing with slim mullions; sliding doors at x = 6
	local gx0, gx1 = -W / 2 + 17, W / 2
	local doorX, doorW = 6, 7
	local function glassBay(x0, x1)
		local w = x1 - x0
		local cx = (x0 + x1) / 2
		B.glass(shell, "Glazing", Vector3.new(w - 0.3, 10.6, 0.2), cf * CFrame.new(cx, GF + 5.3, 0.4), Color3.fromRGB(196, 206, 206), 0.78)
		B.glass(shell, "GlazingUpper", Vector3.new(w - 0.3, TOPY - GF - 11.0, 0.2), cf * CFrame.new(cx, GF + 10.8 + (TOPY - GF - 10.8) / 2, 0.4), Color3.fromRGB(196, 206, 206), 0.74)
	end
	local stops = { gx0 }
	for x = gx0 + 5.6, gx1 - 1, 5.6 do
		if math.abs(x - doorX) > doorW / 2 + 0.6 then table.insert(stops, x) end
	end
	table.insert(stops, doorX - doorW / 2); table.insert(stops, doorX + doorW / 2); table.insert(stops, gx1)
	table.sort(stops)
	for i = 1, #stops - 1 do
		local x0, x1 = stops[i], stops[i + 1]
		if not (x0 >= doorX - doorW / 2 - 0.01 and x1 <= doorX + doorW / 2 + 0.01) and x1 - x0 > 0.5 then glassBay(x0, x1) end
	end
	for _, x in ipairs(stops) do
		Q(shell, "Mullion", Vector3.new(0.28, TOPY - GF, 0.7), x, GF + (TOPY - GF) / 2, 0.4, STEEL, M.Metal, D2)
	end
	Q(shell, "Transom", Vector3.new(gx1 - gx0, 0.28, 0.7), (gx0 + gx1) / 2, GF + 10.8, 0.4, STEEL, M.Metal, D2)
	Q(shell, "Sill", Vector3.new(gx1 - gx0, 0.3, 0.9), (gx0 + gx1) / 2, GF + 0.15, 0.4, STEEL, M.Metal, D2)
	-- sliding glass doors (WorldDoors animates AutoDoor models)
	for _, sgn in ipairs({ -1, 1 }) do
		local leaf = B.model(shell, "DoorLeaf")
		local lcf = cf * CFrame.new(doorX + sgn * doorW / 4, GF + 5.15, 0.4)
		B.window(leaf, lcf, doorW / 2, 10.3, 0.4, { frame = 0.25, frameColor = STEEL, tint = Color3.fromRGB(196, 206, 206), transparency = 0.8 })
		for _, d in ipairs(leaf:GetDescendants()) do if d:IsA("BasePart") then d.CanCollide = d.Name == "WindowGlass" end end
		leaf.PrimaryPart = leaf:FindFirstChild("WindowGlass")
		leaf:SetAttribute("Group", "TrenchCafe_Entry")
		leaf:SetAttribute("Slide", Vector3.new(sgn * (doorW / 2 - 0.3), 0, 0))
		B.tag(leaf, "AutoDoor")
		B.part(leaf, "Pull", Vector3.new(0.12, 4, 0.12), lcf * CFrame.new(-sgn * (doorW / 4 - 0.5), 0, -0.3), BRASS, M.Metal, D2)
	end
	-- right side: corner glazing for the first 16 studs, concrete after
	for i, z0 in ipairs({ 0.6, 8.6 }) do
		B.glass(shell, "CornerGlazing", Vector3.new(0.2, TOPY - GF - 0.4, 7.6), cf * CFrame.new(W / 2 - 0.2, GF + (TOPY - GF) / 2, z0 + 3.8), Color3.fromRGB(196, 206, 206), 0.76)
		Q(shell, "Mullion", Vector3.new(0.6, TOPY - GF, 0.28), W / 2 - 0.2, GF + (TOPY - GF) / 2, z0 + 7.8, STEEL, M.Metal, D2)
	end
	Q(shell, "SideWallE", Vector3.new(1.2, TOPY - GF, D - 16.6), W / 2 - 0.6, GF + (TOPY - GF) / 2, 16.6 + (D - 16.6) / 2, CONC, M.Concrete)
	Q(shell, "BackWall", Vector3.new(W, TOPY - GF, 1.2), 0, GF + (TOPY - GF) / 2, D - 0.6, CONC, M.Concrete)
	-- roof slab with a thin steel edge
	Q(shell, "Roof", Vector3.new(W, 1.0, D), 0, TOPY + 0.5, D / 2, Color3.fromRGB(70, 70, 72), M.Concrete)
	Q(shell, "RoofEdge", Vector3.new(W + 0.4, 1.2, 0.4), 0, TOPY + 0.5, -0.1, STEEL, M.Metal, D2)

	-- upper volume: two glazed trading floors cantilevered over the entrance, walnut fins on the glass
	local UX0, UX1, UZ0, UZ1, UY0, FH = -10, W / 2, -6, 34, TOPY + 1.0, 11
	local UH = FH * 2
	local ucx, ucz = (UX0 + UX1) / 2, (UZ0 + UZ1) / 2
	local uw, ud = UX1 - UX0, UZ1 - UZ0
	local up = B.model(shell, "TradingFloors")
	Q(up, "UpperSoffit", Vector3.new(uw, 0.6, ud), ucx, UY0 - 0.3, ucz, Color3.fromRGB(86, 62, 44), M.WoodPlanks)
	for x = UX0 + 3, UX1 - 3, 6 do
		B.downlight(up, cf * CFrame.new(x, UY0 - 0.65, UZ0 + 3), Color3.fromRGB(255, 210, 160), 1.1, 16)
	end
	Q(up, "MidSlab", Vector3.new(uw, 0.8, ud), ucx, UY0 + FH, ucz, Color3.fromRGB(46, 46, 48), M.Concrete)
	Q(up, "UpperRoof", Vector3.new(uw, 0.9, ud), ucx, UY0 + UH + 0.45, ucz, Color3.fromRGB(46, 46, 48), M.Concrete)
	Q(up, "UpperRoofEdge", Vector3.new(uw + 0.8, 1.0, ud + 0.8), ucx, UY0 + UH + 0.6, ucz, STEEL, M.Metal, D2)
	Q(up, "BackWall", Vector3.new(uw, UH, 1.0), ucx, UY0 + UH / 2, UZ1 - 0.5, Color3.fromRGB(34, 32, 30), M.Wood)
	-- glass skin: front + the open side, slab edges read as dark bands
	for f = 0, 1 do
		local y0 = UY0 + f * FH + (f == 0 and 0 or 0.4)
		local h = FH - 0.4
		B.glass(up, "TradingGlass", Vector3.new(uw - 0.4, h, 0.2), cf * CFrame.new(ucx, y0 + h / 2, UZ0 + 0.1), Color3.fromRGB(176, 184, 184), 0.86, { Reflectance = 0.04 })
		B.glass(up, "TradingGlassSide", Vector3.new(0.2, h, ud - 1.4), cf * CFrame.new(UX0 + 0.1, y0 + h / 2, ucz - 0.5), Color3.fromRGB(176, 184, 184), 0.86, { Reflectance = 0.04 })
	end
	for x = UX0 + 1.2, UX1 - 1.2, 2.4 do
		Q(up, "Fin", Vector3.new(0.35, UH, 0.9), x, UY0 + UH / 2, UZ0 - 0.4, WALNUT, M.Wood, D2)
	end
	for z = UZ0 + 1.2, UZ1 - 1.6, 2.4 do
		Q(up, "Fin", Vector3.new(0.9, UH, 0.35), UX0 - 0.4, UY0 + UH / 2, z, WALNUT, M.Wood, D2)
	end
	-- the trading floors themselves: desk rows with glowing monitors + light strips (alive at night)
	local tints = { Color3.fromRGB(70, 214, 180), Color3.fromRGB(70, 214, 180), Color3.fromRGB(230, 96, 110), Color3.fromRGB(196, 210, 230) }
	local k = 0
	for f = 0, 1 do
		local fy = UY0 + f * FH + (f == 0 and 0 or 0.4)
		Q(up, "Floor", Vector3.new(uw - 1, 0.1, ud - 2), ucx, fy + 0.05, ucz, Color3.fromRGB(58, 56, 54), M.Wood, D2)
		for _, z in ipairs({ UZ0 + 5, UZ0 + 11, UZ0 + 17 }) do
			Q(up, "Desk", Vector3.new(uw - 10, 0.25, 2.2), ucx + 2, fy + 2.6, z, Color3.fromRGB(48, 34, 26), M.Wood, D2)
			for x = UX0 + 6, UX1 - 3, 2.6 do
				k += 1
				local mon = Q(up, "Monitor", Vector3.new(1.8, 1.1, 0.08), x, fy + 3.5, z + 0.4, tints[(k % #tints) + 1], M.Neon, B.merge(D2, { Transparency = 0.15 }))
				Q(up, "MonitorBack", Vector3.new(1.9, 1.2, 0.08), x, fy + 3.5, z + 0.5, Color3.fromRGB(16, 16, 18), M.SmoothPlastic, D2)
			end
			Q(up, "ChairRow", Vector3.new(uw - 12, 1.6, 0.8), ucx + 2, fy + 1.6, z - 1.4, Color3.fromRGB(20, 20, 22), M.Leather, D2)
		end
		for x = UX0 + 4, UX1 - 4, 8 do
			local strip = Q(up, "CeilingStrip", Vector3.new(0.3, 0.08, ud - 6), x, fy + FH - 0.9, ucz, Color3.fromRGB(255, 244, 228), M.Neon, D2)
			local fill = Q(up, "FloorFill", Vector3.new(0.2, 0.2, 0.2), x, fy + FH - 2, ucz, Color3.new(), M.SmoothPlastic, B.merge(D2, { Transparency = 1 }))
			B.pointLight(fill, Color3.fromRGB(255, 240, 220), 0.6, 18)
		end
	end
	-- video walls on the back wall of each trading floor (static charts, self-lit: they read from the street)
	local function chartScreen(part, seed, n, pps)
		local g = Instance.new("SurfaceGui")
		g.Face = Enum.NormalId.Front; g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud; g.PixelsPerStud = pps or 20
		g.LightInfluence = 0; g.Brightness = 1.5; g.Parent = part
		local bgf = Instance.new("Frame"); bgf.Size = UDim2.fromScale(1, 1); bgf.BackgroundColor3 = Color3.fromRGB(5, 10, 11); bgf.BorderSizePixel = 0; bgf.Parent = g
		local r = Random.new(seed)
		n = n or 18
		local p = r:NextNumber(0.3, 0.6)
		for c = 1, n do
			local o = p
			p = math.clamp(p + r:NextNumber(-0.16, 0.18), 0.08, 0.92)
			local hi, lo = math.max(o, p) + r:NextNumber(0.01, 0.06), math.min(o, p) - r:NextNumber(0.01, 0.06)
			local col = p >= o and Color3.fromRGB(78, 216, 190) or Color3.fromRGB(242, 109, 126)
			local x = (c - 0.5) / n
			local wick = Instance.new("Frame"); wick.BorderSizePixel = 0; wick.BackgroundColor3 = col; wick.AnchorPoint = Vector2.new(0.5, 0)
			wick.Position = UDim2.fromScale(x, 0.95 - hi * 0.9); wick.Size = UDim2.new(0.12 / n, 0, (hi - lo) * 0.9, 0); wick.Parent = bgf
			local body = Instance.new("Frame"); body.BorderSizePixel = 0; body.BackgroundColor3 = col; body.AnchorPoint = Vector2.new(0.5, 0)
			body.Position = UDim2.fromScale(x, 0.95 - math.max(o, p) * 0.9); body.Size = UDim2.new(0.66 / n, 0, math.max(math.abs(p - o) * 0.9, 0.035), 0); body.Parent = bgf
		end
	end
	-- desk monitors get their own small charts (dark screens, not flat colour)
	local mcount = 0
	for _, mon in ipairs(up:GetChildren()) do
		if mon.Name == "Monitor" then
			mcount += 1
			mon.Color = Color3.fromRGB(5, 10, 11); mon.Material = M.SmoothPlastic; mon.Transparency = 0
			chartScreen(mon, 100 + mcount, 8, 24)
		end
	end
	for f = 0, 1 do
		local fy = UY0 + f * FH + (f == 0 and 0 or 0.4)
		for j, x in ipairs({ UX0 + 6, UX0 + 14, UX0 + 22, UX0 + 30 }) do
			Q(up, "VideoWallFrame", Vector3.new(7.4, 4.0, 0.3), x, fy + 6.4, UZ1 - 1.2, Color3.fromRGB(14, 14, 16), M.Metal, D2)
			local scr = Q(up, "VideoWall", Vector3.new(7, 3.6, 0.1), x, fy + 6.4, UZ1 - 1.4, Color3.fromRGB(5, 9, 10), M.SmoothPlastic, D2)
			chartScreen(scr, f * 10 + j)
		end
		local glow = Q(up, "DeskGlow", Vector3.new(0.2, 0.2, 0.2), ucx, fy + 4.5, UZ0 + 11, Color3.new(), M.SmoothPlastic, B.merge(D2, { Transparency = 1 }))
		B.pointLight(glow, Color3.fromRGB(110, 220, 200), 0.7, 22)
	end

	-- roof terrace on top of the trading floors
	B.glass(up, "RoofBalustrade", Vector3.new(uw, 3.2, 0.15), cf * CFrame.new(ucx, UY0 + UH + 2.7, UZ0 + 0.5), Color3.fromRGB(190, 206, 210), 0.7)
	for _, x in ipairs({ UX0 + 6, UX1 - 6 }) do
		Q(up, "TopPlanter", Vector3.new(8, 1.6, 2.4), x, UY0 + UH + 1.7, UZ1 - 3, Color3.fromRGB(34, 34, 36), M.Metal)
		Q(up, "TopHedge", Vector3.new(7.6, 1.4, 2.0), x, UY0 + UH + 3.2, UZ1 - 3, Color3.fromRGB(58, 84, 50), M.LeafyGrass)
	end

	-- rooftop terrace on the left: glass balustrade + planters
	for _, seg in ipairs({ { -W / 2 + 17, -10.4, 1.0 }, }) do end
	B.glass(shell, "Balustrade", Vector3.new(15, 3.2, 0.15), cf * CFrame.new(-W / 2 + 8.5 + 0.0, TOPY + 2.6, 2.4), Color3.fromRGB(190, 206, 210), 0.7)
	for _, z in ipairs({ 10, 22 }) do
		Q(shell, "RoofPlanter", Vector3.new(10, 1.6, 2.4), -W / 2 + 9, TOPY + 1.8, z, Color3.fromRGB(34, 34, 36), M.Metal)
		Q(shell, "RoofHedge", Vector3.new(9.6, 1.4, 2.0), -W / 2 + 9, TOPY + 3.2, z, Color3.fromRGB(58, 84, 50), M.Grass)
	end

	-- terrace in front: pavers, planters, bistro sets, heaters
	local terr = B.model(cafe, "Terrace")
	Q(terr, "Pavers", Vector3.new(W + 4, 0.5, SET), 0, 0.5, -SET / 2, Color3.fromRGB(150, 146, 140), M.Slate)
	for _, x in ipairs({ -W / 2 + 6, W / 2 - 4 }) do
		Q(terr, "Planter", Vector3.new(8, 2.2, 2.2), x, 1.85, -SET + 1.4, Color3.fromRGB(40, 40, 42), M.Metal)
		Q(terr, "Hedge", Vector3.new(7.6, 1.6, 1.8), x, 3.7, -SET + 1.4, Color3.fromRGB(56, 82, 48), M.Grass)
	end
	for i, x in ipairs({ -6, 16, 22 }) do
		local t0 = cf * CFrame.new(x, 0.75, -3.6)
		B.cyl(terr, "TableTop", 2.6, 0.12, t0 * CFrame.new(0, 3.1, 0), Color3.fromRGB(220, 216, 208), M.Marble)
		B.cyl(terr, "TableStem", 0.25, 3.0, t0 * CFrame.new(0, 1.5, 0), STEEL, M.Metal, D2)
		B.cyl(terr, "TableBase", 1.4, 0.1, t0 * CFrame.new(0, 0.05, 0), STEEL, M.Metal, D2)
		for _, sx in ipairs({ -2.2, 2.2 }) do
			local c0 = t0 * CFrame.new(sx, 0, 0)
			B.part(terr, "ChairSeat", Vector3.new(1.6, 0.2, 1.6), c0 * CFrame.new(0, 1.9, 0), WALNUT, M.Wood)
			B.part(terr, "ChairBack", Vector3.new(0.2, 1.8, 1.6), c0 * CFrame.new(sx > 0 and 0.75 or -0.75, 2.9, 0), WALNUT, M.Wood, D2)
			for _, lx in ipairs({ -0.65, 0.65 }) do for _, lz in ipairs({ -0.65, 0.65 }) do
				B.part(terr, "ChairLeg", Vector3.new(0.1, 1.8, 0.1), c0 * CFrame.new(lx, 0.9, lz), STEEL, M.Metal, D2)
			end end
		end
	end
	for _, x in ipairs({ 0, 26 }) do
		local h0 = cf * CFrame.new(x, 0.75, -5.4)
		B.cyl(terr, "HeaterBase", 1.6, 0.3, h0 * CFrame.new(0, 0.15, 0), STEEL, M.Metal)
		B.cyl(terr, "HeaterPole", 0.35, 7, h0 * CFrame.new(0, 3.8, 0), STEEL, M.Metal, D2)
		B.cyl(terr, "HeaterHood", 2.6, 0.3, h0 * CFrame.new(0, 7.6, 0), STEEL, M.Metal, D2)
		local flame = B.cyl(terr, "HeaterGlow", 0.7, 1.2, h0 * CFrame.new(0, 6.8, 0), Color3.fromRGB(255, 140, 70), M.Neon, B.merge(D2, { Transparency = 0.3 }))
		B.pointLight(flame, Color3.fromRGB(255, 150, 80), 1.0, 12)
	end

	-- spawn inside the café, facing the PC island
	for _, sp in ipairs(workspace:GetDescendants()) do if sp:IsA("SpawnLocation") then sp:Destroy() end end
	local spawns = B.folder(cafe, "Spawns")
	for _, x in ipairs({ 2, 7, 12 }) do
		local sp = Instance.new("SpawnLocation")
		sp.Name = "SpawnLocation"; sp.Anchored = true; sp.Neutral = true; sp.Duration = 0
		sp.Size = Vector3.new(4, 0.2, 4); sp.Transparency = 1; sp.CanCollide = false; sp.CastShadow = false
		sp.CFrame = cf * CFrame.new(x, GF + 0.1, 8) * CFrame.Angles(0, math.pi, 0)
		local dcl = sp:FindFirstChildOfClass("Decal"); if dcl then dcl:Destroy() end
		sp.Parent = spawns
	end
	local floorTop = info.floorY + 0.2
	local ceilY = info.floorY + info.gfH - 0.5
	local interior = B.model(cafe, "Interior")
	local function P(name, size, x, y, z, color, mat, props, rot, parent)
		return B.part(parent or interior, name, size, cf * CFrame.new(x, floorTop + y, z) * (rot or CFrame.new()), color, mat, props)
	end
	local D_ = B.DETAIL

	-- interior volume (fog removal), floor finish, interior skin
	local vol = P("InteriorVolume", Vector3.new(W - 2, info.gfH, D - 2), 0, info.gfH / 2 - 0.3, D / 2, Color3.new(), M.SmoothPlastic, { Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false })
	B.tag(vol, "InteriorVolume"); B.tag(vol, "SafeZone")
	P("FloorFinish", Vector3.new(W - 2, 0.1, D - 2), 0, 0.05, D / 2, Color3.fromRGB(78, 76, 73), M.Concrete, B.merge(D_, { MaterialVariant = "", Reflectance = 0.06 }))
	-- rug under the island
	P("Runner", Vector3.new(16, 0.04, 30), -2, 0.12, 28, Color3.fromRGB(28, 34, 30), M.Fabric, D_)

	-- ceiling: warm oak slats with dark gaps (acoustic-panel look)
	P("CeilingBack", Vector3.new(W - 2, 0.2, D - 2), 0, info.gfH - 0.25, D / 2, Color3.fromRGB(26, 24, 22), M.SmoothPlastic, D_)
	for x = -W / 2 + 2, W / 2 - 2, 1.2 do
		P("CeilingSlat", Vector3.new(0.6, 0.4, D - 3), x, info.gfH - 0.55, D / 2, Color3.fromRGB(104, 76, 54), M.Wood, D_)
	end

	-- ===== PC island (8 stations, back to back) =====
	local pcs = B.folder(cafe, "PCStations")
	local GREEN = Color3.fromRGB(34, 200, 96)
	local function station(id, x, z, yaw)
		local st = Instance.new("Folder"); st.Name = "Station_" .. id; st.Parent = pcs
		local o = cf * CFrame.new(x, floorTop, z) * CFrame.Angles(0, math.rad(yaw), 0)
		local function S(name, size, lx, ly, lz, color, mat, props, rot, parent)
			return B.part(parent or st, name, size, o * CFrame.new(lx, ly, lz) * (rot or CFrame.new()), color, mat, props)
		end
		local function CYL(name, d, h, lx, ly, lz, color, mat, props, parent)
			return B.cyl(parent or st, name, d, h, o * CFrame.new(lx, ly, lz), color, mat, props)
		end
		local BLACK = Color3.fromRGB(18, 18, 20)
		local GRAPHITE = Color3.fromRGB(40, 41, 44)
		local WALNUT = Color3.fromRGB(74, 50, 34)
		-- desk: walnut top on a slim steel frame
		S("Desk", Vector3.new(5.6, 0.22, 2.8), 0, 3.05, 1.4, WALNUT, M.Wood)
		S("DeskEdge", Vector3.new(5.6, 0.05, 0.05), 0, 2.93, 0.02, Color3.fromRGB(52, 36, 24), M.Wood, D_)
		for _, sx in ipairs({ -2.55, 2.55 }) do
			S("DeskLeg", Vector3.new(0.14, 2.9, 0.14), sx, 1.45, 1.4, BLACK, M.Metal)
			S("DeskFoot", Vector3.new(0.14, 0.1, 2.4), sx, 0.05, 1.4, BLACK, M.Metal, D_)
			S("DeskRail", Vector3.new(0.12, 0.12, 2.4), sx, 2.85, 1.4, BLACK, M.Metal, D_)
		end
		S("CableTray", Vector3.new(4.6, 0.3, 0.5), 0, 2.75, 2.4, BLACK, M.Metal, D_)
		local glow = S("UnderGlow", Vector3.new(4.6, 0.04, 0.04), 0, 2.9, 2.6, Color3.fromRGB(46, 190, 104), M.Neon, B.merge(D_, { Transparency = 0.35 }))
		-- monitor: thin bezel, slight backward tilt, slim arm + oval base
		local mcf = o * CFrame.new(0, 5.15, 2.05) * CFrame.Angles(math.rad(-4), 0, 0)
		B.part(st, "Monitor", Vector3.new(4.4, 2.55, 0.12), mcf, BLACK, M.SmoothPlastic)
		B.part(st, "MonitorBack", Vector3.new(3.2, 1.8, 0.22), mcf * CFrame.new(0, 0, 0.16), GRAPHITE, M.SmoothPlastic, D_)
		local screen = B.part(st, "Screen", Vector3.new(4.22, 2.32, 0.02), mcf * CFrame.new(0, 0.05, -0.065), Color3.fromRGB(8, 10, 12), M.SmoothPlastic, D_)
		-- idle desktop rendered on the panel (dark, readable, not a flat glowing slab)
		local g = Instance.new("SurfaceGui")
		g.Face = Enum.NormalId.Front; g.LightInfluence = 0; g.Brightness = 1.4
		g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud; g.PixelsPerStud = 60
		g.Parent = screen
		local bg = Instance.new("Frame"); bg.Size = UDim2.fromScale(1, 1); bg.BackgroundColor3 = Color3.fromRGB(10, 13, 16); bg.BorderSizePixel = 0; bg.Parent = g
		local grad = Instance.new("UIGradient"); grad.Rotation = 90
		grad.Color = ColorSequence.new(Color3.fromRGB(16, 24, 22), Color3.fromRGB(8, 10, 12)); grad.Parent = bg
		local bar = Instance.new("Frame"); bar.Size = UDim2.new(1, 0, 0.1, 0); bar.BackgroundColor3 = Color3.fromRGB(18, 22, 24); bar.BorderSizePixel = 0; bar.Parent = bg
		local t = Instance.new("TextLabel"); t.BackgroundTransparency = 1; t.Size = UDim2.new(0.5, 0, 1, 0); t.Position = UDim2.fromScale(0.03, 0)
		t.Text = "RBXfun  ·  Pulse"; t.Font = Enum.Font.GothamMedium; t.TextScaled = true; t.TextColor3 = Color3.fromRGB(150, 200, 170); t.TextXAlignment = Enum.TextXAlignment.Left; t.Parent = bar
		-- a small candle chart
		local rngc = Random.new(id * 31)
		local price = 0.5
		for i = 0, 17 do
			local open = price
			price = math.clamp(price + rngc:NextNumber(-0.09, 0.11), 0.12, 0.88)
			local hi, lo = math.max(open, price), math.min(open, price)
			local up = price >= open
			local c = Instance.new("Frame")
			c.BorderSizePixel = 0
			c.BackgroundColor3 = up and Color3.fromRGB(78, 216, 190) or Color3.fromRGB(242, 109, 126)
			c.Size = UDim2.new(0.03, 0, math.max(hi - lo, 0.012) * 0.62, 0)
			c.Position = UDim2.new(0.06 + i * 0.05, 0, 0.82 - hi * 0.62, 0)
			c.Parent = bg
		end
		S("MonitorArm", Vector3.new(0.22, 1.5, 0.18), 0, 3.95, 2.45, GRAPHITE, M.Metal, D_)
		CYL("MonitorBase", 1.3, 0.08, 0, 3.2, 2.3, GRAPHITE, M.Metal, D_)
		-- keyboard: low-profile deck with an inset key field
		S("Keyboard", Vector3.new(2.5, 0.08, 0.82), -0.25, 3.2, 0.78, GRAPHITE, M.Metal, D_)
		S("KeyField", Vector3.new(2.3, 0.04, 0.66), -0.25, 3.25, 0.78, Color3.fromRGB(26, 26, 28), M.SmoothPlastic, D_)
		S("Mousepad", Vector3.new(1.5, 0.03, 1.2), 1.95, 3.18, 0.85, Color3.fromRGB(22, 22, 24), M.Fabric, D_)
		S("Mouse", Vector3.new(0.34, 0.12, 0.56), 1.95, 3.25, 0.85, BLACK, M.SmoothPlastic, D_)
		S("MouseHump", Vector3.new(0.28, 0.06, 0.32), 1.95, 3.33, 0.92, BLACK, M.SmoothPlastic, D_)
		-- headphone stand
		CYL("HeadsetBase", 0.7, 0.06, -2.3, 3.19, 2.1, GRAPHITE, M.Metal, D_)
		S("HeadsetPole", Vector3.new(0.08, 1.2, 0.08), -2.3, 3.8, 2.1, GRAPHITE, M.Metal, D_)
		S("HeadsetBand", Vector3.new(0.9, 0.12, 0.25), -2.3, 4.42, 2.1, BLACK, M.Leather, D_)
		for _, sx in ipairs({ -0.45, 0.45 }) do S("HeadsetCup", Vector3.new(0.18, 0.55, 0.45), -2.3 + sx, 4.05, 2.1, BLACK, M.Leather, D_) end
		-- small-form-factor tower beside the desk, glass side + one soft fan ring
		S("Tower", Vector3.new(0.95, 2.1, 1.9), 3.35, 1.05, 1.6, BLACK, M.Metal)
		S("TowerGlass", Vector3.new(0.02, 1.8, 1.6), 2.87, 1.08, 1.6, Color3.fromRGB(60, 70, 74), M.Glass, B.merge(D_, { Transparency = 0.45 }))
		local ring = B.cylX(st, "FanRing", 0.9, 0.04, o * CFrame.new(2.9, 1.55, 1.15) * CFrame.Angles(0, 0, 0), Color3.fromRGB(46, 190, 104), M.Neon, B.merge(D_, { Transparency = 0.25 }))
		B.cylX(st, "FanHub", 0.78, 0.05, o * CFrame.new(2.895, 1.55, 1.15), Color3.fromRGB(20, 20, 22), M.SmoothPlastic, D_)
		-- chair (ChairN/ChairSeat contract)
		local chair = Instance.new("Folder"); chair.Name = "Chair" .. id; chair.Parent = st
		local LEATHER = Color3.fromRGB(26, 26, 28)
		local seatPart = Instance.new("Seat")
		seatPart.Name = "ChairSeat"; seatPart.Anchored = true; seatPart.Size = Vector3.new(2.1, 0.42, 2.0)
		-- Seat faces its LookVector: point it at the monitor (station +Z)
		seatPart.CFrame = o * CFrame.new(0, 1.98, -1.35) * CFrame.Angles(0, math.pi, 0)
		seatPart.Color = LEATHER; seatPart.Material = M.Leather
		seatPart.TopSurface = Enum.SurfaceType.Smooth; seatPart.BottomSurface = Enum.SurfaceType.Smooth
		seatPart.Parent = chair
		S("SeatBolster", Vector3.new(2.1, 0.2, 0.35), 0, 2.2, -0.45, LEATHER, M.Leather, D_, nil, chair)
		local back = o * CFrame.new(0, 2.15, -2.35) * CFrame.Angles(math.rad(-9), 0, 0)
		B.part(chair, "ChairBack", Vector3.new(1.95, 3.3, 0.38), back * CFrame.new(0, 1.65, 0), LEATHER, M.Leather)
		B.part(chair, "Lumbar", Vector3.new(1.4, 0.7, 0.2), back * CFrame.new(0, 0.9, -0.25), Color3.fromRGB(34, 34, 36), M.Fabric, D_)
		B.part(chair, "Headrest", Vector3.new(1.3, 0.75, 0.42), back * CFrame.new(0, 3.55, 0), LEATHER, M.Leather, D_)
		B.part(chair, "BackStitch", Vector3.new(0.12, 2.8, 0.02), back * CFrame.new(0, 1.7, -0.2), Color3.fromRGB(46, 190, 104), M.Fabric, D_)
		for _, sx in ipairs({ -1.12, 1.12 }) do
			S("ArmPost", Vector3.new(0.14, 0.75, 0.14), sx, 2.45, -1.45, GRAPHITE, M.Metal, D_, nil, chair)
			S("ArmPad", Vector3.new(0.3, 0.12, 1.2), sx, 2.88, -1.35, LEATHER, M.Leather, D_, nil, chair)
		end
		CYL("GasLift", 0.28, 1.1, 0, 1.15, -1.35, Color3.fromRGB(90, 92, 96), M.Metal, D_, chair)
		CYL("LiftShroud", 0.42, 0.5, 0, 0.82, -1.35, BLACK, M.SmoothPlastic, D_, chair)
		for k = 0, 4 do
			local ang = math.rad(k * 72 + 18)
			local dx, dz = math.sin(ang), math.cos(ang)
			S("BaseArm", Vector3.new(0.18, 0.14, 1.05), dx * 0.52, 0.42, -1.35 + dz * 0.52, BLACK, M.SmoothPlastic, D_, CFrame.Angles(0, ang, 0), chair)
			B.ball(chair, "Caster", 0.26, o * CFrame.new(dx * 1.02, 0.13, -1.35 + dz * 1.02), BLACK, M.SmoothPlastic, D_)
		end
		-- interact point (server adds the "Use PC" prompt)
		S("InteractPoint", Vector3.new(1, 1, 1), 0, 3.2, -0.6, Color3.new(), M.SmoothPlastic, { Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false })
		return st
	end
	-- island centred at x = -2. Station local -Z is the user side, so yaw 90 seats the
	-- user on the west (facing east, desk against the divider) and yaw -90 the mirror.
	local id = 1
	for _, z in ipairs({ 17, 23.5, 30, 36.5 }) do
		station(id, -5.4, z, 90); id += 1
		station(id, 1.4, z, -90); id += 1
	end
	-- island divider with a low planter of moss and a brass rail
	P("Divider", Vector3.new(0.6, 2.2, 28), -2, 4.4, 26.75, Color3.fromRGB(26, 26, 28), M.Metal, D_)
	P("DividerCap", Vector3.new(1.0, 0.15, 28.4), -2, 5.55, 26.75, Color3.fromRGB(70, 58, 44), M.Metal, D_)
	-- pendant lamps above the island
	for _, z in ipairs({ 17, 23.5, 30, 36.5 }) do
		for _, x in ipairs({ -4.0, 0.0 }) do
			local wire = P("PendantWire", Vector3.new(0.06, 4.6, 0.06), x, info.gfH - 3.3, z, Color3.fromRGB(10, 10, 10), M.SmoothPlastic, D_)
			local shade = B.cyl(interior, "PendantShade", 1.6, 0.9, cf * CFrame.new(x, floorTop + info.gfH - 5.9, z), Color3.fromRGB(26, 28, 28), M.Metal, D_)
			local bulb = B.ball(interior, "PendantBulb", 0.55, cf * CFrame.new(x, floorTop + info.gfH - 6.4, z), Color3.fromRGB(255, 214, 160), M.Neon, D_)
			B.spotLight(bulb, Enum.NormalId.Bottom, Color3.fromRGB(255, 200, 150), 1.1, 14, 80, false)
		end
	end

	-- ===== coffee bar along the east wall =====
	local BX = W / 2 - 4.5
	P("BarBody", Vector3.new(2.4, 3.6, 18), BX, 1.8, 13, Color3.fromRGB(34, 30, 28), M.Wood)
	P("BarTop", Vector3.new(3.0, 0.25, 18.4), BX, 3.72, 13, Color3.fromRGB(58, 58, 60), M.Marble, D_)
	P("BarFoot", Vector3.new(0.2, 0.2, 18), BX - 1.4, 0.7, 13, C.brass, M.Metal, D_)
	P("BackCounter", Vector3.new(2.2, 3.4, 18), W / 2 - 1.1 - 0.2, 1.7, 13, Color3.fromRGB(30, 28, 26), M.Wood, D_)
	P("BackSplash", Vector3.new(0.2, 5, 18), W / 2 - 1.05, 6.0, 13, Color3.fromRGB(40, 50, 44), M.CeramicTiles, D_)
	for i = 0, 2 do
		P("Shelf", Vector3.new(1.4, 0.2, 14), W / 2 - 1.8, 6 + i * 2, 13, Color3.fromRGB(46, 36, 28), M.Wood, D_)
		for q = 0, 9 do
			P("Jar", Vector3.new(0.6, 1.0, 0.6), W / 2 - 1.8, 6.6 + i * 2, 7 + q * 1.3, Color3.fromRGB(70 + q * 6, 60 + i * 10, 50), M.Glass, B.merge(D_, { Transparency = 0.3 }))
		end
	end
	P("Espresso", Vector3.new(1.6, 1.6, 2.4), W / 2 - 1.8, 4.3, 9, Color3.fromRGB(150, 150, 152), M.Metal, D_)
	P("Grinder", Vector3.new(0.9, 1.6, 0.9), W / 2 - 1.8, 4.3, 11.2, Color3.fromRGB(28, 28, 30), M.Metal, D_)
	P("Register", Vector3.new(1.3, 0.9, 1.2), BX, 4.3, 18, Color3.fromRGB(24, 24, 26), M.SmoothPlastic, D_)
	for z = 6, 20, 3.5 do
		B.cyl(interior, "StoolPost", 0.35, 2.6, cf * CFrame.new(BX - 2.6, floorTop + 1.3, z), Color3.fromRGB(30, 30, 30), M.Metal, D_)
		B.cyl(interior, "StoolSeat", 1.5, 0.35, cf * CFrame.new(BX - 2.6, floorTop + 2.75, z), Color3.fromRGB(70, 46, 32), M.Leather)
	end
	-- menu board
	local menu = P("MenuBoard", Vector3.new(0.2, 4.2, 7.5), W / 2 - 1.0, 9.2, 13, Color3.fromRGB(22, 24, 22), M.Slate, D_)
	B.text(menu, Enum.NormalId.Left, "ESPRESSO  2.50\nFLAT WHITE  3.80\nCOLD BREW  4.20\nDEGEN SHOT  6.90", { font = Enum.Font.Kalam, color = Color3.fromRGB(220, 220, 210), wrap = true, padding = 0.06, pps = 30 })

	-- ===== lounge in the west window =====
	local LX = -W / 2 + 7
	P("SofaBase", Vector3.new(3.2, 1.6, 12), -W / 2 + 2.8, 0.8, 9, Color3.fromRGB(46, 30, 22), M.Leather)
	P("SofaBack", Vector3.new(1.0, 2.6, 12), -W / 2 + 1.7, 2.6, 9, Color3.fromRGB(46, 30, 22), M.Leather)
	P("SofaArm", Vector3.new(3.2, 2.2, 0.9), -W / 2 + 2.8, 1.6, 3.2, Color3.fromRGB(46, 30, 22), M.Leather, D_)
	P("SofaArm", Vector3.new(3.2, 2.2, 0.9), -W / 2 + 2.8, 1.6, 14.8, Color3.fromRGB(46, 30, 22), M.Leather, D_)
	P("CoffeeTable", Vector3.new(3.4, 0.2, 6), LX + 1, 1.4, 9, Color3.fromRGB(36, 30, 26), M.Wood)
	P("CoffeeTableBase", Vector3.new(2.6, 1.2, 4.6), LX + 1, 0.6, 9, Color3.fromRGB(24, 24, 26), M.Metal, D_)
	P("Magazine", Vector3.new(1.2, 0.06, 1.6), LX + 0.6, 1.53, 8, Color3.fromRGB(180, 170, 150), M.SmoothPlastic, D_, CFrame.Angles(0, 0.4, 0))
	B.cyl(interior, "Mug", 0.45, 0.6, cf * CFrame.new(LX + 1.6, floorTop + 1.8, 10.2), Color3.fromRGB(220, 216, 208), M.SmoothPlastic, D_)
	-- wall screen on the back wall: live-market display placeholder (Server/Client can drive it later)
	local tvFrame = P("MarketWall", Vector3.new(18, 8, 0.4), -2, 8.5, D - 1.3, Color3.fromRGB(14, 14, 16), M.SmoothPlastic, D_)
	local tv = P("MarketScreen", Vector3.new(17, 7.2, 0.1), -2, 8.5, D - 1.55, Color3.fromRGB(10, 18, 14), M.SmoothPlastic, D_)
	do -- market board: header, candle chart, ticker column (static art; Server can drive it later)
		local g = Instance.new("SurfaceGui")
		g.Face = Enum.NormalId.Front; g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud; g.PixelsPerStud = 40
		g.LightInfluence = 0; g.Brightness = 1.1; g.Parent = tv
		local root = Instance.new("Frame"); root.Size = UDim2.fromScale(1, 1); root.BackgroundColor3 = Color3.fromRGB(9, 12, 16); root.BorderSizePixel = 0; root.Parent = g
		local pad = Instance.new("UIPadding"); pad.PaddingLeft = UDim.new(0, 22); pad.PaddingRight = UDim.new(0, 22); pad.PaddingTop = UDim.new(0, 16); pad.PaddingBottom = UDim.new(0, 16); pad.Parent = root
		local function label(txt, pos, size, color, font, xa)
			local t = Instance.new("TextLabel"); t.BackgroundTransparency = 1; t.Position = pos; t.Size = size
			t.FontFace = font or Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Medium)
			t.Text = txt; t.TextColor3 = color; t.TextXAlignment = xa or Enum.TextXAlignment.Left; t.TextScaled = true; t.Parent = root
			return t
		end
		local mono = Font.new("rbxasset://fonts/families/RobotoMono.json", Enum.FontWeight.Regular)
		label("PULSE", UDim2.fromOffset(0, 0), UDim2.new(0.3, 0, 0, 30), Color3.fromRGB(232, 236, 240), Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Bold))
		label("LIVE  ·  TOP MOVERS", UDim2.new(0.3, 0, 0, 6), UDim2.new(0.7, 0, 0, 20), Color3.fromRGB(120, 130, 140), mono, Enum.TextXAlignment.Right)
		local line = Instance.new("Frame"); line.BackgroundColor3 = Color3.fromRGB(32, 38, 46); line.BorderSizePixel = 0; line.Position = UDim2.fromOffset(0, 42); line.Size = UDim2.new(1, 0, 0, 2); line.Parent = root
		-- candles
		local chart = Instance.new("Frame"); chart.BackgroundTransparency = 1; chart.Position = UDim2.fromOffset(0, 56); chart.Size = UDim2.new(0.62, 0, 1, -56); chart.Parent = root
		local rng = Random.new(42)
		local p, n = 0.55, 34
		for i = 1, n do
			local o = p
			p = math.clamp(p + rng:NextNumber(-0.08, 0.1), 0.1, 0.92)
			local hi, lo = math.max(o, p) + rng:NextNumber(0.01, 0.05), math.min(o, p) - rng:NextNumber(0.01, 0.05)
			local col = p >= o and Color3.fromRGB(78, 216, 190) or Color3.fromRGB(242, 109, 126)
			local x = (i - 0.5) / n
			local wick = Instance.new("Frame"); wick.BorderSizePixel = 0; wick.BackgroundColor3 = col; wick.AnchorPoint = Vector2.new(0.5, 0)
			wick.Position = UDim2.fromScale(x, 1 - hi); wick.Size = UDim2.new(0, 2, hi - lo, 0); wick.Parent = chart
			local body = Instance.new("Frame"); body.BorderSizePixel = 0; body.BackgroundColor3 = col; body.AnchorPoint = Vector2.new(0.5, 0)
			body.Position = UDim2.fromScale(x, 1 - math.max(o, p)); body.Size = UDim2.new(0.6 / n, 0, math.max(math.abs(p - o), 0.012), 0); body.Parent = chart
		end
		-- ticker column
		local rows = { { "$TRNCH", "+212.4%" }, { "$BRIEF", "+38.1%" }, { "$NOOB", "-12.7%" }, { "$SUIT", "+7.9%" }, { "$CASE", "-3.2%" } }
		for i, r in ipairs(rows) do
			local y = 60 + (i - 1) * 46
			local up = r[2]:sub(1, 1) == "+"
			label(r[1], UDim2.new(0.66, 0, 0, y), UDim2.new(0.18, 0, 0, 26), Color3.fromRGB(220, 224, 230), mono)
			label(r[2], UDim2.new(0.82, 0, 0, y), UDim2.new(0.18, 0, 0, 26), up and Color3.fromRGB(78, 216, 190) or Color3.fromRGB(242, 109, 126), mono, Enum.TextXAlignment.Right)
		end
	end
	tv.Name = "MarketScreen"
	-- back doors (staff / restroom), closed
	for _, x in ipairs({ -18, 14 }) do
		P("InteriorDoor", Vector3.new(4, 7.6, 0.3), x, 3.8, D - 1.2, Color3.fromRGB(46, 40, 34), M.Wood)
		P("DoorKnob", Vector3.new(0.3, 0.3, 0.3), x + 1.4, 3.6, D - 1.45, C.brass, M.Metal, D_)
	end
	local wc = P("RestroomSign", Vector3.new(1.6, 0.6, 0.1), 14, 8.4, D - 1.4, Color3.fromRGB(22, 22, 22), M.SmoothPlastic, D_)
	B.text(wc, Enum.NormalId.Front, "RESTROOMS", { font = Enum.Font.GothamBold, color = Color3.fromRGB(200, 200, 200), pps = 60 })
	-- warm ambient fill
	for _, z in ipairs({ 8, 26, 44 }) do
		local f = P("AmbientFill", Vector3.new(0.2, 0.2, 0.2), 0, info.gfH - 2.5, z, Color3.new(), M.SmoothPlastic, B.merge(D_, { Transparency = 1 }))
		B.pointLight(f, Color3.fromRGB(255, 200, 160), 0.45, 30)
	end

	-- ===== ATM against the back wall (ATMs folder contract) =====
	A.atm(cf * CFrame.new(20, floorTop, D - 2.6), "ATM_Cafe")
	return cafe, cf, info
end
