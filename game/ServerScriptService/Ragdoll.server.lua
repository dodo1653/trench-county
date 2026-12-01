-- Ragdoll: on death the body goes limp instead of falling apart. Each R6 joint becomes a ball-socket with
-- anatomical limits and a little friction, limbs collide with the world (not each other), and the body keeps
-- its momentum, so a player shot mid-run or thrown from a car crumples the way a real body would.
local Players = game:GetService("Players")
local PhysicsService = game:GetService("PhysicsService")

local GROUP = "Ragdoll"
pcall(function() PhysicsService:RegisterCollisionGroup(GROUP) end)
PhysicsService:CollisionGroupSetCollidable(GROUP, GROUP, false)

-- joint: cone limit (deg), twist range (deg), axis the limb hangs along (in the joint's own parts)
local JOINTS = {
	["Neck"] = { cone = 40, twist = { -50, 50 }, axis = Vector3.new(0, 1, 0) },
	["Left Shoulder"] = { cone = 95, twist = { -70, 70 }, axis = Vector3.new(0, -1, 0) },
	["Right Shoulder"] = { cone = 95, twist = { -70, 70 }, axis = Vector3.new(0, -1, 0) },
	["Left Hip"] = { cone = 55, twist = { -25, 25 }, axis = Vector3.new(0, -1, 0) },
	["Right Hip"] = { cone = 55, twist = { -25, 25 }, axis = Vector3.new(0, -1, 0) },
}

local function attach(part, pos, axis, name)
	local a = Instance.new("Attachment")
	a.Name = name
	a.Position = pos
	a.Axis = axis
	a.SecondaryAxis = math.abs(axis.Y) > 0.9 and Vector3.new(0, 0, 1) or Vector3.new(0, 1, 0)
	a.Parent = part
	return a
end

local function ragdoll(char)
	if char:GetAttribute("Ragdolled") then return end
	char:SetAttribute("Ragdolled", true)
	local hum = char:FindFirstChildOfClass("Humanoid")
	local hrp = char:FindFirstChild("HumanoidRootPart")
	-- out of any seat first so the body can fall
	if hum and hum.SeatPart then
		local w = hum.SeatPart:FindFirstChild("SeatWeld"); if w then w:Destroy() end
	end
	for _, m in ipairs(char:GetDescendants()) do
		if m:IsA("Motor6D") and JOINTS[m.Name] and m.Part0 and m.Part1 then
			local j = JOINTS[m.Name]
			local a0 = attach(m.Part0, m.C0.Position, j.axis, "RagA0_" .. m.Name)
			local a1 = attach(m.Part1, m.C1.Position, j.axis, "RagA1_" .. m.Name)
			local b = Instance.new("BallSocketConstraint")
			b.Name = "Rag_" .. m.Name
			b.Attachment0, b.Attachment1 = a0, a1
			b.LimitsEnabled = true; b.UpperAngle = j.cone
			b.TwistLimitsEnabled = true; b.TwistLowerAngle = j.twist[1]; b.TwistUpperAngle = j.twist[2]
			pcall(function() b.MaxFrictionTorque = 8 end)       -- a little stiffness: limbs settle instead of flailing
			b.Restitution = 0
			b.Parent = m.Part0
			m.Enabled = false
		end
	end
	for _, p in ipairs(char:GetDescendants()) do
		if p:IsA("BasePart") then
			if p == hrp then
				p.CanCollide = false; p.Massless = true
			elseif p.Parent == char then
				p.CanCollide = true
				p.CollisionGroup = GROUP
			end
		end
	end
end

local function onCharacter(char)
	local hum = char:WaitForChild("Humanoid", 10)
	if not hum then return end
	hum.BreakJointsOnDeath = false
	hum.RequiresNeck = false
	hum.Died:Connect(function() ragdoll(char) end)
end

local function onPlayer(p)
	p.CharacterAdded:Connect(onCharacter)
	if p.Character then task.spawn(onCharacter, p.Character) end
end
Players.PlayerAdded:Connect(onPlayer)
for _, p in ipairs(Players:GetPlayers()) do onPlayer(p) end

_G.RBXfunRagdoll = ragdoll
