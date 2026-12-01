-- CombatClient: hotbar, over-the-shoulder camera + ADS, sprint/crouch, two-handed R6 posing (all armed players),
-- firing with recoil, and the combat HUD (health, ammo, crosshair, kill popups, damage vignette, healing).
-- WeaponService (server) is authoritative for ammo, rate, hits, damage, healing and inventory.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local StarterGui = game:GetService("StarterGui")
local Debris = game:GetService("Debris")

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera
local GameEvents = ReplicatedStorage:WaitForChild("GameEvents")
local Catalog = require(ReplicatedStorage:WaitForChild("WeaponCatalog"))
local WeaponFire = GameEvents:WaitForChild("WeaponFire")
local WeaponReload = GameEvents:WaitForChild("WeaponReload")
local WeaponFx = GameEvents:WaitForChild("WeaponFx")
local WeaponAmmo = GameEvents:WaitForChild("WeaponAmmo")
local AimSync = GameEvents:WaitForChild("AimSync")
local HealUse = GameEvents:WaitForChild("HealUse")
local CombatFeed = GameEvents:WaitForChild("CombatFeed")

task.spawn(function()
	for _ = 1, 20 do
		if pcall(function() StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, false) end) then break end
		task.wait(0.5)
	end
end)

local fxFolder = workspace:FindFirstChild("WeaponFX") or Instance.new("Folder")
fxFolder.Name = "WeaponFX"; fxFolder.Parent = workspace

local GOLD = Color3.fromRGB(198, 160, 98)
local WHITE = Color3.fromRGB(236, 236, 238)
local DIM = Color3.fromRGB(150, 150, 156)
local PANEL = Color3.fromRGB(14, 14, 16)
local RED = Color3.fromRGB(214, 58, 52)
local SANS = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Medium)
local SANS_B = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Bold)
local MONO = Font.new("rbxasset://fonts/families/RobotoMono.json", Enum.FontWeight.Bold)

local function new(class, props, parent)
	local o = Instance.new(class)
	for k, v in pairs(props) do o[k] = v end
	o.Parent = parent
	return o
end

------------------------------------------------------------------ HUD
local gui = new("ScreenGui", { Name = "CombatHud", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 20, ZIndexBehavior = Enum.ZIndexBehavior.Sibling }, player:WaitForChild("PlayerGui"))
local hudScale = new("UIScale", {}, gui)
local function rescale()
	local vp = camera.ViewportSize
	hudScale.Scale = math.clamp(math.min(vp.X / 1600, vp.Y / 900), 0.6, 1.25)
end
rescale(); camera:GetPropertyChangedSignal("ViewportSize"):Connect(rescale)

-- damage vignette: four soft red edges
local vignette = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 0 }, gui)
local edges = {}
for i, spec in ipairs({ { UDim2.fromScale(0, 0), UDim2.fromScale(1, 0.22), 90 }, { UDim2.fromScale(0, 0.78), UDim2.fromScale(1, 0.22), -90 },
	{ UDim2.fromScale(0, 0), UDim2.fromScale(0.18, 1), 0 }, { UDim2.fromScale(0.82, 0), UDim2.fromScale(0.18, 1), 180 } }) do
	local f = new("Frame", { Position = spec[1], Size = spec[2], BackgroundColor3 = Color3.fromRGB(150, 0, 0), BorderSizePixel = 0, BackgroundTransparency = 0 }, vignette)
	new("UIGradient", { Rotation = spec[3], Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 1) }) }, f)
	edges[i] = f
end
local vignetteLevel = 0

-- health (bottom left)
local healthPanel = new("Frame", { AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 28, 1, -28), Size = UDim2.fromOffset(220, 46), BackgroundColor3 = PANEL, BackgroundTransparency = 0.25, BorderSizePixel = 0 }, gui)
new("UICorner", { CornerRadius = UDim.new(0, 6) }, healthPanel)
new("TextLabel", { BackgroundTransparency = 1, Position = UDim2.fromOffset(14, 6), Size = UDim2.fromOffset(120, 14), Text = "HEALTH", FontFace = SANS_B, TextSize = 11, TextColor3 = DIM, TextXAlignment = Enum.TextXAlignment.Left }, healthPanel)
local hpText = new("TextLabel", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -14, 0, 4), Size = UDim2.fromOffset(80, 16), Text = "100", FontFace = MONO, TextSize = 15, TextColor3 = WHITE, TextXAlignment = Enum.TextXAlignment.Right }, healthPanel)
local hpTrack = new("Frame", { Position = UDim2.fromOffset(14, 26), Size = UDim2.new(1, -28, 0, 8), BackgroundColor3 = Color3.fromRGB(40, 40, 44), BorderSizePixel = 0 }, healthPanel)
new("UICorner", { CornerRadius = UDim.new(1, 0) }, hpTrack)
local hpLag = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(200, 170, 150), BorderSizePixel = 0 }, hpTrack)
new("UICorner", { CornerRadius = UDim.new(1, 0) }, hpLag)
local hpFill = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(226, 226, 228), BorderSizePixel = 0 }, hpTrack)
new("UICorner", { CornerRadius = UDim.new(1, 0) }, hpFill)

-- ammo (bottom right)
local ammoPanel = new("Frame", { AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -28, 1, -28), Size = UDim2.fromOffset(250, 74), BackgroundColor3 = PANEL, BackgroundTransparency = 0.25, BorderSizePixel = 0, Visible = false }, gui)
new("UICorner", { CornerRadius = UDim.new(0, 6) }, ammoPanel)
local weaponName = new("TextLabel", { BackgroundTransparency = 1, Position = UDim2.fromOffset(16, 8), Size = UDim2.new(1, -32, 0, 14), Text = "", FontFace = SANS_B, TextSize = 12, TextColor3 = GOLD, TextXAlignment = Enum.TextXAlignment.Left }, ammoPanel)
local ammoText = new("TextLabel", { BackgroundTransparency = 1, Position = UDim2.fromOffset(16, 24), Size = UDim2.new(1, -32, 0, 40), Text = "", FontFace = MONO, TextSize = 34, TextColor3 = WHITE, TextXAlignment = Enum.TextXAlignment.Left, RichText = true }, ammoPanel)
local reloadBar = new("Frame", { Position = UDim2.new(0, 16, 1, -8), Size = UDim2.new(0, 0, 0, 3), BackgroundColor3 = GOLD, BorderSizePixel = 0 }, ammoPanel)

-- hotbar (bottom centre): its own ScreenGui so it can sit exactly above the phone/terminal pill (BloxHud.BottomActionBar)
local barGui = new("ScreenGui", { Name = "CombatHotbar", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 20, ZIndexBehavior = Enum.ZIndexBehavior.Sibling }, player:WaitForChild("PlayerGui"))
local hotbar = new("Frame", { Name = "Hotbar", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -110), Size = UDim2.fromOffset(10, 40), BackgroundTransparency = 1, AutomaticSize = Enum.AutomaticSize.X }, barGui)
local barScale = new("UIScale", {}, hotbar)
local function placeHotbar()
	local vp = camera.ViewportSize
	barScale.Scale = math.clamp(math.min(vp.X / 1600, vp.Y / 900), 0.6, 0.95)   -- compact: a small strip, not a dock
	-- bottom edge 12 px above the top of the pill (and its soft shadow); fall back to a fixed lift
	local lift = 30   -- just above the bottom edge (the terminal/phone tiles live bottom-left now)
	local hud = player.PlayerGui:FindFirstChild("BloxHud")
	local pill = hud and hud:FindFirstChild("BottomActionBar", true)
	local centred = pill and pill:IsA("GuiObject") and math.abs(pill.AbsolutePosition.X + pill.AbsoluteSize.X / 2 - vp.X / 2) < 160
	if pill and pill:IsA("GuiObject") and pill.Visible and centred then
		local top = pill.AbsolutePosition.Y + ((hud:IsA("ScreenGui") and not hud.IgnoreGuiInset) and GuiService:GetGuiInset().Y or 0)
		lift = math.max(vp.Y - top + 14, 60)
	end
	hotbar.Position = UDim2.new(0.5, 0, 1, -lift)
end
task.spawn(function() while true do placeHotbar(); task.wait(0.5) end end)
player:GetAttributeChangedSignal("Driving"):Connect(function()
	hotbar.Visible = not player:GetAttribute("Driving")
	if player:GetAttribute("Driving") then local c = player.Character; local h = c and c:FindFirstChildOfClass("Humanoid"); if h then h:UnequipTools() end end
end)
new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 4), HorizontalAlignment = Enum.HorizontalAlignment.Center, SortOrder = Enum.SortOrder.LayoutOrder }, hotbar)

-- crosshair: four ticks that spread with movement / recoil, a dot for ADS
local cross = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(60, 60), BackgroundTransparency = 1, Visible = false }, gui)
local ticks = {}
for i, d in ipairs({ Vector2.new(0, -1), Vector2.new(0, 1), Vector2.new(-1, 0), Vector2.new(1, 0) }) do
	local vertical = d.X == 0
	ticks[i] = { dir = d, f = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Size = vertical and UDim2.fromOffset(2, 9) or UDim2.fromOffset(9, 2), BackgroundColor3 = WHITE, BorderSizePixel = 0 }, cross) }
	new("UIStroke", { Color = Color3.new(0, 0, 0), Transparency = 0.6, Thickness = 1 }, ticks[i].f)
end
local dot = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(3, 3), BackgroundColor3 = WHITE, BorderSizePixel = 0 }, cross)
local hitMarker = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(26, 26), BackgroundTransparency = 1, Rotation = 45 }, cross)
local hitBits = {}
for i, p in ipairs({ UDim2.new(0.5, 0, 0, 0), UDim2.new(0.5, 0, 1, 0), UDim2.new(0, 0, 0.5, 0), UDim2.new(1, 0, 0.5, 0) }) do
	hitBits[i] = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = p, Size = (i <= 2) and UDim2.fromOffset(2, 8) or UDim2.fromOffset(8, 2), BackgroundColor3 = WHITE, BorderSizePixel = 0, BackgroundTransparency = 1 }, hitMarker)
end

-- kill feed popup (lower centre) and heal progress
local popup = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.66), Size = UDim2.fromOffset(360, 60), BackgroundTransparency = 1 }, gui)
local popPoints = new("TextLabel", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 30), Text = "", FontFace = MONO, TextSize = 28, TextColor3 = GOLD, TextTransparency = 1 }, popup)
local popText = new("TextLabel", { BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 32), Size = UDim2.new(1, 0, 0, 18), Text = "", FontFace = SANS_B, TextSize = 14, TextColor3 = WHITE, TextTransparency = 1 }, popup)
local healBox = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.6), Size = UDim2.fromOffset(240, 34), BackgroundColor3 = PANEL, BackgroundTransparency = 0.3, BorderSizePixel = 0, Visible = false }, gui)
new("UICorner", { CornerRadius = UDim.new(0, 6) }, healBox)
local healLbl = new("TextLabel", { BackgroundTransparency = 1, Position = UDim2.fromOffset(12, 4), Size = UDim2.new(1, -24, 0, 14), Text = "", FontFace = SANS_B, TextSize = 12, TextColor3 = WHITE, TextXAlignment = Enum.TextXAlignment.Left }, healBox)
local healTrack = new("Frame", { Position = UDim2.fromOffset(12, 22), Size = UDim2.new(1, -24, 0, 4), BackgroundColor3 = Color3.fromRGB(40, 40, 44), BorderSizePixel = 0 }, healBox)
local healFill = new("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = Color3.fromRGB(110, 210, 150), BorderSizePixel = 0 }, healTrack)

------------------------------------------------------------------ state
local current = nil      -- { tool, item, gun }
local ammoById = {}
local reloading = false
local triggerDown = false
local aiming = false
local sprinting = false
local crouching = false
local lastShot = 0
local recoilPitch, recoilYaw = 0, 0
local spreadBloom = 0
local healing = nil
local cashOpen = false   -- the drop-cash panel frees the cursor
local inventory = {}
local defaults = nil

local function hum() local c = player.Character; return c and c:FindFirstChildOfClass("Humanoid") end

------------------------------------------------------------------ hotbar
local slotFrames = {}
-- the carried briefcase (LuxuryService) is a plain Tool with a CaseId: it gets its own slot after the weapons
local CASE = "__case"
local function caseTool()
	local char = player.Character
	local bp = player:FindFirstChildOfClass("Backpack")
	for _, c in ipairs({ char, bp }) do
		if c then for _, t in ipairs(c:GetChildren()) do if t:IsA("Tool") and t:GetAttribute("CaseId") then return t end end end
	end
	return nil
end
-- job items (JobService: the barista's drink, the sweeper's broom) get their own slots after the case
local function jobTools()
	local list, seen = {}, {}
	for _, c in ipairs({ player.Character, player:FindFirstChildOfClass("Backpack") }) do
		if c then
			for _, t in ipairs(c:GetChildren()) do
				if t:IsA("Tool") and t:GetAttribute("JobItem") and not seen[t] then seen[t] = true; table.insert(list, t) end
			end
		end
	end
	return list
end
local hotbarList = {}
local function toolFor(id)
	if id == CASE then return caseTool() end
	local item = Catalog.Get(id)
	if not item then return end
	local char = player.Character
	local bp = player:FindFirstChildOfClass("Backpack")
	return (char and char:FindFirstChild(item.name)) or (bp and bp:FindFirstChild(item.name))
end
-- a small studio render of the real weapon model: side view, muzzle to the right
local function weaponIcon(parent, tool, aspect)
	local vf = new("ViewportFrame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(4, 3), Size = UDim2.new(1, -8, 1, -6),
		Ambient = Color3.fromRGB(178, 178, 184), LightColor = Color3.fromRGB(255, 250, 240), LightDirection = Vector3.new(-0.4, -1, -0.6), ZIndex = 2 }, parent)
	local src = tool and (tool:FindFirstChild("Gun") or tool:FindFirstChild("Visual"))
	if not src and tool and tool:GetAttribute("CaseId") then
		-- build the case from the luxury meshes (the Tool itself carries no parts)
		local okC, LuxCat = pcall(function() return require(game:GetService("ReplicatedStorage"):WaitForChild("LuxuryCatalog")) end)
		local it = okC and LuxCat.byId[tool:GetAttribute("CaseId")]
		local lib = game:GetService("ReplicatedStorage"):FindFirstChild("LuxuryMeshes")
		if it and lib then
			src = Instance.new("Model")
			for _, pn in ipairs(it.parts) do
				local tpl = lib:FindFirstChild(pn)
				if tpl then local p = tpl:Clone(); p.CFrame = tpl:GetAttribute("Local") or CFrame.new(); p.Parent = src end
			end
		end
	end
	if not src then return vf end
	local model = Instance.new("Model")
	for _, d in ipairs(src:GetDescendants()) do
		if d:IsA("BasePart") then
			local p = d:Clone()
			for _, c in ipairs(p:GetChildren()) do if not (c:IsA("SurfaceAppearance") or c:IsA("SpecialMesh") or c:IsA("Decal") or c:IsA("Texture")) then c:Destroy() end end
			p.Anchored = true; p.Parent = model
			if d == src.PrimaryPart then model.PrimaryPart = p end
		end
	end
	model.Parent = vf
	local cf, size = model:GetBoundingBox()
	local cam = new("Camera", { FieldOfView = 18 }, vf)
	vf.CurrentCamera = cam
	local t = math.tan(math.rad(9))
	local d = math.max(size.Z / 2 / (t * aspect), size.Y / 2 / t) * 1.12 + size.X / 2
	cam.CFrame = CFrame.lookAt(cf.Position + cf.RightVector * d, cf.Position, cf.UpVector)
	return vf
end
local function rebuildHotbar()
	for _, f in ipairs(slotFrames) do f:Destroy() end
	slotFrames = {}
	hotbarList = table.clone(inventory)
	local ct = caseTool()
	if ct then table.insert(hotbarList, { id = CASE, count = 1 }) end
	for _, jt in ipairs(jobTools()) do table.insert(hotbarList, { id = "__job", count = 1, tool = jt }) end
	for i, e in ipairs(hotbarList) do
		local item = e.id == CASE and { id = CASE, kind = "case", name = ct.Name } or (e.tool and { id = "__job", kind = "job", name = e.tool.Name }) or Catalog.Get(e.id)
		local sel = (e.id == CASE and ct.Parent == player.Character) or (e.tool and e.tool.Parent == player.Character) or (current and current.item.id == e.id)
		local gun = item.kind == "gun"
		local f = new("TextButton", { Name = "Slot" .. i, Text = "", AutoButtonColor = false, Size = UDim2.fromOffset(gun and 72 or 40, 40),
			BackgroundColor3 = sel and Color3.fromRGB(26, 24, 20) or PANEL, BackgroundTransparency = sel and 0.08 or 0.3, BorderSizePixel = 0, LayoutOrder = i }, hotbar)
		new("UICorner", { CornerRadius = UDim.new(0, 6) }, f)
		new("UIStroke", { Color = sel and GOLD or Color3.new(1, 1, 1), Thickness = sel and 1.2 or 1, Transparency = sel and 0 or 0.86, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, f)
		new("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(150, 150, 150)) }, f)
		weaponIcon(f, e.tool or toolFor(e.id), gun and (72 - 8) / (40 - 6) or (40 - 8) / (40 - 6))
		-- key badge
		local badge = new("Frame", { Position = UDim2.fromOffset(3, 3), Size = UDim2.fromOffset(11, 11), BackgroundColor3 = sel and GOLD or Color3.fromRGB(40, 40, 44), BackgroundTransparency = sel and 0 or 0.2, BorderSizePixel = 0, ZIndex = 3 }, f)
		new("UICorner", { CornerRadius = UDim.new(0, 3) }, badge)
		new("TextLabel", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Text = tostring(i), FontFace = MONO, TextSize = 8, TextColor3 = sel and Color3.fromRGB(20, 18, 14) or WHITE, ZIndex = 4 }, badge)
		-- no name on the slot (too small to read): the ammo panel names the weapon in hand; consumables show a count
		if not gun and item.kind ~= "case" and item.kind ~= "job" then
			new("TextLabel", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -3, 1, -1), Size = UDim2.fromOffset(20, 10), Text = "x" .. e.count, FontFace = MONO, TextSize = 8, TextColor3 = sel and GOLD or DIM, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 3 }, f)
		end
		if sel then new("Frame", { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -2), Size = UDim2.fromOffset(16, 2), BackgroundColor3 = GOLD, BorderSizePixel = 0, ZIndex = 3 }, f) end
		f.MouseEnter:Connect(function() if not sel then f.BackgroundTransparency = 0.18 end end)
		f.MouseLeave:Connect(function() if not sel then f.BackgroundTransparency = 0.3 end end)
		f.MouseButton1Click:Connect(function() selectSlot(i) end)
		slotFrames[i] = f
	end
end
-- tools arrive in the Backpack after the inventory: refresh the renders when they do
local function watchBackpack()
	local bp = player:WaitForChild("Backpack", 10)
	if bp then
		bp.ChildAdded:Connect(function() task.defer(rebuildHotbar) end)
		bp.ChildRemoved:Connect(function(c) if c:IsA("Tool") and c:GetAttribute("JobItem") then task.defer(rebuildHotbar) end end)
	end
	local char = player.Character
	if char then
		char.ChildAdded:Connect(function(c) if c:IsA("Tool") and c:GetAttribute("JobItem") then task.defer(rebuildHotbar) end end)
		char.ChildRemoved:Connect(function(c) if c:IsA("Tool") and c:GetAttribute("JobItem") then task.defer(rebuildHotbar) end end)
	end
end
task.spawn(watchBackpack)
player.CharacterAdded:Connect(function() task.wait(0.5); watchBackpack() end)
function selectSlot(i)
	local e = hotbarList[i] or inventory[i]
	local h = hum()
	if not e or not h or h.Health <= 0 then return end
	if e.tool then
		if e.tool.Parent == player.Character then h:UnequipTools() elseif e.tool.Parent then h:EquipTool(e.tool) end
		return
	end
	local tool = toolFor(e.id)
	if e.id == CASE then
		if tool and tool.Parent == player.Character then h:UnequipTools() elseif tool then h:EquipTool(tool) end
		return
	end
	if current and current.item.id == e.id then h:UnequipTools() return end
	if tool then h:EquipTool(tool) end
end

------------------------------------------------------------------ FX
local function tracer(from, to, own)
	local dist = (to - from).Magnitude
	if dist < 0.5 then return end
	local p = new("Part", { Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false, Material = Enum.Material.Neon,
		Color = Color3.fromRGB(255, 224, 170), Size = Vector3.new(0.05, 0.05, math.min(dist, 30)), Transparency = own and 0.3 or 0.4 }, fxFolder)
	p.CFrame = CFrame.lookAt(from, to) * CFrame.new(0, 0, -math.min(dist, 30) / 2)
	local tw = TweenService:Create(p, TweenInfo.new(math.min(dist / 900, 0.12), Enum.EasingStyle.Linear), { CFrame = CFrame.lookAt(to, to + (to - from).Unit) * CFrame.new(0, 0, math.min(dist, 30) / 2), Transparency = 1 })
	tw:Play()
	Debris:AddItem(p, 0.2)
end
local function impact(pos, normal, flesh)
	local a = new("Part", { Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, Transparency = 1, Size = Vector3.new(0.2, 0.2, 0.2) }, fxFolder)
	a.CFrame = CFrame.lookAt(pos, pos + normal)
	local pe = new("ParticleEmitter", { Texture = "rbxasset://textures/particles/sparkles_main.dds", Color = ColorSequence.new(flesh and Color3.fromRGB(120, 10, 10) or Color3.fromRGB(255, 210, 150)),
		Size = NumberSequence.new(flesh and 0.3 or 0.16, 0), Lifetime = NumberRange.new(0.12, 0.3), Speed = NumberRange.new(5, 14), SpreadAngle = Vector2.new(40, 40),
		EmissionDirection = Enum.NormalId.Front, LightEmission = flesh and 0 or 0.8, Enabled = false }, a)
	pe:Emit(flesh and 12 or 7)
	if not flesh then
		local dust = pe:Clone()
		dust.Texture = "rbxasset://textures/particles/smoke_main.dds"; dust.Color = ColorSequence.new(Color3.fromRGB(110, 106, 100))
		dust.Size = NumberSequence.new(0.3, 1.1); dust.Transparency = NumberSequence.new(0.55, 1); dust.Lifetime = NumberRange.new(0.5, 0.9); dust.Speed = NumberRange.new(1.5, 3.5); dust.LightEmission = 0
		dust.Parent = a; dust:Emit(4)
	end
	Debris:AddItem(a, 1.2)
end
local function gunOf(tool) local g = tool and tool:FindFirstChild("Gun"); return g, g and g.PrimaryPart end
local function muzzle(tool)
	local _, root = gunOf(tool)
	local att = root and root:FindFirstChild("Muzzle")
	return att and att.WorldPosition or (root and root.Position)
end
local function flash(tool)
	local _, root = gunOf(tool)
	local att = root and root:FindFirstChild("Muzzle")
	if not att then return end
	local l = new("PointLight", { Color = Color3.fromRGB(255, 190, 110), Brightness = 5, Range = 12, Shadows = false }, att)
	local pe = new("ParticleEmitter", { Texture = "rbxasset://textures/particles/fire_main.dds", Color = ColorSequence.new(Color3.fromRGB(255, 214, 150)), LightEmission = 1,
		Size = NumberSequence.new(0.55, 0), Lifetime = NumberRange.new(0.03, 0.05), Speed = NumberRange.new(2, 5), Enabled = false, EmissionDirection = Enum.NormalId.Front }, att)
	pe:Emit(5)
	Debris:AddItem(l, 0.04); Debris:AddItem(pe, 0.15)
end
local SoundBank = require(game:GetService("ReplicatedStorage"):WaitForChild("SoundBank"))
local function playSound(id, parent, volume, pitch)
	if not id then return end
	local sheet, sname = tostring(id):match("^(%a+):([%w_]+)$")   -- "guns:m4a1" = a region of our own sound sheet
	if sheet then
		local snd = SoundBank.play(sheet, sname, parent or workspace, volume, pitch)
		-- gunshots carry down the street (2026-10-19, user: guns LOUD)
		if snd and sheet == "guns" and Catalog.Sounds.shot[sname] then snd.RollOffMinDistance = 30; snd.RollOffMaxDistance = 900 end
		return
	end
	local s = new("Sound", { SoundId = id, Volume = volume or 0.8, PlaybackSpeed = pitch or 1, RollOffMaxDistance = 320 }, parent or workspace)
	s:Play(); Debris:AddItem(s, 5)
end

------------------------------------------------------------------ HUD updates
local function refreshAmmo()
	if not current or current.item.kind ~= "gun" then ammoPanel.Visible = false; return end
	ammoPanel.Visible = true
	weaponName.Text = string.upper(current.item.name)
	if reloading then
		ammoText.Text = "<font size='22' color='#c6a062'>RELOADING</font>"
	else
		local a = ammoById[current.item.id] or current.item.mag
		local col = a <= math.ceil(current.item.mag * 0.2) and "#e05a52" or "#ececee"
		ammoText.Text = string.format("<font color='%s'>%d</font><font size='20' color='#8a8a92'> / ∞</font>", col, a)
	end
end
local lastHealth = 100
local function hookHealth(h)
	lastHealth = h.Health
	local function upd()
		local f = math.clamp(h.Health / h.MaxHealth, 0, 1)
		hpText.Text = tostring(math.ceil(h.Health))
		hpFill.Size = UDim2.fromScale(f, 1)
		hpFill.BackgroundColor3 = f < 0.3 and RED or Color3.fromRGB(226, 226, 228)
		TweenService:Create(hpLag, TweenInfo.new(0.6, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, 0, false, 0.25), { Size = UDim2.fromScale(f, 1) }):Play()
		if h.Health < lastHealth then vignetteLevel = math.clamp(vignetteLevel + (lastHealth - h.Health) / 45, 0, 1) end
		lastHealth = h.Health
	end
	h.HealthChanged:Connect(upd); upd()
end

------------------------------------------------------------------ firing
local rng = Random.new()
local function spreadDir(dir, deg)
	local r = math.rad(deg)
	return (CFrame.lookAt(Vector3.zero, dir) * CFrame.Angles(rng:NextNumber(-r, r), rng:NextNumber(-r, r), 0)).LookVector
end
local function aimTarget()
	local char = player.Character
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { char, fxFolder }
	local origin = camera.CFrame.Position
	local dir = camera.CFrame.LookVector
	local r = workspace:Raycast(origin, dir * 600, params)
	return r and r.Position or origin + dir * 600
end
local function startReload()
	if not current or current.item.kind ~= "gun" or reloading then return end
	local item = current.item
	if (ammoById[item.id] or item.mag) >= item.mag then return end
	reloading = true
	refreshAmmo()
	reloadBar.Size = UDim2.new(0, 0, 0, 3)
	TweenService:Create(reloadBar, TweenInfo.new(item.reload, Enum.EasingStyle.Linear), { Size = UDim2.new(1, -32, 0, 3) }):Play()
	playSound((current and Catalog.Sounds.reloadBy and Catalog.Sounds.reloadBy[current.item.id]) or (current and current.item.hold == "pistol" and Catalog.Sounds.reloadPistol) or Catalog.Sounds.reload, camera, 0.7)
	WeaponReload:FireServer(item.id)
end
local function fireOnce()
	if not current or current.item.kind ~= "gun" or reloading or sprinting then return end
	local item = current.item
	local now = os.clock()
	if now - lastShot < 60 / item.rpm then return end
	local ammo = ammoById[item.id] or item.mag
	if ammo <= 0 then playSound(Catalog.Sounds.empty, camera, 0.5); startReload(); return end
	local char = player.Character
	local head = char and char:FindFirstChild("Head")
	if not head then return end
	lastShot = now
	ammoById[item.id] = ammo - 1
	local target = aimTarget()
	local origin = head.Position
	local aimDir = (target - origin)
	aimDir = aimDir.Magnitude > 0.5 and aimDir.Unit or camera.CFrame.LookVector
	local spread = item.spread * (aiming and 0.35 or 1) * (crouching and 0.75 or 1) + spreadBloom
	local dirs = {}
	for i = 1, item.pellets do dirs[i] = spreadDir(aimDir, spread) end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { char, fxFolder }
	local from = muzzle(current.tool) or origin
	for _, d in ipairs(dirs) do
		local r = workspace:Raycast(origin, d * item.range, params)
		tracer(from, r and r.Position or origin + d * item.range, true)
	end
	flash(current.tool)
	playSound(Catalog.Sounds.shot[item.id], camera, 1.1, rng:NextNumber(0.97, 1.03))
	-- recoil: camera kick + bloom, recovered over time in the render loop
	local rec = item.recoil
	local mult = (aiming and 0.6 or 1) * (crouching and 0.75 or 1)
	recoilPitch += rec.up * mult
	recoilYaw += rng:NextNumber(-rec.side, rec.side) * mult
	spreadBloom = math.min(spreadBloom + item.spread * 0.35, item.spread * 2.5)
	camera.CFrame = camera.CFrame * CFrame.Angles(math.rad(rec.up * mult), math.rad(rng:NextNumber(-rec.side, rec.side) * mult), 0)
	WeaponFire:FireServer(item.id, origin, dirs)
	refreshAmmo()
	if ammoById[item.id] <= 0 then task.delay(0.12, startReload) end
end

WeaponAmmo.OnClientEvent:Connect(function(id, ammo, mag)
	ammoById[id] = ammo
	if current and current.item.id == id and ammo >= mag then reloading = false end
	refreshAmmo()
end)
WeaponFx.OnClientEvent:Connect(function(shooter, id, origin, hits)
	local own = shooter == player
	local tool = shooter.Character and shooter.Character:FindFirstChildOfClass("Tool")
	local from = tool and muzzle(tool) or origin
	for _, h in ipairs(hits) do
		if not own then tracer(from, h[1], false) end
		if h[4] then impact(h[1], h[2], h[3]) end
		if own and h[3] then
			for _, b in ipairs(hitBits) do b.BackgroundTransparency = 0; TweenService:Create(b, TweenInfo.new(0.22), { BackgroundTransparency = 1 }):Play() end
			playSound(Catalog.Sounds.hit, camera, 0.35, 1.3)
		end
	end
	if not own and tool then flash(tool); playSound(Catalog.Sounds.shot[id], tool:FindFirstChild("Gun") and tool.Gun.PrimaryPart, 1.2) end
end)

CombatFeed.OnClientEvent:Connect(function(kind, data)
	if kind == "inventory" then
		inventory = data
		rebuildHotbar()
	elseif kind == "kill" then
		popPoints.Text = "+" .. data.points
		popText.Text = "ELIMINATED   " .. string.upper(data.name)
		for _, l in ipairs({ popPoints, popText }) do
			l.TextTransparency = 0
			TweenService:Create(l, TweenInfo.new(0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.In, 0, false, 1.6), { TextTransparency = 1 }):Play()
		end
		popup.Position = UDim2.fromScale(0.5, 0.68)
		TweenService:Create(popup, TweenInfo.new(0.35, Enum.EasingStyle.Back), { Position = UDim2.fromScale(0.5, 0.66) }):Play()
		playSound(Catalog.Sounds.kill, camera, 0.6)
	elseif kind == "healStart" then
		local item = Catalog.Get(data.id)
		healing = { t0 = os.clock(), dur = data.time }
		healLbl.Text = "Applying " .. string.lower(item.name) .. "…"
		healBox.Visible = true
		healFill.Size = UDim2.fromScale(0, 1)
		TweenService:Create(healFill, TweenInfo.new(data.time, Enum.EasingStyle.Linear), { Size = UDim2.fromScale(1, 1) }):Play()
		playSound(current and current.item.id == "medkit" and Catalog.Sounds.medkit or Catalog.Sounds.heal, camera, 0.6)
	elseif kind == "healDone" or kind == "healCancel" then
		healing = nil
		healBox.Visible = false
	end
end)

------------------------------------------------------------------ equip tracking
local HOLD_LOCAL = { rifle = CFrame.new(0.55, 0.15, -1.15), pistol = CFrame.new(0.35, 0.35, -1.9), heal = CFrame.new(1.0, 0.15, -2.2) }
local function localMount(tool, item)
	local char = player.Character
	local torso = char and char:FindFirstChild("Torso")
	local gun = tool:FindFirstChild("Gun")
	local root = gun and gun.PrimaryPart
	if not torso or not root then return end
	for _, m in ipairs(torso:GetChildren()) do
		if m:IsA("Motor6D") and m.Name == "GunMotor" and m.Part1 == root then return end
	end
	local old = torso:FindFirstChild("GunMotorLocal"); if old then old:Destroy() end
	local m = Instance.new("Motor6D")
	m.Name = "GunMotorLocal"; m.Part0 = torso; m.Part1 = root
	m.C0 = (item.kind == "heal" and HOLD_LOCAL.heal) or (item.hold == "pistol" and HOLD_LOCAL.pistol) or HOLD_LOCAL.rifle
	m.Parent = torso
end
local function setArmed(tool)
	local id = tool and tool:GetAttribute("WeaponId")
	local item = id and Catalog.Get(id)
	if item then localMount(tool, item) end
	if not item then
		local torso = player.Character and player.Character:FindFirstChild("Torso")
		local lm = torso and torso:FindFirstChild("GunMotorLocal")
		if lm then lm:Destroy() end
	end
	if item then
		current = { tool = tool, item = item }
		reloading = false
		playSound((item.kind == "heal" and Catalog.Sounds.equipItem) or (Catalog.Sounds.equipBy and Catalog.Sounds.equipBy[item.id]) or (item.hold == "pistol" and Catalog.Sounds.equipPistol) or Catalog.Sounds.equip, camera, item.kind == "heal" and 0.5 or 0.65)
	else
		current = nil
		aiming = false
		if healing then HealUse:FireServer(nil, "cancel"); healing = nil; healBox.Visible = false end
	end
	refreshAmmo()
	rebuildHotbar()
end
local function watchCharacter(char)
	current = nil
	char.ChildAdded:Connect(function(c) if c:IsA("Tool") then setArmed(c) end end)
	char.ChildRemoved:Connect(function(c)
		if c:IsA("Tool") and current and current.tool == c then setArmed(nil)
		elseif c:IsA("Tool") then task.defer(rebuildHotbar) end   -- e.g. the briefcase put away
	end)
	local h = char:WaitForChild("Humanoid", 10)
	if h then hookHealth(h) end
	task.spawn(function()
		local ok, inv = pcall(function() return GameEvents:WaitForChild("GetInventory"):InvokeServer() end)
		if ok and type(inv) == "table" then inventory = inv; rebuildHotbar() end
	end)
end
player.CharacterAdded:Connect(watchCharacter)
if player.Character then task.spawn(watchCharacter, player.Character) end

------------------------------------------------------------------ dropping: Backspace = what's in your hands, G = cash
local DropItem = GameEvents:WaitForChild("DropItem", 15)
local myDollars = 0
GameEvents:WaitForChild("UpdateStats").OnClientEvent:Connect(function(_, _, _, dollars) if type(dollars) == "number" then myDollars = dollars end end)
task.spawn(function()   -- the opening balance (UpdateStats only fires on changes)
	local ok, d = pcall(function() return GameEvents:WaitForChild("GetPlayerData", 10):InvokeServer() end)
	if ok and type(d) == "table" and type(d.dollars) == "number" then myDollars = d.dollars end
end)
local function fmtMoney(n)
	local s = tostring(math.floor(n)):reverse():gsub("(%d%d%d)", "%1,"):reverse()
	return "$" .. (s:gsub("^,", ""))
end
local cashPanel = new("Frame", { Name = "DropCash", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.62), Size = UDim2.fromOffset(296, 168),
	BackgroundColor3 = PANEL, BackgroundTransparency = 0.06, BorderSizePixel = 0, Visible = false, ZIndex = 20 }, gui)
new("UICorner", { CornerRadius = UDim.new(0, 8) }, cashPanel)
new("UIStroke", { Color = GOLD, Thickness = 1, Transparency = 0.45 }, cashPanel)
new("TextLabel", { BackgroundTransparency = 1, Position = UDim2.fromOffset(16, 12), Size = UDim2.fromOffset(160, 14), Text = "DROP CASH", FontFace = SANS_B, TextSize = 11,
	TextColor3 = GOLD, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 21 }, cashPanel)
local balLbl = new("TextLabel", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -44, 0, 12), Size = UDim2.fromOffset(150, 14), Text = "",
	FontFace = SANS, TextSize = 11, TextColor3 = DIM, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 21 }, cashPanel)
local function closeCross(parent, pos, color, hover, z)
	local b = Instance.new("TextButton"); b.Name = "CloseX"; b.Text = ""; b.BackgroundTransparency = 1; b.AutoButtonColor = false
	b.AnchorPoint = Vector2.new(1, 0); b.Position = pos; b.Size = UDim2.fromOffset(28, 28); b.ZIndex = z or 5; b.Parent = parent
	local bars = {}
	for _, r in ipairs({ 45, -45 }) do
		local f = Instance.new("Frame"); f.AnchorPoint = Vector2.new(0.5, 0.5); f.Position = UDim2.fromScale(0.5, 0.5); f.Size = UDim2.fromOffset(15, 1.5)
		f.Rotation = r; f.BackgroundColor3 = color; f.BorderSizePixel = 0; f.ZIndex = (z or 5) + 1; f.Parent = b
		table.insert(bars, f)
	end
	b.MouseEnter:Connect(function() for _, f in ipairs(bars) do f.BackgroundColor3 = hover end end)
	b.MouseLeave:Connect(function() for _, f in ipairs(bars) do f.BackgroundColor3 = color end end)
	return b
end
local cashClose = closeCross(cashPanel, UDim2.new(1, -8, 0, 5), DIM, WHITE, 23)
local field = new("Frame", { Position = UDim2.fromOffset(16, 34), Size = UDim2.new(1, -32, 0, 40), BackgroundColor3 = Color3.fromRGB(24, 24, 28), BorderSizePixel = 0, ZIndex = 21 }, cashPanel)
new("UICorner", { CornerRadius = UDim.new(0, 6) }, field)
local fieldStroke = new("UIStroke", { Color = Color3.new(1, 1, 1), Transparency = 0.85 }, field)
new("TextLabel", { BackgroundTransparency = 1, Position = UDim2.fromOffset(12, 0), Size = UDim2.fromOffset(16, 40), Text = "$", FontFace = MONO, TextSize = 20, TextColor3 = GOLD, ZIndex = 22 }, field)
local amountBox = new("TextBox", { BackgroundTransparency = 1, Position = UDim2.fromOffset(32, 0), Size = UDim2.new(1, -44, 1, 0), Text = "", PlaceholderText = "0",
	PlaceholderColor3 = Color3.fromRGB(90, 90, 96), FontFace = MONO, TextSize = 20, TextColor3 = WHITE, TextXAlignment = Enum.TextXAlignment.Left, ClearTextOnFocus = false, ZIndex = 22 }, field)
amountBox.Focused:Connect(function() fieldStroke.Color = GOLD; fieldStroke.Transparency = 0.3 end)
amountBox.FocusLost:Connect(function() fieldStroke.Color = Color3.new(1, 1, 1); fieldStroke.Transparency = 0.85 end)
amountBox:GetPropertyChangedSignal("Text"):Connect(function()
	local digits = amountBox.Text:gsub("[^%d]", "")
	if digits ~= amountBox.Text then amountBox.Text = digits end
end)
local chips = new("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(16, 82), Size = UDim2.new(1, -32, 0, 24), ZIndex = 21 }, cashPanel)
new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, chips)
for i, v in ipairs({ 100, 500, 1000, "ALL" }) do
	local b = new("TextButton", { AutoButtonColor = false, Size = UDim2.new(0.25, -5, 1, 0), BackgroundColor3 = Color3.fromRGB(30, 30, 34), BorderSizePixel = 0,
		Text = v == "ALL" and "ALL" or fmtMoney(v), FontFace = SANS_B, TextSize = 11, TextColor3 = WHITE, LayoutOrder = i, ZIndex = 22 }, chips)
	new("UICorner", { CornerRadius = UDim.new(0, 5) }, b)
	b.MouseEnter:Connect(function() b.BackgroundColor3 = Color3.fromRGB(44, 42, 38) end)
	b.MouseLeave:Connect(function() b.BackgroundColor3 = Color3.fromRGB(30, 30, 34) end)
	b.MouseButton1Click:Connect(function() amountBox.Text = tostring(v == "ALL" and math.floor(myDollars) or v) end)
end
local dropBtn = new("TextButton", { AutoButtonColor = false, Position = UDim2.fromOffset(16, 118), Size = UDim2.new(1, -32, 0, 34), BackgroundColor3 = GOLD, BorderSizePixel = 0,
	Text = "DROP", FontFace = SANS_B, TextSize = 13, TextColor3 = Color3.fromRGB(20, 18, 14), ZIndex = 22 }, cashPanel)
new("UICorner", { CornerRadius = UDim.new(0, 6) }, dropBtn)
local function setCash(open)
	cashOpen = open
	cashPanel.Visible = open
	if open then
		balLbl.Text = "Wallet " .. fmtMoney(myDollars)
		amountBox.Text = ""
		task.defer(function() amountBox:CaptureFocus() end)
	else
		amountBox:ReleaseFocus()
	end
end
local function confirmCash()
	local n = tonumber(amountBox.Text)
	if not n or n < 1 then return end
	if DropItem then DropItem:FireServer("cash", math.floor(n)) end
	setCash(false)
end
dropBtn.MouseButton1Click:Connect(confirmCash)
cashClose.Activated:Connect(function() setCash(false) end)
amountBox.FocusLost:Connect(function(enter) if enter and cashOpen then confirmCash() end end)
UserInputService.InputBegan:Connect(function(input)
	if cashOpen and input.KeyCode == Enum.KeyCode.Escape then setCash(false) end
end)

------------------------------------------------------------------ input
local SLOT_KEYS = { [Enum.KeyCode.One] = 1, [Enum.KeyCode.Two] = 2, [Enum.KeyCode.Three] = 3, [Enum.KeyCode.Four] = 4, [Enum.KeyCode.Five] = 5,
	[Enum.KeyCode.Six] = 6, [Enum.KeyCode.Seven] = 7, [Enum.KeyCode.Eight] = 8, [Enum.KeyCode.Nine] = 9 }
UserInputService.InputBegan:Connect(function(input, gp)
	if gp then return end
	local h = hum()
	if player:GetAttribute("Driving") or (h and h.Sit) then return end   -- seated in a car: DriveClient owns the keys
	if SLOT_KEYS[input.KeyCode] then
		if player.Character and player.Character:GetAttribute("CarryingNozzle") then return end   -- FuelMenu has 1-4
		selectSlot(SLOT_KEYS[input.KeyCode]); return
	end
	if input.KeyCode == Enum.KeyCode.Backspace and DropItem then
		local held = player.Character and player.Character:FindFirstChildWhichIsA("Tool")
		if current or (held and (held:GetAttribute("CaseId") or held:GetAttribute("JobItem"))) then DropItem:FireServer("item"); return end
	end
	if input.KeyCode == Enum.KeyCode.G then setCash(not cashOpen); return end
	if input.KeyCode == Enum.KeyCode.R then startReload() end
	if input.KeyCode == Enum.KeyCode.LeftShift then sprinting = true; aiming = false end
	if input.KeyCode == Enum.KeyCode.C then crouching = not crouching end
	if input.UserInputType == Enum.UserInputType.MouseButton1 and current then
		if current.item.kind == "gun" then triggerDown = true; fireOnce()
		elseif current.item.kind == "heal" and not healing and h and h.Health < h.MaxHealth then HealUse:FireServer(current.item.id, "use") end
	end
	if input.UserInputType == Enum.UserInputType.MouseButton2 and current and current.item.kind == "gun" then aiming = true; sprinting = false end
end)
UserInputService.InputEnded:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 then triggerDown = false end
	if input.UserInputType == Enum.UserInputType.MouseButton2 then aiming = false end
	if input.KeyCode == Enum.KeyCode.LeftShift then sprinting = false end
end)

------------------------------------------------------------------ camera + movement (local player)
local camOffset = Vector3.zero
local fov = 70
local mouseLocked = false   -- true only while WE hold the cursor in the centre
local function setMouseLock(on)
	if on then
		UserInputService.MouseBehavior = Enum.MouseBehavior.LockCenter
		UserInputService.MouseIconEnabled = false
	elseif mouseLocked then
		UserInputService.MouseBehavior = Enum.MouseBehavior.Default
		UserInputService.MouseIconEnabled = true
	end
	mouseLocked = on
end
local syncAccum = 0
RunService:BindToRenderStep("CombatCamera", Enum.RenderPriority.Camera.Value + 1, function(dt)
	local char = player.Character
	local h = hum()
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not h or not root then return end
	local armed = current ~= nil and current.item.kind == "gun" and h.Health > 0 and not h.Sit
	if armed and not defaults then
		defaults = { min = player.CameraMinZoomDistance, max = player.CameraMaxZoomDistance, speed = h.WalkSpeed }
		player.CameraMinZoomDistance = 10; player.CameraMaxZoomDistance = 10
	elseif not armed and defaults then
		player.CameraMinZoomDistance = defaults.min; player.CameraMaxZoomDistance = defaults.max
		h.AutoRotate = true
		defaults = nil
	end
	-- movement speeds
	local moving = h.MoveDirection.Magnitude > 0.1
	if sprinting and not moving then sprinting = false end
	local base = 16
	h.WalkSpeed = (sprinting and moving) and 24 or (crouching and 8 or (aiming and 11 or base))
	-- shoulder camera + ADS
	local targetOffset = Vector3.zero
	local targetFov = 70
	if armed then
		targetOffset = aiming and Vector3.new(1.7, 0.55, 0) or Vector3.new(2.6, 0.55, 0)
		-- framing like the reference: character on the left third, camera pulled in when aiming
		local dist = aiming and 5.5 or 10
		if player.CameraMaxZoomDistance ~= dist then player.CameraMinZoomDistance = dist; player.CameraMaxZoomDistance = dist end
		targetFov = aiming and current.item.ads or 70
		-- hold Left Alt (or open the Roblox menu) to free the cursor while armed
		local freeCursor = UserInputService:IsKeyDown(Enum.KeyCode.LeftAlt) or GuiService.MenuIsOpen or cashOpen
		setMouseLock(not freeCursor)
		UserInputService.MouseDeltaSensitivity = aiming and 0.55 or 1
		h.AutoRotate = false
		local look = camera.CFrame.LookVector
		local flat = Vector3.new(look.X, 0, look.Z)
		if flat.Magnitude > 0.01 and not h.SeatPart then   -- seated: turning the root would turn the car
			local want = CFrame.lookAt(root.Position, root.Position + flat)
			root.CFrame = root.CFrame:Lerp(want, math.clamp(dt * 18, 0, 1))
		end
		-- recoil recovery
		local rec = current.item.recoil
		local back = math.min(recoilPitch, rec.recover * dt)
		if back > 0 then camera.CFrame = camera.CFrame * CFrame.Angles(math.rad(-back), 0, 0); recoilPitch -= back end
		spreadBloom = math.max(0, spreadBloom - dt * current.item.spread * 3)
		if triggerDown and current.item.auto then fireOnce() end
	else
		setMouseLock(false)
		UserInputService.MouseDeltaSensitivity = 1
	end
	camOffset = camOffset:Lerp(targetOffset + (crouching and Vector3.new(0, -1.1, 0) or Vector3.zero), math.clamp(dt * 12, 0, 1))
	h.CameraOffset = camOffset
	fov += (targetFov - fov) * math.clamp(dt * 14, 0, 1)
	camera.FieldOfView = fov
	-- HUD bits
	cross.Visible = armed
	local spreadPx = (aiming and 4 or 10) + spreadBloom * 6 + (moving and 6 or 0) + (sprinting and 14 or 0)
	for _, t in ipairs(ticks) do
		t.f.Position = UDim2.new(0.5, t.dir.X * spreadPx, 0.5, t.dir.Y * spreadPx)
		t.f.BackgroundTransparency = aiming and 1 or 0
	end
	dot.BackgroundTransparency = aiming and 0 or 0.3
	vignetteLevel = math.max(0, vignetteLevel - dt * 0.55)
	local low = h.Health / h.MaxHealth < 0.3 and (0.25 + 0.12 * math.sin(os.clock() * 4)) or 0
	local v = math.clamp(math.max(vignetteLevel, low), 0, 1)
	for _, e in ipairs(edges) do e.BackgroundTransparency = 1 - v * 0.75 end
	-- replicate aim + stance ~12 Hz
	syncAccum += dt
	if syncAccum > 0.08 and current then
		syncAccum = 0
		local pitch = math.asin(math.clamp(camera.CFrame.LookVector.Y, -1, 1))
		char:SetAttribute("AimPitch", pitch)
		local stance = sprinting and "sprint" or (crouching and "crouch" or (aiming and "ads" or "stand"))
		char:SetAttribute("Stance", stance)
		AimSync:FireServer(pitch, stance)
	end
end)

------------------------------------------------------------------ posing (every armed character)
local HOLD = {
	rifle = { gun = CFrame.new(0.55, 0.15, -1.15), ads = CFrame.new(0.2, 0.6, -1.0), pivot = Vector3.new(0.6, 0.55, -0.3) },
	pistol = { gun = CFrame.new(0.35, 0.35, -1.9), ads = CFrame.new(0.1, 0.75, -1.9), pivot = Vector3.new(0.3, 0.6, -0.4) },
	heal = { gun = CFrame.new(1.0, 0.15, -2.2), ads = CFrame.new(1.0, 0.15, -2.2), pivot = Vector3.new(0.9, 0.5, 0) },
}
local smooth = setmetatable({}, { __mode = "k" })
local function armCF(torso, shoulderLocal, handWorld)
	local S = torso.CFrame:PointToWorldSpace(shoulderLocal)
	local d = handWorld - S
	if d.Magnitude < 0.05 then return nil end
	local down = d.Unit
	local up = -down
	local right = torso.CFrame.RightVector
	right = (right - up * right:Dot(up))
	if right.Magnitude < 0.01 then right = torso.CFrame.LookVector end
	right = right.Unit
	local back = right:Cross(up)
	local centre = S + down * 1.0
	return CFrame.fromMatrix(centre, right, up, back)
end
local function motorOf(torso, tool)
	local localM
	for _, m in ipairs(torso:GetChildren()) do
		if m:IsA("Motor6D") and m.Part1 and m.Part1:IsDescendantOf(tool) then
			if m.Name == "GunMotor" then return m end
			if m.Name == "GunMotorLocal" then localM = m end
		end
	end
	return localM
end
local function poseCharacter(char, dt, isLocal)
	local torso = char:FindFirstChild("Torso")
	local tool = char:FindFirstChildOfClass("Tool")
	local motor = torso and tool and motorOf(torso, tool)
	if not motor or not tool or not motor.Part1 then return end
	if motor.Name == "GunMotor" then
		local lm = torso:FindFirstChild("GunMotorLocal")
		if lm then lm:Destroy() end      -- the server's mount has arrived
	end
	local item = Catalog.Get(tool:GetAttribute("WeaponId"))
	if not item then return end
	local kind = item.kind == "heal" and "heal" or item.hold
	local H = HOLD[kind]
	local s = smooth[char]
	if not s then s = { pitch = 0, sprint = 0, ads = 0, crouch = 0 }; smooth[char] = s end
	local pitch, stance
	if isLocal then
		pitch = math.asin(math.clamp(camera.CFrame.LookVector.Y, -1, 1))
		stance = sprinting and "sprint" or (crouching and "crouch" or (aiming and "ads" or "stand"))
	else
		pitch = char:GetAttribute("AimPitch") or 0
		stance = char:GetAttribute("Stance") or "stand"
	end
	local k = math.clamp(dt * 14, 0, 1)
	s.pitch += (pitch - s.pitch) * k
	s.sprint += ((stance == "sprint" and 1 or 0) - s.sprint) * k
	s.ads += ((stance == "ads" and 1 or 0) - s.ads) * k
	s.crouch += ((stance == "crouch" and 1 or 0) - s.crouch) * k
	-- gun: hold offset, pitched about a pivot near the shoulder, lowered + angled across the body when sprinting
	local hold = H.gun:Lerp(H.ads, s.ads)
	local pv = CFrame.new(H.pivot)
	local p = kind == "heal" and 0 or s.pitch
	local c0 = pv * CFrame.Angles(p, 0, 0) * pv:Inverse() * hold
	if s.sprint > 0.01 and kind ~= "heal" then
		c0 = c0:Lerp(pv * CFrame.Angles(-0.75, 0.55, 0.35) * pv:Inverse() * hold * CFrame.new(-0.2, -0.3, 0.2), s.sprint)
	end
	motor.C0 = c0
	-- arms reach the grips (computed from where the gun will be this frame)
	local root = motor.Part1
	local gunCF = torso.CFrame * c0
	local rg = root:FindFirstChild("RightGrip")
	local lg = root:FindFirstChild("LeftGrip")
	local rhand = gunCF * (rg and rg.CFrame or CFrame.new())
	local lhand
	if lg then lhand = gunCF * lg.CFrame
	elseif kind == "pistol" then lhand = rhand * CFrame.new(-0.25, -0.1, 0.1) end
	local rs, ls = torso:FindFirstChild("Right Shoulder"), torso:FindFirstChild("Left Shoulder")
	if rs then
		local a = armCF(torso, Vector3.new(1.5, 0.5, 0), rhand.Position)
		if a then rs.Transform = rs.C0:Inverse() * torso.CFrame:Inverse() * a * rs.C1 end
	end
	if ls and lhand then
		local a = armCF(torso, Vector3.new(-1.5, 0.5, 0), lhand.Position)
		if a then ls.Transform = ls.C0:Inverse() * torso.CFrame:Inverse() * a * ls.C1 end
	end
	-- head follows the aim
	local neck = torso:FindFirstChild("Neck")
	if neck and kind ~= "heal" then
		local piv = CFrame.new(neck.C0.Position)
		neck.Transform = neck.C0:Inverse() * piv * CFrame.Angles(s.pitch * 0.6, 0, 0) * piv:Inverse() * neck.C0
	end
	-- crouch: drop the torso and fold the legs
	local rootJoint = char:FindFirstChild("HumanoidRootPart") and char.HumanoidRootPart:FindFirstChild("RootJoint")
	if rootJoint and s.crouch > 0.01 then
		rootJoint.Transform = rootJoint.Transform * CFrame.new(0, 0, -0.9 * s.crouch) * CFrame.Angles(0.15 * s.crouch, 0, 0)
		for _, hipName in ipairs({ "Right Hip", "Left Hip" }) do
			local hip = torso:FindFirstChild(hipName)
			if hip then hip.Transform = hip.Transform * CFrame.Angles(0, 0, (hipName == "Right Hip" and 1 or -1) * 0.9 * s.crouch) end
		end
	end
end
RunService.Stepped:Connect(function(_, dt)
	for _, plr in ipairs(Players:GetPlayers()) do
		local char = plr.Character
		if char then poseCharacter(char, dt, plr == player) end
	end
end)
