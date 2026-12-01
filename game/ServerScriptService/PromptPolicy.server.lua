-- Prompts should not float through walls. A prompt gets RequiresLineOfSight when its anchor point
-- is in open space; prompts anchored inside other geometry (wall switches, plates on tables) would
-- never show with it, so those keep the old behaviour with a short range instead.
local MAX_RANGE = 8
local op = OverlapParams.new()
op.FilterType = Enum.RaycastFilterType.Exclude

local function anchorIsClear(part)
	op.FilterDescendantsInstances = { part }
	for _, q in ipairs(workspace:GetPartBoundsInRadius(part.Position, 0.05, op)) do
		if q.CanQuery and q.Transparency < 0.95 then return false end
	end
	return true
end

local function apply(p)
	if not p:IsA("ProximityPrompt") then return end
	task.defer(function()
		local part = p.Parent
		if part and part:IsA("BasePart") then p.RequiresLineOfSight = anchorIsClear(part) end
		if p.MaxActivationDistance > MAX_RANGE and p.Name ~= "DealershipPrompt" and p.Name ~= "GaragePrompt" then p.MaxActivationDistance = MAX_RANGE end
	end)
end
for _, d in ipairs(workspace:GetDescendants()) do apply(d) end
workspace.DescendantAdded:Connect(apply)
