-- HouseInteractions
-- Drives all interactive ornaments inside the four house interiors:
--   - Light fixtures tagged "Light" toggle their PointLight + bulb material/color via a wall switch.
--   - Fireplaces tagged "Fireplace" toggle their flame particles + warm point light.
--   - LED neon strips tagged "LEDStrip" cycle through colors.
--   - Beds tagged "Bed" snap a touching character flat onto the mattress for a sleep pose.
--   - Tables/stools tagged "Eat"/"Drink" briefly tween the food/drink prop when prompted.

local CollectionService = game:GetService("CollectionService")
local TweenService = game:GetService("TweenService")
local Players = game:GetService("Players")

local function tweenColor(part, color, duration)
    TweenService:Create(part, TweenInfo.new(duration or 0.18, Enum.EasingStyle.Quad), {Color = color}):Play()
end

-- ===== Light fixture toggle =====
-- A Light fixture is a Model (or Folder) containing one or more BaseParts named "Bulb"
-- and a PointLight/SpotLight inside the bulb.  A ProximityPrompt anywhere with
-- attribute "LightTarget" set to the fixture's name flips it.
local function setLightEnabled(fixture, on)
    fixture:SetAttribute("On", on)
    for _, d in ipairs(fixture:GetDescendants()) do
        if d:IsA("PointLight") or d:IsA("SpotLight") or d:IsA("SurfaceLight") then
            d.Enabled = on
        elseif d:IsA("BasePart") and (d.Name == "Bulb" or d.Name:sub(1,4) == "Bulb") then
            if on then
                tweenColor(d, Color3.fromRGB(255, 240, 200))
                d.Material = Enum.Material.Neon
            else
                tweenColor(d, Color3.fromRGB(168, 168, 168))
                d.Material = Enum.Material.SmoothPlastic
            end
        end
    end
end

local function hookLightFixtures()
    for _, fixture in ipairs(CollectionService:GetTagged("Light")) do
        local startOn = fixture:GetAttribute("On")
        if startOn == nil then startOn = true end
        setLightEnabled(fixture, startOn)
    end
end

-- A switch is any BasePart tagged "LightSwitch" with attribute "Target" naming the fixture.
local function findHouseRoot(inst)
    -- Walk up looking for a model whose name starts with "House_"
    local cur = inst.Parent
    while cur and cur ~= game do
        if cur.Name:sub(1,6) == "House_" then return cur end
        cur = cur.Parent
    end
    return nil
end

local hookedSwitches = {}
local function hookLightSwitches()
    for _, switch in ipairs(CollectionService:GetTagged("LightSwitch")) do
        if hookedSwitches[switch] then continue end
        hookedSwitches[switch] = true
        local prompt = switch:FindFirstChildOfClass("ProximityPrompt")
        if not prompt then
            prompt = Instance.new("ProximityPrompt")
            prompt.ActionText = "Toggle lights"
            prompt.ObjectText = ""
            prompt.HoldDuration = 0
            prompt.MaxActivationDistance = 8
            prompt.RequiresLineOfSight = false
            prompt.Parent = switch
        end
        prompt.Triggered:Connect(function()
            local targetName = switch:GetAttribute("Target")
            if not targetName then return end
            local house = findHouseRoot(switch)
            local fixture
            for _, f in ipairs(CollectionService:GetTagged("Light")) do
                if f.Name == targetName and (not house or f:IsDescendantOf(house)) then
                    fixture = f
                    break
                end
            end
            if not fixture then return end
            local on = not (fixture:GetAttribute("On"))
            setLightEnabled(fixture, on)
        end)
    end
end

-- ===== Fireplace =====
local function setFireEnabled(fire, on)
    fire:SetAttribute("On", on)
    for _, d in ipairs(fire:GetDescendants()) do
        if d:IsA("ParticleEmitter") or d:IsA("Fire") or d:IsA("Smoke") then
            d.Enabled = on
        elseif d:IsA("PointLight") then
            d.Enabled = on
        elseif d:IsA("BasePart") and d.Name == "EmberLog" then
            if on then
                tweenColor(d, Color3.fromRGB(255, 140, 60), 0.5)
                d.Material = Enum.Material.Neon
            else
                tweenColor(d, Color3.fromRGB(60, 40, 28), 0.5)
                d.Material = Enum.Material.Wood
            end
        end
    end
end

local hookedFireplaces = {}
local function hookFireplaces()
    for _, fire in ipairs(CollectionService:GetTagged("Fireplace")) do
        if hookedFireplaces[fire] then continue end
        hookedFireplaces[fire] = true
        local startOn = fire:GetAttribute("On")
        if startOn == nil then startOn = false end
        setFireEnabled(fire, startOn)
        local prompt = fire:FindFirstChildOfClass("ProximityPrompt")
        if not prompt then
            -- look on any descendant part
            for _, d in ipairs(fire:GetDescendants()) do
                if d:IsA("ProximityPrompt") then prompt = d; break end
            end
        end
        if not prompt then
            local anchor = fire:FindFirstChild("Hearth") or fire:FindFirstChildWhichIsA("BasePart")
            if anchor then
                prompt = Instance.new("ProximityPrompt")
                prompt.ActionText = "Light fire"
                prompt.HoldDuration = 0.25
                prompt.MaxActivationDistance = 8
                prompt.Parent = anchor
            end
        end
        if prompt then
            prompt.Triggered:Connect(function()
                local on = not fire:GetAttribute("On")
                prompt.ActionText = on and "Put out fire" or "Light fire"
                setFireEnabled(fire, on)
            end)
        end
    end
end

-- ===== LED color strip =====
local LED_PALETTE = {
    Color3.fromRGB(120, 220, 255),
    Color3.fromRGB(255, 110, 160),
    Color3.fromRGB(180, 130, 255),
    Color3.fromRGB(110, 255, 170),
    Color3.fromRGB(255, 180, 80),
}

local function setStripColor(strip, idx)
    strip:SetAttribute("ColorIdx", idx)
    local c = LED_PALETTE[idx]
    for _, d in ipairs(strip:GetDescendants()) do
        if d:IsA("BasePart") and d.Name:sub(1,3) == "LED" then
            tweenColor(d, c, 0.4)
        elseif d:IsA("PointLight") or d:IsA("SurfaceLight") then
            d.Color = c
        end
    end
end

local hookedStrips = {}
local function hookLEDStrips()
    for _, strip in ipairs(CollectionService:GetTagged("LEDStrip")) do
        if hookedStrips[strip] then continue end
        hookedStrips[strip] = true
        setStripColor(strip, 1)
        local prompt = strip:FindFirstChildOfClass("ProximityPrompt")
        if not prompt then
            for _, d in ipairs(strip:GetDescendants()) do
                if d:IsA("ProximityPrompt") then prompt = d; break end
            end
        end
        if prompt then
            prompt.Triggered:Connect(function()
                local idx = (strip:GetAttribute("ColorIdx") or 1) % #LED_PALETTE + 1
                setStripColor(strip, idx)
            end)
        end
    end
end

-- ===== Bed sleep snap =====
-- Bed is a Model with a BasePart named "Mattress".  Triggering the prompt aligns
-- the character flat on the mattress for 5 seconds, then releases them.
local hookedBeds = {}
local function hookBeds()
    for _, bed in ipairs(CollectionService:GetTagged("Bed")) do
        if hookedBeds[bed] then continue end
        hookedBeds[bed] = true
        local mattress
        if bed:IsA("BasePart") then
            mattress = bed
        else
            mattress = bed:FindFirstChild("Mattress", true)
        end
        if not mattress then continue end
        local prompt = mattress:FindFirstChildOfClass("ProximityPrompt")
        if not prompt then
            prompt = Instance.new("ProximityPrompt")
            prompt.ActionText = "Sleep"
            prompt.HoldDuration = 0.4
            prompt.MaxActivationDistance = 8
            prompt.Parent = mattress
        end
        prompt.Triggered:Connect(function(player)
            local char = player.Character
            if not char then return end
            local hum = char:FindFirstChildOfClass("Humanoid")
            local hrp = char:FindFirstChild("HumanoidRootPart")
            if not hum or not hrp then return end
            -- Snap flat: face up, body lying along mattress length
            local mc = mattress.CFrame
            local liftCF = mc * CFrame.new(0, mattress.Size.Y/2 + 1.5, 0)
                          * CFrame.Angles(-math.rad(85), 0, 0)
            hum.AutoRotate = false
            hrp.Anchored = true
            hrp.CFrame = liftCF
            hum.Sit = false
            task.wait(5)
            if hrp and hrp.Parent then
                hrp.Anchored = false
                if hum then hum.AutoRotate = true end
            end
        end)
    end
end

-- ===== Eat / Drink prop tween =====
local hookedConsumables = {}
local function hookConsumables()
    for _, prop in ipairs(CollectionService:GetTagged("Consumable")) do
        if hookedConsumables[prop] then continue end
        hookedConsumables[prop] = true
        local prompt = prop:FindFirstChildOfClass("ProximityPrompt")
        if not prompt then
            prompt = Instance.new("ProximityPrompt")
            prompt.ActionText = prop:GetAttribute("Action") or "Use"
            prompt.HoldDuration = 0.2
            prompt.MaxActivationDistance = 7
            prompt.Parent = prop
        end
        prompt.Triggered:Connect(function()
            local origCF = prop.CFrame
            local lift = origCF * CFrame.new(0, 1.5, 0) * CFrame.Angles(math.rad(-20), 0, 0)
            local up = TweenService:Create(prop, TweenInfo.new(0.35, Enum.EasingStyle.Quad), {CFrame = lift})
            up:Play(); up.Completed:Wait()
            task.wait(0.6)
            local down = TweenService:Create(prop, TweenInfo.new(0.3, Enum.EasingStyle.Quad), {CFrame = origCF})
            down:Play()
        end)
    end
end

-- ===== Boot =====
hookLightFixtures()
hookLightSwitches()
hookFireplaces()
hookLEDStrips()
hookBeds()
hookConsumables()

-- Hot-add: also react to tags added at runtime (when interiors get built/edited).
local function onTagAdded(tag, handler)
    CollectionService:GetInstanceAddedSignal(tag):Connect(handler)
end
onTagAdded("Light", function(_) hookLightFixtures() end)
onTagAdded("LightSwitch", function(_) hookLightSwitches() end)
onTagAdded("Fireplace", function(_) hookFireplaces() end)
onTagAdded("LEDStrip", function(_) hookLEDStrips() end)
onTagAdded("Bed", function(_) hookBeds() end)
onTagAdded("Consumable", function(_) hookConsumables() end)
