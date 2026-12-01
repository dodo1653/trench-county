local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local W = workspace:WaitForChild("World")
local bank = W:WaitForChild("Bank")
local doorFolder = bank:WaitForChild("Doors")
local leftDoor = doorFolder:WaitForChild("DoorLeft")
local rightDoor = doorFolder:WaitForChild("DoorRight")

local leftHandle, rightHandle
for _, h in ipairs(doorFolder:GetChildren()) do
    if h.Name == "Handle" then
        if h.Position.X < 0 then leftHandle = h else rightHandle = h end
    end
end

local doorCenter = Vector3.new(0, 6, 130)
local TRIGGER_RADIUS = 14

local isOpen = false
local activeTweens = {}

local function cancelTweens()
    for _, t in ipairs(activeTweens) do
        if t then t:Cancel() end
    end
    activeTweens = {}
end

local function openDoors()
    if isOpen then return end
    isOpen = true
    cancelTweens()
    local info = TweenInfo.new(0.7, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
    local leftOpen = leftDoor.CFrame * CFrame.new(-4.8, 0, 0)
    local rightOpen = rightDoor.CFrame * CFrame.new(4.8, 0, 0)
    local leftHandleOpen = leftHandle.CFrame * CFrame.new(-4.8, 0, 0)
    local rightHandleOpen = rightHandle.CFrame * CFrame.new(4.8, 0, 0)
    local t1 = TweenService:Create(leftDoor, info, {CFrame = leftOpen})
    local t2 = TweenService:Create(rightDoor, info, {CFrame = rightOpen})
    local t3 = TweenService:Create(leftHandle, info, {CFrame = leftHandleOpen})
    local t4 = TweenService:Create(rightHandle, info, {CFrame = rightHandleOpen})
    table.insert(activeTweens, t1); table.insert(activeTweens, t2)
    table.insert(activeTweens, t3); table.insert(activeTweens, t4)
    t1:Play(); t2:Play(); t3:Play(); t4:Play()
end

local function closeDoors()
    if not isOpen then return end
    isOpen = false
    cancelTweens()
    local info = TweenInfo.new(0.7, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
    local leftClosed = CFrame.new(-3, 6.4, 130)
    local rightClosed = CFrame.new(3, 6.4, 130)
    local leftHandleClosed = CFrame.new(-3 + 2.6, 6.4, 129.85)
    local rightHandleClosed = CFrame.new(3 - 2.6, 6.4, 129.85)
    local t1 = TweenService:Create(leftDoor, info, {CFrame = leftClosed})
    local t2 = TweenService:Create(rightDoor, info, {CFrame = rightClosed})
    local t3 = TweenService:Create(leftHandle, info, {CFrame = leftHandleClosed})
    local t4 = TweenService:Create(rightHandle, info, {CFrame = rightHandleClosed})
    table.insert(activeTweens, t1); table.insert(activeTweens, t2)
    table.insert(activeTweens, t3); table.insert(activeTweens, t4)
    t1:Play(); t2:Play(); t3:Play(); t4:Play()
end

local accum = 0
RunService.Heartbeat:Connect(function(dt)
    accum = accum + dt
    if accum < 0.15 then return end
    accum = 0
    local anyClose = false
    for _, plr in ipairs(Players:GetPlayers()) do
        local char = plr.Character
        local hrp = char and char:FindFirstChild("HumanoidRootPart")
        if hrp then
            if (hrp.Position - doorCenter).Magnitude < TRIGGER_RADIUS then
                anyClose = true
                break
            end
        end
    end
    if anyClose and not isOpen then
        openDoors()
    elseif not anyClose and isOpen then
        closeDoors()
    end
end)
