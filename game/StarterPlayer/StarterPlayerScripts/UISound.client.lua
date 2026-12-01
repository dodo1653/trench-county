-- ============ UI SOUND SYSTEM ============
-- Minimal, satisfying click on every UI button, plus buy/sell trade cues.
-- Fully defensive: if a SoundId fails to load it simply stays silent (no errors).
-- Swap the IDs below for any sounds you own.

local Players = game:GetService("Players")
local SoundService = game:GetService("SoundService")
local Debris = game:GetService("Debris")

local plr = Players.LocalPlayer
local pg = plr:WaitForChild("PlayerGui")

-- ===== Sound IDs (verified to load in this experience) =====
-- Probed via ContentProvider:PreloadAsync — all three returned IsLoaded=true.
-- Picked for vibe: realistic snappy click, soft notification bell on buys,
-- crisp cash ka-ching on sells.
local CLICK_ID = "rbxassetid://6324790483"  -- 0.14s — crisp real UI click
local BUY_ID   = "rbxassetid://131323304"   -- same ka-ching as sell; also fires on coin launch
local SELL_ID  = "rbxassetid://131323304"   -- 0.65s — cash register ka-ching

local CLICK_VOL = 0.30
local TRADE_VOL = 0.55

-- ===== sound factory =====
local function makeSound(id, vol)
    local s = Instance.new("Sound")
    s.SoundId = id
    s.Volume = vol
    s.RollOffMode = Enum.RollOffMode.Inverse
    s.Parent = SoundService
    return s
end

local clickTemplate = makeSound(CLICK_ID, CLICK_VOL)
local buyTemplate   = makeSound(BUY_ID, TRADE_VOL)
local sellTemplate  = makeSound(SELL_ID, TRADE_VOL)

-- Play a one-shot clone so rapid triggers overlap cleanly and never cut out.
local function playOneShot(template, pitchJitter)
    if not template then return end
    local c = template:Clone()
    if pitchJitter then
        local pe = Instance.new("PitchShiftSoundEffect")
        pe.Octave = 1 + (math.random() - 0.5) * pitchJitter
        pe.Parent = c
    end
    c.Parent = SoundService
    c:Play()
    Debris:AddItem(c, 3)
end

-- ===== expose for other scripts (terminal buy/sell, etc.) =====
_G.bloxfunSound = {
    click = function() playOneShot(clickTemplate, 0.06) end,
    buy   = function() playOneShot(buyTemplate) end,
    sell  = function() playOneShot(sellTemplate) end,
}

-- ===== auto-click on every GuiButton across the player's UI =====
local hooked = setmetatable({}, { __mode = "k" })  -- weak so GC'd buttons clear
local function hook(inst)
    if inst:IsA("GuiButton") and not hooked[inst] then
        hooked[inst] = true
        inst.Activated:Connect(function()
            playOneShot(clickTemplate, 0.06)
        end)
    end
end

for _, d in ipairs(pg:GetDescendants()) do
    pcall(hook, d)
end
pg.DescendantAdded:Connect(function(d)
    pcall(hook, d)
end)

-- ===== buy/sell cues on the player's own executed trades (phone + PC terminal) =====
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local GameEvents = ReplicatedStorage:FindFirstChild("GameEvents")
if GameEvents then
    local trade = GameEvents:FindFirstChild("TradeOccurred")
    if trade then
        trade.OnClientEvent:Connect(function(payload)
            if not payload or payload.who ~= plr.Name then return end
            if payload.side == "buy" then
                playOneShot(buyTemplate)
            elseif payload.side == "sell" then
                playOneShot(sellTemplate)
            end
        end)
    end
end


-- Play the buy/ka-ching sound when the LOCAL player launches a coin.
do
    local launched = GameEvents and GameEvents:FindFirstChild("LaunchedCoin")
    if launched then
        launched.OnClientEvent:Connect(function(payload)
            if not payload or not payload.snapshot then return end
            if payload.snapshot.launcher == plr.UserId then
                playOneShot(buyTemplate)
            end
        end)
    end
end
