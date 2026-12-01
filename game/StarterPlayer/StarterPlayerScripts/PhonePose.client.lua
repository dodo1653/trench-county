-- PhonePose: anyone with the "PhoneOut" character attribute (PhoneService) holds the phone up in front of the
-- chest, right forearm across the body, screen toward the eyes. Set in Stepped: the Animator overwrites
-- Motor6D.Transform after RenderStepped, so poses written there never show.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local ARM = CFrame.Angles(0, 0, math.rad(80)) * CFrame.Angles(math.rad(30), 0, 0)
local blend = setmetatable({}, { __mode = "k" })   -- per-character 0..1 so the arm eases up / down

RunService.Stepped:Connect(function(_, dt)
	for _, plr in ipairs(Players:GetPlayers()) do
		local char = plr.Character
		local torso = char and char:FindFirstChild("Torso")
		local rs = torso and torso:FindFirstChild("Right Shoulder")
		if rs then
			local target = char:GetAttribute("PhoneOut") and 1 or 0
			local a = blend[char] or 0
			a += (target - a) * math.min(1, dt * 12)
			if math.abs(a - target) < 0.002 then a = target end
			blend[char] = a
			if a > 0 then
				rs.Transform = rs.Transform:Lerp(ARM, a)
			end
		end
	end
end)
