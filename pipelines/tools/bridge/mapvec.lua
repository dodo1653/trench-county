-- roads (TownTerrain centre lines, half widths, sidewalks) + building footprints (tall colliders) for the map renderer
local HS = game:GetService("HttpService")
local TT = require(game.ServerStorage.BuildScripts.TownTerrain:Clone())
local roads = {}
for _, r in ipairs(TT.ROADS) do
	local pts, s, out = TT.sampleSpline(r.pts, 1), 0, {}
	for i, v in ipairs(pts) do
		if i > 1 then s += (v - pts[i - 1]).Magnitude end
		if not r.keep or (s >= r.keep[1] and s <= r.keep[2]) then
			local sw = TT.inDistrict(v.X, v.Y) and (r.sw or 0) or 0
			table.insert(out, { math.floor(v.X * 10) / 10, math.floor(v.Y * 10) / 10, TT.hwAt(r, s), sw })
		end
	end
	table.insert(roads, { name = r.name, sw = r.sw or 0, pts = out })
end
local SKIP = { Streetscape = true, NewTown = true, RoadSigns = true, NorthRoads = true, Coast = true, ATMs = true, Lamps = true, Trees = true }
local polys = {}
local World = workspace.World
local function add(model, p)
	local c = p.CFrame
	local hx, hz = p.Size.X / 2, p.Size.Z / 2
	local pts = {}
	for _, k in ipairs({ { -1, -1 }, { 1, -1 }, { 1, 1 }, { -1, 1 } }) do
		local w = c:PointToWorldSpace(Vector3.new(k[1] * hx, 0, k[2] * hz))
		table.insert(pts, { math.floor(w.X * 10) / 10, math.floor(w.Z * 10) / 10 })
	end
	table.insert(polys, { m = model, c = pts })
end
local models = {}
for _, c in ipairs(World:GetChildren()) do if not SKIP[c.Name] and c.Name ~= "Houses" then table.insert(models, c) end end
for _, h in ipairs(World.Houses:GetChildren()) do table.insert(models, h) end
for _, m in ipairs(models) do
	for _, p in ipairs(m:GetDescendants()) do
		if p:IsA("BasePart") and p.CanCollide and p.Size.Y > 4 and p.Size.X * p.Size.Z > 6 and math.abs(p.CFrame.UpVector.Y) > 0.9
			and not p.Name:lower():match("lamp") and not p.Name:lower():match("post") and not p:IsA("Seat") then
			add(m.Name, p)
		end
	end
end
HS:PostAsync("http://127.0.0.1:8766/m2_roads.json", HS:JSONEncode(roads))
HS:PostAsync("http://127.0.0.1:8766/m2_buildings.json", HS:JSONEncode({ polys = polys }))
return #roads .. " roads, " .. #polys .. " polys"
