local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local DataStoreService = game:GetService("DataStoreService")
local RunService = game:GetService("RunService")

local GameEvents = ReplicatedStorage:WaitForChild("GameEvents")

-- ============ ADMIN CONFIG ============
local ADMIN_IDS = {
    [929738966] = true,
    [469755235] = true,
}

local BAN_STORE = DataStoreService:GetDataStore("BloxfunBans_v1")
local SAVE_RETRIES = 3

-- ============ ADMIN STATE ============
local flyEnabled = {}   -- [userId] = true/false
local godEnabled = {}   -- [userId] = true/false
local invisibleEnabled = {}  -- [userId] = true/false
local bannedCache = {}  -- [userId] = reason (cached from DataStore)

-- ============ SECURITY CHECK ============
local function isAdmin(player)
    return ADMIN_IDS[player.UserId] == true
end

-- ============ BAN PERSISTENCE ============
local function isBanned(userId)
    if bannedCache[userId] ~= nil then
        return true, bannedCache[userId]
    end
    local stored
    for _ = 1, SAVE_RETRIES do
        local ok, result = pcall(function()
            return BAN_STORE:GetAsync("ban_" .. userId)
        end)
        if ok then stored = result break end
        task.wait(1)
    end
    if type(stored) == "string" then
        bannedCache[userId] = stored
        return true, stored
    end
    return false, nil
end

local function banPlayer(userId, reason)
    reason = reason or "Banned by admin"
    bannedCache[userId] = reason
    for _ = 1, SAVE_RETRIES do
        local ok = pcall(function()
            BAN_STORE:SetAsync("ban_" .. userId, reason)
        end)
        if ok then return true end
        task.wait(1)
    end
    return false
end

local function unbanPlayer(userId)
    bannedCache[userId] = nil
    for _ = 1, SAVE_RETRIES do
        local ok = pcall(function()
            BAN_STORE:SetAsync("ban_" .. userId, nil)
        end)
        if ok then return true end
        task.wait(1)
    end
    return false
end

-- ============ FIND TARGET PLAYER ============
local function findPlayer(name)
    name = string.lower(tostring(name))
    for _, p in Players:GetPlayers() do
        if string.lower(p.Name) == name or string.lower(p.DisplayName) == name then
            return p
        end
    end
    -- Partial match fallback
    for _, p in Players:GetPlayers() do
        if string.lower(p.Name):sub(1, #name) == name then
            return p
        end
    end
    return nil
end

-- ============ GET PLAYER DATA (from Server.lua's playerData table) ============
-- We access the playerData table through the existing GetPlayerData RemoteFunction
-- but for admin operations we need direct access. Since this script runs alongside
-- Server.lua, we'll use the GameEvents.GetPlayerData to read, and we'll modify
-- data by firing the existing UpdateStats event pattern.
--
-- However, the cleanest approach is to directly modify the playerData table.
-- Since both scripts share the same Lua VM, we can use _G or shared state.
-- Let's use a shared approach: Server.lua exposes playerData via _G.

-- Access the shared player data from Server.lua
local function getPlayerData(userId)
    local data = _G.BloxfunPlayerData and _G.BloxfunPlayerData[userId]
    return data
end

local function updateLeaderstats(player)
    local data = getPlayerData(player.UserId)
    if not data then return end
    local ls = player:FindFirstChild("leaderstats")
    if ls then
        local m = ls:FindFirstChild("Rolana")
        local d = ls:FindFirstChild("$")
        local s = ls:FindFirstChild("Savings")
        if m then m.Value = data.money end
        if d then d.Value = data.dollars or 0 end
        if s then s.Value = data.savings or 0 end
    end
    -- Fire the existing UpdateStats event so the client UI refreshes
    local rank = _G.RBXfunRankOf and _G.RBXfunRankOf(data) or "Newcomer"
    GameEvents.UpdateStats:FireClient(player, data.money, data.points, rank, data.dollars)
end

-- ============ ADMIN ACTION HANDLER ============
GameEvents.AdminAction.OnServerEvent:Connect(function(admin, action, targetName, extra)
    if not isAdmin(admin) then
        GameEvents.AdminNotify:FireClient(admin, "Unauthorized.", Color3.fromRGB(255, 80, 80))
        return
    end

    -- ============ SELF ACTIONS (no target needed) ============
    if action == "fly" then
        local enabled = not flyEnabled[admin.UserId]
        flyEnabled[admin.UserId] = enabled
        GameEvents.AdminFlySync:FireClient(admin, enabled)
        GameEvents.AdminNotify:FireClient(admin, enabled and "Flight enabled" or "Flight disabled",
            enabled and Color3.fromRGB(80, 255, 120) or Color3.fromRGB(255, 200, 80))
        return
    end

    if action == "god" then
        local enabled = not godEnabled[admin.UserId]
        godEnabled[admin.UserId] = enabled
        local char = admin.Character
        if char then
            local hum = char:FindFirstChildOfClass("Humanoid")
            if hum then
                if enabled then
                    hum.MaxHealth = math.huge
                    hum.Health = math.huge
                else
                    hum.MaxHealth = 100
                    hum.Health = 100
                end
            end
        end
        GameEvents.AdminNotify:FireClient(admin, enabled and "God mode enabled" or "God mode disabled",
            enabled and Color3.fromRGB(80, 255, 120) or Color3.fromRGB(255, 200, 80))
        return
    end

    if action == "invisible" then
        local enabled = not invisibleEnabled[admin.UserId]
        invisibleEnabled[admin.UserId] = enabled
        local char = admin.Character
        if char then
            for _, part in char:GetDescendants() do
                if part:IsA("BasePart") then
                    part.Transparency = enabled and 1 or 0
                elseif part:IsA("Decal") then
                    part.Transparency = enabled and 1 or 0
                end
            end
            -- Keep HumanoidRootPart fully transparent always
            local hrp = char:FindFirstChild("HumanoidRootPart")
            if hrp then hrp.Transparency = 1 end
            -- Face is a Decal inside Head
            local head = char:FindFirstChild("Head")
            if head then
                local face = head:FindFirstChild("face") or head:FindFirstChildOfClass("Decal")
                if face then face.Transparency = enabled and 1 or 0 end
            end
        end
        GameEvents.AdminNotify:FireClient(admin, enabled and "Invisible enabled" or "Invisible disabled",
            enabled and Color3.fromRGB(80, 255, 120) or Color3.fromRGB(255, 200, 80))
        return
    end

    -- ============ TARGETED ACTIONS ============
    if not targetName or targetName == "" then
        GameEvents.AdminNotify:FireClient(admin, "Specify a target player.", Color3.fromRGB(255, 80, 80))
        return
    end

    local target = findPlayer(targetName)

    -- Actions that work on offline players too
    if action == "ban" then
        local reason = extra or "Banned by admin"
        -- Try to get userId from online player first
        local targetUserId
        if target then
            targetUserId = target.UserId
        else
            -- Try to parse as userId
            targetUserId = tonumber(targetName)
        end
        if not targetUserId then
            GameEvents.AdminNotify:FireClient(admin, "Player not found.", Color3.fromRGB(255, 80, 80))
            return
        end
        local ok = banPlayer(targetUserId, reason)
        if ok then
            -- Kick if online
            if target then
                target:Kick("You have been banned: " .. reason)
            end
            GameEvents.AdminNotify:FireClient(admin, "Banned user " .. targetUserId .. ": " .. reason, Color3.fromRGB(80, 255, 120))
        else
            GameEvents.AdminNotify:FireClient(admin, "Failed to save ban.", Color3.fromRGB(255, 80, 80))
        end
        return
    end

    if action == "unban" then
        local targetUserId = tonumber(targetName)
        if not targetUserId then
            GameEvents.AdminNotify:FireClient(admin, "Provide userId to unban.", Color3.fromRGB(255, 80, 80))
            return
        end
        local ok = unbanPlayer(targetUserId)
        GameEvents.AdminNotify:FireClient(admin, ok and "Unbanned user " .. targetUserId or "Failed to unban.",
            ok and Color3.fromRGB(80, 255, 120) or Color3.fromRGB(255, 80, 80))
        return
    end

    -- All remaining actions require the target to be online
    if not target then
        GameEvents.AdminNotify:FireClient(admin, "Player not found or not online.", Color3.fromRGB(255, 80, 80))
        return
    end

    if action == "kick" then
        local reason = extra or "Kicked by admin"
        target:Kick(reason)
        GameEvents.AdminNotify:FireClient(admin, "Kicked " .. target.Name .. ": " .. reason, Color3.fromRGB(80, 255, 120))

    elseif action == "giveMoney" then
        local amount = tonumber(extra) or 0
        if amount <= 0 or amount > 1e9 then
            GameEvents.AdminNotify:FireClient(admin, "Invalid amount (1 - 1B).", Color3.fromRGB(255, 80, 80))
            return
        end
        local data = getPlayerData(target.UserId)
        if data then
            data.money = data.money + amount
            updateLeaderstats(target)
            GameEvents.AdminNotify:FireClient(admin, "Gave " .. amount .. " ROL to " .. target.Name, Color3.fromRGB(80, 255, 120))
            GameEvents.Notification:FireClient(target, "Received " .. amount .. " ROL from admin", Color3.fromRGB(80, 255, 120))
        else
            GameEvents.AdminNotify:FireClient(admin, "Player data not found.", Color3.fromRGB(255, 80, 80))
        end

    elseif action == "giveDollars" then
        local amount = tonumber(extra) or 0
        if amount <= 0 or amount > 1e9 then
            GameEvents.AdminNotify:FireClient(admin, "Invalid amount (1 - 1B).", Color3.fromRGB(255, 80, 80))
            return
        end
        local data = getPlayerData(target.UserId)
        if data then
            data.dollars = (data.dollars or 0) + amount
            updateLeaderstats(target)
            GameEvents.AdminNotify:FireClient(admin, "Gave $" .. amount .. " to " .. target.Name, Color3.fromRGB(80, 255, 120))
            GameEvents.Notification:FireClient(target, "Received $" .. amount .. " from admin", Color3.fromRGB(80, 255, 120))
        else
            GameEvents.AdminNotify:FireClient(admin, "Player data not found.", Color3.fromRGB(255, 80, 80))
        end

    elseif action == "clearMoney" then
        local data = getPlayerData(target.UserId)
        if data then
            data.money = 0
            data.savings = 0
            updateLeaderstats(target)
            GameEvents.UpdateBank:FireClient(target, 0)
            GameEvents.AdminNotify:FireClient(admin, "Cleared " .. target.Name .. "'s ROL & savings", Color3.fromRGB(80, 255, 120))
            GameEvents.Notification:FireClient(target, "Your ROL has been cleared by admin", Color3.fromRGB(255, 200, 80))
        else
            GameEvents.AdminNotify:FireClient(admin, "Player data not found.", Color3.fromRGB(255, 80, 80))
        end

    elseif action == "clearDollars" then
        local data = getPlayerData(target.UserId)
        if data then
            data.dollars = 0
            updateLeaderstats(target)
            GameEvents.AdminNotify:FireClient(admin, "Cleared " .. target.Name .. "'s dollars", Color3.fromRGB(80, 255, 120))
            GameEvents.Notification:FireClient(target, "Your dollars have been cleared by admin", Color3.fromRGB(255, 200, 80))
        else
            GameEvents.AdminNotify:FireClient(admin, "Player data not found.", Color3.fromRGB(255, 80, 80))
        end

    elseif action == "teleportTo" then
        local targetChar = target.Character
        local adminChar = admin.Character
        if targetChar and adminChar then
            local targetRoot = targetChar:FindFirstChild("HumanoidRootPart")
            if targetRoot then
                adminChar:PivotTo(targetRoot.CFrame * CFrame.new(0, 0, 5))
                GameEvents.AdminNotify:FireClient(admin, "Teleported to " .. target.Name, Color3.fromRGB(80, 255, 120))
            end
        else
            GameEvents.AdminNotify:FireClient(admin, "Character not found.", Color3.fromRGB(255, 80, 80))
        end

    elseif action == "bring" then
        local targetChar = target.Character
        local adminChar = admin.Character
        if targetChar and adminChar then
            local adminRoot = adminChar:FindFirstChild("HumanoidRootPart")
            if adminRoot then
                targetChar:PivotTo(adminRoot.CFrame * CFrame.new(0, 0, 5))
                GameEvents.AdminNotify:FireClient(admin, "Brought " .. target.Name, Color3.fromRGB(80, 255, 120))
            end
        else
            GameEvents.AdminNotify:FireClient(admin, "Character not found.", Color3.fromRGB(255, 80, 80))
        end

    elseif action == "speed" then
        local speed = tonumber(extra) or 16
        if speed < 1 then speed = 1 end
        if speed > 1000 then speed = 1000 end
        local char = target.Character
        if char then
            local hum = char:FindFirstChildOfClass("Humanoid")
            if hum then
                hum.WalkSpeed = speed
                GameEvents.AdminNotify:FireClient(admin, "Set " .. target.Name .. "'s speed to " .. speed, Color3.fromRGB(80, 255, 120))
            end
        else
            GameEvents.AdminNotify:FireClient(admin, "Character not found.", Color3.fromRGB(255, 80, 80))
        end

    elseif action == "god" then
        local enabled = not godEnabled[target.UserId]
        godEnabled[target.UserId] = enabled
        local char = target.Character
        if char then
            local hum = char:FindFirstChildOfClass("Humanoid")
            if hum then
                if enabled then
                    hum.MaxHealth = math.huge
                    hum.Health = math.huge
                else
                    hum.MaxHealth = 100
                    hum.Health = 100
                end
            end
        end
        GameEvents.AdminNotify:FireClient(admin,
            (enabled and "Enabled" or "Disabled") .. " god mode for " .. target.Name,
            enabled and Color3.fromRGB(80, 255, 120) or Color3.fromRGB(255, 200, 80))

    elseif action == "fly" then
        local enabled = not flyEnabled[target.UserId]
        flyEnabled[target.UserId] = enabled
        GameEvents.AdminFlySync:FireClient(target, enabled)
        GameEvents.AdminNotify:FireClient(admin,
            (enabled and "Enabled" or "Disabled") .. " flight for " .. target.Name,
            enabled and Color3.fromRGB(80, 255, 120) or Color3.fromRGB(255, 200, 80))

    elseif action == "kill" then
        local char = target.Character
        if char then
            local hum = char:FindFirstChildOfClass("Humanoid")
            if hum and hum.Health > 0 then
                hum.Health = 0
                GameEvents.AdminNotify:FireClient(admin, "Killed " .. target.Name, Color3.fromRGB(80, 255, 120))
            end
        else
            GameEvents.AdminNotify:FireClient(admin, "Character not found.", Color3.fromRGB(255, 80, 80))
        end

    elseif action == "respawn" then
        target:LoadCharacter()
        GameEvents.AdminNotify:FireClient(admin, "Respawned " .. target.Name, Color3.fromRGB(80, 255, 120))

    elseif action == "freeze" then
        local char = target.Character
        if char then
            for _, part in char:GetDescendants() do
                if part:IsA("BasePart") then
                    part.Anchored = true
                end
            end
            GameEvents.AdminNotify:FireClient(admin, "Froze " .. target.Name, Color3.fromRGB(80, 255, 120))
        end

    elseif action == "unfreeze" then
        local char = target.Character
        if char then
            for _, part in char:GetDescendants() do
                if part:IsA("BasePart") then
                    part.Anchored = false
                end
            end
            -- Re-anchor HumanoidRootPart if it was anchored before (it shouldn't be)
            local hrp = char:FindFirstChild("HumanoidRootPart")
            if hrp then hrp.Anchored = false end
            GameEvents.AdminNotify:FireClient(admin, "Unfroze " .. target.Name, Color3.fromRGB(80, 255, 120))
        end

    elseif action == "heal" then
        local char = target.Character
        if char then
            local hum = char:FindFirstChildOfClass("Humanoid")
            if hum then
                hum.Health = hum.MaxHealth
                GameEvents.AdminNotify:FireClient(admin, "Healed " .. target.Name, Color3.fromRGB(80, 255, 120))
            end
        end

    elseif action == "invisible" then
        local enabled = not invisibleEnabled[target.UserId]
        invisibleEnabled[target.UserId] = enabled
        local char = target.Character
        if char then
            for _, part in char:GetDescendants() do
                if part:IsA("BasePart") then
                    part.Transparency = enabled and 1 or 0
                elseif part:IsA("Decal") then
                    part.Transparency = enabled and 1 or 0
                end
            end
            local hrp = char:FindFirstChild("HumanoidRootPart")
            if hrp then hrp.Transparency = 1 end
            local head = char:FindFirstChild("Head")
            if head then
                local face = head:FindFirstChild("face") or head:FindFirstChildOfClass("Decal")
                if face then face.Transparency = enabled and 1 or 0 end
            end
        end
        GameEvents.AdminNotify:FireClient(admin,
            (enabled and "Enabled" or "Disabled") .. " invisible for " .. target.Name,
            enabled and Color3.fromRGB(80, 255, 120) or Color3.fromRGB(255, 200, 80))

    else
        GameEvents.AdminNotify:FireClient(admin, "Unknown action: " .. tostring(action), Color3.fromRGB(255, 80, 80))
    end
end)

-- ============ PLAYER LIST FOR ADMIN UI ============
GameEvents.AdminGetPlayers.OnServerInvoke = function(player)
    if not isAdmin(player) then return {} end
    local list = {}
    for _, p in Players:GetPlayers() do
        table.insert(list, {
            name = p.Name,
            displayName = p.DisplayName,
            userId = p.UserId,
        })
    end
    return list
end

-- ============ BAN CHECK ON JOIN ============
Players.PlayerAdded:Connect(function(player)
    local banned, reason = isBanned(player.UserId)
    if banned then
        player:Kick("You are banned: " .. (reason or "No reason specified"))
        return
    end
end)

-- ============ GOD MODE & INVISIBLE PERSISTENCE ON RESPAWN ============
local function onCharacterAdded(player, char)
    task.defer(function()
        if godEnabled[player.UserId] then
            local hum = char:FindFirstChildOfClass("Humanoid")
            if hum then
                hum.MaxHealth = math.huge
                hum.Health = math.huge
            end
        end
        if invisibleEnabled[player.UserId] then
            for _, part in char:GetDescendants() do
                if part:IsA("BasePart") then
                    part.Transparency = 1
                elseif part:IsA("Decal") then
                    part.Transparency = 1
                end
            end
            local hrp = char:FindFirstChild("HumanoidRootPart")
            if hrp then hrp.Transparency = 1 end
            local head = char:FindFirstChild("Head")
            if head then
                local face = head:FindFirstChild("face") or head:FindFirstChildOfClass("Decal")
                if face then face.Transparency = 1 end
            end
        end
    end)
end

Players.PlayerAdded:Connect(function(player)
    player.CharacterAdded:Connect(function(char)
        onCharacterAdded(player, char)
    end)
end)

for _, player in Players:GetPlayers() do
    player.CharacterAdded:Connect(function(char)
        onCharacterAdded(player, char)
    end)
end

-- ============ EXPOSE PLAYER DATA FOR ADMIN ACCESS ============
-- We need Server.lua to expose its playerData table.
-- We'll set up a _G bridge. If Server.lua hasn't set it yet,
-- we'll poll for it.
task.spawn(function()
    while not _G.BloxfunPlayerData do
        task.wait(1)
    end
    -- Once available, admin handler can access it
end)

print("Admin handler loaded!")