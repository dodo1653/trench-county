-- AUREUM (2026-10-17): jeweller + leather goods in the new town (MarketRow, north side). Blender: rbxfun-assets/blender/aureum.py.
-- Sells LuxuryCatalog items: chains on velvet busts (counters), cases on the lit cabinet shelf. Each display has a
-- prompt tagged "LuxPrompt" (ItemId attribute) handled by LuxuryService; LuxuryClient labels it per player.
-- Rebuild: require(game.ServerStorage.BuildScripts.Aureum:Clone())()
return function()
	local SS = game:GetService("ServerStorage")
	local CS = game:GetService("CollectionService")
	local B = require(SS.RBXBuilder:Clone())
	local TL = require(SS.BuildScripts.TownLayout:Clone())
	local K = require(SS.MeshKit:Clone())
	local Lux = require(SS.LuxuryKit:Clone())
	local MAT = Enum.Material
	local world = workspace.World
	local old = world:FindFirstChild("Aureum"); if old then old:Destroy() end
	local lot = TL.lot("MarketRow", 176, 1, 29, 0)   -- +7: MarketRow widened 2026-10-18
	local F = K.frames(lot)
	K.clearTerrain(F, -16, 16, -2, 25, 18)
	K.pave(F, -18, 18, -4, 27)
	local LOOK = {
		Travertine = { "stone", { 1.0, 0.96, 0.88 }, 0, MAT.Limestone }, Joint = { nil, { 0.16, 0.15, 0.13 }, 0, MAT.SmoothPlastic },
		Steel = { "paint", { 0.02, 0.02, 0.022 }, 0, MAT.Metal }, Bronze = { "brushed", { 0.32, 0.22, 0.12 }, 1, MAT.Metal },
		Glass = { nil, { 0.05, 0.06, 0.065 }, 0, MAT.Glass, glass = 0.7 }, Floor = { "marble", { 0.75, 0.73, 0.7 }, 0, MAT.Marble },
		Walnut = { "walnut", { 0.6, 0.45, 0.38 }, 0, MAT.Wood }, Velvet = { "canvas", { 0.56, 0.5, 0.42 }, 0, MAT.Fabric },
		Plaster = { "plaster", { 0.55, 0.5, 0.45 }, 0, MAT.Plaster }, Led = { nil, { 1, 0.88, 0.7 }, 0, MAT.Neon, neon = Color3.fromRGB(255, 232, 196) },
		Mirror = { nil, { 0.6, 0.62, 0.64 }, 0, MAT.Glass, refl = 0.6 }, Felt = { "felt", { 1, 1, 1 }, 0, MAT.Asphalt },
	}
	local shop = B.model(world, "Aureum")
	local shell = B.model(shop, "Shell")
	for _, t in ipairs(SS.AureumAssets:GetChildren()) do K.place(t, shell, lot, LOOK[t.Name]) end
	local cols = B.folder(shop, "Colliders")
	K.colliders(cols, F, {
		{ -15, 0, -0.5, 15, 24, 0.8 }, { -15, 0, 0, -14, 24, 15 }, { 14, 0, 0, 15, 24, 15 }, { -15, 23, 0, 15, 24, 15 }, { -15, 0, 0, -12.6, 1, 15 },
		{ 12.6, 0, 0, 15, 1, 15 }, { -15, 0, 11, 15, 1, 15 }, { -12.4, 0, 0, -3, 1, 10.4 }, { -9.1, 1.2, 0, -6.3, 3.4, 3 }, { 3, 0, 0, 12.4, 1, 10.4 },
		{ 6.3, 1.2, 0, 9.1, 3.4, 3 }, { -2.6, 0, 8.6, 2.6, 1, 11 }, { -15, 0, 12.5, 15, 24, 13.5 }, { -14, 5, 0, -12.4, 20, 9.8 }, { 12.4, 5, 0, 14, 20, 9.8 },
		{ -5.9, 6.9, 0, -2.5, 18.1, 3.92 }, { 2.5, 6.9, 0, 5.9, 18.1, 3.92 }, { -4, 2.6, 0, 4, 4, 2.6 }, { -5.2, 19.8, 0, 5.2, 21.6, 4.6 },
		{ -3.5, -1.6, -0.5, 3.5, 0, 0.4 },
	})
	-- sign: one name, gilt serif on the travertine fascia (lit by the canopy, not glowing)
	local sign = B.part(shell, "Sign", Vector3.new(14, 2, 0.05), F.facing(0, -0.08, 13.0, 0, -1), Color3.new(), MAT.SmoothPlastic, B.merge(B.DETAIL, { Transparency = 1 }))
	do
		local g = Instance.new("SurfaceGui"); g.Face = Enum.NormalId.Front; g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud; g.PixelsPerStud = 50; g.LightInfluence = 0.5; g.Brightness = 1.1; g.Parent = sign
		local t = Instance.new("TextLabel"); t.BackgroundTransparency = 1; t.Size = UDim2.fromScale(1, 0.8); t.Position = UDim2.fromScale(0, 0.1)
		t.Text = "A U R E U M"; t.TextScaled = true; t.TextColor3 = Color3.fromRGB(92, 68, 34)   -- cut-bronze letters, dark enough to read on the travertine
		t.FontFace = Font.new("rbxasset://fonts/families/Merriweather.json", Enum.FontWeight.Regular); t.Parent = g
	end
	-- displays
	local disp = B.folder(shop, "Displays")
	local CHAINS = { { -4.2, 9.5, "chain_rope" }, { -4.2, 15.0, "chain_cuban" }, { 4.2, 9.5, "chain_tennis" }, { 4.2, 15.0, "chain_coin" } }
	for _, c in ipairs(CHAINS) do
		-- the bust stands in for an R6 Torso: its centre is the chain's frame, front faces the street (-y)
		local torsoCF = F.facing(c[1], c[2], 0.8 + 3.12 + 1.3, 0, -1)
		Lux.display(disp, c[3], torsoCF)
		local pp = B.part(disp, "Prompt_" .. c[3], Vector3.new(1, 1, 1), F.W(c[1] + (c[1] < 0 and 2.2 or -2.2), c[2], 4.5), Color3.new(), MAT.SmoothPlastic, B.merge(B.DETAIL, { Transparency = 1 }))
		local pr = B.prompt(pp, "View", "", 8); pr.Name = "LuxPrompt"; pr.RequiresLineOfSight = false; pr.HoldDuration = 0.3
		pr:SetAttribute("ItemId", c[3]); CS:AddTag(pr, "LuxPrompt")
	end
	local CASES = { { 8.0, "case_leather" }, { 12.5, "case_alu" }, { 17.0, "case_vault" } }
	for _, c in ipairs(CASES) do
		-- right-arm frame so the case (hanging 1.25..2.45 below the arm centre) stands on the shelf (z 3.8), broad face to the room
		local base = F.WP(13.15, c[1], 3.8 + 2.46)
		local armCF = CFrame.fromMatrix(base, F.dir(-1, 0), Vector3.yAxis)
		Lux.display(disp, c[2], armCF)
		local pp = B.part(disp, "Prompt_" .. c[2], Vector3.new(1, 1, 1), F.W(11.2, c[1], 4.5), Color3.new(), MAT.SmoothPlastic, B.merge(B.DETAIL, { Transparency = 1 }))
		local pr = B.prompt(pp, "View", "", 8); pr.Name = "LuxPrompt"; pr.RequiresLineOfSight = false; pr.HoldDuration = 0.3
		pr:SetAttribute("ItemId", c[2]); CS:AddTag(pr, "LuxPrompt")
	end
	-- the counter: browse the whole collection (busts and plinths are ivory linen: black velvet read as plain black blocks)
	do
		local pp = B.part(disp, "Prompt_Counter", Vector3.new(1, 1, 1), F.W(0, 18.6, 4.5), Color3.new(), MAT.SmoothPlastic, B.merge(B.DETAIL, { Transparency = 1 }))
		local pr = B.prompt(pp, "Browse", "AUREUM", 10); pr.Name = "LuxPrompt"; pr.RequiresLineOfSight = false; pr.HoldDuration = 0
		CS:AddTag(pr, "LuxPrompt")
	end
	-- window plinths: one case each, display only
	Lux.display(disp, "case_vault", CFrame.fromMatrix(F.WP(-7.7, 2.3, 3.0 + 2.46), F.dir(0, -1), Vector3.yAxis))
	Lux.display(disp, "case_alu", CFrame.fromMatrix(F.WP(7.7, 2.3, 3.0 + 2.46), F.dir(0, -1), Vector3.yAxis))
	-- lights
	local WARM = Color3.fromRGB(255, 218, 170)
	for _, y in ipairs({ 6, 12, 18 }) do
		local a = B.part(shop, "Light", Vector3.new(0.2, 0.2, 0.2), F.W(0, y, 12.3), Color3.new(), MAT.SmoothPlastic, B.merge(B.DETAIL, { Transparency = 1 }))
		B.spotLight(a, Enum.NormalId.Bottom, WARM, 1.3, 18, 120, true)
	end
	for _, y in ipairs({ 9, 15 }) do
		for _, x in ipairs({ -12.8, 12.8 }) do
			local a = B.part(shop, "CabinetLight", Vector3.new(0.2, 0.2, 0.2), F.W(x, y, 7.8), Color3.new(), MAT.SmoothPlastic, B.merge(B.DETAIL, { Transparency = 1 }))
			B.pointLight(a, WARM, 0.6, 8)
		end
	end
	for _, x in ipairs({ -9, -3, 3, 9 }) do
		local a = B.part(shop, "CanopyLight", Vector3.new(0.2, 0.2, 0.2), F.W(x, -1.8, 10.85), Color3.new(), MAT.SmoothPlastic, B.merge(B.DETAIL, { Transparency = 1 }))
		B.spotLight(a, Enum.NormalId.Bottom, WARM, 1.0, 16, 90, false); B.tag(a, "NightLight")
	end
	-- bench seats
	for _, x in ipairs({ -2.5, 0, 2.5 }) do
		local s = Instance.new("Seat"); s.Name = "Seat"; s.Anchored = true; s.Transparency = 1; s.Size = Vector3.new(2.2, 0.3, 1.2)
		local p = F.WP(x, 3.3, 2.6 - 0.15); s.CFrame = CFrame.lookAt(p, p + F.dir(0, 1)); s.Parent = shop
	end
	local vol = B.part(shop, "InteriorVolume", Vector3.new(28, 11.7, 22), F.W(0, 12, 6.65), Color3.new(), MAT.SmoothPlastic, { Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false })
	B.tag(vol, "InteriorVolume"); B.tag(vol, "SafeZone")
	require(game:GetService("ServerStorage").TerrainFix:Clone()).underBox(vol.CFrame, vol.Size, 1.5)   -- no grass through the floor
	return shop
end
