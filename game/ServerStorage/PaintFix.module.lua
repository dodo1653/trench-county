-- PaintFix: road paint must never overlap (overlapping flat parts z-fight and flicker).
--   1) a crossing wins: any line/dash under a zebra stripe is removed
--   2) duplicate zebra stripes (two crossings laid over each other) keep only the first
--   3) line pieces that overlap each other (joints on curves) get a small height stagger and one shared transparency
-- run(folderList) after building road paint (Streetscape / NewTown call it).
local P = {}
local function isPaint(p) return p:IsA("BasePart") and p.Size.Y <= 0.12 and (p.Name == "Paint" or p.Name == "Crosswalk") end
local function corners(p)
	local cf, s = p.CFrame, p.Size / 2
	local out = {}
	for _, c in ipairs({ { 1, 1 }, { 1, -1 }, { -1, -1 }, { -1, 1 } }) do local w = cf * Vector3.new(c[1] * s.X, 0, c[2] * s.Z); out[#out + 1] = Vector2.new(w.X, w.Z) end
	return out
end
local function overlap(a, b)
	local ca, cb = corners(a), corners(b)
	for _, ax in ipairs({ (ca[2] - ca[1]).Unit, (ca[4] - ca[1]).Unit, (cb[2] - cb[1]).Unit, (cb[4] - cb[1]).Unit }) do
		local amin, amax, bmin, bmax = math.huge, -math.huge, math.huge, -math.huge
		for _, v in ipairs(ca) do local d = v:Dot(ax); amin = math.min(amin, d); amax = math.max(amax, d) end
		for _, v in ipairs(cb) do local d = v:Dot(ax); bmin = math.min(bmin, d); bmax = math.max(bmax, d) end
		if amax <= bmin + 0.02 or bmax <= amin + 0.02 then return false end
	end
	return true
end
function P.run(folders)
	local list = {}
	for _, f in ipairs(folders) do for _, p in ipairs(f:GetDescendants()) do if isPaint(p) then list[#list + 1] = p end end end
	local grid = {}
	local function key(x, z) return math.floor(x / 16) .. "," .. math.floor(z / 16) end
	for i, p in ipairs(list) do local k = key(p.Position.X, p.Position.Z); grid[k] = grid[k] or {}; table.insert(grid[k], i) end
	local dead, raised = {}, {}
	local removed, staggered = 0, 0
	for i, a in ipairs(list) do
		if not dead[i] then
			local gx, gz = math.floor(a.Position.X / 16), math.floor(a.Position.Z / 16)
			for dx = -1, 1 do for dz = -1, 1 do
				for _, j in ipairs(grid[(gx + dx) .. "," .. (gz + dz)] or {}) do
					local b = list[j]
					if j > i and not dead[j] and not dead[i] and math.abs(a.Position.Y - b.Position.Y) < 0.3 and overlap(a, b) then
						local aZ, bZ = a.Name == "Crosswalk", b.Name == "Crosswalk"
						if aZ and bZ then dead[j] = true
						elseif aZ then dead[j] = true
						elseif bZ then dead[i] = true
						else
							local t = math.min(a.Transparency, b.Transparency)
							a.Transparency, b.Transparency = t, t
							if not raised[j] then b.CFrame = b.CFrame + Vector3.new(0, 0.012, 0); raised[j] = true; staggered += 1 end
						end
					end
				end
			end end
		end
	end
	for i, p in ipairs(list) do if dead[i] then p:Destroy(); removed += 1 end end
	return removed, staggered
end
return P
