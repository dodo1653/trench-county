-- RainEffect — aesthetic gloomy rain (client-only).
-- Two streak layers (foreground + far parallax) + ground splashes + ambience
-- + blue-grey overcast tint on the spare ColorCorrection2 slot.
local Players       = game:GetService("Players")
local RunService    = game:GetService("RunService")
local Lighting      = game:GetService("Lighting")
local TweenService  = game:GetService("TweenService")

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera

local function makeHolder(name, size)
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Transparency = 1
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Anchored = true
	p.Massless = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = workspace
	return p
end

-- Streak layer (NEAR — heavy density, fast, in your face)
local nearHolder = makeHolder("RainNearHolder", Vector3.new(90, 1, 90))
local near = Instance.new("ParticleEmitter")
near.Name = "Near"
near.Texture = "rbxasset://textures/particles/smoke_main.dds" -- soft blob, squashed = streak
near.LightEmission = 0.3
near.LightInfluence = 0.4
near.Color = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(220, 230, 245)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(190, 200, 220)),
})
near.Transparency = NumberSequence.new({
	NumberSequenceKeypoint.new(0,    0.15),
	NumberSequenceKeypoint.new(0.85, 0.25),
	NumberSequenceKeypoint.new(1,    1),
})
near.Size = NumberSequence.new(0.35)
near.Squash = NumberSequence.new(22)
near.Rotation = NumberRange.new(0, 0)
near.Lifetime = NumberRange.new(0.45, 0.6)
near.Rate = 2200
near.Speed = NumberRange.new(220, 260)
near.SpreadAngle = Vector2.new(1, 1)
near.Acceleration = Vector3.new(0, -60, 0)
near.EmissionDirection = Enum.NormalId.Bottom
near.Orientation = Enum.ParticleOrientation.FacingCameraWorldUp
near.Drag = 0
near.Enabled = true
near.Parent = nearHolder

-- Streak layer (FAR — softer, smaller, more — sells the "everywhere" feel)
local farHolder = makeHolder("RainFarHolder", Vector3.new(220, 1, 220))
local far = Instance.new("ParticleEmitter")
far.Name = "Far"
far.Texture = "rbxasset://textures/particles/smoke_main.dds"
far.LightEmission = 0.2
far.LightInfluence = 0.6
far.Color = ColorSequence.new(Color3.fromRGB(180, 195, 215))
far.Transparency = NumberSequence.new({
	NumberSequenceKeypoint.new(0,   0.45),
	NumberSequenceKeypoint.new(0.9, 0.6),
	NumberSequenceKeypoint.new(1,   1),
})
far.Size = NumberSequence.new(0.18)
far.Squash = NumberSequence.new(14)
far.Rotation = NumberRange.new(0, 0)
far.Lifetime = NumberRange.new(0.7, 0.9)
far.Rate = 3200
far.Speed = NumberRange.new(160, 200)
far.SpreadAngle = Vector2.new(1, 1)
far.Acceleration = Vector3.new(0, -50, 0)
far.EmissionDirection = Enum.NormalId.Bottom
far.Orientation = Enum.ParticleOrientation.FacingCameraWorldUp
far.Enabled = true
far.Parent = farHolder

-- Mist layer (gives the air depth — drifting fog blobs)
local mistHolder = makeHolder("RainMistHolder", Vector3.new(180, 1, 180))
local mist = Instance.new("ParticleEmitter")
mist.Name = "Mist"
mist.Texture = "rbxasset://textures/particles/smoke_main.dds"
mist.LightEmission = 0
mist.LightInfluence = 1
mist.Color = ColorSequence.new(Color3.fromRGB(175, 185, 205))
mist.Transparency = NumberSequence.new({
	NumberSequenceKeypoint.new(0,    0.85),
	NumberSequenceKeypoint.new(0.4,  0.92),
	NumberSequenceKeypoint.new(1,    1),
})
mist.Size = NumberSequence.new({
	NumberSequenceKeypoint.new(0,   3),
	NumberSequenceKeypoint.new(1,   6),
})
mist.Lifetime = NumberRange.new(3, 5)
mist.Rate = 12
mist.Speed = NumberRange.new(1, 2)
mist.SpreadAngle = Vector2.new(180, 180)
mist.Rotation = NumberRange.new(0, 360)
mist.RotSpeed = NumberRange.new(-8, 8)
mist.EmissionDirection = Enum.NormalId.Top
mist.Enabled = true
mist.Parent = mistHolder

-- Splash particles (ground level)
local splashHolder = makeHolder("RainSplashHolder", Vector3.new(80, 1, 80))
local splashes = Instance.new("ParticleEmitter")
splashes.Name = "Splashes"
splashes.Texture = "rbxasset://textures/particles/smoke_main.dds"
splashes.LightEmission = 0
splashes.LightInfluence = 1
splashes.Color = ColorSequence.new(Color3.fromRGB(200, 215, 230))
splashes.Transparency = NumberSequence.new({
	NumberSequenceKeypoint.new(0,   0.5),
	NumberSequenceKeypoint.new(0.5, 0.75),
	NumberSequenceKeypoint.new(1,   1),
})
splashes.Size = NumberSequence.new({
	NumberSequenceKeypoint.new(0,   0.05),
	NumberSequenceKeypoint.new(0.5, 0.45),
	NumberSequenceKeypoint.new(1,   0.7),
})
splashes.Lifetime = NumberRange.new(0.3, 0.5)
splashes.Rate = 120
splashes.Speed = NumberRange.new(0.2, 0.6)
splashes.SpreadAngle = Vector2.new(180, 180)
splashes.Acceleration = Vector3.new(0, -2, 0)
splashes.EmissionDirection = Enum.NormalId.Top
splashes.Enabled = true
splashes.Parent = splashHolder

-- (Colour grading and sun rays are driven by the server's weather cycle now.)

-- Ambient sound
local rainSound = workspace:FindFirstChild("World") and workspace.World:FindFirstChild("RainAmbience")
if rainSound and rainSound:IsA("Sound") then
	rainSound.Looped = true
	rainSound.Volume = 0
	rainSound:Play()
	TweenService:Create(rainSound, TweenInfo.new(2.5), { Volume = 0.55 }):Play()
end

-- Follow camera each frame so rain reads as ambient weather.
RunService.RenderStepped:Connect(function()
	local camCF = camera and camera.CFrame
	if not camCF then return end
	local cp = camCF.Position
	nearHolder.CFrame  = CFrame.new(cp.X, cp.Y + 45, cp.Z)
	farHolder.CFrame   = CFrame.new(cp.X, cp.Y + 70, cp.Z)
	mistHolder.CFrame  = CFrame.new(cp.X, cp.Y - 2,  cp.Z)
	local hrp = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	local groundY = hrp and (hrp.Position.Y - 2.6) or (cp.Y - 8)
	splashHolder.CFrame = CFrame.new(cp.X, groundY, cp.Z)
end)

-- Weather gate: rain only falls while the server weather is "Rain".
local function applyWeather()
	local raining = workspace:GetAttribute("Weather") == "Rain"
	near.Enabled, far.Enabled, mist.Enabled, splashes.Enabled = raining, raining, raining, raining
	if rainSound and rainSound:IsA("Sound") then
		TweenService:Create(rainSound, TweenInfo.new(3), { Volume = raining and 0.55 or 0 }):Play()
	end
end
workspace:GetAttributeChangedSignal("Weather"):Connect(applyWeather)
applyWeather()
