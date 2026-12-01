-- Vehicles: assembles car templates (ServerStorage.Vehicles[carId]) on the CarSim rig from the Blender meshes
-- (ServerStorage.VehicleMeshes.<Model>: Body, WheelF/R, CaliperF/R, Steering; made by rbxfun-assets/blender/<model>.py: strada, gt, toro).
-- Mount points come from the exported rig json (studs, Roblox axes, ground at y = 0, front = -Z).
-- Rebuild: require(game.ServerStorage.BuildScripts.Vehicles:Clone()).buildAll()
local SS = game:GetService("ServerStorage")
local RS = game:GetService("ReplicatedStorage")
local CS = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")
local M = {}

M.RIGS = { R34 = HttpService:JSONDecode([=[{"scale":1.65,"stud_m":0.21212121212121213,"hubs":{"FL":[-3.3801,1.6359,-6.5387],"FR":[3.3801,1.6359,-6.5387],"RL":[-3.3801,1.6359,6.1003],"RR":[3.3801,1.6359,6.1003]},"tyre_radius":{"F":1.6359,"R":1.6359},"steering":{"centre":[1.5136,3.6589,-1.4536],"axis":[0.0024,-0.1666,-0.986],"rim":0.9142},"eye":[1.5178,4.8267,0.3849],"seats":{"driver":[1.5178,1.3381,0.4792],"passenger":[-1.5178,1.3381,0.4792]},"doors":{"L":[-4.7614,2.3571,-0.4714],"R":[4.7614,2.3571,-0.4714]},"exits":{"L":[-7.0243,2.8286,-0.4714],"R":[7.0243,2.8286,-0.4714]},"gauges":{"centre":[1.5321,4.0228,-2.5138],"size":[1.8857,0.5304],"tilt":19},"screen":{"centre":[-0.0943,3.5404,-2.0554],"size":[0.9429,0.2923],"tilt":27},"headlights":[[-2.9229,2.9229,-9.6643],[2.9229,2.9229,-9.6643]],"taillights":[[-3.1114,4.0071,10.3714],[3.1114,4.0071,10.3714]],"exhaust":[-1.98,1.5086,10.8429],"fuelcap":[-4.1014,4.2429,6.6],"hull":{"min":[-4.0543,0.7071,-10.6071],"max":[4.0543,3.7714,10.7486]},"cabin":{"min":[-3.3,3.7714,-4.0071],"max":[3.3,6.1286,6.1286]},"length_studs":21.686,"bbox":{"Body":[-0.0067,3.4199,0.0638],"Body2":[-0.0067,3.4797,-0.0044],"Body3":[-0.0067,3.6444,0.2139],"Cabin":[-0.0008,3.4651,1.4761],"Plate":[-0.0,2.64,10.5657],"WheelF":[0.0283,0.0037,0.0021],"WheelR":[0.0613,0.0061,-0.0021],"CaliperF":[0.1232,0.3127,-0.6605],"CaliperR":[0.2457,-0.0397,-0.8074],"Steering":[0.0042,0.0773,-0.1688]}}]=]),
	Strada = HttpService:JSONDecode([=[{"scale":1.65,"stud_m":0.21212121212121213,"hubs":{"FL":[-3.3849,1.4944,-6.0461],"FR":[3.3849,1.4944,-6.0461],"RL":[-3.4037,1.4944,6.0461],"RR":[3.4037,1.4944,6.0461]},"tyre_radius":{"F":1.4944,"R":1.4944},"steering":{"centre":[-1.6971,3.7714,-1.6971],"axis":[0,-0.3746,-0.9272]},"eye":[-1.6971,5.4214,0.7543],"seats":{"driver":[-1.6971,1.98,0.9429],"passenger":[1.6971,1.98,0.9429]},"doors":{"L":[-5.1857,2.3571,-0.4714],"R":[5.1857,2.3571,-0.4714]},"exits":{"L":[-7.3071,2.8286,-0.4714],"R":[7.3071,2.8286,-0.4714]},"gauges":{"centre":[-1.6971,3.7714,-2.7045],"size":[1.6971,0.3536]},"screen":{"centre":[-0.1414,3.1774,-2.1157],"size":[0.3564,0.0754]},"headlights":[[-2.3571,2.8521,-9.9943],[2.3571,2.8521,-9.9943]],"taillights":[[-2.8286,3.7243,10.0414],[2.8286,3.7243,10.0414]],"exhaust":[-2.2629,0.99,10.6071],"fuelcap":[4.0543,3.7714,7.0714],"hull":{"min":[-3.9129,0.8014,-10.2771],"max":[3.9129,4.0543,10.2771]},"cabin":{"min":[-3.3,4.0543,-3.96],"max":[3.3,6.27,6.8357]},"length_studs":20.931}]=]), Kaze = HttpService:JSONDecode([=[{"scale":1.65,"stud_m":0.21212121212121213,"hubs":{"FL":[-3.7007,1.518,-6.1875],"FR":[3.7007,1.518,-6.1875],"RL":[-3.7243,1.518,6.1875],"RR":[3.7243,1.518,6.1875]},"tyre_radius":{"F":1.518,"R":1.518},"steering":{"centre":[-1.7914,3.9129,-1.6029],"axis":[0,-0.3907,-0.9205]},"eye":[-1.7914,5.5157,1.1314],"seats":{"driver":[-1.7914,2.1214,1.2257],"passenger":[1.7914,2.1214,1.2257]},"doors":{"L":[-5.4214,2.5929,-1.1786],"R":[5.4214,2.5929,-1.1786]},"exits":{"L":[-7.6371,3.0643,-1.1786],"R":[7.6371,3.0643,-1.1786]},"gauges":{"centre":[-1.7914,3.7714,-2.6202],"size":[1.6971,0.3536]},"screen":{"centre":[-0.0943,3.3,-2.035],"size":[0.594,0.3677]},"headlights":[[-3.1114,2.9229,-10.2771],[3.1114,2.9229,-10.2771]],"taillights":[[-3.0171,4.1014,10.6071],[3.0171,4.1014,10.6071]],"exhaust":[1.8386,0.825,10.7486],"fuelcap":[4.3843,4.0543,7.8257],"hull":{"min":[-4.2429,0.7543,-10.7014],"max":[4.2429,4.2429,10.5129]},"cabin":{"min":[-3.6771,4.2429,-3.8657],"max":[3.6771,6.6,7.4486]},"length_studs":21.591}]=]), Toro = HttpService:JSONDecode([=[{"hubs":{"FL":[-3.5629,1.3879,-5.5929],"FR":[3.5629,1.3879,-5.5929],"RL":[-3.48,1.4707,5.5929],"RR":[3.48,1.4707,5.5929]},"steering":{"centre":[-1.5329,2.7343,-1.6571],"axis":[0,-0.4067,-0.9135]},"eye":[-1.5329,4.0807,-0.0829],"seats":{"driver":[-1.5329,1.2843,0.2486],"passenger":[1.5329,1.2843,0.2486]},"doors":{"L":[-5.1786,1.8643,-0.6214],"R":[5.1786,1.8643,-0.6214]},"exits":{"L":[-7.25,2.4857,-0.6214],"R":[7.25,2.4857,-0.6214]},"gauges":{"centre":[-1.5329,3.2521,-1.8974],"size":[1.2429,0.2486]},"headlights":[[-3.1486,2.4857,-9.1971],[3.1486,2.4857,-9.1971]],"taillights":[[-3.1071,3.3143,9.8186],[3.1071,3.3143,9.8186]],"exhaust":[0,1.7814,9.9014],"fuelcap":[3.8529,3.8529,6.4214],"hull":{"min":[-3.8114,0.58,-9.5286],"max":[3.8114,2.9829,9.5286]},"cabin":{"min":[-2.9829,2.9829,-3.5214],"max":[2.9829,4.5571,2.4857]}}]=]),
	GT = HttpService:JSONDecode([=[{"scale":1.65,"fuelcap":[-4.3843,3.6536,7.6843],"doors":{"R":[5.28,2.3571,-0.4714],"L":[-5.28,2.3571,-0.4714]},"tyre_radius":{"R":1.4987,"F":1.5163},"hubs":{"RR":[3.6064,1.4987,5.7986],"RL":[-3.6064,1.4987,5.7986],"FR":[3.5829,1.5163,-6.2229],"FL":[-3.5829,1.5163,-6.2229]},"cabin":{"min":[-3.3,3.7714,-3.6771],"max":[3.3,5.8457,6.6]},"exhaust":[2.4514,1.2351,10.5364],"stud_m":0.21212121212121214,"taillights":[[-2.6871,3.2529,10.7014],[2.6871,3.2529,10.7014]],"seats":{"passenger":[1.7443,1.7443,0.38429999999999989],"driver":[-1.7443,1.7443,0.38429999999999989]},"steering":{"centre":[-1.7443,3.4886,-1.5557],"axis":[0,-0.4067,-0.9135]},"length_studs":21.332,"hull":{"min":[-4.0543,0.8014,-10.56],"max":[4.0543,3.7714,10.4657]},"screen":{"centre":[-0.1414,3.1727,-1.9583],"size":[0.3564,0.1509]},"eye":[-1.7443,5.0443,0.4785999999999999],"headlights":[[-2.9229,2.9229,-10.23],[2.9229,2.9229,-10.23]],"gauges":{"centre":[-1.7443,3.5829,-2.5221],"size":[1.6971,0.3536]},"exits":{"R":[7.5429,2.8286,-0.4714],"L":[-7.5429,2.8286,-0.4714]}}]=]), Toro9 = HttpService:JSONDecode([=[{"scale":1.65,"stud_m":0.21212121212121213,"hubs":{"FL":[-3.67,1.6445,-5.905],"FR":[3.67,1.6445,-5.905],"RL":[-3.6996,1.6665,5.6508],"RR":[3.6996,1.6665,5.6508]},"tyre_radius":{"F":1.5848,"R":1.6665},"steering":{"centre":[-1.602,3.8125,-1.19],"axis":[-0.0001,-0.2581,-0.9661],"rim":0.8795},"eye":[-1.6029,5.0,0.66],"seats":{"driver":[-1.6029,1.4143,0.7543],"passenger":[1.6029,1.4143,0.7543]},"doors":{"L":[-5.28,2.3571,-0.4714],"R":[5.28,2.3571,-0.4714]},"exits":{"L":[-7.5429,2.8286,-0.4714],"R":[7.5429,2.8286,-0.4714]},"gauges":{"centre":[-1.6029,4.1721,-2.2157],"size":[1.4143,0.3536]},"screen":{"centre":[0,3.8657,-2.1309],"size":[1.1314,0.4714]},"headlights":[[-2.97,3.3,-8.7686],[2.97,3.3,-8.7686]],"taillights":[[-2.8286,3.6771,10.1829],[2.8286,3.6771,10.1829]],"exhaust":[2.2629,1.4614,10.6071],"fuelcap":[4.1486,3.7714,-4.4314],"hull":{"min":[-4.0543,0.7071,-10.3714],"max":[4.0543,3.6771,10.3714]},"cabin":{"min":[-3.1114,3.7714,-3.5357],"max":[3.1114,5.6571,6.1286]},"length_studs":21.376}]=]), M4 = HttpService:JSONDecode([=[{"scale":1.65,"stud_m":0.21212121212121213,"hubs":{"FL":[-3.7243,1.6029,-7.2129],"FR":[3.7243,1.6029,-7.2129],"RL":[-3.7149,1.6123,6.237],"RR":[3.7149,1.6123,6.237]},"tyre_radius":{"F":1.6029,"R":1.6029},"steering":{"centre":[-1.8567,4.0308,-1.8024],"axis":[0.0135,-0.4568,-0.8895],"rim":0.6881},"eye":[-1.8527,4.8353,0.0362],"seats":{"driver":[-1.8527,1.3467,0.1305],"passenger":[1.8527,1.3467,0.1305]},"doors":{"L":[-5.28,2.3571,-0.2357],"R":[5.28,2.3571,-0.2357]},"exits":{"L":[-7.5429,2.8286,-0.2357],"R":[7.5429,2.8286,-0.2357]},"gauges":{"centre":[-1.8527,4.3843,-2.9229],"size":[1.4143,0.4714]},"screen":{"centre":[-0.0943,4.2429,-2.9229],"size":[1.2257,0.4714]},"headlights":[[-3.0643,3.2057,-9.5229],[3.0643,3.2057,-9.5229]],"taillights":[[-2.9229,4.0543,10.4657],[2.9229,4.0543,10.4657]],"exhaust":[2.3571,1.4143,10.9371],"fuelcap":[4.1957,4.3371,6.8357],"hull":{"min":[-4.1486,0.7071,-10.6071],"max":[4.1486,3.7714,10.8429]},"cabin":{"min":[-3.3,3.8657,-3.7714],"max":[3.3,6.1286,5.6571]},"length_studs":22.6,"bbox":{"Body":[-0.0,3.8252,0.0152],"Body2":[-0.0,3.6945,-0.011],"Body3":[0.0059,3.5988,-0.0281],"Body4":[0.0001,3.6253,0.0165],"Body5":[-0.0009,3.6722,0.0198],"Body6":[-0.0014,3.4805,-0.0244],"Cabin":[-0.0,3.6613,-0.9917],"Plate":[-0.0,2.968,-0.2996],"WheelF":[0.0065,-0.0007,0.0011],"WheelR":[-0.0002,-0.0015,0.0019],"CaliperF":[0.0017,-0.0314,-0.7062],"CaliperR":[0.0099,-0.0091,-0.7738],"Steering":[-0.0138,-0.1216,-0.1635]}}]=]) }   -- GT: rbxfun-assets/blender/gt.py; Toro9: p911_conv.py; M4: m4_conv.py

local function v3(t) return Vector3.new(t[1], t[2], t[3]) end

-- PBR maps (tiny solid-colour images, rbxfun-assets/pbr.mjs) so paint and metal reflect the sky like the real thing
local IMG = function(id) return "rbxassetid://" .. id end
M.PBR = {
	paint = { giallo = IMG(130731456463042), nero = IMG(96768418782616), oro = IMG(75076345023973),
		graphite = IMG(111972491531097), midnight = IMG(123363254758775), rosso = IMG(93656298955721), argento = IMG(113523913728219) },
	white = IMG(93926326014309), metalPaint = IMG(98829919848777), roughPaint = IMG(104251661846232),
	metalFull = IMG(108062773056927), roughRim = IMG(93177274315195), roughChrome = IMG(119449038851540),
}
local function pbr(p, color, metal, rough)
	local sa = p:FindFirstChildOfClass("SurfaceAppearance") or Instance.new("SurfaceAppearance")
	sa.ColorMap = color; sa.MetalnessMap = metal; sa.RoughnessMap = rough
	sa.Parent = p
end
-- baked cabin atlases per body: { colour x AO, normal, roughness }
M.TEX = {
	Kaze = {
		CabinDash = { 78935729588272, 105287040849968, 101284425576334 },
		CabinDoorL = { 91223422680091, 120658296198051, 103504340600347 },
		CabinDoorR = { 135795279252127, 117888783361972, 110596883891090 },
		CabinRoof = { 99033798288054, 108172436303773, 123876284652491 },
		CabinSeatL = { 77389730219226, 126457252168538, 106872905736445 },
		CabinSeatR = { 126609665939764, 136334457735734, 139072071460339 },
	},
	Strada = {
		CabinDash = { 102420117409710, 76779365878647, 101225674618615 },
		CabinDoorL = { 71092593181817, 116668000091745, 121195985782749 },
		CabinDoorR = { 119508400901943, 136054229493936, 78621614261740 },
		CabinRoof = { 99863071434747, 71596014751570, 91460611239860 },
		CabinSeatL = { 140252310087600, 71928615846280, 83944727246740 },
		CabinSeatR = { 120925902051386, 125445032029286, 101146699804874 },
	},
	GT = {
		CabinDash = { 85020810778815, 118913266817985, 117848144073611 },
		CabinDoors = { 120932970976789, 93592455868035, 95926058410612 },
		CabinRoof = { 85233066913327, 94796000967095, 125339802216558 },
		CabinSeatL = { 70565544636751, 80952539735357, 81333960771106 },
		CabinSeatR = { 133794290291067, 108041463933116, 114331917526527 },
	},
}
local function baked(p, ids)
	local sa = p:FindFirstChildOfClass("SurfaceAppearance") or Instance.new("SurfaceAppearance")
	sa.ColorMap = IMG(ids[1]); sa.NormalMap = IMG(ids[2]); sa.RoughnessMap = IMG(ids[3])
	sa.Parent = p
end
local function weld(a, b) local w = Instance.new("WeldConstraint"); w.Part0 = a; w.Part1 = b; w.Parent = b end
local LOOSE = { CanCollide = false, CanQuery = false, CanTouch = false, Massless = true, Anchored = false }
local function set(p, props) for k, v in pairs(props) do p[k] = v end return p end
local function part(parent, name, size, cf, props)
	local p = Instance.new("Part"); p.Name = name; p.Size = size; p.CFrame = cf; p.TopSurface = Enum.SurfaceType.Smooth; p.BottomSurface = Enum.SurfaceType.Smooth
	set(p, props or {}); p.Parent = parent; return p
end

-- how each Blender material group looks in Roblox
local function finish(p, item)
	local n = p.Name
	local paint = item.paint or Color3.fromRGB(200, 150, 20)
	local lk = p:GetAttribute("Look")
	if lk then
		if p:IsA("MeshPart") then p.RenderFidelity = Enum.RenderFidelity.Precise end   -- query shape comes from the template
		p.CanQuery = true   -- bullets hit the real bodywork, tyres and glass (VehicleDamage)
		local sa = p:FindFirstChildOfClass("SurfaceAppearance")
		if sa and lk == "Paint" then sa.Color = paint end
		if sa and lk == "Caliper" then sa.Color = item.caliper or Color3.fromRGB(170, 20, 18) end
		if sa and lk == "Rim" and item.rim then sa.Color = item.rim end
		return
	end
	local looks = {
		Paint = { Color = paint, Material = item.paintMaterial or Enum.Material.SmoothPlastic, Reflectance = item.reflectance or 0.14 },
		SteeringPaint = { Color = paint, Material = Enum.Material.SmoothPlastic },
		Glass = { Color = Color3.fromRGB(18, 22, 26), Material = Enum.Material.Glass, Transparency = 0.35, Reflectance = 0.1 },
		Mirror = { Color = Color3.fromRGB(52, 56, 60), Material = Enum.Material.SmoothPlastic, Reflectance = 0.85 },
		Trim = { Color = Color3.fromRGB(12, 12, 13), Material = Enum.Material.SmoothPlastic, Reflectance = 0.06 },
		Carbon = { Color = Color3.fromRGB(24, 24, 26), Material = Enum.Material.SmoothPlastic },
		SteeringCarbon = { Color = Color3.fromRGB(24, 24, 26), Material = Enum.Material.SmoothPlastic },
		Under = { Color = Color3.fromRGB(10, 10, 10), Material = Enum.Material.SmoothPlastic },
		Interior = { Color = Color3.fromRGB(28, 26, 25), Material = Enum.Material.Fabric },
		SteeringHub = { Color = Color3.fromRGB(28, 26, 25), Material = Enum.Material.SmoothPlastic },
		Leather = { Color = item.leather or Color3.fromRGB(38, 27, 22), Material = Enum.Material.Leather },
		Steering = { Color = Color3.fromRGB(34, 26, 22), Material = Enum.Material.Leather },
		Lens = { Color = Color3.fromRGB(210, 214, 220), Material = Enum.Material.Glass, Transparency = 0.72 },
		DRL = { Color = Color3.fromRGB(255, 246, 232), Material = Enum.Material.Neon },
		Tail = { Color = Color3.fromRGB(90, 14, 14), Material = Enum.Material.Glass },
		Metal = { Color = Color3.fromRGB(150, 152, 156), Material = Enum.Material.Metal },
		Chrome = { Color = Color3.fromRGB(222, 224, 228), Material = Enum.Material.Metal, Reflectance = 0.3 },
		Rubber = { Color = Color3.fromRGB(16, 16, 17), Material = Enum.Material.Rubber },
		Amber = { Color = Color3.fromRGB(230, 120, 20), Material = Enum.Material.Glass, Transparency = 0.1 },
		SteeringMetal = { Color = Color3.fromRGB(150, 152, 156), Material = Enum.Material.Metal },
		-- cabin kit (rbxfun-assets/blender/cabin.py)
		Alcantara = { Color = Color3.fromRGB(30, 30, 32), Material = Enum.Material.Fabric },
		Stitch = { Color = Color3.fromRGB(150, 140, 128), Material = Enum.Material.SmoothPlastic },
		SteeringStitch = { Color = Color3.fromRGB(150, 140, 128), Material = Enum.Material.SmoothPlastic },
		Button = { Color = Color3.fromRGB(16, 16, 18), Material = Enum.Material.SmoothPlastic, Reflectance = 0.04 },
		SteeringButton = { Color = Color3.fromRGB(16, 16, 18), Material = Enum.Material.SmoothPlastic, Reflectance = 0.04 },
		SteeringBadge = { Color = Color3.fromRGB(222, 224, 228), Material = Enum.Material.Metal, Reflectance = 0.3 },
		SteeringMark = { Color = item.wheelMark or Color3.fromRGB(196, 36, 30), Material = Enum.Material.SmoothPlastic },
		Carpet = { Color = Color3.fromRGB(18, 18, 19), Material = Enum.Material.Fabric },
		Lining = { Color = Color3.fromRGB(28, 26, 25), Material = Enum.Material.Fabric },
		Glow = { Color = item.ambient or Color3.fromRGB(40, 110, 255), Material = Enum.Material.Neon, Transparency = 0.25 },
		Screen = { Color = Color3.fromRGB(6, 7, 9), Material = Enum.Material.Glass, Reflectance = 0.15 },
		Plate = { Color = Color3.fromRGB(226, 226, 220), Material = Enum.Material.SmoothPlastic },
		Reverse = { Color = Color3.fromRGB(220, 222, 228), Material = Enum.Material.Glass, Transparency = 0.15 },
	}
	local key = n:gsub("^Wheel[FR]_", "")
	local wheelLooks = {
		Tire = { Color = Color3.fromRGB(24, 24, 26), Material = Enum.Material.Rubber },
		Rim = { Color = item.rim or Color3.fromRGB(140, 142, 146), Material = Enum.Material.Metal, Reflectance = 0.08 },
		Disc = { Color = Color3.fromRGB(105, 105, 108), Material = Enum.Material.Metal },
		Lip = { Color = Color3.fromRGB(222, 224, 228), Material = Enum.Material.Metal, Reflectance = 0.25 },
		RimDark = { Color = Color3.fromRGB(14, 14, 15), Material = Enum.Material.Metal },
	}
	if p:IsA("MeshPart") then p.RenderFidelity = Enum.RenderFidelity.Precise; p.CollisionFidelity = Enum.CollisionFidelity.Box end
	local look = looks[n] or wheelLooks[key]
	if n:find("^Caliper") then look = { Color = item.caliper or Color3.fromRGB(20, 20, 22), Material = Enum.Material.SmoothPlastic } end
	if look then set(p, look) end
	local bakedIds = M.TEX[item.body or ""] and M.TEX[item.body or ""][n]
	if bakedIds then set(p, { Color = Color3.new(1, 1, 1), Material = Enum.Material.SmoothPlastic }); baked(p, bakedIds) end
	if n == "Paint" or n == "SteeringPaint" then
		pbr(p, M.PBR.paint[item.finish or "giallo"] or M.PBR.paint.giallo, M.PBR.metalPaint, M.PBR.roughPaint)
	elseif key == "Rim" then
		pbr(p, M.PBR.white, M.PBR.metalFull, M.PBR.roughRim)
		if item.rim then p:FindFirstChildOfClass("SurfaceAppearance").Color = item.rim end   -- tinted wheels (e.g. bronze)
	elseif n == "Chrome" or key == "Lip" then
		pbr(p, M.PBR.white, M.PBR.metalFull, M.PBR.roughChrome)
	end
end

function M.fromRig(item, meshes, rig)
	local car = Instance.new("Model"); car.Name = item.id
	local hmin, hmax = v3(rig.hull.min), v3(rig.hull.max)
	local chassis = part(car, "Chassis", hmax - hmin, CFrame.new((hmin + hmax) / 2), {
		Transparency = 1, CanCollide = true, Anchored = false, CastShadow = false,
		CustomPhysicalProperties = PhysicalProperties.new(8, 0.3, 0, 100, 1) })   -- heavy: players can't shove a parked car (CarSim scales its forces by mass)
	car.PrimaryPart = chassis
	chassis.CanQuery = false   -- bullets and rays pass the invisible hull and hit the real bodywork
	local function att(n, pos)
		local a = Instance.new("Attachment"); a.Name = n; a.Position = pos - chassis.Position; a.Parent = chassis; return a
	end
	local cmin, cmax = v3(rig.cabin.min), v3(rig.cabin.max)
	local cabin = part(car, "CabinHull", cmax - cmin, CFrame.new((cmin + cmax) / 2), {
		Transparency = 1, CanCollide = true, Anchored = false, CastShadow = false, Massless = true,
		CustomPhysicalProperties = PhysicalProperties.new(0.1, 0.05, 0, 100, 1) })
	cabin.CanQuery = false
	weld(chassis, cabin)
	local sa = att("SimAttach", chassis.Position)
	local vf = Instance.new("VectorForce"); vf.Name = "SimForce"; vf.Attachment0 = sa; vf.RelativeTo = Enum.ActuatorRelativeTo.World
	vf.ApplyAtCenterOfMass = true; vf.Force = Vector3.zero; vf.Parent = chassis
	local tq = Instance.new("Torque"); tq.Name = "SimTorque"; tq.Attachment0 = sa; tq.RelativeTo = Enum.ActuatorRelativeTo.World; tq.Torque = Vector3.zero; tq.Parent = chassis
	-- body shell (all visual, welded)
	for _, src in ipairs(meshes.Body:GetChildren()) do
		if src:IsA("BasePart") then
			local p = src:Clone()
			set(p, LOOSE); p.CastShadow = true
			finish(p, item)
			if p.Name == "Plate" then
				-- the owner's name goes on the plate (VehicleService fills it in)
				local g = Instance.new("SurfaceGui"); g.Name = "PlateGui"; g.Face = Enum.NormalId.Back
				local bd = -2   -- imported plates can carry a turn: print on whichever face points rearward (+Z in template space)
				local zs = p.Position.Z >= 0 and 1 or -1   -- rear plates face +Z, front plates -Z
				for _, nid in ipairs(Enum.NormalId:GetEnumItems()) do local d = p.CFrame:VectorToWorldSpace(Vector3.FromNormalId(nid)).Z * zs; if d > bd then bd = d; g.Face = nid end end
				g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud; g.PixelsPerStud = 200; g.LightInfluence = 1; g.Parent = p
				local t = Instance.new("TextLabel"); t.Name = "PlateText"; t.BackgroundTransparency = 1; t.Size = UDim2.fromScale(0.92, 0.8)
				t.AnchorPoint = Vector2.new(0.5, 0.5); t.Position = UDim2.fromScale(0.5, 0.52); t.TextScaled = true; t.Text = "RBXFUN"
				t.FontFace = Font.new("rbxasset://fonts/families/RobotoMono.json", Enum.FontWeight.Bold); t.TextColor3 = Color3.fromRGB(24, 28, 40); t.Parent = g
			end
			if p.Name == "Tail" then
				p.Name = "BrakeLight"
				local g = Instance.new("PointLight"); g.Name = "Glow"; g.Color = Color3.fromRGB(255, 40, 30); g.Range = 10; g.Brightness = 2; g.Enabled = false; g.Parent = p
			end
			p.Parent = car
			weld(chassis, p)
		end
	end
	-- wheels (spin + steer + travel on WheelMotor_XX) and uprights with the calipers (steer + travel only)
	for _, n in ipairs({ "FL", "FR", "RL", "RR" }) do
		local hub = v3(rig.hubs[n])
		local axle = n:sub(1, 1)
		local left = n:sub(2, 2) == "L"
		local sideRot = left and CFrame.new() or CFrame.Angles(0, math.pi, 0)
		att("Wheel" .. n, hub)
		local wm = Instance.new("Model"); wm.Name = "Wheel_" .. n; wm.Parent = car
		local hp = part(wm, "Hub", Vector3.new(0.2, 0.2, 0.2), CFrame.new(hub), set({ Transparency = 1 }, LOOSE))
		wm.PrimaryPart = hp
		local m6 = Instance.new("Motor6D"); m6.Name = "WheelMotor_" .. n; m6.Part0 = chassis; m6.Part1 = hp
		m6.C0 = CFrame.new(hub - chassis.Position); m6.Parent = chassis
		for _, src in ipairs(meshes["Wheel" .. axle]:GetChildren()) do
			if src:IsA("BasePart") then
				local p = src:Clone(); set(p, LOOSE); p.CastShadow = true
				p.CFrame = CFrame.new(hub) * sideRot * src.CFrame
				finish(p, item); p.Parent = wm; weld(hp, p)
			end
		end
		local up = part(wm, "Upright", Vector3.new(0.2, 0.2, 0.2), CFrame.new(hub), set({ Transparency = 1 }, LOOSE))
		local um = Instance.new("Motor6D"); um.Name = "UprightMotor_" .. n; um.Part0 = chassis; um.Part1 = up
		um.C0 = CFrame.new(hub - chassis.Position); um.Parent = chassis
		for _, src in ipairs(meshes["Caliper" .. axle]:GetChildren()) do
			if src:IsA("BasePart") then
				local p = src:Clone(); set(p, LOOSE)
				local rel = src.CFrame
				if not left then rel = CFrame.new(-rel.X, rel.Y, rel.Z) * CFrame.Angles(0, math.pi, 0) * (rel - rel.Position) end
				p.CFrame = CFrame.new(hub) * rel
				if not src:GetAttribute("Look") or src:GetAttribute("Look") == "Caliper" then p.Name = "Caliper" end
				finish(p, item); p.Parent = wm; weld(up, p)
			end
		end
	end
	-- steering wheel on its column
	local c, axis = v3(rig.steering.centre), v3(rig.steering.axis)
	local swCF = CFrame.lookAt(c, c + axis)
	local sw = Instance.new("Model"); sw.Name = "SteeringWheel"; sw.Parent = car
	local swHub = part(sw, "Hub", Vector3.new(0.2, 0.2, 0.2), swCF, set({ Transparency = 1 }, LOOSE))
	sw.PrimaryPart = swHub
	local SWK = item.steeringScale or 1.1      -- near real size, like the reference cockpit (1.4 filled the screen)
	local rimR = 0
	for _, src in ipairs(meshes.Steering:GetChildren()) do
		if src:IsA("BasePart") then
			local p = src:Clone(); set(p, LOOSE)
			p.Size = src.Size * SWK
			p.CFrame = swCF * (CFrame.new(src.CFrame.Position * SWK) * src.CFrame.Rotation)
			finish(p, item); p.Parent = sw; weld(swHub, p)
			if src.Name == "Steering" then rimR = math.max(src.Size.X, src.Size.Y) / 2 * SWK end
		end
	end
	sw:SetAttribute("RimRadius", rimR > 0 and rimR * 0.92 or 0.62)   -- centre line of the rim tube
	local sm = Instance.new("Motor6D"); sm.Name = "SteeringMotor"; sm.Part0 = chassis; sm.Part1 = swHub
	sm.C0 = chassis.CFrame:ToObjectSpace(swCF); sm.Parent = chassis
	-- seats, eye, doors
	for _, s in ipairs({ { "DriverSeat", rig.seats.driver }, { "PassengerSeat", rig.seats.passenger } }) do
		local pos = v3(s[2]) + Vector3.new(0, M.SEAT_RAISE[item.body or ""] or 0, 0)
		local seat = Instance.new("Seat"); seat.Name = s[1]; seat.Size = Vector3.new(1.8, 0.3, 1.8)
		seat.CFrame = CFrame.new(pos - Vector3.new(0, 0.15, 0)); seat.Transparency = 1; seat.CanCollide = false; seat.CanTouch = false
		seat.Massless = true; seat.Anchored = false; seat.Parent = car
		weld(chassis, seat)
	end
	att("DriverEye", v3(rig.eye) + Vector3.new(0, M.SEAT_RAISE[item.body or ""] or 0, 0))
	att("DoorL", v3(rig.doors.L)); att("DoorR", v3(rig.doors.R))
	att("ExitL", v3(rig.exits.L)); att("ExitR", v3(rig.exits.R))
	att("Exhaust", v3(rig.exhaust))
	-- lamps: invisible emitters at the headlights (beams); the tail mesh is the brake light
	for _, h in ipairs(rig.headlights) do
		local hl = part(car, "Headlight", Vector3.new(0.4, 0.4, 0.2), CFrame.new(v3(h)), set({ Transparency = 1 }, LOOSE))
		local b = Instance.new("SpotLight"); b.Name = "Beam"; b.Face = Enum.NormalId.Front; b.Range = 70; b.Angle = 55; b.Brightness = 3.5
		b.Shadows = true; b.Color = Color3.fromRGB(240, 244, 255); b.Enabled = false; b.Parent = hl
		weld(chassis, hl)
	end
	-- gauge panel in the binnacle (DriveClient draws the dials on it)
	local gc, gs = v3(rig.gauges.centre), rig.gauges.size
	local gp = part(car, "GaugePanel", Vector3.new(gs[1], gs[2] * 1.6, 0.05), CFrame.new(gc + Vector3.new(0, 0, 0.05)) * CFrame.Angles(math.rad(-(rig.gauges.tilt or 14)), 0, 0),
		set({ Color = Color3.fromRGB(14, 14, 14), Material = Enum.Material.SmoothPlastic }, LOOSE))
	local sg = Instance.new("SurfaceGui"); sg.Name = "DashGauges"; sg.Face = Enum.NormalId.Back; sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	sg.PixelsPerStud = 240; sg.LightInfluence = 0; sg.Brightness = 2; sg.Parent = gp     -- backlit dials glow in the dark
	weld(chassis, gp)
	-- the cluster's glow spills onto the wheel and the driver's hands (DriveClient turns it on with the engine)
	local glowCol = ({ ["80s"] = Color3.fromRGB(255, 150, 60), ["90s"] = Color3.fromRGB(190, 210, 255), super = Color3.fromRGB(255, 226, 180) })[item.dash or "90s"]
	local bl = Instance.new("SurfaceLight"); bl.Name = "Backlight"; bl.Face = Enum.NormalId.Back; bl.Range = 4; bl.Angle = 110
	bl.Brightness = 0.9; bl.Color = glowCol or Color3.fromRGB(190, 210, 255); bl.Shadows = false; bl.Enabled = false; bl.Parent = gp
	-- soft cabin fill so the interior reads at night (DriveClient: on while someone sits in it)
	local eyeP = v3(rig.eye)
	local ca = att("CabinLight", Vector3.new(chassis.Position.X, eyeP.Y - 0.8, eyeP.Z - 1.4))
	local pl = Instance.new("PointLight"); pl.Range = 7; pl.Brightness = 0; pl.Color = Color3.fromRGB(255, 214, 172); pl.Shadows = false; pl.Enabled = false; pl.Parent = ca
	-- head unit display (DriveClient draws the radio / screen on it)
	if rig.screen then
		local sc, ss = v3(rig.screen.centre), rig.screen.size
		local hu = part(car, "HeadUnit", Vector3.new(ss[1], ss[2], 0.02), CFrame.new(sc + Vector3.new(0, 0, 0.012)) * CFrame.Angles(math.rad(-(rig.screen.tilt or 0)), 0, 0),
			set({ Color = Color3.fromRGB(6, 7, 9), Material = Enum.Material.SmoothPlastic }, LOOSE))
		local dg = Instance.new("SurfaceGui"); dg.Name = "Display"; dg.Face = Enum.NormalId.Back; dg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		dg.PixelsPerStud = 400; dg.LightInfluence = 0; dg.Brightness = 1.6; dg.Parent = hu
		weld(chassis, hu)
	end
	-- fuel cap (FuelService hooks the tag)
	-- on the car's real fuel flap where we measured it (M.FLAPS, chassis frame; +Z out of the body), so NozzleKit can
	-- open the door there and seat the spout in the filler neck; older bodies keep the rig point
	local flap = M.FLAPS[item.body or ""]
	local capCF = flap and chassis.CFrame * CFrame.new(table.unpack(flap)) or CFrame.new(v3(rig.fuelcap))
	local cap = part(car, "FuelCap", Vector3.new(0.6, 0.6, 0.3), capCF, set({ Transparency = 1, CanQuery = true }, LOOSE))
	if flap then cap:SetAttribute("FlapBody", item.body) end
	CS:AddTag(cap, "FuelCap")
	weld(chassis, cap)
	CS:AddTag(car, "RBXCar")
	car:SetAttribute("CarId", item.id)
	car:SetAttribute("Fuel", 1)
	car:SetAttribute("TankGallons", item.tank or 22)
	return car
end

-- fuel flaps (2026-10-19): the flap centre on the body skin in the chassis frame (CFrame components), +Z out of the
-- body; sampled from the real paint meshes in Studio (rbxfun-assets/out/flaps.json, blender/nozzle.py builds the pieces)
M.FLAPS = { M4 = { 3.86891, 2.23761, 6.78716, 0.05291, -0.74479, 0.66519, 0.00000, 0.66613, 0.74584, -0.99860, -0.03946, 0.03525 }, GT = { -4.08714, 1.36719, 7.73145, 0.06059, 0.30559, -0.95023, 0.00000, 0.95198, 0.30615, 0.99816, -0.01855, 0.05768 }, Toro9 = { 3.97346, 1.57983, -4.40145, 0.06944, -0.60285, 0.79483, 0.00000, 0.79675, 0.60431, -0.99759, -0.04196, 0.05532 }, R34 = { 3.82830, 1.58002, 7.55500, 0.04194, -0.53712, 0.84246, 0.00000, 0.84321, 0.53759, -0.99912, -0.02255, 0.03537 } }

-- driver height (2026-10-19): seats + eye raised so the road shows over the dash about 8 degrees below the horizon
-- (measured from the real meshes: the M4 / R34 dash hid the road entirely at the old height); heads still clear the roof
M.SEAT_RAISE = { Toro9 = 0.3, M4 = 0.9, GT = 0.1, R34 = 0.75 }

-- Goteborg 240 GL / Turbo (2026-10-21, blender/v240_conv.py): the Strada S 80s cabin atlases dress their Cabin* parts
M.RIGS.V240 = HttpService:JSONDecode([=[{"scale":1.65,"stud_m":0.21212121212121213,"hubs":{"FL":[-3.1687,1.486,-6.7219],"FR":[3.1687,1.486,-6.7219],"RL":[-3.1687,1.486,5.6152],"RR":[3.1687,1.486,5.6152]},"tyre_radius":{"F":1.486,"R":1.486},"steering":{"centre":[-1.7396,4.1486,-1.98],"axis":[-0.0,-0.3746,-0.9272]},"eye":[-1.7396,5.9871,-0.1414],"seats":{"driver":[-1.7396,2.4986,-0.0471],"passenger":[1.7396,2.4986,-0.0471]},"doors":{"L":[-4.62,2.3571,-1.1786],"R":[4.62,2.3571,-1.1786]},"exits":{"L":[-6.8829,2.8286,-1.1786],"R":[6.8829,2.8286,-1.1786]},"gauges":{"centre":[-1.7396,4.1486,-2.9874],"size":[1.6971,0.3536]},"screen":{"centre":[-0.145,3.5546,-2.3986],"size":[0.3564,0.0754]},"headlights":[[-2.5929,3.2293,-10.4657],[2.5929,3.2293,-10.4657]],"taillights":[[-2.9229,3.1727,10.8429],[2.9229,3.1727,10.8429]],"exhaust":[2.1214,1.0371,11.22],"fuelcap":[4.0543,3.7714,7.3071],"hull":{"min":[-4.0071,0.7071,-11.22],"max":[4.0071,4.0071,11.3143]},"cabin":{"min":[-3.3943,4.0071,-4.0071],"max":[3.3943,6.6943,6.8357]},"length_studs":22.581,"bbox":{"Body":[0.0,3.9999,-0.0],"Cabin":[0.0,2.7234,1.4822],"WheelF":[-0.0596,0.0,-0.0371],"WheelR":[-0.0596,0.0,-0.0371],"CaliperF":[0.2829,0.1414,0.4714],"CaliperR":[0.2829,0.1414,0.4714]}}]=])
M.RIGS.V240T = HttpService:JSONDecode([=[{"scale":1.65,"stud_m":0.21212121212121213,"hubs":{"FL":[-3.1389,1.486,-6.7219],"FR":[3.1389,1.486,-6.7219],"RL":[-3.1389,1.486,5.6461],"RR":[3.1389,1.486,5.6461]},"tyre_radius":{"F":1.486,"R":1.486},"steering":{"centre":[-1.7396,4.1486,-1.98],"axis":[-0.0,-0.3746,-0.9272]},"eye":[-1.7396,5.9871,-0.1414],"seats":{"driver":[-1.7396,2.4986,-0.0471],"passenger":[1.7396,2.4986,-0.0471]},"doors":{"L":[-4.62,2.3571,-1.1786],"R":[4.62,2.3571,-1.1786]},"exits":{"L":[-6.8829,2.8286,-1.1786],"R":[6.8829,2.8286,-1.1786]},"gauges":{"centre":[-1.7396,4.1486,-2.9874],"size":[1.6971,0.3536]},"screen":{"centre":[-0.145,3.5546,-2.3986],"size":[0.3564,0.0754]},"headlights":[[-2.5929,3.2293,-10.4657],[2.5929,3.2293,-10.4657]],"taillights":[[-2.9229,3.1727,10.8429],[2.9229,3.1727,10.8429]],"exhaust":[2.1214,1.0371,11.22],"fuelcap":[4.0543,3.7714,7.3071],"hull":{"min":[-4.0071,0.7071,-11.22],"max":[4.0071,4.0071,11.3143]},"cabin":{"min":[-3.3943,4.0071,-4.0071],"max":[3.3943,6.6943,6.8357]},"length_studs":22.581,"bbox":{"Body":[-0.0,3.8238,-0.0],"Cabin":[0.0,2.6358,1.4821],"WheelF":[-0.0471,0.0,-0.0371],"WheelR":[-0.0471,0.0,-0.0371],"CaliperF":[0.2829,0.1414,0.4714],"CaliperR":[0.2829,0.1414,0.4714]}}]=])
M.TEX.V240 = M.TEX.Strada; M.TEX.V240T = M.TEX.Strada

-- Bowling Green C7 Stingray (2026-10-21, blender/c7_conv.py)
M.RIGS.C7 = HttpService:JSONDecode([=[{"scale":1.65,"stud_m":0.21212121212121213,"hubs":{"FL":[-3.703,1.5454,-6.2947],"FR":[3.703,1.5454,-6.2947],"RL":[-3.6264,1.5989,6.5056],"RR":[3.6264,1.5989,6.5056]},"tyre_radius":{"F":1.5454,"R":1.5987},"steering":{"centre":[-1.9165,3.5402,-0.6847],"axis":[-0.0516,-0.3989,-0.9156],"rim":0.794},"eye":[-1.9165,5.1631,1.1539],"seats":{"driver":[-1.9165,1.8631,1.2482],"passenger":[1.9165,1.8631,1.2482]},"doors":{"L":[-5.1857,2.1214,0.2357],"R":[5.1857,2.1214,0.2357]},"exits":{"L":[-7.4486,2.5929,0.2357],"R":[7.4486,2.5929,0.2357]},"gauges":{"centre":[-1.9165,4.0116,-1.1276],"size":[1.6971,0.3241],"tilt":19},"screen":{"centre":[-0.0,3.163,-0.9334],"size":[0.9429,0.5186],"tilt":20},"headlights":[[-2.9229,3.0171,-9.8057],[2.9229,3.0171,-9.8057]],"taillights":[[-2.8286,3.7714,10.4657],[2.8286,3.7714,10.4657]],"exhaust":[-0.0,1.4143,10.56],"fuelcap":[-4.5729,3.6771,3.7714],"hull":{"min":[-4.4314,0.6129,-10.3714],"max":[4.4314,3.3,10.4657]},"cabin":{"min":[-3.3,3.3,-2.5929],"max":[3.3,5.4686,4.4786]},"length_studs":21.191,"bbox":{"Body":[-0.0,3.3722,0.0437],"Body2":[0.3039,3.0932,-0.0],"Body3":[-0.3525,3.1419,-0.0123],"Body4":[-0.0036,2.6447,0.0298],"Body5":[0.0002,2.9502,0.0349],"Cabin":[-0.0023,3.2519,3.1227],"WheelF":[-0.0001,0.0,0.0],"WheelR":[-0.0001,0.0,0.0],"CaliperF":[-0.0496,0.0084,0.8287],"CaliperR":[-0.1647,-0.0158,-0.7738],"Steering":[0.0,0.04,-0.3321]}}]=])

function M.buildAll()
	local Catalog = require(RS.VehicleCatalog:Clone())
	local out = SS:FindFirstChild("Vehicles") or Instance.new("Folder")
	out.Name = "Vehicles"; out.Parent = SS
	local meshesRoot = SS:FindFirstChild("VehicleMeshes")
	local built = {}
	for _, item in ipairs(Catalog.Items) do
		local meshes = item.body and meshesRoot and meshesRoot:FindFirstChild(item.body)
		if meshes then
			local old = out:FindFirstChild(item.id); if old then old:Destroy() end
			local car = M.fromRig(item, meshes, M.RIGS[item.body])
			car.Parent = out
			table.insert(built, item.id)
		end
	end
	return built
end

return M
