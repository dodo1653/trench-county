-- TownLayout: shared helpers for placing things along the town's road splines.
-- A road "frame" at arc-length s: position on centreline (Y = road elevation),
-- LookVector = travel direction, RightVector = right-hand side of the road.
local TL = {}

local TT = require(game:GetService("ServerStorage").BuildScripts.TownTerrain:Clone())
TT.prepare()
TL.TT = TT

local cache = {}
-- returns polyline {pos=Vector3, s=arclength} for a road by name
function TL.path(name)
	if cache[name] then return cache[name] end
	local road
	for _, r in ipairs(TT.ROADS) do if r.name == name then road = r end end
	assert(road, "no road " .. name)
	local pts, s = {}, 0
	for i, smp in ipairs(road.samples) do
		local p = Vector3.new(smp.x, smp.e, smp.z)
		if smp.s then s = smp.s elseif i > 1 then s += (p - pts[#pts].pos).Magnitude end
		table.insert(pts, { pos = p, s = s, bridge = smp.bridge })
	end
	cache[name] = { road = road, pts = pts, length = s }
	return cache[name]
end

-- CFrame on the centreline at arc length s
function TL.frame(name, s)
	local P = TL.path(name)
	local pts = P.pts
	s = math.clamp(s, 0, P.length)
	local lo, hi = 1, #pts
	while hi - lo > 1 do
		local mid = (lo + hi) // 2
		if pts[mid].s <= s then lo = mid else hi = mid end
	end
	local a, b = pts[lo], pts[hi]
	local t = (b.s - a.s) > 0 and (s - a.s) / (b.s - a.s) or 0
	local pos = a.pos:Lerp(b.pos, t)
	-- tangent from a wider window for smoothness
	local i0, i1 = math.max(1, lo - 3), math.min(#pts, hi + 3)
	local dir = (pts[i1].pos - pts[i0].pos) * Vector3.new(1, 0, 1)
	if dir.Magnitude < 1e-3 then dir = Vector3.new(1, 0, 0) end
	return CFrame.lookAt(pos, pos + dir.Unit)
end

-- arc length of the point on the road closest to (x, z)
function TL.project(name, x, z)
	local best, bestD = 0, math.huge
	for _, p in ipairs(TL.path(name).pts) do
		local d = (p.pos.X - x) ^ 2 + (p.pos.Z - z) ^ 2
		if d < bestD then bestD = d; best = p.s end
	end
	return best, math.sqrt(bestD)
end

-- Lot frame for a building fronting the road. side = 1 (right of travel) or -1 (left).
-- offset = distance from the centreline to the building's front wall.
-- Returns a CFrame at the front-centre of the lot (ground level) whose LookVector
-- points at the road: the facade is the local -Z face and the building body
-- extends toward local +Z.
function TL.lot(name, s, side, offset, y)
	local f = TL.frame(name, s)
	local inward = f.RightVector * side
	local pos = f.Position + inward * offset
	pos = Vector3.new(pos.X, y or f.Position.Y, pos.Z)
	return CFrame.lookAt(pos, pos - inward)
end

return TL
