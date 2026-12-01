-- RagdollClient: the local half of ServerScriptService.Ragdoll.
-- * alive: no tripping (FallingDown / Ragdoll humanoid states off: hopping out of a car or bumping a kerb never knocks you over)
-- * dead: this client owns the body's physics, so it keeps the limbs collidable (the Humanoid would turn them off)
--   and lets the camera follow the head as the body crumples.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local player = Players.LocalPlayer

local function onCharacter(char)
	local hum = char:WaitForChild("Humanoid", 10)
	if not hum then return end
	hum:SetStateEnabled(Enum.HumanoidStateType.FallingDown, false)
	hum:SetStateEnabled(Enum.HumanoidStateType.Ragdoll, false)
	hum.Died:Connect(function()
		local head = char:FindFirstChild("Head")
		if head then workspace.CurrentCamera.CameraSubject = head end
		local t0 = os.clock()
		local conn
		conn = RunService.Stepped:Connect(function()
			if not char.Parent or os.clock() - t0 > Players.RespawnTime + 1 then conn:Disconnect() return end
			for _, p in ipairs(char:GetChildren()) do
				if p:IsA("BasePart") and p.Name ~= "HumanoidRootPart" then p.CanCollide = true end
			end
		end)
	end)
end
player.CharacterAdded:Connect(onCharacter)
if player.Character then task.spawn(onCharacter, player.Character) end
