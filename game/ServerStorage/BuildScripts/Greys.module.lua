-- Greys (tailor). Contract: World.Greys.Mannequins.<m>.{Figure (R6 rig), InteractPart (LookId attr + prompt)}.
-- Rebuild: require(game.ServerStorage.BuildScripts.Greys:Clone())()
return function()
	local SS = game:GetService("ServerStorage")
	local RS = game:GetService("ReplicatedStorage")
	local A = require(SS.BuildScripts.Archetypes:Clone())
	local TL = require(SS.BuildScripts.TownLayout:Clone())
	local Catalog = require(RS.ClothingCatalog:Clone())
	local B = A.B
	local M, C = B.M, B.C
	local world = workspace.World
	local old = world:FindFirstChild("Greys"); if old then old:Destroy() end
	local D_ = B.DETAIL

	local W, D = 40, 40
	local cf = TL.lot("MainStreet", 328, -1, 28.0, 0)
	local greys, info = A.commercial(world, cf, {
		name = "Greys", width = W, depth = D, floors = 1, gfH = 13, ufH = 10.5,
		style = { Color3.fromRGB(46, 48, 50), M.Brick }, seed = 91,
		storefront = { bays = 3, door = 2, autoDoor = true, doorWidth = 5, signText = "G R E Y S",
			signFont = Enum.Font.Bodoni, signColor = Color3.fromRGB(206, 170, 104), signBg = Color3.fromRGB(26, 26, 28),
			frameColor = Color3.fromRGB(150, 120, 70), bulkhead = 2.0, displayCols = 1 },
		windowsPerFloor = 4, lintel = "none", cornice = "metal", parapet = 3, interior = "none", litChance = 0.25,
		awning = { color = Color3.fromRGB(30, 32, 34), depth = 4 },
	})
	local F = info.floorY + 0.2
	local int = B.model(greys, "Interior")
	local function P(n, size, x, y, z, col, mat, props, rot, parent)
		return B.part(parent or int, n, size, cf * CFrame.new(x, F + y, z) * (rot or CFrame.new()), col, mat, props)
	end
	local vol = P("InteriorVolume", Vector3.new(W - 2, info.gfH, D - 2), 0, info.gfH / 2 - 0.3, D / 2, Color3.new(), M.SmoothPlastic, { Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false })
	B.tag(vol, "InteriorVolume"); B.tag(vol, "SafeZone")
	-- finishes: herringbone-ish oak floor, dark walls, rug
	P("FloorFinish", Vector3.new(W - 2, 0.05, D - 2), 0, 0.03, D / 2, Color3.fromRGB(104, 74, 50), M.WoodPlanks, D_)
	P("Rug", Vector3.new(12, 0.05, 18), 0, 0.07, 20, Color3.fromRGB(58, 52, 46), M.Fabric, D_)
	for _, sx in ipairs({ -1, 1 }) do
		P("WallPanel", Vector3.new(0.3, info.gfH - 1, D - 3), sx * (W / 2 - 1.15), info.gfH / 2 - 0.5, D / 2, Color3.fromRGB(40, 42, 44), M.Wood, D_)
		P("PictureRail", Vector3.new(0.4, 0.3, D - 3), sx * (W / 2 - 1.35), 10.5, D / 2, C.brass, M.Metal, D_)
	end

	-- mannequins: real R6 characters wearing each look (ClothingCatalog.Looks), on walnut plinths
	local Players = game:GetService("Players")
	local mans = B.folder(greys, "Mannequins")
	local function figureFor(look)
		local d = Instance.new("HumanoidDescription")
		d.Shirt = Catalog.GetItem(look.shirt).assetId
		d.Pants = Catalog.GetItem(look.pants).assetId
		for _, k in ipairs({ "HeadColor", "TorsoColor", "LeftArmColor", "RightArmColor", "LeftLegColor", "RightLegColor" }) do d[k] = look.skin end
		d.HairAccessory = tostring(look.hair or "")
		if look.extra then d.FaceAccessory = tostring(look.extra) end
		local ok, fig = pcall(function() return Players:CreateHumanoidModelFromDescription(d, Enum.HumanoidRigType.R6) end)
		if not ok then warn("[Greys] figure failed for " .. look.id .. ": " .. tostring(fig)); return nil end
		fig.Name = "Figure"
		local animate = fig:FindFirstChild("Animate"); if animate then animate:Destroy() end
		local hum = fig:FindFirstChildOfClass("Humanoid")
		hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		hum.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
		hum.BreakJointsOnDeath = false
		for _, p in ipairs(fig:GetDescendants()) do
			if p:IsA("BasePart") then p.Anchored = true; p.CanCollide = false; p.CanTouch = false end
		end
		return fig
	end
	local function mannequin(look, pos, faceDir)
		local m = B.model(mans, "Mannequin_" .. look.id)
		local o = CFrame.lookAt(pos, pos + faceDir)
		B.cyl(m, "Plinth", 3.4, 0.6, o * CFrame.new(0, 0.3, 0), Color3.fromRGB(52, 36, 25), M.Wood)
		B.cyl(m, "PlinthRing", 3.5, 0.08, o * CFrame.new(0, 0.62, 0), C.brass, M.Metal, D_)
		local fig = figureFor(look)
		if fig then
			-- pivot from the root (torso centre: feet are 3 studs below), then seat accessories by hand
			-- (accessory welds don't solve on anchored rigs)
			fig.PrimaryPart = fig:FindFirstChild("HumanoidRootPart")
			fig:PivotTo(o * CFrame.new(0, 0.66 + 3, 0))
			for _, acc in ipairs(fig:GetChildren()) do
				local h = acc:IsA("Accessory") and acc:FindFirstChild("Handle")
				local att = h and h:FindFirstChildOfClass("Attachment")
				if att then
					for _, bp in ipairs(fig:GetChildren()) do
						local target = bp:IsA("BasePart") and bp:FindFirstChild(att.Name)
						if target then h.CFrame = target.WorldCFrame * att.CFrame:Inverse(); break end
					end
				end
			end
			fig.Parent = m
		end
		-- prompt anchor sits in front of the figure (inside the body it would fail the line-of-sight check)
		local ip = B.part(m, "InteractPart", Vector3.new(2.4, 3, 0.4), o * CFrame.new(0, 3.6, -1.9), Color3.new(), M.SmoothPlastic,
			{ Transparency = 1, CanCollide = false, CanTouch = false, CanQuery = false })
		ip:SetAttribute("LookId", look.id)
		local pp = B.prompt(ip, "View", look.name, 7)
		pp.RequiresLineOfSight = true
		return m
	end
	local right = cf.RightVector
	for i, look in ipairs(Catalog.Looks) do
		local west = i <= 6
		local k = west and i or i - 6
		local pos = (cf * CFrame.new(west and (-W / 2 + 4.5) or (W / 2 - 4.5), F, 8 + (k - 1) * 4.6)).Position
		mannequin(look, pos, west and right or -right)
	end

	-- cash wrap at the back, suit racks, folded tables, mirror, fitting room
	P("CashWrap", Vector3.new(10, 3.6, 2.6), 0, 1.8, D - 7, Color3.fromRGB(56, 38, 26), M.Wood)
	P("CashTop", Vector3.new(10.4, 0.25, 3.0), 0, 3.72, D - 7, Color3.fromRGB(30, 30, 32), M.Marble, D_)
	P("Register", Vector3.new(1.4, 1.0, 1.2), 2.5, 4.3, D - 7, Color3.fromRGB(150, 120, 70), M.Metal, D_)
	P("TissueBox", Vector3.new(2.0, 0.5, 1.4), -2.5, 4.1, D - 7, Color3.fromRGB(210, 206, 198), M.SmoothPlastic, D_)
	-- centre: long walnut display table (folded shirts, ties, a watch tray) and a leather bench
	P("DisplayTable", Vector3.new(4.4, 0.3, 14), 0, 3.0, 17, Color3.fromRGB(58, 40, 28), M.Wood)
	for _, z in ipairs({ 10.6, 23.4 }) do
		P("TableLeg", Vector3.new(3.8, 2.85, 0.3), 0, 1.43, z, Color3.fromRGB(46, 32, 22), M.Wood, D_)
	end
	local shirtCols = { Color3.fromRGB(226, 222, 214), Color3.fromRGB(176, 196, 220), Color3.fromRGB(212, 206, 194), Color3.fromRGB(60, 64, 76) }
	for k = 0, 3 do
		for h = 0, 2 do
			P("FoldedShirt", Vector3.new(1.5, 0.22, 1.1), -0.9, 3.27 + h * 0.23, 11.6 + k * 1.6, shirtCols[(k + h) % 4 + 1], M.Fabric, D_)
		end
	end
	local tieCols = { Color3.fromRGB(120, 28, 34), Color3.fromRGB(28, 36, 70), Color3.fromRGB(40, 40, 44), Color3.fromRGB(150, 120, 70) }
	for k = 0, 3 do
		P("RolledTie", Vector3.new(0.5, 0.18, 0.5), 1.0, 3.24, 12 + k * 0.8, tieCols[k + 1], M.Fabric, D_)
	end
	P("WatchTray", Vector3.new(1.6, 0.16, 2.6), 1.0, 3.23, 18.5, Color3.fromRGB(26, 24, 22), M.Leather, D_)
	for k = 0, 2 do
		B.cyl(int, "WatchFace", 0.4, 0.06, cf * CFrame.new(1.0, F + 3.35, 17.7 + k * 0.8), k == 1 and C.brass or Color3.fromRGB(200, 200, 204), M.Metal, D_)
	end
	P("Bench", Vector3.new(2.2, 0.6, 6), 0, 1.6, 28, Color3.fromRGB(70, 44, 30), M.Leather)
	P("BenchBase", Vector3.new(1.8, 1.3, 5.4), 0, 0.65, 28, Color3.fromRGB(26, 26, 28), M.Metal, D_)
	P("MirrorFrame", Vector3.new(4.4, 8.4, 0.3), 9, 4.5, D - 1.4, C.brass, M.Metal, D_)
	P("Mirror", Vector3.new(4, 8, 0.1), 9, 4.5, D - 1.6, Color3.fromRGB(200, 206, 210), M.Glass, B.merge(D_, { Reflectance = 0.6, Transparency = 0 }))
	P("FittingRail", Vector3.new(6, 0.15, 0.15), -11, 9, D - 4, C.brass, M.Metal, D_)
	P("FittingCurtain", Vector3.new(5.6, 8.4, 0.15), -11, 4.6, D - 4, Color3.fromRGB(90, 30, 32), M.Fabric, D_)
	-- lighting: track spots over each wall + warm pendants
	for _, sx in ipairs({ -1, 1 }) do
		for z = 8, 32, 8 do
			local spot = P("TrackSpot", Vector3.new(0.6, 0.8, 0.6), sx * (W / 2 - 7), info.gfH - 1.9, z, Color3.fromRGB(24, 24, 24), M.Metal, D_)
			B.spotLight(spot, Enum.NormalId.Bottom, Color3.fromRGB(255, 224, 186), 1.0, 16, 70, false)
		end
	end
	for _, z in ipairs({ 12, 26 }) do
		local bulb = B.ball(int, "Pendant", 1.0, cf * CFrame.new(0, F + info.gfH - 4.5, z), Color3.fromRGB(255, 220, 170), M.Neon, D_)
		P("PendantCord", Vector3.new(0.06, 3.6, 0.06), 0, info.gfH - 2.4, z, Color3.fromRGB(14, 14, 14), M.SmoothPlastic, D_)
		B.pointLight(bulb, Color3.fromRGB(255, 210, 160), 0.7, 18)
	end
	return greys
end
