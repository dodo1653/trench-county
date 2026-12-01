-- TerrainFix: grass decoration only grows on Grass / LeafyGrass, and it pokes up through building floors.
-- underBox(cf, size) turns those materials into plain Ground for every voxel whose centre lies inside the
-- (rotated) box, keeping occupancy, so the terrain shape is untouched. underBuildings() does it for every part
-- tagged InteriorVolume (expanded a little), which covers every interior in the map.
local CS = game:GetService("CollectionService")
local T = {}
local GRASSY = { [Enum.Material.Grass] = true, [Enum.Material.LeafyGrass] = true }
function T.underBox(cf, size, pad)
	pad = pad or 1
	local half = size / 2 + Vector3.new(pad, 0, pad)
	-- AABB of the rotated box, from the floor down a bit
	local mn, mx = Vector3.new(math.huge, math.huge, math.huge), Vector3.new(-math.huge, -math.huge, -math.huge)
	for _, sx in ipairs({ -1, 1 }) do for _, sy in ipairs({ -1, 1 }) do for _, sz in ipairs({ -1, 1 }) do
		local p = cf * Vector3.new(sx * half.X, sy * half.Y, sz * half.Z)
		mn = mn:Min(p); mx = mx:Max(p)
	end end end
	local bottom = cf.Position.Y - size.Y / 2
	local region = Region3.new(Vector3.new(mn.X, bottom - 8, mn.Z), Vector3.new(mx.X, bottom + 6, mx.Z)):ExpandToGrid(4)
	local mats, occ = workspace.Terrain:ReadVoxels(region, 4)
	local sizeV = mats.Size
	local origin = region.CFrame.Position - region.Size / 2 + Vector3.new(2, 2, 2)
	local changed = 0
	for x = 1, sizeV.X do for y = 1, sizeV.Y do for z = 1, sizeV.Z do
		if GRASSY[mats[x][y][z]] then
			local c = origin + Vector3.new((x - 1) * 4, (y - 1) * 4, (z - 1) * 4)
			local l = cf:PointToObjectSpace(c)
			if math.abs(l.X) <= half.X and math.abs(l.Z) <= half.Z then
				mats[x][y][z] = Enum.Material.Ground
				changed += 1
			end
		end
	end end end
	if changed > 0 then workspace.Terrain:WriteVoxels(region, 4, mats, occ) end
	return changed
end
function T.underBuildings()
	local total, n = 0, 0
	local seen = {}
	for _, tag in ipairs({ "InteriorVolume" }) do   -- interiors only (SafeZone also tags open areas like the town green)
		for _, p in ipairs(CS:GetTagged(tag)) do
			if p:IsA("BasePart") and not seen[p] and p:IsDescendantOf(workspace) then
				seen[p] = true
				total += T.underBox(p.CFrame, p.Size, 1.5)
				n += 1
			end
		end
	end
	return total, n
end
return T
