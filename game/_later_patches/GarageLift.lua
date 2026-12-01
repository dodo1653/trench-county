-- BuildScripts.GarageLift (2026-10-19): the red two-post lift on Halloran Garage's spot A (blender/lift.py ->
-- ServerStorage.GarageLiftAssets, MeshParts with "Local" CFrames in the garage frame). Builds World.Garage.Lift:
--   static: LiftPost, LiftSteel, LiftRubber, LiftUnit, LiftDecal (+ invisible post colliders)
--   moving: LiftCarriage (rises "Travel" studs), LiftArmFL/FR/RL/RR (swing about "Pin" by "Rest" radians when idle)
-- The model carries Frame (CFrame), Centre (Vector3, garage-local, where the car's axle midpoint stands), Travel.
-- ServerScriptService.GarageLiftKit animates it. Re-run after BuildScripts.Garage (it needs World.Garage.Shell).
return function()
	local SS = game:GetService("ServerStorage")
	local GA, LA = SS:WaitForChild("GarageAssets"), SS:WaitForChild("GarageLiftAssets")
	local garage = workspace:WaitForChild("World"):WaitForChild("Garage")
	local steel = garage:WaitForChild("Shell"):WaitForChild("Steel")
	local F = steel.CFrame * GA.Steel:GetAttribute("Local"):Inverse()      -- the garage's frame
	local old = garage:FindFirstChild("Lift"); if old then old:Destroy() end
	local m = Instance.new("Model"); m.Name = "Lift"
	m:SetAttribute("Frame", F)
	m:SetAttribute("Centre", Vector3.new(13, 0.3, 32.5))                    -- blender (-13, 32.5, 0.3) (garage 1.3x)
	m:SetAttribute("Travel", 6)
	-- arm pivots (blender pin_XX: x, y, z -> Roblox -x, z, y) and the idle fold (blender angle rest - engaged = Roblox Y turn)
	local ARMS = {
		LiftArmFL = { Vector3.new(21.5, 0.72, 33.35), math.rad(46.6) },
		LiftArmRL = { Vector3.new(21.5, 0.72, 31.65), math.rad(-46.6) },
		LiftArmFR = { Vector3.new(4.5, 0.72, 33.35), math.rad(-46.6) },
		LiftArmRR = { Vector3.new(4.5, 0.72, 31.65), math.rad(46.6) },
	}
	for _, t in ipairs(LA:GetChildren()) do
		local p = t:Clone()
		local L = p:GetAttribute("Local")
		local arm = ARMS[p.Name]
		if arm then
			p:SetAttribute("Pin", arm[1]); p:SetAttribute("Rest", arm[2])
			local P = CFrame.new(arm[1])
			p.CFrame = F * P * CFrame.Angles(0, arm[2], 0) * P:Inverse() * L
		else
			p.CFrame = F * L
		end
		p.Anchored = true; p.CanTouch = false
		p.CanCollide = false; p.CanQuery = p.Name == "LiftPost"
		p.Parent = m
	end
	for _, x in ipairs({ 22.5, 3.5 }) do
		local c = Instance.new("Part"); c.Name = "PostCollider"
		c.Size = Vector3.new(1.7, 12.8, 2.0); c.CFrame = F * CFrame.new(x, 0.3 + 6.4, 32.5)
		c.Anchored = true; c.Transparency = 1; c.CanCollide = true; c.CanQuery = false; c.CanTouch = false; c.CastShadow = false
		c.Parent = m
	end
	m.Parent = garage
	return m
end
