-- Previews: light copies of the cars and guns that clients can render in ViewportFrames (shop UIs).
-- ViewportFrames ignore SurfaceAppearance, so each part gets a plain colour/material that reads like its look.
-- Run after rebuilding vehicles or weapons: require(game.ServerStorage.BuildScripts.Previews:Clone())()
local RS = game:GetService("ReplicatedStorage")
local SS = game:GetService("ServerStorage")
local function rgb(r, g, b) return Color3.fromRGB(r, g, b) end
local LOOK = {
	Paint = nil, Trim = rgb(20, 20, 22), Gloss = rgb(12, 12, 13), Under = rgb(14, 14, 14), Liner = rgb(18, 18, 19), Lining = rgb(16, 16, 17),
	Grille = rgb(20, 20, 22), Housing = rgb(26, 26, 28), Radiator = rgb(34, 34, 36), Chrome = rgb(200, 200, 205), LampChrome = rgb(120, 122, 128),
	Reflector = rgb(160, 160, 165), Mirror = rgb(150, 155, 160), Damper = rgb(40, 40, 42), Wiper = rgb(16, 16, 17), Rim = rgb(160, 162, 166),
	Lip = rgb(200, 200, 205), RimDark = rgb(34, 34, 36), Lug = rgb(200, 200, 205), Cap = rgb(26, 26, 28), DiscHat = rgb(44, 44, 46),
	Caliper = rgb(170, 20, 18), Spring = rgb(30, 80, 170), Rod = rgb(200, 200, 205), Arm = rgb(28, 28, 30), Tire = rgb(26, 26, 28), Disc = rgb(110, 110, 114),
	-- Toro 9 (baked looks, CarLooksT9)
	TrimExt = rgb(22, 22, 24), TrimInt = rgb(24, 24, 26), Seal = rgb(18, 18, 19), LampPattern = rgb(40, 42, 46), LampRing = rgb(20, 20, 22), LampGrid = rgb(26, 26, 28),
	Exhaust = rgb(150, 150, 155), Leather = rgb(40, 38, 36), LeatherTrim = rgb(30, 30, 32), LeatherPerf = rgb(38, 36, 34), Seam = rgb(60, 58, 55),
	Upholstery = rgb(52, 52, 54), Carpet = rgb(26, 26, 27), CarbonInt = rgb(30, 30, 32), Belts = rgb(30, 30, 32), Brakes = rgb(170, 20, 18), RimBlack = rgb(32, 32, 34),
}
local METAL = { Exhaust = true, RimBlack = true, Chrome = true, LampChrome = true, Reflector = true, Rim = true, Lip = true, Lug = true, Rod = true, Mirror = true, Disc = true }
local function flatten(p, paint)
	for _, c in ipairs(p:GetChildren()) do
		if c:IsA("SurfaceAppearance") then
			local lk = p:GetAttribute("Look")
			p.Color = (lk == "Paint" and paint) or LOOK[lk or ""] or c.Color
			p.Material = METAL[lk or ""] and Enum.Material.Metal or Enum.Material.SmoothPlastic
			if lk == "Paint" then p.Reflectance = 0.12 end
			c:Destroy()
		elseif not c:IsA("SpecialMesh") then
			c:Destroy()
		end
	end
	p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.CastShadow = false
end
return function()
	local root = RS:FindFirstChild("Previews") or Instance.new("Folder")
	root.Name = "Previews"; root.Parent = RS
	root:ClearAllChildren()
	local cars = Instance.new("Folder"); cars.Name = "Cars"; cars.Parent = root
	local guns = Instance.new("Folder"); guns.Name = "Guns"; guns.Parent = root
	local Catalog = require(RS.VehicleCatalog:Clone())
	local n = 0
	for _, car in ipairs(SS.Vehicles:GetChildren()) do
		local item = Catalog.Get(car.Name)
		local m = Instance.new("Model"); m.Name = car.Name
		for _, d in ipairs(car:GetDescendants()) do
			if d:IsA("BasePart") and d.Transparency < 1 and not d:GetAttribute("Cabin") and not (d.Name:find("^Cabin")) then
				local c = d:Clone()
				c:ClearAllChildren()
				for _, k in ipairs(d:GetChildren()) do if k:IsA("SurfaceAppearance") then k:Clone().Parent = c end end
				flatten(c, item and item.paint)
				c.Parent = m
				n += 1
			end
		end
		m.Parent = cars
	end
	local W = SS:FindFirstChild("Weapons")
	for _, tool in ipairs(W and W:GetChildren() or {}) do
		local gun = tool:FindFirstChild("Gun") or tool
		local m = Instance.new("Model"); m.Name = tool.Name
		local WC = require(RS.WeaponCatalog:Clone())
		for _, it in ipairs(WC.Items or WC.items or {}) do if it.name == tool.Name then m.Name = it.id end end
		for _, d in ipairs(gun:GetDescendants()) do
			if d:IsA("BasePart") and d.Transparency < 1 and d.Name ~= "Handle" and d.Name ~= "Root" then
				local c = d:Clone()
				c:ClearAllChildren()
				for _, k in ipairs(d:GetChildren()) do if k:IsA("SurfaceAppearance") or k:IsA("SpecialMesh") then k:Clone().Parent = c end end
				flatten(c)
				c.Parent = m
			end
		end
		m.Parent = guns
	end
	return #cars:GetChildren() .. " cars (" .. n .. " parts), " .. #guns:GetChildren() .. " guns"
end
