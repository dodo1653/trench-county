-- ServerScriptService.NightLights (2026-10-24, user: "more lights at night, especially at spots like the gas stations").
-- The world's lights stay as the builders made them by day; as it gets dark (and in the rain) they ease up to their night
-- values, so the stations, their forecourts and the streets read at night without brightening the gloomy day:
--   * MERIDIAN (World.NewTownStation): canopy downlights, light poles, shop, pergola
--   * the old downtown station (World.GasStation): canopy pendants, yard lanterns, goosenecks, pump globes
--   * every street lamp (StreetLamp models): they hang ~20 studs up and only reached 18, so the road under them stayed dark
-- plus a warm glow over every fuel pump (tag RBXPump, at its FxPos) at night. Lives on top of the builders: rebuilding a
-- station or the streets does not undo it. Edit RULES to tune (b = night brightness, r = night range).
local Lighting = game:GetService("Lighting")
local CollectionService = game:GetService("CollectionService")

local RULES = {
	{ under = "NewTownStation", name = "CanopyLight", b = 2.4, r = 34 },
	{ under = "NewTownStation", name = "PoleLight", b = 2.8, r = 56, angle = 110 },
	{ under = "NewTownStation", name = "ShopLight", b = 2.0, r = 24 },
	{ under = "NewTownStation", name = "Downlight", b = 1.8, r = 22 },
	{ under = "NewTownStation", name = "PergolaLight", b = 1.3, r = 22 },
	{ under = "GasStation", name = "PendantBulb", b = 2.8, r = 36 },
	{ under = "GasStation", name = "PendantBulbE", b = 2.2, r = 22 },
	{ under = "GasStation", name = "PendantBulbW", b = 2.2, r = 22 },
	{ under = "GasStation", name = "Mantle", b = 2.6, r = 52 },
	{ under = "GasStation", name = "Globe", b = 2.2, r = 18 },
	{ under = "GasStation", name = "GooseBulb", b = 3.2, r = 22 },
	{ under = "StreetLamp", name = "*", b = 2.0, r = 34 },
}

local function nightFactor()
	local t = Lighting.ClockTime
	local day = (t > 6.2 and t < 18.2) and math.clamp(math.min(t - 6.2, 18.2 - t) / 1.6, 0, 1) or 0
	local wet = workspace:GetAttribute("Weather") == "Rain" and 0.3 or 0
	return math.clamp(1 - day + wet, 0, 1)
end

-- the lights each rule covers, with their daytime values
local tracked = {}   -- { light, rule, b0, r0, a0 }
local seen = {}
local function ruleFor(light)
	for _, rule in ipairs(RULES) do
		if light:FindFirstAncestor(rule.under) and (rule.name == "*" or (light.Parent and light.Parent.Name == rule.name)) then return rule end
	end
	return nil
end
local function consider(light)
	if seen[light] or not light:IsA("Light") then return end
	local rule = ruleFor(light)
	if not rule then return end
	seen[light] = true
	table.insert(tracked, { light = light, rule = rule, b0 = light.Brightness, r0 = light.Range, a0 = light:IsA("SpotLight") and light.Angle or nil })
end
local world = workspace:WaitForChild("World", 60)
if not world then return end
for _, d in ipairs(world:GetDescendants()) do consider(d) end
world.DescendantAdded:Connect(function(d) task.defer(consider, d) end)   -- rebuilt stations / streets join in

-- a glow over every pump at night
local fx = workspace:FindFirstChild("NightLightFx") or Instance.new("Folder")
fx.Name = "NightLightFx"; fx.Parent = workspace
local pumpGlows = {}
local function pumpGlow(pump)
	if pumpGlows[pump] then return end
	local pos = pump:GetAttribute("FxPos")
	if typeof(pos) ~= "Vector3" then   -- PumpDamage sets it once it has measured the pump
		local tries = (pump:GetAttribute("GlowTries") or 0) + 1
		if tries <= 12 then pump:SetAttribute("GlowTries", tries); task.delay(5, pumpGlow, pump) end
		return
	end
	local p = Instance.new("Part")
	p.Name = "PumpGlow"; p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false
	p.Transparency = 1; p.Size = Vector3.new(0.2, 0.2, 0.2); p.Position = pos + Vector3.new(0, 6, 0); p.Parent = fx
	local l = Instance.new("PointLight"); l.Color = Color3.fromRGB(255, 236, 205); l.Range = 18; l.Brightness = 0; l.Shadows = false; l.Parent = p
	pumpGlows[pump] = l
	pump.AncestryChanged:Connect(function() if not pump:IsDescendantOf(workspace) then p:Destroy(); pumpGlows[pump] = nil end end)
end
for _, pump in ipairs(CollectionService:GetTagged("RBXPump")) do pumpGlow(pump) end
CollectionService:GetInstanceAddedSignal("RBXPump"):Connect(pumpGlow)

local last = -1
while true do
	local n = nightFactor()
	if math.abs(n - last) > 0.02 then
		last = n
		for i = #tracked, 1, -1 do
			local t = tracked[i]
			if not t.light.Parent then
				table.remove(tracked, i); seen[t.light] = nil
			else
				t.light.Brightness = t.b0 + (math.max(t.rule.b, t.b0) - t.b0) * n
				t.light.Range = math.min(60, t.r0 + (math.max(t.rule.r, t.r0) - t.r0) * n)
				if t.a0 and t.rule.angle then t.light.Angle = t.a0 + (t.rule.angle - t.a0) * n end
			end
		end
		for _, l in pairs(pumpGlows) do l.Brightness = 1.4 * n; l.Enabled = n > 0.05 end
	end
	task.wait(4)
end
