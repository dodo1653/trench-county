-- TownTerrain: generates the RBXfun town ground (terrain heightfield, roads, river).
-- Rebuild: require(game.ServerStorage.BuildScripts.TownTerrain:Clone()).build()
-- Roads/river are splines below; edit the control points and rebuild.

local TT = {}

local VOX = 4
TT.BOUNDS = { x0 = -1728, x1 = 576, z0 = -880, z1 = 272 }   -- 2026-10-21: grown north (old z0 = -240) for the north coast road + the sea
--   -- 2026-10-18: grown west for the highway + West End (x0 stays on the 128 chunk grid)   -- 2026-10-17: grown east for the new town (old x1 = 180, z1 = 140)
TT.Y0, TT.Y1 = -24, 64
TT.WATER = -3.5

-- hw = half asphalt width, sw = sidewalk width (0 = rural shoulder), blend = embankment blend
-- 2026-10-17: roads widened (Main Street 26 -> 40 studs, two lanes each way; Hill Road 22 -> 32; Crescent 20 -> 30);
-- the buildings along them moved back by the same amount (lot offsets +7 on Main Street, +5 for the houses)
TT.ROADS = {
	-- keep = arc-length range actually laid down (control points stay put so building s-values don't shift)
	-- keep end raised 580 -> 2000 (2026-10-17): Main Street now runs on through the eastern pass into the new town
	{ name = "MainStreet", hw = 20, sw = 8, blend = 18, flat = true, keep = { 0, 2000 }, pts = {
		{-420, 74}, {-330, 60}, {-230, 38}, {-150, 14}, {-70, 4}, {10, 0}, {90, -8},
		{160, 6}, {215, 30}, {262, 46}, {310, 58}, {400, 72}, {470, 80} } },
	{ name = "HillRoad", hw = 16, sw = 0, blend = 22, keep = { 0, 215 }, taper = { { 0, 12.5 }, { 95, 12.5 }, { 125, 16 } }, pts = {
		{-40, 4}, {-46, -40}, {-30, -86}, {5, -120}, {40, -152}, {52, -190}, {28, -228}, {-18, -246}, {-72, -236} } },
	{ name = "Crescent", hw = 15, sw = 0, blend = 20, taper = { { 205, 15 }, { 232, 10 } }, pts = {
		{5, -120}, {-38, -142}, {-92, -140}, {-130, -116}, {-140, -84}, {-152, -40}, {-156, 14} } },
	-- 2026-10-17 new town roads: a second way in that forks off Main Street east of downtown and comes in from
	-- the south-west (clear of the hillside houses), and two streets laid out for future lots
	{ name = "Northgate", hw = 20, sw = 9, blend = 22, taper = { { 0, 15 }, { 40, 15 }, { 70, 20 } }, pts = {
		{148, 6}, {178, -6}, {214, -22}, {262, -36}, {312, -32}, {352, -6}, {388, 34}, {402, 70} } },
	{ name = "NewTownAvenue", hw = 20, sw = 9, blend = 16, pts = {
		{352, -6}, {350, 50}, {352, 110}, {356, 170}, {362, 205} } },
	{ name = "MarketRow", hw = 18, sw = 8, blend = 16, pts = {
		{300, 128}, {352, 130}, {410, 134}, {470, 140}, {505, 142} } },
	-- 2026-10-18 (user): new-town streets widened (Avenue / Northgate 40 studs, MarketRow 36, wider sidewalks) and a
	-- highway from past the VELLANO dealership west to a second town, West End
	{ name = "Highway", hw = 22, sw = 0, blend = 34, pts = {
		{-415, 73}, {-500, 82}, {-620, 96}, {-760, 92}, {-900, 74}, {-1040, 62}, {-1180, 64}, {-1300, 70}, {-1390, 70} } },
	{ name = "WestMain", hw = 20, sw = 9, blend = 18, pins = { { x = -1700, z = 71, e = 0, r = 70 } }, pts = {
		{-1385, 70}, {-1460, 72}, {-1540, 74}, {-1620, 72}, {-1690, 70} } },
	{ name = "WestBroad", hw = 18, sw = 8, blend = 16, pts = {
		{-1520, -30}, {-1520, 40}, {-1522, 110}, {-1524, 190} } },
	{ name = "WestHigh", hw = 16, sw = 8, blend = 16, pts = {
		{-1420, 152}, {-1520, 154}, {-1620, 152} } },
	-- 2026-10-21 (user: a coast at the end of the highway): the seafront road along the island's west edge; the sea,
	-- the sea wall and the guardrail are BuildScripts.Ocean / BuildScripts.Coast
	-- pins (2026-10-21, user: cars got stuck on a sudden hill where West Main meets the seafront): the coast road eases
	-- down to the flat West End street over 90 studs either side of the junction
	{ name = "ShoreRoad", hw = 15, sw = 0, blend = 14, pins = { { x = -1700, z = 71, e = 0, r = 90 } }, pts = {
		{-1702, -232}, {-1704, -120}, {-1700, -20}, {-1698, 70}, {-1702, 160}, {-1704, 266} } },
}
-- 2026-10-21 (user: "extend a road by the houses which leads to another highway, roundabouts and more, connecting with
-- the town by the ocean, ocean on that side too"): Hill Road carries on north through a cut in the hills (NorthLink) to
-- a roundabout above the north shore; the coast road (NorthHighway) runs west past a second roundabout (Ridgeway goes
-- south from it to the West End highway, a loop) to a third outside West End, which feeds the seafront road (WestLink)
-- and West End's Broad street (BroadLink). Short spurs go down to a beach car park and a lookout. Rings are roads too.
TT.ROUNDABOUTS = {
	{ name = "R1", x = -30, z = -440, r = 30 },
	{ name = "R2", x = -640, z = -505, r = 30 },
	{ name = "R3", x = -1610, z = -405, r = 30 },
}
do
	local function ring(rb)
		local pts, N = {}, 16
		for k = -1, N + 1 do
			local a = (k % N) / N * math.pi * 2
			table.insert(pts, { rb.x + math.cos(a) * rb.r, rb.z + math.sin(a) * rb.r })
		end
		return pts
	end
	local add = {
		{ name = "NorthLink", hw = 12, sw = 0, blend = 22, meetStart = "HillRoad", pts = {
			{49, -170}, {40, -188}, {28, -210}, {18, -240}, {12, -290}, {4, -340}, {-10, -385}, {-30, -410} } },
		{ name = "NorthHighway", hw = 20, sw = 0, blend = 30, pts = {
			{-60, -440}, {-120, -455}, {-260, -480}, {-430, -497}, {-560, -503}, {-610, -505} } },
		{ name = "NorthHighwayW", hw = 20, sw = 0, blend = 30, pts = {
			{-670, -505}, {-800, -500}, {-1000, -490}, {-1200, -480}, {-1380, -466}, {-1500, -446}, {-1580, -405} } },
		{ name = "Ridgeway", hw = 14, sw = 0, blend = 24, meetEnd = "Highway", pts = {
			{-640, -475}, {-645, -400}, {-660, -300}, {-665, -200}, {-655, -100}, {-640, 0}, {-628, 60}, {-622, 88} } },
		{ name = "WestLink", hw = 15, sw = 0, blend = 14, meetEnd = "ShoreRoad", pts = {
			{-1640, -405}, {-1672, -380}, {-1693, -330}, {-1701, -280}, {-1702, -232} } },
		{ name = "BroadLink", hw = 14, sw = 0, blend = 18, meetEnd = "WestBroad", pts = {
			{-1610, -375}, {-1590, -320}, {-1560, -230}, {-1535, -130}, {-1522, -60}, {-1520, -30} } },
		{ name = "BeachRoad", hw = 10, sw = 0, blend = 16, pts = { {-30, -470}, {-30, -500}, {-32, -525}, {-34, -540} } },
		{ name = "LookoutRoad", hw = 10, sw = 0, blend = 16, pts = { {-1610, -435}, {-1611, -460}, {-1612, -482} } },
	}
	for _, rb in ipairs(TT.ROUNDABOUTS) do table.insert(add, { name = rb.name, hw = 10, sw = 0, blend = 18, ring = rb, pts = ring(rb) }) end
	for _, r in ipairs(add) do table.insert(TT.ROADS, r) end
end
-- the second town at the end of the highway: a flat basin like the new town (lots left open for later)
TT.WESTTOWN = { x0 = -1660, x1 = -1385, z0 = -40, z1 = 205, soft = 70 }
-- the new town: an empty flat basin east of the hills (sidewalks on its streets, lots left open for later)
TT.NEWTOWN = { x0 = 300, x1 = 510, z0 = -30, z1 = 200, soft = 45 }
-- passes cut through the ring of hills so the roads in stay drivable
TT.PASSES = {
	{ w = 96, pts = { {-250, 40}, {-330, 60}, {-420, 74}, {-520, 84}, {-640, 96}, {-780, 92} } },   -- the highway out west
	{ w = 70, pts = { {110, -6}, {175, 10}, {230, 34}, {280, 50}, {330, 60} } },
	{ w = 64, pts = { {150, 4}, {200, -16}, {262, -38}, {316, -30} } },
	-- 2026-10-21 north: the cut north out of the houses, the coast road, the Ridgeway down to the highway
	{ w = 60, hillKeep = true, pts = { {49, -170}, {40, -188}, {28, -210}, {18, -240}, {12, -290}, {4, -340}, {-10, -385}, {-30, -440} } },
	{ w = 150, pts = { {80, -460}, {-30, -440}, {-120, -455}, {-260, -480}, {-430, -497}, {-560, -503}, {-640, -505}, {-800, -500}, {-1000, -490},
		{-1200, -480}, {-1380, -466}, {-1500, -446}, {-1610, -405} } },
	{ w = 60, pts = { {-1610, -405}, {-1590, -320}, {-1560, -230}, {-1535, -130}, {-1522, -60} } },
	{ w = 56, pts = { {-640, -505}, {-645, -400}, {-660, -300}, {-665, -200}, {-655, -100}, {-640, 0}, {-628, 60}, {-622, 88} } },
}
local function segDist(px, pz, ax, az, bx, bz)
	local vx, vz = bx - ax, bz - az
	local t = math.clamp(((px - ax) * vx + (pz - az) * vz) / (vx * vx + vz * vz), 0, 1)
	local dx, dz = px - (ax + vx * t), pz - (az + vz * t)
	return math.sqrt(dx * dx + dz * dz)
end
function TT.passMask(x, z)
	local m, mh, mk = 0, 0, 0   -- mh: the same without the hill-keeping passes; mk: those alone
	for _, p in ipairs(TT.PASSES) do
		for i = 1, #p.pts - 1 do
			local a, b = p.pts[i], p.pts[i + 1]
			local d = segDist(x, z, a[1], a[2], b[1], b[2])
			local k = 1 - math.clamp((d - p.w * 0.45) / (p.w * 0.55), 0, 1)
			k = k * k * (3 - 2 * k)
			if k > m then m = k end
			if not p.hillKeep and k > mh then mh = k end
			if p.hillKeep and k > mk then mk = k end
		end
	end
	return m, mh, mk
end
function TT.inNewTown(x, z)
	local d = TT.NEWTOWN
	return x > d.x0 and x < d.x1 and z > d.z0 and z < d.z1
end
function TT.inWestTown(x, z)
	local d = TT.WESTTOWN
	return d ~= nil and x > d.x0 and x < d.x1 and z > d.z0 and z < d.z1
end
function TT.inDistrict(x, z) return TT.inDowntown(x, z) or TT.inNewTown(x, z) or TT.inWestTown(x, z) end
-- half width at arc length s: `taper` = {{s, hw}, ...} narrows a road where it squeezes between buildings
local function smoothstep(a, b, x)
	local t = math.clamp((x - a) / (b - a), 0, 1)
	return t * t * (3 - 2 * t)
end
function TT.hwAt(road, s)
	local t = road.taper
	if not t or not s then return road.hw end
	if s <= t[1][1] then return t[1][2] end
	for i = 2, #t do
		if s <= t[i][1] then
			local a, b = t[i - 1], t[i]
			return a[2] + (b[2] - a[2]) * smoothstep(a[1], b[1], s)
		end
	end
	return t[#t][2]
end

-- downtown flat zone (sidewalk district): roads inside get sidewalks; ground blends to 0
TT.DOWNTOWN = { x0 = -175, x1 = 130, z0 = -85, z1 = 105, soft = 40 }

-- river removed from the compact map (points parked far outside the bounds)
TT.RIVER = { hw = 15, bank = 16, depth = 7, pts = { {4000, 4000}, {4100, 4000} } }
TT._OLD_RIVER = { pts = {
	{270, -380}, {262, -300}, {246, -210}, {238, -120}, {246, -40}, {252, 46}, {244, 130}, {218, 210}, {170, 290}, {120, 400} } }

-- building pads: flatten to height h (cx, cz, sx, sz, yawDeg, h, blend)
TT.PADS = {
	{ name = "RBXMotors", cx = -206.9, cz = 93.5, sx = 96, sz = 74, yaw = 15, h = 0, blend = 16, mat = Enum.Material.Asphalt },
	-- paved footprints under the downtown buildings (rest of downtown is grass)
	{ name = "GasStation", cx = -195.2, cz = -21.1, sx = 72, sz = 62, yaw = -161.9, h = 0, blend = 6, mat = Enum.Material.Concrete },
	{ name = "InternetCafe", cx = 5.4, cz = -57.5, sx = 62, sz = 64, yaw = -175.3, h = -0.6, blend = 4, mat = Enum.Material.Concrete },
	{ name = "Bank", cx = 75.0, cz = -65.8, sx = 56, sz = 66, yaw = -177.3, h = -0.6, blend = 4, mat = Enum.Material.Concrete },
	{ name = "Greys", cx = -104.3, cz = -41.1, sx = 46, sz = 46, yaw = -174.4, h = -0.6, blend = 4, mat = Enum.Material.Concrete },
	{ name = "LibertyArms", cx = -139.2, cz = 60.7, sx = 50, sz = 46, yaw = 11.9, h = -0.6, blend = 4, mat = Enum.Material.Concrete },
	-- house lots (computed from Houses.LOTS: road, s, side, offset)
	{ name = "House_1", cx = -85.8, cz = -93.0, sx = 48, sz = 50, yaw = 28.1, h = 7.6, blend = 18 },
	{ name = "House_2", cx = -48.1, cz = -95.1, sx = 44, sz = 54, yaw = -20.0, h = 10.0, blend = 18 },
	{ name = "House_3", cx = 89.2, cz = -136.9, sx = 58, sz = 54, yaw = 62.0, h = 17.1, blend = 18 },
	{ name = "House_4", cx = -72.9, cz = -196.5, sx = 62, sz = 56, yaw = -176.0, h = 10.7, blend = 18 },
	{ name = "House_5", cx = -199.1, cz = -109.8, sx = 78, sz = 64, yaw = -100.7, h = 1.4, blend = 18 },
}

-- downtown lots are paved and sit just below building floors; these rectangles stay green
-- 2026-10-21 north shore: the beach car park at the end of Beach Road and the lookout west of West End (h = natural)
table.insert(TT.PADS, { name = "BeachPark", cx = -34, cz = -552, sx = 46, sz = 30, yaw = 0, blend = 18, mat = Enum.Material.Pavement })
table.insert(TT.PADS, { name = "Lookout", cx = -1612, cz = -494, sx = 40, sz = 26, yaw = 0, blend = 18, mat = Enum.Material.Pavement })
TT.GREEN_ZONES = {
	{ x0 = -50, x1 = 34, z0 = 24, z1 = 84 }, -- town green (park) south of Main Street
}
TT.LOT_HEIGHT = -0.6
TT.PAVE_DOWNTOWN = false -- only building footprints are paved (see PADS)

-- small ponds: centre, radii, bed depth (water fills to TT.WATER)
TT.PONDS = {
	{ x = -22, z = 60, rx = 13, rz = 8.5, depth = 7 },
}

----------------------------------------------------------------- helpers
local function smoothstep(a, b, x)
	local t = math.clamp((x - a) / (b - a), 0, 1)
	return t * t * (3 - 2 * t)
end
local function lerp(a, b, t) return a + (b - a) * t end
TT.smoothstep = smoothstep

local function rawNatural(x, z)
	local n = 2.6 * math.noise(x / 95, z / 95, 1.37) + 1.3 * math.noise(x / 38, z / 38, 7.13) + 0.5 * math.noise(x / 14, z / 14, 3.3)
	-- northern hill (residential), rising toward -z, centred around x=-20
	local hill = 30 * smoothstep(-70, -250, z) * (1 - smoothstep(140, 250, math.abs(x + 20)))
	-- enclosing rim of higher ground (compact map: hills close in at the edges)
	local r = math.max(math.abs(x + 70) / 250, math.abs(z + 40) / 180)
	local rim = 46 * smoothstep(0.80, 1.02, r) * (0.75 + 0.25 * math.noise(x / 60, z / 60, 9.1))
	-- passes (new-town roads) cut the rim down to a gentle valley
	local pm, pmh, pmk = 0, 0, 0
	if TT.passMask then pm, pmh, pmk = TT.passMask(x, z) end
	rim = rim * (1 - pm * 0.92)
	-- out west the rim gives way to lower rolling country (the highway runs through it)
	rim = rim * (1 - 0.7 * smoothstep(-560, -820, x))
	hill = hill * (1 - pmh * 0.6) * (1 - pmk * 0.6 * smoothstep(-190, -260, z))   -- the cut north out of the houses only bites past them
	hill = hill * (1 - smoothstep(-250, -380, z))   -- the residential hill ends behind the houses (north of the old map edge)
	local h = n + hill + math.max(rim, 0)
	local d = TT.DOWNTOWN
	local mx = math.min(smoothstep(d.x0 - d.soft, d.x0, x), 1 - smoothstep(d.x1, d.x1 + d.soft, x))
	local mz = math.min(smoothstep(d.z0 - d.soft, d.z0, z), 1 - smoothstep(d.z1, d.z1 + d.soft, z))
	h = lerp(h, 0, mx * mz)
	local wt = TT.WESTTOWN
	if wt then
		local wx = math.min(smoothstep(wt.x0 - wt.soft, wt.x0, x), 1 - smoothstep(wt.x1, wt.x1 + wt.soft, x))
		local wz = math.min(smoothstep(wt.z0 - wt.soft, wt.z0, z), 1 - smoothstep(wt.z1, wt.z1 + wt.soft, z))
		h = lerp(h, 0.4 * math.noise(x / 60, z / 60, 5.1), wx * wz)
	end
	local nt = TT.NEWTOWN
	if nt then
		local nx = math.min(smoothstep(nt.x0 - nt.soft, nt.x0, x), 1 - smoothstep(nt.x1, nt.x1 + nt.soft, x))
		local nz = math.min(smoothstep(nt.z0 - nt.soft, nt.z0, z), 1 - smoothstep(nt.z1, nt.z1 + nt.soft, z))
		h = lerp(h, 0.4 * math.noise(x / 60, z / 60, 2.7), nx * nz)
	end
	-- the north shore: a coastal plain a few studs over the sea, then a sand beach and the seabed past the coast line
	h += 6 * smoothstep(-280, -380, z)
	local cz = TT.coastZ(x)
	h = lerp(h, -26 + 3 * math.noise(x / 80, z / 80, 6.6), smoothstep(cz + 40, cz - 60, z))
	return h
end
function TT.coastZ(x) return -585 + 22 * math.noise(x / 260, 1.7, 0.3) + 10 * math.noise(x / 90, 4.4, 0.8) end
TT.rawNatural = rawNatural
function TT.natural(x, z)
	local h = rawNatural(x, z)
	for _, rb in ipairs(TT.ROUNDABOUTS) do
		rb.h = rb.h or rawNatural(rb.x, rb.z)
		local d = math.sqrt((x - rb.x) ^ 2 + (z - rb.z) ^ 2)
		local t = smoothstep(rb.r + 75, rb.r + 25, d)
		if t > 0 then h = lerp(h, rb.h, t) end
	end
	return h
end

function TT.inDowntown(x, z)
	local d = TT.DOWNTOWN
	return x > d.x0 and x < d.x1 and z > d.z0 and z < d.z1
end

-- Catmull-Rom sample of a 2D control polyline, ~step studs apart
local function sampleSpline(pts, step)
	local out = {}
	local n = #pts
	local function P(i) i = math.clamp(i, 1, n) return Vector2.new(pts[i][1], pts[i][2]) end
	for i = 1, n - 1 do
		local p0, p1, p2, p3 = P(i - 1), P(i), P(i + 1), P(i + 2)
		local segLen = (p2 - p1).Magnitude
		local steps = math.max(2, math.floor(segLen / step))
		for s = 0, steps - 1 do
			local t = s / steps
			local t2, t3 = t * t, t * t * t
			local v = 0.5 * ((2 * p1) + (-p0 + p2) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t2 + (-p0 + 3 * p1 - 3 * p2 + p3) * t3)
			table.insert(out, v)
		end
	end
	table.insert(out, P(n))
	return out
end
TT.sampleSpline = sampleSpline

-- spatial bins for nearest-sample queries
local BIN = 32
local function binKey(x, z) return math.floor(x / BIN) .. "," .. math.floor(z / BIN) end
local function addToBins(bins, s)
	local k = binKey(s.x, s.z)
	local b = bins[k]; if not b then b = {}; bins[k] = b end
	table.insert(b, s)
end
local function nearest(bins, x, z, radiusBins)
	local bx, bz = math.floor(x / BIN), math.floor(z / BIN)
	local best, bestD2 = nil, math.huge
	for ix = bx - radiusBins, bx + radiusBins do
		for iz = bz - radiusBins, bz + radiusBins do
			local b = bins[ix .. "," .. iz]
			if b then
				for _, s in ipairs(b) do
					local dx, dz = s.x - x, s.z - z
					local d2 = dx * dx + dz * dz
					if d2 < bestD2 then bestD2 = d2; best = s end
				end
			end
		end
	end
	return best, math.sqrt(bestD2)
end

----------------------------------------------------------------- road + river data
function TT.prepare()
	local roadBins, riverBins = {}, {}
	local riverSamples = sampleSpline(TT.RIVER.pts, 3)
	local rs = {}
	for _, v in ipairs(riverSamples) do
		local s = { x = v.X, z = v.Y }
		table.insert(rs, s); addToBins(riverBins, s)
	end
	TT.riverSamples = rs
	TT.roadSamples = {}
	for _, road in ipairs(TT.ROADS) do
		local samples = sampleSpline(road.pts, 2)
		local list = {}
		local arc, prevV = 0, nil
		for i, v in ipairs(samples) do
			if prevV then arc += (v - prevV).Magnitude end
			prevV = v
			local _, dr = nearest(riverBins, v.X, v.Y, 2)
			local s = { x = v.X, z = v.Y, road = road, i = i, s = arc, bridge = dr < TT.RIVER.hw + TT.RIVER.bank + 4 }
			s.e = TT.natural(v.X, v.Y)
			table.insert(list, s)
		end
		-- smooth the elevation profile (moving average, 3 passes) for drivable grades
		for _ = 1, 3 do
			local tmp = {}
			for i = 1, #list do
				local sum, n = 0, 0
				for j = math.max(1, i - 10), math.min(#list, i + 10) do sum += list[j].e; n += 1 end
				tmp[i] = sum / n
			end
			for i = 1, #list do list[i].e = tmp[i] end
		end
		-- bridges: hold a deck height across the river
		local deck
		for i = 1, #list do
			if list[i].bridge then
				deck = deck or math.max(list[math.max(1, i - 1)].e, 1.5)
				list[i].e = deck
			else
				deck = nil
			end
			if TT.inDistrict(list[i].x, list[i].z) then list[i].e = 0 end
		end
		-- pins: ease the road's height to pin.e within pin.r studs of a point (smoothstep), so it meets a flat street
		-- without a wall
		for _, pin in ipairs(road.pins or {}) do
			for i = 1, #list do
				local d = math.sqrt((list[i].x - pin.x) ^ 2 + (list[i].z - pin.z) ^ 2)
				if d < pin.r then
					local t = 1 - d / pin.r
					list[i].e = list[i].e + (pin.e - list[i].e) * (t * t * (3 - 2 * t))
				end
			end
		end
		if road.keep then
			local kept = {}
			for _, smp in ipairs(list) do
				if smp.s >= road.keep[1] and smp.s <= road.keep[2] then table.insert(kept, smp) end
			end
			list = kept
		end
		road.samples = list
		for _, s in ipairs(list) do addToBins(roadBins, s); table.insert(TT.roadSamples, s) end
	end
	-- roads that join another road's end blend their last stretch to that road's height there (no lip at the joint)
	local byName = {}
	for _, road in ipairs(TT.ROADS) do byName[road.name] = road end
	for _, road in ipairs(TT.ROADS) do
		for _, which in ipairs({ "meetStart", "meetEnd" }) do
			local other = road[which] and byName[road[which]]
			local L = road.samples
			if other and other.samples and #L > 2 then
				local tip = which == "meetStart" and L[1] or L[#L]
				local best, bd = nil, math.huge
				for _, o in ipairs(other.samples) do
					local d = (o.x - tip.x) ^ 2 + (o.z - tip.z) ^ 2
					if d < bd then bd, best = d, o end
				end
				local N = math.min(40, #L - 1)
				for k = 0, N do
					local smp = which == "meetStart" and L[1 + k] or L[#L - k]
					local t = 1 - k / N
					smp.e = smp.e + (best.e - smp.e) * (t * t * (3 - 2 * t))
				end
			end
		end
	end
	TT.roadBins, TT.riverBins = roadBins, riverBins
end

-- returns final surface height, material, extra info for a column
function TT.column(x, z)
	local M = Enum.Material
	local h = TT.natural(x, z)
	local mat = M.Grass
	-- grass variety
	local patch = math.noise(x / 28, z / 28, 4.2)
	if patch > 0.28 then mat = M.LeafyGrass elseif patch < -0.42 then mat = M.Ground end
	-- river
	local rsamp, dr = nearest(TT.riverBins, x, z, 2)
	local R = TT.RIVER
	local isRiver = false
	if dr < R.hw + R.bank then
		local bed = TT.WATER - R.depth
		local bankTop = math.min(h, 1)
		if dr < R.hw then
			h = lerp(bed, TT.WATER - 2, smoothstep(R.hw * 0.4, R.hw, dr))
			mat = M.Mud
			isRiver = true
		else
			local t = smoothstep(R.hw, R.hw + R.bank, dr)
			h = lerp(TT.WATER - 2, lerp(bankTop, h, t), t)
			if t < 0.55 then mat = M.Mud elseif t < 0.8 then mat = M.Ground end
			if math.noise(x / 9, z / 9, 2.2) > 0.35 and t < 0.7 then mat = M.Rock end
		end
	end
	-- ponds (irregular ellipse with soft muddy banks)
	for _, pd in ipairs(TT.PONDS) do
		local wobble = 1 + 0.18 * math.noise(x / 7, z / 7, 5.5)
		local dn = math.sqrt(((x - pd.x) / pd.rx) ^ 2 + ((z - pd.z) / pd.rz) ^ 2) / wobble
		if dn < 1.6 then
			local bed = TT.WATER - pd.depth
			if dn < 1 then
				h = lerp(bed, TT.WATER - 0.6, smoothstep(0.3, 1, dn))
				mat = M.Mud
				isRiver = true
			else
				local t = smoothstep(1, 1.6, dn)
				h = lerp(TT.WATER - 0.6, h, t)
				if t < 0.6 then mat = M.Mud end
			end
		end
	end
	-- pads
	for _, p in ipairs(TT.PADS) do
		local c, s = math.cos(math.rad(p.yaw or 0)), math.sin(math.rad(p.yaw or 0))
		local lx = (x - p.cx) * c - (z - p.cz) * s
		local lz = (x - p.cx) * s + (z - p.cz) * c
		local ox = math.max(math.abs(lx) - p.sx / 2, 0)
		local oz = math.max(math.abs(lz) - p.sz / 2, 0)
		local d = math.sqrt(ox * ox + oz * oz)
		local bl = p.blend or 14
		if d < bl then
			local t = smoothstep(0, bl, d)
			p.h = p.h or TT.natural(p.cx, p.cz)
			h = lerp(p.h, h, t)
			if d <= 0 and p.mat then mat = p.mat end
		end
	end
	-- roads
	local s, d = nearest(TT.roadBins, x, z, 2)
	if s then
		local road = s.road
		local hw = TT.hwAt(road, s.s)
		local sw = TT.inDistrict(x, z) and road.sw or 0
		local edge = hw + (sw > 0 and sw or 3)
		if d < edge + road.blend and not (s.bridge and isRiver) then
			if s.bridge then
				-- under a bridge: leave the river/banks alone
			elseif d < edge then
				h = s.e
				if d < hw then
					mat = M.Asphalt
				elseif sw > 0 then
					mat = M.Pavement
				else
					mat = M.Ground
				end
			else
				local t = smoothstep(edge, edge + road.blend, d)
				h = lerp(s.e, h, t)
			end
		end
	end
	-- roundabout islands: a raised grass mound inside the ring
	for _, rb in ipairs(TT.ROUNDABOUTS) do
		local dd = math.sqrt((x - rb.x) ^ 2 + (z - rb.z) ^ 2)
		if dd < rb.r - 13 then h = (rb.h or TT.natural(rb.x, rb.z)) + 0.8; mat = M.LeafyGrass end
	end
	-- the north shore: sand from just above the water out into the sea, rock outcrops on the steeper bank
	if mat ~= M.Asphalt and mat ~= M.Pavement and not isRiver and z < TT.coastZ(x) + 90 then
		if h < 4.5 then mat = M.Sand
		elseif h < 14 and math.noise(x / 11, z / 11, 8.8) > 0.25 then mat = M.Rock end
	end
	-- paved downtown lots (keeps terrain/grass below building floors)
	if TT.PAVE_DOWNTOWN and TT.inDowntown(x, z) and mat ~= M.Asphalt and mat ~= M.Pavement and not isRiver then
		local green = false
		for _, g in ipairs(TT.GREEN_ZONES) do
			if x > g.x0 and x < g.x1 and z > g.z0 and z < g.z1 then green = true break end
		end
		if not green then
			h = math.min(h, TT.LOT_HEIGHT)
			mat = M.Concrete
		end
	end
	return h, mat, isRiver
end

----------------------------------------------------------------- write
function TT.build(only)
	local T = workspace.Terrain
	local M = Enum.Material
	TT.prepare()
	local b = TT.BOUNDS
	if not only then
		T:FillBlock(CFrame.new((b.x0 + b.x1) / 2, (TT.Y0 + TT.Y1) / 2, (b.z0 + b.z1) / 2), Vector3.new(b.x1 - b.x0, TT.Y1 - TT.Y0, b.z1 - b.z0), M.Air)
	end
	local CH = 128
	local ny = (TT.Y1 - TT.Y0) / VOX
	local heights = {}
	for cx = b.x0, b.x1 - 1, CH do
		for cz = b.z0, b.z1 - 1, CH do
			if only and (cx + CH <= only.x0 or cx >= only.x1 or cz + CH <= only.z0 or cz >= only.z1) then continue end
			local nx, nz = CH / VOX, CH / VOX
			local mats, occ = {}, {}
			for ix = 1, nx do
				mats[ix], occ[ix] = {}, {}
				for iy = 1, ny do mats[ix][iy], occ[ix][iy] = {}, {} end
			end
			for ix = 1, nx do
				local x = cx + (ix - 0.5) * VOX
				for iz = 1, nz do
					local z = cz + (iz - 0.5) * VOX
					local h, mat, isRiver = TT.column(x, z)
					heights[x .. "," .. z] = h
					for iy = 1, ny do
						-- measured: voxel layer iy actually spans [base+2, base+6] (occ 0.5 -> surface at base+4)
						local y0 = TT.Y0 + (iy - 1) * VOX + 2
						local fill = math.clamp((h - y0) / VOX, 0, 1)
						if fill > 0 then
							local depth = h - y0
							if depth <= VOX then
								mats[ix][iy][iz] = mat
							elseif depth <= VOX * 3 then
								-- exposed on slopes: keep the surface look (roads get dirt sides)
								mats[ix][iy][iz] = (mat == M.Asphalt or mat == M.Pavement) and M.Ground or mat
							else
								mats[ix][iy][iz] = M.Ground
							end
							occ[ix][iy][iz] = fill
						elseif y0 < TT.WATER then
							mats[ix][iy][iz] = M.Water
							occ[ix][iy][iz] = math.clamp((TT.WATER - y0) / VOX, 0, 1)
						else
							mats[ix][iy][iz] = M.Air
							occ[ix][iy][iz] = 0
						end
					end
				end
			end
			local region = Region3.new(Vector3.new(cx, TT.Y0, cz), Vector3.new(cx + CH, TT.Y1, cz + CH))
			T:WriteVoxels(region, VOX, mats, occ)
			task.wait()
		end
	end
	TT.heights = heights
	local colors = {
		[M.Grass] = Color3.fromRGB(86, 96, 68), [M.LeafyGrass] = Color3.fromRGB(74, 86, 60),
		[M.Ground] = Color3.fromRGB(82, 74, 64), [M.Mud] = Color3.fromRGB(64, 58, 50),
		[M.Asphalt] = Color3.fromRGB(56, 58, 62), [M.Pavement] = Color3.fromRGB(122, 122, 120),
		[M.Rock] = Color3.fromRGB(96, 96, 94),
	}
	for m, c in pairs(colors) do T:SetMaterialColor(m, c) end
	T.WaterColor = Color3.fromRGB(40, 56, 60)
	T.WaterTransparency = 0.35
	T.WaterReflectance = 0.6
	T.WaterWaveSize = 0.08
	T.WaterWaveSpeed = 6
	return TT
end

-- rebuild just a box (4-stud aligned) from the same columns: used to put a road back where a lot was cleared
function TT.buildBox(x0, x1, z0, z1)
	local T = workspace.Terrain
	local M = Enum.Material
	if not TT.roadBins then TT.prepare() end
	x0, z0 = math.floor(x0 / VOX) * VOX, math.floor(z0 / VOX) * VOX
	x1, z1 = math.ceil(x1 / VOX) * VOX, math.ceil(z1 / VOX) * VOX
	local nx, nz, ny = (x1 - x0) / VOX, (z1 - z0) / VOX, (TT.Y1 - TT.Y0) / VOX
	local mats, occ = {}, {}
	for ix = 1, nx do
		mats[ix], occ[ix] = {}, {}
		for iy = 1, ny do mats[ix][iy], occ[ix][iy] = {}, {} end
		local x = x0 + (ix - 0.5) * VOX
		for iz = 1, nz do
			local z = z0 + (iz - 0.5) * VOX
			local h, mat = TT.column(x, z)
			for iy = 1, ny do
				local y0 = TT.Y0 + (iy - 1) * VOX + 2
				local fill = math.clamp((h - y0) / VOX, 0, 1)
				if fill > 0 then
					local depth = h - y0
					mats[ix][iy][iz] = depth <= VOX and mat or (depth <= VOX * 3 and ((mat == M.Asphalt or mat == M.Pavement) and M.Ground or mat) or M.Ground)
					occ[ix][iy][iz] = fill
				elseif y0 < TT.WATER then
					mats[ix][iy][iz] = M.Water; occ[ix][iy][iz] = math.clamp((TT.WATER - y0) / VOX, 0, 1)
				else
					mats[ix][iy][iz] = M.Air; occ[ix][iy][iz] = 0
				end
			end
		end
	end
	T:WriteVoxels(Region3.new(Vector3.new(x0, TT.Y0, z0), Vector3.new(x1, TT.Y1, z1)), VOX, mats, occ)
end

-- terrain surface height (from the build) or natural fallback
function TT.heightAt(x, z)
	local r = workspace:Raycast(Vector3.new(x, 200, z), Vector3.new(0, -400, 0), (function()
		local p = RaycastParams.new(); p.FilterType = Enum.RaycastFilterType.Include; p.FilterDescendantsInstances = { workspace.Terrain }; return p end)())
	return r and r.Position.Y or TT.natural(x, z)
end

return TT
