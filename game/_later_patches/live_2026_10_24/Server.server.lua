local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Lighting = game:GetService("Lighting")
local TextService = game:GetService("TextService")
local DataStoreService = game:GetService("DataStoreService")
local RunService = game:GetService("RunService")

local GameEvents = ReplicatedStorage:WaitForChild("GameEvents")
local GameData = require(ReplicatedStorage:WaitForChild("GameData"))
local BondingCurve = require(ReplicatedStorage:WaitForChild("BondingCurve"))

-- ============ PERSISTENCE ============
-- DataStore calls are wrapped in pcall so Studio sessions without API access
-- still work; on a live server, player money/portfolio/houses survive rejoin.
local PLAYER_STORE = DataStoreService:GetDataStore("BloxfunPlayerData_v1")
-- Coins/tokens persist GLOBALLY: every server loads the full coin registry on
-- start, new launches propagate to other live servers via index polling, and
-- coins are NEVER deleted. This guarantees a coin always exists and stays
-- tradable in any server, at any time.
local TOKEN_STORE = DataStoreService:GetDataStore("BloxfunTokens_v1")
local TOKEN_INDEX_KEY = "__token_index__"
local SAVE_RETRIES = 3

-- ============ PLAYER DATA ============
local playerData = {}

-- ROL/$ rate (random-walks on a server coroutine spawned later; hoisted here so
-- early-registered RemoteFunction handlers can close over it before the walker
-- begins firing updates).
local rolUsdPrice = 110

-- Expose playerData to other server scripts (e.g. AdminHandler)
_G.BloxfunPlayerData = playerData
local workCooldowns = {}
local phoneMessages = {} -- {userId = {{from, fromName, text, time}, ...}}
local phoneTweets = {} -- {{author, authorName, text, time, likes}, ...}
local tweetLikes = {} -- {tweetIndex = {userId = true}}
local nextTweetIndex = 1
_G.RBXGetTweet = function(i) return phoneTweets[i] end   -- PulseSocial: link a post to a launch (2026-10-20)

local function defaultPlayerData()
    return {
        money = 0,                       -- ROL balance (starts at 0; player must convert $ to trade)
        dollars = GameData.StartingDollars or 250, -- USD balance (the wallet you spawn with)
        points = 0,                      -- legacy points field (no longer surfaced; kept for save compat)
        job = "Unemployed",
        houses = {},
        portfolio = {}, -- {symbol = amount}
        costBasis = {}, -- {symbol = totalSolSpent} - weighted avg cost
        exitBasis = {},  -- {symbol = totalSolReceivedFromSells} for avg exit line (resets on full close)
        exitTokens = {}, -- {symbol = totalTokensSold}            for avg exit line (resets on full close)
        totalEarned = 0,
        totalTraded = 0,
        workStreak = 0,
        currentPC = nil,
        savings = 0,
        txHistory = {},
        equippedShirtId = nil, -- ClothingCatalog item id (string)
        equippedPantsId = nil,
        schemaVersion = 3, -- bump to force a one-time reset of money/dollars/portfolio
        -- Lifetime trading stats (populated by buy/sell handlers).
        lifetimePnl = 0,           -- realized P&L summed across all closed positions
        totalBuyCount = 0,
        totalSellCount = 0,
        totalBoughtSol = 0,        -- lifetime ROL spent on buys
        totalSoldSol = 0,          -- lifetime ROL received from sells
        topPnlTrades = {},         -- top-10 closes by realized PNL: {symbol, pnl, sol, t}
        topVolTrades = {},         -- top-10 trades by ROL volume: {symbol, side, sol, t}
        ownedCars = {},              -- {carId = true} purchased vehicles from dealership
        -- Royalty system (pump.fun Project Ascend-style). Every time another player
        -- trades a coin THIS player launched, 0.5% of the trade's ROL volume drips
        -- into this map. Players cash these out for prestige T-shirts via the
        -- Robux marketplace (Stonks T-shirt method). Lifetime total (never reset
        -- by claims) is tracked separately for leaderboard purposes.
        royaltyROL = {},               -- {symbol = unclaimed ROL accrued from your coin's trade volume}
        royaltyLifetime = 0,           -- total ROL ever accrued (cumulative; never decreases)
        royaltyClaimed = 0,            -- total ROL burned via successful Robux cashouts
        royaltyTiersUnlocked = {},     -- {[tierId] = osTime} record of every tier the player has claimed
        -- ROL Market: player-listed cashout shirts. Player pastes their own
        -- Roblox shirt/t-shirt assetId; system fetches its real Robux price via
        -- MarketplaceService and lets other players buy ROL by purchasing the
        -- shirt (1 R$ = ROL_PER_ROBUX_BACKING ROL credited to the buyer; the
        -- listing player receives the Roblox marketplace proceeds directly).
        cashoutShirtId = 0,            -- 0 = not listed
        cashoutShirtPrice = 0,         -- cached price in Robux (set by server on register)
        cashoutShirtName = "",         -- cached name from MarketplaceService
        rolEarnedFromMarket = 0,       -- lifetime ROL bought via the market (buyer-side stat)
    }
end

-- Rank title shown in the HUD "RANK" chip (replaces the removed job system).
-- Net worth = wallet $ + savings + ROL valued at the live ROL/$ rate.
local RANKS = {
    {0,          "Newcomer"},
    {1000,       "Trader"},
    {10000,      "Shark"},
    {100000,     "Whale"},
    {1000000,    "Mogul"},
    {10000000,   "Executive"},
}
local function netWorth(data)
    return (data.dollars or 0) + (data.savings or 0) + (data.caseCash or 0) + (data.money or 0) * rolUsdPrice
end
local function rankOf(data)
    local worth = netWorth(data)
    local title = RANKS[1][2]
    for _, r in ipairs(RANKS) do
        if worth >= r[1] then title = r[2] end
    end
    return title
end
_G.RBXfunRankOf = rankOf

local function loadPlayerData(userId)
    local stored
    local reached = false
    for _ = 1, SAVE_RETRIES do
        local ok, result = pcall(function()
            return PLAYER_STORE:GetAsync("u_" .. userId)
        end)
        if ok then stored = result; reached = true break end
        task.wait(1)
    end
    if not reached then
        -- the DataStore never answered (a Roblox outage): play on a blank wallet but NEVER save it, or it would
        -- overwrite the real profile (2026-10-20)
        local fresh = defaultPlayerData()
        fresh._loadFailed = true
        warn("[RBXfun] could not load player data for " .. tostring(userId) .. "; this session will not be saved")
        return fresh
    end
    if type(stored) ~= "table" then
        -- a brand-new player: IntroService plays the first-join story once (cleared when it ends or is skipped)
        local fresh = defaultPlayerData()
        fresh.introPending = true
        return fresh
    end
    local merged = defaultPlayerData()
    for k, v in pairs(stored) do merged[k] = v end
    merged.currentPC = nil
    -- $ + ROL split: any save before schemaVersion 3 had inflated ROL balances and
    -- no dollar balance. Reset wallet to default ($250 / 0 ROL) and wipe portfolios
    -- so the new economy starts clean for every returning player.
    if (merged.schemaVersion or 0) < 3 then
        local fresh = defaultPlayerData()
        merged.money       = fresh.money       -- 0 ROL
        merged.dollars     = fresh.dollars     -- $250
        merged.points      = fresh.points
        merged.portfolio   = {}
        merged.costBasis   = {}
        merged.exitBasis   = {}
        merged.exitTokens  = {}
        merged.totalEarned = 0
        merged.totalTraded = 0
        merged.workStreak  = 0
        merged.savings     = 0
        merged.txHistory   = {}
        merged.lifetimePnl    = 0
        merged.totalBuyCount  = 0
        merged.totalSellCount = 0
        merged.totalBoughtSol = 0
        merged.totalSoldSol   = 0
        merged.topPnlTrades   = {}
        merged.topVolTrades   = {}
        merged.schemaVersion = 3
    end
    return merged
end

local function savePlayerData(userId)
    local data = playerData[userId]
    if not data then return end
    if data._loadFailed then return end   -- never write a blank profile over a save we couldn't read
    local snapshot = {}
    for k, v in pairs(data) do
        if k ~= "currentPC" and k ~= "energyBoostUntil" then
            snapshot[k] = v
        end
    end
    for _ = 1, SAVE_RETRIES do
        local ok = pcall(function()
            PLAYER_STORE:SetAsync("u_" .. userId, snapshot)
        end)
        if ok then return true end
        task.wait(1)
    end
    return false
end

local function syncHouseAttributes(player)
    local data = playerData[player.UserId]
    if not data then return end
    for id = 1, 5 do
        player:SetAttribute("OwnsHouse_" .. id, false)
    end
    for _, owned in ipairs(data.houses or {}) do
        local n = tonumber(tostring(owned):match("(%d+)$") or owned)
        if n then player:SetAttribute("OwnsHouse_" .. n, true) end
    end
end

local function initializePlayer(player)
    playerData[player.UserId] = loadPlayerData(player.UserId)
    phoneMessages[player.UserId] = {}
    syncHouseAttributes(player)
end

local function onPlayerRemoving(player)
    savePlayerData(player.UserId)
    playerData[player.UserId] = nil
    workCooldowns[player.UserId] = nil
    phoneMessages[player.UserId] = nil
end

-- AUTOSAVE (2026-10-21): saves used to happen only when a player left, so a crash (or a Studio stop, whose
-- leave-save often never finishes) lost the whole session. Every player is saved every 60 s, staggered;
-- savePlayerData still refuses data that never loaded (_loadFailed).
task.spawn(function()
    while true do
        task.wait(60)
        for _, player in Players:GetPlayers() do
            if playerData[player.UserId] then
                task.spawn(savePlayerData, player.UserId)
                task.wait(0.5)
            end
        end
    end
end)

game:BindToClose(function()
    if RunService:IsStudio() then return end
    for _, player in Players:GetPlayers() do
        task.spawn(savePlayerData, player.UserId)
    end
    -- Flush any coins changed this session so no trade is lost on shutdown.
    for symbol in pairs(tokensDirty) do
        task.spawn(persistToken, symbol)
    end
    task.wait(2)
end)

-- GetPlayerData RemoteFunction
GameEvents.GetPortfolioStats.OnServerInvoke = function(player)
    local data = playerData[player.UserId]
    if not data then return nil end
    return {
        lifetimePnl     = data.lifetimePnl or 0,
        totalBuyCount   = data.totalBuyCount or 0,
        totalSellCount  = data.totalSellCount or 0,
        totalBoughtSol  = data.totalBoughtSol or 0,
        totalSoldSol    = data.totalSoldSol or 0,
        topPnlTrades    = data.topPnlTrades or {},
        topVolTrades    = data.topVolTrades or {},
    }
end

GameEvents.GetPlayerData.OnServerInvoke = function(player)
    local data = playerData[player.UserId]
    if not data then
        initializePlayer(player)
        data = playerData[player.UserId]
    end
    return {
        money = data.money,
        dollars = data.dollars or 0,
        rolUsdPrice = rolUsdPrice,
        points = data.points,
        job = rankOf(data),
        houses = data.houses,
        portfolio = data.portfolio,
        costBasis = data.costBasis or {},
        exitBasis = data.exitBasis or {},
        exitTokens = data.exitTokens or {},
        coinFlow = data.coinFlow or {},
        closedPos = data.closedPos or {},
        totalEarned = data.totalEarned,
        totalTraded = data.totalTraded,
        workStreak = data.workStreak,
        savings = data.savings or 0,
        equippedShirtId = data.equippedShirtId,
        equippedPantsId = data.equippedPantsId,
    }
end

-- ConvertCurrency: swap between $ and ROL at the current rolUsdPrice. direction
-- is "to_rol" (spend $) or "to_dollars" (spend ROL); amount is the source unit.
-- Returns { ok, dollars, money, rolUsdPrice, err? }.
GameEvents.ConvertCurrency.OnServerInvoke = function(player, direction, amount)
    local data = playerData[player.UserId]
    if not data then return { ok = false, err = "no_data" } end
    amount = tonumber(amount)
    if not amount or amount ~= amount or amount <= 0 then
        return { ok = false, err = "bad_amount" }
    end
    if direction == "to_rol" then
        if (data.dollars or 0) < amount then
            return { ok = false, err = "insufficient_dollars",
                     dollars = data.dollars or 0, money = data.money or 0,
                     rolUsdPrice = rolUsdPrice }
        end
        local rolOut = amount / rolUsdPrice
        data.dollars = (data.dollars or 0) - amount
        data.money = (data.money or 0) + rolOut
    elseif direction == "to_dollars" then
        if (data.money or 0) < amount then
            return { ok = false, err = "insufficient_rol",
                     dollars = data.dollars or 0, money = data.money or 0,
                     rolUsdPrice = rolUsdPrice }
        end
        local SWAP_FEE = 2   -- user 2026-10-21: a flat $2 fee on every ROL -> $ swap
        local dollarsOut = amount * rolUsdPrice - SWAP_FEE
        if dollarsOut <= 0 then
            return { ok = false, err = "below_fee", dollars = data.dollars or 0, money = data.money or 0,
                     rolUsdPrice = rolUsdPrice }
        end
        data.money = (data.money or 0) - amount
        data.dollars = (data.dollars or 0) + dollarsOut
    else
        return { ok = false, err = "bad_direction" }
    end
    GameEvents.UpdateStats:FireClient(player, data.money, data.points, rankOf(data), data.dollars)
    return { ok = true, dollars = data.dollars, money = data.money,
             rolUsdPrice = rolUsdPrice }
end

-- ============ HOUSE SYSTEM ============
local function normalizeHouseId(houseId)
    if type(houseId) == "number" then return "House_" .. math.floor(houseId) end
    return houseId
end

GameEvents.BuyHouse.OnServerEvent:Connect(function(player, houseId)
    local data = playerData[player.UserId]
    if not data then return end
    houseId = normalizeHouseId(houseId)

    local houseInfo = GameData.Houses[houseId]
    local takenBy = _G.RBXHouseTakenBy and _G.RBXHouseTakenBy(houseId, player)   -- HouseService (2026-10-20)
    if takenBy then
        GameEvents.Notification:FireClient(player, "Someone lives here in this server: " .. takenBy.DisplayName .. ".", Color3.fromRGB(255, 180, 90))
        return
    end
    if not houseInfo then
        GameEvents.Notification:FireClient(player, "Invalid house.", Color3.fromRGB(255, 80, 80))
        return
    end

    for _, owned in ipairs(data.houses) do
        if owned == houseId then
            GameEvents.Notification:FireClient(player, "Already owned.", Color3.fromRGB(255, 200, 80))
            return
        end
    end

    if (data.dollars or 0) < houseInfo.price then
        GameEvents.Notification:FireClient(player, "Need $" .. houseInfo.price, Color3.fromRGB(255, 80, 80))
        return
    end

    data.dollars = (data.dollars or 0) - houseInfo.price
    data.points = data.points + math.floor(houseInfo.price * 0.1)
    table.insert(data.houses, houseId)
    syncHouseAttributes(player)

    GameEvents.Notification:FireClient(player, "Bought " .. houseInfo.name .. "!", Color3.fromRGB(80, 255, 120))
    GameEvents.UpdateStats:FireClient(player, data.money, data.points, rankOf(data), data.dollars)
end)

GameEvents.SellHouse.OnServerEvent:Connect(function(player, houseId)
    local data = playerData[player.UserId]
    if not data then return end
    houseId = normalizeHouseId(houseId)

    local houseInfo = GameData.Houses[houseId]
    if not houseInfo then return end

    local found = false
    for i, owned in ipairs(data.houses) do
        if owned == houseId then
            table.remove(data.houses, i)
            found = true
            break
        end
    end

    if not found then
        GameEvents.Notification:FireClient(player, "You don't own this.", Color3.fromRGB(255, 80, 80))
        return
    end

    local sellPrice = math.floor(houseInfo.price * 0.6)
    data.dollars = (data.dollars or 0) + sellPrice
    syncHouseAttributes(player)

    GameEvents.Notification:FireClient(player, "Sold for $" .. sellPrice, Color3.fromRGB(255, 200, 80))
    GameEvents.UpdateStats:FireClient(player, data.money, data.points, rankOf(data), data.dollars)
end)

-- ============ BANK SYSTEM ============
-- Wallet (data.money) and Savings (data.savings) are independent piles.
-- Transfers always come from wallet. Recipient must be online.
-- All amounts are integers; per-event 0.5s spam gate, NaN/range validated.
local bankCooldowns = {}

local function bankRateLimited(userId)
    local last = bankCooldowns[userId] or 0
    if tick() - last < GameData.Bank.AntiSpamCooldown then return true end
    bankCooldowns[userId] = tick()
    return false
end

local function pushTxHistory(data, entry)
    if not data.txHistory then data.txHistory = {} end
    table.insert(data.txHistory, 1, entry)
    while #data.txHistory > GameData.Bank.MaxTxHistory do
        table.remove(data.txHistory)
    end
end

local function validateBankAmount(raw, available)
    local n = tonumber(raw) or 0
    if n ~= n then return false, 0, "Invalid amount." end -- NaN guard
    if n <= 0 then return false, 0, "Enter a positive amount." end
    if n > GameData.Bank.MaxAmount then return false, 0, "Amount too large." end
    n = math.floor(n)
    if n <= 0 then return false, 0, "Enter at least $1." end
    if n > available then return false, 0, "Insufficient funds." end
    return true, n, nil
end

local NOTIF_GREEN = Color3.fromRGB(80, 255, 120)
local NOTIF_RED   = Color3.fromRGB(255, 80, 80)

GameEvents.BankDeposit.OnServerEvent:Connect(function(player, amount)
    if bankRateLimited(player.UserId) then return end
    local data = playerData[player.UserId]
    if not data then return end

    local ok, n, err = validateBankAmount(amount, data.dollars or 0)
    if not ok then
        GameEvents.Notification:FireClient(player, err, NOTIF_RED)
        return
    end

    data.dollars = (data.dollars or 0) - n
    data.savings = (data.savings or 0) + n
    pushTxHistory(data, {t = os.time(), k = "d", a = n, p = nil, b = data.savings})

    GameEvents.Notification:FireClient(player, "Deposited $" .. n, NOTIF_GREEN)
    GameEvents.UpdateStats:FireClient(player, data.money, data.points, rankOf(data), data.dollars)
    GameEvents.UpdateBank:FireClient(player, data.savings)
end)

GameEvents.BankWithdraw.OnServerEvent:Connect(function(player, amount)
    if bankRateLimited(player.UserId) then return end
    local data = playerData[player.UserId]
    if not data then return end

    local ok, n, err = validateBankAmount(amount, data.savings or 0)
    if not ok then
        GameEvents.Notification:FireClient(player, err, NOTIF_RED)
        return
    end

    data.savings = (data.savings or 0) - n
    data.dollars = (data.dollars or 0) + n
    pushTxHistory(data, {t = os.time(), k = "w", a = n, p = nil, b = data.savings})

    GameEvents.Notification:FireClient(player, "Withdrew $" .. n, NOTIF_GREEN)
    GameEvents.UpdateStats:FireClient(player, data.money, data.points, rankOf(data), data.dollars)
    GameEvents.UpdateBank:FireClient(player, data.savings)
end)

GameEvents.BankTransfer.OnServerEvent:Connect(function(player, recipientName, amount)
    if bankRateLimited(player.UserId) then return end
    local data = playerData[player.UserId]
    if not data then return end

    if type(recipientName) ~= "string" or #recipientName == 0 or #recipientName > 32 then
        GameEvents.Notification:FireClient(player, "Invalid recipient.", NOTIF_RED)
        return
    end

    local recipient = Players:FindFirstChild(recipientName)
    if not recipient then
        GameEvents.Notification:FireClient(player, "Player not online.", NOTIF_RED)
        return
    end
    if recipient.UserId == player.UserId then
        GameEvents.Notification:FireClient(player, "Can't send to yourself.", NOTIF_RED)
        return
    end
    local rdata = playerData[recipient.UserId]
    if not rdata then
        GameEvents.Notification:FireClient(player, "Recipient not ready.", NOTIF_RED)
        return
    end

    local ok, n, err = validateBankAmount(amount, data.dollars or 0)
    if not ok then
        GameEvents.Notification:FireClient(player, err, NOTIF_RED)
        return
    end

    data.dollars = (data.dollars or 0) - n
    rdata.dollars = (rdata.dollars or 0) + n

    pushTxHistory(data,  {t = os.time(), k = "s", a = n, p = recipient.Name, b = data.dollars})
    pushTxHistory(rdata, {t = os.time(), k = "r", a = n, p = player.Name,    b = rdata.dollars})

    GameEvents.Notification:FireClient(player,    "Sent $" .. n .. " to " .. recipient.Name, NOTIF_GREEN)
    GameEvents.Notification:FireClient(recipient, "Received $" .. n .. " from " .. player.Name, NOTIF_GREEN)
    GameEvents.UpdateStats:FireClient(player,    data.money,  data.points,  rankOf(data), data.dollars)
    GameEvents.UpdateStats:FireClient(recipient, rdata.money, rdata.points, rankOf(rdata), rdata.dollars)

    -- Phone notification to recipient (real-time, persisted in phoneMessages)
    local pmsg = {
        from = 0, -- system / bank
        fromName = "RBX Bank",
        to = recipient.UserId,
        toName = recipient.Name,
        text = "@" .. player.Name .. " sent you $" .. n,
        time = os.time(),
    }
    if not phoneMessages[recipient.UserId] then phoneMessages[recipient.UserId] = {} end
    table.insert(phoneMessages[recipient.UserId], pmsg)
    if #phoneMessages[recipient.UserId] > 50 then
        table.remove(phoneMessages[recipient.UserId], 1)
    end
    GameEvents.PhoneMessage:FireClient(recipient, pmsg)
end)

GameEvents.GetBankHistory.OnServerInvoke = function(player)
    local data = playerData[player.UserId]
    if not data then return {} end
    return data.txHistory or {}
end

-- ============ CLOTHING / GREYS ============
local ClothingCatalog = require(ReplicatedStorage:WaitForChild("ClothingCatalog"))
-- ============ GREYS: real classic clothing, applied with HumanoidDescription ============
-- Players buy jackets/trousers with $; owned pieces live in data.ownedClothing and can be re-worn.
-- The avatar's own skin, face and accessories are never touched; only Shirt/Pants (and the
-- T-shirt decal, which would sit on top of a jacket) are swapped.
local clothingCooldowns = {}
local ownOutfit = {} -- [userId] = the player's own Shirt/Pants/GraphicTShirt, restored by "Wear my own"

local function wardrobeOf(data)
    if type(data.ownedClothing) ~= "table" then data.ownedClothing = {} end
    return data.ownedClothing
end

local function migrateLegacyClothing(player, data)
    local refund = 0
    for _, key in ipairs({ "equippedShirtId", "equippedPantsId" }) do
        local id = data[key]
        if id ~= nil and not ClothingCatalog.GetItem(id) then
            refund += ClothingCatalog.Legacy[id] or 0
            data[key] = nil
        end
    end
    if refund > 0 then
        data.dollars = (data.dollars or 0) + refund
        GameEvents.Notification:FireClient(player, "Greys refunded $" .. refund, Color3.fromRGB(196, 152, 76), "Old colour items were retired")
        GameEvents.UpdateStats:FireClient(player, data.money, data.points, rankOf(data), data.dollars)
    end
end

local function applyEquippedClothing(player)
    local data = playerData[player.UserId]
    if not data then return end
    local char = player.Character
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    if not hum then return end
    local ok, desc = pcall(function() return hum:GetAppliedDescription() end)
    if not ok or not desc then return end
    if not ownOutfit[player.UserId] then
        local okU, mine = pcall(function() return Players:GetHumanoidDescriptionFromUserId(player.UserId) end)
        local from = (okU and mine) or desc
        ownOutfit[player.UserId] = { Shirt = from.Shirt, Pants = from.Pants, GraphicTShirt = from.GraphicTShirt }
    end
    local own = ownOutfit[player.UserId]
    local shirt = data.equippedShirtId and ClothingCatalog.GetItem(data.equippedShirtId)
    local pants = data.equippedPantsId and ClothingCatalog.GetItem(data.equippedPantsId)
    local wantShirt = shirt and shirt.assetId or own.Shirt
    local wantPants = pants and pants.assetId or own.Pants
    local wantTee = shirt and 0 or own.GraphicTShirt
    if desc.Shirt == wantShirt and desc.Pants == wantPants and desc.GraphicTShirt == wantTee then return end
    desc.Shirt, desc.Pants, desc.GraphicTShirt = wantShirt, wantPants, wantTee
    pcall(function() hum:ApplyDescription(desc) end)
end

local function wardrobeState(data)
    return { owned = wardrobeOf(data), shirt = data.equippedShirtId, pants = data.equippedPantsId, dollars = data.dollars or 0 }
end

local function equip(data, item)
    if item.kind == "shirt" then data.equippedShirtId = item.id else data.equippedPantsId = item.id end
end

local function clothingAction(player, action, arg)
    local data = playerData[player.UserId]
    if not data then return { ok = false, msg = "Loading…" } end
    local owned = wardrobeOf(data)
    if action == "state" then return { ok = true, state = wardrobeState(data) } end
    local now = os.clock()
    if clothingCooldowns[player.UserId] and now - clothingCooldowns[player.UserId] < 0.35 then
        return { ok = false, msg = "One moment", state = wardrobeState(data) }
    end
    clothingCooldowns[player.UserId] = now

    local msg
    if action == "buy" then
        if type(arg) ~= "string" then return { ok = false, msg = "Unknown item" } end
        local pieces, price = {}, 0
        local look = ClothingCatalog.GetLook(arg)
        if look then
            for _, id in ipairs({ look.shirt, look.pants }) do table.insert(pieces, ClothingCatalog.GetItem(id)) end
            price = ClothingCatalog.LookPrice(look, owned)
        else
            local item = ClothingCatalog.GetItem(arg)
            if not item then return { ok = false, msg = "Unknown item" } end
            pieces = { item }
            price = owned[item.id] and 0 or item.price
        end
        if (data.dollars or 0) < price then
            return { ok = false, msg = "Not enough cash: $" .. price .. " needed", state = wardrobeState(data) }
        end
        data.dollars = (data.dollars or 0) - price
        for _, it in ipairs(pieces) do owned[it.id] = true; equip(data, it) end
        GameEvents.UpdateStats:FireClient(player, data.money, data.points, rankOf(data), data.dollars)
        msg = price > 0 and ("Purchased for $" .. price) or "Wearing it"
    elseif action == "wear" then
        local look = type(arg) == "string" and ClothingCatalog.GetLook(arg)
        local list = look and { look.shirt, look.pants } or { arg }
        for _, id in ipairs(list) do
            local it = type(id) == "string" and ClothingCatalog.GetItem(id)
            if it and owned[it.id] then equip(data, it) end
        end
        msg = "Wearing it"
    elseif action == "remove" then
        if arg == "shirt" or arg == "all" then data.equippedShirtId = nil end
        if arg == "pants" or arg == "all" then data.equippedPantsId = nil end
        msg = "Back in your own clothes"
    else
        return { ok = false, msg = "Unknown action" }
    end
    task.spawn(applyEquippedClothing, player)
    return { ok = true, msg = msg, state = wardrobeState(data) }
end

GameEvents:WaitForChild("ClothingAction").OnServerInvoke = clothingAction
-- legacy event (old UI): treat as a purchase
GameEvents.BuyClothing.OnServerEvent:Connect(function(player, itemId)
    clothingAction(player, "buy", itemId)
end)

local function hookClothing(p)
    p.CharacterAppearanceLoaded:Connect(function()
        local data = playerData[p.UserId]
        if data then migrateLegacyClothing(p, data) end
        applyEquippedClothing(p)
    end)
end
Players.PlayerAdded:Connect(hookClothing)
for _, p in ipairs(Players:GetPlayers()) do hookClothing(p) end
Players.PlayerRemoving:Connect(function(p) ownOutfit[p.UserId] = nil; clothingCooldowns[p.UserId] = nil end)

-- ============ MEMECOIN TRADING ENGINE (pump.fun-style bonding curve) ============
-- Every coin on the RBXfun chain is player-launched and trades against a real
-- constant-product curve, not a random walk. Curve math lives in
-- ReplicatedStorage.BondingCurve so the client can preview prices locally.
--
-- A coin starts in phase="curve" with realSol=0, tokensSold=0. Buys move SOL onto
-- the curve and tokens to the holder; sells do the reverse. When realSol crosses
-- GRADUATION_TARGET the coin transitions to phase="migrated" with an LP pool
-- seeded by LP_SEED_SOL + LP_TOKEN_RESERVE, and LISTING_FEE is burned.

local TRADE_HISTORY_LEN = 120     -- raw price ticks retained per coin (legacy)
local CANDLE_INTERVAL   = 1       -- 1-second OHLC buckets — every trade gets its own candle on the 1s tf
local CANDLE_HISTORY    = 900     -- ~15 minutes of 1s candles per coin
local CANDLE_1M_HISTORY = 1440    -- 24 hours of 1-minute candles (feeds the 1m..4h chart timeframes)
local SNIPER_WINDOW     = 30      -- buys within first 30s count as snipers
local MIN_TRADE_SOL     = 0.01    -- minimum fake-SOL per buy (anti-dust)
local MIN_TRADE_TOKENS  = 1       -- minimum tokens per sell

local tokens = {} -- symbol -> token state
local tokensDirty = {} -- symbol -> true when state changed since last save
local function markTokenDirty(symbol) if symbol then tokensDirty[symbol] = true end end

local function formatTokens(n)
    n = math.floor(n)
    if n >= 1e9 then return string.format("%.2fB", n/1e9) end
    if n >= 1e6 then return string.format("%.2fM", n/1e6) end
    if n >= 1e3 then return string.format("%.2fK", n/1e3) end
    return tostring(n)
end

-- ============ CONTRACT ADDRESS (CA) ============
-- Every coin gets a Solana-style address ending in "rbx" (RBXfun is our
-- pump.fun analog — real pump.fun coins end in "pump"). Base58-ish: 39 random
-- chars + the literal suffix "rbx" (older coins keep their "blox" suffix), shaped like
-- shape from a real Solana address. We pull from base58 (no 0/O/l/I).
local CA_ALPHABET = "123456789ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz"
local caTaken = {} -- ca -> true; prevents collisions across the server lifetime
local function generateContractAddress()
    while true do
        local buf = table.create(40)
        for i = 1, 40 do
            local idx = math.random(1, #CA_ALPHABET)
            buf[i] = string.sub(CA_ALPHABET, idx, idx)
        end
        local ca = table.concat(buf) .. "rbx"
        if not caTaken[ca] then
            caTaken[ca] = true
            return ca
        end
    end
end

local function newToken(opts)
    return {
        symbol = opts.symbol,
        ca = opts.ca or generateContractAddress(),
        name = opts.name,
        launcher = opts.launcher,
        launcherName = opts.launcherName,
        launchedAt = opts.launchedAt,

        phase = "curve", -- "curve" | "migrated"
        realSol = 0,
        tokensSold = 0,

        -- LP pool, filled in on graduation
        lpSol = 0,
        lpTokens = 0,
        graduatedAt = nil,

        holders = {},      -- { [userId] = tokenAmount }
        holderCount = 0,
        circulating = 0,   -- tokens in player hands (excludes curve reserve)

        priceHistory = {},
        candles = {},        -- OHLC buckets: { {t, o, h, l, c, v}, ... } oldest-first
        devEvents = {},      -- dev (launcher) trades: { {t, side, sol}, ... } — chart markers
        recentTrades = {},   -- recent non-dev trades: { {userId, userName, side, sol, time}, ... } newest-first, capped 30
        volume24h = 0,
        volumeAllTime = 0,

        sniperCount = 0,
        tweetCount = 0,
        lastTweetAt = 0,

        iconSeed = opts.iconSeed or math.random(1, 2^31 - 1),
        iconHue = opts.iconHue or (math.random() * 360),
        iconHue2 = opts.iconHue2 or (math.random() * 360),

        tweet = opts.tweet or "", -- launcher's lore line shown on the coin page
        post = opts.post,        -- the creator's linked post (phone Tweet app), shown as an embed on Pulse (PulseSocial)
        devInfo = opts.devInfo,  -- display name, verified, Roblox join date, friends at launch
    }
end

-- ============ TOKEN PERSISTENCE (global, never-deleted coins) ============
-- A coin is serialized in full (curve state, LP, holders, candles, dev events)
-- so its market and every player's position survive across servers & restarts.
-- holders keys are userIds (numbers) -> stored as a string-keyed map for JSON.
local function serializeToken(t)
    local holders = {}
    for uid, amt in pairs(t.holders) do holders[tostring(uid)] = amt end
    return {
        symbol = t.symbol, ca = t.ca, name = t.name,
        launcher = t.launcher, launcherName = t.launcherName, launchedAt = t.launchedAt,
        phase = t.phase, realSol = t.realSol, tokensSold = t.tokensSold,
        lpSol = t.lpSol, lpTokens = t.lpTokens, graduatedAt = t.graduatedAt,
        holders = holders, holderCount = t.holderCount, circulating = t.circulating,
        candles = t.candles, candles1m = t.candles1m, devEvents = t.devEvents, recentTrades = t.recentTrades or {},
        volume24h = t.volume24h, volumeAllTime = t.volumeAllTime,
        sniperCount = t.sniperCount, tweetCount = t.tweetCount, lastTweetAt = t.lastTweetAt,
        iconSeed = t.iconSeed, iconHue = t.iconHue, iconHue2 = t.iconHue2, tweet = t.tweet, post = t.post, devInfo = t.devInfo,
    }
end

local function deserializeToken(d)
    -- Reserve existing CA so we don't collide on regenerate. Older saves predate
    -- the ca field; those will mint a fresh one on the next newToken() call.
    if d.ca then caTaken[d.ca] = true end
    local t = newToken({
        symbol = d.symbol, ca = d.ca, name = d.name, launcher = d.launcher,
        launcherName = d.launcherName, launchedAt = d.launchedAt,
        iconSeed = d.iconSeed, iconHue = d.iconHue, iconHue2 = d.iconHue2, tweet = d.tweet, post = d.post, devInfo = d.devInfo,
    })
    t.phase = d.phase or "curve"
    t.realSol = d.realSol or 0
    t.tokensSold = d.tokensSold or 0
    t.lpSol = d.lpSol or 0
    t.lpTokens = d.lpTokens or 0
    t.graduatedAt = d.graduatedAt
    t.holders = {}
    for uidStr, amt in pairs(d.holders or {}) do
        t.holders[tonumber(uidStr) or uidStr] = amt
    end
    t.holderCount = d.holderCount or 0
    t.circulating = d.circulating or 0
    t.candles = d.candles or {}
    t.candles1m = d.candles1m or {}
    t.devEvents = d.devEvents or {}
    t.recentTrades = d.recentTrades or {}
    t.volume24h = d.volume24h or 0
    t.volumeAllTime = d.volumeAllTime or 0
    t.sniperCount = d.sniperCount or 0
    t.tweetCount = d.tweetCount or 0
    t.lastTweetAt = d.lastTweetAt or 0
    -- rebuild a small priceHistory so charts have a tail immediately
    t.priceHistory = {}
    return t
end

local knownTokenSymbols = {}  -- symbol -> true, mirrors the shared index

local function persistToken(symbol)
    local t = tokens[symbol]
    if not t or t.real then return end   -- live pump.fun coins (RealCoins) are never saved
    local payload = serializeToken(t)
    for _ = 1, SAVE_RETRIES do
        local ok = pcall(function() TOKEN_STORE:SetAsync("t_" .. symbol, payload) end)
        if ok then break end
        task.wait(0.5)
    end
    -- ensure symbol is in the shared index so other servers discover it
    if not knownTokenSymbols[symbol] then
        for _ = 1, SAVE_RETRIES do
            local ok = pcall(function()
                TOKEN_STORE:UpdateAsync(TOKEN_INDEX_KEY, function(old)
                    old = old or {}
                    local seen = false
                    for _, s in ipairs(old) do if s == symbol then seen = true break end end
                    if not seen then table.insert(old, symbol) end
                    return old
                end)
            end)
            if ok then break end
            task.wait(0.5)
        end
        knownTokenSymbols[symbol] = true
    end
end

local function loadTokenBySymbol(symbol)
    local stored
    for _ = 1, SAVE_RETRIES do
        local ok, res = pcall(function() return TOKEN_STORE:GetAsync("t_" .. symbol) end)
        if ok then stored = res break end
        task.wait(0.5)
    end
    if type(stored) ~= "table" then return nil end
    return deserializeToken(stored)
end

local function loadAllTokens()
    local index
    local ok, res = pcall(function() return TOKEN_STORE:GetAsync(TOKEN_INDEX_KEY) end)
    if ok and type(res) == "table" then index = res else index = {} end
    for _, symbol in ipairs(index) do
        knownTokenSymbols[symbol] = true
        if not tokens[symbol] then
            local t = loadTokenBySymbol(symbol)
            if t then
                tokens[symbol] = t
                if #t.priceHistory == 0 then
                    -- seed one tick so price-dependent code is safe
                    table.insert(t.priceHistory, (t.phase == "curve")
                        and BondingCurve.price(t.realSol, t.tokensSold)
                        or BondingCurve.lpPrice(t.lpSol, t.lpTokens))
                end
            end
        end
    end
end

local function tokenPrice(token)
    if token.phase == "curve" then
        return BondingCurve.price(token.realSol, token.tokensSold)
    else
        return BondingCurve.lpPrice(token.lpSol, token.lpTokens)
    end
end

local function tokenMarketCap(token)
    if token.phase == "curve" then
        return BondingCurve.marketCap(token.realSol, token.tokensSold)
    else
        return BondingCurve.lpMarketCap(token.lpSol, token.lpTokens)
    end
end

local function recordPriceTick(token)
    table.insert(token.priceHistory, tokenPrice(token))
    if #token.priceHistory > TRADE_HISTORY_LEN then
        table.remove(token.priceHistory, 1)
    end
end

-- recordCandlePoint extends the current OHLC bucket with this trade's price,
-- starting a new bucket when the wall clock crosses a CANDLE_INTERVAL boundary.
-- volume is in fake-SOL; passing 0 still updates h/l/c (used for tick-only updates
-- like the initial point at launch). Returns the candle that was touched/created
-- and a boolean indicating whether it's a brand-new bucket — callers use that to
-- decide whether to push an "append" or "update" message to clients.
local function recordCandlePoint(token, price, volume)
    volume = volume or 0
    local bucket = math.floor(os.time() / CANDLE_INTERVAL) * CANDLE_INTERVAL
    local last = token.candles[#token.candles]
    -- merge into this second's candle unless it already holds a trade (then every trade gets its own bar)
    if last and last.t == bucket and (volume <= 0 or (last.v or 0) <= 0) then
        last.c = price
        if price > last.h then last.h = price end
        if price < last.l then last.l = price end
        last.v = last.v + volume
        return last, false
    end
    -- New bucket: open at previous close (or current price if no prior candle)
    local openPrice = (last and last.c) or price
    local candle = { t = bucket, o = openPrice, h = math.max(openPrice, price), l = math.min(openPrice, price), c = price, v = volume }
    table.insert(token.candles, candle)
    if #token.candles > CANDLE_HISTORY then
        table.remove(token.candles, 1)
    end
    return candle, true
end

-- The same trade also extends a 1-minute series kept for 24h, so the chart's longer
-- timeframes have real history instead of a single fat candle.
local function recordMinuteCandle(token, price, volume)
    token.candles1m = token.candles1m or {}
    local list = token.candles1m
    local bucket = math.floor(os.time() / 60) * 60
    local last = list[#list]
    if last and last.t == bucket then
        last.c = price
        if price > last.h then last.h = price end
        if price < last.l then last.l = price end
        last.v = (last.v or 0) + (volume or 0)
        return
    end
    local openPrice = (last and last.c) or price
    table.insert(list, { t = bucket, o = openPrice, h = math.max(openPrice, price), l = math.min(openPrice, price), c = price, v = volume or 0 })
    while #list > CANDLE_1M_HISTORY do table.remove(list, 1) end
end
do
    local base = recordCandlePoint
    recordCandlePoint = function(token, price, volume)
        recordMinuteCandle(token, price, volume)
        return base(token, price, volume)
    end
end

local function adjustHolder(token, userId, delta)
    local prev = token.holders[userId] or 0
    local nextAmt = prev + delta
    if nextAmt < 1 then
        if prev > 0 then
            token.holders[userId] = nil
            token.holderCount = token.holderCount - 1
        end
    else
        if prev == 0 then
            token.holderCount = token.holderCount + 1
        end
        token.holders[userId] = nextAmt
    end
    token.circulating = math.max(0, token.circulating + delta)
    markTokenDirty(token.symbol)
end

-- 2026-10-21 (user): holdings are a share of the coin's TOTAL supply (1B), like pump.fun, not of what has been bought so
-- far: 1 ROL into a fresh coin is ~3.5 %, and the same ROL buys a smaller share the further the coin has run (it showed
-- 100 % for a dev who was the only buyer)
local function topHoldersPct(token, n)
    n = n or 10
    if token.circulating <= 0 then return 0 end
    local amounts = {}
    for _, amt in pairs(token.holders) do
        table.insert(amounts, amt)
    end
    table.sort(amounts, function(a, b) return a > b end)
    local sum = 0
    for i = 1, math.min(n, #amounts) do
        sum = sum + amounts[i]
    end
    return sum / BondingCurve.TOTAL_SUPPLY
end

local function devPct(token)
    if token.circulating <= 0 then return 0 end
    return (token.holders[token.launcher] or 0) / BondingCurve.TOTAL_SUPPLY
end

local function tokenSnapshot(token)
    return {
        symbol = token.symbol,
        ca = token.ca,
        name = token.name,
        launcher = token.launcher,
        launcherName = token.launcherName,
        launchedAt = token.launchedAt,
        phase = token.phase,
        graduatedAt = token.graduatedAt,
        price = tokenPrice(token),
        marketCap = tokenMarketCap(token),
        progress = token.phase == "curve" and BondingCurve.progress(token.realSol) or 1,
        realSol = token.realSol,
        tokensSold = token.tokensSold,
        lpSol = token.lpSol,
        lpTokens = token.lpTokens,
        holderCount = token.holderCount,
        circulating = token.circulating,
        volume24h = token.volume24h,
        devPct = (token.real and token.real.dp) and token.real.dp / 100 or devPct(token),   -- live coins: read on Solana (RealCoins)
        top10Pct = (token.real and token.real.t10) and token.real.t10 / 100 or topHoldersPct(token, 10),
        devSold = (token.real and token.real.ds) or nil,
        devEvents = token.real and token.devEvents or nil,   -- live coins: DB / DS on the chart without waiting for GetCandles   -- the dev sold half their bag or more
        sniperCount = token.sniperCount,
        tweetCount = token.tweetCount,
        priceHistory = token.priceHistory,
        iconSeed = token.iconSeed,
        iconHue = token.iconHue,
        iconHue2 = token.iconHue2,
        tweet = token.tweet or "",
        post = token.post,
        devInfo = token.devInfo,
        recentTrades = token.recentTrades or {},
        live = token.real ~= nil,   -- a live pump.fun coin (RealCoins)
    }
end

local function fullMarketSnapshot()
    local snap = {}
    for symbol, token in pairs(tokens) do
        snap[symbol] = tokenSnapshot(token)
    end
    return snap
end

-- GetMarketData: returns the current snapshot (called by clients on join + after seating)
GameEvents.GetMarketData.OnServerInvoke = function()
    return fullMarketSnapshot()
end
-- PulseSocial (creator fees tab) reads coins and the live ROL price through these (2026-10-20)
_G.RBXTokenSnapshot = function(sym) local t = tokens[sym]; return t and tokenSnapshot(t) end
_G.RBXTokensBy = function(uid)
    local out = {}
    for _, t in pairs(tokens) do if t.launcher == uid then table.insert(out, tokenSnapshot(t)) end end
    return out
end
_G.RBXRolUsd = function() return rolUsdPrice end
-- ServerScriptService.RealCoins (live pump.fun launches) and TrenchLife work on the same market through this (2026-10-22)
_G.RBXMarketApi = { tokens = tokens, newToken = newToken, tokenPrice = tokenPrice, tokenSnapshot = tokenSnapshot, recordPriceTick = recordPriceTick, recordCandlePoint = recordCandlePoint, knownTokenSymbols = knownTokenSymbols, playerData = playerData, candleHistory = CANDLE_HISTORY, candle1mHistory = CANDLE_1M_HISTORY }
_G.RBXSavePlayer = savePlayerData   -- RobuxShop saves before granting a purchase (returns true on success)

-- GetCandles: returns the OHLC bucket history for one coin. Called when a
-- client opens a coin detail view. We don't ship candles in MarketUpdate
-- broadcasts (too much payload across many coins); instead the detail view
-- pulls once on open and then subscribes to CandleUpdate for live ticks.
GameEvents.GetCandles.OnServerInvoke = function(_player, symbol)
    local token = tokens[symbol]
    if not token then return nil end
    return {
        symbol = symbol,
        interval = CANDLE_INTERVAL,
        candles = token.candles,
        candles1m = token.candles1m or {},
        devEvents = token.devEvents,
        launchedAt = token.launchedAt,
    }
end

-- Periodic refresh broadcast (signal recompute + late-joiner sync).
-- Much slower than the old 3s sim because individual trades are pushed via
-- TradeOccurred and don't need a periodic tick to be visible.
task.spawn(function()
    while true do
        task.wait(5)
        GameEvents.MarketUpdate:FireAllClients(fullMarketSnapshot())
    end
end)

-- 24h volume decay so the "trending" signal cools off over time
task.spawn(function()
    while true do
        task.wait(60)
        for _, token in pairs(tokens) do
            token.volume24h = token.volume24h * 0.96
        end
    end
end)

-- ============ TOKEN PERSISTENCE LOOPS ============
-- (1) Save any coin whose state changed, on a steady cadence. Coins are never
--     removed from the store, so they remain tradable forever, in every server.
task.spawn(function()
    while true do
        task.wait(20)
        local toSave = {}
        for symbol in pairs(tokensDirty) do table.insert(toSave, symbol) end
        table.clear(tokensDirty)
        for _, symbol in ipairs(toSave) do
            persistToken(symbol)
            task.wait(0.2) -- spread DataStore writes to respect budgets
        end
    end
end)

-- (2) Cross-server discovery: pull coins launched on OTHER live servers so the
--     market is globally consistent without a restart. New symbols are merged
--     in and broadcast; existing coins are only refreshed if this server has no
--     local activity on them (local live state always wins to avoid clobbering
--     an in-progress trade).
task.spawn(function()
    while true do
        task.wait(30)
        local index
        local ok, res = pcall(function() return TOKEN_STORE:GetAsync(TOKEN_INDEX_KEY) end)
        if ok and type(res) == "table" then index = res end
        if index then
            local added = false
            for _, symbol in ipairs(index) do
                if not tokens[symbol] then
                    local t = loadTokenBySymbol(symbol)
                    if t then
                        tokens[symbol] = t
                        knownTokenSymbols[symbol] = true
                        if #t.priceHistory == 0 then
                            table.insert(t.priceHistory, (t.phase == "curve")
                                and BondingCurve.price(t.realSol, t.tokensSold)
                                or BondingCurve.lpPrice(t.lpSol, t.lpTokens))
                        end
                        added = true
                    end
                end
            end
            if added then
                GameEvents.MarketUpdate:FireAllClients(fullMarketSnapshot())
            end
        end
    end
end)

-- ============ ROL / USD PRICE ORACLE (2026-10-19) ============
-- ROL follows the real SOL/USD price: the server polls Coinbase spot (then Binance, then CoinGecko) every 60 s and
-- the rate glides toward it with a small wobble between polls. If no feed answers (HTTP off, outage) it random-walks
-- between $92 and $130 around $110 instead. Broadcast every 6 s. (rolUsdPrice is declared near the top.)
do
    local HttpService = game:GetService("HttpService")
    local rng = Random.new()
    local FEEDS = {
        { url = "https://api.coinbase.com/v2/prices/SOL-USD/spot", read = function(d) return d.data and tonumber(d.data.amount) end },
        { url = "https://api.binance.com/api/v3/ticker/price?symbol=SOLUSDT", read = function(d) return tonumber(d.price) end },
        { url = "https://api.coingecko.com/api/v3/simple/price?ids=solana&vs_currencies=usd", read = function(d) return d.solana and tonumber(d.solana.usd) end },
    }
    local live, liveAt = nil, -math.huge
    local ROL_MIN, ROL_MAX = 90, 150   -- user 2026-10-21: ROL follows SOL but stays between $90 and $150
    local function poll()
        for _, f in ipairs(FEEDS) do
            local ok, body = pcall(function() return HttpService:GetAsync(f.url, true) end)
            if ok then
                local ok2, d = pcall(function() return HttpService:JSONDecode(body) end)
                local v = ok2 and type(d) == "table" and f.read(d)
                if v and v > 1 and v < 100000 then live, liveAt = v, os.clock(); return end
            end
        end
    end
    task.spawn(function()
        while true do poll(); task.wait(60) end
    end)
    task.spawn(function()
        while true do
            task.wait(6)
            if live and os.clock() - liveAt < 300 then
                local target = live * (1 + (rng:NextNumber() - 0.5) * 0.004)
                rolUsdPrice = math.clamp(rolUsdPrice + (target - rolUsdPrice) * 0.35, ROL_MIN, ROL_MAX)
            else
                local pct = (rng:NextNumber() - 0.5) * 0.024
                local meanRevert = (120 - rolUsdPrice) * 0.03
                rolUsdPrice = math.clamp(rolUsdPrice * (1 + pct) + meanRevert, ROL_MIN, ROL_MAX)
            end
            rolUsdPrice = math.floor(rolUsdPrice * 100 + 0.5) / 100
            GameEvents.RolPriceUpdate:FireAllClients(rolUsdPrice)
        end
    end)
end

-- ============ GRADUATION ============
local function graduate(token)
    token.phase = "migrated"
    token.graduatedAt = os.time()
    token.lpSol = BondingCurve.LP_SEED_SOL
    token.lpTokens = BondingCurve.LP_TOKEN_RESERVE
    markTokenDirty(token.symbol)
    recordPriceTick(token)
    recordCandlePoint(token, tokenPrice(token), 0)
    GameEvents.Graduated:FireAllClients({
        symbol = token.symbol,
        name = token.name,
        graduatedAt = token.graduatedAt,
        snapshot = tokenSnapshot(token),
    })
end

-- ============ TRADING ============
-- Maintain a fixed-size sorted leaderboard (highest first). Used for top trades.
local TOP_TRADES_LEN = 10
local function insertTop(list, entry, keyFn)
    table.insert(list, entry)
    table.sort(list, function(a, b) return (keyFn(a)) > (keyFn(b)) end)
    while #list > TOP_TRADES_LEN do table.remove(list) end
end
local function recordTradeStats(data, side, symbol, solFlow, pnl)
    data.topVolTrades = data.topVolTrades or {}
    insertTop(data.topVolTrades,
        { symbol = symbol, side = side, sol = solFlow, t = os.time() },
        function(e) return e.sol or 0 end)
    if side == "buy" then
        data.totalBuyCount = (data.totalBuyCount or 0) + 1
        data.totalBoughtSol = (data.totalBoughtSol or 0) + solFlow
    else
        data.totalSellCount = (data.totalSellCount or 0) + 1
        data.totalSoldSol = (data.totalSoldSol or 0) + solFlow
        if pnl then
            data.lifetimePnl = (data.lifetimePnl or 0) + pnl
            data.topPnlTrades = data.topPnlTrades or {}
            insertTop(data.topPnlTrades,
                { symbol = symbol, pnl = pnl, sol = solFlow, t = os.time() },
                function(e) return e.pnl or 0 end)
        end
    end
end

-- ============ ROYALTY ACCRUAL (pump.fun Project Ascend-style) ============
-- 0.5% of every trade's ROL volume on a coin drips to its LAUNCHER as claimable
-- royalty ROL. Buyers/sellers are not the launcher: launchers earn passively as
-- their coin's volume grows. The launcher can later cash these out for Robux
-- via the Stonks T-shirt method (prestige tiers in the Royalties terminal tab).
-- Lifetime accrual is tracked separately for leaderboards; the per-symbol map
-- is what claims drain from.
local ROYALTY_RATE = 0.005

local function accrueRoyalty(token, tradeROL, traderId)
    if not token or not token.launcher or tradeROL <= 0 then return end
    local lid = token.launcher
    if traderId == lid then return end -- no royalty on your own trades (wash-trade guard)
    -- Skip if the launcher isn't in this server (they'll still get credit at
    -- save time via cross-server reconciliation — for now we only credit
    -- online launchers, which is the common case for active coins).
    local ldata = playerData[lid]
    local cut = tradeROL * ROYALTY_RATE
    if not ldata then
        -- creator offline or in another server (2026-10-20): the PulseSocial ledger keeps it until they claim
        if _G.RBXCreatorFeeOffline then _G.RBXCreatorFeeOffline(lid, token.symbol, cut) end
        return
    end
    ldata.royaltyROL = ldata.royaltyROL or {}
    ldata.royaltyROL[token.symbol] = (ldata.royaltyROL[token.symbol] or 0) + cut
    ldata.royaltyLifetime = (ldata.royaltyLifetime or 0) + cut
    ldata.creatorFeesLifetime = ldata.creatorFeesLifetime or {}
    ldata.creatorFeesLifetime[token.symbol] = (ldata.creatorFeesLifetime[token.symbol] or 0) + cut
    ldata.creatorFees = ldata.creatorFees or {}   -- what the Creator fees tab pays out (the royaltyROL map above is legacy, display only)
    ldata.creatorFees[token.symbol] = (ldata.creatorFees[token.symbol] or 0) + cut
end


-- action == "buy":  amount is fake-SOL the player wants to spend
-- action == "sell": amount is tokens the player wants to sell
local tradeCooldowns = {}
local BotHooks = {} -- set by BOT TRADERS below: frontRun(token, player, amount), ambient(token, size)
_G.RBXTrade = function(player, symbol, action, amount)   -- 2026-10-22: TrenchLife's sniper trades through this too
    local data = playerData[player.UserId]
    if not data then return end
    local nowClock = os.clock()
    if tradeCooldowns[player.UserId] and nowClock - tradeCooldowns[player.UserId] < 0.2 then return end
    tradeCooldowns[player.UserId] = nowClock

    local token = tokens[symbol]
    if not token then
        GameEvents.Notification:FireClient(player, "Invalid token.", Color3.fromRGB(255, 80, 80))
        return
    end

    amount = tonumber(amount) or 0
    if amount ~= amount or amount <= 0 or amount > 1e9 then
        GameEvents.Notification:FireClient(player, "Invalid amount.", Color3.fromRGB(255, 80, 80))
        return
    end

    if action == "buy" then
        if amount < MIN_TRADE_SOL then
            GameEvents.Notification:FireClient(player, "Min trade " .. MIN_TRADE_SOL, Color3.fromRGB(255, 80, 80))
            return
        end
        if data.money < amount then
            GameEvents.Notification:FireClient(player, "Insufficient funds.", Color3.fromRGB(255, 80, 80))
            return
        end
        if BotHooks.frontRun and not token.real then
            local ok, err = pcall(BotHooks.frontRun, token, player, amount)
            if not ok then warn("[Bots] frontRun: " .. tostring(err)) end
        end

        local tokensOut
        if token.phase == "curve" then
            tokensOut = BondingCurve.tokensOut(token.realSol, token.tokensSold, amount)
            if tokensOut <= 0 then
                GameEvents.Notification:FireClient(player, "Curve sold out.", Color3.fromRGB(255, 80, 80))
                return
            end
            token.realSol = token.realSol + amount
            token.tokensSold = token.tokensSold + tokensOut
        else
            tokensOut = BondingCurve.lpTokensOut(token.lpSol, token.lpTokens, amount)
            if tokensOut <= 0 then return end
            token.lpSol = token.lpSol + amount
            token.lpTokens = token.lpTokens - tokensOut
        end

        data.money = data.money - amount
        data.portfolio[symbol] = (data.portfolio[symbol] or 0) + tokensOut
        data.costBasis = data.costBasis or {}
        data.costBasis[symbol] = (data.costBasis[symbol] or 0) + amount
        -- per-coin totals for the instant trade panel (2026-10-23): ROL spent / received on this coin, never reduced
        data.coinFlow = data.coinFlow or {}
        local flow = data.coinFlow[symbol] or { b = 0, s = 0 }; flow.b += amount; data.coinFlow[symbol] = flow
        data.totalTraded = data.totalTraded + amount
        data.points = data.points + math.floor(amount * 0.5)
        accrueRoyalty(token, amount, player.UserId)

        adjustHolder(token, player.UserId, tokensOut)
        token.volume24h = token.volume24h + amount
        token.volumeAllTime = token.volumeAllTime + amount
        recordPriceTick(token)
        local candle, isNew = recordCandlePoint(token, tokenPrice(token), amount)
        GameEvents.CandleUpdate:FireAllClients(symbol, candle, isNew)
        if player.UserId == token.launcher then
            table.insert(token.devEvents, { t = os.time(), side = "buy", sol = amount })
        end
        table.insert(token.recentTrades, 1, {userId = player.UserId, userName = player.Name, side = "buy", sol = amount, time = os.time()})
        if #token.recentTrades > 30 then token.recentTrades[31] = nil end
        recordTradeStats(data, "buy", symbol, amount, nil)

        if token.phase == "curve" and (os.time() - token.launchedAt) <= SNIPER_WINDOW then
            token.sniperCount = token.sniperCount + 1
        end

        GameEvents.Notification:FireClient(player,
            string.format("Bought %s %s for %.2f", formatTokens(tokensOut), symbol, amount),
            Color3.fromRGB(80, 255, 120))
        GameEvents.TradeOccurred:FireAllClients({
            symbol = symbol, side = "buy", sol = amount, tokens = tokensOut,
            who = player.Name, uid = player.UserId, t = os.time(), snapshot = tokenSnapshot(token),
        })

        if token.phase == "curve" and not token.real and BondingCurve.canGraduate(token.realSol) then
            graduate(token)
        end

    elseif action == "sell" then
        local held = data.portfolio[symbol] or 0
        if amount > held then
            GameEvents.Notification:FireClient(player, "You only have " .. math.floor(held) .. " " .. symbol, Color3.fromRGB(255, 80, 80))
            return
        end
        if amount < MIN_TRADE_TOKENS then return end

        local solOut
        if token.phase == "curve" then
            solOut = BondingCurve.solOut(token.realSol, token.tokensSold, amount, token.real ~= nil)
            if solOut <= 0 then return end
            token.realSol = math.max(0, token.realSol - solOut)
            token.tokensSold = math.max(0, token.tokensSold - amount)
        else
            solOut = BondingCurve.lpSolOut(token.lpSol, token.lpTokens, amount)
            if solOut <= 0 then return end
            token.lpSol = math.max(0, token.lpSol - solOut)
            token.lpTokens = token.lpTokens + amount
        end

        data.money = data.money + solOut
        data.portfolio[symbol] = held - amount
        data.costBasis = data.costBasis or {}
        data.exitBasis = data.exitBasis or {}
        data.exitTokens = data.exitTokens or {}
        data.exitBasis[symbol]  = (data.exitBasis[symbol]  or 0) + solOut
        data.exitTokens[symbol] = (data.exitTokens[symbol] or 0) + amount
        data.coinFlow = data.coinFlow or {}
        local flow = data.coinFlow[symbol] or { b = 0, s = 0 }; flow.s += solOut; data.coinFlow[symbol] = flow
        local entryBefore = held > 0 and (data.costBasis[symbol] or 0) / held or nil   -- (2026-10-24) kept for the chart after a full sell
        local sellPnl = 0
        do
            local basis = data.costBasis[symbol] or 0
            if held > 0 then
                local fractionSold = amount / held
                local basisRemoved = basis * fractionSold
                data.costBasis[symbol] = basis - basisRemoved
                sellPnl = solOut - basisRemoved
            end
        end
        if data.portfolio[symbol] <= 0 then
            -- keep the closed position's average entry / exit so the chart still shows them after a full sell (user 2026-10-24);
            -- the 60 most recent closes are kept
            data.closedPos = data.closedPos or {}
            local xtok = data.exitTokens[symbol] or 0
            data.closedPos[symbol] = { e = entryBefore, x = xtok > 0 and (data.exitBasis[symbol] or 0) / xtok or nil, t = os.time() }
            local nClosed, oldK, oldT = 0, nil, math.huge
            for k, v in pairs(data.closedPos) do
                nClosed += 1
                local vt = type(v) == "table" and (v.t or 0) or -1
                if vt < oldT then oldK, oldT = k, vt end
            end
            if nClosed > 60 and oldK then data.closedPos[oldK] = nil end
            data.portfolio[symbol] = nil
            data.costBasis[symbol] = nil
            -- Position fully closed: clear the avg exit so a future re-entry starts fresh.
            data.exitBasis[symbol] = nil
            data.exitTokens[symbol] = nil
        end
        data.totalTraded = data.totalTraded + solOut
        data.points = data.points + math.floor(solOut * 0.3)
        accrueRoyalty(token, solOut, player.UserId)

        adjustHolder(token, player.UserId, -amount)
        token.volume24h = token.volume24h + solOut
        token.volumeAllTime = token.volumeAllTime + solOut
        recordPriceTick(token)
        local candle, isNew = recordCandlePoint(token, tokenPrice(token), solOut)
        GameEvents.CandleUpdate:FireAllClients(symbol, candle, isNew)
        if player.UserId == token.launcher then
            table.insert(token.devEvents, { t = os.time(), side = "sell", sol = solOut })
        end
        table.insert(token.recentTrades, 1, {userId = player.UserId, userName = player.Name, side = "sell", sol = solOut, time = os.time()})
        if #token.recentTrades > 30 then token.recentTrades[31] = nil end
        recordTradeStats(data, "sell", symbol, solOut, sellPnl)

        GameEvents.Notification:FireClient(player,
            string.format("Sold %s %s for %.2f", formatTokens(amount), symbol, solOut),
            Color3.fromRGB(80, 255, 120))
        GameEvents.TradeOccurred:FireAllClients({
            symbol = symbol, side = "sell", sol = solOut, tokens = amount,
            who = player.Name, uid = player.UserId, t = os.time(), snapshot = tokenSnapshot(token),
        })
    end

    GameEvents.UpdateStats:FireClient(player, data.money, data.points, rankOf(data), data.dollars)
end
GameEvents.TradeCoin.OnServerEvent:Connect(function(...) _G.RBXTrade(...) end)

-- ============ LAUNCH COIN ============
-- Optional devBuySol parameter: the launcher can bundle a dev buy with the
-- launch tx (pump.fun convention). This is what builds initial "dev holding %".
local launchCooldowns = {}
GameEvents.LaunchCoin.OnServerEvent:Connect(function(player, coinName, symbol, devBuySol, iconSeed, tweet)
    local data = playerData[player.UserId]
    if not data then return end
    if launchCooldowns[player.UserId] and os.clock() - launchCooldowns[player.UserId] < 5 then
        GameEvents.Notification:FireClient(player, "Slow down — one launch every 5s.", Color3.fromRGB(255, 200, 80))
        return
    end
    launchCooldowns[player.UserId] = os.clock()

    local launchCost = GameData.LaunchFee or 0.5

    -- NO LAUNCH FILTERS (user, 2026-10-17): any ticker and name, any characters, any length, and tickers may
    -- repeat (pump.fun-style: the CA is what's unique). Nothing here rejects a launch. Roblox's own text
    -- filter still runs because Roblox requires it for text other players see, but it only masks words
    -- the way chat does; it never blocks the launch.
    local INVIS = { "\u{200B}", "\u{2060}" }   -- zero-width in every UI font (checked); reserved for duplicate keys
    local function clean(v) v = type(v) == "string" and v or ""; for _, z in ipairs(INVIS) do v = v:gsub(z, "") end; return (v:gsub("^%s+", ""):gsub("%s+$", "")) end
    local function utf8cut(str, maxChars, maxBytes)
        local out, nChars = {}, 0
        for _, cp in utf8.codes(str) do
            local ch = utf8.char(cp)
            if nChars >= maxChars or #table.concat(out) + #ch > maxBytes then break end
            table.insert(out, ch); nChars += 1
        end
        return table.concat(out)
    end
    coinName = clean(coinName)
    symbol = clean(symbol):gsub("%s+", ""):upper()
    if not utf8.len(coinName) then coinName = coinName:gsub("[\128-\255]", "") end   -- drop broken UTF-8 bytes
    if not utf8.len(symbol) then symbol = symbol:gsub("[\128-\255]", "") end
    if symbol == "" then
        local initials = coinName:upper():gsub("[^%w]", "")
        symbol = initials ~= "" and initials:sub(1, 6) or "COIN"
    end
    if coinName == "" then coinName = symbol end
    -- soft caps only (silent): keep Pulse rows readable and DataStore keys ("t_" .. key) under 50 bytes
    symbol = utf8cut(symbol, 12, 30)
    coinName = utf8cut(coinName, 32, 120)
    local function filteredText(text)
        local ok, out = pcall(function()
            local res = TextService:FilterStringAsync(text, player.UserId, Enum.TextFilterContext.PublicChat)
            return res:GetNonChatStringForBroadcastAsync()
        end)
        if ok and type(out) == "string" and out ~= "" then return out end
        return text
    end
    coinName = filteredText(coinName)
    symbol = filteredText(symbol)

    devBuySol = tonumber(devBuySol) or 0
    if devBuySol ~= devBuySol or devBuySol < 0 or devBuySol > 1e6 then devBuySol = 0 end

    iconSeed = tonumber(iconSeed)
    if not iconSeed or iconSeed ~= iconSeed then
        iconSeed = math.random(1, 2^31 - 1)
    end
    iconSeed = math.floor(iconSeed) % (2^31)
    if iconSeed < 1 then iconSeed = 1 end
    local iconHue = (iconSeed * 137) % 360
    local iconHue2 = (iconSeed * 73 + 180) % 360

    local totalCost = launchCost + devBuySol
    if data.money < totalCost then
        GameEvents.Notification:FireClient(player, "Need " .. totalCost .. " for launch + dev buy", Color3.fromRGB(255, 80, 80))
        return
    end

    -- same ticker as an existing coin: keep the visible ticker, make the internal key unique with zero-width marks
    do
        local base, n = symbol, 0
        local key = base
        while tokens[key] or knownTokenSymbols[key] do
            n += 1
            local suffix, m = "", n
            repeat m -= 1; suffix ..= INVIS[(m % 2) + 1]; m //= 2 until m == 0
            key = base .. suffix
            if #("t_" .. key) > 50 then base = utf8cut(base, math.max(1, (utf8.len(base) or 2) - 1), #base - 1); n = 0; key = base end
        end
        symbol = key
    end

    data.money = data.money - totalCost
    data.points = data.points + 50

    -- Tweet/lore field — optional, capped at 200 chars, run through the same
    -- filter as the name. If the filter chews it up, drop it rather than
    -- rejecting the whole launch.
    local cleanTweet = ""
    if type(tweet) == "string" and #tweet > 0 then
        local trimmed = string.sub(tweet, 1, 200)
        cleanTweet = filteredText(trimmed)
    end

    local linkedPost = _G.RBXTakeLinkedPost and _G.RBXTakeLinkedPost(player) or nil   -- PulseSocial (2026-10-20)
    if cleanTweet == "" and linkedPost then cleanTweet = linkedPost.text end
    local devInfo = _G.RBXDevInfo and _G.RBXDevInfo(player) or nil
    local token = newToken({
        symbol = symbol,
        name = coinName,
        launcher = player.UserId,
        launcherName = player.Name,
        launchedAt = os.time(),
        iconSeed = iconSeed,
        iconHue = iconHue,
        iconHue2 = iconHue2,
        tweet = cleanTweet,
        post = linkedPost,
        devInfo = devInfo,
    })
    tokens[symbol] = token
    recordPriceTick(token)
    recordCandlePoint(token, tokenPrice(token), 0)

    -- Optional dev buy bundled with the launch
    if devBuySol > 0 then
        local devTokens = BondingCurve.tokensOut(0, 0, devBuySol)
        token.realSol = devBuySol
        token.tokensSold = devTokens
        adjustHolder(token, player.UserId, devTokens)
        data.portfolio[symbol] = (data.portfolio[symbol] or 0) + devTokens
        data.costBasis = data.costBasis or {}
        data.costBasis[symbol] = (data.costBasis[symbol] or 0) + devBuySol
        token.volume24h = token.volume24h + devBuySol
        token.volumeAllTime = token.volumeAllTime + devBuySol
        recordPriceTick(token)
        recordCandlePoint(token, tokenPrice(token), devBuySol)
        table.insert(token.devEvents, { t = os.time(), side = "buy", sol = devBuySol })
        table.insert(token.recentTrades, 1, {userId = player.UserId, userName = player.Name, side = "buy", sol = devBuySol, time = os.time()})
    end

    GameEvents.LaunchedCoin:FireAllClients({
        symbol = symbol,
        snapshot = tokenSnapshot(token),
    })
    -- Persist immediately so the coin exists globally and other servers discover it.
    markTokenDirty(symbol)
    task.spawn(persistToken, symbol)
    GameEvents.Notification:FireClient(player, "Launched " .. symbol .. " on RBXfun!", Color3.fromRGB(120, 180, 255))
    GameEvents.UpdateStats:FireClient(player, data.money, data.points, rankOf(data), data.dollars)
end)

-- ============ LIGHT BOT VOLUME ============
-- In quiet servers we nudge existing player coins so charts breathe and the
-- Pulse feed feels alive. Bots NEVER launch a coin and NEVER touch coins
-- younger than SNIPER_WINDOW. They only buy small amounts (1-way) so we
-- don't fabricate tokens from nowhere.
local BOT_NAMES = {
    "jakefromsf","crypt0bro","wifguy","apefarm","9mm","pumphunter","gemwatcher",
    "laplady","wndr","ssol_dev","hodlqueen","baggz","sniperboi","fadedex","mochaape",
}

local function pickRandomTradeableCoin()
    local eligible = {}
    local now = os.time()
    for _, t in pairs(tokens) do
        if not t.real and (now - t.launchedAt) > SNIPER_WINDOW then
            table.insert(eligible, t)
        end
    end
    if #eligible == 0 then return nil end
    return eligible[math.random(1, #eligible)]
end

task.spawn(function()
    while true do
        local human = #Players:GetPlayers()
        local quiet = human < 4
        task.wait(quiet and math.random(8, 20) or math.random(30, 90))

        if not quiet then continue end
        local token = pickRandomTradeableCoin()
        if not token then continue end

        local botName = BOT_NAMES[math.random(1, #BOT_NAMES)]
        local size = math.random() * 0.07 + 0.01 -- 0.01 to 0.08 (bots stay small next to real players)
        if BotHooks.ambient then
            pcall(BotHooks.ambient, token, size)
            continue
        end

        local tokensOut
        if token.phase == "curve" then
            tokensOut = BondingCurve.tokensOut(token.realSol, token.tokensSold, size)
            if tokensOut <= 0 then continue end
            token.realSol = token.realSol + size
            token.tokensSold = token.tokensSold + tokensOut
        else
            tokensOut = BondingCurve.lpTokensOut(token.lpSol, token.lpTokens, size)
            if tokensOut <= 0 then continue end
            token.lpSol = token.lpSol + size
            token.lpTokens = token.lpTokens - tokensOut
        end
        token.volume24h = token.volume24h + size
        token.volumeAllTime = token.volumeAllTime + size
        recordPriceTick(token)
        local candle, isNew = recordCandlePoint(token, tokenPrice(token), size)
        GameEvents.CandleUpdate:FireAllClients(token.symbol, candle, isNew)

        GameEvents.TradeOccurred:FireAllClients({
            symbol = token.symbol, side = "buy", sol = size, tokens = tokensOut,
            who = botName, t = os.time(), snapshot = tokenSnapshot(token), bot = true,
        })

        if token.phase == "curve" and not token.real and BondingCurve.canGraduate(token.realSol) then
            graduate(token)
        end
    end
end)

-- ============ BOT TRADERS (quiet servers: fewer than 4 players) ============
-- Bots are real holders (userIds -1001..-1015, named from BOT_NAMES) trading on the same curve as
-- players. In quiet servers they front-run human buys (some sandwich straight back out), ape coins
-- in waves, and rug their bags whenever. They only ever sell tokens they bought, so nothing is
-- minted from nowhere, and bot volume pays no royalties.
do
    local QUIET_BELOW = 4
    local function quiet() return #Players:GetPlayers() < QUIET_BELOW end
    local function isBot(uid) return type(uid) == "number" and uid <= -1001 and uid >= -1000 - #BOT_NAMES end
    local function randomBot() return -1000 - math.random(1, #BOT_NAMES) end
    local function botName(id) return BOT_NAMES[(-id - 1000 - 1) % #BOT_NAMES + 1] end
    local entryPx = {} -- [symbol][botId] = average entry price this server has seen (drives take-profit rugs)

    local function publish(token, side, sol, amt, id)
        token.volume24h = token.volume24h + sol
        token.volumeAllTime = token.volumeAllTime + sol
        recordPriceTick(token)
        local candle, isNew = recordCandlePoint(token, tokenPrice(token), sol)
        GameEvents.CandleUpdate:FireAllClients(token.symbol, candle, isNew)
        table.insert(token.recentTrades, 1, { userId = id, userName = botName(id), side = side, sol = sol, time = os.time() })
        if #token.recentTrades > 30 then token.recentTrades[31] = nil end
        GameEvents.TradeOccurred:FireAllClients({
            symbol = token.symbol, side = side, sol = sol, tokens = amt,
            who = botName(id), t = os.time(), snapshot = tokenSnapshot(token), bot = true,
        })
        markTokenDirty(token.symbol)
    end

    local humanIn = {} -- [symbol] = ROL real players have bought this server
    local function botStake(token)
        local px, v = tokenPrice(token), 0
        for uid, amt in pairs(token.holders) do if isBot(uid) then v += amt * px end end
        return v
    end
    local function botBuy(token, id, sol)
        if not token then return 0 end
        local cap = 0.4 + 0.15 * (humanIn[token.symbol] or 0)
        sol = math.min(sol, cap - botStake(token))
        if sol < MIN_TRADE_SOL then return 0 end
        local out
        if token.phase == "curve" then
            out = BondingCurve.tokensOut(token.realSol, token.tokensSold, sol)
            if out <= 0 then return 0 end
            token.realSol = token.realSol + sol
            token.tokensSold = token.tokensSold + out
        else
            out = BondingCurve.lpTokensOut(token.lpSol, token.lpTokens, sol)
            if out <= 0 then return 0 end
            token.lpSol = token.lpSol + sol
            token.lpTokens = token.lpTokens - out
        end
        local prev = token.holders[id] or 0
        adjustHolder(token, id, out)
        local e = entryPx[token.symbol] or {}
        entryPx[token.symbol] = e
        local px = sol / out
        e[id] = ((e[id] or px) * prev + px * out) / (prev + out)
        publish(token, "buy", sol, out, id)
        if token.phase == "curve" and not token.real and BondingCurve.canGraduate(token.realSol) then graduate(token) end
        return out
    end

    local function botSell(token, id, amt)
        local held = token.holders[id] or 0
        amt = math.min(amt, held)
        if amt < MIN_TRADE_TOKENS then return 0 end
        local sol
        if token.phase == "curve" then
            sol = BondingCurve.solOut(token.realSol, token.tokensSold, amt)
            if sol <= 0 then return 0 end
            token.realSol = math.max(0, token.realSol - sol)
            token.tokensSold = math.max(0, token.tokensSold - amt)
        else
            sol = BondingCurve.lpSolOut(token.lpSol, token.lpTokens, amt)
            if sol <= 0 then return 0 end
            token.lpSol = math.max(0, token.lpSol - sol)
            token.lpTokens = token.lpTokens + amt
        end
        adjustHolder(token, id, -amt)
        if not token.holders[id] and entryPx[token.symbol] then entryPx[token.symbol][id] = nil end
        publish(token, "sell", sol, amt, id)
        return sol
    end

    local function humanHolds(token)
        for uid, amt in pairs(token.holders) do
            if not isBot(uid) and amt > 0 then return true end
        end
        return false
    end
    local function bagsOf(token)
        local list = {}
        for uid, amt in pairs(token.holders) do
            if isBot(uid) and amt >= MIN_TRADE_TOKENS then table.insert(list, uid) end
        end
        return list
    end
    local function pickCoin(preferHeld)
        local pool, now = {}, os.time()
        for _, t in pairs(tokens) do
            if not t.real and now - (t.launchedAt or 0) > SNIPER_WINDOW then
                local w = (preferHeld and humanHolds(t)) and 4 or 1
                for _ = 1, w do table.insert(pool, t) end
            end
        end
        return #pool > 0 and pool[math.random(1, #pool)] or nil
    end

    -- a bot buy lands right before the player's (same handler, so it fills first)
    BotHooks.frontRun = function(token, player, amount)
        humanIn[token.symbol] = (humanIn[token.symbol] or 0) + amount
        if not quiet() or math.random() > 0.3 then return end
        local id = randomBot()
        local got = botBuy(token, id, math.clamp(amount * (0.05 + math.random() * 0.13), 0.02, 0.6))
        if got <= 0 then return end
        if math.random() < 0.45 then -- sandwich: dump straight back into the buyer's pump
            task.delay(1.5 + math.random() * 6, function()
                if tokens[token.symbol] == token then botSell(token, id, got) end
            end)
        end
    end

    -- ambient flow: small buys, and now and then a bot trims its bag
    BotHooks.ambient = function(token, size)
        local bags = bagsOf(token)
        if #bags > 0 and math.random() < 0.35 then
            local id = bags[math.random(1, #bags)]
            botSell(token, id, (token.holders[id] or 0) * (0.15 + math.random() * 0.5))
        else
            botBuy(token, randomBot(), size)
        end
    end

    -- pump waves: a few bots ape one coin over ~10 s (coins players hold are 4x likelier)
    task.spawn(function()
        while true do
            task.wait(math.random(60, 150))
            if quiet() then
                local token = pickCoin(true)
                if token then
                    for _ = 1, math.random(2, 4) do
                        if tokens[token.symbol] ~= token then break end
                        botBuy(token, randomBot(), 0.02 + math.random() ^ 2 * 0.13)
                        task.wait(0.6 + math.random() * 2.2)
                    end
                end
            end
        end
    end)

    -- rugs, whenever: bots holding a coin dump their whole bag, alone or bundled together.
    -- Likelier when they're up 30%+ or a player is holding the coin.
    task.spawn(function()
        while true do
            task.wait(math.random(15, 40))
            if quiet() then
                local list = {}
                for _, t in pairs(tokens) do table.insert(list, t) end
                for _, token in ipairs(list) do
                    local bags = bagsOf(token)
                    if #bags > 0 then
                        local px, e, up = tokenPrice(token), entryPx[token.symbol] or {}, false
                        for _, id in ipairs(bags) do
                            if e[id] and px > e[id] * 1.3 then up = true end
                        end
                        local chance = 0.07 + (up and 0.25 or 0) + (humanHolds(token) and 0.08 or 0)
                        if math.random() < chance then
                            local bundle = math.random() < 0.5
                            for _, id in ipairs(bags) do
                                if bundle or math.random() < 0.5 then
                                    local chunks = math.random(1, 3)
                                    local each = (token.holders[id] or 0) / chunks
                                    for k = 1, chunks do
                                        botSell(token, id, k == chunks and (token.holders[id] or 0) or each)
                                        task.wait(0.15 + math.random() * 0.5)
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
    end)
end

-- ============ TWEET HYPE HOOK ============
-- Called from the PhoneTweet handler below when a tweet mentions $TICKER.
-- Bumps tweet count, refreshes lastTweetAt, broadcasts so Pulse can mark
-- the card as trending.
local function noteTweetMention(symbol)
    local token = tokens[symbol]
    if not token then return end
    token.tweetCount = token.tweetCount + 1
    token.lastTweetAt = os.time()
    GameEvents.TweetMentionedCoin:FireAllClients({
        symbol = symbol,
        tweetCount = token.tweetCount,
        lastTweetAt = token.lastTweetAt,
    })
end

-- ============ PHONE SYSTEM ============
-- Helper: filter user-generated text using Roblox TextService (TOS-compliant)
local function filterText(text, fromUserId)
	local success, result = pcall(function()
		local filterResult = TextService:FilterStringAsync(text, fromUserId, Enum.TextFilterContext.PublicChat)
		return filterResult:GetNonChatStringForBroadcastAsync()
	end)
	if success then
		return result
	else
		-- If filtering fails, return nil so the caller can reject the message
		-- Never display unfiltered user-generated text
		return nil
	end
end

-- PhoneGetMessages: returns messages for this player
GameEvents.PhoneGetMessages.OnServerInvoke = function(player)
    return phoneMessages[player.UserId] or {}
end

-- PhoneGetTweets: returns all tweets
GameEvents.PhoneGetTweets.OnServerInvoke = function(player)
    return phoneTweets
end

-- PhoneMessage: player sends a message to another player
GameEvents.PhoneMessage.OnServerEvent:Connect(function(player, targetUserId, text)
    if not targetUserId or not text then return end
    local trimmed = string.sub(tostring(text), 1, 200)
    if #trimmed == 0 then return end

    -- Filter the message text for TOS compliance
    local filteredText = filterText(trimmed, player.UserId)
    if not filteredText then
        GameEvents.Notification:FireClient(player, "Message could not be sent.", Color3.fromRGB(255, 80, 80))
        return
    end

    local targetPlayer = Players:GetPlayerByUserId(targetUserId)
    if not targetPlayer then
        GameEvents.Notification:FireClient(player, "Player not found.", Color3.fromRGB(255, 80, 80))
        return
    end

    local msg = {
        from = player.UserId,
        fromName = player.Name,
        to = targetUserId,
        toName = targetPlayer.Name,
        text = filteredText,
        time = os.time(),
        id = string.format("%d-%d-%d", player.UserId, math.floor(os.clock() * 1e6), math.random(1, 1e6)),   -- unique: the same text twice in one second is two messages
    }

    if not phoneMessages[targetUserId] then
        phoneMessages[targetUserId] = {}
    end
    table.insert(phoneMessages[targetUserId], msg)
    -- Keep max 50 messages per player
    if #phoneMessages[targetUserId] > 50 then
        table.remove(phoneMessages[targetUserId], 1)
    end

    -- Also store on sender side so it appears in their conversation history
    if not phoneMessages[player.UserId] then
        phoneMessages[player.UserId] = {}
    end
    table.insert(phoneMessages[player.UserId], msg)
    if #phoneMessages[player.UserId] > 50 then
        table.remove(phoneMessages[player.UserId], 1)
    end

    -- Echo back to the sender so their UI shows the outgoing message immediately
    GameEvents.PhoneMessage:FireClient(player, msg)
    -- Notify recipient in real-time
    GameEvents.PhoneMessage:FireClient(targetPlayer, msg)
end)

-- PhoneTweet: player posts a tweet
GameEvents.PhoneTweet.OnServerEvent:Connect(function(player, action, data)
    if action == "post" then
        local text = data
        if not text then return end
        local trimmed = string.sub(tostring(text), 1, 280)
        if #trimmed == 0 then return end

        -- Filter the tweet text for TOS compliance
        local filteredText = filterText(trimmed, player.UserId)
        if not filteredText then
            GameEvents.Notification:FireClient(player, "Tweet could not be posted.", Color3.fromRGB(255, 80, 80))
            return
        end

        local tweet = {
            index = nextTweetIndex,
            author = player.UserId,
            authorName = player.Name,
            text = filteredText,
            time = os.time(),
            likes = 0,
        }
        phoneTweets[nextTweetIndex] = tweet
        tweetLikes[nextTweetIndex] = {}
        nextTweetIndex = nextTweetIndex + 1

        -- Keep max 100 tweets
        local keys = {}
        for k in pairs(phoneTweets) do table.insert(keys, k) end
        if #keys > 100 then
            table.sort(keys)
            phoneTweets[keys[1]] = nil
            tweetLikes[keys[1]] = nil
        end

        GameEvents.Notification:FireClient(player, "Tweet posted!", Color3.fromRGB(80, 255, 120))
        -- Broadcast new tweet to all clients
        GameEvents.PhoneTweet:FireAllClients("new", tweet)

        -- Hype hook: scan tweet for $TICKER mentions and bump trending signal
        local seen = {}
        for sym in string.gmatch(filteredText, "%$([A-Z0-9]+)") do
            if #sym >= 2 and #sym <= 6 and not seen[sym] then
                seen[sym] = true
                noteTweetMention(sym)
            end
        end

    elseif action == "like" then
        local tweetIndex = data
        if not tweetIndex or not phoneTweets[tweetIndex] then return end
        if not tweetLikes[tweetIndex] then tweetLikes[tweetIndex] = {} end

        if not tweetLikes[tweetIndex][player.UserId] then
            tweetLikes[tweetIndex][player.UserId] = true
            phoneTweets[tweetIndex].likes = (phoneTweets[tweetIndex].likes or 0) + 1
            GameEvents.PhoneTweet:FireAllClients("like", {index = tweetIndex, likes = phoneTweets[tweetIndex].likes})
        end
    end
end)

-- ============ PROXIMITY PROMPTS (SERVER-SIDE) ============
local function createProximityPrompts()
    local world = game.Workspace:FindFirstChild("World")
    if not world then return end

    -- PC Station prompts
    local cafe = world:FindFirstChild("InternetCafe")
    if cafe then
        local pcs = cafe:FindFirstChild("PCStations")
        if pcs then
            for _, station in pcs:GetChildren() do
                local interactPoint = station:FindFirstChild("InteractPoint")
                if interactPoint and not interactPoint:FindFirstChildOfClass("ProximityPrompt") then
                    local prompt = Instance.new("ProximityPrompt")
                    prompt.Name = "PCPrompt"
                    prompt.ActionText = "Use PC"
                    prompt.ObjectText = "Station " .. (station.Name:match("%d+") or "?")
                    prompt.MaxActivationDistance = 12
                    prompt.HoldDuration = 0
                    prompt.RequiresLineOfSight = false
                    prompt.KeyboardKeyCode = Enum.KeyCode.E
                    prompt.Parent = interactPoint
                end
            end
        end
    end

    -- House prompts
    local houses = world:FindFirstChild("Houses")
    if houses then
        for _, house in houses:GetChildren() do
            local buyPoint = house:FindFirstChild("BuyPoint")
            if buyPoint and not buyPoint:FindFirstChildOfClass("ProximityPrompt") then
                local price = buyPoint:GetAttribute("Price") or 0
                local houseName = buyPoint:GetAttribute("HouseName") or "House"
                local houseId = buyPoint:GetAttribute("HouseId") or 1

                local prompt = Instance.new("ProximityPrompt")
                prompt.Name = "HousePrompt"
                prompt.ActionText = "Buy"
                prompt.ObjectText = houseName .. " - $" .. price
                prompt.MaxActivationDistance = 12
                prompt.HoldDuration = 0
                prompt.RequiresLineOfSight = false
                prompt.KeyboardKeyCode = Enum.KeyCode.E
                prompt.Parent = buyPoint
            end
        end
    end

end

-- Create prompts after a brief delay for world loading
task.spawn(function()
    task.wait(3)
    createProximityPrompts()
end)

-- ============ PC SITTING ============
GameEvents.SitAtPC.OnServerEvent:Connect(function(player, stationId)
    local data = playerData[player.UserId]
    if data then
        data.currentPC = stationId
    end
end)

GameEvents.LeavePC.OnServerEvent:Connect(function(player)
    local data = playerData[player.UserId]
    if data then
        data.currentPC = nil
    end
end)

-- ============ LEADERBOARD ============
local function setupLeaderboard(player)
    local leaderstats = Instance.new("Folder")
    leaderstats.Name = "leaderstats"
    leaderstats.Parent = player

    local moneyStat = Instance.new("IntValue")
    moneyStat.Name = "Rolana"
    moneyStat.Value = playerData[player.UserId] and playerData[player.UserId].money or GameData.StartingMoney
    moneyStat.Parent = leaderstats

    local dollarsStat = Instance.new("IntValue")
    dollarsStat.Name = "$"
    dollarsStat.Value = playerData[player.UserId] and (playerData[player.UserId].dollars or 0) or 0
    dollarsStat.Parent = leaderstats

    local savingsStat = Instance.new("IntValue")
    savingsStat.Name = "Savings"
    savingsStat.Value = playerData[player.UserId] and (playerData[player.UserId].savings or 0) or 0
    savingsStat.Parent = leaderstats
end

-- Keep leaderstats synced
task.spawn(function()
    while true do
        task.wait(2)
        for _, player in Players:GetPlayers() do
            local data = playerData[player.UserId]
            if data then
                local ls = player:FindFirstChild("leaderstats")
                if ls then
                    local m = ls:FindFirstChild("Rolana")
                    local d = ls:FindFirstChild("$")
                    local s = ls:FindFirstChild("Savings")
                    if m then m.Value = data.money end
                    if d then d.Value = data.dollars or 0 end
                    if s then s.Value = data.savings or 0 end
                end
                -- TC board (2026-10-23): the Tab leaderboard (StarterPlayerScripts.PlayerBoard) reads these
                player:SetAttribute("Rank", rankOf(data))
                player:SetAttribute("ROL", math.floor((data.money or 0) * 100 + 0.5) / 100)
                player:SetAttribute("Cash", math.floor(data.dollars or 0))
                player:SetAttribute("Bank", math.floor(data.savings or 0))
                player:SetAttribute("NetWorth", math.floor(netWorth(data)))
            end
        end
    end
end)

-- ============ DAY/NIGHT + WEATHER (heavy gloom; the sun only glows through) ============
-- Server-authoritative lighting. Even "Clear" is a broken grey sky: desaturated, cool, dark ambient,
-- heavy haze. The sun keeps a warm glare halo, shafts through cloud gaps and blooming glints on
-- glass/metal, strongest at the low-sun hours. Overcast/rain blend in by weather weight.
-- Sun rises 6:00 and sets 18:00 in Roblox; keyframes are timed to that (golden hour ~17:24, blue hour ~18:36).
-- Weather is published as workspace attribute "Weather" (Clear / Overcast / Rain) for client effects.
local DAY_LENGTH = 720         -- real seconds per in-game day (12 min; was 24, user 2026-10-24: time moves faster)
local TICK       = 0.5
local START_TIME = 9.5

local function C(r, g, b) return {r, g, b} end
-- t, br=Brightness, exp=Exposure, oa=OutdoorAmbient, am=Ambient,
-- ad/ao/ac/adc/gl/hz = Atmosphere Density/Offset/Color/Decay/Glare/Haze,
-- bi/bs/bt = Bloom, ccb/ccc/ccs/cct = ColorCorrection, sr = SunRays intensity
local KF = {
	{t=0,    br=0.90, exp=-0.30, oa=C(64,72,94),   am=C(40,44,58),  ad=0.34, ao=0.12, ac=C(58,66,88),    adc=C(30,34,48),  gl=0,    hz=1.6, bi=0.45, bs=30, bt=0.80, ccb=-0.02, ccc=0.16, ccs=-0.34, cct=C(190,202,230), sr=0},
	{t=5.0,  br=0.85, exp=-0.34, oa=C(70,76,96),   am=C(42,46,58),  ad=0.40, ao=0.12, ac=C(78,84,104),   adc=C(44,48,62),  gl=0,    hz=2.4, bi=0.40, bs=30, bt=0.85, ccb=-0.02, ccc=0.17, ccs=-0.36, cct=C(200,208,228), sr=0},
	{t=6.3,  br=1.10, exp=-0.40, oa=C(96,88,86),   am=C(48,46,48),  ad=0.48, ao=0.12, ac=C(150,130,116), adc=C(80,70,66),  gl=0.8,  hz=3.8, bi=0.32, bs=28, bt=1.10, ccb=-0.03, ccc=0.20, ccs=-0.35, cct=C(226,214,206), sr=0.10},
	{t=8.5,  br=1.50, exp=-0.32, oa=C(82,86,94),   am=C(46,48,54),  ad=0.46, ao=0.12, ac=C(122,124,128), adc=C(68,70,74),  gl=0.35, hz=3.6, bi=0.28, bs=26, bt=1.40, ccb=-0.04, ccc=0.20, ccs=-0.45, cct=C(214,216,220), sr=0.06},
	{t=12.5, br=1.55, exp=-0.30, oa=C(84,88,96),   am=C(46,48,54),  ad=0.46, ao=0.12, ac=C(124,126,130), adc=C(68,70,74),  gl=0.35, hz=3.6, bi=0.28, bs=26, bt=1.40, ccb=-0.04, ccc=0.20, ccs=-0.46, cct=C(214,216,220), sr=0.06},
	{t=16.2, br=1.40, exp=-0.34, oa=C(86,84,90),   am=C(46,46,52),  ad=0.47, ao=0.12, ac=C(128,126,128), adc=C(72,70,72),  gl=0.45, hz=3.7, bi=0.30, bs=26, bt=1.30, ccb=-0.04, ccc=0.20, ccs=-0.42, cct=C(218,216,218), sr=0.08},
	{t=17.4, br=1.20, exp=-0.36, oa=C(104,86,80),  am=C(50,44,46),  ad=0.48, ao=0.12, ac=C(160,128,108), adc=C(86,66,60),  gl=1.0,  hz=3.8, bi=0.34, bs=28, bt=1.15, ccb=-0.03, ccc=0.20, ccs=-0.30, cct=C(236,214,196), sr=0.12},
	{t=18.6, br=0.85, exp=-0.32, oa=C(70,74,96),   am=C(42,44,58),  ad=0.38, ao=0.12, ac=C(66,70,92),    adc=C(36,38,54),  gl=0,    hz=2.0, bi=0.42, bs=30, bt=0.85, ccb=-0.02, ccc=0.17, ccs=-0.36, cct=C(196,204,228), sr=0},
}
do local w = {} for k, v in pairs(KF[1]) do w[k] = v end w.t = 24 KF[#KF + 1] = w end
-- overcast/rain targets (blended in by weather weight): the sun is gone, everything flattens and cools
local OVERCAST = { brMul=0.7, exp=-0.12, oa=C(72,74,78), ac=C(104,106,110), adc=C(60,62,66), gl=0, hzAdd=1.4, adAdd=0.08, ccs=-0.55, cct=C(208,210,214), sr=0 }

local function lerp(a, b, f) return a + (b - a) * f end
local function lerpT(c1, c2, f) return {lerp(c1[1], c2[1], f), lerp(c1[2], c2[2], f), lerp(c1[3], c2[3], f)} end
local function col(t) return Color3.fromRGB(t[1], t[2], t[3]) end
local function ensure(class, name)
	local inst = Lighting:FindFirstChild(name)
	if not inst then inst = Instance.new(class); inst.Name = name; inst.Parent = Lighting end
	return inst
end
local atmosphere = ensure("Atmosphere", "Atmosphere")
local bloom      = ensure("BloomEffect", "Bloom")
local cc         = ensure("ColorCorrectionEffect", "ColorCorrection")
local cc2        = ensure("ColorCorrectionEffect", "ColorCorrection2")
local dof        = ensure("DepthOfFieldEffect", "DepthOfField")
local sunRays    = ensure("SunRaysEffect", "SunRays")
local clouds     = workspace.Terrain:FindFirstChildOfClass("Clouds") or Instance.new("Clouds")
clouds.Parent = workspace.Terrain
Lighting.GlobalShadows = true
Lighting.EnvironmentDiffuseScale = 1
Lighting.EnvironmentSpecularScale = 1
Lighting.GeographicLatitude = 52 -- lower sun: long shadows, more glare off glass
Lighting.FogEnd = 100000
dof.Enabled = false
cc2.Enabled = true; cc2.Brightness = 0; cc2.Contrast = 0; cc2.Saturation = 0; cc2.TintColor = Color3.new(1, 1, 1)
sunRays.Spread = 0.6
local sky = Lighting:FindFirstChildOfClass("Sky")
if sky then sky.CelestialBodiesShown = true end

local weatherWeight, weatherTarget = 0, 0 -- 0 clear .. 0.75 overcast .. 1 rain
local function applyAt(time)
	time = time % 24
	local a, b = KF[1], KF[#KF]
	for i = 1, #KF - 1 do
		if time >= KF[i].t and time <= KF[i + 1].t then a = KF[i]; b = KF[i + 1]; break end
	end
	local span = b.t - a.t
	local f = span > 0 and (time - a.t) / span or 0
	local w = math.clamp(weatherWeight / 0.75, 0, 1)   -- overcast blend
	local wr = math.clamp((weatherWeight - 0.75) / 0.25, 0, 1) -- extra rain darkening
	local O = OVERCAST
	Lighting.Brightness           = lerp(a.br, b.br, f) * lerp(1, O.brMul, w) * lerp(1, 0.85, wr)
	Lighting.ExposureCompensation = lerp(a.exp, b.exp, f) + O.exp * w - 0.1 * wr
	Lighting.OutdoorAmbient       = col(lerpT(lerpT(a.oa, b.oa, f), O.oa, w * 0.7))
	Lighting.Ambient              = col(lerpT(a.am, b.am, f))
	atmosphere.Density = lerp(a.ad, b.ad, f) + O.adAdd * w + 0.08 * wr
	atmosphere.Offset  = lerp(a.ao, b.ao, f)
	atmosphere.Color   = col(lerpT(lerpT(a.ac, b.ac, f), O.ac, w))
	atmosphere.Decay   = col(lerpT(lerpT(a.adc, b.adc, f), O.adc, w))
	atmosphere.Glare   = lerp(lerp(a.gl, b.gl, f), O.gl, w)
	atmosphere.Haze    = lerp(a.hz, b.hz, f) + O.hzAdd * w
	bloom.Intensity = lerp(a.bi, b.bi, f); bloom.Size = lerp(a.bs, b.bs, f); bloom.Threshold = lerp(a.bt, b.bt, f)
	cc.Brightness = lerp(a.ccb, b.ccb, f)
	cc.Contrast   = lerp(a.ccc, b.ccc, f)
	cc.Saturation = lerp(lerp(a.ccs, b.ccs, f), O.ccs, w)
	cc.TintColor  = col(lerpT(lerpT(a.cct, b.cct, f), O.cct, w))
	sunRays.Intensity = lerp(lerp(a.sr, b.sr, f), O.sr, w)
	-- broken grey deck on "clear" days (sun breaks through the gaps), closing in when overcast
	-- heavy, low grey deck even on "clear" days; the sun only glows through thin patches
	-- 2026-10-21 (user: scenic atmospheric clouds): a broken deck with real shapes and gaps instead of a flat lid;
	-- it still closes in for overcast / rain. Lighting (the gloom) is unchanged.
	clouds.Cover   = lerp(0.7, 0.86, w)
	clouds.Density = lerp(0.58, 0.82, w)
	clouds.Color   = col(lerpT(C(150, 154, 160), C(104, 108, 116), w))
end

-- weather rotation
local WEATHERS = { {"Clear", 0, 30}, {"Overcast", 0.75, 40}, {"Rain", 1, 30} }
local function pickWeather()
	local roll, acc = math.random(1, 100), 0
	for _, wth in ipairs(WEATHERS) do acc += wth[3]; if roll <= acc then return wth end end
	return WEATHERS[1]
end
local function setWeather(wth)
	weatherTarget = wth[2]
	workspace:SetAttribute("Weather", wth[1])
end
setWeather(WEATHERS[1])
task.spawn(function()
	while true do
		task.wait(math.random(8 * 60, 14 * 60))
		setWeather(pickWeather())
	end
end)

Lighting.ClockTime = START_TIME
applyAt(START_TIME)
task.spawn(function()
	local clock = START_TIME
	local step = (TICK / DAY_LENGTH) * 24
	local syncAccum = 0
	while true do
		task.wait(TICK)
		clock = (clock + step) % 24
		-- filming (Studio only, 2026-10-23): workspace attributes FilmClock (hour) and FilmWeather (Clear / Overcast / Rain) pin both
		if game:GetService("RunService"):IsStudio() then
			local fc, fw = workspace:GetAttribute("FilmClock"), workspace:GetAttribute("FilmWeather")
			if type(fc) == "number" then clock = fc end
			if type(fw) == "string" then
				for _, wth in ipairs(WEATHERS) do if wth[1] == fw and workspace:GetAttribute("Weather") ~= fw then setWeather(wth) end end
				weatherWeight = weatherTarget
			end
		end
		-- ease weather toward its target over ~40s
		weatherWeight += math.clamp(weatherTarget - weatherWeight, -TICK / 40, TICK / 40)
		Lighting.ClockTime = clock
		applyAt(clock)
		syncAccum += TICK
		if syncAccum >= 3 then
			syncAccum = 0
			GameEvents.DayNightSync:FireAllClients(clock)
		end
	end
end)

-- ============ PLAYER SETUP ============
local function onPlayerAdded(player)
    initializePlayer(player)
    setupLeaderboard(player)
    GameEvents.DayNightSync:FireClient(player, Lighting.ClockTime)
end

Players.PlayerAdded:Connect(onPlayerAdded)
Players.PlayerRemoving:Connect(onPlayerRemoving)

-- Load the GLOBAL coin registry before players arrive so every coin ever
-- launched (in any server) exists and is tradable the moment this server boots.
task.spawn(function()
    local ok, err = pcall(loadAllTokens)
    if ok then
        local n = 0
        for _ in pairs(tokens) do n = n + 1 end
        print(("[RBXfun] Loaded %d persisted coins from global registry"):format(n))
        GameEvents.MarketUpdate:FireAllClients(fullMarketSnapshot())
    else
        warn("[RBXfun] Token load failed: " .. tostring(err))
    end
end)

for _, player in Players:GetPlayers() do
    onPlayerAdded(player)
end

-- ============ MONITOR + ATM SCREEN LIGHT EMISSION ============
-- PC monitors emit a soft point light (cafe glow) which brightens when a
-- player sits down. ATM screens always emit a soft cyan glow. Each Screen
-- part is set to Neon material so it actually radiates onto nearby surfaces.
local SCREEN_HUE_OFF = Color3.fromRGB(120, 165, 220)  -- cool steel-blue idle
local SCREEN_HUE_ON  = Color3.fromRGB(140, 220, 200)  -- terminal-teal active

local function ensureScreenLight(screen, baseBrightness, range)
    if not screen or not screen:IsA("BasePart") then return end
    -- screens that render their own UI (SurfaceGui) stay matte; only bare panels glow
    if not screen:FindFirstChildOfClass("SurfaceGui") then
        if screen.Material ~= Enum.Material.Neon then
            screen.Material = Enum.Material.Neon
        end
        screen.Color = SCREEN_HUE_OFF
    end
    local light = screen:FindFirstChild("ScreenLight")
    if not light then
        light = Instance.new("PointLight")
        light.Name = "ScreenLight"
        light.Parent = screen
    end
    light.Color = SCREEN_HUE_OFF
    light.Brightness = baseBrightness
    light.Range = range
    light.Shadows = false
end

local function setScreenActive(screen, active)
    if not screen then return end
    local light = screen:FindFirstChild("ScreenLight")
    if light then
        light.Color = active and SCREEN_HUE_ON or SCREEN_HUE_OFF
        light.Brightness = active and 3.5 or 1.2
        light.Range = active and 12 or 8
    end
    if not screen:FindFirstChildOfClass("SurfaceGui") then
        screen.Color = active and SCREEN_HUE_ON or SCREEN_HUE_OFF
    end
end

local pcScreens = {}  -- [stationId] = screen part

task.spawn(function()
    task.wait(2)
    local world = workspace:FindFirstChild("World")
    if not world then return end
    local cafe = world:FindFirstChild("InternetCafe")
    if cafe then
        local pcs = cafe:FindFirstChild("PCStations")
        if pcs then
            for _, station in pcs:GetChildren() do
                local screen = station:FindFirstChild("Screen")
                if screen then
                    ensureScreenLight(screen, 1.2, 8)
                    local id = tonumber(station.Name:match("%d+"))
                    if id then pcScreens[id] = screen end
                end
            end
        end
    end
    local atms = world:FindFirstChild("ATMs")
    if atms then
        for _, atm in atms:GetChildren() do
            local screen = atm:FindFirstChild("Screen")
            if screen then ensureScreenLight(screen, 2.0, 6) end
            local cardLed = atm:FindFirstChild("CardLed")
            if cardLed and cardLed:IsA("BasePart") then
                cardLed.Material = Enum.Material.Neon
                cardLed.Color = Color3.fromRGB(150, 220, 200)
                if not cardLed:FindFirstChild("ScreenLight") then
                    local pl = Instance.new("PointLight")
                    pl.Name = "ScreenLight"
                    pl.Color = Color3.fromRGB(150, 220, 200)
                    pl.Brightness = 0.6
                    pl.Range = 3
                    pl.Shadows = false
                    pl.Parent = cardLed
                end
            end
        end
    end
end)

GameEvents.SitAtPC.OnServerEvent:Connect(function(player, stationId)
    if pcScreens[stationId] then setScreenActive(pcScreens[stationId], true) end
end)
GameEvents.LeavePC.OnServerEvent:Connect(function(player)
    local data = playerData[player.UserId]
    if data and data.currentPC and pcScreens[data.currentPC] then
        setScreenActive(pcScreens[data.currentPC], false)
    end
end)

-- ============ ROL MARKET (player-listed cashout shirts) ============
-- Stonks-style peer cashout. Each player can register ONE of their own Roblox
-- shirts (Shirt / TShirt asset) as a "ROL listing." Other players browse the
-- listings tab; buying a listed shirt for X Robux credits them X*ROL_PER_ROBUX
-- ROL in-game, and the Roblox marketplace sends the shirt sale proceeds (~70%)
-- directly to the listing player. The studio earns nothing from these sales —
-- this is intentionally a community/creator-monetization feature.
local MarketplaceService = game:GetService("MarketplaceService")

local ROL_PER_ROBUX = 1 / 30   -- 2026-10-21: matches the Robux packs (5 ROL = 150 R$); was 100 ROL per R$
local MIN_SHIRT_PRICE = 5      -- minimum Robux price the listed shirt must have
local MAX_SHIRT_PRICE = 100000 -- safety cap

-- Cache of {[userId] = true} for users mid-purchase. Used to credit the buyer
-- when their PromptPurchaseFinished fires. Cleared on completion/cancel.
local pendingMarketBuys = {} -- {[userId] = {assetId, robux, sellerUserId}}

-- Live in-server listing index: {[userId] = {shirtId, robux, name, sellerName}}.
-- Rebuilt from playerData when a player joins or registers a new shirt.
local rolListings = {}

local function rebuildListingFor(userId, name)
    local d = playerData[userId]
    if not d or (d.cashoutShirtId or 0) <= 0 then
        rolListings[userId] = nil
        return
    end
    rolListings[userId] = {
        sellerUserId = userId,
        sellerName = name or (d.cachedName or "Player"),
        shirtId = d.cashoutShirtId,
        robux = d.cashoutShirtPrice or 0,
        name = d.cashoutShirtName or "Shirt",
        rolCredited = (d.cashoutShirtPrice or 0) * ROL_PER_ROBUX,
    }
end

-- Validate + register the player's cashout shirt. Server pulls the real Robux
-- price from MarketplaceService so the player can't lie about it.
GameEvents.RegisterCashoutShirt.OnServerEvent:Connect(function(player, rawShirtId)
    local data = playerData[player.UserId]
    if not data then return end
    local shirtId = tonumber(rawShirtId) or 0
    if shirtId <= 0 then
        -- Unlist
        data.cashoutShirtId = 0
        data.cashoutShirtPrice = 0
        data.cashoutShirtName = ""
        rolListings[player.UserId] = nil
        GameEvents.Notification:FireClient(player, "Cashout shirt unlisted.", Color3.fromRGB(180, 180, 200))
        return
    end
    -- Look up via MarketplaceService. Asset must be a Shirt or TShirt and on sale.
    local ok, info = pcall(function()
        return MarketplaceService:GetProductInfo(shirtId, Enum.InfoType.Asset)
    end)
    if not ok or type(info) ~= "table" then
        GameEvents.Notification:FireClient(player, "That asset ID isn't valid or isn't accessible.", Color3.fromRGB(255, 80, 80))
        return
    end
    local typeId = info.AssetTypeId
    -- 11 = Shirt, 2 = T-Shirt
    if typeId ~= 11 and typeId ~= 2 then
        GameEvents.Notification:FireClient(player, "Asset must be a Shirt or T-Shirt.", Color3.fromRGB(255, 80, 80))
        return
    end
    if not info.IsForSale then
        GameEvents.Notification:FireClient(player, "Shirt isn't currently on sale.", Color3.fromRGB(255, 80, 80))
        return
    end
    local price = tonumber(info.PriceInRobux) or 0
    if price < MIN_SHIRT_PRICE then
        GameEvents.Notification:FireClient(player, "Shirt must cost at least " .. MIN_SHIRT_PRICE .. " R$.", Color3.fromRGB(255, 80, 80))
        return
    end
    if price > MAX_SHIRT_PRICE then
        GameEvents.Notification:FireClient(player, "Shirt price too high (max " .. MAX_SHIRT_PRICE .. " R$).", Color3.fromRGB(255, 80, 80))
        return
    end
    data.cashoutShirtId = shirtId
    data.cashoutShirtPrice = price
    data.cashoutShirtName = tostring(info.Name or "Shirt"):sub(1, 50)
    rebuildListingFor(player.UserId, player.Name)
    GameEvents.Notification:FireClient(player,
        string.format("Listed '%s' for %d R$ → %.2f ROL", data.cashoutShirtName, price, price * ROL_PER_ROBUX),
        Color3.fromRGB(120, 200, 255))
end)

-- Browse all active listings (current server only — this is intentional; coins
-- replicate across servers but the ROL market is per-server to keep purchase
-- flows simple).
GameEvents.GetROLListings.OnServerInvoke = function(player)
    -- Make sure our own listing is reflected.
    if playerData[player.UserId] then
        rebuildListingFor(player.UserId, player.Name)
    end
    local out = {}
    for uid, listing in pairs(rolListings) do
        out[#out+1] = listing
    end
    -- Also include the player's own data so the UI can show their listing state.
    local me = playerData[player.UserId]
    return {
        listings = out,
        myShirtId = me and me.cashoutShirtId or 0,
        myShirtPrice = me and me.cashoutShirtPrice or 0,
        myShirtName = me and me.cashoutShirtName or "",
        myRolEarned = me and me.rolEarnedFromMarket or 0,
        rolPerRobux = ROL_PER_ROBUX,
        royaltyROL = me and me.royaltyROL or {},
        royaltyLifetime = me and me.royaltyLifetime or 0,
    }
end

-- Buyer clicks "Buy" on a listing — server validates, then fires the purchase
-- prompt on the client. Server only credits ROL once PromptPurchaseFinished
-- confirms the buyer actually paid.
GameEvents.BuyROLFromListing.OnServerEvent:Connect(function(player, sellerUserId)
    sellerUserId = tonumber(sellerUserId) or 0
    local listing = rolListings[sellerUserId]
    if not listing then
        GameEvents.Notification:FireClient(player, "That listing is no longer available.", Color3.fromRGB(255, 80, 80))
        return
    end
    if sellerUserId == player.UserId then
        GameEvents.Notification:FireClient(player, "You can't buy your own listing.", Color3.fromRGB(255, 200, 80))
        return
    end
    if pendingMarketBuys[player.UserId] then
        GameEvents.Notification:FireClient(player, "Another purchase in progress.", Color3.fromRGB(255, 200, 80))
        return
    end
    pendingMarketBuys[player.UserId] = {
        assetId = listing.shirtId,
        robux = listing.robux,
        sellerUserId = sellerUserId,
    }
    GameEvents.RoyaltyUpdate:FireClient(player, "marketPrompt", {
        assetId = listing.shirtId,
        robux = listing.robux,
        sellerName = listing.sellerName,
        rolToCredit = listing.rolCredited,
    })
end)

MarketplaceService.PromptPurchaseFinished:Connect(function(player, assetId, isPurchased)
    local pending = pendingMarketBuys[player.UserId]
    if not pending then return end
    if pending.assetId ~= assetId then return end
    pendingMarketBuys[player.UserId] = nil
    if not isPurchased then
        GameEvents.Notification:FireClient(player, "Purchase cancelled.", Color3.fromRGB(255, 200, 80))
        return
    end
    local data = playerData[player.UserId]
    if not data then return end
    local rolToCredit = pending.robux * ROL_PER_ROBUX
    data.money = (data.money or 0) + rolToCredit
    data.rolEarnedFromMarket = (data.rolEarnedFromMarket or 0) + rolToCredit
    GameEvents.Notification:FireClient(player,
        string.format("Received %.2f ROL for %d R$ (paid to seller).", rolToCredit, pending.robux),
        Color3.fromRGB(80, 255, 120))
    GameEvents.UpdateStats:FireClient(player, data.money, data.points, rankOf(data), data.dollars)
    GameEvents.RoyaltyUpdate:FireClient(player, "marketBought", {
        rolCredited = rolToCredit,
        robuxPaid = pending.robux,
    })
end)

-- Keep our own GetRoyaltyData working — repurpose it to return the per-coin
-- royalty breakdown that the Royalties tab still shows above the market list.
GameEvents.GetRoyaltyData.OnServerInvoke = function(player)
    local data = playerData[player.UserId]
    if not data then return nil end
    return {
        royaltyROL = data.royaltyROL or {},
        royaltyLifetime = data.royaltyLifetime or 0,
        royaltyClaimed = data.royaltyClaimed or 0,
        rolEarnedFromMarket = data.rolEarnedFromMarket or 0,
        myShirtId = data.cashoutShirtId or 0,
        myShirtPrice = data.cashoutShirtPrice or 0,
        myShirtName = data.cashoutShirtName or "",
        rolPerRobux = ROL_PER_ROBUX,
    }
end

-- Stub: the old ClaimRoyalty RemoteEvent still exists but the new model
-- doesn't use tiers. Keep a no-op handler so an outdated client doesn't crash.
GameEvents.ClaimRoyalty.OnServerEvent:Connect(function(player)
    GameEvents.Notification:FireClient(player,
        "Cashout works by buying other players' ROL listings now — check the ROL Market tab.",
        Color3.fromRGB(180, 180, 200))
end)

-- Rebuild listings for any existing players on script load (covers a reload).
for _, plr in ipairs(game:GetService("Players"):GetPlayers()) do
    rebuildListingFor(plr.UserId, plr.Name)
end
game:GetService("Players").PlayerRemoving:Connect(function(plr)
    rolListings[plr.UserId] = nil
    pendingMarketBuys[plr.UserId] = nil
end)

print("RBXfun server engine loaded!")