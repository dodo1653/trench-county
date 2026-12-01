local TweenService = game:GetService("TweenService")
local Players = game:GetService("Players")

local cafe = game.Workspace.World:FindFirstChild("InternetCafe")
if not cafe then return end

local doorLeft = cafe:FindFirstChild("DoorLeft")
local doorRight = cafe:FindFirstChild("DoorRight")
if not doorLeft or not doorRight then return end

-- Closed positions (current)
local closedLeft = doorLeft.CFrame
local closedRight = doorRight.CFrame

-- Open positions (slide each half outward by 3.5 studs along X)
local openLeft = closedLeft * CFrame.new(-3.5, 0, 0)
local openRight = closedRight * CFrame.new(3.5, 0, 0)

local slideTweenInfo = TweenInfo.new(0.6, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local closeTweenInfo = TweenInfo.new(0.8, Enum.EasingStyle.Quad, Enum.EasingDirection.InOut)

local isOpen = false

-- Door center for distance check
local doorCenter = Vector3.new(0, 3.75, 5.1)
local openDistance = 10

local function openDoor()
    if isOpen then return end
    isOpen = true
    doorLeft.CanCollide = false
    doorRight.CanCollide = false
    TweenService:Create(doorLeft, slideTweenInfo, {CFrame = openLeft}):Play()
    TweenService:Create(doorRight, slideTweenInfo, {CFrame = openRight}):Play()
end

local function closeDoor()
    if not isOpen then return end
    isOpen = false
    local tweenL = TweenService:Create(doorLeft, closeTweenInfo, {CFrame = closedLeft})
    local tweenR = TweenService:Create(doorRight, closeTweenInfo, {CFrame = closedRight})
    tweenL:Play()
    tweenR:Play()
    -- Re-enable collision after close animation finishes
    task.delay(0.85, function()
        if not isOpen then
            doorLeft.CanCollide = true
            doorRight.CanCollide = true
        end
    end)
end

-- Continuously check player proximity
while true do
    task.wait(0.3)
    local anyNear = false

    for _, player in Players:GetPlayers() do
        local char = player.Character
        if char then
            local hrp = char:FindFirstChild("HumanoidRootPart")
            if hrp then
                local dist = (hrp.Position - doorCenter).Magnitude
                if dist < openDistance then
                    anyNear = true
                    break
                end
            end
        end
    end

    if anyNear and not isOpen then
        openDoor()
    elseif not anyNear and isOpen then
        closeDoor()
    end
end