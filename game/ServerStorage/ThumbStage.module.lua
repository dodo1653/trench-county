-- ThumbStage (temporary, for the marketing thumbnails): stage(mode) sets a glowy lighting look and props;
-- restore() puts every original value back. Originals are kept as attributes on game.ServerStorage.ThumbStage.
local SS = game:GetService("ServerStorage")
local CS = game:GetService("CollectionService")
local L = game:GetService("Lighting")
local HOME = SS:FindFirstChild("ThumbStage")
local T = {}

local function targets()
	return {
		{ L, { "ClockTime", "Brightness", "ExposureCompensation", "Ambient", "OutdoorAmbient", "EnvironmentDiffuseScale", "EnvironmentSpecularScale" } },
		{ L:FindFirstChildOfClass("Atmosphere"), { "Density", "Offset", "Color", "Decay", "Glare", "Haze" } },
		{ L:FindFirstChild("Bloom"), { "Intensity", "Size", "Threshold" } },
		{ L:FindFirstChild("ColorCorrection"), { "Brightness", "Contrast", "Saturation", "TintColor" } },
		{ L:FindFirstChild("SunRays"), { "Intensity", "Spread" } },
		{ workspace.Terrain:FindFirstChildOfClass("Clouds"), { "Cover", "Density", "Color" } },
	}
end

local function save()
	if HOME:GetAttribute("saved") then return end
	for ti, t in ipairs(targets()) do
		if t[1] then for _, p in ipairs(t[2]) do HOME:SetAttribute(ti .. "_" .. p, t[1][p]) end end
	end
	-- night lights' enabled state
	local i = 0
	for _, inst in ipairs(CS:GetTagged("NightLight")) do
		for _, l in ipairs(inst:GetChildren()) do
			if l:IsA("Light") then i += 1; l:SetAttribute("ThumbWas", l.Enabled) end
		end
	end
	HOME:SetAttribute("saved", true)
end

function T.restore()
	if not HOME:GetAttribute("saved") then return "nothing to restore" end
	for ti, t in ipairs(targets()) do
		if t[1] then for _, p in ipairs(t[2]) do
			local v = HOME:GetAttribute(ti .. "_" .. p)
			if v ~= nil then t[1][p] = v end
			HOME:SetAttribute(ti .. "_" .. p, nil)
		end end
	end
	for _, inst in ipairs(CS:GetTagged("NightLight")) do
		for _, l in ipairs(inst:GetChildren()) do
			if l:IsA("Light") and l:GetAttribute("ThumbWas") ~= nil then l.Enabled = l:GetAttribute("ThumbWas"); l:SetAttribute("ThumbWas", nil) end
		end
	end
	local props = workspace:FindFirstChild("ThumbProps"); if props then props:Destroy() end
	HOME:SetAttribute("saved", nil)
	return "restored"
end

local LOOKS = {
	-- warm golden hour: low sun through a thinned cloud deck, glowing haze
	golden = { clock = 17.45, bright = 2.8, exp = 0.05, amb = Color3.fromRGB(64, 56, 66), out = Color3.fromRGB(150, 122, 112),
		atm = { Density = 0.34, Offset = 0.2, Color = Color3.fromRGB(255, 196, 150), Decay = Color3.fromRGB(126, 92, 140), Glare = 1.4, Haze = 1.9 },
		bloom = { Intensity = 1.1, Size = 38, Threshold = 0.85 }, cc = { Brightness = 0.03, Contrast = 0.12, Saturation = 0.2, TintColor = Color3.fromRGB(255, 240, 226) },
		rays = { Intensity = 0, Spread = 0.85 }, clouds = { Cover = 0.58, Density = 0.42, Color = Color3.fromRGB(255, 212, 186) }, lights = true },
	-- blue hour: violet sky, every lamp and window glowing
	dusk = { clock = 18.5, bright = 1.4, exp = 0.45, amb = Color3.fromRGB(60, 56, 84), out = Color3.fromRGB(96, 92, 140),
		atm = { Density = 0.36, Offset = 0.15, Color = Color3.fromRGB(176, 150, 214), Decay = Color3.fromRGB(70, 56, 120), Glare = 0.8, Haze = 1.6 },
		bloom = { Intensity = 1.4, Size = 40, Threshold = 0.75 }, cc = { Brightness = 0.02, Contrast = 0.14, Saturation = 0.22, TintColor = Color3.fromRGB(240, 234, 255) },
		rays = { Intensity = 0, Spread = 0.7 }, clouds = { Cover = 0.55, Density = 0.4, Color = Color3.fromRGB(214, 176, 214) }, lights = true },
}

function T.stage(mode)
	save()
	local k = LOOKS[mode or "golden"]
	L.ClockTime = k.clock; L.Brightness = k.bright; L.ExposureCompensation = k.exp; L.Ambient = k.amb; L.OutdoorAmbient = k.out
	local function apply(inst, t) if inst then for p, v in pairs(t) do inst[p] = v end end end
	apply(L:FindFirstChildOfClass("Atmosphere"), k.atm)
	apply(L:FindFirstChild("Bloom"), k.bloom)
	apply(L:FindFirstChild("ColorCorrection"), k.cc)
	apply(L:FindFirstChild("SunRays"), k.rays)
	apply(workspace.Terrain:FindFirstChildOfClass("Clouds"), k.clouds)
	for _, inst in ipairs(CS:GetTagged("NightLight")) do
		for _, l in ipairs(inst:GetChildren()) do if l:IsA("Light") then l.Enabled = k.lights end end
	end
	game:GetService("Selection"):Set({})
	return mode
end

-- a car prop from the templates, parked on the ground at cf (headlights / tail lights lit)
function T.car(id, cf, lit)
	local props = workspace:FindFirstChild("ThumbProps") or Instance.new("Folder")
	props.Name = "ThumbProps"; props.Parent = workspace
	local car = SS.Vehicles[id]:Clone()
	CS:RemoveTag(car, "RBXCar")
	for _, d in ipairs(car:GetDescendants()) do
		if d:IsA("BasePart") then d.Anchored = true end
		if d:IsA("ProximityPrompt") or d:IsA("Script") then d:Destroy() end
	end
	local bcf, size = car:GetBoundingBox()
	local rel = car:GetPivot():ToObjectSpace(bcf * CFrame.new(0, -size.Y / 2, 0))
	car:PivotTo(cf * rel:Inverse())
	if lit then
		for _, d in ipairs(car:GetDescendants()) do
			if d:IsA("SpotLight") and d.Name == "Beam" then d.Enabled = true end
			if d:IsA("BasePart") and d.Name == "BrakeLight" then d.Material = Enum.Material.Neon; d.Color = Color3.fromRGB(255, 40, 30) end
			if d:IsA("PointLight") and d.Name == "Glow" then d.Enabled = true end
		end
	end
	car.Parent = props
	return car
end

-- hero(cf, lookId, opts): a suited R6 character for the thumbnails, dressed from Greys' catalogue (ClothingCatalog
-- look), with official hair, the Cuban chain (LuxuryKit) and posable arms. cf = feet position + facing.
-- opts = { rightArm = CFrame.Angles(...), leftArm = ..., head = ..., chain = itemId|false }
function T.hero(cf, lookId, opts)
	opts = opts or {}
	local Players = game:GetService("Players")
	local C = require(game:GetService("ReplicatedStorage").ClothingCatalog)
	local look = C.GetLook(lookId or "black_tie")
	local desc = Instance.new("HumanoidDescription")
	desc.Shirt = C.GetItem(look.shirt).assetId
	desc.Pants = C.GetItem(look.pants).assetId
	local skin = typeof(look.skin) == "Color3" and look.skin or Color3.new(0.8, 0.6, 0.45)
	desc.HeadColor = skin; desc.TorsoColor = skin; desc.LeftArmColor = skin; desc.RightArmColor = skin; desc.LeftLegColor = skin; desc.RightLegColor = skin
	desc.HairAccessory = tostring(look.hair or "")
	local char = Players:CreateHumanoidModelFromDescription(desc, Enum.HumanoidRigType.R6)
	char.Name = "ThumbHero"
	local props = workspace:FindFirstChild("ThumbProps") or Instance.new("Folder")
	props.Name = "ThumbProps"; props.Parent = workspace
	char.Parent = props
	local hrp = char:WaitForChild("HumanoidRootPart")
	-- place by the root (the model's pivot isn't the root), feet on cf
	char:PivotTo(cf * CFrame.new(0, 3, 0) * hrp.CFrame:ToObjectSpace(char:GetPivot()))
	-- only the root is anchored, so the joints still place the limbs (poses via Motor6D C0)
	for _, d in ipairs(char:GetDescendants()) do if d:IsA("BasePart") then d.Anchored = d == hrp; d.CanCollide = false end end
	local torso = char.Torso
	local function pose(jointName, rot)
		local j = torso:FindFirstChild(jointName)
		if j and rot then j.C0 = j.C0 * rot end
	end
	pose("Right Shoulder", opts.rightArm); pose("Left Shoulder", opts.leftArm); pose("Neck", opts.head)
	-- hair handles: weld them to the head (accessory welds don't solve on a rig built in edit mode)
	for _, acc in ipairs(char:GetChildren()) do
		if acc:IsA("Accessory") then
			local h = acc:FindFirstChild("Handle")
			local att = h and h:FindFirstChildOfClass("Attachment")
			local headAtt = att and char.Head:FindFirstChild(att.Name)
			if h and headAtt then
				h.Anchored = false
				h.CFrame = headAtt.WorldCFrame * att.CFrame:Inverse()
				for _, w in ipairs(h:GetChildren()) do if w:IsA("Weld") or w:IsA("WeldConstraint") then w:Destroy() end end
				local w = Instance.new("WeldConstraint"); w.Part0 = char.Head; w.Part1 = h; w.Parent = h
			end
		end
	end
	if opts.chain ~= false then
		local Lux = require(game:GetService("ServerStorage").LuxuryKit)
		Lux.wear(char, opts.chain or "chain_cuban")
	end
	return char
end

-- cashCase(cf): the open case of banded 100s (ServerStorage.ThumbAssets.CashCase), floor centre at cf
function T.cashCase(cf)
	local props = workspace:FindFirstChild("ThumbProps") or Instance.new("Folder")
	props.Name = "ThumbProps"; props.Parent = workspace
	local c = game:GetService("ServerStorage").ThumbAssets.CashCase:Clone()
	c:PivotTo(cf)
	c.Parent = props
	return c
end

return T
