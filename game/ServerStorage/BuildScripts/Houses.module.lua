-- Houses: the five purchasable homes. Contracts kept for Server/HouseInteractions/HouseDoorAccess/Client:
--   World.Houses.House_N { BuyPoint(Price, HouseId, HouseName), Door(tag HouseDoor, HouseId),
--   Light models (tag Light, Bulb parts), LightSwitch parts (Target attr), Fireplace, Bed/Mattress, Consumable }
-- Rebuild: require(game.ServerStorage.BuildScripts.Houses:Clone())()
local Houses = {}

Houses.LOTS = {
	{ id = 1, name = "Crescent Cottage", price = 15000,   road = "Crescent", s = 120, side = -1, offset = 31 },
	{ id = 2, name = "Brick Townhouse",  price = 40000,   road = "Crescent", s = 42,  side = -1, offset = 31 },
	{ id = 3, name = "Hillside Modern",  price = 120000,  road = "HillRoad", s = 200, side = 1,  offset = 33 },
	{ id = 4, name = "Glass House",      price = 350000,  road = "Crescent", s = 80,  side = 1,  offset = 35 },
	{ id = 5, name = "Summit Estate",    price = 1500000, road = "Crescent", s = 168, side = 1,  offset = 41 },
}

function Houses.build()
	local SS = game:GetService("ServerStorage")
	local B = require(SS.RBXBuilder:Clone())
	local A = require(SS.BuildScripts.Archetypes:Clone())
	local TL = require(SS.BuildScripts.TownLayout:Clone())
	local M, C = B.M, B.C
	local D_ = B.DETAIL
	local world = workspace.World
	local old = world:FindFirstChild("Houses"); if old then old:Destroy() end
	local root = B.folder(world, "Houses")

	------------------------------------------------------------------ kit
	local function lotFrame(L)
		local e = TL.frame(L.road, L.s).Position.Y + 0.2
		return TL.lot(L.road, L.s, L.side, L.offset, e)
	end

	-- gable roof over a W x D box whose wall-top is at y (ridge parallel to the facade)
	local function gableRoof(parent, o, W, D, y, rise, col, mat, overhang)
		overhang = overhang or 1.4
		local halfD = D / 2 + overhang
		local front = B.wedge(parent, "Roof", Vector3.new(W + overhang * 2, rise, halfD), o * CFrame.new(0, y + rise / 2, D / 2 - halfD / 2), col, mat)
		local back = B.wedge(parent, "Roof", Vector3.new(W + overhang * 2, rise, halfD), o * CFrame.new(0, y + rise / 2, D / 2 + halfD / 2) * CFrame.Angles(0, math.pi, 0), col, mat)
		-- gable triangles (wall material is passed by caller via returned function)
		B.part(parent, "Ridge", Vector3.new(W + overhang * 2 + 0.2, 0.5, 0.8), o * CFrame.new(0, y + rise + 0.1, D / 2), col:Lerp(Color3.new(0, 0, 0), 0.25), mat, D_)
		B.part(parent, "Fascia", Vector3.new(W + overhang * 2, 0.6, 0.3), o * CFrame.new(0, y - 0.1, -overhang + 0.15), Color3.fromRGB(220, 218, 210), M.Wood, D_)
		B.part(parent, "Fascia", Vector3.new(W + overhang * 2, 0.6, 0.3), o * CFrame.new(0, y - 0.1, D + overhang - 0.15), Color3.fromRGB(220, 218, 210), M.Wood, D_)
		B.part(parent, "Gutter", Vector3.new(W + overhang * 2, 0.4, 0.5), o * CFrame.new(0, y - 0.35, -overhang - 0.1), Color3.fromRGB(70, 72, 72), M.Metal, D_)
		return front, back
	end
	local function gableEnds(parent, o, W, D, y, rise, col, mat, props)
		for _, sx in ipairs({ -1, 1 }) do
			B.wedge(parent, "Gable", Vector3.new(1, rise, D / 2), o * CFrame.new(sx * (W / 2 - 0.5), y + rise / 2, D / 4), col, mat, props)
			B.wedge(parent, "Gable", Vector3.new(1, rise, D / 2), o * CFrame.new(sx * (W / 2 - 0.5), y + rise / 2, D * 3 / 4) * CFrame.Angles(0, math.pi, 0), col, mat, props)
		end
	end

	-- rectangular storey: four walls with openings; returns nothing. walls = {front=ops, back=ops, left=ops, right=ops}
	local function storey(parent, o, W, D, y, H, col, mat, props, ops, winOpts)
		B.wall(parent, "Wall", o * CFrame.new(0, y, 0.5), W, H, 1, ops.front or {}, col, mat, props)
		B.wall(parent, "Wall", o * CFrame.new(0, y, D - 0.5), W, H, 1, ops.back or {}, col, mat, props)
		B.wall(parent, "Wall", o * CFrame.new(-W / 2 + 0.5, y, D / 2) * CFrame.Angles(0, math.rad(90), 0), D - 2, H, 1, ops.left or {}, col, mat, props)
		B.wall(parent, "Wall", o * CFrame.new(W / 2 - 0.5, y, D / 2) * CFrame.Angles(0, math.rad(90), 0), D - 2, H, 1, ops.right or {}, col, mat, props)
		-- glazing in window openings (doors are flagged with door = true)
		local function glaze(list, wcf)
			for _, op in ipairs(list or {}) do
				if not op.door then
					local w = wcf * CFrame.new(op.x, y + op.y + op.h / 2, 0)
					B.window(parent, w, op.w, op.h, 1, B.merge({ frame = 0.3, frameColor = Color3.fromRGB(226, 224, 216), rows = 2, cols = op.w > 6 and 2 or 1, tint = Color3.fromRGB(70, 84, 92), transparency = 0.45, sill = op.y > 0.5 }, winOpts))
				end
			end
		end
		glaze(ops.front, o * CFrame.new(0, 0, 0.5))
		glaze(ops.back, o * CFrame.new(0, 0, D - 0.5) * CFrame.Angles(0, math.pi, 0))
		glaze(ops.left, o * CFrame.new(-W / 2 + 0.5, 0, D / 2) * CFrame.Angles(0, math.rad(90), 0))
		glaze(ops.right, o * CFrame.new(W / 2 - 0.5, 0, D / 2) * CFrame.Angles(0, math.rad(-90), 0))
	end

	local function lightFixture(parent, name, cf, style)
		local m = B.model(parent, name)
		m:SetAttribute("On", true)
		if style == "pendant" then
			B.part(m, "Cord", Vector3.new(0.06, 2.4, 0.06), cf * CFrame.new(0, 1.2, 0), Color3.fromRGB(14, 14, 14), M.SmoothPlastic, D_)
			B.cyl(m, "Shade", 1.6, 0.8, cf * CFrame.new(0, -0.2, 0), Color3.fromRGB(30, 32, 32), M.Metal, D_)
			local bulb = B.ball(m, "Bulb", 0.6, cf * CFrame.new(0, -0.6, 0), Color3.fromRGB(255, 240, 200), M.Neon, D_)
			B.pointLight(bulb, Color3.fromRGB(255, 206, 150), 0.9, 18)
		elseif style == "lamp" then
			B.cyl(m, "Base", 0.7, 0.2, cf * CFrame.new(0, 0.1, 0), Color3.fromRGB(40, 40, 40), M.Metal, D_)
			B.cyl(m, "Stem", 0.12, 1.4, cf * CFrame.new(0, 0.9, 0), C.brass, M.Metal, D_)
			B.cyl(m, "Shade", 1.1, 0.8, cf * CFrame.new(0, 1.8, 0), Color3.fromRGB(226, 214, 190), M.Fabric, D_)
			local bulb = B.ball(m, "Bulb", 0.35, cf * CFrame.new(0, 1.7, 0), Color3.fromRGB(255, 240, 200), M.Neon, D_)
			B.pointLight(bulb, Color3.fromRGB(255, 200, 140), 0.7, 12)
		else -- flush ceiling light
			local bulb = B.cyl(m, "Bulb", 1.4, 0.25, cf, Color3.fromRGB(255, 240, 200), M.Neon, D_)
			B.pointLight(bulb, Color3.fromRGB(255, 214, 170), 0.8, 20)
		end
		B.tag(m, "Light")
		return m
	end
	local function switch(parent, houseName, target, cf)
		local sw = B.part(parent, "Switch_" .. target, Vector3.new(0.5, 0.8, 0.15), cf, Color3.fromRGB(232, 230, 224), M.SmoothPlastic, D_)
		sw:SetAttribute("House", houseName); sw:SetAttribute("Target", target)
		local pp = B.prompt(sw, "Toggle " .. target, "Switch", 7)
		B.tag(sw, "LightSwitch")
		return sw
	end
	local function sofa(parent, cf, len, col)
		local m = B.model(parent, "Sofa")
		col = col or Color3.fromRGB(70, 70, 74)
		B.part(m, "Base", Vector3.new(len, 1.4, 3), cf * CFrame.new(0, 0.7, 0), col, M.Fabric)
		B.part(m, "Back", Vector3.new(len, 2.2, 0.9), cf * CFrame.new(0, 2.0, 1.05), col, M.Fabric, D_)
		B.part(m, "ArmL", Vector3.new(0.8, 1.9, 3), cf * CFrame.new(-len / 2 + 0.4, 1.15, 0), col, M.Fabric, D_)
		B.part(m, "ArmR", Vector3.new(0.8, 1.9, 3), cf * CFrame.new(len / 2 - 0.4, 1.15, 0), col, M.Fabric, D_)
		for i = 1, math.floor(len / 3) do
			B.part(m, "Cushion", Vector3.new(len / math.floor(len / 3) - 0.3, 0.45, 2.2), cf * CFrame.new(-len / 2 + (i - 0.5) * len / math.floor(len / 3), 1.6, -0.2), col:Lerp(Color3.new(1, 1, 1), 0.05), M.Fabric, D_)
		end
		local seat = Instance.new("Seat"); seat.Name = "SofaSeat"; seat.Anchored = true; seat.Transparency = 1; seat.CanCollide = false
		seat.Size = Vector3.new(len - 2, 0.3, 2); seat.CFrame = cf * CFrame.new(0, 1.7, -0.3) * CFrame.Angles(0, math.pi, 0); seat.Parent = m
		return m
	end
	local function rug(parent, cf, w, d, col) B.part(parent, "Rug", Vector3.new(w, 0.06, d), cf * CFrame.new(0, 0.03, 0), col or Color3.fromRGB(96, 86, 74), M.Fabric, D_) end
	local function coffeeTable(parent, cf)
		B.part(parent, "CoffeeTable", Vector3.new(4, 0.25, 2.2), cf * CFrame.new(0, 1.2, 0), Color3.fromRGB(70, 48, 32), M.Wood)
		for _, sx in ipairs({ -1.7, 1.7 }) do for _, sz in ipairs({ -0.85, 0.85 }) do
			B.part(parent, "Leg", Vector3.new(0.2, 1.1, 0.2), cf * CFrame.new(sx, 0.55, sz), Color3.fromRGB(40, 30, 22), M.Wood, D_)
		end end
		local mug = B.cyl(parent, "Mug", 0.4, 0.5, cf * CFrame.new(0.8, 1.6, 0.2), Color3.fromRGB(230, 228, 220), M.SmoothPlastic, { CanCollide = false })
		mug:SetAttribute("Action", "Drink"); mug:SetAttribute("Prop", "Mug")
		B.tag(mug, "Consumable")
	end
	local function tv(parent, cf, w)
		w = w or 6
		B.part(parent, "TVStand", Vector3.new(w + 1, 1.8, 1.6), cf * CFrame.new(0, 0.9, 0), Color3.fromRGB(34, 30, 28), M.Wood)
		B.part(parent, "TV", Vector3.new(w, w * 0.56, 0.2), cf * CFrame.new(0, 1.8 + w * 0.28 + 0.3, 0.3), Color3.fromRGB(14, 14, 16), M.SmoothPlastic, D_)
	end
	local function kitchen(parent, cf, len, houseName)
		local m = B.model(parent, "Kitchen")
		B.part(m, "Counter", Vector3.new(len, 3.4, 2.4), cf * CFrame.new(0, 1.7, 0), Color3.fromRGB(226, 222, 214), M.Wood)
		B.part(m, "Worktop", Vector3.new(len + 0.2, 0.25, 2.6), cf * CFrame.new(0, 3.5, -0.1), Color3.fromRGB(60, 60, 62), M.Granite, D_)
		B.part(m, "Upper", Vector3.new(len, 2.6, 1.4), cf * CFrame.new(0, 7.6, 0.5), Color3.fromRGB(226, 222, 214), M.Wood, D_)
		B.part(m, "Sink", Vector3.new(2.2, 0.1, 1.6), cf * CFrame.new(-len / 4, 3.6, -0.1), Color3.fromRGB(170, 172, 174), M.Metal, D_)
		B.part(m, "Hob", Vector3.new(2.4, 0.08, 1.8), cf * CFrame.new(len / 4, 3.62, -0.1), Color3.fromRGB(16, 16, 18), M.Glass, D_)
		B.part(m, "Fridge", Vector3.new(2.8, 7, 2.6), cf * CFrame.new(len / 2 + 1.5, 3.5, 0), Color3.fromRGB(196, 198, 200), M.Metal)
		return m
	end
	local function dining(parent, cf)
		B.part(parent, "DiningTable", Vector3.new(6, 0.3, 3.4), cf * CFrame.new(0, 3.0, 0), Color3.fromRGB(86, 60, 40), M.Wood)
		B.part(parent, "TableLegs", Vector3.new(4.6, 2.8, 0.4), cf * CFrame.new(0, 1.45, 0), Color3.fromRGB(60, 42, 30), M.Wood, D_)
		for _, sx in ipairs({ -1.8, 1.8 }) do for _, sz in ipairs({ -2.3, 2.3 }) do
			B.part(parent, "Chair", Vector3.new(1.6, 0.25, 1.6), cf * CFrame.new(sx, 1.9, sz), Color3.fromRGB(70, 50, 34), M.Wood)
			B.part(parent, "ChairBack", Vector3.new(1.6, 2.2, 0.2), cf * CFrame.new(sx, 3.0, sz + (sz > 0 and 0.7 or -0.7)), Color3.fromRGB(70, 50, 34), M.Wood, D_)
		end end
		local plate = B.cyl(parent, "Plate", 1.2, 0.1, cf * CFrame.new(0.8, 3.2, 0), Color3.fromRGB(236, 234, 228), M.SmoothPlastic, { CanCollide = false })
		plate:SetAttribute("Action", "Eat"); plate:SetAttribute("Prop", "Plate")
		B.tag(plate, "Consumable")
	end
	local function bed(parent, cf, double)
		local m = B.model(parent, "Bed")
		local w = double and 6 or 4
		B.part(m, "Frame", Vector3.new(w + 0.4, 1.2, 8.4), cf * CFrame.new(0, 0.6, 0), Color3.fromRGB(56, 40, 30), M.Wood)
		B.part(m, "Headboard", Vector3.new(w + 0.6, 3.6, 0.4), cf * CFrame.new(0, 1.8, 4.1), Color3.fromRGB(56, 40, 30), M.Wood, D_)
		local mat = B.part(m, "Mattress", Vector3.new(w, 1.0, 7.8), cf * CFrame.new(0, 1.7, -0.1), Color3.fromRGB(226, 224, 218), M.Fabric)
		B.part(m, "Duvet", Vector3.new(w + 0.2, 0.3, 5.2), cf * CFrame.new(0, 2.25, -1.3), Color3.fromRGB(70, 78, 90), M.Fabric, D_)
		B.part(m, "Pillow", Vector3.new(w - 1, 0.5, 1.4), cf * CFrame.new(0, 2.4, 3.0), Color3.fromRGB(236, 234, 228), M.Fabric, D_)
		B.tag(m, "Bed")
		return m
	end
	local function fireplace(parent, cf, stone)
		local m = B.model(parent, "Fireplace")
		m:SetAttribute("On", false)
		local col = stone and Color3.fromRGB(120, 116, 108) or Color3.fromRGB(110, 62, 48)
		local mat = stone and M.Cobblestone or M.Brick
		B.part(m, "Surround", Vector3.new(7, 6, 1.6), cf * CFrame.new(0, 3, 0), col, mat)
		B.part(m, "Mantel", Vector3.new(8, 0.5, 2.2), cf * CFrame.new(0, 6.2, -0.2), Color3.fromRGB(60, 42, 30), M.Wood, D_)
		local hearth = B.part(m, "Hearth", Vector3.new(4, 0.4, 2.4), cf * CFrame.new(0, 0.2, -1.6), Color3.fromRGB(50, 48, 46), M.Slate)
		B.part(m, "Firebox", Vector3.new(3.6, 3.2, 0.3), cf * CFrame.new(0, 1.9, -0.6), Color3.fromRGB(16, 14, 12), M.SmoothPlastic, D_)
		for i = -1, 1, 2 do
			B.part(m, "EmberLog", Vector3.new(2.4, 0.4, 0.4), cf * CFrame.new(0, 0.6, -1.0 + i * 0.2) * CFrame.Angles(0, math.rad(i * 12), 0), Color3.fromRGB(60, 40, 28), M.Wood, D_)
		end
		local flame = B.part(m, "FlameEmitter", Vector3.new(2, 0.2, 0.8), cf * CFrame.new(0, 0.8, -1.0), Color3.new(), M.SmoothPlastic, B.merge(D_, { Transparency = 1 }))
		local fire = Instance.new("Fire"); fire.Size = 3; fire.Heat = 4; fire.Color = Color3.fromRGB(255, 140, 50); fire.SecondaryColor = Color3.fromRGB(255, 60, 20); fire.Parent = flame
		B.pointLight(flame, Color3.fromRGB(255, 150, 80), 1.4, 16)
		B.tag(m, "Fireplace")
		return m
	end
	local function stairs(parent, cf, rise, run, width)
		local n = math.ceil(rise / 0.9)
		for i = 1, n do
			local h = rise * i / n
			B.part(parent, "Step", Vector3.new(width, 0.4, run / n + 0.05), cf * CFrame.new(0, h - 0.2, -(i - 0.5) * run / n), Color3.fromRGB(96, 70, 50), M.WoodPlanks)
		end
		B.part(parent, "Stringer", Vector3.new(0.3, rise + 1, run), cf * CFrame.new(width / 2 + 0.15, rise / 2, -run / 2), Color3.fromRGB(226, 224, 216), M.Wood, D_)
	end
	local function frontDoor(parent, o, x, y, z, w, h, houseId, col)
		-- single Part so HouseDoorAccess can swing it (hinge on the -X edge)
		local door = B.part(parent, "Door", Vector3.new(w, h, 0.35), o * CFrame.new(x, y + h / 2, z), col or Color3.fromRGB(40, 50, 46), M.Wood)
		door:SetAttribute("HouseId", houseId)
		B.tag(door, "HouseDoor")
		local knob = B.part(parent, "DoorKnob", Vector3.new(0.25, 0.25, 0.5), o * CFrame.new(x + w / 2 - 0.6, y + h / 2 - 0.3, z - 0.3), C.brass, M.Metal, D_)
		return door
	end
	local function buyPoint(parent, cf, L)
		-- realtor post + sign; BuyPoint carries the purchase contract
		B.part(parent, "SignPost", Vector3.new(0.4, 6, 0.4), cf * CFrame.new(-1.8, 3, 0), Color3.fromRGB(230, 228, 220), M.Wood)
		B.part(parent, "SignArm", Vector3.new(4.4, 0.3, 0.3), cf * CFrame.new(0.2, 5.8, 0), Color3.fromRGB(230, 228, 220), M.Wood, D_)
		local board = B.part(parent, "ForSale", Vector3.new(3.6, 2.2, 0.15), cf * CFrame.new(0.2, 4.4, 0), Color3.fromRGB(34, 36, 38), M.SmoothPlastic)
		B.text(board, Enum.NormalId.Front, "FOR SALE", { font = Enum.Font.GothamBold, color = Color3.fromRGB(226, 220, 204), pps = 60, padding = 0.18 })
		local bp = B.part(parent, "BuyPoint", Vector3.new(3, 4, 3), cf * CFrame.new(0, 2, -1.5), Color3.new(), M.SmoothPlastic, { Transparency = 1, CanCollide = false, CanTouch = false })
		bp:SetAttribute("Price", L.price); bp:SetAttribute("HouseId", L.id); bp:SetAttribute("HouseName", L.name)
		return bp
	end
	local function interiorVolume(parent, o, W, D, H, y)
		local v = B.part(parent, "InteriorVolume", Vector3.new(W - 2, H, D - 2), o * CFrame.new(0, y + H / 2, D / 2), Color3.new(), M.SmoothPlastic, { Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false })
		B.tag(v, "InteriorVolume"); B.tag(v, "SafeZone")
	end
	local function walkway(parent, o, x, z0, z1, w, y)
		B.part(parent, "Walkway", Vector3.new(w, 0.3, math.abs(z1 - z0)), o * CFrame.new(x, y + 0.15, (z0 + z1) / 2), Color3.fromRGB(128, 126, 120), M.Concrete, { MaterialVariant = "", CastShadow = false })
	end
	local function foundation(parent, o, W, D, y, col)
		B.part(parent, "Foundation", Vector3.new(W + 0.6, y + 4, D + 0.6), o * CFrame.new(0, (y - 4) / 2 + 0.0, D / 2), col or Color3.fromRGB(90, 90, 88), M.Concrete)
	end

	------------------------------------------------------------------ designs
	local builders = {}

	-- 1. Crescent Cottage: clapboard, porch, shutters, fireplace
	builders[1] = function(h, L, o)
		local W, D, H = 30, 24, 11
		local FY = 1.6
		local SIDING = Color3.fromRGB(104, 118, 126)
		local TRIM = Color3.fromRGB(226, 224, 216)
		local ext = B.model(h, "Exterior")
		local hz = 12 -- house front set back from the lot front
		local ho = o * CFrame.new(0, 0, hz)
		foundation(ext, ho, W, D, FY)
		B.part(ext, "Floor", Vector3.new(W - 1, 0.2, D - 1), ho * CFrame.new(0, FY + 0.1, D / 2), Color3.fromRGB(110, 80, 56), M.WoodPlanks)
		storey(ext, ho * CFrame.new(0, FY, 0), W, D, 0, H, SIDING, M.WoodPlanks, nil, {
			front = { { x = 0, y = 0, w = 4, h = 8, door = true }, { x = -9, y = 3, w = 4, h = 5 }, { x = 9, y = 3, w = 4, h = 5 } },
			back = { { x = -6, y = 3, w = 4, h = 5 }, { x = 7, y = 3, w = 3, h = 4 } },
			left = { { x = 0, y = 3, w = 4, h = 5 } },
			right = { { x = -4, y = 3, w = 4, h = 5 } },
		})
		gableEnds(ext, ho * CFrame.new(0, FY, 0), W, D, H, 7, SIDING, M.WoodPlanks)
		gableRoof(ext, ho * CFrame.new(0, FY, 0), W, D, H, 7, Color3.fromRGB(52, 54, 58), M.Slate)
		-- corner boards + shutters
		for _, sx in ipairs({ -1, 1 }) do
			B.part(ext, "CornerBoard", Vector3.new(0.6, H, 0.6), ho * CFrame.new(sx * (W / 2 - 0.1), FY + H / 2, 0.1), TRIM, M.Wood, D_)
			for _, wx in ipairs({ -9, 9 }) do
				B.part(ext, "Shutter", Vector3.new(1.6, 5.2, 0.15), ho * CFrame.new(wx + sx * 2.9, FY + 5.5, -0.1), Color3.fromRGB(36, 52, 48), M.Wood, D_)
			end
		end
		-- porch
		B.part(ext, "PorchDeck", Vector3.new(14, 0.4, 6), ho * CFrame.new(0, FY - 0.16, -3), Color3.fromRGB(96, 76, 58), M.WoodPlanks)
		B.part(ext, "PorchStep", Vector3.new(5, 0.8, 1.4), ho * CFrame.new(0, FY / 2 - 0.4, -6.7), Color3.fromRGB(96, 76, 58), M.WoodPlanks)
		B.part(ext, "PorchRoof", Vector3.new(15, 0.4, 7), ho * CFrame.new(0, FY + 9.3, -3) * CFrame.Angles(math.rad(-10), 0, 0), Color3.fromRGB(52, 54, 58), M.Slate)
		for _, px in ipairs({ -6.6, 6.6 }) do
			B.part(ext, "PorchPost", Vector3.new(0.6, 9, 0.6), ho * CFrame.new(px, FY + 4.5, -5.6), TRIM, M.Wood)
			B.part(ext, "PorchRail", Vector3.new(4, 0.3, 0.3), ho * CFrame.new(px * 0.72, FY + 2.8, -5.6), TRIM, M.Wood, D_)
		end
		local porchLight = B.part(ext, "PorchLight", Vector3.new(0.6, 0.9, 0.6), ho * CFrame.new(2.8, FY + 7.4, -0.3), Color3.fromRGB(255, 220, 170), M.Glass, B.merge(D_, { Transparency = 0.2 }))
		B.pointLight(porchLight, Color3.fromRGB(255, 200, 140), 0.8, 14)
		B.tag(porchLight, "NightLight")
		B.part(ext, "Chimney", Vector3.new(3, 9, 3), ho * CFrame.new(W / 2 - 5, FY + H + 4.5, D * 0.75), Color3.fromRGB(110, 62, 48), M.Brick)
		frontDoor(ext, ho, 0, FY, 0.5, 4, 8, L.id, Color3.fromRGB(70, 34, 30))
		walkway(ext, o, 0, -1, hz - 6.5, 4, 0)
		-- interior
		local int = B.model(h, "Interior")
		local F = FY + 0.2
		local function at(x, z, yaw) return ho * CFrame.new(x, F, z) * CFrame.Angles(0, math.rad(yaw or 0), 0) end
		B.part(int, "Partition", Vector3.new(0.5, H, 10), ho * CFrame.new(4, F + H / 2, D - 5.5), Color3.fromRGB(214, 208, 196), M.Plaster)
		rug(int, at(-6, 9), 10, 7)
		sofa(int, at(-6, 12.5, 180), 8, Color3.fromRGB(86, 74, 62))
		coffeeTable(int, at(-6, 8.6))
		fireplace(int, at(-W / 2 + 1.8, 8, 90))
		kitchen(int, at(-8, D - 2.2, 180), 9, h.Name)
		dining(int, at(-4, 16))
		bed(int, at(9.5, D - 6.5, 180), true)
		lightFixture(int, "LivingLight", at(-6, 9) * CFrame.new(0, H - 2.6, 0), "pendant")
		lightFixture(int, "KitchenLight", at(-6, 18) * CFrame.new(0, H - 0.3, 0), "flush")
		lightFixture(int, "BedLamp", at(12.5, D - 2) * CFrame.new(0, 2.4, 0), "lamp")
		B.part(int, "Nightstand", Vector3.new(2, 2.3, 2), at(12.5, D - 2) * CFrame.new(0, 1.15, 0), Color3.fromRGB(56, 40, 30), M.Wood)
		switch(int, h.Name, "LivingLight", at(-2.6, 1.15) * CFrame.new(0, 4.5, 0))
		switch(int, h.Name, "KitchenLight", at(3.2, 13) * CFrame.new(0, 4.5, 0) * CFrame.Angles(0, math.rad(90), 0))
		switch(int, h.Name, "BedLamp", at(4.6, 17) * CFrame.new(0, 4.5, 0) * CFrame.Angles(0, math.rad(-90), 0))
		interiorVolume(int, ho, W, D, H, FY)
		return ho
	end

	-- 2. Brick Townhouse: two storeys, bay window, stair, bedroom upstairs
	builders[2] = function(h, L, o)
		local W, D, H = 26, 28, 11
		local FY = 2.0
		local BRICK = Color3.fromRGB(86, 56, 48)
		local ext = B.model(h, "Exterior")
		local ho = o * CFrame.new(0, 0, 11)
		foundation(ext, ho, W, D, FY, Color3.fromRGB(80, 78, 74))
		B.part(ext, "Floor", Vector3.new(W - 1, 0.2, D - 1), ho * CFrame.new(0, FY + 0.1, D / 2), Color3.fromRGB(100, 72, 50), M.WoodPlanks)
		storey(ext, ho * CFrame.new(0, FY, 0), W, D, 0, H, BRICK, M.Brick, nil, {
			front = { { x = 6, y = 0, w = 4, h = 8.5, door = true }, { x = -5, y = 2.5, w = 8, h = 6 } },
			back = { { x = -5, y = 3, w = 4, h = 5 }, { x = 5, y = 3, w = 4, h = 5 } },
			left = { { x = 4, y = 3, w = 3.5, h = 5 } },
		})
		storey(ext, ho * CFrame.new(0, FY, 0), W, D, H, H, BRICK, M.Brick, nil, {
			front = { { x = -6, y = 2.5, w = 4, h = 6 }, { x = 6, y = 2.5, w = 4, h = 6 } },
			back = { { x = 0, y = 3, w = 5, h = 5 } },
			right = { { x = 0, y = 3, w = 3.5, h = 5 } },
		})
		B.part(ext, "UpperFloor", Vector3.new(W - 2, 0.6, D - 2 - 9), ho * CFrame.new(0, FY + H, D / 2 + 4.5), Color3.fromRGB(96, 70, 50), M.WoodPlanks)
		B.part(ext, "UpperFloorFront", Vector3.new(W - 2 - 5, 0.6, 9), ho * CFrame.new(-2.5, FY + H, 1 + 4.5), Color3.fromRGB(96, 70, 50), M.WoodPlanks)
		B.part(ext, "StringCourse", Vector3.new(W + 0.4, 0.6, 0.4), ho * CFrame.new(0, FY + H, -0.1), Color3.fromRGB(150, 146, 136), M.Limestone, D_)
		gableEnds(ext, ho * CFrame.new(0, FY, 0), W, D, 2 * H, 8, BRICK, M.Brick)
		gableRoof(ext, ho * CFrame.new(0, FY, 0), W, D, 2 * H, 8, Color3.fromRGB(44, 46, 50), M.Slate, 1.0)
		-- bay window box projecting from the ground floor
		B.part(ext, "BayBase", Vector3.new(9, 2.5, 2.4), ho * CFrame.new(-5, FY + 1.25, -1.2), Color3.fromRGB(150, 146, 136), M.Limestone)
		B.part(ext, "BayRoof", Vector3.new(9.6, 0.6, 2.8), ho * CFrame.new(-5, FY + 8.8, -1.2), Color3.fromRGB(44, 46, 50), M.Metal)
		B.window(ext, ho * CFrame.new(-5, FY + 5.5, -2.2), 8, 6, 0.5, { frame = 0.3, frameColor = Color3.fromRGB(226, 224, 216), cols = 3, rows = 2, tint = Color3.fromRGB(70, 84, 92), transparency = 0.45 })
		for _, sx in ipairs({ -1, 1 }) do B.window(ext, ho * CFrame.new(-5 + sx * 4.4, FY + 5.5, -1.2) * CFrame.Angles(0, math.rad(90), 0), 2.0, 6, 0.4, { frame = 0.3, frameColor = Color3.fromRGB(226, 224, 216), tint = Color3.fromRGB(70, 84, 92), transparency = 0.45 }) end
		for i = 0, 2 do B.part(ext, "Stoop", Vector3.new(5, (i + 1) * 0.66, 1.2), ho * CFrame.new(6, (i + 1) * 0.33, -(3 - i) * 1.2 + 0.4), Color3.fromRGB(150, 146, 136), M.Limestone) end
		B.part(ext, "Chimney", Vector3.new(3, 8, 3), ho * CFrame.new(-W / 2 + 2, FY + 2 * H + 6, D / 2), BRICK, M.Brick)
		local lamp = B.part(ext, "DoorLamp", Vector3.new(0.7, 1.1, 0.7), ho * CFrame.new(8.8, FY + 6.8, -0.4), Color3.fromRGB(255, 220, 170), M.Glass, B.merge(D_, { Transparency = 0.2 }))
		B.pointLight(lamp, Color3.fromRGB(255, 200, 140), 0.8, 12); B.tag(lamp, "NightLight")
		frontDoor(ext, ho, 6, FY, 0.5, 4, 8.5, L.id, Color3.fromRGB(26, 40, 36))
		walkway(ext, o, 6, -1, 11 - 3.6, 4, 0)
		-- interior
		local int = B.model(h, "Interior")
		local F = FY + 0.2
		local function at(x, z, yaw, up) return ho * CFrame.new(x, F + (up and H + 0.1 or 0), z) * CFrame.Angles(0, math.rad(yaw or 0), 0) end
		stairs(int, ho * CFrame.new(W / 2 - 3.2, F, 10.5) * CFrame.Angles(0, math.pi, 0), H, 9.5, 3.6)
		rug(int, at(-5, 9), 9, 7, Color3.fromRGB(80, 44, 40))
		sofa(int, at(-5, 13, 180), 8, Color3.fromRGB(46, 58, 54))
		coffeeTable(int, at(-5, 9))
		tv(int, at(-5, 2.2, 0), 5)
		kitchen(int, at(-3, D - 2.2, 180), 10, h.Name)
		dining(int, at(-3, 20))
		bed(int, at(-4, D - 6, 180), true)
		lightFixture(int, "LivingLight", at(-5, 9) * CFrame.new(0, H - 2.6, 0), "pendant")
		lightFixture(int, "DiningLight", at(-3, 20) * CFrame.new(0, H - 2.6, 0), "pendant")
		lightFixture(int, "BedroomLight", at(-4, D - 10, 0, true) * CFrame.new(0, H - 0.6, 0), "flush")
		switch(int, h.Name, "LivingLight", at(3.6, 1.15) * CFrame.new(0, 4.5, 0))
		switch(int, h.Name, "DiningLight", at(-W / 2 + 1.1, 18) * CFrame.new(0, 4.5, 0) * CFrame.Angles(0, math.rad(-90), 0))
		switch(int, h.Name, "BedroomLight", at(W / 2 - 6, 1.6, 0, true) * CFrame.new(0, 4.5, 0))
		interiorVolume(int, ho, W, D, H * 2, FY)
		return ho
	end

	-- 3. Hillside Modern: dark timber + board-formed concrete, flat roof, big glazing
	builders[3] = function(h, L, o)
		local W, D, H = 40, 28, 12
		local FY = 1.0
		local TIMBER = Color3.fromRGB(44, 38, 34)
		local CONC = Color3.fromRGB(124, 124, 120)
		local ext = B.model(h, "Exterior")
		local ho = o * CFrame.new(0, 0, 12)
		foundation(ext, ho, W, D, FY, Color3.fromRGB(70, 70, 68))
		B.part(ext, "Floor", Vector3.new(W - 1, 0.2, D - 1), ho * CFrame.new(0, FY + 0.1, D / 2), Color3.fromRGB(150, 150, 146), M.Concrete, { MaterialVariant = "" })
		local glassOpts = { frame = 0.25, frameColor = Color3.fromRGB(20, 20, 22), cols = 3, rows = 1, tint = Color3.fromRGB(80, 96, 104), transparency = 0.5 }
		storey(ext, ho * CFrame.new(0, FY, 0), W, D, 0, H, TIMBER, M.WoodPlanks, nil, {
			front = { { x = -12, y = 0, w = 4, h = 8.5, door = true }, { x = 4, y = 1, w = 20, h = 9.5 } },
			back = { { x = 0, y = 1, w = 26, h = 9.5 } },
			left = { { x = 0, y = 3, w = 8, h = 5 } },
			right = { { x = 2, y = 1, w = 14, h = 9.5 } },
		}, glassOpts)
		-- concrete upper box cantilevered over the front
		local up = ho * CFrame.new(-4, FY + H, -3)
		B.part(ext, "UpperSlab", Vector3.new(30, 1.0, D + 3), up * CFrame.new(0, 0.5, D / 2 + 1.5), CONC, M.Concrete, { MaterialVariant = "" })
		B.wall(ext, "UpperWall", up * CFrame.new(0, 1, 0.5), 30, 10, 1, { { x = 0, y = 1.5, w = 22, h = 6.5 } }, CONC, M.Concrete, { MaterialVariant = "" })
		B.window(ext, up * CFrame.new(0, 1 + 1.5 + 3.25, 0.5), 22, 6.5, 1, glassOpts)
		B.wall(ext, "UpperWall", up * CFrame.new(0, 1, D + 2.5), 30, 10, 1, {}, CONC, M.Concrete, { MaterialVariant = "" })
		for _, sx in ipairs({ -1, 1 }) do
			B.wall(ext, "UpperWall", up * CFrame.new(sx * 14.5, 1, D / 2 + 1.5) * CFrame.Angles(0, math.rad(90), 0), D + 1, 10, 1, {}, CONC, M.Concrete, { MaterialVariant = "" })
		end
		B.part(ext, "UpperRoof", Vector3.new(31, 0.8, D + 4), up * CFrame.new(0, 11.4, D / 2 + 1.5), Color3.fromRGB(40, 40, 42), M.Concrete)
		B.part(ext, "LowRoof", Vector3.new(W + 1, 0.8, D + 1), ho * CFrame.new(0, FY + H + 0.0, D / 2), Color3.fromRGB(40, 40, 42), M.Concrete)
		B.part(ext, "Canopy", Vector3.new(8, 0.5, 5), ho * CFrame.new(-12, FY + 9.5, -2.2), CONC, M.Concrete)
		for i = 0, 9 do B.part(ext, "FinBatten", Vector3.new(0.3, H, 0.6), ho * CFrame.new(-W / 2 + 1 + i * 0.9, FY + H / 2, -0.25), Color3.fromRGB(58, 48, 40), M.Wood, D_) end
		local strip = B.part(ext, "SoffitLED", Vector3.new(7, 0.1, 0.1), ho * CFrame.new(-12, FY + 9.2, -4.4), Color3.fromRGB(255, 220, 180), M.Neon, D_)
		B.tag(strip, "NightLight")
		frontDoor(ext, ho, -12, FY, 0.5, 4, 8.5, L.id, Color3.fromRGB(20, 20, 22))
		walkway(ext, o, -12, -1, 12 - 0.2, 4, 0)
		-- interior (open plan + upper bedroom reached by a stair)
		local int = B.model(h, "Interior")
		local F = FY + 0.2
		local function at(x, z, yaw, upper) return ho * CFrame.new(x, F + (upper and H + 1.0 or 0), z) * CFrame.Angles(0, math.rad(yaw or 0), 0) end
		rug(int, at(6, 12), 14, 9, Color3.fromRGB(58, 58, 60))
		sofa(int, at(6, 16.5, 180), 12, Color3.fromRGB(150, 146, 136))
		coffeeTable(int, at(6, 11.5))
		tv(int, at(6, D - 1.8, 180), 7)
		kitchen(int, at(-10, D - 2.2, 180), 12, h.Name)
		dining(int, at(-9, 14))
		stairs(int, ho * CFrame.new(W / 2 - 3, F, 12) * CFrame.Angles(0, math.pi, 0), H + 0.8, 10, 3.6)
		bed(int, at(-6, 10, 0, true), true)
		lightFixture(int, "LivingLight", at(6, 12) * CFrame.new(0, H - 0.4, 0), "flush")
		lightFixture(int, "KitchenLight", at(-10, 18) * CFrame.new(0, H - 2.6, 0), "pendant")
		lightFixture(int, "BedLamp", at(-1.5, 13, 0, true) * CFrame.new(0, 2.4, 0), "lamp")
		B.part(int, "Nightstand", Vector3.new(2, 2.3, 2), at(-1.5, 13, 0, true) * CFrame.new(0, 1.15, 0), Color3.fromRGB(30, 30, 32), M.Wood)
		switch(int, h.Name, "LivingLight", at(-9.5, 1.15) * CFrame.new(0, 4.5, 0))
		switch(int, h.Name, "KitchenLight", at(-W / 2 + 1.1, 20) * CFrame.new(0, 4.5, 0) * CFrame.Angles(0, math.rad(-90), 0))
		switch(int, h.Name, "BedLamp", at(-12, 3.5, 0, true) * CFrame.new(0, 4.5, 0) * CFrame.Angles(0, math.rad(-90), 0))
		interiorVolume(int, ho, W, D, H + 12, FY)
		return ho
	end

	-- 4. Glass House: steel + glass pavilion, deck, overhanging roof plate
	builders[4] = function(h, L, o)
		local W, D, H = 44, 30, 12
		local FY = 1.4
		local STEEL = Color3.fromRGB(22, 22, 24)
		local ext = B.model(h, "Exterior")
		local ho = o * CFrame.new(0, 0, 12)
		foundation(ext, ho, W, D, FY, Color3.fromRGB(60, 60, 58))
		B.part(ext, "Floor", Vector3.new(W - 1, 0.2, D - 1), ho * CFrame.new(0, FY + 0.1, D / 2), Color3.fromRGB(178, 176, 170), M.Limestone)
		-- columns + full-height glazing all round, solid core (bath/utility) in the middle
		local function run(x0, z0, x1, z1, n)
			local a, b = Vector3.new(x0, 0, z0), Vector3.new(x1, 0, z1)
			local dir = (b - a).Unit
			local len = (b - a).Magnitude
			for i = 0, n do
				local p = a + dir * (len * i / n)
				B.part(ext, "Column", Vector3.new(0.6, H, 0.6), ho * CFrame.new(p.X, FY + H / 2, p.Z), STEEL, M.Metal)
			end
			for i = 1, n do
				local p = a + dir * (len * (i - 0.5) / n)
				local gcf = ho * CFrame.new(p.X, FY + H / 2, p.Z) * CFrame.Angles(0, math.atan2(-dir.Z, dir.X), 0)
				B.glass(ext, "Glazing", Vector3.new(len / n - 0.6, H - 0.2, 0.3), gcf, Color3.fromRGB(120, 140, 148), 0.6)
			end
		end
		run(-W / 2, 0, -8, 0, 3)
		run(-2, 0, W / 2, 0, 4)
		run(-W / 2, D, W / 2, D, 6)
		run(-W / 2, 0, -W / 2, D, 4)
		run(W / 2, 0, W / 2, D, 4)
		B.part(ext, "DoorHeader", Vector3.new(6, H - 9, 0.6), ho * CFrame.new(-5, FY + 9 + (H - 9) / 2, 0), STEEL, M.Metal)
		B.part(ext, "Core", Vector3.new(10, H, 8), ho * CFrame.new(4, FY + H / 2, D / 2 + 3), Color3.fromRGB(46, 40, 34), M.Wood)
		B.part(ext, "RoofPlate", Vector3.new(W + 10, 1.0, D + 8), ho * CFrame.new(0, FY + H + 0.5, D / 2 - 1), Color3.fromRGB(230, 230, 226), M.SmoothPlastic)
		B.part(ext, "RoofEdge", Vector3.new(W + 10.2, 0.4, D + 8.2), ho * CFrame.new(0, FY + H + 1.1, D / 2 - 1), STEEL, M.Metal, D_)
		B.part(ext, "Deck", Vector3.new(W + 6, 0.4, 7), ho * CFrame.new(0, FY - 0.16, -3.5), Color3.fromRGB(110, 84, 60), M.WoodPlanks)
		for i = 0, 3 do
			local led = B.part(ext, "SoffitDownlight", Vector3.new(0.8, 0.1, 0.8), ho * CFrame.new(-18 + i * 12, FY + H - 0.05, -3), Color3.fromRGB(255, 230, 200), M.Neon, D_)
			B.spotLight(led, Enum.NormalId.Bottom, Color3.fromRGB(255, 214, 170), 0.8, 14, 90, false)
			B.tag(led, "NightLight")
		end
		frontDoor(ext, ho, -5, FY, 0, 6, 9, L.id, Color3.fromRGB(26, 26, 28))
		walkway(ext, o, -5, -1, 12 - 7, 4, 0)
		local int = B.model(h, "Interior")
		local F = FY + 0.2
		local function at(x, z, yaw) return ho * CFrame.new(x, F, z) * CFrame.Angles(0, math.rad(yaw or 0), 0) end
		rug(int, at(-12, 13), 14, 10, Color3.fromRGB(210, 206, 196))
		sofa(int, at(-12, 18, 180), 12, Color3.fromRGB(30, 30, 32))
		sofa(int, at(-20, 12, 90), 7, Color3.fromRGB(30, 30, 32))
		coffeeTable(int, at(-12, 12))
		kitchen(int, at(14, D - 2.2, 180), 12, h.Name)
		dining(int, at(14, 14))
		bed(int, at(-12, D - 5, 180), true)
		fireplace(int, at(4, D / 2 - 1.2, 180), true)
		lightFixture(int, "LivingLight", at(-12, 13) * CFrame.new(0, H - 2.6, 0), "pendant")
		lightFixture(int, "KitchenLight", at(14, 14) * CFrame.new(0, H - 2.6, 0), "pendant")
		lightFixture(int, "BedLamp", at(-17, D - 2) * CFrame.new(0, 2.4, 0), "lamp")
		B.part(int, "Nightstand", Vector3.new(2, 2.3, 2), at(-17, D - 2) * CFrame.new(0, 1.15, 0), Color3.fromRGB(30, 30, 32), M.Wood)
		switch(int, h.Name, "LivingLight", at(-1, D / 2 - 1.1 + 3 - 4) * CFrame.new(0, 4.5, -3.6) * CFrame.Angles(0, math.rad(90), 0))
		switch(int, h.Name, "KitchenLight", at(9.05, D / 2 + 3) * CFrame.new(0, 4.5, 0) * CFrame.Angles(0, math.rad(-90), 0))
		switch(int, h.Name, "BedLamp", at(-1.05, D / 2 + 5) * CFrame.new(0, 4.5, 0) * CFrame.Angles(0, math.rad(90), 0))
		interiorVolume(int, ho, W, D, H, FY)
		return ho
	end

	-- 5. Summit Estate: stone manor, two wings, garage, gate piers
	builders[5] = function(h, L, o)
		local W, D, H = 52, 32, 12
		local FY = 2.4
		local STONE = Color3.fromRGB(122, 118, 110)
		local ext = B.model(h, "Exterior")
		local ho = o * CFrame.new(0, 0, 16)
		foundation(ext, ho, W, D, FY, Color3.fromRGB(86, 84, 80))
		B.part(ext, "Floor", Vector3.new(W - 1, 0.2, D - 1), ho * CFrame.new(0, FY + 0.1, D / 2), Color3.fromRGB(96, 68, 46), M.WoodPlanks)
		local winRow = function(y) local t = {} for _, x in ipairs({ -20, -12, 12, 20 }) do table.insert(t, { x = x, y = y, w = 4, h = 7 }) end return t end
		local gf = winRow(2.5); table.insert(gf, { x = 0, y = 0, w = 6, h = 9.5, door = true })
		storey(ext, ho * CFrame.new(0, FY, 0), W, D, 0, H, STONE, M.Cobblestone, nil, {
			front = gf, back = winRow(2.5), left = { { x = -6, y = 2.5, w = 4, h = 7 }, { x = 6, y = 2.5, w = 4, h = 7 } }, right = { { x = 0, y = 2.5, w = 4, h = 7 } },
		}, { cols = 2, rows = 3 })
		local uf = winRow(2.5); table.insert(uf, { x = 0, y = 2, w = 6, h = 8 })
		storey(ext, ho * CFrame.new(0, FY, 0), W, D, H, H, STONE, M.Cobblestone, nil, { front = uf, back = winRow(2.5) }, { cols = 2, rows = 3 })
		B.part(ext, "UpperFloor", Vector3.new(W - 2, 0.6, D - 12), ho * CFrame.new(0, FY + H, D / 2 + 5), Color3.fromRGB(96, 68, 46), M.WoodPlanks)
		B.part(ext, "UpperFloorFront", Vector3.new(W - 14, 0.6, 10), ho * CFrame.new(-6, FY + H, 6), Color3.fromRGB(96, 68, 46), M.WoodPlanks)
		gableEnds(ext, ho * CFrame.new(0, FY, 0), W, D, 2 * H, 10, STONE, M.Cobblestone)
		gableRoof(ext, ho * CFrame.new(0, FY, 0), W, D, 2 * H, 10, Color3.fromRGB(46, 48, 52), M.Slate, 1.6)
		-- central entrance portico
		for _, px in ipairs({ -4.5, 4.5 }) do
			B.cyl(ext, "PorticoColumn", 1.6, 11, ho * CFrame.new(px, FY + 5.5, -4.5), Color3.fromRGB(200, 196, 186), M.Limestone)
		end
		B.part(ext, "PorticoRoof", Vector3.new(12, 1.2, 6.5), ho * CFrame.new(0, FY + 11.6, -2.6), Color3.fromRGB(200, 196, 186), M.Limestone)
		for i = 0, 3 do B.part(ext, "EntrySteps", Vector3.new(14 - i, (i + 1) * 0.6, 2), ho * CFrame.new(0, (i + 1) * 0.3, -6.5 + i * 1.6), Color3.fromRGB(180, 176, 166), M.Limestone) end
		for _, sx in ipairs({ -1, 1 }) do
			B.part(ext, "Chimney", Vector3.new(3.4, 10, 3.4), ho * CFrame.new(sx * (W / 2 - 4), FY + 2 * H + 6, D / 2), STONE, M.Cobblestone)
			local lamp = B.part(ext, "Sconce", Vector3.new(0.8, 1.3, 0.8), ho * CFrame.new(sx * 4.5, FY + 8, -0.6), Color3.fromRGB(255, 220, 170), M.Glass, B.merge(D_, { Transparency = 0.2 }))
			B.pointLight(lamp, Color3.fromRGB(255, 200, 140), 0.9, 14); B.tag(lamp, "NightLight")
		end
		-- garage wing
		local g = ho * CFrame.new(W / 2 + 12, 0, 6)
		B.part(ext, "GarageFloor", Vector3.new(22, 0.4, 24), g * CFrame.new(0, 0.2, 12), Color3.fromRGB(90, 90, 88), M.Concrete)
		B.wall(ext, "GarageWall", g * CFrame.new(0, 0.4, 0.5), 22, 11, 1, { { x = 0, y = 0, w = 16, h = 8.5 } }, STONE, M.Cobblestone)
		B.part(ext, "GarageDoor", Vector3.new(16, 8.5, 0.3), g * CFrame.new(0, 0.4 + 4.25, 0.8), Color3.fromRGB(40, 42, 44), M.Metal)
		for k = 1, 5 do B.part(ext, "GarageGroove", Vector3.new(16, 0.12, 0.1), g * CFrame.new(0, 0.4 + k * 1.4, 0.6), Color3.fromRGB(26, 26, 28), M.Metal, D_) end
		B.wall(ext, "GarageWall", g * CFrame.new(0, 0.4, 23.5), 22, 11, 1, {}, STONE, M.Cobblestone)
		B.wall(ext, "GarageWall", g * CFrame.new(10.5, 0.4, 12) * CFrame.Angles(0, math.rad(90), 0), 22, 11, 1, {}, STONE, M.Cobblestone)
		B.part(ext, "GarageRoof", Vector3.new(24, 0.8, 26), g * CFrame.new(0, 11.8, 12), Color3.fromRGB(46, 48, 52), M.Slate)
		-- gate piers at the lot front
		for _, sx in ipairs({ -1, 1 }) do
			B.part(ext, "GatePier", Vector3.new(3, 8, 3), o * CFrame.new(sx * 9, 4, 0), STONE, M.Cobblestone)
			B.part(ext, "PierCap", Vector3.new(3.6, 0.6, 3.6), o * CFrame.new(sx * 9, 8.3, 0), Color3.fromRGB(180, 176, 166), M.Limestone, D_)
			local globe = B.ball(ext, "PierLamp", 1.4, o * CFrame.new(sx * 9, 9.4, 0), Color3.fromRGB(255, 224, 180), M.Glass, B.merge(D_, { Transparency = 0.2 }))
			B.pointLight(globe, Color3.fromRGB(255, 200, 140), 0.9, 16); B.tag(globe, "NightLight")
		end
		B.part(ext, "Drive", Vector3.new(14, 0.3, 16), o * CFrame.new(0, 0.15, 8), Color3.fromRGB(116, 112, 104), M.Pebble, { CastShadow = false })
		frontDoor(ext, ho, 0, FY, 0.5, 6, 9.5, L.id, Color3.fromRGB(46, 30, 22))
		-- interior
		local int = B.model(h, "Interior")
		local F = FY + 0.2
		local function at(x, z, yaw, upper) return ho * CFrame.new(x, F + (upper and H + 0.3 or 0), z) * CFrame.Angles(0, math.rad(yaw or 0), 0) end
		rug(int, at(-14, 14), 16, 12, Color3.fromRGB(96, 40, 36))
		sofa(int, at(-14, 20, 180), 12, Color3.fromRGB(60, 40, 32))
		sofa(int, at(-14, 8, 0), 12, Color3.fromRGB(60, 40, 32))
		coffeeTable(int, at(-14, 14))
		fireplace(int, at(-W / 2 + 1.8, 14, 90), true)
		kitchen(int, at(14, D - 2.2, 180), 14, h.Name)
		dining(int, at(14, 14))
		stairs(int, ho * CFrame.new(W / 2 - 3.5, F, 22) * CFrame.Angles(0, math.pi, 0), H + 0.3, 11, 4)
		bed(int, at(-12, D - 6, 180, true), true)
		lightFixture(int, "LivingLight", at(-14, 14) * CFrame.new(0, H - 2.8, 0), "pendant")
		lightFixture(int, "DiningLight", at(14, 14) * CFrame.new(0, H - 2.8, 0), "pendant")
		lightFixture(int, "HallLight", at(0, 6) * CFrame.new(0, H - 2.8, 0), "pendant")
		lightFixture(int, "BedroomLight", at(-12, D - 14, 0, true) * CFrame.new(0, H - 0.6, 0), "flush")
		switch(int, h.Name, "HallLight", at(4.2, 1.15) * CFrame.new(0, 4.5, 0))
		switch(int, h.Name, "LivingLight", at(-4.2, 1.15) * CFrame.new(0, 4.5, 0))
		switch(int, h.Name, "DiningLight", at(W / 2 - 1.1, 8) * CFrame.new(0, 4.5, 0) * CFrame.Angles(0, math.rad(90), 0))
		switch(int, h.Name, "BedroomLight", at(-W / 2 + 1.1, 18, 0, true) * CFrame.new(0, 4.5, 0) * CFrame.Angles(0, math.rad(-90), 0))
		interiorVolume(int, ho, W, D, H * 2, FY)
		return ho
	end

	------------------------------------------------------------------ build all
	for _, L in ipairs(Houses.LOTS) do
		local h = B.model(root, "House_" .. L.id)
		local o = lotFrame(L)
		builders[L.id](h, L, o)
		-- buy point / realtor sign by the road, a little to the side of the walkway
		buyPoint(h, o * CFrame.new(-8, 0, 2), L)
		-- mailbox
		B.part(h, "MailPost", Vector3.new(0.4, 3.6, 0.4), o * CFrame.new(7, 1.8, 1), Color3.fromRGB(40, 40, 40), M.Wood)
		B.part(h, "Mailbox", Vector3.new(1.0, 1.0, 1.8), o * CFrame.new(7, 4.0, 1), Color3.fromRGB(34, 36, 36), M.Metal, D_)
	end
	return root
end

return Houses
