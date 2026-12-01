-- CtrlLock: our shift-lock. Off by default; Left Ctrl toggles it (Roblox's Shift lock is disabled in
-- StarterPlayer). While on: cursor locked to the centre, over-the-shoulder offset, character faces where
-- the camera looks. It stands aside (without forgetting it's on) while you're armed (CombatClient owns the
-- camera), seated/driving, at the Pulse terminal, using the phone, or holding Left Alt; and it switches
-- itself off when you use a prompt, so shop / bank / PC menus never open with a locked cursor.
local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local PPS = game:GetService("ProximityPromptService")

local player = Players.LocalPlayer
local OFFSET = Vector3.new(1.75, 0, 0)
local enabled = false
local applied = false

local function gui(name)
	local pg = player:FindFirstChild("PlayerGui")
	return pg and pg:FindFirstChild(name)
end

local function blocked(char, hum)
	if not char or not hum or hum.Health <= 0 or hum.SeatPart then return true end
	if char:FindFirstChildOfClass("Tool") then return true end
	if UIS:IsKeyDown(Enum.KeyCode.LeftAlt) then return true end
	local term = gui("PulseTerminal")
	if term and term.Enabled then return true end
	local phone = gui("CellPhone")
	if phone and phone:GetAttribute("Open") then return true end
	return false
end

local function release(hum)
	if not applied then return end
	applied = false
	if hum then
		hum.AutoRotate = true
		if hum.CameraOffset == OFFSET then hum.CameraOffset = Vector3.zero end
	end
	if UIS.MouseBehavior == Enum.MouseBehavior.LockCenter then UIS.MouseBehavior = Enum.MouseBehavior.Default end
end

RunService:BindToRenderStep("CtrlLock", Enum.RenderPriority.Camera.Value + 1, function()
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not enabled or blocked(char, hum) then
		release(hum)
		return
	end
	local root = char:FindFirstChild("HumanoidRootPart")
	local cam = workspace.CurrentCamera
	if not root or not cam then return end
	applied = true
	hum.AutoRotate = false
	hum.CameraOffset = OFFSET
	UIS.MouseBehavior = Enum.MouseBehavior.LockCenter
	local look = cam.CFrame.LookVector
	local flat = Vector3.new(look.X, 0, look.Z)
	if flat.Magnitude > 1e-3 then
		root.CFrame = CFrame.lookAt(root.Position, root.Position + flat.Unit)
	end
end)

UIS.InputBegan:Connect(function(input, processed)
	if processed then return end
	if input.KeyCode == Enum.KeyCode.LeftControl then
		enabled = not enabled
		if not enabled then
			local char = player.Character
			release(char and char:FindFirstChildOfClass("Humanoid"))
		end
	end
end)

-- using a prompt (shop, bank, PC, dealership, house...) turns the lock off
PPS.PromptTriggered:Connect(function(_prompt, who)
	if who == player and enabled then
		enabled = false
		local char = player.Character
		release(char and char:FindFirstChildOfClass("Humanoid"))
	end
end)

player.CharacterAdded:Connect(function() applied = false end)
_G.RBXfunCtrlLock = function() return enabled end
