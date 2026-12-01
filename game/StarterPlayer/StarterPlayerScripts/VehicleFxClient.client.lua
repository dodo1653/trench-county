-- VehicleFxClient: what vehicle damage looks and sounds like (server side: ServerScriptService.VehicleDamage).
--   GameEvents.VehicleFx ("hit" | "tyre" | "explode" | "shatter" | "crash", car, data) -> one-shot effects
--   (2026-10-19: "shatter" = the car's glass bursts into shards with a loud smash, "crash" = a hard hit; fuel pumps
--   (PumpDamage, tag RBXPump) use "hit" / "explode" too and get their own leak / fire / burning-wreck effects below)
--   car attributes (Health/MaxHealth, Burning, Wrecked, Blown_XX) -> lasting effects: engine smoke, fire, a burning
--   wreck, sparks off a rim driven on a flat
-- All textures are our own (rbxfun-assets/textures/vfx.py), sounds from the synthesized "damage" sheet.
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local CS = game:GetService("CollectionService")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")
local player = Players.LocalPlayer
local camera = workspace.CurrentCamera
local GameEvents = RS:WaitForChild("GameEvents")
local Fx = GameEvents:WaitForChild("VehicleFx")
local SoundBank = require(RS:WaitForChild("SoundBank"))

local IMG = function(id) return "rbxassetid://" .. id end
local TEX = {
	smoke = IMG(126352842366332), fire = IMG(84874085472194), spark = IMG(86207064024302), ring = IMG(127103301934571),
	chunk = IMG(128388702446383),
	flame = IMG(138993153257866), flamebase = IMG(111201730105876), glow = IMG(107528166645058), ember = IMG(132118796475508),
}
local NS = NumberSequence.new
local NK = NumberSequenceKeypoint.new
local function CSeq(a, b) return ColorSequence.new(a, b or a) end

local fxFolder = workspace:FindFirstChild("VehicleFx") or Instance.new("Folder")
fxFolder.Name = "VehicleFx"; fxFolder.Parent = workspace

local function anchor(pos, life)
	local p = Instance.new("Part")
	p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.Transparency = 1
	p.Size = Vector3.new(0.2, 0.2, 0.2); p.CFrame = CFrame.new(pos); p.Parent = fxFolder
	if life then Debris:AddItem(p, life) end
	return p
end

local function emitter(parent, props)
	local e = Instance.new("ParticleEmitter")
	e.Rate = 0; e.LockedToPart = false; e.LightInfluence = 0
	for k, v in pairs(props) do e[k] = v end
	e.Parent = parent
	return e
end

local function flip4(e)
	e.FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4
	e.FlipbookMode = Enum.ParticleFlipbookMode.OneShot
	e.FlipbookStartRandom = false
	return e
end

-- a real fire: a dense bed of flame at the source, upright tongues licking up out of it (never spun), a soft heat
-- glow behind, and embers riding the heat. scale 1 = a fire about 3 studs across.
local function flames(parent, scale, out)
	local sc = scale or 1
	local list = out or {}
	table.insert(list, flip4(emitter(parent, {
		Texture = TEX.flamebase, Rate = 12 * sc, LightEmission = 0.9, Brightness = 2.2, ZOffset = 0.4,
		Size = NS({ NK(0, 2.6 * sc), NK(1, 3.4 * sc) }), Transparency = NS({ NK(0, 0.05), NK(1, 0.15) }),
		Lifetime = NumberRange.new(0.55, 0.85), Speed = NumberRange.new(0.4, 1.2), SpreadAngle = Vector2.new(25, 25),
		Rotation = NumberRange.new(-6, 6), Acceleration = Vector3.new(0, 2, 0), EmissionDirection = Enum.NormalId.Top,
	})))
	table.insert(list, flip4(emitter(parent, {
		Texture = TEX.flame, Rate = 24 * sc, LightEmission = 0.9, Brightness = 2.6, ZOffset = 0.6,
		Size = NS({ NK(0, 2.2 * sc), NK(0.5, 3.6 * sc), NK(1, 3.0 * sc) }), Transparency = NS({ NK(0, 0.05), NK(1, 0.2) }),
		Lifetime = NumberRange.new(0.5, 0.9), Speed = NumberRange.new(2.5 * sc, 5 * sc), SpreadAngle = Vector2.new(12, 12),
		Rotation = NumberRange.new(-9, 9), Acceleration = Vector3.new(1.2, 8 * sc, 0.4), Drag = 0.6, EmissionDirection = Enum.NormalId.Top,
	})))
	table.insert(list, emitter(parent, {
		Texture = TEX.glow, Rate = 5, LightEmission = 1, Brightness = 1.4, ZOffset = -0.5,
		Size = NS({ NK(0, 5 * sc), NK(1, 6.5 * sc) }), Transparency = NS({ NK(0, 0.55), NK(1, 1) }),
		Lifetime = NumberRange.new(0.4, 0.7), Speed = NumberRange.new(0, 0.5),
	}))
	table.insert(list, emitter(parent, {
		Texture = TEX.ember, Rate = 9 * sc, LightEmission = 1, Brightness = 3,
		Size = NS({ NK(0, 0.16), NK(1, 0.06) }), Transparency = NS({ NK(0, 0), NK(0.8, 0.2), NK(1, 1) }),
		Lifetime = NumberRange.new(1.5, 3.2), Speed = NumberRange.new(5, 11), SpreadAngle = Vector2.new(28, 28),
		Acceleration = Vector3.new(1.6, 5, 0.6), Drag = 0.5, EmissionDirection = Enum.NormalId.Top,
	}))
	return list
end

local function flip(e, fps)
	e.FlipbookLayout = Enum.ParticleFlipbookLayout.Grid8x8
	e.FlipbookMode = Enum.ParticleFlipbookMode.OneShot
	e.FlipbookStartRandom = false
	return e
end

local function loop(region, at, vol, maxDist)
	local ok, snd = pcall(function() return SoundBank.make("damage", region, at, { Volume = vol or 1, RollOffMaxDistance = maxDist or 160, Looped = true }) end)
	if ok and snd then snd:Play() return snd end
	return nil
end

local function play(region, at, vol, maxDist)
	local ok, snd = pcall(function() return SoundBank.play("damage", region, at, vol or 1) end)
	if ok and typeof(snd) == "Instance" and snd:IsA("Sound") and maxDist then snd.RollOffMaxDistance = maxDist end
	return ok and snd or nil
end

------------------------------------------------------------------ camera shake
local shake = { t = 0, amp = 0 }
RunService:BindToRenderStep("VehicleFxShake", Enum.RenderPriority.Camera.Value + 1, function(dt)
	if shake.t > 0 then
		shake.t = math.max(0, shake.t - dt)
		local a = shake.amp * (shake.t / shake.dur) ^ 2
		local n = os.clock() * 38
		camera.CFrame = camera.CFrame * CFrame.Angles(math.noise(n, 0) * a * 0.06, math.noise(0, n) * a * 0.06, math.noise(n, n) * a * 0.03)
	end
end)
local function kick(pos, radius, amp, dur)
	local d = (camera.CFrame.Position - pos).Magnitude
	if d > radius then return end
	local s = (1 - d / radius) * amp
	if s > shake.amp * (shake.t / math.max(shake.dur or 1, 0.01)) then shake.amp, shake.t, shake.dur = s, dur, dur end
end

------------------------------------------------------------------ one-shot effects
local function sparks(at, dir, count, speed, life)
	local e = emitter(at, {
		Texture = TEX.spark, Orientation = Enum.ParticleOrientation.VelocityParallel,
		Size = NS({ NK(0, 0.22), NK(1, 0.05) }), Transparency = NS({ NK(0, 0), NK(0.7, 0.2), NK(1, 1) }),
		Color = CSeq(Color3.fromRGB(255, 236, 200), Color3.fromRGB(255, 140, 50)), LightEmission = 1,
		Lifetime = NumberRange.new(life * 0.5, life), Speed = NumberRange.new(speed * 0.5, speed),
		SpreadAngle = Vector2.new(40, 40), Acceleration = Vector3.new(0, -50, 0), Drag = 2,
		EmissionDirection = Enum.NormalId.Top,
	})
	at.CFrame = CFrame.lookAt(at.Position, at.Position + dir) * CFrame.Angles(-math.pi / 2, 0, 0)
	e:Emit(count)
end

local function chips(at, color, count, speed, size)
	local e = emitter(at, {
		Texture = TEX.chunk, Size = NS({ NK(0, size), NK(1, size * 0.8) }), Color = CSeq(color),
		Transparency = NS({ NK(0, 0), NK(0.85, 0), NK(1, 1) }), LightInfluence = 1,
		Lifetime = NumberRange.new(0.6, 1.4), Speed = NumberRange.new(speed * 0.4, speed), SpreadAngle = Vector2.new(60, 60),
		Acceleration = Vector3.new(0, -60, 0), Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-400, 400),
		EmissionDirection = Enum.NormalId.Top,
	})
	e:Emit(count)
end

local function puff(at, color, count, size, life, speed)
	flip(emitter(at, {
		Texture = TEX.smoke, Color = CSeq(color), LightInfluence = 0.8,
		Size = NS({ NK(0, size * 0.4), NK(1, size) }), Transparency = NS({ NK(0, 0.35), NK(1, 1) }),
		Lifetime = NumberRange.new(life * 0.7, life), Speed = NumberRange.new(speed * 0.3, speed), SpreadAngle = Vector2.new(70, 70),
		Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-30, 30), Drag = 2.5, Acceleration = Vector3.new(0, 2, 0),
		EmissionDirection = Enum.NormalId.Top,
	})):Emit(count)
end

local function impact(data)
	local pos, n = data.pos, data.normal or Vector3.yAxis
	local a = anchor(pos + n * 0.05, 3)
	if data.kind == "glass" then
		chips(a, Color3.fromRGB(200, 214, 220), 12, 10, 0.12)
		local g = SoundBank.play("glass", "bullet_glass", a, 0.8)
		if g then g.RollOffMaxDistance = 200; g.RollOffMinDistance = 12 end
	else
		sparks(a, n, 9, 28, 0.3)
		chips(a, Color3.fromRGB(70, 66, 62), 4, 9, 0.1)
		local l = Instance.new("PointLight"); l.Color = Color3.fromRGB(255, 200, 140); l.Range = 6; l.Brightness = 3; l.Parent = a
		task.delay(0.05, function() l:Destroy() end)
		play("bullet_metal" .. math.random(1, 3), a, 0.9, 160)
	end
end

local function tyreBurst(car, data)
	local a = anchor(data.pos, 4)
	chips(a, Color3.fromRGB(22, 22, 23), 22, 26, 0.22)
	puff(a, Color3.fromRGB(150, 140, 126), 7, 7, 1.4, 9)
	play("tyre_pop", a, 1, 220)
	kick(data.pos, 30, 0.8, 0.35)
end

local function shockwave(pos)
	local params = RaycastParams.new(); params.FilterType = Enum.RaycastFilterType.Exclude; params.FilterDescendantsInstances = { fxFolder }
	local g = workspace:Raycast(pos + Vector3.new(0, 3, 0), Vector3.new(0, -14, 0), params)
	local y = g and g.Position.Y + 0.15 or pos.Y - 1
	local disc = Instance.new("Part")
	disc.Anchored = true; disc.CanCollide = false; disc.CanQuery = false; disc.CanTouch = false; disc.Transparency = 1
	disc.Size = Vector3.new(2, 0.05, 2); disc.CFrame = CFrame.new(pos.X, y, pos.Z); disc.Parent = fxFolder
	local d = Instance.new("Decal"); d.Texture = TEX.ring; d.Face = Enum.NormalId.Top; d.Color3 = Color3.fromRGB(255, 226, 190); d.Transparency = 0.15; d.Parent = disc
	TweenService:Create(disc, TweenInfo.new(0.55, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), { Size = Vector3.new(70, 0.05, 70) }):Play()
	TweenService:Create(d, TweenInfo.new(0.55, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Transparency = 1 }):Play()
	Debris:AddItem(disc, 0.7)
	-- dust kicked out along the ground
	local dust = anchor(Vector3.new(pos.X, y + 0.8, pos.Z), 6)
	local e = flip(emitter(dust, {
		Texture = TEX.smoke, Color = CSeq(Color3.fromRGB(120, 112, 100)), LightInfluence = 0.9,
		Size = NS({ NK(0, 3), NK(1, 9) }), Transparency = NS({ NK(0, 0.45), NK(1, 1) }),
		Lifetime = NumberRange.new(1.4, 2.4), Speed = NumberRange.new(28, 46), SpreadAngle = Vector2.new(180, 6),
		Drag = 4, Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-20, 20), EmissionDirection = Enum.NormalId.Front,
	}))
	dust.CFrame = CFrame.new(dust.Position) * CFrame.Angles(math.pi / 2, 0, 0)
	e.EmissionDirection = Enum.NormalId.Top
	e.SpreadAngle = Vector2.new(84, 180)
	e:Emit(36)
end

local function debris(pos, car)
	for i = 1, 14 do
		local p = Instance.new("Part")
		local s = 0.25 + math.random() ^ 2 * 1.3
		p.Size = Vector3.new(s, math.max(0.08, s * (0.1 + math.random() * 0.3)), s * (0.4 + math.random() * 0.8))
		p.Material = Enum.Material.Metal
		p.Color = (i % 4 == 0) and Color3.fromRGB(90, 30, 26) or Color3.fromRGB(38 + math.random(0, 14), 36, 34)
		p.CFrame = CFrame.new(pos + Vector3.new(math.random() - 0.5, math.random() * 1.5, math.random() - 0.5) * 3) * CFrame.Angles(math.random() * 6, math.random() * 6, math.random() * 6)
		p.CanQuery = false; p.CanTouch = false; p.CollisionGroup = "CarExit"
		p.Parent = fxFolder
		local dir = Vector3.new(math.random() - 0.5, 0.6 + math.random() * 0.8, math.random() - 0.5).Unit
		p.AssemblyLinearVelocity = dir * (30 + math.random() * 45)
		p.AssemblyAngularVelocity = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 30
		if i <= 4 then
			local a = Instance.new("Attachment"); a.Parent = p
			flip4(emitter(a, {
				Texture = TEX.flame, Rate = 34, Size = NS({ NK(0, 1.6), NK(1, 0.8) }), Transparency = NS({ NK(0, 0.05), NK(1, 0.3) }),
				Lifetime = NumberRange.new(0.3, 0.5), Speed = NumberRange.new(0, 1), LightEmission = 0.9, Brightness = 2.4,
				Rotation = NumberRange.new(-8, 8),
			}))
			flip(emitter(a, {
				Texture = TEX.smoke, Rate = 18, Color = CSeq(Color3.fromRGB(40, 38, 36)), Size = NS({ NK(0, 1), NK(1, 4) }),
				Transparency = NS({ NK(0, 0.4), NK(1, 1) }), Lifetime = NumberRange.new(1, 1.8), Speed = NumberRange.new(0, 1), LightInfluence = 1,
			}))
			task.delay(2.5 + math.random(), function()
				for _, e in ipairs(a:GetChildren()) do e.Enabled = false end
			end)
		end
		Debris:AddItem(p, 14)
	end
end

local function explosion(car, data)
	local pos = data.pos
	local a = anchor(pos + Vector3.new(0, 1.5, 0), 12)
	-- flash
	local l = Instance.new("PointLight"); l.Color = Color3.fromRGB(255, 196, 120); l.Range = 60; l.Brightness = 16; l.Shadows = true; l.Parent = a
	TweenService:Create(l, TweenInfo.new(0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Brightness = 2, Range = 30 }):Play()
	task.delay(6, function() TweenService:Create(l, TweenInfo.new(4), { Brightness = 0 }):Play() end)
	-- hot core
	flip(emitter(a, {
		Texture = TEX.fire, Color = CSeq(Color3.fromRGB(255, 250, 225), Color3.fromRGB(255, 200, 120)), LightEmission = 1,
		Size = NS({ NK(0, 5), NK(1, 10) }), Transparency = NS({ NK(0, 0), NK(1, 1) }),
		Lifetime = NumberRange.new(0.22, 0.4), Speed = NumberRange.new(2, 8), SpreadAngle = Vector2.new(180, 180), Rotation = NumberRange.new(0, 360),
	})):Emit(10)
	-- fireball
	flip(emitter(a, {
		Texture = TEX.fire, LightEmission = 0.9, Size = NS({ NK(0, 4), NK(0.35, 11), NK(1, 15) }), Transparency = NS({ NK(0, 0), NK(0.7, 0.2), NK(1, 1) }),
		Lifetime = NumberRange.new(0.75, 1.25), Speed = NumberRange.new(9, 24), SpreadAngle = Vector2.new(180, 180), Drag = 3.5,
		Acceleration = Vector3.new(0, 14, 0), Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-45, 45),
	})):Emit(30)
	-- black smoke billowing out of the fireball
	flip(emitter(a, {
		Texture = TEX.smoke, Color = CSeq(Color3.fromRGB(28, 26, 24), Color3.fromRGB(66, 62, 58)), LightInfluence = 1,
		Size = NS({ NK(0, 6), NK(1, 24) }), Transparency = NS({ NK(0, 0.15), NK(0.6, 0.45), NK(1, 1) }),
		Lifetime = NumberRange.new(3.5, 6), Speed = NumberRange.new(7, 16), SpreadAngle = Vector2.new(180, 180), Drag = 1.6,
		Acceleration = Vector3.new(2, 6, 1), Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-15, 15),
	})):Emit(26)
	-- sparks and embers
	local s = emitter(a, {
		Texture = TEX.spark, Orientation = Enum.ParticleOrientation.VelocityParallel, LightEmission = 1,
		Size = NS({ NK(0, 0.5), NK(1, 0.15) }), Transparency = NS({ NK(0, 0), NK(0.8, 0.2), NK(1, 1) }),
		Color = CSeq(Color3.fromRGB(255, 225, 170), Color3.fromRGB(255, 110, 40)),
		Lifetime = NumberRange.new(1.2, 2.6), Speed = NumberRange.new(38, 88), SpreadAngle = Vector2.new(180, 180),
		Acceleration = Vector3.new(0, -55, 0), Drag = 0.8,
	})
	s:Emit(80)
	shockwave(pos)
	debris(pos + Vector3.new(0, 2, 0), car)
	play("explosion", a, 1, 900)
	kick(pos, 90, 3.2, 1.1)
	-- a heat-white flash if you're close
	local d = (camera.CFrame.Position - pos).Magnitude
	if d < 70 then
		local cc = Instance.new("ColorCorrectionEffect"); cc.Brightness = 0.25 * (1 - d / 70); cc.TintColor = Color3.fromRGB(255, 230, 200); cc.Parent = camera
		TweenService:Create(cc, TweenInfo.new(0.6), { Brightness = 0, TintColor = Color3.new(1, 1, 1) }):Play()
		Debris:AddItem(cc, 0.7)
	end
end

-- the glass goes: real shards out of every window opening, glitter, and a smash you hear down the street
local function glassBurst(car, data)
	local zones = data.zones or { data.pos }
	if #zones == 0 then zones = { data.pos } end
	local dir = data.dir or Vector3.zero
	local tint = Color3.fromRGB(150, 168, 176)
	local centre = (car and car:IsA("Model")) and car:GetPivot().Position or nil
	for zi, z in ipairs(zones) do
		local a = anchor(z, 3)
		chips(a, Color3.fromRGB(205, 220, 226), 14, 14, 0.14)
		for i = 1, 7 do
			local s = Instance.new("WedgePart")
			s.Name = "Shard"; s.Material = Enum.Material.Glass; s.Color = tint; s.Transparency = 0.45
			s.Size = Vector3.new(0.04, 0.15 + math.random() * 0.4, 0.15 + math.random() * 0.4)
			s.CanCollide = true; s.CanQuery = false; s.CanTouch = false; s.CastShadow = false; s.CollisionGroup = "CarExit"
			s.CFrame = CFrame.new(z + Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 1.6) * CFrame.Angles(math.random() * 6.28, math.random() * 6.28, math.random() * 6.28)
			s.Parent = fxFolder
			local out = centre and (z - centre) * Vector3.new(1, 0, 1) or Vector3.zero
			out = out.Magnitude > 0.1 and out.Unit or Vector3.zero
			s.AssemblyLinearVelocity = out * (4 + math.random() * 6) + dir * (3 + math.random() * 6) + Vector3.new(0, 2 + math.random() * 5, 0)
			s.AssemblyAngularVelocity = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 30
			Debris:AddItem(s, 7 + math.random() * 3)
		end
		if zi <= 2 then
			local snd = SoundBank.play("glass", zi == 1 and "shatter_big" or "shatter_small", a, data.loud and 1.0 or 0.8, 0.94 + math.random() * 0.12)
			if snd then snd.RollOffMinDistance = 18; snd.RollOffMaxDistance = 320 end
		end
	end
	kick(data.pos or zones[1], 40, data.loud and 1.2 or 0.5, 0.35)
end

-- a hard hit: a crunch of metal, sparks and grit off the body, a jolt when you are in the car or close by
local function crashFx(car, data)
	local a = anchor(data.pos, 3)
	local k = math.clamp((data.lost or 15) / 40, 0.3, 1.4)
	sparks(a, Vector3.yAxis, math.floor(14 * k), 34, 0.45)
	chips(a, Color3.fromRGB(60, 58, 56), math.floor(10 * k), 16, 0.16)
	puff(a, Color3.fromRGB(130, 124, 116), math.max(1, math.floor(4 * k)), 5, 1.2, 6)
	for i = 1, (data.bad and 3 or 2) do
		local snd = play("bullet_metal" .. math.random(1, 3), a, math.clamp(0.8 + k * 0.7, 0.8, 1.8), 260)
		if snd then snd.PlaybackSpeed = 0.42 + math.random() * 0.12 + i * 0.03; snd.RollOffMinDistance = 14 end
	end
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	local seated = hum and hum.SeatPart and car and hum.SeatPart:IsDescendantOf(car)
	kick(data.pos, 60, (seated and 2.2 or 1.0) * k, 0.45)
end

Fx.OnClientEvent:Connect(function(kind, car, data)
	if kind == "hit" then impact(data)
	elseif kind == "tyre" then tyreBurst(car, data)
	elseif kind == "explode" then
		explosion(car, data)
		if data.big then
			-- a fuel pump: a taller second fireball off the spilled fuel
			task.delay(0.12, function() explosion(nil, { pos = data.pos + Vector3.new(0, 6, 0) }) end)
		end
	elseif kind == "shatter" then glassBurst(car, data)
	elseif kind == "crash" then crashFx(car, data) end
end)

------------------------------------------------------------------ lasting effects per car (from attributes)
local state = {}          -- [car] = { stage, holder, emitters..., sound, rim = {corner = {e, snd}} }

local function engineBay(car)
	local root = car.PrimaryPart
	if not root then return nil end
	local fl, fr = root:FindFirstChild("WheelFL"), root:FindFirstChild("WheelFR")
	local mid = (fl and fr) and (fl.Position + fr.Position) / 2 or Vector3.new(0, 0, -root.Size.Z * 0.3)
	return mid + Vector3.new(0, 2.4, -0.6), (fl and fr) and ((root:FindFirstChild("WheelRL").Position + root:FindFirstChild("WheelRR").Position) / 2) or nil
end

local function stageOf(car)
	if car:GetAttribute("Wrecked") then return 4 end
	local maxH = car:GetAttribute("MaxHealth")
	local h = car:GetAttribute("Health")
	if not maxH or not h then return 0 end
	local f = h / maxH
	if car:GetAttribute("Burning") or f <= 0.25 then return 3 end
	if f <= 0.35 then return 2 end
	if f <= 0.5 then return 1 end
	return 0
end

local function clearStage(st)
	for _, o in ipairs(st.objs or {}) do if o.Parent then o:Destroy() end end
	st.objs = {}
	if st.sound then st.sound:Destroy(); st.sound = nil end
end

local function attachAt(car, localPos)
	local root = car.PrimaryPart
	local a = Instance.new("Attachment"); a.Position = localPos; a.Parent = root
	return a
end

local function applyStage(car, st, stage)
	clearStage(st)
	st.stage = stage
	if stage == 0 then return end
	local bay = engineBay(car)
	if not bay then return end
	local a = attachAt(car, bay)
	table.insert(st.objs, a)
	if stage <= 2 then
		local dark = stage == 2
		table.insert(st.objs, flip(emitter(a, {
			Texture = TEX.smoke, Rate = dark and 10 or 6,
			Color = CSeq(dark and Color3.fromRGB(70, 68, 66) or Color3.fromRGB(170, 170, 168), dark and Color3.fromRGB(110, 108, 104) or Color3.fromRGB(200, 200, 198)),
			LightInfluence = 1, Size = NS({ NK(0, 1.2), NK(1, dark and 9 or 6) }), Transparency = NS({ NK(0, dark and 0.35 or 0.55), NK(1, 1) }),
			Lifetime = NumberRange.new(1.6, 2.8), Speed = NumberRange.new(3, 6), SpreadAngle = Vector2.new(18, 18),
			Acceleration = Vector3.new(1.5, 3, 0), Drag = 1.2, Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-25, 25),
		})))
		return
	end
	-- on fire (3) or a burning wreck (4)
	local wreck = stage == 4
	local spots = { a }
	if wreck then
		local root = car.PrimaryPart
		table.insert(spots, attachAt(car, Vector3.new(0, 2.2, 0)))
		table.insert(spots, attachAt(car, Vector3.new(0, 1.6, root.Size.Z * 0.32)))
		for i = 2, #spots do table.insert(st.objs, spots[i]) end
	end
	for i, s in ipairs(spots) do
		local big = wreck and (i == 2 and 1.3 or 1.0) or 0.7
		flames(s, big, st.objs)
		table.insert(st.objs, flip(emitter(s, {
			Texture = TEX.smoke, Rate = 6 * big, Color = CSeq(Color3.fromRGB(24, 22, 20), Color3.fromRGB(60, 56, 52)), LightInfluence = 1,
			Size = NS({ NK(0, 4 * big), NK(1, 18 * big) }), Transparency = NS({ NK(0, 0.25), NK(1, 1) }),
			Lifetime = NumberRange.new(4.5, 7.5), Speed = NumberRange.new(7, 11), SpreadAngle = Vector2.new(12, 12),
			Acceleration = Vector3.new(2.5, 3, 1), Drag = 0.6, Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-12, 12),
		})))
	end
	local l = Instance.new("PointLight"); l.Color = Color3.fromRGB(255, 150, 70); l.Range = wreck and 26 or 16; l.Brightness = 2.5; l.Shadows = true; l.Parent = a
	table.insert(st.objs, l)
	st.light = l
	st.sound = loop("fire_loop", a, wreck and 0.9 or 0.6, 160)
	if wreck then
		-- the fire dies down to smoke after a while
		task.delay(40, function()
			if st.stage ~= 4 then return end
			for _, o in ipairs(st.objs) do
				if o:IsA("ParticleEmitter") and (o.Texture == TEX.flame or o.Texture == TEX.flamebase or o.Texture == TEX.ember) then o.Rate *= 0.3 end
			end
			if st.light then TweenService:Create(st.light, TweenInfo.new(10), { Brightness = 0.4 }):Play() end
		end)
	end
end

-- sparks off a rim driven on a flat tyre
local function rimSparks(car, st, dt)
	st.rim = st.rim or {}
	local root = car.PrimaryPart
	if not root then return end
	local speed = root.AssemblyLinearVelocity.Magnitude
	for _, c in ipairs({ "FL", "FR", "RL", "RR" }) do
		local blown = car:GetAttribute("Blown_" .. c) and not car:GetAttribute("Wrecked")
		local r = st.rim[c]
		if blown and not r then
			local hub = root:FindFirstChild("Wheel" .. c)
			if hub then
				local a = Instance.new("Attachment"); a.Name = "RimSpark"; a.Parent = root
				local e = emitter(a, {
					Texture = TEX.spark, Orientation = Enum.ParticleOrientation.VelocityParallel, LightEmission = 1,
					Size = NS({ NK(0, 0.16), NK(1, 0.04) }), Color = CSeq(Color3.fromRGB(255, 230, 180), Color3.fromRGB(255, 120, 40)),
					Lifetime = NumberRange.new(0.15, 0.35), Speed = NumberRange.new(14, 26), SpreadAngle = Vector2.new(25, 25),
					Acceleration = Vector3.new(0, -40, 0), Transparency = NS({ NK(0, 0), NK(1, 1) }), EmissionDirection = Enum.NormalId.Back,
				})
				local snd = loop("rim_scrape", a, 0, 120)
				r = { a = a, e = e, snd = snd, hub = hub }
				st.rim[c] = r
			end
		elseif not blown and r then
			r.a:Destroy(); if r.snd then r.snd:Destroy() end
			st.rim[c] = nil
		end
		if r then
			-- hub attachments are in chassis space; a flat sits the rim ~1 stud above the road
			r.a.Position = r.hub.Position - Vector3.new(0, 1.05, 0)
			local on = speed > 6
			r.e.Rate = on and math.clamp(speed * 2.2, 10, 120) or 0
			if r.snd then r.snd.Volume = on and math.clamp(speed / 60, 0.1, 0.7) or 0 end
		end
	end
end

local function track(car)
	if state[car] then return end
	local st = { stage = 0, objs = {} }
	state[car] = st
	local function refresh()
		local s = stageOf(car)
		if s ~= st.stage then applyStage(car, st, s) end
	end
	car:GetAttributeChangedSignal("Health"):Connect(refresh)
	car:GetAttributeChangedSignal("Burning"):Connect(refresh)
	car:GetAttributeChangedSignal("Wrecked"):Connect(refresh)
	refresh()
	car.AncestryChanged:Connect(function()
		if not car:IsDescendantOf(workspace) then
			clearStage(st)
			for _, r in pairs(st.rim or {}) do if r.snd then r.snd:Destroy() end end
			state[car] = nil
		end
	end)
end
for _, c in ipairs(CS:GetTagged("RBXCar")) do if c:IsDescendantOf(workspace) then track(c) end end
CS:GetInstanceAddedSignal("RBXCar"):Connect(function(c) if c:IsDescendantOf(workspace) then track(c) end end)

RunService.Heartbeat:Connect(function(dt)
	for car, st in pairs(state) do
		if car.Parent then
			rimSparks(car, st, dt)
			if st.light and st.stage >= 3 then st.light.Brightness = (st.stage == 4 and 2.6 or 1.8) + math.noise(os.clock() * 6, 0) * 1.2 end
		end
	end
end)

------------------------------------------------------------------ fuel pumps (PumpDamage): leak, fire, a burning wreck
local pumpState = {}
local function pumpStage(p)
	if p:GetAttribute("Wrecked") then return 4 end
	local maxH, h = p:GetAttribute("MaxHealth"), p:GetAttribute("Health")
	if not maxH or not h then return 0 end
	if p:GetAttribute("Burning") or h / maxH <= 0.3 then return 3 end
	if h / maxH <= 0.6 then return 1 end
	return 0
end
local function pumpApply(p, st, stage)
	clearStage(st)
	st.stage = stage
	st.light = nil
	if stage == 0 then return end
	local pos = p:GetAttribute("FxPos") or p:GetPivot().Position
	local a = anchor(pos + Vector3.new(0, 0.5, 0))
	table.insert(st.objs, a)
	if stage == 1 then
		-- a split line: fuel spitting out and a shimmer of vapour, with a hiss
		table.insert(st.objs, emitter(a, {
			Texture = TEX.spark, Rate = 26, Color = CSeq(Color3.fromRGB(214, 190, 120)), LightInfluence = 1, Transparency = NS({ NK(0, 0.35), NK(1, 1) }),
			Size = NS({ NK(0, 0.1), NK(1, 0.05) }), Lifetime = NumberRange.new(0.5, 0.9), Speed = NumberRange.new(6, 11),
			SpreadAngle = Vector2.new(25, 25), Acceleration = Vector3.new(0, -40, 0), EmissionDirection = Enum.NormalId.Right,
			Orientation = Enum.ParticleOrientation.VelocityParallel,
		}))
		table.insert(st.objs, flip(emitter(a, {
			Texture = TEX.smoke, Rate = 4, Color = CSeq(Color3.fromRGB(220, 216, 200)), LightInfluence = 1,
			Size = NS({ NK(0, 1), NK(1, 4) }), Transparency = NS({ NK(0, 0.8), NK(1, 1) }), Lifetime = NumberRange.new(1.5, 2.5),
			Speed = NumberRange.new(0.5, 1.5), Acceleration = Vector3.new(0.5, 1, 0),
		})))
		st.sound = loop("fire_loop", a, 0.15, 60)
		if st.sound then st.sound.PlaybackSpeed = 1.8 end
		return
	end
	local wreck = stage == 4
	local big = wreck and 1.5 or 1.0
	flames(a, big, st.objs)
	table.insert(st.objs, flip(emitter(a, {
		Texture = TEX.smoke, Rate = 7 * big, Color = CSeq(Color3.fromRGB(22, 20, 18), Color3.fromRGB(58, 54, 50)), LightInfluence = 1,
		Size = NS({ NK(0, 4 * big), NK(1, 20 * big) }), Transparency = NS({ NK(0, 0.25), NK(1, 1) }),
		Lifetime = NumberRange.new(4.5, 8), Speed = NumberRange.new(8, 12), SpreadAngle = Vector2.new(12, 12),
		Acceleration = Vector3.new(2.5, 3, 1), Drag = 0.6, Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-12, 12),
	})))
	local l = Instance.new("PointLight"); l.Color = Color3.fromRGB(255, 150, 70); l.Range = wreck and 34 or 20; l.Brightness = 3; l.Shadows = true; l.Parent = a
	table.insert(st.objs, l); st.light = l
	st.sound = loop("fire_loop", a, wreck and 1.0 or 0.7, 180)
	if wreck then
		task.delay(60, function()
			if st.stage ~= 4 then return end
			for _, o in ipairs(st.objs) do
				if o:IsA("ParticleEmitter") and (o.Texture == TEX.flame or o.Texture == TEX.flamebase or o.Texture == TEX.ember) then o.Rate *= 0.3 end
			end
			if st.light then TweenService:Create(st.light, TweenInfo.new(10), { Brightness = 0.5 }):Play() end
		end)
	end
end
local function trackPump(p)
	if pumpState[p] then return end
	local st = { stage = 0, objs = {} }
	pumpState[p] = st
	local function refresh()
		local s = pumpStage(p)
		if s ~= st.stage then pumpApply(p, st, s) end
	end
	for _, n in ipairs({ "Health", "Burning", "Wrecked" }) do p:GetAttributeChangedSignal(n):Connect(refresh) end
	refresh()
	p.AncestryChanged:Connect(function()
		if not p:IsDescendantOf(workspace) then clearStage(st); pumpState[p] = nil end
	end)
end
for _, p in ipairs(CS:GetTagged("RBXPump")) do trackPump(p) end
CS:GetInstanceAddedSignal("RBXPump"):Connect(trackPump)
RunService.Heartbeat:Connect(function()
	for _, st in pairs(pumpState) do
		if st.light and st.stage >= 3 then st.light.Brightness = (st.stage == 4 and 3 or 2) + math.noise(os.clock() * 6, 1) * 1.2 end
	end
end)
