-- Play ambient sounds on server start
local ws = game:GetService("Workspace")
local world = ws:FindFirstChild("World")
local cafe = world and world:FindFirstChild("InternetCafe")

-- Play outdoor sounds
if world then
    for _, sound in world:GetChildren() do
        if sound:IsA("Sound") then
            sound:Play()
        end
    end
end

-- Play indoor sounds
if cafe then
    for _, sound in cafe:GetChildren() do
        if sound:IsA("Sound") then
            sound:Play()
        end
    end
end

print("Ambient sounds started")