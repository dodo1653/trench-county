-- TerminalImmersion: sitting at a café PC glides the camera into the monitor, plays a short
-- RBXfun boot sequence, then reveals the Pulse terminal. Leaving eases the camera back.
-- Hooks the existing PulseTerminal ScreenGui (Client) without changing its behaviour.

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local Lighting = game:GetService("Lighting")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local term = playerGui:WaitForChild("PulseTerminal", 30)
if not term then return end

local GOLD = Color3.fromRGB(214, 178, 104)

------------------------------------------------------------------ boot overlay
local boot = Instance.new("ScreenGui")
boot.Name = "TerminalBoot"
boot.IgnoreGuiInset = true
boot.ResetOnSpawn = false
boot.DisplayOrder = 60
boot.Enabled = false
boot.Parent = playerGui

local bg = Instance.new("Frame")
bg.Size = UDim2.fromScale(1, 1)
bg.BackgroundColor3 = Color3.fromRGB(6, 8, 9)
bg.BorderSizePixel = 0
bg.Parent = boot

local mark = Instance.new("TextLabel")
mark.AnchorPoint = Vector2.new(0.5, 0.5)
mark.Position = UDim2.fromScale(0.5, 0.46)
mark.Size = UDim2.fromOffset(420, 64)
mark.BackgroundTransparency = 1
mark.Text = "RBXfun"
mark.FontFace = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Bold)
mark.TextSize = 54
mark.TextColor3 = Color3.fromRGB(236, 236, 232)
mark.Parent = bg

local sub = Instance.new("TextLabel")
sub.AnchorPoint = Vector2.new(0.5, 0)
sub.Position = UDim2.fromScale(0.5, 0.52)
sub.Size = UDim2.fromOffset(420, 20)
sub.BackgroundTransparency = 1
sub.Text = "Connecting to Pulse"
sub.Font = Enum.Font.Gotham
sub.TextSize = 14
sub.TextColor3 = Color3.fromRGB(140, 146, 150)
sub.Parent = bg

local track = Instance.new("Frame")
track.AnchorPoint = Vector2.new(0.5, 0)
track.Position = UDim2.fromScale(0.5, 0.57)
track.Size = UDim2.fromOffset(220, 2)
track.BackgroundColor3 = Color3.fromRGB(40, 42, 44)
track.BorderSizePixel = 0
track.Parent = bg
local fill = Instance.new("Frame")
fill.Size = UDim2.fromScale(0, 1)
fill.BackgroundColor3 = GOLD
fill.BorderSizePixel = 0
fill.Parent = track

local blur = Instance.new("BlurEffect")
blur.Name = "TerminalBlur"
blur.Size = 0
blur.Parent = Lighting

------------------------------------------------------------------ helpers
local function seatedStation()
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	if not hrp then return nil end
	local world = workspace:FindFirstChild("World")
	local cafe = world and world:FindFirstChild("InternetCafe")
	local stations = {}
	local pcs = cafe and cafe:FindFirstChild("PCStations")
	if pcs then for _, st in ipairs(pcs:GetChildren()) do table.insert(stations, st) end end
	local housePCs = world and world:FindFirstChild("Houses")   -- each house's own PC (2026-10-20)
	if housePCs then
		for _, h in ipairs(housePCs:GetChildren()) do
			local hp = h:FindFirstChild("PCStations")
			if hp then for _, st in ipairs(hp:GetChildren()) do table.insert(stations, st) end end
		end
	end
	local best, bestD = nil, 7
	for _, st in ipairs(stations) do
		local screen = st:FindFirstChild("Screen")
		local seat
		for _, ch in ipairs(st:GetChildren()) do
			if ch.Name:match("^Chair") then seat = ch:FindFirstChild("ChairSeat") end
		end
		if screen and seat then
			local d = (seat.Position - hrp.Position).Magnitude
			if d < bestD then best, bestD = screen, d end
		end
	end
	return best
end

local saved = nil -- { cf, fov, type }
local busy = false

local function runBoot()
	-- 2026-10-21 (user: the PC is a full old desktop): a few POST lines, then the TrenchOS desktop
	-- (StarterPlayerScripts.PCDesktop, _G.TCDesktopEnter) instead of going straight into the terminal
	boot.Enabled = true
	bg.BackgroundTransparency = 0
	bg.BackgroundColor3 = Color3.fromRGB(4, 4, 6)
	mark.Visible, sub.Visible, track.Visible = false, false, false
	local old = bg:FindFirstChild("PC"); if old then old:Destroy() end
	local pc = Instance.new("Frame"); pc.Name = "PC"; pc.Size = UDim2.fromScale(1, 1); pc.BackgroundTransparency = 1; pc.Parent = bg
	local MONO = Font.new("rbxasset://fonts/families/RobotoMono.json")
	local lines = { "TRENCH BIOS v2.04   (c) Trench County Computing", "CPU: TC-86 @ 3.40 GHz  ......  OK", "Memory test: 16384 MB  ......  OK",
		"Network: Trench Cafe LAN  ......  linked", "Starting TrenchOS ..." }
	for i, t in ipairs(lines) do
		task.delay((i - 1) * 0.12, function()
			if not pc.Parent then return end
			local l = Instance.new("TextLabel"); l.BackgroundTransparency = 1; l.Text = t; l.FontFace = MONO; l.TextSize = 15
			l.TextColor3 = Color3.fromRGB(196, 200, 196); l.TextXAlignment = Enum.TextXAlignment.Left
			l.Position = UDim2.fromOffset(48, 40 + (i - 1) * 24); l.Size = UDim2.new(1, -96, 0, 22); l.Parent = pc
		end)
	end
	task.wait(0.95)
	if _G.TCDesktopEnter then _G.TCDesktopEnter() end
	local f = TweenService:Create(bg, TweenInfo.new(0.3), { BackgroundTransparency = 1 })
	for _, d in ipairs(pc:GetDescendants()) do
		if d:IsA("TextLabel") then TweenService:Create(d, TweenInfo.new(0.25), { TextTransparency = 1 }):Play() end
	end
	f:Play(); f.Completed:Wait()
	pc:Destroy()
	boot.Enabled = false
	mark.Visible, sub.Visible, track.Visible = true, true, true
end

local function enter()
	if busy or saved then return end
	local screen = seatedStation()
	if not screen then return end -- opened from the HUD button, not a PC: no camera move
	busy = true
	local root = term:FindFirstChild("Terminal")
	if root then root.Visible = false end -- keep it hidden while the camera travels
	local cam = workspace.CurrentCamera
	saved = { cf = cam.CFrame, fov = cam.FieldOfView, type = cam.CameraType }
	cam.CameraType = Enum.CameraType.Scriptable
	local target = CFrame.lookAt(screen.Position + screen.CFrame.LookVector * 3.4 + Vector3.new(0, 0.15, 0), screen.Position)
	-- hide the terminal behind the boot screen until the camera has arrived
	boot.Enabled = true
	bg.BackgroundTransparency = 1
	mark.TextTransparency, sub.TextTransparency = 1, 1
	fill.Size = UDim2.fromScale(0, 1)
	TweenService:Create(cam, TweenInfo.new(0.75, Enum.EasingStyle.Quart, Enum.EasingDirection.InOut), { CFrame = target, FieldOfView = 46 }):Play()
	TweenService:Create(blur, TweenInfo.new(0.75), { Size = 6 }):Play()
	local dim = TweenService:Create(bg, TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.In, 0, false, 0.45), { BackgroundTransparency = 0 })
	dim:Play(); dim.Completed:Wait()
	if root then root.Visible = true end -- now under the black boot screen
	runBoot()
	busy = false
end

local function leave()
	if not saved then return end
	if _G.TCDesktopLeave then _G.TCDesktopLeave() end   -- the TrenchOS desktop closes with you
	local cam = workspace.CurrentCamera
	local s = saved
	saved = nil
	boot.Enabled = false
		local t = TweenService:Create(cam, TweenInfo.new(0.45, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), { CFrame = s.cf, FieldOfView = s.fov })
	t:Play(); t.Completed:Wait()
	cam.CameraType = Enum.CameraType.Custom
end

------------------------------------------------------------------ app window
-- The terminal is a window over the game (Client sizes it to ~94% of the screen). Behind it the
-- world is blurred and dimmed, and the money/rank HUD hides while it is open.
term.IgnoreGuiInset = true
local backdrop = Instance.new("Frame")
backdrop.Name = "Backdrop"
backdrop.Size = UDim2.fromScale(1, 1)
backdrop.BackgroundColor3 = Color3.fromRGB(4, 7, 14)
backdrop.BackgroundTransparency = 1
backdrop.BorderSizePixel = 0
backdrop.ZIndex = 0
backdrop.Parent = term
local root = term:WaitForChild("Terminal", 10)
if root then
	root.ZIndex = 1
	local shadow = Instance.new("ImageLabel")
	shadow.Name = "WindowShadow"
	shadow.AnchorPoint = Vector2.new(0.5, 0.5)
	shadow.Position = UDim2.fromScale(0.5, 0.5)
	shadow.Size = UDim2.new(1, 60, 1, 60)
	shadow.BackgroundTransparency = 1
	shadow.Image = "rbxasset://textures/ui/TopBar/iconShadow.png"
	shadow.ImageColor3 = Color3.new(0, 0, 0)
	shadow.ImageTransparency = 0.45
	shadow.ScaleType = Enum.ScaleType.Slice
	shadow.SliceCenter = Rect.new(10, 10, 54, 54)
	shadow.ZIndex = 0
	shadow.Parent = root
end
local function backdropOn(on)
	TweenService:Create(backdrop, TweenInfo.new(0.25), { BackgroundTransparency = on and 0.42 or 1 }):Play()
	TweenService:Create(blur, TweenInfo.new(0.3), { Size = on and 14 or 0 }):Play()
end

term.DisplayOrder = 40   -- above the HUD, hotbar and health panel
local function setHudHidden(hidden)
	local HIDE = { BloxHud = true, CombatHud = true, CombatHotbar = true, AdminPanel = true }
	for _, g in ipairs(playerGui:GetChildren()) do   -- (a LocalScript is also named AdminPanel: match ScreenGuis only)
		if g:IsA("ScreenGui") and HIDE[g.Name] then
			if hidden then
				if g:GetAttribute("TermWasEnabled") == nil then g:SetAttribute("TermWasEnabled", g.Enabled) end
				g.Enabled = false
			else
				local was = g:GetAttribute("TermWasEnabled")
				if was ~= nil then g.Enabled = was; g:SetAttribute("TermWasEnabled", nil) end
			end
		end
	end
end

term:GetPropertyChangedSignal("Enabled"):Connect(function()
	setHudHidden(term.Enabled)
	backdropOn(term.Enabled)
	if term.Enabled then task.spawn(enter) else task.spawn(leave) end
end)

------------------------------------------------------------------ escape to exit
-- At a PC: stand up (the client's own seat-leave logic then closes the terminal and tells
-- the server). Opened from the HUD button: just close it.
local UserInputService = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")
local function exitTerminal()
	if not term.Enabled then return end
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local seat = hum and hum.SeatPart
	-- 2026-10-21 (user): closing the PC no longer stands you up (Space does); E opens it again (PCDesktop)
	local _ = seat
	task.delay(0.05, function()
		if term.Enabled and _G.bloxfunCloseTerminal then _G.bloxfunCloseTerminal() end
	end)
end
UserInputService.InputBegan:Connect(function(input)
	-- deliberately ignore gameProcessed: Escape is often sunk by focused text boxes / the core menu
	if input.KeyCode == Enum.KeyCode.Escape then exitTerminal() end
end)
-- Roblox reserves Escape for its menu; if the menu opens, still close the terminal behind it
GuiService.MenuOpened:Connect(exitTerminal)
player.CharacterAdded:Connect(function()
	saved = nil; busy = false; boot.Enabled = false; blur.Size = 0
	workspace.CurrentCamera.CameraType = Enum.CameraType.Custom
end)
