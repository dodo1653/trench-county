local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")

local player = Players.LocalPlayer
local GameEvents = ReplicatedStorage:WaitForChild("GameEvents")

-- ============ BRAND / AXIOM PALETTE ============
-- The PC Pulse terminal uses Axiom's near-black + lime/teal aesthetic.
-- No purple/magenta anywhere on this surface — the only place the Solana brand
-- gradient still appears is the SolMark glyph itself (used inline next to
-- balances) and the launch token surface (which is themed pump.fun-mint).
local SolMark = require(ReplicatedStorage:WaitForChild("SolMark"))
local BondingCurve = require(ReplicatedStorage:WaitForChild("BondingCurve"))

local BG_DARK = Color3.fromRGB(6, 9, 16)            -- terminal page: near-black navy
local BG_PANEL = Color3.fromRGB(9, 13, 22)          -- columns / panels
local BG_CARD = Color3.fromRGB(9, 13, 22)           -- rows sit flush in their column, separated by hairlines
local BG_CARD_HOVER = Color3.fromRGB(14, 20, 33)
local BG_INPUT = Color3.fromRGB(13, 18, 30)
local STROKE_DIM = Color3.fromRGB(21, 28, 43)       -- hairlines
local STROKE_BRIGHT = Color3.fromRGB(34, 44, 66)
local TEXT_PRIMARY = Color3.fromRGB(226, 231, 241)
local TEXT_DIM = Color3.fromRGB(118, 128, 150)
local TEXT_FAINT = Color3.fromRGB(70, 80, 102)
-- Calm accents (website family, slightly muted so nothing glares on the dark ground)
local ACCENT_LIME = Color3.fromRGB(70, 196, 172)    -- up / buy / progress
local ACCENT_TEAL = Color3.fromRGB(86, 122, 226)    -- primary accent (blue)
local COL_GREEN = ACCENT_LIME
local COL_RED = Color3.fromRGB(226, 100, 116)       -- down / sell
local COL_AMBER = Color3.fromRGB(232, 186, 64)      -- final stretch
local COL_BLUE = Color3.fromRGB(86, 122, 226)
local COL_FIRE = Color3.fromRGB(226, 140, 92)
-- Legacy aliases kept so existing call sites compile during the transition.
local SOL_GRAD_TEAL = ACCENT_TEAL
local SOL_GRAD_PURPLE = ACCENT_LIME
local SOL_GRAD_MAGENTA = ACCENT_TEAL

-- No-op gradient applier kept so legacy call sites compile.
local function applySolGradient(_label) end

-- Inline text fallback for the fake-ROL currency mark. Used only in tight
-- contexts (form-field labels, inline string concat). The visible HUD balance
-- uses an actual SolMark Frame glyph rendered next to the value.
local FAKE_SOL_GLYPH = "ROL"

-- Number formatter: returns just the number, no prefix glyph. The SolMark Frame
-- is rendered separately wherever a currency-marked value is shown.
local function formatSol(n)
    if not n then return "0" end
    local abs = math.abs(n)
    if abs >= 1e6 then return string.format("%.2fM", n / 1e6) end
    if abs >= 1e3 then return string.format("%.2fK", n / 1e3) end
    if abs >= 1 then return string.format("%.2f", n) end
    if abs >= 0.01 then return string.format("%.3f", n) end
    return string.format("%.5f", n)
end

local function formatCompact(n)
    if not n then return "0" end
    local abs = math.abs(n)
    if abs >= 1e9 then return string.format("%.2fB", n / 1e9) end
    if abs >= 1e6 then return string.format("%.2fM", n / 1e6) end
    if abs >= 1e3 then return string.format("%.2fK", n / 1e3) end
    if abs >= 1 then return string.format("%.2f", n) end
    if abs >= 0.01 then return string.format("%.4f", n) end
    if abs >= 0.001 then return string.format("%.5f", n) end
    if abs == 0 then return "0.00" end
    local sign = n < 0 and "-" or ""
    local s = string.format("%.20f", abs)
    local _, decimals = s:match("^(%d+)%.(%d+)$")
    if not decimals then return string.format("%.6f", n) end
    local zeros, rest = decimals:match("^(0*)([1-9].*)$")
    if not zeros or not rest then return string.format("%.6f", n) end
    local sub = {["0"]="\u{2080}",["1"]="\u{2081}",["2"]="\u{2082}",["3"]="\u{2083}",["4"]="\u{2084}",
                 ["5"]="\u{2085}",["6"]="\u{2086}",["7"]="\u{2087}",["8"]="\u{2088}",["9"]="\u{2089}"}
    local sig = rest:sub(1, 4):gsub("0+$","")
    if sig == "" then sig = rest:sub(1, 1) end
    if #zeros >= 4 then
        local subZeros = ""
        for d in tostring(#zeros):gmatch(".") do subZeros = subZeros .. (sub[d] or d) end
        return sign .. "0.0" .. subZeros .. sig
    end
    return sign .. "0." .. zeros .. sig
end

local function formatAge(launchedAt)
    if not launchedAt then return "?" end
    local s = math.max(0, os.time() - launchedAt)
    if s < 60 then return s .. "s" end
    if s < 3600 then return math.floor(s / 60) .. "m" end
    if s < 86400 then return string.format("%dh %dm", math.floor(s / 3600), math.floor((s % 3600) / 60)) end
    return math.floor(s / 86400) .. "d"
end

local function pctColor(p)
    if p >= 0.30 then return COL_RED end
    if p >= 0.15 then return COL_AMBER end
    return COL_GREEN
end

-- ============ CLICK SFX ============
-- Soft tap on every TextButton click + accent confirm sound for buy/sell/etc.
-- Wrapped in do/end so the helper internals don't eat file-scope locals
-- (Luau's 200-local-per-chunk limit is already very tight here).
do
    local SoundService = game:GetService("SoundService")
    local sfxFolder = SoundService:FindFirstChild("BloxSfx") or Instance.new("Folder")
    sfxFolder.Name = "BloxSfx"
    sfxFolder.Parent = SoundService

    local function makeSfx(name, assetId, volume)
        local existing = sfxFolder:FindFirstChild(name)
        if existing then return existing end
        local snd = Instance.new("Sound")
        snd.Name = name
        snd.SoundId = "rbxassetid://" .. assetId
        snd.Volume = volume
        snd.Parent = sfxFolder
        return snd
    end

    local sfxTap = makeSfx("UiTap", "9080355704", 0.35)
    local sfxConfirm = makeSfx("UiConfirm", "9118821026", 0.45)
    local sfxError = makeSfx("UiError", "550209561", 0.4)

    local function pickSound(kind)
        if kind == "confirm" then return sfxConfirm end
        if kind == "error" then return sfxError end
        return sfxTap
    end

    local Debris = game:GetService("Debris")
    local function playClick(kind)
        local snd = pickSound(kind)
        local clone = snd:Clone()
        clone.Parent = sfxFolder
        clone:Play()
        Debris:AddItem(clone, 1.5)
    end

    local function clickKindFor(btn)
        local txt = (btn.Text or ""):lower()
        if txt:find("confirm") or txt:find("buy") or txt:find("sell")
           or txt:find("launch") or txt:find("deposit") or txt:find("withdraw") then
            return "confirm"
        end
        return "tap"
    end

    local function bindClickSfx(btn)
        if not btn:IsA("TextButton") and not btn:IsA("ImageButton") then return end
        if btn:GetAttribute("BloxSfxBound") then return end
        btn:SetAttribute("BloxSfxBound", true)
        btn.MouseButton1Click:Connect(function()
            playClick(clickKindFor(btn))
        end)
    end

    task.defer(function()
        local pg = game.Players.LocalPlayer:WaitForChild("PlayerGui")
        for _, d in ipairs(pg:GetDescendants()) do
            bindClickSfx(d)
        end
        pg.DescendantAdded:Connect(bindClickSfx)
    end)
end


-- ============ IDENTICON RENDERER ============
-- Token icons on cards, in the trade modal, and as the launch preview
-- in the trade modal, and as the launch preview.
local function renderIdenticon(parent, seed, hue1, hue2)
    -- coin icons are the website's Roblox heads (ReplicatedStorage.CoinHead), same seed -> same head
    require(ReplicatedStorage:WaitForChild("CoinHead")).render(parent, seed, hue1, hue2)
end

local termPanels = { history = {} }

-- ============ STATE ============
local isSeatedAtPC = false
local currentStationId = nil
local isTradingOpen = false
local playerMoney = 0      -- ROL balance
local playerDollars = 0    -- $ balance (the wallet you spawn with)
local playerPoints = 0
local rolUsdPrice = 110    -- live rate from server (broadcast via RolPriceUpdate)
local rolPriceListeners = {} -- callbacks invoked when rolUsdPrice changes (for MC redraws)
local playerJob = "Newcomer"
local playerPortfolio = {}
local playerCostBasis = {} -- {symbol = total SOL spent (weighted-avg cost basis)}
local playerExitBasis  = {} -- {symbol = lifetime ROL received from sells (clears on full close)}
local playerExitTokens = {} -- {symbol = lifetime tokens sold       (clears on full close)}
local marketData = {} -- symbol -> snapshot
local selectedSymbol = nil
local trendingMap = {} -- symbol -> until-timestamp (for tweet hype flame)
local playerSavings = 0
local bankUIOpen = false
local bankInteractPart = nil
local bankMode = "FULL" -- "FULL" or "ATM"
local connectBankPrompt -- forward-declared, assigned inside BANK UI scope
local refreshBankUI    -- forward-declared, assigned inside BANK UI scope
local connectClothingPrompt -- forward-declared, assigned inside GREYS UI scope

-- ROL → USD MC formatter. All marketcap UI uses this so values track the live rate.
local function formatMcUsd(rol)
    return "$" .. formatCompact((rol or 0) * (rolUsdPrice or 90))
 end

-- ============ REQUEST INITIAL DATA ============
task.spawn(function()
    local data = GameEvents.GetPlayerData:InvokeServer()
    if data then
        playerMoney = data.money
        playerDollars = data.dollars or 0
        rolUsdPrice = data.rolUsdPrice or rolUsdPrice
        playerPoints = data.points
        playerJob = data.job
        playerPortfolio = data.portfolio or {}
        playerCostBasis = data.costBasis or {}
        playerExitBasis  = data.exitBasis  or {}
        playerExitTokens = data.exitTokens or {}; _G.TCClosedPos = data.closedPos or {}
        playerSavings = data.savings or 0
    end
    -- HUD was built before init data arrived; refresh chips now that
    -- playerDollars/Money/Job are populated. Deferred because updateHUD is
    -- declared later in the file.
    task.defer(function() if updateHUD then updateHUD() end end)
    local mkt = GameEvents.GetMarketData:InvokeServer()
    if mkt then marketData = mkt end
end)

-- ============ HUD ============
local playerGui = player:WaitForChild("PlayerGui")

local hud = Instance.new("ScreenGui")
hud.Name = "BloxHud"
hud.ResetOnSpawn = false
hud.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
hud.Parent = playerGui

-- ============ HUD CHIPS — premium obsidian + gold trim ============
-- All three chips (ROL, $, Role) share a single style spec so the bar reads
-- as one unit at the top of the screen. Warm-black body, antique gold stroke,
-- gold-toned labels.
local hudChips = {}
do
    local CHIP_BG = Color3.fromRGB(14, 12, 10)           -- warm obsidian
    local CHIP_STROKE = Color3.fromRGB(168, 124, 48)     -- antique gold
    local CHIP_HEIGHT = 36
    local GOLD_TEXT = Color3.fromRGB(232, 196, 108)       -- polished gold for primary values
    local GOLD_DIM  = Color3.fromRGB(138, 108, 52)        -- muted gold for kicker labels
    local GOLD_DOT  = Color3.fromRGB(255, 208, 66)        -- bright gold dot

    local function makeChip(name, width, x, y)
        local f = Instance.new("Frame")
        f.Name = name
        f.Size = UDim2.new(0, width, 0, CHIP_HEIGHT)
        f.Position = UDim2.new(x.scale, x.offset, y.scale, y.offset)
        f.BackgroundColor3 = CHIP_BG
        f.BackgroundTransparency = 0.05
        f.BorderSizePixel = 0
        f.Parent = hud
        local c = Instance.new("UICorner")
        c.CornerRadius = UDim.new(0, 10)
        c.Parent = f
        local st = Instance.new("UIStroke")
        st.Color = CHIP_STROKE
        st.Thickness = 1
        st.Transparency = 0.18
        st.Parent = f
        local grd = Instance.new("UIGradient")
        grd.Color = ColorSequence.new({
            ColorSequenceKeypoint.new(0, Color3.fromRGB(22, 18, 14)),
            ColorSequenceKeypoint.new(1, Color3.fromRGB(8, 7, 6)),
        })
        grd.Rotation = 90
        grd.Parent = f
        return f
    end

    -- Money (ROL) chip — top right, rightmost
    local moneyFrame = makeChip("MoneyFrame", 168, {scale=1, offset=-188}, {scale=0, offset=18})

    local moneyGlyph = SolMark.build(moneyFrame, UDim2.new(0, 16, 0, 16), { name = "MoneyGlyph" })
    moneyGlyph.Position = UDim2.new(0, 10, 0.5, -8)
    moneyGlyph.ZIndex = 2

    local moneyLabel = Instance.new("TextLabel")
    moneyLabel.Name = "MoneyLabel"
    moneyLabel.Size = UDim2.new(1, -64, 1, 0)
    moneyLabel.Position = UDim2.new(0, 32, 0, 0)
    moneyLabel.BackgroundTransparency = 1
    moneyLabel.Text = "0"
    moneyLabel.TextColor3 = GOLD_TEXT
    moneyLabel.TextXAlignment = Enum.TextXAlignment.Right
    moneyLabel.Font = Enum.Font.GothamBold
    moneyLabel.TextSize = 15
    moneyLabel.Parent = moneyFrame

    local moneySuffix = Instance.new("TextLabel")
    moneySuffix.Name = "MoneySuffix"
    moneySuffix.Size = UDim2.new(0, 28, 1, 0)
    moneySuffix.Position = UDim2.new(1, -34, 0, 0)
    moneySuffix.BackgroundTransparency = 1
    moneySuffix.Text = "ROL"
    moneySuffix.TextColor3 = GOLD_DIM
    moneySuffix.TextXAlignment = Enum.TextXAlignment.Right
    moneySuffix.Font = Enum.Font.GothamBold
    moneySuffix.TextSize = 10
    moneySuffix.Parent = moneyFrame

    -- USD ($) chip — left of ROL chip. Repurposed from the old PTS chip; this is
    -- the wallet the user spawns with ($250) and the unit MC is denominated in.
    local pointsFrame = makeChip("PointsFrame", 120, {scale=1, offset=-356}, {scale=0, offset=18})

    local dollarGlyph = Instance.new("TextLabel")
    dollarGlyph.Name = "DollarGlyph"
    dollarGlyph.Size = UDim2.new(0, 16, 0, 16)
    dollarGlyph.Position = UDim2.new(0, 8, 0.5, -8)
    dollarGlyph.BackgroundTransparency = 1
    dollarGlyph.Text = "$"
    dollarGlyph.TextColor3 = GOLD_TEXT
    dollarGlyph.Font = Enum.Font.GothamBold
    dollarGlyph.TextSize = 16
    dollarGlyph.TextXAlignment = Enum.TextXAlignment.Center
    dollarGlyph.TextYAlignment = Enum.TextYAlignment.Center
    dollarGlyph.ZIndex = 2
    dollarGlyph.Parent = pointsFrame

    local pointsLabel = Instance.new("TextLabel")
    pointsLabel.Name = "PointsLabel"
    pointsLabel.Size = UDim2.new(1, -48, 1, 0)
    pointsLabel.Position = UDim2.new(0, 28, 0, 0)
    pointsLabel.BackgroundTransparency = 1
    pointsLabel.Text = "0"
    pointsLabel.TextColor3 = GOLD_TEXT
    pointsLabel.TextXAlignment = Enum.TextXAlignment.Right
    pointsLabel.Font = Enum.Font.GothamBold
    pointsLabel.TextSize = 15
    pointsLabel.Parent = pointsFrame

    local pointsSuffix = Instance.new("TextLabel")
    pointsSuffix.Name = "PointsSuffix"
    pointsSuffix.Size = UDim2.new(0, 24, 1, 0)
    pointsSuffix.Position = UDim2.new(1, -32, 0, 0)
    pointsSuffix.BackgroundTransparency = 1
    pointsSuffix.Text = ""
    pointsSuffix.TextColor3 = TEXT_FAINT
    pointsSuffix.TextXAlignment = Enum.TextXAlignment.Right
    pointsSuffix.Font = Enum.Font.GothamBold
    pointsSuffix.TextSize = 10
    pointsSuffix.Parent = pointsFrame

    -- Job / Role chip — top left
    local jobFrame = makeChip("JobFrame", 168, {scale=0, offset=20}, {scale=0, offset=18})

    -- Small accent dot on the left so the role chip reads as a status indicator
    local jobDot = Instance.new("Frame")
    jobDot.Name = "Dot"
    jobDot.Size = UDim2.new(0, 6, 0, 6)
    jobDot.Position = UDim2.new(0, 12, 0.5, -3)
    jobDot.BackgroundColor3 = GOLD_DOT
    jobDot.BorderSizePixel = 0
    jobDot.Parent = jobFrame

    local jobDotCorner = Instance.new("UICorner")
    jobDotCorner.CornerRadius = UDim.new(1, 0)
    jobDotCorner.Parent = jobDot

    local jobLabelKicker = Instance.new("TextLabel")
    jobLabelKicker.Size = UDim2.new(0, 30, 1, 0)
    jobLabelKicker.Position = UDim2.new(0, 24, 0, 0)
    jobLabelKicker.BackgroundTransparency = 1
    jobLabelKicker.Text = "RANK"
    jobLabelKicker.TextColor3 = GOLD_DIM
    jobLabelKicker.TextXAlignment = Enum.TextXAlignment.Left
    jobLabelKicker.Font = Enum.Font.GothamBold
    jobLabelKicker.TextSize = 10
    jobLabelKicker.Parent = jobFrame

    local jobLabel = Instance.new("TextLabel")
    jobLabel.Size = UDim2.new(1, -68, 1, 0)
    jobLabel.Position = UDim2.new(0, 60, 0, 0)
    jobLabel.BackgroundTransparency = 1
    jobLabel.Text = "Newcomer"
    jobLabel.TextColor3 = GOLD_TEXT
    jobLabel.TextXAlignment = Enum.TextXAlignment.Left
    jobLabel.Font = Enum.Font.GothamBold
    jobLabel.TextSize = 13
    jobLabel.TextTruncate = Enum.TextTruncate.AtEnd
    jobLabel.Parent = jobFrame

    hudChips.moneyLabel = moneyLabel
    hudChips.pointsLabel = pointsLabel
    hudChips.jobLabel = jobLabel
end

-- ============ SWAP BUTTON ($ ↔ ROL) + CONVERT MODAL ============
-- Wrapped in do/end to scope the modal's locals — the chunk is already near the
-- 200-register limit. Listener closures keep convertModal/refreshConvertModal
-- alive after the block exits.
do
-- Tiny pill nestled between the $ chip and the ROL chip; clicking opens the
-- convert modal. Mirrors the chip pill style so the bar reads as one unit.
local swapBtn = Instance.new("TextButton")
swapBtn.Name = "SwapBtn"
swapBtn.Size = UDim2.new(0, 32, 0, 32)
swapBtn.Position = UDim2.new(1, -228, 0, 20)
swapBtn.BackgroundColor3 = Color3.fromRGB(236, 190, 96)
swapBtn.BackgroundTransparency = 0
swapBtn.Text = "\u{21C4}"
swapBtn.TextColor3 = Color3.fromRGB(46, 32, 14)
swapBtn.Font = Enum.Font.GothamBold
swapBtn.TextSize = 16
swapBtn.AutoButtonColor = false
swapBtn.BorderSizePixel = 0
swapBtn.Parent = hud
do
    local c = Instance.new("UICorner")
    c.CornerRadius = UDim.new(0, 10)
    c.Parent = swapBtn
    local st = Instance.new("UIStroke")
    st.Color = Color3.fromRGB(212, 162, 56)
    st.Thickness = 1
    st.Transparency = 0.18
    st.Parent = swapBtn
    local grd = Instance.new("UIGradient")
    grd.Color = ColorSequence.new({
        ColorSequenceKeypoint.new(0, Color3.fromRGB(250, 216, 128)),
        ColorSequenceKeypoint.new(1, Color3.fromRGB(214, 166, 74)),
    })
    grd.Rotation = 90
    grd.Parent = swapBtn
end

-- ============ CONVERT MODAL ============
-- Two-row swap UI: "From" field with currency tag, "To" field (computed live
-- from the live rolUsdPrice). Confirm calls the server ConvertCurrency RF.
local convertModal = Instance.new("Frame")
convertModal.Name = "ConvertModal"
convertModal.Size = UDim2.new(0, 360, 0, 320)
convertModal.Position = UDim2.new(0.5, -180, 0.5, -160)
convertModal.BackgroundColor3 = Color3.fromRGB(14, 18, 24)
convertModal.BorderSizePixel = 0
convertModal.Visible = false
convertModal.ZIndex = 50
convertModal.Parent = hud
do
    local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, 14); c.Parent = convertModal
    local st = Instance.new("UIStroke"); st.Color = Color3.fromRGB(48, 56, 72); st.Thickness = 1; st.Transparency = 0.3; st.Parent = convertModal
end

local cmDim = Instance.new("TextButton")
cmDim.Name = "ConvertDim"
cmDim.Size = UDim2.new(1, 0, 1, 0)
cmDim.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
cmDim.BackgroundTransparency = 0.55
cmDim.Text = ""
cmDim.AutoButtonColor = false
cmDim.BorderSizePixel = 0
cmDim.Visible = false
cmDim.ZIndex = 49
cmDim.Parent = hud

local cmHeader = Instance.new("TextLabel")
cmHeader.Size = UDim2.new(1, -24, 0, 28)
cmHeader.Position = UDim2.new(0, 16, 0, 12)
cmHeader.BackgroundTransparency = 1
cmHeader.Text = "Swap"
cmHeader.TextColor3 = Color3.fromRGB(230, 235, 245)
cmHeader.TextXAlignment = Enum.TextXAlignment.Left
cmHeader.Font = Enum.Font.GothamBold
cmHeader.TextSize = 18
cmHeader.ZIndex = 51
cmHeader.Parent = convertModal

local cmRate = Instance.new("TextLabel")
cmRate.Size = UDim2.new(1, -24, 0, 14)
cmRate.Position = UDim2.new(0, 16, 0, 38)
cmRate.BackgroundTransparency = 1
cmRate.Text = "1 ROL \u{2248} $110.00"
cmRate.TextColor3 = Color3.fromRGB(150, 160, 175)
cmRate.TextXAlignment = Enum.TextXAlignment.Left
cmRate.Font = Enum.Font.Gotham
cmRate.TextSize = 11
cmRate.ZIndex = 51
cmRate.Parent = convertModal

local cmClose = Instance.new("TextButton")
cmClose.Size = UDim2.new(0, 28, 0, 28)
cmClose.Position = UDim2.new(1, -36, 0, 12)
cmClose.BackgroundColor3 = Color3.fromRGB(32, 38, 50)
cmClose.Text = "\u{2715}"
cmClose.TextColor3 = Color3.fromRGB(220, 225, 235)
cmClose.Font = Enum.Font.GothamBold
cmClose.TextSize = 14
cmClose.AutoButtonColor = false
cmClose.BorderSizePixel = 0
cmClose.ZIndex = 52
cmClose.Parent = convertModal
do local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, 8); c.Parent = cmClose end

-- Convert direction: "to_rol" (default) means $ → ROL.
local cmDirection = "to_rol"

local function makeConvertRow(parent, name, yOff)
    local row = Instance.new("Frame")
    row.Name = name
    row.Size = UDim2.new(1, -32, 0, 76)
    row.Position = UDim2.new(0, 16, 0, yOff)
    row.BackgroundColor3 = Color3.fromRGB(20, 24, 32)
    row.BorderSizePixel = 0
    row.ZIndex = 51
    row.Parent = parent
    do local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, 10); c.Parent = row end
    local labelTop = Instance.new("TextLabel")
    labelTop.Size = UDim2.new(0.5, -12, 0, 14)
    labelTop.Position = UDim2.new(0, 12, 0, 8)
    labelTop.BackgroundTransparency = 1
    labelTop.TextColor3 = Color3.fromRGB(150, 160, 175)
    labelTop.TextXAlignment = Enum.TextXAlignment.Left
    labelTop.Font = Enum.Font.GothamBold
    labelTop.TextSize = 11
    labelTop.ZIndex = 52
    labelTop.Parent = row
    local balance = Instance.new("TextLabel")
    balance.Size = UDim2.new(0.5, -12, 0, 14)
    balance.Position = UDim2.new(0.5, 0, 0, 8)
    balance.BackgroundTransparency = 1
    balance.TextColor3 = Color3.fromRGB(150, 160, 175)
    balance.TextXAlignment = Enum.TextXAlignment.Right
    balance.Font = Enum.Font.Gotham
    balance.TextSize = 11
    balance.ZIndex = 52
    balance.Parent = row
    local tag = Instance.new("TextLabel")
    tag.Size = UDim2.new(0, 60, 0, 32)
    tag.Position = UDim2.new(0, 12, 0, 28)
    tag.BackgroundColor3 = Color3.fromRGB(30, 34, 46)
    tag.BorderSizePixel = 0
    tag.TextColor3 = Color3.fromRGB(230, 235, 245)
    tag.Font = Enum.Font.GothamBold
    tag.TextSize = 14
    tag.ZIndex = 52
    tag.Parent = row
    do local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, 8); c.Parent = tag end
    local input = Instance.new("TextBox")
    input.Size = UDim2.new(1, -88, 0, 32)
    input.Position = UDim2.new(0, 80, 0, 28)
    input.BackgroundColor3 = Color3.fromRGB(28, 32, 42)
    input.BorderSizePixel = 0
    input.Text = "0"
    input.PlaceholderText = "0"
    input.TextColor3 = Color3.fromRGB(230, 235, 245)
    input.PlaceholderColor3 = Color3.fromRGB(110, 120, 135)
    input.TextXAlignment = Enum.TextXAlignment.Right
    input.Font = Enum.Font.GothamBold
    input.TextSize = 16
    input.ClearTextOnFocus = false
    input.ZIndex = 52
    input.Parent = row
    do local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, 8); c.Parent = input end
    do
        local p = Instance.new("UIPadding")
        p.PaddingRight = UDim.new(0, 10)
        p.PaddingLeft = UDim.new(0, 10)
        p.Parent = input
    end
    return { row = row, labelTop = labelTop, balance = balance, tag = tag, input = input }
end

local cmFrom = makeConvertRow(convertModal, "From", 60)
local cmTo = makeConvertRow(convertModal, "To", 144)
cmFrom.labelTop.Text = "From"
cmTo.labelTop.Text = "To"
cmTo.input.TextEditable = false
cmTo.input.TextColor3 = Color3.fromRGB(150, 160, 175)

-- Direction flip button between rows.
local cmFlip = Instance.new("TextButton")
cmFlip.Size = UDim2.new(0, 32, 0, 32)
cmFlip.Position = UDim2.new(0.5, -16, 0, 130)
cmFlip.BackgroundColor3 = Color3.fromRGB(28, 200, 140)
cmFlip.Text = "\u{2193}"
cmFlip.TextColor3 = Color3.fromRGB(8, 12, 14)
cmFlip.Font = Enum.Font.GothamBold
cmFlip.TextSize = 18
cmFlip.AutoButtonColor = false
cmFlip.BorderSizePixel = 0
cmFlip.ZIndex = 53
cmFlip.Parent = convertModal
do local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, 16); c.Parent = cmFlip end

local cmConfirm = Instance.new("TextButton")
cmConfirm.Size = UDim2.new(1, -32, 0, 40)
cmConfirm.Position = UDim2.new(0, 16, 0, 236)
cmConfirm.BackgroundColor3 = Color3.fromRGB(28, 200, 140)
cmConfirm.Text = "Swap"
cmConfirm.TextColor3 = Color3.fromRGB(8, 12, 14)
cmConfirm.Font = Enum.Font.GothamBold
cmConfirm.TextSize = 16
cmConfirm.AutoButtonColor = false
cmConfirm.BorderSizePixel = 0
cmConfirm.ZIndex = 51
cmConfirm.Parent = convertModal
do local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, 10); c.Parent = cmConfirm end

local cmStatus = Instance.new("TextLabel")
cmStatus.Size = UDim2.new(1, -32, 0, 16)
cmStatus.Position = UDim2.new(0, 16, 0, 284)
cmStatus.BackgroundTransparency = 1
cmStatus.Text = ""
cmStatus.TextColor3 = Color3.fromRGB(200, 90, 100)
cmStatus.TextXAlignment = Enum.TextXAlignment.Left
cmStatus.Font = Enum.Font.Gotham
cmStatus.TextSize = 11
cmStatus.ZIndex = 51
cmStatus.Parent = convertModal

local function refreshConvertModal()
    cmRate.Text = string.format("1 ROL \u{2248} $%.2f", rolUsdPrice or 90)
    if cmDirection == "to_rol" then
        cmFrom.tag.Text = "$"
        cmTo.tag.Text = "ROL"
        cmFrom.balance.Text = "bal: $" .. formatCompact(playerDollars or 0)
        cmTo.balance.Text = "bal: " .. formatCompact(playerMoney or 0) .. " ROL"
    else
        cmFrom.tag.Text = "ROL"
        cmTo.tag.Text = "$"
        cmFrom.balance.Text = "bal: " .. formatCompact(playerMoney or 0) .. " ROL"
        cmTo.balance.Text = "bal: $" .. formatCompact(playerDollars or 0)
    end
    local amt = tonumber(cmFrom.input.Text) or 0
    if amt < 0 then amt = 0 end
    local rate = rolUsdPrice or 90
    local converted
    if cmDirection == "to_rol" then
        converted = amt / rate
        cmTo.input.Text = string.format("%.4f", converted)
    else
        converted = math.max(0, amt * rate - 2)   -- $2 fee on ROL -> $ (2026-10-21)
        cmTo.input.Text = string.format("%.2f", converted)
    end
end

cmFrom.input.Changed:Connect(function(prop)
    if prop == "Text" then refreshConvertModal() end
end)

cmFlip.MouseButton1Click:Connect(function()
    cmDirection = (cmDirection == "to_rol") and "to_dollars" or "to_rol"
    cmFrom.input.Text = "0"
    refreshConvertModal()
end)

local function openConvert()
    cmStatus.Text = ""
    cmFrom.input.Text = "0"
    refreshConvertModal()
    convertModal.Visible = true
    cmDim.Visible = true
end

local function closeConvert()
    convertModal.Visible = false
    cmDim.Visible = false
end

-- 2026-10-20 (user): swapping happens on the phone now; the old modal stays as a fallback
swapBtn.MouseButton1Click:Connect(function() if _G.bloxfunOpenPhoneSwap then _G.bloxfunOpenPhoneSwap() else openConvert() end end)
cmClose.MouseButton1Click:Connect(closeConvert)
cmDim.MouseButton1Click:Connect(closeConvert)

cmConfirm.MouseButton1Click:Connect(function()
    local amt = tonumber(cmFrom.input.Text) or 0
    if amt <= 0 then
        cmStatus.Text = "Enter an amount greater than 0"
        return
    end
    cmStatus.Text = ""
    cmConfirm.Text = "Swapping..."
    local ok, res = pcall(function()
        return GameEvents.ConvertCurrency:InvokeServer(cmDirection, amt)
    end)
    cmConfirm.Text = "Swap"
    if not ok or not res or not res.ok then
        cmStatus.Text = (res and res.err) or "Swap failed"
        return
    end
    playerMoney = res.money or playerMoney
    playerDollars = res.dollars or playerDollars
    rolUsdPrice = res.rolUsdPrice or rolUsdPrice
    updateHUD()
    refreshConvertModal()
    cmFrom.input.Text = "0"
    cmStatus.TextColor3 = Color3.fromRGB(120, 220, 150)
    cmStatus.Text = "Swap complete"
    task.delay(1.5, function()
        if cmStatus.Text == "Swap complete" then
            cmStatus.Text = ""
            cmStatus.TextColor3 = Color3.fromRGB(200, 90, 100)
        end
    end)
end)

table.insert(rolPriceListeners, function()
    if convertModal.Visible then refreshConvertModal() end
end)
end -- convert modal scope

-- ============ BOTTOM FLOATING HUD BAR ============
-- Pill at bottom-center with two soft-glass icon buttons:
--   • Terminal ($) — opens the RBXfun trading terminal without sitting at a PC
--   • Phone     — toggles the in-game phone (replaces the old [B] hint)
-- Wrapped in do/end to keep this whole block out of the file's top-level
-- register budget.
local openTerminal, closeTerminal
do
    local BAR_BG     = Color3.fromRGB(14, 17, 24)
    local BAR_STROKE = Color3.fromRGB(48, 56, 72)
    local ICON_FG    = Color3.fromRGB(232, 236, 244)

    local bar = Instance.new("Frame")
    bar.Name = "BottomActionBar"
    bar.AnchorPoint = Vector2.new(0.5, 1)
    bar.Size = UDim2.new(0, 132, 0, 56)
    bar.Position = UDim2.new(0.5, 0, 1, -24)
    bar.BackgroundColor3 = BAR_BG
    bar.BackgroundTransparency = 0.08
    bar.BorderSizePixel = 0
    bar.Parent = hud

    do local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(1, 0); c.Parent = bar end
    do local s = Instance.new("UIStroke"); s.Color = BAR_STROKE; s.Thickness = 1; s.Transparency = 0.45; s.Parent = bar end
    do
        local g = Instance.new("UIGradient")
        g.Color = ColorSequence.new({
            ColorSequenceKeypoint.new(0,   Color3.fromRGB(28, 34, 46)),
            ColorSequenceKeypoint.new(1,   Color3.fromRGB(10, 13, 18)),
        })
        g.Rotation = 90
        g.Parent = bar
    end

    local shadow = Instance.new("ImageLabel")
    shadow.Name = "Shadow"
    shadow.AnchorPoint = Vector2.new(0.5, 0.5)
    shadow.Position = UDim2.new(0.5, 0, 0.5, 6)
    shadow.Size = UDim2.new(1, 32, 1, 32)
    shadow.BackgroundTransparency = 1
    shadow.Image = "rbxasset://textures/ui/TopBar/iconShadow.png"
    shadow.ImageColor3 = Color3.fromRGB(0, 0, 0)
    shadow.ImageTransparency = 0.7
    shadow.ZIndex = 0
    shadow.Parent = bar

    local function makeBtn(layoutOrder, glyph, onClick)
        local btn = Instance.new("TextButton")
        btn.Size = UDim2.new(0, 44, 0, 44)
        btn.BackgroundColor3 = Color3.fromRGB(22, 27, 38)
        btn.BackgroundTransparency = 0.15
        btn.BorderSizePixel = 0
        btn.Text = glyph
        btn.TextColor3 = ICON_FG
        btn.Font = Enum.Font.GothamBlack
        btn.TextSize = 22
        btn.AutoButtonColor = false
        btn.LayoutOrder = layoutOrder
        btn.Parent = bar
        do local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(1, 0); c.Parent = btn end
        do local s = Instance.new("UIStroke"); s.Color = Color3.fromRGB(60, 70, 86); s.Thickness = 1; s.Transparency = 0.55; s.Parent = btn end
        local baseTr = btn.BackgroundTransparency
        btn.MouseEnter:Connect(function() btn.BackgroundTransparency = math.max(0, baseTr - 0.10) end)
        btn.MouseLeave:Connect(function() btn.BackgroundTransparency = baseTr end)
        btn.MouseButton1Click:Connect(function()
            -- subtle tap feedback
            local scale = btn:FindFirstChild("TapScale") or Instance.new("UIScale", btn)
            scale.Name = "TapScale"
            local TS = game:GetService("TweenService")
            TS:Create(scale, TweenInfo.new(0.08, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {Scale = 0.92}):Play()
            task.delay(0.08, function()
                TS:Create(scale, TweenInfo.new(0.20, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {Scale = 1.0}):Play()
            end)
            onClick()
        end)
        return btn
    end

    local layout = Instance.new("UIListLayout")
    layout.FillDirection = Enum.FillDirection.Horizontal
    layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
    layout.VerticalAlignment = Enum.VerticalAlignment.Center
    layout.Padding = UDim.new(0, 8)
    layout.SortOrder = Enum.SortOrder.LayoutOrder
    layout.Parent = bar

    -- Terminal button: opens RBXfun trading terminal (without needing a PC seat)
    makeBtn(1, "$", function()
        if not termGui then return end  -- terminal not yet built
        if termGui.Enabled then
            closeTerminal()
            isTradingOpen = false
        else
            openTerminal()
            isTradingOpen = true
            task.spawn(function()
                local mkt = GameEvents.GetMarketData:InvokeServer()
                if mkt then marketData = mkt; refreshAllCards() end
            end)
            if updateHUD then updateHUD() end
        end

    end)

    -- Phone button: toggles the CellPhone (replaces the old [B] hint)
    local phoneBtn = makeBtn(2, "\u{260E}", function()
        if _G.bloxfunTogglePhone then
            _G.bloxfunTogglePhone()
        end
    end)
    phoneBtn.TextSize = 26 -- the bell-system telephone glyph reads better slightly larger
end

-- ============ NOTIFICATION SYSTEM (premium receipt-card style) ============
local NOTIF_BRASS = Color3.fromRGB(196, 152, 76)
local NOTIF_BG = Color3.fromRGB(20, 24, 30)
local NOTIF_STROKE = Color3.fromRGB(80, 70, 50)

-- Sits in its own ScreenGui with a very high DisplayOrder so notifications
-- float above the terminal, bank, greys, and any other overlay.
local notifGui = Instance.new("ScreenGui")
notifGui.Name = "BloxNotifications"
notifGui.ResetOnSpawn = false
notifGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
notifGui.DisplayOrder = 200
notifGui.IgnoreGuiInset = true
notifGui.Parent = playerGui

local notifFrame = Instance.new("Frame")
notifFrame.Name = "Notifications"
-- 2026-10-21 (user): toasts stack just above the minimap, its width, small; they follow it if the HUD moves
notifFrame.Size = UDim2.new(0, 220, 0, 240)
notifFrame.AnchorPoint = Vector2.new(0, 1)
notifFrame.Position = UDim2.new(0, 28, 1, -240)
notifFrame.BackgroundTransparency = 1
notifFrame.Parent = notifGui

local notifLayout = Instance.new("UIListLayout")
notifLayout.SortOrder = Enum.SortOrder.LayoutOrder
notifLayout.Padding = UDim.new(0, 6)
notifLayout.VerticalAlignment = Enum.VerticalAlignment.Bottom
notifLayout.HorizontalAlignment = Enum.HorizontalAlignment.Left
notifLayout.Parent = notifFrame

local notifPad = Instance.new("UIPadding")
notifPad.PaddingTop = UDim.new(0, 0)
notifPad.Parent = notifFrame
task.spawn(function()
    -- sit 8 px above MapHUD's minimap, matching its left edge and width
    local mg = playerGui:WaitForChild("MapHUD", 30)
    local mini = mg and mg:WaitForChild("Minimap", 30)
    if not mini then return end
    local function place()
        local inset = game:GetService("GuiService"):GetGuiInset()
        local ap, sz = mini.AbsolutePosition, mini.AbsoluteSize
        -- 2026-10-23 (user): the CASH / ROLANA row sits above the minimap now (TopHudStyle), so stack above that
        local top = math.min(ap.Y, tonumber(playerGui:GetAttribute("HudStackTop")) or ap.Y)
        notifFrame.Size = UDim2.fromOffset(math.max(sz.X, 150), 240)
        notifFrame.Position = UDim2.fromOffset(ap.X, top + inset.Y - 8)
    end
    playerGui:GetAttributeChangedSignal("HudStackTop"):Connect(place)
    mini:GetPropertyChangedSignal("AbsolutePosition"):Connect(place)
    mini:GetPropertyChangedSignal("AbsoluteSize"):Connect(place)
    place()
end)

local function showNotification(text, color, subtitle)
    -- Minimal toast (user, 2026-10-17): small dark card, top-right, slides in from the right and fades out.
    -- No bars, no glow; the caller's colour only tints a thin line so the message type still reads.
    text = tostring(text or "")
    if not subtitle then
        local nl = string.find(text, string.char(10), 1, true)
        if nl then subtitle = string.sub(text, nl + 1); text = string.sub(text, 1, nl - 1) end
    end
    local hasSub = subtitle ~= nil and subtitle ~= ""
    local H = hasSub and 42 or 28
    local tint = (color or NOTIF_BRASS):Lerp(Color3.fromRGB(150, 156, 166), 0.45)
    local SANS = "rbxasset://fonts/families/BuilderSans.json"

    -- keep the stack short: drop the oldest
    local live = {}
    for _, ch in ipairs(notifFrame:GetChildren()) do if ch:IsA("Frame") then table.insert(live, ch) end end
    table.sort(live, function(x, y) return x.LayoutOrder < y.LayoutOrder end)
    while #live >= 4 do table.remove(live, 1):Destroy() end

    local slot = Instance.new("Frame")             -- placed by the list layout; the card slides inside it
    slot.Name = "Toast"; slot.BackgroundTransparency = 1; slot.Size = UDim2.new(1, 0, 0, H)
    slot.LayoutOrder = math.floor(os.clock() * 1000)
    slot.Parent = notifFrame

    local card = Instance.new("Frame")
    card.Size = UDim2.fromScale(1, 1); card.Position = UDim2.fromOffset(-24, 0)
    card.BackgroundColor3 = Color3.fromRGB(14, 16, 20); card.BackgroundTransparency = 1; card.BorderSizePixel = 0
    card.Parent = slot
    local corner = Instance.new("UICorner"); corner.CornerRadius = UDim.new(0, 8); corner.Parent = card
    local stroke = Instance.new("UIStroke"); stroke.Color = Color3.fromRGB(255, 255, 255); stroke.Thickness = 1; stroke.Transparency = 1; stroke.Parent = card
    local line = Instance.new("Frame")
    line.Size = UDim2.new(0, 2, 1, -14); line.Position = UDim2.fromOffset(9, 7)
    line.BackgroundColor3 = tint; line.BackgroundTransparency = 1; line.BorderSizePixel = 0; line.Parent = card

    local title = Instance.new("TextLabel")
    title.BackgroundTransparency = 1
    title.Position = UDim2.fromOffset(18, hasSub and 5 or 0)
    title.Size = UDim2.new(1, -26, 0, hasSub and 18 or H)
    title.Text = text; title.TextColor3 = Color3.fromRGB(222, 226, 232); title.TextTransparency = 1
    title.FontFace = Font.new(SANS, Enum.FontWeight.Medium); title.TextSize = 13
    title.TextXAlignment = Enum.TextXAlignment.Left; title.TextTruncate = Enum.TextTruncate.AtEnd
    title.Parent = card
    local sub
    if hasSub then
        sub = Instance.new("TextLabel")
        sub.BackgroundTransparency = 1
        sub.Position = UDim2.fromOffset(18, 22); sub.Size = UDim2.new(1, -26, 0, 15)
        sub.Text = subtitle; sub.TextColor3 = Color3.fromRGB(140, 146, 158); sub.TextTransparency = 1
        sub.FontFace = Font.new(SANS, Enum.FontWeight.Regular); sub.TextSize = 11
        sub.TextXAlignment = Enum.TextXAlignment.Left; sub.TextTruncate = Enum.TextTruncate.AtEnd
        sub.Parent = card
    end

    local inInfo = TweenInfo.new(0.28, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
    TweenService:Create(card, inInfo, { Position = UDim2.fromOffset(0, 0), BackgroundTransparency = 0.12 }):Play()
    TweenService:Create(stroke, inInfo, { Transparency = 0.92 }):Play()
    TweenService:Create(line, inInfo, { BackgroundTransparency = 0.15 }):Play()
    TweenService:Create(title, inInfo, { TextTransparency = 0 }):Play()
    if sub then TweenService:Create(sub, inInfo, { TextTransparency = 0 }):Play() end

    task.delay(hasSub and 3.6 or 2.8, function()
        if not slot.Parent then return end
        local outInfo = TweenInfo.new(0.32, Enum.EasingStyle.Quint, Enum.EasingDirection.In)
        TweenService:Create(card, outInfo, { Position = UDim2.fromOffset(-20, 0), BackgroundTransparency = 1 }):Play()
        TweenService:Create(stroke, outInfo, { Transparency = 1 }):Play()
        TweenService:Create(line, outInfo, { BackgroundTransparency = 1 }):Play()
        TweenService:Create(title, outInfo, { TextTransparency = 1 }):Play()
        if sub then TweenService:Create(sub, outInfo, { TextTransparency = 1 }):Play() end
        task.wait(0.34)
        slot:Destroy()
    end)
end

_G.TCToast = showNotification   -- one toast style for everything (the admin panel uses it too)

-- ============ PULSE TERMINAL ============
local termGui = Instance.new("ScreenGui")
termGui.Name = "PulseTerminal"
termGui.ResetOnSpawn = false
termGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
termGui.Enabled = false
termGui.Parent = playerGui

local term = Instance.new("Frame")
term.Name = "Terminal"
term.Size = UDim2.new(0.92, 0, 0.92, 0)
term.AnchorPoint = Vector2.new(0.5, 0.5)
term.Position = UDim2.new(0.5, 0, 0.5, 0)
term.BackgroundColor3 = BG_DARK
term.BorderSizePixel = 0
term.Parent = termGui

-- Responsive: scale the terminal (and all its fixed-pixel content: cards,
-- trade modal, CA pill, search bar) down on small viewports so nothing
-- overflows or gets clipped. Stays 1.0 on >=1280x720, shrinks below that.
local termScale = Instance.new("UIScale")
termScale.Name = "ResponsiveScale"
termScale.Scale = 1
termScale.Parent = term
do
	local cam = workspace.CurrentCamera
	-- App window: the layout is designed on a 1600x900 canvas and scaled to the screen, and the
	-- window covers ~94% x 92% of the viewport so the game stays visible around it (like an app
	-- opened over the world), on any resolution.
	local function fitTerm()
		if not cam then return end
		local vp = cam.ViewportSize
		if vp.X < 2 or vp.Y < 2 then return end
		local s = math.clamp(math.min(vp.X / 1500, vp.Y / 800), 0.6, 1.6)
		termScale.Scale = s
		term.Size = UDim2.fromOffset(math.floor(vp.X * 0.94 / s), math.floor(vp.Y * 0.92 / s))
	end
	fitTerm()
	if cam then cam:GetPropertyChangedSignal("ViewportSize"):Connect(fitTerm) end
	workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
		cam = workspace.CurrentCamera
		fitTerm()
		if cam then cam:GetPropertyChangedSignal("ViewportSize"):Connect(fitTerm) end
	end)
end

-- ============ TERMINAL OPEN/CLOSE ANIMATION ============
-- "App launching" feel: when the terminal pops up (from the bottom-bar $ button
-- or PC seating), it scales in from 0.92 with an overshoot and fades in over
-- ~280ms. Closing reverses the motion. A separate UIScale ("OpenScale") drives
-- the animation so it composes with the responsive `termScale` without fighting
-- it. A black overlay flashes briefly to mimic an app-launch transition.
-- Wrapped in do/end so the helper locals don't sit in the file-level register
-- budget (Luau caps at 200 active locals per chunk).
do
local openScale = Instance.new("UIScale")
openScale.Name = "OpenScale"
openScale.Scale = 1
openScale.Parent = term

local termFadeOverlay = Instance.new("Frame")
termFadeOverlay.Name = "OpenFadeOverlay"
termFadeOverlay.Size = UDim2.new(1, 0, 1, 0)
termFadeOverlay.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
termFadeOverlay.BackgroundTransparency = 1
termFadeOverlay.BorderSizePixel = 0
termFadeOverlay.ZIndex = 999
termFadeOverlay.Visible = false
termFadeOverlay.Parent = term
do
    local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, 12); c.Parent = termFadeOverlay
end

local TWEEN = game:GetService("TweenService")
local termIsOpening = false

function openTerminal()
    if termGui.Enabled and not termIsOpening then return end
    termIsOpening = true
    openScale.Scale = 0.86
    termFadeOverlay.Visible = true
    termFadeOverlay.BackgroundTransparency = 0
    termGui.Enabled = true
    -- Pop the chrome up (back-easing for overshoot bounce)
    TWEEN:Create(openScale,
        TweenInfo.new(0.34, Enum.EasingStyle.Back, Enum.EasingDirection.Out, 0, false, 0),
        { Scale = 1 }
    ):Play()
    -- Fade the black overlay out so the content reads as the screen "powering on"
    TWEEN:Create(termFadeOverlay,
        TweenInfo.new(0.26, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
        { BackgroundTransparency = 1 }
    ):Play()
    task.delay(0.34, function()
        termFadeOverlay.Visible = false
        termIsOpening = false
    end)
end

function closeTerminal()
    if not termGui.Enabled then return end
    termFadeOverlay.Visible = true
    termFadeOverlay.BackgroundTransparency = 1
    local scaleTween = TWEEN:Create(openScale,
        TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
        { Scale = 0.88 }
    )
    local fadeTween = TWEEN:Create(termFadeOverlay,
        TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
        { BackgroundTransparency = 0.0 }
    )
    scaleTween:Play()
    fadeTween:Play()
    fadeTween.Completed:Connect(function()
        termGui.Enabled = false
        termFadeOverlay.Visible = false
        openScale.Scale = 1 -- reset for next open
    end)
end

-- Expose to the rest of the file. Callers that previously did
-- `termGui.Enabled = true/false` should call these instead so the animation
-- runs; the raw flag is still kept around for state checks.
_G.bloxfunOpenTerminal = openTerminal
_G.bloxfunCloseTerminal = closeTerminal
end -- end of terminal-animation do/end (frees ~5 helper locals)

local termCorner = Instance.new("UICorner")
termCorner.CornerRadius = UDim.new(0, 12)
termCorner.Parent = term

local termStroke = Instance.new("UIStroke")
termStroke.Color = STROKE_BRIGHT
termStroke.Thickness = 1
termStroke.Transparency = 0.5
termStroke.Parent = term

-- Subtle ambient glow on the terminal background for depth
local termGrad = Instance.new("UIGradient")
termGrad.Color = ColorSequence.new({
    ColorSequenceKeypoint.new(0, Color3.fromRGB(15, 20, 28)),
    ColorSequenceKeypoint.new(1, Color3.fromRGB(8, 11, 16)),
})
termGrad.Rotation = 135
termGrad.Parent = term

-- Title bar
local titleBar = Instance.new("Frame")
titleBar.Size = UDim2.new(1, 0, 0, 56)
titleBar.BackgroundColor3 = BG_PANEL
titleBar.BackgroundTransparency = 0.15
titleBar.BorderSizePixel = 0
titleBar.Parent = term

local titleBarCorner = Instance.new("UICorner")
titleBarCorner.CornerRadius = UDim.new(0, 12)
titleBarCorner.Parent = titleBar

local titleBarMask = Instance.new("Frame")
titleBarMask.Size = UDim2.new(1, 0, 0, 12)
titleBarMask.Position = UDim2.new(0, 0, 1, -12)
titleBarMask.BackgroundColor3 = BG_PANEL
titleBarMask.BackgroundTransparency = 0.15
titleBarMask.BorderSizePixel = 0
titleBarMask.Parent = titleBar

-- Hairline separator under the title bar
local titleBarHairline = Instance.new("Frame")
titleBarHairline.Size = UDim2.new(1, 0, 0, 1)
titleBarHairline.Position = UDim2.new(0, 0, 1, 0)
titleBarHairline.BackgroundColor3 = STROKE_DIM
titleBarHairline.BorderSizePixel = 0
titleBarHairline.ZIndex = 2
titleBarHairline.Parent = titleBar

-- Logo accent dot (left of title)
local logoDot = Instance.new("Frame")
logoDot.Size = UDim2.new(0, 8, 0, 8)
logoDot.Position = UDim2.new(0, 18, 0.5, -4)
logoDot.BackgroundColor3 = ACCENT_TEAL
logoDot.BorderSizePixel = 0
logoDot.Parent = titleBar
local logoDotCorner = Instance.new("UICorner")
logoDotCorner.CornerRadius = UDim.new(1, 0)
logoDotCorner.Parent = logoDot

local title = Instance.new("TextLabel")
title.Size = UDim2.new(0, 96, 1, 0)
title.Position = UDim2.new(0, 34, 0, 0)
title.BackgroundTransparency = 1
title.Text = "Trench County Terminal"
title.TextColor3 = TEXT_PRIMARY
title.TextXAlignment = Enum.TextXAlignment.Left
title.Font = Enum.Font.GothamBold
title.TextSize = 18
title.Parent = titleBar
applySolGradient(title)

local subtitle = Instance.new("TextLabel")
subtitle.Name = "TerminalSubtitle"
subtitle.Size = UDim2.new(0, 220, 1, 0)
subtitle.Position = UDim2.new(0, 140, 0, 0)
subtitle.BackgroundTransparency = 1
subtitle.Text = ""   -- 2026-10-21: the title says it all ("/ Pulse" overlapped "Trench County Terminal")
subtitle.TextColor3 = TEXT_DIM
subtitle.TextXAlignment = Enum.TextXAlignment.Left
subtitle.Font = Enum.Font.GothamBold
subtitle.TextSize = 13
subtitle.Parent = titleBar

-- Balance pill (axiom-style) sits between close (right) and launch (left).
-- Widths: closeBtn 30 + 8 gap + balancePill ~160 + 8 gap + launchBtn 120 + 12 right margin = ~338
local balancePill = Instance.new("Frame")
balancePill.Name = "BalancePill"
balancePill.Size = UDim2.new(0, 168, 0, 30)
balancePill.Position = UDim2.new(1, -232, 0.5, -15)
balancePill.BackgroundColor3 = Color3.fromRGB(20, 24, 32)
balancePill.BorderSizePixel = 0
balancePill.Parent = titleBar

local balPillCorner = Instance.new("UICorner")
balPillCorner.CornerRadius = UDim.new(0, 8)
balPillCorner.Parent = balancePill

local balPillStroke = Instance.new("UIStroke")
balPillStroke.Color = STROKE_DIM
balPillStroke.Thickness = 1
balPillStroke.Transparency = 0.35
balPillStroke.Parent = balancePill

local balDot = Instance.new("Frame")
balDot.Size = UDim2.new(0, 8, 0, 8)
balDot.Position = UDim2.new(0, 12, 0.5, -4)
balDot.BackgroundColor3 = ACCENT_TEAL
balDot.BorderSizePixel = 0
balDot.Parent = balancePill
local balDotCorner = Instance.new("UICorner")
balDotCorner.CornerRadius = UDim.new(1, 0)
balDotCorner.Parent = balDot

local balValue = Instance.new("TextLabel")
balValue.Name = "Value"
balValue.Size = UDim2.new(1, -64, 1, 0)
balValue.Position = UDim2.new(0, 28, 0, 0)
balValue.BackgroundTransparency = 1
balValue.Text = "0.00"
balValue.TextColor3 = TEXT_PRIMARY
balValue.TextXAlignment = Enum.TextXAlignment.Left
balValue.Font = Enum.Font.GothamBold
balValue.TextSize = 14
balValue.Parent = balancePill

local balUnit = Instance.new("TextLabel")
balUnit.Name = "Unit"
balUnit.Size = UDim2.new(0, 32, 1, 0)
balUnit.Position = UDim2.new(1, -40, 0, 0)
balUnit.BackgroundTransparency = 1
balUnit.Text = "ROL"
balUnit.TextColor3 = TEXT_DIM
balUnit.TextXAlignment = Enum.TextXAlignment.Right
balUnit.Font = Enum.Font.GothamBold
balUnit.TextSize = 11
balUnit.Parent = balancePill

local launchBtn = Instance.new("TextButton")
launchBtn.Size = UDim2.new(0, 112, 0, 30)
launchBtn.Position = UDim2.new(1, -352, 0.5, -15)
launchBtn.BackgroundColor3 = Color3.fromRGB(28, 36, 50)
launchBtn.Text = "+  Launch"
launchBtn.TextColor3 = ACCENT_TEAL
launchBtn.Font = Enum.Font.GothamBold
launchBtn.TextSize = 12
launchBtn.BorderSizePixel = 0
launchBtn.AutoButtonColor = false
launchBtn.Parent = titleBar

local launchCorner = Instance.new("UICorner")
launchCorner.CornerRadius = UDim.new(0, 8)
launchCorner.Parent = launchBtn

local launchStroke = Instance.new("UIStroke")
launchStroke.Color = ACCENT_TEAL
launchStroke.Thickness = 1
launchStroke.Transparency = 0.55
launchStroke.Parent = launchBtn

local closeBtn = Instance.new("TextButton")
closeBtn.Size = UDim2.new(0, 32, 0, 30)
closeBtn.Position = UDim2.new(1, -52, 0.5, -15)
closeBtn.BackgroundColor3 = Color3.fromRGB(24, 28, 38)
closeBtn.Text = "\u{00D7}"
closeBtn.TextColor3 = Color3.fromRGB(180, 188, 204)
closeBtn.Font = Enum.Font.GothamBold
closeBtn.TextSize = 20
closeBtn.BorderSizePixel = 0
closeBtn.AutoButtonColor = false
closeBtn.Parent = titleBar

local closeCorner = Instance.new("UICorner")
closeCorner.CornerRadius = UDim.new(0, 8)
closeCorner.Parent = closeBtn

local closeStroke = Instance.new("UIStroke")
closeStroke.Color = STROKE_DIM
closeStroke.Thickness = 1
closeStroke.Transparency = 0.3
closeStroke.Parent = closeBtn

closeBtn.MouseButton1Click:Connect(function()
    closeTerminal()
    isTradingOpen = false
end)

-- ============ TAB BAR ============
local terminalTabs = {active = "pulse", buttons = {}, panels = {}, switch = nil}
do
local tabBar = Instance.new("Frame")
tabBar.Name = "TabBar"
tabBar.Size = UDim2.new(1, -24, 0, 32)
tabBar.Position = UDim2.new(0, 12, 0, 68)
tabBar.BackgroundTransparency = 1
tabBar.Parent = term

local tabLayout = Instance.new("UIListLayout")
tabLayout.FillDirection = Enum.FillDirection.Horizontal
tabLayout.SortOrder = Enum.SortOrder.LayoutOrder
tabLayout.Padding = UDim.new(0, 4)
tabLayout.VerticalAlignment = Enum.VerticalAlignment.Center
tabLayout.Parent = tabBar

local function makeTab(id, label, order)
    local btn = Instance.new("TextButton")
    btn.Name = "Tab_" .. id
    btn.Size = UDim2.new(0, 0, 1, 0)
    btn.AutomaticSize = Enum.AutomaticSize.X
    btn.BackgroundColor3 = BG_PANEL
    btn.BackgroundTransparency = 0.2
    btn.BorderSizePixel = 0
    btn.Text = label
    btn.TextColor3 = TEXT_DIM
    btn.Font = Enum.Font.GothamBold
    btn.TextSize = 12
    btn.AutoButtonColor = false
    btn.LayoutOrder = order
    btn.Parent = tabBar

    local pad = Instance.new("UIPadding")
    pad.PaddingLeft = UDim.new(0, 14)
    pad.PaddingRight = UDim.new(0, 14)
    pad.Parent = btn

    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, 8)
    corner.Parent = btn

    local stroke = Instance.new("UIStroke")
    stroke.Color = STROKE_DIM
    stroke.Thickness = 1
    stroke.Transparency = 0.4
    stroke.Parent = btn

    btn.MouseButton1Click:Connect(function()
        if terminalTabs.switch then terminalTabs.switch(id) end
    end)
    btn.MouseEnter:Connect(function()
        if terminalTabs.active ~= id then
            btn.TextColor3 = TEXT_PRIMARY
        end
    end)
    btn.MouseLeave:Connect(function()
        if terminalTabs.active ~= id then
            btn.TextColor3 = TEXT_DIM
        end
    end)

    terminalTabs.buttons[id] = {button = btn, stroke = stroke}
    return btn
end

makeTab("pulse", "Pulse", 1)
makeTab("portfolio", "Portfolio", 2)
makeTab("history", "History", 3)
makeTab("royalties", "Royalties", 4)
end

-- Activity ticker (live trade tape, sits below tab bar)
local tickerStrip = Instance.new("Frame")
tickerStrip.Name = "TickerStrip"
tickerStrip.Size = UDim2.new(1, -24, 0, 26)
tickerStrip.Position = UDim2.new(0, 12, 0, 108)
tickerStrip.BackgroundColor3 = BG_PANEL
tickerStrip.BackgroundTransparency = 0.15
tickerStrip.BorderSizePixel = 0
tickerStrip.ClipsDescendants = true
tickerStrip.Parent = term

local tickerCorner = Instance.new("UICorner")
tickerCorner.CornerRadius = UDim.new(0, 8)
tickerCorner.Parent = tickerStrip

local tickerStroke = Instance.new("UIStroke")
tickerStroke.Color = STROKE_DIM
tickerStroke.Thickness = 1
tickerStroke.Transparency = 0.4
tickerStroke.Parent = tickerStrip

local tickerLabel = Instance.new("TextLabel")
tickerLabel.Size = UDim2.new(0, 70, 1, 0)
tickerLabel.Position = UDim2.new(0, 10, 0, 0)
tickerLabel.BackgroundTransparency = 1
tickerLabel.Text = "LIVE \u{2022}"
tickerLabel.TextColor3 = ACCENT_TEAL
tickerLabel.TextXAlignment = Enum.TextXAlignment.Left
tickerLabel.Font = Enum.Font.GothamBold
tickerLabel.TextSize = 10
tickerLabel.Parent = tickerStrip

-- Pulse the LIVE dot
task.spawn(function()
    while true do
        TweenService:Create(tickerLabel, TweenInfo.new(0.7), {TextTransparency = 0.4}):Play()
        task.wait(0.7)
        TweenService:Create(tickerLabel, TweenInfo.new(0.7), {TextTransparency = 0}):Play()
        task.wait(0.7)
    end
end)

local tickerFlow = Instance.new("Frame")
tickerFlow.Name = "TickerFlow"
tickerFlow.Size = UDim2.new(1, -90, 1, 0)
tickerFlow.Position = UDim2.new(0, 84, 0, 0)
tickerFlow.BackgroundTransparency = 1
tickerFlow.Parent = tickerStrip

local tickerLayout = Instance.new("UIListLayout")
tickerLayout.FillDirection = Enum.FillDirection.Horizontal
tickerLayout.SortOrder = Enum.SortOrder.LayoutOrder
tickerLayout.VerticalAlignment = Enum.VerticalAlignment.Center
tickerLayout.Padding = UDim.new(0, 6)
tickerLayout.Parent = tickerFlow

-- Pulse tab columns container
local cols = Instance.new("Frame")
cols.Name = "PulsePanel"
cols.Size = UDim2.new(1, -24, 1, -154)
cols.Position = UDim2.new(0, 12, 0, 142)
cols.BackgroundTransparency = 1
cols.Parent = term
terminalTabs.panels.pulse = cols


-- Pulse columns (website / Axiom style): accent bar, mono title + hint, live count, and a
-- per-column quick-buy amount ("⚡ 0.5") that the rows' one-click buy uses.
_G.bloxfunPulse = _G.bloxfunPulse or { quick = { new = 0.5, stretch = 0.5, migrated = 0.5 }, counts = {}, laneOf = {} }
local function makeColumn(layoutOrder, headerText, accent, hint)
    local lane = (layoutOrder == 1 and "new") or (layoutOrder == 2 and "stretch") or "migrated"
    local col = Instance.new("Frame")
    col.Size = UDim2.new(1/3, -8, 1, 0)
    col.Position = UDim2.new((layoutOrder - 1) / 3, (layoutOrder - 1) * 4, 0, 0)
    col.BackgroundColor3 = BG_PANEL
    col.BorderSizePixel = 0
    col.ClipsDescendants = true
    col.Parent = cols
    do
        local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, 14); c.Parent = col
        local s = Instance.new("UIStroke"); s.Color = STROKE_DIM; s.Thickness = 1; s.Transparency = 0; s.Parent = col
    end

    local header = Instance.new("Frame")
    header.Size = UDim2.new(1, 0, 0, 58)
    header.BackgroundTransparency = 1
    header.Parent = col
    local headerLine = Instance.new("Frame")
    headerLine.Size = UDim2.new(1, 0, 0, 1)
    headerLine.Position = UDim2.new(0, 0, 1, -1)
    headerLine.BackgroundColor3 = STROKE_DIM
    headerLine.BorderSizePixel = 0
    headerLine.Parent = header

    local accentBar = Instance.new("Frame")
    accentBar.Size = UDim2.new(0, 4, 0, 30)
    accentBar.Position = UDim2.new(0, 16, 0.5, -15)
    accentBar.BackgroundColor3 = accent
    accentBar.BorderSizePixel = 0
    accentBar.Parent = header
    do local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, 2); c.Parent = accentBar end

    local title = Instance.new("TextLabel")
    title.Size = UDim2.new(1, -200, 0, 16)
    title.Position = UDim2.new(0, 30, 0, 12)
    title.BackgroundTransparency = 1
    title.Text = headerText
    title.TextColor3 = TEXT_PRIMARY
    title.TextXAlignment = Enum.TextXAlignment.Left
    title.FontFace = Font.new("rbxasset://fonts/families/RobotoMono.json", Enum.FontWeight.Bold)
    title.TextSize = 14
    title.Parent = header

    local hintLbl = Instance.new("TextLabel")
    hintLbl.Size = UDim2.new(1, -200, 0, 14)
    hintLbl.Position = UDim2.new(0, 30, 0, 30)
    hintLbl.BackgroundTransparency = 1
    hintLbl.Text = hint
    hintLbl.TextColor3 = TEXT_DIM
    hintLbl.TextXAlignment = Enum.TextXAlignment.Left
    hintLbl.FontFace = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Medium)
    hintLbl.TextSize = 13
    hintLbl.Parent = header

    -- live count badge
    local count = Instance.new("TextLabel")
    count.Name = "Count"
    count.AnchorPoint = Vector2.new(1, 0.5)
    count.Size = UDim2.new(0, 30, 0, 22)
    count.Position = UDim2.new(1, -14, 0.5, 0)
    count.BackgroundColor3 = BG_INPUT
    count.BorderSizePixel = 0
    count.Text = "0"
    count.TextColor3 = TEXT_DIM
    count.Font = Enum.Font.RobotoMono
    count.TextSize = 12
    count.Parent = header
    do local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, 6); c.Parent = count end
    _G.bloxfunPulse.counts[lane] = count

    -- quick-buy amount for this column
    local qb = Instance.new("Frame")
    qb.AnchorPoint = Vector2.new(1, 0.5)
    qb.Size = UDim2.new(0, 108, 0, 26)
    qb.Position = UDim2.new(1, -52, 0.5, 0)
    qb.BackgroundColor3 = BG_INPUT
    qb.BorderSizePixel = 0
    qb.Parent = header
    do
        local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, 7); c.Parent = qb
        local s = Instance.new("UIStroke"); s.Color = STROKE_DIM; s.Thickness = 1; s.Parent = qb
        local bolt = Instance.new("TextLabel")
        bolt.Size = UDim2.new(0, 28, 1, 0); bolt.Position = UDim2.new(0, 6, 0, 0)
        bolt.BackgroundTransparency = 1; bolt.Text = "BUY"; bolt.TextColor3 = COL_BLUE
        bolt.Font = Enum.Font.GothamBold; bolt.TextSize = 10; bolt.Parent = qb
        local box = Instance.new("TextBox")
        box.Size = UDim2.new(1, -66, 1, 0); box.Position = UDim2.new(0, 36, 0, 0)
        box.BackgroundTransparency = 1; box.ClearTextOnFocus = false
        box.Text = tostring(_G.bloxfunPulse.quick[lane]); box.PlaceholderText = "0"
        box.TextColor3 = TEXT_PRIMARY; box.PlaceholderColor3 = TEXT_FAINT
        box.Font = Enum.Font.RobotoMono; box.TextSize = 13; box.TextXAlignment = Enum.TextXAlignment.Left
        box.Parent = qb
        local unit = Instance.new("TextLabel")
        unit.AnchorPoint = Vector2.new(1, 0); unit.Size = UDim2.new(0, 28, 1, 0); unit.Position = UDim2.new(1, -6, 0, 0)
        unit.BackgroundTransparency = 1; unit.Text = "ROL"; unit.TextColor3 = TEXT_FAINT
        unit.Font = Enum.Font.GothamBold; unit.TextSize = 10; unit.TextXAlignment = Enum.TextXAlignment.Right
        unit.Parent = qb
        box.FocusLost:Connect(function()
            local v = tonumber((box.Text:gsub("[^%d%.]", "")))
            if v and v > 0 then _G.bloxfunPulse.quick[lane] = v end
            box.Text = tostring(_G.bloxfunPulse.quick[lane])
            for sym, entry in pairs(_G.bloxfunPulse.laneOf) do
                if entry.lane == lane and entry.qbLabel then entry.qbLabel.Text = "Buy " .. tostring(_G.bloxfunPulse.quick[lane]) end
            end
        end)
    end

    local scroll = Instance.new("ScrollingFrame")
    scroll.Name = "Rows"
    scroll.Size = UDim2.new(1, 0, 1, -58)
    scroll.Position = UDim2.new(0, 0, 0, 58)
    scroll.BackgroundTransparency = 1
    scroll.BorderSizePixel = 0
    scroll.ScrollBarThickness = 4
    scroll.ScrollBarImageColor3 = STROKE_BRIGHT
    scroll.ScrollingDirection = Enum.ScrollingDirection.Y
    scroll.CanvasSize = UDim2.new(0, 0, 0, 0)
    scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
    scroll.Parent = col
    scroll:SetAttribute("Lane", lane)
    scroll:SetAttribute("Accent", accent)

    local layout = Instance.new("UIListLayout")
    layout.SortOrder = Enum.SortOrder.LayoutOrder
    layout.Padding = UDim.new(0, 0)
    layout.Parent = scroll
    return scroll
end

local colNew = makeColumn(1, "FRESH LAUNCHES", COL_BLUE, "Just went live")
local colStretch = makeColumn(2, "FINAL STRETCH", COL_AMBER, "Over 50% bonded")
local colMigrated = makeColumn(3, "GRADUATED", ACCENT_LIME, "Curve complete \u{2022} LP live")

-- ============ TERMINAL SEARCH BAR ============
-- Filters Pulse cards by ticker, name, or contract address (case-insensitive
-- substring). Empty input restores the full list. Hooks into placeCard/
-- refreshAllCards so newly-arriving cards inherit the current filter.
do  -- scope these locals (Luau caps a function scope at 200 locals)
local searchQuery = ""
local searchBar = Instance.new("Frame")
searchBar.Name = "SearchBar"
searchBar.Size = UDim2.new(0, 188, 0, 24)
searchBar.Position = UDim2.new(1, -200, 0, 72)
searchBar.BackgroundColor3 = BG_DARK
searchBar.BackgroundTransparency = 0.25
searchBar.BorderSizePixel = 0
searchBar.Parent = term
do
    local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(1, 0); c.Parent = searchBar
    local st = Instance.new("UIStroke"); st.Color = STROKE_DIM; st.Thickness = 1; st.Transparency = 0.6; st.Parent = searchBar
end

-- Minimal line-art magnifier (no emoji): a hollow circle + short stem.
local iconWrap = Instance.new("Frame")
iconWrap.Size = UDim2.new(0, 14, 0, 14); iconWrap.Position = UDim2.new(0, 8, 0.5, -7)
iconWrap.BackgroundTransparency = 1; iconWrap.Parent = searchBar
do
    local circle = Instance.new("Frame")
    circle.Size = UDim2.new(0, 9, 0, 9); circle.Position = UDim2.new(0, 0, 0, 0)
    circle.BackgroundTransparency = 1; circle.BorderSizePixel = 0; circle.Parent = iconWrap
    local cC = Instance.new("UICorner"); cC.CornerRadius = UDim.new(1, 0); cC.Parent = circle
    local cS = Instance.new("UIStroke"); cS.Color = TEXT_DIM; cS.Thickness = 1.2; cS.Parent = circle
    local stem = Instance.new("Frame")
    stem.Size = UDim2.new(0, 1.4, 0, 4); stem.Position = UDim2.new(0, 9, 0, 9)
    stem.Rotation = -45; stem.AnchorPoint = Vector2.new(0.5, 0)
    stem.BackgroundColor3 = TEXT_DIM; stem.BorderSizePixel = 0; stem.Parent = iconWrap
end

local searchBox = Instance.new("TextBox")
searchBox.Name = "SearchBox"
searchBox.Size = UDim2.new(1, -52, 1, -2); searchBox.Position = UDim2.new(0, 28, 0, 1)
searchBox.BackgroundTransparency = 1; searchBox.PlaceholderText = "Search ticker, name or CA"
searchBox.PlaceholderColor3 = TEXT_FAINT; searchBox.Text = ""
searchBox.TextColor3 = TEXT_PRIMARY; searchBox.TextXAlignment = Enum.TextXAlignment.Left
searchBox.Font = Enum.Font.GothamMedium; searchBox.TextSize = 12
searchBox.ClearTextOnFocus = false; searchBox.Parent = searchBar

local clearBtn = Instance.new("TextButton")
clearBtn.Size = UDim2.new(0, 50, 1, -8); clearBtn.Position = UDim2.new(1, -56, 0, 4)
clearBtn.BackgroundColor3 = BG_DARK; clearBtn.BackgroundTransparency = 0.3
clearBtn.BorderSizePixel = 0; clearBtn.Text = "Clear"
clearBtn.TextColor3 = TEXT_DIM; clearBtn.Font = Enum.Font.GothamBold; clearBtn.TextSize = 10
clearBtn.AutoButtonColor = false; clearBtn.Visible = false; clearBtn.Parent = searchBar
do local cc = Instance.new("UICorner"); cc.CornerRadius = UDim.new(0, 5); cc.Parent = clearBtn end

do  -- search bar restyle
    local BS = "rbxasset://fonts/families/BuilderSans.json"
    searchBar.Size = UDim2.new(0, 280, 0, 30)
    searchBar.Position = UDim2.new(1, -292, 0, 69)
    searchBar.BackgroundColor3 = BG_INPUT
    searchBar.BackgroundTransparency = 0
    for _, c in ipairs(searchBar:GetChildren()) do
        if c:IsA("UICorner") then c.CornerRadius = UDim.new(0, 8) end
        if c:IsA("UIStroke") then c.Color = STROKE_DIM; c.Transparency = 0 end
    end
    iconWrap.Visible = false
    local ic = Instance.new("ImageLabel")
    ic.Name = "SearchIcon"; ic.BackgroundTransparency = 1; ic.Image = "rbxassetid://118619219229562"
    ic.ImageColor3 = TEXT_DIM; ic.Size = UDim2.new(0, 14, 0, 14); ic.Position = UDim2.new(0, 11, 0.5, -7); ic.Parent = searchBar
    searchBox.Position = UDim2.new(0, 33, 0, 0); searchBox.Size = UDim2.new(1, -92, 1, 0)
    searchBox.FontFace = Font.new(BS, Enum.FontWeight.Medium); searchBox.TextSize = 14
    searchBox.PlaceholderText = "Search by ticker, name or CA"
    clearBtn.FontFace = Font.new(BS, Enum.FontWeight.Bold); clearBtn.BackgroundColor3 = BG_PANEL
    searchBox.Focused:Connect(function() ic.ImageColor3 = TEXT_PRIMARY end)
    searchBox.FocusLost:Connect(function() ic.ImageColor3 = TEXT_DIM end)
end

local function applySearchFilter()
    local q = string.lower(searchQuery)
    for _, column in ipairs({colNew, colStretch, colMigrated}) do
        for _, card in ipairs(column:GetChildren()) do
            if card:IsA("Frame") or card:IsA("TextButton") then
                local sym = card.Name
                local show = q == ""
                if not show then
                    local snap = marketData[sym]
                    local hay = string.lower(sym)
                    if snap then
                        if snap.name then hay = hay .. "\0" .. string.lower(snap.name) end
                        if snap.ca   then hay = hay .. "\0" .. string.lower(snap.ca)   end
                    end
                    show = string.find(hay, q, 1, true) ~= nil
                end
                card.Visible = show
            end
        end
    end
end

-- Exposed so placeCard/refreshAllCards can call it after a card mutation.
_G.bloxfunApplyTerminalSearch = applySearchFilter

searchBox:GetPropertyChangedSignal("Text"):Connect(function()
    searchQuery = searchBox.Text or ""
    clearBtn.Visible = #searchQuery > 0
    pcall(applySearchFilter)
end)
clearBtn.MouseButton1Click:Connect(function() searchBox.Text = "" end)
end  -- end search-bar local scope

-- ============ NON-PULSE TAB PANELS ============
do
-- Helper that builds a "coming soon"-style empty-state panel for a tab.
local function makePlaceholderPanel(name, headline, body, accent)
    local panel = Instance.new("Frame")
    panel.Name = name
    panel.Size = UDim2.new(1, -24, 1, -154)
    panel.Position = UDim2.new(0, 12, 0, 142)
    panel.BackgroundTransparency = 1
    panel.Visible = false
    panel.Parent = term

    local card = Instance.new("Frame")
    card.Size = UDim2.new(0, 420, 0, 160)
    card.AnchorPoint = Vector2.new(0.5, 0.5)
    card.Position = UDim2.new(0.5, 0, 0.5, 0)
    card.BackgroundColor3 = BG_PANEL
    card.BackgroundTransparency = 0.1
    card.BorderSizePixel = 0
    card.Parent = panel

    local cornerC = Instance.new("UICorner")
    cornerC.CornerRadius = UDim.new(0, 12)
    cornerC.Parent = card

    local strokeC = Instance.new("UIStroke")
    strokeC.Color = STROKE_DIM
    strokeC.Thickness = 1
    strokeC.Transparency = 0.4
    strokeC.Parent = card

    local accentBar = Instance.new("Frame")
    accentBar.Size = UDim2.new(0, 3, 0, 28)
    accentBar.Position = UDim2.new(0, 20, 0, 22)
    accentBar.BackgroundColor3 = accent
    accentBar.BorderSizePixel = 0
    accentBar.Parent = card
    local accCorner = Instance.new("UICorner")
    accCorner.CornerRadius = UDim.new(0, 2)
    accCorner.Parent = accentBar

    local headlineLbl = Instance.new("TextLabel")
    headlineLbl.Size = UDim2.new(1, -50, 0, 22)
    headlineLbl.Position = UDim2.new(0, 32, 0, 24)
    headlineLbl.BackgroundTransparency = 1
    headlineLbl.Text = headline
    headlineLbl.TextColor3 = TEXT_PRIMARY
    headlineLbl.TextXAlignment = Enum.TextXAlignment.Left
    headlineLbl.Font = Enum.Font.GothamBold
    headlineLbl.TextSize = 16
    headlineLbl.Parent = card

    local bodyLbl = Instance.new("TextLabel")
    bodyLbl.Size = UDim2.new(1, -40, 1, -64)
    bodyLbl.Position = UDim2.new(0, 20, 0, 56)
    bodyLbl.BackgroundTransparency = 1
    bodyLbl.Text = body
    bodyLbl.TextColor3 = TEXT_DIM
    bodyLbl.TextXAlignment = Enum.TextXAlignment.Left
    bodyLbl.TextYAlignment = Enum.TextYAlignment.Top
    bodyLbl.TextWrapped = true
    bodyLbl.Font = Enum.Font.GothamBold
    bodyLbl.TextSize = 12
    bodyLbl.Parent = card

    return panel
end

local function makeListPanel(name, accent, emptyTitle, emptyBody)
    local panel = Instance.new("Frame")
    panel.Name = name
    panel.Size = UDim2.new(1, -24, 1, -154)
    panel.Position = UDim2.new(0, 12, 0, 142)
    panel.BackgroundTransparency = 1
    panel.Visible = false
    panel.Parent = term

    local scroll = Instance.new("ScrollingFrame")
    scroll.Name = "List"
    scroll.Size = UDim2.new(1, 0, 1, 0)
    scroll.BackgroundTransparency = 1
    scroll.BorderSizePixel = 0
    scroll.ScrollBarThickness = 4
    scroll.ScrollBarImageColor3 = ACCENT_TEAL
    scroll.ScrollingDirection = Enum.ScrollingDirection.Y
    scroll.CanvasSize = UDim2.new(0, 0, 0, 0)
    scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
    scroll.Parent = panel

    local layout = Instance.new("UIListLayout")
    layout.SortOrder = Enum.SortOrder.LayoutOrder
    layout.Padding = UDim.new(0, 6)
    layout.Parent = scroll

    local pad = Instance.new("UIPadding")
    pad.PaddingTop = UDim.new(0, 6)
    pad.PaddingBottom = UDim.new(0, 6)
    pad.PaddingLeft = UDim.new(0, 4)
    pad.PaddingRight = UDim.new(0, 4)
    pad.Parent = scroll

    local empty = Instance.new("Frame")
    empty.Name = "Empty"
    empty.Size = UDim2.new(1, 0, 0, 140)
    empty.BackgroundColor3 = BG_PANEL
    empty.BackgroundTransparency = 0.1
    empty.BorderSizePixel = 0
    empty.LayoutOrder = 1
    empty.Parent = scroll

    local ec = Instance.new("UICorner")
    ec.CornerRadius = UDim.new(0, 12)
    ec.Parent = empty

    local es = Instance.new("UIStroke")
    es.Color = STROKE_DIM
    es.Thickness = 1
    es.Transparency = 0.4
    es.Parent = empty

    local bar = Instance.new("Frame")
    bar.Size = UDim2.new(0, 3, 0, 28)
    bar.Position = UDim2.new(0, 20, 0, 22)
    bar.BackgroundColor3 = accent
    bar.BorderSizePixel = 0
    bar.Parent = empty
    local bc = Instance.new("UICorner")
    bc.CornerRadius = UDim.new(0, 2)
    bc.Parent = bar

    local h = Instance.new("TextLabel")
    h.Size = UDim2.new(1, -50, 0, 22)
    h.Position = UDim2.new(0, 32, 0, 24)
    h.BackgroundTransparency = 1
    h.Text = emptyTitle
    h.TextColor3 = TEXT_PRIMARY
    h.TextXAlignment = Enum.TextXAlignment.Left
    h.Font = Enum.Font.GothamBold
    h.TextSize = 16
    h.Parent = empty

    local b = Instance.new("TextLabel")
    b.Size = UDim2.new(1, -40, 1, -64)
    b.Position = UDim2.new(0, 20, 0, 56)
    b.BackgroundTransparency = 1
    b.Text = emptyBody
    b.TextColor3 = TEXT_DIM
    b.TextXAlignment = Enum.TextXAlignment.Left
    b.TextYAlignment = Enum.TextYAlignment.Top
    b.TextWrapped = true
    b.Font = Enum.Font.GothamBold
    b.TextSize = 12
    b.Parent = empty

    return panel, scroll, empty
end

local portfolioPanel, portfolioScroll, portfolioEmpty = makeListPanel("PortfolioPanel", ACCENT_LIME, "Portfolio", "Your open positions will surface here. Buy a coin from Pulse to seed your portfolio.")
terminalTabs.panels.portfolio = portfolioPanel

local historyPanel, historyScroll, historyEmpty = makeListPanel("HistoryPanel", COL_AMBER, "Trade history", "Every fill you take is logged here with size, side, price, and the SOL flow.")
terminalTabs.panels.history = historyPanel

-- ============ ROYALTIES PANEL (creator cashout) ============
-- Shows the player's accrued creator royalties (0.5% of trade volume on coins
-- they launched) and the prestige cashout tiers. Claiming a tier opens a Robux
-- T-shirt purchase prompt; on success the server burns the tier's ROL cost.
-- Wrapped in do/end so its locals (panel handles, gold colors) don't sit in
-- the chunk-level register budget. refreshRoyalties is stored on termPanels,
-- so it stays reachable outside this block.
do
local royaltyPanel, royaltyScroll, royaltyEmpty = makeListPanel(
    "RoyaltyPanel", COL_AMBER, "Creator Royalties",
    "Launch coins that others trade to earn royalties. 0.5% of every trade's ROL volume on your coins accrues here. Cash out your earnings for exclusive prestige shirts.")
terminalTabs.panels.royalties = royaltyPanel

local GOLD_BRIGHT = Color3.fromRGB(255, 208, 88)
local GOLD_DEEP   = Color3.fromRGB(150, 110, 40)

-- Helper: build a clean section divider with kicker text.
local function makeSectionHeader(parent, kicker, order)
    local h = Instance.new("TextLabel")
    h.Size = UDim2.new(1, -8, 0, 16)
    h.BackgroundTransparency = 1
    h.Text = kicker
    h.TextColor3 = TEXT_FAINT
    h.TextXAlignment = Enum.TextXAlignment.Left
    h.Font = Enum.Font.GothamBold
    h.TextSize = 10
    h.LayoutOrder = order
    h.Parent = parent
    return h
end

termPanels.refreshRoyalties = function()
    -- Wipe ALL row children so duplicate headers can't stack.
    for _, ch in ipairs(royaltyScroll:GetChildren()) do
        if (ch:IsA("Frame") or ch:IsA("TextButton") or ch:IsA("TextLabel")) and ch.Name ~= "Empty" then
            ch:Destroy()
        end
    end

    local resp
    pcall(function() resp = GameEvents.GetROLListings:InvokeServer() end)
    if not resp then return end

    local lifetime = resp.royaltyLifetime or 0
    local marketEarned = resp.myRolEarned or 0
    local rolPerRobux = resp.rolPerRobux or 100
    local myShirtId = resp.myShirtId or 0
    local myShirtPrice = resp.myShirtPrice or 0
    local myShirtName = resp.myShirtName or ""

    royaltyEmpty.Visible = false  -- new design always shows the market + listing input
    local order = 0
    local function next_() order = order + 1; return order end

    -- ====== Summary card: lifetime royalties + market earnings ======
    local summary = Instance.new("Frame")
    summary.Name = "Summary"
    summary.Size = UDim2.new(1, -8, 0, 72)
    summary.BackgroundColor3 = Color3.fromRGB(20, 18, 12)
    summary.BackgroundTransparency = 0.05
    summary.BorderSizePixel = 0
    summary.LayoutOrder = next_()
    summary.Parent = royaltyScroll
    do
        local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, 10); c.Parent = summary
        local st = Instance.new("UIStroke"); st.Color = GOLD_DEEP; st.Thickness = 1; st.Transparency = 0.35; st.Parent = summary
    end
    -- Left half: lifetime royalties earned
    local lhsKicker = Instance.new("TextLabel")
    lhsKicker.Size = UDim2.new(0.5, -14, 0, 12); lhsKicker.Position = UDim2.new(0, 14, 0, 12)
    lhsKicker.BackgroundTransparency = 1; lhsKicker.Text = "LIFETIME ROYALTIES"
    lhsKicker.TextColor3 = GOLD_DEEP; lhsKicker.TextXAlignment = Enum.TextXAlignment.Left
    lhsKicker.Font = Enum.Font.GothamBold; lhsKicker.TextSize = 9; lhsKicker.Parent = summary
    local lhsVal = Instance.new("TextLabel")
    lhsVal.Size = UDim2.new(0.5, -14, 0, 26); lhsVal.Position = UDim2.new(0, 14, 0, 26)
    lhsVal.BackgroundTransparency = 1
    lhsVal.Text = formatCompact(math.floor(lifetime)) .. " ROL"
    lhsVal.TextColor3 = GOLD_BRIGHT; lhsVal.TextXAlignment = Enum.TextXAlignment.Left
    lhsVal.Font = Enum.Font.GothamBlack; lhsVal.TextSize = 20; lhsVal.Parent = summary
    local lhsSub = Instance.new("TextLabel")
    lhsSub.Size = UDim2.new(0.5, -14, 0, 12); lhsSub.Position = UDim2.new(0, 14, 0, 54)
    lhsSub.BackgroundTransparency = 1; lhsSub.Text = "from your coins' trading"
    lhsSub.TextColor3 = TEXT_DIM; lhsSub.TextXAlignment = Enum.TextXAlignment.Left
    lhsSub.Font = Enum.Font.GothamMedium; lhsSub.TextSize = 10; lhsSub.Parent = summary
    -- Right half: ROL bought from market
    local rhsKicker = Instance.new("TextLabel")
    rhsKicker.Size = UDim2.new(0.5, -14, 0, 12); rhsKicker.Position = UDim2.new(0.5, 0, 0, 12)
    rhsKicker.BackgroundTransparency = 1; rhsKicker.Text = "BOUGHT FROM MARKET"
    rhsKicker.TextColor3 = GOLD_DEEP; rhsKicker.TextXAlignment = Enum.TextXAlignment.Left
    rhsKicker.Font = Enum.Font.GothamBold; rhsKicker.TextSize = 9; rhsKicker.Parent = summary
    local rhsVal = Instance.new("TextLabel")
    rhsVal.Size = UDim2.new(0.5, -14, 0, 26); rhsVal.Position = UDim2.new(0.5, 0, 0, 26)
    rhsVal.BackgroundTransparency = 1
    rhsVal.Text = formatCompact(math.floor(marketEarned)) .. " ROL"
    rhsVal.TextColor3 = GOLD_BRIGHT; rhsVal.TextXAlignment = Enum.TextXAlignment.Left
    rhsVal.Font = Enum.Font.GothamBlack; rhsVal.TextSize = 20; rhsVal.Parent = summary
    local rhsSub = Instance.new("TextLabel")
    rhsSub.Size = UDim2.new(0.5, -14, 0, 12); rhsSub.Position = UDim2.new(0.5, 0, 0, 54)
    rhsSub.BackgroundTransparency = 1
    rhsSub.Text = string.format("%d R$ = 1 ROL", math.floor(1 / rolPerRobux + 0.5))
    rhsSub.TextColor3 = TEXT_DIM; rhsSub.TextXAlignment = Enum.TextXAlignment.Left
    rhsSub.Font = Enum.Font.GothamMedium; rhsSub.TextSize = 10; rhsSub.Parent = summary

    -- ====== "List your shirt" card ======
    makeSectionHeader(royaltyScroll, "MY ROL LISTING", next_())
    local listCard = Instance.new("Frame")
    listCard.Name = "ListingCard"
    listCard.Size = UDim2.new(1, -8, 0, 78)
    listCard.BackgroundColor3 = BG_PANEL
    listCard.BackgroundTransparency = 0.15
    listCard.BorderSizePixel = 0
    listCard.LayoutOrder = next_()
    listCard.Parent = royaltyScroll
    do
        local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, 10); c.Parent = listCard
        local st = Instance.new("UIStroke"); st.Color = STROKE_DIM; st.Thickness = 1; st.Transparency = 0.5; st.Parent = listCard
    end
    local idLabel = Instance.new("TextLabel")
    idLabel.Size = UDim2.new(0, 110, 0, 14); idLabel.Position = UDim2.new(0, 14, 0, 12)
    idLabel.BackgroundTransparency = 1; idLabel.Text = "ROBLOX SHIRT ID"
    idLabel.TextColor3 = TEXT_FAINT; idLabel.TextXAlignment = Enum.TextXAlignment.Left
    idLabel.Font = Enum.Font.GothamBold; idLabel.TextSize = 9; idLabel.Parent = listCard
    local idBox = Instance.new("TextBox")
    idBox.Size = UDim2.new(1, -260, 0, 30); idBox.Position = UDim2.new(0, 14, 0, 28)
    idBox.BackgroundColor3 = BG_DARK; idBox.BackgroundTransparency = 0.1
    idBox.BorderSizePixel = 0
    idBox.PlaceholderText = "Paste your shirt asset ID..."
    idBox.PlaceholderColor3 = TEXT_FAINT
    idBox.Text = myShirtId > 0 and tostring(myShirtId) or ""
    idBox.TextColor3 = TEXT_PRIMARY; idBox.TextXAlignment = Enum.TextXAlignment.Left
    idBox.Font = Enum.Font.RobotoMono; idBox.TextSize = 12
    idBox.ClearTextOnFocus = false; idBox.Parent = listCard
    do
        local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, 6); c.Parent = idBox
        local pad = Instance.new("UIPadding"); pad.PaddingLeft = UDim.new(0, 10); pad.PaddingRight = UDim.new(0, 10); pad.Parent = idBox
    end
    local statusLbl = Instance.new("TextLabel")
    statusLbl.Size = UDim2.new(1, -28, 0, 14); statusLbl.Position = UDim2.new(0, 14, 0, 60)
    statusLbl.BackgroundTransparency = 1
    statusLbl.TextColor3 = (myShirtId > 0) and COL_GREEN or TEXT_DIM
    statusLbl.TextXAlignment = Enum.TextXAlignment.Left
    statusLbl.Font = Enum.Font.GothamMedium; statusLbl.TextSize = 10
    if myShirtId > 0 then
        statusLbl.Text = string.format("Listed: '%s' \u{2022} %d R$ \u{2192} buyers receive %.2f ROL",
            myShirtName, myShirtPrice, myShirtPrice * rolPerRobux)
    else
        statusLbl.Text = "Not listed. Players can buy your shirt for ROL when you list one."
    end
    statusLbl.Parent = listCard

    local saveBtn = Instance.new("TextButton")
    saveBtn.Size = UDim2.new(0, 100, 0, 30); saveBtn.Position = UDim2.new(1, -226, 0, 28)
    saveBtn.BackgroundColor3 = GOLD_BRIGHT; saveBtn.BorderSizePixel = 0; saveBtn.AutoButtonColor = false
    saveBtn.Text = "LIST"; saveBtn.TextColor3 = Color3.fromRGB(20, 16, 6)
    saveBtn.Font = Enum.Font.GothamBold; saveBtn.TextSize = 12
    saveBtn.Parent = listCard
    do local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, 6); c.Parent = saveBtn end
    saveBtn.MouseButton1Click:Connect(function()
        local id = tonumber(idBox.Text) or 0
        GameEvents.RegisterCashoutShirt:FireServer(id)
        task.wait(0.5)
        if termPanels.refreshRoyalties then termPanels.refreshRoyalties() end
    end)

    local unlistBtn = Instance.new("TextButton")
    unlistBtn.Size = UDim2.new(0, 100, 0, 30); unlistBtn.Position = UDim2.new(1, -118, 0, 28)
    unlistBtn.BackgroundColor3 = Color3.fromRGB(40, 30, 30); unlistBtn.BorderSizePixel = 0; unlistBtn.AutoButtonColor = false
    unlistBtn.Text = "UNLIST"; unlistBtn.TextColor3 = COL_RED
    unlistBtn.Font = Enum.Font.GothamBold; unlistBtn.TextSize = 12
    unlistBtn.Visible = myShirtId > 0
    unlistBtn.Parent = listCard
    do local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, 6); c.Parent = unlistBtn end
    unlistBtn.MouseButton1Click:Connect(function()
        GameEvents.RegisterCashoutShirt:FireServer(0)
        idBox.Text = ""
        task.wait(0.5)
        if termPanels.refreshRoyalties then termPanels.refreshRoyalties() end
    end)

    -- ====== Browse other players' listings ======
    makeSectionHeader(royaltyScroll, "BUY ROL FROM PLAYERS", next_())
    local anyListings = false
    for _, listing in ipairs(resp.listings or {}) do
        if listing.sellerUserId and listing.sellerUserId ~= player.UserId then
            anyListings = true
            local row = Instance.new("Frame")
            row.Size = UDim2.new(1, -8, 0, 56)
            row.BackgroundColor3 = Color3.fromRGB(18, 18, 22)
            row.BackgroundTransparency = 0.05
            row.BorderSizePixel = 0
            row.LayoutOrder = next_()
            row.Parent = royaltyScroll
            do
                local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, 10); c.Parent = row
                local st = Instance.new("UIStroke"); st.Color = STROKE_DIM; st.Thickness = 1; st.Transparency = 0.55; st.Parent = row
            end
            local seller = Instance.new("TextLabel")
            seller.Size = UDim2.new(0.5, -14, 0, 18); seller.Position = UDim2.new(0, 14, 0, 9)
            seller.BackgroundTransparency = 1
            seller.Text = "@" .. (listing.sellerName or "player")
            seller.TextColor3 = TEXT_PRIMARY; seller.TextXAlignment = Enum.TextXAlignment.Left
            seller.Font = Enum.Font.GothamBold; seller.TextSize = 13; seller.Parent = row
            local sub = Instance.new("TextLabel")
            sub.Size = UDim2.new(0.5, -14, 0, 14); sub.Position = UDim2.new(0, 14, 0, 30)
            sub.BackgroundTransparency = 1
            sub.Text = string.format("%d R$ \u{2192} %s ROL", listing.robux, formatCompact(listing.rolCredited))
            sub.TextColor3 = TEXT_DIM; sub.TextXAlignment = Enum.TextXAlignment.Left
            sub.Font = Enum.Font.GothamMedium; sub.TextSize = 11; sub.Parent = row
            local buyBtn = Instance.new("TextButton")
            buyBtn.Size = UDim2.new(0, 100, 0, 32); buyBtn.Position = UDim2.new(1, -114, 0.5, -16)
            buyBtn.BackgroundColor3 = GOLD_BRIGHT; buyBtn.BorderSizePixel = 0; buyBtn.AutoButtonColor = false
            buyBtn.Text = "BUY"; buyBtn.TextColor3 = Color3.fromRGB(20, 16, 6)
            buyBtn.Font = Enum.Font.GothamBold; buyBtn.TextSize = 12
            buyBtn.Parent = row
            do local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, 6); c.Parent = buyBtn end
            buyBtn.MouseButton1Click:Connect(function()
                GameEvents.BuyROLFromListing:FireServer(listing.sellerUserId)
            end)
        end
    end
    if not anyListings then
        local empty = Instance.new("TextLabel")
        empty.Size = UDim2.new(1, -8, 0, 44); empty.BackgroundTransparency = 1
        empty.Text = "No listings yet. Be the first — paste your shirt ID above."
        empty.TextColor3 = TEXT_FAINT; empty.Font = Enum.Font.GothamMedium; empty.TextSize = 12
        empty.LayoutOrder = next_(); empty.Parent = royaltyScroll
    end
end
end -- end of royalties-panel do/end (frees panel-handle + color locals)

-- Lifetime trading stats, fetched async from the server. Populated by
-- termPanels.refreshPortfolioStats. Re-rendered into a stats card at the top
-- of the portfolio scroll.
local portfolioStats = nil
local portfolioStatsView = "pnl"   -- "pnl" or "vol" — which top-trades list is shown

local function clearStatsCard()
    local existing = portfolioScroll:FindFirstChild("StatsCard")
    if existing then existing:Destroy() end
end

local function buildStatsCard()
    clearStatsCard()
    local s = portfolioStats or {
        lifetimePnl = 0, totalBuyCount = 0, totalSellCount = 0,
        totalBoughtSol = 0, totalSoldSol = 0,
        topPnlTrades = {}, topVolTrades = {},
    }

    local card = Instance.new("Frame")
    card.Name = "StatsCard"
    card.Size = UDim2.new(1, 0, 0, 196)
    card.BackgroundColor3 = BG_CARD
    card.BorderSizePixel = 0
    card.LayoutOrder = 1
    card.Parent = portfolioScroll
    local cc = Instance.new("UICorner") cc.CornerRadius = UDim.new(0, 10) cc.Parent = card
    local cs = Instance.new("UIStroke") cs.Color = STROKE_DIM cs.Thickness = 1 cs.Transparency = 0.45 cs.Parent = card

    -- Header: lifetime PNL big number, sign-coloured.
    local pnl = s.lifetimePnl or 0
    local pnlCol = pnl >= 0 and ACCENT_LIME or COL_RED
    local pnlLabel = Instance.new("TextLabel")
    pnlLabel.Size = UDim2.new(1, -24, 0, 16)
    pnlLabel.Position = UDim2.new(0, 12, 0, 10)
    pnlLabel.BackgroundTransparency = 1
    pnlLabel.Text = "LIFETIME PNL"
    pnlLabel.TextColor3 = TEXT_DIM
    pnlLabel.TextXAlignment = Enum.TextXAlignment.Left
    pnlLabel.Font = Enum.Font.GothamBold
    pnlLabel.TextSize = 11
    pnlLabel.Parent = card

    local pnlVal = Instance.new("TextLabel")
    pnlVal.Size = UDim2.new(1, -24, 0, 28)
    pnlVal.Position = UDim2.new(0, 12, 0, 26)
    pnlVal.BackgroundTransparency = 1
    pnlVal.Text = string.format("%s%s ROL", pnl >= 0 and "+" or "", formatSol(pnl))
    pnlVal.TextColor3 = pnlCol
    pnlVal.TextXAlignment = Enum.TextXAlignment.Left
    pnlVal.Font = Enum.Font.GothamBold
    pnlVal.TextSize = 22
    pnlVal.Parent = card

    -- Stat chips row: buys / sells / volume
    local function makeStatChip(parent, x, label, value, color)
        local chip = Instance.new("Frame")
        chip.Size = UDim2.new(0, 96, 0, 40)
        chip.Position = UDim2.new(0, x, 0, 60)
        chip.BackgroundColor3 = BG_PANEL
        chip.BorderSizePixel = 0
        chip.Parent = parent
        local c = Instance.new("UICorner") c.CornerRadius = UDim.new(0, 6) c.Parent = chip
        local l = Instance.new("TextLabel")
        l.Size = UDim2.new(1, -8, 0, 12)
        l.Position = UDim2.new(0, 6, 0, 4)
        l.BackgroundTransparency = 1
        l.Text = label
        l.TextColor3 = TEXT_DIM
        l.TextXAlignment = Enum.TextXAlignment.Left
        l.Font = Enum.Font.GothamBold
        l.TextSize = 10
        l.Parent = chip
        local v = Instance.new("TextLabel")
        v.Size = UDim2.new(1, -8, 0, 18)
        v.Position = UDim2.new(0, 6, 0, 18)
        v.BackgroundTransparency = 1
        v.Text = value
        v.TextColor3 = color
        v.TextXAlignment = Enum.TextXAlignment.Left
        v.Font = Enum.Font.GothamBold
        v.TextSize = 14
        v.Parent = chip
    end
    makeStatChip(card, 12,  "BUYS",   tostring(s.totalBuyCount or 0),  ACCENT_LIME)
    makeStatChip(card, 114, "SELLS",  tostring(s.totalSellCount or 0), COL_RED)
    makeStatChip(card, 216, "VOLUME", formatSol((s.totalBoughtSol or 0) + (s.totalSoldSol or 0)), TEXT_PRIMARY)

    -- Sub-tabs for top trades.
    local function makeTabBtn(parent, x, key, label)
        local btn = Instance.new("TextButton")
        btn.Size = UDim2.new(0, 92, 0, 22)
        btn.Position = UDim2.new(0, x, 0, 108)
        btn.BackgroundColor3 = portfolioStatsView == key and ACCENT_LIME or BG_PANEL
        btn.BorderSizePixel = 0
        btn.Text = label
        btn.TextColor3 = portfolioStatsView == key and Color3.new(0, 0, 0) or TEXT_DIM
        btn.Font = Enum.Font.GothamBold
        btn.TextSize = 11
        btn.AutoButtonColor = false
        btn.Parent = parent
        local c = Instance.new("UICorner") c.CornerRadius = UDim.new(0, 6) c.Parent = btn
        btn.MouseButton1Click:Connect(function()
            portfolioStatsView = key
            buildStatsCard()
        end)
    end
    makeTabBtn(card, 12, "pnl", "TOP BY PNL")
    makeTabBtn(card, 110, "vol", "TOP BY VOLUME")

    -- Top trades list (top 3 rows).
    local list = portfolioStatsView == "pnl" and (s.topPnlTrades or {}) or (s.topVolTrades or {})
    for i = 1, 3 do
        local row = Instance.new("Frame")
        row.Size = UDim2.new(1, -24, 0, 18)
        row.Position = UDim2.new(0, 12, 0, 138 + (i - 1) * 20)
        row.BackgroundTransparency = 1
        row.Parent = card

        local entry = list[i]
        if entry then
            local sym = Instance.new("TextLabel")
            sym.Size = UDim2.new(0, 90, 1, 0)
            sym.BackgroundTransparency = 1
            sym.Text = string.format("%d. $%s", i, entry.symbol or "?")
            sym.TextColor3 = TEXT_PRIMARY
            sym.TextXAlignment = Enum.TextXAlignment.Left
            sym.Font = Enum.Font.GothamBold
            sym.TextSize = 12
            sym.Parent = row

            local val = Instance.new("TextLabel")
            val.Size = UDim2.new(1, -90, 1, 0)
            val.BackgroundTransparency = 1
            val.TextXAlignment = Enum.TextXAlignment.Right
            val.Font = Enum.Font.GothamBold
            val.TextSize = 12
            val.Parent = row
            if portfolioStatsView == "pnl" then
                local p = entry.pnl or 0
                val.Text = string.format("%s%s ROL", p >= 0 and "+" or "", formatSol(p))
                val.TextColor3 = p >= 0 and ACCENT_LIME or COL_RED
            else
                local side = entry.side or "buy"
                val.Text = string.format("%s  %s ROL", side:upper(), formatSol(entry.sol or 0))
                val.TextColor3 = side == "buy" and ACCENT_LIME or COL_RED
            end
        else
            local emp = Instance.new("TextLabel")
            emp.Size = UDim2.new(1, 0, 1, 0)
            emp.BackgroundTransparency = 1
            emp.Text = string.format("%d.  —", i)
            emp.TextColor3 = TEXT_FAINT
            emp.TextXAlignment = Enum.TextXAlignment.Left
            emp.Font = Enum.Font.GothamBold
            emp.TextSize = 12
            emp.Parent = row
        end
    end
end

termPanels.refreshPortfolioStats = function()
    task.spawn(function()
        local ok, resp = pcall(function()
            return GameEvents.GetPortfolioStats:InvokeServer()
        end)
        if ok and type(resp) == "table" then
            portfolioStats = resp
            if termPanels.refreshPortfolio then termPanels.refreshPortfolio() end
        end
    end)
end

termPanels.refreshPortfolio = function()
    for _, child in ipairs(portfolioScroll:GetChildren()) do
        if child:IsA("Frame") and (child.Name == "PortRow" or child.Name == "StatsCard") then
            child:Destroy()
        end
    end
    buildStatsCard()
    local order = 2
    local any = false
    for sym, amount in pairs(playerPortfolio) do
        if amount and amount > 0 then
            any = true
            local snap = marketData[sym]
            local row = Instance.new("Frame")
            row.Name = "PortRow"
            row.Size = UDim2.new(1, 0, 0, 56)
            row.BackgroundColor3 = BG_CARD
            row.BorderSizePixel = 0
            row.LayoutOrder = order
            row.Parent = portfolioScroll
            order = order + 1
            local rc = Instance.new("UICorner") rc.CornerRadius = UDim.new(0, 8) rc.Parent = row
            local rs = Instance.new("UIStroke") rs.Color = STROKE_DIM rs.Thickness = 1 rs.Transparency = 0.4 rs.Parent = row

            local icon = Instance.new("Frame")
            icon.Size = UDim2.new(0, 36, 0, 36)
            icon.Position = UDim2.new(0, 10, 0, 10)
            icon.BackgroundTransparency = 1
            icon.ClipsDescendants = true
            icon.Parent = row
            if snap then
                renderIdenticon(icon, snap.iconSeed, snap.iconHue, snap.iconHue2)
            end

            local tick = Instance.new("TextLabel")
            tick.Size = UDim2.new(0.5, -56, 0, 18)
            tick.Position = UDim2.new(0, 56, 0, 8)
            tick.BackgroundTransparency = 1
            tick.Text = "$" .. sym
            tick.TextColor3 = TEXT_PRIMARY
            tick.TextXAlignment = Enum.TextXAlignment.Left
            tick.Font = Enum.Font.GothamBold
            tick.TextSize = 15
            tick.Parent = row

            local nm = Instance.new("TextLabel")
            nm.Size = UDim2.new(0.5, -56, 0, 14)
            nm.Position = UDim2.new(0, 56, 0, 28)
            nm.BackgroundTransparency = 1
            nm.Text = snap and (snap.name or "") or ""
            nm.TextColor3 = TEXT_DIM
            nm.TextXAlignment = Enum.TextXAlignment.Left
            nm.TextTruncate = Enum.TextTruncate.AtEnd
            nm.Font = Enum.Font.GothamBold
            nm.TextSize = 11
            nm.Parent = row

            local mv = (snap and (snap.price or 0) or 0) * amount
            local val = Instance.new("TextLabel")
            val.Size = UDim2.new(0.5, -16, 0, 18)
            val.Position = UDim2.new(0.5, 0, 0, 8)
            val.BackgroundTransparency = 1
            val.Text = formatSol(mv)
            val.TextColor3 = ACCENT_LIME
            val.TextXAlignment = Enum.TextXAlignment.Right
            val.Font = Enum.Font.GothamBold
            val.TextSize = 15
            val.Parent = row

            local cost = playerCostBasis[sym] or 0
            local plPct = 0
            if cost > 0 then plPct = (mv - cost) / cost end
            local plCol = plPct >= 0 and ACCENT_LIME or COL_RED
            local pl = Instance.new("TextLabel")
            pl.Size = UDim2.new(0.5, -16, 0, 14)
            pl.Position = UDim2.new(0.5, 0, 0, 28)
            pl.BackgroundTransparency = 1
            pl.Text = string.format("%s%.1f%% \u{2022} %s tok", plPct >= 0 and "+" or "", plPct * 100, formatCompact(amount))
            pl.TextColor3 = plCol
            pl.TextXAlignment = Enum.TextXAlignment.Right
            pl.Font = Enum.Font.GothamBold
            pl.TextSize = 11
            pl.Parent = row
        end
    end
    portfolioEmpty.Visible = not any
end

termPanels.refreshHistory = function()
    for _, child in ipairs(historyScroll:GetChildren()) do
        if child:IsA("Frame") and child.Name == "HistRow" then child:Destroy() end
    end
    local any = #termPanels.history > 0
    historyEmpty.Visible = not any
    for i, entry in ipairs(termPanels.history) do
        local row = Instance.new("Frame")
        row.Name = "HistRow"
        row.Size = UDim2.new(1, 0, 0, 48)
        row.BackgroundColor3 = BG_CARD
        row.BorderSizePixel = 0
        row.LayoutOrder = 1 + i
        row.Parent = historyScroll
        local rc = Instance.new("UICorner") rc.CornerRadius = UDim.new(0, 8) rc.Parent = row
        local rs = Instance.new("UIStroke") rs.Color = STROKE_DIM rs.Thickness = 1 rs.Transparency = 0.5 rs.Parent = row

        local sideCol = entry.side == "buy" and ACCENT_LIME or COL_RED
        local bar = Instance.new("Frame")
        bar.Size = UDim2.new(0, 4, 1, -12)
        bar.Position = UDim2.new(0, 8, 0, 6)
        bar.BackgroundColor3 = sideCol
        bar.BorderSizePixel = 0
        bar.Parent = row
        local bcc = Instance.new("UICorner") bcc.CornerRadius = UDim.new(0, 2) bcc.Parent = bar

        local sl = Instance.new("TextLabel")
        sl.Size = UDim2.new(0, 40, 0, 16)
        sl.Position = UDim2.new(0, 18, 0, 6)
        sl.BackgroundTransparency = 1
        sl.Text = entry.side == "buy" and "BUY" or "SELL"
        sl.TextColor3 = sideCol
        sl.TextXAlignment = Enum.TextXAlignment.Left
        sl.Font = Enum.Font.GothamBold
        sl.TextSize = 12
        sl.Parent = row

        local tk = Instance.new("TextLabel")
        tk.Size = UDim2.new(0.5, -60, 0, 18)
        tk.Position = UDim2.new(0, 60, 0, 6)
        tk.BackgroundTransparency = 1
        tk.Text = "$" .. (entry.symbol or "")
        tk.TextColor3 = TEXT_PRIMARY
        tk.TextXAlignment = Enum.TextXAlignment.Left
        tk.Font = Enum.Font.GothamBold
        tk.TextSize = 14
        tk.Parent = row

        local sub = Instance.new("TextLabel")
        sub.Size = UDim2.new(0.5, -22, 0, 14)
        sub.Position = UDim2.new(0, 18, 0, 26)
        sub.BackgroundTransparency = 1
        local ago = os.time() - (entry.t or os.time())
        local agoStr = ago < 60 and (ago.."s ago") or ago < 3600 and (math.floor(ago/60).."m ago") or (math.floor(ago/3600).."h ago")
        sub.Text = formatCompact(entry.tokens or 0) .. " tok \u{2022} " .. agoStr
        sub.TextColor3 = TEXT_DIM
        sub.TextXAlignment = Enum.TextXAlignment.Left
        sub.Font = Enum.Font.GothamBold
        sub.TextSize = 11
        sub.Parent = row

        local flow = entry.solFlow or 0
        local fl = Instance.new("TextLabel")
        fl.Size = UDim2.new(0.5, -16, 1, -8)
        fl.Position = UDim2.new(0.5, 0, 0, 4)
        fl.BackgroundTransparency = 1
        fl.Text = (flow >= 0 and "+" or "") .. formatSol(flow) .. " ROL"
        fl.TextColor3 = flow >= 0 and ACCENT_LIME or COL_RED
        fl.TextXAlignment = Enum.TextXAlignment.Right
        fl.TextYAlignment = Enum.TextYAlignment.Center
        fl.Font = Enum.Font.GothamBold
        fl.TextSize = 14
        fl.Parent = row
    end
end

-- ============ TAB SWITCH IMPL ============
terminalTabs.switch = function(id)
    if not terminalTabs.panels[id] then return end
    terminalTabs.active = id
    for tid, panel in pairs(terminalTabs.panels) do
        local was = panel.Visible
        panel.Visible = (tid == id)
        if tid == id and not was then   -- the new panel eases up into place
            local rest = panel:GetAttribute("RestPos") or panel.Position
            panel:SetAttribute("RestPos", rest)
            panel.Position = rest + UDim2.new(0, 0, 0, 14)
            TweenService:Create(panel, TweenInfo.new(0.3, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { Position = rest }):Play()
        end
    end
    for tid, t in pairs(terminalTabs.buttons) do
        if tid == id then
            t.button.BackgroundColor3 = Color3.fromRGB(28, 36, 50)
            t.button.TextColor3 = ACCENT_TEAL
            t.stroke.Color = ACCENT_TEAL
            t.stroke.Transparency = 0.4
        else
            t.button.BackgroundColor3 = BG_PANEL
            t.button.TextColor3 = TEXT_DIM
            t.stroke.Color = STROKE_DIM
            t.stroke.Transparency = 0.5
        end
    end
    if subtitle then
        if id == "pulse" then subtitle.Text = "/ Pulse"
        elseif id == "portfolio" then subtitle.Text = "/ Portfolio"
        elseif id == "history" then subtitle.Text = "/ History"
        elseif id == "royalties" then subtitle.Text = "/ Royalties"
        end
    end
    if id == "portfolio" and termPanels.refreshPortfolio then
        if termPanels.refreshPortfolioStats then termPanels.refreshPortfolioStats() end
        termPanels.refreshPortfolio()
    end
    if id == "history" and termPanels.refreshHistory then termPanels.refreshHistory() end
    if id == "royalties" and termPanels.refreshRoyalties then termPanels.refreshRoyalties() end
end
-- Initial selection
terminalTabs.switch("pulse")
end


-- ============ CARD RENDERING ============
local cardsBySymbol = {}
local openTradeModal -- forward declaration; assigned after trade modal is built

local function buildCard(snapshot)
    -- One flush row per coin (website / Axiom style), three lines:
    --   [icon]  $TICKER  name  [copy]                       MC $12.4K
    --           3m · holders 12 · ======== 34%               V $1.2K
    --           DEV 4%  T10 22%  SNP 1  TX 18 [buy/sell bar]   [⚡ 0.5]
    local P = _G.bloxfunPulse
    local card = Instance.new("Frame")
    card.Name = snapshot.symbol
    card.Size = UDim2.new(1, 0, 0, 86)
    card.BackgroundColor3 = BG_CARD
    card.BorderSizePixel = 0
    local line = Instance.new("Frame")
    line.Name = "Hairline"; line.Size = UDim2.new(1, 0, 0, 1); line.Position = UDim2.new(0, 0, 1, -1)
    line.BackgroundColor3 = STROKE_DIM; line.BorderSizePixel = 0; line.Parent = card
    local flash = Instance.new("Frame")
    flash.Name = "Flash"; flash.Size = UDim2.new(1, 0, 1, -1); flash.BackgroundColor3 = COL_GREEN
    flash.BackgroundTransparency = 1; flash.BorderSizePixel = 0; flash.ZIndex = 0; flash.Parent = card

    -- icon with a ring in the column colour
    local iconFrame = Instance.new("Frame")
    iconFrame.Name = "Icon"
    iconFrame.Size = UDim2.new(0, 54, 0, 54)
    iconFrame.Position = UDim2.new(0, 14, 0, 16)
    iconFrame.BackgroundColor3 = BG_INPUT
    iconFrame.ClipsDescendants = true
    iconFrame.Parent = card
    do
        local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, 11); c.Parent = iconFrame
        local s = Instance.new("UIStroke"); s.Name = "Ring"; s.Thickness = 2; s.Color = COL_BLUE; s.Parent = iconFrame
    end
    renderIdenticon(iconFrame, snapshot.iconSeed, snapshot.iconHue, snapshot.iconHue2)

    -- line 1: ticker, name, copy-CA, market cap
    local head = Instance.new("Frame")
    head.Name = "Head"; head.Size = UDim2.new(1, -200, 0, 20); head.Position = UDim2.new(0, 80, 0, 12)
    head.BackgroundTransparency = 1; head.Parent = card
    do
        local l = Instance.new("UIListLayout"); l.FillDirection = Enum.FillDirection.Horizontal
        l.VerticalAlignment = Enum.VerticalAlignment.Center; l.Padding = UDim.new(0, 7); l.SortOrder = Enum.SortOrder.LayoutOrder; l.Parent = head
    end
    local ticker = Instance.new("TextLabel")
    ticker.Name = "Ticker"; ticker.LayoutOrder = 1; ticker.AutomaticSize = Enum.AutomaticSize.X
    ticker.Size = UDim2.new(0, 0, 1, 0); ticker.BackgroundTransparency = 1
    ticker.Text = "$" .. snapshot.symbol; ticker.TextColor3 = TEXT_PRIMARY
    ticker.Font = Enum.Font.RobotoMono; ticker.TextSize = 15; ticker.Parent = head
    local name = Instance.new("TextLabel")
    name.Name = "Name"; name.LayoutOrder = 2; name.AutomaticSize = Enum.AutomaticSize.X
    name.Size = UDim2.new(0, 0, 1, 0); name.BackgroundTransparency = 1
    name.Text = snapshot.name or ""; name.TextColor3 = TEXT_DIM; name.TextTruncate = Enum.TextTruncate.AtEnd
    name.Font = Enum.Font.Gotham; name.TextSize = 12; name.Parent = head
    do  -- the name never pushes the copy button off the row
        local lim = Instance.new("UISizeConstraint"); lim.MaxSize = Vector2.new(150, 20); lim.Parent = name
    end
    local copy = Instance.new("TextButton")
    copy.Name = "Copy"; copy.LayoutOrder = 3; copy.Size = UDim2.new(0, 16, 0, 16)
    copy.BackgroundTransparency = 1; copy.Text = ""; copy.AutoButtonColor = false; copy.ZIndex = 4; copy.Parent = head
    do
        local back = Instance.new("Frame"); back.Size = UDim2.new(0, 8, 0, 9); back.Position = UDim2.new(0, 6, 0, 5)
        back.BackgroundColor3 = TEXT_FAINT; back.BorderSizePixel = 0; back.ZIndex = 4; back.Parent = copy
        local bc = Instance.new("UICorner"); bc.CornerRadius = UDim.new(0, 2); bc.Parent = back
        local front = Instance.new("Frame"); front.Size = UDim2.new(0, 8, 0, 9); front.Position = UDim2.new(0, 2, 0, 1)
        front.BackgroundColor3 = TEXT_DIM; front.BorderSizePixel = 0; front.ZIndex = 5; front.Parent = copy
        local fc = Instance.new("UICorner"); fc.CornerRadius = UDim.new(0, 2); fc.Parent = front
        copy.MouseEnter:Connect(function() front.BackgroundColor3 = TEXT_PRIMARY end)
        copy.MouseLeave:Connect(function() front.BackgroundColor3 = TEXT_DIM end)
        copy.MouseButton1Click:Connect(function()
            local snap = marketData[snapshot.symbol] or snapshot
            if _G.bloxfunShowCopy then _G.bloxfunShowCopy(snap.ca or "", "$" .. snapshot.symbol) end
        end)
    end
    do
        local pos = Instance.new("TextLabel")
        pos.Name = "Pos"; pos.LayoutOrder = 5; pos.AutomaticSize = Enum.AutomaticSize.X
        pos.Size = UDim2.new(0, 0, 0, 16); pos.BackgroundColor3 = COL_GREEN; pos.BackgroundTransparency = 0.85
        pos.Text = ""; pos.Visible = false; pos.TextColor3 = COL_GREEN; pos.Font = Enum.Font.RobotoMono; pos.TextSize = 11; pos.Parent = head
        local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, 4); c.Parent = pos
        local p = Instance.new("UIPadding"); p.PaddingLeft = UDim.new(0, 5); p.PaddingRight = UDim.new(0, 5); p.Parent = pos
    end
    local flame = Instance.new("TextLabel")
    flame.Name = "Flame"; flame.LayoutOrder = 4; flame.AutomaticSize = Enum.AutomaticSize.X
    flame.Size = UDim2.new(0, 0, 1, 0); flame.BackgroundTransparency = 1; flame.Text = ""
    flame.TextColor3 = COL_FIRE; flame.Font = Enum.Font.GothamBold; flame.TextSize = 10; flame.Parent = head

    local mcLabel = Instance.new("TextLabel")
    mcLabel.Name = "MC"; mcLabel.AnchorPoint = Vector2.new(1, 0)
    mcLabel.Size = UDim2.new(0, 120, 0, 20); mcLabel.Position = UDim2.new(1, -14, 0, 12)
    mcLabel.BackgroundTransparency = 1; mcLabel.RichText = true; mcLabel.Text = ""
    mcLabel.TextColor3 = COL_GREEN; mcLabel.TextXAlignment = Enum.TextXAlignment.Right
    mcLabel.Font = Enum.Font.RobotoMono; mcLabel.TextSize = 15; mcLabel.Parent = card

    -- line 2: age, holders, bonding bar + %, volume
    local age = Instance.new("TextLabel")
    age.Name = "Age"; age.Size = UDim2.new(0, 46, 0, 16); age.Position = UDim2.new(0, 80, 0, 36)
    age.BackgroundTransparency = 1; age.Text = ""; age.TextColor3 = COL_GREEN
    age.TextXAlignment = Enum.TextXAlignment.Left; age.Font = Enum.Font.RobotoMono; age.TextSize = 12; age.Parent = card
    local holders = Instance.new("Frame")
    holders.Name = "Holders"; holders.Size = UDim2.new(0, 44, 0, 16); holders.Position = UDim2.new(0, 126, 0, 36)
    holders.BackgroundTransparency = 1; holders.Parent = card
    do  -- little person glyph
        local hd = Instance.new("Frame"); hd.Size = UDim2.new(0, 5, 0, 5); hd.Position = UDim2.new(0, 3, 0, 3)
        hd.BackgroundColor3 = TEXT_FAINT; hd.BorderSizePixel = 0; hd.Parent = holders
        local hc = Instance.new("UICorner"); hc.CornerRadius = UDim.new(1, 0); hc.Parent = hd
        local bd = Instance.new("Frame"); bd.Size = UDim2.new(0, 9, 0, 5); bd.Position = UDim2.new(0, 1, 0, 9)
        bd.BackgroundColor3 = TEXT_FAINT; bd.BorderSizePixel = 0; bd.Parent = holders
        local bc = Instance.new("UICorner"); bc.CornerRadius = UDim.new(0, 3); bc.Parent = bd
        local v = Instance.new("TextLabel"); v.Name = "Value"; v.Size = UDim2.new(1, -14, 1, 0); v.Position = UDim2.new(0, 14, 0, 0)
        v.BackgroundTransparency = 1; v.Text = "0"; v.TextColor3 = TEXT_DIM; v.Font = Enum.Font.RobotoMono; v.TextSize = 12
        v.TextXAlignment = Enum.TextXAlignment.Left; v.Parent = holders
    end
    local barBg = Instance.new("Frame")
    barBg.Name = "BarBg"; barBg.Size = UDim2.new(1, -330, 0, 5); barBg.Position = UDim2.new(0, 176, 0, 42)
    barBg.BackgroundColor3 = BG_INPUT; barBg.BorderSizePixel = 0; barBg.Parent = card
    do local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(1, 0); c.Parent = barBg end
    local barFill = Instance.new("Frame")
    barFill.Name = "BarFill"; barFill.Size = UDim2.new(snapshot.progress or 0, 0, 1, 0)
    barFill.BackgroundColor3 = COL_BLUE; barFill.BorderSizePixel = 0; barFill.Parent = barBg
    do local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(1, 0); c.Parent = barFill end
    local pct = Instance.new("TextLabel")
    pct.Name = "Pct"; pct.AnchorPoint = Vector2.new(1, 0); pct.Size = UDim2.new(0, 46, 0, 16)
    pct.Position = UDim2.new(1, -100, 0, 36); pct.BackgroundTransparency = 1; pct.Text = "0%"
    pct.TextColor3 = TEXT_DIM; pct.TextXAlignment = Enum.TextXAlignment.Right; pct.Font = Enum.Font.RobotoMono; pct.TextSize = 12; pct.Parent = card
    local vol = Instance.new("TextLabel")
    vol.Name = "Vol"; vol.AnchorPoint = Vector2.new(1, 0); vol.Size = UDim2.new(0, 84, 0, 16)
    vol.Position = UDim2.new(1, -14, 0, 36); vol.BackgroundTransparency = 1; vol.RichText = true; vol.Text = ""
    vol.TextColor3 = TEXT_PRIMARY; vol.TextXAlignment = Enum.TextXAlignment.Right; vol.Font = Enum.Font.RobotoMono; vol.TextSize = 12; vol.Parent = card

    -- line 3: risk chips, tx count with buy/sell pressure, one-click buy
    local chips = Instance.new("TextLabel")
    chips.Name = "Chips"; chips.Size = UDim2.new(1, -260, 0, 16); chips.Position = UDim2.new(0, 80, 0, 58)
    chips.BackgroundTransparency = 1; chips.RichText = true; chips.Text = ""; chips.TextColor3 = TEXT_DIM
    chips.TextXAlignment = Enum.TextXAlignment.Left; chips.Font = Enum.Font.RobotoMono; chips.TextSize = 11; chips.Parent = card
    local tx = Instance.new("Frame")
    tx.Name = "Tx"; tx.AnchorPoint = Vector2.new(1, 0); tx.Size = UDim2.new(0, 84, 0, 16); tx.Position = UDim2.new(1, -96, 0, 58)
    tx.BackgroundTransparency = 1; tx.Visible = false; tx.Parent = card   -- TX hidden (user 2026-10-21)
    do
        local t = Instance.new("TextLabel"); t.Name = "Value"; t.Size = UDim2.new(0, 46, 1, 0); t.BackgroundTransparency = 1
        t.RichText = true; t.Text = ""; t.TextColor3 = TEXT_PRIMARY; t.Font = Enum.Font.RobotoMono; t.TextSize = 11
        t.TextXAlignment = Enum.TextXAlignment.Left; t.Parent = tx
        local bar = Instance.new("Frame"); bar.Name = "Pressure"; bar.Size = UDim2.new(0, 34, 0, 3); bar.Position = UDim2.new(1, -34, 0.5, -1)
        bar.BackgroundColor3 = COL_RED; bar.BorderSizePixel = 0; bar.Parent = tx
        local bc = Instance.new("UICorner"); bc.CornerRadius = UDim.new(1, 0); bc.Parent = bar
        local buys = Instance.new("Frame"); buys.Name = "Buys"; buys.Size = UDim2.new(0.5, 0, 1, 0)
        buys.BackgroundColor3 = COL_GREEN; buys.BorderSizePixel = 0; buys.Parent = bar
        local bc2 = Instance.new("UICorner"); bc2.CornerRadius = UDim.new(1, 0); bc2.Parent = buys
    end

    -- click anywhere on the row opens the coin; the quick-buy button sits above it
    local btn = Instance.new("TextButton")
    btn.Name = "Open"; btn.Size = UDim2.new(1, 0, 1, 0); btn.BackgroundTransparency = 1
    btn.Text = ""; btn.ZIndex = 2; btn.Parent = card
    do
        local hti = TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
        btn.MouseEnter:Connect(function() TweenService:Create(card, hti, { BackgroundColor3 = BG_CARD_HOVER }):Play() end)
        btn.MouseLeave:Connect(function() TweenService:Create(card, hti, { BackgroundColor3 = BG_CARD }):Play() end)
    end
    btn.MouseButton1Click:Connect(function()
        selectedSymbol = snapshot.symbol
        openTradeModal(marketData[snapshot.symbol] or snapshot)
    end)

    local qbtn = Instance.new("TextButton")
    qbtn.Name = "QuickBuy"; qbtn.AnchorPoint = Vector2.new(1, 0)
    qbtn.Size = UDim2.new(0, 72, 0, 22); qbtn.Position = UDim2.new(1, -14, 0, 55)
    qbtn.BackgroundColor3 = COL_BLUE; qbtn.BackgroundTransparency = 0.82; qbtn.AutoButtonColor = false
    qbtn.Text = "Buy 0.5"; qbtn.TextColor3 = Color3.fromRGB(160, 180, 236)
    qbtn.Font = Enum.Font.RobotoMono; qbtn.TextSize = 12; qbtn.ZIndex = 4; qbtn.Parent = card
    do
        local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, 11); c.Parent = qbtn
        local s = Instance.new("UIStroke"); s.Color = COL_BLUE; s.Thickness = 1; s.Transparency = 0.55; s.Parent = qbtn
        local qti = TweenInfo.new(0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
        qbtn.MouseEnter:Connect(function() TweenService:Create(qbtn, qti, { BackgroundTransparency = 0, TextColor3 = Color3.new(1, 1, 1) }):Play() end)
        qbtn.MouseLeave:Connect(function() TweenService:Create(qbtn, qti, { BackgroundTransparency = 0.82, TextColor3 = Color3.fromRGB(160, 180, 236) }):Play() end)
        qbtn.MouseButton1Click:Connect(function()
            local entry = P.laneOf[snapshot.symbol]
            local amount = P.quick[(entry and entry.lane) or "new"] or 0.5
            if (playerMoney or 0) < amount then
                showNotification("Not enough ROL for " .. tostring(amount), COL_RED)
                return
            end
            GameEvents.TradeCoin:FireServer(snapshot.symbol, "buy", amount)
            qbtn.Text = "Bought"
            task.delay(0.9, function() if qbtn.Parent then qbtn.Text = "Buy " .. tostring(P.quick[(P.laneOf[snapshot.symbol] or {}).lane or "new"]) end end)
            if _G.bloxfunAfterTrade then _G.bloxfunAfterTrade() end
        end)
    end
    return card
end

local function categorize(snapshot)
    if snapshot.phase == "migrated" then return "migrated" end
    if (snapshot.progress or 0) >= 0.5 then return "stretch" end
    return "new"
end

-- Symbol of the current "king" — highest-progress coin in FINAL STRETCH.
local kingSymbol = nil

local function applyCard(card, snapshot)
    local P = _G.bloxfunPulse
    local entry = P.laneOf[snapshot.symbol]
    local lane = entry and entry.lane or categorize(snapshot)
    local laneColor = (lane == "migrated" and ACCENT_LIME) or (lane == "stretch" and COL_AMBER) or COL_BLUE
    local prog = snapshot.phase == "migrated" and 1 or math.clamp(snapshot.progress or 0, 0, 1)
    card.MC.Text = string.format('<font color="#465066">MC </font>%s', formatMcUsd(snapshot.marketCap))
    card.Age.Text = formatAge(snapshot.launchedAt)
    card.Holders.Value.Text = tostring(snapshot.holderCount or 0)
    card.BarBg.BarFill.Size = UDim2.new(prog, 0, 1, 0)
    card.BarBg.BarFill.BackgroundColor3 = laneColor
    card.Pct.Text = lane == "migrated" and "GRAD" or string.format("%d%%", math.floor(prog * 100))
    card.Pct.TextColor3 = lane == "migrated" and ACCENT_LIME or TEXT_DIM
    card.Vol.Text = string.format('<font color="#465066">V </font>%s', formatMcUsd(snapshot.volume24h or 0))
    local ring = card.Icon:FindFirstChild("Ring")
    if ring then ring.Color = laneColor; ring.Transparency = 0.15 + 0.6 * (1 - prog) end
    -- risk chips (green when healthy, amber / red when concentrated)
    local function hex(c) return string.format("#%02x%02x%02x", math.floor(c.R * 255 + 0.5), math.floor(c.G * 255 + 0.5), math.floor(c.B * 255 + 0.5)) end
    local devP, topP = snapshot.devPct or 0, snapshot.top10Pct or 0
    local snp = snapshot.sniperCount or 0
    card.Chips.Text = string.format('<font color="#465066">DEV</font> <font color="%s">%s%%</font>   <font color="#465066">T10</font> <font color="%s">%s%%</font>',   -- SNP removed (user 2026-10-21)
        hex(pctColor(devP)), (devP < 0.1 and string.format("%.1f", devP * 100) or tostring(math.floor(devP * 100))), hex(pctColor(topP)), (topP < 0.1 and string.format("%.1f", topP * 100) or tostring(math.floor(topP * 100))))   -- shares of the 1B supply: one decimal under 10 %
    -- transactions in the recent tape and the buy/sell pressure
    local buys, sells = 0, 0
    for _, t in ipairs(snapshot.recentTrades or {}) do
        if t.side == "buy" then buys += 1 else sells += 1 end
    end
    card.Tx.Value.Text = string.format('<font color="#465066">TX</font> %d', buys + sells)
    local total = buys + sells
    card.Tx.Pressure.Buys.Size = UDim2.new(total > 0 and buys / total or 0.5, 0, 1, 0)
    local trendingUntil = trendingMap[snapshot.symbol]
    card.Head.Flame.Text = (trendingUntil and trendingUntil > os.time()) and "TRENDING" or ((kingSymbol == snapshot.symbol) and "KING" or "")
    card.Head.Flame.TextColor3 = (kingSymbol == snapshot.symbol) and COL_AMBER or COL_FIRE
    card.QuickBuy.Text = "Buy " .. tostring(P.quick[lane] or 0.5)
    do  -- your position on this coin
        local amt = (playerPortfolio and playerPortfolio[snapshot.symbol]) or 0
        local pill = card.Head:FindFirstChild("Pos")
        if pill then
            if amt > 0 then
                local cost = (playerCostBasis and playerCostBasis[snapshot.symbol]) or 0
                local pct = cost > 0 and (amt * (snapshot.price or 0) - cost) / cost * 100 or 0
                local col = pct >= 0 and COL_GREEN or COL_RED
                pill.Visible = true
                pill.Text = string.format("%s%.1f%%", pct >= 0 and "+" or "", pct)
                pill.TextColor3 = col; pill.BackgroundColor3 = col
            else
                pill.Visible = false
            end
        end
    end
    -- order: fresh = newest first, final stretch = closest to graduating first, graduated = newest graduation first
    if lane == "stretch" then card.LayoutOrder = -math.floor(prog * 100000)
    elseif lane == "migrated" then card.LayoutOrder = -(snapshot.graduatedAt or snapshot.launchedAt or 0)
    else card.LayoutOrder = -(snapshot.launchedAt or 0) end
end

local function placeCard(symbol, snapshot)
    local P = _G.bloxfunPulse
    local existing = cardsBySymbol[symbol]
    local target = categorize(snapshot)
    local targetParent = (target == "migrated" and colMigrated) or (target == "stretch" and colStretch) or colNew
    -- moved lanes: re-parent the same row (it used to compare a table's .Parent, so every row was rebuilt every tick)
    if existing and existing.card.Parent ~= targetParent then
        existing.card.Parent = targetParent
        existing.lane = target
    end
    if not existing then
        local card = buildCard(snapshot)
        if P.loaded then   -- arrivals after the board is up expand in smoothly (website row-drop)
            card.ClipsDescendants = true
            card.Size = UDim2.new(1, 0, 0, 0)
            TweenService:Create(card, TweenInfo.new(0.45, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { Size = UDim2.new(1, 0, 0, 86) }):Play()
            task.delay(0.5, function() if card.Parent then card.ClipsDescendants = false end end)
        end
        card.Parent = targetParent
        cardsBySymbol[symbol] = {card = card, lane = target}
        existing = cardsBySymbol[symbol]
        -- arrival: a soft highlight that fades out
        local fl = card:FindFirstChild("Flash")
        if fl then
            fl.BackgroundColor3 = COL_BLUE; fl.BackgroundTransparency = 0.82
            TweenService:Create(fl, TweenInfo.new(1.2, Enum.EasingStyle.Quad), {BackgroundTransparency = 1}):Play()
        end
    end
    P.laneOf[symbol] = { lane = target, qbLabel = existing.card:FindFirstChild("QuickBuy") }
    applyCard(existing.card, snapshot)
    if _G.bloxfunOnCard then pcall(_G.bloxfunOnCard, existing.card, snapshot) end   -- PulseExtras: dev line + linked post (2026-10-20)
    if _G.bloxfunApplyTerminalSearch then pcall(_G.bloxfunApplyTerminalSearch) end
end

local function pulseCard(symbol, side)
    local entry = cardsBySymbol[symbol]
    if not entry then return end
    local fl = entry.card:FindFirstChild("Flash")
    if not fl then return end
    fl.BackgroundColor3 = side == "sell" and COL_RED or COL_GREEN
    fl.BackgroundTransparency = 0.84
    TweenService:Create(fl, TweenInfo.new(0.7, Enum.EasingStyle.Quad), {BackgroundTransparency = 1}):Play()
end

local function recomputeKing()
    local bestSym, bestProg = nil, -1
    for symbol, snapshot in pairs(marketData) do
        if snapshot.phase == "curve" and (snapshot.progress or 0) >= 0.5 then
            if snapshot.progress > bestProg then
                bestSym = symbol
                bestProg = snapshot.progress
            end
        end
    end
    kingSymbol = bestSym
end

local function refreshAllCards()
    recomputeKing()
    local fresh = {}
    for symbol, snapshot in pairs(marketData) do
        fresh[symbol] = true
        placeCard(symbol, snapshot)
    end
    for symbol, entry in pairs(cardsBySymbol) do
        if not fresh[symbol] then
            entry.card:Destroy()
            cardsBySymbol[symbol] = nil
            _G.bloxfunPulse.laneOf[symbol] = nil
        end
    end
    -- column counts
    local n = { new = 0, stretch = 0, migrated = 0 }
    for _, entry in pairs(cardsBySymbol) do n[entry.lane] = (n[entry.lane] or 0) + 1 end
    for lane, lbl in pairs(_G.bloxfunPulse.counts) do lbl.Text = tostring(n[lane] or 0) end
    _G.bloxfunPulse.loaded = true
end

-- ============ ACTIVITY TICKER ============
local MAX_TICKER_CHIPS = 14
local nextChipOrder = 0

local function pushActivity(kind, payload)
    nextChipOrder = nextChipOrder + 1
    local chip = Instance.new("Frame")
    chip.Size = UDim2.new(0, 0, 0, 22) -- width set via AutomaticSize
    chip.BackgroundColor3 = BG_DARK
    chip.BackgroundTransparency = 0.2
    chip.BorderSizePixel = 0
    chip.AutomaticSize = Enum.AutomaticSize.X
    chip.LayoutOrder = -nextChipOrder -- newest first (leftmost)
    chip.Parent = tickerFlow

    local chipCorner = Instance.new("UICorner")
    chipCorner.CornerRadius = UDim.new(0, 6)
    chipCorner.Parent = chip

    local chipPad = Instance.new("UIPadding")
    chipPad.PaddingLeft = UDim.new(0, 8)
    chipPad.PaddingRight = UDim.new(0, 8)
    chipPad.Parent = chip

    local txt = Instance.new("TextLabel")
    txt.Size = UDim2.new(0, 0, 1, 0)
    txt.AutomaticSize = Enum.AutomaticSize.X
    txt.BackgroundTransparency = 1
    txt.Font = Enum.Font.GothamBold
    txt.TextSize = 11
    txt.Parent = chip

    if kind == "trade" then
        local color = payload.side == "buy" and COL_GREEN or COL_RED
        local sideTag = string.upper(payload.side or "?")
        txt.TextColor3 = TEXT_PRIMARY
        txt.RichText = true
        local who = payload.who or "?"
        if payload.bot then who = who:lower() end
        txt.Text = string.format(
            "<font color='#%s'>%s</font> %s <font color='#aaaaff'>$%s</font> %s",
            string.format("%02x%02x%02x", math.floor(color.R * 255), math.floor(color.G * 255), math.floor(color.B * 255)),
            sideTag, who, payload.symbol, formatSol(payload.sol or 0))
    elseif kind == "launch" then
        txt.TextColor3 = SOL_GRAD_TEAL
        txt.RichText = true
        txt.Text = string.format("LAUNCH <font color='#ffffff'>$%s</font> by %s", payload.symbol, payload.launcherName or "?")
    elseif kind == "graduate" then
        txt.TextColor3 = SOL_GRAD_MAGENTA
        txt.RichText = true
        txt.Text = string.format("GRADUATED <font color='#ffffff'>$%s</font>", payload.symbol)
    end

    -- Trim old chips
    local chips = {}
    for _, c in tickerFlow:GetChildren() do
        if c:IsA("Frame") then table.insert(chips, c) end
    end
    table.sort(chips, function(a, b) return a.LayoutOrder < b.LayoutOrder end)
    while #chips > MAX_TICKER_CHIPS do
        local oldest = table.remove(chips) -- highest LayoutOrder = oldest
        oldest:Destroy()
    end

    -- Quick fade-in
    chip.BackgroundTransparency = 1
    txt.TextTransparency = 1
    TweenService:Create(chip, TweenInfo.new(0.25), {BackgroundTransparency = 0.2}):Play()
    TweenService:Create(txt, TweenInfo.new(0.25), {TextTransparency = 0}):Play()
end

-- ============ COIN DETAIL PAGE ============
-- Full-screen detail view that opens when a coin card is clicked. Layout:
--   ┌────────────────────────────────────────────────────────┬─────────────┐
--   │ ← back   $TICKER  name   price   MC · holders · vol    │             │
--   │                                                        │   trade     │
--   │            (large candlestick chart)                   │   panel     │
--   │                                                        │             │
--   └────────────────────────────────────────────────────────┴─────────────┘
local tradeModal = Instance.new("Frame")
tradeModal.Name = "CoinDetail"
tradeModal.Size = UDim2.new(1, -16, 1, -66)
tradeModal.Active = true  -- swallow clicks so cards behind aren't reachable while a chart is open
tradeModal.Position = UDim2.new(0, 8, 0, 60)   -- below the title bar: balance, launch and close stay visible
tradeModal:SetAttribute("RestY", 60)
tradeModal.BackgroundColor3 = BG_DARK
tradeModal.BorderSizePixel = 0
tradeModal.Visible = false
tradeModal.ZIndex = 10
tradeModal.Parent = term

-- Full-terminal click blocker behind the modal. Active TextButton at the
-- term-level ZIndex 9 (just under modal=10) so cards in lane scrollers can't
-- receive clicks while a chart is open. Visibility tracks the modal.
do
	local tradeBackdrop = Instance.new("TextButton")
	tradeBackdrop.Name = "TradeBackdrop"
	tradeBackdrop.Size = UDim2.new(1, 0, 1, -57)
	tradeBackdrop.Position = UDim2.new(0, 0, 0, 57)
	tradeBackdrop.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
	tradeBackdrop.BackgroundTransparency = 0.55
	tradeBackdrop.BorderSizePixel = 0
	tradeBackdrop.AutoButtonColor = false
	tradeBackdrop.Text = ""
	tradeBackdrop.ZIndex = 9
	tradeBackdrop.Visible = false
	tradeBackdrop.Parent = term
	tradeModal:GetPropertyChangedSignal("Visible"):Connect(function()
		tradeBackdrop.Visible = tradeModal.Visible
	end)
end

local tmCorner = Instance.new("UICorner")
tmCorner.CornerRadius = UDim.new(0, 10)
tmCorner.Parent = tradeModal

local tmStroke = Instance.new("UIStroke")
tmStroke.Color = STROKE_DIM
tmStroke.Thickness = 1
tmStroke.Transparency = 0.2
tmStroke.Parent = tradeModal

-- Header bar
local tmHeader = Instance.new("Frame")
tmHeader.Name = "Header"
tmHeader.Size = UDim2.new(1, 0, 0, 66)
tmHeader.BackgroundColor3 = BG_PANEL
tmHeader.BorderSizePixel = 0
tmHeader.ZIndex = 11
tmHeader.Parent = tradeModal

local tmHeaderCorner = Instance.new("UICorner")
tmHeaderCorner.CornerRadius = UDim.new(0, 10)
tmHeaderCorner.Parent = tmHeader

local tmHeaderBottomMask = Instance.new("Frame")
tmHeaderBottomMask.Size = UDim2.new(1, 0, 0, 16)
tmHeaderBottomMask.Position = UDim2.new(0, 0, 1, -16)
tmHeaderBottomMask.BackgroundColor3 = BG_PANEL
tmHeaderBottomMask.BorderSizePixel = 0
tmHeaderBottomMask.ZIndex = 11
tmHeaderBottomMask.Parent = tmHeader

-- Back button on the far left
local tmClose = Instance.new("TextButton")
tmClose.Size = UDim2.new(0, 38, 0, 38)
tmClose.Position = UDim2.new(0, 14, 0, 13)
tmClose.BackgroundColor3 = BG_CARD
tmClose.Text = "\u{2190}"
tmClose.TextColor3 = TEXT_PRIMARY
tmClose.Font = Enum.Font.GothamBold
tmClose.TextSize = 22
tmClose.BorderSizePixel = 0
tmClose.ZIndex = 12
tmClose.Parent = tmHeader

local tmCloseCorner = Instance.new("UICorner")
tmCloseCorner.CornerRadius = UDim.new(0, 6)
tmCloseCorner.Parent = tmClose

tmClose.MouseButton1Click:Connect(function()
    local y = tradeModal:GetAttribute("RestY") or 60
    local tw = TweenService:Create(tradeModal, TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Position = UDim2.new(0, 8, 0, y + 18) })
    tw:Play()
    tw.Completed:Connect(function() tradeModal.Visible = false; tradeModal.Position = UDim2.new(0, 8, 0, y) end)
end)

-- Token icon (procedural identicon) — sits to the right of the back button
local tmIcon = Instance.new("Frame")
tmIcon.Name = "Icon"
tmIcon.Size = UDim2.new(0, 44, 0, 44)
tmIcon.Position = UDim2.new(0, 64, 0, 10)
tmIcon.BackgroundTransparency = 1
tmIcon.ClipsDescendants = true
tmIcon.ZIndex = 12
tmIcon.Parent = tmHeader

-- $TICKER (left, bold)
local tmTitle = Instance.new("TextLabel")
tmTitle.Size = UDim2.new(0, 160, 0, 28)
tmTitle.Position = UDim2.new(0, 118, 0, 10)
tmTitle.BackgroundTransparency = 1
tmTitle.Text = "$TOKEN"
tmTitle.TextColor3 = TEXT_PRIMARY
tmTitle.TextXAlignment = Enum.TextXAlignment.Left
tmTitle.Font = Enum.Font.GothamBold
tmTitle.TextSize = 24
tmTitle.ZIndex = 12
tmTitle.Parent = tmHeader

local tmName = Instance.new("TextLabel")
tmName.Size = UDim2.new(0, 340, 0, 18)
tmName.Position = UDim2.new(0, 118, 0, 36)
tmName.BackgroundTransparency = 1
tmName.Text = ""
tmName.TextColor3 = TEXT_DIM
tmName.TextXAlignment = Enum.TextXAlignment.Left
tmName.TextTruncate = Enum.TextTruncate.AtEnd
tmName.Font = Enum.Font.GothamBold
tmName.TextSize = 13
tmName.ZIndex = 12
tmName.Parent = tmHeader

-- Launcher's in-game tweet/lore line — shown right below the coin name.
-- Wraps to two lines max so a long lore field doesn't blow out the header.
local tmTweet = Instance.new("TextLabel")
tmTweet.Size = UDim2.new(0, 320, 0, 30)
tmTweet.Position = UDim2.new(0, 118, 0, 54)
tmTweet.BackgroundTransparency = 1
tmTweet.Text = ""
tmTweet.TextColor3 = Color3.fromRGB(160, 175, 195)
tmTweet.TextXAlignment = Enum.TextXAlignment.Left
tmTweet.TextYAlignment = Enum.TextYAlignment.Top
tmTweet.TextWrapped = true
tmTweet.Font = Enum.Font.Gotham
tmTweet.TextSize = 11
tmTweet.ZIndex = 12
tmTweet.Parent = tmHeader

-- Coin creator (dev) — small subtle "DA: @LauncherName" line below the CA pill.
-- Snapshot already includes launcher (UserId) + launcherName from the server.
-- Avatar thumb cache + fetcher mounted on _G to avoid burning file-scope locals.
if not _G.bloxfunChartAvatar then
    local cache = {}
    _G.bloxfunChartAvatar = function(userId)
        if not userId or userId <= 0 then return nil end
        local v = cache[userId]
        if type(v) == "string" then return v end
        if v == false then return nil end
        cache[userId] = false
        task.spawn(function()
            local ok, content = pcall(function()
                local c = game:GetService("Players"):GetUserThumbnailAsync(
                    userId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size150x150)
                return c
            end)
            if ok and content then cache[userId] = content else cache[userId] = nil end
        end)
        return nil
    end
end
do
	local tmDev = Instance.new("TextLabel")
	tmDev.Name = "TmDev"
	tmDev.AnchorPoint = Vector2.new(0, 0)
	tmDev.AutomaticSize = Enum.AutomaticSize.X
	tmDev.Size = UDim2.new(0, 0, 0, 14)
	tmDev.Position = UDim2.new(0, 118, 0, 98)
	tmDev.BackgroundTransparency = 1
	tmDev.Text = ""
	tmDev.TextColor3 = Color3.fromRGB(140, 156, 178)
	tmDev.TextXAlignment = Enum.TextXAlignment.Left
	tmDev.Font = Enum.Font.GothamMedium
	tmDev.TextSize = 11
	tmDev.ZIndex = 12
	tmDev.Parent = tmHeader
end

-- "X" social icon next to the DA label — click toggles the tweet hover card
-- (Axiom-style popup showing the launcher's avatar, name, and their tweet).
do
    local xBtn = Instance.new("TextButton")
    xBtn.Name = "TmTweetBtn"
    xBtn.Size = UDim2.new(0, 18, 0, 18)
    xBtn.Position = UDim2.new(0, 118, 0, 96)  -- repositioned by refresh after tmDev.AbsoluteSize is known
    xBtn.AutomaticSize = Enum.AutomaticSize.None
    xBtn.BackgroundColor3 = Color3.fromRGB(20, 22, 28)
    xBtn.BorderSizePixel = 0
    xBtn.AutoButtonColor = false
    xBtn.Text = "\u{1D54F}"  -- mathematical bold X (closest to twitter-X glyph)
    xBtn.TextColor3 = Color3.fromRGB(230, 235, 245)
    xBtn.Font = Enum.Font.GothamBold
    xBtn.TextSize = 11
    xBtn.ZIndex = 13
    xBtn.Visible = false
    xBtn.Parent = tmHeader
    local xc = Instance.new("UICorner"); xc.CornerRadius = UDim.new(0, 4); xc.Parent = xBtn

    -- Tweet hover card — opens on click, hides on outside click or close
    local card = Instance.new("Frame")
    card.Name = "TmTweetCard"
    card.Size = UDim2.new(0, 280, 0, 158)
    card.Position = UDim2.new(0, 118, 0, 64)   -- just under the compact header row
    card.BackgroundColor3 = Color3.fromRGB(15, 17, 22)
    card.BorderSizePixel = 0
    card.ZIndex = 30
    card.Visible = false
    card.Parent = tradeModal   -- above the chart (as a header child it was drawn under the chart and clipped)
    do
        local cc = Instance.new("UICorner"); cc.CornerRadius = UDim.new(0, 10); cc.Parent = card
        local cs = Instance.new("UIStroke"); cs.Color = Color3.fromRGB(45, 52, 62); cs.Thickness = 1; cs.Transparency = 0.3; cs.Parent = card
    end
    -- Header row: avatar + name + handle, with an X close button on the right
    local av = Instance.new("Frame")
    av.Size = UDim2.new(0, 38, 0, 38); av.Position = UDim2.new(0, 12, 0, 12)
    av.BackgroundColor3 = Color3.fromRGB(120, 80, 200); av.BorderSizePixel = 0
    av.ZIndex = 31; av.Parent = card
    local avc = Instance.new("UICorner"); avc.CornerRadius = UDim.new(1, 0); avc.Parent = av
    local avImg = Instance.new("ImageLabel")
    avImg.Name = "AvImg"; avImg.Size = UDim2.new(1, 0, 1, 0)
    avImg.BackgroundTransparency = 1; avImg.ImageTransparency = 1
    avImg.ScaleType = Enum.ScaleType.Fit; avImg.ZIndex = 32; avImg.Parent = av
    local avImgC = Instance.new("UICorner"); avImgC.CornerRadius = UDim.new(1, 0); avImgC.Parent = avImg
    local nameL = Instance.new("TextLabel")
    nameL.Name = "NameL"
    nameL.Size = UDim2.new(1, -90, 0, 18); nameL.Position = UDim2.new(0, 60, 0, 12)
    nameL.BackgroundTransparency = 1; nameL.Text = ""
    nameL.TextColor3 = Color3.fromRGB(240, 245, 252); nameL.Font = Enum.Font.GothamBold
    nameL.TextSize = 13; nameL.TextXAlignment = Enum.TextXAlignment.Left
    nameL.ZIndex = 31; nameL.Parent = card
    local handleL = Instance.new("TextLabel")
    handleL.Name = "HandleL"
    handleL.Size = UDim2.new(1, -90, 0, 14); handleL.Position = UDim2.new(0, 60, 0, 30)
    handleL.BackgroundTransparency = 1; handleL.Text = ""
    handleL.TextColor3 = Color3.fromRGB(140, 156, 178); handleL.Font = Enum.Font.Gotham
    handleL.TextSize = 11; handleL.TextXAlignment = Enum.TextXAlignment.Left
    handleL.ZIndex = 31; handleL.Parent = card
    local closeB = Instance.new("TextButton")
    closeB.Size = UDim2.new(0, 18, 0, 18); closeB.Position = UDim2.new(1, -28, 0, 10)
    closeB.BackgroundTransparency = 1; closeB.Text = "\u{2715}"
    closeB.TextColor3 = Color3.fromRGB(160, 175, 195); closeB.Font = Enum.Font.GothamBold
    closeB.TextSize = 13; closeB.ZIndex = 32; closeB.Parent = card
    local body = Instance.new("TextLabel")
    body.Name = "Body"
    body.Size = UDim2.new(1, -24, 0, 80); body.Position = UDim2.new(0, 12, 0, 60)
    body.BackgroundTransparency = 1; body.Text = ""
    body.TextColor3 = Color3.fromRGB(220, 228, 240); body.Font = Enum.Font.Gotham
    body.TextSize = 12; body.TextXAlignment = Enum.TextXAlignment.Left
    body.TextYAlignment = Enum.TextYAlignment.Top; body.TextWrapped = true
    body.ZIndex = 31; body.Parent = card
    closeB.MouseButton1Click:Connect(function() card.Visible = false end)
    xBtn.MouseButton1Click:Connect(function() card.Visible = not card.Visible end)
end

-- Contract address pill (Axiom-style): hexagon glyph + "CA:" + truncated
-- address (monospace) + copy icon, all on one tight auto-sized row. Sits
-- below the tweet/lore line. Click copies the full CA to clipboard.
local tmCA = Instance.new("TextButton")
tmCA.Name = "TmCA"
tmCA.AutomaticSize = Enum.AutomaticSize.X
tmCA.Size = UDim2.new(0, 0, 0, 20)
tmCA.Position = UDim2.new(0, 118, 0, 72)
tmCA.BackgroundColor3 = Color3.fromRGB(24, 27, 34)
tmCA.BackgroundTransparency = 0.1
tmCA.BorderSizePixel = 0
tmCA.AutoButtonColor = false
tmCA.Text = ""
tmCA.ZIndex = 12
tmCA.Visible = false
tmCA.Parent = tmHeader
do
    local cc = Instance.new("UICorner"); cc.CornerRadius = UDim.new(0, 6); cc.Parent = tmCA
    local st = Instance.new("UIStroke"); st.Color = STROKE_DIM; st.Thickness = 1; st.Transparency = 0.45; st.Parent = tmCA
    local pad = Instance.new("UIPadding")
    pad.PaddingLeft = UDim.new(0, 8); pad.PaddingRight = UDim.new(0, 8)
    pad.Parent = tmCA
    local row = Instance.new("UIListLayout")
    row.FillDirection = Enum.FillDirection.Horizontal
    row.VerticalAlignment = Enum.VerticalAlignment.Center
    row.SortOrder = Enum.SortOrder.LayoutOrder
    row.Padding = UDim.new(0, 6)
    row.Parent = tmCA
    -- hexagon glyph
    local hex = Instance.new("TextLabel")
    hex.Name = "Hex"; hex.LayoutOrder = 1
    hex.AutomaticSize = Enum.AutomaticSize.X
    hex.Size = UDim2.new(0, 0, 1, 0)
    hex.BackgroundTransparency = 1
    hex.Text = "\u{2B22}"  -- black hexagon
    hex.TextColor3 = Color3.fromRGB(120, 132, 152)
    hex.Font = Enum.Font.GothamBold; hex.TextSize = 11
    hex.ZIndex = 13; hex.Parent = tmCA
    -- "CA:" label
    local lbl = Instance.new("TextLabel")
    lbl.Name = "Label"; lbl.LayoutOrder = 2
    lbl.AutomaticSize = Enum.AutomaticSize.X
    lbl.Size = UDim2.new(0, 0, 1, 0)
    lbl.BackgroundTransparency = 1
    lbl.Text = "CA:"
    lbl.TextColor3 = Color3.fromRGB(150, 162, 182)
    lbl.Font = Enum.Font.GothamMedium; lbl.TextSize = 11
    lbl.ZIndex = 13; lbl.Parent = tmCA
    -- truncated address (monospace)
    local addr = Instance.new("TextLabel")
    addr.Name = "Addr"; addr.LayoutOrder = 3
    addr.AutomaticSize = Enum.AutomaticSize.X
    addr.Size = UDim2.new(0, 0, 1, 0)
    addr.BackgroundTransparency = 1
    addr.Text = ""
    addr.TextColor3 = Color3.fromRGB(214, 224, 238)
    addr.Font = Enum.Font.RobotoMono; addr.TextSize = 11
    addr.ZIndex = 13; addr.Parent = tmCA
    -- copy icon (two stacked papers)
    local copyWrap = Instance.new("Frame")
    copyWrap.Name = "Copy"; copyWrap.LayoutOrder = 4
    copyWrap.Size = UDim2.new(0, 12, 0, 13)
    copyWrap.BackgroundTransparency = 1
    copyWrap.ZIndex = 13; copyWrap.Parent = tmCA
    local cBack = Instance.new("Frame")
    cBack.Size = UDim2.new(0, 8, 0, 9); cBack.Position = UDim2.new(0, 4, 0, 4)
    cBack.BackgroundColor3 = Color3.fromRGB(120, 132, 152); cBack.BorderSizePixel = 0
    cBack.ZIndex = 13; cBack.Parent = copyWrap
    local cbc = Instance.new("UICorner"); cbc.CornerRadius = UDim.new(0, 2); cbc.Parent = cBack
    local cFront = Instance.new("Frame")
    cFront.Name = "CopyFront"
    cFront.Size = UDim2.new(0, 8, 0, 9); cFront.Position = UDim2.new(0, 0, 0, 0)
    cFront.BackgroundColor3 = Color3.fromRGB(200, 212, 230); cFront.BorderSizePixel = 0
    cFront.ZIndex = 14; cFront.Parent = copyWrap
    local cfc = Instance.new("UICorner"); cfc.CornerRadius = UDim.new(0, 2); cfc.Parent = cFront
end
do  -- CA pill restyle: "CA" + shortened address in a clean sans, copy icon
    local BS = "rbxasset://fonts/families/BuilderSans.json"
    tmCA.BackgroundColor3 = BG_INPUT
    tmCA.Size = UDim2.new(0, 0, 0, 22)
    local hex = tmCA:FindFirstChild("Hex"); if hex then hex.Visible = false end
    local lbl = tmCA:FindFirstChild("Label")
    if lbl then lbl.Text = "CA"; lbl.FontFace = Font.new(BS, Enum.FontWeight.Bold); lbl.TextSize = 11; lbl.TextColor3 = TEXT_FAINT end
    local addr = tmCA:FindFirstChild("Addr")
    if addr then addr.FontFace = Font.new(BS, Enum.FontWeight.Medium); addr.TextSize = 13; addr.TextColor3 = TEXT_DIM end
end
do  -- compact two-row identity: [$TICKER  Name] over [CA pill · DA · X · lore], aligned to the icon
    local BS = "rbxasset://fonts/families/BuilderSans.json"
    local function row(name, y, h, w)
        local r = Instance.new("Frame")
        r.Name = name; r.BackgroundTransparency = 1; r.Position = UDim2.new(0, 118, 0, y); r.Size = UDim2.new(0, w, 0, h)
        r.ZIndex = 12; r.Parent = tmHeader
        local l = Instance.new("UIListLayout")
        l.FillDirection = Enum.FillDirection.Horizontal; l.VerticalAlignment = Enum.VerticalAlignment.Center
        l.SortOrder = Enum.SortOrder.LayoutOrder; l.Padding = UDim.new(0, 8); l.Parent = r
        return r
    end
    local r1 = row("IdRow1", 8, 26, 500)
    local r2 = row("IdRow2", 38, 22, 600)
    tmTitle.AutomaticSize = Enum.AutomaticSize.X; tmTitle.Size = UDim2.new(0, 0, 1, 0); tmTitle.LayoutOrder = 1
    tmTitle.FontFace = Font.new(BS, Enum.FontWeight.Bold); tmTitle.TextSize = 22; tmTitle.Parent = r1
    tmName.AutomaticSize = Enum.AutomaticSize.X; tmName.Size = UDim2.new(0, 0, 1, 0); tmName.LayoutOrder = 2
    tmName.FontFace = Font.new(BS, Enum.FontWeight.Medium); tmName.TextSize = 15; tmName.TextYAlignment = Enum.TextYAlignment.Center
    tmName.TextTruncate = Enum.TextTruncate.None; tmName.Parent = r1
    local nameMax = Instance.new("UISizeConstraint"); nameMax.MaxSize = Vector2.new(260, 26); nameMax.Parent = tmName
    tmCA.LayoutOrder = 1; tmCA.Parent = r2
    local dev = tmHeader:FindFirstChild("TmDev")
    if dev then
        dev.LayoutOrder = 2; dev.Size = UDim2.new(0, 0, 1, 0); dev.TextYAlignment = Enum.TextYAlignment.Center
        dev.FontFace = Font.new(BS, Enum.FontWeight.Medium); dev.TextSize = 13; dev.Parent = r2
    end
    local xb = tmHeader:FindFirstChild("TmTweetBtn")
    if xb then xb.LayoutOrder = 3; xb.Parent = r2 end
    tmTweet.LayoutOrder = 4; tmTweet.Size = UDim2.new(0, 260, 1, 0); tmTweet.TextWrapped = false
    tmTweet.TextTruncate = Enum.TextTruncate.AtEnd; tmTweet.TextYAlignment = Enum.TextYAlignment.Center
    tmTweet.FontFace = Font.new(BS, Enum.FontWeight.Medium, Enum.FontStyle.Italic); tmTweet.TextSize = 13; tmTweet.TextColor3 = TEXT_DIM
    tmTweet.Parent = r2
end

-- Copy box: Roblox games can't write to the clipboard (setclipboard only exists in exploit
-- executors, so the old copy silently did nothing). Instead the full address opens in a box with
-- the text pre-selected: Ctrl+C copies it. Used by the CA pill and the Pulse rows' copy icons.
do
    local pop = Instance.new("Frame")
    pop.Name = "CopyBox"
    pop.AnchorPoint = Vector2.new(0.5, 0.5)
    pop.Size = UDim2.new(0, 460, 0, 132)
    pop.Position = UDim2.new(0.5, 0, 0.5, 0)
    pop.BackgroundColor3 = BG_PANEL
    pop.BorderSizePixel = 0
    pop.ZIndex = 200
    pop.Visible = false
    pop.Parent = term
    do
        local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, 12); c.Parent = pop
        local s = Instance.new("UIStroke"); s.Color = STROKE_BRIGHT; s.Thickness = 1; s.Parent = pop
    end
    local title = Instance.new("TextLabel")
    title.Size = UDim2.new(1, -60, 0, 18); title.Position = UDim2.new(0, 18, 0, 14)
    title.BackgroundTransparency = 1; title.Text = "CONTRACT ADDRESS"; title.TextColor3 = TEXT_DIM
    title.Font = Enum.Font.RobotoMono; title.TextSize = 12; title.TextXAlignment = Enum.TextXAlignment.Left
    title.ZIndex = 201; title.Parent = pop
    local close = Instance.new("TextButton")
    close.AnchorPoint = Vector2.new(1, 0); close.Size = UDim2.new(0, 26, 0, 26); close.Position = UDim2.new(1, -12, 0, 10)
    close.BackgroundColor3 = BG_INPUT; close.Text = "\u{00D7}"; close.TextColor3 = TEXT_DIM; close.Font = Enum.Font.GothamBold
    close.TextSize = 16; close.AutoButtonColor = false; close.ZIndex = 201; close.Parent = pop
    do local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, 7); c.Parent = close end
    local field = Instance.new("Frame")
    field.Size = UDim2.new(1, -36, 0, 40); field.Position = UDim2.new(0, 18, 0, 42)
    field.BackgroundColor3 = BG_INPUT; field.BorderSizePixel = 0; field.ZIndex = 201; field.Parent = pop
    do
        local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, 8); c.Parent = field
        local s = Instance.new("UIStroke"); s.Color = COL_BLUE; s.Thickness = 1; s.Transparency = 0.35; s.Parent = field
    end
    local box = Instance.new("TextBox")
    box.Size = UDim2.new(1, -24, 1, 0); box.Position = UDim2.new(0, 12, 0, 0)
    box.BackgroundTransparency = 1; box.ClearTextOnFocus = false; box.TextEditable = true
    box.Text = ""; box.TextColor3 = TEXT_PRIMARY; box.Font = Enum.Font.RobotoMono; box.TextSize = 14
    box.TextXAlignment = Enum.TextXAlignment.Left; box.TextTruncate = Enum.TextTruncate.None
    box.ClipsDescendants = true; box.ZIndex = 202; box.Parent = field
    local hint = Instance.new("TextLabel")
    hint.Size = UDim2.new(1, -36, 0, 16); hint.Position = UDim2.new(0, 18, 0, 96)
    hint.BackgroundTransparency = 1; hint.RichText = true
    hint.Text = 'Selected \u{2014} press <font color="#e8eef9"><b>Ctrl + C</b></font> to copy'
    hint.TextColor3 = TEXT_DIM; hint.Font = Enum.Font.Gotham; hint.TextSize = 12
    hint.TextXAlignment = Enum.TextXAlignment.Left; hint.ZIndex = 201; hint.Parent = pop
    local current = ""
    local function hide() pop.Visible = false; box:ReleaseFocus() end
    local function selectAll()
        box:CaptureFocus()
        box.SelectionStart = 1
        box.CursorPosition = #box.Text + 1
    end
    -- the address can't be edited by accident: any change snaps back and re-selects
    box:GetPropertyChangedSignal("Text"):Connect(function()
        if pop.Visible and box.Text ~= current then box.Text = current; task.defer(selectAll) end
    end)
    box.FocusLost:Connect(function(enter) if enter then hide() end end)
    close.MouseButton1Click:Connect(hide)
    game:GetService("UserInputService").InputBegan:Connect(function(input)
        if pop.Visible and input.KeyCode == Enum.KeyCode.Escape then hide() end
    end)
    _G.bloxfunShowCopy = function(ca, label)
        if not ca or ca == "" then return end
        current = ca
        title.Text = label and ("CONTRACT ADDRESS \u{00B7} " .. label) or "CONTRACT ADDRESS"
        box.Text = ca
        pop.Visible = true
        pcall(function() setclipboard(ca) end)   -- harmless no-op in normal clients
        task.defer(selectAll)
    end
end

tmCA.MouseButton1Click:Connect(function()
    local full = tmCA:GetAttribute("FullCA")
    if not full or full == "" then return end
    local addr = tmCA:FindFirstChild("Addr")
    if addr then
        addr.TextColor3 = COL_BLUE
        game:GetService("TweenService"):Create(addr, TweenInfo.new(0.8, Enum.EasingStyle.Quad),
            {TextColor3 = Color3.fromRGB(214, 224, 238)}):Play()
    end
    if _G.bloxfunShowCopy then _G.bloxfunShowCopy(full, tmTitle and tmTitle.Text or nil) end
end)


-- Price (center-large, the headline number)
local tmPrice = Instance.new("TextLabel")
tmPrice.Size = UDim2.new(0, 220, 0, 32)
tmPrice.Position = UDim2.new(0, 560, 0, 6)
tmPrice.BackgroundTransparency = 1
tmPrice.Text = formatSol(0)
tmPrice.TextColor3 = TEXT_PRIMARY
tmPrice.TextXAlignment = Enum.TextXAlignment.Left
tmPrice.Font = Enum.Font.GothamBold
tmPrice.TextSize = 26
tmPrice.ZIndex = 12
tmPrice.Parent = tmHeader

local tmPriceCaption = Instance.new("TextLabel")
tmPriceCaption.Size = UDim2.new(0, 220, 0, 14)
tmPriceCaption.Position = UDim2.new(0, 560, 0, 38)
tmPriceCaption.BackgroundTransparency = 1
tmPriceCaption.Text = "PRICE (ROL)"
tmPriceCaption.TextColor3 = TEXT_FAINT
tmPriceCaption.TextXAlignment = Enum.TextXAlignment.Left
tmPriceCaption.Font = Enum.Font.GothamBold
tmPriceCaption.TextSize = 10
tmPriceCaption.ZIndex = 12
tmPriceCaption.Parent = tmHeader

-- Right-aligned stats: MC, holders, vol
local tmMC = Instance.new("TextLabel")
tmMC.Size = UDim2.new(0, 480, 0, 18)
tmMC.Position = UDim2.new(1, -500, 0, 14)
tmMC.BackgroundTransparency = 1
tmMC.Text = "MC -"
tmMC.TextColor3 = TEXT_PRIMARY
tmMC.TextXAlignment = Enum.TextXAlignment.Right
tmMC.Font = Enum.Font.GothamBold
tmMC.TextSize = 14
tmMC.ZIndex = 12
tmMC.Parent = tmHeader

local tmMCSub = Instance.new("TextLabel")
tmMCSub.AnchorPoint = Vector2.new(1, 0)
tmMCSub.AutomaticSize = Enum.AutomaticSize.X
tmMCSub.Size = UDim2.new(0, 0, 0, 14)
tmMCSub.Position = UDim2.new(1, -12, 0, 34)
tmMCSub.BackgroundTransparency = 1
tmMCSub.Text = ""
tmMCSub.TextColor3 = TEXT_DIM
tmMCSub.TextXAlignment = Enum.TextXAlignment.Right
tmMCSub.Font = Enum.Font.GothamBold
tmMCSub.TextSize = 11
tmMCSub.ZIndex = 12
tmMCSub.Parent = tmHeader

-- Chart frame on the left (~70% width), trade rail on the right
local chartFrame = Instance.new("Frame")
chartFrame.Name = "Chart"
chartFrame.Size = UDim2.new(1, -340, 1, -198)
chartFrame.Position = UDim2.new(0, 10, 0, 76)
chartFrame.BackgroundColor3 = BG_PANEL
chartFrame.BorderSizePixel = 0
chartFrame.ZIndex = 11
chartFrame.Parent = tradeModal

local chartCorner = Instance.new("UICorner")
chartCorner.CornerRadius = UDim.new(0, 8)
chartCorner.Parent = chartFrame

local chartStroke = Instance.new("UIStroke")
chartStroke.Color = STROKE_DIM
chartStroke.Thickness = 1
chartStroke.Transparency = 0.4
chartStroke.Parent = chartFrame

-- Forward-declared so the chart zoom/pan handlers can close over it before
-- `drawCandles` populates it further down.
local candleCacheBySymbol = {} -- symbol -> { interval, candles, lastFetch }

-- Timeframe button row (Axiom-style: 1s 1m 5m 15m 1h 4h). The actual
-- button widgets and helpers live in a do-end block to keep top-level
-- register pressure low (chunk is near Luau's 200-local limit).
local currentTimeframe = 1
local chartView -- forward-declared: the timeframe buttons below use it (assigned further down); before this, every click past 1s errored
do
    local timeframeBar = Instance.new("Frame")
    timeframeBar.Name = "TimeframeBar"
    timeframeBar.Size = UDim2.new(1, -24, 0, 22)
    timeframeBar.Position = UDim2.new(0, 12, 0, 8)
    timeframeBar.BackgroundTransparency = 1
    timeframeBar.ZIndex = 13
    timeframeBar.Parent = chartFrame

    local timeframeButtons = {}
    local TIMEFRAMES = {
        { label = "1s",  seconds = 1 },
        { label = "15s", seconds = 15 },
        { label = "30s", seconds = 30 },
        { label = "1m",  seconds = 60 },
        { label = "5m",  seconds = 300 },
        { label = "15m", seconds = 900 },
        { label = "1h",  seconds = 3600 },
        { label = "4h",  seconds = 14400 },
    }
    local function refreshTimeframeButtons()
        for _, btn in ipairs(timeframeButtons) do
            if btn:GetAttribute("Seconds") == currentTimeframe then
                btn.BackgroundColor3 = Color3.fromRGB(30, 44, 74)
                btn.BackgroundTransparency = 0
                btn.TextColor3 = TEXT_PRIMARY
            else
                btn.BackgroundColor3 = BG_INPUT
                btn.BackgroundTransparency = 1
                btn.TextColor3 = TEXT_DIM
            end
        end
    end
    for i, tf in ipairs(TIMEFRAMES) do
        local btn = Instance.new("TextButton")
        btn.Size = UDim2.new(0, 40, 1, 0)
        btn.Position = UDim2.new(0, (i - 1) * 43, 0, 0)
        btn.Font = Enum.Font.Roboto
        btn.BackgroundColor3 = BG_INPUT
        btn.Text = tf.label
        btn.TextColor3 = TEXT_DIM
        btn.TextSize = 11
        btn.BorderSizePixel = 0
        btn.AutoButtonColor = false
        btn.ZIndex = 14
        btn:SetAttribute("Seconds", tf.seconds)
        btn.Parent = timeframeBar
        local c = Instance.new("UICorner")
        c.CornerRadius = UDim.new(0, 4)
        c.Parent = btn
        btn.MouseButton1Click:Connect(function()
            if currentTimeframe == tf.seconds then return end
            currentTimeframe = tf.seconds
            chartView.startIdx = nil
            chartView.autoFollow = true
            chartView.rightOffset = 5
            chartView.autoScale = true
            chartView.fitPending = true
            refreshTimeframeButtons()
            if chartView.redraw then chartView.redraw() end
        end)
        timeframeButtons[i] = btn
    end
    refreshTimeframeButtons()
end

local chartCanvas = Instance.new("Frame")
chartCanvas.Size = UDim2.new(1, -24, 1, -46)
chartCanvas.Position = UDim2.new(0, 12, 0, 34)
chartCanvas.BackgroundTransparency = 1
chartCanvas.BorderSizePixel = 0
chartCanvas.ClipsDescendants = true
chartCanvas.ZIndex = 12
chartCanvas.Active = true
chartCanvas.Parent = chartFrame

-- Canvas-style zoom/pan state. Both fields can be nil to mean "autofollow tail
-- (last `visibleCount` candles)"; once the user pans or zooms we pin `startIdx`
-- and stop auto-following so live updates don't yank the view away.
-- Forward-declare so refreshChart, chartView.redraw, and CandleUpdate can
-- capture the closure before the do-block below assigns it.
local drawCandles

chartView = {
    visibleCount = 60,   -- ~60 candles is the sweet spot for readable bodies
    startIdx = nil,      -- nil = autofollow the tail
    autoFollow = true,
    yScale = 1,          -- vertical zoom multiplier (1 = auto-fit, <1 = zoom in, >1 = zoom out)
}
chartCanvas:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
    if chartView.redraw then chartView.redraw() end
end)

do
    local UIS = game:GetService("UserInputService")
    local drag = nil       -- { mode = "pan" | "price", x, y }
    local lastClickAt, lastClickZone = 0, nil
    chartView.barSpacing = chartView.barSpacing or 13
    local function toDesign(px, py)
        local g = chartView.geo
        if not g then return nil end
        local s = chartCanvas.AbsoluteSize.X / math.max(1, g.plotW + 70)
        return (px - chartCanvas.AbsolutePosition.X) / s, (py - chartCanvas.AbsolutePosition.Y) / s, s
    end
    local function over(input)
        local p, sz = chartCanvas.AbsolutePosition, chartCanvas.AbsoluteSize
        local mx, my = input.Position.X, input.Position.Y
        if not (mx >= p.X and mx <= p.X + sz.X and my >= p.Y and my <= p.Y + sz.Y) then return false end
        -- the Instant Trade panel floats over the chart: a drag / wheel over it belongs to the panel (user 2026-10-23)
        local itGui = game:GetService("Players").LocalPlayer.PlayerGui:FindFirstChild("InstantTrade")
        local pnl = itGui and itGui.Enabled and itGui:FindFirstChild("Panel")
        if pnl and pnl.Visible then
            local q, s = pnl.AbsolutePosition, pnl.AbsoluteSize
            if mx >= q.X and mx <= q.X + s.X and my >= q.Y and my <= q.Y + s.Y then return false end
        end
        return true
    end
    local function redraw() if chartView.redraw then chartView.redraw() end end
    local function reset(all)
        chartView.autoScale = true
        if all then chartView.barSpacing = 13; chartView.rightOffset = 5; chartView.autoFollow = true end
        redraw()
    end
    -- scale the price range around an axis-space point (fraction 0 = bottom, 1 = top)
    local function scaleY(factor, frac)
        local g = chartView.geo
        if not g then return end
        local lo, range = g.fLo, g.fRange
        local pivot = lo + range * (frac or 0.5)
        local nlo = pivot - (pivot - lo) * factor
        local nhi = pivot + (lo + range - pivot) * factor
        chartView.autoScale = false
        chartView.fLo, chartView.fHi, chartView.fLog = nlo, nhi, g.useLog
    end
    -- price-axis toggles (TradingView / Axiom): "log" scale and "auto" fit, bottom of the axis
    local function axisBtn(name, text, xOff)
        local b = Instance.new("TextButton")
        b.Name = name; b.AnchorPoint = Vector2.new(1, 1)
        b.Size = UDim2.new(0, 30, 0, 18); b.Position = UDim2.new(1, xOff, 1, -2)
        b.BackgroundColor3 = BG_INPUT; b.BackgroundTransparency = 0.2; b.AutoButtonColor = false
        b.Text = text; b.Font = Enum.Font.Roboto; b.TextSize = 11; b.TextColor3 = TEXT_DIM
        b.ZIndex = 30; b.Parent = chartCanvas
        local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, 4); c.Parent = b
        return b
    end
    local logB = axisBtn("AxisLog", "log", -36)
    local autoB = axisBtn("AxisAuto", "auto", -3)
    chartView.axisBtns = function()
        autoB.TextColor3 = chartView.autoScale ~= false and COL_BLUE or TEXT_DIM
        logB.TextColor3 = chartView.logScale and COL_BLUE or TEXT_DIM
    end
    autoB.MouseButton1Click:Connect(function() chartView.autoScale = true; redraw() end)
    logB.MouseButton1Click:Connect(function() chartView.logScale = not chartView.logScale; chartView.autoScale = true; redraw() end)

    -- wheel: zoom around the bar under the cursor (around the right edge while following live)
    UIS.InputChanged:Connect(function(input, processed)
        if input.UserInputType ~= Enum.UserInputType.MouseWheel then return end
        if input.Position.Z == 0 then return end  -- some sources emit zero-delta wheel events on plain moves
        if not chartCanvas.Parent or not chartCanvas.Visible or not tradeModal.Visible then return end
        if not over(input) then return end
        local g = chartView.geo
        if not g then return end
        local x, y = toDesign(input.Position.X, input.Position.Y)
        if x > g.plotW then
            local frac = math.clamp((g.priceTop + g.priceH - y) / g.priceH, 0, 1)
            scaleY(input.Position.Z > 0 and 1 / 1.15 or 1.15, frac)
            redraw()
            return
        end
        local old = chartView.barSpacing or 13
        local new = math.clamp(old * (input.Position.Z > 0 and 1.18 or 1 / 1.18), 2, 48)
        if math.abs(new - old) < 1e-3 then return end
        if not chartView.autoFollow then
            local anchor = (g.plotW - math.clamp(x, 0, g.plotW)) / old - (chartView.rightOffset or 5)
            chartView.rightOffset = (g.plotW - math.clamp(x, 0, g.plotW)) / new - anchor
        end
        chartView.barSpacing = new
        redraw()
    end)

    chartCanvas.InputBegan:Connect(function(input)
        if input.UserInputType ~= Enum.UserInputType.MouseButton1 and input.UserInputType ~= Enum.UserInputType.Touch then return end
        if not over(input) then return end
        local g = chartView.geo
        local x = toDesign(input.Position.X, input.Position.Y)
        local zone = (g and x and x > g.plotW) and "price" or "plot"
        local now = tick()
        if now - lastClickAt < 0.32 and lastClickZone == zone then
            lastClickAt = 0
            reset(zone == "plot")
            return
        end
        lastClickAt, lastClickZone = now, zone
        drag = { mode = zone == "price" and "price" or "pan" }
        -- follow the mouse every frame while the button is held (robust to how movement events arrive)
        local conn
        conn = game:GetService("RunService").RenderStepped:Connect(function()
            if not drag or not UIS:IsMouseButtonPressed(Enum.UserInputType.MouseButton1) then
                drag = nil
                if conn then conn:Disconnect() end
                return
            end
            local m = UIS:GetMouseLocation()
            chartView.applyDrag(m.X, m.Y)
        end)
    end)
    chartView.applyDrag = function(px, py)
        if not drag then return end
        local g = chartView.geo
        if not g then return end
        if not drag.x then drag.x, drag.y = px, py; return end
        local s = chartCanvas.AbsoluteSize.X / math.max(1, g.plotW + 70)
        local dx = (px - drag.x) / s
        local dy = (py - drag.y) / s
        if math.abs(dx) < 0.01 and math.abs(dy) < 0.01 then return end
        drag.x, drag.y = px, py
        if drag.mode == "pan" then
            -- dragging right shows older bars
            chartView.rightOffset = (chartView.rightOffset or 5) - dx / (chartView.barSpacing or 13)
            chartView.autoFollow = chartView.rightOffset <= 5.05 and chartView.rightOffset >= 4.0
            if chartView.autoFollow then chartView.rightOffset = 5 end
            if chartView.autoScale == false and math.abs(dy) > 0.01 then
                local sh = dy / g.priceH * g.fRange
                chartView.fLo = (chartView.fLo or g.fLo) + sh
                chartView.fHi = (chartView.fHi or (g.fLo + g.fRange)) + sh
            end
        else
            -- price axis: drag down = compress (more range), up = stretch
            scaleY(math.exp(dy * 0.008), 0.5)
        end
        redraw()
    end
    UIS.InputEnded:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then drag = nil end
    end)
end

-- Trade rail on the right
local tmRail = Instance.new("Frame")
tmRail.Name = "Rail"
tmRail.Size = UDim2.new(0, 320, 1, -86)
tmRail.Position = UDim2.new(1, -330, 0, 76)
tmRail.BackgroundColor3 = BG_PANEL
tmRail.BorderSizePixel = 0
tmRail.ZIndex = 11
tmRail.Parent = tradeModal

local tmRailCorner = Instance.new("UICorner")
tmRailCorner.CornerRadius = UDim.new(0, 8)
tmRailCorner.Parent = tmRail

local tmRailStroke = Instance.new("UIStroke")
tmRailStroke.Color = STROKE_DIM
tmRailStroke.Thickness = 1
tmRailStroke.Transparency = 0.4
tmRailStroke.Parent = tmRail

-- Side toggle (BUY / SELL) — large axiom-style buttons at the top of the rail
local tmSideBuy = Instance.new("TextButton")
tmSideBuy.Size = UDim2.new(0.5, -6, 0, 42)
tmSideBuy.Position = UDim2.new(0, 12, 0, 16)
tmSideBuy.BackgroundColor3 = ACCENT_LIME
tmSideBuy.Text = "BUY"
tmSideBuy.TextColor3 = Color3.fromRGB(8, 14, 6)
tmSideBuy.Font = Enum.Font.GothamBold
tmSideBuy.TextSize = 15
tmSideBuy.BorderSizePixel = 0
tmSideBuy.AutoButtonColor = false
tmSideBuy.ZIndex = 12
tmSideBuy.Parent = tmRail

local sbCorner = Instance.new("UICorner")
sbCorner.CornerRadius = UDim.new(0, 8)
sbCorner.Parent = tmSideBuy

local tmSideSell = Instance.new("TextButton")
tmSideSell.Size = UDim2.new(0.5, -6, 0, 42)
tmSideSell.Position = UDim2.new(0.5, -6, 0, 16)
tmSideSell.BackgroundColor3 = BG_INPUT
tmSideSell.Text = "SELL"
tmSideSell.TextColor3 = TEXT_DIM
tmSideSell.Font = Enum.Font.GothamBold
tmSideSell.TextSize = 15
tmSideSell.BorderSizePixel = 0
tmSideSell.AutoButtonColor = false
tmSideSell.ZIndex = 12
tmSideSell.Parent = tmRail

local ssCorner = Instance.new("UICorner")
ssCorner.CornerRadius = UDim.new(0, 8)
ssCorner.Parent = tmSideSell

local currentSide = "buy"
local pendingSellPct = 0  -- selected sell percentage (set by sell chip click)

local function refreshSideButtons()
    if currentSide == "buy" then
        tmSideBuy.BackgroundColor3 = ACCENT_LIME
        tmSideBuy.TextColor3 = Color3.fromRGB(8, 14, 6)
        tmSideSell.BackgroundColor3 = BG_INPUT
        tmSideSell.TextColor3 = TEXT_DIM
    else
        tmSideSell.BackgroundColor3 = COL_RED
        tmSideSell.TextColor3 = Color3.fromRGB(40, 14, 18)
        tmSideBuy.BackgroundColor3 = BG_INPUT
        tmSideBuy.TextColor3 = TEXT_DIM
    end
end


-- Amount input + quick fill row (lives inside the right rail)
local amountLabel = Instance.new("TextLabel")
amountLabel.Size = UDim2.new(1, -24, 0, 14)
amountLabel.Position = UDim2.new(0, 12, 0, 76)
amountLabel.BackgroundTransparency = 1
amountLabel.Text = "AMOUNT (ROL)"
amountLabel.TextColor3 = TEXT_FAINT
amountLabel.TextXAlignment = Enum.TextXAlignment.Left
amountLabel.Font = Enum.Font.GothamBold
amountLabel.TextSize = 11
amountLabel.ZIndex = 12
amountLabel.Parent = tmRail

local amountBox = Instance.new("TextBox")
amountBox.Size = UDim2.new(1, -24, 0, 44)
amountBox.Position = UDim2.new(0, 12, 0, 94)
amountBox.BackgroundColor3 = BG_INPUT
amountBox.Text = ""
amountBox.PlaceholderText = "0.5"
amountBox.TextColor3 = TEXT_PRIMARY
amountBox.PlaceholderColor3 = TEXT_FAINT
amountBox.Font = Enum.Font.GothamBold
amountBox.TextSize = 20
amountBox.TextXAlignment = Enum.TextXAlignment.Left
amountBox.BorderSizePixel = 0
amountBox.ClearTextOnFocus = false
amountBox.ZIndex = 12
amountBox.Parent = tmRail

local amountCorner = Instance.new("UICorner")
amountCorner.CornerRadius = UDim.new(0, 6)
amountCorner.Parent = amountBox

local amountStroke = Instance.new("UIStroke")
amountStroke.Color = STROKE_DIM
amountStroke.Thickness = 1
amountStroke.Transparency = 0.3
amountStroke.Parent = amountBox

-- Padding for the text inside the input
local amountPad = Instance.new("UIPadding")
amountPad.PaddingLeft = UDim.new(0, 12)
amountPad.Parent = amountBox

local quickRow = Instance.new("Frame")
quickRow.Size = UDim2.new(1, -24, 0, 30)
quickRow.Position = UDim2.new(0, 12, 0, 146)
quickRow.BackgroundTransparency = 1
quickRow.ZIndex = 12
quickRow.Parent = tmRail

local function makeQuickBtn(layoutOrder, label, value)
    local b = Instance.new("TextButton")
    b.Size = UDim2.new(0.25, -4, 1, 0)
    b.Position = UDim2.new((layoutOrder - 1) * 0.25, 2, 0, 0)
    b.BackgroundColor3 = BG_CARD
    b.Text = label
    b.TextColor3 = TEXT_PRIMARY
    b.Font = Enum.Font.GothamBold
    b.TextSize = 12
    b.BorderSizePixel = 0
    b.ZIndex = 12
    b.Parent = quickRow
    local c = Instance.new("UICorner")
    c.CornerRadius = UDim.new(0, 6)
    c.Parent = b
    b.MouseButton1Click:Connect(function()
        if currentSide == "sell" then
            local held = (playerPortfolio and selectedSymbol and playerPortfolio[selectedSymbol]) or 0
            amountBox.Text = string.format("%.0f", held * value)
        else
            if label == "MAX" then
                amountBox.Text = string.format("%.4f", playerMoney)
            else
                amountBox.Text = tostring(value)
            end
        end
    end)
    return b
end
makeQuickBtn(1, "0.1", 0.1)
makeQuickBtn(2, "0.5", 0.5)
makeQuickBtn(3, "1", 1)
makeQuickBtn(4, "MAX", 1)

-- Sell-side percentage chip row (occupies the same row as buy's quickRow)
local sellPanel = Instance.new("Frame")
sellPanel.Name = "SellPanel"
sellPanel.Size = UDim2.new(1, -24, 0, 30)
sellPanel.Position = UDim2.new(0, 12, 0, 146)
sellPanel.BackgroundTransparency = 1
sellPanel.Visible = false
sellPanel.ZIndex = 12
sellPanel.Parent = tmRail

local sellChips = {}
local function makeSellChip(layoutOrder, label, pct)
    local b = Instance.new("TextButton")
    b.Size = UDim2.new(0.25, -4, 1, 0)
    b.Position = UDim2.new((layoutOrder - 1) * 0.25, 2, 0, 0)
    b.BackgroundColor3 = BG_INPUT
    b.Text = label
    b.TextColor3 = COL_RED
    b.Font = Enum.Font.GothamBold
    b.TextSize = 14
    b.BorderSizePixel = 0
    b.AutoButtonColor = false
    b.ZIndex = 12
    b.Parent = sellPanel
    local c = Instance.new("UICorner")
    c.CornerRadius = UDim.new(0, 6)
    c.Parent = b
    local st = Instance.new("UIStroke")
    st.Color = COL_RED
    st.Thickness = 1
    st.Transparency = 0.6
    st.Parent = b
    b:SetAttribute("Pct", pct)
    table.insert(sellChips, b)
    return b
end

makeSellChip(1, "25%", 0.25)
makeSellChip(2, "50%", 0.50)
makeSellChip(3, "75%", 0.75)
makeSellChip(4, "100%", 1.00)

local sellReadout = Instance.new("TextLabel")
sellReadout.Name = "SellReadout"
sellReadout.Size = UDim2.new(1, -24, 0, 14)
sellReadout.Position = UDim2.new(0, 12, 0, 132)
sellReadout.BackgroundTransparency = 1
sellReadout.Text = "no holdings"
sellReadout.TextColor3 = TEXT_FAINT
sellReadout.TextXAlignment = Enum.TextXAlignment.Right
sellReadout.Font = Enum.Font.GothamBold
sellReadout.TextSize = 11
sellReadout.ZIndex = 12
sellReadout.Visible = false
sellReadout.Parent = tmRail

-- Outer references for refreshTradeModal stored in a single table to keep
-- register pressure low (the chunk is close to Luau's 200-local limit).
local tradeUI = {}

tradeUI.amountLabel = amountLabel
tradeUI.amountBox = amountBox
tradeUI.quickRow = quickRow
tradeUI.sellPanel = sellPanel
tradeUI.sellChips = sellChips
tradeUI.sellReadout = sellReadout

do
-- Estimated receive preview ("≈ 1.23M $TICK" on buy, "≈ 0.45 SOL" on sell)
local estCard = Instance.new("Frame")
estCard.Name = "EstCard"
estCard.Size = UDim2.new(1, -24, 0, 46)
estCard.Position = UDim2.new(0, 12, 0, 184)
estCard.BackgroundColor3 = BG_INPUT
estCard.BorderSizePixel = 0
estCard.ZIndex = 12
estCard.Parent = tmRail

local estCorner = Instance.new("UICorner")
estCorner.CornerRadius = UDim.new(0, 6)
estCorner.Parent = estCard

local estStroke = Instance.new("UIStroke")
estStroke.Color = STROKE_DIM
estStroke.Thickness = 1
estStroke.Transparency = 0.5
estStroke.Parent = estCard

local estLabel = Instance.new("TextLabel")
estLabel.Size = UDim2.new(0.5, -10, 0, 14)
estLabel.Position = UDim2.new(0, 10, 0, 6)
estLabel.BackgroundTransparency = 1
estLabel.Text = "YOU RECEIVE"
estLabel.TextColor3 = TEXT_FAINT
estLabel.TextXAlignment = Enum.TextXAlignment.Left
estLabel.Font = Enum.Font.GothamBold
estLabel.TextSize = 10
estLabel.ZIndex = 13
estLabel.Parent = estCard
tradeUI.estLabel = estLabel

local estImpactLbl = Instance.new("TextLabel")
estImpactLbl.Size = UDim2.new(0.5, -10, 0, 14)
estImpactLbl.Position = UDim2.new(0.5, 0, 0, 6)
estImpactLbl.BackgroundTransparency = 1
estImpactLbl.Text = ""
estImpactLbl.TextColor3 = TEXT_FAINT
estImpactLbl.TextXAlignment = Enum.TextXAlignment.Right
estImpactLbl.Font = Enum.Font.GothamBold
estImpactLbl.TextSize = 10
estImpactLbl.ZIndex = 13
estImpactLbl.Parent = estCard
tradeUI.estImpactLbl = estImpactLbl

local estValue = Instance.new("TextLabel")
estValue.Size = UDim2.new(1, -20, 0, 20)
estValue.Position = UDim2.new(0, 10, 0, 22)
estValue.BackgroundTransparency = 1
estValue.Text = "—"
estValue.TextColor3 = TEXT_PRIMARY
estValue.TextXAlignment = Enum.TextXAlignment.Left
estValue.Font = Enum.Font.GothamBold
estValue.TextSize = 16
estValue.ZIndex = 13
estValue.Parent = estCard
tradeUI.estValue = estValue

-- Confirm button — flat lime, no gradient
local tmConfirm = Instance.new("TextButton")
tmConfirm.Size = UDim2.new(1, -24, 0, 46)
tmConfirm.Position = UDim2.new(0, 12, 0, 240)
tmConfirm.BackgroundColor3 = ACCENT_LIME
tmConfirm.Text = "CONFIRM BUY"
tmConfirm.TextColor3 = Color3.fromRGB(8, 14, 6)
tmConfirm.Font = Enum.Font.GothamBold
tmConfirm.TextSize = 15
tmConfirm.BorderSizePixel = 0
tmConfirm.ZIndex = 12
tmConfirm.Parent = tmRail
tradeUI.tmConfirm = tmConfirm


do
    local function switchSide(newSide)
        if currentSide == newSide then return end
        currentSide = newSide
        pendingSellPct = 0
        local isBuy = newSide == "buy"
        tradeUI.amountLabel.Visible = true
        tradeUI.amountBox.Visible = true
        tradeUI.amountLabel.Text = isBuy and "AMOUNT (ROL)" or "AMOUNT (TOKENS)"
        tradeUI.amountBox.Text = ""
        tradeUI.quickRow.Visible = isBuy
        tradeUI.sellPanel.Visible = not isBuy
        tradeUI.sellReadout.Visible = not isBuy
        for _, chip in ipairs(tradeUI.sellChips) do
            local st = chip:FindFirstChildOfClass("UIStroke")
            if st then st.Transparency = 0.6; st.Thickness = 1 end
            chip.BackgroundColor3 = BG_INPUT
            chip.TextColor3 = COL_RED
        end
        if isBuy then
            tradeUI.tmConfirm.Text = "CONFIRM BUY"
            tradeUI.tmConfirm.BackgroundColor3 = ACCENT_LIME
            tradeUI.tmConfirm.TextColor3 = Color3.fromRGB(8, 14, 6)
        else
            tradeUI.tmConfirm.Text = "CONFIRM SELL"
            tradeUI.tmConfirm.BackgroundColor3 = COL_RED
            tradeUI.tmConfirm.TextColor3 = Color3.fromRGB(40, 14, 18)
        end
        refreshSideButtons()
        task.defer(function()
            if selectedSymbol and marketData[selectedSymbol] then
                refreshTradeModal(marketData[selectedSymbol])
            end
        end)
    end
    tmSideBuy.MouseButton1Click:Connect(function() switchSide("buy") end)
    tmSideSell.MouseButton1Click:Connect(function() switchSide("sell") end)
end
local cfmCorner = Instance.new("UICorner")
cfmCorner.CornerRadius = UDim.new(0, 8)
cfmCorner.Parent = tmConfirm

local tmHint = Instance.new("TextLabel")
tmHint.Size = UDim2.new(1, -24, 0, 14)
tmHint.Position = UDim2.new(0, 12, 0, 294)
tmHint.BackgroundTransparency = 1
tmHint.Text = ""
tmHint.TextColor3 = TEXT_FAINT
tmHint.TextXAlignment = Enum.TextXAlignment.Left
tmHint.Font = Enum.Font.GothamBold
tmHint.TextSize = 11
tmHint.ZIndex = 12
tmHint.Parent = tmRail
tradeUI.tmHint = tmHint

-- Position card (Axiom-style) — shown when player holds the coin
local posCard = Instance.new("Frame")
posCard.Name = "PosCard"
posCard.Size = UDim2.new(1, -24, 0, 138)
posCard.Position = UDim2.new(0, 12, 0, 316)
posCard.BackgroundColor3 = BG_CARD
posCard.BorderSizePixel = 0
posCard.ZIndex = 12
posCard.Parent = tmRail

local posCardCorner = Instance.new("UICorner")
posCardCorner.CornerRadius = UDim.new(0, 8)
posCardCorner.Parent = posCard

local posCardStroke = Instance.new("UIStroke")
posCardStroke.Color = STROKE_DIM
posCardStroke.Thickness = 1
posCardStroke.Transparency = 0.5
posCardStroke.Parent = posCard

local posTitle = Instance.new("TextLabel")
posTitle.Size = UDim2.new(0.5, -10, 0, 12)
posTitle.Position = UDim2.new(0, 10, 0, 8)
posTitle.BackgroundTransparency = 1
posTitle.Text = "MY POSITION"
posTitle.TextColor3 = TEXT_FAINT
posTitle.TextXAlignment = Enum.TextXAlignment.Left
posTitle.Font = Enum.Font.GothamBold
posTitle.TextSize = 10
posTitle.ZIndex = 13
posTitle.Parent = posCard

local posPnlPct = Instance.new("TextLabel")
posPnlPct.Name = "PnlPct"
posPnlPct.Size = UDim2.new(0.5, -10, 0, 12)
posPnlPct.Position = UDim2.new(0.5, 0, 0, 8)
posPnlPct.BackgroundTransparency = 1
posPnlPct.Text = "—"
posPnlPct.TextColor3 = TEXT_DIM
posPnlPct.TextXAlignment = Enum.TextXAlignment.Right
posPnlPct.Font = Enum.Font.GothamBold
posPnlPct.TextSize = 11
posPnlPct.ZIndex = 13
posPnlPct.Parent = posCard
tradeUI.posPnlPct = posPnlPct

local function makePosRow(layoutOrder, key)
    local row = Instance.new("Frame")
    row.Size = UDim2.new(1, -16, 0, 18)
    row.Position = UDim2.new(0, 8, 0, 26 + (layoutOrder - 1) * 21)
    row.BackgroundTransparency = 1
    row.ZIndex = 13
    row.Name = "PRow_" .. key
    row.Parent = posCard
    local k = Instance.new("TextLabel")
    k.Size = UDim2.new(0.5, 0, 1, 0)
    k.BackgroundTransparency = 1
    k.Text = key
    k.TextColor3 = TEXT_FAINT
    k.Font = Enum.Font.GothamBold
    k.TextSize = 11
    k.TextXAlignment = Enum.TextXAlignment.Left
    k.ZIndex = 13
    k.Parent = row
    local v = Instance.new("TextLabel")
    v.Name = "Value"
    v.Size = UDim2.new(0.5, 0, 1, 0)
    v.Position = UDim2.new(0.5, 0, 0, 0)
    v.BackgroundTransparency = 1
    v.Text = "—"
    v.TextColor3 = TEXT_PRIMARY
    v.Font = Enum.Font.GothamBold
    v.TextSize = 11
    v.TextXAlignment = Enum.TextXAlignment.Right
    v.ZIndex = 13
    v.Parent = row
    return row
end

tradeUI.posHoldings = makePosRow(1, "Holdings")
tradeUI.posAvgPrice = makePosRow(2, "Avg Price")
tradeUI.posCost = makePosRow(3, "Cost")
tradeUI.posWorth = makePosRow(4, "Now Worth")
tradeUI.posPnlSol = makePosRow(5, "PNL")

-- Stats panel at the bottom of the rail: holders / dev% / top10% / vol
local tmStats = Instance.new("Frame")
tmStats.Size = UDim2.new(1, -24, 0, 116)
tmStats.Position = UDim2.new(0, 12, 1, -128)
tmStats.BackgroundColor3 = BG_CARD
tmStats.BorderSizePixel = 0
tmStats.ZIndex = 12
tmStats.Parent = tmRail

local tmStatsCorner = Instance.new("UICorner")
tmStatsCorner.CornerRadius = UDim.new(0, 8)
tmStatsCorner.Parent = tmStats

local function makeStatRow(layoutOrder, key, defaultValue)
    local row = Instance.new("Frame")
    row.Size = UDim2.new(1, -16, 0, 22)
    row.Position = UDim2.new(0, 8, 0, 6 + (layoutOrder - 1) * 26)
    row.BackgroundTransparency = 1
    row.ZIndex = 13
    row.Name = "Row_" .. key
    row.Parent = tmStats
    local k = Instance.new("TextLabel")
    k.Size = UDim2.new(0.5, 0, 1, 0)
    k.BackgroundTransparency = 1
    k.Text = key
    k.TextColor3 = TEXT_FAINT
    k.Font = Enum.Font.GothamBold
    k.TextSize = 11
    k.TextXAlignment = Enum.TextXAlignment.Left
    k.ZIndex = 13
    k.Parent = row
    local v = Instance.new("TextLabel")
    v.Name = "Value"
    v.Size = UDim2.new(0.5, 0, 1, 0)
    v.Position = UDim2.new(0.5, 0, 0, 0)
    v.BackgroundTransparency = 1
    v.Text = defaultValue or "-"
    v.TextColor3 = TEXT_PRIMARY
    v.Font = Enum.Font.GothamBold
    v.TextSize = 12
    v.TextXAlignment = Enum.TextXAlignment.Right
    v.ZIndex = 13
    v.Parent = row
    return row
end

tradeUI.tmStatHolders = makeStatRow(1, "HOLDERS", "-")
tradeUI.tmStatDev = makeStatRow(2, "DEV %", "-")
tradeUI.tmStatTop10 = makeStatRow(3, "TOP 10", "-")
tradeUI.tmStatVol = makeStatRow(4, "VOL 24H", "-")

-- Recent trades feed — shows each non-dev buy/sell with username, green/red
-- side accent, amount, and relative time. Scrolls above a short list.
do
    -- Trades table (Axiom style): header, column titles, scrolling rows
    local tl = Instance.new("Frame")
    tl.Name = "TradeList"; tl.Size = UDim2.new(1, -340, 0, 112)
    tl.Position = UDim2.new(0, 10, 1, -122); tl.BackgroundColor3 = BG_PANEL; tl.BorderSizePixel = 0; tl.ZIndex = 11
    tl.Parent = tradeModal
    do
        local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, 8); c.Parent = tl
        local s = Instance.new("UIStroke"); s.Color = STROKE_DIM; s.Thickness = 1; s.Parent = tl
    end
    local head = Instance.new("TextLabel")
    head.Name = "Title"; head.Size = UDim2.new(0, 200, 0, 22); head.Position = UDim2.new(0, 12, 0, 4)
    head.BackgroundTransparency = 1; head.Text = "TRADES"; head.RichText = true; head.TextColor3 = TEXT_PRIMARY
    head.Font = Enum.Font.RobotoMono; head.TextSize = 12; head.TextXAlignment = Enum.TextXAlignment.Left; head.ZIndex = 12; head.Parent = tl
    local cols = Instance.new("Frame")
    cols.Name = "Cols"; cols.Size = UDim2.new(1, -24, 0, 16); cols.Position = UDim2.new(0, 12, 0, 26)
    cols.BackgroundTransparency = 1; cols.ZIndex = 12; cols.Parent = tl
    for _, c in ipairs({ { "AGE", 0, 0.12 }, { "TYPE", 0.12, 0.12 }, { "AMOUNT", 0.24, 0.2 }, { "VALUE", 0.44, 0.2 }, { "TRADER", 0.64, 0.36 } }) do
        local l = Instance.new("TextLabel")
        l.Size = UDim2.new(c[3], 0, 1, 0); l.Position = UDim2.new(c[2], 0, 0, 0); l.BackgroundTransparency = 1
        l.Text = c[1]; l.TextColor3 = TEXT_FAINT; l.Font = Enum.Font.RobotoMono; l.TextSize = 10
        l.TextXAlignment = c[1] == "TRADER" and Enum.TextXAlignment.Right or Enum.TextXAlignment.Left; l.ZIndex = 12; l.Parent = cols
    end
    local rule = Instance.new("Frame")
    rule.Size = UDim2.new(1, 0, 0, 1); rule.Position = UDim2.new(0, 0, 0, 44); rule.BackgroundColor3 = STROKE_DIM
    rule.BorderSizePixel = 0; rule.ZIndex = 12; rule.Parent = tl
    local rows = Instance.new("ScrollingFrame")
    rows.Name = "Rows"; rows.Size = UDim2.new(1, -12, 1, -48); rows.Position = UDim2.new(0, 12, 0, 46)
    rows.BackgroundTransparency = 1; rows.BorderSizePixel = 0; rows.ScrollBarThickness = 3
    rows.ScrollBarImageColor3 = STROKE_BRIGHT; rows.AutomaticCanvasSize = Enum.AutomaticSize.Y
    rows.CanvasSize = UDim2.new(0, 0, 0, 0); rows.ZIndex = 12; rows.Parent = tl
    local tlLayout = Instance.new("UIListLayout")
    tlLayout.SortOrder = Enum.SortOrder.LayoutOrder; tlLayout.Parent = rows
    tradeUI.tradeList = rows  -- rows only: refreshTradeModal clears Trade rows, never the layout
    tradeUI.tradeTitle = head
    tradeUI.initPositions = function()  -- own frame: the main chunk is at Luau's 200-register limit
        -- positions view (same panel, second tab): every coin you hold with value and PnL
        head.Visible = false
        local BSB = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Bold)
        local tabs = {}
        local function tabBtn(name, x, w)
            local b = Instance.new("TextButton")
            b.Name = name; b.Size = UDim2.new(0, w, 0, 22); b.Position = UDim2.new(0, x, 0, 3)
            b.BackgroundTransparency = 1; b.AutoButtonColor = false; b.RichText = true; b.Text = ""
            b.FontFace = BSB; b.TextSize = 13; b.TextColor3 = TEXT_DIM; b.ZIndex = 13
            b.TextXAlignment = Enum.TextXAlignment.Left; b.Parent = tl
            local u = Instance.new("Frame"); u.Name = "Under"; u.Size = UDim2.new(0, 24, 0, 2); u.Position = UDim2.new(0, 0, 1, 0)
            u.BackgroundColor3 = COL_BLUE; u.BorderSizePixel = 0; u.ZIndex = 13; u.Parent = b
            return b
        end
        tabs.trades = tabBtn("TabTrades", 12, 96); tabs.trades.Text = "Trades"
        tabs.positions = tabBtn("TabPositions", 112, 120); tabs.positions.Text = "Positions"
        local pcols = cols:Clone(); pcols.Name = "PosCols"; pcols.Visible = false; pcols.Parent = tl
        for _, ch in ipairs(pcols:GetChildren()) do ch:Destroy() end
        for _, c in ipairs({ { "TOKEN", 0, 0.22 }, { "HOLDING", 0.22, 0.2 }, { "VALUE", 0.42, 0.2 }, { "PNL", 0.62, 0.38 } }) do
            local l = Instance.new("TextLabel")
            l.Size = UDim2.new(c[3], 0, 1, 0); l.Position = UDim2.new(c[2], 0, 0, 0); l.BackgroundTransparency = 1
            l.Text = c[1]; l.TextColor3 = TEXT_FAINT; l.Font = Enum.Font.RobotoMono; l.TextSize = 10
            l.TextXAlignment = c[1] == "PNL" and Enum.TextXAlignment.Right or Enum.TextXAlignment.Left; l.ZIndex = 12; l.Parent = pcols
        end
        local prow = rows:Clone(); prow.Name = "PosRows"; prow.Visible = false; prow.Parent = tl
        for _, ch in ipairs(prow:GetChildren()) do if not ch:IsA("UIListLayout") then ch:Destroy() end end
        tradeUI.posList = prow
        tradeUI.bottomTabs = tabs
        tradeUI.setBottomTab = function(which)
            tradeUI.bottomTab = which
            local isT = which == "trades"
            rows.Visible = isT; cols.Visible = isT
            prow.Visible = not isT; pcols.Visible = not isT
            tabs.trades.TextColor3 = isT and TEXT_PRIMARY or TEXT_DIM
            tabs.positions.TextColor3 = isT and TEXT_DIM or TEXT_PRIMARY
            tabs.trades.Under.Visible = isT
            tabs.positions.Under.Visible = not isT
        end
        tabs.trades.MouseButton1Click:Connect(function() tradeUI.setBottomTab("trades") end)
        tabs.positions.MouseButton1Click:Connect(function() tradeUI.setBottomTab("positions") end)
        tradeUI.setBottomTab("trades")
    end
    tradeUI.initPositions()
end
end -- do block freeing locals from this construction

local function refreshTradeModal(snapshot)
    if not snapshot then return end
    tmTitle.Text = "$" .. snapshot.symbol
    tmName.Text = snapshot.name or ""
    tmTweet.Text = snapshot.tweet or ""
    do
        local tmDev = tmHeader:FindFirstChild("TmDev")
        if tmDev then
            local who = snapshot.launcherName or ""
            tmDev.Text = (who ~= "") and ("DA: @" .. who) or ""
        end
        -- X icon: show only if launcher has a tweet; position to the right of tmDev
        local xBtn = tmHeader:FindFirstChild("TmTweetBtn")
        local card = tradeModal:FindFirstChild("TmTweetCard")
        local hasTweet = (snapshot.tweet or "") ~= ""
        if xBtn then
            xBtn.Visible = hasTweet
            if tmDev and hasTweet then
                xBtn.Position = UDim2.new(0, 122 + math.ceil(tmDev.AbsoluteSize.X), 0, 96)
            end
        end
        if card then
            if not hasTweet then card.Visible = false end
            local body = card:FindFirstChild("Body")
            local nameL = card:FindFirstChild("NameL")
            local handleL = card:FindFirstChild("HandleL")
            local avImg = card:FindFirstChildWhichIsA("Frame") and card:FindFirstChildWhichIsA("Frame"):FindFirstChild("AvImg")
            if body then body.Text = snapshot.tweet or "" end
            if nameL then nameL.Text = snapshot.launcherName or "" end
            if handleL then handleL.Text = (snapshot.launcherName and ("@" .. snapshot.launcherName)) or "" end
            if avImg and snapshot.launcher then
                local thumb = _G.bloxfunChartAvatar and _G.bloxfunChartAvatar(snapshot.launcher) or nil
                if thumb then avImg.Image = thumb; avImg.ImageTransparency = 0 end
            end
        end
    end
    -- CA pill: show truncated "abcde…uvwxyz" form, keep full string for copy.
    if tmCA then
        local ca = snapshot.ca or ""
        local addr = tmCA:FindFirstChild("Addr")
        if ca ~= "" then
            if addr then addr.Text = (#ca > 16) and (ca:sub(1, 6) .. "\u{2026}" .. ca:sub(-6)) or ca end
            tmCA:SetAttribute("FullCA", ca)
            tmCA.Visible = true
        else
            if addr then addr.Text = "" end
            tmCA.Visible = false
        end
    end
    -- Skip identicon redraw if the symbol hasn't changed — otherwise tab
    -- switches stall while we create ~72 cell frames for the same icon.
    if tmIcon:GetAttribute("RenderedSymbol") ~= snapshot.symbol then
        renderIdenticon(tmIcon, snapshot.iconSeed, snapshot.iconHue, snapshot.iconHue2)
        tmIcon:SetAttribute("RenderedSymbol", snapshot.symbol)
    end
    tmPrice.Text = "$" .. formatCompact((snapshot.marketCap or 0) * rolUsdPrice / 1e9)
    tmMC.Text = "MC " .. formatMcUsd(snapshot.marketCap)
    tmMCSub.Text = string.format("%d holders  \u{2022}  vol %s",
        snapshot.holderCount or 0, formatSol(snapshot.volume24h or 0))
    tradeUI.tmStatHolders.Value.Text = tostring(snapshot.holderCount or 0)
    tradeUI.tmStatDev.Value.Text = ((snapshot.devPct or 0) < 0.1 and string.format("%.1f%%", (snapshot.devPct or 0) * 100) or string.format("%d%%", math.floor((snapshot.devPct or 0) * 100)))
    tradeUI.tmStatDev.Value.TextColor3 = pctColor(snapshot.devPct or 0)
    if snapshot.devSold then   -- live coin: the dev sold half their bag or more (read on Solana by the relay)
        tradeUI.tmStatDev.Value.Text = (snapshot.devPct or 0) > 0.0005 and ("Sold \u{00B7} " .. tradeUI.tmStatDev.Value.Text) or "Sold"
        tradeUI.tmStatDev.Value.TextColor3 = COL_RED
    end
    tradeUI.tmStatTop10.Value.Text = ((snapshot.top10Pct or 0) < 0.1 and string.format("%.1f%%", (snapshot.top10Pct or 0) * 100) or string.format("%d%%", math.floor((snapshot.top10Pct or 0) * 100)))
    tradeUI.tmStatTop10.Value.TextColor3 = pctColor(snapshot.top10Pct or 0)
    tradeUI.tmStatVol.Value.Text = formatSol(snapshot.volume24h or 0)
    -- Trade activity feed — clear & repop from snapshot.recentTrades
    local tradesSig
    do
        local tr0 = (snapshot.recentTrades or {})[1]
        tradesSig = (snapshot.symbol or "") .. #(snapshot.recentTrades or {}) .. (tr0 and ((tr0.time or 0) .. (tr0.userName or "") .. (tr0.sol or 0)) or "") .. math.floor(os.time() / 5)
    end
    if tradeUI.tradeList and tradeUI.tradesSig ~= tradesSig then
        tradeUI.tradesSig = tradesSig
        for _, ch in ipairs(tradeUI.tradeList:GetChildren()) do if ch.Name == "Trade" then ch:Destroy() end end
        local trades = snapshot.recentTrades or {}
        if tradeUI.tradeTitle then tradeUI.tradeTitle.Text = string.format('TRADES  <font color="#465066">%d</font>', #trades) end
        if tradeUI.bottomTabs then tradeUI.bottomTabs.trades.Text = string.format('Trades <font color="#465066">%d</font>', #trades) end
        if tradeUI.refreshPositions then tradeUI.refreshPositions() end
        for i, tr in ipairs(trades) do
            if i > 30 then break end
            local buy = tr.side == "buy"
            local row = Instance.new("Frame")
            row.Name = "Trade"; row.LayoutOrder = i
            row.Size = UDim2.new(1, -12, 0, 20); row.BackgroundTransparency = 1; row.ZIndex = 13
            local function cell(text, x, wd, color, align)
                local l = Instance.new("TextLabel")
                l.Size = UDim2.new(wd, 0, 1, 0); l.Position = UDim2.new(x, 0, 0, 0); l.BackgroundTransparency = 1
                l.Text = text; l.TextColor3 = color; l.Font = Enum.Font.RobotoMono; l.TextSize = 12
                l.TextXAlignment = align or Enum.TextXAlignment.Left; l.TextTruncate = Enum.TextTruncate.AtEnd; l.ZIndex = 13; l.Parent = row
            end
            if tr.userId == player.UserId then  -- your own trades stand out
                row.BackgroundTransparency = 0.82; row.BackgroundColor3 = COL_BLUE
            end
            cell(formatAge(tr.time), 0, 0.12, TEXT_DIM)
            cell(buy and "Buy" or "Sell", 0.12, 0.12, buy and COL_GREEN or COL_RED)
            cell(formatSol(tr.sol or 0) .. " ROL", 0.24, 0.2, buy and COL_GREEN or COL_RED)
            cell("$" .. formatCompact((tr.sol or 0) * (rolUsdPrice or 90)), 0.44, 0.2, TEXT_PRIMARY)
            cell(tr.userId == player.UserId and "You" or (tr.userName or "?"), 0.64, 0.36, tr.userId == player.UserId and TEXT_PRIMARY or TEXT_DIM, Enum.TextXAlignment.Right)
            row.Parent = tradeUI.tradeList
            if i == 1 and (tr.time or 0) >= os.time() - 1 then
                local rest = row.BackgroundTransparency
                row.BackgroundColor3 = tr.userId == player.UserId and COL_BLUE or (buy and COL_GREEN or COL_RED)
                row.BackgroundTransparency = 0.6
                TweenService:Create(row, TweenInfo.new(0.9, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { BackgroundTransparency = tr.userId == player.UserId and rest or 1 }):Play()
            end
        end
    end
    -- Buy / Sell use entirely different input UI. Buy keeps the SOL input
    -- + quick-fill chips and the CONFIRM button. Sell collapses to four
    -- percentage chips that fire the order immediately on click.
    local isBuy = currentSide == "buy"
    tradeUI.amountLabel.Visible = true
    tradeUI.amountBox.Visible = true
    tradeUI.amountLabel.Text = isBuy and "AMOUNT (ROL)" or "AMOUNT (TOKENS)"
    tradeUI.quickRow.Visible = isBuy
    tradeUI.sellPanel.Visible = not isBuy
    tradeUI.sellReadout.Visible = not isBuy
    tradeUI.tmConfirm.Visible = true
    if isBuy then
        tradeUI.tmConfirm.Text = "CONFIRM BUY"
        tradeUI.tmConfirm.BackgroundColor3 = ACCENT_LIME
        tradeUI.tmConfirm.TextColor3 = Color3.fromRGB(8, 14, 6)
    else
        tradeUI.tmConfirm.Text = "CONFIRM SELL"
        tradeUI.tmConfirm.BackgroundColor3 = COL_RED
        tradeUI.tmConfirm.TextColor3 = Color3.fromRGB(40, 14, 18)
    end
    if not isBuy then
        local held = (playerPortfolio and snapshot.symbol and playerPortfolio[snapshot.symbol]) or 0
        if held > 0 then
            local px = snapshot.price or 0
            tradeUI.sellReadout.Text = string.format("you hold %s \u{2022} \u{2248} %s ROL", formatCompact(held), formatSol(held * px))
        else
            tradeUI.sellReadout.Text = "no holdings"
        end
    end
    if currentSide == "buy" then
        tradeUI.tmHint.Text = string.format("wallet %s ROL", formatSol(playerMoney))
    else
        local held = (playerPortfolio[snapshot.symbol] or 0)
        tradeUI.tmHint.Text = string.format("you hold %s tokens", formatCompact(held))
    end

    -- ====== Live estimate: how many tokens / how much SOL you receive ======
    do
        local sym = snapshot.symbol
        local amountIn = tonumber(amountBox.Text) or 0
        local realSol = snapshot.realSol or 0
        local tokensSold = snapshot.tokensSold or 0
        local lpSol = snapshot.lpSol or 0
        local lpTokens = snapshot.lpTokens or 0
        local graduated = snapshot.graduated == true or (lpTokens > 0 and lpSol > 0)
        local heldTokens = (playerPortfolio[sym] or 0)

        if currentSide == "buy" then
            tradeUI.estLabel.Text = "YOU RECEIVE"
            if amountIn > 0 then
                local tokensOut
                if graduated then
                    tokensOut = BondingCurve.lpTokensOut(lpSol, lpTokens, amountIn)
                else
                    tokensOut = BondingCurve.tokensOut(realSol, tokensSold, amountIn)
                end
                tradeUI.estValue.Text = string.format("\u{2248} %s $%s", formatCompact(tokensOut), sym)
                tradeUI.estValue.TextColor3 = ACCENT_LIME
                local priceNow = snapshot.price or 0
                local idealTokens = priceNow > 0 and (amountIn / priceNow) or 0
                local impact = 0
                if idealTokens > 0 then
                    impact = (idealTokens - tokensOut) / idealTokens
                end
                if impact < 0 then impact = 0 end
                tradeUI.estImpactLbl.Text = string.format("impact %.2f%%", impact * 100)
                tradeUI.estImpactLbl.TextColor3 = impact > 0.05 and COL_AMBER or TEXT_FAINT
            else
                tradeUI.estValue.Text = "\u{2014}"
                tradeUI.estValue.TextColor3 = TEXT_DIM
                tradeUI.estImpactLbl.Text = ""
            end
        else
            tradeUI.estLabel.Text = "YOU RECEIVE"
            if amountIn > 0 then
                local solReturn
                if graduated then
                    solReturn = BondingCurve.lpSolOut(lpSol, lpTokens, amountIn)
                else
                    solReturn = BondingCurve.solOut(realSol, tokensSold, amountIn, snapshot.live == true)
                end
                tradeUI.estValue.Text = string.format("\u{2248} %s ROL", formatSol(solReturn))
                tradeUI.estValue.TextColor3 = COL_RED
                tradeUI.estImpactLbl.Text = string.format("%s tokens", formatCompact(amountIn))
                tradeUI.estImpactLbl.TextColor3 = TEXT_FAINT
            else
                tradeUI.estValue.Text = "\u{2014}"
                tradeUI.estValue.TextColor3 = TEXT_DIM
                tradeUI.estImpactLbl.Text = ""
            end
        end

        -- ====== Position card: holdings, avg price, cost, now worth, PNL ======
        local basis = playerCostBasis[sym] or 0
        local priceNow = snapshot.price or 0
        if heldTokens > 0 then
            local nowWorth = heldTokens * priceNow
            local avgPrice = basis > 0 and (basis / heldTokens) or 0
            local pnlSol = nowWorth - basis
            local pnlPct = basis > 0 and (pnlSol / basis) * 100 or 0
            local pnlColor = pnlSol >= 0 and COL_GREEN or COL_RED
            tradeUI.posHoldings.Value.Text = formatCompact(heldTokens)
            tradeUI.posHoldings.Value.TextColor3 = TEXT_PRIMARY
            tradeUI.posAvgPrice.Value.Text = formatSol(avgPrice)
            tradeUI.posAvgPrice.Value.TextColor3 = TEXT_PRIMARY
            tradeUI.posCost.Value.Text = formatSol(basis) .. " ROL"
            tradeUI.posCost.Value.TextColor3 = TEXT_PRIMARY
            tradeUI.posWorth.Value.Text = formatSol(nowWorth) .. " ROL"
            tradeUI.posWorth.Value.TextColor3 = TEXT_PRIMARY
            local sign = pnlSol >= 0 and "+" or ""
            tradeUI.posPnlSol.Value.Text = string.format("%s%s ROL", sign, formatSol(math.abs(pnlSol)))
            tradeUI.posPnlSol.Value.TextColor3 = pnlColor
            tradeUI.posPnlPct.Text = string.format("%s%.2f%%", sign, pnlPct)
            tradeUI.posPnlPct.TextColor3 = pnlColor
        else
            tradeUI.posHoldings.Value.Text = "\u{2014}"
            tradeUI.posHoldings.Value.TextColor3 = TEXT_DIM
            tradeUI.posAvgPrice.Value.Text = "\u{2014}"
            tradeUI.posAvgPrice.Value.TextColor3 = TEXT_DIM
            tradeUI.posCost.Value.Text = "\u{2014}"
            tradeUI.posCost.Value.TextColor3 = TEXT_DIM
            tradeUI.posWorth.Value.Text = "\u{2014}"
            tradeUI.posWorth.Value.TextColor3 = TEXT_DIM
            tradeUI.posPnlSol.Value.Text = "\u{2014}"
            tradeUI.posPnlSol.Value.TextColor3 = TEXT_DIM
            tradeUI.posPnlPct.Text = "no position"
            tradeUI.posPnlPct.TextColor3 = TEXT_FAINT
        end
    end
end

-- Live recompute estimate whenever the user types an amount or flips side
amountBox:GetPropertyChangedSignal("Text"):Connect(function()
    if selectedSymbol and marketData[selectedSymbol] then
        refreshTradeModal(marketData[selectedSymbol])
    end
end)

-- ============ CANDLES ============
-- The detail view (and modal preview) renders real OHLC candles drawn from
-- Frames: wick = thin vertical Frame from low→high, body = wider Frame
-- from open→close, colored green if close>=open else red. We cap the visible
-- count to keep candle bodies wide enough to read.

-- Aggregate the server's 5s OHLC candles into wider buckets for the selected
-- timeframe. baseInterval is the server interval (5s); targetInterval is what
-- the user picked. When targetInterval <= baseInterval we just return the
-- original candles unchanged.
local function rebucketCandles(candles, baseInterval, targetInterval, candles1m)
    -- Time-continuous series for the chart: 1s history for short timeframes, the 24h 1-minute
    -- history (topped up with the fresher 1s data) for 1m and above; aggregated into the
    -- timeframe's buckets; gaps (and the time since the last trade) filled with flat candles.
    baseInterval = baseInterval or 1
    targetInterval = math.max(targetInterval or baseInterval, baseInterval)
    -- live pump.fun coins (2026-10-23, user: fixed timeframes): every bar is exactly one interval on a continuous time
    -- axis and quiet intervals show as flat bars at the last close, like pump.fun; in-game coins keep bars packed by trade
    local function fill(out, step)
        local snap = selectedSymbol and marketData[selectedSymbol]
        if not (snap and snap.live) or #out == 0 or step <= 0 then return out end
        -- (2026-10-24, user: no gaps) quiet intervals take no space: bars sit side by side, each opening at the last close
        -- so the chart reads as one continuous line of candles
        local first = math.max(1, #out - 1499)
        local packed, prevC = {}, out[first].o
        for i = first, #out do
            local c = out[i]
            local o = prevC or c.o
            table.insert(packed, { t = c.t, o = o, h = math.max(c.h, o), l = math.min(c.l, o), c = c.c, v = c.v or 0 })
            prevC = c.c
        end
        return packed
    end
    local src = candles or {}
    if targetInterval <= baseInterval then
        local copy = table.create(#src)
        for i, c in ipairs(src) do copy[i] = c end
        return fill(copy, baseInterval)
    end
    if targetInterval >= 60 and candles1m and #candles1m > 0 then
        local byMinute, order = {}, {}
        for _, c in ipairs(candles1m) do
            byMinute[c.t] = { t = c.t, o = c.o, h = c.h, l = c.l, c = c.c, v = c.v or 0 }
            table.insert(order, c.t)
        end
        local fresh = {}
        for _, c in ipairs(src) do
            local m = math.floor((c.t or 0) / 60) * 60
            local f = fresh[m]
            if not f then f = { t = m, o = c.o, h = c.h, l = c.l, c = c.c, v = c.v or 0 }; fresh[m] = f
            else
                if c.h > f.h then f.h = c.h end
                if c.l < f.l then f.l = c.l end
                f.c = c.c; f.v += (c.v or 0)
            end
        end
        for m, f in pairs(fresh) do
            if not byMinute[m] then table.insert(order, m) end
            byMinute[m] = f
        end
        table.sort(order)
        src = {}
        local seen = {}
        for _, t in ipairs(order) do if not seen[t] then seen[t] = true; table.insert(src, byMinute[t]) end end
    end
    if #src == 0 then return src end
    local out, map = {}, {}
    for _, c in ipairs(src) do
        local bucket = math.floor((c.t or 0) / targetInterval) * targetInterval
        local cur = map[bucket]
        if not cur then
            cur = { t = bucket, o = c.o, h = c.h, l = c.l, c = c.c, v = c.v or 0 }
            map[bucket] = cur
            table.insert(out, cur)
        else
            if c.h > cur.h then cur.h = c.h end
            if c.l < cur.l then cur.l = c.l end
            cur.c = c.c
            cur.v += (c.v or 0)
        end
    end
    return fill(out, targetInterval)   -- in-game coins: no fillers, quiet periods take no space (bars are packed by trade)
end

do
    local chartPools = {
        wick = {}, body = {}, vol = {},
        axisY = {}, grid = {}, axisX = {}, vgrid = {},
        devBadge = {}, avatar = {},
        posLine = {}, posTag = {}, posLabel = {},
    }
    local fixed = {}
    local initializedForCanvas = nil
    local AXIS_W, TIME_H, LEGEND_H = 70, 22, 26
    local MONO = Enum.Font.Roboto   -- TradingView-style axis face (clear proportional numerals)
    local AXIS_FONT = Font.new("rbxasset://fonts/families/Roboto.json", Enum.FontWeight.Medium)
    local AXIS_TEXT = Color3.fromRGB(146, 156, 178)   -- brighter than TEXT_DIM so numbers read on the navy

    local function acquireFrame(kind, idx, parent, name, zIndex)
        local pool = chartPools[kind]
        local inst = pool[idx]
        if not inst or not inst.Parent then
            inst = Instance.new("Frame"); inst.Name = name; inst.BorderSizePixel = 0; inst.ZIndex = zIndex; inst.Parent = parent
            pool[idx] = inst
        end
        inst.Visible = true
        return inst
    end
    local function acquireLabel(kind, idx, parent, name, zIndex)
        local pool = chartPools[kind]
        local inst = pool[idx]
        if not inst or not inst.Parent then
            inst = Instance.new("TextLabel"); inst.Name = name; inst.BackgroundTransparency = 1
            inst.FontFace = AXIS_FONT; inst.TextSize = 13; inst.ZIndex = zIndex; inst.Parent = parent
            pool[idx] = inst
        end
        inst.Visible = true
        return inst
    end
    local function trim(kind, used)
        local pool = chartPools[kind]
        for i = used + 1, #pool do if pool[i] then pool[i].Visible = false end end
    end
    -- (NumberSequence caps at 20 keypoints, too few for a real dash pattern: guide lines are thin and
    -- semi-transparent instead, TradingView's default look)
    local function dashed(_frame) end
    local function hex(c) return string.format("#%02x%02x%02x", math.floor(c.R * 255 + 0.5), math.floor(c.G * 255 + 0.5), math.floor(c.B * 255 + 0.5)) end
    local function niceStep(raw)
        if raw <= 0 then return 1 end
        local p = 10 ^ math.floor(math.log10(raw))
        local f = raw / p
        local n = (f <= 1 and 1) or (f <= 2 and 2) or (f <= 2.5 and 2.5) or (f <= 5 and 5) or 10
        return n * p
    end
    local function fmtUsd(mc)
        local a = math.abs(mc)
        if a >= 1e9 then return string.format("$%.2fB", mc / 1e9) end
        if a >= 1e6 then return string.format("$%.2fM", mc / 1e6) end
        if a >= 1e4 then return string.format("$%.1fK", mc / 1e3) end
        if a >= 1e3 then return string.format("$%.2fK", mc / 1e3) end
        if a >= 1 then return string.format("$%.2f", mc) end
        return string.format("$%.4f", mc)
    end
    local function tfName(sec)
        if sec < 60 then return sec .. "s" end
        if sec < 3600 then return math.floor(sec / 60) .. "m" end
        return math.floor(sec / 3600) .. "h"
    end

    local function ensureFixed(canvas)
        if fixed.canvas == canvas and fixed.legend and fixed.legend.Parent then return end
        fixed = { canvas = canvas }
        local function frame(name, z, color, tr)
            local f = Instance.new("Frame"); f.Name = name; f.BorderSizePixel = 0; f.ZIndex = z
            f.BackgroundColor3 = color or TEXT_DIM; f.BackgroundTransparency = tr or 0; f.Visible = false; f.Parent = canvas
            return f
        end
        local function tag(name, z)
            local l = Instance.new("TextLabel"); l.Name = name; l.BorderSizePixel = 0; l.ZIndex = z
            l.FontFace = AXIS_FONT; l.TextSize = 12; l.TextColor3 = Color3.fromRGB(8, 12, 20); l.Visible = false; l.Parent = canvas
            local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, 3); c.Parent = l
            return l
        end
        fixed.gutter = frame("Gutter", 12, STROKE_DIM, 0); fixed.gutter.Visible = true
        fixed.axisRule = frame("AxisRule", 12, STROKE_DIM, 0); fixed.axisRule.Visible = true
        fixed.volRule = frame("VolRule", 12, STROKE_DIM, 0.5); fixed.volRule.Visible = true
        fixed.lastLine = frame("LastPrice", 15, COL_GREEN, 0.45); dashed(fixed.lastLine)
        fixed.lastTag = tag("LastPriceTag", 20)
        fixed.crossV = frame("CrossV", 21, TEXT_DIM, 0.55); dashed(fixed.crossV)
        fixed.crossH = frame("CrossH", 21, TEXT_DIM, 0.55); dashed(fixed.crossH)
        fixed.crossPrice = tag("CrossPrice", 22); fixed.crossPrice.BackgroundColor3 = Color3.fromRGB(44, 59, 94); fixed.crossPrice.TextColor3 = TEXT_PRIMARY
        fixed.crossTime = tag("CrossTime", 22); fixed.crossTime.BackgroundColor3 = Color3.fromRGB(44, 59, 94); fixed.crossTime.TextColor3 = TEXT_PRIMARY
        local legend = Instance.new("TextLabel")
        legend.Name = "Legend"; legend.BackgroundTransparency = 1; legend.RichText = true
        legend.FontFace = AXIS_FONT; legend.TextSize = 13; legend.TextColor3 = AXIS_TEXT
        legend.TextXAlignment = Enum.TextXAlignment.Left; legend.Size = UDim2.new(1, -AXIS_W - 8, 0, LEGEND_H)
        legend.Position = UDim2.new(0, 6, 0, 0); legend.ZIndex = 23; legend.Parent = canvas
        fixed.legend = legend
        local empty = Instance.new("TextLabel")
        empty.BackgroundTransparency = 1; empty.Font = Enum.Font.Gotham; empty.TextSize = 13
        empty.TextColor3 = TEXT_FAINT; empty.Text = "No trades yet \u{2014} the first buy draws the first candle"
        empty.Size = UDim2.new(1, 0, 1, 0); empty.ZIndex = 12; empty.Visible = false; empty.Parent = canvas
        fixed.empty = empty
        canvas.MouseMoved:Connect(function(x, y) if chartView.hover then chartView.hover(x, y) end end)
        canvas.MouseLeave:Connect(function() if chartView.hover then chartView.hover(nil) end end)
    end

    local function legendText(c, prevC, interval, mul)
        if not c then return "" end
        local col = hex(c.c >= c.o and COL_GREEN or COL_RED)
        local base = (prevC and prevC.c) or c.o
        local chg = base > 0 and (c.c - base) / base * 100 or 0
        local usd = mul * (rolUsdPrice or 90)
        local sym = selectedSymbol and ("$" .. selectedSymbol) or ""
        return string.format('<font color="#e8eef9">%s</font> <font color="#6b7690">\u{00B7} %s \u{00B7} MC</font>   O <font color="%s">%s</font>  H <font color="%s">%s</font>  L <font color="%s">%s</font>  C <font color="%s">%s</font>  <font color="%s">%s%.2f%%</font>   <font color="#6b7690">Vol</font> <font color="#9aa6c0">%s</font>',
            sym, tfName(interval), col, fmtUsd(c.o * usd), col, fmtUsd(c.h * usd), col, fmtUsd(c.l * usd), col, fmtUsd(c.c * usd),
            col, chg >= 0 and "+" or "", chg, formatSol(c.v or 0))
    end

    function drawCandles(canvas, candles, devEvents, interval, mcMultiplier, symbol)
        do   -- live coins carry their dev events in every market update (newer than the GetCandles copy)
            local snapDE = symbol and marketData[symbol] and marketData[symbol].devEvents
            if type(snapDE) == "table" and #snapDE >= #(devEvents or {}) then devEvents = snapDE end
        end
        -- your average entry / exit on a coin; once the whole bag is sold, the closed position's (user 2026-10-24: the
        -- lines vanished the moment you sold out)
        local function posPrices(sym)
            local held, basis = playerPortfolio[sym] or 0, playerCostBasis[sym] or 0
            local xb, xt = playerExitBasis[sym] or 0, playerExitTokens[sym] or 0
            local e = (held > 0 and basis > 0) and basis / held or nil
            local x = (xt > 0 and xb > 0) and xb / xt or nil
            if not e and not x then
                local c = type(_G.TCClosedPos) == "table" and _G.TCClosedPos[sym]
                if type(c) == "table" then e, x = tonumber(c.e), tonumber(c.x) end
            end
            if e and e <= 0 then e = nil end
            return e, x
        end
        if initializedForCanvas ~= canvas then
            initializedForCanvas = canvas
            for _, child in canvas:GetChildren() do
                if child:IsA("Frame") or child:IsA("TextLabel") then child:Destroy() end
            end
            for k in pairs(chartPools) do chartPools[k] = {} end
            fixed = {}
        end
        ensureFixed(canvas)
        mcMultiplier = mcMultiplier or 1000
        -- work in the terminal's design units: AbsoluteSize is screen pixels, offsets are scaled by UIScale
        local uiScale = 1
        do
            local p = canvas
            while p do
                for _, ch in ipairs(p:GetChildren()) do if ch:IsA("UIScale") then uiScale *= ch.Scale end end
                p = p.Parent
                if p and p:IsA("LayerCollector") then break end
            end
        end
        local w, h = canvas.AbsoluteSize.X / uiScale, canvas.AbsoluteSize.Y / uiScale
        if w < 10 or h < 10 then
            task.delay(0.2, function() drawCandles(canvas, candles, devEvents, interval, mcMultiplier, symbol) end)
            return
        end
        local n = candles and #candles or 0
        fixed.empty.Visible = n == 0
        if n == 0 then
            for _, pool in pairs(chartPools) do for _, inst in ipairs(pool) do if inst then inst.Visible = false end end end
            for _, k in ipairs({ "lastLine", "lastTag", "crossV", "crossH", "crossPrice", "crossTime" }) do fixed[k].Visible = false end
            fixed.legend.Text = ""
            chartView.geo = nil
            return
        end
        interval = math.max(interval or 1, 1)
        local usd = mcMultiplier * (rolUsdPrice or 90)

        local plotW = w - AXIS_W
        local plotTop = LEGEND_H + 4
        local plotBottom = h - TIME_H
        local volH = 0
        local priceTop, priceBottom = plotTop + 10, plotBottom - 14
        local priceH = math.max(10, priceBottom - priceTop)

        -- TradingView model: a fixed spacing per bar (zoom) and an offset of the newest bar from the
        -- right edge in bars (pan); 5 bars of headroom while following the live candle.
        local sp = math.clamp(chartView.barSpacing or 13, 2, 48)
        if chartView.fitPending then
            -- a fresh coin / timeframe: few bars spread across the plot, many stay at a readable density
            chartView.fitPending = false
            sp = math.clamp(math.floor((plotW - 5 * 12) / math.max(n, 1)), 8, 22)
            chartView.rightOffset = 5; chartView.autoFollow = true; chartView.autoScale = true
            chartView.snapScale = true
        end
        chartView.barSpacing = sp
        if chartView.autoFollow or chartView.rightOffset == nil then chartView.rightOffset = 5 end
        local maxBack = math.max(5, n - 6)
        chartView.rightOffset = math.clamp(chartView.rightOffset, -(plotW / sp) + 6, maxBack)
        local ro = chartView.rightOffset
        local slotW = sp
        local rightPad = math.max(ro, 0)
        local function xFor(i) return plotW - (ro + (n - i) + 0.5) * sp end
        local endIdx = math.clamp(math.floor(n + ro + 1), 1, n)
        local startIdx = math.clamp(math.ceil(n + ro - plotW / sp), 1, endIdx)

        -- price scale: f() maps price -> axis space (log when enabled); auto fits the visible bars
        local useLog = chartView.logScale == true
        local function f(p) if useLog then return math.log(math.max(p, 1e-12)) end return p end
        local function finv(v) if useLog then return math.exp(v) end return v end
        local lo, hi = math.huge, -math.huge
        for i = startIdx, endIdx do
            local c = candles[i]
            if c.l < lo then lo = c.l end
            if c.h > hi then hi = c.h end
        end
        -- your average entry / exit join the auto fit when they're within 3x of the visible bars (user 2026-10-23: the
        -- lines vanished whenever the coin had moved away from them); further off they pin to the edge (below)
        if symbol and lo < math.huge then
            local hd, bs = playerPortfolio[symbol] or 0, playerCostBasis[symbol] or 0
            local xb, xt = playerExitBasis[symbol] or 0, playerExitTokens[symbol] or 0
            local ep, xp = posPrices(symbol)
            for _, px in ipairs({ ep or 0, xp or 0 }) do
                if px > 0 and px >= lo / 6 and px <= hi * 6 then
                    if px < lo then lo = px end
                    if px > hi then hi = px end
                end
            end
        end
        local fLo, fHi
        if chartView.autoScale == false and chartView.fLo and chartView.fHi and chartView.fLog == useLog then
            fLo, fHi = chartView.fLo, chartView.fHi
        else
            chartView.autoScale = true
            fLo, fHi = f(lo), f(hi)
            local fr = fHi - fLo
            if fr <= 0 then fr = math.max(math.abs(fHi), 1e-9) * 0.2 end
            local mid = (fHi + fLo) / 2
            fLo, fHi = mid - fr / 2 * 1.14, mid + fr / 2 * 1.14
            -- glide to the new range instead of jumping (a fresh coin/timeframe snaps)
            local d = chartView.disp
            if d and not chartView.snapScale and d.log == useLog and d.sym == symbol and d.tf == interval then
                local tLo, tHi = fLo, fHi
                fLo = d.lo + (tLo - d.lo) * 0.28
                fHi = d.hi + (tHi - d.hi) * 0.28
                if math.abs(fLo - tLo) + math.abs(fHi - tHi) > (tHi - tLo) * 0.003 and chartView.redraw then chartView.redraw() end
            end
            chartView.snapScale = false
            chartView.fLo, chartView.fHi, chartView.fLog = fLo, fHi, useLog
        end
        chartView.disp = { lo = fLo, hi = fHi, log = useLog, sym = symbol, tf = interval }
        local fRange = fHi - fLo
        local function yFor(price) return priceTop + priceH - ((f(price) - fLo) / fRange) * priceH end

        -- price labels + faint horizontal grid on round market-cap values
        local axisYUsed, gridUsed = 0, 0
        local function tick(mc)
            if mc <= 0 then return end  -- panned below zero: no negative market caps on the axis
            local y = math.floor(yFor(mc / usd))
            if y < priceTop - 2 or y > priceBottom + 2 then return end
            gridUsed += 1
            local g = acquireFrame("grid", gridUsed, canvas, "GridH", 11)
            g.BackgroundColor3 = STROKE_DIM; g.BackgroundTransparency = 0.55
            g.Size = UDim2.new(0, plotW, 0, 1); g.Position = UDim2.new(0, 0, 0, y)
            axisYUsed += 1
            local lbl = acquireLabel("axisY", axisYUsed, canvas, "AxisY", 13)
            lbl.Size = UDim2.new(0, AXIS_W - 8, 0, 14); lbl.Position = UDim2.new(1, -(AXIS_W - 6), 0, y - 7)
            lbl.Text = fmtUsd(mc); lbl.TextColor3 = AXIS_TEXT; lbl.TextXAlignment = Enum.TextXAlignment.Left
        end
        local mlo, mhi = finv(fLo) * usd, finv(fHi) * usd
        if useLog then
            local e0 = math.floor(math.log10(math.max(mlo, 1e-9)))
            local e1 = math.ceil(math.log10(math.max(mhi, 1e-9)))
            local count = 0
            for ex = e0, e1 do
                for _, m in ipairs({ 1, 2, 5 }) do
                    local v = m * 10 ^ ex
                    if v >= mlo and v <= mhi and count < 14 then tick(v); count += 1 end
                end
            end
        else
            local step = niceStep((mhi - mlo) / math.max(3, math.floor(priceH / 54)))
            local v = math.ceil(mlo / step) * step
            local count = 0
            while v <= mhi and count < 14 do tick(v); v += step; count += 1 end
        end
        trim("axisY", axisYUsed); trim("grid", gridUsed)

        -- time axis: a label every k bars (bars are packed by trade, so the labels follow the bars)
        local k = math.max(1, math.ceil(104 / sp))
        local axisXUsed = 0
        local multiDay = (candles[endIdx].t - candles[startIdx].t) > 86400
        for i = endIdx, startIdx, -1 do
            if (n - i) % k == 0 and axisXUsed < 24 then
                local x = math.floor(xFor(i))
                if x > 30 and x < plotW - 30 then
                    local vg = acquireFrame("vgrid", axisXUsed + 1, canvas, "GridV", 11)
                    vg.BackgroundColor3 = STROKE_DIM; vg.BackgroundTransparency = 0.6
                    vg.Size = UDim2.new(0, 1, 0, plotBottom - plotTop); vg.Position = UDim2.new(0, x, 0, plotTop)
                    axisXUsed += 1
                    local lbl = acquireLabel("axisX", axisXUsed, canvas, "AxisX", 13)
                    lbl.Size = UDim2.new(0, 84, 0, 14); lbl.Position = UDim2.new(0, x - 42, 1, -TIME_H + 4)
                    local d = os.date("*t", candles[i].t)
                    lbl.Text = interval < 60 and string.format("%02d:%02d:%02d", d.hour, d.min, d.sec)
                        or ((multiDay or interval >= 3600) and string.format("%02d/%02d %02d:%02d", d.month, d.day, d.hour, d.min) or string.format("%02d:%02d", d.hour, d.min))
                    lbl.TextColor3 = AXIS_TEXT; lbl.TextXAlignment = Enum.TextXAlignment.Center
                end
            end
        end
        trim("axisX", axisXUsed); trim("vgrid", axisXUsed)

        -- candles + volume
        local bodyW = math.max(1, math.floor(sp * 0.72))
        if bodyW > 2 and bodyW % 2 == 0 then bodyW -= 1 end
        local wickW = sp >= 16 and 2 or 1
        local used = 0
        for i = startIdx, endIdx do
            local c = candles[i]
            local cx = math.floor(xFor(i)) + 0.5
            local color = c.c >= c.o and COL_GREEN or COL_RED
            used += 1
            local yH, yL, yO, yC = yFor(c.h), yFor(c.l), yFor(c.o), yFor(c.c)
            local top, bot = plotTop, plotBottom
            local wick = acquireFrame("wick", used, canvas, "Wick", 14)
            local wT, wB = math.max(yH, top), math.min(yL, bot)
            wick.Visible = wB > wT and not c.gap
            wick.BackgroundColor3 = c.flat and TEXT_FAINT or color; wick.BackgroundTransparency = c.flat and 1 or 0
            wick.Size = UDim2.new(0, wickW, 0, math.max(1, math.floor(wB - wT + 0.5)))
            wick.Position = UDim2.new(0, math.floor(cx - wickW / 2), 0, math.floor(wT))
            local body = acquireFrame("body", used, canvas, "Body", 15)
            local bT, bB = math.max(math.min(yO, yC), top), math.min(math.max(yO, yC), bot)
            if math.abs(yC - yO) < 1 then bB = bT + 1 end
            body.Visible = bB > bT and bT < bot and bB > top and not c.gap   -- quiet intervals stay empty, like pump.fun's chart
            body.BackgroundColor3 = c.flat and TEXT_DIM or color; body.BackgroundTransparency = c.flat and 0.8 or 0
            -- both edges snap to the same pixel grid (2026-10-24, user: tiny gaps): a candle opening at the last close starts on
            -- exactly the pixel the last one ended on
            local pT, pB = math.floor(bT + 0.5), math.floor(bB + 0.5)
            if pB <= pT then pB = pT + 1 end
            body.Size = UDim2.new(0, bodyW, 0, pB - pT)
            body.Position = UDim2.new(0, math.floor(cx - bodyW / 2), 0, pT)
        end
        trim("wick", used); trim("body", used); trim("vol", 0)

        fixed.gutter.Size = UDim2.new(0, 1, 0, plotBottom); fixed.gutter.Position = UDim2.new(0, plotW, 0, 0)
        fixed.axisRule.Size = UDim2.new(1, 0, 0, 1); fixed.axisRule.Position = UDim2.new(0, 0, 0, plotBottom)
        fixed.volRule.Visible = false

        -- last price
        local last = candles[n]
        local lcol = last.c >= last.o and COL_GREEN or COL_RED
        local ly = math.floor(yFor(last.c))
        fixed.lastLine.Visible = false
        fixed.lastLine.BackgroundColor3 = lcol
        fixed.lastLine.Size = UDim2.new(0, plotW, 0, 1); fixed.lastLine.Position = UDim2.new(0, 0, 0, ly)
        fixed.lastTag.Visible = true
        fixed.lastTag.BackgroundColor3 = lcol
        fixed.lastTag.Text = fmtUsd(last.c * usd)
        fixed.lastTag.Size = UDim2.new(0, AXIS_W - 4, 0, 16)
        fixed.lastTag.Position = UDim2.new(0, plotW + 2, 0, math.clamp(ly, priceTop, priceBottom) - 8)

        if not chartView.hoverIdx then fixed.legend.Text = legendText(last, candles[n - 1], interval, mcMultiplier) end
        if chartView.axisBtns then chartView.axisBtns() end

        chartView.geo = { canvas = canvas, candles = candles, startIdx = startIdx, endIdx = endIdx, slotW = slotW, plotW = plotW,
            rightPad = rightPad, sp = sp, ro = ro, n = n, fLo = fLo, fRange = fRange, useLog = useLog, priceTop = priceTop, priceH = priceH, plotTop = plotTop, plotBottom = plotBottom,
            usd = usd, interval = interval, mul = mcMultiplier, lastX = xFor(n), lastY = ly }

        -- trade markers at their candle: dev buys/sells (DB/DS) and your own trades (B/S)
        local devBadgeUsed, avatarUsed, needAvatarRetry = 0, 0, false
        do
            local marks, devSeen = {}, {}
            for _, ev in ipairs(devEvents or {}) do
                if ev.t then
                    table.insert(marks, { t = ev.t, side = ev.side, dev = true })
                    local key = ev.t .. (ev.side or "")
                    devSeen[key] = (devSeen[key] or 0) + 1
                end
            end
            -- real people's trades (bots excluded): the dev's are DB/DS tags, everyone else's are avatar bubbles
            local people = symbol and tradeUI.peopleTrades and tradeUI.peopleTrades[symbol]
            local launcher = marketData[symbol] and marketData[symbol].launcher
            for _, ev in ipairs(people or {}) do
                local key = ev.t .. (ev.side or "")
                if ev.uid == launcher then
                    if (devSeen[key] or 0) > 0 then devSeen[key] -= 1 else table.insert(marks, { t = ev.t, side = ev.side, dev = true }) end
                else
                    table.insert(marks, { t = ev.t, side = ev.side, uid = ev.uid })
                end
            end
            table.sort(marks, function(a, b) return a.t < b.t end)
            local firstT, lastT = candles[startIdx].t, candles[endIdx].t
            local byBucket = {}
            for j = startIdx, endIdx do
                local l = byBucket[candles[j].t]
                if not l then l = {}; byBucket[candles[j].t] = l end
                table.insert(l, j)
            end
            local nth, stack = {}, {}
            local bw = 18
            for _, ev in ipairs(marks) do
                if ev.t >= firstT and ev.t <= lastT + interval then
                    local bucket = math.floor(ev.t / interval) * interval
                    local list = byBucket[bucket]
                    if not list then   -- packed bars (live coins skip quiet intervals): the last bar at or before the event
                        for j = endIdx, startIdx, -1 do
                            if candles[j].t <= ev.t then bucket = candles[j].t; list = byBucket[bucket]; break end
                        end
                    end
                    if list then
                        local k = (nth[bucket] or 0) + 1; nth[bucket] = k
                        local i = list[math.min(k, #list)]
                        local isBuy = ev.side == "buy"
                        local skey = i .. (isBuy and "b" or "s")
                        local level = stack[skey] or 0
                        if level < (sp >= 9 and 2 or 1) then
                            stack[skey] = level + 1
                            if ev.uid then
                                avatarUsed += 1
                                local apool = chartPools.avatar
                                local av = apool[avatarUsed]
                                if not av or not av.Parent then
                                    av = Instance.new("ImageLabel"); av.Name = "TraderBubble"; av.BorderSizePixel = 0
                                    av.BackgroundColor3 = Color3.fromRGB(28, 34, 50); av.ScaleType = Enum.ScaleType.Crop; av.ZIndex = 17
                                    local ac = Instance.new("UICorner"); ac.CornerRadius = UDim.new(1, 0); ac.Parent = av
                                    local ring = Instance.new("UIStroke"); ring.Name = "Ring"; ring.Thickness = 2; ring.Parent = av
                                    av.Parent = canvas; apool[avatarUsed] = av
                                end
                                local size = sp >= 9 and 22 or 13
                                local acx = xFor(i)
                                local aby = isBuy and (math.floor(yFor(candles[i].l)) + 5 + level * 24) or (math.floor(yFor(candles[i].h)) - size - 4 - level * 24)
                                aby = math.clamp(aby, plotTop + 2, plotBottom - size - 1)
                                av.Visible = true
                                av.Size = UDim2.fromOffset(size, size)
                                av.Position = UDim2.fromOffset(math.floor(acx - size / 2), aby)
                                av.Ring.Color = isBuy and COL_GREEN or COL_RED
                                local img = _G.bloxfunChartAvatar and _G.bloxfunChartAvatar(ev.uid)
                                av.Image = img or ""
                                if not img then needAvatarRetry = true end
                            else
                            devBadgeUsed += 1
                            local pool = chartPools.devBadge
                            local badge = pool[devBadgeUsed]
                            if not badge or not badge.Parent then
                                badge = Instance.new("TextLabel")
                                badge.Name = "TradeMark"; badge.BorderSizePixel = 0
                                badge.FontFace = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Bold)
                                badge.TextColor3 = Color3.fromRGB(6, 10, 18); badge.ZIndex = 16
                                local bc = Instance.new("UICorner"); bc.CornerRadius = UDim.new(0, 4); bc.Parent = badge
                                badge.Parent = canvas
                                pool[devBadgeUsed] = badge
                            end
                            local w2 = ev.dev and 24 or bw
                            local cx = xFor(i)
                            local by = isBuy and (math.floor(yFor(candles[i].l)) + 5 + level * 17) or (math.floor(yFor(candles[i].h)) - 19 - level * 17)
                            by = math.clamp(by, plotTop + 2, plotBottom - 16)  -- pinned to the edge rather than lost off-plot
                            badge.Visible = true
                            badge.TextSize = 11
                            badge.Size = UDim2.new(0, w2, 0, 15)
                            badge.Position = UDim2.new(0, math.floor(cx - w2 / 2), 0, by)
                            badge.BackgroundTransparency = ev.dev and 0.1 or 0
                            badge.BackgroundColor3 = isBuy and COL_GREEN or COL_RED
                            badge.Text = ev.dev and (isBuy and "DB" or "DS") or (isBuy and "B" or "S")
                            if sp < 9 then  -- zoomed far out: small dots instead of labelled tags
                                badge.Text = ""
                                badge.Size = UDim2.new(0, 7, 0, 7)
                                badge.Position = UDim2.new(0, math.floor(cx - 3.5), 0, isBuy and by or by + 8)
                            end
                            end
                        end
                    end
                end
            end
        end
        trim("devBadge", devBadgeUsed); trim("avatar", avatarUsed)
        if needAvatarRetry and not chartView.avatarRetry then   -- headshots load async: repaint once they're in
            chartView.avatarRetry = true
            task.delay(1, function() chartView.avatarRetry = false; if chartView.redraw then chartView.redraw() end end)
        end

        -- your average entry / exit
        local posLineUsed, posTagUsed, posLabelUsed = 0, 0, 0
        if symbol then
            local held = (playerPortfolio[symbol] or 0)
            local basis = (playerCostBasis[symbol] or 0)
            local exitB = (playerExitBasis[symbol] or 0)
            local exitT = (playerExitTokens[symbol] or 0)
            local entryPx, closedExit = posPrices(symbol)
            local exitPx = (exitT > 0 and exitB > 0) and (exitB / exitT) or closedExit
            local function drawPosLine(price, color, tagText)
                if not price or price <= 0 then return end
                local y = math.floor(yFor(price))
                local pinned = nil
                if y < priceTop + 8 then pinned = "up"; y = priceTop + 8 elseif y > priceBottom - 8 then pinned = "down"; y = priceBottom - 8 end
                if pinned and math.abs(yFor(price) - y) < 9 then pinned = nil end   -- just at the edge: draw it normally
                posLineUsed += 1
                local pool = chartPools.posLine
                local ln = pool[posLineUsed]
                if not ln or not ln.Parent then
                    ln = Instance.new("Frame"); ln.Name = "PosLine"; ln.BorderSizePixel = 0; ln.BackgroundTransparency = 0.2; ln.ZIndex = 17
                    dashed(ln); ln.Parent = canvas; pool[posLineUsed] = ln
                end
                ln.Visible = pinned == nil; ln.BackgroundColor3 = color; ln.BackgroundTransparency = 0.1
                ln.Size = UDim2.new(0, plotW, 0, 2); ln.Position = UDim2.new(0, 0, 0, y - 1)   -- 2 px: 1 px vanished at the terminal's scale
                posTagUsed += 1
                local tagPool = chartPools.posTag
                local tg = tagPool[posTagUsed]
                if not tg or not tg.Parent then
                    tg = Instance.new("TextLabel"); tg.Name = "PosTag"; tg.BorderSizePixel = 0; tg.Font = Enum.Font.GothamBold
                    tg.TextSize = 11; tg.TextColor3 = Color3.fromRGB(8, 12, 20); tg.ZIndex = 18
                    local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, 3); c.Parent = tg
                    tg.Parent = canvas; tagPool[posTagUsed] = tg
                end
                tg.Visible = true; tg.BackgroundColor3 = color
                tg.FontFace = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Bold)
                tg.Text = pinned == "up" and (tagText .. " \u{2191}") or pinned == "down" and (tagText .. " \u{2193}") or tagText
                tg.Size = UDim2.new(0, pinned and 62 or 50, 0, 16); tg.Position = UDim2.new(0, 4, 0, y - 8)
                posLabelUsed += 1
                local labelPool = chartPools.posLabel
                local lbl = labelPool[posLabelUsed]
                if not lbl or not lbl.Parent then
                    lbl = Instance.new("TextLabel"); lbl.Name = "PosLabel"; lbl.BorderSizePixel = 0; lbl.FontFace = AXIS_FONT
                    lbl.TextSize = 12; lbl.TextColor3 = Color3.fromRGB(8, 12, 20); lbl.ZIndex = 19
                    local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, 3); c.Parent = lbl
                    lbl.Parent = canvas; labelPool[posLabelUsed] = lbl
                end
                lbl.Visible = true; lbl.BackgroundColor3 = color; lbl.Text = fmtUsd(price * usd)
                lbl.Size = UDim2.new(0, AXIS_W - 4, 0, 16); lbl.Position = UDim2.new(0, plotW + 2, 0, y - 8)
            end
            drawPosLine(entryPx, COL_GREEN, "ENTRY")
            drawPosLine(exitPx, COL_RED, "EXIT")
        end
        trim("posLine", posLineUsed); trim("posTag", posTagUsed); trim("posLabel", posLabelUsed)
        if chartView.hoverIdx and chartView.hoverXY then chartView.hover(chartView.hoverXY.X, chartView.hoverXY.Y) end
    end

    -- every buy / sell on the open coin: a ring pulses out of the live candle and the amount floats up
    chartView.tradeFx = function(side, sol, mine)
        local g = chartView.geo
        if not g or not g.canvas or not g.canvas.Parent or not g.lastX or not g.lastY then return end
        if g.lastX < 0 or g.lastX > g.plotW or g.lastY < g.plotTop or g.lastY > g.plotBottom then return end
        local buy = side == "buy"
        local col = buy and COL_GREEN or COL_RED
        local ring = Instance.new("Frame")
        ring.AnchorPoint = Vector2.new(0.5, 0.5); ring.Size = UDim2.fromOffset(6, 6)
        ring.Position = UDim2.fromOffset(g.lastX, g.lastY); ring.BackgroundColor3 = col; ring.BackgroundTransparency = 0.75
        ring.ZIndex = 24; ring.Parent = g.canvas
        local rc = Instance.new("UICorner"); rc.CornerRadius = UDim.new(1, 0); rc.Parent = ring
        local rs = Instance.new("UIStroke"); rs.Color = col; rs.Thickness = 1.5; rs.Parent = ring
        local ti = TweenInfo.new(0.75, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
        TweenService:Create(ring, ti, { Size = UDim2.fromOffset(mine and 64 or 44, mine and 64 or 44), BackgroundTransparency = 1 }):Play()
        TweenService:Create(rs, ti, { Transparency = 1 }):Play()
        local tag = Instance.new("TextLabel")
        tag.AnchorPoint = Vector2.new(0.5, 1); tag.AutomaticSize = Enum.AutomaticSize.X; tag.Size = UDim2.fromOffset(0, 18)
        tag.BackgroundColor3 = col; tag.BackgroundTransparency = 0.08; tag.TextColor3 = Color3.fromRGB(6, 10, 18)
        tag.FontFace = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Bold); tag.TextSize = 12
        tag.Text = (mine and "You  " or "") .. (buy and "+" or "\u{2212}") .. formatSol(sol or 0) .. " ROL"
        local y0 = buy and (g.lastY - 12) or (g.lastY + 30)
        tag.Position = UDim2.fromOffset(g.lastX, y0 + 8); tag.ZIndex = 25; tag.Parent = g.canvas
        local tc = Instance.new("UICorner"); tc.CornerRadius = UDim.new(0, 5); tc.Parent = tag
        local tp = Instance.new("UIPadding"); tp.PaddingLeft = UDim.new(0, 6); tp.PaddingRight = UDim.new(0, 6); tp.Parent = tag
        TweenService:Create(tag, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Position = UDim2.fromOffset(g.lastX, y0) }):Play()
        task.delay(0.75, function()
            if not tag.Parent then return end
            local fo = TweenInfo.new(0.55, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
            TweenService:Create(tag, fo, { Position = UDim2.fromOffset(g.lastX, y0 - 22), BackgroundTransparency = 1, TextTransparency = 1 }):Play()
        end)
        game:GetService("Debris"):AddItem(ring, 1); game:GetService("Debris"):AddItem(tag, 1.5)
    end

    -- crosshair snapped to the candle under the mouse, with price/time tags and an OHLC legend
    chartView.hover = function(mx, my)
        local g = chartView.geo
        if not g or not mx or not fixed.crossV then
            chartView.hoverIdx = nil; chartView.hoverXY = nil
            if fixed.crossV then
                fixed.crossV.Visible = false; fixed.crossH.Visible = false
                fixed.crossPrice.Visible = false; fixed.crossTime.Visible = false
            end
            if g then fixed.legend.Text = legendText(g.candles[#g.candles], g.candles[#g.candles - 1], g.interval, g.mul) end
            return
        end
        local x = mx - g.canvas.AbsolutePosition.X
        local y = my - g.canvas.AbsolutePosition.Y
        -- AbsolutePosition is in screen pixels; the canvas is scaled by the terminal's UIScale
        local s = g.canvas.AbsoluteSize.X / math.max(1, g.plotW + AXIS_W)   -- screen px per design unit
        x, y = x / s, y / s
        if x < 0 or x > g.plotW or y < g.plotTop or y > g.plotBottom then chartView.hover(nil); return end
        chartView.hoverXY = Vector2.new(mx, my)
        local i = g.n - math.floor((g.plotW - x) / g.sp - g.ro - 0.5 + 0.5)
        i = math.clamp(i, g.startIdx, g.endIdx)
        chartView.hoverIdx = i
        local cx = math.floor(g.plotW - (g.ro + (g.n - i) + 0.5) * g.sp)
        fixed.crossV.Visible = false; fixed.crossV.Size = UDim2.new(0, 1, 0, g.plotBottom - g.plotTop); fixed.crossV.Position = UDim2.new(0, cx, 0, g.plotTop)
        fixed.crossH.Visible = false; fixed.crossH.Size = UDim2.new(0, g.plotW, 0, 1); fixed.crossH.Position = UDim2.new(0, 0, 0, math.floor(y))
        local fv = g.fLo + (g.priceTop + g.priceH - y) / g.priceH * g.fRange
        local price = g.useLog and math.exp(fv) or fv
        fixed.crossPrice.Visible = y >= g.priceTop and y <= g.priceTop + g.priceH
        fixed.crossPrice.Text = fmtUsd(price * g.usd)
        fixed.crossPrice.Size = UDim2.new(0, AXIS_W - 4, 0, 16); fixed.crossPrice.Position = UDim2.new(0, g.plotW + 2, 0, math.floor(y) - 8)
        local c = g.candles[i]
        local d = os.date("*t", c.t)
        fixed.crossTime.Visible = true
        fixed.crossTime.Text = g.interval < 60 and string.format("%02d:%02d:%02d", d.hour, d.min, d.sec) or string.format("%02d/%02d %02d:%02d", d.month, d.day, d.hour, d.min)
        fixed.crossTime.Size = UDim2.new(0, 96, 0, 16); fixed.crossTime.Position = UDim2.new(0, cx - 48, 0, g.plotBottom + 3)
        fixed.legend.Text = legendText(c, g.candles[i - 1], g.interval, g.mul)
    end
end

local function mcMultiplierFor(symbol)
    local snap = marketData[symbol]
    if snap and snap.price and snap.price > 0 and snap.marketCap then
        return snap.marketCap / snap.price
    end
    return 1000
end

local function refreshChart(symbol, canvas)
    local cache = candleCacheBySymbol[symbol]
    local mcMul = mcMultiplierFor(symbol)
    if cache and chartView.redraw then chartView.redraw() end
    -- Full history is fetched when a coin opens (and refreshed every 20 s); CandleUpdate streams the
    -- live candles in between. Re-downloading ~2k candles on every market tick made the chart stutter.
    if cache and (tick() - (cache.lastFetch or 0)) < 20 then return end
    task.spawn(function()
        local resp = GameEvents.GetCandles:InvokeServer(symbol)
        if not resp or not resp.candles then return end
        candleCacheBySymbol[symbol] = {
            interval = resp.interval,
            candles = resp.candles,
            candles1m = resp.candles1m or {},
            devEvents = resp.devEvents or {},
            lastFetch = tick(),
        }
        if canvas and canvas.Parent then
            local bucketed = rebucketCandles(resp.candles, resp.interval, currentTimeframe, resp.candles1m)
            drawCandles(canvas, bucketed, resp.devEvents, currentTimeframe, mcMultiplierFor(symbol), symbol)
        end
    end)
end

GameEvents.CandleUpdate.OnClientEvent:Connect(function(symbol, candle, isNew)
    local cache = candleCacheBySymbol[symbol]
    if not cache then return end
    if isNew then
        table.insert(cache.candles, candle)
        -- Cap retained history to match server's CANDLE_HISTORY (~240)
        while #cache.candles > 900 do table.remove(cache.candles, 1) end
    else
        cache.candles[#cache.candles] = candle
    end
    -- Live redraw if this is the symbol the user is currently viewing
    if symbol == selectedSymbol and chartView.redraw then
        chartView.redraw()
    end
end)

-- Legacy alias so the existing call sites compile until the modal is replaced
-- by the new coin detail page. drawChart now just paints candles for the
-- currently-selected symbol regardless of the history arg.
local function drawChart(_history)
    if selectedSymbol then
        refreshChart(selectedSymbol, chartCanvas)
    end
end

tradeUI.refreshPositions = function()
    if not tradeUI.posList then return end
    for _, ch in ipairs(tradeUI.posList:GetChildren()) do if ch.Name == "Pos" then ch:Destroy() end end
    local held = {}
    for sym, amt in pairs(playerPortfolio or {}) do
        if (amt or 0) > 0 and marketData[sym] then table.insert(held, sym) end
    end
    table.sort(held, function(a, b)
        return (playerPortfolio[a] or 0) * (marketData[a].price or 0) > (playerPortfolio[b] or 0) * (marketData[b].price or 0)
    end)
    tradeUI.bottomTabs.positions.Text = string.format('Positions <font color="#465066">%d</font>', #held)
    if #held == 0 then
        local row = Instance.new("TextLabel")
        row.Name = "Pos"; row.Size = UDim2.new(1, -12, 0, 40); row.BackgroundTransparency = 1; row.ZIndex = 13
        row.Text = "No open positions. Buy a coin and it shows up here."; row.TextColor3 = TEXT_FAINT
        row.FontFace = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Medium); row.TextSize = 13
        row.Parent = tradeUI.posList
        return
    end
    for i, sym in ipairs(held) do
        local snap = marketData[sym]
        local amt = playerPortfolio[sym] or 0
        local value = amt * (snap.price or 0)
        local cost = (playerCostBasis and playerCostBasis[sym]) or 0
        local pnl = value - cost
        local pct = cost > 0 and pnl / cost * 100 or 0
        local row = Instance.new("TextButton")
        row.Name = "Pos"; row.LayoutOrder = i; row.Text = ""; row.AutoButtonColor = false
        row.Size = UDim2.new(1, -12, 0, 24); row.BackgroundTransparency = 1; row.ZIndex = 13
        local function cell(text, x, wd, color, align, px)
            local l = Instance.new("TextLabel")
            l.Size = UDim2.new(wd, -(px or 0), 1, 0); l.Position = UDim2.new(x, px or 0, 0, 0); l.BackgroundTransparency = 1
            l.Text = text; l.TextColor3 = color; l.Font = Enum.Font.RobotoMono; l.TextSize = 11; l.RichText = true
            l.TextXAlignment = align or Enum.TextXAlignment.Left; l.TextTruncate = Enum.TextTruncate.AtEnd; l.ZIndex = 13; l.Parent = row
        end
        local ic = Instance.new("Frame")
        ic.Size = UDim2.new(0, 16, 0, 16); ic.Position = UDim2.new(0, 0, 0.5, -8); ic.BackgroundTransparency = 1; ic.ZIndex = 13; ic.Parent = row
        pcall(renderIdenticon, ic, snap.iconSeed, snap.iconHue, snap.iconHue2)
        cell("$" .. sym, 0, 0.22, TEXT_PRIMARY, nil, 22)
        cell(formatCompact(amt), 0.22, 0.2, TEXT_DIM)
        cell(formatSol(value) .. ' <font color="#465066">ROL</font>  $' .. formatCompact(value * (rolUsdPrice or 90)), 0.42, 0.2, TEXT_PRIMARY)
        local col = pnl >= 0 and COL_GREEN or COL_RED
        cell(string.format("%s%s ROL  (%s%.1f%%)", pnl >= 0 and "+" or "", formatSol(pnl), pct >= 0 and "+" or "", pct), 0.62, 0.38, col, Enum.TextXAlignment.Right)
        row.MouseEnter:Connect(function() row.BackgroundTransparency = 0.6; row.BackgroundColor3 = BG_INPUT end)
        row.MouseLeave:Connect(function() row.BackgroundTransparency = 1 end)
        row.MouseButton1Click:Connect(function()
            selectedSymbol = sym
            openTradeModal(marketData[sym] or snap)
        end)
        row.Parent = tradeUI.posList
    end
end
openTradeModal = function(snapshot)
    do  -- slide up into place
        local y = tradeModal:GetAttribute("RestY") or 60
        if not tradeModal.Visible then
            tradeModal.Position = UDim2.new(0, 8, 0, y + 22)
            TweenService:Create(tradeModal, TweenInfo.new(0.32, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { Position = UDim2.new(0, 8, 0, y) }):Play()
        end
    end
    tradeModal.Visible = true
    -- Reset chart view to auto-follow whenever a different coin is opened so
    -- the new symbol doesn't inherit the previous chart's pan/zoom state.
    chartView.startIdx = nil
    chartView.autoFollow = true
    chartView.rightOffset = 5
    chartView.autoScale = true
    chartView.fitPending = true
    refreshSideButtons()
    do  -- fresh history on open, and seed your own trade markers from the coin's recent trades
        local c = candleCacheBySymbol[snapshot.symbol]
        if c then c.lastFetch = 0 end
        tradeUI.myTrades = tradeUI.myTrades or {}
        local mine = tradeUI.myTrades[snapshot.symbol] or {}
        tradeUI.myTrades[snapshot.symbol] = mine
        local seen = {}
        for _, m in ipairs(mine) do seen[m.t .. m.side .. string.format("%.4f", m.sol or 0)] = true end
        do
            tradeUI.peopleTrades = tradeUI.peopleTrades or {}
            local list = tradeUI.peopleTrades[snapshot.symbol] or {}
            tradeUI.peopleTrades[snapshot.symbol] = list
            local have = {}
            for _, m in ipairs(list) do have[m.t .. m.side .. m.uid .. string.format("%.4f", m.sol or 0)] = true end
            for k = #(snapshot.recentTrades or {}), 1, -1 do
                local tr = snapshot.recentTrades[k]
                if (tr.userId or 0) > 0 then
                    local key = (tr.time or 0) .. (tr.side or "") .. tr.userId .. string.format("%.4f", tr.sol or 0)
                    if not have[key] then have[key] = true; table.insert(list, { t = tr.time or 0, side = tr.side, uid = tr.userId, sol = tr.sol }) end
                end
            end
            table.sort(list, function(a, b) return a.t < b.t end)
        end
        for _, tr in ipairs(snapshot.recentTrades or {}) do
            if tr.userId == player.UserId then
                local key = (tr.time or 0) .. (tr.side or "") .. string.format("%.4f", tr.sol or 0)
                if not seen[key] then seen[key] = true; table.insert(mine, { t = tr.time or 0, side = tr.side, sol = tr.sol }) end
            end
        end
    end
    refreshTradeModal(snapshot)
    drawChart(snapshot.priceHistory)
end

-- Now that drawCandles + drawChart exist, wire up the redraw hook so the
-- mouse-wheel/drag handlers (defined earlier near chartCanvas) can repaint
-- the chart without holding stale references.
chartView.redrawNow = function()
    if selectedSymbol then
        local cache = candleCacheBySymbol[selectedSymbol] or {}
        local bucketed = rebucketCandles(cache.candles or {}, cache.interval, currentTimeframe, cache.candles1m)
        drawCandles(chartCanvas, bucketed, cache.devEvents, currentTimeframe, mcMultiplierFor(selectedSymbol), selectedSymbol)
    end
end

do  -- any number of redraw requests in a frame paint once
    local dirty = false
    chartView.redraw = function() dirty = true end
    game:GetService("RunService").RenderStepped:Connect(function()
        if dirty then
            dirty = false
            if tradeModal.Visible then chartView.redrawNow() end
        end
    end)
end

local function refreshPlayerDataAfterTrade()
    task.spawn(function()
        task.wait(0.4)
        local data = GameEvents.GetPlayerData:InvokeServer()
        if data then
            playerMoney = data.money
            playerPoints = data.points
            playerPortfolio = data.portfolio or {}
            playerCostBasis = data.costBasis or {}
            playerExitBasis  = data.exitBasis  or {}
            playerExitTokens = data.exitTokens or {}; _G.TCClosedPos = data.closedPos or {}
            -- Position changed → chart needs to redraw with new entry/exit lines.
            if selectedSymbol and chartCanvas and chartCanvas.Parent then
                local cache = candleCacheBySymbol[selectedSymbol]
                if cache then
                    local bucketed = rebucketCandles(cache.candles, cache.interval, currentTimeframe, cache.candles1m)
                    drawCandles(chartCanvas, bucketed, cache.devEvents, currentTimeframe, mcMultiplierFor(selectedSymbol), selectedSymbol)
                end
            end
            hudChips.moneyLabel.Text = formatCompact(playerMoney)
            hudChips.pointsLabel.Text = formatCompact(playerDollars)
            if balValue then balValue.Text = formatSol(playerMoney) end
            if marketData[selectedSymbol] then refreshTradeModal(marketData[selectedSymbol]) end
            if terminalTabs and terminalTabs.active == "portfolio" and termPanels.refreshPortfolio then
                if termPanels.refreshPortfolioStats then termPanels.refreshPortfolioStats() end
                termPanels.refreshPortfolio()
            end
        end
    end)
end

_G.bloxfunAfterTrade = refreshPlayerDataAfterTrade   -- the Pulse rows' one-click buy refreshes balances through this
do  -- 2026-10-23 (user: entry / exit lines never showed): trades placed anywhere else (Instant Trade, the phone, the
    -- sniper, the soapbox, Pulse rows) never reloaded the position, so the chart had no basis to draw. Every trade
    -- of yours the server announces now reloads it (one reload per burst).
    local pendingReload = false
    GameEvents.TradeOccurred.OnClientEvent:Connect(function(t)
        if type(t) == "table" and t.uid == player.UserId and not pendingReload then
            pendingReload = true
            task.delay(0.3, function() pendingReload = false; refreshPlayerDataAfterTrade() end)
        end
    end)
end

tradeUI.tmConfirm.MouseButton1Click:Connect(function()
    if not selectedSymbol then
        showNotification("Pick a coin first", COL_AMBER)
        return
    end
    if currentSide == "buy" then
        local amount = tonumber(amountBox.Text)
        if not amount or amount <= 0 then
            showNotification("Enter a valid amount", COL_RED)
            return
        end
        GameEvents.TradeCoin:FireServer(selectedSymbol, "buy", amount)
        amountBox.Text = ""
    else
        local held = (playerPortfolio and playerPortfolio[selectedSymbol]) or 0
        if held <= 0 then
            showNotification("no holdings to sell", COL_RED)
            return
        end
        local amount = math.floor(tonumber(amountBox.Text) or 0)
        if amount <= 0 then
            showNotification("Enter token amount or pick %", COL_AMBER)
            return
        end
        if amount > held then amount = held end
        GameEvents.TradeCoin:FireServer(selectedSymbol, "sell", amount)
        amountBox.Text = ""
        pendingSellPct = 0
        for _, chip in ipairs(tradeUI.sellChips) do
            local st = chip:FindFirstChildOfClass("UIStroke")
            if st then st.Transparency = 0.6; st.Thickness = 1 end
            chip.BackgroundColor3 = BG_INPUT
            chip.TextColor3 = COL_RED
        end
    end
    refreshPlayerDataAfterTrade()
end)

-- Sell-side: tapping a % chip selects the percentage and highlights the
-- chosen chip. The actual trade waits for CONFIRM SELL — mirrors the buy flow.
for _, b in ipairs(tradeUI.sellChips) do
    b.MouseButton1Click:Connect(function()
        if not selectedSymbol then
            showNotification("Pick a coin first", COL_AMBER)
            return
        end
        local held = (playerPortfolio and playerPortfolio[selectedSymbol]) or 0
        if held <= 0 then
            showNotification("no holdings to sell", COL_RED)
            return
        end
        local pct = b:GetAttribute("Pct") or 0
        pendingSellPct = pct
        -- Fill the amount box with the token count for this percentage so the
        -- user can see/tweak the exact number before confirming.
        local tokensFor = math.floor(held * pct)
        amountBox.Text = tostring(tokensFor)
        for _, chip in ipairs(tradeUI.sellChips) do
            local st = chip:FindFirstChildOfClass("UIStroke")
            if chip == b then
                chip.BackgroundColor3 = COL_RED
                chip.TextColor3 = Color3.fromRGB(255, 255, 255)
                if st then st.Transparency = 0; st.Thickness = 2 end
            else
                chip.BackgroundColor3 = BG_INPUT
                chip.TextColor3 = COL_RED
                if st then st.Transparency = 0.6; st.Thickness = 1 end
            end
        end
        if marketData[selectedSymbol] then refreshTradeModal(marketData[selectedSymbol]) end
    end)
end

-- ============ LAUNCH MODAL (pump.fun/create style) ============
;(function(...) -- vararg: keeps Luau from inlining this scope into the main chunk (200-register limit)
local launchScrim = Instance.new("Frame")
launchScrim.Size = UDim2.new(1, 0, 1, 0)
launchScrim.Position = UDim2.new(0, 0, 0, 0)
launchScrim.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
launchScrim.BackgroundTransparency = 0.45
launchScrim.BorderSizePixel = 0
launchScrim.Visible = false
launchScrim.ZIndex = 9
launchScrim.Parent = term

local launchModal = Instance.new("Frame")
launchModal.Size = UDim2.new(0, 540, 0, 620)
launchModal.Position = UDim2.new(0.5, -270, 0.5, -310)
launchModal.BackgroundColor3 = BG_PANEL
launchModal.BorderSizePixel = 0
launchModal.Visible = false
launchModal.ZIndex = 10
launchModal.Parent = term

local lmCorner = Instance.new("UICorner")
lmCorner.CornerRadius = UDim.new(0, 16)
lmCorner.Parent = launchModal

local lmStroke = Instance.new("UIStroke")
lmStroke.Color = STROKE_BRIGHT
lmStroke.Thickness = 1
lmStroke.Transparency = 0.4
lmStroke.Parent = launchModal

-- Header bar
local lmHeader = Instance.new("Frame")
lmHeader.Size = UDim2.new(1, 0, 0, 58)
lmHeader.Position = UDim2.new(0, 0, 0, 0)
lmHeader.BackgroundTransparency = 1
lmHeader.ZIndex = 11
lmHeader.Parent = launchModal

local lmBack = Instance.new("TextButton")
lmBack.Size = UDim2.new(0, 32, 0, 32)
lmBack.Position = UDim2.new(0, 16, 0, 14)
lmBack.BackgroundColor3 = BG_DARK
lmBack.Text = "\u{2190}"
lmBack.TextColor3 = TEXT_DIM
lmBack.Font = Enum.Font.GothamBold
lmBack.TextSize = 16
lmBack.BorderSizePixel = 0
lmBack.AutoButtonColor = false
lmBack.ZIndex = 12
lmBack.Parent = lmHeader

local lmBackCorner = Instance.new("UICorner")
lmBackCorner.CornerRadius = UDim.new(0, 8)
lmBackCorner.Parent = lmBack

local lmTitle = Instance.new("TextLabel")
lmTitle.Size = UDim2.new(1, -120, 0, 32)
lmTitle.Position = UDim2.new(0, 60, 0, 14)
lmTitle.BackgroundTransparency = 1
lmTitle.Text = "create coin"
lmTitle.TextColor3 = Color3.fromRGB(255, 255, 255)
lmTitle.TextXAlignment = Enum.TextXAlignment.Left
lmTitle.Font = Enum.Font.GothamBold
lmTitle.TextSize = 22
lmTitle.ZIndex = 12
lmTitle.Parent = lmHeader

local lmClose = Instance.new("TextButton")
lmClose.Size = UDim2.new(0, 32, 0, 32)
lmClose.Position = UDim2.new(1, -48, 0, 14)
lmClose.BackgroundColor3 = BG_DARK
lmClose.Text = "\u{00D7}"
lmClose.TextColor3 = TEXT_DIM
lmClose.Font = Enum.Font.GothamBold
lmClose.TextSize = 22
lmClose.BorderSizePixel = 0
lmClose.AutoButtonColor = false
lmClose.ZIndex = 12
lmClose.Parent = lmHeader

local lmCloseCorner = Instance.new("UICorner")
lmCloseCorner.CornerRadius = UDim.new(0, 8)
lmCloseCorner.Parent = lmClose

-- Scroll body
local lmBody = Instance.new("ScrollingFrame")
lmBody.Size = UDim2.new(1, -8, 1, -136)
lmBody.Position = UDim2.new(0, 4, 0, 58)
lmBody.BackgroundTransparency = 1
lmBody.BorderSizePixel = 0
lmBody.ScrollBarThickness = 3
lmBody.ScrollBarImageColor3 = ACCENT_LIME
lmBody.ScrollBarImageTransparency = 0.4
lmBody.CanvasSize = UDim2.new(0, 0, 0, 0)
lmBody.AutomaticCanvasSize = Enum.AutomaticSize.Y
lmBody.ZIndex = 11
lmBody.Parent = launchModal

local lmLayout = Instance.new("UIListLayout")
lmLayout.FillDirection = Enum.FillDirection.Vertical
lmLayout.SortOrder = Enum.SortOrder.LayoutOrder
lmLayout.Padding = UDim.new(0, 14)
lmLayout.Parent = lmBody

local lmPad = Instance.new("UIPadding")
lmPad.PaddingTop = UDim.new(0, 6)
lmPad.PaddingLeft = UDim.new(0, 20)
lmPad.PaddingRight = UDim.new(0, 20)
lmPad.PaddingBottom = UDim.new(0, 14)
lmPad.Parent = lmBody

-- Image / icon placeholder (square upload zone)
local lmIconRow = Instance.new("Frame")
lmIconRow.Size = UDim2.new(1, 0, 0, 96)
lmIconRow.BackgroundTransparency = 1
lmIconRow.LayoutOrder = 1
lmIconRow.ZIndex = 11
lmIconRow.Parent = lmBody

local lmIcon = Instance.new("Frame")
lmIcon.Size = UDim2.new(0, 96, 0, 96)
lmIcon.Position = UDim2.new(0, 0, 0, 0)
lmIcon.BackgroundColor3 = BG_DARK
lmIcon.BorderSizePixel = 0
lmIcon.ZIndex = 11
lmIcon.Parent = lmIconRow

local lmIconCorner = Instance.new("UICorner")
lmIconCorner.CornerRadius = UDim.new(0, 12)
lmIconCorner.Parent = lmIcon

local lmIconStroke = Instance.new("UIStroke")
lmIconStroke.Color = STROKE_BRIGHT
lmIconStroke.Thickness = 1
lmIconStroke.Transparency = 0.55
lmIconStroke.Parent = lmIcon

local lmIconGlyphMark = SolMark.build(lmIcon, UDim2.new(0, 36, 0, 36), { rotation = 0, opacity = 0.55 })
lmIconGlyphMark.Position = UDim2.new(0.5, -18, 0.5, -22)
lmIconGlyphMark.ZIndex = 12

local lmIconHint = Instance.new("TextLabel")
lmIconHint.Size = UDim2.new(1, -8, 0, 14)
lmIconHint.Position = UDim2.new(0, 4, 1, -22)
lmIconHint.BackgroundTransparency = 1
lmIconHint.Text = "icon"
lmIconHint.TextColor3 = TEXT_FAINT
lmIconHint.Font = Enum.Font.GothamBold
lmIconHint.TextSize = 11
lmIconHint.ZIndex = 12
lmIconHint.Parent = lmIcon

local lmIconCaption = Instance.new("TextLabel")
lmIconCaption.Size = UDim2.new(1, -112, 1, 0)
lmIconCaption.Position = UDim2.new(0, 112, 0, 0)
lmIconCaption.BackgroundTransparency = 1
lmIconCaption.Text = "keep the generated head, or choose an image below."
lmIconCaption.TextColor3 = TEXT_DIM
lmIconCaption.TextXAlignment = Enum.TextXAlignment.Left
lmIconCaption.TextYAlignment = Enum.TextYAlignment.Center
lmIconCaption.Font = Enum.Font.GothamBold
lmIconCaption.TextSize = 13
lmIconCaption.TextWrapped = true
lmIconCaption.ZIndex = 11
lmIconCaption.Parent = lmIconRow

-- Helper to build a labeled field (label above input)
local function makeLaunchField(layoutOrder, labelText, placeholder, default, opts)
    opts = opts or {}
    local wrap = Instance.new("Frame")
    wrap.Size = UDim2.new(1, 0, 0, opts.multi and 92 or 64)
    wrap.BackgroundTransparency = 1
    wrap.LayoutOrder = layoutOrder
    wrap.ZIndex = 11
    wrap.Parent = lmBody

    local lbl = Instance.new("TextLabel")
    lbl.Size = UDim2.new(1, 0, 0, 16)
    lbl.Position = UDim2.new(0, 0, 0, 0)
    lbl.BackgroundTransparency = 1
    lbl.Text = labelText
    lbl.TextColor3 = TEXT_DIM
    lbl.TextXAlignment = Enum.TextXAlignment.Left
    lbl.Font = Enum.Font.GothamBold
    lbl.TextSize = 12
    lbl.ZIndex = 12
    lbl.Parent = wrap

    local box = Instance.new("TextBox")
    box.Size = UDim2.new(1, 0, 1, -22)
    box.Position = UDim2.new(0, 0, 0, 22)
    box.BackgroundColor3 = BG_DARK
    box.Text = default or ""
    box.PlaceholderText = placeholder or ""
    box.TextColor3 = Color3.fromRGB(255, 255, 255)
    box.PlaceholderColor3 = TEXT_FAINT
    box.Font = Enum.Font.GothamBold
    box.TextSize = 15
    box.BorderSizePixel = 0
    box.ClearTextOnFocus = false
    box.TextXAlignment = Enum.TextXAlignment.Left
    box.TextYAlignment = opts.multi and Enum.TextYAlignment.Top or Enum.TextYAlignment.Center
    box.MultiLine = opts.multi == true
    box.ClearTextOnFocus = false
    box.ZIndex = 12
    box.Parent = wrap

    local c = Instance.new("UICorner")
    c.CornerRadius = UDim.new(0, 10)
    c.Parent = box

    local s = Instance.new("UIStroke")
    s.Color = STROKE_BRIGHT
    s.Thickness = 1
    s.Transparency = 0.7
    s.Parent = box

    local p = Instance.new("UIPadding")
    p.PaddingLeft = UDim.new(0, 14)
    p.PaddingRight = UDim.new(0, 14)
    p.PaddingTop = UDim.new(0, opts.multi and 10 or 0)
    p.Parent = box

    box.Focused:Connect(function() s.Transparency = 0.2 s.Color = ACCENT_LIME end)
    box.FocusLost:Connect(function() s.Transparency = 0.7 s.Color = STROKE_BRIGHT end)
    return box
end

local currentIconSeed = math.random(1, 2^31 - 1)
local lmIconArt
do
    local lmIconWrap = Instance.new("Frame")
    lmIconWrap.Size = UDim2.new(1, 0, 0, 88)
    lmIconWrap.BackgroundTransparency = 1
    lmIconWrap.LayoutOrder = 1
    lmIconWrap.ZIndex = 11
    lmIconWrap.Parent = lmBody

    local lmIconLabel = Instance.new("TextLabel")
    lmIconLabel.Size = UDim2.new(1, 0, 0, 14)
    lmIconLabel.BackgroundTransparency = 1
    lmIconLabel.Text = "icon"
    lmIconLabel.TextColor3 = TEXT_DIM
    lmIconLabel.TextXAlignment = Enum.TextXAlignment.Left
    lmIconLabel.Font = Enum.Font.GothamBold
    lmIconLabel.TextSize = 12
    lmIconLabel.ZIndex = 12
    lmIconLabel.Parent = lmIconWrap

    lmIconArt = Instance.new("Frame")
    lmIconArt.Name = "IconArt"
    lmIconArt.Size = UDim2.new(0, 64, 0, 64)
    lmIconArt.Position = UDim2.new(0, 0, 0, 20)
    lmIconArt.BackgroundTransparency = 1
    lmIconArt.ClipsDescendants = true
    lmIconArt.ZIndex = 12
    lmIconArt.Parent = lmIconWrap

    local lmReroll = Instance.new("TextButton")
    lmReroll.Size = UDim2.new(0, 120, 0, 32)
    lmReroll.Position = UDim2.new(0, 76, 0, 36)
    lmReroll.BackgroundColor3 = BG_INPUT
    lmReroll.Text = "\u{21bb} reroll"
    lmReroll.TextColor3 = ACCENT_LIME
    lmReroll.Font = Enum.Font.GothamBold
    lmReroll.TextSize = 13
    lmReroll.AutoButtonColor = false
    lmReroll.BorderSizePixel = 0
    lmReroll.ZIndex = 12
    lmReroll.Parent = lmIconWrap

    local rerollCorner = Instance.new("UICorner")
    rerollCorner.CornerRadius = UDim.new(0, 8)
    rerollCorner.Parent = lmReroll

    local rerollStroke = Instance.new("UIStroke")
    rerollStroke.Color = STROKE_BRIGHT
    rerollStroke.Thickness = 1
    rerollStroke.Transparency = 0.6
    rerollStroke.Parent = lmReroll

    local function paintIcon()
        local h1 = (currentIconSeed * 137) % 360
        local h2 = (currentIconSeed * 73 + 180) % 360
        renderIdenticon(lmIconArt, currentIconSeed, h1, h2)
    end
    paintIcon()

    lmReroll.MouseButton1Click:Connect(function()
        currentIconSeed = math.random(1, 2^31 - 1)
        paintIcon()
    end)

    -- 2026-10-21 (user): an optional image picker beside the generated head ("reroll" goes back to a head). A pick is
    -- stored in the same iconSeed (ReplicatedStorage.CoinHead.pickSeed), so launching and every icon renderer work as before
    do
        local CH = require(ReplicatedStorage:WaitForChild("CoinHead"))
        local pickBtn = lmReroll:Clone()
        pickBtn.Name = "PickImage"; pickBtn.Text = "choose image"
        pickBtn.Position = UDim2.new(0, 204, 0, 36); pickBtn.Size = UDim2.new(0, 132, 0, 32)
        pickBtn.Parent = lmIconWrap
        local panel = Instance.new("Frame")
        panel.Name = "ImagePicker"; panel.Position = UDim2.new(0, 0, 0, 94); panel.Size = UDim2.new(1, 0, 0, 0)
        panel.AutomaticSize = Enum.AutomaticSize.Y; panel.BackgroundColor3 = BG_INPUT; panel.BorderSizePixel = 0
        panel.Visible = false; panel.ZIndex = 12; panel.Parent = lmIconWrap
        do local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, 10); c.Parent = panel end
        do local st = Instance.new("UIStroke"); st.Color = STROKE_BRIGHT; st.Transparency = 0.7; st.Parent = panel end
        do local p = Instance.new("UIPadding"); p.PaddingTop = UDim.new(0, 10); p.PaddingBottom = UDim.new(0, 10); p.PaddingLeft = UDim.new(0, 10); p.PaddingRight = UDim.new(0, 10); p.Parent = panel end
        do local l = Instance.new("UIListLayout"); l.SortOrder = Enum.SortOrder.LayoutOrder; l.Padding = UDim.new(0, 10); l.Parent = panel end
        local swRow = Instance.new("Frame")
        swRow.Size = UDim2.new(1, 0, 0, 22); swRow.BackgroundTransparency = 1; swRow.LayoutOrder = 1; swRow.ZIndex = 13; swRow.Parent = panel
        do local l = Instance.new("UIListLayout"); l.FillDirection = Enum.FillDirection.Horizontal; l.Padding = UDim.new(0, 6); l.SortOrder = Enum.SortOrder.LayoutOrder; l.Parent = swRow end
        local grid = Instance.new("Frame")
        grid.Size = UDim2.new(1, 0, 0, 0); grid.AutomaticSize = Enum.AutomaticSize.Y; grid.BackgroundTransparency = 1; grid.LayoutOrder = 2; grid.ZIndex = 13; grid.Parent = panel
        do local g = Instance.new("UIGridLayout"); g.CellSize = UDim2.fromOffset(36, 36); g.CellPadding = UDim2.fromOffset(6, 6); g.SortOrder = Enum.SortOrder.LayoutOrder; g.Parent = grid end
        local bgSel, glyphSel = 0, nil
        local swatches, cells = {}, {}
        for b = 0, #CH.BGS - 1 do
            local btn = Instance.new("TextButton")
            btn.Text = ""; btn.AutoButtonColor = false; btn.Size = UDim2.fromOffset(22, 22); btn.LayoutOrder = b
            btn.BackgroundColor3 = CH.bgColor(b); btn.ZIndex = 14; btn.Parent = swRow
            local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(1, 0); c.Parent = btn
            local st = Instance.new("UIStroke"); st.Color = Color3.new(1, 1, 1); st.Thickness = 2; st.Transparency = 1; st.Parent = btn
            swatches[b] = st
            btn.MouseButton1Click:Connect(function()
                bgSel = b
                if glyphSel then currentIconSeed = CH.pickSeed(glyphSel, bgSel); paintIcon() end
                for k, s2 in pairs(swatches) do s2.Transparency = (k == bgSel) and 0 or 1 end
                for _, t in pairs(cells) do t[1].BackgroundColor3 = CH.bgColor(bgSel) end
            end)
        end
        swatches[0].Transparency = 0
        for g = 0, CH.GLYPHS - 1 do
            local cell = Instance.new("TextButton")
            cell.Text = ""; cell.AutoButtonColor = false; cell.LayoutOrder = g; cell.BackgroundColor3 = CH.bgColor(bgSel); cell.ZIndex = 14; cell.Parent = grid
            local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0.23, 0); c.Parent = cell
            local st = Instance.new("UIStroke"); st.Color = ACCENT_LIME; st.Thickness = 2; st.Transparency = 1; st.Parent = cell
            CH.glyph(cell, g, 15)
            cells[g] = { cell, st }
            cell.MouseButton1Click:Connect(function()
                glyphSel = g
                currentIconSeed = CH.pickSeed(glyphSel, bgSel)
                paintIcon()
                for k, t in pairs(cells) do t[2].Transparency = (k == glyphSel) and 0 or 1 end
            end)
        end
        local open = false
        local function setOpen(on)
            open = on
            panel.Visible = on
            pickBtn.Text = on and "done" or "choose image"
            -- the icon row grows to hold the open panel (the launch form's list reflows under it)
            lmIconWrap.AutomaticSize = on and Enum.AutomaticSize.Y or Enum.AutomaticSize.None
            lmIconWrap.Size = UDim2.new(1, 0, 0, 88)
        end
        pickBtn.MouseButton1Click:Connect(function() setOpen(not open) end)
        lmReroll.MouseButton1Click:Connect(function()
            glyphSel = nil
            for _, t in pairs(cells) do t[2].Transparency = 1 end
        end)
    end
end

local nameBox = makeLaunchField(2, "name", "we're all gonna make it")
local tickerBox = makeLaunchField(3, "ticker", "WAGMI")
local descBox = makeLaunchField(4, "description (optional)", "what's the vibe?", "", { multi = true })

-- In-game tweet: a single lore field that traders see on the coin page.
-- Replaces the old twitter/telegram/website triplet — those URLs never worked
-- inside Roblox anyway, so a free-text lore line carries more signal.
local tweetBox = makeLaunchField(6, "in-game tweet (optional)", "what's the lore? share what this coin is about.", "", { multi = true })
-- 2026-10-21 (user): description + in-game tweet off the form ("link a post" covers it); the fields stay, hidden
if descBox and descBox.Parent then descBox.Parent.Visible = false end
if tweetBox and tweetBox.Parent then tweetBox.Parent.Visible = false end

-- Dev buy section
local lmDevWrap = Instance.new("Frame")
lmDevWrap.Size = UDim2.new(1, 0, 0, 90)
lmDevWrap.BackgroundColor3 = BG_DARK
lmDevWrap.BorderSizePixel = 0
lmDevWrap.LayoutOrder = 9
lmDevWrap.ZIndex = 11
lmDevWrap.Parent = lmBody

local lmDevCorner = Instance.new("UICorner")
lmDevCorner.CornerRadius = UDim.new(0, 12)
lmDevCorner.Parent = lmDevWrap

local lmDevStroke = Instance.new("UIStroke")
lmDevStroke.Color = STROKE_BRIGHT
lmDevStroke.Thickness = 1
lmDevStroke.Transparency = 0.6
lmDevStroke.Parent = lmDevWrap

local lmDevTitle = Instance.new("TextLabel")
lmDevTitle.Size = UDim2.new(1, -28, 0, 16)
lmDevTitle.Position = UDim2.new(0, 14, 0, 12)
lmDevTitle.BackgroundTransparency = 1
lmDevTitle.Text = "buy your coin (optional)"
lmDevTitle.TextColor3 = Color3.fromRGB(255, 255, 255)
lmDevTitle.TextXAlignment = Enum.TextXAlignment.Left
lmDevTitle.Font = Enum.Font.GothamBold
lmDevTitle.TextSize = 13
lmDevTitle.ZIndex = 12
lmDevTitle.Parent = lmDevWrap

local lmDevSub = Instance.new("TextLabel")
lmDevSub.Size = UDim2.new(1, -28, 0, 14)
lmDevSub.Position = UDim2.new(0, 14, 0, 30)
lmDevSub.BackgroundTransparency = 1
lmDevSub.Text = "tip: buying a small amount helps secure your coin"
lmDevSub.TextColor3 = TEXT_FAINT
lmDevSub.TextXAlignment = Enum.TextXAlignment.Left
lmDevSub.Font = Enum.Font.GothamBold
lmDevSub.TextSize = 11
lmDevSub.ZIndex = 12
lmDevSub.Parent = lmDevWrap

local devBuyBox = Instance.new("TextBox")
devBuyBox.Size = UDim2.new(1, -28, 0, 32)
devBuyBox.Position = UDim2.new(0, 14, 0, 50)
devBuyBox.BackgroundColor3 = BG_PANEL
devBuyBox.Text = "0"
devBuyBox.PlaceholderText = "0"
devBuyBox.TextColor3 = Color3.fromRGB(255, 255, 255)
devBuyBox.PlaceholderColor3 = TEXT_FAINT
devBuyBox.Font = Enum.Font.GothamBold
devBuyBox.TextSize = 16
devBuyBox.BorderSizePixel = 0
devBuyBox.ClearTextOnFocus = false
devBuyBox.TextXAlignment = Enum.TextXAlignment.Left
devBuyBox.ZIndex = 12
devBuyBox.Parent = lmDevWrap

local devBuyCorner = Instance.new("UICorner")
devBuyCorner.CornerRadius = UDim.new(0, 8)
devBuyCorner.Parent = devBuyBox

local devBuyPad = Instance.new("UIPadding")
devBuyPad.PaddingLeft = UDim.new(0, 12)
devBuyPad.PaddingRight = UDim.new(0, 64)
devBuyPad.Parent = devBuyBox

local devBuySuffix = Instance.new("TextLabel")
devBuySuffix.Size = UDim2.new(0, 56, 1, 0)
devBuySuffix.Position = UDim2.new(1, -64, 0, 0)
devBuySuffix.BackgroundTransparency = 1
devBuySuffix.Text = "ROL"
devBuySuffix.TextColor3 = ACCENT_LIME
devBuySuffix.Font = Enum.Font.GothamBold
devBuySuffix.TextSize = 13
devBuySuffix.TextXAlignment = Enum.TextXAlignment.Right
devBuySuffix.ZIndex = 13
devBuySuffix.Parent = devBuyBox

-- Footer with fee summary + create button
local lmFooter = Instance.new("Frame")
lmFooter.Size = UDim2.new(1, 0, 0, 78)
lmFooter.Position = UDim2.new(0, 0, 1, -78)
lmFooter.BackgroundColor3 = BG_DARK
lmFooter.BorderSizePixel = 0
lmFooter.ZIndex = 11
lmFooter.Parent = launchModal

local lmFooterCorner = Instance.new("UICorner")
lmFooterCorner.CornerRadius = UDim.new(0, 16)
lmFooterCorner.Parent = lmFooter

local lmFooterMask = Instance.new("Frame")
lmFooterMask.Size = UDim2.new(1, 0, 0, 16)
lmFooterMask.Position = UDim2.new(0, 0, 0, 0)
lmFooterMask.BackgroundColor3 = BG_DARK
lmFooterMask.BorderSizePixel = 0
lmFooterMask.ZIndex = 11
lmFooterMask.Parent = lmFooter

local feeLabel = Instance.new("TextLabel")
feeLabel.Size = UDim2.new(0.55, -20, 1, 0)
feeLabel.Position = UDim2.new(0, 20, 0, 0)
feeLabel.BackgroundTransparency = 1
feeLabel.Text = "launch fee 0.5 ROL  \u{2022}  graduates at $36k MC"
feeLabel.TextColor3 = TEXT_DIM
feeLabel.TextXAlignment = Enum.TextXAlignment.Left
feeLabel.TextYAlignment = Enum.TextYAlignment.Center
feeLabel.Font = Enum.Font.GothamBold
feeLabel.TextSize = 12
feeLabel.TextWrapped = true
feeLabel.ZIndex = 12
feeLabel.Parent = lmFooter

local lmConfirm = Instance.new("TextButton")
lmConfirm.Size = UDim2.new(0.45, -20, 0, 50)
lmConfirm.Position = UDim2.new(0.55, 0, 0.5, -25);

-- ============ BANK UI ============
(function(...)
local GameData = require(ReplicatedStorage:WaitForChild("GameData"))
local BankConfig = GameData.Bank or {
    MaxTxHistory = 20,
    AntiSpamCooldown = 0.5,
    ATMMaxPerTx = 100000,   -- 2026-10-19 (user): was 1,000
    MaxAmount = 1e9,
    AutoCloseRadiusTeller = 15,
    AutoCloseRadiusATM = 8,
}

-- THEME: Marble + Walnut + Brass (warm, classical)
local IVORY         = Color3.fromRGB(244, 238, 224)
local IVORY_BRIGHT  = Color3.fromRGB(250, 246, 236)
local CREAM         = Color3.fromRGB(232, 222, 200)
local CREAM_SOFT    = Color3.fromRGB(238, 230, 212)
local WALNUT        = Color3.fromRGB(58, 38, 24)
local WALNUT_DEEP   = Color3.fromRGB(40, 26, 16)
local WALNUT_SOFT   = Color3.fromRGB(82, 56, 36)
local BRASS         = Color3.fromRGB(172, 128, 62)
local BRASS_GLOW    = Color3.fromRGB(212, 168, 96)
local BRASS_SHADOW  = Color3.fromRGB(124, 88, 38)
local TEXT_DARK     = Color3.fromRGB(46, 30, 20)
local TEXT_DIM      = Color3.fromRGB(108, 88, 64)
local TEXT_FAINT    = Color3.fromRGB(152, 134, 108)
local TEXT_ON_DARK  = Color3.fromRGB(232, 222, 200)
local TEXT_ON_DARK_DIM = Color3.fromRGB(168, 148, 116)
local INPUT_BG      = Color3.fromRGB(252, 248, 238)
local INPUT_STROKE  = Color3.fromRGB(192, 168, 132)
local OK_GREEN      = Color3.fromRGB(72, 100, 56)
local ERR_RED       = Color3.fromRGB(132, 56, 44)

local FONT_TITLE    = Enum.Font.Merriweather
local FONT_HEADING  = Enum.Font.GothamBold
local FONT_BODY     = Enum.Font.GothamBold
local FONT_NUMBER   = Enum.Font.GothamBold
local FONT_BUTTON   = Enum.Font.GothamBold

local SoundService = game:GetService("SoundService")
local ContentProvider = game:GetService("ContentProvider")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")

local SFX = {
    tap = "rbxassetid://9116814596",
    confirm = "rbxassetid://131961136",
    receipt = "rbxassetid://9118819413",
    transfer = "rbxassetid://355068174",
    chime = "rbxassetid://3520833350",
}

local bankSounds = {}
local function makeBankSound(key, vol)
    local s = Instance.new("Sound")
    s.SoundId = SFX[key]
    s.Volume = vol or 0.4
    s.Parent = SoundService
    bankSounds[key] = s
    return s
end
makeBankSound("tap", 0.22)
makeBankSound("confirm", 0.42)
makeBankSound("receipt", 0.38)
makeBankSound("transfer", 0.42)
makeBankSound("chime", 0.5)

local function playBankSfx(key)
    local s = bankSounds[key]
    if s then s:Play() end
end

local function formatMoney(n)
    n = math.floor(tonumber(n) or 0)
    local s = tostring(math.abs(n))
    local out, i = "", 0
    for j = #s, 1, -1 do
        out = s:sub(j, j) .. out
        i = i + 1
        if i % 3 == 0 and j > 1 then out = "," .. out end
    end
    return (n < 0 and "-$" or "$") .. out
end

local function shortDate(epoch)
    local t = os.date("!*t", epoch)
    if not t then return "" end
    return string.format("%02d/%02d %02d:%02d", t.month, t.day, t.hour, t.min)
end

-- ============ GUI SCAFFOLD ============
local bankGui = Instance.new("ScreenGui")
bankGui.Name = "BloxBank"
bankGui.ResetOnSpawn = false
bankGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
bankGui.DisplayOrder = 50
bankGui.Enabled = false
bankGui.IgnoreGuiInset = true
bankGui.Parent = playerGui

local backdrop = Instance.new("TextButton")
backdrop.Size = UDim2.new(1, 0, 1, 0)
backdrop.BackgroundColor3 = Color3.fromRGB(28, 22, 14)
backdrop.BackgroundTransparency = 0.45
backdrop.BorderSizePixel = 0
backdrop.Text = ""
backdrop.AutoButtonColor = false
backdrop.ZIndex = 1
backdrop.Parent = bankGui

local MODAL_W, MODAL_H = 640, 440
local HEADER_H = 64
local NAV_W = 152

local shadow = Instance.new("Frame")
shadow.AnchorPoint = Vector2.new(0.5, 0.5)
shadow.Position = UDim2.new(0.5, 4, 0.5, 8)
shadow.Size = UDim2.new(0, MODAL_W + 8, 0, MODAL_H + 8)
shadow.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
shadow.BackgroundTransparency = 0.7
shadow.BorderSizePixel = 0
shadow.ZIndex = 2
shadow.Parent = bankGui
local shadowCorner = Instance.new("UICorner")
shadowCorner.CornerRadius = UDim.new(0, 8)
shadowCorner.Parent = shadow

local modal = Instance.new("Frame")
modal.Name = "Modal"
modal.AnchorPoint = Vector2.new(0.5, 0.5)
modal.Position = UDim2.new(0.5, 0, 0.5, 0)
modal.Size = UDim2.new(0, MODAL_W, 0, MODAL_H)
modal.BackgroundColor3 = IVORY
modal.BorderSizePixel = 0
modal.ZIndex = 3
modal.ClipsDescendants = true
modal.Parent = bankGui

-- Responsive: the ATM modal is fixed 640x440; scale it (and its shadow) down
-- on small viewports so it never overflows. 1.0 on >=1280x720, shrinks below.
do
	local modalScale = Instance.new("UIScale"); modalScale.Parent = modal
	local shadowScale = Instance.new("UIScale"); shadowScale.Parent = shadow
	local cam = workspace.CurrentCamera
	local function fitBank()
		if not cam then return end
		local vp = cam.ViewportSize
		if vp.X < 2 or vp.Y < 2 then return end
		local s = math.clamp(math.min(vp.X / 1280, vp.Y / 720), 0.5, 1)
		modalScale.Scale = s
		shadowScale.Scale = s
	end
	fitBank()
	if cam then cam:GetPropertyChangedSignal("ViewportSize"):Connect(fitBank) end
	workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
		cam = workspace.CurrentCamera
		fitBank()
		if cam then cam:GetPropertyChangedSignal("ViewportSize"):Connect(fitBank) end
	end)
end

local modalCorner = Instance.new("UICorner")
modalCorner.CornerRadius = UDim.new(0, 6)
modalCorner.Parent = modal
local modalStroke = Instance.new("UIStroke")
modalStroke.Color = WALNUT
modalStroke.Thickness = 1.5
modalStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
modalStroke.Parent = modal

-- Inner brass hairline
local hairline = Instance.new("Frame")
hairline.Size = UDim2.new(1, -10, 1, -10)
hairline.Position = UDim2.new(0, 5, 0, 5)
hairline.BackgroundTransparency = 1
hairline.BorderSizePixel = 0
hairline.ZIndex = 11
hairline.Parent = modal
local hairlineStroke = Instance.new("UIStroke")
hairlineStroke.Color = BRASS
hairlineStroke.Transparency = 0.55
hairlineStroke.Thickness = 0.8
hairlineStroke.Parent = hairline
local hairlineCorner = Instance.new("UICorner")
hairlineCorner.CornerRadius = UDim.new(0, 3)
hairlineCorner.Parent = hairline

-- ============ HEADER (ornate banner) ============
local header = Instance.new("Frame")
header.Name = "Header"
header.Size = UDim2.new(1, 0, 0, HEADER_H)
header.BackgroundColor3 = CREAM_SOFT
header.BorderSizePixel = 0
header.ZIndex = 4
header.Parent = modal

-- Brass top accent line
local headerTopBrass = Instance.new("Frame")
headerTopBrass.Size = UDim2.new(1, -40, 0, 2)
headerTopBrass.Position = UDim2.new(0, 20, 0, 4)
headerTopBrass.BackgroundColor3 = BRASS
headerTopBrass.BorderSizePixel = 0
headerTopBrass.ZIndex = 5
headerTopBrass.Parent = header

-- Walnut bottom divider
local headerDivider = Instance.new("Frame")
headerDivider.Size = UDim2.new(1, 0, 0, 1.5)
headerDivider.Position = UDim2.new(0, 0, 1, -1.5)
headerDivider.BackgroundColor3 = WALNUT
headerDivider.BorderSizePixel = 0
headerDivider.ZIndex = 6
headerDivider.Parent = header

-- Ornament dots + bars
local function makeOrnamentDot(parent, x)
    local d = Instance.new("Frame")
    d.AnchorPoint = Vector2.new(0.5, 0.5)
    d.Position = UDim2.new(0, x, 0.5, 0)
    d.Size = UDim2.new(0, 6, 0, 6)
    d.BackgroundColor3 = BRASS
    d.BorderSizePixel = 0
    d.ZIndex = 6
    d.Parent = parent
    local c = Instance.new("UICorner")
    c.CornerRadius = UDim.new(1, 0)
    c.Parent = d
end
local function makeOrnamentBar(parent, x)
    local b = Instance.new("Frame")
    b.AnchorPoint = Vector2.new(0.5, 0.5)
    b.Position = UDim2.new(0, x, 0.5, 0)
    b.Size = UDim2.new(0, 22, 0, 1)
    b.BackgroundColor3 = BRASS
    b.BorderSizePixel = 0
    b.ZIndex = 6
    b.Parent = parent
end
makeOrnamentDot(header, 28)
makeOrnamentDot(header, MODAL_W - 28)
makeOrnamentBar(header, 50)
makeOrnamentBar(header, MODAL_W - 50)

local title = Instance.new("TextLabel")
title.Name = "Title"
title.Size = UDim2.new(1, -160, 0, 30)
title.Position = UDim2.new(0, 80, 0, 12)
title.BackgroundTransparency = 1
title.Text = "RBX  BANK"
title.Font = FONT_TITLE
title.TextSize = 24
title.TextColor3 = WALNUT_DEEP
title.TextXAlignment = Enum.TextXAlignment.Center
title.ZIndex = 6
title.Parent = header

local subtitle = Instance.new("TextLabel")
subtitle.Name = "Subtitle"
subtitle.Size = UDim2.new(1, -160, 0, 14)
subtitle.Position = UDim2.new(0, 80, 0, 42)
subtitle.BackgroundTransparency = 1
subtitle.Text = "EST.  \u{00B7}  TRUST  \u{00B7}  HONOR"
subtitle.Font = FONT_HEADING
subtitle.TextSize = 9
subtitle.TextColor3 = BRASS_SHADOW
subtitle.TextXAlignment = Enum.TextXAlignment.Center
subtitle.ZIndex = 6
subtitle.Parent = header

local closeBtn = Instance.new("TextButton")
closeBtn.Size = UDim2.new(0, 28, 0, 28)
closeBtn.Position = UDim2.new(1, -42, 0, 18)
closeBtn.BackgroundColor3 = IVORY_BRIGHT
closeBtn.BorderSizePixel = 0
closeBtn.Text = "\u{00D7}"
closeBtn.TextColor3 = WALNUT_DEEP
closeBtn.Font = FONT_HEADING
closeBtn.TextSize = 20
closeBtn.AutoButtonColor = false
closeBtn.ZIndex = 7
closeBtn.Parent = header
local closeCorner = Instance.new("UICorner")
closeCorner.CornerRadius = UDim.new(0, 4)
closeCorner.Parent = closeBtn
local closeStroke = Instance.new("UIStroke")
closeStroke.Color = BRASS
closeStroke.Transparency = 0.4
closeStroke.Thickness = 1
closeStroke.Parent = closeBtn
closeBtn.MouseEnter:Connect(function() closeStroke.Transparency = 0 end)
closeBtn.MouseLeave:Connect(function() closeStroke.Transparency = 0.4 end)

-- ============ LEFT NAV RAIL ============
local navRail = Instance.new("Frame")
navRail.Name = "NavRail"
navRail.Position = UDim2.new(0, 0, 0, HEADER_H)
navRail.Size = UDim2.new(0, NAV_W, 1, -HEADER_H)
navRail.BackgroundColor3 = WALNUT
navRail.BorderSizePixel = 0
navRail.ZIndex = 4
navRail.Parent = modal

local navStripe = Instance.new("Frame")
navStripe.Size = UDim2.new(0, 2, 1, 0)
navStripe.Position = UDim2.new(1, -2, 0, 0)
navStripe.BackgroundColor3 = BRASS
navStripe.BorderSizePixel = 0
navStripe.ZIndex = 5
navStripe.Parent = navRail

local navHeading = Instance.new("TextLabel")
navHeading.Size = UDim2.new(1, -28, 0, 14)
navHeading.Position = UDim2.new(0, 18, 0, 16)
navHeading.BackgroundTransparency = 1
navHeading.Text = "TRANSACTIONS"
navHeading.Font = FONT_HEADING
navHeading.TextSize = 9
navHeading.TextColor3 = BRASS
navHeading.TextXAlignment = Enum.TextXAlignment.Left
navHeading.ZIndex = 6
navHeading.Parent = navRail

local navHeadingBar = Instance.new("Frame")
navHeadingBar.Size = UDim2.new(0, 18, 0, 1)
navHeadingBar.Position = UDim2.new(0, 18, 0, 34)
navHeadingBar.BackgroundColor3 = BRASS
navHeadingBar.BorderSizePixel = 0
navHeadingBar.ZIndex = 6
navHeadingBar.Parent = navRail

local navList = Instance.new("Frame")
navList.Size = UDim2.new(1, 0, 1, -120)
navList.Position = UDim2.new(0, 0, 0, 50)
navList.BackgroundTransparency = 1
navList.ZIndex = 5
navList.Parent = navRail
local navLayout = Instance.new("UIListLayout")
navLayout.SortOrder = Enum.SortOrder.LayoutOrder
navLayout.Padding = UDim.new(0, 4)
navLayout.Parent = navList

local navFoot = Instance.new("TextLabel")
navFoot.Size = UDim2.new(1, -28, 0, 14)
navFoot.AnchorPoint = Vector2.new(0, 1)
navFoot.Position = UDim2.new(0, 18, 1, -22)
navFoot.BackgroundTransparency = 1
navFoot.Text = "MEMBER VAULT"
navFoot.Font = FONT_HEADING
navFoot.TextSize = 9
navFoot.TextColor3 = BRASS_SHADOW
navFoot.TextXAlignment = Enum.TextXAlignment.Left
navFoot.ZIndex = 6
navFoot.Parent = navRail

local navFootSub = Instance.new("TextLabel")
navFootSub.Size = UDim2.new(1, -28, 0, 12)
navFootSub.AnchorPoint = Vector2.new(0, 1)
navFootSub.Position = UDim2.new(0, 18, 1, -40)
navFootSub.BackgroundTransparency = 1
navFootSub.Text = "Insured. Encrypted."
navFootSub.Font = FONT_BODY
navFootSub.TextSize = 9
navFootSub.TextColor3 = TEXT_ON_DARK_DIM
navFootSub.TextXAlignment = Enum.TextXAlignment.Left
navFootSub.ZIndex = 6
navFootSub.Parent = navRail

-- ============ RIGHT CONTENT ============
local content = Instance.new("Frame")
content.Name = "Content"
content.Position = UDim2.new(0, NAV_W, 0, HEADER_H)
content.Size = UDim2.new(1, -NAV_W, 1, -HEADER_H)
content.BackgroundColor3 = IVORY
content.BorderSizePixel = 0
content.ZIndex = 4
content.Parent = modal

-- ============ BALANCE CARD ============
local balanceCard = Instance.new("Frame")
balanceCard.Size = UDim2.new(1, -32, 0, 78)
balanceCard.Position = UDim2.new(0, 16, 0, 14)
balanceCard.BackgroundColor3 = IVORY_BRIGHT
balanceCard.BorderSizePixel = 0
balanceCard.ZIndex = 5
balanceCard.Parent = content
local bcCorner = Instance.new("UICorner")
bcCorner.CornerRadius = UDim.new(0, 4)
bcCorner.Parent = balanceCard
local bcStroke = Instance.new("UIStroke")
bcStroke.Color = INPUT_STROKE
bcStroke.Thickness = 1
bcStroke.Parent = balanceCard

local bcAccent = Instance.new("Frame")
bcAccent.Size = UDim2.new(1, -24, 0, 1)
bcAccent.Position = UDim2.new(0, 12, 0, 26)
bcAccent.BackgroundColor3 = BRASS
bcAccent.BackgroundTransparency = 0.4
bcAccent.BorderSizePixel = 0
bcAccent.ZIndex = 6
bcAccent.Parent = balanceCard

local walletLbl = Instance.new("TextLabel")
walletLbl.Size = UDim2.new(0.5, -14, 0, 16)
walletLbl.Position = UDim2.new(0, 14, 0, 8)
walletLbl.BackgroundTransparency = 1
walletLbl.Text = "WALLET"
walletLbl.Font = FONT_HEADING
walletLbl.TextSize = 10
walletLbl.TextColor3 = TEXT_DIM
walletLbl.TextXAlignment = Enum.TextXAlignment.Left
walletLbl.ZIndex = 6
walletLbl.Parent = balanceCard

local walletVal = Instance.new("TextLabel")
walletVal.Size = UDim2.new(0.5, -14, 0, 38)
walletVal.Position = UDim2.new(0, 14, 0, 32)
walletVal.BackgroundTransparency = 1
walletVal.Text = "$0"
walletVal.Font = FONT_NUMBER
walletVal.TextSize = 24
walletVal.TextColor3 = WALNUT_DEEP
walletVal.TextXAlignment = Enum.TextXAlignment.Left
walletVal.ZIndex = 6
walletVal.Parent = balanceCard

local bcDivider = Instance.new("Frame")
bcDivider.Size = UDim2.new(0, 1, 0, 54)
bcDivider.Position = UDim2.new(0.5, 0, 0, 12)
bcDivider.BackgroundColor3 = BRASS_SHADOW
bcDivider.BackgroundTransparency = 0.3
bcDivider.BorderSizePixel = 0
bcDivider.ZIndex = 6
bcDivider.Parent = balanceCard

local bcDiamond = Instance.new("Frame")
bcDiamond.AnchorPoint = Vector2.new(0.5, 0.5)
bcDiamond.Position = UDim2.new(0.5, 0, 0, 39)
bcDiamond.Size = UDim2.new(0, 6, 0, 6)
bcDiamond.BackgroundColor3 = BRASS
bcDiamond.BorderSizePixel = 0
bcDiamond.Rotation = 45
bcDiamond.ZIndex = 7
bcDiamond.Parent = balanceCard

local savingsLbl = Instance.new("TextLabel")
savingsLbl.Size = UDim2.new(0.5, -14, 0, 16)
savingsLbl.Position = UDim2.new(0.5, 14, 0, 8)
savingsLbl.BackgroundTransparency = 1
savingsLbl.Text = "SAVINGS  \u{00B7} VAULT"
savingsLbl.Font = FONT_HEADING
savingsLbl.TextSize = 10
savingsLbl.TextColor3 = BRASS_SHADOW
savingsLbl.TextXAlignment = Enum.TextXAlignment.Left
savingsLbl.ZIndex = 6
savingsLbl.Parent = balanceCard

local savingsVal = Instance.new("TextLabel")
savingsVal.Size = UDim2.new(0.5, -14, 0, 38)
savingsVal.Position = UDim2.new(0.5, 14, 0, 32)
savingsVal.BackgroundTransparency = 1
savingsVal.Text = "$0"
savingsVal.Font = FONT_NUMBER
savingsVal.TextSize = 24
savingsVal.TextColor3 = BRASS_SHADOW
savingsVal.TextXAlignment = Enum.TextXAlignment.Left
savingsVal.ZIndex = 6
savingsVal.Parent = balanceCard

-- ============ BODY ============
local body = Instance.new("Frame")
body.Size = UDim2.new(1, -32, 1, -110)
body.Position = UDim2.new(0, 16, 0, 100)
body.BackgroundTransparency = 1
body.ZIndex = 5
body.Parent = content

-- ============ TABS ============
local navButtons = {}
local tabPanels = {}
local activeTab = "DEPOSIT"

local function loadHistory() end -- forward decl

local function setActiveTab(name)
    activeTab = name
    for tname, btn in pairs(navButtons) do
        local active = (tname == name)
        btn.indicator.Visible = active
        btn.bg.BackgroundTransparency = active and 0 or 1
        btn.label.TextColor3 = active and BRASS_GLOW or TEXT_ON_DARK
        btn.icon.TextColor3 = active and BRASS_GLOW or BRASS
    end
    for pname, panel in pairs(tabPanels) do
        panel.Visible = (pname == name)
    end
    if name == "HISTORY" then loadHistory() end
end

local function makeNavButton(name, icon, label, order)
    local wrapper = Instance.new("TextButton")
    wrapper.Name = "Nav_" .. name
    wrapper.LayoutOrder = order
    wrapper.Size = UDim2.new(1, 0, 0, 44)
    wrapper.BackgroundTransparency = 1
    wrapper.Text = ""
    wrapper.AutoButtonColor = false
    wrapper.ZIndex = 6
    wrapper.Parent = navList

    local bg = Instance.new("Frame")
    bg.Size = UDim2.new(1, -8, 1, -2)
    bg.Position = UDim2.new(0, 4, 0, 1)
    bg.BackgroundColor3 = WALNUT_DEEP
    bg.BackgroundTransparency = 1
    bg.BorderSizePixel = 0
    bg.ZIndex = 6
    bg.Parent = wrapper
    local bgCorner = Instance.new("UICorner")
    bgCorner.CornerRadius = UDim.new(0, 3)
    bgCorner.Parent = bg

    local indicator = Instance.new("Frame")
    indicator.Size = UDim2.new(0, 3, 0, 24)
    indicator.AnchorPoint = Vector2.new(0, 0.5)
    indicator.Position = UDim2.new(0, 0, 0.5, 0)
    indicator.BackgroundColor3 = BRASS
    indicator.BorderSizePixel = 0
    indicator.Visible = false
    indicator.ZIndex = 7
    indicator.Parent = wrapper

    local iconLbl = Instance.new("Frame")
    iconLbl.Size = UDim2.new(0, 4, 0, 4)
    iconLbl.AnchorPoint = Vector2.new(0, 0.5)
    iconLbl.Position = UDim2.new(0, 22, 0.5, 0)
    iconLbl.BackgroundColor3 = BRASS
    iconLbl.BorderSizePixel = 0
    iconLbl.Rotation = 45
    iconLbl.ZIndex = 7
    iconLbl.Parent = wrapper
    -- store color on a stub label-like proxy
    local proxy = { TextColor3 = BRASS }
    setmetatable(proxy, { __newindex = function(_, k, v) if k == "TextColor3" then iconLbl.BackgroundColor3 = v end end })

    local lblText = Instance.new("TextLabel")
    lblText.Size = UDim2.new(1, -42, 1, 0)
    lblText.Position = UDim2.new(0, 36, 0, 0)
    lblText.BackgroundTransparency = 1
    lblText.Text = label
    lblText.Font = FONT_HEADING
    lblText.TextSize = 12
    lblText.TextColor3 = TEXT_ON_DARK
    lblText.TextXAlignment = Enum.TextXAlignment.Left
    lblText.ZIndex = 7
    lblText.Parent = wrapper

    navButtons[name] = { wrapper = wrapper, bg = bg, indicator = indicator, label = lblText, icon = proxy }

    wrapper.MouseEnter:Connect(function()
        if activeTab ~= name then bg.BackgroundTransparency = 0.85 end
    end)
    wrapper.MouseLeave:Connect(function()
        if activeTab ~= name then bg.BackgroundTransparency = 1 end
    end)
    wrapper.MouseButton1Click:Connect(function()
        playBankSfx("tap")
        setActiveTab(name)
    end)
end

makeNavButton("DEPOSIT",  "+",  "Deposit",    1)
makeNavButton("WITHDRAW", "-",  "Withdraw",   2)
makeNavButton("SEND",     ">",  "Send Money", 3)
makeNavButton("HISTORY",  "=",  "Ledger",     4)

-- ============ PANEL HELPERS ============
local function makePanel(name)
    local p = Instance.new("Frame")
    p.Name = "Panel_" .. name
    p.Size = UDim2.new(1, 0, 1, 0)
    p.BackgroundTransparency = 1
    p.Visible = false
    p.ZIndex = 5
    p.Parent = body
    tabPanels[name] = p
    return p
end

local function makeSectionLabel(parent, text, y)
    local l = Instance.new("TextLabel")
    l.Size = UDim2.new(1, 0, 0, 14)
    l.Position = UDim2.new(0, 0, 0, y)
    l.BackgroundTransparency = 1
    l.Text = text
    l.Font = FONT_HEADING
    l.TextSize = 9
    l.TextColor3 = BRASS_SHADOW
    l.TextXAlignment = Enum.TextXAlignment.Left
    l.ZIndex = 6
    l.Parent = parent
end

local function makeInput(parent, placeholder, y, h)
    local box = Instance.new("TextBox")
    box.Size = UDim2.new(1, 0, 0, h or 38)
    box.Position = UDim2.new(0, 0, 0, y)
    box.BackgroundColor3 = INPUT_BG
    box.BorderSizePixel = 0
    box.Text = ""
    box.PlaceholderText = placeholder
    box.PlaceholderColor3 = TEXT_FAINT
    box.Font = FONT_NUMBER
    box.TextSize = 16
    box.TextColor3 = WALNUT_DEEP
    box.TextXAlignment = Enum.TextXAlignment.Left
    box.ClearTextOnFocus = false
    box.ZIndex = 6
    box.Parent = parent
    local c = Instance.new("UICorner")
    c.CornerRadius = UDim.new(0, 3)
    c.Parent = box
    local st = Instance.new("UIStroke")
    st.Color = INPUT_STROKE
    st.Thickness = 1
    st.Parent = box
    local pad = Instance.new("UIPadding")
    pad.PaddingLeft = UDim.new(0, 14)
    pad.PaddingRight = UDim.new(0, 14)
    pad.Parent = box
    box.Focused:Connect(function() st.Color = BRASS; st.Thickness = 1.5 end)
    box.FocusLost:Connect(function() st.Color = INPUT_STROKE; st.Thickness = 1 end)
    return box
end

local function makeChip(parent, label, x, y, w)
    local chip = Instance.new("TextButton")
    chip.Size = UDim2.new(0, w, 0, 26)
    chip.Position = UDim2.new(0, x, 0, y)
    chip.BackgroundColor3 = CREAM_SOFT
    chip.BorderSizePixel = 0
    chip.Text = label
    chip.Font = FONT_HEADING
    chip.TextSize = 10
    chip.TextColor3 = WALNUT_DEEP
    chip.AutoButtonColor = false
    chip.ZIndex = 6
    chip.Parent = parent
    local c = Instance.new("UICorner")
    c.CornerRadius = UDim.new(0, 3)
    c.Parent = chip
    local st = Instance.new("UIStroke")
    st.Color = BRASS
    st.Transparency = 0.5
    st.Thickness = 1
    st.Parent = chip
    chip.MouseEnter:Connect(function() chip.BackgroundColor3 = IVORY_BRIGHT; st.Transparency = 0.2 end)
    chip.MouseLeave:Connect(function() chip.BackgroundColor3 = CREAM_SOFT; st.Transparency = 0.5 end)
    return chip
end

local function makePrimaryButton(parent, text, y)
    local btn = Instance.new("TextButton")
    btn.Size = UDim2.new(1, 0, 0, 42)
    btn.Position = UDim2.new(0, 0, 0, y)
    btn.BackgroundColor3 = WALNUT_DEEP
    btn.BorderSizePixel = 0
    btn.Text = text
    btn.Font = FONT_BUTTON
    btn.TextSize = 13
    btn.TextColor3 = BRASS_GLOW
    btn.AutoButtonColor = false
    btn.ZIndex = 6
    btn.Parent = parent
    local c = Instance.new("UICorner")
    c.CornerRadius = UDim.new(0, 3)
    c.Parent = btn
    local st = Instance.new("UIStroke")
    st.Color = BRASS
    st.Thickness = 1
    st.Parent = btn
    btn.MouseEnter:Connect(function() btn.BackgroundColor3 = WALNUT end)
    btn.MouseLeave:Connect(function() btn.BackgroundColor3 = WALNUT_DEEP end)
    return btn
end

local function makeHeading(parent, text, sub)
    local h = Instance.new("TextLabel")
    h.Size = UDim2.new(1, 0, 0, 22)
    h.BackgroundTransparency = 1
    h.Text = text
    h.Font = FONT_TITLE
    h.TextSize = 18
    h.TextColor3 = WALNUT_DEEP
    h.TextXAlignment = Enum.TextXAlignment.Left
    h.ZIndex = 6
    h.Parent = parent
    local s = Instance.new("TextLabel")
    s.Size = UDim2.new(1, 0, 0, 14)
    s.Position = UDim2.new(0, 0, 0, 22)
    s.BackgroundTransparency = 1
    s.Text = sub
    s.Font = FONT_BODY
    s.TextSize = 11
    s.TextColor3 = TEXT_DIM
    s.TextXAlignment = Enum.TextXAlignment.Left
    s.ZIndex = 6
    s.Parent = parent
end

-- ============ DEPOSIT PANEL ============
local depPanel = makePanel("DEPOSIT")
makeHeading(depPanel, "Deposit to Vault", "Move funds from your wallet into your savings vault.")
makeSectionLabel(depPanel, "AMOUNT", 52)
local depInput = makeInput(depPanel, "0", 68)
local depChip1 = makeChip(depPanel, "$100",    0, 116, 64)
local depChip2 = makeChip(depPanel, "$1,000", 70, 116, 64)
local depChip3 = makeChip(depPanel, "$10K",  140, 116, 64)
local depChipMax = makeChip(depPanel, "MAX", 210, 116, 64)
local depLimit = Instance.new("TextLabel")
depLimit.Size = UDim2.new(1, 0, 0, 14)
depLimit.Position = UDim2.new(0, 0, 0, 150)
depLimit.BackgroundTransparency = 1
depLimit.Text = ""
depLimit.Font = FONT_BODY
depLimit.TextSize = 10
depLimit.TextColor3 = TEXT_FAINT
depLimit.TextXAlignment = Enum.TextXAlignment.Left
depLimit.ZIndex = 6
depLimit.Parent = depPanel
local depConfirm = makePrimaryButton(depPanel, "CONFIRM DEPOSIT", 180)

depChip1.MouseButton1Click:Connect(function() playBankSfx("tap"); depInput.Text = "100" end)
depChip2.MouseButton1Click:Connect(function() playBankSfx("tap"); depInput.Text = "1000" end)
depChip3.MouseButton1Click:Connect(function() playBankSfx("tap"); depInput.Text = "10000" end)
depChipMax.MouseButton1Click:Connect(function()
    playBankSfx("tap")
    if bankMode == "ATM" then
        depInput.Text = tostring(math.min(math.floor(playerMoney or 0), BankConfig.ATMMaxPerTx))
    else
        depInput.Text = tostring(math.floor(playerMoney or 0))
    end
end)

-- ============ WITHDRAW PANEL ============
local wPanel = makePanel("WITHDRAW")
makeHeading(wPanel, "Withdraw from Vault", "Move funds from your savings vault back to your wallet.")
makeSectionLabel(wPanel, "AMOUNT", 52)
local wInput = makeInput(wPanel, "0", 68)
local wChip1 = makeChip(wPanel, "$100",    0, 116, 64)
local wChip2 = makeChip(wPanel, "$1,000", 70, 116, 64)
local wChip3 = makeChip(wPanel, "$10K",  140, 116, 64)
local wChipMax = makeChip(wPanel, "MAX", 210, 116, 64)
local wLimit = Instance.new("TextLabel")
wLimit.Size = UDim2.new(1, 0, 0, 14)
wLimit.Position = UDim2.new(0, 0, 0, 150)
wLimit.BackgroundTransparency = 1
wLimit.Text = ""
wLimit.Font = FONT_BODY
wLimit.TextSize = 10
wLimit.TextColor3 = TEXT_FAINT
wLimit.TextXAlignment = Enum.TextXAlignment.Left
wLimit.ZIndex = 6
wLimit.Parent = wPanel
local wConfirm = makePrimaryButton(wPanel, "CONFIRM WITHDRAWAL", 180)

wChip1.MouseButton1Click:Connect(function() playBankSfx("tap"); wInput.Text = "100" end)
wChip2.MouseButton1Click:Connect(function() playBankSfx("tap"); wInput.Text = "1000" end)
wChip3.MouseButton1Click:Connect(function() playBankSfx("tap"); wInput.Text = "10000" end)
wChipMax.MouseButton1Click:Connect(function()
    playBankSfx("tap")
    if bankMode == "ATM" then
        wInput.Text = tostring(math.min(math.floor(playerSavings or 0), BankConfig.ATMMaxPerTx))
    else
        wInput.Text = tostring(math.floor(playerSavings or 0))
    end
end)

-- ============ SEND PANEL ============
local sPanel = makePanel("SEND")
makeHeading(sPanel, "Send Money", "Transfer wallet funds to another player who is online.")
makeSectionLabel(sPanel, "RECIPIENT  \u{00B7} EXACT USERNAME", 52)
local sRecip = makeInput(sPanel, "Username", 68, 38)
sRecip.Font = FONT_BODY
sRecip.TextSize = 14
makeSectionLabel(sPanel, "AMOUNT", 118)
local sAmount = makeInput(sPanel, "0", 134, 38)
local sConfirm = makePrimaryButton(sPanel, "REVIEW & SEND", 184)

-- ============ HISTORY PANEL ============
local hPanel = makePanel("HISTORY")
makeHeading(hPanel, "Account Ledger", "Last 20 transactions on this account.")
local hList = Instance.new("ScrollingFrame")
hList.Size = UDim2.new(1, 0, 1, -50)
hList.Position = UDim2.new(0, 0, 0, 50)
hList.BackgroundColor3 = IVORY_BRIGHT
hList.BorderSizePixel = 0
hList.ScrollBarThickness = 4
hList.ScrollBarImageColor3 = BRASS_SHADOW
hList.CanvasSize = UDim2.new(0, 0, 0, 0)
hList.AutomaticCanvasSize = Enum.AutomaticSize.Y
hList.ZIndex = 6
hList.Parent = hPanel
local hListCorner = Instance.new("UICorner")
hListCorner.CornerRadius = UDim.new(0, 3)
hListCorner.Parent = hList
local hListStroke = Instance.new("UIStroke")
hListStroke.Color = INPUT_STROKE
hListStroke.Thickness = 1
hListStroke.Parent = hList
local hLayout = Instance.new("UIListLayout")
hLayout.SortOrder = Enum.SortOrder.LayoutOrder
hLayout.Padding = UDim.new(0, 1)
hLayout.Parent = hList
local hPad = Instance.new("UIPadding")
hPad.PaddingTop = UDim.new(0, 4)
hPad.PaddingBottom = UDim.new(0, 4)
hPad.PaddingLeft = UDim.new(0, 4)
hPad.PaddingRight = UDim.new(0, 4)
hPad.Parent = hList

local function clearList()
    for _, c in ipairs(hList:GetChildren()) do
        if c:IsA("Frame") or c:IsA("TextLabel") then c:Destroy() end
    end
end

loadHistory = function()
    clearList()
    local empty = Instance.new("TextLabel")
    empty.Size = UDim2.new(1, 0, 0, 30)
    empty.BackgroundTransparency = 1
    empty.Text = "Loading\u{2026}"
    empty.Font = FONT_BODY
    empty.TextSize = 11
    empty.TextColor3 = TEXT_FAINT
    empty.ZIndex = 7
    empty.Parent = hList
    task.spawn(function()
        local ok, history = pcall(function()
            return GameEvents.GetBankHistory:InvokeServer()
        end)
        clearList()
        if not ok or not history or #history == 0 then
            local none = Instance.new("TextLabel")
            none.Size = UDim2.new(1, 0, 0, 30)
            none.BackgroundTransparency = 1
            none.Text = "No transactions yet."
            none.Font = FONT_BODY
            none.TextSize = 11
            none.TextColor3 = TEXT_FAINT
            none.ZIndex = 7
            none.Parent = hList
            return
        end
        for i, entry in ipairs(history) do
            local row = Instance.new("Frame")
            row.Size = UDim2.new(1, -8, 0, 36)
            row.BackgroundColor3 = (i % 2 == 0) and IVORY or IVORY_BRIGHT
            row.BorderSizePixel = 0
            row.LayoutOrder = i
            row.ZIndex = 7
            row.Parent = hList
            local acc = Instance.new("Frame")
            acc.Size = UDim2.new(0, 3, 1, -8)
            acc.Position = UDim2.new(0, 0, 0, 4)
            acc.BorderSizePixel = 0
            acc.ZIndex = 8
            acc.Parent = row
            local k = entry.k or "d"
            local label, amountColor
            if k == "d" then
                label = "Deposit"; amountColor = BRASS_SHADOW; acc.BackgroundColor3 = BRASS
            elseif k == "w" then
                label = "Withdraw"; amountColor = WALNUT_DEEP; acc.BackgroundColor3 = WALNUT_SOFT
            elseif k == "s" then
                label = "Sent \u{2192} " .. (entry.p or "?"); amountColor = ERR_RED; acc.BackgroundColor3 = ERR_RED
            elseif k == "r" then
                label = "From " .. (entry.p or "?"); amountColor = OK_GREEN; acc.BackgroundColor3 = OK_GREEN
            else
                label = "Transaction"; amountColor = WALNUT_DEEP; acc.BackgroundColor3 = BRASS
            end
            local typ = Instance.new("TextLabel")
            typ.Size = UDim2.new(0.55, -14, 0, 16)
            typ.Position = UDim2.new(0, 14, 0, 4)
            typ.BackgroundTransparency = 1
            typ.Text = label
            typ.Font = FONT_HEADING
            typ.TextSize = 12
            typ.TextColor3 = WALNUT_DEEP
            typ.TextXAlignment = Enum.TextXAlignment.Left
            typ.ZIndex = 8
            typ.Parent = row
            local date = Instance.new("TextLabel")
            date.Size = UDim2.new(0.55, -14, 0, 12)
            date.Position = UDim2.new(0, 14, 0, 20)
            date.BackgroundTransparency = 1
            date.Text = shortDate(entry.t or 0)
            date.Font = FONT_BODY
            date.TextSize = 10
            date.TextColor3 = TEXT_FAINT
            date.TextXAlignment = Enum.TextXAlignment.Left
            date.ZIndex = 8
            date.Parent = row
            local amt = Instance.new("TextLabel")
            amt.Size = UDim2.new(0.45, -10, 0, 16)
            amt.Position = UDim2.new(0.55, 0, 0, 4)
            amt.BackgroundTransparency = 1
            local prefix = (k == "s" and "-") or (k == "r" and "+") or ""
            amt.Text = prefix .. formatMoney(entry.a or 0)
            amt.Font = FONT_NUMBER
            amt.TextSize = 14
            amt.TextColor3 = amountColor
            amt.TextXAlignment = Enum.TextXAlignment.Right
            amt.ZIndex = 8
            amt.Parent = row
            local bal = Instance.new("TextLabel")
            bal.Size = UDim2.new(0.45, -10, 0, 12)
            bal.Position = UDim2.new(0.55, 0, 0, 20)
            bal.BackgroundTransparency = 1
            bal.Text = "bal " .. formatMoney(entry.b or 0)
            bal.Font = FONT_BODY
            bal.TextSize = 10
            bal.TextColor3 = TEXT_FAINT
            bal.TextXAlignment = Enum.TextXAlignment.Right
            bal.ZIndex = 8
            bal.Parent = row
        end
    end)
end

-- ============ RECEIPT SLIDE-IN ============
local receipt = Instance.new("Frame")
receipt.Size = UDim2.new(0, 340, 0, 72)
receipt.AnchorPoint = Vector2.new(0.5, 0)
receipt.Position = UDim2.new(0.5, 0, 0, -80)
receipt.BackgroundColor3 = IVORY_BRIGHT
receipt.BorderSizePixel = 0
receipt.ZIndex = 15
receipt.Parent = bankGui
local rCorner = Instance.new("UICorner")
rCorner.CornerRadius = UDim.new(0, 4)
rCorner.Parent = receipt
local rStroke = Instance.new("UIStroke")
rStroke.Color = WALNUT
rStroke.Thickness = 1.5
rStroke.Parent = receipt
local rAcc = Instance.new("Frame")
rAcc.Size = UDim2.new(0, 4, 1, 0)
rAcc.BackgroundColor3 = BRASS
rAcc.BorderSizePixel = 0
rAcc.ZIndex = 16
rAcc.Parent = receipt
local rTitle = Instance.new("TextLabel")
rTitle.Size = UDim2.new(1, -28, 0, 22)
rTitle.Position = UDim2.new(0, 18, 0, 10)
rTitle.BackgroundTransparency = 1
rTitle.Text = "Receipt"
rTitle.Font = FONT_TITLE
rTitle.TextSize = 14
rTitle.TextColor3 = WALNUT_DEEP
rTitle.TextXAlignment = Enum.TextXAlignment.Left
rTitle.ZIndex = 16
rTitle.Parent = receipt
local rDetail = Instance.new("TextLabel")
rDetail.Size = UDim2.new(1, -28, 0, 30)
rDetail.Position = UDim2.new(0, 18, 0, 32)
rDetail.BackgroundTransparency = 1
rDetail.Text = ""
rDetail.Font = FONT_BODY
rDetail.TextSize = 12
rDetail.TextColor3 = TEXT_DIM
rDetail.TextXAlignment = Enum.TextXAlignment.Left
rDetail.TextWrapped = true
rDetail.ZIndex = 16
rDetail.Parent = receipt

local receiptToken = 0
local function showReceipt(title_, detail_)
    receiptToken = receiptToken + 1
    local myToken = receiptToken
    rTitle.Text = title_
    rDetail.Text = detail_
    playBankSfx("receipt")
    receipt:TweenPosition(UDim2.new(0.5, 0, 0, 20), Enum.EasingDirection.Out, Enum.EasingStyle.Quart, 0.35, true)
    task.delay(2.6, function()
        if myToken == receiptToken then
            receipt:TweenPosition(UDim2.new(0.5, 0, 0, -80), Enum.EasingDirection.In, Enum.EasingStyle.Quart, 0.3, true)
        end
    end)
end

-- ============ refreshBankUI ============
refreshBankUI = function()
    walletVal.Text = formatMoney(playerDollars)
    savingsVal.Text = formatMoney(playerSavings)
    if bankMode == "ATM" then
        depLimit.Text = "ATM per-transaction limit: $" .. formatMoney(BankConfig.ATMMaxPerTx)
        wLimit.Text = "ATM per-transaction limit: $" .. formatMoney(BankConfig.ATMMaxPerTx)
    else
        depLimit.Text = "Available in wallet: $" .. formatMoney(playerDollars)
        wLimit.Text = "Available in vault: $" .. formatMoney(playerSavings)
    end
end

-- ============ OPEN / CLOSE ============
local function applyMode(mode)
    bankMode = mode
    if mode == "ATM" then
        navButtons.SEND.wrapper.Visible = false
        if activeTab == "SEND" then setActiveTab("DEPOSIT") end
        title.Text = "RBX  ATM"
        subtitle.Text = "SELF SERVICE  \u{00B7}  24 / 7"
    else
        navButtons.SEND.wrapper.Visible = true
        title.Text = "RBX  BANK"
        subtitle.Text = "EST.  \u{00B7}  TRUST  \u{00B7}  HONOR"
    end
end

local function closeBankUI()
    if not bankUIOpen then return end
    bankUIOpen = false
    bankGui.Enabled = false
end

local function openBankUI(mode, interactPart)
    if bankUIOpen then return end
    bankUIOpen = true
    bankInteractPart = interactPart
    applyMode(mode)
    setActiveTab("DEPOSIT")
    depInput.Text = ""
    wInput.Text = ""
    sRecip.Text = ""
    sAmount.Text = ""
    refreshBankUI()
    bankGui.Enabled = true
    modal.Size = UDim2.new(0, MODAL_W, 0, MODAL_H - 12)
    modal.BackgroundTransparency = 0.4
    TweenService:Create(modal, TweenInfo.new(0.25, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), {
        Size = UDim2.new(0, MODAL_W, 0, MODAL_H),
        BackgroundTransparency = 0,
    }):Play()
    playBankSfx("chime")
    local radius = (mode == "ATM") and BankConfig.AutoCloseRadiusATM or BankConfig.AutoCloseRadiusTeller
    task.spawn(function()
        while bankUIOpen do
            task.wait(0.25)
            if not bankUIOpen or not bankInteractPart or not bankInteractPart.Parent then break end
            local char = player.Character
            local hrp = char and char:FindFirstChild("HumanoidRootPart")
            if hrp and (hrp.Position - bankInteractPart.Position).Magnitude > radius then
                closeBankUI()
                break
            end
        end
    end)
end

closeBtn.MouseButton1Click:Connect(function()
    playBankSfx("tap")
    closeBankUI()
end)

backdrop.MouseButton1Click:Connect(function()
    closeBankUI()
end)

UserInputService.InputBegan:Connect(function(input, gp)
    if gp then return end
    if input.KeyCode == Enum.KeyCode.Escape and bankUIOpen then
        closeBankUI()
    end
end)

-- ============ TRANSACTION HANDLERS ============
local function validateClient(raw, maxLocal, mode)
    local a = tonumber(raw)
    if not a then return nil, "Enter a valid amount" end
    if a ~= a then return nil, "Invalid amount" end
    a = math.floor(a)
    if a <= 0 then return nil, "Amount must be greater than zero" end
    if a > BankConfig.MaxAmount then return nil, "Amount too large" end
    if mode == "ATM" and a > BankConfig.ATMMaxPerTx then
        return nil, "Exceeds ATM per-transaction limit"
    end
    if a > maxLocal then return nil, "Insufficient funds" end
    return a, nil
end

depConfirm.MouseButton1Click:Connect(function()
    local a, err = validateClient(depInput.Text, math.floor(playerDollars or 0), bankMode)
    if not a then
        showReceipt("Deposit Failed", err or "Invalid amount")
        return
    end
    playBankSfx("confirm")
    GameEvents.BankDeposit:FireServer(a)
    showReceipt("Deposit Confirmed", formatMoney(a) .. "  \u{2192}  Savings Vault")
    depInput.Text = ""
end)

wConfirm.MouseButton1Click:Connect(function()
    local a, err = validateClient(wInput.Text, math.floor(playerSavings or 0), bankMode)
    if not a then
        showReceipt("Withdrawal Failed", err or "Invalid amount")
        return
    end
    playBankSfx("confirm")
    GameEvents.BankWithdraw:FireServer(a)
    showReceipt("Withdrawal Confirmed", formatMoney(a) .. "  \u{2192}  Wallet")
    wInput.Text = ""
end)

sConfirm.MouseButton1Click:Connect(function()
    local recipient = (sRecip.Text or ""):gsub("^%s+", ""):gsub("%s+$", "")
    if recipient == "" then
        showReceipt("Transfer Failed", "Please enter a recipient username.")
        return
    end
    if recipient:lower() == (player.Name or ""):lower() then
        showReceipt("Transfer Failed", "You can't send money to yourself.")
        return
    end
    local a, err = validateClient(sAmount.Text, math.floor(playerDollars or 0), "FULL")
    if not a then
        showReceipt("Transfer Failed", err or "Invalid amount")
        return
    end
    playBankSfx("transfer")
    GameEvents.BankTransfer:FireServer(recipient, a)
    showReceipt("Transfer Sent", formatMoney(a) .. "  \u{2192}  @" .. recipient)
    sAmount.Text = ""
end)

-- numeric-only validation on amount inputs
local function numericOnly(box)
    box:GetPropertyChangedSignal("Text"):Connect(function()
        local clean = (box.Text or ""):gsub("[^%d]", "")
        if clean ~= box.Text then box.Text = clean end
    end)
end
numericOnly(depInput)
numericOnly(wInput)
numericOnly(sAmount)

-- ============ connectBankPrompt ============
connectBankPrompt = function(prompt, interactPart, mode)
    -- bind each prompt once: the startup scan and DescendantAdded both reach it
    local bound = _G.RBXfunBoundPrompts or {}; _G.RBXfunBoundPrompts = bound   -- strong keys: a weak table drops Instance keys and the prompt gets bound twice
    if bound[prompt] then return end
    bound[prompt] = true
    prompt.Triggered:Connect(function(plr)
        if plr ~= player then return end
        if bankUIOpen then return end
        openBankUI(mode, interactPart)
    end)
end

task.spawn(function()
    local assets = {}
    for _, s in pairs(bankSounds) do table.insert(assets, s) end
    pcall(function() ContentProvider:PreloadAsync(assets) end)
end)

setActiveTab("DEPOSIT")
end)() -- end BANK UI scope

lmConfirm.BackgroundColor3 = ACCENT_LIME
lmConfirm.Text = "create coin"
lmConfirm.TextColor3 = Color3.fromRGB(8, 14, 10)
lmConfirm.Font = Enum.Font.GothamBold
lmConfirm.TextSize = 16
lmConfirm.BorderSizePixel = 0
lmConfirm.AutoButtonColor = false
lmConfirm.ZIndex = 12
lmConfirm.Parent = lmFooter

local lmCfmCorner = Instance.new("UICorner")
lmCfmCorner.CornerRadius = UDim.new(0, 12)
lmCfmCorner.Parent = lmConfirm

local function closeLaunch()
    launchModal.Visible = false
    launchScrim.Visible = false
end

lmClose.MouseButton1Click:Connect(closeLaunch)
lmBack.MouseButton1Click:Connect(closeLaunch)

launchBtn.MouseButton1Click:Connect(function()
    launchScrim.Visible = true
    launchModal.Visible = true
end)

lmConfirm.MouseButton1Click:Connect(function()
    local ticker = string.upper(tickerBox.Text or "")
    local name = nameBox.Text or ""
    local devBuy = tonumber(devBuyBox.Text) or 0
    -- no launch filters: any ticker / name goes through (the server fills blanks and keeps tickers unique internally)
    GameEvents.LaunchCoin:FireServer(name, ticker, devBuy, currentIconSeed, tweetBox.Text)   -- 2026-10-22: the server takes (name, ticker); these were swapped
    closeLaunch()
    tickerBox.Text = ""
    nameBox.Text = ""
    descBox.Text = ""
    devBuyBox.Text = "0"
    currentIconSeed = math.random(1, 2^31 - 1)
end)
end)() -- end launch modal scope

-- ============ HUD UPDATE ============
local function updateHUD()
    hudChips.moneyLabel.Text = formatCompact(playerMoney)
    hudChips.pointsLabel.Text = formatCompact(playerDollars)
    hudChips.jobLabel.Text = playerJob or "Newcomer"
    if balValue then balValue.Text = formatSol(playerMoney) end
end

-- ============ AGE TICKER ============
task.spawn(function()
    while true do
        task.wait(1)
        if termGui.Enabled then
            for symbol, entry in pairs(cardsBySymbol) do
                local snap = marketData[symbol]
                if snap and snap.launchedAt then
                    entry.card.Age.Text = formatAge(snap.launchedAt)
                end
            end
        end
    end
end)

-- ============ SERVER EVENT HANDLERS ============
GameEvents.UpdateStats.OnClientEvent:Connect(function(money, points, job, dollars)
    playerMoney = money
    playerPoints = points
    playerJob = job
    if dollars ~= nil then playerDollars = dollars end
    updateHUD()
    if bankUIOpen then refreshBankUI() end
end)

GameEvents.RolPriceUpdate.OnClientEvent:Connect(function(p)
    rolUsdPrice = p
    updateHUD()
    -- Force the home-grid cards and the open trade modal to redraw with the
    -- new $ rate. Chart Y-axis labels read rolUsdPrice on every redraw, so
    -- they pick up the new rate on the next MarketUpdate tick automatically.
    if termGui and termGui.Enabled and refreshAllCards then
        pcall(refreshAllCards)
    end
    if selectedSymbol and marketData and marketData[selectedSymbol] and tradeModal and tradeModal.Visible and refreshTradeModal then
        pcall(refreshTradeModal, marketData[selectedSymbol])
    end
    for _, cb in ipairs(rolPriceListeners) do
        pcall(cb, p)
    end
end)

GameEvents.UpdateBank.OnClientEvent:Connect(function(savings)
    playerSavings = savings or 0
    if bankUIOpen then refreshBankUI() end
end)

-- ============ ROYALTY UPDATE HANDLER ============
-- Server fires this for two cases:
--   "prompt"  — player just hit Claim; open the Robux T-shirt purchase prompt
--   "claimed" — purchase succeeded; refresh the panel to show new "OWNED" state
local MarketplaceService = game:GetService("MarketplaceService")
GameEvents.RoyaltyUpdate.OnClientEvent:Connect(function(kind, payload)
    if (kind == "prompt" or kind == "marketPrompt") and payload and payload.assetId and payload.assetId ~= 0 then
        -- Open the Robux purchase prompt for the listed shirt. The seller
        -- receives Roblox's marketplace proceeds; the server credits ROL to
        -- the buyer once PromptPurchaseFinished confirms.
        pcall(function()
            MarketplaceService:PromptPurchase(player, payload.assetId)
        end)
    elseif kind == "claimed" or kind == "marketBought" then
        if terminalTabs and terminalTabs.active == "royalties" and termPanels.refreshRoyalties then
            termPanels.refreshRoyalties()
        end
    end
end)

GameEvents.Notification.OnClientEvent:Connect(function(text, color, subtitle)
    showNotification(text, color, subtitle)
end)

GameEvents.MarketUpdate.OnClientEvent:Connect(function(snapshot)
    marketData = snapshot
    if termGui.Enabled then refreshAllCards() end
    if selectedSymbol and marketData[selectedSymbol] and tradeModal.Visible then
        refreshTradeModal(marketData[selectedSymbol])
        drawChart(marketData[selectedSymbol].priceHistory)
    end
    if termGui.Enabled and terminalTabs and terminalTabs.active == "portfolio" and termPanels.refreshPortfolio then
        termPanels.refreshPortfolio()
    end
end)

GameEvents.LaunchedCoin.OnClientEvent:Connect(function(payload)
    if payload and payload.snapshot then
        marketData[payload.snapshot.symbol] = payload.snapshot
        if termGui.Enabled then
            placeCard(payload.snapshot.symbol, payload.snapshot)
            pushActivity("launch", {symbol = payload.snapshot.symbol, launcherName = payload.snapshot.launcherName})
        end
        showNotification("$" .. payload.snapshot.symbol .. " just launched by " .. (payload.snapshot.launcherName or "?"), SOL_GRAD_TEAL)
    end
end)

GameEvents.TradeOccurred.OnClientEvent:Connect(function(payload)
    if payload and payload.snapshot then
        marketData[payload.symbol] = payload.snapshot
        if termGui.Enabled then
            placeCard(payload.symbol, payload.snapshot)
            pulseCard(payload.symbol, payload.side)
            pushActivity("trade", {
                symbol = payload.symbol,
                side = payload.side,
                sol = payload.sol,
                who = payload.who,
                bot = payload.bot,
            })
        end
        if selectedSymbol == payload.symbol and tradeModal.Visible then
            refreshTradeModal(payload.snapshot)
            if chartView.tradeFx then
                local mine = payload.who == player.Name and not payload.bot
                task.delay(0.06, function() chartView.tradeFx(payload.side, payload.sol, mine) end)  -- after the coalesced redraw
            end
        end
        if not payload.bot and payload.uid and payload.uid > 0 then
            tradeUI.peopleTrades = tradeUI.peopleTrades or {}
            local list = tradeUI.peopleTrades[payload.symbol] or {}
            tradeUI.peopleTrades[payload.symbol] = list
            table.insert(list, { t = payload.t or os.time(), side = payload.side, uid = payload.uid, sol = payload.sol })
            if #list > 300 then table.remove(list, 1) end
        end
        if payload.who == player.Name and not payload.bot then
            tradeUI.myTrades = tradeUI.myTrades or {}
            local mine = tradeUI.myTrades[payload.symbol] or {}
            tradeUI.myTrades[payload.symbol] = mine
            table.insert(mine, { t = payload.t or os.time(), side = payload.side, sol = payload.sol })
            if #mine > 200 then table.remove(mine, 1) end
            if selectedSymbol == payload.symbol and chartView.redraw then chartView.redraw() end
            local solFlow = (payload.side == "buy") and -(payload.sol or 0) or (payload.sol or 0)
            table.insert(termPanels.history, 1, {
                symbol = payload.symbol,
                side = payload.side,
                tokens = payload.tokens,
                sol = payload.sol,
                solFlow = solFlow,
                t = payload.t or os.time(),
            })
            if #termPanels.history > 50 then
                table.remove(termPanels.history)
            end
            if terminalTabs and terminalTabs.active == "history" and termPanels.refreshHistory then
                termPanels.refreshHistory()
            end
            if terminalTabs and terminalTabs.active == "portfolio" and termPanels.refreshPortfolio then
                if termPanels.refreshPortfolioStats then termPanels.refreshPortfolioStats() end
                termPanels.refreshPortfolio()
            end
        end
    end
end)

GameEvents.Graduated.OnClientEvent:Connect(function(payload)
    if payload and payload.snapshot then
        marketData[payload.symbol] = payload.snapshot
        if termGui.Enabled then
            placeCard(payload.symbol, payload.snapshot)
            pushActivity("graduate", {symbol = payload.symbol})
        end
        showNotification("$" .. payload.symbol .. " graduated to LP", SOL_GRAD_MAGENTA)
    end
end)

GameEvents.TweetMentionedCoin.OnClientEvent:Connect(function(payload)
    if payload and payload.symbol then
        trendingMap[payload.symbol] = os.time() + 60
        local entry = cardsBySymbol[payload.symbol]
        local head = entry and entry.card:FindFirstChild("Head"); local fl = head and head:FindFirstChild("Flame"); if fl then fl.Text = "TRENDING" end
    end
end)

GameEvents.DayNightSync.OnClientEvent:Connect(function(clockTime)
    -- ClockTime + all lighting/effects replicate automatically from the server's
    -- grey-hour cycle. Setting ClockTime here would snap against the smooth server
    -- interpolation (a small backward jump every sync), so we intentionally no-op.
end)

-- ============ PROXIMITY PROMPT HANDLERS ============
local function connectPCPrompt(prompt, station)
    -- bind each prompt once: the startup scan and DescendantAdded both reach it
    local bound = _G.RBXfunBoundPrompts or {}; _G.RBXfunBoundPrompts = bound   -- strong keys: a weak table drops Instance keys and the prompt gets bound twice
    if bound[prompt] then return end
    bound[prompt] = true
    prompt.Triggered:Connect(function(triggerPlayer)
        if triggerPlayer ~= player then return end
        if isSeatedAtPC then
            isSeatedAtPC = false
            currentStationId = nil
            closeTerminal()
            isTradingOpen = false
            GameEvents.LeavePC:FireServer()
            showNotification("Left PC", TEXT_DIM)
        else
            isSeatedAtPC = true
            _G.RBXfunPCSeatedAt = os.clock() -- grace window: the seating teleport itself fires Running
            currentStationId = tonumber(station.Name:match("%d+"))
            GameEvents.SitAtPC:FireServer(currentStationId)
            task.wait(0.4)
            openTerminal()
            isTradingOpen = true
-- (2026-10-21) no toast on opening: the PC shows the terminal itself
--showNotification("Trench County Terminal", SOL_GRAD_TEAL)
            -- Refresh market data on open
            task.spawn(function()
                local mkt = GameEvents.GetMarketData:InvokeServer()
                if mkt then
                    marketData = mkt
                    refreshAllCards()
                end
            end)
            updateHUD()
        end
    end)
end

local function connectHousePrompt(prompt, buyPoint)
    -- bind each prompt once: the startup scan and DescendantAdded both reach it
    local bound = _G.RBXfunBoundPrompts or {}; _G.RBXfunBoundPrompts = bound   -- strong keys: a weak table drops Instance keys and the prompt gets bound twice
    if bound[prompt] then return end
    bound[prompt] = true
    local houseId = buyPoint:GetAttribute("HouseId")
    prompt.Triggered:Connect(function(triggerPlayer)
        if triggerPlayer ~= player then return end
        GameEvents.BuyHouse:FireServer(houseId)
    end)
end


-- ============ GREYS CLOTHING UI ============
-- Real classic clothing (ClothingCatalog). Each mannequin shows one look; the card sells the jacket and trousers
-- separately or together, lets owners wear them again, and takes off what you have on (one piece, the whole look, or
-- everything: back to your own clothes).
-- 2026-10-19 restyle (user: the dark rounded panel read as generic, and worn pieces couldn't be taken off): a tailor's
-- order card on heavy stock, the same printed family as the gunsmith and the garage: the look on a printed plate,
-- ink rules, dotted leaders to the prices, ink-link actions and one stamped button.
;(function(...)
    local Catalog = require(ReplicatedStorage:WaitForChild("ClothingCatalog"))
    local ClothingAction = GameEvents:WaitForChild("ClothingAction")
    local RunService = game:GetService("RunService")
    local STOCK = Color3.fromRGB(226, 218, 200)
    local STOCK_DK = Color3.fromRGB(206, 196, 174)
    local PLATE = Color3.fromRGB(214, 206, 188)
    local INK = Color3.fromRGB(38, 32, 28)
    local INK_SOFT = Color3.fromRGB(104, 94, 82)
    local RED = Color3.fromRGB(132, 36, 28)
    local F_HEAD = Font.fromEnum(Enum.Font.Antique)
    local F_BODY = Font.fromEnum(Enum.Font.Garamond)
    local F_ITAL = Font.new("rbxasset://fonts/families/Guru.json", Enum.FontWeight.Regular, Enum.FontStyle.Italic)
    local F_BODY_B = Font.new("rbxasset://fonts/families/Merriweather.json", Enum.FontWeight.Bold)

    local function money(n)
        local str = tostring(math.floor(n or 0)):reverse():gsub("(%d%d%d)", "%1,"):reverse()
        return "$" .. str:gsub("^,", "")
    end
    local function new(class, props, parent)
        local o = Instance.new(class)
        for k, v in pairs(props) do o[k] = v end
        o.Parent = parent
        return o
    end
    local function label(parent, text, font, size, color, pos, sz, xa)
        return new("TextLabel", { BackgroundTransparency = 1, Text = text, FontFace = font, TextSize = size, TextColor3 = color,
            Position = pos, Size = sz, TextXAlignment = xa or Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd }, parent)
    end
    local function rule(parent, y, alpha)
        return new("Frame", { BackgroundColor3 = INK, BorderSizePixel = 0, Position = UDim2.fromOffset(0, y), Size = UDim2.new(1, 0, 0, 1), BackgroundTransparency = alpha or 0.3 }, parent)
    end
    -- an ink link: underlines and reddens on hover
    local function link(parent, text, pos, size, xa)
        local b = new("TextButton", { AutoButtonColor = false, BackgroundTransparency = 1, Text = text, FontFace = F_HEAD, TextSize = 14, TextColor3 = INK,
            Position = pos, Size = size, TextXAlignment = xa or Enum.TextXAlignment.Right }, parent)
        local u = new("Frame", { BackgroundColor3 = RED, BorderSizePixel = 0, AnchorPoint = Vector2.new(xa == Enum.TextXAlignment.Left and 0 or 1, 0),
            Position = UDim2.new(xa == Enum.TextXAlignment.Left and 0 or 1, 0, 1, -1), Size = UDim2.new(0, 0, 0, 1) }, b)
        b.MouseEnter:Connect(function() if b.Active then b.TextColor3 = RED; u.Size = UDim2.new(0, b.TextBounds.X, 0, 1) end end)
        b.MouseLeave:Connect(function() b.TextColor3 = b.Active and INK or INK_SOFT; u.Size = UDim2.new(0, 0, 0, 1) end)
        return b
    end

    local gui = new("ScreenGui", { Name = "GreysPurchase", ResetOnSpawn = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
        DisplayOrder = 50, Enabled = false, IgnoreGuiInset = true }, playerGui)
    new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.6, BorderSizePixel = 0, Active = false }, gui)   -- clicks pass through
    local card = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(760, 450),
        BackgroundColor3 = STOCK, BorderSizePixel = 0 }, gui)
    new("UIGradient", { Rotation = 90, Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, STOCK), ColorSequenceKeypoint.new(0.75, STOCK), ColorSequenceKeypoint.new(1, STOCK_DK) }) }, card)
    for i, inset in ipairs({ 8, 11 }) do
        local f = new("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(inset, inset), Size = UDim2.new(1, -inset * 2, 1, -inset * 2) }, card)
        new("UIStroke", { Color = INK, Thickness = i == 1 and 1.4 or 0.7, Transparency = 0.1 }, f)
    end
    local scale = new("UIScale", {}, card)
    local function rescale()
        local vp = workspace.CurrentCamera.ViewportSize
        scale.Scale = math.clamp(math.min(vp.X / 880, vp.Y / 560), 0.55, 1.2)
    end
    rescale()
    workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(rescale)

    -- left: the look on a printed plate (live, turning)
    local plate = new("Frame", { Position = UDim2.fromOffset(26, 26), Size = UDim2.fromOffset(276, 398), BackgroundColor3 = PLATE, BorderSizePixel = 0 }, card)
    new("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(196, 190, 176)) }, plate)
    new("UIStroke", { Color = INK, Thickness = 1, Transparency = 0.15 }, plate)
    local view = new("ViewportFrame", { Position = UDim2.fromOffset(6, 6), Size = UDim2.new(1, -12, 1, -40), BackgroundTransparency = 1,
        Ambient = Color3.fromRGB(150, 146, 140), LightColor = Color3.fromRGB(255, 236, 210), LightDirection = Vector3.new(-0.6, -1, -0.8) }, plate)
    local wm = new("WorldModel", {}, view)
    local vcam = new("Camera", { FieldOfView = 30 }, view)
    view.CurrentCamera = vcam
    new("Frame", { BackgroundColor3 = INK, BorderSizePixel = 0, Position = UDim2.new(0, 14, 1, -32), Size = UDim2.new(1, -28, 0, 1), BackgroundTransparency = 0.4 }, plate)
    local plateCap = label(plate, "", F_ITAL, 14, INK_SOFT, UDim2.new(0, 14, 1, -28), UDim2.new(1, -28, 0, 20), Enum.TextXAlignment.Center)

    -- right: the order card
    local col = new("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(326, 26), Size = UDim2.new(1, -352, 1, -52) }, card)
    label(col, "GREYS", F_HEAD, 22, INK, UDim2.fromOffset(0, 0), UDim2.new(1, -40, 0, 24))
    label(col, "Tailors and outfitters", F_ITAL, 14, INK_SOFT, UDim2.fromOffset(0, 24), UDim2.new(1, -40, 0, 18))
    local closeBtn = new("TextButton", { Name = "CloseX", Text = "\u{00D7}", FontFace = F_BODY, TextSize = 30, TextColor3 = INK, BackgroundTransparency = 1, AutoButtonColor = false,
        AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 4, 0, -6), Size = UDim2.fromOffset(30, 30) }, col)
    closeBtn.MouseEnter:Connect(function() closeBtn.TextColor3 = RED end)
    closeBtn.MouseLeave:Connect(function() closeBtn.TextColor3 = INK end)
    rule(col, 50)
    local lookName = label(col, "", F_BODY_B, 24, INK, UDim2.fromOffset(0, 58), UDim2.new(1, 0, 0, 32))

    local rows = {}
    for i, kind in ipairs({ "shirt", "pants" }) do
        local y = 100 + (i - 1) * 62
        label(col, kind == "shirt" and "Jacket" or "Trousers", F_ITAL, 14, INK_SOFT, UDim2.fromOffset(0, y), UDim2.fromOffset(120, 16))
        local nameLbl = label(col, "", F_BODY, 19, INK, UDim2.fromOffset(0, y + 18), UDim2.new(0, 0, 0, 22))
        nameLbl.AutomaticSize = Enum.AutomaticSize.X; nameLbl.TextTruncate = Enum.TextTruncate.None
        nameLbl.BackgroundTransparency = 0; nameLbl.BackgroundColor3 = STOCK; nameLbl.BorderSizePixel = 0; nameLbl.ZIndex = 2   -- covers the leader dots
        new("UIPadding", { PaddingRight = UDim.new(0, 6) }, nameLbl)
        -- dotted leader from the name to the price
        local lead = new("TextLabel", { BackgroundTransparency = 1, Text = string.rep(".", 80), FontFace = F_BODY, TextSize = 16, TextColor3 = INK_SOFT,
            Position = UDim2.fromOffset(0, y + 20), Size = UDim2.new(1, -170, 0, 22), TextXAlignment = Enum.TextXAlignment.Right, TextTruncate = Enum.TextTruncate.None, ClipsDescendants = true }, col)
        lead.ZIndex = 0
        local priceLbl = label(col, "", F_BODY_B, 15, INK, UDim2.new(1, -168, 0, y + 20), UDim2.fromOffset(78, 20), Enum.TextXAlignment.Right)
        local btn = link(col, "", UDim2.new(1, -84, 0, y + 20), UDim2.fromOffset(84, 20))
        rule(col, y + 50, 0.75)
        rows[kind] = { name = nameLbl, lead = lead, price = priceLbl, btn = btn }
    end
    label(col, "The full look", F_ITAL, 14, INK_SOFT, UDim2.fromOffset(0, 232), UDim2.fromOffset(160, 18))
    local wasLbl = label(col, "", F_BODY, 15, INK_SOFT, UDim2.new(1, -190, 0, 232), UDim2.fromOffset(100, 18), Enum.TextXAlignment.Right)
    local strike = new("Frame", { BackgroundColor3 = INK_SOFT, BorderSizePixel = 0, AnchorPoint = Vector2.new(1, 0.5), Size = UDim2.new(0, 0, 0, 1) }, wasLbl)
    local nowLbl = label(col, "", F_BODY_B, 18, RED, UDim2.new(1, -84, 0, 230), UDim2.fromOffset(84, 22), Enum.TextXAlignment.Right)
    -- the one stamped button
    local lookBtn = new("TextButton", { AutoButtonColor = false, BackgroundTransparency = 1, Text = "", FontFace = F_HEAD, TextSize = 19, TextColor3 = RED,
        Position = UDim2.fromOffset(0, 262), Size = UDim2.new(1, 0, 0, 46) }, col)
    local lookStroke = new("UIStroke", { Color = RED, Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, lookBtn)
    local lookInner = new("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(4, 4), Size = UDim2.new(1, -8, 1, -8) }, lookBtn)
    local lookInnerStroke = new("UIStroke", { Color = RED, Thickness = 0.8, Transparency = 0.35 }, lookInner)
    lookBtn.MouseEnter:Connect(function() lookStroke.Thickness = 3 end)
    lookBtn.MouseLeave:Connect(function() lookStroke.Thickness = 2 end)
    local status = label(col, "", F_ITAL, 15, INK_SOFT, UDim2.fromOffset(0, 318), UDim2.new(1, 0, 0, 18))
    rule(col, 346, 0.5)
    local balance = label(col, "", F_BODY, 15, INK_SOFT, UDim2.new(0, 0, 1, -22), UDim2.new(0.4, 0, 0, 18))
    local ownBtn = link(col, "Wear my own clothes", UDim2.new(1, -170, 1, -22), UDim2.fromOffset(170, 18))
    local accBtn = link(col, "Accessories", UDim2.new(1, -300, 1, -22), UDim2.fromOffset(110, 18))

    local current, currentPart, state, busy = nil, nil, nil, false
    local figure, spin = nil, 0

    local function setStatus(text, bad) status.Text = text or ""; status.TextColor3 = bad and RED or INK_SOFT end
    local function setLink(b, text, active)
        b.Text = text; b.Active = active; b.TextColor3 = active and INK or INK_SOFT
    end
    local function setLook(text, color)
        lookBtn.Text = text; lookBtn.TextColor3 = color; lookStroke.Color = color; lookInnerStroke.Color = color
    end
    local function render()
        if not current then return end
        local owned = (state and state.owned) or {}
        local wearing = { shirt = state and state.shirt, pants = state and state.pants }
        local dollars = state and state.dollars
        lookName.Text = current.name
        plateCap.Text = current.name
        for kind, row in pairs(rows) do
            local item = Catalog.GetItem(kind == "shirt" and current.shirt or current.pants)
            row.name.Text = item.name
            if wearing[kind] == item.id then
                row.price.Text = "On"; setLink(row.btn, "Take off", true)
            elseif owned[item.id] then
                row.price.Text = "Owned"; setLink(row.btn, "Wear", true)
            else
                row.price.Text = money(item.price); setLink(row.btn, "Buy", true)
            end
        end
        local s, p = Catalog.GetItem(current.shirt), Catalog.GetItem(current.pants)
        local full = (owned[s.id] and 0 or s.price) + (owned[p.id] and 0 or p.price)
        local price = Catalog.LookPrice(current, owned)
        if price < full then
            wasLbl.Text = money(full)
            strike.Position = UDim2.new(1, 0, 0.5, 0)
            strike.Size = UDim2.new(0, wasLbl.TextBounds.X + 2, 0, 1)
            strike.Visible = true
        else wasLbl.Text = ""; strike.Visible = false end
        local allWorn = wearing.shirt == s.id and wearing.pants == p.id
        if allWorn then
            nowLbl.Text = "On"; setLook("TAKE OFF THE LOOK", INK)
        elseif price == 0 then
            nowLbl.Text = "Owned"; setLook("WEAR THE LOOK", RED)
        else
            nowLbl.Text = money(price); setLook("BUY THE LOOK   " .. money(price), RED)
        end
        local anyOn = wearing.shirt ~= nil or wearing.pants ~= nil
        setLink(ownBtn, "Wear my own clothes", anyOn)
        balance.Text = dollars and ("Wallet  " .. money(dollars)) or ""
    end

    local function run(action, arg)
        if busy then return end
        busy = true
        setStatus("One moment…")
        local ok, res = pcall(function() return ClothingAction:InvokeServer(action, arg) end)
        busy = false
        if ok and type(res) == "table" then
            if res.state then state = res.state end
            setStatus(res.msg or "", not res.ok)
        else
            setStatus("Couldn't reach the shop. Try again.", true)
        end
        render()
    end

    for kind, row in pairs(rows) do
        row.btn.MouseButton1Click:Connect(function()
            if not current then return end
            local id = kind == "shirt" and current.shirt or current.pants
            local wearing = state and (kind == "shirt" and state.shirt or state.pants)
            if wearing == id then run("remove", kind)                                   -- take this piece off
            else run(state and state.owned and state.owned[id] and "wear" or "buy", id) end
        end)
    end
    lookBtn.MouseButton1Click:Connect(function()
        if not current then return end
        local wearingAll = state and state.shirt == current.shirt and state.pants == current.pants
        if wearingAll then run("remove", "all"); return end                               -- take the whole look off
        run(Catalog.LookPrice(current, state and state.owned) == 0 and "wear" or "buy", current.id)
    end)
    ownBtn.MouseButton1Click:Connect(function() if ownBtn.Active then run("remove", "all") end end)

    local spinConn
    local function closeUI()
        gui.Enabled = false
        current, currentPart = nil, nil
        if spinConn then spinConn:Disconnect(); spinConn = nil end
        if figure then figure:Destroy(); figure = nil end
    end
    local function openFor(look, part)
        current, currentPart = look, part
        setStatus("")
        if figure then figure:Destroy(); figure = nil end
        local src = part.Parent and part.Parent:FindFirstChild("Figure")
        if src then
            figure = src:Clone()
            for _, d in ipairs(figure:GetDescendants()) do
                if d:IsA("Script") or d:IsA("LocalScript") then d:Destroy() elseif d:IsA("BasePart") then d.Anchored = true end
            end
            local root = figure:FindFirstChild("HumanoidRootPart")
            figure.PrimaryPart = root or figure.PrimaryPart
            figure:PivotTo(CFrame.new(0, 0, 0))
            figure.Parent = wm
            local _, size = figure:GetBoundingBox()
            vcam.CFrame = CFrame.lookAt(Vector3.new(0, -0.1, -size.Y * 2.7), Vector3.new(0, -0.35, 0))
        end
        spin = math.pi
        if spinConn then spinConn:Disconnect() end
        spinConn = RunService.RenderStepped:Connect(function(dt)
            if figure then figure:PivotTo(CFrame.Angles(0, math.pi + 0.35, 0)) end   -- still, a little turned (user: no spinning)
            local char = player.Character
            local hrp = char and char:FindFirstChild("HumanoidRootPart")
            if currentPart and hrp and (hrp.Position - currentPart.Position).Magnitude > 14 then closeUI() end
        end)
        render()
        gui.Enabled = true
        task.spawn(function()
            local ok, res = pcall(function() return ClothingAction:InvokeServer("state") end)
            if ok and type(res) == "table" and res.state and current == look then state = res.state; render() end
        end)
    end

    closeBtn.MouseButton1Click:Connect(closeUI)
    -- accessories (chains, cases) are put on and taken off here at Greys
    accBtn.MouseButton1Click:Connect(function()
        closeUI()
        if _G.TCWardrobe then task.delay(0.15, _G.TCWardrobe) end
    end)
    game:GetService("UserInputService").InputBegan:Connect(function(input)
        if gui.Enabled and input.KeyCode == Enum.KeyCode.Escape then closeUI() end
    end)

    connectClothingPrompt = function(prompt, interactPart)
        -- bind each prompt once: the startup scan and DescendantAdded both reach it
        local bound = _G.RBXfunBoundPrompts or {}; _G.RBXfunBoundPrompts = bound   -- strong keys: a weak table drops Instance keys and the prompt gets bound twice
        if bound[prompt] then return end
        bound[prompt] = true
        prompt.Triggered:Connect(function()
            local look = Catalog.GetLook(interactPart:GetAttribute("LookId") or "")
            if look then openFor(look, interactPart) end
        end)
    end
end)()

local function setupAllPromptHandlers()
    local world = game.Workspace:FindFirstChild("World")
    if not world then return end

    local cafe = world:FindFirstChild("InternetCafe")
    if cafe then
        local pcs = cafe:FindFirstChild("PCStations")
        if pcs then
            for _, station in pcs:GetChildren() do
                local interactPoint = station:FindFirstChild("InteractPoint")
                if interactPoint then
                    local prompt = interactPoint:FindFirstChildOfClass("ProximityPrompt")
                    if prompt then connectPCPrompt(prompt, station) end
                end
            end
        end
    end

    local houses = world:FindFirstChild("Houses")
    if houses then
        for _, house in houses:GetChildren() do
            local buyPoint = house:FindFirstChild("BuyPoint")
            if buyPoint then
                local prompt = buyPoint:FindFirstChildOfClass("ProximityPrompt")
                if prompt then connectHousePrompt(prompt, buyPoint) end
            end
            -- house PCs (2026-10-20): the owner's own station
            local hpcs = house:FindFirstChild("PCStations")
            if hpcs then
                for _, station in hpcs:GetChildren() do
                    local ip = station:FindFirstChild("InteractPoint")
                    local pr = ip and ip:FindFirstChildOfClass("ProximityPrompt")
                    if pr then connectPCPrompt(pr, station) end
                end
            end
        end
    end


    -- Bank teller
    local bank = world:FindFirstChild("Bank")
    if bank then
        local teller = bank:FindFirstChild("TellerInteract")
        if teller then
            local prompt = teller:FindFirstChildOfClass("ProximityPrompt")
            if prompt then connectBankPrompt(prompt, teller, "FULL") end
        end
    end

    -- ATMs
    local atms = world:FindFirstChild("ATMs")
    if atms then
        for _, atm in atms:GetChildren() do
            local screen = atm:FindFirstChild("Screen")
            if screen then
                local prompt = screen:FindFirstChildOfClass("ProximityPrompt")
                if prompt then connectBankPrompt(prompt, screen, "ATM") end
            end
        end
    end

    -- GREYS clothing mannequins
    local greys = world:FindFirstChild("Greys")
    if greys then
        local mans = greys:FindFirstChild("Mannequins")
        if mans then
            for _, mannequin in mans:GetChildren() do
                local ip = mannequin:FindFirstChild("InteractPart")
                if ip then
                    local prompt = ip:FindFirstChildOfClass("ProximityPrompt")
                    if prompt then connectClothingPrompt(prompt, ip) end
                end
            end
        end
    end
end

local worldFolder = game.Workspace:FindFirstChild("World")
if worldFolder then
    worldFolder.DescendantAdded:Connect(function(descendant)
        if descendant:IsA("ProximityPrompt") then
            local parent = descendant.Parent
            if parent then
                local stationParent = parent.Parent
                if stationParent and stationParent.Parent and stationParent.Parent.Name == "PCStations" then
                    connectPCPrompt(descendant, stationParent)
                elseif parent.Name == "BuyPoint" then
                    connectHousePrompt(descendant, parent)
                elseif parent.Name == "TellerInteract" then
                    connectBankPrompt(descendant, parent, "FULL")
                elseif parent:GetAttribute("Type") == "ATM" then
                    connectBankPrompt(descendant, parent, "ATM")
                elseif parent.Name == "InteractPart" and parent:GetAttribute("LookId") then
                    connectClothingPrompt(descendant, parent)
                end
            end
        end
    end)
end

-- ============ AUTO-LEAVE PC ============
local function onCharacterAdded(character)
    local humanoid = character:WaitForChild("Humanoid", 10)
    if not humanoid then return end
    humanoid.StateChanged:Connect(function(_, newState)
        if isSeatedAtPC and (os.clock() - (_G.RBXfunPCSeatedAt or 0)) > 1.5
            and (newState == Enum.HumanoidStateType.Jumping or newState == Enum.HumanoidStateType.Running) then
            isSeatedAtPC = false
            currentStationId = nil
            closeTerminal()
            isTradingOpen = false
            GameEvents.LeavePC:FireServer()
            showNotification("Left PC", TEXT_DIM)
        end
    end)
end

if player.Character then
    task.spawn(onCharacterAdded, player.Character)
end
player.CharacterAdded:Connect(function(character)
    task.spawn(onCharacterAdded, character)
end)

-- ============ KEYBOARD SHORTCUTS ============
UserInputService.InputBegan:Connect(function(input, gameProcessed)
    if gameProcessed then return end
    if input.KeyCode == Enum.KeyCode.Escape and isTradingOpen then
        if launchModal.Visible then
            launchModal.Visible = false
        elseif tradeModal.Visible then
            tradeModal.Visible = false
        else
            closeTerminal()
            isTradingOpen = false
        end
    end
end)

-- ============ INITIALIZE ============
task.spawn(function()
    task.wait(5)
    setupAllPromptHandlers()
    updateHUD()
end)

print("RBXfun client (Pulse) loaded!")
-- TradeToasts (2026-10-20): clicking a "someone bought" card opens that coin here when the terminal is up
_G.bloxfunOpenCoin = function(sym)
    local s = marketData[sym]
    if not s then return end
    selectedSymbol = sym
    openTradeModal(s)
end
