local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")

local player = Players.LocalPlayer
local GameEvents = ReplicatedStorage:WaitForChild("GameEvents")

-- ============ ADMIN CHECK ============
local ADMIN_IDS = {
    [929738966] = true,
    [469755235] = true,
}

if not ADMIN_IDS[player.UserId] then return end

-- ============ COLORS ============
local C = {
    bg = Color3.fromRGB(18, 18, 24),
    panel = Color3.fromRGB(25, 25, 35),
    card = Color3.fromRGB(32, 32, 45),
    accent = Color3.fromRGB(0, 200, 160),
    accentDark = Color3.fromRGB(0, 140, 110),
    danger = Color3.fromRGB(220, 60, 60),
    dangerDark = Color3.fromRGB(160, 40, 40),
    warn = Color3.fromRGB(220, 180, 40),
    text = Color3.fromRGB(235, 235, 245),
    textDim = Color3.fromRGB(140, 140, 160),
    border = Color3.fromRGB(50, 50, 70),
    inputBg = Color3.fromRGB(20, 20, 30),
    hover = Color3.fromRGB(40, 40, 55),
    green = Color3.fromRGB(80, 255, 120),
    red = Color3.fromRGB(255, 80, 80),
}

-- ============ STATE ============
local panelOpen = false
local selectedPlayer = nil
local flyActive = false
local flyBodyVelocity = nil
local flyGyro = nil
local flyConn = nil

-- ============ BUILD UI ============
local screenGui = Instance.new("ScreenGui")
screenGui.Name = "AdminPanel"
screenGui.ResetOnSpawn = false
screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
screenGui.Parent = player:WaitForChild("PlayerGui")

-- Toggle button (always visible)
local toggleBtn = Instance.new("TextButton")
toggleBtn.Name = "ToggleBtn"
toggleBtn.Size = UDim2.new(0, 44, 0, 44)
toggleBtn.Position = UDim2.new(0, 12, 0.5, -22)
toggleBtn.BackgroundColor3 = C.accent
toggleBtn.Text = "A"
toggleBtn.TextColor3 = Color3.fromRGB(0, 0, 0)
toggleBtn.Font = Enum.Font.GothamBold
toggleBtn.TextSize = 20
toggleBtn.Parent = screenGui
local toggleCorner = Instance.new("UICorner")
toggleCorner.CornerRadius = UDim.new(0, 10)
toggleCorner.Parent = toggleBtn

-- Main panel frame
local panel = Instance.new("Frame")
panel.Name = "Panel"
panel.Size = UDim2.new(0, 420, 0, 560)
panel.Position = UDim2.new(0, 66, 0.5, -280)
panel.BackgroundColor3 = C.bg
panel.BorderSizePixel = 0
panel.Visible = false
panel.Parent = screenGui
local panelCorner = Instance.new("UICorner")
panelCorner.CornerRadius = UDim.new(0, 12)
panelCorner.Parent = panel
local panelStroke = Instance.new("UIStroke")
panelStroke.Color = C.border
panelStroke.Thickness = 1
panelStroke.Parent = panel

-- Title bar
local titleBar = Instance.new("Frame")
titleBar.Name = "TitleBar"
titleBar.Size = UDim2.new(1, 0, 0, 40)
titleBar.BackgroundColor3 = C.panel
titleBar.BorderSizePixel = 0
titleBar.Parent = panel
local titleCorner = Instance.new("UICorner")
titleCorner.CornerRadius = UDim.new(0, 12)
titleCorner.Parent = titleBar

local titleLabel = Instance.new("TextLabel")
titleLabel.Size = UDim2.new(1, -40, 1, 0)
titleLabel.Position = UDim2.new(0, 14, 0, 0)
titleLabel.BackgroundTransparency = 1
titleLabel.Text = "ADMIN PANEL"
titleLabel.TextColor3 = C.accent
titleLabel.Font = Enum.Font.GothamBold
titleLabel.TextSize = 14
titleLabel.TextXAlignment = Enum.TextXAlignment.Left
titleLabel.Parent = titleBar

local closeBtn = Instance.new("TextButton")
closeBtn.Size = UDim2.new(0, 30, 0, 30)
closeBtn.Position = UDim2.new(1, -35, 0, 5)
closeBtn.BackgroundColor3 = C.danger
closeBtn.Text = "X"
closeBtn.TextColor3 = C.text
closeBtn.Font = Enum.Font.GothamBold
closeBtn.TextSize = 12
closeBtn.Parent = titleBar
local closeCorner = Instance.new("UICorner")
closeCorner.CornerRadius = UDim.new(0, 6)
closeCorner.Parent = closeBtn

-- Content area with scrolling
local content = Instance.new("ScrollingFrame")
content.Name = "Content"
content.Size = UDim2.new(1, -20, 1, -50)
content.Position = UDim2.new(0, 10, 0, 45)
content.BackgroundTransparency = 1
content.BorderSizePixel = 0
content.ScrollBarThickness = 4
content.ScrollBarImageColor3 = C.accent
content.CanvasSize = UDim2.new(0, 0, 0, 0)
content.AutomaticCanvasSize = Enum.AutomaticSize.Y
content.Parent = panel
local contentLayout = Instance.new("UIListLayout")
contentLayout.Padding = UDim.new(0, 8)
contentLayout.SortOrder = Enum.SortOrder.LayoutOrder
contentLayout.Parent = content

-- ============ HELPER: Create section ============
local function createSection(title, order)
    local section = Instance.new("Frame")
    section.Size = UDim2.new(1, 0, 0, 0)
    section.BackgroundTransparency = 1
    section.AutomaticSize = Enum.AutomaticSize.Y
    section.LayoutOrder = order
    section.Parent = content

    local sectionLayout = Instance.new("UIListLayout")
    sectionLayout.Padding = UDim.new(0, 4)
    sectionLayout.SortOrder = Enum.SortOrder.LayoutOrder
    sectionLayout.Parent = section

    local header = Instance.new("TextLabel")
    header.Size = UDim2.new(1, 0, 0, 22)
    header.BackgroundTransparency = 1
    header.Text = title
    header.TextColor3 = C.textDim
    header.Font = Enum.Font.GothamBold
    header.TextSize = 11
    header.TextXAlignment = Enum.TextXAlignment.Left
    header.LayoutOrder = 0
    header.Parent = section

    return section
end

-- ============ HELPER: Create action button ============
local function createButton(parent, text, color, order, callback)
    local btn = Instance.new("TextButton")
    btn.Size = UDim2.new(1, 0, 0, 32)
    btn.BackgroundColor3 = color
    btn.Text = text
    btn.TextColor3 = C.text
    btn.Font = Enum.Font.GothamBold
    btn.TextSize = 12
    btn.LayoutOrder = order
    btn.Parent = parent
    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, 6)
    corner.Parent = btn

    btn.MouseEnter:Connect(function() btn.BackgroundColor3 = C.hover end)
    btn.MouseLeave:Connect(function() btn.BackgroundColor3 = color end)
    btn.Activated:Connect(callback)

    return btn
end

-- ============ HELPER: Create input row ============
local function createInputRow(parent, labelText, placeholder, order)
    local row = Instance.new("Frame")
    row.Size = UDim2.new(1, 0, 0, 32)
    row.BackgroundTransparency = 1
    row.LayoutOrder = order
    row.Parent = parent

    local label = Instance.new("TextLabel")
    label.Size = UDim2.new(0, 80, 1, 0)
    label.BackgroundTransparency = 1
    label.Text = labelText
    label.TextColor3 = C.textDim
    label.Font = Enum.Font.Gotham
    label.TextSize = 11
    label.TextXAlignment = Enum.TextXAlignment.Left
    label.Parent = row

    local input = Instance.new("TextBox")
    input.Size = UDim2.new(1, -86, 1, 0)
    input.Position = UDim2.new(0, 84, 0, 0)
    input.BackgroundColor3 = C.inputBg
    input.PlaceholderText = placeholder
    input.PlaceholderColor3 = C.textDim
    input.Text = ""
    input.TextColor3 = C.text
    input.Font = Enum.Font.Gotham
    input.TextSize = 12
    input.ClearTextOnFocus = false
    input.Parent = row
    local inputCorner = Instance.new("UICorner")
    inputCorner.CornerRadius = UDim.new(0, 6)
    inputCorner.Parent = input
    local inputStroke = Instance.new("UIStroke")
    inputStroke.Color = C.border
    inputStroke.Thickness = 1
    inputStroke.Parent = input

    return row, input
end

-- ============ PLAYER SELECTOR ============
local playerSection = createSection("SELECT PLAYER", 0)

local selectedLabel = Instance.new("TextLabel")
selectedLabel.Size = UDim2.new(1, 0, 0, 28)
selectedLabel.BackgroundColor3 = C.card
selectedLabel.Text = "  No player selected"
selectedLabel.TextColor3 = C.textDim
selectedLabel.Font = Enum.Font.Gotham
selectedLabel.TextSize = 12
selectedLabel.TextXAlignment = Enum.TextXAlignment.Left
selectedLabel.LayoutOrder = 1
selectedLabel.Parent = playerSection
local selCorner = Instance.new("UICorner")
selCorner.CornerRadius = UDim.new(0, 6)
selCorner.Parent = selectedLabel

-- Player list (scrollable, compact)
local playerList = Instance.new("ScrollingFrame")
playerList.Size = UDim2.new(1, 0, 0, 100)
playerList.BackgroundColor3 = C.card
playerList.BorderSizePixel = 0
playerList.ScrollBarThickness = 3
playerList.ScrollBarImageColor3 = C.accent
playerList.CanvasSize = UDim2.new(0, 0, 0, 0)
playerList.AutomaticCanvasSize = Enum.AutomaticSize.Y
playerList.LayoutOrder = 2
playerList.Parent = playerSection
local plCorner = Instance.new("UICorner")
plCorner.CornerRadius = UDim.new(0, 6)
plCorner.Parent = playerList
local plLayout = Instance.new("UIListLayout")
plLayout.Padding = UDim.new(0, 2)
plLayout.SortOrder = Enum.SortOrder.LayoutOrder
plLayout.Parent = playerList
local plPadding = Instance.new("UIPadding")
plPadding.PaddingTop = UDim.new(0, 2)
plPadding.PaddingBottom = UDim.new(0, 2)
plPadding.Parent = playerList

local playerButtons = {}

local function refreshPlayerList()
    for _, btn in playerButtons do
        btn:Destroy()
    end
    playerButtons = {}

    local order = 0
    for _, p in Players:GetPlayers() do
        -- Include yourself so you can target yourself with commands
        local btn = Instance.new("TextButton")
        btn.Size = UDim2.new(1, -4, 0, 22)
        btn.BackgroundColor3 = C.inputBg
        btn.Text = "  " .. p.Name .. (p.UserId == player.UserId and " (You)" or "")
        btn.TextColor3 = C.text
        btn.Font = Enum.Font.Gotham
        btn.TextSize = 11
        btn.TextXAlignment = Enum.TextXAlignment.Left
        btn.LayoutOrder = order
        btn.Parent = playerList
        local corner = Instance.new("UICorner")
        corner.CornerRadius = UDim.new(0, 4)
        corner.Parent = btn

        btn.Activated:Connect(function()
            selectedPlayer = p
            selectedLabel.Text = "  Target: " .. p.Name
            selectedLabel.TextColor3 = C.accent
            -- Highlight selected
            for _, b in playerButtons do
                b.BackgroundColor3 = C.inputBg
            end
            btn.BackgroundColor3 = C.accentDark
        end)

        table.insert(playerButtons, btn)
        order = order + 1
    end
end

refreshPlayerList()
Players.PlayerAdded:Connect(function() task.defer(refreshPlayerList) end)
Players.PlayerRemoving:Connect(function() task.defer(refreshPlayerList) end)

-- ============ SELF ACTIONS SECTION ============
local selfSection = createSection("SELF ACTIONS", 1)

createButton(selfSection, "Toggle Fly", C.card, 1, function()
    GameEvents.AdminAction:FireServer("fly", "", nil)
end)

createButton(selfSection, "Toggle God Mode", C.card, 2, function()
    GameEvents.AdminAction:FireServer("god", "", nil)
end)

createButton(selfSection, "Toggle Invisible", C.card, 3, function()
    GameEvents.AdminAction:FireServer("invisible", "", nil)
end)

-- ============ ECONOMY SECTION ============
local econSection = createSection("ECONOMY", 2)

local _, moneyInput = createInputRow(econSection, "Amount", "Enter amount...", 1)

createButton(econSection, "Give Rolana", C.accentDark, 2, function()
    local target = selectedPlayer or player
    local amount = tonumber(moneyInput.Text)
    if not amount or amount <= 0 then return end
    GameEvents.AdminAction:FireServer("giveMoney", target.Name, amount)
end)

createButton(econSection, "Give $", C.accentDark, 3, function()
    local target = selectedPlayer or player
    local amount = tonumber(moneyInput.Text)
    if not amount or amount <= 0 then return end
    GameEvents.AdminAction:FireServer("giveDollars", target.Name, amount)
end)

createButton(econSection, "Clear Rolana & Savings", C.dangerDark, 4, function()
    local target = selectedPlayer or player
    GameEvents.AdminAction:FireServer("clearMoney", target.Name, nil)
end)

createButton(econSection, "Clear $", C.dangerDark, 5, function()
    local target = selectedPlayer or player
    GameEvents.AdminAction:FireServer("clearDollars", target.Name, nil)
end)

-- ============ MODERATION SECTION ============
local modSection = createSection("MODERATION", 3)

local _, reasonInput = createInputRow(modSection, "Reason", "Reason...", 1)

createButton(modSection, "Kick Player", C.warn, 2, function()
    if not selectedPlayer then return end
    local reason = reasonInput.Text
    GameEvents.AdminAction:FireServer("kick", selectedPlayer.Name, reason ~= "" and reason or nil)
end)

createButton(modSection, "Ban Player", C.danger, 3, function()
    if not selectedPlayer then return end
    local reason = reasonInput.Text
    GameEvents.AdminAction:FireServer("ban", selectedPlayer.Name, reason ~= "" and reason or nil)
end)

-- Unban by userId
local _, unbanInput = createInputRow(modSection, "Unban ID", "UserId...", 4)
createButton(modSection, "Unban User", C.accentDark, 5, function()
    local userId = unbanInput.Text
    if userId == "" then return end
    GameEvents.AdminAction:FireServer("unban", userId, nil)
end)

-- ============ TELEPORT SECTION ============
local tpSection = createSection("TELEPORT", 4)

createButton(tpSection, "Teleport To Player", C.card, 1, function()
    if not selectedPlayer then return end
    GameEvents.AdminAction:FireServer("teleportTo", selectedPlayer.Name, nil)
end)

createButton(tpSection, "Bring Player", C.card, 2, function()
    if not selectedPlayer then return end
    GameEvents.AdminAction:FireServer("bring", selectedPlayer.Name, nil)
end)

-- ============ CHARACTER SECTION ============
local charSection = createSection("CHARACTER", 5)

local _, speedInput = createInputRow(charSection, "Speed", "16", 1)
createButton(charSection, "Set Speed", C.card, 2, function()
    local target = selectedPlayer or player
    local speed = tonumber(speedInput.Text) or 16
    GameEvents.AdminAction:FireServer("speed", target.Name, speed)
end)

createButton(charSection, "Kill Player", C.dangerDark, 3, function()
    local target = selectedPlayer or player
    GameEvents.AdminAction:FireServer("kill", target.Name, nil)
end)

createButton(charSection, "Respawn Player", C.card, 4, function()
    local target = selectedPlayer or player
    GameEvents.AdminAction:FireServer("respawn", target.Name, nil)
end)

createButton(charSection, "Heal Player", C.accentDark, 5, function()
    local target = selectedPlayer or player
    GameEvents.AdminAction:FireServer("heal", target.Name, nil)
end)

createButton(charSection, "Freeze Player", C.card, 6, function()
    local target = selectedPlayer or player
    GameEvents.AdminAction:FireServer("freeze", target.Name, nil)
end)

createButton(charSection, "Unfreeze Player", C.card, 7, function()
    local target = selectedPlayer or player
    GameEvents.AdminAction:FireServer("unfreeze", target.Name, nil)
end)

createButton(charSection, "Toggle Fly (Target)", C.card, 8, function()
    local target = selectedPlayer or player
    GameEvents.AdminAction:FireServer("fly", target.Name, nil)
end)

createButton(charSection, "Toggle God (Target)", C.card, 9, function()
    local target = selectedPlayer or player
    GameEvents.AdminAction:FireServer("god", target.Name, nil)
end)

createButton(charSection, "Toggle Invisible (Target)", C.card, 10, function()
    local target = selectedPlayer or player
    GameEvents.AdminAction:FireServer("invisible", target.Name, nil)
end)

-- ============ NOTIFICATION DISPLAY ============
local notifFrame = Instance.new("Frame")
notifFrame.Name = "Notification"
notifFrame.Size = UDim2.new(0, 300, 0, 36)
notifFrame.Position = UDim2.new(0.5, -150, 0, 60)
notifFrame.BackgroundColor3 = C.card
notifFrame.BackgroundTransparency = 1
notifFrame.BorderSizePixel = 0
notifFrame.Visible = false
notifFrame.Parent = screenGui
local notifCorner = Instance.new("UICorner")
notifCorner.CornerRadius = UDim.new(0, 8)
notifCorner.Parent = notifFrame
local notifStroke = Instance.new("UIStroke")
notifStroke.Color = C.accent
notifStroke.Thickness = 1
notifStroke.Parent = notifFrame

local notifLabel = Instance.new("TextLabel")
notifLabel.Size = UDim2.new(1, -16, 1, 0)
notifLabel.Position = UDim2.new(0, 8, 0, 0)
notifLabel.BackgroundTransparency = 1
notifLabel.Text = ""
notifLabel.TextColor3 = C.text
notifLabel.Font = Enum.Font.GothamBold
notifLabel.TextSize = 12
notifLabel.TextXAlignment = Enum.TextXAlignment.Left
notifLabel.Parent = notifFrame

local notifTween = nil
local function showNotif(text, color)
    if _G.TCToast then _G.TCToast(text, color) return end   -- 2026-10-21: the toast above the minimap
    notifLabel.Text = text
    notifStroke.Color = color or C.accent
    notifFrame.Visible = true
    notifFrame.BackgroundTransparency = 0
    if notifTween then notifTween:Cancel() end
    task.delay(3, function()
        notifTween = game:GetService("TweenService"):Create(notifFrame,
            TweenInfo.new(0.5, Enum.EasingStyle.Quad),
            {BackgroundTransparency = 1})
        notifTween:Play()
        notifTween.Completed:Connect(function()
            notifFrame.Visible = false
        end)
    end)
end

-- ============ LISTEN FOR ADMIN NOTIFICATIONS ============
GameEvents.AdminNotify.OnClientEvent:Connect(function(text, color)
    showNotif(text, color)
end)

-- ============ FLY SYSTEM (CLIENT-SIDE PHYSICS) ============
GameEvents.AdminFlySync.OnClientEvent:Connect(function(enabled)
    flyActive = enabled
    local char = player.Character
    if not char then return end
    local hrp = char:FindFirstChild("HumanoidRootPart")
    if not hrp then return end

    if enabled then
        -- Create flight body movers
        flyBodyVelocity = Instance.new("BodyVelocity")
        flyBodyVelocity.Name = "AdminFlyVelocity"
        flyBodyVelocity.MaxForce = Vector3.new(math.huge, math.huge, math.huge)
        flyBodyVelocity.Velocity = Vector3.new(0, 0, 0)
        flyBodyVelocity.Parent = hrp

        flyGyro = Instance.new("BodyGyro")
        flyGyro.Name = "AdminFlyGyro"
        flyGyro.MaxTorque = Vector3.new(math.huge, math.huge, math.huge)
        flyGyro.P = 9000
        flyGyro.D = 500
        flyGyro.Parent = hrp

        -- Flight loop
        local camera = workspace.CurrentCamera
        flyConn = RunService.RenderStepped:Connect(function()
            if not flyActive or not flyBodyVelocity or not flyBodyVelocity.Parent then
                if flyConn then flyConn:Disconnect() flyConn = nil end
                return
            end

            local dir = Vector3.new(0, 0, 0)
            if UserInputService:IsKeyDown(Enum.KeyCode.W) then
                dir = dir + camera.CFrame.LookVector
            end
            if UserInputService:IsKeyDown(Enum.KeyCode.S) then
                dir = dir - camera.CFrame.LookVector
            end
            if UserInputService:IsKeyDown(Enum.KeyCode.A) then
                dir = dir - camera.CFrame.RightVector
            end
            if UserInputService:IsKeyDown(Enum.KeyCode.D) then
                dir = dir + camera.CFrame.RightVector
            end
            if UserInputService:IsKeyDown(Enum.KeyCode.Space) then
                dir = dir + Vector3.new(0, 1, 0)
            end
            if UserInputService:IsKeyDown(Enum.KeyCode.LeftShift) then
                dir = dir - Vector3.new(0, 1, 0)
            end

            local speed = UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) and 150 or 50
            flyBodyVelocity.Velocity = dir.Magnitude > 0 and dir.Unit * speed or Vector3.new(0, 0, 0)
            flyGyro.CFrame = camera.CFrame
        end)

        showNotif("Flight: WASD + Space/Shift, Ctrl = fast", C.green)
    else
        -- Disable flight
        if flyBodyVelocity then flyBodyVelocity:Destroy() flyBodyVelocity = nil end
        if flyGyro then flyGyro:Destroy() flyGyro = nil end
        if flyConn then flyConn:Disconnect() flyConn = nil end
        showNotif("Flight disabled", C.warn)
    end
end)

-- Re-apply fly on respawn
player.CharacterAdded:Connect(function(char)
    task.defer(function()
        if flyActive then
            local hrp = char:WaitForChild("HumanoidRootPart", 5)
            if hrp then
                flyBodyVelocity = Instance.new("BodyVelocity")
                flyBodyVelocity.Name = "AdminFlyVelocity"
                flyBodyVelocity.MaxForce = Vector3.new(math.huge, math.huge, math.huge)
                flyBodyVelocity.Velocity = Vector3.new(0, 0, 0)
                flyBodyVelocity.Parent = hrp

                flyGyro = Instance.new("BodyGyro")
                flyGyro.Name = "AdminFlyGyro"
                flyGyro.MaxTorque = Vector3.new(math.huge, math.huge, math.huge)
                flyGyro.P = 9000
                flyGyro.D = 500
                flyGyro.Parent = hrp

                local camera = workspace.CurrentCamera
                if flyConn then flyConn:Disconnect() end
                flyConn = RunService.RenderStepped:Connect(function()
                    if not flyActive or not flyBodyVelocity or not flyBodyVelocity.Parent then
                        if flyConn then flyConn:Disconnect() flyConn = nil end
                        return
                    end
                    local dir = Vector3.new(0, 0, 0)
                    if UserInputService:IsKeyDown(Enum.KeyCode.W) then
                        dir = dir + camera.CFrame.LookVector
                    end
                    if UserInputService:IsKeyDown(Enum.KeyCode.S) then
                        dir = dir - camera.CFrame.LookVector
                    end
                    if UserInputService:IsKeyDown(Enum.KeyCode.A) then
                        dir = dir - camera.CFrame.RightVector
                    end
                    if UserInputService:IsKeyDown(Enum.KeyCode.D) then
                        dir = dir + camera.CFrame.RightVector
                    end
                    if UserInputService:IsKeyDown(Enum.KeyCode.Space) then
                        dir = dir + Vector3.new(0, 1, 0)
                    end
                    if UserInputService:IsKeyDown(Enum.KeyCode.LeftShift) then
                        dir = dir - Vector3.new(0, 1, 0)
                    end
                    local speed = UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) and 150 or 50
                    flyBodyVelocity.Velocity = dir.Magnitude > 0 and dir.Unit * speed or Vector3.new(0, 0, 0)
                    flyGyro.CFrame = camera.CFrame
                end)
            end
        end
    end)
end)

-- ============ TOGGLE PANEL ============
toggleBtn.Activated:Connect(function()
    panelOpen = not panelOpen
    panel.Visible = panelOpen
    toggleBtn.BackgroundColor3 = panelOpen and C.accentDark or C.accent
    if panelOpen then
        refreshPlayerList()
    end
end)

closeBtn.Activated:Connect(function()
    panelOpen = false
    panel.Visible = false
    toggleBtn.BackgroundColor3 = C.accent
end)

-- ============ KEYBOARD SHORTCUT ============
UserInputService.InputBegan:Connect(function(input, processed)
    if processed then return end
    if input.KeyCode == Enum.KeyCode.F2 then
        panelOpen = not panelOpen
        panel.Visible = panelOpen
        toggleBtn.BackgroundColor3 = panelOpen and C.accentDark or C.accent
        if panelOpen then refreshPlayerList() end
    end
end)

print("Admin panel loaded for " .. player.Name)