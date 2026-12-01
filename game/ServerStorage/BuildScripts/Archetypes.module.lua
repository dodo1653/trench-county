-- Archetypes: parametric building generators for the RBXfun town.
-- Frame convention: cf = front-centre of the lot at ground level; facade is the
-- local -Z face at z=0, the building body extends toward +Z (depth).
local A = {}
local SS = game:GetService("ServerStorage")
local B = require(SS.RBXBuilder:Clone())
A.B = B
local M = B.M

----------------------------------------------------------------- palettes
A.BRICK = {
	red      = { Color3.fromRGB(112, 62, 50), M.Brick },
	brown    = { Color3.fromRGB(92, 68, 56), M.Brick },
	soot     = { Color3.fromRGB(62, 52, 50), M.Brick },
	grey     = { Color3.fromRGB(104, 104, 102), M.Brick },
	painted  = { Color3.fromRGB(168, 166, 158), M.Brick },
	concrete = { Color3.fromRGB(128, 128, 124), M.Concrete },
	stucco   = { Color3.fromRGB(150, 148, 140), M.Plaster },
	stone    = { Color3.fromRGB(150, 144, 132), M.Limestone },
}
local TRIM_STONE = Color3.fromRGB(150, 146, 136)

local function wallProps(style, extra)
	local p = { }
	if style[3] then p.MaterialVariant = style[3] end
	if extra then for k, v in pairs(extra) do p[k] = v end end
	return p
end

-- window dressing behind glass: blinds/curtains/lit room, varied per window
local function dressWindow(parent, cf, w, h, rng, litChance)
	local roll = rng:NextNumber()
	local back = cf * CFrame.new(0, 0, 1.6)
	if rng:NextNumber() < (litChance or 0.2) then
		-- warm lit room
		B.part(parent, "RoomGlow", Vector3.new(w + 1, h + 1, 0.2), back * CFrame.new(0, 0, 0.6), Color3.fromRGB(255, 196, 132), M.Neon, B.merge(B.DETAIL, { Transparency = 0.55 }))
	else
		B.part(parent, "RoomDark", Vector3.new(w + 1, h + 1, 0.2), back * CFrame.new(0, 0, 0.6), Color3.fromRGB(24, 24, 26), M.SmoothPlastic, B.DETAIL)
	end
	if roll < 0.4 then
		-- venetian blind, partly lowered
		local down = h * rng:NextNumber(0.25, 1)
		B.part(parent, "Blind", Vector3.new(w - 0.4, down, 0.08), cf * CFrame.new(0, h / 2 - down / 2, 0.5), Color3.fromRGB(196, 190, 176), M.Fabric, B.DETAIL)
	elseif roll < 0.65 then
		-- curtains drawn to the sides
		local col = ({ Color3.fromRGB(110, 92, 74), Color3.fromRGB(80, 86, 92), Color3.fromRGB(120, 110, 96) })[rng:NextInteger(1, 3)]
		local cw = w * rng:NextNumber(0.2, 0.45)
		B.part(parent, "Curtain", Vector3.new(cw, h - 0.3, 0.1), cf * CFrame.new(-w / 2 + cw / 2 + 0.2, 0, 0.55), col, M.Fabric, B.DETAIL)
		B.part(parent, "Curtain", Vector3.new(cw, h - 0.3, 0.1), cf * CFrame.new(w / 2 - cw / 2 - 0.2, 0, 0.55), col, M.Fabric, B.DETAIL)
	end
end
A.dressWindow = dressWindow

----------------------------------------------------------------- commercial block
--[[ params:
	name, width, depth, floors (upper floors count), gfH, ufH, style (A.BRICK.*), seed,
	storefront = { bays = n, door = index(1..n) or "center", bulkhead = 2.2, transom = true, recessed = true,
	               frameColor, signText, signFont, signColor, signBg, signHeight },
	windowsPerFloor, windowW, windowH, lintel = "stone"|"soldier"|"arch", cornice = "stone"|"brick"|"metal",
	parapet, awning = { color, depth } or nil, fireEscape = "left"|"right"|nil, ghostSign = text or nil,
	sideWindows = bool, interior = "dark"|"none" ]]
function A.commercial(parent, cf, p)
	local rng = Random.new(p.seed or 1)
	local m = B.model(parent, p.name or "Building")
	local style = p.style or A.BRICK.red
	local W, D = p.width, p.depth
	-- proportions: character ~5 studs tall; shop ground floor ~4.5 m, upper floors ~3.3 m
	local gfH, ufH, nUp = p.gfH or 13, p.ufH or 10.5, p.floors or 1
	local T = 1
	local floorY = 0.7
	local topY = floorY + gfH + nUp * ufH
	local parapet = p.parapet or 3
	local totalH = topY + parapet
	local wcol, wmat = style[1], style[2]
	local WP = wallProps(style)
	local shell = B.model(m, "Shell")
	local detail = B.model(m, "Detail")

	-- foundation plinth + ground floor slab
	B.part(shell, "Foundation", Vector3.new(W + 0.4, floorY + 3, D + 0.4), cf * CFrame.new(0, floorY / 2 - 1.5, D / 2), Color3.fromRGB(84, 84, 82), M.Concrete)
	B.part(shell, "Floor", Vector3.new(W - 2 * T, 0.2, D - 2 * T), cf * CFrame.new(0, floorY + 0.1, D / 2), Color3.fromRGB(70, 66, 62), M.WoodPlanks, B.DETAIL)

	------------------------------------------------ storefront (ground floor front)
	local sf = p.storefront or {}
	local bays = sf.bays or 3
	local pil = sf.pilaster or 2.2
	local signH = sf.signHeight or 2.6
	local openH = gfH - signH - 0.8
	local bayW = (W - pil * (bays + 1)) / bays
	local doorBay = sf.door == "center" and math.ceil(bays / 2) or (sf.door or 1)
	local openings = {}
	local bayCenters = {}
	for i = 1, bays do
		local cx = -W / 2 + pil * i + bayW * (i - 0.5)
		bayCenters[i] = cx
		table.insert(openings, { x = cx, y = 0, w = bayW, h = openH })
	end
	local gfFront = B.wall(shell, "FrontWall", cf * CFrame.new(0, floorY, T / 2), W, gfH, T, openings, wcol, wmat, WP)
	-- sign band (fascia) with text
	local fasciaCol = sf.signBg or Color3.fromRGB(30, 32, 34)
	local signW = W - pil * 2 + 0.6
	local signY = floorY + openH + 0.4 + signH / 2
	local fascia = B.part(detail, "SignBand", Vector3.new(signW, signH, 0.45), cf * CFrame.new(0, signY, -0.22), fasciaCol, sf.signMaterial or M.Wood)
	-- moulded frame around the signboard
	local MOULD = sf.signTrim or Color3.fromRGB(214, 206, 188)
	B.part(detail, "SignMould", Vector3.new(signW + 0.5, 0.28, 0.6), cf * CFrame.new(0, signY + signH / 2 + 0.1, -0.3), MOULD, M.Wood, B.DETAIL)
	B.part(detail, "SignMould", Vector3.new(signW + 0.5, 0.28, 0.6), cf * CFrame.new(0, signY - signH / 2 - 0.1, -0.3), MOULD, M.Wood, B.DETAIL)
	B.part(detail, "SignMould", Vector3.new(0.28, signH + 0.5, 0.6), cf * CFrame.new(-signW / 2 - 0.1, signY, -0.3), MOULD, M.Wood, B.DETAIL)
	B.part(detail, "SignMould", Vector3.new(0.28, signH + 0.5, 0.6), cf * CFrame.new(signW / 2 + 0.1, signY, -0.3), MOULD, M.Wood, B.DETAIL)
	B.part(detail, "SignInner", Vector3.new(signW - 1.0, signH - 0.7, 0.05), cf * CFrame.new(0, signY, -0.47), fasciaCol:Lerp(Color3.new(0, 0, 0), 0.18), sf.signMaterial or M.Wood, B.DETAIL)
	if sf.signText then
		local lab = B.part(detail, "SignLettering", Vector3.new(signW - 1.4, signH - 0.9, 0.02), cf * CFrame.new(0, signY, -0.5), Color3.new(), M.SmoothPlastic, B.merge(B.DETAIL, { Transparency = 1 }))
		B.text(lab, Enum.NormalId.Front, sf.signText, { font = sf.signFont or Enum.Font.Garamond, color = sf.signColor or Color3.fromRGB(222, 198, 132), pps = 48, padding = 0.04 })
	end
	-- gilded lettering on the display glass (optional)
	if sf.windowLettering then
		for i, txt in pairs(sf.windowLettering) do
			local cx = bayCenters[i]
			if cx then
				local wl = B.part(detail, "WindowLettering", Vector3.new(bayW - 1.2, 1.6, 0.02), cf * CFrame.new(cx, floorY + (sf.bulkhead or 2.2) + 2.2, 0.55), Color3.new(), M.SmoothPlastic, B.merge(B.DETAIL, { Transparency = 1 }))
				B.text(wl, Enum.NormalId.Front, txt, { font = Enum.Font.Garamond, color = Color3.fromRGB(214, 178, 96), pps = 48 })
			end
		end
	end
	-- cornice ledge over the storefront
	B.part(detail, "StoreCornice", Vector3.new(W + 0.4, 0.5, 1.2), cf * CFrame.new(0, floorY + gfH - 0.25, -0.5), TRIM_STONE, M.Limestone, B.DETAIL)
	-- pilaster caps / bases
	for i = 0, bays do
		local px = -W / 2 + pil * (i + 0.5) + bayW * i
		B.part(detail, "PilasterBase", Vector3.new(pil + 0.3, 1.2, 0.4), cf * CFrame.new(px, floorY + 0.6, -0.15), TRIM_STONE, M.Limestone, B.DETAIL)
	end
	local frameCol = sf.frameColor or Color3.fromRGB(26, 28, 30)
	local bulk = sf.bulkhead or 2.2
	local transomH = sf.transom ~= false and 2.4 or 0
	local doors = {}
	for i = 1, bays do
		local cx = bayCenters[i]
		local recess = (sf.recessed ~= false) and 0.9 or 0.4
		if i == doorBay then
			-- door bay: glazed door(s) flanked by sidelights, transom above
			local dw = math.min(sf.doorWidth or 4.4, bayW - 1)
			local dh = openH - transomH
			local doorCF = cf * CFrame.new(cx, floorY + dh / 2, recess + 0.6)
			-- reveal/vestibule walls
			B.part(detail, "Reveal", Vector3.new(0.4, openH, recess + 0.6), cf * CFrame.new(cx - bayW / 2 + 0.2, floorY + openH / 2, (recess + 0.6) / 2), wcol, wmat, B.merge(WP, B.DETAIL))
			B.part(detail, "Reveal", Vector3.new(0.4, openH, recess + 0.6), cf * CFrame.new(cx + bayW / 2 - 0.2, floorY + openH / 2, (recess + 0.6) / 2), wcol, wmat, B.merge(WP, B.DETAIL))
			if sf.autoDoor then
				-- two sliding glass leaves (WorldDoors animates models tagged AutoDoor)
				local group = (p.name or "Shop") .. "_Entry"
				for _, sgn in ipairs({ -1, 1 }) do
					local leaf = B.model(detail, "DoorLeaf")
					-- leaves sit 0.5 behind the sidelight plane so they slide past the fixed glass (no coplanar flicker)
					local lcf = doorCF * CFrame.new(sgn * dw / 4, 0, 0.5)
					B.window(leaf, lcf, dw / 2, dh, 0.4, { frame = 0.35, frameColor = frameCol, tint = Color3.fromRGB(112, 126, 132), transparency = 0.66 })
					B.part(leaf, "Pull", Vector3.new(0.16, 2.6, 0.16), lcf * CFrame.new(-sgn * (dw / 4 - 0.5), 0, -0.3), Color3.fromRGB(170, 150, 110), M.Metal, B.DETAIL)
					for _, d in ipairs(leaf:GetDescendants()) do if d:IsA("BasePart") then d.CanCollide = d.Name == "WindowGlass" end end
					leaf.PrimaryPart = leaf:FindFirstChild("WindowGlass")
					leaf:SetAttribute("Group", group)
					leaf:SetAttribute("Slide", Vector3.new(sgn * (dw / 2 - 0.3), 0, 0))
					B.tag(leaf, "AutoDoor")
				end
			else
				local door = B.model(detail, "Door")
				B.window(door, doorCF, dw, dh, 0.5, { frame = 0.45, frameColor = frameCol, tint = Color3.fromRGB(40, 50, 56), transparency = 0.45, rows = 1 })
				B.part(door, "Push", Vector3.new(0.2, 3, 0.2), doorCF * CFrame.new(dw / 2 - 0.9, -0.5, -0.35), Color3.fromRGB(170, 150, 110), M.Metal, B.DETAIL)
				B.part(door, "Kick", Vector3.new(dw, 1.0, 0.55), doorCF * CFrame.new(0, -dh / 2 + 0.5, 0), frameCol, M.Metal, B.DETAIL)
			end
			local sideW = (bayW - dw) / 2
			if sideW > 0.8 then
				for _, sgn in ipairs({ -1, 1 }) do
					local sx = cx + sgn * (dw / 2 + sideW / 2)
					B.part(detail, "SideBulk", Vector3.new(sideW, bulk, 0.6), cf * CFrame.new(sx, floorY + bulk / 2, recess + 0.6), frameCol, M.Metal)
					B.window(detail, cf * CFrame.new(sx, floorY + bulk + (dh - bulk) / 2, recess + 0.6), sideW, dh - bulk, 0.5, { frame = 0.3, frameColor = frameCol, tint = Color3.fromRGB(46, 58, 64), transparency = 0.5 })
				end
			end
			if transomH > 0 then
				B.window(detail, cf * CFrame.new(cx, floorY + dh + transomH / 2, recess + 0.6), bayW, transomH, 0.5, { frame = 0.3, frameColor = frameCol, cols = 3, tint = Color3.fromRGB(46, 58, 64), transparency = 0.5 })
			end
			B.part(detail, "Threshold", Vector3.new(bayW, 0.25, recess + 0.6), cf * CFrame.new(cx, floorY + 0.16, (recess + 0.6) / 2), Color3.fromRGB(64, 64, 64), M.Granite, B.DETAIL)
			doors[#doors + 1] = { cf = doorCF, w = dw, h = dh }
		else
			-- display window over a panelled bulkhead
			B.part(detail, "Bulkhead", Vector3.new(bayW, bulk, 0.8), cf * CFrame.new(cx, floorY + bulk / 2, 0.55), frameCol, M.Metal)
			B.part(detail, "BulkPanel", Vector3.new(bayW - 1.0, bulk - 0.8, 0.1), cf * CFrame.new(cx, floorY + bulk / 2, 0.12), Color3.fromRGB(40, 42, 44), M.Metal, B.DETAIL)
			local gh = openH - bulk - transomH
			B.window(detail, cf * CFrame.new(cx, floorY + bulk + gh / 2, 0.6), bayW, gh, 0.5, { frame = 0.4, frameColor = frameCol, cols = sf.displayCols or 1, tint = Color3.fromRGB(112, 126, 132), transparency = 0.66 })
			if transomH > 0 then
				B.window(detail, cf * CFrame.new(cx, floorY + bulk + gh + transomH / 2, 0.6), bayW, transomH, 0.5, { frame = 0.3, frameColor = frameCol, cols = 4, tint = Color3.fromRGB(46, 58, 64), transparency = 0.5 })
			end
			if p.interior == "dark" then
				-- a dim shop behind the glass: back wall, shelving silhouettes, one weak light
				local back = B.part(detail, "ShopBack", Vector3.new(bayW, openH, 0.2), cf * CFrame.new(cx, floorY + openH / 2, 6), Color3.fromRGB(58, 54, 50), M.SmoothPlastic, B.DETAIL)
				for k = 0, 2 do
					B.part(detail, "Shelf", Vector3.new(bayW - 1, 0.25, 1.4), cf * CFrame.new(cx, floorY + 2.5 + k * 2.6, 5.2), Color3.fromRGB(46, 40, 34), M.Wood, B.DETAIL)
					for q = 1, rng:NextInteger(2, 5) do
						local bw = rng:NextNumber(0.6, 1.6)
						B.part(detail, "Stock", Vector3.new(bw, rng:NextNumber(0.8, 1.8), 0.9), cf * CFrame.new(cx + rng:NextNumber(-bayW / 2 + 1, bayW / 2 - 1), floorY + 2.6 + k * 2.6 + 0.6, 5.2), Color3.fromRGB(rng:NextInteger(60, 120), rng:NextInteger(56, 100), rng:NextInteger(50, 90)), M.SmoothPlastic, B.DETAIL)
					end
				end
				if rng:NextNumber() < 0.6 then
					local bulb = B.part(detail, "ShopLight", Vector3.new(0.6, 0.2, 0.6), cf * CFrame.new(cx, floorY + openH - 0.3, 3.5), Color3.fromRGB(255, 220, 170), M.Neon, B.DETAIL)
					B.pointLight(bulb, Color3.fromRGB(255, 206, 150), 0.7, 12)
				end
			end
		end
	end

	------------------------------------------------ upper floors
	local nWin = p.windowsPerFloor or math.max(2, math.floor(W / 9))
	local ww, wh = p.windowW or 3.4, p.windowH or 6.0
	local winCol = p.windowFrame or Color3.fromRGB(232, 230, 222)
	for f = 1, nUp do
		local y0 = floorY + gfH + (f - 1) * ufH
		local ops = {}
		local sill = 2.6
		for i = 1, nWin do
			local x = -W / 2 + W * (i - 0.5) / nWin
			table.insert(ops, { x = x, y = sill, w = ww, h = wh })
		end
		B.wall(shell, "FrontWall", cf * CFrame.new(0, y0, T / 2), W, ufH, T, ops, wcol, wmat, WP)
		for i, o in ipairs(ops) do
			local wcf = cf * CFrame.new(o.x, y0 + o.y + wh / 2, 0.55)
			B.window(detail, wcf, ww, wh, T, { frame = 0.2, frameColor = winCol, rows = 3, cols = 2, mullion = 0.1, inset = 0.25, tint = Color3.fromRGB(70, 84, 92), transparency = 0.4, sill = true, sillColor = TRIM_STONE })
			-- painted casing around the opening (reads as real trim, not a hole in a box)
			local CASE = p.casing or Color3.fromRGB(228, 226, 218)
			B.part(detail, "Casing", Vector3.new(ww + 0.9, 0.38, 0.22), wcf * CFrame.new(0, wh / 2 + 0.19, -0.66), CASE, M.Wood, B.DETAIL)
			B.part(detail, "Casing", Vector3.new(0.38, wh + 0.4, 0.22), wcf * CFrame.new(-ww / 2 - 0.19, 0, -0.66), CASE, M.Wood, B.DETAIL)
			B.part(detail, "Casing", Vector3.new(0.38, wh + 0.4, 0.22), wcf * CFrame.new(ww / 2 + 0.19, 0, -0.66), CASE, M.Wood, B.DETAIL)
			dressWindow(detail, wcf, ww, wh, rng, p.litChance or 0.18)
			-- lintel
			if p.lintel == "soldier" then
				B.part(detail, "Lintel", Vector3.new(ww + 1.0, 1.0, 0.3), wcf * CFrame.new(0, wh / 2 + 0.5, -0.65), wcol:Lerp(Color3.new(0, 0, 0), 0.15), wmat, B.merge(WP, B.DETAIL))
			elseif p.lintel ~= "none" then
				B.part(detail, "Lintel", Vector3.new(ww + 1.2, 0.8, 0.35), wcf * CFrame.new(0, wh / 2 + 0.4, -0.65), TRIM_STONE, M.Limestone, B.DETAIL)
			end
		end
		-- belt course between floors
		if f < nUp and p.beltCourse ~= false then
			B.part(detail, "Belt", Vector3.new(W + 0.2, 0.4, 0.3), cf * CFrame.new(0, y0 + ufH, -0.15), TRIM_STONE, M.Limestone, B.DETAIL)
		end
	end
	-- parapet + cornice
	B.part(shell, "Parapet", Vector3.new(W, parapet, T), cf * CFrame.new(0, topY + parapet / 2, T / 2), wcol, wmat, WP)
	local cs = p.cornice or "stone"
	if cs == "metal" then
		B.part(detail, "Cornice", Vector3.new(W + 1.6, 1.4, 1.8), cf * CFrame.new(0, topY + 0.2, -0.6), Color3.fromRGB(54, 56, 58), M.Metal, B.DETAIL)
		B.part(detail, "CorniceFrieze", Vector3.new(W + 0.6, 1.0, 0.6), cf * CFrame.new(0, topY - 0.9, -0.2), Color3.fromRGB(54, 56, 58), M.Metal, B.DETAIL)
		for i = 0, math.floor(W / 3) do
			B.part(detail, "Bracket", Vector3.new(0.5, 1.2, 1.2), cf * CFrame.new(-W / 2 + 1 + i * (W - 2) / math.floor(W / 3), topY - 0.8, -0.8), Color3.fromRGB(48, 50, 52), M.Metal, B.DETAIL)
		end
	elseif cs == "brick" then
		for k = 0, 2 do
			B.part(detail, "Corbel", Vector3.new(W + 0.2 + k * 0.4, 0.5, 0.3 + k * 0.25), cf * CFrame.new(0, topY - 1.2 + k * 0.5, -(0.15 + k * 0.12)), wcol, wmat, B.merge(WP, B.DETAIL))
		end
	else
		B.part(detail, "Frieze", Vector3.new(W + 0.3, 1.1, 0.35), cf * CFrame.new(0, topY - 1.1, -0.17), TRIM_STONE, M.Limestone, B.DETAIL)
		for i = 0, math.floor(W / 1.4) do
			B.part(detail, "Dentil", Vector3.new(0.5, 0.45, 0.55), cf * CFrame.new(-W / 2 + 0.6 + i * 1.4, topY - 0.32, -0.3), TRIM_STONE, M.Limestone, B.DETAIL)
		end
		B.part(detail, "Cornice", Vector3.new(W + 1.4, 0.7, 1.5), cf * CFrame.new(0, topY + 0.25, -0.5), TRIM_STONE, M.Limestone, B.DETAIL)
		B.part(detail, "CorniceCrown", Vector3.new(W + 1.8, 0.3, 1.8), cf * CFrame.new(0, topY + 0.7, -0.6), TRIM_STONE, M.Limestone, B.DETAIL)
	end
	B.part(detail, "Coping", Vector3.new(W + 0.4, 0.35, T + 0.4), cf * CFrame.new(0, totalH + 0.17, T / 2), TRIM_STONE, M.Limestone, B.DETAIL)

	------------------------------------------------ sides, back, roof
	local sideOps = {}
	if p.sideWindows then
		for f = 1, nUp do
			local y0 = gfH + (f - 1) * ufH
			for i = 1, math.max(1, math.floor(D / 14)) do
				table.insert(sideOps, { x = -D / 2 + D * (i - 0.5) / math.max(1, math.floor(D / 14)), y = y0 + 2.6, w = ww, h = wh })
			end
		end
	end
	for _, sgn in ipairs({ -1, 1 }) do
		local scf = cf * CFrame.new(sgn * (W / 2 - T / 2), floorY, D / 2) * CFrame.Angles(0, math.rad(90), 0)
		B.wall(shell, "SideWall", scf, D - 2 * T, topY - floorY + parapet, T, (sgn == (p.windowSide or 1)) and sideOps or {}, wcol, wmat, WP)
		if p.sideWindows and sgn == (p.windowSide or 1) then
			for _, o in ipairs(sideOps) do
				local wcf = scf * CFrame.new(o.x, o.y + wh / 2, 0) * CFrame.Angles(0, math.rad(sgn > 0 and 180 or 0), 0) * CFrame.new(0, 0, 0.05)
				B.window(detail, wcf, ww, wh, T, { frame = 0.3, frameColor = winCol, rows = 2, tint = Color3.fromRGB(52, 62, 68), transparency = 0.35 })
				dressWindow(detail, wcf, ww, wh, rng, 0.1)
			end
		end
	end
	local backOps = { { x = W / 2 - 4, y = 0, w = 3.6, h = 7.5 } }
	B.wall(shell, "BackWall", cf * CFrame.new(0, floorY, D - T / 2), W, topY - floorY + parapet, T, backOps, wcol, wmat, WP)
	B.part(detail, "BackDoor", Vector3.new(3.6, 7.5, 0.3), cf * CFrame.new(W / 2 - 4, floorY + 3.75, D - 0.3), Color3.fromRGB(58, 62, 60), M.DiamondPlate)
	-- roof
	B.part(shell, "Roof", Vector3.new(W - 2 * T, 0.6, D - 2 * T), cf * CFrame.new(0, topY - 0.3, D / 2), Color3.fromRGB(46, 46, 48), M.Slate)
	-- interior ceiling for the ground floor
	B.part(shell, "Ceiling", Vector3.new(W - 2 * T, 0.5, D - 2 * T), cf * CFrame.new(0, floorY + gfH - 0.25, D / 2), Color3.fromRGB(60, 58, 56), M.SmoothPlastic, { CastShadow = false })
	-- rooftop clutter
	-- rooftop: hand-built condenser units
	for i = 1, (p.acUnits or rng:NextInteger(1, 2)) do
		local acf = cf * CFrame.new(rng:NextNumber(-W / 2 + 6, W / 2 - 6), topY, rng:NextNumber(8, D - 8)) * CFrame.Angles(0, math.rad(rng:NextInteger(0, 3) * 90), 0)
		B.part(detail, "ACUnit", Vector3.new(5, 3.4, 4), acf * CFrame.new(0, 1.7, 0), Color3.fromRGB(150, 152, 150), M.Metal)
		B.cylX(detail, "ACFan", 2.8, 0.2, acf * CFrame.new(0, 3.45, 0) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(40, 42, 44), M.DiamondPlate, B.DETAIL)
	end
	B.cyl(detail, "VentPipe", 0.7, 3, cf * CFrame.new(rng:NextNumber(-W / 3, W / 3), topY + 1.5, D * 0.7), Color3.fromRGB(80, 80, 80), M.Metal, B.DETAIL)
	B.part(detail, "RoofHatch", Vector3.new(3, 1.2, 3), cf * CFrame.new(rng:NextNumber(-W / 4, W / 4), topY + 0.6, D * 0.45), Color3.fromRGB(70, 72, 72), M.Metal, B.DETAIL)
	-- downspout on one front corner
	local dsx = (rng:NextNumber() < 0.5 and -1 or 1) * (W / 2 - 0.5)
	B.part(detail, "Downspout", Vector3.new(0.5, totalH - 1, 0.5), cf * CFrame.new(dsx, (totalH - 1) / 2 + 0.3, -0.35), Color3.fromRGB(60, 62, 60), M.Metal, B.DETAIL)

	------------------------------------------------ optional features
	if p.awning then
		local aw = p.awning
		local ad = aw.depth or 4
		local ay = floorY + openH + 0.3
		local w2 = W - pil * 2
		local slope = B.part(detail, "Awning", Vector3.new(w2, 0.15, ad + 0.3), cf * CFrame.new(0, ay - 0.9, -ad / 2) * CFrame.Angles(math.rad(-22), 0, 0), aw.color or Color3.fromRGB(46, 58, 50), M.Fabric, { CastShadow = true, CanCollide = false })
		B.part(detail, "Valance", Vector3.new(w2, 1.0, 0.12), cf * CFrame.new(0, ay - 2.4, -ad + 0.05), aw.color or Color3.fromRGB(46, 58, 50), M.Fabric, B.DETAIL)
	end
	if p.fireEscape then
		local sgn = p.fireEscape == "left" and -1 or 1
		local fx = sgn * (W / 2 - 7)
		local FE = Color3.fromRGB(30, 32, 32)
		for f = 1, nUp do
			local y = floorY + gfH + (f - 1) * ufH + 2
			B.part(detail, "FEPlatform", Vector3.new(10, 0.2, 3.4), cf * CFrame.new(fx, y, -1.7), FE, M.DiamondPlate, { CastShadow = true })
			for _, rz in ipairs({ -3.3 }) do
				B.part(detail, "FERail", Vector3.new(10, 0.15, 0.15), cf * CFrame.new(fx, y + 3.2, rz), FE, M.Metal, B.DETAIL)
				B.part(detail, "FERail", Vector3.new(10, 0.1, 0.1), cf * CFrame.new(fx, y + 1.6, rz), FE, M.Metal, B.DETAIL)
			end
			for i = 0, 10 do
				B.part(detail, "FEBaluster", Vector3.new(0.1, 3.2, 0.1), cf * CFrame.new(fx - 5 + i, y + 1.6, -3.3), FE, M.Metal, B.DETAIL)
			end
			-- stair down to the platform below (or a drop ladder at the lowest)
			local len = math.sqrt(ufH ^ 2 + 7 ^ 2)
			if f > 1 then
				local yb = y - ufH
				local s = B.part(detail, "FEStair", Vector3.new(2.4, 0.2, len), cf * CFrame.new(fx, (y + yb) / 2, -1.7) * CFrame.Angles(math.atan2(ufH, 7), math.rad(90), 0), FE, M.DiamondPlate, B.DETAIL)
			else
				B.part(detail, "FELadder", Vector3.new(1.6, 6, 0.15), cf * CFrame.new(fx + 3.5, y - 3.4, -3.3), FE, M.Metal, B.DETAIL)
			end
		end
	end
	if p.ghostSign then
		local sideSgn = -(p.windowSide or 1)
		local gs = B.part(detail, "GhostSign", Vector3.new(0.05, ufH * nUp * 0.7, D * 0.7), cf * CFrame.new(sideSgn * (W / 2 + 0.03), floorY + gfH + ufH * nUp * 0.5, D / 2), wcol, wmat, B.merge(WP, B.DETAIL, { Transparency = 1 }))
		B.text(gs, sideSgn > 0 and Enum.NormalId.Right or Enum.NormalId.Left, p.ghostSign, { font = Enum.Font.Bodoni, color = Color3.fromRGB(200, 196, 180), pps = 12, wrap = true, lightInfluence = 1 })
		local lbl = gs:FindFirstChildOfClass("SurfaceGui"):FindFirstChildOfClass("TextLabel")
		lbl.TextTransparency = 0.72
	end
	-- gooseneck sign lamps
	if sf.signLamps ~= false then
		for _, x in ipairs({ -W / 4, W / 4 }) do
			local base = cf * CFrame.new(x, floorY + gfH - 0.2, -0.3)
			B.part(detail, "Gooseneck", Vector3.new(0.18, 0.18, 1.6), base * CFrame.new(0, 0, -0.8), Color3.fromRGB(30, 30, 30), M.Metal, B.DETAIL)
			local shade = B.part(detail, "LampShade", Vector3.new(1.1, 0.5, 1.1), base * CFrame.new(0, -0.2, -1.6), Color3.fromRGB(34, 40, 36), M.Metal, B.DETAIL)
			B.spotLight(shade, Enum.NormalId.Bottom, Color3.fromRGB(255, 210, 160), 0.9, 10, 90, false)
		end
	end
	m:SetAttribute("Doors", #doors)
	return m, { floorY = floorY, gfH = gfH, topY = topY, doors = doors, width = W, depth = D, openH = openH, bayCenters = bayCenters, doorBay = doorBay }
end

----------------------------------------------------------------- ATM
-- Builds an ATM into World.ATMs (contract: <ATM>.Screen with Type=ATM + ProximityPrompt, CardLed).
-- cf = floor point at the machine's base, LookVector = direction the machine faces (toward the user).
function A.atm(cf, name)
	local world = workspace:FindFirstChild("World")
	local folder = B.folder(world, "ATMs")
	local old = folder:FindFirstChild(name); if old then old:Destroy() end
	local m = B.model(folder, name)
	local o = cf -- LookVector = user-facing front
	local BODY = Color3.fromRGB(196, 198, 200)   -- brushed steel shell
	local FASCIA = Color3.fromRGB(34, 36, 40)
	local DARK = Color3.fromRGB(18, 19, 21)
	local function S(n, size, x, y, z, col, mat, props, rot)
		return B.part(m, n, size, o * CFrame.new(x, y, z) * (rot or CFrame.new()), col, mat, props)
	end
	-- plinth + shell
	S("Plinth", Vector3.new(3.3, 0.5, 2.5), 0, 0.25, 0.15, DARK, M.Metal)
	S("Body", Vector3.new(3.1, 5.4, 2.3), 0, 3.2, 0.25, BODY, M.Metal)
	S("SidePanelL", Vector3.new(0.12, 5.6, 2.4), -1.6, 3.2, 0.2, Color3.fromRGB(150, 152, 156), M.Metal, B.DETAIL)
	S("SidePanelR", Vector3.new(0.12, 5.6, 2.4), 1.6, 3.2, 0.2, Color3.fromRGB(150, 152, 156), M.Metal, B.DETAIL)
	-- topper with a softly backlit bank name
	S("Topper", Vector3.new(3.3, 0.9, 2.5), 0, 6.35, 0.15, FASCIA, M.Metal)
	local logo = S("TopperFace", Vector3.new(3.0, 0.6, 0.04), 0, 6.35, -1.12, Color3.fromRGB(28, 44, 62), M.SmoothPlastic, B.DETAIL)
	-- dark fascia face: screen bay with privacy hood
	S("Fascia", Vector3.new(2.9, 3.7, 0.1), 0, 3.85, -0.92, FASCIA, M.SmoothPlastic)
	S("HoodTop", Vector3.new(2.4, 0.12, 0.9), 0, 5.4, -1.3, DARK, M.SmoothPlastic, B.DETAIL, CFrame.Angles(math.rad(8), 0, 0))
	S("HoodL", Vector3.new(0.1, 1.8, 0.9), -1.17, 4.5, -1.3, DARK, M.SmoothPlastic, B.DETAIL)
	S("HoodR", Vector3.new(0.1, 1.8, 0.9), 1.17, 4.5, -1.3, DARK, M.SmoothPlastic, B.DETAIL)
	local screen = S("Screen", Vector3.new(1.9, 1.35, 0.04), 0, 4.55, -1.06, Color3.fromRGB(90, 150, 200), M.Neon, B.DETAIL, CFrame.Angles(math.rad(-12), 0, 0))
	screen:SetAttribute("Type", "ATM")
	B.prompt(screen, "ATM", "Banking", 7)
	-- function keys either side of the screen
	for i = 0, 3 do
		for _, sx in ipairs({ -1.12, 1.12 }) do
			S("FnKey", Vector3.new(0.18, 0.14, 0.06), sx, 4.05 + i * 0.32, -1.0, Color3.fromRGB(150, 152, 156), M.Metal, B.DETAIL)
		end
	end
	-- sloped shelf with an EPP keypad (4x4 metal keys)
	S("Shelf", Vector3.new(2.9, 0.12, 0.95), 0, 3.05, -1.35, BODY, M.Metal, B.DETAIL, CFrame.Angles(math.rad(-14), 0, 0))
	local pad = o * CFrame.new(-0.55, 3.17, -1.4) * CFrame.Angles(math.rad(-14), 0, 0)
	B.part(m, "KeypadBezel", Vector3.new(1.1, 0.06, 0.8), pad, DARK, M.SmoothPlastic, B.DETAIL)
	for r = 0, 3 do
		for c = 0, 3 do
			local col = (c == 3) and ({ Color3.fromRGB(170, 40, 40), Color3.fromRGB(200, 170, 40), Color3.fromRGB(40, 140, 70), Color3.fromRGB(150, 152, 156) })[r + 1] or Color3.fromRGB(176, 178, 182)
			B.part(m, "Key", Vector3.new(0.2, 0.05, 0.14), pad * CFrame.new(-0.36 + c * 0.24, 0.05, -0.27 + r * 0.18), col, M.Metal, B.DETAIL)
		end
	end
	S("PrivacyShield", Vector3.new(1.2, 0.35, 0.05), -0.55, 3.38, -1.04, DARK, M.SmoothPlastic, B.DETAIL)
	-- card reader with a lit bezel, receipt slot, cash shutter
	S("CardReader", Vector3.new(0.75, 0.42, 0.25), 0.75, 3.4, -1.05, DARK, M.SmoothPlastic, B.DETAIL)
	S("CardLed", Vector3.new(0.55, 0.05, 0.04), 0.75, 3.48, -1.18, Color3.fromRGB(120, 220, 160), M.Neon, B.DETAIL)
	S("ReceiptSlot", Vector3.new(0.7, 0.06, 0.06), 0.75, 2.85, -1.0, DARK, M.SmoothPlastic, B.DETAIL)
	S("CashShutter", Vector3.new(1.6, 0.32, 0.08), 0, 2.35, -0.98, DARK, M.SmoothPlastic, B.DETAIL)
	S("CashLed", Vector3.new(1.4, 0.04, 0.04), 0, 2.56, -1.02, Color3.fromRGB(120, 220, 160), M.Neon, B.merge(B.DETAIL, { Transparency = 0.4 }))
	return m
end

return A
