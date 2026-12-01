-- WelcomeScreen (ReplicatedFirst LocalScript, 2026-10-19): the title screen on join, in the spirit of Harrison County's
-- (the user's reference). Black with the title while the world loads, then slow dolly shots around town (shuffled every
-- join, so it doesn't always open on the cafe), each a few seconds, dipping through black between them. The picture is
-- softened: depth-of-field blur, a little general blur, a dark vignette and a muted grade. The title sits in the middle
-- with "Press any key to continue" breathing underneath, the HUD hidden and controls off. A quiet welcome theme plays
-- (our own, sound/music/welcome.py); it fades as you go in (no music in your ears in game).
-- The intro (2026-10-19, user): after "Press any key" every join asks "Would you like to watch the intro?" (Watch it /
-- Not now, Y / N; no answer in 10 s = not now). Watching plays the story in the same style: scene by scene with dips to black and the
-- theme still playing, a line of text per scene (word by word) with a quieter line under it. Trench County, memecoins,
-- you're broke, get a j*b, swap to ROL, trade, print (the Toro 9 on VELLANO's forecourt), MONARCH ("have fun with your
-- money!"). "Skip intro" bottom right. When it ends or is skipped, GameEvents.IntroDone clears the flag.
local RF = game:GetService("ReplicatedFirst")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local SoundService = game:GetService("SoundService")
local Lighting = game:GetService("Lighting")
RF:RemoveDefaultLoadingScreen()

local TITLE = "rbxassetid://92427659973914"          -- ui/out/welcome_title.png (Rye + Cinzel, as on the thumbnails)
local MUSIC = "rbxassetid://106501286337797"         -- "Trench County" welcome theme (sound/music/welcome.py)
local MUSIC_OLD = "rbxassetid://1840684529"          -- the earlier welcome track, kept: swap MUSIC back to use it
local SHOT_TIME, DIP = 11.5, 1.1

-- scenes: from -> to (camera positions), looking at `at` (world). Framed in Studio 2026-10-19.
local SHOTS = {
	{ name = "Trench Cafe", from = Vector3.new(-14, 5.5, 14), to = Vector3.new(24, 5, 12), at = Vector3.new(7, 14, -37) },   -- low, so the fascia sits under the title
	{ name = "Main Street", from = Vector3.new(114, 9.5, 7), to = Vector3.new(98, 8.5, 4), at = Vector3.new(-40, 8, -6) },
	{ name = "Town green", from = Vector3.new(40, 10.5, 100), to = Vector3.new(28, 9.5, 92), at = Vector3.new(-12, 4, 45) },
	{ name = "Liberty Arms", from = Vector3.new(-152, 8, 32), to = Vector3.new(-145, 8.5, 22), at = Vector3.new(-205, 10, 90) },
	{ name = "Market Row", from = Vector3.new(466, 8.5, 127), to = Vector3.new(446, 8, 131), at = Vector3.new(436, 11, 186) },
}

-- the first-join story: each scene is a function (some are framed from things that exist only at run time)
local function v3(x, y, z) return Vector3.new(x, y, z) end
-- the car scene: the Toro 9 on a VELLANO forecourt bay facing the road, its lamps lit (2026-10-20, user: the showroom
-- version looked uncanny, back to the forecourt; lights on)
local CAR_PAD, CAR_LOOK = v3(-201.8, 0.3, 68.5), v3(-0.3, 0, -1).Unit      -- a VELLANO forecourt bay, facing the road
local carFrame                                                          -- set when the Toro 9 is staged
local PC_SHOT = "rbxassetid://134944238298670"                                           -- thumbs/pc_shot (the PC still for the split screen)
local carShownAt                                                        -- the turntable starts turning when its scene starts
local STORY = {
	function() return { from = v3(114, 9.5, 7), to = v3(100, 8.7, 4.5), at = v3(-40, 8, -6),
		text = "This is Trench County.", sub = "Everyone here is one coin away from a new life." } end,
	function() return { from = v3(-3, 7.6, -33), to = v3(-5, 7.2, -36.5), at = v3(-13.5, 5.4, -46),
		text = "People come here for one thing.", sub = "Memecoins." } end,
	function() return { from = v3(24, 5, 12), to = v3(6, 5.4, 13), at = v3(7, 12, -37),
		text = "You just got here with $250.", sub = "That's not even gas money." } end,
	function()
		local sign = workspace:FindFirstChild("Jobs") and workspace.Jobs:FindFirstChild("WantedSign")
		local face = sign and sign:FindFirstChild("ChalkFace")
		local s = { text = "So first, you get a j*b.", sub = "Pull coffees at the counter or sweep the street. $25 a go. Humbling." }
		if face then
			local c = face.CFrame
			s.from = (c * CFrame.new(3.2, 1.6, -9)).Position; s.to = (c * CFrame.new(1.4, 1.1, -6.6)).Position; s.at = c.Position
		else
			s.from, s.to, s.at = v3(16, 6, -44), v3(19, 5.2, -47), v3(24.4, 2.8, -53.6)
		end
		return s
	end,
	function()
		-- right half: you, live, where you stand (the cafe spawn, the shopfront behind), taking your phone out
		local me = Players.LocalPlayer   -- (the `player` local is declared below STORY)
		local root = me.Character and me.Character:FindFirstChild("HumanoidRootPart")
		local s = { text = "Swap your $ for ROL on your phone. Sit at any PC.", sub = "Pulse shows every coin the second it launches.", time = 8 }
		if root and PC_SHOT ~= "" then
			local R = root.CFrame
			s.from = (R * CFrame.new(2.0, 1.3, -11.5)).Position; s.to = (R * CFrame.new(1.5, 1.1, -10.2)).Position; s.at = (R * CFrame.new(0, 0.3, 0)).Position
			s.split = true
		else
			s.from, s.to, s.at = v3(7.6, 6.5, -40.4), v3(5.6, 6.1, -41.4), v3(2.3, 5.7, -42.1)
		end
		return s
	end,
	function() return { from = v3(-1.5, 6.8, -45), to = v3(-3.5, 7.6, -51), at = v3(-7.2, 10.4, -64.8),
		text = "Buy early. Sell higher.", sub = "Or become someone else's exit liquidity." } end,
	function()
		if not carFrame then return nil end
		local P = carFrame
		return { from = (P * CFrame.new(9.5, 3.4, -17)).Position, to = (P * CFrame.new(5, 2.6, -14.5)).Position, at = (P * CFrame.new(0, 2.4, -1)).Position,
			text = "Print enough, and life changes.", sub = "Zuffen 992 Turbo S Nero. $400,000. Paid in full." }
	end,
	function() return { from = v3(433, 10.5, 171), to = v3(428.5, 9.5, 173.5), at = v3(417, 3.8, 190),
		text = "And once you've made it...", sub = "have fun with your money!" } end,
	function() return { from = v3(-14, 5.5, 14), to = v3(4, 5.2, 13), at = v3(7, 13, -37), title = true, time = 7,
		text = "Your story starts at the counter.", sub = "Good luck, trencher." } end,
}
local STORY_TIME = 6.6
local CAR_SCENE = 7                                                    -- the Toro 9 scene (staged just before it)
local SPLIT_SCENE = 5                                                  -- the swap scene: split screen, you on your phone

local player = Players.LocalPlayer
local pg = player:WaitForChild("PlayerGui")
local gui = Instance.new("ScreenGui")
gui.Name = "Welcome"; gui.IgnoreGuiInset = true; gui.DisplayOrder = 1000; gui.ResetOnSpawn = false
local function frame(props, parent)
	local f = Instance.new("Frame")
	f.BorderSizePixel = 0
	for k, v in pairs(props) do f[k] = v end
	f.Parent = parent or gui
	return f
end
-- vignette: four soft edges
local function edge(rot, pos, size)
	local f = frame({ BackgroundColor3 = Color3.new(0, 0, 0), Position = pos, Size = size, ZIndex = 2 })
	local g = Instance.new("UIGradient"); g.Rotation = rot
	g.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.15), NumberSequenceKeypoint.new(1, 1) }); g.Parent = f
end
edge(0, UDim2.fromScale(0, 0), UDim2.fromScale(0.28, 1))
edge(180, UDim2.fromScale(0.72, 0), UDim2.fromScale(0.28, 1))
edge(90, UDim2.fromScale(0, 0), UDim2.fromScale(1, 0.32))
edge(270, UDim2.fromScale(0, 0.68), UDim2.fromScale(1, 0.32))
local wash = frame({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.42), Size = UDim2.fromScale(1, 0.5),
	BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 1, ZIndex = 2 })
local wg = Instance.new("UIGradient"); wg.Rotation = 90
wg.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0.55), NumberSequenceKeypoint.new(1, 1) }); wg.Parent = wash
local black = frame({ Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), ZIndex = 5 })
local title = Instance.new("ImageLabel")
title.Image = TITLE; title.BackgroundTransparency = 1; title.ScaleType = Enum.ScaleType.Fit
title.AnchorPoint = Vector2.new(0.5, 0.5); title.Position = UDim2.fromScale(0.5, 0.38); title.Size = UDim2.fromScale(0.52, 0.16)
title.ImageTransparency = 1; title.ZIndex = 6; title.Parent = gui
local press = Instance.new("TextLabel")
press.BackgroundTransparency = 1; press.Text = "Press any key to continue"
press.FontFace = Font.new("rbxasset://fonts/families/Guru.json", Enum.FontWeight.Regular, Enum.FontStyle.Italic)
press.TextColor3 = Color3.fromRGB(226, 218, 200); press.TextSize = 20; press.TextTransparency = 1
press.TextStrokeColor3 = Color3.new(0, 0, 0); press.TextStrokeTransparency = 0.55
press.AnchorPoint = Vector2.new(0.5, 0.5); press.Position = UDim2.fromScale(0.5, 0.49); press.Size = UDim2.fromScale(0.4, 0.04)
press.ZIndex = 6; press.Parent = gui
local sizer = Instance.new("UITextSizeConstraint"); sizer.MaxTextSize = 22; sizer.Parent = press
-- story captions (lower third): the line comes in word by word, the quieter line under it
local CAP_FONT = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.SemiBold)
local capHolder = frame({ BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.8), Size = UDim2.fromOffset(1400, 110), ZIndex = 4 })
local capScale = Instance.new("UIScale"); capScale.Parent = capHolder
local capLine = frame({ BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 56), ZIndex = 4 }, capHolder)
local capLayout = Instance.new("UIListLayout")
capLayout.FillDirection = Enum.FillDirection.Horizontal; capLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
capLayout.VerticalAlignment = Enum.VerticalAlignment.Center; capLayout.SortOrder = Enum.SortOrder.LayoutOrder; capLayout.Padding = UDim.new(0, 11)
capLayout.Parent = capLine
local capSub = Instance.new("TextLabel")
capSub.BackgroundTransparency = 1; capSub.Text = ""; capSub.FontFace = press.FontFace; capSub.TextSize = 25
capSub.TextColor3 = Color3.fromRGB(226, 218, 200); capSub.TextTransparency = 1; capSub.TextStrokeColor3 = Color3.new(0, 0, 0); capSub.TextStrokeTransparency = 1
capSub.Position = UDim2.fromOffset(0, 62); capSub.Size = UDim2.new(1, 0, 0, 32); capSub.ZIndex = 4; capSub.Parent = capHolder
local skipBtn = Instance.new("TextButton")
skipBtn.Text = "Skip intro"; skipBtn.FontFace = press.FontFace; skipBtn.TextSize = 19; skipBtn.TextColor3 = Color3.fromRGB(226, 218, 200)
skipBtn.TextTransparency = 1; skipBtn.BackgroundTransparency = 1; skipBtn.AutoButtonColor = false; skipBtn.Visible = false
skipBtn.TextStrokeColor3 = Color3.new(0, 0, 0); skipBtn.TextStrokeTransparency = 0.6
skipBtn.AnchorPoint = Vector2.new(1, 1); skipBtn.Position = UDim2.new(1, -34, 1, -28); skipBtn.Size = UDim2.fromOffset(120, 30); skipBtn.ZIndex = 7
skipBtn.Parent = gui
skipBtn.MouseEnter:Connect(function() TweenService:Create(skipBtn, TweenInfo.new(0.2), { TextTransparency = 0 }):Play() end)
skipBtn.MouseLeave:Connect(function() TweenService:Create(skipBtn, TweenInfo.new(0.2), { TextTransparency = 0.35 }):Play() end)
gui.Parent = pg
TweenService:Create(title, TweenInfo.new(1.6, Enum.EasingStyle.Sine), { ImageTransparency = 0 }):Play()

-- the softened picture (removed on continue)
local fx = {}
local function effect(class, props)
	local e = Instance.new(class)
	for k, v in pairs(props) do e[k] = v end
	e.Name = "Welcome" .. class; e.Parent = Lighting
	table.insert(fx, e)
	return e
end
effect("DepthOfFieldEffect", { FarIntensity = 0.55, FocusDistance = 34, InFocusRadius = 18, NearIntensity = 0.75 })
effect("BlurEffect", { Size = 3 })
effect("ColorCorrectionEffect", { Saturation = -0.12, Contrast = 0.06, Brightness = -0.02, TintColor = Color3.fromRGB(244, 238, 230) })

-- music: only here
local music = Instance.new("Sound")
music.Name = "WelcomeMusic"; music.SoundId = MUSIC; music.Looped = true; music.Volume = 0
music.Parent = SoundService
-- the world's own music (Trench Cafe radio, building music: tag WorldMusic) is hushed on this screen only, so it never
-- plays under the welcome theme as the camera passes the cafe (2026-10-19, user); faded back in on continue
local CS_ = game:GetService("CollectionService")
local hushed = {}
local function hush(s)
	if s:IsA("Sound") and hushed[s] == nil then hushed[s] = s.Volume; s.Volume = 0 end
end
for _, s in ipairs(CS_:GetTagged("WorldMusic")) do hush(s) end
local hushConn = CS_:GetInstanceAddedSignal("WorldMusic"):Connect(hush)
local hushLoop = RunService.Heartbeat:Connect(function()
	for s, v in pairs(hushed) do if s.Parent and s.Volume ~= 0 then hushed[s] = s.Volume; s.Volume = 0 end end
end)
local function unhush()
	hushConn:Disconnect(); hushLoop:Disconnect()
	for s, v in pairs(hushed) do
		if s.Parent then TweenService:Create(s, TweenInfo.new(4, Enum.EasingStyle.Sine), { Volume = v }):Play() end
	end
	hushed = {}
end
task.spawn(function()
	-- if the theme can't load (still in moderation, say), fall back to the earlier track
	local cp = game:GetService("ContentProvider")
	local okLoad = false
	pcall(function() cp:PreloadAsync({ music }, function(_, st) okLoad = st == Enum.AssetFetchStatus.Success end) end)
	if not okLoad then music.SoundId = MUSIC_OLD end
	music:Play()
	TweenService:Create(music, TweenInfo.new(4), { Volume = 0.5 }):Play()
end)

-- hide every other ScreenGui while the title is up (restored on continue)
local hidden = {}
local active = true
-- your own character stays out of the cinematic (2026-10-19, user: it showed up in the PC and market-wall shots):
-- invisible on this screen, its name tag off, no E prompts popping up over the scenes; all back on continue
local PPS = game:GetService("ProximityPromptService")
local promptsWere = PPS.Enabled
local hiddenTags = {}
local showSelfNow = false                                              -- the split scene films you (set by splitIn)
local function hideSelf(on)
	local ch = player.Character
	if not ch then return end
	for _, d in ipairs(ch:GetDescendants()) do
		if d:IsA("BasePart") or d:IsA("Decal") then d.LocalTransparencyModifier = on and 1 or 0
		elseif d:IsA("BillboardGui") then
			if on and d.Enabled then hiddenTags[d] = true; d.Enabled = false
			elseif not on and hiddenTags[d] then d.Enabled = true end
		end
	end
	if not on then hiddenTags = {} end
end
local hideConn = RunService.Heartbeat:Connect(function()
	if not active then return end
	for _, sg in ipairs(pg:GetChildren()) do
		if sg:IsA("ScreenGui") and sg ~= gui and sg.Enabled then hidden[sg] = true; sg.Enabled = false end
	end
	hideSelf(true)
	if showSelfNow then   -- the split scene films you: the body shows, the name tag stays off
		for _, d in ipairs(player.Character and player.Character:GetDescendants() or {}) do
			if d:IsA("BasePart") or d:IsA("Decal") then d.LocalTransparencyModifier = 0 end
		end
	end
	PPS.Enabled = false
end)

-- the shots: shuffled, each a slow eased dolly
local order = {}
for i = 1, #SHOTS do order[i] = i end
for i = #order, 2, -1 do local j = math.random(i); order[i], order[j] = order[j], order[i] end
local cam = workspace.CurrentCamera
local shotIdx, shotStart = 1, os.clock()
local cur                                                              -- the story's current scene (nil = title shots)
local function ease(t) return t * t * (3 - 2 * t) end
RunService:BindToRenderStep("WelcomeCamera", Enum.RenderPriority.Last.Value + 100, function()
	if not active then return end
	cam.CameraType = Enum.CameraType.Scriptable
	local s = cur or SHOTS[order[shotIdx]]
	local a = ease(math.clamp((os.clock() - shotStart) / (s.time or SHOT_TIME), 0, 1))
	local pos = s.from:Lerp(s.to, a)
	cam.CFrame = CFrame.lookAt(pos, s.at + Vector3.new(0, math.sin(os.clock() * 0.2) * 0.25, 0))
	cam.FieldOfView = s.fov or 50
	if s.split then   -- the subject in the middle of the right half (the PC picture covers the left half)
		local vp = cam.ViewportSize
		local tanH = math.tan(math.rad(25)) * vp.X / math.max(1, vp.Y)
		cam.CFrame = cam.CFrame * CFrame.Angles(0, math.atan(0.5 * tanH), 0)
	end
end)
local live = false
task.spawn(function()
	while active do
		task.wait(0.1)
		if live and os.clock() - shotStart > SHOT_TIME - DIP then
			TweenService:Create(black, TweenInfo.new(DIP, Enum.EasingStyle.Sine), { BackgroundTransparency = 0 }):Play()
			task.wait(DIP)
			if not active then break end
			shotIdx = shotIdx % #order + 1
			shotStart = os.clock()
			TweenService:Create(black, TweenInfo.new(DIP * 1.3, Enum.EasingStyle.Sine), { BackgroundTransparency = 1 }):Play()
		end
	end
end)

-- wait for the world, then lift the black
if not game:IsLoaded() then game.Loaded:Wait() end
local char = player.Character or player.CharacterAdded:Wait()
local controls
pcall(function()
	controls = require(player:WaitForChild("PlayerScripts"):WaitForChild("PlayerModule")):GetControls()
	controls:Disable()
end)
pcall(function() workspace:WaitForChild("World", 20):WaitForChild("InternetCafe", 20) end)
task.wait(1.2)
shotStart = os.clock()
live = true
TweenService:Create(black, TweenInfo.new(2.5, Enum.EasingStyle.Sine), { BackgroundTransparency = 1 }):Play()
TweenService:Create(wash, TweenInfo.new(2.5), { BackgroundTransparency = 0 }):Play()
task.wait(1.6)
local pulse = TweenService:Create(press, TweenInfo.new(1.4, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { TextTransparency = 0.05 })
press.TextTransparency = 0.85
pulse:Play()

-- ---------------------------------------------------------------- the first-join story
local skipped = false
skipBtn.MouseButton1Click:Connect(function() skipped = true end)
local function hold(t)
	local t0 = os.clock()
	while os.clock() - t0 < t and not skipped do task.wait(0.05) end
end
local function fit()
	capScale.Scale = math.clamp(cam.ViewportSize.Y / 1080, 0.55, 1.4) * math.min(1, cam.ViewportSize.X / (1400 * math.clamp(cam.ViewportSize.Y / 1080, 0.55, 1.4)))
end
local function showCaption(text, sub)
	for _, c in ipairs(capLine:GetChildren()) do if c:IsA("Frame") then c:Destroy() end end
	fit()
	local i = 0
	for word in text:gmatch("%S+") do
		i += 1
		local box = frame({ BackgroundTransparency = 1, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 56), LayoutOrder = i, ZIndex = 4 }, capLine)
		local l = Instance.new("TextLabel")
		l.BackgroundTransparency = 1; l.AutomaticSize = Enum.AutomaticSize.X; l.Size = UDim2.fromOffset(0, 56); l.Position = UDim2.fromOffset(0, 12)
		l.Text = word; l.FontFace = CAP_FONT; l.TextSize = 44; l.TextColor3 = Color3.fromRGB(246, 242, 234)
		l.TextTransparency = 1; l.TextStrokeColor3 = Color3.new(0, 0, 0); l.TextStrokeTransparency = 1; l.ZIndex = 4
		l.Parent = box
		task.delay(0.11 * (i - 1), function()
			TweenService:Create(l, TweenInfo.new(0.75, Enum.EasingStyle.Quint), { TextTransparency = 0, TextStrokeTransparency = 0.72, Position = UDim2.fromOffset(0, 0) }):Play()
		end)
	end
	capSub.Text = sub or ""
	task.delay(0.11 * i + 0.55, function()
		if capSub.Text == (sub or "") then
			TweenService:Create(capSub, TweenInfo.new(0.9, Enum.EasingStyle.Sine), { TextTransparency = 0.06, TextStrokeTransparency = 0.6 }):Play()
		end
	end)
end
local function hideCaption(t)
	for _, box in ipairs(capLine:GetChildren()) do
		local l = box:FindFirstChildOfClass("TextLabel")
		if l then TweenService:Create(l, TweenInfo.new(t, Enum.EasingStyle.Sine), { TextTransparency = 1, TextStrokeTransparency = 1, Position = UDim2.fromOffset(0, -6) }):Play() end
	end
	TweenService:Create(capSub, TweenInfo.new(t, Enum.EasingStyle.Sine), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
end
-- the swap scene's split screen (2026-10-20, user: "show the player's character equipping the phone in game normally on
-- a split screen", centred captions, nothing else on it). Roblox draws one world camera at a time, so the left half is
-- a still of the PC shot taken in game (thumbs/pc_shot: 3 stitched captures, graded like the intro) easing in slowly,
-- and the right half is the live camera on your own character, who takes the phone out the normal way (PhoneHold:
-- PhoneService puts it in your hand, PhonePose raises the arm) and puts it away again in the dip to black.
local split = frame({ Name = "Split", Position = UDim2.fromScale(0, 0), Size = UDim2.fromScale(0.5, 1),
	BackgroundColor3 = Color3.new(0, 0, 0), ZIndex = 3, Visible = false, ClipsDescendants = true })
local splitPic = Instance.new("ImageLabel")
splitPic.Name = "PC"; splitPic.BackgroundTransparency = 1; splitPic.Image = PC_SHOT; splitPic.ScaleType = Enum.ScaleType.Crop
splitPic.AnchorPoint = Vector2.new(0.5, 0.5); splitPic.Position = UDim2.fromScale(0.5, 0.5); splitPic.Size = UDim2.fromScale(1, 1)
splitPic.ZIndex = 3; splitPic.Parent = split
frame({ Name = "Divider", AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.new(0, 2, 1, 0),
	BackgroundColor3 = Color3.new(0, 0, 0), ZIndex = 4 }, split)
local function phoneHold(on)
	pcall(function() game:GetService("ReplicatedStorage"):WaitForChild("GameEvents"):WaitForChild("PhoneHold", 3):FireServer(on) end)
end
local function splitIn(t)
	split.Visible = true
	splitPic.Size = UDim2.fromScale(1.07, 1.07); splitPic.Position = UDim2.fromScale(0.53, 0.5)
	TweenService:Create(splitPic, TweenInfo.new(t, Enum.EasingStyle.Sine), { Size = UDim2.fromScale(1, 1), Position = UDim2.fromScale(0.5, 0.5) }):Play()
	showSelfNow = true
	task.delay(1.4, function() if showSelfNow then phoneHold(true) end end)
	-- a soft warm fill from the camera side so you read against the dim shopfront (local, removed after the scene)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if root then
		local fill = Instance.new("Part")
		fill.Name = "IntroFill"; fill.Anchored = true; fill.CanCollide = false; fill.CanQuery = false; fill.CanTouch = false
		fill.Transparency = 1; fill.Size = Vector3.new(0.2, 0.2, 0.2); fill.CFrame = root.CFrame * CFrame.new(1.5, 2.6, -4.5)
		local l = Instance.new("PointLight"); l.Color = Color3.fromRGB(255, 228, 196); l.Brightness = 1.1; l.Range = 11; l.Shadows = false; l.Parent = fill
		fill.Parent = workspace
	end
end
local function splitOut()
	split.Visible = false
	showSelfNow = false
	phoneHold(false)
	local fill = workspace:FindFirstChild("IntroFill"); if fill then fill:Destroy() end
end
-- the Toro 9 on a VELLANO bay (a local copy of the dealership book's preview; nobody else sees it)
local function stageCar()
	local cars = game:GetService("ReplicatedStorage"):FindFirstChild("Previews")
	cars = cars and cars:FindFirstChild("Cars")
	local src = cars and (cars:FindFirstChild("toro_nero") or cars:FindFirstChild("toro_oro") or cars:FindFirstChild("toro_v12"))
	if not src then return nil end
	local car = src:Clone()
	car.Name = "IntroCar"
	for _, d in ipairs(car:GetDescendants()) do
		if d:IsA("BasePart") then d.Anchored = true; d.CanCollide = false; d.CanQuery = false; d.CanTouch = false
			-- (2026-10-20, user: the gold car read as flat cream plastic) black paint with a clear-coat sheen
			if d:GetAttribute("Look") == "Paint" then d.Reflectance = 0.16 end
		elseif d:IsA("BaseScript") then d:Destroy() end
	end
	local params = RaycastParams.new(); params.FilterType = Enum.RaycastFilterType.Exclude; params.FilterDescendantsInstances = { car }
	local hit = workspace:Raycast(CAR_PAD + Vector3.new(0, 12, 0), Vector3.new(0, -30, 0), params)
	local ground = Vector3.new(CAR_PAD.X, hit and hit.Position.Y or CAR_PAD.Y, CAR_PAD.Z)
	carFrame = CFrame.lookAt(ground, ground + CAR_LOOK)
	local _, size = car:GetBoundingBox()
	-- the preview's nose is its -Z end (headlamps at -Z, the plate at the tail); its pivot faces +Z, hence the half turn
	local base = carFrame * CFrame.new(0, size.Y / 2, 0) * CFrame.Angles(0, math.pi, 0)
	car:PivotTo(base)
	-- lights on (2026-10-20, user): the front light bar and the full-width tail bar glow (the DRLs are lit in the model)
	local ring = car:FindFirstChild("LampRing", true)
	if ring and ring:IsA("BasePart") then
		local sa = ring:FindFirstChildOfClass("SurfaceAppearance"); if sa then sa:Destroy() end
		ring.Material = Enum.Material.Neon; ring.Color = Color3.fromRGB(255, 244, 226)
	end
	local tail = car:FindFirstChild("BrakeLight", true)
	if tail and tail:IsA("BasePart") then
		local sa = tail:FindFirstChildOfClass("SurfaceAppearance"); if sa then sa:Destroy() end
		tail.Material = Enum.Material.Neon; tail.Color = Color3.fromRGB(196, 16, 14)
		local l = Instance.new("PointLight"); l.Color = Color3.fromRGB(255, 40, 30); l.Brightness = 1.4; l.Range = 8; l.Parent = tail
	end
	car.Parent = workspace
	return car
end
-- every join (user, 2026-10-19): ask whether to watch the intro. Watch it / Not now (Y / N too); no answer in 10 s = not now
local ask = frame({ BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(640, 150), ZIndex = 6, Visible = false })
local askScale = Instance.new("UIScale"); askScale.Parent = ask
local function askLabel(text, font, size, y, h, alpha)
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1; l.Text = text; l.FontFace = font; l.TextSize = size; l.TextColor3 = Color3.fromRGB(240, 234, 222)
	l.TextTransparency = 1; l.TextStrokeColor3 = Color3.new(0, 0, 0); l.TextStrokeTransparency = 1; l:SetAttribute("Alpha", alpha or 0)
	l.Position = UDim2.fromOffset(0, y); l.Size = UDim2.new(1, 0, 0, h); l.ZIndex = 6; l.Parent = ask
	return l
end
askLabel("Would you like to watch the intro?", CAP_FONT, 32, 0, 40)
askLabel("A short tour of Trench County, about a minute. You can skip it any time.", press.FontFace, 19, 42, 24, 0.15)
local countdown = askLabel("", press.FontFace, 16, 128, 20, 0.45)
local choice
local function askButton(text, x, value)
	local b = Instance.new("TextButton")
	b.Text = text; b.FontFace = CAP_FONT; b.TextSize = 22; b.TextColor3 = Color3.fromRGB(240, 234, 222); b.AutoButtonColor = false
	b.BackgroundColor3 = Color3.new(0, 0, 0); b.BackgroundTransparency = 1; b.TextTransparency = 1; b:SetAttribute("Alpha", 0)
	b.AnchorPoint = Vector2.new(0.5, 0); b.Position = UDim2.new(0.5, x, 0, 80); b.Size = UDim2.fromOffset(170, 40); b.ZIndex = 6; b.Parent = ask
	local st = Instance.new("UIStroke"); st.Color = Color3.fromRGB(240, 234, 222); st.Thickness = 1; st.Transparency = 1
	st.ApplyStrokeMode = Enum.ApplyStrokeMode.Border; st.Parent = b
	b.MouseEnter:Connect(function() TweenService:Create(b, TweenInfo.new(0.15), { BackgroundTransparency = 0.55 }):Play() end)
	b.MouseLeave:Connect(function() TweenService:Create(b, TweenInfo.new(0.15), { BackgroundTransparency = 1 }):Play() end)
	b.MouseButton1Click:Connect(function() if choice == nil then choice = value end end)
	return b, st
end
local _, watchStroke = askButton("Watch it", -95, true)
local _, skipStroke = askButton("Not now", 95, false)
local function fadeAsk(show, t)
	for _, d in ipairs(ask:GetChildren()) do
		if d:IsA("TextLabel") or d:IsA("TextButton") then
			TweenService:Create(d, TweenInfo.new(t), { TextTransparency = show and d:GetAttribute("Alpha") or 1, TextStrokeTransparency = show and 0.6 or 1 }):Play()
		end
	end
	for _, st in ipairs({ watchStroke, skipStroke }) do TweenService:Create(st, TweenInfo.new(t), { Transparency = show and 0.35 or 1 }):Play() end
end
UIS.InputBegan:Connect(function(input)
	if not ask.Visible or choice ~= nil then return end
	if input.KeyCode == Enum.KeyCode.Y or input.KeyCode == Enum.KeyCode.Return then choice = true
	elseif input.KeyCode == Enum.KeyCode.N then choice = false end
end)
local function askIntro()
	TweenService:Create(press, TweenInfo.new(0.4), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
	askScale.Scale = math.clamp(cam.ViewportSize.Y / 1080, 0.6, 1.3)
	ask.Visible = true
	fadeAsk(true, 0.6)
	local t0 = os.clock()
	while choice == nil do
		local left = 10 - (os.clock() - t0)
		if left <= 0 then choice = false break end
		countdown.Text = string.format("Going in without it in %d", math.ceil(left))
		task.wait(0.1)
	end
	fadeAsk(false, 0.4)
	task.delay(0.45, function() ask.Visible = false end)
	return choice
end
local function playStory()
	live = false                                                       -- the title shots stop cycling
	TweenService:Create(press, TweenInfo.new(0.5), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
	TweenService:Create(title, TweenInfo.new(0.7), { ImageTransparency = 1 }):Play()
	TweenService:Create(black, TweenInfo.new(0.8, Enum.EasingStyle.Sine), { BackgroundTransparency = 0 }):Play()
	task.wait(0.85)
	-- a clearer picture for the tour (the title shots stay dreamier)
	for _, e in ipairs(fx) do
		if e:IsA("BlurEffect") then e.Size = 0
		elseif e:IsA("DepthOfFieldEffect") then e.FarIntensity = 0.28; e.NearIntensity = 0.3; e.InFocusRadius = 30 end
	end
	local car
	skipBtn.Visible = true
	TweenService:Create(skipBtn, TweenInfo.new(1.2), { TextTransparency = 0.35 }):Play()
	-- Studio only: workspace attribute IntroStartAt = n starts the story at scene n (for checking one scene)
	local startAt = RunService:IsStudio() and tonumber(workspace:GetAttribute("IntroStartAt")) or 1
	for i, make in ipairs(STORY) do
		if skipped then break end
		if i < startAt then continue end
		-- the world streams in around the player: ask for each scene's ground first, while the screen is black
		if i == CAR_SCENE then
			pcall(function() player:RequestStreamAroundAsync(CAR_PAD, 4) end)
			car = stageCar()
		end
		local ok, s = pcall(make)
		if ok and s then
			pcall(function() player:RequestStreamAroundAsync(s.at:Lerp(s.to, 0.5), 3) end)
			s.time = s.time or STORY_TIME
			cur = s; shotStart = os.clock()
			if i == CAR_SCENE then carShownAt = os.clock() end
			if s.split then splitIn(s.time) end
			TweenService:Create(black, TweenInfo.new(1.1, Enum.EasingStyle.Sine), { BackgroundTransparency = 1 }):Play()
			if s.title then TweenService:Create(title, TweenInfo.new(1.8, Enum.EasingStyle.Sine), { ImageTransparency = 0 }):Play() end
			hold(0.6)
			if skipped then break end
			showCaption(s.text, s.sub)
			hold(s.time - 0.6 - DIP - 0.7)
			hideCaption(skipped and 0.25 or 0.6)
			hold(0.7)
			if i < #STORY and not skipped then
				TweenService:Create(black, TweenInfo.new(DIP, Enum.EasingStyle.Sine), { BackgroundTransparency = 0 }):Play()
				hold(DIP)
			end
			if s.split then
				if skipped then TweenService:Create(black, TweenInfo.new(0.25), { BackgroundTransparency = 0 }):Play(); task.wait(0.25) end
				splitOut()
			end
		end
	end
	if skipped then hideCaption(0.25) end
	TweenService:Create(skipBtn, TweenInfo.new(0.3), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
	pcall(function() game:GetService("ReplicatedStorage"):WaitForChild("GameEvents"):WaitForChild("IntroDone", 5):FireServer() end)
	return car
end

-- any key, click or tap
local ready = false
task.delay(0.6, function() ready = true end)
local done = false
local function continue()
	if done or not ready then return end
	done = true
	pulse:Cancel()
	local introCar
	if askIntro() then introCar = playStory()
	else pcall(function() game:GetService("ReplicatedStorage"):WaitForChild("GameEvents"):WaitForChild("IntroDone", 5):FireServer() end) end
	TweenService:Create(black, TweenInfo.new(0.6), { BackgroundTransparency = 0 }):Play()
	TweenService:Create(music, TweenInfo.new(5), { Volume = 0 }):Play()
	task.wait(0.65)
	active = false
	hideConn:Disconnect()
	hideSelf(false)
	PPS.Enabled = promptsWere
	RunService:UnbindFromRenderStep("WelcomeCamera")
	for _, e in ipairs(fx) do e:Destroy() end
	if introCar then introCar:Destroy() end
	for _, d in ipairs(gui:GetChildren()) do if d ~= black and d:IsA("GuiObject") then d.Visible = false end end
	cam.CameraType = Enum.CameraType.Custom
	cam.FieldOfView = 70
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if hum then cam.CameraSubject = hum end
	-- hand the camera over from just behind the character (it kept the last cinematic shot's distance and direction
	-- and squeezed in through the walls, ending up under a desk)
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if root then
		cam.CFrame = CFrame.lookAt((root.CFrame * CFrame.new(0, 3.5, 11)).Position, root.Position + Vector3.new(0, 1.5, 0))
	end
	for sg in pairs(hidden) do if sg.Parent then sg.Enabled = true end end
	if controls then pcall(function() controls:Enable() end) end
	_G.TCWelcomeDone = true
	unhush()
	if _G.TCWelcomeDoneHook then pcall(_G.TCWelcomeDoneHook) end
	task.wait(0.2)
	TweenService:Create(black, TweenInfo.new(1.0, Enum.EasingStyle.Sine), { BackgroundTransparency = 1 }):Play()
	task.wait(5.2)
	music:Stop(); music:Destroy()
	gui:Destroy()
end
UIS.InputBegan:Connect(function(input)
	local t = input.UserInputType
	if t == Enum.UserInputType.Keyboard or t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.Touch
		or t == Enum.UserInputType.Gamepad1 then
		task.spawn(continue)
	end
end)
