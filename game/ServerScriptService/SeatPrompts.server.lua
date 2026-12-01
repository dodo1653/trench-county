-- SeatPrompts (ServerScriptService, 2026-10-21, user: "the auto sitting is bad"): no chair in the world grabs you when
-- you walk into it. Every Seat under workspace.World gets CanTouch off (a Seat only seats people through touch) and a
-- quiet "Sit" prompt; Space stands you up as usual. Left alone: the cafe / house PC chairs (ChairSeat: their own "Use PC"
-- prompt seats you at the terminal), seats that already carry a prompt (the houses' own SitPrompt), and car seats
-- (cars live outside workspace.World).
local CS = game:GetService("CollectionService")
local World = workspace:WaitForChild("World")

local function hook(seat)
	if not seat:IsA("Seat") or seat:GetAttribute("SeatPrompt") then return end
	if seat.Name == "ChairSeat" then seat.CanTouch = false return end
	seat:SetAttribute("SeatPrompt", true)
	seat.CanTouch = false
	if seat:FindFirstChildWhichIsA("ProximityPrompt") then return end
	local pr = Instance.new("ProximityPrompt")
	pr.Name = "SitPrompt"; pr.ActionText = "Sit"; pr.ObjectText = ""
	pr.MaxActivationDistance = 5; pr.HoldDuration = 0; pr.RequiresLineOfSight = false
	pr.KeyboardKeyCode = Enum.KeyCode.E
	pr.Parent = seat
	pr.Triggered:Connect(function(p)
		local hum = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
		if hum and hum.Health > 0 and not seat.Occupant and not hum.SeatPart then seat:Sit(hum) end
	end)
	-- hide the prompt while someone sits here
	seat:GetPropertyChangedSignal("Occupant"):Connect(function() pr.Enabled = seat.Occupant == nil end)
end

for _, d in ipairs(World:GetDescendants()) do hook(d) end
World.DescendantAdded:Connect(function(d)
	if d:IsA("Seat") then task.defer(hook, d) end
end)
print("[SeatPrompts] ready")
