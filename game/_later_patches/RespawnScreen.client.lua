-- RespawnScreen (2026-10-21, user: "remake the loading screen when I reset, relevant to my game, not that RBXFUN thing"):
-- replaces StarterGui.LoadingScreen (the old "RBXfun / the corner to 1000x your life" splash, now disabled). When you
-- die the street holds a moment, then the world softens behind a blur and a light grade (no black screen, no loading
-- bar: user 2026-10-21) with the Trench County title, a quiet line and one tip about the town over it, while you
-- respawn and the world around you streams in. It lifts by itself once you're standing (any key after a second lifts it sooner). Joining is covered by
-- ReplicatedFirst.WelcomeScreen, so the first spawn never shows it.
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")

local player = Players.LocalPlayer
local pg = player:WaitForChild("PlayerGui")

local TITLE = "rbxassetid://92427659973914"   -- the welcome screen's title (thumbs/welcome_title.py)
local SANS = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.SemiBold)
local ITAL = Font.new("rbxasset://fonts/families/Guru.json", Enum.FontWeight.Regular, Enum.FontStyle.Italic)
local INK = Color3.fromRGB(232, 228, 218)
local DIM = Color3.fromRGB(150, 146, 136)

local LINES = { "Back on your feet.", "Another day in the trenches.", "Shake it off.", "The town kept moving without you." }
local TIPS = {
	"Seventy percent of your wallet stays where you fell. Bank it at an ATM.",
	"Cash in your briefcase is safe when you go down.",
	"Sit at any cafe PC, or press T, to trade on Pulse.",
	"Broke? The cafe and the street sweeper pay $25 a go.",
	"Halloran Garage fixes bullet holes, glass and blown tyres.",
	"A car left burning goes up. Stand back.",
	"Swap $ for ROL on your phone's wallet.",
	"Lock your car with O so nobody drives off in it.",
	"The coast road runs from the houses to West End.",
}

local gui = Instance.new("ScreenGui")
gui.Name = "RespawnScreen"; gui.ResetOnSpawn = false; gui.IgnoreGuiInset = true; gui.DisplayOrder = 95
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling; gui.Enabled = false; gui.Parent = pg

local bg = Instance.new("Frame")
bg.Size = UDim2.fromScale(1, 1); bg.BackgroundColor3 = Color3.fromRGB(4, 4, 5); bg.BorderSizePixel = 0; bg.BackgroundTransparency = 1; bg.Parent = gui
-- a soft band of shade behind the words only (the rest of the screen stays the world, blurred)
local band = Instance.new("Frame")
band.AnchorPoint = Vector2.new(0.5, 0.5); band.Position = UDim2.fromScale(0.5, 0.5); band.Size = UDim2.fromScale(1, 0.62)
band.BackgroundColor3 = Color3.fromRGB(6, 6, 7); band.BorderSizePixel = 0; band.BackgroundTransparency = 1; band.Parent = bg
local bandG = Instance.new("UIGradient")
bandG.Rotation = 90
bandG.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.35, 0.45), NumberSequenceKeypoint.new(0.65, 0.45), NumberSequenceKeypoint.new(1, 1) })
bandG.Parent = band
local Lighting = game:GetService("Lighting")
local blur = Instance.new("BlurEffect"); blur.Name = "RespawnBlur"; blur.Size = 0; blur.Enabled = false; blur.Parent = Lighting
local grade = Instance.new("ColorCorrectionEffect"); grade.Name = "RespawnGrade"; grade.Enabled = false; grade.Parent = Lighting

local title = Instance.new("ImageLabel")
title.BackgroundTransparency = 1; title.Image = TITLE; title.ScaleType = Enum.ScaleType.Fit; title.ImageTransparency = 1
title.AnchorPoint = Vector2.new(0.5, 0.5); title.Position = UDim2.fromScale(0.5, 0.42); title.Size = UDim2.fromScale(0.34, 0.16); title.Parent = bg
local tc = Instance.new("UISizeConstraint"); tc.MaxSize = Vector2.new(560, 190); tc.Parent = title

local function text(font, size, color, y)
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1; l.FontFace = font; l.TextSize = size; l.TextColor3 = color; l.TextTransparency = 1
	l.AnchorPoint = Vector2.new(0.5, 0.5); l.Position = UDim2.fromScale(0.5, y); l.Size = UDim2.new(0.8, 0, 0, size + 8)
	l.TextWrapped = true; l.Parent = bg
	return l
end
local line = text(SANS, 24, INK, 0.56)
local tip = text(ITAL, 19, Color3.fromRGB(196, 190, 176), 0.61)
for _, l in ipairs({ line, tip }) do l.TextStrokeColor3 = Color3.new(0, 0, 0); l.TextStrokeTransparency = 1 end

local function tween(o, t, props, style)
	local tw = TweenService:Create(o, TweenInfo.new(t, style or Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), props)
	tw:Play()
	return tw
end

local seq = 0
local showing = false
local skipReady = false
local tipIndex = math.random(1, #TIPS)

local function show()
	seq += 1
	showing = true
	tipIndex = tipIndex % #TIPS + 1
	line.Text = LINES[math.random(1, #LINES)]
	tip.Text = TIPS[tipIndex]
	gui.Enabled = true
	blur.Enabled, grade.Enabled = true, true
	tween(blur, 1.2, { Size = 16 })
	tween(grade, 1.2, { Saturation = -0.35, Brightness = -0.06, Contrast = 0.05 })
	tween(band, 1.0, { BackgroundTransparency = 0 })
	task.delay(0.5, function()
		if not showing then return end
		tween(title, 1.0, { ImageTransparency = 0 })
		task.wait(0.35); if showing then tween(line, 0.8, { TextTransparency = 0, TextStrokeTransparency = 0.75 }) end
		task.wait(0.35); if showing then tween(tip, 0.8, { TextTransparency = 0.05, TextStrokeTransparency = 0.8 }) end
	end)
end

local function hide()
	if not showing then return end
	showing = false
	local my = seq
	for _, o in ipairs({ title }) do tween(o, 0.6, { ImageTransparency = 1 }) end
	for _, o in ipairs({ line, tip }) do tween(o, 0.5, { TextTransparency = 1, TextStrokeTransparency = 1 }) end
	task.wait(0.3)
	tween(band, 1.0, { BackgroundTransparency = 1 })
	tween(blur, 1.0, { Size = 0 })
	tween(grade, 1.0, { Saturation = 0, Brightness = 0, Contrast = 0 })
	task.delay(1.05, function() if my == seq and not showing then gui.Enabled = false; blur.Enabled = false; grade.Enabled = false end end)
end

-- waits for what is actually left to do: the new character, then the ground around it streaming in
local function waitReady(char)
	local t0 = os.clock()
	local root = char:WaitForChild("HumanoidRootPart", 15)
	task.delay(1, function() skipReady = true end)
	if root and workspace.StreamingEnabled then
		pcall(function() player:RequestStreamAroundAsync(root.Position, 8) end)
	end
	-- give the floor a moment to arrive (the character stands on it, the HUD has rebuilt)
	local rp = RaycastParams.new(); rp.FilterType = Enum.RaycastFilterType.Exclude; rp.FilterDescendantsInstances = { char }
	while root and os.clock() - t0 < 8 do
		if workspace:Raycast(root.Position, Vector3.new(0, -12, 0), rp) then break end
		task.wait(0.1)
	end
	-- the tip stays readable for at least ~2.4 s in total
	local shownFor = os.clock() - t0
	if shownFor < 1.6 then task.wait(1.6 - shownFor) end
end

UserInputService.InputBegan:Connect(function(input, processed)
	if not showing or not skipReady then return end
	if input.UserInputType == Enum.UserInputType.Keyboard or input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		hide()
	end
end)

local function hook(char)
	local hum = char:WaitForChild("Humanoid", 10)
	if not hum then return end
	hum.Died:Connect(function()
		-- the street holds a moment (ragdoll, the cash dropping), then black
		task.wait(1.4)
		if hum.Health <= 0 then skipReady = false; show() end
	end)
end

local first = true
player.CharacterAdded:Connect(function(char)
	if first then first = false; hook(char); return end   -- joining: the welcome screen does this
	hook(char)
	if showing then
		task.spawn(function()
			local my = seq
			waitReady(char)
			skipReady = true
			if my == seq then hide() end
		end)
	end
end)
if player.Character then first = false; hook(player.Character) end
