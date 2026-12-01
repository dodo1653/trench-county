-- PCSeatPose (StarterPlayerScripts, 2026-10-19, user: the sitting pose at the cafe PCs needed a proper rework).
-- Roblox's stock R6 sit holds both arms straight out level a stud above the desk and the legs straight out through
-- the desk's drawer. Anyone sitting on a PC chair (Seat named "ChairSeat") gets a desk pose instead, on every client:
-- leaning in a little, upper arms angled down so the hands land on the keyboard and mouse (drawn in to keyboard width),
-- thighs angled down under the desk, head tipped toward the screen. Small life on top: typing on the left hand, the
-- mouse hand drifting, a slow breath. Applied in Stepped (the Animator overwrites Motor6D.Transform after
-- RenderStepped), so it wins over the sit animation; leaving the seat hands the joints straight back.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local LEAN = math.rad(12)
local ARM = math.rad(64)          -- forward from hanging: hands end on the keyboard, ~0.3 above the desk top
local ARM_IN = 0.28               -- yaw inward so the hands sit keyboard-width apart
local LEG = math.rad(58)          -- forward from hanging: thighs angled down under the desk
local NECK = math.rad(-6)

local function joints(char)
	local torso = char:FindFirstChild("Torso")
	local hrp = char:FindFirstChild("HumanoidRootPart")
	if not torso or not hrp then return nil end
	return {
		root = hrp:FindFirstChild("RootJoint"), neck = torso:FindFirstChild("Neck"),
		rs = torso:FindFirstChild("Right Shoulder"), ls = torso:FindFirstChild("Left Shoulder"),
		rh = torso:FindFirstChild("Right Hip"), lh = torso:FindFirstChild("Left Hip"),
	}
end

local cache = {}                  -- [character] = joints (plain table; cleared when the character goes)
RunService.Stepped:Connect(function()
	local t = os.clock()
	for _, pl in ipairs(Players:GetPlayers()) do
		local char = pl.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		local seat = hum and hum.SeatPart
		if seat and seat.Name == "ChairSeat" and hum.Health > 0 then
			local j = cache[char]
			if not j then j = joints(char); cache[char] = j end
			if j and j.rs and j.ls and j.rh and j.lh and j.root and j.neck then
				local phase = (pl.UserId % 97) * 0.37                 -- everyone moves a little differently
				local breath = math.sin(t * 1.6 + phase) * math.rad(1.2)
				local tap = math.max(0, math.sin(t * 11 + phase)) * math.rad(2.5) * (0.5 + 0.5 * math.sin(t * 0.7 + phase))
				local mouse = math.noise(t * 0.6, phase) * 0.12
				j.root.Transform = CFrame.Angles(LEAN + breath, 0, 0)
				j.neck.Transform = CFrame.Angles(NECK - breath * 0.5, math.noise(t * 0.25, phase, 1) * 0.08, 0)
				j.rs.Transform = CFrame.Angles(0, ARM_IN + mouse, 0) * CFrame.Angles(0, 0, ARM + mouse * 0.3)
				j.ls.Transform = CFrame.Angles(0, -ARM_IN, 0) * CFrame.Angles(0, 0, -(ARM + tap))
				j.rh.Transform = CFrame.Angles(0, 0, LEG)
				j.lh.Transform = CFrame.Angles(0, 0, -LEG)
			end
		end
	end
	for char in pairs(cache) do if not char.Parent then cache[char] = nil end end
end)
