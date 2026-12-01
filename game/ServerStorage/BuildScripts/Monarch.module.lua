-- MONARCH casino (2026-10-17), new town (MarketRow, north side). Blender: rbxfun-assets/blender/casino.py + casino_props.py.
-- Games (handled by ServerScriptService.CasinoService / StarterPlayerScripts.CasinoClient):
--   World.Monarch.Games.<Slot_N | Roulette_N | Blackjack_N> { Prompt part (ProximityPrompt tagged "CasinoGame",
--   attributes Game = slots|roulette|blackjack), Seat(s), Screen (slots), Rotor model (roulette) }
-- Rebuild: require(game.ServerStorage.BuildScripts.Monarch:Clone())()
return function()
	local SS = game:GetService("ServerStorage")
	local CS = game:GetService("CollectionService")
	local B = require(SS.RBXBuilder:Clone())
	local TL = require(SS.BuildScripts.TownLayout:Clone())
	local K = require(SS.MeshKit:Clone())
	local MAT = Enum.Material
	local world = workspace.World
	local old = world:FindFirstChild("Monarch"); if old then old:Destroy() end
	local lot = TL.lot("MarketRow", 126, 1, 35, 0)   -- back 7 and along 8: MarketRow / the avenue widened 2026-10-18
	local F = K.frames(lot)
	K.clearTerrain(F, -31, 31, -11, 41, 30)
	K.pave(F, -34, 34, -10, 44)
	local FF = 1.5
	local LOOK = {
		Stone = { "stone", { 1.15, 1.1, 1.0 }, 0, MAT.Limestone }, StoneDark = { "stone", { 0.5, 0.48, 0.45 }, 0, MAT.Limestone },
		Bronze = { "brushed", { 0.32, 0.22, 0.12 }, 1, MAT.Metal }, Glass = { nil, { 0.05, 0.06, 0.065 }, 0, MAT.Glass, glass = 0.65 },
		Carpet = { "carpet", { 1, 1, 1 }, 0, MAT.Carpet }, Panel = { "paint", { 0.03, 0.07, 0.05 }, 0, MAT.Wood },
		WallUpper = { "plaster", { 0.18, 0.15, 0.12 }, 0, MAT.Plaster }, Ceiling = { "plaster", { 0.22, 0.2, 0.17 }, 0, MAT.Plaster },
		Brass = { "brushed", { 0.75, 0.55, 0.26 }, 1, MAT.Metal }, Marble = { "marble", { 0.85, 0.85, 0.83 }, 0, MAT.Marble },
		MarbleDark = { "marble", { 0.12, 0.12, 0.12 }, 0, MAT.Marble }, Walnut = { "walnut", { 0.7, 0.55, 0.45 }, 0, MAT.Wood },
		Felt = { "felt", { 1, 1, 1 }, 0, MAT.Asphalt }, Bottle = { nil, { 0.3, 0.2, 0.1 }, 0, MAT.Glass, glass = 0.3 },
		Led = { nil, { 1, 0.85, 0.6 }, 0, MAT.Neon, neon = Color3.fromRGB(255, 214, 160) }, Runner = { "canvas", { 0.25, 0.03, 0.04 }, 0, MAT.Carpet },
		-- props
		SlotBody = { "paint", { 0.02, 0.02, 0.024 }, 0, MAT.SmoothPlastic }, SlotTrim = { "brushed", { 0.75, 0.55, 0.26 }, 1, MAT.Metal },
		SlotScreen = { nil, { 0.01, 0.012, 0.015 }, 0, MAT.Glass }, SlotButton = { nil, { 0.85, 0.7, 0.4 }, 0, MAT.Neon, neon = Color3.fromRGB(226, 186, 120) },
		SlotStool = { "canvas", { 0.18, 0.03, 0.04 }, 0, MAT.Leather }, SlotStoolBase = { "brushed", { 0.08, 0.08, 0.085 }, 1, MAT.Metal },
		RouFelt = { "canvas", { 0.03, 0.14, 0.07 }, 0, MAT.Fabric }, RouWood = { "walnut", { 0.6, 0.45, 0.38 }, 0, MAT.Wood },
		RouLeather = { "canvas", { 0.05, 0.03, 0.025 }, 0, MAT.Leather }, RouBowl = { "walnut", { 0.45, 0.32, 0.25 }, 0, MAT.Wood },
		RouRotor = { "brushed", { 0.7, 0.52, 0.24 }, 1, MAT.Metal }, RouPocketRed = { nil, { 0.42, 0.03, 0.04 }, 0, MAT.SmoothPlastic },
		RouPocketBlack = { nil, { 0.02, 0.02, 0.02 }, 0, MAT.SmoothPlastic }, RouPocketGreen = { nil, { 0.02, 0.25, 0.08 }, 0, MAT.SmoothPlastic },
		BjFelt = { "canvas", { 0.03, 0.14, 0.07 }, 0, MAT.Fabric }, BjWood = { "walnut", { 0.6, 0.45, 0.38 }, 0, MAT.Wood },
		BjLeather = { "canvas", { 0.05, 0.03, 0.025 }, 0, MAT.Leather }, BjChrome = { "brushed", { 0.55, 0.56, 0.58 }, 1, MAT.Metal },
		ChandBrass = { "brushed", { 0.75, 0.55, 0.26 }, 1, MAT.Metal }, ChandGlass = { nil, { 0.95, 0.92, 0.86 }, 0, MAT.Glass, glass = 0.45 },
		ChandBulb = { nil, { 1, 0.85, 0.6 }, 0, MAT.Neon, neon = Color3.fromRGB(255, 214, 160) },
		StoolWood = { "walnut", { 0.7, 0.6, 0.55 }, 0, MAT.Wood }, StoolIron = { "brushed", { 0.03, 0.03, 0.032 }, 0.6, MAT.Metal },
		StoolLeather = { "canvas", { 0.09, 0.05, 0.03 }, 0, MAT.Leather },
		SconceBrass = { "brushed", { 0.75, 0.55, 0.26 }, 1, MAT.Metal }, SconceGlass = { nil, { 0.95, 0.9, 0.8 }, 0, MAT.Glass, glass = 0.35 },
		SconceBulb = { nil, { 1, 0.8, 0.55 }, 0, MAT.Neon, neon = Color3.fromRGB(255, 196, 132) },
	}
	local PROPS = SS.CasinoAssets.Props
	local CAFE = SS.CafeAssets.Props
	local function prop(prefix, lib, parent, cfr)
		local mdl = B.model(parent, prefix)
		for _, t in ipairs(lib:GetChildren()) do if t.Name:sub(1, #prefix) == prefix then K.place(t, mdl, cfr, LOOK[t.Name]) end end
		return mdl
	end
	local function seat(parent, cfr, h, size)
		local s = Instance.new("Seat"); s.Name = "Seat"; s.Anchored = true; s.Transparency = 1; s.CastShadow = false; s.Size = size or Vector3.new(1.4, 0.3, 1.4)
		s.CFrame = cfr * CFrame.new(0, h - s.Size.Y / 2, 0) * CFrame.Angles(0, math.pi, 0); s.Parent = parent
		return s
	end
	local function gamePrompt(parent, cf, game, text)
		local pp = B.part(parent, "Prompt", Vector3.new(1, 1, 1), cf, Color3.new(), MAT.SmoothPlastic, B.merge(B.DETAIL, { Transparency = 1 }))
		local pr = B.prompt(pp, text, "MONARCH", 8); pr.Name = "CasinoPrompt"; pr.RequiresLineOfSight = false; pr.HoldDuration = 0.25
		pr:SetAttribute("Game", game); CS:AddTag(pr, "CasinoGame")
		return pr
	end

	local casino = B.model(world, "Monarch")
	local shell = B.model(casino, "Shell")
	for _, t in ipairs(SS.CasinoAssets.Shell:GetChildren()) do K.place(t, shell, lot, LOOK[t.Name]) end
	K.colliders(B.folder(casino, "Colliders"), F, {
		{ -30, 0, -0.5, 30, 40, 1.5 }, { -13, -3.6, 0, 13, 0, 0.5 }, { -12.2, -2.5, 0, 12.2, 0, 1 }, { -11.4, -1.4, 0, 11.4, 0, 1.5 }, { -30, 0, 0, -28.6, 40, 25 },
		{ 28.6, 0, 0, 30, 40, 25 }, { -30, 38.6, 0, 30, 40, 25 }, { -30, 0, 0, -28.6, 1.4, 25 }, { -18, 0, 0, -15, 1.4, 25 }, { -9.5, 0, 0, -7, 1.4, 25 },
		{ 7, 0, 0, 9.5, 1.4, 25 }, { 15, 0, 0, 18, 1.4, 25 }, { 28.6, 0, 0, 30, 1.4, 25 }, { -30, 0, 16, 30, 1.4, 25 }, { -28.6, 0, 0, -18, 1.4, 11 },
		{ -15, 0, 0, -9.5, 1.4, 11 }, { 9.5, 0, 0, 15, 1.4, 11 }, { 18, 0, 0, 28.6, 1.4, 11 }, { -12.65, -9.75, 0, -12.15, -9.25, 13.2 }, { 12.15, -9.75, 0, 12.65, -9.25, 13.2 },
		{ -30, 0, 19, 30, 40, 20 }, { -13.2, 11.8, 0, -10.8, 14.2, 19 }, { -13.2, 24.8, 0, -10.8, 27.2, 19 }, { 10.8, 11.8, 0, 13.2, 14.2, 19 }, { 10.8, 24.8, 0, 13.2, 27.2, 19 },
		{ 3.7, 31.2, 0, 24.3, 33.8, 5.35 }, { 4, 36.9, 0, 24, 38.6, 5.1 }, { 24.4, 5.8, 0, 28.6, 16.2, 11.3 },
	})
	-- sign: one name, gilt serif in the central frieze panel (between the entrance pilasters)
	local sign = B.part(shell, "Sign", Vector3.new(13.4, 3.2, 0.05), F.facing(0, -0.12, 20.2, 0, -1), Color3.new(), MAT.SmoothPlastic, B.merge(B.DETAIL, { Transparency = 1 }))
	do
		local g = Instance.new("SurfaceGui"); g.Face = Enum.NormalId.Front; g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud; g.PixelsPerStud = 40; g.LightInfluence = 0.45; g.Brightness = 1.1; g.Parent = sign
		local t = Instance.new("TextLabel"); t.BackgroundTransparency = 1; t.Size = UDim2.fromScale(1, 0.8); t.Position = UDim2.fromScale(0, 0.1)
		t.Text = "M O N A R C H"; t.TextScaled = true; t.TextColor3 = Color3.fromRGB(196, 156, 84)
		t.FontFace = Font.new("rbxasset://fonts/families/Merriweather.json", Enum.FontWeight.Bold); t.Parent = g
		local st = Instance.new("UIStroke"); st.Color = Color3.fromRGB(60, 44, 20); st.Thickness = 1.5; st.Parent = t
	end

	local games = B.folder(casino, "Games")
	-- cashier cage: collect the day's free chips (CasinoService, tag "CasinoCashier")
	do
		local pp = B.part(casino, "Cashier", Vector3.new(1, 1, 1), F.W(24.0, 11.0, 6.0), Color3.new(), MAT.SmoothPlastic, B.merge(B.DETAIL, { Transparency = 1 }))
		local pr = B.prompt(pp, "Collect chips", "Cashier", 8); pr.Name = "CashierPrompt"; pr.RequiresLineOfSight = false; pr.HoldDuration = 0.3
		CS:AddTag(pr, "CasinoCashier")
	end
	-- slot machines along the west wall (player faces the wall)
	for i, y in ipairs({ 6.0, 9.2, 12.4, 15.6, 18.8, 22.0, 25.2, 28.4, 31.6, 34.8 }) do
		local cfr = F.propFrame(-26.2, y, FF, -1, 0)
		local g = prop("Slot", PROPS, games, cfr); g.Name = "Slot_" .. i
		g:SetAttribute("Game", "slots")
		seat(g, cfr * CFrame.new(0, 0, -2.8), 2.86)
		local scr = B.part(g, "Screen", Vector3.new(1.85, 1.85, 0.02), cfr * CFrame.new(0, 4.85, -0.73) * CFrame.Angles(math.rad(10), 0, 0) * CFrame.new(0, 0, -0.03), Color3.fromRGB(4, 6, 8), MAT.SmoothPlastic, B.DETAIL)
		local top = B.part(g, "TopScreen", Vector3.new(2.2, 0.85, 0.02), cfr * CFrame.new(0, 6.725, -0.34), Color3.fromRGB(4, 6, 8), MAT.SmoothPlastic, B.DETAIL)
		do
			local sg = Instance.new("SurfaceGui"); sg.Name = "TopGui"; sg.Face = Enum.NormalId.Front; sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud; sg.PixelsPerStud = 60; sg.LightInfluence = 0; sg.Brightness = 1; sg.Parent = top
			local t = Instance.new("TextLabel"); t.BackgroundColor3 = Color3.fromRGB(10, 8, 6); t.BorderSizePixel = 0; t.Size = UDim2.fromScale(1, 1); t.Text = "MONARCH"; t.TextScaled = true
			t.TextColor3 = Color3.fromRGB(214, 172, 96); t.FontFace = Font.new("rbxasset://fonts/families/Merriweather.json", Enum.FontWeight.Bold); t.Parent = sg
			local pad = Instance.new("UIPadding"); pad.PaddingTop = UDim.new(0.18, 0); pad.PaddingBottom = UDim.new(0.18, 0); pad.Parent = t
		end
		gamePrompt(g, cfr * CFrame.new(0, 3.6, -1.9), "slots", "Play slots")
	end
	-- roulette tables
	for i, y in ipairs({ 12.0, 26.0 }) do
		local cfr = F.propFrame(0, y, FF, 0, 1)
		local g = B.model(games, "Roulette_" .. i)
		g:SetAttribute("Game", "roulette")
		local rotor = B.model(g, "Rotor")
		for _, t in ipairs(PROPS:GetChildren()) do
			if t.Name:sub(1, 3) == "Rou" then
				local spin = t.Name == "RouRotor" or t.Name:find("Pocket")
				K.place(t, spin and rotor or g, cfr, LOOK[t.Name])
			end
		end
		rotor:SetAttribute("Centre", cfr * CFrame.new(-2.5, 3.04, 0))   -- wheel axis (prop x 2.5 -> Roblox local X -2.5)
		-- felt betting layout (decoration; bets are placed in the UI)
		local felt = B.part(g, "Layout", Vector3.new(5.2, 3.2, 0.02), cfr * CFrame.new(1.5, 3.06, 0) * CFrame.Angles(math.pi / 2, 0, 0), Color3.new(), MAT.SmoothPlastic, B.merge(B.DETAIL, { Transparency = 1 }))
		do
			local sg = Instance.new("SurfaceGui"); sg.Face = Enum.NormalId.Front; sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud; sg.PixelsPerStud = 60; sg.LightInfluence = 1; sg.Parent = felt
			local RED = { [1] = 1, [3] = 1, [5] = 1, [7] = 1, [9] = 1, [12] = 1, [14] = 1, [16] = 1, [18] = 1, [19] = 1, [21] = 1, [23] = 1, [25] = 1, [27] = 1, [30] = 1, [32] = 1, [34] = 1, [36] = 1 }
			local cw, ch = 1 / 13, 0.6 / 3
			local function cell(x, yy, w, h, text, col)
				local f = Instance.new("TextLabel"); f.Position = UDim2.fromScale(x, yy); f.Size = UDim2.fromScale(w, h)
				f.BackgroundColor3 = col or Color3.fromRGB(10, 60, 30); f.BackgroundTransparency = col and 0.15 or 1
				f.Text = text; f.TextScaled = true; f.TextColor3 = Color3.fromRGB(236, 226, 200); f.FontFace = Font.new("rbxasset://fonts/families/Merriweather.json", Enum.FontWeight.Bold)
				local st = Instance.new("UIStroke"); st.ApplyStrokeMode = Enum.ApplyStrokeMode.Border; st.Color = Color3.fromRGB(220, 210, 180); st.Thickness = 1; st.Parent = f
				local pad = Instance.new("UIPadding"); pad.PaddingTop = UDim.new(0.18, 0); pad.PaddingBottom = UDim.new(0.18, 0); pad.Parent = f
				f.Parent = sg
			end
			cell(0, 0.05, cw, 0.6, "0", Color3.fromRGB(16, 110, 50))
			for n = 1, 36 do
				local col = math.floor((n - 1) / 3)
				local row = 2 - ((n - 1) % 3)
				cell(cw * (col + 1), 0.05 + row * ch, cw, ch, tostring(n), RED[n] and Color3.fromRGB(150, 22, 30) or Color3.fromRGB(16, 16, 18))
			end
			for k, txt in ipairs({ "1st 12", "2nd 12", "3rd 12" }) do cell(cw * (1 + (k - 1) * 4), 0.66, cw * 4, 0.14, txt) end
			for k, txt in ipairs({ "1-18", "EVEN", "RED", "BLACK", "ODD", "19-36" }) do
				cell(cw * (1 + (k - 1) * 2), 0.81, cw * 2, 0.14, txt, txt == "RED" and Color3.fromRGB(150, 22, 30) or (txt == "BLACK" and Color3.fromRGB(16, 16, 18) or nil))
			end
		end
		for _, x in ipairs({ -3.4, -1.6, 0.2 }) do
			local sc = cfr * CFrame.new(-x, 0, -3.6)
			prop("Stool", CAFE, g, sc)
			seat(g, sc, 2.75, Vector3.new(1.2, 0.3, 1.2))
		end
		gamePrompt(g, cfr * CFrame.new(1.6, 4.0, -2.6), "roulette", "Play roulette")
	end
	-- blackjack tables
	for i, spec in ipairs({ { 17.0, 22.5, 0, -1 }, { -17.0, 30.0, 1, 0 } }) do
		local cfr = F.propFrame(spec[1], spec[2], FF, -spec[3], -spec[4])   -- players' side faces the room
		local g = B.model(games, "Blackjack_" .. i)
		g:SetAttribute("Game", "blackjack")
		g:SetAttribute("Frame", cfr)   -- prop frame: client lays cards on the felt (top at y 2.95 above the floor)
		for _, t in ipairs(PROPS:GetChildren()) do if t.Name:sub(1, 2) == "Bj" then K.place(t, g, cfr, LOOK[t.Name]) end end
		for _, a in ipairs({ 25, 60, 90, 120, 155 }) do
			local x, y = 4.9 * math.cos(math.rad(a)), -4.9 * math.sin(math.rad(a)) * 0.78 + 0.6
			local p = (cfr * CFrame.new(-x, 0, y)).Position
			local c = (cfr * CFrame.new(0, 0, 0.6)).Position
			local sc = CFrame.lookAt(p, Vector3.new(c.X, p.Y, c.Z)) * CFrame.Angles(0, math.pi, 0)
			prop("Stool", CAFE, g, sc)
			seat(g, sc, 2.75, Vector3.new(1.2, 0.3, 1.2))
		end
		gamePrompt(g, cfr * CFrame.new(0, 4.2, -2.4), "blackjack", "Play blackjack")
	end

	-- lights
	local lights = B.model(casino, "Lights")
	local WARM = Color3.fromRGB(255, 206, 150)
	for _, c in ipairs({ { 0, 12 }, { 0, 26 }, { -15, 19.5 }, { 15, 19.5 } }) do
		local mdl = prop("Chand", PROPS, lights, F.propFrame(c[1], c[2], 18.0, 0, 1))
		local a = B.part(lights, "ChandLight", Vector3.new(0.2, 0.2, 0.2), F.W(c[1], c[2], 18.0 - 3.3), Color3.new(), MAT.SmoothPlastic, B.merge(B.DETAIL, { Transparency = 1 }))
		B.pointLight(a, WARM, 1.1, 24)
		B.spotLight(a, Enum.NormalId.Bottom, WARM, 1.0, 22, 100, true)
	end
	for _, y in ipairs({ 8, 17, 25, 33 }) do
		local mdl = prop("Sconce", CAFE, lights, F.propFrame(-28.3, y, 9.0, -1, 0))
		local bulb = mdl:FindFirstChild("SconceBulb"); if bulb then B.pointLight(bulb, WARM, 0.6, 12) end
	end
	for _, x in ipairs({ 8, 14, 20 }) do
		local a = B.part(lights, "BarLight", Vector3.new(0.2, 0.2, 0.2), F.W(x, 33.5, 9.5), Color3.new(), MAT.SmoothPlastic, B.merge(B.DETAIL, { Transparency = 1 }))
		B.pointLight(a, WARM, 0.7, 12)
	end
	for _, c in ipairs({ { -9, -7 }, { -9, -3 }, { -3, -7 }, { -3, -3 }, { 3, -7 }, { 3, -3 }, { 9, -7 }, { 9, -3 } }) do
		local a = B.part(lights, "CanopyLight", Vector3.new(0.2, 0.2, 0.2), F.W(c[1], c[2], 12.95), Color3.new(), MAT.SmoothPlastic, B.merge(B.DETAIL, { Transparency = 1 }))
		B.spotLight(a, Enum.NormalId.Bottom, WARM, 0.9, 16, 90, false); B.tag(a, "NightLight")
	end
	for _, x in ipairs({ -16.5, -8.25, 8.25, 16.5 }) do   -- facade uplights
		local a = B.part(lights, "Uplight", Vector3.new(0.2, 0.2, 0.2), F.W(x, -0.8, 1.7), Color3.new(), MAT.SmoothPlastic, B.merge(B.DETAIL, { Transparency = 1 }))
		B.spotLight(a, Enum.NormalId.Top, Color3.fromRGB(255, 220, 180), 0.8, 24, 30, false); B.tag(a, "NightLight")
	end
	-- bar stools
	for _, x in ipairs({ 5.5, 8.1, 10.7, 13.3, 15.9, 18.5, 21.1, 23.7 }) do
		local sc = F.propFrame(x, 30.0, FF, 0, 1)
		prop("Stool", CAFE, casino, sc)
		seat(casino, sc, 2.75, Vector3.new(1.2, 0.3, 1.2))
	end
	local vol = B.part(casino, "InteriorVolume", Vector3.new(57.2, 17.5, 37.2), F.W(0, 20, 10.25), Color3.new(), MAT.SmoothPlastic, { Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false })
	B.tag(vol, "InteriorVolume"); B.tag(vol, "SafeZone")
	require(SS.TerrainFix:Clone()).underBox(vol.CFrame, vol.Size, 1.5)   -- no grass through the floor
	return casino
end
