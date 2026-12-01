-- CaseArm: a briefcase is carried with the arm hanging still at your side. Equipping the case Tool makes the R6
-- Animate script raise and swing the right arm (toolnone + walk); every client holds the right shoulder of each character
-- carrying a closed case straight down instead. Applied in Stepped: the Animator writes Motor6D.Transform after
-- RenderStepped, so a pose set there would be overwritten (see DriveClient's arm poses). An open case (Lux_caseOpen,
-- held out in front) keeps the normal pose.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local HANG = CFrame.Angles(0, 0, math.rad(2))      -- a hair away from the leg so the case clears it

local function carryingCase(char)
	for _, t in ipairs(char:GetChildren()) do
		if t:IsA("Tool") and t:GetAttribute("CaseId") then return true end
	end
	return false
end

-- job items (JobService): a held broom or cup keeps the arm still in its own pose instead of swinging (2026-10-19).
-- Drinking: while the character has the Sipping attribute the arm eases from the cup pose to the sip pose, which was
-- solved against the R6 joints so the cup's rim sits at the lips tipped ~46 degrees toward the face with the arm
-- clear of the head; the head tips back a little. Each character blends on its own (alpha 0..1).
local POSE = {
	broom = CFrame.Angles(0, 0, 0.5),
	cup = CFrame.Angles(0, 0, 1.2),
}
local SIP = CFrame.Angles(math.rad(-56), math.rad(40), math.rad(138))
local HEAD_BACK = CFrame.Angles(math.rad(-14), 0, 0)
local RAISE, LOWER = 3.2, 2.6                       -- blend speeds (1 / seconds)
local blend = {}                                    -- [character] = 0..1 toward the sip

local function heldPose(char)
	for _, t in ipairs(char:GetChildren()) do
		if t:IsA("Tool") then
			local pose = t:GetAttribute("HoldPose")
			if pose then return pose end
		end
	end
end
local function ease(t) return t * t * (3 - 2 * t) end

RunService.Stepped:Connect(function(_, dt)
	for _, p in ipairs(Players:GetPlayers()) do
		local char = p.Character
		if char then
			local torso = char:FindFirstChild("Torso")
			local shoulder = torso and torso:FindFirstChild("Right Shoulder")
			if shoulder and shoulder:IsA("Motor6D") then
				if not char:FindFirstChild("Lux_caseOpen") and carryingCase(char) then
					shoulder.Transform = HANG
					blend[char] = nil
				else
					local pose = heldPose(char)
					if pose == "cup" then
						local a = blend[char] or 0
						if char:GetAttribute("Sipping") then a = math.min(1, a + dt * RAISE) else a = math.max(0, a - dt * LOWER) end
						blend[char] = a
						local e = ease(a)
						shoulder.Transform = POSE.cup:Lerp(SIP, e)
						local neck = torso:FindFirstChild("Neck")
						if neck and neck:IsA("Motor6D") and e > 0 then neck.Transform = CFrame.new():Lerp(HEAD_BACK, e) end
					elseif pose then
						shoulder.Transform = POSE[pose]
						blend[char] = nil
					else
						blend[char] = nil
					end
				end
			end
		end
	end
end)
Players.PlayerRemoving:Connect(function(p) if p.Character then blend[p.Character] = nil end end)
