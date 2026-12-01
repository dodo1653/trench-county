-- MeshKit: places Blender-built MeshParts (each carries a "Local" CFrame attribute in its Blender frame:
-- X = -blender x, Y = blender z, Z = blender y) and applies the tiling PBR sets from rbxfun-assets/textures.
-- look = { tex, {linear tint}, metal (0/0.6/1), Enum.Material, glass = transparency, neon = Color3, metalColor = Color3 }
local K = {}
K.TEX = {
	brick = { c = 138538062675166, n = 97160404089601, r = 89918654288469 },
	brushed = { c = 129071540015215, n = 78829155882455, r = 94017449987286 },
	canvas = { c = 89961284995086, n = 77916950073610, r = 135094181821786 },
	concrete = { c = 102809169466927, n = 110316330643398, r = 132037267421319 },
	felt = { c = 126688463502783, n = 74445618309389, r = 113935763841379 },
	marble = { c = 102492744464400, n = 126768612893295, r = 128115524519328 },
	oak = { c = 117778179681052, n = 138945372119716, r = 104482934023334 },
	paint = { c = 79810921315902, n = 72738841850652, r = 72214709716618 },
	plaster = { c = 126162574019659, n = 117876844100582, r = 92458848366497 },
	stone = { c = 126633859509667, n = 115366578033229, r = 124357251916875 },
	walnut = { c = 122709914593976, n = 129394055644136, r = 125186477398631 },
	carpet = { c = 132553782263300, n = 133011223898103, r = 123379391491866 },
}
K.METAL = { [1] = "rbxassetid://118176345028215", [0.6] = "rbxassetid://98164137543916" }
function K.srgb(t) return Color3.new(math.min(1, t[1] ^ (1 / 2.2)), math.min(1, t[2] ^ (1 / 2.2)), math.min(1, t[3] ^ (1 / 2.2))) end
function K.place(tpl, parent, frame, look, collide)
	local p = tpl:Clone()
	p.CFrame = frame * p:GetAttribute("Local")
	p:SetAttribute("Local", nil)
	p.Anchored = true; p.CanCollide = collide == true; p.CanTouch = false; p.CanQuery = collide == true
	if look then
		local tex, tint, metal, mat = look[1], look[2], look[3] or 0, look[4]
		if mat then p.Material = mat end
		if look.metalColor then
			p.Material = Enum.Material.Metal; p.Color = look.metalColor
		elseif tex then
			local t = K.TEX[tex]
			local sa = Instance.new("SurfaceAppearance")
			sa.ColorMap = "rbxassetid://" .. t.c; sa.NormalMap = "rbxassetid://" .. t.n; sa.RoughnessMap = "rbxassetid://" .. t.r
			if metal > 0 then sa.MetalnessMap = K.METAL[metal] end
			sa.Color = K.srgb(tint or { 1, 1, 1 }); sa.Parent = p
			p.Color = K.srgb(tint or { 1, 1, 1 })
		else
			p.Color = look.neon or K.srgb(tint or { 1, 1, 1 })
		end
		if look.glass then p.Transparency = look.glass; p.CastShadow = false end
		if look.neon then p.CastShadow = false end
		if look.refl then p.Reflectance = look.refl end
	end
	p.Parent = parent
	return p
end
-- frame helpers for a lot CFrame (TownLayout.lot) + base height
function K.frames(lotCF)
	local F = {}
	function F.LP(x, y, z) return Vector3.new(-x, z, y) end
	function F.WP(x, y, z) return lotCF * F.LP(x, y, z) end
	function F.W(x, y, z) return lotCF * CFrame.new(F.LP(x, y, z)) end
	function F.dir(dx, dy) return lotCF:VectorToWorldSpace(F.LP(dx, dy, 0)) end
	function F.facing(x, y, z, dx, dy) local p = F.WP(x, y, z); return CFrame.lookAt(p, p + F.dir(dx, dy)) end   -- LookVector along (dx, dy)
	function F.propFrame(x, y, z, dx, dy) local p = F.WP(x, y, z); return CFrame.lookAt(p, p - F.dir(dx, dy)) end -- prop +Z (blender +y) along (dx, dy)
	return F
end
function K.colliders(parent, F, list)
	for _, c in ipairs(list) do
		local part = Instance.new("Part")
		part.Name = "Collider"; part.Anchored = true; part.Transparency = 1; part.CanCollide = true; part.CanQuery = true; part.CanTouch = false; part.CastShadow = false
		part.Size = Vector3.new(math.abs(c[4] - c[1]), math.abs(c[6] - c[3]), math.abs(c[5] - c[2]))
		part.CFrame = F.W((c[1] + c[4]) / 2, (c[2] + c[5]) / 2, (c[3] + c[6]) / 2)
		part.Parent = parent
	end
end
-- clear terrain inside a footprint (rotated box) so hills never poke into an interior
function K.clearTerrain(F, x0, x1, y0, y1, zTop)
	local cf = F.W((x0 + x1) / 2, (y0 + y1) / 2, zTop / 2 + 0.5)
	workspace.Terrain:FillBlock(cf, Vector3.new(math.abs(x1 - x0), zTop, math.abs(y1 - y0)), Enum.Material.Air)
end
-- pave a lot rectangle (blender coords, street at y < 0): grassy terrain there becomes Pavement
function K.pave(F, x0, x1, y0, y1, mat)
	local mn, mx = Vector3.new(math.huge, 0, math.huge), Vector3.new(-math.huge, 0, -math.huge)
	for _, c in ipairs({ { x0, y0 }, { x1, y0 }, { x0, y1 }, { x1, y1 } }) do local p = F.WP(c[1], c[2], 0); mn = mn:Min(p); mx = mx:Max(p) end
	local r = Region3.new(Vector3.new(mn.X, mn.Y - 8, mn.Z), Vector3.new(mx.X, mx.Y + 4, mx.Z)):ExpandToGrid(4)
	for _, m in ipairs({ Enum.Material.Grass, Enum.Material.LeafyGrass, Enum.Material.Ground, Enum.Material.Mud }) do
		workspace.Terrain:ReplaceMaterial(r, 4, m, mat or Enum.Material.Pavement)
	end
end
return K
