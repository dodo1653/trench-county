-- ============ PLAYER NAMETAG (compact) ============
local Players = game:GetService("Players")

local function fmt(n)
    n = math.floor(tonumber(n) or 0)
    if n >= 1e9 then return string.format("%.2fB", n/1e9) end
    if n >= 1e6 then return string.format("%.2fM", n/1e6) end
    if n >= 1e3 then return string.format("%.2fk", n/1e3) end
    return tostring(n)
end

local function buildNametag(player, character)
    local head = character:FindFirstChild("Head") or character:WaitForChild("Head", 5)
    if not head then return end
    local existing = head:FindFirstChild("Nametag")
    if existing then existing:Destroy() end
    local hum = character:FindFirstChildOfClass("Humanoid")
    if hum then hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None end

    local gui = Instance.new("BillboardGui")
    gui.Name = "Nametag"
    gui.Adornee = head
    gui.AlwaysOnTop = false   -- 2026-10-21 (user: looked like ESP): walls hide it now
    gui.LightInfluence = 0
    gui.Size = UDim2.new(0, 140, 0, 30)
    gui.StudsOffsetWorldSpace = Vector3.new(0, 2.1, 0)
    gui.MaxDistance = 70
    gui.Parent = head

    -- No background box — just two text labels with strong stroke for readability
    local name = Instance.new("TextLabel")
    name.AnchorPoint = Vector2.new(0.5, 0)
    name.Position = UDim2.new(0.5, 0, 0, 0)
    name.Size = UDim2.new(1, 0, 0, 14)
    name.BackgroundTransparency = 1
    name.Text = player.DisplayName or player.Name
    name.TextColor3 = Color3.fromRGB(248, 250, 255)
    name.Font = Enum.Font.GothamBold
    name.TextSize = 13
    name.TextStrokeColor3 = Color3.fromRGB(8, 8, 14)
    name.TextStrokeTransparency = 0.2
    name.Parent = gui

    local rol = Instance.new("TextLabel")
    rol.Name = "RolLabel"
    rol.AnchorPoint = Vector2.new(0.5, 0)
    rol.Position = UDim2.new(0.5, 0, 0, 14)
    rol.Size = UDim2.new(1, 0, 0, 12)
    rol.BackgroundTransparency = 1
    rol.Text = "0 ROL"
    rol.TextColor3 = Color3.fromRGB(248, 212, 96)
    rol.Font = Enum.Font.GothamSemibold
    rol.TextSize = 11
    rol.TextStrokeColor3 = Color3.fromRGB(8, 8, 14)
    rol.TextStrokeTransparency = 0.3
    rol.Parent = gui

    -- health bar under the name (2026-10-21, user): shows when this player is hurt, fades out 6 s after the last hit
    -- and stays hidden at full health
    gui.Size = UDim2.new(0, 140, 0, 36)
    local track = Instance.new("Frame")
    track.Name = "Health"; track.AnchorPoint = Vector2.new(0.5, 0); track.Position = UDim2.new(0.5, 0, 0, 29)
    track.Size = UDim2.new(0, 64, 0, 4); track.BackgroundColor3 = Color3.fromRGB(20, 20, 24); track.BackgroundTransparency = 0.25
    track.BorderSizePixel = 0; track.Visible = false; track.Parent = gui
    local tc = Instance.new("UICorner"); tc.CornerRadius = UDim.new(1, 0); tc.Parent = track
    local fill = Instance.new("Frame")
    fill.Name = "Fill"; fill.Size = UDim2.fromScale(1, 1); fill.BorderSizePixel = 0; fill.BackgroundColor3 = Color3.fromRGB(232, 232, 228); fill.Parent = track
    local fc = Instance.new("UICorner"); fc.CornerRadius = UDim.new(1, 0); fc.Parent = fill
    if hum then
        local last = hum.Health
        local token = 0
        hum.HealthChanged:Connect(function(h)
            local f = math.clamp(h / math.max(hum.MaxHealth, 1), 0, 1)
            fill.Size = UDim2.fromScale(f, 1)
            fill.BackgroundColor3 = f < 0.3 and Color3.fromRGB(228, 92, 84) or Color3.fromRGB(232, 232, 228)
            if h < last and f < 1 then
                track.Visible = true
                token += 1
                local mine = token
                task.delay(6, function() if token == mine then track.Visible = false end end)
            elseif f >= 1 then
                track.Visible = false
            end
            last = h
        end)
    end
end

local function refreshBalance(player)
    local char = player.Character
    if not char then return end
    local head = char:FindFirstChild("Head")
    local gui = head and head:FindFirstChild("Nametag")
    local rolLbl = gui and gui:FindFirstChild("RolLabel")
    if not rolLbl then return end
    local data = _G.BloxfunPlayerData and _G.BloxfunPlayerData[player.UserId]
    local rol = data and data.money or 0
    rolLbl.Text = fmt(rol) .. " ROL"
end

local function onCharacter(player, character)
    buildNametag(player, character)
    task.spawn(refreshBalance, player)
end
local function onPlayer(player)
    if player.Character then onCharacter(player, player.Character) end
    player.CharacterAdded:Connect(function(c) onCharacter(player, c) end)
end
Players.PlayerAdded:Connect(onPlayer)
for _, p in ipairs(Players:GetPlayers()) do onPlayer(p) end

task.spawn(function()
    while true do
        task.wait(2)
        for _, p in ipairs(Players:GetPlayers()) do refreshBalance(p) end
    end
end)
