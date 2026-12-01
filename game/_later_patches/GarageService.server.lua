-- GarageService (ServerScriptService): Halloran Garage, the mechanic shop on NewTownAvenue (BuildScripts.Garage).
-- A player drives their own car into a service bay and uses a "Service" prompt (tag GaragePrompt) -> GameEvents.GarageOpen;
-- StarterPlayerScripts.GarageUI talks to GameEvents.GarageAction (RemoteFunction):
--   "state"                     -> the car in a bay: condition, repair price, current finish, swatches, prices, cash
--   "repair"                    -> VehicleDamage.repair (health, tyres, holes, fire)
--   "paint", part, {r,g,b}      -> respray body / wheels / calipers. Saved per car in data.carPaint
-- The whole workshop floor is the service zone (a GarageBay-tagged part from BuildScripts.Garage).
-- _G.RBXGarageApply(player, car, carId) re-applies a saved finish (CarDealership / VehicleService spawn hooks).
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local CS = game:GetService("CollectionService")
local GameEvents = RS:WaitForChild("GameEvents")
local VD = require(script.Parent:WaitForChild("VehicleDamage"))
local Catalog = require(RS:WaitForChild("VehicleCatalog"))
local Lift = require(script.Parent:WaitForChild("GarageLiftKit"))   -- the red two-post lift on spot A (2026-10-19)

local function remote(class, name)
	local r = GameEvents:FindFirstChild(name)
	if not r then r = Instance.new(class); r.Name = name; r.Parent = GameEvents end
	return r
end
local Action = remote("RemoteFunction", "GarageAction")
local Open = remote("RemoteEvent", "GarageOpen")

local PRICE = { paint = 2500, rim = 900, caliper = 400 }
-- factory-style colours (the card shows these as a swatch book; any custom colour is allowed too)
local SWATCHES = {
	paint = {
		{ "Obsidian", 14, 14, 16 }, { "Graphite", 58, 60, 64 }, { "Gunmetal", 84, 88, 94 }, { "Ash Grey", 120, 122, 124 },
		{ "Silver", 168, 172, 178 }, { "Pearl", 226, 224, 216 }, { "Ivory", 214, 204, 180 }, { "Sand", 176, 154, 118 },
		{ "Bronze", 122, 84, 48 }, { "Oxblood", 84, 18, 22 }, { "Rosso", 150, 16, 14 }, { "Signal Orange", 196, 82, 20 },
		{ "Giallo", 240, 172, 10 }, { "Olive", 74, 78, 48 }, { "Racing Green", 20, 52, 36 }, { "Teal", 24, 86, 90 },
		{ "Bayside", 24, 64, 150 }, { "Midnight", 18, 26, 54 }, { "Plum", 58, 26, 52 }, { "Champagne", 190, 166, 120 },
	},
	rim = {
		{ "Gloss Black", 22, 22, 24 }, { "Gunmetal", 64, 66, 70 }, { "Silver", 168, 170, 174 }, { "Bronze", 150, 108, 48 },
		{ "Gold", 196, 158, 70 }, { "White", 226, 226, 222 },
	},
	caliper = {
		{ "Red", 170, 20, 18 }, { "Yellow", 220, 170, 20 }, { "Black", 24, 24, 26 }, { "Silver", 160, 162, 166 },
		{ "Blue", 30, 70, 170 }, { "Orange", 214, 96, 20 }, { "Green", 40, 110, 60 },
	},
}
local LOOKS = { paint = { Paint = true }, rim = { Rim = true }, caliper = { Caliper = true } }

local function pdata(p) local all = _G.BloxfunPlayerData; return all and all[p.UserId] end
local function pushStats(p, data)
	local rank = _G.RBXfunRankOf and _G.RBXfunRankOf(data) or "Newcomer"
	GameEvents.UpdateStats:FireClient(p, data.money, data.points, rank, data.dollars)
end
local function notify(p, text)
	local n = GameEvents:FindFirstChild("Notification")
	if n then n:FireClient(p, text, Color3.fromRGB(150, 156, 166)) end
end

-- parts of a car that carry a finish
local function partsOf(car, which)
	local out = {}
	for _, p in ipairs(car:GetDescendants()) do
		if p:IsA("BasePart") and LOOKS[which][p:GetAttribute("Look")] then table.insert(out, p) end
	end
	return out
end
local function setColour(p, c)
	local sa = p:FindFirstChildOfClass("SurfaceAppearance")
	if sa then sa.Color = c else p.Color = c end
end
local function colourOf(p)
	local sa = p:FindFirstChildOfClass("SurfaceAppearance")
	return sa and sa.Color or p.Color
end
local function apply(car, which, rgb)
	local c = Color3.fromRGB(rgb[1], rgb[2], rgb[3])
	for _, p in ipairs(partsOf(car, which)) do setColour(p, c) end
end

local function carIdOf(car) return car:GetAttribute("CarId") or (car.Name:match("_(.+)$")) end

_G.RBXGarageApply = function(player, car, carId)
	local d = pdata(player)
	local fin = d and d.carPaint and d.carPaint[carId or carIdOf(car)]
	if not fin then return end
	for which, rgb in pairs(fin) do if LOOKS[which] then apply(car, which, rgb) end end
end

-- the caller's car standing in a service bay (pivot inside the bay box)
local function bayOf(pos)
	for _, z in ipairs(CS:GetTagged("GarageBay")) do
		local rel = z.CFrame:PointToObjectSpace(pos)
		if math.abs(rel.X) <= z.Size.X / 2 and math.abs(rel.Y) <= z.Size.Y / 2 + 8 and math.abs(rel.Z) <= z.Size.Z / 2 then
			return z:GetAttribute("Bay")
		end
	end
end
local function carInBay(player)
	for _, m in ipairs(CS:GetTagged("RBXCar")) do
		if m.Parent == workspace and m:GetAttribute("Owner") == player.UserId then
			local bay = bayOf(m:GetPivot().Position)
			if bay then return m, bay end
		end
	end
end

local function repairCost(car, st)
	local item = Catalog.Get and Catalog.Get(carIdOf(car))
	local value = item and item.price or 60000
	local body = math.clamp(value * 0.04, 800, 20000)
	local cost = (1 - st.health) * body + #st.blown * 450 + st.marks * 25
	if st.burning then cost += 600 end
	if cost < 1 then return 0 end
	return math.floor((cost + 150) / 10 + 0.5) * 10
end

local function rgbOf(c) return { math.floor(c.R * 255 + 0.5), math.floor(c.G * 255 + 0.5), math.floor(c.B * 255 + 0.5) } end

local function state(player)
	local d = pdata(player)
	local car, bay = carInBay(player)
	if not car then return { ok = false, err = "Drive your car into a bay first.", dollars = d and d.dollars or 0 } end
	local item = Catalog.Get and Catalog.Get(carIdOf(car))
	local st = VD.state(car)
	local finish, has = {}, {}
	for which in pairs(LOOKS) do
		local ps = partsOf(car, which)
		has[which] = #ps > 0
		if ps[1] then finish[which] = rgbOf(colourOf(ps[1])) end
	end
	return {
		ok = true, car = car, carName = item and item.name or car.Name, bay = bay,
		health = st.health, blown = st.blown, marks = st.marks, burning = st.burning, wrecked = st.wrecked,
		repairCost = repairCost(car, st), finish = finish, has = has, swatches = SWATCHES, prices = PRICE,
		dollars = d and d.dollars or 0,
	}
end

local busy = {}
Action.OnServerInvoke = function(player, kind, which, rgb)
	-- the card opening / closing raises / lowers the car on the lift (runs in the background)
	if kind == "lift" then
		local car = carInBay(player)
		if car and which == true then task.spawn(Lift.up, car)
		elseif car and Lift.holds(car) then task.spawn(Lift.down, car) end
		return { ok = true }
	end
	if busy[player] then return { ok = false, err = "One moment." } end
	busy[player] = true
	local ok, res = pcall(function()
		local d = pdata(player)
		if not d then return { ok = false, err = "Your data isn't loaded yet." } end
		if kind == "state" then return state(player) end
		local car, bay = carInBay(player)
		if not car then return { ok = false, err = "Drive your car into a bay first." } end
		if car:GetAttribute("Wrecked") then return { ok = false, err = "That one's beyond repair." } end
		if kind == "repair" then
			local cost = repairCost(car, VD.state(car))
			if cost <= 0 then return { ok = false, err = "Nothing to fix." } end
			if (d.dollars or 0) < cost then return { ok = false, err = "Not enough cash." } end
			d.dollars -= cost
			if Lift.holds(car) then Lift.work(car, "repair") end
			VD.repair(car)
			pushStats(player, d)
			notify(player, string.format("Repaired. $%d", cost))
			return { ok = true, state = state(player) }
		elseif kind == "paint" then
			if not LOOKS[which] then return { ok = false, err = "?" } end
			if typeof(rgb) ~= "table" then return { ok = false, err = "?" } end
			local c = {}
			for i = 1, 3 do
				local v = tonumber(rgb[i]); if not v or v ~= v then return { ok = false, err = "?" } end
				c[i] = math.clamp(math.floor(v + 0.5), 0, 255)
			end
			if #partsOf(car, which) == 0 then return { ok = false, err = "Not on this car." } end
			local cost = PRICE[which]
			if (d.dollars or 0) < cost then return { ok = false, err = "Not enough cash." } end
			d.dollars -= cost
			if Lift.holds(car) then Lift.work(car, "paint", Color3.fromRGB(c[1], c[2], c[3])) end
			apply(car, which, c)
			d.carPaint = d.carPaint or {}
			local id = carIdOf(car)
			d.carPaint[id] = d.carPaint[id] or {}
			d.carPaint[id][which] = c
			pushStats(player, d)
			notify(player, string.format("Resprayed. $%d", cost))
			return { ok = true, state = state(player) }
		end
		return { ok = false, err = "?" }
	end)
	busy[player] = nil
	if not ok then warn("GarageService:", res); return { ok = false, err = "Something went wrong." } end
	return res
end
Players.PlayerRemoving:Connect(function(p) busy[p] = nil end)

local function hook(pr)
	if not pr:IsA("ProximityPrompt") then return end
	pr.Triggered:Connect(function(player) Open:FireClient(player) end)
end
for _, pr in ipairs(CS:GetTagged("GaragePrompt")) do hook(pr) end
CS:GetInstanceAddedSignal("GaragePrompt"):Connect(hook)
