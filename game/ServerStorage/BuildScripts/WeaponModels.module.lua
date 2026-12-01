-- WeaponModels: builds the part-modelled guns as Tools into ServerStorage.Weapons.<id>.
-- Model space: muzzle points along -Z, Y up, origin at the hand grip.
-- Rebuild: require(game.ServerStorage.BuildScripts.WeaponModels:Clone())()
return function()
	local SS = game:GetService("ServerStorage")
	local B = require(SS.RBXBuilder:Clone())
	local M = B.M
	local folder = SS:FindFirstChild("Weapons")
	if folder then folder:Destroy() end
	folder = Instance.new("Folder"); folder.Name = "Weapons"; folder.Parent = SS

	local POLY = Color3.fromRGB(26, 27, 29)
	local STEEL = Color3.fromRGB(52, 54, 58)
	local STEEL_LT = Color3.fromRGB(92, 94, 98)
	local WOOD = Color3.fromRGB(96, 60, 36)
	local GOLD = Color3.fromRGB(214, 170, 74)

	local function newTool(id, name)
		local tool = Instance.new("Tool")
		tool.Name = name
		tool.CanBeDropped = false
		tool.RequiresHandle = true
		tool:SetAttribute("WeaponId", id)
		tool.Parent = folder
		return tool
	end
	-- every part is welded to Handle; parts are massless and non-colliding
	local function finish(tool, handle)
		for _, p in ipairs(tool:GetDescendants()) do
			if p:IsA("BasePart") then
				p.Anchored = false
				p.CanCollide = false
				p.CanTouch = false
				p.CanQuery = false
				p.Massless = true
				p.CastShadow = false
				if p ~= handle then
					local w = Instance.new("WeldConstraint")
					w.Part0 = handle; w.Part1 = p; w.Parent = p
				end
			end
		end
		handle.Massless = false
		-- muzzle attachment for tracers / flash
		return tool
	end
	local function builder(tool)
		local base = CFrame.new(0, 100, 0)
		local function P(n, size, x, y, z, col, mat, rot)
			return B.part(tool, n, size, base * CFrame.new(x, y, z) * (rot or CFrame.new()), col, mat)
		end
		local function CY(n, d, len, x, y, z, col, mat)
			-- cylinder along Z
			local p = B.part(tool, n, Vector3.new(len, d, d), base * CFrame.new(x, y, z) * CFrame.Angles(0, math.rad(90), 0), col, mat)
			p.Shape = Enum.PartType.Cylinder
			return p
		end
		local function muzzle(z, y)
			local h = tool:FindFirstChild("Handle")
			local a = Instance.new("Attachment"); a.Name = "Muzzle"; a.Parent = h
			a.WorldPosition = (base * CFrame.new(0, y, z)).Position
		end
		return P, CY, muzzle, base
	end

	-- grip-tilt for pistol grips (raked back)
	local RAKE = CFrame.Angles(math.rad(-16), 0, 0)

	---------------------------------------------------------- Compact 9mm
	do
		local t = newTool("compact9", "Compact 9mm")
		local P, CY, muzzle = builder(t)
		local h = P("Handle", Vector3.new(0.28, 0.85, 0.48), 0, -0.05, 0.05, POLY, M.SmoothPlastic, RAKE)
		P("Slide", Vector3.new(0.3, 0.34, 1.65), 0, 0.56, -0.5, STEEL, M.Metal)
		P("SlideSerrations", Vector3.new(0.31, 0.22, 0.3), 0, 0.56, 0.12, STEEL_LT, M.DiamondPlate)
		P("Frame", Vector3.new(0.27, 0.2, 1.3), 0, 0.31, -0.45, POLY, M.SmoothPlastic)
		P("TriggerGuard", Vector3.new(0.12, 0.08, 0.55), 0, 0.08, -0.38, POLY, M.SmoothPlastic)
		P("GuardFront", Vector3.new(0.12, 0.25, 0.08), 0, 0.17, -0.65, POLY, M.SmoothPlastic)
		P("Trigger", Vector3.new(0.06, 0.18, 0.06), 0, 0.15, -0.3, STEEL_LT, M.Metal)
		P("FrontSight", Vector3.new(0.06, 0.08, 0.08), 0, 0.77, -1.25, STEEL_LT, M.Metal)
		P("RearSight", Vector3.new(0.22, 0.08, 0.08), 0, 0.77, 0.25, STEEL_LT, M.Metal)
		CY("BarrelTip", 0.16, 0.06, 0, 0.56, -1.33, Color3.fromRGB(14, 14, 14), M.SmoothPlastic)
		P("MagBase", Vector3.new(0.3, 0.1, 0.5), 0, -0.47, 0.17, POLY, M.SmoothPlastic, RAKE)
		muzzle(-1.38, 0.56)
		finish(t, h)
	end

	---------------------------------------------------------- .44 Revolver
	do
		local t = newTool("revolver44", ".44 Revolver")
		local P, CY, muzzle = builder(t)
		local h = P("Handle", Vector3.new(0.3, 0.9, 0.5), 0, -0.1, 0.12, WOOD, M.Wood, CFrame.Angles(math.rad(-22), 0, 0))
		P("Frame", Vector3.new(0.3, 0.55, 0.9), 0, 0.42, -0.25, STEEL, M.Metal)
		CY("Cylinder", 0.62, 0.62, 0, 0.42, -0.35, STEEL_LT, M.Metal)
		CY("Barrel", 0.24, 1.7, 0, 0.6, -1.4, STEEL, M.Metal)
		P("BarrelRib", Vector3.new(0.12, 0.12, 1.7), 0, 0.74, -1.4, STEEL, M.Metal)
		P("Ejector", Vector3.new(0.12, 0.12, 1.1), 0, 0.42, -1.1, STEEL_LT, M.Metal)
		P("Hammer", Vector3.new(0.1, 0.3, 0.2), 0, 0.72, 0.18, STEEL_LT, M.Metal, CFrame.Angles(math.rad(-30), 0, 0))
		P("TriggerGuard", Vector3.new(0.1, 0.08, 0.5), 0, 0.03, -0.25, STEEL, M.Metal)
		P("Trigger", Vector3.new(0.06, 0.2, 0.06), 0, 0.12, -0.2, STEEL_LT, M.Metal)
		P("FrontSight", Vector3.new(0.06, 0.12, 0.15), 0, 0.84, -2.15, STEEL, M.Metal)
		muzzle(-2.26, 0.6)
		finish(t, h)
	end

	---------------------------------------------------------- 9mm SMG
	do
		local t = newTool("smg9", "9mm SMG")
		local P, CY, muzzle = builder(t)
		local h = P("Handle", Vector3.new(0.3, 0.8, 0.45), 0, -0.05, 0.05, POLY, M.SmoothPlastic, RAKE)
		P("Receiver", Vector3.new(0.38, 0.5, 2.0), 0, 0.5, -0.45, STEEL, M.Metal)
		P("TopRail", Vector3.new(0.22, 0.08, 1.8), 0, 0.79, -0.45, POLY, M.DiamondPlate)
		P("Handguard", Vector3.new(0.4, 0.42, 0.9), 0, 0.45, -1.85, POLY, M.SmoothPlastic)
		CY("Barrel", 0.18, 0.7, 0, 0.5, -2.5, STEEL, M.Metal)
		CY("Suppressor", 0.32, 1.0, 0, 0.5, -3.2, POLY, M.Metal)
		P("Mag", Vector3.new(0.26, 1.3, 0.42), 0, -0.25, -0.75, STEEL, M.Metal, CFrame.Angles(math.rad(6), 0, 0))
		P("TriggerGuard", Vector3.new(0.12, 0.08, 0.5), 0, 0.12, -0.3, POLY, M.SmoothPlastic)
		P("Stock", Vector3.new(0.12, 0.12, 1.4), 0, 0.45, 1.15, STEEL, M.Metal)
		P("StockLower", Vector3.new(0.12, 0.12, 1.2), 0, 0.12, 1.1, STEEL, M.Metal, CFrame.Angles(math.rad(-12), 0, 0))
		P("ButtPad", Vector3.new(0.3, 0.6, 0.15), 0, 0.3, 1.85, POLY, M.SmoothPlastic)
		P("Optic", Vector3.new(0.3, 0.3, 0.55), 0, 0.98, -0.4, POLY, M.SmoothPlastic)
		P("OpticGlass", Vector3.new(0.22, 0.2, 0.02), 0, 0.99, -0.68, Color3.fromRGB(60, 140, 120), M.Glass)
		muzzle(-3.72, 0.5)
		finish(t, h)
	end

	---------------------------------------------------------- Pump Shotgun
	do
		local t = newTool("pump12", "Pump Shotgun")
		local P, CY, muzzle = builder(t)
		local h = P("Handle", Vector3.new(0.3, 0.75, 0.45), 0, -0.02, 0.1, WOOD, M.Wood, CFrame.Angles(math.rad(-25), 0, 0))
		P("Receiver", Vector3.new(0.42, 0.62, 1.5), 0, 0.48, -0.4, STEEL, M.Metal)
		CY("Barrel", 0.24, 3.6, 0, 0.66, -2.9, STEEL, M.Metal)
		CY("MagTube", 0.24, 2.6, 0, 0.36, -2.4, STEEL, M.Metal)
		P("Pump", Vector3.new(0.42, 0.42, 1.3), 0, 0.36, -2.1, WOOD, M.Wood)
		P("Stock", Vector3.new(0.34, 0.62, 2.2), 0, 0.22, 1.3, WOOD, M.Wood, CFrame.Angles(math.rad(-8), 0, 0))
		P("ButtPad", Vector3.new(0.36, 0.78, 0.15), 0, 0.12, 2.45, POLY, M.Rubber, CFrame.Angles(math.rad(-8), 0, 0))
		P("TriggerGuard", Vector3.new(0.12, 0.08, 0.55), 0, 0.1, -0.3, STEEL, M.Metal)
		P("Trigger", Vector3.new(0.06, 0.2, 0.06), 0, 0.2, -0.26, STEEL_LT, M.Metal)
		P("Bead", Vector3.new(0.08, 0.08, 0.08), 0, 0.82, -4.6, STEEL_LT, M.Metal)
		muzzle(-4.72, 0.66)
		finish(t, h)
	end

	---------------------------------------------------------- Carbine Rifle
	do
		local t = newTool("carbine", "Carbine Rifle")
		local P, CY, muzzle = builder(t)
		local h = P("Handle", Vector3.new(0.3, 0.8, 0.42), 0, -0.05, 0.05, POLY, M.SmoothPlastic, CFrame.Angles(math.rad(-20), 0, 0))
		P("LowerReceiver", Vector3.new(0.36, 0.42, 1.4), 0, 0.38, -0.35, STEEL, M.Metal)
		P("UpperReceiver", Vector3.new(0.38, 0.4, 1.6), 0, 0.78, -0.45, STEEL, M.Metal)
		P("Rail", Vector3.new(0.24, 0.1, 3.3), 0, 1.03, -1.3, POLY, M.DiamondPlate)
		P("Handguard", Vector3.new(0.46, 0.5, 1.9), 0, 0.72, -2.1, POLY, M.SmoothPlastic)
		CY("Barrel", 0.16, 1.2, 0, 0.75, -3.6, STEEL, M.Metal)
		CY("Brake", 0.26, 0.45, 0, 0.75, -4.35, STEEL, M.Metal)
		P("Mag", Vector3.new(0.28, 1.0, 0.5), 0, -0.25, -0.75, STEEL, M.Metal, CFrame.Angles(math.rad(8), 0, 0))
		P("MagCurve", Vector3.new(0.28, 0.6, 0.48), 0, -0.85, -0.66, STEEL, M.Metal, CFrame.Angles(math.rad(22), 0, 0))
		P("BufferTube", Vector3.new(0.26, 0.26, 1.0), 0, 0.72, 0.85, STEEL, M.Metal)
		P("Stock", Vector3.new(0.34, 0.7, 1.0), 0, 0.52, 1.55, POLY, M.SmoothPlastic)
		P("TriggerGuard", Vector3.new(0.12, 0.08, 0.55), 0, 0.1, -0.3, STEEL, M.Metal)
		P("Optic", Vector3.new(0.36, 0.38, 1.3), 0, 1.3, -0.7, POLY, M.SmoothPlastic)
		CY("OpticBell", 0.5, 0.25, 0, 1.3, -1.45, POLY, M.SmoothPlastic)
		P("OpticLens", Vector3.new(0.34, 0.34, 0.02), 0, 1.3, -1.6, Color3.fromRGB(70, 110, 130), M.Glass)
		muzzle(-4.6, 0.75)
		finish(t, h)
	end

	---------------------------------------------------------- Gold-Plated .50
	do
		local t = newTool("gold50", "Gold-Plated .50")
		local P, CY, muzzle = builder(t)
		local h = P("Handle", Vector3.new(0.34, 1.0, 0.56), 0, -0.1, 0.08, Color3.fromRGB(30, 22, 18), M.Wood, RAKE)
		P("Slide", Vector3.new(0.38, 0.48, 2.1), 0, 0.68, -0.65, GOLD, M.Metal)
		P("SlideFlat", Vector3.new(0.39, 0.2, 1.5), 0, 0.62, -0.9, Color3.fromRGB(190, 148, 60), M.Metal)
		P("Frame", Vector3.new(0.34, 0.26, 1.6), 0, 0.33, -0.55, GOLD, M.Metal)
		P("TriggerGuard", Vector3.new(0.14, 0.1, 0.65), 0, 0.08, -0.45, GOLD, M.Metal)
		P("Trigger", Vector3.new(0.07, 0.2, 0.07), 0, 0.17, -0.35, Color3.fromRGB(30, 30, 30), M.Metal)
		CY("Muzzle", 0.22, 0.08, 0, 0.66, -1.72, Color3.fromRGB(14, 14, 14), M.SmoothPlastic)
		P("Hammer", Vector3.new(0.12, 0.22, 0.18), 0, 0.92, 0.38, GOLD, M.Metal)
		P("FrontSight", Vector3.new(0.08, 0.1, 0.1), 0, 0.96, -1.6, GOLD, M.Metal)
		muzzle(-1.78, 0.66)
		finish(t, h)
	end

	-- Tool.Grip maps the model's grip origin onto the hand's grip attachment.
	-- GRIP_FIX orients model space (muzzle -Z, up +Y) to the R15 RightGripAttachment.
	-- (measured in play-test: R15 RightGripAttachment is aligned with the body, Y up / Z back)
	local GRIP_FIX = CFrame.new()
	for _, tool in ipairs(folder:GetChildren()) do
		local h = tool.Handle
		tool.Grip = h.CFrame:ToObjectSpace(CFrame.new(0, 100, 0) * GRIP_FIX)
	end
	return folder
end
