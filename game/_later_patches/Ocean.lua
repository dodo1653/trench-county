-- BuildScripts.Ocean (2026-10-21): the sea on the island's west side, past West End at the end of the highway (user:
-- "by the end of the highway build roads for a town and an ocean on the side", a Harrison County seafront). Terrain
-- water (the same Roblox water the pools use) over a sand bed, from the west edge of TownTerrain BOUNDS out to REACH;
-- the bank between the seafront road (ShoreRoad) and the water is short and steep (rock), capped by BuildScripts.Coast's
-- sea wall. The first version (2026-10-21 morning) ringed the whole map; run() also clears that from the other sides.
-- 2026-10-21 (user: "ocean on that side too"): the sea also runs along the north shore. Inside TownTerrain's BOUNDS the
-- north sea is TownTerrain's own water (its seabed past TT.coastZ, water up to TT.WATER); out here the sea is filled to
-- the same level, north of the island and round its north-east corner.
-- Run: require(game.ServerStorage.BuildScripts.Ocean:Clone())()
local SEA = -3.5        -- water surface = TownTerrain.WATER (the seafront road sits ~9-16 above it)
local BED = -34         -- seabed top
local REACH = 1100      -- how far the sea runs west
local SPREAD = 700      -- how far it runs north / south past the island's corners
local BAND = 28         -- width of the bank down from the island edge
local STEP = 4

return function()
	local T = workspace.Terrain
	local TT = require(game.ServerStorage.BuildScripts.TownTerrain:Clone())
	local b = TT.BOUNDS
	local x0, x1, z0, z1 = b.x0, b.x1, b.z0, b.z1
	local MAT = Enum.Material
	local function boxes(ax, bx, az, bz, fn)
		for x = ax, bx - 1, 512 do
			for z = az, bz - 1, 512 do
				local w, d = math.min(512, bx - x), math.min(512, bz - z)
				fn(x + w / 2, z + d / 2, w, d)
				task.wait()
			end
		end
	end
	-- 1. clear everything outside BOUNDS (the old ring of sea and its shore band)
	local function clear(cx, cz, w, d) T:FillBlock(CFrame.new(cx, 35, cz), Vector3.new(w, 210, d), MAT.Air) end
	boxes(x0 - 1200, x1 + 1000, z0 - 1000, z0, clear)
	boxes(x0 - 1200, x1 + 1000, z1, z1 + 1000, clear)
	boxes(x1, x1 + 1000, z0, z1, clear)
	boxes(x0 - 1200, x0, z0, z1, clear)
	-- 2. the sea west of the island
	boxes(x0 - REACH, x0, z0 - SPREAD, z1 + SPREAD, function(cx, cz, w, d)
		T:FillBlock(CFrame.new(cx, BED - 12, cz), Vector3.new(w, 24, d), MAT.Sand)
		T:FillBlock(CFrame.new(cx, (BED + SEA) / 2, cz), Vector3.new(w, SEA - BED, d), MAT.Water)
	end)
	-- 2b. the sea north of the island and round its north-east corner (the island's east edge stays as it was)
	boxes(x0 - REACH, x1 + REACH, z0 - REACH, z0, function(cx, cz, w, d)
		T:FillBlock(CFrame.new(cx, BED - 12, cz), Vector3.new(w, 24, d), MAT.Sand)
		T:FillBlock(CFrame.new(cx, (BED + SEA) / 2, cz), Vector3.new(w, SEA - BED, d), MAT.Water)
	end)
	boxes(x1, x1 + REACH, z0, -640, function(cx, cz, w, d)
		T:FillBlock(CFrame.new(cx, BED - 12, cz), Vector3.new(w, 24, d), MAT.Sand)
		T:FillBlock(CFrame.new(cx, (BED + SEA) / 2, cz), Vector3.new(w, SEA - BED, d), MAT.Water)
	end)
	-- 3. the bank: from each edge height straight down to the bed over BAND studs (rock), sand where it meets the water
	local rp = RaycastParams.new(); rp.FilterType = Enum.RaycastFilterType.Include; rp.FilterDescendantsInstances = { T }
	local n = 0
	for x = x0 - BAND, x0 - 1, STEP do
		for z = z0, z1 - 1, STEP do
			local cx, cz = x + STEP / 2, z + STEP / 2
			local hit = workspace:Raycast(Vector3.new(x0 + 2, 300, cz), Vector3.new(0, -600, 0), rp)
			local eh = hit and hit.Position.Y or SEA
			local t = (x0 - cx) / BAND
			local s = math.clamp(t * 1.6, 0, 1)
			local top = eh + (BED + 2 - eh) * (s * s * (3 - 2 * s))
			local mat = top > SEA + 1 and MAT.Rock or MAT.Sand
			local fillTop = top - 2
			T:FillBlock(CFrame.new(cx, (BED - 24 + fillTop) / 2, cz), Vector3.new(STEP, fillTop - BED + 24, STEP), mat)
			n += 1
			if n % 400 == 0 then task.wait() end
		end
	end
	return n
end
