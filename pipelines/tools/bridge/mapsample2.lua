-- top-down sampler for the minimap: one sample per stud over X0..X1, Z0..Z1. Per sample: category, height, building id.
-- categories: G grass, R road, P pavement/paving, L road paint, W water, K rock, S sand, B building, T tree, . nothing
local X0, X1, Z0, Z1 = -1840, 640, -900, 300   -- 2026-10-21: the whole island (north shore, West End, both seas)
local STEP = 2                                   -- one sample per 2 studs
local HS = game:GetService("HttpService")
local CS = game:GetService("CollectionService")
local World = workspace.World

local ex = {}
for _, m in ipairs(workspace:GetDescendants()) do
	if m:IsA("Model") and (m:GetAttribute("CarId") or m:FindFirstChildOfClass("Humanoid")) then table.insert(ex, m) end
end
for _, n in ipairs({ "Drops", "ThumbProps", "_LotTest", "_LotPlaced", "_CarCheck" }) do local f = workspace:FindFirstChild(n); if f then table.insert(ex, f) end end

local rpT = RaycastParams.new(); rpT.FilterType = Enum.RaycastFilterType.Include; rpT.FilterDescendantsInstances = { workspace.Terrain }
local TMAT = {
	[Enum.Material.Asphalt] = "R", [Enum.Material.Pavement] = "P", [Enum.Material.Concrete] = "P", [Enum.Material.Cobblestone] = "P",
	[Enum.Material.Brick] = "P", [Enum.Material.Slate] = "P", [Enum.Material.Water] = "W", [Enum.Material.Rock] = "K", [Enum.Material.Basalt] = "K",
	[Enum.Material.Sand] = "S", [Enum.Material.Sandstone] = "S",
}
-- stable building ids across calls: every World child and every house, sorted by full name
local buildingIds, buildingNames = {}, {}
do
	local all = {}
	for _, c in ipairs(World:GetChildren()) do table.insert(all, c) end
	local H = World:FindFirstChild("Houses")
	if H then for _, c in ipairs(H:GetChildren()) do table.insert(all, c) end end
	table.sort(all, function(a, b) return a:GetFullName() < b:GetFullName() end)
	for i, c in ipairs(all) do buildingIds[c] = i; buildingNames[i] = c:GetFullName() end
end
local function bid(model) return buildingIds[model] or 0 end
local function topOf(p)
	local t = p
	while t.Parent and t.Parent ~= World and t.Parent ~= workspace and t.Parent.Name ~= "Houses" do t = t.Parent end
	return t
end

local function sample(x, z)
	local origin = Vector3.new(x, 400, z)
	local tr = workspace:Raycast(origin, Vector3.new(0, -800, 0), rpT)
	local gy = tr and tr.Position.Y or -50
	local cat = tr and (TMAT[tr.Material] or "G") or "."
	if tr and tr.Material == Enum.Material.Water then
		-- water surface: keep it unless a part sits above
	end
	local skip = table.clone(ex)
	local b = 0
	for _ = 1, 6 do
		local rp = RaycastParams.new(); rp.FilterType = Enum.RaycastFilterType.Exclude; rp.FilterDescendantsInstances = skip
		local hit = workspace:Raycast(origin, Vector3.new(0, -800, 0), rp)
		if not hit or hit.Instance == workspace.Terrain then break end
		local p = hit.Instance
		local top = topOf(p)
		local above = hit.Position.Y - gy
		local name = p.Name:lower()
		local thin = p.Size.X < 1.2 and p.Size.Z < 1.2
		if name:match("lamp") or name:match("pole") or name:match("post") or (thin and above > 3) then
			table.insert(skip, p)
		elseif (top.Name == "Streetscape" or top.Name == "NewTown") then
			if above < 2 then
				local c = p.Color
				local bright = (c.R + c.G + c.B) / 3
				if p.Size.Y < 0.4 and bright > 0.7 and math.min(p.Size.X, p.Size.Z) < 2 then cat = "L" else cat = "P" end
				break
			end
			table.insert(skip, p)
		elseif p.Material == Enum.Material.Grass or p.Material == Enum.Material.LeafyGrass then
			if above > 6 then cat = "T" else cat = "G" end
			break
		elseif above > 5 then
			cat = "B"; b = bid(top)
			break
		elseif p.Transparency > 0.9 then
			table.insert(skip, p)   -- low invisible colliders (hedges, beds, kerbs): look through
		else
			cat = "P"
			break
		end
	end
	return cat, gy, b
end

return function(zFrom, zTo)
	for z = zFrom, zTo - 1, STEP * 8 do
		local rows = {}
		for zz = z, math.min(z + STEP * 8 - 1, zTo - 1), STEP do
			local cats, hs, bs = {}, {}, {}
			for x = X0, X1 - 1, STEP do
				local c, h, b = sample(x + STEP / 2, zz + STEP / 2)
				cats[#cats + 1] = c
				hs[#hs + 1] = string.char(40 + math.clamp(math.floor((h + 40) / 2 + 0.5), 0, 85))
				bs[#bs + 1] = b > 0 and string.char(40 + (b % 86)) or "."
			end
			rows[#rows + 1] = tostring(zz) .. "|" .. table.concat(cats) .. "|" .. table.concat(hs) .. "|" .. table.concat(bs)
		end
		HS:PostAsync("http://127.0.0.1:8766/m2_" .. tostring(z + 2000) .. ".txt", table.concat(rows, "\n"))
		workspace:SetAttribute("MapSample", z)
		task.wait()
	end
	HS:PostAsync("http://127.0.0.1:8766/m2_buildings_" .. tostring(zFrom + 2000) .. ".txt", table.concat(buildingNames, "\n"))
	return #buildingNames
end
