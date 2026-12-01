-- WorldDoors: automatic sliding doors for the RBXfun town.
-- Any Model tagged "AutoDoor" is a door leaf. Attributes on the leaf:
--   Group  (string)  leaves sharing a group open together
--   Slide  (Vector3) offset in the leaf's own space when fully open
--   Radius (number, optional) trigger distance from the group centre (default 11)
-- Replaces the old position-hardcoded SlidingDoor / BankDoors scripts.

local CollectionService = game:GetService("CollectionService")
local TweenService = game:GetService("TweenService")
local Players = game:GetService("Players")

local OPEN_INFO = TweenInfo.new(0.55, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local CLOSE_INFO = TweenInfo.new(0.75, Enum.EasingStyle.Quad, Enum.EasingDirection.InOut)

local groups = {} -- name -> { leaves = { {model, closed, open, driver} }, center, radius, isOpen }

local function addLeaf(model)
	if not model:IsA("Model") or not model.PrimaryPart then return end
	local name = model:GetAttribute("Group") or model:GetFullName()
	local g = groups[name]
	if not g then
		g = { leaves = {}, radius = model:GetAttribute("Radius") or 11, isOpen = false }
		groups[name] = g
	end
	local closed = model:GetPivot()
	local slide = model:GetAttribute("Slide") or Vector3.new(3, 0, 0)
	local driver = Instance.new("CFrameValue")
	driver.Value = closed
	driver.Changed:Connect(function(v) model:PivotTo(v) end)
	table.insert(g.leaves, { model = model, closed = closed, open = closed * CFrame.new(slide), driver = driver })
	local sum = Vector3.zero
	for _, l in ipairs(g.leaves) do sum += l.closed.Position end
	g.center = sum / #g.leaves
end

local function setOpen(g, open)
	if g.isOpen == open then return end
	g.isOpen = open
	for _, l in ipairs(g.leaves) do
		TweenService:Create(l.driver, open and OPEN_INFO or CLOSE_INFO, { Value = open and l.open or l.closed }):Play()
		for _, d in ipairs(l.model:GetDescendants()) do
			if d:IsA("BasePart") and d.Name == "WindowGlass" then d.CanCollide = not open end
		end
	end
end

for _, m in ipairs(CollectionService:GetTagged("AutoDoor")) do addLeaf(m) end
CollectionService:GetInstanceAddedSignal("AutoDoor"):Connect(addLeaf)

while true do
	task.wait(0.25)
	local roots = {}
	for _, plr in ipairs(Players:GetPlayers()) do
		local hrp = plr.Character and plr.Character:FindFirstChild("HumanoidRootPart")
		if hrp then table.insert(roots, hrp.Position) end
	end
	for _, g in pairs(groups) do
		local near = false
		if g.center then
			for _, p in ipairs(roots) do
				if (p - g.center).Magnitude < g.radius then near = true break end
			end
		end
		setOpen(g, near)
	end
end
