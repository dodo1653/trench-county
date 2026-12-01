-- CafeRadioClient (StarterPlayerScripts, 2026-10-19): music from places in the world (tag WorldMusic, e.g. the Trench
-- Cafe radio) sounds clear in the room and muffled once you're outside it, as if through the walls and glass.
-- "Inside" = the camera is inside an InteriorVolume-tagged part of the same building. Local effect only.
local CS = game:GetService("CollectionService")
local TweenService = game:GetService("TweenService")

local cam = workspace.CurrentCamera
local function insideOf(model, pos)
	for _, v in ipairs(CS:GetTagged("InteriorVolume")) do
		if v:IsA("BasePart") and v:IsDescendantOf(model) then
			local rel = v.CFrame:PointToObjectSpace(pos)
			local h = v.Size / 2
			if math.abs(rel.X) <= h.X and math.abs(rel.Y) <= h.Y and math.abs(rel.Z) <= h.Z then return true end
		end
	end
	return false
end

local state = {}
local function wall(sound)
	local e = sound:FindFirstChild("ThroughWalls")
	if not e then
		e = Instance.new("EqualizerSoundEffect")
		e.Name = "ThroughWalls"; e.LowGain = 0; e.MidGain = 0; e.HighGain = 0; e.Priority = 3
		e.Parent = sound
	end
	return e
end

while true do
	task.wait(0.25)
	for _, s in ipairs(CS:GetTagged("WorldMusic")) do
		if s:IsA("Sound") and s.Parent then
			local building = s:FindFirstAncestor("InternetCafe") or s:FindFirstAncestorOfClass("Model")
			local inside = building and insideOf(building, cam.CFrame.Position)
			if state[s] ~= inside then
				state[s] = inside
				local e = wall(s)
				local goal = inside and { MidGain = 0, HighGain = 0, LowGain = 0 } or { MidGain = -9, HighGain = -30, LowGain = 2 }
				TweenService:Create(e, TweenInfo.new(1.6, Enum.EasingStyle.Sine), goal):Play()
			end
		end
	end
end
