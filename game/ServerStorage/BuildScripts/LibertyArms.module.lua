-- Liberty Arms (gunsmith in a Victorian brick building). Contracts used by WeaponService:
--   World.LibertyArms.Displays.Display_<id>.WeaponBuy (WeaponId attr) + ProximityPrompt "WeaponPrompt".
-- Guns on display are cloned from ServerStorage.Weapons (WeaponModels). Same 44x40 footprint as before.
-- Rebuild: require(game.ServerStorage.BuildScripts.LibertyArms:Clone())()
return function()
	local SS = game:GetService("ServerStorage")
	local RS = game:GetService("ReplicatedStorage")
	local B = require(SS.RBXBuilder:Clone())
	local TL = require(SS.BuildScripts.TownLayout:Clone())
	local Catalog = require(RS.WeaponCatalog:Clone())
	local M = B.M
	local world = workspace.World
	local old = world:FindFirstChild("LibertyArms"); if old then old:Destroy() end
	local shop = B.model(world, "LibertyArms")
	local D_ = B.DETAIL
	local cf = TL.lot("MainStreet", 278, 1, 28.0, 0)
	local rng = Random.new(1887)
	local function L(x, y, z) return cf * CFrame.new(x, y, z) end
	local function P(parent, n, size, x, y, z, col, mat, props, rot)
		return B.part(parent, n, size, L(x, y, z) * (rot or CFrame.new()), col, mat, props)
	end

	local W, D = 44, 40
	local FY = 1.0                 -- shop floor
	local G = 13.5                 -- ground-floor height
	local U = 10                   -- upper floor
	local TOP = FY + G + U         -- eaves line
	local T = 1.2
	local BRICK = Color3.fromRGB(84, 64, 54)       -- soot-darkened stock brick
	local BRICK_DK = Color3.fromRGB(52, 40, 36)
	local STONE = Color3.fromRGB(150, 142, 128)
	local TIMBER = Color3.fromRGB(132, 46, 38)     -- painted oxblood shopfront (reads under the gloom)
	local TIMBER_DK = Color3.fromRGB(78, 28, 24)
	local GOLD = Color3.fromRGB(212, 172, 96)
	local IRON = Color3.fromRGB(22, 22, 22)
	local SLATE = Color3.fromRGB(52, 54, 58)
	local LAMP = Color3.fromRGB(255, 206, 150)
	local MAHOGANY = Color3.fromRGB(74, 38, 28)

	-- ===== shell: brick walls, the ground-floor front is an open shopfront bay =====
	local sh = B.model(shop, "Shell")
	P(sh, "Foundation", Vector3.new(W + 0.4, 3.6, D + 0.4), 0, FY - 1.8 - 0.05, D / 2, BRICK_DK, M.Brick)
	P(sh, "Floor", Vector3.new(W - 2 * T, 0.1, D - 2 * T), 0, FY - 0.05, D / 2, Color3.fromRGB(88, 62, 44), M.WoodPlanks)
	local front = L(0, FY, 0)
	B.wall(sh, "BrickFront", front, W, G + U, T, {
		{ x = 0, y = 0, w = 38, h = 11.2 },
		{ x = -15, y = G + 2, w = 3.6, h = 6 }, { x = -5, y = G + 2, w = 3.6, h = 6 }, { x = 5, y = G + 2, w = 3.6, h = 6 }, { x = 15, y = G + 2, w = 3.6, h = 6 },
	}, BRICK, M.Brick)
	for _, sx in ipairs({ -1, 1 }) do
		B.wall(sh, "BrickSide", L(sx * W / 2, FY, D / 2) * CFrame.Angles(0, -sx * math.pi / 2, 0), D, G + U, T,
			{ { x = -8, y = 3.5, w = 3.4, h = 6 }, { x = 6, y = 3.5, w = 3.4, h = 6 } }, BRICK, M.Brick)
	end
	B.wall(sh, "BrickBack", L(0, FY, D) * CFrame.Angles(0, math.pi, 0), W, G + U, T, { { x = 15, y = 0, w = 4, h = 8 } }, BRICK, M.Brick)
	P(sh, "UpperFloor", Vector3.new(W - 2 * T, 1.0, D - 2 * T), 0, FY + G + 0.5, D / 2, Color3.fromRGB(60, 46, 36), M.Wood)
	-- string course + eaves cornice with corbels
	P(sh, "StringCourse", Vector3.new(W + 0.4, 0.6, T + 0.4), 0, FY + G + 0.9, 0, STONE, M.Limestone, D_)
	for k = 0, 2 do
		P(sh, "Cornice", Vector3.new(W + 0.6 + k * 0.6, 0.5, T + 0.4 + k * 0.4), 0, TOP - 1.2 + k * 0.5, -0.1 - k * 0.2, k == 2 and STONE or BRICK, k == 2 and M.Limestone or M.Brick, D_)
	end
	for x = -20, 20, 2.5 do P(sh, "Corbel", Vector3.new(0.6, 0.8, 0.8), x, TOP - 1.7, -T / 2 - 0.4, STONE, M.Limestone, D_) end
	-- pitched slate roof, ridge parallel to the street, brick gables and chimney stacks
	local RISE, half = 7, D / 2
	local slope = math.atan2(RISE, half)
	local plen = math.sqrt(half * half + RISE * RISE) + 1.2
	P(sh, "RoofFront", Vector3.new(W + 1.6, 0.6, plen), 0, TOP + RISE / 2 + 0.3, half / 2 - 0.3, SLATE, M.Slate, nil, CFrame.Angles(-slope, 0, 0))
	P(sh, "RoofBack", Vector3.new(W + 1.6, 0.6, plen), 0, TOP + RISE / 2 + 0.3, D - half / 2 + 0.3, SLATE, M.Slate, nil, CFrame.Angles(slope, 0, 0))
	P(sh, "Ridge", Vector3.new(W + 1.8, 0.5, 0.9), 0, TOP + RISE + 0.6, half, Color3.fromRGB(40, 42, 44), M.Slate, D_)
	for _, sx in ipairs({ -1, 1 }) do
		B.wedge(sh, "Gable", Vector3.new(T, RISE, half), L(sx * (W / 2 - T / 2), TOP + RISE / 2, half / 2), BRICK, M.Brick)
		B.wedge(sh, "Gable", Vector3.new(T, RISE, half), L(sx * (W / 2 - T / 2), TOP + RISE / 2, D - half / 2) * CFrame.Angles(0, math.pi, 0), BRICK, M.Brick)
		local cx = sx * (W / 2 - 2)
		P(sh, "Chimney", Vector3.new(3.2, RISE + 6, 2.6), cx, TOP + (RISE + 6) / 2, half, BRICK, M.Brick)
		P(sh, "ChimneyCap", Vector3.new(3.8, 0.5, 3.2), cx, TOP + RISE + 6.25, half, STONE, M.Limestone, D_)
		for _, px in ipairs({ -0.7, 0.7 }) do
			B.cyl(sh, "ChimneyPot", 0.8, 1.6, L(cx + px, TOP + RISE + 7.3, half), Color3.fromRGB(150, 82, 56), M.Brick, D_)
		end
		B.part(sh, "Soot", Vector3.new(3.24, 2.5, 2.64), L(cx, TOP + RISE + 4.6, half), Color3.fromRGB(20, 18, 18), M.SmoothPlastic, B.merge(D_, { Transparency = 0.55 }))
	end
	-- downpipe and a soot streak or two
	P(sh, "Downpipe", Vector3.new(0.4, G + U, 0.4), -W / 2 + 0.5, FY + (G + U) / 2, -T / 2 - 0.3, IRON, M.Metal, D_)
	P(sh, "Hopper", Vector3.new(0.9, 0.8, 0.9), -W / 2 + 0.5, TOP - 1.6, -T / 2 - 0.35, IRON, M.Metal, D_)
	for k = 1, 3 do
		P(sh, "Streak", Vector3.new(rng:NextNumber(1, 2.4), rng:NextNumber(3, 6), 0.04), rng:NextNumber(-18, 18), FY + G + rng:NextNumber(2, 5), -T / 2 - 0.03,
			Color3.fromRGB(26, 22, 20), M.SmoothPlastic, B.merge(D_, { Transparency = 0.75 }))
	end

	-- upper floor: sash windows with stone lintels and sills (the gunsmith's flat)
	for i, x in ipairs({ -15, -5, 5, 15 }) do
		local wy = FY + G + 5
		B.window(sh, L(x, wy, 0.2), 3.6, 6, 0.4, { frame = 0.3, frameColor = Color3.fromRGB(214, 206, 188), rows = 2, cols = 2, mullion = 0.14, tint = Color3.fromRGB(70, 74, 72), transparency = 0.45, sill = true, sillColor = STONE })
		P(sh, "Lintel", Vector3.new(4.6, 0.8, T + 0.2), x, wy + 3.4, 0, STONE, M.Limestone, D_)
		if i == 2 or i == 3 then
			P(sh, "Curtain", Vector3.new(1.6, 5.4, 0.15), x - 0.9, wy, 0.9, Color3.fromRGB(110, 46, 40), M.Fabric, D_)
			P(sh, "Curtain", Vector3.new(1.6, 5.4, 0.15), x + 0.9, wy, 0.9, Color3.fromRGB(110, 46, 40), M.Fabric, D_)
		end
		if i == 3 then
			local glow = P(sh, "RoomGlow", Vector3.new(0.4, 0.4, 0.4), x, wy, 2.5, Color3.new(), M.SmoothPlastic, B.merge(D_, { Transparency = 1 }))
			B.pointLight(glow, LAMP, 0.8, 10)
			B.tag(glow, "NightLight")
		end
	end

	-- ===== timber shopfront =====
	local sf = B.model(shop, "Shopfront")
	for _, x in ipairs({ -18.6, -4.4, 4.4, 18.6 }) do
		P(sf, "Pilaster", Vector3.new(1.0, 11.2, 0.6), x, FY + 5.6, -0.3, TIMBER, M.Wood)
		P(sf, "PilasterBase", Vector3.new(1.3, 1.2, 0.8), x, FY + 0.6, -0.4, TIMBER_DK, M.Wood, D_)
		if math.abs(x) > 10 then P(sf, "Console", Vector3.new(1.2, 1.8, 1.0), x, FY + 12.0, -0.5, TIMBER, M.Wood, D_) end -- outer brackets only (keep the lettering clear)
	end
	-- fascia with gilded woodtype lettering, mouldings above and below
	P(sf, "FasciaMouldLow", Vector3.new(39.6, 0.3, 0.9), 0, FY + 11.15, -0.5, TIMBER_DK, M.Wood, D_)
	local fascia = P(sf, "Fascia", Vector3.new(38.6, 2.4, 0.4), 0, FY + 12.5, -0.55, TIMBER, M.Wood)
	local _, fg = B.text(fascia, Enum.NormalId.Front, "LIBERTY  ARMS", { font = Enum.Font.Antique, color = GOLD, pps = 30, padding = 0.12, stroke = Color3.fromRGB(30, 10, 8), strokeTransparency = 0.4 })
	fg.LightInfluence = 0.35; fg.Brightness = 1.15
	P(sf, "FasciaCornice", Vector3.new(40.4, 0.5, 1.4), 0, FY + 13.95, -0.6, TIMBER_DK, M.Wood, D_)
	-- display windows: timber stall risers, glass, small-pane top lights
	for _, cx in ipairs({ -11.5, 11.5 }) do
		P(sf, "StallRiser", Vector3.new(13.2, 2.6, 0.5), cx, FY + 1.3, 0.3, TIMBER, M.Wood)
		P(sf, "RiserPanel", Vector3.new(11.6, 1.6, 0.1), cx, FY + 1.3, 0.0, TIMBER_DK, M.Wood, D_)
		B.window(sf, L(cx, FY + 2.6 + 3.0, 0.4), 13.2, 6.0, 0.4, { frame = 0.35, frameColor = TIMBER, cols = 2, tint = Color3.fromRGB(150, 146, 132), transparency = 0.78 })
		B.window(sf, L(cx, FY + 2.6 + 6.0 + 1.25, 0.4), 13.2, 2.5, 0.4, { frame = 0.3, frameColor = TIMBER, cols = 8, mullion = 0.12, tint = Color3.fromRGB(110, 104, 84), transparency = 0.5 })
		-- spear-topped iron grille
		for k = 0, 18 do
			local x = cx - 6.3 + k * 0.7
			P(sf, "GrilleBar", Vector3.new(0.1, 6.4, 0.1), x, FY + 2.6 + 3.2, -0.25, IRON, M.Metal, D_)
			B.wedge(sf, "Finial", Vector3.new(0.12, 0.3, 0.12), L(x, FY + 9.0, -0.25), IRON, M.Metal, D_)
		end
		for _, y in ipairs({ FY + 3.0, FY + 8.6 }) do P(sf, "GrilleRail", Vector3.new(13.2, 0.18, 0.14), cx, y, -0.25, IRON, M.Metal, D_) end
	end
	-- warm display-window lighting (the shop reads as open from the street)
	for _, cx in ipairs({ -11.5, 11.5 }) do
		for _, dx in ipairs({ -4, 4 }) do
			local wl = P(sf, "WindowLight", Vector3.new(0.4, 0.2, 0.4), cx + dx, FY + 6.5, 3.0, Color3.fromRGB(30, 28, 26), M.Metal, B.merge(D_, { Transparency = 1 }))
			B.pointLight(wl, LAMP, 1.4, 12)
		end
	end
	-- recessed entry: mosaic floor, doors pinned open, glazed transom
	P(sf, "EntryTransomFrame", Vector3.new(8.8, 2.6, 0.5), 0, FY + 9.9, 0.3, TIMBER, M.Wood)
	B.window(sf, L(0, FY + 9.9, 0.35), 7.6, 1.8, 0.4, { frame = 0.25, frameColor = TIMBER, cols = 5, mullion = 0.1, tint = Color3.fromRGB(120, 110, 84), transparency = 0.45 })
	for k = 0, 7 do
		for j = 0, 2 do
			P(sf, "Mosaic", Vector3.new(1.0, 0.06, 1.0), -3.5 + k * 1.0, FY + 0.03, 0.5 + j * 1.0, ((k + j) % 2 == 0) and Color3.fromRGB(214, 208, 194) or Color3.fromRGB(28, 28, 30), M.Marble, D_)
		end
	end
	P(sf, "Step", Vector3.new(9, FY - 0.3, 1.6), 0, (FY - 0.3) / 2 + 0.3, -0.8, STONE, M.Limestone)
	for _, sx in ipairs({ -1, 1 }) do
		local d = L(sx * 3.9, FY + 4.4, 1.8) * CFrame.Angles(0, math.pi / 2, 0)
		B.part(sf, "DoorLeaf", Vector3.new(3.4, 8.8, 0.25), d, TIMBER, M.Wood)
		B.glass(sf, "DoorGlass", Vector3.new(2.4, 3.6, 0.1), d * CFrame.new(0, 1.8, -0.15), Color3.fromRGB(110, 110, 100), 0.5)
		B.part(sf, "DoorKnob", Vector3.new(0.25, 0.25, 0.25), d * CFrame.new(sx * 1.3, -0.5, -0.2), Color3.fromRGB(190, 150, 80), M.Metal, D_)
	end
	-- canvas awning over the windows
	P(sf, "AwningBox", Vector3.new(38, 0.6, 0.7), 0, FY + 10.9, -1.0, TIMBER_DK, M.Wood, D_)
	P(sf, "Awning", Vector3.new(37.6, 0.12, 4.6), 0, FY + 10.0, -3.0, Color3.fromRGB(42, 48, 42), M.Fabric, D_, CFrame.Angles(math.rad(-20), 0, 0))
	P(sf, "AwningValance", Vector3.new(37.6, 0.6, 0.1), 0, FY + 8.95, -5.2, Color3.fromRGB(42, 48, 42), M.Fabric, D_)
	for _, x in ipairs({ -18.6, 18.6 }) do P(sf, "AwningArm", Vector3.new(0.1, 0.1, 4.8), x, FY + 9.9, -3.0, IRON, M.Metal, D_, CFrame.Angles(math.rad(-20), 0, 0)) end
	-- gas lanterns on brackets either side
	for _, sx in ipairs({ -1, 1 }) do
		local x = sx * 20.6
		P(sf, "LanternArm", Vector3.new(0.14, 0.14, 1.6), x, FY + 12.4, -0.9, IRON, M.Metal, D_)
		local lan = P(sf, "Lantern", Vector3.new(0.9, 1.3, 0.9), x, FY + 11.6, -1.6, LAMP, M.Glass, B.merge(D_, { Transparency = 0.3 }))
		P(sf, "LanternCap", Vector3.new(1.2, 0.3, 1.2), x, FY + 12.4, -1.6, IRON, M.Metal, D_)
		B.pointLight(lan, LAMP, 0.9, 14)
		B.tag(lan, "NightLight")
	end
	-- cast-iron trade sign: crossed rifles hanging from a scroll bracket (no text)
	do
		local bx = W / 2 - 0.6
		P(sf, "SignBracket", Vector3.new(0.18, 0.18, 3.4), bx, FY + 15.6, -1.7, IRON, M.Metal, D_)
		P(sf, "SignBrace", Vector3.new(0.12, 0.12, 2.4), bx, FY + 14.8, -0.9, IRON, M.Metal, D_, CFrame.Angles(math.rad(40), 0, 0))
		local sc = L(bx, FY + 13.4, -2.6)
		for _, sgn in ipairs({ -1, 1 }) do
			local r = sc * CFrame.Angles(sgn * math.rad(35), 0, 0)
			B.part(sf, "SignBarrel", Vector3.new(0.14, 3.4, 0.14), r * CFrame.new(0, 0.6, 0), IRON, M.Metal, D_)
			B.part(sf, "SignStock", Vector3.new(0.18, 1.2, 0.45), r * CFrame.new(0, -1.5, 0.08), IRON, M.Metal, D_)
		end
		B.cyl(sf, "SignRing", 0.9, 0.08, sc * CFrame.Angles(0, 0, math.pi / 2), IRON, M.Metal, D_)
	end

	-- ===== interior =====
	local int = B.model(shop, "Interior")
	local vol = P(int, "InteriorVolume", Vector3.new(W - 2, G, D - 2), 0, FY + G / 2, D / 2, Color3.new(), M.SmoothPlastic, { Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false })
	B.tag(vol, "InteriorVolume"); B.tag(vol, "SafeZone")
	-- timber wainscot + warm plaster, pressed-tin ceiling
	for _, w in ipairs({ { 0, D - T - 0.08, W - 2 * T, 0 }, { -(W / 2 - T - 0.08), D / 2, D - 2 * T, 90 }, { W / 2 - T - 0.08, D / 2, D - 2 * T, 90 } }) do
		P(int, "Wainscot", Vector3.new(w[3], 4.5, 0.15), w[1], FY + 2.25, w[2], Color3.fromRGB(58, 34, 24), M.Wood, D_, CFrame.Angles(0, math.rad(w[4]), 0))
		P(int, "DadoRail", Vector3.new(w[3], 0.25, 0.3), w[1], FY + 4.6, w[2], Color3.fromRGB(46, 26, 18), M.Wood, D_, CFrame.Angles(0, math.rad(w[4]), 0))
		P(int, "Plaster", Vector3.new(w[3], G - 4.7, 0.1), w[1], FY + 4.7 + (G - 4.7) / 2, w[2] + (w[4] == 0 and 0.02 or 0), Color3.fromRGB(150, 138, 116), M.Plaster, D_, CFrame.Angles(0, math.rad(w[4]), 0))
	end
	P(int, "TinCeiling", Vector3.new(W - 2 * T, 0.1, D - 2 * T), 0, FY + G - 0.05, D / 2, Color3.fromRGB(150, 146, 136), M.DiamondPlate, { CastShadow = false })
	-- mahogany glass-top counters, U-shape facing the entrance
	local function counter(x, z, len, yaw)
		local o = L(x, FY, z) * CFrame.Angles(0, math.rad(yaw), 0)
		B.part(int, "CounterBase", Vector3.new(len, 2.6, 2.6), o * CFrame.new(0, 1.3, 0), MAHOGANY, M.Wood)
		B.part(int, "CounterPlinth", Vector3.new(len + 0.2, 0.4, 2.8), o * CFrame.new(0, 0.2, 0), Color3.fromRGB(40, 22, 16), M.Wood, D_)
		B.part(int, "CounterGlassTop", Vector3.new(len, 0.1, 2.6), o * CFrame.new(0, 4.1, 0), Color3.fromRGB(190, 200, 196), M.Glass, B.merge(D_, { Transparency = 0.7 }))
		B.part(int, "CounterGlassFront", Vector3.new(len, 1.4, 0.1), o * CFrame.new(0, 3.35, -1.25), Color3.fromRGB(190, 200, 196), M.Glass, B.merge(D_, { Transparency = 0.7 }))
		for _, ex in ipairs({ -len / 2 + 0.1, len / 2 - 0.1 }) do
			B.part(int, "CounterPost", Vector3.new(0.2, 1.5, 2.6), o * CFrame.new(ex, 3.35, 0), MAHOGANY, M.Wood, D_)
		end
		B.part(int, "CounterFelt", Vector3.new(len - 0.4, 0.05, 2.4), o * CFrame.new(0, 2.63, 0), Color3.fromRGB(28, 50, 34), M.Fabric, D_)
		return o
	end
	local cFront = counter(0, 22, 20, 0)
	local cLeft = counter(-12, 14, 12, 90)
	local cRight = counter(12, 14, 12, -90)
	-- weapon displays (one per catalog item) on the felt, with paper price tags
	local weapons = SS:FindFirstChild("Weapons")
	local displays = B.folder(shop, "Displays")
	local spots = { { cFront, 7.5 }, { cFront, 2.5 }, { cFront, -2.5 }, { cFront, -7.5 }, { cRight, 0 }, { cLeft, 2.5 }, { cLeft, -2.5 } }
	local function placeTool(tool, place, parent)
		local body = tool:FindFirstChild("Gun") or tool
		for _, p in ipairs(body:GetChildren()) do
			if p:IsA("BasePart") then
				local c = p:Clone()
				for _, w in ipairs(c:GetChildren()) do if w:IsA("WeldConstraint") or w:IsA("Attachment") then w:Destroy() end end
				c.Anchored = true; c.CanCollide = false
				c.CFrame = place * CFrame.new(0, 100, 0):ToObjectSpace(p.CFrame)
				c.Parent = parent
			end
		end
	end
	for i, item in ipairs(Catalog.Items) do
		local spot = spots[i]
		if not spot then break end
		local o = spot[1] * CFrame.new(spot[2], 0, 0)
		local d = B.model(displays, "Display_" .. item.id)
		local tool = weapons and weapons:FindFirstChild(item.name)
		if tool then placeTool(tool, o * CFrame.new(0, 2.85, 0.2) * CFrame.Angles(0, math.rad(90), math.rad(90)), d) end
		local card = B.part(d, "PriceTag", Vector3.new(1.6, 0.8, 0.04), o * CFrame.new(0, 3.3, -1.32) * CFrame.Angles(math.rad(-10), 0, 0), Color3.fromRGB(226, 214, 186), M.SmoothPlastic, D_)
		B.text(card, Enum.NormalId.Front, item.name .. "\n$" .. string.format("%d", item.price):reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", ""), { font = Enum.Font.Garamond, color = Color3.fromRGB(40, 28, 20), pps = 80, wrap = true, padding = 0.06 })
		local buy = B.part(d, "WeaponBuy", Vector3.new(3, 3, 1), o * CFrame.new(0, 4.2, -2.2), Color3.new(), M.SmoothPlastic, { Transparency = 1, CanCollide = false, CanTouch = false })
		buy:SetAttribute("WeaponId", item.id)
		local pp = B.prompt(buy, "Buy", item.name .. "  •  $" .. item.price, 6, 0.6)
		pp.Name = "WeaponPrompt"
	end
	-- long-gun rack on the back wall
	P(int, "RackBoard", Vector3.new(30, 0.6, 1.0), 0, FY + 3.2, D - T - 0.6, MAHOGANY, M.Wood, D_)
	P(int, "RackTop", Vector3.new(30, 0.4, 0.8), 0, FY + 9.6, D - T - 0.5, MAHOGANY, M.Wood, D_)
	if weapons then
		local rackGuns = { "M4A1", "AKM", "MP5", "M4A1", "AKM", "M60", "MP5" }
		for i, nm in ipairs(rackGuns) do
			local tool = weapons:FindFirstChild(nm)
			if tool then placeTool(tool, L(-12 + (i - 1) * 4, FY + 6.4, D - T - 1.1) * CFrame.Angles(0, math.rad(-90), math.rad(90)) * CFrame.Angles(0, 0, math.rad(-8)), int) end
		end
	end
	-- ammo crates and shelves (west wall), gunsmith's bench with a vise (east wall)
	for r = 0, 2 do
		P(int, "Shelf", Vector3.new(1.8, 0.25, 12), -W / 2 + 2.4, FY + 5.6 + r * 2.2, 15, MAHOGANY, M.Wood, D_)
		for k = 0, 6 do
			P(int, "AmmoBox", Vector3.new(1.0, 0.8, 1.3), -W / 2 + 2.4, FY + 6.15 + r * 2.2, 10 + k * 1.6, ({ Color3.fromRGB(150, 110, 40), Color3.fromRGB(46, 70, 52), Color3.fromRGB(112, 40, 34) })[(k + r) % 3 + 1], M.Cardboard, D_)
		end
	end
	for k = 0, 3 do
		P(int, "Crate", Vector3.new(2.6, 1.8, 2.0), -W / 2 + 3, FY + 0.9 + (k > 1 and 1.8 or 0), 26 + (k % 2) * 2.4, Color3.fromRGB(110, 84, 54), M.WoodPlanks)
	end
	P(int, "Workbench", Vector3.new(2.8, 3.2, 9), W / 2 - 2.6, FY + 1.6, 30, Color3.fromRGB(96, 70, 46), M.WoodPlanks)
	P(int, "BenchTop", Vector3.new(3.0, 0.3, 9.4), W / 2 - 2.6, FY + 3.35, 30, Color3.fromRGB(70, 50, 32), M.Wood, D_)
	P(int, "Vise", Vector3.new(1.0, 0.9, 1.4), W / 2 - 2.0, FY + 4.0, 27.5, Color3.fromRGB(40, 60, 64), M.Metal, D_)
	P(int, "ViseJaw", Vector3.new(0.3, 0.6, 1.6), W / 2 - 1.4, FY + 4.1, 27.5, Color3.fromRGB(120, 120, 116), M.Metal, D_)
	for k = 0, 4 do P(int, "Tool", Vector3.new(0.12, 1.4, 0.3), W / 2 - T - 0.2, FY + 6 + (k % 2) * 0.3, 28 + k * 0.9, Color3.fromRGB(90, 90, 86), M.Metal, D_) end
	local benchLamp = P(int, "BenchLamp", Vector3.new(0.8, 0.5, 0.8), W / 2 - 2.6, FY + 7.5, 31, Color3.fromRGB(40, 60, 46), M.Metal, D_)
	B.spotLight(benchLamp, Enum.NormalId.Bottom, LAMP, 1.0, 10, 70, false)
	-- brass globe pendants
	for _, x in ipairs({ -10, 0, 10 }) do
		for _, z in ipairs({ 10, 24 }) do
			P(int, "LampRod", Vector3.new(0.08, 3.2, 0.08), x, FY + G - 1.6, z, Color3.fromRGB(170, 136, 76), M.Metal, D_)
			local globe = B.ball(int, "LampGlobe", 1.2, L(x, FY + G - 3.6, z), Color3.fromRGB(255, 226, 180), M.Glass, B.merge(D_, { Transparency = 0.2 }))
			B.part(int, "LampGallery", Vector3.new(0.9, 0.3, 0.9), L(x, FY + G - 3.0, z), Color3.fromRGB(170, 136, 76), M.Metal, D_)
			B.pointLight(globe, LAMP, 0.8, 18)
		end
	end
	-- a plain wall clock above the rack (no numerals)
	B.cyl(int, "ClockFace", 2.0, 0.15, L(0, FY + 11.4, D - T - 0.2) * CFrame.Angles(math.pi / 2, 0, 0), Color3.fromRGB(226, 218, 196), M.SmoothPlastic, D_)
	B.cyl(int, "ClockRim", 2.3, 0.12, L(0, FY + 11.4, D - T - 0.15) * CFrame.Angles(math.pi / 2, 0, 0), MAHOGANY, M.Wood, D_)
	P(int, "ClockHand", Vector3.new(0.08, 0.8, 0.05), 0, FY + 11.75, D - T - 0.3, IRON, M.Metal, D_)
	P(int, "ClockHand", Vector3.new(0.6, 0.08, 0.05), 0.28, FY + 11.4, D - T - 0.3, IRON, M.Metal, D_)
	return shop
end
