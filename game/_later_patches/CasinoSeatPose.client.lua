-- CasinoSeatPose (StarterPlayerScripts, 2026-10-23, user: the sitting pose at MONARCH's tables blocked the view of the cards).
-- Roblox's stock R6 sit holds both arms straight out at shoulder height, right across the felt in a third-person view.
-- Anyone seated at a MONARCH game (a Seat inside a table / machine model under Monarch.Games or Monarch.NewGames) gets a
-- table pose instead, on every client: arms angled down so the forearms rest on the rail (a little further up at the
-- slot machines, toward the buttons), drawn in, a slight lean in, head tipped down at the felt, a slow breath. Applied in
-- Stepped like PCSeatPose (the Animator overwrites Motor6D.Transform after RenderStepped).
-- For you only, while seated at a card / dice table your own body is see-through (LocalTransparencyModifier, set after
-- the camera's own update every frame so its zoom fade can't undo it), so your head and arms never hide the cards; other
-- players still see you normally. (A higher camera was tried first: looking down more steeply put the head over the felt.)
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local player = Players.LocalPlayer

local LEAN = math.rad(6)
local ARM_TABLE = math.rad(40)   -- forward from hanging: forearms on the table rail, well under the eye line
local ARM_SLOT = math.rad(55)    -- a slot machine's buttons sit higher and closer
local ARM_IN = 0.26              -- yaw inward, hands toward the middle
local LEG = math.rad(84)         -- thighs about level under the table
local NECK = math.rad(-10)
local SEE_THROUGH = 0.6

local kind = {}                  -- [seat] = "table" | "slot" | false (plain table; seats never move between models)
local function seatKind(seat)
	local k = kind[seat]
	if k ~= nil then return k end
	k = false
	local game_ = seat.Parent
	local group = game_ and game_.Parent
	if game_ and group and (group.Name == "Games" or group.Name == "NewGames") and seat:FindFirstAncestor("Monarch") then
		k = game_.Name:find("^Slot") and "slot" or "table"
	end
	kind[seat] = k
	return k
end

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

local myKind = nil                -- what you sit at right now ("table" / "slot" / nil)
local cache = {}                 -- [character] = joints (plain table; cleared when the character goes)
RunService.Stepped:Connect(function()
	local t = os.clock()
	local mine = nil
	for _, pl in ipairs(Players:GetPlayers()) do
		local char = pl.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		local seat = hum and hum.SeatPart
		local k = seat and seat:IsA("Seat") and hum.Health > 0 and seatKind(seat)
		if k then
			if pl == player then mine = k end
			local j = cache[char]
			if not j then j = joints(char); cache[char] = j end
			if j and j.rs and j.ls and j.rh and j.lh and j.root and j.neck then
				local phase = (pl.UserId % 97) * 0.37
				local breath = math.sin(t * 1.4 + phase) * math.rad(1.1)
				local arm = k == "slot" and ARM_SLOT or ARM_TABLE
				local idle = math.noise(t * 0.35, phase) * 0.06
				j.root.Transform = CFrame.Angles(LEAN + breath, 0, 0)
				j.neck.Transform = CFrame.Angles(NECK - breath * 0.5, math.noise(t * 0.2, phase, 1) * 0.1, 0)
				j.rs.Transform = CFrame.Angles(0, ARM_IN + idle, 0) * CFrame.Angles(0, 0, arm + idle * 0.4)
				j.ls.Transform = CFrame.Angles(0, -ARM_IN - idle, 0) * CFrame.Angles(0, 0, -(arm - idle * 0.4))
				j.rh.Transform = CFrame.Angles(0, 0, LEG)
				j.lh.Transform = CFrame.Angles(0, 0, -LEG)
			end
		end
	end
	myKind = mine
	for char in pairs(cache) do if not char.Parent then cache[char] = nil end end
end)

-- your own body, see-through at card / dice tables (after the camera's update, which sets the zoom fade on these parts)
local faded = false
RunService:BindToRenderStep("CasinoSeeThrough", Enum.RenderPriority.Camera.Value + 2, function()
	local char = player.Character
	local on = myKind == "table"
	if not char or (not on and not faded) then return end
	for _, d in ipairs(char:GetDescendants()) do
		if d:IsA("BasePart") or d:IsA("Decal") then
			if on then d.LocalTransparencyModifier = math.max(d.LocalTransparencyModifier, SEE_THROUGH)
			elseif math.abs(d.LocalTransparencyModifier - SEE_THROUGH) < 0.01 then d.LocalTransparencyModifier = 0 end
		end
	end
	faded = on
end)
