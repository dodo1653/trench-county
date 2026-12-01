local Players = game:GetService("Players")

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local UserInputService = game:GetService("UserInputService")

local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer

local GameEvents = ReplicatedStorage:WaitForChild("GameEvents")

-- ============ RBXFUN BRAND ============

local FAKE_SOL_GLYPH = "\u{25C8}" -- ◈

local SOL_GRAD = ColorSequence.new({

    ColorSequenceKeypoint.new(0, Color3.fromRGB(0, 255, 209)),    -- teal

    ColorSequenceKeypoint.new(0.55, Color3.fromRGB(153, 69, 255)), -- purple

    ColorSequenceKeypoint.new(1, Color3.fromRGB(220, 31, 255)),   -- magenta

})

local COL_TEXT_DIM = Color3.fromRGB(140, 140, 160)

local COL_GREEN = Color3.fromRGB(0, 230, 130)

local COL_RED = Color3.fromRGB(255, 90, 110)

local function applySolGradient(label)

    for _, c in ipairs(label:GetChildren()) do

        if c:IsA("UIGradient") then c:Destroy() end

    end

    local g = Instance.new("UIGradient")

    g.Color = SOL_GRAD

    g.Rotation = 12

    g.Parent = label

end

local function formatSol(n)

    n = n or 0

    if n >= 1000 then return string.format("%.1fK", n / 1000) end

    if n >= 100 then return string.format("%.0f", n) end

    if n >= 10 then return string.format("%.1f", n) end

    if n >= 1 then return string.format("%.2f", n) end

    return string.format("%.3f", n)

end

-- ============ STATE ============

local isPhoneOpen = false
local phoneRolUsd = 110  -- $ per ROL (refreshed from GetPlayerData)

local currentApp = nil -- nil = home, "wallet", "messages", "tweet"

local playerMoney = 0

local playerPoints = 0

local playerJob = "Newcomer"

local playerPortfolio = {}

local messages = {}

-- Dedupe guard: messages have no server id, so key them by (from>to:time:text).

-- This prevents the "same person floods duplicate DMs" bug if a message ever

-- arrives via both the initial fetch and the realtime event, or double-fires.

local seenMsgKeys = {}

local function msgKey(m)

    return tostring(m.from) .. ">" .. tostring(m.to) .. ":" .. tostring(m.time) .. ":" .. tostring(m.text or "")

end

-- Append a message only if not already seen. Returns true if it was new.

local function addMessageUnique(m)

    if not m then return false end

    local k = msgKey(m)

    if seenMsgKeys[k] then return false end

    seenMsgKeys[k] = true

    table.insert(messages, m)

    if #messages > 50 then

        local removed = table.remove(messages, 1)

        if removed then seenMsgKeys[msgKey(removed)] = nil end

    end

    return true

end

local tweets = {}

local marketData = {}

-- Per-symbol VWAP fill trackers (client-only, for chart avg entry/exit lines).

local fillStats = {}

local function recordFill(side, sym, qty, price)

    if not sym or not qty or qty <= 0 or not price or price <= 0 then return end

    local s = fillStats[sym]

    if not s then s = {buyQty=0, buyCost=0, sellQty=0, sellProceeds=0}; fillStats[sym] = s end

    if side == "buy" then

        s.buyQty = s.buyQty + qty

        s.buyCost = s.buyCost + qty * price

    else

        s.sellQty = s.sellQty + qty

        s.sellProceeds = s.sellProceeds + qty * price

    end

end

local function avgEntry(sym)

    local s = fillStats[sym]; if not s or s.buyQty <= 0 then return nil end

    return s.buyCost / s.buyQty

end

local function avgExit(sym)

    local s = fillStats[sym]; if not s or s.sellQty <= 0 then return nil end

    return s.sellProceeds / s.sellQty

end

-- ============ REQUEST INITIAL DATA ============

task.spawn(function()

    local data = GameEvents.GetPlayerData:InvokeServer()

    if data then

        playerMoney = data.money

        playerPoints = data.points

        playerJob = data.job

        playerPortfolio = data.portfolio or {}

        phoneRolUsd = data.rolUsdPrice or phoneRolUsd

    end

    local mkt = GameEvents.GetMarketData:InvokeServer()

    if mkt then marketData = mkt end

    local msgs = GameEvents.PhoneGetMessages:InvokeServer()

    if msgs then

        messages = {}

        seenMsgKeys = {}

        for _, m in ipairs(msgs) do addMessageUnique(m) end

    end

    local twts = GameEvents.PhoneGetTweets:InvokeServer()

    if twts then

        for _, t in pairs(twts) do

            table.insert(tweets, t)

        end

        table.sort(tweets, function(a, b) return (a.time or 0) > (b.time or 0) end)

    end

end)

-- Stay synced with market updates so wallet shows live mark-to-market.

-- (refresh trigger lives near the other event handlers, where updateWallet is in scope)

GameEvents.MarketUpdate.OnClientEvent:Connect(function(snapshot)

    if type(snapshot) == "table" then marketData = snapshot end

    if currentApp == "bloxfun" and bfRefreshList then

        pcall(bfRefreshList)

    end

end)

-- ============ PHONE GUI ============

;(function()

local playerGui = player:WaitForChild("PlayerGui")

local phoneGui = Instance.new("ScreenGui")

phoneGui.Name = "CellPhone"

phoneGui.ResetOnSpawn = false

phoneGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

phoneGui.IgnoreGuiInset = true

phoneGui.Parent = playerGui

-- ============ DESIGN TOKENS ============

local SHELL_W, SHELL_H = 236, 512  -- slim modern dimensions (scaled internally)
local PHONE_RIGHT, PHONE_BOTTOM, PHONE_TOP = 24, 84, 128   -- screen margins: clear of the $/ROL chips (top) and ammo / hotbar (bottom)

local SCREEN_RADIUS = 36

local SHELL_RADIUS  = 40

local SHELL_COL     = Color3.fromRGB(20, 20, 22)       -- near-black titanium

local SHELL_EDGE    = Color3.fromRGB(48, 48, 52)       -- subtle edge highlight

local WP_TOP        = Color3.fromRGB(10, 10, 18)

local WP_BOT        = Color3.fromRGB(3, 3, 10)

-- ============ MOTION (shared animation vocabulary) ============

-- Slow, aesthetic easing used across the whole phone so timing/feel stays

-- consistent. Animations are purely visual — they never gate functionality

-- (click callbacks still fire immediately). Referenced throughout via the

-- defensive `if Motion and Motion.x` pattern, so partial use is always safe.

local Motion = {}

Motion.QUINT_OUT = TweenInfo.new(0.55, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)

Motion.QUART_OUT = TweenInfo.new(0.45, Enum.EasingStyle.Quart, Enum.EasingDirection.Out)

Motion.BACK_OUT  = TweenInfo.new(0.60, Enum.EasingStyle.Back,  Enum.EasingDirection.Out)

Motion.SMOOTH    = TweenInfo.new(0.70, Enum.EasingStyle.Sine,  Enum.EasingDirection.InOut)

local function _motionScale(obj)

    local s = obj:FindFirstChild("MotionScale")

    if not s then

        s = Instance.new("UIScale")

        s.Name = "MotionScale"

        s.Scale = 1

        s.Parent = obj

    end

    return s

end

-- Tap feedback: quick press-in, slow spring back. Pure visual sugar.

function Motion.tap(obj)

    if not obj then return end

    local s = _motionScale(obj)

    s.Scale = 1

    TweenService:Create(s, TweenInfo.new(0.10, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {Scale = 0.90}):Play()

    task.delay(0.11, function()

        if s and s.Parent then

            TweenService:Create(s, TweenInfo.new(0.55, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {Scale = 1}):Play()

        end

    end)

end

-- App-open: slow scale-up + gentle upward drift so screens "rise" into view.

-- Uses a UIScale + a transient position offset; the screen's own layout is

-- never mutated permanently.

function Motion.appOpen(obj)

    if not obj then return end

    -- Apps appear IN the phone, not as a second screen layered on top.

    -- No scale or position animation — the visibility flip in showApp() shows

    -- the screen instantly aligned to the phone frame. (Removed scale-from-

    -- 0.965 because it visually created a "screen within screen" sensation.)

end

-- ============ OUTER SHELL ============

local phoneShell = Instance.new("Frame")

phoneShell.Name = "PhoneShell"

phoneShell.Size = UDim2.new(0, SHELL_W, 0, SHELL_H)

phoneShell.Position = UDim2.new(1, SHELL_W + 60, 1, -PHONE_BOTTOM)

phoneShell.AnchorPoint = Vector2.new(1, 1)

phoneShell.BackgroundColor3 = SHELL_COL

phoneShell.BorderSizePixel = 0

phoneShell.Parent = phoneGui

local _phoneScale = Instance.new("UIScale")

_phoneScale.Name = "PhoneScale"

_phoneScale.Scale = 1.0

_phoneScale.Parent = phoneShell

-- Responsive: shrink the phone to fit short/narrow viewports (it's anchored
-- bottom-right, so the UIScale shrinks toward that corner and stays on-screen).
-- Stays 1.0 on comfortably large screens; only scales down when it wouldn't fit.
do
	local cam = workspace.CurrentCamera
	local function fitPhone()
		if not cam then return end
		local vp = cam.ViewportSize
		if vp.X < 2 or vp.Y < 2 then return end
		-- fit the free strip on the right: below the HUD chips, above the ammo panel / hotbar; never huge
		local avail = vp.Y - PHONE_TOP - PHONE_BOTTOM
		_phoneScale.Scale = math.clamp(math.min(avail / SHELL_H, vp.X * 0.3 / SHELL_W), 0.5, 0.9)
	end
	fitPhone()
	if cam then cam:GetPropertyChangedSignal("ViewportSize"):Connect(fitPhone) end
	workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
		cam = workspace.CurrentCamera
		fitPhone()
		if cam then cam:GetPropertyChangedSignal("ViewportSize"):Connect(fitPhone) end
	end)
end

local shellCorner = Instance.new("UICorner")

shellCorner.CornerRadius = UDim.new(0, SHELL_RADIUS)

shellCorner.Parent = phoneShell

-- Very thin edge stroke to simulate the titanium band

local shellStroke = Instance.new("UIStroke")

shellStroke.Color = SHELL_EDGE

shellStroke.Thickness = 1.2

shellStroke.Transparency = 0.3

shellStroke.Parent = phoneShell

-- Brushed-metal vertical sheen across the titanium frame (realism)

local shellSheen = Instance.new("UIGradient")

shellSheen.Rotation = 90

shellSheen.Color = ColorSequence.new({

    ColorSequenceKeypoint.new(0,    Color3.fromRGB(44, 45, 50)),

    ColorSequenceKeypoint.new(0.5,  Color3.fromRGB(22, 22, 25)),

    ColorSequenceKeypoint.new(1,    Color3.fromRGB(32, 33, 37)),

})

shellSheen.Parent = phoneShell

-- Subtle top-edge specular highlight (1px bright strip at very top)

local shellHighlight = Instance.new("Frame")

shellHighlight.Size = UDim2.new(0.55, 0, 0, 1)

shellHighlight.Position = UDim2.new(0.225, 0, 0, 2)

shellHighlight.BackgroundColor3 = Color3.fromRGB(180, 180, 200)

shellHighlight.BackgroundTransparency = 0.5

shellHighlight.BorderSizePixel = 0

shellHighlight.ZIndex = 20

shellHighlight.Parent = phoneShell

local shCorner = Instance.new("UICorner")

shCorner.CornerRadius = UDim.new(1, 0)

shCorner.Parent = shellHighlight

-- Side hardware buttons removed: pebble look, no Apple cues.

-- ============ INNER SCREEN (edge-to-edge, very thin bezel) ============

local BEZEL = 4

local phoneFrame = Instance.new("CanvasGroup")   -- a CanvasGroup clips every app to the rounded glass (ClipsDescendants only clips rectangles)

phoneFrame.Name = "PhoneFrame"

phoneFrame.Size = UDim2.new(1, -BEZEL*2, 1, -BEZEL*2)

phoneFrame.Position = UDim2.new(0, BEZEL, 0, BEZEL)

phoneFrame.BackgroundColor3 = Color3.fromRGB(0, 0, 0)

phoneFrame.BorderSizePixel = 0

phoneFrame.ClipsDescendants = true

phoneFrame.ZIndex = 2

phoneFrame.Parent = phoneShell

local phoneCorner = Instance.new("UICorner")

phoneCorner.CornerRadius = UDim.new(0, SCREEN_RADIUS)

phoneCorner.Parent = phoneFrame

-- Earpiece speaker slit on the top bezel (realistic smartphone detail).

-- Sits on the metal frame above the screen, centered.

local earpiece = Instance.new("Frame")

earpiece.Name = "Earpiece"

earpiece.AnchorPoint = Vector2.new(0.5, 0)

earpiece.Size = UDim2.new(0, 34, 0, 3)

earpiece.Position = UDim2.new(0.5, 0, 0, 1)

earpiece.BackgroundColor3 = Color3.fromRGB(8, 8, 10)

earpiece.BorderSizePixel = 0

earpiece.ZIndex = 30

earpiece.Parent = phoneShell

local earC = Instance.new("UICorner")

earC.CornerRadius = UDim.new(1, 0)

earC.Parent = earpiece

local earStroke = Instance.new("UIStroke")

earStroke.Color = Color3.fromRGB(55, 56, 62)

earStroke.Thickness = 0.6

earStroke.Transparency = 0.4

earStroke.Parent = earpiece

local wallpaper

-- ============ WALLPAPER ============

-- Premium "midnight aurora" wallpaper: 3 stacked layers create a sense of

-- depth and atmosphere without needing an external decal.

--   Layer A: deep navy base (the actual canvas)

--   Layer B: violet glow falling from top-left

--   Layer C: teal rim warming the bottom-right

do

wallpaper = Instance.new("Frame")

wallpaper.Name = "Wallpaper"

wallpaper.Size = UDim2.new(1, 0, 1, 0)

wallpaper.Position = UDim2.new(0, 0, 0, 0)

wallpaper.BackgroundColor3 = Color3.fromRGB(26, 28, 36)

wallpaper.BorderSizePixel = 0

wallpaper.ZIndex = 1

wallpaper.Parent = phoneFrame

wallpaper.ClipsDescendants = true

local wpCorner = Instance.new("UICorner")

wpCorner.CornerRadius = UDim.new(0, SCREEN_RADIUS)

wpCorner.Parent = wallpaper

-- Calm deep-slate glass base (matches the game's gloomy grey-hour mood)

local wpBase = Instance.new("UIGradient")

wpBase.Color = ColorSequence.new({

    ColorSequenceKeypoint.new(0,    Color3.fromRGB(40, 34, 62)),

    ColorSequenceKeypoint.new(0.5,  Color3.fromRGB(28, 24, 46)),

    ColorSequenceKeypoint.new(1,    Color3.fromRGB(14, 14, 32)),

})

wpBase.Rotation = 115

wpBase.Parent = wallpaper

-- Top-left peachy glow

local glowA = Instance.new("Frame")

glowA.Name = "GlowA"

glowA.AnchorPoint = Vector2.new(0.5, 0.5)

glowA.Size = UDim2.new(0, 280, 0, 280)

glowA.Position = UDim2.new(0, 40, 0, 80)

glowA.BackgroundColor3 = Color3.fromRGB(105, 85, 185)

glowA.BackgroundTransparency = 0.48

glowA.BorderSizePixel = 0

glowA.ZIndex = 1

glowA.Parent = wallpaper

local gaC = Instance.new("UICorner")

gaC.CornerRadius = UDim.new(1, 0)

gaC.Parent = glowA

local gaG = Instance.new("UIGradient")

gaG.Color = ColorSequence.new(Color3.fromRGB(155,130,225), Color3.fromRGB(105,85,185))

gaG.Transparency = NumberSequence.new({

    NumberSequenceKeypoint.new(0,   0.40),

    NumberSequenceKeypoint.new(0.6, 0.85),

    NumberSequenceKeypoint.new(1,   1),

})

gaG.Parent = glowA

-- Bottom-right lilac glow

local glowB = Instance.new("Frame")

glowB.Name = "GlowB"

glowB.AnchorPoint = Vector2.new(0.5, 0.5)

glowB.Size = UDim2.new(0, 320, 0, 320)

glowB.Position = UDim2.new(1, -30, 1, -120)

glowB.BackgroundColor3 = Color3.fromRGB(35, 145, 155)

glowB.BackgroundTransparency = 0.48

glowB.BorderSizePixel = 0

glowB.ZIndex = 1

glowB.Parent = wallpaper

local gbC = Instance.new("UICorner")

gbC.CornerRadius = UDim.new(1, 0)

gbC.Parent = glowB

local gbG = Instance.new("UIGradient")

gbG.Color = ColorSequence.new(Color3.fromRGB(75,185,195), Color3.fromRGB(35,145,155))

gbG.Transparency = NumberSequence.new({

    NumberSequenceKeypoint.new(0,   0.45),

    NumberSequenceKeypoint.new(0.6, 0.88),

    NumberSequenceKeypoint.new(1,   1),

})

gbG.Parent = glowB

-- Center mint highlight

local glowC = Instance.new("Frame")

glowC.Name = "GlowC"

glowC.AnchorPoint = Vector2.new(0.5, 0.5)

glowC.Size = UDim2.new(0, 220, 0, 220)

glowC.Position = UDim2.new(0.5, 0, 0.45, 0)

glowC.BackgroundColor3 = Color3.fromRGB(105, 80, 175)

glowC.BackgroundTransparency = 0.52

glowC.BorderSizePixel = 0

glowC.ZIndex = 1

glowC.Parent = wallpaper

local gcC = Instance.new("UICorner")

gcC.CornerRadius = UDim.new(1, 0)

gcC.Parent = glowC

local gcG = Instance.new("UIGradient")

gcG.Color = ColorSequence.new(Color3.fromRGB(145,120,210), Color3.fromRGB(105,80,175))

gcG.Transparency = NumberSequence.new({

    NumberSequenceKeypoint.new(0,   0.55),

    NumberSequenceKeypoint.new(0.6, 0.92),

    NumberSequenceKeypoint.new(1,   1),

})

gcG.Parent = glowC

-- Soft pearl sheen (top-down highlight)

local sheen = Instance.new("Frame")

sheen.Name = "Sheen"

sheen.Size = UDim2.new(1, 0, 1, 0)

sheen.BackgroundColor3 = Color3.fromRGB(255, 255, 255)

sheen.BackgroundTransparency = 0.62

sheen.BorderSizePixel = 0

sheen.ZIndex = 2

sheen.Parent = wallpaper

local sC = Instance.new("UICorner")

sC.CornerRadius = UDim.new(0, SCREEN_RADIUS)

sC.Parent = sheen

local sG = Instance.new("UIGradient")

sG.Transparency = NumberSequence.new({

    NumberSequenceKeypoint.new(0,    0.55),

    NumberSequenceKeypoint.new(0.45, 0.92),

    NumberSequenceKeypoint.new(1,    1),

})

sG.Rotation = 90

sG.Parent = sheen

end

local dynamicIsland

-- ============ DYNAMIC ISLAND ============

do

 dynamicIsland = {}

dynamicIsland.expanded = false

dynamicIsland.currentSource = nil

dynamicIsland.onTap = nil

dynamicIsland._collapseToken = 0

local diIdleSize     = UDim2.new(0, 80, 0, 22)

local diExpandedSize = UDim2.new(0, 200, 0, 32)

local diIdleCorner   = UDim.new(0, 11)

local diExpandedCorner = UDim.new(0, 16)

local island = Instance.new("TextButton")

island.Name = "DynamicIsland"

island.Size = diIdleSize

island.Position = UDim2.new(0.5, 0, 0, 8)

island.AnchorPoint = Vector2.new(0.5, 0)

island.BackgroundColor3 = Color3.fromRGB(4, 4, 6)

island.BorderSizePixel = 0

island.Text = ""

island.AutoButtonColor = false

island.ZIndex = 8

island.Parent = phoneFrame

dynamicIsland.frame = island

local islandCorner = Instance.new("UICorner")

islandCorner.CornerRadius = diIdleCorner

islandCorner.Parent = island

dynamicIsland.corner = islandCorner

-- Camera lens dot

local diLens = Instance.new("Frame")

diLens.Name = "Lens"

diLens.Size = UDim2.new(0, 5, 0, 5)

diLens.Position = UDim2.new(1, -10, 0.5, -2.5)

diLens.BackgroundColor3 = Color3.fromRGB(16, 20, 30)

diLens.BorderSizePixel = 0

diLens.ZIndex = 9

diLens.Parent = island

local dlC = Instance.new("UICorner")

dlC.CornerRadius = UDim.new(1,0)

dlC.Parent = diLens

local dlGlint = Instance.new("Frame")

dlGlint.Size = UDim2.new(0,2,0,2)

dlGlint.Position = UDim2.new(0,1,0,1)

dlGlint.BackgroundColor3 = Color3.fromRGB(100,130,180)

dlGlint.BackgroundTransparency = 0.3

dlGlint.BorderSizePixel = 0

dlGlint.ZIndex = 10

dlGlint.Parent = diLens

local dlgC = Instance.new("UICorner")

dlgC.CornerRadius = UDim.new(1,0)

dlgC.Parent = dlGlint

local diSensor = Instance.new("Frame")

diSensor.Name = "Sensor"

diSensor.Size = UDim2.new(0, 3, 0, 3)

diSensor.Position = UDim2.new(0, 7, 0.5, -1.5)

diSensor.BackgroundColor3 = Color3.fromRGB(12, 14, 20)

diSensor.BorderSizePixel = 0

diSensor.ZIndex = 9

diSensor.Parent = island

local dsC = Instance.new("UICorner")

dsC.CornerRadius = UDim.new(1,0)

dsC.Parent = diSensor

-- Expanded content

local diContent = Instance.new("Frame")

diContent.Name = "Content"

diContent.Size = UDim2.new(1, -14, 1, -6)

diContent.Position = UDim2.new(0, 7, 0, 3)

diContent.BackgroundTransparency = 1

diContent.Visible = false

diContent.ZIndex = 9

diContent.Parent = island

dynamicIsland.content = diContent

local diIcon = Instance.new("Frame")

diIcon.Name = "Icon"

diIcon.Size = UDim2.new(0, 20, 0, 20)

diIcon.Position = UDim2.new(0, 0, 0.5, -10)

diIcon.BackgroundColor3 = Color3.fromRGB(78,200,88)

diIcon.BorderSizePixel = 0

diIcon.ZIndex = 10

diIcon.Parent = diContent

local diiC = Instance.new("UICorner")

diiC.CornerRadius = UDim.new(0, 5)

diiC.Parent = diIcon

dynamicIsland.iconFrame = diIcon

local diTitle = Instance.new("TextLabel")

diTitle.Name = "Title"

diTitle.Size = UDim2.new(1,-28, 0.5, 0)

diTitle.Position = UDim2.new(0, 28, 0, 0)

diTitle.BackgroundTransparency = 1

diTitle.Text = ""

diTitle.TextColor3 = Color3.fromRGB(245,247,250)

diTitle.TextXAlignment = Enum.TextXAlignment.Left

diTitle.TextYAlignment = Enum.TextYAlignment.Bottom

diTitle.Font = Enum.Font.GothamSemibold

diTitle.TextSize = 10

diTitle.ZIndex = 10

diTitle.Parent = diContent

dynamicIsland.title = diTitle

local diPreview = Instance.new("TextLabel")

diPreview.Name = "Preview"

diPreview.Size = UDim2.new(1,-28, 0.5, 0)

diPreview.Position = UDim2.new(0, 28, 0.5, 0)

diPreview.BackgroundTransparency = 1

diPreview.Text = ""

diPreview.TextColor3 = Color3.fromRGB(170,175,190)

diPreview.TextXAlignment = Enum.TextXAlignment.Left

diPreview.TextYAlignment = Enum.TextYAlignment.Top

diPreview.TextTruncate = Enum.TextTruncate.AtEnd

diPreview.Font = Enum.Font.Gotham

diPreview.TextSize = 9

diPreview.ZIndex = 10

diPreview.Parent = diContent

dynamicIsland.preview = diPreview

local function tweenCorner(target, duration)

    local startC = islandCorner.CornerRadius.Offset

    local targetC = target.Offset

    local t0 = tick()

    task.spawn(function()

        while tick() - t0 < duration do

            local p = math.min(1, (tick() - t0) / duration)

            local eased = 1 - (1 - p) ^ 3

            islandCorner.CornerRadius = UDim.new(0, startC + (targetC - startC) * eased)

            task.wait()

        end

        islandCorner.CornerRadius = target

    end)

end

local function setIslandColor(c)

    TweenService:Create(island, TweenInfo.new(0.35, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {BackgroundColor3 = c}):Play()

end

function dynamicIsland:show(source, title, preview, iconColor)

    self.currentSource = source

    self._collapseToken = self._collapseToken + 1

    local myToken = self._collapseToken

    diIcon.BackgroundColor3 = iconColor or Color3.fromRGB(78, 200, 88)

    diTitle.Text = title or ""

    diPreview.Text = preview or ""

    diLens.Visible = false

    diSensor.Visible = false

    diContent.Visible = true

    self.expanded = true

    local _diExpandInfo = (Motion and Motion.QUINT_OUT) or TweenInfo.new(0.32, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)

    TweenService:Create(island, _diExpandInfo, {Size = diExpandedSize}):Play()

    tweenCorner(diExpandedCorner, 0.32)

    setIslandColor(Color3.fromRGB(4, 4, 6))

    task.delay(2.5, function()

        if self._collapseToken == myToken then self:collapse() end

    end)

end

function dynamicIsland:collapse()

    self.expanded = false

    diContent.Visible = false

    TweenService:Create(island, TweenInfo.new(0.38, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {Size = diIdleSize}):Play()

    tweenCorner(diIdleCorner, 0.38)

    setIslandColor(Color3.fromRGB(4, 4, 6))

    task.delay(0.38, function()

        if not self.expanded then

            diLens.Visible = true

            diSensor.Visible = true

        end

    end)

end

island.MouseButton1Click:Connect(function()

    if dynamicIsland.expanded and dynamicIsland.onTap then

        dynamicIsland.onTap(dynamicIsland.currentSource)

        dynamicIsland:collapse()

    end

end)

end


-- ============ CONTENT AREA ============

local contentArea = Instance.new("Frame")

contentArea.Name = "ContentArea"

contentArea.Size = UDim2.new(1, 0, 1, 0)

contentArea.Position = UDim2.new(0, 0, 0, 0)

contentArea.BackgroundTransparency = 1

contentArea.ClipsDescendants = true

contentArea.Parent = phoneFrame

local contentCorner = Instance.new("UICorner")

contentCorner.CornerRadius = UDim.new(0, SCREEN_RADIUS)

contentCorner.Parent = contentArea

-- ============ HOME SCREEN ============

local homeScreen = Instance.new("Frame")

homeScreen.Name = "HomeScreen"

homeScreen.Size = UDim2.new(1, 0, 1, 0)

homeScreen.BackgroundTransparency = 1

homeScreen.Visible = true

homeScreen.Parent = contentArea

do

    local hsc = Instance.new("UICorner")

    hsc.CornerRadius = UDim.new(0, SCREEN_RADIUS)

    hsc.Parent = homeScreen

end

-- Hero clock

local homeDateLabel = Instance.new("TextLabel")

homeDateLabel.Size = UDim2.new(1, 0, 0, 14)

homeDateLabel.Position = UDim2.new(0, 0, 0, 46)

homeDateLabel.BackgroundTransparency = 1

homeDateLabel.Text = "Saturday · May 24"

homeDateLabel.TextColor3 = Color3.fromRGB(130, 130, 148)

homeDateLabel.Font = Enum.Font.GothamMedium

homeDateLabel.TextSize = 10

homeDateLabel.ZIndex = 2

homeDateLabel.Parent = homeScreen

local homeTimeLabel = Instance.new("TextLabel")

homeTimeLabel.Size = UDim2.new(1, 0, 0, 62)

homeTimeLabel.Position = UDim2.new(0, 0, 0, 62)

homeTimeLabel.BackgroundTransparency = 1

homeTimeLabel.Text = "9:41"

homeTimeLabel.TextColor3 = Color3.fromRGB(240, 240, 248)

homeTimeLabel.Font = Enum.Font.GothamBlack

homeTimeLabel.TextSize = 58

homeTimeLabel.ZIndex = 2

homeTimeLabel.Parent = homeScreen

-- ============ SEARCH BAR (iOS Spotlight style) ============

local searchBar = Instance.new("Frame")

searchBar.Name = "SearchBar"

searchBar.Size = UDim2.new(1, -24, 0, 34)

searchBar.Position = UDim2.new(0.5, 0, 0, 138)

searchBar.AnchorPoint = Vector2.new(0.5, 0)

searchBar.BackgroundColor3 = Color3.fromRGB(44, 42, 64)

searchBar.BackgroundTransparency = 0.18

searchBar.BorderSizePixel = 0

searchBar.ZIndex = 2

searchBar.Parent = homeScreen

local sbCorner = Instance.new("UICorner")

sbCorner.CornerRadius = UDim.new(0, 10)

sbCorner.Parent = searchBar

local sbStroke = Instance.new("UIStroke")

sbStroke.Color = Color3.fromRGB(90, 88, 120)

sbStroke.Thickness = 0.5

sbStroke.Transparency = 0.55

sbStroke.Parent = searchBar

local sbGrad = Instance.new("UIGradient")

sbGrad.Color = ColorSequence.new({

    ColorSequenceKeypoint.new(0, Color3.fromRGB(52, 50, 74)),

    ColorSequenceKeypoint.new(1, Color3.fromRGB(34, 32, 52)),

})

sbGrad.Rotation = 90

sbGrad.Parent = searchBar

local sbIcon = Instance.new("TextLabel")

sbIcon.Size = UDim2.new(0, 18, 0, 18)

sbIcon.Position = UDim2.new(0, 10, 0.5, -9)

sbIcon.BackgroundTransparency = 1

sbIcon.Text = ""; do local im = Instance.new("ImageLabel"); im.Name = "Glyph"; im.BackgroundTransparency = 1; im.Size = UDim2.fromScale(1, 1); im.ScaleType = Enum.ScaleType.Fit; im.Image = "rbxassetid://94753926731346"; im.ImageColor3 = Color3.fromRGB(150, 150, 160); im.Parent = sbIcon end -- drawn glyph, no emoji

sbIcon.TextSize = 12

sbIcon.Parent = searchBar

local sbPlaceholder = Instance.new("TextLabel")

sbPlaceholder.Size = UDim2.new(1, -36, 1, 0)

sbPlaceholder.Position = UDim2.new(0, 32, 0, 0)

sbPlaceholder.BackgroundTransparency = 1

sbPlaceholder.Text = "Search"

sbPlaceholder.TextColor3 = Color3.fromRGB(130, 128, 158)

sbPlaceholder.TextXAlignment = Enum.TextXAlignment.Left

sbPlaceholder.Font = Enum.Font.Gotham

sbPlaceholder.TextSize = 13

sbPlaceholder.Parent = searchBar

-- ============ QUICK INFO WIDGET ============

local infoWidget = Instance.new("Frame")

infoWidget.Name = "InfoWidget"

infoWidget.Size = UDim2.new(1, -24, 0, 72)

infoWidget.Position = UDim2.new(0.5, 0, 0, 278)

infoWidget.AnchorPoint = Vector2.new(0.5, 0)

infoWidget.BackgroundColor3 = Color3.fromRGB(34, 32, 52)

infoWidget.BackgroundTransparency = 0.15

infoWidget.BorderSizePixel = 0

infoWidget.ZIndex = 2

infoWidget.Parent = homeScreen

local iwCorner = Instance.new("UICorner")

iwCorner.CornerRadius = UDim.new(0, 14)

iwCorner.Parent = infoWidget

local iwStroke = Instance.new("UIStroke")

iwStroke.Color = Color3.fromRGB(80, 78, 110)

iwStroke.Thickness = 0.5

iwStroke.Transparency = 0.65

iwStroke.Parent = infoWidget

local iwGrad = Instance.new("UIGradient")

iwGrad.Color = ColorSequence.new({

    ColorSequenceKeypoint.new(0, Color3.fromRGB(42, 38, 64)),

    ColorSequenceKeypoint.new(1, Color3.fromRGB(28, 26, 44)),

})

iwGrad.Rotation = 135

iwGrad.Parent = infoWidget

-- Job row

local jobIconLbl = Instance.new("TextLabel")

jobIconLbl.Size = UDim2.new(0, 18, 0, 18)

jobIconLbl.Position = UDim2.new(0, 12, 0, 12)

jobIconLbl.BackgroundTransparency = 1

jobIconLbl.Text = "" -- jobs were removed; no emoji

jobIconLbl.TextSize = 13

jobIconLbl.Parent = infoWidget

local jobValueLbl = Instance.new("TextLabel")

jobValueLbl.Name = "WidgetJob"

jobValueLbl.Size = UDim2.new(1, -40, 0, 18)

jobValueLbl.Position = UDim2.new(0, 34, 0, 12)

jobValueLbl.BackgroundTransparency = 1

jobValueLbl.Text = playerJob or "Newcomer"

jobValueLbl.TextColor3 = Color3.fromRGB(220, 218, 240)

jobValueLbl.TextXAlignment = Enum.TextXAlignment.Left

jobValueLbl.Font = Enum.Font.GothamBold

jobValueLbl.TextSize = 13

jobValueLbl.Parent = infoWidget

homeWidgetJob = jobValueLbl

-- Balance row

local balIconLbl = Instance.new("TextLabel")

balIconLbl.Size = UDim2.new(0, 18, 0, 18)

balIconLbl.Position = UDim2.new(0, 12, 0, 40)

balIconLbl.BackgroundTransparency = 1

balIconLbl.Text = "\u{25C8}"

balIconLbl.TextColor3 = Color3.fromRGB(182, 245, 105)

balIconLbl.TextSize = 15

balIconLbl.Font = Enum.Font.GothamBold

balIconLbl.Parent = infoWidget

local balValueLbl = Instance.new("TextLabel")

balValueLbl.Name = "WidgetBalance"

balValueLbl.Size = UDim2.new(1, -40, 0, 18)

balValueLbl.Position = UDim2.new(0, 34, 0, 40)

balValueLbl.BackgroundTransparency = 1

balValueLbl.Text = formatSol(playerMoney) .. " ROL"

balValueLbl.TextColor3 = Color3.fromRGB(182, 245, 105)

balValueLbl.TextXAlignment = Enum.TextXAlignment.Left

balValueLbl.Font = Enum.Font.GothamBold

balValueLbl.TextSize = 13

balValueLbl.Parent = infoWidget

homeWidgetBal = balValueLbl

-- Home wallet widget removed: wallet balance is wallet-app-only now. Stub

-- the symbols so downstream call-sites (updateWallet, refreshDeltaBadge) stay

-- safe without conditional rewrites.

local homeWalletAmount = nil

-- homeWidgetJob and homeWidgetBal are set by the InfoWidget above (globals);

-- do NOT re-declare them as local nil here or updateWallet can't reach them.

local function refreshDeltaBadge() end

-- App grid (2 secondary apps: Tweet + Music)

local appGrid = Instance.new("Frame")

appGrid.Name = "AppGrid"

appGrid.AnchorPoint = Vector2.new(0.5, 0)

appGrid.Size = UDim2.new(1, -20, 0, 80)

appGrid.Position = UDim2.new(0.5, 0, 0, 184)

appGrid.BackgroundTransparency = 1

appGrid.Visible = true

appGrid.Parent = homeScreen

local gridLayout = Instance.new("UIGridLayout")

gridLayout.CellSize = UDim2.new(0, 48, 0, 68)

gridLayout.CellPadding = UDim2.new(0, 14, 0, 10)

gridLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center

gridLayout.SortOrder = Enum.SortOrder.LayoutOrder

gridLayout.Parent = appGrid

-- Page dots

local pageDots = Instance.new("Frame")

pageDots.Name = "PageDots"

pageDots.Size = UDim2.new(0, 12, 0, 4)

pageDots.AnchorPoint = Vector2.new(0.5, 1)

pageDots.Position = UDim2.new(0.5, 0, 1, -94)

pageDots.BackgroundTransparency = 1

pageDots.ZIndex = 2

pageDots.Visible = true

pageDots.Parent = homeScreen

local activePageDot

for i = 1, 2 do

    local d = Instance.new("Frame")

    d.Size = UDim2.new(0, 4, 0, 4)

    d.Position = UDim2.new(0, (i-1)*8, 0, 0)

    d.BackgroundColor3 = Color3.fromRGB(200, 200, 218)

    d.BackgroundTransparency = i == 1 and 0 or 0.7

    d.BorderSizePixel = 0

    d.ZIndex = 3

    d.Parent = pageDots

    local dc = Instance.new("UICorner")

    dc.CornerRadius = UDim.new(1,0)

    dc.Parent = d

    if i == 1 then activePageDot = d end

end

task.spawn(function()

    local TS = game:GetService("TweenService")

    local ti = TweenInfo.new(1.4, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)

    while activePageDot and activePageDot.Parent do

        TS:Create(activePageDot, ti, {BackgroundTransparency = 0.4}):Play()

        task.wait(1.5)

        TS:Create(activePageDot, ti, {BackgroundTransparency = 0}):Play()

        task.wait(1.5)

    end

end)

-- Dock: frosted glass pill, holds 3 primary apps

local dock = Instance.new("Frame")

dock.Name = "Dock"

dock.Size = UDim2.new(1, -12, 0, 70)

dock.AnchorPoint = Vector2.new(0.5, 1)

dock.Position = UDim2.new(0.5, 0, 1, -22)

dock.BackgroundColor3 = Color3.fromRGB(30, 28, 48)

dock.BackgroundTransparency = 0.04

dock.BorderSizePixel = 0

dock.ZIndex = 2

dock.Parent = homeScreen

local dockCorner = Instance.new("UICorner")

dockCorner.CornerRadius = UDim.new(0, 20)

dockCorner.Parent = dock

local dockStroke = Instance.new("UIStroke")

dockStroke.Color = Color3.fromRGB(105, 100, 145)

dockStroke.Thickness = 0.8

dockStroke.Transparency = 0.65

dockStroke.Parent = dock

local dockGrad = Instance.new("UIGradient")

dockGrad.Color = ColorSequence.new({

    ColorSequenceKeypoint.new(0, Color3.fromRGB(50, 46, 76)),

    ColorSequenceKeypoint.new(1, Color3.fromRGB(26, 24, 42)),

})

dockGrad.Rotation = 90

dockGrad.Parent = dock

local dockPad = Instance.new("UIPadding")

dockPad.PaddingLeft  = UDim.new(0, 14)

dockPad.PaddingRight = UDim.new(0, 14)

dockPad.PaddingTop   = UDim.new(0, 8)

dockPad.PaddingBottom = UDim.new(0, 8)

dockPad.Parent = dock

local dockLayout = Instance.new("UIListLayout")

dockLayout.FillDirection = Enum.FillDirection.Horizontal

dockLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center

dockLayout.VerticalAlignment = Enum.VerticalAlignment.Center

dockLayout.Padding = UDim.new(0, 16)

dockLayout.SortOrder = Enum.SortOrder.LayoutOrder

dockLayout.Parent = dock

-- Glyph builder helper

local function buildGlyphFrame(parent)

    local g = Instance.new("Frame")

    g.Name = "Glyph"

    g.Size = UDim2.new(1,0,1,0)

    g.Position = UDim2.new(0,0,0,0)

    g.BackgroundTransparency = 1

    g.Parent = parent

    return g

end

-- ===== WALLET ICON =====

local walletIcon = Instance.new("TextButton")

walletIcon.Name = "WalletIcon"

walletIcon.Size = UDim2.new(0, 48, 0, 62)

walletIcon.BackgroundColor3 = Color3.fromRGB(171, 159, 242)  -- Phantom lavender

walletIcon.BorderSizePixel = 0

walletIcon.Text = ""

walletIcon.AutoButtonColor = false

walletIcon.LayoutOrder = 1

walletIcon.Parent = dock

do

local c = Instance.new("UICorner")

c.CornerRadius = UDim.new(0, 14)

c.Parent = walletIcon

local pg = Instance.new("UIGradient")

pg.Color = ColorSequence.new({

    ColorSequenceKeypoint.new(0,   Color3.fromRGB(184, 173, 247)),

    ColorSequenceKeypoint.new(1,   Color3.fromRGB(158, 144, 232)),

})

pg.Rotation = 90

pg.Parent = walletIcon

local g = buildGlyphFrame(walletIcon)

-- ===== Phantom ghost glyph (image #2): white body, scalloped bottom, 2 purple eyes =====

local GHOST = Color3.fromRGB(255, 255, 255)

local EYE = Color3.fromRGB(123, 105, 232)

local GW, GH = 30, 30          -- ghost bounding box

local cx = 0.5

-- rounded head + body (top + straight sides); bottom scallops drawn separately

local head = Instance.new("Frame")

head.Name = "GhostBody"

head.AnchorPoint = Vector2.new(0.5, 0)

head.Size = UDim2.new(0, GW, 0, GH - 5)

head.Position = UDim2.new(cx, 0, 0.5, -GH/2 - 3)

head.BackgroundColor3 = GHOST

head.BorderSizePixel = 0

head.ZIndex = 3

head.Parent = g

local headC = Instance.new("UICorner")

headC.CornerRadius = UDim.new(0, GW/2)   -- fully round top dome

headC.Parent = head

-- square off the lower half so only the top is domed

local lower = Instance.new("Frame")

lower.Size = UDim2.new(1, 0, 0, (GH-5)/2)

lower.Position = UDim2.new(0, 0, 1, -(GH-5)/2)

lower.BackgroundColor3 = GHOST

lower.BorderSizePixel = 0

lower.ZIndex = 3

lower.Parent = head

-- 3 scallop bumps along the bottom edge

local baseY = -GH/2 - 3 + (GH - 5)  -- bottom of head, relative to glyph center

for i = 0, 2 do

    local bump = Instance.new("Frame")

    local bw = GW/3

    bump.Size = UDim2.new(0, bw, 0, bw)

    bump.AnchorPoint = Vector2.new(0.5, 0.5)

    bump.Position = UDim2.new(cx, -GW/2 + bw/2 + i*bw, 0.5, baseY)

    bump.BackgroundColor3 = GHOST

    bump.BorderSizePixel = 0

    bump.ZIndex = 3

    bump.Parent = g

    local bc = Instance.new("UICorner"); bc.CornerRadius = UDim.new(1, 0); bc.Parent = bump

end

-- notch the gaps between bumps back to lavender so scallops read as scoops

for i = 0, 1 do

    local notch = Instance.new("Frame")

    local bw = GW/3

    notch.Size = UDim2.new(0, bw*0.5, 0, bw*0.7)

    notch.AnchorPoint = Vector2.new(0.5, 0)

    notch.Position = UDim2.new(cx, -GW/2 + bw + i*bw, 0.5, baseY)

    notch.BackgroundColor3 = Color3.fromRGB(171, 159, 242)

    notch.BorderSizePixel = 0

    notch.ZIndex = 4

    notch.Parent = g

end

-- two purple oval eyes

for _, ex in ipairs({-6, 6}) do

    local eye = Instance.new("Frame")

    eye.AnchorPoint = Vector2.new(0.5, 0.5)

    eye.Size = UDim2.new(0, 5, 0, 8)

    eye.Position = UDim2.new(cx, ex, 0.5, -4)

    eye.BackgroundColor3 = EYE

    eye.BorderSizePixel = 0

    eye.ZIndex = 6

    eye.Parent = g

    local ec = Instance.new("UICorner"); ec.CornerRadius = UDim.new(1, 0); ec.Parent = eye

end

local wn = Instance.new("TextLabel")

wn.Size = UDim2.new(1,0,0,14)

wn.Position = UDim2.new(0,0,0,42)

wn.BackgroundTransparency = 1

wn.Text = "Crantom"

wn.TextColor3 = Color3.fromRGB(235,238,248)

wn.Font = Enum.Font.GothamMedium

wn.TextSize = 10

wn.Parent = walletIcon

end

-- ===== MESSAGES ICON =====

local msgIcon = Instance.new("TextButton")

msgIcon.Name = "MessagesIcon"

msgIcon.Size = UDim2.new(0, 48, 0, 62)

msgIcon.BackgroundColor3 = Color3.fromRGB(60, 200, 102)

msgIcon.BorderSizePixel = 0

msgIcon.Text = ""

msgIcon.AutoButtonColor = false

msgIcon.LayoutOrder = 2

msgIcon.Parent = dock

do

local c = Instance.new("UICorner")

c.CornerRadius = UDim.new(0, 14)

c.Parent = msgIcon

local mg = Instance.new("UIGradient")

mg.Color = ColorSequence.new({

    ColorSequenceKeypoint.new(0,   Color3.fromRGB(96, 226, 130)),

    ColorSequenceKeypoint.new(0.55,Color3.fromRGB(52, 196, 96)),

    ColorSequenceKeypoint.new(1,   Color3.fromRGB(30, 166, 78)),

})

mg.Rotation = 90

mg.Parent = msgIcon

local g = buildGlyphFrame(msgIcon)

local bubble = Instance.new("Frame")

bubble.Size = UDim2.new(0, 32, 0, 24)

bubble.Position = UDim2.new(0.5, -16, 0.5, -14)

bubble.BackgroundColor3 = Color3.fromRGB(255, 255, 255)

bubble.BorderSizePixel = 0

bubble.ZIndex = 3

bubble.Parent = g

local bc = Instance.new("UICorner")

bc.CornerRadius = UDim.new(0, 11)

bc.Parent = bubble

local tail = Instance.new("Frame")

tail.Size = UDim2.new(0, 8, 0, 8)

tail.Position = UDim2.new(0.5, -13, 0.5, 5)

tail.BackgroundColor3 = Color3.fromRGB(255, 255, 255)

tail.BorderSizePixel = 0

tail.Rotation = 45

tail.ZIndex = 3

tail.Parent = g

local dotColor = Color3.fromRGB(52, 196, 96)

local function makeDot(xOff)

    local d = Instance.new("Frame")

    d.Size = UDim2.new(0, 3.5, 0, 3.5)

    d.Position = UDim2.new(0.5, xOff, 0.5, -3.5)

    d.BackgroundColor3 = dotColor

    d.BorderSizePixel = 0

    d.ZIndex = 4

    d.Parent = g

    local dc = Instance.new("UICorner")

    dc.CornerRadius = UDim.new(1, 0)

    dc.Parent = d

end

makeDot(-7.5); makeDot(-1.75); makeDot(4)

local mn = Instance.new("TextLabel")

mn.Size = UDim2.new(1,0,0,14)

mn.Position = UDim2.new(0,0,0,42)

mn.BackgroundTransparency = 1

mn.Text = "Messages"

mn.TextColor3 = Color3.fromRGB(235,238,248)

mn.Font = Enum.Font.GothamMedium

mn.TextSize = 10

mn.Parent = msgIcon

end

-- ===== TWEET ICON =====

local tweetIcon = Instance.new("TextButton")

tweetIcon.Name = "TweetIcon"

tweetIcon.Size = UDim2.new(0, 48, 0, 62)

tweetIcon.BackgroundColor3 = Color3.fromRGB(29, 161, 242)

tweetIcon.BorderSizePixel = 0

tweetIcon.Text = ""

tweetIcon.AutoButtonColor = false

tweetIcon.LayoutOrder = 1

tweetIcon.Parent = appGrid

do

local c = Instance.new("UICorner")

c.CornerRadius = UDim.new(0, 14)

c.Parent = tweetIcon

local tg = Instance.new("UIGradient")

tg.Color = ColorSequence.new({

    ColorSequenceKeypoint.new(0,   Color3.fromRGB(64, 180, 250)),

    ColorSequenceKeypoint.new(0.6, Color3.fromRGB(29, 161, 242)),

    ColorSequenceKeypoint.new(1,   Color3.fromRGB(16, 132, 214)),

})

tg.Rotation = 90

tg.Parent = tweetIcon

local g = buildGlyphFrame(tweetIcon)

local W = Color3.fromRGB(255, 255, 255)

-- Stylized Twitter bird from rounded white frames (body + wing + head + beak + tail)

local function piece(w, h, px, py, rot, corner)

    local f = Instance.new("Frame")

    f.AnchorPoint = Vector2.new(0.5, 0.5)

    f.Size = UDim2.new(0, w, 0, h)

    f.Position = UDim2.new(0.5, px, 0.5, py)

    f.Rotation = rot or 0

    f.BackgroundColor3 = W

    f.BorderSizePixel = 0

    f.ZIndex = 3

    f.Parent = g

    local cc = Instance.new("UICorner")

    cc.CornerRadius = corner or UDim.new(1, 0)

    cc.Parent = f

    return f

end

-- body (main blob, tilts up to the right)

piece(24, 17, -1, 1, -18)

-- lower wing / tail sweeping down-left

piece(13, 9, -10, 6, 35)

-- upper wing sweeping up

piece(15, 9, 2, -5, 28)

-- head

piece(11, 11, 9, -4)

-- beak (small triangle-ish, points up-right)

piece(6, 5, 15, -6, 30, UDim.new(0, 2))

local tn = Instance.new("TextLabel")

tn.Size = UDim2.new(1,0,0,14)

tn.Position = UDim2.new(0,0,0,42)

tn.BackgroundTransparency = 1

tn.Text = "Tweet"

tn.TextColor3 = Color3.fromRGB(235,238,248)

tn.Font = Enum.Font.GothamMedium

tn.TextSize = 10

tn.Parent = tweetIcon

end

-- ===== MUSIC ICON =====

local musicIcon = Instance.new("TextButton")

musicIcon.Name = "MusicIcon"

musicIcon.Size = UDim2.new(0, 48, 0, 62)

musicIcon.BackgroundColor3 = Color3.fromRGB(214, 90, 142)

musicIcon.BorderSizePixel = 0

musicIcon.Text = ""

musicIcon.AutoButtonColor = false

musicIcon.LayoutOrder = 2

musicIcon.Parent = appGrid

do

local c = Instance.new("UICorner")

c.CornerRadius = UDim.new(0, 14)

c.Parent = musicIcon

local mg = Instance.new("UIGradient")

mg.Color = ColorSequence.new({

    ColorSequenceKeypoint.new(0,   Color3.fromRGB(247, 130, 170)),

    ColorSequenceKeypoint.new(0.55,Color3.fromRGB(214, 86, 140)),

    ColorSequenceKeypoint.new(1,   Color3.fromRGB(168, 52, 116)),

})

mg.Rotation = 90

mg.Parent = musicIcon

local g = buildGlyphFrame(musicIcon)

local W = Color3.fromRGB(255, 255, 255)

-- Clean music note: two note-heads + stems + connecting beam

local function frame(w,h,px,py,rot,corner,zi)

    local f = Instance.new("Frame")

    f.AnchorPoint = Vector2.new(0.5,0.5)

    f.Size = UDim2.new(0,w,0,h)

    f.Position = UDim2.new(0.5,px,0.5,py)

    f.Rotation = rot or 0

    f.BackgroundColor3 = W

    f.BorderSizePixel = 0

    f.ZIndex = zi or 3

    f.Parent = g

    local cc = Instance.new("UICorner"); cc.CornerRadius = corner or UDim.new(0,2); cc.Parent = f

    return f

end

-- stems (two vertical bars)

frame(3, 22, -6, -2, 0, UDim.new(0,1))

frame(3, 22, 7, -4, 0, UDim.new(0,1))

-- beam connecting the tops

frame(16, 4, 0.5, -13, -8, UDim.new(0,2))

-- note heads (filled circles at the bottom of each stem)

frame(9, 7, -8, 9, -18, UDim.new(1,0))

frame(9, 7, 5, 7, -18, UDim.new(1,0))

local muN = Instance.new("TextLabel")

muN.Size = UDim2.new(1,0,0,14)

muN.Position = UDim2.new(0,0,0,42)

muN.BackgroundTransparency = 1

muN.Text = "Music"

muN.TextColor3 = Color3.fromRGB(235,238,248)

muN.Font = Enum.Font.GothamMedium

muN.TextSize = 10

muN.Parent = musicIcon

end

-- ===== BLOX.FUN ICON =====

local bfIcon = Instance.new("TextButton")

bfIcon.Name = "BloxFunIcon"

bfIcon.Size = UDim2.new(0, 48, 0, 62)

bfIcon.BackgroundColor3 = Color3.fromRGB(18, 30, 22)

bfIcon.BorderSizePixel = 0

bfIcon.Text = ""

bfIcon.LayoutOrder = 3

bfIcon.AutoButtonColor = false

bfIcon.Parent = dock

do

local c = Instance.new("UICorner")

c.CornerRadius = UDim.new(0,14)

c.Parent = bfIcon

local bg = Instance.new("UIGradient")

bg.Color = ColorSequence.new(Color3.fromRGB(36,58,40), Color3.fromRGB(14,24,18))

bg.Rotation = 135

bg.Parent = bfIcon

-- bfIcon brand stroke removed: read as a hard border around the icon.

-- The lime spine/wallpaper inside the icon glyph still carries the brand color.

local g = buildGlyphFrame(bfIcon)

local LIME = Color3.fromRGB(182,245,105)

local spine = Instance.new("Frame")

spine.Size = UDim2.new(0,3,0,24)

spine.Position = UDim2.new(0.5,-8,0.5,-12)

spine.BackgroundColor3 = LIME

spine.BorderSizePixel = 0

spine.ZIndex = 3

spine.Parent = g

local sC = Instance.new("UICorner")

sC.CornerRadius = UDim.new(0,1)

sC.Parent = spine

local ht = Instance.new("Frame")

ht.Size = UDim2.new(0,12,0,10)

ht.Position = UDim2.new(0.5,-5,0.5,-12)

ht.BackgroundColor3 = LIME

ht.BorderSizePixel = 0

ht.ZIndex = 3

ht.Parent = g

local htC = Instance.new("UICorner")

htC.CornerRadius = UDim.new(1,0)

htC.Parent = ht

local hti = Instance.new("Frame")

hti.Size = UDim2.new(0,5,0,5)

hti.Position = UDim2.new(0,3.5,0.5,-2.5)

hti.BackgroundColor3 = Color3.fromRGB(18,30,22)

hti.BorderSizePixel = 0

hti.ZIndex = 4

hti.Parent = ht

local htiC = Instance.new("UICorner")

htiC.CornerRadius = UDim.new(1,0)

htiC.Parent = hti

local hb = Instance.new("Frame")

hb.Size = UDim2.new(0,14,0,12)

hb.Position = UDim2.new(0.5,-5,0.5,-2)

hb.BackgroundColor3 = LIME

hb.BorderSizePixel = 0

hb.ZIndex = 3

hb.Parent = g

local hbC = Instance.new("UICorner")

hbC.CornerRadius = UDim.new(1,0)

hbC.Parent = hb

local hbi = Instance.new("Frame")

hbi.Size = UDim2.new(0,6,0,6)

hbi.Position = UDim2.new(0,4,0.5,-3)

hbi.BackgroundColor3 = Color3.fromRGB(18,30,22)

hbi.BorderSizePixel = 0

hbi.ZIndex = 4

hbi.Parent = hb

local hbiC = Instance.new("UICorner")

hbiC.CornerRadius = UDim.new(1,0)

hbiC.Parent = hbi

local bfN = Instance.new("TextLabel")

bfN.Size = UDim2.new(1,0,0,14)

bfN.Position = UDim2.new(0,0,0,42)

bfN.BackgroundTransparency = 1

bfN.Text = "TC Terminal"

bfN.TextColor3 = Color3.fromRGB(215,228,205)

bfN.Font = Enum.Font.GothamMedium

bfN.TextSize = 10

bfN.Parent = bfIcon

end

-- ============ APP ICON POLISH ============

-- Applies squircle IconBox + top glint + shadow. Keeps all click targets intact.

local function polishAppIcon(icon, isDock)

    local origBg = icon.BackgroundColor3

    icon.BackgroundTransparency = 1

    local glyph, nameLbl, origCorner, origStroke, origGradient

    for _, ch in pairs(icon:GetChildren()) do

        if ch.Name == "Glyph" then glyph = ch

        elseif ch:IsA("TextLabel") then nameLbl = ch

        elseif ch:IsA("UICorner")  then origCorner = ch

        elseif ch:IsA("UIStroke")  then origStroke = ch

        elseif ch:IsA("UIGradient") then origGradient = ch

        end

    end

    local cellW = icon.Size.X.Offset

    -- Grid icons reserve vertical room for a label below the box; dock icons are

    -- pure squares (no label), so the box fills the whole icon.

    local boxSize = isDock and math.min(cellW, icon.Size.Y.Offset) or cellW

    local r = math.floor(boxSize * 0.26 + 0.5)

    -- Drop shadow (softer for iPhone 17 chrome)

    local shadow = Instance.new("ImageLabel")

    shadow.Name = "IconShadow"

    shadow.Image = "rbxasset://textures/ui/TopBar/iconShadow.png"

    shadow.ImageColor3 = Color3.fromRGB(0,0,0)

    shadow.ImageTransparency = 0.82

    shadow.BackgroundTransparency = 1

    shadow.AnchorPoint = Vector2.new(0.5, 0.5)

    shadow.Position = isDock and UDim2.new(0.5,0,0.5,2) or UDim2.new(0.5,0,0,math.floor(boxSize/2)+6)

    shadow.Size = UDim2.new(0,boxSize+14,0,boxSize+16)

    shadow.ZIndex = 1

    shadow.Parent = icon

    -- Icon box

    local box = Instance.new("Frame")

    box.Name = "IconBox"

    box.Size = UDim2.new(0,boxSize,0,boxSize)

    box.AnchorPoint = isDock and Vector2.new(0.5, 0.5) or Vector2.new(0.5, 0)

    box.Position = isDock and UDim2.new(0.5,0,0.5,0) or UDim2.new(0.5,0,0,0)

    box.BackgroundColor3 = origBg

    box.BorderSizePixel = 0

    box.ZIndex = 2

    box.Parent = icon

    if origCorner then origCorner.CornerRadius = UDim.new(0,r); origCorner.Parent = box

    else local nc = Instance.new("UICorner"); nc.CornerRadius = UDim.new(0,r); nc.Parent = box end

    if origStroke   then origStroke.Parent   = box end

    if origGradient then origGradient.Parent = box end

    if glyph then

        glyph.Size = UDim2.new(1,0,1,0)

        glyph.Position = UDim2.new(0,0,0,0)

        glyph.Parent = box

    end

    -- Top-edge highlight strip (very subtle — at 0.78 it suggests rounded glass

    -- without reading as a border around the icon).

    local glint = Instance.new("Frame")

    glint.Name = "IconGlint"

    glint.Size = UDim2.new(0.7,0,0,1)

    glint.Position = UDim2.new(0.15,0,0,1)

    glint.BackgroundColor3 = Color3.fromRGB(255,255,255)

    glint.BackgroundTransparency = 0.78

    glint.BorderSizePixel = 0

    glint.ZIndex = 5

    glint.Parent = box

    local glintC = Instance.new("UICorner")

    glintC.CornerRadius = UDim.new(1,0)

    glintC.Parent = glint

    if nameLbl then

        if isDock then

            -- Dock icons are square and label-free; the app name lives on the

            -- home grid only. Hide the label so the dock stays a clean row.

            nameLbl.Visible = false

        else

        nameLbl.Size = UDim2.new(1,0,0,13)

        nameLbl.Position = UDim2.new(0,0,0,boxSize+5)

        -- Light label on the dark wallpaper, with a soft dark shadow stroke so it

        -- stays legible over any background tone.

        nameLbl.TextColor3 = Color3.fromRGB(238, 240, 248)

        nameLbl.TextTransparency = 0.04

        nameLbl.Font = Enum.Font.GothamMedium

        nameLbl.TextSize = 10

        nameLbl.TextYAlignment = Enum.TextYAlignment.Center

        nameLbl.TextXAlignment = Enum.TextXAlignment.Center

        nameLbl.TextTruncate = Enum.TextTruncate.AtEnd

        nameLbl.RichText = false

        nameLbl.ZIndex = 3

        nameLbl.Parent = icon

        if not nameLbl:FindFirstChildOfClass("UIStroke") then

            local ls = Instance.new("UIStroke")

            ls.Color = Color3.fromRGB(0, 0, 0)

            ls.Thickness = 1.4

            ls.Transparency = 0.55

            ls.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual

            ls.Parent = nameLbl

        end

        end

    end

end

-- Polish all grid + dock icons at their already-configured sizes (set upstream

-- by the slim iPhone 17 chrome: grid 70×84, dock 52×62). Do NOT resize here —

-- the layout calibrated upstream is what we want.

for _, c in pairs(appGrid:GetChildren()) do

    if c:IsA("TextButton") then

        polishAppIcon(c)

    end

end

for _, c in pairs(dock:GetChildren()) do

    if c:IsA("TextButton") then

        polishAppIcon(c, true)

    end

end

local walletScreen, walletBack, balanceLabel, holdingsLabel, jobLabel

local buyBtn, portfolioEmpty, portfolioScroll, nrValue, nrAmount

local makeAction

local WALLET_CARD, WALLET_ACCENT, WALLET_GREEN, WALLET_TEXT_DIM

-- ============ WALLET APP (Phantom-style) ============

do

walletScreen = Instance.new("Frame")

walletScreen.Name = "WalletScreen"

walletScreen.Size = UDim2.new(1, 0, 1, 0)

walletScreen.BackgroundColor3 = Color3.fromRGB(13, 13, 16)

walletScreen.BorderSizePixel = 0

walletScreen.Visible = false

walletScreen.Parent = contentArea

local wsCorner = Instance.new("UICorner")

wsCorner.CornerRadius = UDim.new(0, SCREEN_RADIUS)

wsCorner.Parent = walletScreen

local WALLET_BG = Color3.fromRGB(13, 13, 16)

WALLET_CARD = Color3.fromRGB(22, 23, 28)

local WALLET_BTN = Color3.fromRGB(28, 30, 36)

WALLET_ACCENT = Color3.fromRGB(182, 245, 105)

WALLET_GREEN = Color3.fromRGB(120, 240, 170)

local WALLET_RED = Color3.fromRGB(255, 120, 130)

WALLET_TEXT_DIM = Color3.fromRGB(150, 158, 170)

-- Top bar

walletBack = Instance.new("TextButton")

walletBack.Size = UDim2.new(0, 26, 0, 26)

walletBack.Position = UDim2.new(0, 6, 0, 8)

walletBack.BackgroundColor3 = WALLET_BTN

walletBack.Text = "<"

walletBack.TextColor3 = Color3.fromRGB(230, 232, 236)

walletBack.Font = Enum.Font.GothamBold

walletBack.TextSize = 14

walletBack.BorderSizePixel = 0

walletBack.AutoButtonColor = false

walletBack.Parent = walletScreen

local wbCorner = Instance.new("UICorner")

wbCorner.CornerRadius = UDim.new(1, 0)

wbCorner.Parent = walletBack

local accountPill = Instance.new("Frame")

accountPill.Size = UDim2.new(0, 140, 0, 28)

accountPill.Position = UDim2.new(0.5, -70, 0, 7)

accountPill.BackgroundColor3 = WALLET_BTN

accountPill.BorderSizePixel = 0

accountPill.Parent = walletScreen

local apCorner = Instance.new("UICorner")

apCorner.CornerRadius = UDim.new(1, 0)

apCorner.Parent = accountPill

local apDot = Instance.new("Frame")

apDot.Size = UDim2.new(0, 16, 0, 16)

apDot.Position = UDim2.new(0, 6, 0.5, -8)

apDot.BackgroundColor3 = WALLET_ACCENT

apDot.BorderSizePixel = 0

apDot.Parent = accountPill

local apDotC = Instance.new("UICorner")

apDotC.CornerRadius = UDim.new(1, 0)

apDotC.Parent = apDot

local accountName = Instance.new("TextLabel")

accountName.Size = UDim2.new(1, -34, 1, 0)

accountName.Position = UDim2.new(0, 26, 0, 0)

accountName.BackgroundTransparency = 1

accountName.Text = (player and player.Name) or "wallet"

accountName.TextColor3 = Color3.fromRGB(238, 240, 244)

accountName.Font = Enum.Font.GothamBold

accountName.TextSize = 12

accountName.TextXAlignment = Enum.TextXAlignment.Left

accountName.TextTruncate = Enum.TextTruncate.AtEnd

accountName.Parent = accountPill

local kebab = Instance.new("TextButton")

kebab.Size = UDim2.new(0, 26, 0, 26)

kebab.Position = UDim2.new(1, -32, 0, 8)

kebab.BackgroundColor3 = WALLET_BTN

kebab.Text = "\u{22EF}"

kebab.TextColor3 = Color3.fromRGB(230, 232, 236)

kebab.Font = Enum.Font.GothamBold

kebab.TextSize = 14

kebab.BorderSizePixel = 0

kebab.AutoButtonColor = false

kebab.Parent = walletScreen

local kebabC = Instance.new("UICorner")

kebabC.CornerRadius = UDim.new(1, 0)

kebabC.Parent = kebab

-- Big balance display

balanceLabel = Instance.new("TextLabel")

balanceLabel.Name = "BalanceLabel"

balanceLabel.Size = UDim2.new(1, -32, 0, 42)

balanceLabel.Position = UDim2.new(0, 16, 0, 50)

balanceLabel.BackgroundTransparency = 1

balanceLabel.Text = "0.00"

balanceLabel.TextColor3 = Color3.fromRGB(245, 247, 250)

balanceLabel.Font = Enum.Font.GothamBold

balanceLabel.TextSize = 38

balanceLabel.TextXAlignment = Enum.TextXAlignment.Left

balanceLabel.Parent = walletScreen

local balanceUnit = Instance.new("TextLabel")

balanceUnit.Size = UDim2.new(1, -32, 0, 16)

balanceUnit.Position = UDim2.new(0, 16, 0, 92)

balanceUnit.BackgroundTransparency = 1

balanceUnit.Text = "ROL"

balanceUnit.TextColor3 = WALLET_TEXT_DIM

balanceUnit.Font = Enum.Font.GothamBold

balanceUnit.TextSize = 11

balanceUnit.TextXAlignment = Enum.TextXAlignment.Left

balanceUnit.Parent = walletScreen

-- Delta pill (24h change against portfolio + cash)

holdingsLabel = Instance.new("TextLabel")

holdingsLabel.Name = "HoldingsLabel"

holdingsLabel.Size = UDim2.new(1, -32, 0, 14)

holdingsLabel.Position = UDim2.new(0, 16, 0, 110)

holdingsLabel.BackgroundTransparency = 1

holdingsLabel.Text = "holdings 0.00 SOL"

holdingsLabel.TextColor3 = WALLET_GREEN

holdingsLabel.Font = Enum.Font.GothamBold

holdingsLabel.TextSize = 11

holdingsLabel.TextXAlignment = Enum.TextXAlignment.Left

holdingsLabel.Parent = walletScreen

-- Compat stubs (jobLabel/pointsLabel referenced elsewhere; keep them hidden)

jobLabel = Instance.new("TextLabel")

jobLabel.Name = "JobLabel"

jobLabel.Visible = false

jobLabel.Text = ""

jobLabel.Parent = walletScreen

local pointsLabel = Instance.new("TextLabel")

pointsLabel.Name = "PointsLabel"

pointsLabel.Visible = false

pointsLabel.Parent = walletScreen

-- Action buttons row

local actionRow = Instance.new("Frame")

actionRow.Size = UDim2.new(1, -16, 0, 68)

actionRow.Position = UDim2.new(0, 8, 0, 134)

actionRow.BackgroundTransparency = 1

actionRow.Parent = walletScreen

makeAction = function(layoutOrder, x, glyph, label)

    local cell = Instance.new("Frame")

    cell.Size = UDim2.new(0.25, -6, 1, 0)

    cell.Position = UDim2.new(x, 0, 0, 0)

    cell.BackgroundTransparency = 1

    cell.Parent = actionRow

    local btn = Instance.new("TextButton")

    btn.Size = UDim2.new(0, 44, 0, 44)

    btn.Position = UDim2.new(0.5, -22, 0, 0)

    btn.BackgroundColor3 = WALLET_BTN

    btn.Text = glyph

    btn.TextColor3 = WALLET_ACCENT

    btn.Font = Enum.Font.GothamBold

    btn.TextSize = 18

    btn.BorderSizePixel = 0

    btn.AutoButtonColor = false

    btn.Parent = cell

    local bc = Instance.new("UICorner")

    bc.CornerRadius = UDim.new(1, 0)

    bc.Parent = btn

    local lbl = Instance.new("TextLabel")

    lbl.Size = UDim2.new(1, 0, 0, 16)

    lbl.Position = UDim2.new(0, 0, 1, -18)

    lbl.BackgroundTransparency = 1

    lbl.Text = label

    lbl.TextColor3 = Color3.fromRGB(220, 224, 232)

    lbl.Font = Enum.Font.GothamMedium

    lbl.TextSize = 10

    lbl.Parent = cell

    return btn

end

local receiveBtn = makeAction(1, 0,    "\u{2193}", "Receive")

local sendBtn    = makeAction(2, 0.25, "\u{2191}", "Send")

local swapBtn    = makeAction(3, 0.5,  "\u{21C4}", "Swap")

buyBtn     = makeAction(4, 0.75, "+",        "Buy")

-- Tokens header

local portfolioHeader = Instance.new("TextLabel")

portfolioHeader.Size = UDim2.new(1, -32, 0, 18)

portfolioHeader.Position = UDim2.new(0, 16, 0, 208)

portfolioHeader.BackgroundTransparency = 1

portfolioHeader.Text = "Tokens"

portfolioHeader.TextColor3 = Color3.fromRGB(230, 232, 236)

portfolioHeader.Font = Enum.Font.GothamBold

portfolioHeader.TextSize = 13

portfolioHeader.TextXAlignment = Enum.TextXAlignment.Left

portfolioHeader.Parent = walletScreen

portfolioEmpty = Instance.new("TextLabel")

portfolioEmpty.Name = "PortfolioEmpty"

portfolioEmpty.Size = UDim2.new(1, -32, 0, 40)

portfolioEmpty.Position = UDim2.new(0, 16, 0, 234)

portfolioEmpty.BackgroundTransparency = 1

portfolioEmpty.Text = "no tokens yet — open RBXfun"

portfolioEmpty.TextColor3 = WALLET_TEXT_DIM

portfolioEmpty.Font = Enum.Font.Gotham

portfolioEmpty.TextSize = 11

portfolioEmpty.TextWrapped = true

portfolioEmpty.Visible = false

portfolioEmpty.Parent = walletScreen

-- Native ROL row (always shown — Phantom always shows native at top)

local nativeRow = Instance.new("Frame")

nativeRow.Size = UDim2.new(1, -16, 0, 52)

nativeRow.Position = UDim2.new(0, 8, 0, 228)

nativeRow.BackgroundColor3 = WALLET_CARD

nativeRow.BorderSizePixel = 0

nativeRow.Parent = walletScreen

local nrC = Instance.new("UICorner")

nrC.CornerRadius = UDim.new(0, 12)

nrC.Parent = nativeRow

local nrLogo = Instance.new("Frame")

nrLogo.Size = UDim2.new(0, 36, 0, 36)

nrLogo.Position = UDim2.new(0, 8, 0.5, -18)

nrLogo.BackgroundColor3 = Color3.fromRGB(32, 38, 30)

nrLogo.BorderSizePixel = 0

nrLogo.Parent = nativeRow

local nrLogoC = Instance.new("UICorner")

nrLogoC.CornerRadius = UDim.new(1, 0)

nrLogoC.Parent = nrLogo

local nrLogoStroke = Instance.new("UIStroke")

nrLogoStroke.Color = WALLET_ACCENT

nrLogoStroke.Thickness = 1

nrLogoStroke.Transparency = 0.4

nrLogoStroke.Parent = nrLogo

local nrLogoMark = Instance.new("TextLabel")

nrLogoMark.Size = UDim2.new(1, 0, 1, 0)

nrLogoMark.BackgroundTransparency = 1

nrLogoMark.Text = "\u{2261}"

nrLogoMark.TextColor3 = WALLET_ACCENT

nrLogoMark.Font = Enum.Font.GothamBold

nrLogoMark.TextSize = 18

nrLogoMark.Rotation = -22

nrLogoMark.Parent = nrLogo

local nrTicker = Instance.new("TextLabel")

nrTicker.Size = UDim2.new(0.55, -50, 0, 16)

nrTicker.Position = UDim2.new(0, 52, 0, 9)

nrTicker.BackgroundTransparency = 1

nrTicker.Text = "ROL"

nrTicker.TextColor3 = Color3.fromRGB(240, 244, 250)

nrTicker.TextXAlignment = Enum.TextXAlignment.Left

nrTicker.Font = Enum.Font.GothamBold

nrTicker.TextSize = 13

nrTicker.Parent = nativeRow

local nrName = Instance.new("TextLabel")

nrName.Size = UDim2.new(0.55, -50, 0, 14)

nrName.Position = UDim2.new(0, 52, 0, 26)

nrName.BackgroundTransparency = 1

nrName.Text = "RBXfun native"

nrName.TextColor3 = WALLET_TEXT_DIM

nrName.TextXAlignment = Enum.TextXAlignment.Left

nrName.Font = Enum.Font.Gotham

nrName.TextSize = 10

nrName.Parent = nativeRow

nrValue = Instance.new("TextLabel")

nrValue.Name = "NativeValue"

nrValue.Size = UDim2.new(0.45, -10, 0, 16)

nrValue.Position = UDim2.new(0.55, 0, 0, 9)

nrValue.BackgroundTransparency = 1

nrValue.Text = "0.00"

nrValue.TextColor3 = Color3.fromRGB(240, 244, 250)

nrValue.TextXAlignment = Enum.TextXAlignment.Right

nrValue.Font = Enum.Font.GothamBold

nrValue.TextSize = 13

nrValue.Parent = nativeRow

nrAmount = Instance.new("TextLabel")

nrAmount.Name = "NativeAmount"

nrAmount.Size = UDim2.new(0.45, -10, 0, 14)

nrAmount.Position = UDim2.new(0.55, 0, 0, 26)

nrAmount.BackgroundTransparency = 1

nrAmount.Text = "ROL"

nrAmount.TextColor3 = WALLET_TEXT_DIM

nrAmount.TextXAlignment = Enum.TextXAlignment.Right

nrAmount.Font = Enum.Font.Gotham

nrAmount.TextSize = 10

nrAmount.Parent = nativeRow

-- Token list scroll

portfolioScroll = Instance.new("ScrollingFrame")

portfolioScroll.Name = "PortfolioScroll"

portfolioScroll.Size = UDim2.new(1, -16, 1, -290)

portfolioScroll.Position = UDim2.new(0, 8, 0, 286)

portfolioScroll.BackgroundTransparency = 1

portfolioScroll.ScrollBarThickness = 2

portfolioScroll.ScrollBarImageColor3 = WALLET_TEXT_DIM

portfolioScroll.ScrollBarImageTransparency = 0.5

portfolioScroll.BorderSizePixel = 0

portfolioScroll.CanvasSize = UDim2.new(0, 0, 0, 0)

portfolioScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y

portfolioScroll.Parent = walletScreen

local portLayout = Instance.new("UIListLayout")

portLayout.SortOrder = Enum.SortOrder.LayoutOrder

portLayout.Padding = UDim.new(0, 6)

portLayout.Parent = portfolioScroll

-- Stub actions (no real send/receive yet — show a hint)

local function actionHint(text)

    if homeTimeLabel then end -- nop; placeholder so capture exists

    holdingsLabel.Text = text

end

receiveBtn.MouseButton1Click:Connect(function()

    accountName.Text = (player and player.Name) or "wallet"

    actionHint("address: " .. ((player and player.Name) or "?"))

end)

sendBtn.MouseButton1Click:Connect(function() actionHint("send not yet enabled") end)

swapBtn.MouseButton1Click:Connect(function() if _G.bloxfunWalletSwap then _G.bloxfunWalletSwap() else actionHint("swap unavailable") end end)

buyBtn.MouseButton1Click:Connect(function() actionHint("earn ROL by trading coins") end)

end

-- ============ MESSAGES APP ============

-- ============================================================================

-- MESSAGES APP (iMessage-style: conversation list + threaded chat with bubbles)

-- ============================================================================

local messagesUI = {}

do

    local screen = Instance.new("Frame")

    screen.Name = "MessagesScreen"

    screen.Size = UDim2.new(1, 0, 1, 0)

    screen.BackgroundColor3 = Color3.fromRGB(0, 0, 0)

    screen.BorderSizePixel = 0

    screen.Visible = false

    screen.Parent = contentArea

    do

        local mscr = Instance.new("UICorner")

        mscr.CornerRadius = UDim.new(0, SCREEN_RADIUS)

        mscr.Parent = screen

    end

    messagesUI.screen = screen

    -- Top bar (shared across list + thread views)

    local topBar = Instance.new("Frame")

    topBar.Size = UDim2.new(1, 0, 0, 44)

    topBar.BackgroundColor3 = Color3.fromRGB(0, 0, 0)

    topBar.BorderSizePixel = 0

    topBar.Parent = screen

    -- Match the screen's rounded corners so the top bar doesn't paint a sharp

    -- black square inside the rounded top-left/right of the phone silhouette.

    do

        local tbc = Instance.new("UICorner")

        tbc.CornerRadius = UDim.new(0, SCREEN_RADIUS)

        tbc.Parent = topBar

        -- Hide the bottom rounding by overlaying a flat rectangle for the lower half.

        local flatten = Instance.new("Frame")

        flatten.Size = UDim2.new(1, 0, 0.5, 0)

        flatten.Position = UDim2.new(0, 0, 0.5, 0)

        flatten.BackgroundColor3 = topBar.BackgroundColor3

        flatten.BorderSizePixel = 0

        flatten.ZIndex = topBar.ZIndex

        flatten.Parent = topBar

    end

    local topDivider = Instance.new("Frame")

    topDivider.Size = UDim2.new(1, 0, 0, 1)

    topDivider.Position = UDim2.new(0, 0, 1, -1)

    topDivider.BackgroundColor3 = Color3.fromRGB(38, 38, 44)

    topDivider.BorderSizePixel = 0

    topDivider.Parent = topBar

    local backBtn = Instance.new("TextButton")

    backBtn.Size = UDim2.new(0, 44, 0, 44)

    backBtn.Position = UDim2.new(0, 0, 0, 0)

    backBtn.BackgroundTransparency = 1

    backBtn.Text = "‹"

    backBtn.TextColor3 = Color3.fromRGB(10, 132, 255)

    backBtn.Font = Enum.Font.GothamBold

    backBtn.TextSize = 28

    backBtn.AutoButtonColor = false

    backBtn.Parent = topBar

    messagesUI.back = backBtn

    local titleLbl = Instance.new("TextLabel")

    titleLbl.Size = UDim2.new(1, -88, 1, 0)

    titleLbl.Position = UDim2.new(0, 44, 0, 0)

    titleLbl.BackgroundTransparency = 1

    titleLbl.Text = "Messages"

    titleLbl.TextColor3 = Color3.fromRGB(255, 255, 255)

    titleLbl.Font = Enum.Font.GothamBold

    titleLbl.TextSize = 17

    titleLbl.TextXAlignment = Enum.TextXAlignment.Center

    titleLbl.Parent = topBar

    messagesUI.title = titleLbl

    local newMsgBtn = Instance.new("TextButton")

    newMsgBtn.Size = UDim2.new(0, 44, 0, 44)

    newMsgBtn.Position = UDim2.new(1, -44, 0, 0)

    newMsgBtn.BackgroundTransparency = 1

    newMsgBtn.Text = "+"   -- the font has no pencil glyph (it rendered as an empty box)

    newMsgBtn.TextColor3 = Color3.fromRGB(10, 132, 255)

    newMsgBtn.Font = Enum.Font.GothamBold

    newMsgBtn.TextSize = 18

    newMsgBtn.AutoButtonColor = false

    newMsgBtn.Parent = topBar

    messagesUI.newMsgBtn = newMsgBtn

    -- Thread header avatar + name (hidden when in list view)

    local threadHeader = Instance.new("Frame")

    threadHeader.Size = UDim2.new(1, -88, 1, 0)

    threadHeader.Position = UDim2.new(0, 44, 0, 0)

    threadHeader.BackgroundTransparency = 1

    threadHeader.Visible = false

    threadHeader.Parent = topBar

    messagesUI.threadHeader = threadHeader

    local threadAvatar = Instance.new("Frame")

    threadAvatar.Size = UDim2.new(0, 28, 0, 28)

    threadAvatar.Position = UDim2.new(0.5, -60, 0.5, -14)

    threadAvatar.BackgroundColor3 = Color3.fromRGB(80, 80, 100)

    threadAvatar.BorderSizePixel = 0

    threadAvatar.Parent = threadHeader

    messagesUI.threadAvatar = threadAvatar

    local taCorner = Instance.new("UICorner")

    taCorner.CornerRadius = UDim.new(1, 0)

    taCorner.Parent = threadAvatar

    local threadAvatarLbl = Instance.new("TextLabel")

    threadAvatarLbl.Size = UDim2.new(1, 0, 1, 0)

    threadAvatarLbl.BackgroundTransparency = 1

    threadAvatarLbl.Text = ""

    threadAvatarLbl.TextColor3 = Color3.fromRGB(255, 255, 255)

    threadAvatarLbl.Font = Enum.Font.GothamBold

    threadAvatarLbl.TextSize = 13

    threadAvatarLbl.Parent = threadAvatar

    messagesUI.threadAvatarLbl = threadAvatarLbl

    local threadName = Instance.new("TextLabel")

    threadName.Size = UDim2.new(0, 200, 1, 0)

    threadName.Position = UDim2.new(0.5, -24, 0, 0)

    threadName.BackgroundTransparency = 1

    threadName.Text = ""

    threadName.TextColor3 = Color3.fromRGB(255, 255, 255)

    threadName.Font = Enum.Font.GothamBold

    threadName.TextSize = 15

    threadName.TextXAlignment = Enum.TextXAlignment.Left

    threadName.Parent = threadHeader

    messagesUI.threadName = threadName

    -- ============ LIST VIEW (conversations) ============

    local listView = Instance.new("Frame")

    listView.Size = UDim2.new(1, 0, 1, -44)

    listView.Position = UDim2.new(0, 0, 0, 44)

    listView.BackgroundTransparency = 1

    listView.Parent = screen

    messagesUI.listView = listView

    local convScroll = Instance.new("ScrollingFrame")

    convScroll.Size = UDim2.new(1, 0, 1, 0)

    convScroll.BackgroundTransparency = 1

    convScroll.ScrollBarThickness = 2

    convScroll.ScrollBarImageColor3 = Color3.fromRGB(80, 80, 100)

    convScroll.BorderSizePixel = 0

    convScroll.CanvasSize = UDim2.new(0, 0, 0, 0)

    convScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y

    convScroll.Parent = listView

    messagesUI.convScroll = convScroll

    local convLayout = Instance.new("UIListLayout")

    convLayout.SortOrder = Enum.SortOrder.LayoutOrder

    convLayout.Padding = UDim.new(0, 0)

    convLayout.Parent = convScroll

    local emptyLbl = Instance.new("TextLabel")

    emptyLbl.Size = UDim2.new(1, -32, 0, 100)

    emptyLbl.Position = UDim2.new(0, 16, 0, 80)

    emptyLbl.BackgroundTransparency = 1

    emptyLbl.Text = "No conversations yet. Tap the pencil to start a new chat."

    emptyLbl.TextColor3 = Color3.fromRGB(120, 120, 130)

    emptyLbl.Font = Enum.Font.Gotham

    emptyLbl.TextSize = 13

    emptyLbl.TextWrapped = true

    emptyLbl.Visible = false

    emptyLbl.Parent = listView

    messagesUI.emptyLbl = emptyLbl

    -- ============ THREAD VIEW (chat bubbles) ============

    local threadView = Instance.new("Frame")

    threadView.Size = UDim2.new(1, 0, 1, -44)

    threadView.Position = UDim2.new(0, 0, 0, 44)

    threadView.BackgroundColor3 = Color3.fromRGB(0, 0, 0)

    threadView.BorderSizePixel = 0

    threadView.Visible = false

    threadView.Parent = screen

    messagesUI.threadView = threadView

    local threadScroll = Instance.new("ScrollingFrame")

    threadScroll.Size = UDim2.new(1, 0, 1, -50)

    threadScroll.Position = UDim2.new(0, 0, 0, 0)

    threadScroll.BackgroundTransparency = 1

    threadScroll.ScrollBarThickness = 2

    threadScroll.ScrollBarImageColor3 = Color3.fromRGB(80, 80, 100)

    threadScroll.BorderSizePixel = 0

    threadScroll.CanvasSize = UDim2.new(0, 0, 0, 0)

    threadScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y

    threadScroll.Parent = threadView

    messagesUI.threadScroll = threadScroll

    local threadLayout = Instance.new("UIListLayout")

    threadLayout.SortOrder = Enum.SortOrder.LayoutOrder

    threadLayout.Padding = UDim.new(0, 6)

    threadLayout.Parent = threadScroll

    local threadPad = Instance.new("UIPadding")

    threadPad.PaddingTop = UDim.new(0, 8)

    threadPad.PaddingBottom = UDim.new(0, 8)

    threadPad.PaddingLeft = UDim.new(0, 10)

    threadPad.PaddingRight = UDim.new(0, 10)

    threadPad.Parent = threadScroll

    -- Pinned compose bar at bottom

    local composeBar = Instance.new("Frame")

    composeBar.Size = UDim2.new(1, 0, 0, 50)

    composeBar.Position = UDim2.new(0, 0, 1, -50)

    composeBar.BackgroundColor3 = Color3.fromRGB(12, 12, 16)

    composeBar.BorderSizePixel = 0

    composeBar.Parent = threadView

    local cbDiv = Instance.new("Frame")

    cbDiv.Size = UDim2.new(1, 0, 0, 1)

    cbDiv.BackgroundColor3 = Color3.fromRGB(38, 38, 44)

    cbDiv.BorderSizePixel = 0

    cbDiv.Parent = composeBar

    local composeInput = Instance.new("TextBox")

    composeInput.Size = UDim2.new(1, -68, 0, 34)

    composeInput.Position = UDim2.new(0, 10, 0.5, -17)

    composeInput.BackgroundColor3 = Color3.fromRGB(26, 26, 32)

    composeInput.PlaceholderText = "iMessage"

    composeInput.Text = ""

    composeInput.TextColor3 = Color3.fromRGB(240, 240, 245)

    composeInput.PlaceholderColor3 = Color3.fromRGB(100, 100, 110)

    composeInput.Font = Enum.Font.Gotham

    composeInput.TextSize = 14

    composeInput.TextXAlignment = Enum.TextXAlignment.Left

    composeInput.ClearTextOnFocus = false

    composeInput.BorderSizePixel = 0

    composeInput.Parent = composeBar

    local ciCorner = Instance.new("UICorner")

    ciCorner.CornerRadius = UDim.new(0, 17)

    ciCorner.Parent = composeInput

    local ciPad = Instance.new("UIPadding")

    ciPad.PaddingLeft = UDim.new(0, 12)

    ciPad.PaddingRight = UDim.new(0, 12)

    ciPad.Parent = composeInput

    messagesUI.composeInput = composeInput

    local sendBtnNew = Instance.new("TextButton")

    sendBtnNew.Size = UDim2.new(0, 50, 0, 34)

    sendBtnNew.Position = UDim2.new(1, -56, 0.5, -17)

    sendBtnNew.BackgroundColor3 = Color3.fromRGB(10, 132, 255)

    sendBtnNew.Text = "↑"

    sendBtnNew.TextColor3 = Color3.fromRGB(255, 255, 255)

    sendBtnNew.Font = Enum.Font.GothamBold

    sendBtnNew.TextSize = 20

    sendBtnNew.AutoButtonColor = false

    sendBtnNew.BorderSizePixel = 0

    sendBtnNew.Parent = composeBar

    local sbCorner = Instance.new("UICorner")

    sbCorner.CornerRadius = UDim.new(1, 0)

    sbCorner.Parent = sendBtnNew

    messagesUI.sendBtn = sendBtnNew

    -- ============ ROSTER VIEW (new message — pick a player) ============

    local rosterView = Instance.new("Frame")

    rosterView.Size = UDim2.new(1, 0, 1, -44)

    rosterView.Position = UDim2.new(0, 0, 0, 44)

    rosterView.BackgroundColor3 = Color3.fromRGB(0, 0, 0)

    rosterView.BorderSizePixel = 0

    rosterView.Visible = false

    rosterView.Parent = screen

    messagesUI.rosterView = rosterView

    local rosterHdr = Instance.new("TextLabel")

    rosterHdr.Size = UDim2.new(1, -20, 0, 26)

    rosterHdr.Position = UDim2.new(0, 16, 0, 8)

    rosterHdr.BackgroundTransparency = 1

    rosterHdr.Text = "Players in server"

    rosterHdr.TextColor3 = Color3.fromRGB(140, 140, 150)

    rosterHdr.Font = Enum.Font.GothamMedium

    rosterHdr.TextSize = 12

    rosterHdr.TextXAlignment = Enum.TextXAlignment.Left

    rosterHdr.Parent = rosterView

    local rosterScroll = Instance.new("ScrollingFrame")

    rosterScroll.Size = UDim2.new(1, 0, 1, -34)

    rosterScroll.Position = UDim2.new(0, 0, 0, 34)

    rosterScroll.BackgroundTransparency = 1

    rosterScroll.ScrollBarThickness = 2

    rosterScroll.ScrollBarImageColor3 = Color3.fromRGB(80, 80, 100)

    rosterScroll.BorderSizePixel = 0

    rosterScroll.CanvasSize = UDim2.new(0, 0, 0, 0)

    rosterScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y

    rosterScroll.Parent = rosterView

    messagesUI.rosterScroll = rosterScroll

    local rosterLayout = Instance.new("UIListLayout")

    rosterLayout.SortOrder = Enum.SortOrder.LayoutOrder

    rosterLayout.Padding = UDim.new(0, 0)

    rosterLayout.Parent = rosterScroll

end

-- Backwards-compat aliases (other parts of the script reference these names)

local messagesScreen = messagesUI.screen

local msgBack = messagesUI.back

local sendBtn = messagesUI.sendBtn

-- ============ TWEET APP (x.com / Twitter clone) ============

-- Layout mirrors the iOS/Android X app: top bar with the X glyph and a

-- profile dot, a tab row with "For you" / "Following" + an animated

-- underline, a scrolling feed of tweet rows (avatar + name/handle/time +

-- body + action bar), and a pinned bottom compose bar.

-- All construction-locals live inside `do...end`; only the few references

-- the rest of the script needs leak out via `tweetUI`.

local tweetUI = {}

do

    local tweetScreen = Instance.new("Frame")

    tweetScreen.Name = "TweetScreen"

    tweetScreen.Size = UDim2.new(1, 0, 1, 0)

    tweetScreen.BackgroundColor3 = Color3.fromRGB(0, 0, 0)

    tweetScreen.BorderSizePixel = 0

    tweetScreen.Visible = false

    tweetScreen.Parent = contentArea

    local sCorner = Instance.new("UICorner")

    sCorner.CornerRadius = UDim.new(0, SCREEN_RADIUS)

    sCorner.Parent = tweetScreen

    tweetScreen.ClipsDescendants = true

    -- Top bar: X logo centered, back arrow on the left, profile dot on the right.

    local topBar = Instance.new("Frame")

    topBar.Name = "TopBar"

    topBar.Size = UDim2.new(1, 0, 0, 44)

    topBar.BackgroundColor3 = Color3.fromRGB(0, 0, 0)

    topBar.BorderSizePixel = 0

    topBar.Parent = tweetScreen

    do

        local tbC = Instance.new("UICorner")

        tbC.CornerRadius = UDim.new(0, SCREEN_RADIUS)

        tbC.Parent = topBar

    end

    local twBack = Instance.new("TextButton")

    twBack.Size = UDim2.new(0, 30, 0, 30)

    twBack.Position = UDim2.new(0, 6, 0, 7)

    twBack.BackgroundTransparency = 1

    twBack.Text = "\u{2190}"

    twBack.TextColor3 = Color3.fromRGB(231, 233, 234)

    twBack.Font = Enum.Font.GothamBold

    twBack.TextSize = 18

    twBack.Parent = topBar

    local xLogo = Instance.new("TextLabel")

    xLogo.Size = UDim2.new(0, 32, 0, 32)

    xLogo.Position = UDim2.new(0.5, -16, 0, 6)

    xLogo.BackgroundTransparency = 1

    xLogo.Text = "\u{1D54F}"

    xLogo.TextColor3 = Color3.fromRGB(231, 233, 234)

    xLogo.Font = Enum.Font.GothamBlack

    xLogo.TextSize = 26

    xLogo.Parent = topBar

    local profileDot = Instance.new("Frame")

    profileDot.Size = UDim2.new(0, 26, 0, 26)

    profileDot.Position = UDim2.new(1, -34, 0, 9)

    profileDot.BackgroundColor3 = Color3.fromRGB(29, 155, 240)

    profileDot.BorderSizePixel = 0

    profileDot.ClipsDescendants = true

    profileDot.Parent = topBar

    local pdCorner = Instance.new("UICorner")

    pdCorner.CornerRadius = UDim.new(1, 0)

    pdCorner.Parent = profileDot

    local pdInitial = Instance.new("TextLabel")

    pdInitial.Size = UDim2.new(1, 0, 1, 0)

    pdInitial.BackgroundTransparency = 1

    pdInitial.Text = string.sub(player.DisplayName or player.Name or "?", 1, 1):upper()

    pdInitial.TextColor3 = Color3.fromRGB(255, 255, 255)

    pdInitial.Font = Enum.Font.GothamBold

    pdInitial.TextSize = 13

    pdInitial.Parent = profileDot

    tweetUI.profileDot = profileDot

    -- Tabs row: "For you" / "Following" with an active underline.

    local tabsRow = Instance.new("Frame")

    tabsRow.Name = "Tabs"

    tabsRow.Size = UDim2.new(1, 0, 0, 38)

    tabsRow.Position = UDim2.new(0, 0, 0, 44)

    tabsRow.BackgroundColor3 = Color3.fromRGB(0, 0, 0)

    tabsRow.BorderSizePixel = 0

    tabsRow.Parent = tweetScreen

    local tabsDivider = Instance.new("Frame")

    tabsDivider.Size = UDim2.new(1, 0, 0, 1)

    tabsDivider.Position = UDim2.new(0, 0, 1, -1)

    tabsDivider.BackgroundColor3 = Color3.fromRGB(47, 51, 54)

    tabsDivider.BorderSizePixel = 0

    tabsDivider.Parent = tabsRow

    local function makeTab(name, x, w, active)

        local btn = Instance.new("TextButton")

        btn.Size = UDim2.new(0.5, 0, 1, 0)

        btn.Position = UDim2.new(x, 0, 0, 0)

        btn.BackgroundTransparency = 1

        btn.Text = name

        btn.TextColor3 = active and Color3.fromRGB(231, 233, 234) or Color3.fromRGB(113, 118, 123)

        btn.Font = active and Enum.Font.GothamBold or Enum.Font.GothamMedium

        btn.TextSize = 14

        btn.Parent = tabsRow

        local underline = Instance.new("Frame")

        underline.Size = UDim2.new(0, 56, 0, 4)

        underline.Position = UDim2.new(0.5, -28, 1, -5)

        underline.BackgroundColor3 = Color3.fromRGB(29, 155, 240)

        underline.BorderSizePixel = 0

        underline.Visible = active

        underline.Parent = btn

        local uc = Instance.new("UICorner")

        uc.CornerRadius = UDim.new(1, 0)

        uc.Parent = underline

        return btn, underline

    end

    local tabForYou, ulForYou = makeTab("For you", 0, 0.5, true)

    local tabFollowing, ulFollowing = makeTab("Following", 0.5, 0.5, false)

    local activeTab = "forYou"

    local function setTab(which)

        activeTab = which

        local isFY = (which == "forYou")

        tabForYou.TextColor3 = isFY and Color3.fromRGB(231, 233, 234) or Color3.fromRGB(113, 118, 123)

        tabForYou.Font = isFY and Enum.Font.GothamBold or Enum.Font.GothamMedium

        tabFollowing.TextColor3 = (not isFY) and Color3.fromRGB(231, 233, 234) or Color3.fromRGB(113, 118, 123)

        tabFollowing.Font = (not isFY) and Enum.Font.GothamBold or Enum.Font.GothamMedium

        ulForYou.Visible = isFY

        ulFollowing.Visible = not isFY

    end

    tabForYou.MouseButton1Click:Connect(function() setTab("forYou") end)

    tabFollowing.MouseButton1Click:Connect(function() setTab("following") end)

    -- Pinned compose bar at the bottom (x.com mobile style)

    local composeBar = Instance.new("Frame")

    composeBar.Name = "ComposeBar"

    composeBar.Size = UDim2.new(1, 0, 0, 54)

    composeBar.Position = UDim2.new(0, 0, 1, -54)

    composeBar.BackgroundColor3 = Color3.fromRGB(0, 0, 0)

    composeBar.BorderSizePixel = 0

    composeBar.Parent = tweetScreen

    do

        local cbC = Instance.new("UICorner")

        cbC.CornerRadius = UDim.new(0, SCREEN_RADIUS)

        cbC.Parent = composeBar

    end

    local cbDivider = Instance.new("Frame")

    cbDivider.Size = UDim2.new(1, 0, 0, 1)

    cbDivider.BackgroundColor3 = Color3.fromRGB(47, 51, 54)

    cbDivider.BorderSizePixel = 0

    cbDivider.Parent = composeBar

    local tweetTextBox = Instance.new("TextBox")

    tweetTextBox.Name = "TweetTextBox"

    tweetTextBox.Size = UDim2.new(1, -86, 0, 34)

    tweetTextBox.Position = UDim2.new(0, 10, 0, 10)

    tweetTextBox.BackgroundColor3 = Color3.fromRGB(22, 24, 28)

    tweetTextBox.PlaceholderText = "What's happening?"

    tweetTextBox.Text = ""

    tweetTextBox.TextColor3 = Color3.fromRGB(231, 233, 234)

    tweetTextBox.PlaceholderColor3 = Color3.fromRGB(113, 118, 123)

    tweetTextBox.Font = Enum.Font.Gotham

    tweetTextBox.TextSize = 13

    tweetTextBox.TextXAlignment = Enum.TextXAlignment.Left

    tweetTextBox.BorderSizePixel = 0

    tweetTextBox.ClearTextOnFocus = false

    tweetTextBox.Parent = composeBar

    local ttCorner = Instance.new("UICorner")

    ttCorner.CornerRadius = UDim.new(1, 0)

    ttCorner.Parent = tweetTextBox

    local ttPad = Instance.new("UIPadding")

    ttPad.PaddingLeft = UDim.new(0, 14)

    ttPad.PaddingRight = UDim.new(0, 14)

    ttPad.Parent = tweetTextBox

    local tweetBtn = Instance.new("TextButton")

    tweetBtn.Size = UDim2.new(0, 66, 0, 34)

    tweetBtn.Position = UDim2.new(1, -76, 0, 10)

    tweetBtn.BackgroundColor3 = Color3.fromRGB(29, 155, 240)

    tweetBtn.Text = "Post"

    tweetBtn.TextColor3 = Color3.fromRGB(255, 255, 255)

    tweetBtn.Font = Enum.Font.GothamBold

    tweetBtn.TextSize = 13

    tweetBtn.BorderSizePixel = 0

    tweetBtn.AutoButtonColor = false

    tweetBtn.Parent = composeBar

    local twBtnCorner = Instance.new("UICorner")

    twBtnCorner.CornerRadius = UDim.new(1, 0)

    twBtnCorner.Parent = tweetBtn

    -- Char count sits floating above the post button as a thin overlay so

    -- it doesn't eat vertical space on the small phone canvas.

    local charCount = Instance.new("TextLabel")

    charCount.Size = UDim2.new(0, 70, 0, 14)

    charCount.Position = UDim2.new(1, -150, 0, 2)

    charCount.BackgroundTransparency = 1

    charCount.Text = "0/280"

    charCount.TextColor3 = Color3.fromRGB(113, 118, 123)

    charCount.TextXAlignment = Enum.TextXAlignment.Right

    charCount.Font = Enum.Font.Gotham

    charCount.TextSize = 10

    charCount.Parent = composeBar

    -- Feed: occupies the area between tabs and compose bar.

    local tweetScroll = Instance.new("ScrollingFrame")

    tweetScroll.Name = "TweetScroll"

    tweetScroll.Size = UDim2.new(1, 0, 1, -(44 + 38 + 54))

    tweetScroll.Position = UDim2.new(0, 0, 0, 44 + 38)

    tweetScroll.BackgroundColor3 = Color3.fromRGB(0, 0, 0)

    tweetScroll.BorderSizePixel = 0

    tweetScroll.ScrollBarThickness = 2

    tweetScroll.ScrollBarImageColor3 = Color3.fromRGB(47, 51, 54)

    tweetScroll.ScrollingDirection = Enum.ScrollingDirection.Y

    tweetScroll.CanvasSize = UDim2.new(0, 0, 0, 0)

    tweetScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y

    tweetScroll.Parent = tweetScreen

    local twLayout = Instance.new("UIListLayout")

    twLayout.SortOrder = Enum.SortOrder.LayoutOrder

    twLayout.Padding = UDim.new(0, 0) -- rows draw their own divider

    twLayout.Parent = tweetScroll

    tweetUI.screen = tweetScreen

    tweetUI.back = twBack

    tweetUI.scroll = tweetScroll

    tweetUI.textBox = tweetTextBox

    tweetUI.postBtn = tweetBtn

    tweetUI.charCount = charCount

    tweetUI.activeTabRef = function() return activeTab end

end

-- Backwards-compatible aliases so the rest of the script (handlers, navigation,

-- updateTweets) keeps reading the names it always did.

local tweetScreen = tweetUI.screen

local twBack = tweetUI.back

local tweetScroll = tweetUI.scroll

local tweetTextBox = tweetUI.textBox

local tweetBtn = tweetUI.postBtn

local charCount = tweetUI.charCount

local musicScreen, muBack

-- ============ MUSIC APP (Premium) ============

do

-- Color palette

local MU_BG = Color3.fromRGB(12, 10, 18)

local MU_CARD = Color3.fromRGB(22, 18, 30)

local MU_CARD_LIGHT = Color3.fromRGB(32, 26, 44)

local MU_ACCENT = Color3.fromRGB(255, 100, 180)

local MU_ACCENT2 = Color3.fromRGB(120, 80, 255)

local MU_TEXT = Color3.fromRGB(240, 235, 250)

local MU_TEXT_DIM = Color3.fromRGB(140, 130, 160)

local MU_GREEN = Color3.fromRGB(80, 255, 120)

local MU_RED = Color3.fromRGB(255, 80, 80)

-- Track definitions

local TRACKS = {
    -- Mirrors the BackgroundMusic playlist; the manager (_G.bloxfunMusic) owns
    -- actual playback, the phone app just displays + controls it.
    {name = "Quiet Ambition", soundName = "QuietAmbition", artist = "Ambient",   color = Color3.fromRGB(170, 175, 190)},
    {name = "Skyline",        soundName = "Skyline",       artist = "Cinematic", color = Color3.fromRGB(130, 150, 200)},
}

musicScreen = Instance.new("Frame")

musicScreen.Name = "MusicScreen"

musicScreen.Size = UDim2.new(1, 0, 1, 0)

musicScreen.BackgroundColor3 = MU_BG

musicScreen.BorderSizePixel = 0

musicScreen.Visible = false

musicScreen.Parent = contentArea

do

    local mucr = Instance.new("UICorner")

    mucr.CornerRadius = UDim.new(0, SCREEN_RADIUS)

    mucr.Parent = musicScreen

end

-- Subtle gradient overlay

local muGrad = Instance.new("UIGradient")

muGrad.Color = ColorSequence.new({

    ColorSequenceKeypoint.new(0, Color3.fromRGB(30, 15, 45)),

    ColorSequenceKeypoint.new(0.5, MU_BG),

    ColorSequenceKeypoint.new(1, Color3.fromRGB(10, 8, 16)),

})

muGrad.Rotation = 180

muGrad.Parent = musicScreen

-- ===== HEADER BAR =====

local headerBar = Instance.new("Frame")

headerBar.Size = UDim2.new(1, 0, 0, 36)

headerBar.Position = UDim2.new(0, 0, 0, 0)

headerBar.BackgroundTransparency = 1

headerBar.Parent = musicScreen

muBack = Instance.new("TextButton")

muBack.Size = UDim2.new(0, 28, 0, 28)

muBack.Position = UDim2.new(0, 8, 0, 4)

muBack.BackgroundColor3 = MU_CARD_LIGHT

muBack.BackgroundTransparency = 0.3

muBack.Text = "‹"

muBack.TextColor3 = MU_TEXT

muBack.Font = Enum.Font.GothamBold

muBack.TextSize = 18

muBack.BorderSizePixel = 0

muBack.Parent = headerBar

do

    local c = Instance.new("UICorner")

    c.CornerRadius = UDim.new(0, 8)

    c.Parent = muBack

end

local muTitle = Instance.new("TextLabel")

muTitle.Size = UDim2.new(1, -80, 0, 36)

muTitle.Position = UDim2.new(0, 40, 0, 0)

muTitle.BackgroundTransparency = 1

muTitle.Text = "Music"

muTitle.TextColor3 = MU_TEXT

muTitle.Font = Enum.Font.GothamBold

muTitle.TextSize = 18

muTitle.TextXAlignment = Enum.TextXAlignment.Center

muTitle.Parent = headerBar

-- ===== ALBUM ART / VISUALIZER AREA =====

local albumFrame = Instance.new("Frame")

albumFrame.Size = UDim2.new(0.7, 0, 0, 0)

albumFrame.Position = UDim2.new(0.15, 0, 0, 44)

albumFrame.BackgroundColor3 = MU_CARD

albumFrame.BorderSizePixel = 0

albumFrame.Parent = musicScreen

do

    local c = Instance.new("UICorner")

    c.CornerRadius = UDim.new(0, 16)

    c.Parent = albumFrame

end

-- Aspect ratio constraint (square)

local albumAR = Instance.new("UIAspectRatioConstraint")

albumAR.AspectRatio = 1

albumAR.Parent = albumFrame

-- Gradient on album art

local albumGrad = Instance.new("UIGradient")

albumGrad.Color = ColorSequence.new({

    ColorSequenceKeypoint.new(0, Color3.fromRGB(60, 20, 80)),

    ColorSequenceKeypoint.new(0.5, Color3.fromRGB(30, 10, 50)),

    ColorSequenceKeypoint.new(1, Color3.fromRGB(15, 5, 25)),

})

albumGrad.Rotation = 135

albumGrad.Parent = albumFrame

-- Music note icon in center of album art

local noteIcon = Instance.new("TextLabel")

noteIcon.Size = UDim2.new(0, 40, 0, 40)

noteIcon.Position = UDim2.new(0.5, -20, 0.5, -20)

noteIcon.BackgroundTransparency = 1

noteIcon.Text = "♪"

noteIcon.TextColor3 = MU_ACCENT

noteIcon.Font = Enum.Font.GothamBold

noteIcon.TextSize = 36

noteIcon.Parent = albumFrame

-- Animated visualizer bars

local visualizerFrame = Instance.new("Frame")

visualizerFrame.Size = UDim2.new(0.8, 0, 0, 30)

visualizerFrame.Position = UDim2.new(0.1, 0, 1, -38)

visualizerFrame.BackgroundTransparency = 1

visualizerFrame.Parent = albumFrame

local visBars = {}

for i = 1, 16 do

    local bar = Instance.new("Frame")

    bar.Size = UDim2.new(1/16 - 0.01, 0, 0, 4)

    bar.Position = UDim2.new((i-1)/16 + 0.005, 0, 1, -4)

    bar.AnchorPoint = Vector2.new(0, 1)

    bar.BackgroundColor3 = MU_ACCENT

    bar.BorderSizePixel = 0

    bar.Parent = visualizerFrame

    local bc = Instance.new("UICorner")

    bc.CornerRadius = UDim.new(0, 2)

    bc.Parent = bar

    visBars[i] = bar

end

-- ===== NOW PLAYING INFO =====

local npFrame = Instance.new("Frame")

npFrame.Size = UDim2.new(1, -24, 0, 50)

npFrame.Position = UDim2.new(0, 12, 0, 0)

npFrame.BackgroundTransparency = 1

npFrame.Parent = musicScreen

-- We'll reposition this after albumFrame is laid out

local npTrackLabel = Instance.new("TextLabel")

npTrackLabel.Name = "TrackLabel"

npTrackLabel.Size = UDim2.new(1, 0, 0, 24)

npTrackLabel.Position = UDim2.new(0, 0, 0, 0)

npTrackLabel.BackgroundTransparency = 1

npTrackLabel.Text = "—"

npTrackLabel.TextColor3 = MU_TEXT

npTrackLabel.Font = Enum.Font.GothamBold

npTrackLabel.TextSize = 20

npTrackLabel.TextXAlignment = Enum.TextXAlignment.Center

npTrackLabel.Parent = npFrame

local npArtistLabel = Instance.new("TextLabel")

npArtistLabel.Name = "ArtistLabel"

npArtistLabel.Size = UDim2.new(1, 0, 0, 18)

npArtistLabel.Position = UDim2.new(0, 0, 0, 24)

npArtistLabel.BackgroundTransparency = 1

npArtistLabel.Text = "Ambient"

npArtistLabel.TextColor3 = MU_TEXT_DIM

npArtistLabel.Font = Enum.Font.GothamMedium

npArtistLabel.TextSize = 13

npArtistLabel.TextXAlignment = Enum.TextXAlignment.Center

npArtistLabel.Parent = npFrame

-- ===== PLAYBACK CONTROLS =====

local controlsFrame = Instance.new("Frame")

controlsFrame.Size = UDim2.new(1, 0, 0, 44)

controlsFrame.Position = UDim2.new(0, 0, 0, 0)

controlsFrame.BackgroundTransparency = 1

controlsFrame.Parent = musicScreen

-- Previous button

local prevBtn = Instance.new("TextButton")

prevBtn.Size = UDim2.new(0, 40, 0, 40)

prevBtn.Position = UDim2.new(0.2, -20, 0, 2)

prevBtn.BackgroundTransparency = 1

prevBtn.Text = "⏮"

prevBtn.TextColor3 = MU_TEXT_DIM

prevBtn.Font = Enum.Font.GothamMedium

prevBtn.TextSize = 20

prevBtn.Parent = controlsFrame

-- Play/Pause button

local playBtn = Instance.new("TextButton")

playBtn.Name = "PlayBtn"

playBtn.Size = UDim2.new(0, 48, 0, 48)

playBtn.Position = UDim2.new(0.5, -24, 0, -2)

playBtn.BackgroundColor3 = MU_ACCENT

playBtn.Text = "⏸"

playBtn.TextColor3 = Color3.fromRGB(255, 255, 255)

playBtn.Font = Enum.Font.GothamBold

playBtn.TextSize = 22

playBtn.BorderSizePixel = 0

playBtn.Parent = controlsFrame

do

    local c = Instance.new("UICorner")

    c.CornerRadius = UDim.new(1, 0)

    c.Parent = playBtn

end

-- Next button

local nextBtn = Instance.new("TextButton")

nextBtn.Size = UDim2.new(0, 40, 0, 40)

nextBtn.Position = UDim2.new(0.8, -20, 0, 2)

nextBtn.BackgroundTransparency = 1

nextBtn.Text = "⏭"

nextBtn.TextColor3 = MU_TEXT_DIM

nextBtn.Font = Enum.Font.GothamMedium

nextBtn.TextSize = 20

nextBtn.Parent = controlsFrame

-- ===== VOLUME SLIDER =====

local volFrame = Instance.new("Frame")

volFrame.Size = UDim2.new(1, -40, 0, 28)

volFrame.Position = UDim2.new(0, 20, 0, 0)

volFrame.BackgroundTransparency = 1

volFrame.Parent = musicScreen

local volIcon = Instance.new("TextLabel")

volIcon.Size = UDim2.new(0, 20, 0, 20)

volIcon.Position = UDim2.new(0, 0, 0, 4)

volIcon.BackgroundTransparency = 1

volIcon.Text = ""; do local im = Instance.new("ImageLabel"); im.Name = "Glyph"; im.BackgroundTransparency = 1; im.Size = UDim2.fromScale(1, 1); im.ScaleType = Enum.ScaleType.Fit; im.Image = "rbxassetid://127169599146295"; im.ImageColor3 = Color3.fromRGB(235, 235, 240); im.Parent = volIcon end -- drawn glyph, no emoji

volIcon.TextSize = 14

volIcon.Parent = volFrame

local volSliderBg = Instance.new("Frame")

volSliderBg.Size = UDim2.new(1, -50, 0, 6)

volSliderBg.Position = UDim2.new(0, 28, 0, 11)

volSliderBg.BackgroundColor3 = MU_CARD_LIGHT

volSliderBg.BorderSizePixel = 0

volSliderBg.Parent = volFrame

do

    local c = Instance.new("UICorner")

    c.CornerRadius = UDim.new(0, 3)

    c.Parent = volSliderBg

end

local volFill = Instance.new("Frame")

volFill.Name = "VolFill"

volFill.Size = UDim2.new(0.5, 0, 1, 0)

volFill.Position = UDim2.new(0, 0, 0, 0)

volFill.BackgroundColor3 = MU_ACCENT

volFill.BorderSizePixel = 0

volFill.Parent = volSliderBg

do

    local c = Instance.new("UICorner")

    c.CornerRadius = UDim.new(0, 3)

    c.Parent = volFill

end

local volKnob = Instance.new("Frame")

volKnob.Name = "VolKnob"

volKnob.Size = UDim2.new(0, 14, 0, 14)

volKnob.Position = UDim2.new(0.5, -7, 0.5, -7)

volKnob.BackgroundColor3 = Color3.fromRGB(255, 255, 255)

volKnob.BorderSizePixel = 0

volKnob.Parent = volSliderBg

do

    local c = Instance.new("UICorner")

    c.CornerRadius = UDim.new(1, 0)

    c.Parent = volKnob

end

-- ===== MUTE BUTTON =====

local muteBtn = Instance.new("TextButton")

muteBtn.Name = "MuteBtn"

muteBtn.Size = UDim2.new(1, -24, 0, 32)

muteBtn.Position = UDim2.new(0, 12, 0, 0)

muteBtn.BackgroundColor3 = MU_CARD_LIGHT

muteBtn.BorderSizePixel = 0

muteBtn.Text = "Mute"

muteBtn.TextColor3 = MU_TEXT_DIM

muteBtn.Font = Enum.Font.GothamMedium

muteBtn.TextSize = 12

muteBtn.Parent = musicScreen

do

    local c = Instance.new("UICorner")

    c.CornerRadius = UDim.new(0, 10)

    c.Parent = muteBtn

end

-- ===== TRACK LIST =====

local listHeader = Instance.new("TextLabel")

listHeader.Size = UDim2.new(1, -24, 0, 20)

listHeader.Position = UDim2.new(0, 12, 0, 0)

listHeader.BackgroundTransparency = 1

listHeader.Text = "UP NEXT"

listHeader.TextColor3 = MU_TEXT_DIM

listHeader.Font = Enum.Font.GothamBold

listHeader.TextSize = 11

listHeader.TextXAlignment = Enum.TextXAlignment.Left

listHeader.Parent = musicScreen

local trackListFrame = Instance.new("Frame")

trackListFrame.Size = UDim2.new(1, -16, 0, #TRACKS * 56)

trackListFrame.Position = UDim2.new(0, 8, 0, 0)

trackListFrame.BackgroundTransparency = 1

trackListFrame.Parent = musicScreen

local trackButtons = {}

for idx, track in ipairs(TRACKS) do

    local row = Instance.new("TextButton")

    row.Name = "TrackRow_" .. idx

    row.Size = UDim2.new(1, 0, 0, 50)

    row.Position = UDim2.new(0, 0, 0, (idx-1) * 56)

    row.BackgroundColor3 = MU_CARD

    row.BorderSizePixel = 0

    row.Text = ""

    row.AutoButtonColor = false

    row.Parent = trackListFrame

    do

        local c = Instance.new("UICorner")

        c.CornerRadius = UDim.new(0, 12)

        c.Parent = row

    end

    -- Color accent dot

    local dot = Instance.new("Frame")

    dot.Size = UDim2.new(0, 4, 0, 24)

    dot.Position = UDim2.new(0, 10, 0.5, -12)

    dot.BackgroundColor3 = track.color

    dot.BorderSizePixel = 0

    dot.Parent = row

    do

        local c = Instance.new("UICorner")

        c.CornerRadius = UDim.new(0, 2)

        c.Parent = dot

    end

    local tName = Instance.new("TextLabel")

    tName.Size = UDim2.new(1, -60, 0, 20)

    tName.Position = UDim2.new(0, 22, 0, 8)

    tName.BackgroundTransparency = 1

    tName.Text = track.name

    tName.TextColor3 = MU_TEXT

    tName.Font = Enum.Font.GothamBold

    tName.TextSize = 14

    tName.TextXAlignment = Enum.TextXAlignment.Left

    tName.Parent = row

    local tArtist = Instance.new("TextLabel")

    tArtist.Size = UDim2.new(1, -60, 0, 16)

    tArtist.Position = UDim2.new(0, 22, 0, 28)

    tArtist.BackgroundTransparency = 1

    tArtist.Text = track.artist

    tArtist.TextColor3 = MU_TEXT_DIM

    tArtist.Font = Enum.Font.Gotham

    tArtist.TextSize = 11

    tArtist.TextXAlignment = Enum.TextXAlignment.Left

    tArtist.Parent = row

    -- Playing indicator (hidden by default)

    local playingIcon = Instance.new("TextLabel")

    playingIcon.Name = "PlayingIcon"

    playingIcon.Size = UDim2.new(0, 20, 0, 20)

    playingIcon.Position = UDim2.new(1, -28, 0.5, -10)

    playingIcon.BackgroundTransparency = 1

    playingIcon.Text = "♫"

    playingIcon.TextColor3 = track.color

    playingIcon.Font = Enum.Font.GothamBold

    playingIcon.TextSize = 16

    playingIcon.Visible = false

    playingIcon.Parent = row

    trackButtons[idx] = {row = row, playingIcon = playingIcon, name = tName}

end

-- ===== LAYOUT: Position elements vertically =====

-- We need to position things after creation since some use relative sizing

-- Album art: y=44, height = 70% of width

-- We'll use a fixed layout since the phone width is known at runtime

local function layoutMusicApp()
    -- fixed layout in design units (AbsoluteSize is screen pixels and ignores the phone's UIScale)
    albumFrame.AnchorPoint = Vector2.new(0.5, 0)
    albumFrame.Size = UDim2.new(0, 136, 0, 136)
    albumFrame.Position = UDim2.new(0.5, 0, 0, 44)
    npFrame.Position = UDim2.new(0, 12, 0, 190)
    controlsFrame.Position = UDim2.new(0, 0, 0, 240)
    volFrame.Position = UDim2.new(0, 20, 0, 306)
    muteBtn.Position = UDim2.new(0, 12, 0, 340)
    listHeader.Position = UDim2.new(0, 14, 0, 378)
    trackListFrame.Position = UDim2.new(0, 8, 0, 398)
end

-- Run layout once the screen is visible

musicScreen:GetPropertyChangedSignal("Visible"):Connect(function()

    if musicScreen.Visible then

        task.defer(layoutMusicApp)

    end

end)

-- ===== MUSIC STATE & LOGIC =====

local currentTrackIndex = 1

local isMusicPlaying = true

local isMusicMuted = false

local currentVolume = 0.5

local function getSound(trackIndex)

    local t = TRACKS[trackIndex]

    if not t then return nil end

    return workspace:FindFirstChild(t.soundName)

end

local function stopAllSounds()
    -- No-op: the BackgroundMusic manager (_G.bloxfunMusic) owns playback and
    -- crossfades between tracks. The phone must not hard-stop those Sounds.
end

local function updateUI()

    local track = TRACKS[currentTrackIndex]

    if not track then return end

    -- Update now playing info

    npTrackLabel.Text = track.name

    npTrackLabel.TextColor3 = track.color

    npArtistLabel.Text = track.artist

    noteIcon.TextColor3 = track.color

    -- Update play/pause button

    if isMusicMuted then

        playBtn.Text = "▶"

        playBtn.BackgroundColor3 = MU_CARD_LIGHT

    elseif isMusicPlaying then

        playBtn.Text = "⏸"

        playBtn.BackgroundColor3 = track.color

    else

        playBtn.Text = "▶"

        playBtn.BackgroundColor3 = track.color

    end

    -- Update mute button

    if isMusicMuted then

        muteBtn.Text = "Unmute"

        muteBtn.BackgroundColor3 = MU_RED

        muteBtn.TextColor3 = Color3.fromRGB(255, 255, 255)

    else

        muteBtn.Text = "Mute"

        muteBtn.BackgroundColor3 = MU_CARD_LIGHT

        muteBtn.TextColor3 = MU_TEXT_DIM

    end

    -- Update volume slider

    volFill.Size = UDim2.new(currentVolume, 0, 1, 0)

    volKnob.Position = UDim2.new(currentVolume, -7, 0.5, -7)

    -- Update track list indicators

    for idx, btn in ipairs(trackButtons) do

        local isActive = (idx == currentTrackIndex)

        btn.playingIcon.Visible = isActive and isMusicPlaying and not isMusicMuted

        if isActive then

            btn.row.BackgroundColor3 = MU_CARD_LIGHT

        else

            btn.row.BackgroundColor3 = MU_CARD

        end

    end

    -- Update visualizer bar colors

    for _, bar in ipairs(visBars) do

        bar.BackgroundColor3 = track.color

    end

    -- Update album gradient

    local c = track.color

    albumGrad.Color = ColorSequence.new({

        ColorSequenceKeypoint.new(0, Color3.fromRGB(

            math.min(255, math.floor(c.R * 80)),

            math.min(255, math.floor(c.G * 40)),

            math.min(255, math.floor(c.B * 80))

        )),

        ColorSequenceKeypoint.new(0.5, Color3.fromRGB(

            math.min(255, math.floor(c.R * 30)),

            math.min(255, math.floor(c.G * 15)),

            math.min(255, math.floor(c.B * 50))

        )),

        ColorSequenceKeypoint.new(1, Color3.fromRGB(15, 5, 25)),

    })

end

local function playTrack(index)

    if index < 1 or index > #TRACKS then return end

    stopAllSounds()

    currentTrackIndex = index

    -- Route playback to the BackgroundMusic manager so the phone and the
    -- background soundtrack never fight over the same Sound instances.
    local tr = TRACKS[index]
    if tr and _G.bloxfunMusic and _G.bloxfunMusic.playByName then
        _G.bloxfunMusic.playByName(tr.soundName)
        isMusicPlaying = true
    end

    updateUI()

end

local function togglePlay()

    if isMusicMuted then

        toggleMute()

        return

    end

    if _G.bloxfunMusic and _G.bloxfunMusic.toggle then
        isMusicPlaying = _G.bloxfunMusic.toggle()
    else
        isMusicPlaying = not isMusicPlaying
    end

    updateUI()

end

local function toggleMute()

    isMusicMuted = not isMusicMuted

    for _, t in ipairs(TRACKS) do

        local s = workspace:FindFirstChild(t.soundName)

        if s and s:IsA("Sound") then

            if isMusicMuted then

                s.Volume = 0

            else

                s.Volume = currentVolume

            end

        end

    end

    updateUI()

end

local function setVolume(vol)

    currentVolume = math.clamp(vol, 0, 1)

    if not isMusicMuted then

        for _, t in ipairs(TRACKS) do

            local s = workspace:FindFirstChild(t.soundName)

            if s and s:IsA("Sound") then

                s.Volume = currentVolume

            end

        end

    end

    updateUI()

end

-- ===== EVENT CONNECTIONS =====

playBtn.MouseButton1Click:Connect(togglePlay)

muteBtn.MouseButton1Click:Connect(toggleMute)

prevBtn.MouseButton1Click:Connect(function()

    local idx = currentTrackIndex - 1

    if idx < 1 then idx = #TRACKS end

    playTrack(idx)

end)

nextBtn.MouseButton1Click:Connect(function()

    local idx = currentTrackIndex + 1

    if idx > #TRACKS then idx = 1 end

    playTrack(idx)

end)

for idx, btn in ipairs(trackButtons) do

    local capturedIdx = idx

    btn.row.MouseButton1Click:Connect(function()

        playTrack(capturedIdx)

    end)

end

-- Volume slider drag

local volDragging = false

volSliderBg.InputBegan:Connect(function(input)

    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then

        volDragging = true

        local relX = (input.Position.X - volSliderBg.AbsolutePosition.X) / volSliderBg.AbsoluteSize.X

        setVolume(relX)

    end

end)

volSliderBg.InputEnded:Connect(function(input)

    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then

        volDragging = false

    end

end)

local UserInputService = game:GetService("UserInputService")

UserInputService.InputChanged:Connect(function(input)

    if volDragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then

        local relX = (input.Position.X - volSliderBg.AbsolutePosition.X) / volSliderBg.AbsoluteSize.X

        setVolume(relX)

    end

end)

-- ===== VISUALIZER ANIMATION =====

task.spawn(function()

    local seed = 0

    while true do

        task.wait(0.1)

        if isMusicPlaying and not isMusicMuted then

            seed = seed + 1

            for i, bar in ipairs(visBars) do

                local h = 4 + math.sin(seed * 0.5 + i * 0.8) * 8 + math.sin(seed * 0.3 + i * 1.2) * 6

                h = math.max(4, math.min(28, h))

                bar.Size = UDim2.new(1/16 - 0.01, 0, 0, h)

                bar.Position = UDim2.new((i-1)/16 + 0.005, 0, 1, -4)

                bar.AnchorPoint = Vector2.new(0, 1)

            end

        else

            for i, bar in ipairs(visBars) do

                bar.Size = UDim2.new(1/16 - 0.01, 0, 0, 4)

            end

        end

    end

end)

-- Initialize: play the first track on join

if #TRACKS > 0 then
    -- playTrack(1)   -- off 2026-10-19 (user): no music in your ears on join; press play in the Music app
else
    updateUI()
end

-- ============ MUSIC 2 (2026-10-17): restyle of the music app in the home-screen language ============
-- Same instances and handlers; this pass only re-lays and re-dresses them (glyph images instead of emoji).
task.defer(function()
local __ok, __err = pcall(function()
    local BS = "rbxasset://fonts/families/BuilderSans.json"
    local G = { play = "rbxassetid://110483605475236", pause = "rbxassetid://90291682480763", nxt = "rbxassetid://93024004072455",
        prev = "rbxassetid://103543851410007", vol = "rbxassetid://127169599146295", note = "rbxassetid://85151903787868", back = "rbxassetid://121341611017819" }
    local ms = musicScreen
    if not ms then return end
    local WHITE = Color3.fromRGB(240, 243, 250)
    local DIM = Color3.fromRGB(160, 170, 190)
    local function new(class, props, parent)
        local o = Instance.new(class)
        for k, v in pairs(props) do o[k] = v end
        o.Parent = parent
        return o
    end
    local function corner(o, r)
        local c = o:FindFirstChildOfClass("UICorner") or new("UICorner", {}, o)
        c.CornerRadius = UDim.new(0, r)
    end
    local function glyph(btn, img, size, color)
        btn.TextTransparency = 1
        local g = btn:FindFirstChild("Glyph") or new("ImageLabel", { Name = "Glyph", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), ZIndex = btn.ZIndex + 1 }, btn)
        g.Image = img; g.Size = UDim2.new(0, size, 0, size); g.ImageColor3 = color or WHITE
        return g
    end
    -- background
    ms.BackgroundColor3 = Color3.new(1, 1, 1); ms.BackgroundTransparency = 0
    for _, g in ipairs(ms:GetChildren()) do if g:IsA("UIGradient") then g:Destroy() end end
    new("UIGradient", { Rotation = 90, Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(46, 26, 40)), ColorSequenceKeypoint.new(0.4, Color3.fromRGB(18, 16, 26)), ColorSequenceKeypoint.new(1, Color3.fromRGB(7, 8, 12)) }) }, ms)
    -- every label in the app on Builder Sans
    for _, d in ipairs(ms:GetDescendants()) do
        if d:IsA("TextLabel") or d:IsA("TextButton") then
            local w = d.FontFace.Weight
            d.FontFace = Font.new(BS, (w.Value >= Enum.FontWeight.Bold.Value) and Enum.FontWeight.Bold or Enum.FontWeight.Medium)
        end
    end
    local header, art, info, transport, volRow, list = headerBar, albumFrame, npFrame, controlsFrame, volFrame, trackListFrame
    if header then
        for _, b in ipairs(header:GetChildren()) do
            if b:IsA("TextButton") then b.BackgroundTransparency = 0.88; b.BackgroundColor3 = Color3.new(1, 1, 1); corner(b, 14); glyph(b, G.back, 12) end
            if b:IsA("TextLabel") then b.FontFace = Font.new(BS, Enum.FontWeight.Bold); b.TextSize = 15; b.TextColor3 = WHITE end
        end
    end
    if art then
        art.AnchorPoint = Vector2.new(0.5, 0); art.Position = UDim2.new(0.5, 0, 0, 44); art.Size = UDim2.new(0, 136, 0, 136)
        art.BackgroundColor3 = Color3.new(1, 1, 1); art.BackgroundTransparency = 0
        corner(art, 20)
        for _, g in ipairs(art:GetChildren()) do if g:IsA("UIGradient") or g:IsA("UIStroke") then g:Destroy() end end
        new("UIGradient", { Rotation = 135, Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(250, 92, 120)), ColorSequenceKeypoint.new(0.55, Color3.fromRGB(150, 50, 140)), ColorSequenceKeypoint.new(1, Color3.fromRGB(40, 30, 90)) }) }, art)
        new("UIStroke", { Color = Color3.new(1, 1, 1), Transparency = 0.85, Thickness = 1 }, art)
        for _, c in ipairs(art:GetChildren()) do
            if c:IsA("TextLabel") then
                c.TextTransparency = 1
                new("ImageLabel", { BackgroundTransparency = 1, Image = G.note, ImageTransparency = 0.08, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.42, 0), Size = UDim2.new(0, 46, 0, 46), ZIndex = c.ZIndex }, art)
            elseif c:IsA("Frame") then   -- visualiser bars: soft white
                for _, bar in ipairs(c:GetChildren()) do if bar:IsA("Frame") then bar.BackgroundColor3 = Color3.new(1, 1, 1); bar.BackgroundTransparency = 0.35 end end
            end
        end
    end
    if info then
        info.Position = UDim2.new(0, 12, 0, 190); info.Size = UDim2.new(1, -24, 0, 44)
        local t, ar = info:FindFirstChild("TrackLabel"), info:FindFirstChild("ArtistLabel")
        if t then t.FontFace = Font.new(BS, Enum.FontWeight.Bold); t.TextSize = 18; t.TextColor3 = WHITE end
        if ar then ar.FontFace = Font.new(BS, Enum.FontWeight.Medium); ar.TextSize = 12; ar.TextColor3 = DIM; ar.Position = UDim2.new(0, 0, 0, 24) end
    end
    if transport then
        transport.Position = UDim2.new(0, 0, 0, 240); transport.Size = UDim2.new(1, 0, 0, 52)
        for _, b in ipairs(transport:GetChildren()) do
            if b:IsA("TextButton") then
                b.AutoButtonColor = false
                if b.Name == "PlayBtn" then
                    b.Size = UDim2.new(0, 52, 0, 52); b.Position = UDim2.new(0.5, -26, 0, 0)
                    b.BackgroundColor3 = WHITE; b.BackgroundTransparency = 0; corner(b, 26)
                    for _, s in ipairs(b:GetChildren()) do if s:IsA("UIStroke") or s:IsA("UIGradient") then s:Destroy() end end
                    local g = glyph(b, G.pause, 20, Color3.fromRGB(14, 14, 20))
                    local function sync() g.Image = (b.Text:find("\u{25B6}") and G.play) or G.pause end
                    b:GetPropertyChangedSignal("Text"):Connect(sync); sync()
                else
                    b.BackgroundTransparency = 1
                    local isPrev = b.Position.X.Scale < 0.5
                    b.Position = UDim2.new(isPrev and 0.22 or 0.78, -20, 0, 6)
                    glyph(b, isPrev and G.prev or G.nxt, 22)
                end
            end
        end
    end
    if volRow then
        volRow.Position = UDim2.new(0, 20, 0, 306)
        for _, c in ipairs(volRow:GetChildren()) do
            if c:IsA("TextLabel") then c.TextTransparency = 1; new("ImageLabel", { BackgroundTransparency = 1, Image = G.vol, ImageColor3 = DIM, Size = UDim2.new(0, 14, 0, 14), Position = UDim2.new(0, 3, 0, 3), ZIndex = c.ZIndex }, c)
            elseif c:IsA("Frame") then
                c.BackgroundColor3 = Color3.new(1, 1, 1); c.BackgroundTransparency = 0.82
                local fill, knob = c:FindFirstChild("VolFill"), c:FindFirstChild("VolKnob")
                if fill then fill.BackgroundColor3 = WHITE; fill.BackgroundTransparency = 0; for _, g in ipairs(fill:GetChildren()) do if g:IsA("UIGradient") then g:Destroy() end end end
                if knob then knob.BackgroundColor3 = WHITE; for _, g in ipairs(knob:GetChildren()) do if g:IsA("UIGradient") then g:Destroy() end end end
            end
        end
    end
    local mute = ms:FindFirstChild("MuteBtn")
    if mute then
        mute.Position = UDim2.new(0, 12, 0, 340); mute.Size = UDim2.new(1, -24, 0, 30)
        mute.BackgroundColor3 = Color3.new(1, 1, 1); mute.BackgroundTransparency = 0.9; corner(mute, 15)
        mute.TextColor3 = WHITE; mute.FontFace = Font.new(BS, Enum.FontWeight.SemiBold); mute.TextSize = 12
        for _, g in ipairs(mute:GetChildren()) do if g:IsA("UIGradient") then g:Destroy() end end
    end
    for _, c in ipairs(ms:GetChildren()) do
        if c:IsA("TextLabel") and c.Text == "UP NEXT" then
            c.Position = UDim2.new(0, 14, 0, 378); c.FontFace = Font.new(BS, Enum.FontWeight.Bold); c.TextSize = 11; c.TextColor3 = DIM
        end
    end
    if list then
        list.Position = UDim2.new(0, 8, 0, 398); list.Size = UDim2.new(1, -16, 0, 100)
        for _, row in ipairs(list:GetChildren()) do
            if row:IsA("TextButton") then
                row.Size = UDim2.new(1, 0, 0, 44)
                row.Position = UDim2.new(0, 0, 0, row.Name == "TrackRow_1" and 0 or 50)
                row.BackgroundColor3 = Color3.new(1, 1, 1); row.BackgroundTransparency = 0.93; corner(row, 12)
                for _, g in ipairs(row:GetChildren()) do
                    if g:IsA("UIGradient") then g:Destroy() end
                    if g.Name == "PlayingIcon" and g:IsA("TextLabel") then
                        g.TextTransparency = 1
                        new("ImageLabel", { BackgroundTransparency = 1, Image = G.note, ImageColor3 = Color3.fromRGB(250, 110, 140), Size = UDim2.new(0, 12, 0, 12), Position = UDim2.new(0.5, -6, 0.5, -6), ZIndex = g.ZIndex }, g)
                    end
                    if g:IsA("Frame") and g.Size.X.Offset == 4 then g.BackgroundColor3 = Color3.fromRGB(250, 110, 140) end
                    if g:IsA("TextLabel") and g.Name ~= "PlayingIcon" then g.Position = UDim2.new(0, 22, 0, g.Position.Y.Offset - 3) end
                end
            end
        end
    end
end) if not __ok then warn('[Music2] ' .. tostring(__err)) end
end)

end

-- ============ BLOX.FUN APP (mobile compact) ============

local bloxfunScreen, bfRefreshList, bfShowDetail, bfBackInner

do

    local function _bfInit()

    local BG_DARK_AX = Color3.fromRGB(11, 15, 20)

    local BG_PANEL_AX = Color3.fromRGB(17, 22, 28)

    local STROKE_BRIGHT_AX = Color3.fromRGB(45, 60, 50)

    local ACCENT_LIME_AX = Color3.fromRGB(182, 245, 105)

    local ACCENT_TEAL_AX = Color3.fromRGB(91, 233, 210)

    local TEXT_DIM_AX = Color3.fromRGB(155, 168, 180)

    local TEXT_FAINT_AX = Color3.fromRGB(95, 110, 120)

    local COL_RED_AX = Color3.fromRGB(255, 90, 110)

    bloxfunScreen = Instance.new("Frame")

    bloxfunScreen.Name = "BloxFunScreen"

    bloxfunScreen.Size = UDim2.new(1, 0, 1, 0)

    bloxfunScreen.BackgroundColor3 = BG_DARK_AX

    bloxfunScreen.BorderSizePixel = 0

    bloxfunScreen.Visible = false

    bloxfunScreen.Parent = contentArea

    local bfsc = Instance.new("UICorner")

    bfsc.CornerRadius = UDim.new(0, SCREEN_RADIUS)

    bfsc.Parent = bloxfunScreen

    -- BROWSE container

    local browse = Instance.new("Frame")

    browse.Size = UDim2.new(1, 0, 1, 0)

    browse.BackgroundTransparency = 1

    browse.Parent = bloxfunScreen

    local bfBack = Instance.new("TextButton")

    bfBack.Size = UDim2.new(0, 28, 0, 28)

    bfBack.Position = UDim2.new(0, 6, 0, 6)

    bfBack.BackgroundColor3 = BG_PANEL_AX

    bfBack.Text = "<"

    bfBack.TextColor3 = ACCENT_LIME_AX

    bfBack.Font = Enum.Font.GothamBold

    bfBack.TextSize = 14

    bfBack.BorderSizePixel = 0

    bfBack.AutoButtonColor = false

    bfBack.Parent = browse

    local bfBackC = Instance.new("UICorner")

    bfBackC.CornerRadius = UDim.new(0, 8)

    bfBackC.Parent = bfBack

    local bfTitle = Instance.new("TextLabel")

    bfTitle.Size = UDim2.new(1, -120, 0, 28)

    bfTitle.Position = UDim2.new(0, 40, 0, 6)

    bfTitle.BackgroundTransparency = 1

    bfTitle.Text = "TC Terminal"

    bfTitle.TextColor3 = ACCENT_LIME_AX

    bfTitle.TextXAlignment = Enum.TextXAlignment.Left

    bfTitle.Font = Enum.Font.GothamBold

    bfTitle.TextSize = 18

    bfTitle.Parent = browse

    local livePill = Instance.new("Frame")

    livePill.Size = UDim2.new(0, 48, 0, 18)

    livePill.Position = UDim2.new(1, -54, 0, 11)

    livePill.BackgroundColor3 = BG_PANEL_AX

    livePill.BorderSizePixel = 0

    livePill.Parent = browse

    local lpC = Instance.new("UICorner")

    lpC.CornerRadius = UDim.new(0, 4)

    lpC.Parent = livePill

    local lpDot = Instance.new("Frame")

    lpDot.Size = UDim2.new(0, 6, 0, 6)

    lpDot.Position = UDim2.new(0, 6, 0.5, -3)

    lpDot.BackgroundColor3 = ACCENT_LIME_AX

    lpDot.BorderSizePixel = 0

    lpDot.Parent = livePill

    local lpDotC = Instance.new("UICorner")

    lpDotC.CornerRadius = UDim.new(1, 0)

    lpDotC.Parent = lpDot

    local lpTxt = Instance.new("TextLabel")

    lpTxt.Size = UDim2.new(1, -18, 1, 0)

    lpTxt.Position = UDim2.new(0, 18, 0, 0)

    lpTxt.BackgroundTransparency = 1

    lpTxt.Text = "LIVE"

    lpTxt.TextColor3 = ACCENT_LIME_AX

    lpTxt.Font = Enum.Font.GothamBold

    lpTxt.TextSize = 9

    lpTxt.TextXAlignment = Enum.TextXAlignment.Left

    lpTxt.Parent = livePill

    -- Tab strip

    local tabs = Instance.new("Frame")

    tabs.Size = UDim2.new(1, -12, 0, 26)

    tabs.Position = UDim2.new(0, 6, 0, 40)

    tabs.BackgroundTransparency = 1

    tabs.Parent = browse

    local tabsLayout = Instance.new("UIListLayout")

    tabsLayout.FillDirection = Enum.FillDirection.Horizontal

    tabsLayout.Padding = UDim.new(0, 4)

    tabsLayout.SortOrder = Enum.SortOrder.LayoutOrder

    tabsLayout.Parent = tabs

    local tabBtns = {}

    local currentTab = "new"

    local function setTab(name)

        currentTab = name

        for k, btn in pairs(tabBtns) do

            if k == name then

                btn.BackgroundColor3 = ACCENT_LIME_AX

                btn.TextColor3 = Color3.fromRGB(8, 14, 10)

            else

                btn.BackgroundColor3 = BG_PANEL_AX

                btn.TextColor3 = TEXT_DIM_AX

            end

        end

    end

    local function makeTab(order, key, label)

        local b = Instance.new("TextButton")

        b.Size = UDim2.new(0, 72, 1, 0)

        b.BackgroundColor3 = BG_PANEL_AX

        b.Text = label

        b.TextColor3 = TEXT_DIM_AX

        b.Font = Enum.Font.GothamBold

        b.TextSize = 11

        b.BorderSizePixel = 0

        b.AutoButtonColor = false

        b.LayoutOrder = order

        b.Parent = tabs

        local bc = Instance.new("UICorner")

        bc.CornerRadius = UDim.new(0, 6)

        bc.Parent = b

        tabBtns[key] = b

        b.MouseButton1Click:Connect(function()

            setTab(key)

            if bfRefreshList then bfRefreshList() end

        end)

        return b

    end

    makeTab(1, "new", "New")

    makeTab(2, "trend", "Trending")

    makeTab(3, "grad", "Migrated")

    -- Coin list scroll

    local coinList = Instance.new("ScrollingFrame")

    coinList.Size = UDim2.new(1, -8, 1, -74)

    coinList.Position = UDim2.new(0, 4, 0, 70)

    coinList.BackgroundTransparency = 1

    coinList.BorderSizePixel = 0

    coinList.ScrollBarThickness = 2

    coinList.ScrollBarImageColor3 = ACCENT_LIME_AX

    coinList.ScrollBarImageTransparency = 0.4

    coinList.CanvasSize = UDim2.new(0, 0, 0, 0)

    coinList.AutomaticCanvasSize = Enum.AutomaticSize.Y

    coinList.Parent = browse

    local listLayout = Instance.new("UIListLayout")

    listLayout.Padding = UDim.new(0, 4)

    listLayout.SortOrder = Enum.SortOrder.LayoutOrder

    listLayout.Parent = coinList

    local function fmtCompact(n)

        n = n or 0

        if n >= 1e9 then return string.format("%.2fB", n / 1e9) end

        if n >= 1e6 then return string.format("%.2fM", n / 1e6) end

        if n >= 1e3 then return string.format("%.2fK", n / 1e3) end

        return string.format("%.2f", n)

    end

    -- DETAIL container

    local detail = Instance.new("Frame")

    detail.Size = UDim2.new(1, 0, 1, 0)

    detail.BackgroundColor3 = BG_DARK_AX

    detail.BorderSizePixel = 0

    detail.Visible = false

    detail.Parent = bloxfunScreen

    local detC = Instance.new("UICorner")

    detC.CornerRadius = UDim.new(0, 10)

    detC.Parent = detail

    local detBack = Instance.new("TextButton")

    detBack.Size = UDim2.new(0, 28, 0, 28)

    detBack.Position = UDim2.new(0, 6, 0, 6)

    detBack.BackgroundColor3 = BG_PANEL_AX

    detBack.Text = "<"

    detBack.TextColor3 = ACCENT_LIME_AX

    detBack.Font = Enum.Font.GothamBold

    detBack.TextSize = 14

    detBack.BorderSizePixel = 0

    detBack.AutoButtonColor = false

    detBack.Parent = detail

    local dbC = Instance.new("UICorner")

    dbC.CornerRadius = UDim.new(0, 8)

    dbC.Parent = detBack

    local detTicker = Instance.new("TextLabel")

    detTicker.Size = UDim2.new(1, -80, 0, 20)

    detTicker.Position = UDim2.new(0, 40, 0, 6)

    detTicker.BackgroundTransparency = 1

    detTicker.Text = ""

    detTicker.TextColor3 = Color3.fromRGB(245, 250, 240)

    detTicker.TextXAlignment = Enum.TextXAlignment.Left

    detTicker.Font = Enum.Font.GothamBold

    detTicker.TextSize = 16

    detTicker.Parent = detail

    local detName = Instance.new("TextLabel")

    detName.Size = UDim2.new(1, -80, 0, 12)

    detName.Position = UDim2.new(0, 40, 0, 24)

    detName.BackgroundTransparency = 1

    detName.Text = ""

    detName.TextColor3 = TEXT_DIM_AX

    detName.TextXAlignment = Enum.TextXAlignment.Left

    detName.Font = Enum.Font.Gotham

    detName.TextSize = 10

    detName.TextTruncate = Enum.TextTruncate.AtEnd

    detName.Parent = detail

    -- MC card

    local mcCard = Instance.new("Frame")

    mcCard.Size = UDim2.new(1, -12, 0, 56)

    mcCard.Position = UDim2.new(0, 6, 0, 40)

    mcCard.BackgroundColor3 = BG_PANEL_AX

    mcCard.BorderSizePixel = 0

    mcCard.Parent = detail

    local mcC = Instance.new("UICorner")

    mcC.CornerRadius = UDim.new(0, 8)

    mcC.Parent = mcCard

    local mcCap = Instance.new("TextLabel")

    mcCap.Size = UDim2.new(1, -16, 0, 12)

    mcCap.Position = UDim2.new(0, 10, 0, 6)

    mcCap.BackgroundTransparency = 1

    mcCap.Text = "MARKET CAP"

    mcCap.TextColor3 = TEXT_FAINT_AX

    mcCap.TextXAlignment = Enum.TextXAlignment.Left

    mcCap.Font = Enum.Font.GothamBold

    mcCap.TextSize = 9

    mcCap.Parent = mcCard

    local mcVal = Instance.new("TextLabel")

    mcVal.Size = UDim2.new(1, -16, 0, 24)

    mcVal.Position = UDim2.new(0, 10, 0, 20)

    mcVal.BackgroundTransparency = 1

    mcVal.Text = "0"

    mcVal.TextColor3 = ACCENT_LIME_AX

    mcVal.TextXAlignment = Enum.TextXAlignment.Left

    mcVal.Font = Enum.Font.GothamBold

    mcVal.TextSize = 22

    mcVal.Parent = mcCard

    local mcSub = Instance.new("TextLabel")

    mcSub.Size = UDim2.new(1, -16, 0, 12)

    mcSub.Position = UDim2.new(0, 10, 0, 44)

    mcSub.BackgroundTransparency = 1

    mcSub.Text = ""

    mcSub.TextColor3 = TEXT_DIM_AX

    mcSub.TextXAlignment = Enum.TextXAlignment.Left

    mcSub.Font = Enum.Font.Gotham

    mcSub.TextSize = 10

    mcSub.Parent = mcCard

    -- Mini chart (sparkline strip from candle close data)

    local miniChart = Instance.new("Frame")

    miniChart.Size = UDim2.new(1, -12, 0, 128)

    miniChart.Position = UDim2.new(0, 6, 0, 102)

    miniChart.BackgroundColor3 = BG_PANEL_AX

    miniChart.BorderSizePixel = 0

    miniChart.ClipsDescendants = true

    miniChart.Parent = detail

    local mchC = Instance.new("UICorner")

    mchC.CornerRadius = UDim.new(0, 8)

    mchC.Parent = miniChart

    -- BUY/SELL toggle

    local sideRow = Instance.new("Frame")

    sideRow.Size = UDim2.new(1, -12, 0, 34)

    sideRow.Position = UDim2.new(0, 6, 0, 238)

    sideRow.BackgroundTransparency = 1

    sideRow.Parent = detail

    local buyBtn = Instance.new("TextButton")

    buyBtn.Size = UDim2.new(0.5, -2, 1, 0)

    buyBtn.Position = UDim2.new(0, 0, 0, 0)

    buyBtn.BackgroundColor3 = ACCENT_LIME_AX

    buyBtn.Text = "BUY"

    buyBtn.TextColor3 = Color3.fromRGB(8, 14, 10)

    buyBtn.Font = Enum.Font.GothamBold

    buyBtn.TextSize = 13

    buyBtn.BorderSizePixel = 0

    buyBtn.AutoButtonColor = false

    buyBtn.Parent = sideRow

    local bbC = Instance.new("UICorner")

    bbC.CornerRadius = UDim.new(0, 8)

    bbC.Parent = buyBtn

    local sellBtn = Instance.new("TextButton")

    sellBtn.Size = UDim2.new(0.5, -2, 1, 0)

    sellBtn.Position = UDim2.new(0.5, 2, 0, 0)

    sellBtn.BackgroundColor3 = BG_PANEL_AX

    sellBtn.Text = "SELL"

    sellBtn.TextColor3 = TEXT_DIM_AX

    sellBtn.Font = Enum.Font.GothamBold

    sellBtn.TextSize = 13

    sellBtn.BorderSizePixel = 0

    sellBtn.AutoButtonColor = false

    sellBtn.Parent = sideRow

    local sbC = Instance.new("UICorner")

    sbC.CornerRadius = UDim.new(0, 8)

    sbC.Parent = sellBtn

    -- Amount input

    local amountBox = Instance.new("TextBox")

    amountBox.Size = UDim2.new(1, -12, 0, 38)

    amountBox.Position = UDim2.new(0, 6, 0, 280)

    amountBox.BackgroundColor3 = BG_PANEL_AX

    amountBox.Text = ""

    amountBox.PlaceholderText = "0.00"

    amountBox.TextColor3 = Color3.fromRGB(245, 250, 240)

    amountBox.PlaceholderColor3 = TEXT_FAINT_AX

    amountBox.Font = Enum.Font.GothamBold

    amountBox.TextSize = 16

    amountBox.BorderSizePixel = 0

    amountBox.ClearTextOnFocus = false

    amountBox.TextXAlignment = Enum.TextXAlignment.Left

    amountBox.Parent = detail

    local amC = Instance.new("UICorner")

    amC.CornerRadius = UDim.new(0, 8)

    amC.Parent = amountBox

    local amP = Instance.new("UIPadding")

    amP.PaddingLeft = UDim.new(0, 12)

    amP.PaddingRight = UDim.new(0, 56)

    amP.Parent = amountBox

    local amSuffix = Instance.new("TextLabel")

    amSuffix.Size = UDim2.new(0, 48, 1, 0)

    amSuffix.Position = UDim2.new(1, -54, 0, 0)

    amSuffix.BackgroundTransparency = 1

    amSuffix.Text = "ROL"

    amSuffix.TextColor3 = ACCENT_LIME_AX

    amSuffix.Font = Enum.Font.GothamBold

    amSuffix.TextSize = 11

    amSuffix.TextXAlignment = Enum.TextXAlignment.Right

    amSuffix.Parent = amountBox

    -- Quick fill row

    local quickRow = Instance.new("Frame")

    quickRow.Size = UDim2.new(1, -12, 0, 24)

    quickRow.Position = UDim2.new(0, 6, 0, 326)

    quickRow.BackgroundTransparency = 1

    quickRow.Parent = detail

    local qLayout = Instance.new("UIListLayout")

    qLayout.FillDirection = Enum.FillDirection.Horizontal

    qLayout.Padding = UDim.new(0, 4)

    qLayout.SortOrder = Enum.SortOrder.LayoutOrder

    qLayout.Parent = quickRow

    local function makeQuick(order, label, value)

        local b = Instance.new("TextButton")

        b.Size = UDim2.new(0.25, -3, 1, 0)

        b.BackgroundColor3 = BG_PANEL_AX

        b.Text = label

        b.TextColor3 = TEXT_DIM_AX

        b.Font = Enum.Font.GothamMedium

        b.TextSize = 10

        b.BorderSizePixel = 0

        b.AutoButtonColor = false

        b.LayoutOrder = order

        b.Parent = quickRow

        local c = Instance.new("UICorner")

        c.CornerRadius = UDim.new(0, 6)

        c.Parent = b

        b.MouseButton1Click:Connect(function()

            if value == "max" then

                amountBox.Text = string.format("%.2f", playerMoney or 0)

            else

                amountBox.Text = tostring(value)

            end

        end)

        return b

    end

    makeQuick(1, "0.1", 0.1)

    makeQuick(2, "0.5", 0.5)

    makeQuick(3, "1", 1)

    makeQuick(4, "MAX", "max")

    -- Confirm button

    local confirmBtn = Instance.new("TextButton")

    confirmBtn.Size = UDim2.new(1, -12, 0, 44)

    confirmBtn.Position = UDim2.new(0, 6, 0, 360)

    confirmBtn.BackgroundColor3 = ACCENT_LIME_AX

    confirmBtn.Text = "BUY"

    confirmBtn.TextColor3 = Color3.fromRGB(8, 14, 10)

    confirmBtn.Font = Enum.Font.GothamBold

    confirmBtn.TextSize = 15

    confirmBtn.BorderSizePixel = 0

    confirmBtn.AutoButtonColor = false

    confirmBtn.Parent = detail

    local cbC = Instance.new("UICorner")

    cbC.CornerRadius = UDim.new(0, 10)

    cbC.Parent = confirmBtn

    -- Holdings line

    local holdLbl = Instance.new("TextLabel")

    holdLbl.Size = UDim2.new(1, -12, 0, 14)

    holdLbl.Position = UDim2.new(0, 6, 0, 410)

    holdLbl.BackgroundTransparency = 1

    holdLbl.Text = ""

    holdLbl.TextColor3 = TEXT_DIM_AX

    holdLbl.TextXAlignment = Enum.TextXAlignment.Left

    holdLbl.Font = Enum.Font.Gotham

    holdLbl.TextSize = 10

    holdLbl.Parent = detail

    local currentSide = "buy"

    local function setSide(side)

        currentSide = side

        if side == "buy" then

            buyBtn.BackgroundColor3 = ACCENT_LIME_AX

            buyBtn.TextColor3 = Color3.fromRGB(8, 14, 10)

            sellBtn.BackgroundColor3 = BG_PANEL_AX

            sellBtn.TextColor3 = TEXT_DIM_AX

            confirmBtn.Text = "BUY"

            confirmBtn.BackgroundColor3 = ACCENT_LIME_AX

            confirmBtn.TextColor3 = Color3.fromRGB(8, 14, 10)

            amSuffix.Text = "ROL"

        else

            sellBtn.BackgroundColor3 = COL_RED_AX

            sellBtn.TextColor3 = Color3.fromRGB(255, 255, 255)

            buyBtn.BackgroundColor3 = BG_PANEL_AX

            buyBtn.TextColor3 = TEXT_DIM_AX

            confirmBtn.Text = "SELL"

            confirmBtn.BackgroundColor3 = COL_RED_AX

            confirmBtn.TextColor3 = Color3.fromRGB(255, 255, 255)

            amSuffix.Text = "tokens"

        end

    end

    buyBtn.MouseButton1Click:Connect(function() setSide("buy") end)

    sellBtn.MouseButton1Click:Connect(function() setSide("sell") end)

    local activeSymbol = nil

    local function drawMiniChart()
        if not activeSymbol then return end
        local sym = activeSymbol
        local ok, payload = pcall(function()
            return GameEvents.GetCandles:InvokeServer(sym)
        end)
        if sym ~= activeSymbol then return end
        if not ok or not payload or not payload.candles then return end
        for _, c in miniChart:GetChildren() do
            if c:IsA("Frame") or c:IsA("TextLabel") then c:Destroy() end
        end
        -- fold the 1s history into at most 36 bars so each one reads on the phone
        local src1 = payload.candles
        local MAXB = 36
        local per = math.max(1, math.ceil(#src1 / MAXB))
        local bars = {}
        for i = 1, #src1, per do
            local o, h, l, c = src1[i].o, src1[i].h, src1[i].l, src1[i].c
            for j = i + 1, math.min(#src1, i + per - 1) do
                local k = src1[j]
                if k.h > h then h = k.h end
                if k.l < l then l = k.l end
                c = k.c
            end
            table.insert(bars, { o = o, h = h, l = l, c = c })
        end
        local n = #bars
        if n < 1 then return end
        local closes = {}
        for i, bb in ipairs(bars) do closes[i] = bb.c end
        local lo, hi = math.huge, -math.huge
        for _, bb in ipairs(bars) do
            if bb.l < lo then lo = bb.l end
            if bb.h > hi then hi = bb.h end
        end
        local entry = avgEntry(activeSymbol)
        local exitP = avgExit(activeSymbol)
        if entry and entry > 0 then if entry < lo then lo = entry end; if entry > hi then hi = entry end end
        if exitP and exitP > 0 then if exitP < lo then lo = exitP end; if exitP > hi then hi = exitP end end
        if hi <= lo then hi = lo * 1.001 + 1e-12 end
        local pad = (hi - lo) * 0.08
        lo = lo - pad; hi = hi + pad
        -- design units: AbsoluteSize is screen pixels, scaled by the phone's UIScale
        local sc = (phoneShell:FindFirstChild("PhoneScale") and phoneShell.PhoneScale.Scale) or 1
        local w = miniChart.AbsoluteSize.X / sc
        local h = miniChart.AbsoluteSize.Y / sc
        if w < 10 then w = SHELL_W - 20 end
        if h < 10 then h = 128 end
        local rightTagW = 46
        local plotW = w - rightTagW - 6
        local slot = plotW / math.max(n, 12)
        local bodyW = math.max(1, math.floor(slot * 0.66))
        local function priceToY(p)
            return h - 6 - ((p - lo) / (hi - lo)) * (h - 12)
        end
        for i, bb in ipairs(bars) do
            local cx = math.floor(plotW - (n - i + 0.5) * slot)
            local col = (bb.c >= bb.o) and ACCENT_LIME_AX or COL_RED_AX
            local yH, yL = priceToY(bb.h), priceToY(bb.l)
            local wick = Instance.new("Frame")
            wick.BorderSizePixel = 0; wick.BackgroundColor3 = col; wick.ZIndex = 3
            wick.Size = UDim2.new(0, 1, 0, math.max(1, math.floor(yL - yH)))
            wick.Position = UDim2.new(0, cx, 0, math.floor(yH))
            wick.Parent = miniChart
            local yO, yC = priceToY(bb.o), priceToY(bb.c)
            local body = Instance.new("Frame")
            body.BorderSizePixel = 0; body.BackgroundColor3 = col; body.ZIndex = 3
            body.Size = UDim2.new(0, bodyW, 0, math.max(1, math.floor(math.abs(yC - yO))))
            body.Position = UDim2.new(0, cx - math.floor(bodyW / 2), 0, math.floor(math.min(yO, yC)))
            body.Parent = miniChart
        end
        local lineCol = (closes[n] >= closes[1]) and ACCENT_LIME_AX or COL_RED_AX
        local function fmtPx(p)

            if p >= 1 then return string.format("%.3f", p)

            elseif p >= 0.01 then return string.format("%.4f", p)

            elseif p >= 0.0001 then return string.format("%.6f", p)

            else return string.format("%.2e", p) end

        end

        local function drawLevel(price, color, label)

            if not price then return end

            local y = priceToY(price)

            -- dashed line: short segments across plot width

            local dashW, gap = 5, 3

            local step = dashW + gap

            local xCursor = 0

            while xCursor < plotW do

                local segW = math.min(dashW, plotW - xCursor)

                local d = Instance.new("Frame")

                d.Size = UDim2.new(0, segW, 0, 1)

                d.Position = UDim2.new(0, xCursor, 0, y)

                d.AnchorPoint = Vector2.new(0, 0.5)

                d.BackgroundColor3 = color

                d.BackgroundTransparency = 0.15

                d.BorderSizePixel = 0

                d.ZIndex = 4

                d.Parent = miniChart

                xCursor = xCursor + step

            end

            -- right-edge tag

            local tag = Instance.new("Frame")

            tag.Size = UDim2.new(0, rightTagW - 2, 0, 14)

            tag.Position = UDim2.new(0, plotW + 2, 0, y - 7)

            tag.BackgroundColor3 = color

            tag.BorderSizePixel = 0

            tag.ZIndex = 5

            tag.Parent = miniChart

            local tc = Instance.new("UICorner")

            tc.CornerRadius = UDim.new(0, 3)

            tc.Parent = tag

            local txt = Instance.new("TextLabel")

            txt.Size = UDim2.new(1, -4, 1, 0)

            txt.Position = UDim2.new(0, 2, 0, 0)

            txt.BackgroundTransparency = 1

            txt.Text = (label or "") .. fmtPx(price)

            txt.TextColor3 = Color3.fromRGB(8, 14, 10)

            txt.Font = Enum.Font.GothamBold

            txt.TextSize = 9

            txt.TextXAlignment = Enum.TextXAlignment.Right

            txt.TextYAlignment = Enum.TextYAlignment.Center

            txt.ZIndex = 6

            txt.Parent = tag

        end

        drawLevel(entry, ACCENT_LIME_AX, "B ")

        drawLevel(exitP, COL_RED_AX,    "S ")

    end

    bfShowDetail = function(symbol)

        activeSymbol = symbol

        local snap = marketData[symbol]

        if not snap then return end

        detTicker.Text = "$" .. symbol

        detName.Text = snap.name or ""

        mcVal.Text = "$" .. fmtCompact((snap.marketCap or snap.mc or 0) * phoneRolUsd)

        mcSub.Text = (snap.phase == "migrated" or snap.phase == "graduated") and "migrated to liquid market" or "bonding curve"

        local held = (playerPortfolio and playerPortfolio[symbol]) or 0

        local heldTxt

        if held >= 1e6 then heldTxt = string.format("%.2fM", held / 1e6)

        elseif held >= 1e3 then heldTxt = string.format("%.1fK", held / 1e3)

        else heldTxt = string.format("%.0f", held) end

        holdLbl.Text = "you hold " .. heldTxt .. " $" .. symbol

        setSide("buy")

        amountBox.Text = ""

        browse.Visible = false

        detail.Visible = true

        task.spawn(drawMiniChart)

    end

    confirmBtn.MouseButton1Click:Connect(function()

        if not activeSymbol then return end

        local amt = tonumber(amountBox.Text) or 0

        if amt <= 0 then return end

        local snap = marketData[activeSymbol]

        local fillPx = snap and (snap.price or snap.lastPrice) or nil

        if not fillPx then

            local cd = pcall(function() return GameEvents.GetCandles:InvokeServer(activeSymbol) end)

            -- best-effort fallback ignored

        end

        if currentSide == "buy" then

            GameEvents.TradeCoin:FireServer(activeSymbol, "buy", amt)

            if fillPx then

                local qty = amt / fillPx

                recordFill("buy", activeSymbol, qty, fillPx)

            end

        else

            GameEvents.TradeCoin:FireServer(activeSymbol, "sell", amt)

            if fillPx then

                recordFill("sell", activeSymbol, amt, fillPx)

            end

        end

        amountBox.Text = ""

        task.defer(drawMiniChart)

        task.delay(0.8, function()   -- holdings line follows the trade (TradeOccurred re-pulls the portfolio)
            if not activeSymbol then return end
            local held = (playerPortfolio and playerPortfolio[activeSymbol]) or 0
            local t = held >= 1e6 and string.format("%.2fM", held / 1e6) or (held >= 1e3 and string.format("%.1fK", held / 1e3) or string.format("%.0f", held))
            holdLbl.Text = "you hold " .. t .. " $" .. activeSymbol
        end)

    end)

    bfBackInner = function()

        if detail.Visible then

            detail.Visible = false

            browse.Visible = true

            activeSymbol = nil

            return true

        end

        return false

    end

    bfBack.MouseButton1Click:Connect(function()

        -- Reset internal state so reopening starts on the browse list

        detail.Visible = false

        browse.Visible = true

        activeSymbol = nil

        bloxfunScreen.Visible = false

        if homeScreen then homeScreen.Visible = true end

        currentApp = nil

    end)

    detBack.MouseButton1Click:Connect(function() bfBackInner() end)
    task.spawn(function()
        while true do
            task.wait(3)
            if isPhoneOpen and activeSymbol and detail.Visible and currentApp == "bloxfun" then pcall(drawMiniChart) end
        end
    end)

    bfRefreshList = function()

        for _, c in coinList:GetChildren() do

            if c:IsA("TextButton") then c:Destroy() end

        end

        local items = {}

        for sym, snap in pairs(marketData or {}) do

            local include = false

            if currentTab == "grad" then

                include = (snap.phase == "migrated" or snap.phase == "graduated")

            elseif currentTab == "trend" then

                include = (((snap.marketCap or 0) * phoneRolUsd) >= 3500) and not (snap.phase == "migrated" or snap.phase == "graduated")

            else

                include = true

            end

            if include then

                table.insert(items, { sym = sym, snap = snap })

            end

        end

        table.sort(items, function(a, b)

            if currentTab == "new" then

                return (a.snap.launchedAt or 0) > (b.snap.launchedAt or 0)

            else

                return (a.snap.marketCap or 0) > (b.snap.marketCap or 0)

            end

        end)

        for i, it in ipairs(items) do

            if i > 30 then break end

            local row = Instance.new("TextButton")

            row.Size = UDim2.new(1, 0, 0, 52)

            row.BackgroundColor3 = BG_PANEL_AX

            row.BorderSizePixel = 0

            row.Text = ""

            row.AutoButtonColor = false

            row.LayoutOrder = i

            row.Parent = coinList

            local rc = Instance.new("UICorner")

            rc.CornerRadius = UDim.new(0, 8)

            rc.Parent = row

            local rs = Instance.new("UIStroke")

            rs.Color = STROKE_BRIGHT_AX

            rs.Thickness = 1

            rs.Transparency = 0.7

            rs.Parent = row

            local tk = Instance.new("TextLabel")

            tk.Size = UDim2.new(0.55, -10, 0, 18)

            tk.Position = UDim2.new(0, 10, 0, 6)

            tk.BackgroundTransparency = 1

            tk.Text = "$" .. it.sym

            tk.TextColor3 = Color3.fromRGB(240, 245, 240)

            tk.TextXAlignment = Enum.TextXAlignment.Left

            tk.Font = Enum.Font.GothamBold

            tk.TextSize = 14

            tk.Parent = row

            local nm = Instance.new("TextLabel")

            nm.Size = UDim2.new(0.55, -10, 0, 12)

            nm.Position = UDim2.new(0, 10, 0, 26)

            nm.BackgroundTransparency = 1

            nm.Text = it.snap.name or ""

            nm.TextColor3 = TEXT_DIM_AX

            nm.TextXAlignment = Enum.TextXAlignment.Left

            nm.Font = Enum.Font.Gotham

            nm.TextSize = 10

            nm.TextTruncate = Enum.TextTruncate.AtEnd

            nm.Parent = row

            local mc = Instance.new("TextLabel")

            mc.Size = UDim2.new(0.45, -10, 0, 18)

            mc.Position = UDim2.new(0.55, 0, 0, 6)

            mc.BackgroundTransparency = 1

            mc.Text = "$" .. fmtCompact((it.snap.marketCap or it.snap.mc or 0) * phoneRolUsd)

            mc.TextColor3 = ACCENT_LIME_AX

            mc.TextXAlignment = Enum.TextXAlignment.Right

            mc.Font = Enum.Font.GothamBold

            mc.TextSize = 14

            mc.Parent = row

            local sub = Instance.new("TextLabel")

            sub.Size = UDim2.new(0.45, -10, 0, 12)

            sub.Position = UDim2.new(0.55, 0, 0, 26)

            sub.BackgroundTransparency = 1

            sub.Text = "MC"

            sub.TextColor3 = TEXT_FAINT_AX

            sub.TextXAlignment = Enum.TextXAlignment.Right

            sub.Font = Enum.Font.Gotham

            sub.TextSize = 9

            sub.Parent = row

            if (it.snap.phase == "migrated" or it.snap.phase == "graduated") then

                local badge = Instance.new("TextLabel")

                badge.Size = UDim2.new(0, 52, 0, 12)

                badge.Position = UDim2.new(0, 10, 0, 38)

                badge.BackgroundColor3 = Color3.fromRGB(28, 36, 30)

                badge.BorderSizePixel = 0

                badge.Text = "migrated"

                badge.TextColor3 = ACCENT_TEAL_AX

                badge.Font = Enum.Font.GothamBold

                badge.TextSize = 8

                badge.Parent = row

                local bc = Instance.new("UICorner")

                bc.CornerRadius = UDim.new(0, 4)

                bc.Parent = badge

            end

            row.MouseButton1Click:Connect(function()

                bfShowDetail(it.sym)

            end)

        end

    end

    setTab("new")

    end

    local ok, err = pcall(_bfInit)

    if not ok then warn("[CellPhone] bloxfun init failed: " .. tostring(err)) end

end

-- ============ GESTURE BAR (iPhone 17 home indicator) ============

-- Thin slate pill sitting at the bottom of phoneFrame. Tap returns to home.

local gestureBar = Instance.new("TextButton")

gestureBar.Name = "GestureBar"

gestureBar.Size = UDim2.new(0, 110, 0, 4)

gestureBar.AnchorPoint = Vector2.new(0.5, 0)

gestureBar.Position = UDim2.new(0.5, 0, 1, -8)

gestureBar.BackgroundColor3 = Color3.fromRGB(40, 38, 36)

gestureBar.BackgroundTransparency = 0.4

gestureBar.BorderSizePixel = 0

gestureBar.AutoButtonColor = false

gestureBar.Text = ""

gestureBar.ZIndex = 6

gestureBar.Parent = phoneFrame

local gbCorner = Instance.new("UICorner")

gbCorner.CornerRadius = UDim.new(0, 2)

gbCorner.Parent = gestureBar

-- Soft tap ripple feedback

gestureBar.MouseButton1Down:Connect(function()

    gestureBar.BackgroundTransparency = 0.18

    task.delay(0.18, function()

        if gestureBar and gestureBar.Parent then

            gestureBar.BackgroundTransparency = 0.4

        end

    end)

end)

-- ============ UPDATE FUNCTIONS ============

local function updateWallet()

    balanceLabel.Text = formatSol(playerMoney)

    balanceLabel.TextColor3 = Color3.fromRGB(245, 247, 250)

    jobLabel.Text = playerJob or ""

    nrValue.Text = formatSol(playerMoney)

    nrAmount.Text = "ROL"

    if homeWalletAmount then homeWalletAmount.Text = formatSol(playerMoney) end

    if homeWidgetBal then homeWidgetBal.Text = formatSol(playerMoney) .. " ROL" end

    if homeWidgetJob then homeWidgetJob.Text = playerJob or "Newcomer" end

    if refreshDeltaBadge then refreshDeltaBadge() end

    for _, child in portfolioScroll:GetChildren() do

        if child:IsA("Frame") then child:Destroy() end

    end

    local rows = {}

    local totalValue = 0

    for symbol, amount in pairs(playerPortfolio) do

        if amount and amount > 0 then

            local snap = marketData[symbol]

            local price = snap and snap.price or 0

            local value = price * amount

            totalValue = totalValue + value

            table.insert(rows, {

                symbol = symbol, amount = amount, snap = snap,

                price = price, value = value,

            })

        end

    end

    table.sort(rows, function(a, b) return a.value > b.value end)

    if totalValue > 0 then

        holdingsLabel.Text = "+" .. formatSol(totalValue) .. " ROL holdings"

        holdingsLabel.TextColor3 = WALLET_GREEN

    else

        holdingsLabel.Text = "0.00 ROL holdings"

        holdingsLabel.TextColor3 = WALLET_TEXT_DIM

    end

    portfolioEmpty.Visible = (#rows == 0)

    for i, r in ipairs(rows) do

        local row = Instance.new("Frame")

        row.Size = UDim2.new(1, 0, 0, 52)

        row.BackgroundColor3 = WALLET_CARD

        row.BorderSizePixel = 0

        row.LayoutOrder = i

        row.Parent = portfolioScroll

        local rc = Instance.new("UICorner")

        rc.CornerRadius = UDim.new(0, 12)

        rc.Parent = row

        local logo = Instance.new("Frame")

        logo.Size = UDim2.new(0, 36, 0, 36)

        logo.Position = UDim2.new(0, 8, 0.5, -18)

        logo.BackgroundColor3 = Color3.fromRGB(32, 38, 30)

        logo.BorderSizePixel = 0

        logo.Parent = row

        local lc = Instance.new("UICorner")

        lc.CornerRadius = UDim.new(1, 0)

        lc.Parent = logo

        local logoStroke = Instance.new("UIStroke")

        logoStroke.Color = (r.snap and r.snap.phase == "graduated") and WALLET_GREEN or WALLET_ACCENT

        logoStroke.Thickness = 1

        logoStroke.Transparency = 0.35

        logoStroke.Parent = logo

        local letter = Instance.new("TextLabel")

        letter.Size = UDim2.new(1, 0, 1, 0)

        letter.BackgroundTransparency = 1

        letter.Text = string.upper(string.sub(r.symbol, 1, 1))

        letter.TextColor3 = WALLET_ACCENT

        letter.Font = Enum.Font.GothamBold

        letter.TextSize = 16

        letter.Parent = logo

        local tickerLbl = Instance.new("TextLabel")

        tickerLbl.Size = UDim2.new(0.55, -50, 0, 16)

        tickerLbl.Position = UDim2.new(0, 52, 0, 9)

        tickerLbl.BackgroundTransparency = 1

        tickerLbl.Text = r.symbol

        tickerLbl.TextColor3 = Color3.fromRGB(240, 244, 250)

        tickerLbl.TextXAlignment = Enum.TextXAlignment.Left

        tickerLbl.Font = Enum.Font.GothamBold

        tickerLbl.TextSize = 13

        tickerLbl.Parent = row

        local nameLbl = Instance.new("TextLabel")

        nameLbl.Size = UDim2.new(0.55, -50, 0, 14)

        nameLbl.Position = UDim2.new(0, 52, 0, 26)

        nameLbl.BackgroundTransparency = 1

        nameLbl.Text = (r.snap and r.snap.name) or "unlisted"

        nameLbl.TextColor3 = WALLET_TEXT_DIM

        nameLbl.TextXAlignment = Enum.TextXAlignment.Left

        nameLbl.Font = Enum.Font.Gotham

        nameLbl.TextSize = 10

        nameLbl.TextTruncate = Enum.TextTruncate.AtEnd

        nameLbl.Parent = row

        local valueLbl = Instance.new("TextLabel")

        valueLbl.Size = UDim2.new(0.45, -10, 0, 16)

        valueLbl.Position = UDim2.new(0.55, 0, 0, 9)

        valueLbl.BackgroundTransparency = 1

        valueLbl.Text = formatSol(r.value)

        valueLbl.TextColor3 = Color3.fromRGB(240, 244, 250)

        valueLbl.TextXAlignment = Enum.TextXAlignment.Right

        valueLbl.Font = Enum.Font.GothamBold

        valueLbl.TextSize = 13

        valueLbl.Parent = row

        local amtTxt

        if r.amount >= 1e6 then

            amtTxt = string.format("%.2fM", r.amount / 1e6)

        elseif r.amount >= 1e3 then

            amtTxt = string.format("%.1fK", r.amount / 1e3)

        else

            amtTxt = string.format("%.0f", r.amount)

        end

        local amountLbl = Instance.new("TextLabel")

        amountLbl.Size = UDim2.new(0.45, -10, 0, 14)

        amountLbl.Position = UDim2.new(0.55, 0, 0, 26)

        amountLbl.BackgroundTransparency = 1

        amountLbl.Text = amtTxt .. " " .. r.symbol

        amountLbl.TextColor3 = WALLET_TEXT_DIM

        amountLbl.TextXAlignment = Enum.TextXAlignment.Right

        amountLbl.Font = Enum.Font.Gotham

        amountLbl.TextSize = 10

        amountLbl.Parent = row

    end

end

-- ============ Messages: data model + renderers ============

-- localPlayerId is captured here so server messages can be classified as

-- outgoing (sender == me) or incoming (sender != me). Conversations are

-- bucketed by "the other person's userId" — for outgoing msgs that's msg.to,

-- for incoming it's msg.from.

local localPlayerId = player.UserId

-- conversations[otherUserId] = { otherName, msgs = {...}, unread = n, lastTime }

local conversations = {}

local conversationOrder = {} -- otherUserId list, most-recent first

local currentChatUserId = nil

local currentChatName = nil

local unreadTotal = 0

_G.TCPhoneHeadshot = function(frame, uid)   -- 2026-10-21 (user): real avatars in Messages
    if not frame or type(uid) ~= "number" or uid <= 0 then return end
    local img = frame:FindFirstChild("Headshot") or Instance.new("ImageLabel")
    img.Name = "Headshot"; img.Size = UDim2.fromScale(1, 1); img.BackgroundTransparency = 1; img.ZIndex = frame.ZIndex + 3
    img.Image = "rbxthumb://type=AvatarHeadShot&id=" .. uid .. "&w=150&h=150"
    if not img:FindFirstChildOfClass("UICorner") then local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(1, 0); c.Parent = img end
    img.Parent = frame
end
local function colorFromName(name)

    local sum = 0

    for i = 1, #name do sum = sum + string.byte(name, i) end

    local palette = {

        Color3.fromRGB(10, 132, 255),

        Color3.fromRGB(94, 92, 230),

        Color3.fromRGB(255, 45, 85),

        Color3.fromRGB(48, 209, 88),

        Color3.fromRGB(255, 159, 10),

        Color3.fromRGB(191, 90, 242),

        Color3.fromRGB(0, 199, 190),

    }

    return palette[(sum % #palette) + 1]

end

local function timeAgo(t)

    local delta = math.max(0, os.time() - t)

    if delta < 60 then return "now" end

    if delta < 3600 then return math.floor(delta / 60) .. "m" end

    if delta < 86400 then return math.floor(delta / 3600) .. "h" end

    return math.floor(delta / 86400) .. "d"

end

local function getOtherParty(msg)

    -- Returns (otherUserId, otherName) for the conversation this msg belongs to.

    if msg.from == localPlayerId then

        return msg.to or 0, msg.toName or "Unknown"

    else

        return msg.from or 0, msg.fromName or "Unknown"

    end

end

local function bucketMessage(msg, markUnread)

    local otherId, otherName = getOtherParty(msg)

    if not otherId then return end

    local conv = conversations[otherId]

    if not conv then

        conv = { otherName = otherName, msgs = {}, unread = 0, lastTime = 0 }

        conversations[otherId] = conv

    end

    conv.otherName = otherName -- refresh in case name changed

    table.insert(conv.msgs, msg)

    conv.lastTime = msg.time or os.time()

    if markUnread and msg.from ~= localPlayerId and currentChatUserId ~= otherId then

        conv.unread = conv.unread + 1

        unreadTotal = unreadTotal + 1

    end

    -- Promote to top of order

    for i, id in ipairs(conversationOrder) do

        if id == otherId then table.remove(conversationOrder, i); break end

    end

    table.insert(conversationOrder, 1, otherId)

end

local function rebucketAll()

    conversations = {}

    conversationOrder = {}

    unreadTotal = 0

    for _, msg in ipairs(messages) do

        bucketMessage(msg, false)

    end

end

local updateConvList -- forward declared

local updateThread

local openThread

local showRoster

local showConvList

-- Unread badge on the home-screen messages icon

local unreadBadge = Instance.new("Frame")

unreadBadge.Size = UDim2.new(0, 20, 0, 20)

unreadBadge.Position = UDim2.new(1, -10, 0, -6)

unreadBadge.AnchorPoint = Vector2.new(0.5, 0)

unreadBadge.BackgroundColor3 = Color3.fromRGB(255, 59, 48)

unreadBadge.BorderSizePixel = 0

unreadBadge.Visible = false

unreadBadge.ZIndex = 5

unreadBadge.Parent = msgIcon

local ubCorner = Instance.new("UICorner")

ubCorner.CornerRadius = UDim.new(1, 0)

ubCorner.Parent = unreadBadge

local unreadBadgeLbl = Instance.new("TextLabel")

unreadBadgeLbl.Size = UDim2.new(1, 0, 1, 0)

unreadBadgeLbl.BackgroundTransparency = 1

unreadBadgeLbl.Text = "0"

unreadBadgeLbl.TextColor3 = Color3.fromRGB(255, 255, 255)

unreadBadgeLbl.Font = Enum.Font.GothamBold

unreadBadgeLbl.TextSize = 11

unreadBadgeLbl.ZIndex = 6

unreadBadgeLbl.Parent = unreadBadge

local function refreshUnreadBadge()

    if unreadTotal > 0 then

        unreadBadge.Visible = true

        unreadBadgeLbl.Text = unreadTotal > 99 and "99+" or tostring(unreadTotal)

    else

        unreadBadge.Visible = false

    end

end

updateConvList = function()

    for _, child in messagesUI.convScroll:GetChildren() do

        if child:IsA("GuiButton") or child:IsA("Frame") then child:Destroy() end -- rows are TextButtons: clearing only Frames duplicated every DM

    end

    if #conversationOrder == 0 then

        messagesUI.emptyLbl.Visible = true

    else

        messagesUI.emptyLbl.Visible = false

    end

    for i, otherId in ipairs(conversationOrder) do

        local conv = conversations[otherId]

        if conv then

            local row = Instance.new("TextButton")

            row.Size = UDim2.new(1, 0, 0, 72)

            row.BackgroundColor3 = Color3.fromRGB(0, 0, 0)

            row.AutoButtonColor = false

            row.Text = ""

            row.BorderSizePixel = 0

            row.LayoutOrder = i

            row.Parent = messagesUI.convScroll

            local divider = Instance.new("Frame")

            divider.Size = UDim2.new(1, -72, 0, 1)

            divider.Position = UDim2.new(0, 72, 1, -1)

            divider.BackgroundColor3 = Color3.fromRGB(28, 28, 34)

            divider.BorderSizePixel = 0

            divider.Parent = row

            local av = Instance.new("Frame")

            av.Size = UDim2.new(0, 44, 0, 44)

            av.Position = UDim2.new(0, 14, 0.5, -22)

            av.BackgroundColor3 = colorFromName(conv.otherName)

            av.BorderSizePixel = 0

            av.Parent = row

            _G.TCPhoneHeadshot(av, otherId)

            local avC = Instance.new("UICorner")

            avC.CornerRadius = UDim.new(1, 0)

            avC.Parent = av

            local avLbl = Instance.new("TextLabel")

            avLbl.Size = UDim2.new(1, 0, 1, 0)

            avLbl.BackgroundTransparency = 1

            avLbl.Text = string.upper(string.sub(conv.otherName, 1, 1))

            avLbl.TextColor3 = Color3.fromRGB(255, 255, 255)

            avLbl.Font = Enum.Font.GothamBold

            avLbl.TextSize = 18

            avLbl.Parent = av

            local nameLbl = Instance.new("TextLabel")

            nameLbl.Size = UDim2.new(1, -130, 0, 20)

            nameLbl.Position = UDim2.new(0, 70, 0, 14)

            nameLbl.BackgroundTransparency = 1

            nameLbl.Text = conv.otherName

            nameLbl.TextColor3 = Color3.fromRGB(255, 255, 255)

            nameLbl.Font = Enum.Font.GothamBold

            nameLbl.TextSize = 15

            nameLbl.TextXAlignment = Enum.TextXAlignment.Left

            nameLbl.TextTruncate = Enum.TextTruncate.AtEnd

            nameLbl.Parent = row

            local timeLbl = Instance.new("TextLabel")

            timeLbl.Size = UDim2.new(0, 60, 0, 18)

            timeLbl.Position = UDim2.new(1, -70, 0, 16)

            timeLbl.BackgroundTransparency = 1

            timeLbl.Text = timeAgo(conv.lastTime)

            timeLbl.TextColor3 = Color3.fromRGB(140, 140, 150)

            timeLbl.Font = Enum.Font.Gotham

            timeLbl.TextSize = 12

            timeLbl.TextXAlignment = Enum.TextXAlignment.Right

            timeLbl.Parent = row

            local last = conv.msgs[#conv.msgs]

            local preview = last and last.text or ""

            if last and last.from == localPlayerId then preview = "You: " .. preview end

            local prevLbl = Instance.new("TextLabel")

            prevLbl.Size = UDim2.new(1, -90, 0, 18)

            prevLbl.Position = UDim2.new(0, 70, 0, 36)

            prevLbl.BackgroundTransparency = 1

            prevLbl.Text = preview

            prevLbl.TextColor3 = (conv.unread > 0) and Color3.fromRGB(240, 240, 245) or Color3.fromRGB(140, 140, 150)

            prevLbl.Font = Enum.Font.Gotham

            prevLbl.TextSize = 13

            prevLbl.TextXAlignment = Enum.TextXAlignment.Left

            prevLbl.TextTruncate = Enum.TextTruncate.AtEnd

            prevLbl.Parent = row

            if conv.unread > 0 then

                local dot = Instance.new("Frame")

                dot.Size = UDim2.new(0, 10, 0, 10)

                dot.Position = UDim2.new(0, 0, 0.5, -5)

                dot.BackgroundColor3 = Color3.fromRGB(10, 132, 255)

                dot.BorderSizePixel = 0

                dot.Parent = row

                local dC = Instance.new("UICorner")

                dC.CornerRadius = UDim.new(1, 0)

                dC.Parent = dot

            end

            row.MouseButton1Click:Connect(function()

                openThread(otherId, conv.otherName)

            end)

        end

    end

end

updateThread = function()

    if not currentChatUserId then return end

    local conv = conversations[currentChatUserId]

    local msgs = conv and conv.msgs or {}

    for _, child in messagesUI.threadScroll:GetChildren() do

        if child:IsA("Frame") then child.Parent = nil end

    end

    local lastShownTime = 0

    for i, m in ipairs(msgs) do

        local isOutgoing = m.from == localPlayerId

        -- Time separator if >5 min gap

        if (m.time or 0) - lastShownTime > 300 then

            local stamp = Instance.new("Frame")

            stamp.Size = UDim2.new(1, 0, 0, 18)

            stamp.BackgroundTransparency = 1

            stamp.LayoutOrder = i * 2 - 1

            stamp.Parent = messagesUI.threadScroll

            local stLbl = Instance.new("TextLabel")

            stLbl.Size = UDim2.new(1, 0, 1, 0)

            stLbl.BackgroundTransparency = 1

            stLbl.Text = timeAgo(m.time or os.time()) .. " ago"

            stLbl.TextColor3 = Color3.fromRGB(120, 120, 130)

            stLbl.Font = Enum.Font.GothamMedium

            stLbl.TextSize = 11

            stLbl.Parent = stamp

            lastShownTime = m.time or 0

        end

        local body = m.text or ""

        -- Estimate bubble height from body length (≈30 chars per line at TextSize 14)

        local lines = math.max(1, math.ceil(#body / 30))

        lines = math.min(lines, 8)

        local bubbleH = math.max(34, lines * 18 + 14)

        local bubbleW = math.min(220, math.max(60, #body * 7 + 24))

        local row = Instance.new("Frame")

        row.Size = UDim2.new(1, 0, 0, bubbleH)

        row.BackgroundTransparency = 1

        row.LayoutOrder = i * 2

        row.Parent = messagesUI.threadScroll

        local bubble = Instance.new("Frame")

        bubble.Size = UDim2.new(0, bubbleW, 0, bubbleH - 2)

        if isOutgoing then

            bubble.Position = UDim2.new(1, -bubbleW, 0, 0)

            bubble.BackgroundColor3 = Color3.fromRGB(10, 132, 255)

        else

            bubble.Position = UDim2.new(0, 0, 0, 0)

            bubble.BackgroundColor3 = Color3.fromRGB(38, 38, 44)

        end

        bubble.BorderSizePixel = 0

        bubble.Parent = row

        local bC = Instance.new("UICorner")

        bC.CornerRadius = UDim.new(0, 18)

        bC.Parent = bubble

        local bodyLbl = Instance.new("TextLabel")

        bodyLbl.Size = UDim2.new(1, -20, 1, -10)

        bodyLbl.Position = UDim2.new(0, 10, 0, 5)

        bodyLbl.BackgroundTransparency = 1

        bodyLbl.Text = body

        bodyLbl.TextColor3 = Color3.fromRGB(255, 255, 255)

        bodyLbl.Font = Enum.Font.Gotham

        bodyLbl.TextSize = 14

        bodyLbl.TextXAlignment = isOutgoing and Enum.TextXAlignment.Left or Enum.TextXAlignment.Left

        bodyLbl.TextYAlignment = Enum.TextYAlignment.Top

        bodyLbl.TextWrapped = true

        bodyLbl.Parent = bubble

    end

    -- Scroll to bottom

    task.defer(function()

        local canvasY = messagesUI.threadScroll.AbsoluteCanvasSize.Y

        local viewY = messagesUI.threadScroll.AbsoluteSize.Y

        if canvasY > viewY then

            messagesUI.threadScroll.CanvasPosition = Vector2.new(0, canvasY - viewY)

        end

    end)

end

openThread = function(otherUserId, otherName)

    currentChatUserId = otherUserId

    currentChatName = otherName

    local conv = conversations[otherUserId]

    if not conv then

        conversations[otherUserId] = { otherName = otherName, msgs = {}, unread = 0, lastTime = 0 }

        if not table.find(conversationOrder, otherUserId) then

            table.insert(conversationOrder, 1, otherUserId)

        end

    else

        unreadTotal = math.max(0, unreadTotal - conv.unread)

        conv.unread = 0

    end

    refreshUnreadBadge()

    -- UI: hide list/roster, show thread, swap top bar

    messagesUI.listView.Visible = false

    messagesUI.rosterView.Visible = false

    messagesUI.threadView.Visible = true

    messagesUI.title.Visible = false

    messagesUI.newMsgBtn.Visible = false

    messagesUI.threadHeader.Visible = true

    messagesUI.threadName.Text = otherName

    messagesUI.threadAvatar.BackgroundColor3 = colorFromName(otherName)

    messagesUI.threadAvatarLbl.Text = string.upper(string.sub(otherName, 1, 1))

    _G.TCPhoneHeadshot(messagesUI.threadAvatar, currentChatUserId)

    updateThread()

end

showConvList = function()

    currentChatUserId = nil

    currentChatName = nil

    messagesUI.threadView.Visible = false

    messagesUI.rosterView.Visible = false

    messagesUI.listView.Visible = true

    messagesUI.title.Visible = true

    messagesUI.title.Text = "Messages"

    messagesUI.newMsgBtn.Visible = true

    messagesUI.threadHeader.Visible = false

    updateConvList()

end

showRoster = function()

    messagesUI.listView.Visible = false

    messagesUI.threadView.Visible = false

    messagesUI.rosterView.Visible = true

    messagesUI.title.Visible = true

    messagesUI.title.Text = "New Message"

    messagesUI.newMsgBtn.Visible = false

    messagesUI.threadHeader.Visible = false

    for _, child in messagesUI.rosterScroll:GetChildren() do

        if child:IsA("TextButton") then child.Parent = nil end

    end

    local i = 0

    for _, plr in ipairs(Players:GetPlayers()) do

        if plr ~= player then

            i = i + 1

            local row = Instance.new("TextButton")

            row.Size = UDim2.new(1, 0, 0, 60)

            row.BackgroundColor3 = Color3.fromRGB(0, 0, 0)

            row.AutoButtonColor = false

            row.Text = ""

            row.BorderSizePixel = 0

            row.LayoutOrder = i

            row.Parent = messagesUI.rosterScroll

            local div = Instance.new("Frame")

            div.Size = UDim2.new(1, -64, 0, 1)

            div.Position = UDim2.new(0, 64, 1, -1)

            div.BackgroundColor3 = Color3.fromRGB(28, 28, 34)

            div.BorderSizePixel = 0

            div.Parent = row

            local av = Instance.new("Frame")

            av.Size = UDim2.new(0, 38, 0, 38)

            av.Position = UDim2.new(0, 16, 0.5, -19)

            av.BackgroundColor3 = colorFromName(plr.Name)

            av.BorderSizePixel = 0

            av.Parent = row

            _G.TCPhoneHeadshot(av, plr.UserId)

            local avC = Instance.new("UICorner")

            avC.CornerRadius = UDim.new(1, 0)

            avC.Parent = av

            local avL = Instance.new("TextLabel")

            avL.Size = UDim2.new(1, 0, 1, 0)

            avL.BackgroundTransparency = 1

            avL.Text = string.upper(string.sub(plr.Name, 1, 1))

            avL.TextColor3 = Color3.fromRGB(255, 255, 255)

            avL.Font = Enum.Font.GothamBold

            avL.TextSize = 15

            avL.Parent = av

            local nm = Instance.new("TextLabel")

            nm.Size = UDim2.new(1, -76, 1, 0)

            nm.Position = UDim2.new(0, 64, 0, 0)

            nm.BackgroundTransparency = 1

            nm.Text = plr.DisplayName ~= plr.Name and (plr.DisplayName .. "  @" .. plr.Name) or plr.Name

            nm.TextColor3 = Color3.fromRGB(255, 255, 255)

            nm.Font = Enum.Font.GothamMedium

            nm.TextSize = 14

            nm.TextXAlignment = Enum.TextXAlignment.Left

            nm.Parent = row

            local capturedId = plr.UserId

            local capturedName = plr.Name

            row.MouseButton1Click:Connect(function()

                openThread(capturedId, capturedName)

            end)

        end

    end

    if i == 0 then

        local none = Instance.new("TextLabel")

        none.Size = UDim2.new(1, -32, 0, 60)

        none.Position = UDim2.new(0, 16, 0, 0)

        none.BackgroundTransparency = 1

        none.Text = "You're the only one in this server."

        none.TextColor3 = Color3.fromRGB(120, 120, 130)

        none.Font = Enum.Font.Gotham

        none.TextSize = 13

        none.Parent = messagesUI.rosterScroll

    end

end

messagesUI.newMsgBtn.MouseButton1Click:Connect(showRoster)

-- Toast banner replaced by Dynamic Island (see top of file).

-- Incoming-message notifications now route through dynamicIsland:show().

-- Backwards-compat alias for showApp("messages") flow

local function updateMessages()

    rebucketAll()

    refreshUnreadBadge()

    showConvList()

end

-- Stable color hash so each author's avatar circle stays the same color

-- across feed refreshes (x.com seeds avatars from the user ID; we don't

-- have that here so we hash the display name).

local TWEET_AVATAR_PALETTE = {

    Color3.fromRGB(29, 155, 240),

    Color3.fromRGB(120, 86, 255),

    Color3.fromRGB(249, 24, 128),

    Color3.fromRGB(0, 186, 124),

    Color3.fromRGB(255, 122, 0),

    Color3.fromRGB(255, 212, 0),

}

local function avatarColor(name)

    local sum = 0

    for i = 1, #name do sum = sum + string.byte(name, i) end

    return TWEET_AVATAR_PALETTE[(sum % #TWEET_AVATAR_PALETTE) + 1]

end

-- Roblox avatar headshots, fetched lazily and cached so we don't spam the

-- thumbnail endpoint every render pass. Falls back to the initial-letter

-- circle if the fetch fails or isn't ready yet.

local avatarThumbCache = {} -- userId -> assetId string

local function getAvatarThumb(userId)

    if not userId or userId <= 0 then return nil end

    local cached = avatarThumbCache[userId]

    if cached then return cached end

    avatarThumbCache[userId] = false -- in-flight marker so we don't refetch

    task.spawn(function()

        local ok, content = pcall(function()

            local content, _ready = Players:GetUserThumbnailAsync(

                userId,

                Enum.ThumbnailType.HeadShot,

                Enum.ThumbnailSize.Size150x150

            )

            return content

        end)

        if ok and content then

            avatarThumbCache[userId] = content

        else

            avatarThumbCache[userId] = nil

        end

    end)

    return nil

end

-- Attach a Roblox headshot to a parent frame. If the thumb isn't cached yet

-- the colored-initial avatar shows first and the image fades in once it

-- arrives. Returns the ImageLabel so callers can keep a reference if needed.

local function applyRobloxAvatar(parent, userId, displayName)

    local img = Instance.new("ImageLabel")

    img.Size = UDim2.new(1, 0, 1, 0)

    img.BackgroundTransparency = 1

    img.ImageTransparency = 1

    img.ScaleType = Enum.ScaleType.Fit

    img.Parent = parent

    local cached = getAvatarThumb(userId)

    if cached then

        img.Image = cached

        img.ImageTransparency = 0

    else

        -- Poll briefly for the async result so the avatar pops in shortly

        task.spawn(function()

            for _ = 1, 20 do

                task.wait(0.25)

                local v = avatarThumbCache[userId]

                if type(v) == "string" then

                    img.Image = v

                    img.ImageTransparency = 0

                    return

                end

            end

        end)

    end

    return img

end

-- Drop the player's own headshot into the X top-bar profile dot

if tweetUI.profileDot then

    applyRobloxAvatar(tweetUI.profileDot, player.UserId, player.DisplayName or player.Name)

end

local function relTime(t)

    if not t then return "" end

    local delta = math.max(0, os.time() - t)

    if delta < 60 then return delta .. "s" end

    if delta < 3600 then return math.floor(delta / 60) .. "m" end

    if delta < 86400 then return math.floor(delta / 3600) .. "h" end

    return math.floor(delta / 86400) .. "d"

end

local function updateTweets()

    for _, child in tweetScroll:GetChildren() do

        if child:IsA("Frame") then child.Parent = nil end

    end

    for i, tw in ipairs(tweets) do

        if i > 50 then break end

        local name = tw.authorName or "anon"

        local body = tw.text or ""

        -- Two-line body height; expand if long. Roblox doesn't measure text

        -- without TextService, so we approximate from char count.

        local lines = math.max(1, math.ceil(#body / 38))

        lines = math.clamp(lines, 1, 5)

        local bodyH = 18 * lines

        local rowH = 14 + 22 + bodyH + 30 + 10

        local row = Instance.new("Frame")

        row.Size = UDim2.new(1, 0, 0, rowH)

        row.BackgroundColor3 = Color3.fromRGB(0, 0, 0)

        row.BorderSizePixel = 0

        row.LayoutOrder = i

        row.Parent = tweetScroll

        local divider = Instance.new("Frame")

        divider.Size = UDim2.new(1, 0, 0, 1)

        divider.Position = UDim2.new(0, 0, 1, -1)

        divider.BackgroundColor3 = Color3.fromRGB(47, 51, 54)

        divider.BorderSizePixel = 0

        divider.Parent = row

        -- Avatar circle on the left (x.com style) — Roblox headshot on top of

        -- a colored-initial fallback so something always shows.

        local avatar = Instance.new("Frame")

        avatar.Size = UDim2.new(0, 36, 0, 36)

        avatar.Position = UDim2.new(0, 10, 0, 12)

        avatar.BackgroundColor3 = avatarColor(name)

        avatar.BorderSizePixel = 0

        avatar.ClipsDescendants = true

        avatar.Parent = row

        local avCorner = Instance.new("UICorner")

        avCorner.CornerRadius = UDim.new(1, 0)

        avCorner.Parent = avatar

        local avInit = Instance.new("TextLabel")

        avInit.Size = UDim2.new(1, 0, 1, 0)

        avInit.BackgroundTransparency = 1

        avInit.Text = string.sub(name, 1, 1):upper()

        avInit.TextColor3 = Color3.fromRGB(255, 255, 255)

        avInit.Font = Enum.Font.GothamBold

        avInit.TextSize = 16

        avInit.Parent = avatar

        -- Overlay the Roblox headshot of the author when available; the colored

        -- initial circle stays beneath as a fallback while the thumb resolves.

        if tw.author and tw.author > 0 then

            applyRobloxAvatar(avatar, tw.author, name)

        end

        if tw.author and tw.author > 0 then

            applyRobloxAvatar(avatar, tw.author, name)

        end

        -- Header line: displayName + handle + " · " + time

        local displayName = Instance.new("TextLabel")

        displayName.Size = UDim2.new(0, 90, 0, 18)

        displayName.Position = UDim2.new(0, 54, 0, 12)

        displayName.BackgroundTransparency = 1

        displayName.Text = name

        displayName.TextColor3 = Color3.fromRGB(231, 233, 234)

        displayName.TextXAlignment = Enum.TextXAlignment.Left

        displayName.Font = Enum.Font.GothamBold

        displayName.TextSize = 13

        displayName.TextTruncate = Enum.TextTruncate.AtEnd

        displayName.Parent = row

        local handle = Instance.new("TextLabel")

        handle.Size = UDim2.new(1, -160, 0, 18)

        handle.Position = UDim2.new(0, 148, 0, 12)

        handle.BackgroundTransparency = 1

        handle.Text = "@" .. string.lower(string.gsub(name, "%s+", "")) .. " \u{00B7} " .. relTime(tw.time)

        handle.TextColor3 = Color3.fromRGB(113, 118, 123)

        handle.TextXAlignment = Enum.TextXAlignment.Left

        handle.Font = Enum.Font.Gotham

        handle.TextSize = 12

        handle.TextTruncate = Enum.TextTruncate.AtEnd

        handle.Parent = row

        local more = Instance.new("TextLabel")

        more.Size = UDim2.new(0, 22, 0, 18)

        more.Position = UDim2.new(1, -28, 0, 12)

        more.BackgroundTransparency = 1

        more.Text = "\u{22EF}"

        more.TextColor3 = Color3.fromRGB(113, 118, 123)

        more.Font = Enum.Font.GothamBold

        more.TextSize = 16

        more.Parent = row

        -- Body

        local txt = Instance.new("TextLabel")

        txt.Size = UDim2.new(1, -64, 0, bodyH)

        txt.Position = UDim2.new(0, 54, 0, 34)

        txt.BackgroundTransparency = 1

        txt.Text = body

        txt.TextColor3 = Color3.fromRGB(231, 233, 234)

        txt.TextXAlignment = Enum.TextXAlignment.Left

        txt.TextYAlignment = Enum.TextYAlignment.Top

        txt.Font = Enum.Font.Gotham

        txt.TextSize = 13

        txt.TextWrapped = true

        txt.Parent = row

        -- Action bar (reply / retweet / like / view) — x.com mobile spec

        local actionsY = 34 + bodyH + 6

        -- action row: drawn line icons (rbxfun-assets/ui/phone_icons.py), never emoji

        local function makeAction(icon, count, color, x, callback)

            local btn = Instance.new("TextButton")

            btn.Size = UDim2.new(0, 64, 0, 22)

            btn.Position = UDim2.new(0, x, 0, actionsY)

            btn.BackgroundTransparency = 1

            btn.Text = ""

            btn.Parent = row

            local img = Instance.new("ImageLabel")

            img.Name = "Icon"

            img.BackgroundTransparency = 1

            img.Size = UDim2.fromOffset(14, 14)

            img.Position = UDim2.new(0, 0, 0.5, -7)

            img.Image = "rbxassetid://" .. icon

            img.ImageColor3 = color

            img.Parent = btn

            local lbl = Instance.new("TextLabel")

            lbl.Name = "Count"

            lbl.BackgroundTransparency = 1

            lbl.Size = UDim2.new(1, -20, 1, 0)

            lbl.Position = UDim2.fromOffset(20, 0)

            lbl.Text = tostring(count)

            lbl.TextColor3 = color

            lbl.TextXAlignment = Enum.TextXAlignment.Left

            lbl.Font = Enum.Font.Gotham

            lbl.TextSize = 11

            lbl.Parent = btn

            if callback then btn.MouseButton1Click:Connect(function() callback(btn) end) end

            return btn

        end

        local MUTED_ACTION = Color3.fromRGB(113, 118, 123)

        makeAction(111641273716296, tw.replies or 0, MUTED_ACTION, 54)

        makeAction(81652198084476, tw.retweets or 0, MUTED_ACTION, 124)

        makeAction(122191743713653, tw.likes or 0, Color3.fromRGB(249, 24, 128), 194, function(btn)

            btn.Icon.Image = "rbxassetid://121853764148307"

            GameEvents.PhoneTweet:FireServer("like", tw.index)

        end)

        makeAction(108495533414410, tw.views or 0, MUTED_ACTION, 264)

    end

end

local DAY_NAMES = {"Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"}

local MONTH_NAMES = {"January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"}

local function updateTime()

    local now = os.date("!*t")

    local h = now.hour

    if h > 12 then h = h - 12 end

    if h == 0 then h = 12 end

    local statusStr = h .. ":" .. string.format("%02d", now.min)

    homeTimeLabel.Text = statusStr

    if homeDateLabel then

        local dayName = DAY_NAMES[now.wday] or "Saturday"

        local monthName = MONTH_NAMES[now.month] or "May"

        homeDateLabel.Text = dayName .. " \xC2\xB7 " .. monthName .. " " .. now.day

    end

end

-- Round every app screen to the phone's screen radius. ClipsDescendants only

-- clips rectangularly, so a screen with a solid background otherwise shows hard

-- square corners poking past the rounded shell (the "box" look). Giving each

-- screen its own UICorner makes its corners follow the phone's curve.

for _, scr in ipairs(contentArea:GetChildren()) do

    if scr:IsA("Frame") and not scr:FindFirstChildOfClass("UICorner") then

        local sc = Instance.new("UICorner")

        sc.CornerRadius = UDim.new(0, SCREEN_RADIUS)

        sc.Parent = scr

    end

end

-- ============ NAVIGATION ============

local function showApp(appName)

    homeScreen.Visible = false

    walletScreen.Visible = false

    messagesScreen.Visible = false

    tweetScreen.Visible = false

    musicScreen.Visible = false

    if bloxfunScreen then bloxfunScreen.Visible = false end

    local target

    if appName == "home" then

        homeScreen.Visible = true

        currentApp = nil

        target = homeScreen

    elseif appName == "wallet" then

        walletScreen.Visible = true

        currentApp = "wallet"

        updateWallet()

        target = walletScreen

    elseif appName == "messages" then

        messagesScreen.Visible = true

        currentApp = "messages"

        updateMessages()

        target = messagesScreen

    elseif appName == "tweet" then

        tweetScreen.Visible = true

        currentApp = "tweet"

        updateTweets()

        target = tweetScreen

    elseif appName == "music" then

        musicScreen.Visible = true

        currentApp = "music"

        target = musicScreen

    elseif appName == "bloxfun" then

        if bloxfunScreen then

            bloxfunScreen.Visible = true

            currentApp = "bloxfun"

            if bfRefreshList then bfRefreshList() end

            target = bloxfunScreen

        end

    end

    if target and Motion and Motion.appOpen then

        Motion.appOpen(target)

    end

    if dynamicIsland and dynamicIsland.frame then

        dynamicIsland.frame.Visible = (currentApp == nil) or dynamicIsland.expanded

    end



end

-- Dynamic Island tap → open the source app it represents

dynamicIsland.onTap = function(src)

    showApp(src or "messages")

end

-- App icon clicks (with spring-back tap feedback)

walletIcon.MouseButton1Click:Connect(function() if Motion and Motion.tap then Motion.tap(walletIcon) end; showApp("wallet") end)

msgIcon.MouseButton1Click:Connect(function() if Motion and Motion.tap then Motion.tap(msgIcon) end; showApp("messages") end)

tweetIcon.MouseButton1Click:Connect(function() if Motion and Motion.tap then Motion.tap(tweetIcon) end; showApp("tweet") end)

musicIcon.MouseButton1Click:Connect(function() if Motion and Motion.tap then Motion.tap(musicIcon) end; showApp("music") end)

bfIcon.MouseButton1Click:Connect(function() if Motion and Motion.tap then Motion.tap(bfIcon) end; showApp("bloxfun") end)

-- Back buttons

walletBack.MouseButton1Click:Connect(function() showApp("home") end)

msgBack.MouseButton1Click:Connect(function()

    -- Smart back: thread → list → home; roster → list

    if messagesUI.threadView.Visible or messagesUI.rosterView.Visible then

        showConvList()

    else

        showApp("home")

    end

end)

twBack.MouseButton1Click:Connect(function() showApp("home") end)

muBack.MouseButton1Click:Connect(function() showApp("home") end)

gestureBar.MouseButton1Click:Connect(function()

    if Motion and Motion.tap then Motion.tap(gestureBar) end

    showApp("home")

end)

-- ============ HOME 2 (2026-10-17): clean premium home screen ============
-- The original home widgets stay in the tree (hidden), the new layer opens apps through showApp().
do
    local BS = "rbxasset://fonts/families/BuilderSans.json"
    local BM = "rbxasset://fonts/families/BuilderMono.json"
    local IMG = {
        wallet = "rbxassetid://78762156630005", messages = "rbxassetid://79134038082818", posts = "rbxassetid://73768610645913",
        music = "rbxassetid://117054413000187", pulse = "rbxassetid://72956329495475",
        play = "rbxassetid://110483605475236", pause = "rbxassetid://90291682480763", nxt = "rbxassetid://93024004072455",
        search = "rbxassetid://94753926731346", note = "rbxassetid://85151903787868",
    }
    for _, old in ipairs({ homeDateLabel, homeTimeLabel, searchBar, infoWidget, homeScreen:FindFirstChild("AppGrid"), homeScreen:FindFirstChild("PageDots"), homeScreen:FindFirstChild("Dock") }) do
        if old then old.Visible = false end
    end

    local function new(class, props, parent)
        local o = Instance.new(class)
        for k, v in pairs(props) do o[k] = v end
        o.Parent = parent
        return o
    end
    local function corner(o, r) new("UICorner", { CornerRadius = UDim.new(0, r) }, o) end
    local function glass(o, r)
        o.BackgroundColor3 = Color3.fromRGB(255, 255, 255); o.BackgroundTransparency = 0.9; o.BorderSizePixel = 0
        corner(o, r)
        new("UIStroke", { Color = Color3.fromRGB(255, 255, 255), Transparency = 0.86, Thickness = 1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, o)
    end
    local function text(parent, props)
        local l = new("TextLabel", { BackgroundTransparency = 1, TextColor3 = Color3.fromRGB(240, 243, 250), TextXAlignment = Enum.TextXAlignment.Left,
            FontFace = Font.new(BS, Enum.FontWeight.Medium), TextSize = 12, ZIndex = 4 }, parent)
        for k, v in pairs(props) do l[k] = v end
        return l
    end
    local function tapScale(btn)
        local s = new("UIScale", { Scale = 1 }, btn)
        btn.MouseButton1Down:Connect(function() TweenService:Create(s, TweenInfo.new(0.08), { Scale = 0.92 }):Play() end)
        local function up() TweenService:Create(s, TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play() end
        btn.MouseButton1Up:Connect(up); btn.MouseLeave:Connect(up)
    end

    local home2 = new("Frame", { Name = "Home2", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 2 }, homeScreen)
    -- wallpaper: deep slate to black with a faint teal cast from the lower right
    local wall = new("Frame", { Name = "Wall", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0, ZIndex = 1 }, home2)
    corner(wall, SCREEN_RADIUS)
    new("UIGradient", { Rotation = 90, Color = ColorSequence.new({
        ColorSequenceKeypoint.new(0, Color3.fromRGB(34, 40, 56)), ColorSequenceKeypoint.new(0.45, Color3.fromRGB(16, 19, 28)),
        ColorSequenceKeypoint.new(1, Color3.fromRGB(7, 8, 12)) }) }, wall)
    local tint = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(40, 120, 104), BorderSizePixel = 0, ZIndex = 1 }, home2)
    corner(tint, SCREEN_RADIUS)
    new("UIGradient", { Rotation = 45, Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.6, 0.95), NumberSequenceKeypoint.new(1, 0.78) }) }, tint)

    -- date + clock
    local date = text(home2, { Size = UDim2.new(1, 0, 0, 14), Position = UDim2.new(0, 0, 0, 36), TextXAlignment = Enum.TextXAlignment.Center,
        FontFace = Font.new(BS, Enum.FontWeight.SemiBold), TextSize = 12, TextColor3 = Color3.fromRGB(196, 204, 220) })
    local clock = text(home2, { Size = UDim2.new(1, 0, 0, 62), Position = UDim2.new(0, 0, 0, 48), TextXAlignment = Enum.TextXAlignment.Center,
        FontFace = Font.new(BS, Enum.FontWeight.Bold), TextSize = 62 })
    new("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(200, 208, 226)) }, clock)
    local function syncClock()
        clock.Text = homeTimeLabel.Text
        date.Text = (homeDateLabel and homeDateLabel.Text or ""):gsub("\xC2\xB7", ","):gsub("  ", " ")
    end
    homeTimeLabel:GetPropertyChangedSignal("Text"):Connect(syncClock)
    if homeDateLabel then homeDateLabel:GetPropertyChangedSignal("Text"):Connect(syncClock) end
    syncClock()

    -- widgets
    local function widget(x)
        local w = new("TextButton", { Text = "", AutoButtonColor = false, Size = UDim2.new(0, 98, 0, 100), Position = UDim2.new(0, x, 0, 126), ZIndex = 3 }, home2)
        glass(w, 22)
        tapScale(w)
        return w
    end
    local ww = widget(12)
    new("ImageLabel", { BackgroundTransparency = 1, Image = IMG.wallet, Size = UDim2.new(0, 16, 0, 16), Position = UDim2.new(0, 12, 0, 12), ZIndex = 4 }, ww)
    text(ww, { Text = "Wallet", Size = UDim2.new(1, -40, 0, 16), Position = UDim2.new(0, 33, 0, 12), TextSize = 12, FontFace = Font.new(BS, Enum.FontWeight.SemiBold), TextColor3 = Color3.fromRGB(196, 204, 220) })
    local wBal = text(ww, { Size = UDim2.new(1, -24, 0, 26), Position = UDim2.new(0, 12, 0, 36), TextSize = 24, FontFace = Font.new(BS, Enum.FontWeight.Bold), TextScaled = false })
    local wUsd = text(ww, { Size = UDim2.new(1, -24, 0, 14), Position = UDim2.new(0, 12, 0, 63), TextSize = 12, TextColor3 = Color3.fromRGB(170, 180, 198) })
    local wHold = text(ww, { Size = UDim2.new(1, -24, 0, 12), Position = UDim2.new(0, 12, 0, 80), TextSize = 10, TextColor3 = Color3.fromRGB(110, 226, 160), FontFace = Font.new(BM, Enum.FontWeight.Medium) })
    ww.MouseButton1Click:Connect(function() if Motion.centerOf then Motion.lastOrigin = Motion.centerOf(ww) end; showApp("wallet") end)

    local mw = widget(118)
    local art = new("ImageLabel", { BackgroundTransparency = 1, Image = IMG.music, Size = UDim2.new(0, 32, 0, 32), Position = UDim2.new(0, 12, 0, 12), ZIndex = 4 }, mw)
    local mTitle = text(mw, { Size = UDim2.new(1, -24, 0, 16), Position = UDim2.new(0, 12, 0, 52), TextSize = 13, FontFace = Font.new(BS, Enum.FontWeight.SemiBold), TextTruncate = Enum.TextTruncate.AtEnd })
    local mArtist = text(mw, { Size = UDim2.new(1, -24, 0, 12), Position = UDim2.new(0, 12, 0, 68), TextSize = 11, TextColor3 = Color3.fromRGB(170, 180, 198), TextTruncate = Enum.TextTruncate.AtEnd })
    local mPlay = new("ImageButton", { BackgroundTransparency = 1, Image = IMG.pause, Size = UDim2.new(0, 14, 0, 14), Position = UDim2.new(1, -46, 0, 21), ZIndex = 5, AutoButtonColor = false }, mw)
    local mNext = new("ImageButton", { BackgroundTransparency = 1, Image = IMG.nxt, Size = UDim2.new(0, 14, 0, 14), Position = UDim2.new(1, -24, 0, 21), ZIndex = 5, AutoButtonColor = false }, mw)
    local mBar = new("Frame", { Size = UDim2.new(1, -24, 0, 3), Position = UDim2.new(0, 12, 0, 86), BackgroundColor3 = Color3.fromRGB(255, 255, 255), BackgroundTransparency = 0.8, BorderSizePixel = 0, ZIndex = 4 }, mw)
    corner(mBar, 2)
    local mFill = new("Frame", { Size = UDim2.new(0.35, 0, 1, 0), BackgroundColor3 = Color3.fromRGB(255, 255, 255), BorderSizePixel = 0, ZIndex = 5 }, mBar)
    corner(mFill, 2)
    task.spawn(function()   -- the bar breathes while music plays (the playlist loops; this is ambience, not a scrubber)
        local t = 0
        while true do
            task.wait(0.5)
            if _G.bloxfunMusic and _G.bloxfunMusic.isPlaying() then t = (t + 0.004) % 1; mFill.Size = UDim2.new(t, 0, 1, 0) end
        end
    end)
    local function syncMusic()
        local M = _G.bloxfunMusic
        local title, artist = "Not playing", ""
        local playing = false
        if M then
            title, artist = M.getCurrent()
            playing = M.isPlaying()
        end
        mTitle.Text = title or "Not playing"
        mArtist.Text = artist or ""
        mPlay.Image = playing and IMG.pause or IMG.play
    end
    mPlay.MouseButton1Click:Connect(function() if _G.bloxfunMusic then _G.bloxfunMusic.toggle() end; syncMusic() end)
    mNext.MouseButton1Click:Connect(function() if _G.bloxfunMusic then _G.bloxfunMusic.next() end; task.delay(0.1, syncMusic) end)
    mw.MouseButton1Click:Connect(function() if Motion.centerOf then Motion.lastOrigin = Motion.centerOf(mw) end; showApp("music") end)

    -- app icons
    local function appIcon(parent, img, label, x, y, app)
        local b = new("ImageButton", { BackgroundTransparency = 1, Image = img, AutoButtonColor = false, Size = UDim2.new(0, 44, 0, 44), Position = UDim2.new(0, x, 0, y), ZIndex = 4 }, parent)
        tapScale(b)
        if label then
            text(parent, { Text = label, Size = UDim2.new(0, 60, 0, 12), Position = UDim2.new(0, x - 7, 0, y + 49), TextXAlignment = Enum.TextXAlignment.Center, TextSize = 11, TextColor3 = Color3.fromRGB(226, 230, 240) })
        end
        b.MouseButton1Click:Connect(function()
            if Motion and Motion.tap then pcall(Motion.tap, b) end
            if Motion.centerOf then Motion.lastOrigin = Motion.centerOf(b) end
            showApp(app)
        end)
        return b
    end
    local tm = new("TextButton", { Text = "", AutoButtonColor = false, Size = UDim2.new(1, -24, 0, 128), Position = UDim2.new(0, 12, 0, 236), ZIndex = 3 }, home2)
    glass(tm, 22)
    tapScale(tm)
    new("ImageLabel", { BackgroundTransparency = 1, Image = IMG.pulse, Size = UDim2.new(0, 16, 0, 16), Position = UDim2.new(0, 12, 0, 11), ZIndex = 4 }, tm)
    text(tm, { Text = "Top movers", Size = UDim2.new(1, -60, 0, 16), Position = UDim2.new(0, 33, 0, 11), TextSize = 12, FontFace = Font.new(BS, Enum.FontWeight.SemiBold), TextColor3 = Color3.fromRGB(196, 204, 220) })
    text(tm, { Text = "TC Terminal", Size = UDim2.new(0, 60, 0, 16), Position = UDim2.new(1, -72, 0, 11), TextSize = 10, TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = Color3.fromRGB(120, 130, 150) })
    local tmRows = {}
    for i = 1, 3 do
        local y = 34 + (i - 1) * 30
        local r = {}
        r.tick = text(tm, { Size = UDim2.new(0.45, -12, 0, 16), Position = UDim2.new(0, 12, 0, y), TextSize = 13, FontFace = Font.new(BS, Enum.FontWeight.Bold) })
        r.mc = text(tm, { Size = UDim2.new(0.45, -12, 0, 12), Position = UDim2.new(0, 12, 0, y + 15), TextSize = 10, TextColor3 = Color3.fromRGB(150, 160, 180), FontFace = Font.new(BM, Enum.FontWeight.Medium) })
        r.pill = new("TextLabel", { Size = UDim2.new(0, 70, 0, 20), Position = UDim2.new(1, -74, 0, y + 4), BorderSizePixel = 0, ZIndex = 4,
            FontFace = Font.new(BM, Enum.FontWeight.Bold), TextSize = 11, TextColor3 = Color3.fromRGB(8, 12, 18) }, tm)
        corner(r.pill, 6)
        if i < 3 then new("Frame", { Size = UDim2.new(1, -24, 0, 1), Position = UDim2.new(0, 12, 0, y + 29), BackgroundColor3 = Color3.fromRGB(255, 255, 255), BackgroundTransparency = 0.92, BorderSizePixel = 0, ZIndex = 4 }, tm) end
        tmRows[i] = r
    end
    -- change since launch: every coin opens at the bonding curve's starting market cap
    local MC0 = 27.96
    pcall(function() MC0 = require(game:GetService("ReplicatedStorage"):WaitForChild("BondingCurve")).marketCap(0, 0) end)
    local function syncMovers()
        local list = {}
        for sym, s in pairs(marketData or {}) do
            local chg = MC0 > 0 and ((s.marketCap or MC0) / MC0 - 1) * 100 or 0
            table.insert(list, { sym = sym, chg = chg, mc = (s.marketCap or 0) * (phoneRolUsd or 90) })
        end
        table.sort(list, function(x, y) return x.chg > y.chg end)
        for i, r in ipairs(tmRows) do
            local it = list[i]
            if it then
                r.tick.Text = "$" .. it.sym
                r.mc.Text = it.mc >= 1e6 and string.format("MC $%.2fM", it.mc / 1e6) or (it.mc >= 1e3 and string.format("MC $%.1fK", it.mc / 1e3) or string.format("MC $%.0f", it.mc))
                r.pill.Text = it.chg >= 1000 and string.format("+%.1fx", it.chg / 100 + 1) or string.format("%s%.1f%%", it.chg >= 0 and "+" or "", it.chg)
                r.pill.BackgroundColor3 = it.chg >= 0 and Color3.fromRGB(78, 216, 160) or Color3.fromRGB(242, 109, 126)
                r.pill.Visible = true
            else
                r.tick.Text = ""; r.mc.Text = ""; r.pill.Visible = false
            end
        end
    end
    tm.MouseButton1Click:Connect(function() if Motion.centerOf then Motion.lastOrigin = Motion.centerOf(tm) end; showApp("bloxfun") end)

    -- search pill
    local pill = new("Frame", { Size = UDim2.new(0, 78, 0, 24), AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 1, -116), ZIndex = 3 }, home2)
    glass(pill, 12)
    new("ImageLabel", { BackgroundTransparency = 1, Image = IMG.search, ImageColor3 = Color3.fromRGB(220, 226, 236), Size = UDim2.new(0, 11, 0, 11), Position = UDim2.new(0, 12, 0.5, -5), ZIndex = 4 }, pill)
    text(pill, { Text = "Search", Size = UDim2.new(1, -30, 1, 0), Position = UDim2.new(0, 28, 0, 0), TextSize = 11, TextColor3 = Color3.fromRGB(220, 226, 236) })

    -- dock
    local dock = new("Frame", { Name = "Dock2", Size = UDim2.new(1, -16, 0, 72), Position = UDim2.new(0, 8, 1, -84), ZIndex = 3 }, home2)
    glass(dock, 30)
    local apps = { { IMG.messages, "messages" }, { IMG.posts, "tweet" }, { IMG.pulse, "bloxfun" }, { IMG.wallet, "wallet" } }
    local gap = (212 - 4 * 44) / 5
    local msg2
    for i, ap in ipairs(apps) do
        local b = appIcon(dock, ap[1], nil, math.floor(gap + (i - 1) * (44 + gap)), 14, ap[2])
        if ap[2] == "messages" then msg2 = b end
    end
    -- unread badge mirrors the original one
    local badge = new("Frame", { Size = UDim2.new(0, 18, 0, 18), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(1, -4, 0, 4),
        BackgroundColor3 = Color3.fromRGB(255, 69, 58), BorderSizePixel = 0, Visible = false, ZIndex = 6 }, msg2)
    corner(badge, 9)
    local badgeTxt = text(badge, { Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center, TextSize = 11, FontFace = Font.new(BS, Enum.FontWeight.Bold), ZIndex = 7 })
    local function syncBadge() badge.Visible = unreadBadge.Visible; badgeTxt.Text = unreadBadgeLbl.Text end
    unreadBadge:GetPropertyChangedSignal("Visible"):Connect(syncBadge)
    unreadBadgeLbl:GetPropertyChangedSignal("Text"):Connect(syncBadge)
    syncBadge()

    -- live widget data while the phone is up
    local function syncWallet()
        wBal.Text = string.format("%.2f", playerMoney or 0) .. ' <font size="11" color="#aab4c6">ROL</font>'
        wBal.RichText = true
        wUsd.Text = "$" .. string.format("%.2f", (playerMoney or 0) * (phoneRolUsd or 90))
        local val = 0
        for sym, amt in pairs(playerPortfolio or {}) do
            local s = marketData and marketData[sym]
            if s and s.price then val += (amt or 0) * s.price end
        end
        wHold.Text = val > 0 and string.format("%.2f in coins", val) or "no coins held"
    end
    task.spawn(function()
        while true do
            if isPhoneOpen and homeScreen.Visible then pcall(syncWallet); pcall(syncMusic); pcall(syncMovers) end
            task.wait(1)
        end
    end)
    syncWallet(); syncMusic()

    -- ===== boot / wake =====
    -- first open of the session: black screen, the Trench County mark scales in with a glow, then dissolves into
    -- the home screen; every open: the clock, widgets and dock rise into place one after another.
    local boot = new("Frame", { Name = "Boot", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), BorderSizePixel = 0, ZIndex = 40, Visible = false }, homeScreen)
    corner(boot, SCREEN_RADIUS)
    local mark = new("Frame", { Size = UDim2.new(0, 140, 0, 120), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.46, 0), BackgroundTransparency = 1, ZIndex = 41 }, boot)
    local markScale = new("UIScale", { Scale = 0.7 }, mark)
    local halo = new("Frame", { Size = UDim2.new(0, 120, 0, 120), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, 26), BackgroundColor3 = Color3.fromRGB(78, 216, 160), BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 41 }, mark)
    corner(halo, 60)
    local markIcon = new("ImageLabel", { BackgroundTransparency = 1, Image = IMG.pulse, ImageTransparency = 1, Size = UDim2.new(0, 52, 0, 52), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, 26), ZIndex = 42 }, mark)
    local markText = text(mark, { Text = "TRENCH COUNTY", Size = UDim2.new(1, 0, 0, 18), Position = UDim2.new(0, 0, 0, 64), TextXAlignment = Enum.TextXAlignment.Center,
        FontFace = Font.new(BS, Enum.FontWeight.ExtraBold), TextSize = 15, TextTransparency = 1, ZIndex = 42 })
    new("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.fromRGB(255, 236, 150), Color3.fromRGB(255, 168, 30)) }, markText)
    local markSub = text(mark, { Text = "powered by RBXfun", Size = UDim2.new(1, 0, 0, 12), Position = UDim2.new(0, 0, 0, 84), TextXAlignment = Enum.TextXAlignment.Center,
        TextSize = 10, TextColor3 = Color3.fromRGB(140, 150, 170), TextTransparency = 1, ZIndex = 42 })
    local bar = new("Frame", { Size = UDim2.new(0, 64, 0, 3), AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0.66, 0), BackgroundColor3 = Color3.fromRGB(255, 255, 255), BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 41 }, boot)
    corner(bar, 2)
    local barFill = new("Frame", { Size = UDim2.new(0, 0, 1, 0), BackgroundColor3 = Color3.fromRGB(240, 243, 250), BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 42 }, bar)
    corner(barFill, 2)

    local rise = { date, clock, ww, mw, tm, pill, dock }
    local rest = {}
    for i, o in ipairs(rise) do rest[i] = o.Position end
    local booted = true   -- no logo boot screen (removed by request 2026-10-18): every open is the quick wake
    local seq = 0
    local function tw(o, t, props, style, dir)
        local x = TweenService:Create(o, TweenInfo.new(t, style or Enum.EasingStyle.Quint, dir or Enum.EasingDirection.Out), props)
        x:Play()
        return x
    end
    local function wake(delay0)
        for i, o in ipairs(rise) do
            o.Position = rest[i] + UDim2.new(0, 0, 0, i == #rise and 26 or 14)
            task.delay(delay0 + (i - 1) * 0.045, function()
                tw(o, 0.55, { Position = rest[i] }, Enum.EasingStyle.Quint)
            end)
        end
    end
    Motion.boot = function()
        seq += 1
        local my = seq
        if booted then
            -- quick wake: a soft fade from black and the stagger
            boot.Visible = true; boot.BackgroundTransparency = 0.25
            mark.Visible = false; bar.Visible = false
            tw(boot, 0.35, { BackgroundTransparency = 1 })
            task.delay(0.36, function() if seq == my then boot.Visible = false end end)
            wake(0.02)
            return
        end
        booted = true
        boot.Visible = true; boot.BackgroundTransparency = 0
        mark.Visible = true; bar.Visible = true
        markScale.Scale = 0.72
        markIcon.ImageTransparency = 1; markText.TextTransparency = 1; markSub.TextTransparency = 1
        halo.BackgroundTransparency = 1; halo.Size = UDim2.new(0, 40, 0, 40)
        bar.BackgroundTransparency = 1; barFill.BackgroundTransparency = 1; barFill.Size = UDim2.new(0, 0, 1, 0)
        task.delay(0.15, function()
            if seq ~= my then return end
            tw(markScale, 0.6, { Scale = 1 }, Enum.EasingStyle.Back)
            tw(markIcon, 0.45, { ImageTransparency = 0 })
            tw(halo, 0.9, { Size = UDim2.new(0, 130, 0, 130), BackgroundTransparency = 0.88 })
            task.delay(0.25, function() tw(markText, 0.4, { TextTransparency = 0 }); tw(markSub, 0.5, { TextTransparency = 0 }) end)
            task.delay(0.35, function()
                tw(bar, 0.2, { BackgroundTransparency = 0.82 }); tw(barFill, 0.2, { BackgroundTransparency = 0 })
                tw(barFill, 0.7, { Size = UDim2.new(1, 0, 1, 0) }, Enum.EasingStyle.Quad, Enum.EasingDirection.InOut)
            end)
        end)
        task.delay(1.35, function()
            if seq ~= my then return end
            tw(halo, 0.4, { BackgroundTransparency = 1, Size = UDim2.new(0, 170, 0, 170) })
            tw(markScale, 0.4, { Scale = 1.08 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
            tw(markIcon, 0.35, { ImageTransparency = 1 }); tw(markText, 0.3, { TextTransparency = 1 }); tw(markSub, 0.3, { TextTransparency = 1 })
            tw(bar, 0.25, { BackgroundTransparency = 1 }); tw(barFill, 0.25, { BackgroundTransparency = 1 })
            tw(boot, 0.5, { BackgroundTransparency = 1 }, Enum.EasingStyle.Quad)
            wake(0.12)
            task.delay(0.55, function() if seq == my then boot.Visible = false end end)
        end)
    end
end

-- ============ APP LAUNCH ANIMATION (2026-10-17) ============
-- Opening: the app zooms out of the icon / widget that was tapped (screen-centre if opened from elsewhere).
-- Closing: the app shrinks back into where it came from while the home screen settles in behind it.
do
    local W, H = SHELL_W - 8, SHELL_H - 8          -- the screen in design units (shell minus bezel)
    local OPEN = TweenInfo.new(0.42, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
    local CLOSE = TweenInfo.new(0.3, Enum.EasingStyle.Quint, Enum.EasingDirection.In)
    local SETTLE = TweenInfo.new(0.45, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
    Motion.centerOf = function(gui)
        local sc = (phoneShell:FindFirstChild("PhoneScale") and phoneShell.PhoneScale.Scale) or 1
        local p = (gui.AbsolutePosition + gui.AbsoluteSize / 2 - contentArea.AbsolutePosition) / sc
        return Vector2.new(math.clamp(p.X, 0, W), math.clamp(p.Y, 0, H))
    end
    local function screenOf(name)
        if name == "wallet" then return walletScreen
        elseif name == "messages" then return messagesScreen
        elseif name == "tweet" then return tweetScreen
        elseif name == "music" then return musicScreen
        elseif name == "bloxfun" then return bloxfunScreen end
    end
    local function scaleOf(gui, nm)
        local s = gui:FindFirstChild(nm)
        if not s then s = Instance.new("UIScale"); s.Name = nm; s.Parent = gui end
        return s
    end
    local function centred(sc)
        sc.AnchorPoint = Vector2.new(0.5, 0.5)
        sc.Position = UDim2.new(0.5, 0, 0.5, 0)
        if not sc:FindFirstChildOfClass("UICorner") then
            local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, SCREEN_RADIUS); c.Parent = sc
        end
    end
    local current, originFor, closing = nil, {}, {}
    local baseShowApp = showApp
    showApp = function(name, ...)
        local prev = current
        local prevScreen = prev and screenOf(prev)
        if prevScreen and not prevScreen.Visible then prevScreen = nil end   -- closed some other way (e.g. an app's own back button)
        baseShowApp(name, ...)
        if name == "home" or name == nil then
            current = nil
            local hs = scaleOf(homeScreen, "HomeScale")
            hs.Scale = 1.06
            TweenService:Create(hs, SETTLE, { Scale = 1 }):Play()
            if prevScreen and isPhoneOpen then
                local o = originFor[prev] or Vector2.new(W / 2, H * 0.62)
                closing[prevScreen] = (closing[prevScreen] or 0) + 1
                local token = closing[prevScreen]
                centred(prevScreen)
                local z = prevScreen.ZIndex
                prevScreen.ZIndex = 30
                prevScreen.Visible = true
                local us = scaleOf(prevScreen, "OpenScale")
                us.Scale = 1
                TweenService:Create(us, CLOSE, { Scale = 0.14 }):Play()
                local tw = TweenService:Create(prevScreen, CLOSE, { Position = UDim2.fromOffset(o.X, o.Y) })
                tw:Play()
                tw.Completed:Connect(function()
                    if closing[prevScreen] ~= token then return end
                    if current ~= prev then prevScreen.Visible = false end
                    prevScreen.ZIndex = z
                    us.Scale = 1
                    centred(prevScreen)
                end)
            end
            return
        end
        current = name
        local sc = screenOf(name)
        if not sc then return end
        closing[sc] = (closing[sc] or 0) + 1
        local o = Motion.lastOrigin or originFor[name] or Vector2.new(W / 2, H * 0.62)
        Motion.lastOrigin = nil
        originFor[name] = o
        centred(sc)
        sc.Position = UDim2.fromOffset(o.X, o.Y)
        local us = scaleOf(sc, "OpenScale")
        us.Scale = 0.14
        TweenService:Create(us, OPEN, { Scale = 1 }):Play()
        TweenService:Create(sc, OPEN, { Position = UDim2.new(0.5, 0, 0.5, 0) }):Play()
    end
end

-- ============ SEND MESSAGE ============

-- Single send path. Both the click button and the Enter key route through

-- doSend(); a 0.2s cooldown guards against double-fires when Enter triggers

-- FocusLost AND the click event in the same frame (root cause of the

-- duplicate-DM bug where each sent message produced 2 server-side entries).

local lastSendAt = 0

local function doSend()

    if tick() - lastSendAt < 0.2 then return end

    if not currentChatUserId then return end

    local text = messagesUI.composeInput.Text

    if #text == 0 then return end

    lastSendAt = tick()

    GameEvents.PhoneMessage:FireServer(currentChatUserId, text)

    messagesUI.composeInput.Text = ""

end

sendBtn.MouseButton1Click:Connect(doSend)

messagesUI.composeInput.FocusLost:Connect(function(enterPressed)

    if enterPressed then doSend() end

end)

-- ============ POST TWEET ============

tweetTextBox:GetPropertyChangedSignal("Text"):Connect(function()

    local len = #tweetTextBox.Text

    charCount.Text = len .. "/280"

    if len > 280 then

        charCount.TextColor3 = Color3.fromRGB(255, 80, 80)

    else

        charCount.TextColor3 = Color3.fromRGB(100, 100, 120)

    end

end)

tweetBtn.MouseButton1Click:Connect(function()

    local text = tweetTextBox.Text

    if #text == 0 or #text > 280 then return end

    GameEvents.PhoneTweet:FireServer("post", text)

    tweetTextBox.Text = ""

    charCount.Text = "0/280"

    -- Refresh tweets after brief delay

    task.spawn(function()

        task.wait(0.5)

        local twts = GameEvents.PhoneGetTweets:InvokeServer()

        tweets = {}

        if twts then

            for _, t in pairs(twts) do

                table.insert(tweets, t)

            end

            table.sort(tweets, function(a, b) return (a.time or 0) > (b.time or 0) end)

        end

        if currentApp == "tweet" then updateTweets() end

    end)

end)

-- ============ PHONE TOGGLE (GTA-style slide animation) ============

local function togglePhone()

    isPhoneOpen = not isPhoneOpen
    phoneGui:SetAttribute("Open", isPhoneOpen)  -- read by CtrlLock (frees the cursor while the phone is up)
    do local ev = GameEvents:FindFirstChild("PhoneHold"); if ev then ev:FireServer(isPhoneOpen) end end  -- 3D phone in hand (PhoneService)

    if isPhoneOpen then

        -- Slide in from bottom-right with subtle 4px overshoot (Motion.BACK_OUT vocabulary)

        local slideIn = TweenService:Create(phoneShell, TweenInfo.new(0.34, Enum.EasingStyle.Back, Enum.EasingDirection.Out, 0, false, 0), {

            Position = (_G.bloxfunPhoneOpenPos and _G.bloxfunPhoneOpenPos()) or UDim2.new(1, -PHONE_RIGHT, 1, -PHONE_BOTTOM)

        })

        slideIn:Play()

        showApp("home")

        updateTime()

        if Motion and Motion.boot then Motion.boot() end

    else

        -- Slide out to bottom-right (target Y matches new 590-tall slim chassis)

        local slideOut = TweenService:Create(phoneShell, TweenInfo.new(0.26, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {

            Position = UDim2.new(1, SHELL_W + 60, 1, -PHONE_BOTTOM + (phoneShell:GetAttribute("DragY") or 0))

        })

        slideOut:Play()

    end

end

-- Exposed for the bottom-screen HUD bar in Client.lua to toggle the phone.

_G.bloxfunTogglePhone = togglePhone

-- ============ PHONE: DRAG TO MOVE (2026-10-21, user) ============
-- Grab the phone by its top edge (status bar) or the bezels and drag it anywhere on screen; it stays where you leave it
-- (offset from its usual bottom-right spot, in attributes DragX / DragY on the shell) and opens there next time.
-- Double-click an edge to put it back. Kept on screen, re-clamped when the window changes size.
;(function()
	local UIS = game:GetService("UserInputService")
	phoneGui.DisplayOrder = math.max(phoneGui.DisplayOrder, 24)   -- dragged over the gun hotbar / HUD (20) it stays on top; cards (28+) and the terminal (40) stay above it
	local function off()
		return Vector2.new(phoneShell:GetAttribute("DragX") or 0, phoneShell:GetAttribute("DragY") or 0)
	end
	local function clampOff(o)
		local V = phoneGui.AbsoluteSize
		local w, h = phoneShell.AbsoluteSize.X, phoneShell.AbsoluteSize.Y
		local xlo, ylo = math.min(w - V.X + PHONE_RIGHT, PHONE_RIGHT), math.min(h - V.Y + PHONE_BOTTOM, PHONE_BOTTOM)
		return Vector2.new(math.clamp(o.X, xlo, PHONE_RIGHT), math.clamp(o.Y, ylo, PHONE_BOTTOM))
	end
	local function openPos(o)
		return UDim2.new(1, -PHONE_RIGHT + o.X, 1, -PHONE_BOTTOM + o.Y)
	end
	_G.bloxfunPhoneOpenPos = function() return openPos(clampOff(off())) end
	local function setOff(o)
		phoneShell:SetAttribute("DragX", o.X); phoneShell:SetAttribute("DragY", o.Y)
		if phoneGui:GetAttribute("Open") then phoneShell.Position = openPos(o) end
	end

	local BZ = (BEZEL or 6) + 4
	local grips = {}
	local function grip(name, size, pos, anchor)
		local b = Instance.new("TextButton")
		b.Name = name; b.Text = ""; b.AutoButtonColor = false; b.BackgroundTransparency = 1; b.BorderSizePixel = 0
		b.Size = size; b.Position = pos; b.AnchorPoint = anchor
		b.ZIndex = 60; b.Parent = phoneShell
		table.insert(grips, b)
	end
	grip("DragTop", UDim2.new(1, -40, 0, 30), UDim2.new(0.5, 0, 0, 0), Vector2.new(0.5, 0))
	grip("DragLeft", UDim2.new(0, BZ, 1, -70), UDim2.new(0, 0, 0.5, 0), Vector2.new(0, 0.5))
	grip("DragRight", UDim2.new(0, BZ, 1, -70), UDim2.new(1, 0, 0.5, 0), Vector2.new(1, 0.5))
	grip("DragBottom", UDim2.new(1, -90, 0, BZ), UDim2.new(0.5, 0, 1, 0), Vector2.new(0.5, 1))

	local dragging, startMouse, startOff, moved
	local lastClick = 0
	for _, g in ipairs(grips) do
		g.InputBegan:Connect(function(input)
			local t = input.UserInputType
			if t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.Touch then
				dragging = input; moved = false
				startMouse = Vector2.new(input.Position.X, input.Position.Y)
				startOff = clampOff(off())
			end
		end)
		g.Activated:Connect(function()
			if moved then return end
			local now = os.clock()
			if now - lastClick < 0.35 then setOff(Vector2.zero); lastClick = 0 else lastClick = now end
		end)
	end
	UIS.InputChanged:Connect(function(input)
		if not dragging then return end
		local t = input.UserInputType
		if t == Enum.UserInputType.MouseMovement or (t == Enum.UserInputType.Touch and input == dragging) then
			local p = Vector2.new(input.Position.X, input.Position.Y)
			if (p - startMouse).Magnitude > 3 then moved = true end
			if moved then setOff(clampOff(startOff + (p - startMouse))) end
		end
	end)
	UIS.InputEnded:Connect(function(input)
		if dragging and (input.UserInputType == Enum.UserInputType.MouseButton1 or input == dragging) then dragging = nil end
	end)
	phoneGui:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		setOff(clampOff(off()))
	end)
end)()

-- ============ WALLET: SWAP SHEET ($ <-> ROL) ============
-- 2026-10-20 (user): swapping $ and ROL happens on the phone. The wallet's Swap button opens this sheet; the HUD's
-- swap chip and _G.bloxfunOpenPhoneSwap open the phone straight onto it. The rate is the live ROL/$ (Server oracle),
-- the swap itself is the server's ConvertCurrency. Own function scope: the main chunk is near Luau's local limit.
;(function()
	local GOTHAM_B = Enum.Font.GothamBold
	local BG = Color3.fromRGB(13, 13, 16)
	local CARD = WALLET_CARD or Color3.fromRGB(22, 23, 28)
	local BTN = Color3.fromRGB(28, 30, 36)
	local ACC = WALLET_ACCENT or Color3.fromRGB(182, 245, 105)
	local DIMC = WALLET_TEXT_DIM or Color3.fromRGB(150, 158, 170)
	local TXT = Color3.fromRGB(240, 242, 246)
	local RED = Color3.fromRGB(255, 120, 130)
	local GREEN = WALLET_GREEN or Color3.fromRGB(120, 240, 170)

	local rate = phoneRolUsd or 110
	local dollars, rol = 0, playerMoney or 0
	local fromDollars = true        -- paying $ for ROL (the usual first swap)
	local busy = false

	local function money(n) -- $1,234.56
		n = math.max(0, n or 0)
		local whole = math.floor(n)
		local cents = math.floor((n - whole) * 100 + 0.5)
		if cents >= 100 then whole += 1; cents -= 100 end
		local s = tostring(whole):reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", "")
		return "$" .. s .. string.format(".%02d", cents)
	end
	local function rolText(n)
		n = math.max(0, n or 0)
		if n >= 1000 then return string.format("%.2f", n) end
		if n >= 1 then return string.format("%.4f", n):gsub("0+$", ""):gsub("%.$", "") end
		return string.format("%.6f", n):gsub("0+$", ""):gsub("%.$", "")
	end
	local function corner(p, r) local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, r); c.Parent = p end
	local function label(parent, text, size, color, font, xa)
		local l = Instance.new("TextLabel")
		l.BackgroundTransparency = 1; l.Text = text; l.TextSize = size; l.TextColor3 = color; l.Font = font or GOTHAM_B
		l.TextXAlignment = xa or Enum.TextXAlignment.Left; l.Parent = parent
		return l
	end

	local sheet = Instance.new("Frame")
	sheet.Name = "SwapSheet"
	sheet.Size = UDim2.new(1, 0, 1, -40)
	sheet.Position = UDim2.new(0, 0, 1, 0)
	sheet.BackgroundColor3 = BG
	sheet.BorderSizePixel = 0
	sheet.Visible = false
	sheet.ZIndex = 20
	sheet.Parent = walletScreen
	corner(sheet, 22)
	do local s = Instance.new("UIStroke"); s.Color = Color3.fromRGB(44, 46, 54); s.Thickness = 1; s.Transparency = 0.2; s.Parent = sheet end

	local grab = Instance.new("Frame")
	grab.Size = UDim2.new(0, 34, 0, 4); grab.Position = UDim2.new(0.5, -17, 0, 7)
	grab.BackgroundColor3 = Color3.fromRGB(70, 72, 80); grab.BorderSizePixel = 0; grab.ZIndex = 21; grab.Parent = sheet
	corner(grab, 2)

	local title = label(sheet, "Swap", 16, TXT)
	title.Size = UDim2.new(1, -60, 0, 22); title.Position = UDim2.new(0, 16, 0, 18); title.ZIndex = 21

	local close = Instance.new("TextButton")
	close.Size = UDim2.new(0, 26, 0, 26); close.Position = UDim2.new(1, -36, 0, 16)
	close.BackgroundColor3 = BTN; close.Text = "\u{00D7}"; close.TextColor3 = TXT; close.Font = GOTHAM_B; close.TextSize = 16
	close.AutoButtonColor = false; close.BorderSizePixel = 0; close.ZIndex = 21; close.Parent = sheet
	corner(close, 13)

	local function card(y, caption)
		local c = Instance.new("Frame")
		c.Size = UDim2.new(1, -20, 0, 70); c.Position = UDim2.new(0, 10, 0, y)
		c.BackgroundColor3 = CARD; c.BorderSizePixel = 0; c.ZIndex = 21; c.Parent = sheet
		corner(c, 14)
		local cap = label(c, caption, 10, DIMC, Enum.Font.GothamMedium)
		cap.Size = UDim2.new(0.5, 0, 0, 14); cap.Position = UDim2.new(0, 12, 0, 9); cap.ZIndex = 22
		local chip = Instance.new("Frame")
		chip.Size = UDim2.new(0, 58, 0, 26); chip.Position = UDim2.new(1, -68, 0, 32)
		chip.BackgroundColor3 = BTN; chip.BorderSizePixel = 0; chip.ZIndex = 22; chip.Parent = c
		corner(chip, 13)
		local dot = Instance.new("Frame")
		dot.Size = UDim2.new(0, 16, 0, 16); dot.Position = UDim2.new(0, 5, 0.5, -8); dot.BorderSizePixel = 0; dot.ZIndex = 23; dot.Parent = chip
		corner(dot, 8)
		local dotTxt = label(dot, "", 9, BG, GOTHAM_B, Enum.TextXAlignment.Center)
		dotTxt.Size = UDim2.fromScale(1, 1); dotTxt.ZIndex = 24
		local cur = label(chip, "", 12, TXT)
		cur.Size = UDim2.new(1, -26, 1, 0); cur.Position = UDim2.new(0, 25, 0, 0); cur.ZIndex = 23
		local foot = label(c, "", 10, DIMC, Enum.Font.GothamMedium, Enum.TextXAlignment.Right)
		foot.Size = UDim2.new(0.62, -12, 0, 14); foot.Position = UDim2.new(0.38, 0, 0, 9); foot.ZIndex = 22
		return c, dot, dotTxt, cur, foot
	end

	local payCard, payDot, payDotTxt, payCur, payFoot = card(50, "You pay")
	local amountBox = Instance.new("TextBox")
	amountBox.Size = UDim2.new(1, -90, 0, 30); amountBox.Position = UDim2.new(0, 12, 0, 30)
	amountBox.BackgroundTransparency = 1; amountBox.Text = ""; amountBox.PlaceholderText = "0"
	amountBox.PlaceholderColor3 = Color3.fromRGB(90, 94, 104); amountBox.TextColor3 = TXT
	amountBox.Font = GOTHAM_B; amountBox.TextSize = 24; amountBox.TextXAlignment = Enum.TextXAlignment.Left
	amountBox.ClearTextOnFocus = false; amountBox.ZIndex = 22; amountBox.Parent = payCard

	local flip = Instance.new("TextButton")
	flip.Size = UDim2.new(0, 34, 0, 34); flip.Position = UDim2.new(0.5, -17, 0, 124 - 17)
	flip.BackgroundColor3 = BTN; flip.Text = "\u{21C5}"; flip.TextColor3 = ACC; flip.Font = GOTHAM_B; flip.TextSize = 16
	flip.AutoButtonColor = false; flip.BorderSizePixel = 0; flip.ZIndex = 25; flip.Parent = sheet
	corner(flip, 17)
	do local s = Instance.new("UIStroke"); s.Color = BG; s.Thickness = 4; s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border; s.Parent = flip end

	local getCard, getDot, getDotTxt, getCur, getFoot = card(128, "You receive")
	local outLabel = label(getCard, "0", 24, TXT)
	outLabel.Size = UDim2.new(1, -90, 0, 30); outLabel.Position = UDim2.new(0, 12, 0, 30); outLabel.ZIndex = 22
	outLabel.TextTruncate = Enum.TextTruncate.AtEnd

	-- quick amounts
	local quick = {}
	for i, q in ipairs({ { "25%", 0.25 }, { "50%", 0.5 }, { "Max", 1 } }) do
		local b = Instance.new("TextButton")
		b.Size = UDim2.new(1 / 3, -8, 0, 26); b.Position = UDim2.new((i - 1) / 3, 4 + (i == 1 and 6 or i == 3 and -6 or 0), 0, 210)
		b.BackgroundColor3 = BTN; b.Text = q[1]; b.TextColor3 = TXT; b.Font = Enum.Font.GothamMedium; b.TextSize = 11
		b.AutoButtonColor = false; b.BorderSizePixel = 0; b.ZIndex = 21; b.Parent = sheet
		corner(b, 13)
		quick[b] = q[2]
	end

	local rateLine = label(sheet, "", 10, DIMC, Enum.Font.GothamMedium, Enum.TextXAlignment.Center)
	rateLine.Size = UDim2.new(1, -20, 0, 14); rateLine.Position = UDim2.new(0, 10, 0, 246); rateLine.ZIndex = 21

	local go = Instance.new("TextButton")
	go.Size = UDim2.new(1, -20, 0, 42); go.Position = UDim2.new(0, 10, 0, 268)
	go.BackgroundColor3 = ACC; go.Text = "Swap"; go.TextColor3 = Color3.fromRGB(10, 14, 8); go.Font = GOTHAM_B; go.TextSize = 14
	go.AutoButtonColor = false; go.BorderSizePixel = 0; go.ZIndex = 21; go.Parent = sheet
	corner(go, 21)

	local status = label(sheet, "", 10, DIMC, Enum.Font.GothamMedium, Enum.TextXAlignment.Center)
	status.Size = UDim2.new(1, -24, 0, 30); status.Position = UDim2.new(0, 12, 0, 318); status.ZIndex = 21
	status.TextWrapped = true

	local note = label(sheet, "Trade memecoins with ROL at any PC.\nSpend $ around town.", 10, Color3.fromRGB(96, 100, 110), Enum.Font.GothamMedium, Enum.TextXAlignment.Center)
	note.Size = UDim2.new(1, -24, 0, 30); note.Position = UDim2.new(0, 12, 1, -44); note.ZIndex = 21

	local function parse()
		local t = amountBox.Text:gsub("[,%$%s]", "")
		local n = tonumber(t)
		if not n or n ~= n or n <= 0 then return nil end
		return n
	end
	local function setChip(dot, dotTxt, cur, isDollar)
		dot.BackgroundColor3 = isDollar and Color3.fromRGB(236, 190, 96) or ACC
		dotTxt.Text = isDollar and "$" or "R"
		cur.Text = isDollar and "USD" or "ROL"
	end
	local function refresh()
		setChip(payDot, payDotTxt, payCur, fromDollars)
		setChip(getDot, getDotTxt, getCur, not fromDollars)
		payFoot.Text = "Balance " .. (fromDollars and money(dollars) or (rolText(rol) .. " ROL"))
		getFoot.Text = "Balance " .. (fromDollars and (rolText(rol) .. " ROL") or money(dollars))
		rateLine.Text = "1 ROL = " .. money(rate)
		local n = parse()
		if n then
			outLabel.Text = fromDollars and rolText(n / rate) or money(n * rate):sub(2)
			outLabel.TextColor3 = TXT
		else
			outLabel.Text = "0"; outLabel.TextColor3 = Color3.fromRGB(90, 94, 104)
		end
		local have = fromDollars and dollars or rol
		local ok = n and n <= have + 1e-9
		go.BackgroundColor3 = ok and ACC or BTN
		go.TextColor3 = ok and Color3.fromRGB(10, 14, 8) or DIMC
		go.Text = busy and "Swapping..." or (n and not ok) and ("Not enough " .. (fromDollars and "$" or "ROL")) or "Swap"
	end
	local function pull()
		local ok, data = pcall(function() return GameEvents.GetPlayerData:InvokeServer() end)
		if ok and data then
			dollars = data.dollars or dollars
			rol = data.money or rol
			rate = data.rolUsdPrice or rate
		end
		refresh()
	end

	local open = false
	local function show(on)
		if on == open then return end
		open = on
		if on then
			status.Text = ""
			sheet.Visible = true
			sheet.Position = UDim2.new(0, 0, 1, 0)
			TweenService:Create(sheet, TweenInfo.new(0.32, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { Position = UDim2.new(0, 0, 0, 40) }):Play()
			refresh()
			task.spawn(pull)
		else
			amountBox:ReleaseFocus()
			local tw = TweenService:Create(sheet, TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Position = UDim2.new(0, 0, 1, 0) })
			tw:Play()
			tw.Completed:Connect(function() if not open then sheet.Visible = false end end)
		end
	end

	amountBox:GetPropertyChangedSignal("Text"):Connect(function()
		local clean = amountBox.Text:gsub("[^%d%.,]", "")
		if clean ~= amountBox.Text then amountBox.Text = clean return end
		refresh()
	end)
	flip.MouseButton1Click:Connect(function()
		local n = parse()
		fromDollars = not fromDollars
		if n then amountBox.Text = fromDollars and string.format("%.2f", n * rate) or rolText(n / rate) end
		status.Text = ""
		refresh()
	end)
	for b, share in pairs(quick) do
		b.MouseButton1Click:Connect(function()
			local have = fromDollars and dollars or rol
			if have <= 0 then return end
			local v = have * share
			if fromDollars then
				amountBox.Text = string.format("%.2f", math.floor(v * 100) / 100)
			else
				amountBox.Text = share == 1 and tostring(v) or rolText(v)
			end
		end)
	end
	close.MouseButton1Click:Connect(function() show(false) end)
	go.MouseButton1Click:Connect(function()
		if busy then return end
		local n = parse()
		if not n then status.TextColor3 = DIMC; status.Text = "Type an amount first." return end
		local have = fromDollars and dollars or rol
		if n > have + 1e-9 then return end
		n = math.min(n, have)
		busy = true; refresh()
		local dir = fromDollars and "to_rol" or "to_dollars"
		local ok, res = pcall(function() return GameEvents.ConvertCurrency:InvokeServer(dir, n) end)
		busy = false
		if ok and res and res.ok then
			local gotText = fromDollars and (rolText(n / (res.rolUsdPrice or rate)) .. " ROL") or money(n * (res.rolUsdPrice or rate))
			local paidText = fromDollars and money(n) or (rolText(n) .. " ROL")
			dollars = res.dollars or dollars; rol = res.money or rol; rate = res.rolUsdPrice or rate
			status.TextColor3 = GREEN
			status.Text = "Swapped " .. paidText .. " for " .. gotText .. "."
			amountBox.Text = ""
			if _G.bloxfunAfterTrade then pcall(_G.bloxfunAfterTrade) end
		else
			local err = ok and res and res.err or "network"
			if ok and res then dollars = res.dollars or dollars; rol = res.money or rol; rate = res.rolUsdPrice or rate end
			status.TextColor3 = RED
			status.Text = (err == "insufficient_dollars" and "Not enough $.") or (err == "insufficient_rol" and "Not enough ROL.") or "Swap failed. Try again."
		end
		refresh()
	end)

	GameEvents.RolPriceUpdate.OnClientEvent:Connect(function(p)
		if type(p) == "number" and p > 0 then rate = p; if open then refresh() end end
	end)
	GameEvents.UpdateStats.OnClientEvent:Connect(function(m, _, _, d)
		if type(m) == "number" then rol = m end
		if type(d) == "number" then dollars = d end
		if open then refresh() end
	end)
	walletScreen:GetPropertyChangedSignal("Visible"):Connect(function()
		if not walletScreen.Visible then show(false); sheet.Visible = false; open = false end
	end)

	_G.bloxfunWalletSwap = function() show(true) end
	-- open the phone (if needed), go to the wallet and pull the sheet up
	_G.bloxfunOpenPhoneSwap = function(direction)
		if direction == "to_dollars" then fromDollars = false elseif direction == "to_rol" then fromDollars = true end
		local wasOpen = isPhoneOpen
		if not isPhoneOpen then togglePhone() end
		task.delay(wasOpen and 0 or 0.45, function()
			if not isPhoneOpen then return end
			showApp("wallet")
			task.delay(0.15, function() show(true) end)
		end)
	end
end)()


-- TradeToasts (2026-10-20): open the phone on a coin's page in the RBXfun app
-- T on foot (2026-10-21, user): the RBXfun trading app on the phone; T again puts the phone away
_G.bloxfunPhoneOpenApp = function(app)
    if isPhoneOpen and currentApp == app then togglePhone() return end
    local wasOpen = isPhoneOpen
    if not isPhoneOpen then togglePhone() end
    task.delay(wasOpen and 0 or 0.45, function() if isPhoneOpen then showApp(app) end end)
end
_G.bloxfunPhoneOpenCoin = function(sym)
    local wasOpen = isPhoneOpen
    if not isPhoneOpen then togglePhone() end
    task.delay(wasOpen and 0 or 0.45, function()
        if not isPhoneOpen then return end
        showApp("bloxfun")
        task.delay(0.25, function() if bfShowDetail then bfShowDetail(sym) end end)
    end)
end

-- ============ KEYBOARD INPUT ============

UserInputService.InputBegan:Connect(function(input, gameProcessed)

    if gameProcessed then return end

    -- Press B to toggle phone (like GTA)

    if input.KeyCode == Enum.KeyCode.B then

        togglePhone()

    -- Press Escape to close phone

    elseif input.KeyCode == Enum.KeyCode.Escape and isPhoneOpen then

        if currentApp then

            showApp("home")

        else

            togglePhone()

        end

    end

end)

-- ============ SERVER EVENT HANDLERS ============

GameEvents.UpdateStats.OnClientEvent:Connect(function(money, points, job)

    playerMoney = money

    playerPoints = points

    playerJob = job

    if currentApp == "wallet" then updateWallet() end

end)

-- Throttle wallet redraws driven by MarketUpdate so we don't thrash the GUI.

local lastWalletRefresh = 0

task.spawn(function()

    while true do

        task.wait(2)

        if currentApp == "wallet" and (tick() - lastWalletRefresh) > 1.9 then

            lastWalletRefresh = tick()

            pcall(updateWallet)

        end

    end

end)

-- Refresh wallet immediately when this player's portfolio changes (any trade).

GameEvents.TradeOccurred.OnClientEvent:Connect(function(payload)

    if not payload or payload.who ~= player.Name then return end

    -- Re-pull player data because server only fires money/points/job in UpdateStats,

    -- not the portfolio map — so we need a fresh snapshot to know our token balances.

    task.spawn(function()

        local data = GameEvents.GetPlayerData:InvokeServer()

        if data then

            playerMoney = data.money or playerMoney

            playerPoints = data.points or playerPoints

            playerJob = data.job or playerJob

            playerPortfolio = data.portfolio or {}

        end

        if currentApp == "wallet" then pcall(updateWallet) end

    end)

end)

-- Also refresh when a coin launches (dev gets initial tokens).

GameEvents.LaunchedCoin.OnClientEvent:Connect(function(payload)

    if not payload or not payload.snapshot then return end

    if payload.snapshot.launcher == player.UserId then

        task.spawn(function()

            local data = GameEvents.GetPlayerData:InvokeServer()

            if data then

                playerMoney = data.money or playerMoney

                playerPortfolio = data.portfolio or {}

            end

            if currentApp == "wallet" then pcall(updateWallet) end

        end)

    end

end)

-- Receive new message in real-time

GameEvents.PhoneMessage.OnClientEvent:Connect(function(msg)

    -- Dedupe: ignore a message we've already recorded (prevents duplicate-DM flooding)

    if not addMessageUnique(msg) then return end

    bucketMessage(msg, true)

    refreshUnreadBadge()

    -- Refresh visible UI

    if currentApp == "messages" then

        if currentChatUserId then

            local otherId = (msg.from == localPlayerId) and msg.to or msg.from

            if otherId == currentChatUserId then

                -- Mark this conversation read (we're looking at it)

                local conv = conversations[currentChatUserId]

                if conv and conv.unread > 0 then

                    unreadTotal = math.max(0, unreadTotal - conv.unread)

                    conv.unread = 0

                    refreshUnreadBadge()

                end

                updateThread()

            end

        else

            updateConvList()

        end

    end

    -- Surface incoming messages through the Dynamic Island (not our own echoes)

    if msg.from ~= localPlayerId then

        dynamicIsland:show("messages", msg.fromName or "Message", msg.text or "", colorFromName(msg.fromName or "Message"))

    end

end)

-- Receive new tweet or like in real-time

GameEvents.PhoneTweet.OnClientEvent:Connect(function(action, data)

    if action == "new" then

        table.insert(tweets, 1, data)

        if #tweets > 50 then table.remove(tweets) end

        if currentApp == "tweet" then updateTweets() end

    elseif action == "like" then

        -- Update like count for specific tweet

        for _, tw in ipairs(tweets) do

            if tw.index == data.index then

                tw.likes = data.likes

                break

            end

        end

        if currentApp == "tweet" then updateTweets() end

    end

end)

-- ============ TIME UPDATE LOOP ============

task.spawn(function()

    while true do

        task.wait(30)

        updateTime()

    end

end)

-- ============ INITIALIZE ============

-- Enforce that every app screen clips its contents to the screen's rounded

-- corners so a child element can NEVER bleed past the phone's silhouette.

-- This is a defensive sweep (cheap, idempotent): future screen additions

-- inherit the same guarantee automatically via DescendantAdded below.

do

    local function clipScreen(c)

        if c and c:IsA("GuiObject") and c.Parent == contentArea then

            c.ClipsDescendants = true

        end

    end

    for _, c in ipairs(contentArea:GetChildren()) do clipScreen(c) end

    contentArea.ChildAdded:Connect(clipScreen)

end

task.spawn(function()

    task.wait(3)

    pcall(updateTime)

    pcall(updateWallet)

end)

print("Cell phone UI loaded!")

end)()
