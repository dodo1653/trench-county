-- WeaponClient: input, local feel (flash/tracer/recoil/sound), ammo HUD, and FX for other players' shots.
-- The server (WeaponService) is authoritative for ammo, rate, hits and damage.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")

local player = Players.LocalPlayer
local mouse = player:GetMouse()
local GameEvents = ReplicatedStorage:WaitForChild("GameEvents")
local Catalog = require(ReplicatedStorage:WaitForChild("WeaponCatalog"))
local WeaponFire = GameEvents:WaitForChild("WeaponFire")
local WeaponReload = GameEvents:WaitForChild("WeaponReload")
local WeaponFx = GameEvents:WaitForChild("WeaponFx")
local WeaponAmmo = GameEvents:WaitForChild("WeaponAmmo")

local fxFolder = Instance.new("Folder")
fxFolder.Name = "WeaponFX"
fxFolder.Parent = workspace

------------------------------------------------------------------ HUD
local gui = Instance.new("ScreenGui")
gui.Name = "WeaponHud"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.Enabled = false
gui.Parent = player:WaitForChild("PlayerGui")

local panel = Instance.new("Frame")
panel.AnchorPoint = Vector2.new(1, 1)
panel.Position = UDim2.new(1, -24, 1, -96)
panel.Size = UDim2.fromOffset(220, 64)
panel.BackgroundColor3 = Color3.fromRGB(14, 15, 17)
panel.BackgroundTransparency = 0.15
panel.Parent = gui
Instance.new("UICorner", panel).CornerRadius = UDim.new(0, 10)
local stroke = Instance.new("UIStroke", panel); stroke.Color = Color3.fromRGB(196, 158, 92); stroke.Transparency = 0.55; stroke.Thickness = 1

local nameLbl = Instance.new("TextLabel")
nameLbl.BackgroundTransparency = 1
nameLbl.Position = UDim2.fromOffset(14, 8)
nameLbl.Size = UDim2.new(1, -28, 0, 16)
nameLbl.Font = Enum.Font.GothamBold
nameLbl.TextSize = 12
nameLbl.TextColor3 = Color3.fromRGB(196, 158, 92)
nameLbl.TextXAlignment = Enum.TextXAlignment.Left
nameLbl.Parent = panel

local ammoLbl = Instance.new("TextLabel")
ammoLbl.BackgroundTransparency = 1
ammoLbl.Position = UDim2.fromOffset(14, 24)
ammoLbl.Size = UDim2.new(1, -28, 0, 32)
ammoLbl.Font = Enum.Font.GothamBlack
ammoLbl.TextSize = 26
ammoLbl.TextColor3 = Color3.fromRGB(236, 236, 240)
ammoLbl.TextXAlignment = Enum.TextXAlignment.Left
ammoLbl.RichText = true
ammoLbl.Parent = panel

local hint = Instance.new("TextLabel")
hint.BackgroundTransparency = 1
hint.AnchorPoint = Vector2.new(1, 0)
hint.Position = UDim2.new(1, -14, 0, 30)
hint.Size = UDim2.fromOffset(90, 20)
hint.Font = Enum.Font.GothamMedium
hint.TextSize = 11
hint.TextColor3 = Color3.fromRGB(150, 150, 160)
hint.TextXAlignment = Enum.TextXAlignment.Right
hint.Text = "R  reload"
hint.Parent = panel

local cross = Instance.new("Frame")
cross.AnchorPoint = Vector2.new(0.5, 0.5)
cross.Size = UDim2.fromOffset(4, 4)
cross.BackgroundColor3 = Color3.fromRGB(240, 240, 240)
cross.Parent = gui
Instance.new("UICorner", cross).CornerRadius = UDim.new(1, 0)
local hitMark = Instance.new("TextLabel")
hitMark.AnchorPoint = Vector2.new(0.5, 0.5)
hitMark.Size = UDim2.fromOffset(28, 28)
hitMark.BackgroundTransparency = 1
hitMark.Font = Enum.Font.GothamBold
hitMark.Text = "×"
hitMark.TextSize = 26
hitMark.TextColor3 = Color3.fromRGB(255, 90, 80)
hitMark.TextTransparency = 1
hitMark.Parent = gui

------------------------------------------------------------------ state
local current = nil -- { tool, item, ammo, reloading }
local ammoById = {}
local triggerDown = false
local lastShot = 0

local function refreshHud()
	if not current then gui.Enabled = false; UserInputService.MouseIconEnabled = true; return end
	gui.Enabled = true
	nameLbl.Text = string.upper(current.item.name)
	if current.reloading then
		ammoLbl.Text = "<font color='#c49e5c'>RELOADING</font>"
	else
		local a = ammoById[current.item.id] or current.item.mag
		ammoLbl.Text = string.format("%d <font size='16' color='#8a8a96'>/ %d</font>", a, current.item.mag)
	end
end

local function playSound(id, parent, volume, pitch)
	if not id then return end
	local s = Instance.new("Sound")
	s.SoundId = id
	s.Volume = volume or 0.8
	s.PlaybackSpeed = pitch or 1
	s.RollOffMaxDistance = 300
	s.Parent = parent or workspace
	s:Play()
	Debris:AddItem(s, 4)
end

------------------------------------------------------------------ FX
local function tracer(from, to, own)
	local dist = (to - from).Magnitude
	if dist < 0.5 then return end
	local p = Instance.new("Part")
	p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.CastShadow = false
	p.Material = Enum.Material.Neon
	p.Color = Color3.fromRGB(255, 224, 170)
	p.Size = Vector3.new(0.07, 0.07, dist)
	p.CFrame = CFrame.lookAt((from + to) / 2, to)
	p.Transparency = own and 0.35 or 0.45
	p.Parent = fxFolder
	TweenService:Create(p, TweenInfo.new(0.08), { Transparency = 1 }):Play()
	Debris:AddItem(p, 0.12)
end

local function impact(pos, normal, flesh)
	local a = Instance.new("Part")
	a.Anchored = true; a.CanCollide = false; a.CanQuery = false; a.CanTouch = false
	a.Transparency = 1
	a.Size = Vector3.new(0.2, 0.2, 0.2)
	a.CFrame = CFrame.lookAt(pos, pos + normal)
	a.Parent = fxFolder
	local pe = Instance.new("ParticleEmitter")
	pe.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	pe.Color = ColorSequence.new(flesh and Color3.fromRGB(150, 20, 20) or Color3.fromRGB(255, 210, 150))
	pe.Size = NumberSequence.new(flesh and 0.35 or 0.2, 0)
	pe.Lifetime = NumberRange.new(0.12, 0.25)
	pe.Speed = NumberRange.new(6, 14)
	pe.SpreadAngle = Vector2.new(35, 35)
	pe.EmissionDirection = Enum.NormalId.Front
	pe.LightEmission = flesh and 0 or 0.8
	pe.Enabled = false
	pe.Parent = a
	pe:Emit(flesh and 10 or 6)
	if not flesh then
		local dust = pe:Clone()
		dust.Texture = "rbxasset://textures/particles/smoke_main.dds"
		dust.Color = ColorSequence.new(Color3.fromRGB(120, 116, 110))
		dust.Size = NumberSequence.new(0.4, 1.2)
		dust.Transparency = NumberSequence.new(0.5, 1)
		dust.Lifetime = NumberRange.new(0.4, 0.7)
		dust.Speed = NumberRange.new(2, 4)
		dust.LightEmission = 0
		dust.Parent = a
		dust:Emit(3)
	end
	Debris:AddItem(a, 1)
end

local function muzzleFlash(tool)
	local handle = tool:FindFirstChild("Handle")
	local att = handle and handle:FindFirstChild("Muzzle")
	if not att then return end
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 196, 120)
	light.Brightness = 4
	light.Range = 10
	light.Parent = att
	local pe = Instance.new("ParticleEmitter")
	pe.Texture = "rbxasset://textures/particles/fire_main.dds"
	pe.Color = ColorSequence.new(Color3.fromRGB(255, 210, 140))
	pe.LightEmission = 1
	pe.Size = NumberSequence.new(0.6, 0)
	pe.Lifetime = NumberRange.new(0.04, 0.06)
	pe.Speed = NumberRange.new(2, 4)
	pe.Enabled = false
	pe.Parent = att
	pe:Emit(4)
	Debris:AddItem(light, 0.05)
	Debris:AddItem(pe, 0.2)
end

local function muzzlePos(tool)
	local handle = tool:FindFirstChild("Handle")
	local att = handle and handle:FindFirstChild("Muzzle")
	return att and att.WorldPosition or (handle and handle.Position)
end

------------------------------------------------------------------ firing
local rng = Random.new()
local function spreadDir(dir, deg)
	local r = math.rad(deg)
	local cf = CFrame.lookAt(Vector3.zero, dir)
	return (cf * CFrame.Angles(rng:NextNumber(-r, r), rng:NextNumber(-r, r), 0)).LookVector
end

local function fireOnce()
	if not current or current.reloading then return end
	local item = current.item
	local now = os.clock()
	if now - lastShot < 60 / item.rpm then return end
	local ammo = ammoById[item.id] or item.mag
	if ammo <= 0 then
		playSound(Catalog.Sounds.equip, workspace.CurrentCamera, 0.4, 1.6)
		return
	end
	lastShot = now
	ammoById[item.id] = ammo - 1
	local tool = current.tool
	local char = player.Character
	local head = char and char:FindFirstChild("Head")
	if not head then return end
	local from = muzzlePos(tool) or head.Position
	local target = mouse.Hit.Position
	local aimDir = (target - head.Position)
	if aimDir.Magnitude < 1 then aimDir = workspace.CurrentCamera.CFrame.LookVector end
	aimDir = aimDir.Unit
	local dirs = {}
	for i = 1, item.pellets do dirs[i] = spreadDir(aimDir, item.spread) end
	-- local prediction: tracers + flash + sound immediately
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { char, fxFolder }
	for _, d in ipairs(dirs) do
		local r = workspace:Raycast(head.Position, d * item.range, params)
		tracer(from, r and r.Position or head.Position + d * item.range, true)
	end
	muzzleFlash(tool)
	playSound(Catalog.Sounds.shot[item.id], tool:FindFirstChild("Handle"), 0.9, rng:NextNumber(0.95, 1.05))
	-- recoil kick
	local cam = workspace.CurrentCamera
	local kick = math.clamp(item.damage / 40, 0.15, 1.2)
	cam.CFrame = cam.CFrame * CFrame.Angles(math.rad(kick), math.rad(rng:NextNumber(-kick, kick) * 0.4), 0)
	WeaponFire:FireServer(item.id, head.Position, dirs)
	refreshHud()
	if ammoById[item.id] <= 0 then
		-- auto reload on empty
		task.delay(0.15, function()
			if current and current.item.id == item.id then
				current.reloading = true
				refreshHud()
				playSound(Catalog.Sounds.reload, tool:FindFirstChild("Handle"), 0.7)
				WeaponReload:FireServer(item.id)
			end
		end)
	end
end

local function reload()
	if not current or current.reloading then return end
	local item = current.item
	if (ammoById[item.id] or item.mag) >= item.mag then return end
	current.reloading = true
	refreshHud()
	playSound(Catalog.Sounds.reload, current.tool:FindFirstChild("Handle"), 0.7)
	WeaponReload:FireServer(item.id)
end

WeaponAmmo.OnClientEvent:Connect(function(id, ammo, mag)
	ammoById[id] = ammo
	if current and current.item.id == id then
		if ammo >= mag then current.reloading = false end
		refreshHud()
	end
end)

-- other players' shots (own shots were already drawn locally)
WeaponFx.OnClientEvent:Connect(function(shooter, id, origin, hits)
	local own = shooter == player
	local tool = shooter.Character and shooter.Character:FindFirstChildOfClass("Tool")
	local from = tool and muzzlePos(tool) or origin
	for _, h in ipairs(hits) do
		if not own then tracer(from, h[1], false) end
		if h[4] then impact(h[1], h[2], h[3]) end
		if own and h[3] then
			hitMark.TextTransparency = 0
			TweenService:Create(hitMark, TweenInfo.new(0.25), { TextTransparency = 1 }):Play()
			playSound(Catalog.Sounds.hit, workspace.CurrentCamera, 0.35, 1.4)
		end
	end
	if not own and tool then
		muzzleFlash(tool)
		playSound(Catalog.Sounds.shot[id], tool:FindFirstChild("Handle"), 0.9)
	end
end)

------------------------------------------------------------------ equip tracking
-- tools move between Backpack and Character; bind each instance once
local boundTools = setmetatable({}, { __mode = "k" })
local function bindTool(tool)
	if boundTools[tool] then return end
	boundTools[tool] = true
	local id = tool:GetAttribute("WeaponId")
	local item = id and Catalog.Get(id)
	if not item then return end
	tool.Equipped:Connect(function()
		current = { tool = tool, item = item, reloading = false }
		UserInputService.MouseIconEnabled = true
		mouse.Icon = "rbxasset://textures/GunCursor.png"
		playSound(Catalog.Sounds.equip, tool:FindFirstChild("Handle"), 0.6)
		refreshHud()
	end)
	tool.Unequipped:Connect(function()
		if current and current.tool == tool then current = nil end
		triggerDown = false
		mouse.Icon = ""
		refreshHud()
	end)
	tool.Activated:Connect(function()
		triggerDown = true
		fireOnce()
	end)
	tool.Deactivated:Connect(function() triggerDown = false end)
end

local function watch(container)
	for _, t in ipairs(container:GetChildren()) do if t:IsA("Tool") then bindTool(t) end end
	container.ChildAdded:Connect(function(t) if t:IsA("Tool") then bindTool(t) end end)
end
local bound = setmetatable({}, { __mode = "k" })
local function watchOnce(c) if c and not bound[c] then bound[c] = true; watch(c) end end
player.CharacterAdded:Connect(function(char)
	current = nil; refreshHud()
	watchOnce(player:WaitForChild("Backpack"))
	watchOnce(char)
end)
if player.Character then watchOnce(player.Character) end
watchOnce(player:WaitForChild("Backpack"))


UserInputService.InputBegan:Connect(function(input, gp)
	if gp then return end
	if input.KeyCode == Enum.KeyCode.R then reload() end
end)

RunService.RenderStepped:Connect(function()
	if current and triggerDown and current.item.auto then fireOnce() end
	if gui.Enabled then
		local p = UserInputService:GetMouseLocation()
		cross.Position = UDim2.fromOffset(p.X, p.Y)
		hitMark.Position = UDim2.fromOffset(p.X, p.Y)
	end
end)
