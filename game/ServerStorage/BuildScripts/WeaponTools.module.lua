-- WeaponTools: rebuilds every Tool in ServerStorage.Weapons from the Blender meshes in ServerStorage.WeaponMeshes.
-- Tool contract (WeaponService / CombatClient): Tool > Model "Gun" (PrimaryPart "Root" = right-hand grip),
-- Root attachments RightGrip (origin), LeftGrip, Stock, Muzzle, Sight; the gun points along -Z, up is +Y.
-- Mesh space (as imported): muzzle toward -X, up +Y, 1 stud = 0.35 m. Hand points below are taken from the
-- Blender scripts (metres: x forward from the trigger, z up from the bore line) and converted here.
-- Rebuild: require(game.ServerStorage.BuildScripts.WeaponTools:Clone())()
local SS = game:GetService("ServerStorage")
local STUD = 0.35
-- per mesh: tool name, grip (right hand), left hand, sight, bore height; metres in Blender space (x fwd, z up)
local SPEC = {
	M4A1 = { tool = "M4A1", grip = { -0.010, -0.040 }, left = { 0.200, 0.022 }, sightMesh = "M4A1_Glass", bore = 0.052 },
	AKM = { tool = "AKM", grip = { -0.025, -0.045 }, left = { 0.290, 0.020 }, sight = { 0.180, 0.090 }, bore = 0.050 },
	MP5 = { tool = "MP5", grip = { -0.010, -0.050 }, left = { 0.160, 0.015 }, sight = { -0.050, 0.082 }, bore = 0.042 },
	M60 = { tool = "M60", grip = { -0.035, -0.050 }, left = { 0.240, 0.012 }, sight = { 0.000, 0.110 }, bore = 0.062 },
	Glock17 = { tool = "Glock 17", grip = { -0.050, -0.075 }, left = { -0.045, -0.085 }, sight = { -0.084, 0.026 }, bore = 0.003, pistol = true },
	Bandage = { tool = "Bandage", heal = true },
	Medkit = { tool = "Med Kit", heal = true },
}
local LOOKS = {
	Steel = { Color = Color3.fromRGB(48, 48, 51), Material = Enum.Material.Metal },
	Slide = { Color = Color3.fromRGB(36, 37, 39), Material = Enum.Material.Metal },
	Body = { Color = Color3.fromRGB(40, 40, 42), Material = Enum.Material.Metal },
	Furniture = { Color = Color3.fromRGB(28, 28, 30), Material = Enum.Material.SmoothPlastic },
	Polymer = { Color = Color3.fromRGB(28, 28, 30), Material = Enum.Material.SmoothPlastic },
	Frame = { Color = Color3.fromRGB(28, 28, 30), Material = Enum.Material.SmoothPlastic },
	Mag = { Color = Color3.fromRGB(34, 34, 36), Material = Enum.Material.SmoothPlastic },
	Optic = { Color = Color3.fromRGB(32, 33, 35), Material = Enum.Material.Metal },
	Glass = { Color = Color3.fromRGB(120, 30, 30), Material = Enum.Material.Glass, Transparency = 0.35 },
	Wood = { Color = Color3.fromRGB(112, 58, 30), Material = Enum.Material.Wood },
	Brass = { Color = Color3.fromRGB(176, 138, 64), Material = Enum.Material.Metal },
	Ammo = { Color = Color3.fromRGB(70, 78, 52), Material = Enum.Material.SmoothPlastic },
	Gauze = { Color = Color3.fromRGB(214, 206, 186), Material = Enum.Material.Fabric },
	Elastic = { Color = Color3.fromRGB(86, 90, 80), Material = Enum.Material.Fabric },
	Plastic = { Color = Color3.fromRGB(20, 20, 22), Material = Enum.Material.SmoothPlastic },
	Cordura = { Color = Color3.fromRGB(122, 98, 66), Material = Enum.Material.Fabric },
	Webbing = { Color = Color3.fromRGB(78, 64, 44), Material = Enum.Material.Fabric },
	Zip = { Color = Color3.fromRGB(14, 14, 14), Material = Enum.Material.SmoothPlastic },
	Patch = { Color = Color3.fromRGB(120, 18, 16), Material = Enum.Material.Fabric },
	Cross = { Color = Color3.fromRGB(224, 222, 214), Material = Enum.Material.Fabric },
}
local function meshPoint(xz) return Vector3.new(-xz[1] / STUD, xz[2] / STUD, 0) end
-- true-to-life guns read as toys next to blocky Roblox avatars (like the cars, which are 1.45x): scale them up
local SCALE = { rifle = 1.6, pistol = 1.9, heal = 2.2 }   -- heal items: a 1.6x bandage vanished inside a blocky hand

return function()
	local meshes = SS.WeaponMeshes
	local built = {}
	for meshName, spec in pairs(SPEC) do
		local tool = SS.Weapons:FindFirstChild(spec.tool)
		local src = meshes:FindFirstChild(meshName)
		if tool and src then
			local gun = tool:FindFirstChild("Gun")
			local root = gun.PrimaryPart
			for _, d in ipairs(gun:GetChildren()) do if d ~= root then d:Destroy() end end
			local minX, maxX = math.huge, -math.huge
			for _, p in ipairs(src:GetChildren()) do
				if p:IsA("BasePart") then
					minX = math.min(minX, p.Position.X - p.Size.X / 2); maxX = math.max(maxX, p.Position.X + p.Size.X / 2)
				end
			end
			local grip
			if spec.heal then
				local b = src:GetBoundingBox(); grip = b.Position
			else
				grip = meshPoint(spec.grip)
			end
			-- mesh space -> tool space: hand on the origin, muzzle (-X) turned to -Z, then scaled
			local k = spec.heal and SCALE.heal or (spec.pistol and SCALE.pistol or SCALE.rifle)
			local toTool = CFrame.Angles(0, -math.pi / 2, 0) * CFrame.new(-grip)
			local function scaled(cf) return CFrame.new(cf.Position * k) * cf.Rotation end
			for _, p in ipairs(src:GetChildren()) do
				if p:IsA("BasePart") then
					local c = p:Clone()
					c.Anchored = false; c.CanCollide = false; c.CanQuery = false; c.CanTouch = false; c.Massless = true; c.CastShadow = true
					if c:IsA("MeshPart") then c.RenderFidelity = Enum.RenderFidelity.Precise; c.CollisionFidelity = Enum.CollisionFidelity.Box end
					c.Size = p.Size * k
					c.CFrame = root.CFrame * scaled(toTool * p.CFrame)
					local key = c.Name:match("_(%a+)$")
					for k, v in pairs(LOOKS[key] or {}) do c[k] = v end
					c.Parent = gun
					local w = Instance.new("WeldConstraint"); w.Part0 = root; w.Part1 = c; w.Parent = c
				end
			end
			local function setAtt(name, meshPos)
				local a = root:FindFirstChild(name) or Instance.new("Attachment")
				a.Name = name; a.Position = (toTool * meshPos) * k; a.Parent = root
			end
			setAtt("RightGrip", grip)
			if not spec.heal then
				local boreY = spec.bore / STUD
				setAtt("LeftGrip", meshPoint(spec.left))
				setAtt("Muzzle", Vector3.new(minX, boreY, 0))
				setAtt("Stock", Vector3.new(spec.pistol and maxX or maxX, boreY, 0))
				local sightPos = spec.sightMesh and src[spec.sightMesh].Position or meshPoint(spec.sight)
				setAtt("Sight", Vector3.new(sightPos.X, sightPos.Y, 0))
			end
			table.insert(built, spec.tool)
		end
	end
	return built
end
