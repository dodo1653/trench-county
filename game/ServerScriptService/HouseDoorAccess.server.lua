-- HouseDoorAccess
-- Adds an "Enter" prompt to every part tagged "HouseDoor".
-- Owners (player attribute OwnsHouse_<id> == true) trigger a swing-open animation.
-- Non-owners see a "Locked" notification.

local CollectionService = game:GetService("CollectionService")
local TweenService      = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameEvents = ReplicatedStorage:FindFirstChild("GameEvents")
local Notify     = GameEvents and GameEvents:FindFirstChild("Notification")

local HOLD_OPEN_SECONDS = 4
local SWING_DEGREES     = 88
local OPEN_TIME         = 0.45
local CLOSE_TIME        = 0.55

local hooked   = {}        -- door part -> true
local doorBusy = {}        -- door part -> true  (prevents overlapping swings)
local originCF = {}        -- door part -> original CFrame

local function notify(player, text, color)
    if Notify then Notify:FireClient(player, text, color) end
end

local function hookDoor(door)
    if hooked[door] then return end
    if not door:IsA("BasePart") then return end
    hooked[door] = true
    originCF[door] = door.CFrame

    local prompt = door:FindFirstChild("DoorPrompt")
    if not prompt then
        prompt = Instance.new("ProximityPrompt")
        prompt.Name                 = "DoorPrompt"
        prompt.ActionText           = "Enter"
        prompt.ObjectText           = ""
        prompt.HoldDuration         = 0
        prompt.RequiresLineOfSight  = false
        prompt.MaxActivationDistance = 10
        prompt.KeyboardKeyCode      = Enum.KeyCode.E
        prompt.Parent               = door
    end

    prompt.Triggered:Connect(function(player)
        if doorBusy[door] then return end
        local houseId = door:GetAttribute("HouseId")
        if not houseId then return end
        local owns = player:GetAttribute("OwnsHouse_" .. houseId)
        if not owns then
            notify(player, "Locked. Buy this house first.", Color3.fromRGB(255, 120, 90))
            return
        end

        doorBusy[door] = true
        local origin = originCF[door]
        local hinge  = origin * CFrame.new(-door.Size.X / 2, 0, 0)
        local opened = hinge
                       * CFrame.Angles(0, math.rad(SWING_DEGREES), 0)
                       * CFrame.new(door.Size.X / 2, 0, 0)

        door.CanCollide = false
        TweenService:Create(
            door,
            TweenInfo.new(OPEN_TIME, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
            { CFrame = opened }
        ):Play()

        task.delay(HOLD_OPEN_SECONDS, function()
            local tw = TweenService:Create(
                door,
                TweenInfo.new(CLOSE_TIME, Enum.EasingStyle.Quad, Enum.EasingDirection.InOut),
                { CFrame = origin }
            )
            tw:Play()
            tw.Completed:Connect(function()
                door.CFrame     = origin
                door.CanCollide = true
                doorBusy[door]  = false
            end)
        end)
    end)
end

for _, d in ipairs(CollectionService:GetTagged("HouseDoor")) do
    hookDoor(d)
end
CollectionService:GetInstanceAddedSignal("HouseDoor"):Connect(hookDoor)

print("[HouseDoorAccess] tagged doors hooked:", #CollectionService:GetTagged("HouseDoor"))
