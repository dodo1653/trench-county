-- VELLANO car catalogue (RDR2-style printed catalogue: parchment pages, woodtype + Garamond, red ink).
-- Same remotes as before: GetOwnedCars / HasSpawnedCar (RF), BuyCar / SpawnCar / DespawnCar (RE),
-- GetPlayerData (RF), UpdateStats (rol, points, rank, dollars). Opens from the "DealershipPrompt".
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local ProximityPromptService = game:GetService("ProximityPromptService")

local player = Players.LocalPlayer
local GameEvents = ReplicatedStorage:WaitForChild("GameEvents")
local VehicleCatalog = require(ReplicatedStorage:WaitForChild("VehicleCatalog"))

local PAPER = Color3.fromRGB(226, 210, 176)
local PAPER_DK = Color3.fromRGB(196, 176, 136)
local INK = Color3.fromRGB(38, 28, 20)
local INK_SOFT = Color3.fromRGB(92, 74, 56)
local RED = Color3.fromRGB(140, 30, 24)
local LEATHER = Color3.fromRGB(44, 28, 20)
local WOOD = Font.fromEnum(Enum.Font.Antique)
local SERIF = Font.fromEnum(Enum.Font.Garamond)
local SERIF_I = Font.new(SERIF.Family, Enum.FontWeight.Regular, Enum.FontStyle.Italic)
local SERIF_B = Font.new(SERIF.Family, Enum.FontWeight.Bold, Enum.FontStyle.Normal)

local function money(n)
	local s = tostring(math.floor(n or 0)):reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", "")
	return "$" .. s
end
local function new(class, props, parent)
	local o = Instance.new(class)
	for k, v in pairs(props) do o[k] = v end
	o.Parent = parent
	return o
end
local function label(parent, text, font, size, color, pos, sz, xa, ya)
	return new("TextLabel", { BackgroundTransparency = 1, BorderSizePixel = 0, Text = text, FontFace = font, TextSize = size, TextColor3 = color, Position = pos, Size = sz,
		TextXAlignment = xa or Enum.TextXAlignment.Left, TextYAlignment = ya or Enum.TextYAlignment.Center, TextWrapped = true }, parent)
end
local function rule(parent, y, inset, thick, color, transp)
	return new("Frame", { BackgroundColor3 = color or INK, BackgroundTransparency = transp or 0.25, BorderSizePixel = 0,
		Position = UDim2.new(0, inset, 0, y), Size = UDim2.new(1, -2 * inset, 0, thick or 1) }, parent)
end
local function ornament(parent, y)
	rule(parent, y, 70, 1, INK, 0.35)
	local d = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, y + 0.5), Size = UDim2.fromOffset(9, 9), Rotation = 45,
		BackgroundColor3 = PAPER, BorderSizePixel = 0 }, parent)
	new("UIStroke", { Color = INK, Thickness = 1.2, Transparency = 0.2 }, d)
end

-- ============ BUILD ============
local gui = new("ScreenGui", { Name = "CarDealershipUI", ResetOnSpawn = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, Enabled = false,
	DisplayOrder = 50, IgnoreGuiInset = true }, player:WaitForChild("PlayerGui"))
local overlay = new("TextButton", { Name = "Overlay", Text = "", AutoButtonColor = false, Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0),
	BackgroundTransparency = 0.35, BorderSizePixel = 0 }, gui)
overlay.Interactable = false   -- mouse input passes through (right-drag still turns the camera)
local book = new("Frame", { Name = "Panel", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(940, 580),
	BackgroundColor3 = LEATHER, BorderSizePixel = 0 }, gui)
new("UICorner", { CornerRadius = UDim.new(0, 6) }, book)
new("UIStroke", { Color = Color3.fromRGB(20, 12, 8), Thickness = 2 }, book)
local scale = new("UIScale", {}, book)
local function rescale()
	local vp = workspace.CurrentCamera.ViewportSize
	scale.Scale = math.clamp(math.min(vp.X / 1040, vp.Y / 660), 0.5, 1.2)
end
rescale()
workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(rescale)

local rng = Random.new(1928)
local function page(xScale, spineOnRight)
	local p = new("Frame", { Position = UDim2.new(xScale, xScale == 0 and 12 or 2, 0, 12), Size = UDim2.new(0.5, -14, 1, -24), BackgroundColor3 = PAPER, BorderSizePixel = 0, ClipsDescendants = true }, book)
	-- darker toward the spine and the outer edges (aged paper)
	new("UIGradient", { Rotation = 0, Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, spineOnRight and Color3.fromRGB(214, 196, 158) or Color3.fromRGB(176, 156, 118)),
		ColorSequenceKeypoint.new(0.1, PAPER), ColorSequenceKeypoint.new(0.88, PAPER),
		ColorSequenceKeypoint.new(1, spineOnRight and Color3.fromRGB(176, 156, 118) or Color3.fromRGB(214, 196, 158)) }) }, p)
	-- foxing spots
	for i = 1, 9 do
		local s = rng:NextInteger(6, 22)
		local spot = new("Frame", { Position = UDim2.new(rng:NextNumber(0.03, 0.95), 0, rng:NextNumber(0.03, 0.95), 0), Size = UDim2.fromOffset(s, s),
			BackgroundColor3 = Color3.fromRGB(150, 110, 70), BackgroundTransparency = rng:NextNumber(0.86, 0.93), BorderSizePixel = 0 }, p)
		new("UICorner", { CornerRadius = UDim.new(1, 0) }, spot)
	end
	-- double ink border
	for k, inset in ipairs({ 14, 19 }) do
		local b = new("Frame", { Position = UDim2.fromOffset(inset, inset), Size = UDim2.new(1, -2 * inset, 1, -2 * inset), BackgroundTransparency = 1 }, p)
		new("UIStroke", { Color = INK, Thickness = k == 1 and 1.6 or 0.8, Transparency = 0.25 }, b)
	end
	return p
end
local left, right = page(0, true), page(0.5, false)
new("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 12), Size = UDim2.new(0, 4, 1, -24), BackgroundColor3 = Color3.fromRGB(70, 52, 36), BorderSizePixel = 0 }, book)

-- left page: masthead + index
label(left, "VELLANO", WOOD, 54, INK, UDim2.fromOffset(0, 34), UDim2.new(1, 0, 0, 56), Enum.TextXAlignment.Center)
label(left, "Fine Motor Cars  ·  Catalogue of the Season", SERIF_I, 17, INK_SOFT, UDim2.fromOffset(0, 92), UDim2.new(1, 0, 0, 20), Enum.TextXAlignment.Center)
ornament(left, 124)
local list = new("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(44, 140), Size = UDim2.new(1, -88, 1, -230) }, left)
new("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, list)
ornament(left, 494)
local funds = label(left, "", SERIF, 18, INK, UDim2.fromOffset(44, 506), UDim2.new(1, -88, 0, 22), Enum.TextXAlignment.Center)

-- right page: the selected car
local plateNo = label(right, "", SERIF_I, 16, INK_SOFT, UDim2.fromOffset(44, 38), UDim2.new(1, -88, 0, 18))
local carName = label(right, "", WOOD, 44, INK, UDim2.fromOffset(44, 56), UDim2.new(1, -88, 0, 50))
rule(right, 112, 44, 2, INK, 0.2)
rule(right, 116, 44, 1, INK, 0.45)
-- finish plate (the paint colour, framed like a printed colour sample)
local plate = new("Frame", { Position = UDim2.fromOffset(44, 132), Size = UDim2.fromOffset(96, 64), BackgroundColor3 = Color3.new(), BorderSizePixel = 0, Visible = false }, right)
new("UIStroke", { Color = INK, Thickness = 1.5 }, plate)
new("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(150, 150, 150)) }, plate)
-- the car itself, as a printed plate: a framed window turning slowly on the page
local shot = new("ViewportFrame", { Position = UDim2.fromOffset(44, 124), Size = UDim2.new(1, -88, 0, 100), BackgroundColor3 = Color3.fromRGB(206, 192, 160),
	BorderSizePixel = 0, Ambient = Color3.fromRGB(150, 142, 128), LightColor = Color3.fromRGB(255, 240, 214), LightDirection = Vector3.new(-0.4, -1, -0.5) }, right)
new("UIStroke", { Color = INK, Thickness = 1.5, Transparency = 0.15 }, shot)
new("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(196, 190, 180)) }, shot)
local shotCam = new("Camera", { FieldOfView = 24 }, shot)
shot.CurrentCamera = shotCam
local shotState = { model = nil, centre = Vector3.zero, base = {}, spin = 0 }
local desc = label(right, "", SERIF_I, 16, INK, UDim2.fromOffset(44, 228), UDim2.new(1, -88, 0, 36), Enum.TextXAlignment.Left, Enum.TextYAlignment.Top)
-- RDR2-style segmented stat bars
local function statBar(y, name)
	label(right, name, SERIF, 17, INK, UDim2.fromOffset(44, y), UDim2.fromOffset(110, 20))
	local segs = {}
	for i = 1, 10 do
		segs[i] = new("Frame", { Position = UDim2.fromOffset(160 + (i - 1) * 25, y + 4), Size = UDim2.fromOffset(21, 12), BackgroundColor3 = INK, BorderSizePixel = 0 }, right)
		new("UIStroke", { Color = INK, Thickness = 1, Transparency = 0.3 }, segs[i])
	end
	return function(f)
		local n = math.clamp(math.floor(f * 10 + 0.5), 1, 10)
		for i, s in ipairs(segs) do s.BackgroundTransparency = i <= n and 0.1 or 1 end
	end
end
ornament(right, 266)
local setSpeed = statBar(278, "Top speed")
local setPower = statBar(302, "Power")
local setPrestige = statBar(326, "Prestige")
ornament(right, 352)
local priceLbl = label(right, "", SERIF_B, 34, INK, UDim2.fromOffset(44, 362), UDim2.new(1, -88, 0, 40), Enum.TextXAlignment.Center)
local stateLbl = label(right, "", SERIF_I, 17, RED, UDim2.fromOffset(44, 402), UDim2.new(1, -88, 0, 20), Enum.TextXAlignment.Center)
-- stamped-ink action button
local action = new("TextButton", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 432), Size = UDim2.fromOffset(250, 50),
	BackgroundColor3 = PAPER_DK, BackgroundTransparency = 0.4, BorderSizePixel = 0, AutoButtonColor = false, Text = "", }, right)
new("UIStroke", { Color = INK, Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, action)
local inner = new("Frame", { Position = UDim2.fromOffset(4, 4), Size = UDim2.new(1, -8, 1, -8), BackgroundTransparency = 1 }, action)
new("UIStroke", { Color = INK, Thickness = 0.8, Transparency = 0.3 }, inner)
local actionText = label(action, "PURCHASE", WOOD, 26, INK, UDim2.fromScale(0, 0), UDim2.fromScale(1, 1), Enum.TextXAlignment.Center)
local note = label(right, "", SERIF_I, 16, INK_SOFT, UDim2.fromOffset(44, 492), UDim2.new(1, -88, 0, 20), Enum.TextXAlignment.Center)
local closeBtn = new("TextButton", { Name = "CloseBtn", AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -40, 1, -30), Size = UDim2.fromOffset(110, 24),
	BackgroundTransparency = 1, Text = "Close the book", FontFace = SERIF_I, TextSize = 17, TextColor3 = RED, TextXAlignment = Enum.TextXAlignment.Right }, right)

local xDisc = new("TextButton", { Name = "CloseX", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(1, -4, 0, 4), Size = UDim2.fromOffset(34, 34),
	BackgroundColor3 = LEATHER, BorderSizePixel = 0, AutoButtonColor = false, Text = "\u{00D7}", FontFace = SERIF_I, TextSize = 26, TextColor3 = PAPER, ZIndex = 10 }, book)
new("UICorner", { CornerRadius = UDim.new(1, 0) }, xDisc)
new("UIStroke", { Color = Color3.fromRGB(20, 12, 8), Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, xDisc)
xDisc.MouseEnter:Connect(function() xDisc.TextColor3 = Color3.new(1, 1, 1) end)
xDisc.MouseLeave:Connect(function() xDisc.TextColor3 = PAPER end)

-- ============ STATE ============
local items = {}   -- the book lists cars cheapest first; cars marked hidden (2026-10-21: the Toro 9 Nero / Oro) are off the list
for _, c in ipairs(VehicleCatalog.Items) do if not c.hidden then table.insert(items, c) end end
table.sort(items, function(x, y) return x.price < y.price end)
local maxSpeed, maxTorque, maxPrice = 0, 0, 0
for _, c in ipairs(items) do maxSpeed = math.max(maxSpeed, c.maxSpeed or 0); maxTorque = math.max(maxTorque, c.torque or 0); maxPrice = math.max(maxPrice, c.price) end
local owned, spawnedId, dollars, selected = {}, nil, 0, items[1].id
local rows = {}
local busy = false

local function refresh()
	local ok, res = pcall(function() return GameEvents.GetOwnedCars:InvokeServer() end)
	owned = {}
	if ok and type(res) == "table" then for _, c in ipairs(res) do owned[c.id] = true end end
	local ok2, has, id = pcall(function() return GameEvents.HasSpawnedCar:InvokeServer() end)
	spawnedId = (ok2 and has) and id or nil
	local ok3, data = pcall(function() return GameEvents.GetPlayerData:InvokeServer() end)
	if ok3 and type(data) == "table" then dollars = data.dollars or dollars end
end

local function renderList()
	for _, c in ipairs(items) do
		local r = rows[c.id]
		local isSel = c.id == selected
		r.marker.Visible = isSel
		r.name.FontFace = isSel and SERIF_B or SERIF
		r.price.Text = owned[c.id] and (spawnedId == c.id and "Out front" or "Owned") or money(c.price)
		r.price.TextColor3 = owned[c.id] and RED or INK
		r.price.FontFace = owned[c.id] and SERIF_I or SERIF
	end
	funds.Text = "Funds on account   " .. money(dollars)
end

local function renderDetail()
	local c = VehicleCatalog.Get(selected)
	plateNo.Text = "No. " .. c.order .. " of " .. #items
	carName.Text = c.name
	plate.BackgroundColor3 = c.paint
	desc.Text = c.desc or ""
	desc.TextWrapped = true
	-- the plate: this car, 3/4 from the front
	if shotState.id ~= c.id then
		shotState.id = c.id
		if shotState.model then shotState.model:Destroy(); shotState.model = nil end
		local prev = game:GetService("ReplicatedStorage"):FindFirstChild("Previews")
		local tpl = prev and prev:FindFirstChild("Cars") and prev.Cars:FindFirstChild(c.id)
		if tpl then
			local m = tpl:Clone()
			-- 2026-10-21 (FPS drop when the book opened): the preview is the full ~300k-triangle car; the cabin and the
			-- underside can't be seen in a 3/4 exterior shot, so they're dropped from the plate's copy
			local HIDDEN = { "Seat", "Carpet", "Headliner", "Dash", "DoorCard", "Gauge", "HeadUnit", "Steer", "TrimInt", "Upholstery",
				"Leather", "Belts", "Screen", "Cabin", "Liner", "Under", "Radiator", "Rod", "Arm", "Display", "Interior", "ChromeInt", "CarbonInt", "Wheel$" }
			for _, p in ipairs(m:GetDescendants()) do
				if p:IsA("BasePart") then
					for _, pat in ipairs(HIDDEN) do if p.Name:match(pat) then p:Destroy() break end end
				end
			end
			m.Parent = shot
			local cf, size = m:GetBoundingBox()
			shotState.model, shotState.centre, shotState.base, shotState.spin = m, cf.Position, {}, 0
			for _, p in ipairs(m:GetChildren()) do shotState.base[p] = CFrame.new(cf.Position):ToObjectSpace(p.CFrame) end
			-- fill the wide plate: frame the car's length across it, a low 3/4 view from the front
			local dist = math.max(size.X, size.Z) / (2 * math.tan(math.rad(12))) * 0.50
			shotCam.CFrame = CFrame.lookAt(cf.Position + Vector3.new(0, size.Y * 0.30, 0) + Vector3.new(-0.88, 0, -0.47).Unit * dist, cf.Position - Vector3.new(0, size.Y * 0.06, 0))
		end
	end
	setSpeed((c.maxSpeed or 0) / maxSpeed)
	setPower((c.torque or 0) / maxTorque)
	setPrestige(math.log(c.price) / math.log(maxPrice))
	priceLbl.Text = money(c.price)
	if owned[c.id] then
		if spawnedId == c.id then
			stateLbl.Text = "Waiting for you out front"; actionText.Text = "STORE IT"
		else
			stateLbl.Text = "In your garage"; actionText.Text = "TAKE IT OUT"
		end
	else
		stateLbl.Text = dollars >= c.price and "" or ("Short by " .. money(c.price - dollars))
		actionText.Text = "PURCHASE"
	end
end

for _, c in ipairs(items) do
	local row = new("TextButton", { Name = c.id, BackgroundTransparency = 1, Text = "", AutoButtonColor = false, Size = UDim2.new(1, 0, 0, 34), LayoutOrder = c.order }, list)
	local marker = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0, 6, 0.5, 0), Size = UDim2.fromOffset(8, 8), Rotation = 45, BackgroundColor3 = RED, BorderSizePixel = 0, Visible = false }, row)
	local name = label(row, c.name, SERIF, 21, INK, UDim2.fromOffset(20, 0), UDim2.new(0.55, 0, 1, 0))
	local price = label(row, "", SERIF, 19, INK, UDim2.new(0.55, 0, 0, 0), UDim2.new(0.45, 0, 1, 0), Enum.TextXAlignment.Right)
	-- dotted leader between the name and the price
	local leader = label(row, string.rep(".  ", 40), SERIF, 14, INK_SOFT, UDim2.new(0, 20, 0, 4), UDim2.new(1, -20, 1, 0), Enum.TextXAlignment.Center)
	leader.TextWrapped = false; leader.ClipsDescendants = true; leader.ZIndex = 0; leader.TextTransparency = 0.5
	name.ZIndex = 2; price.ZIndex = 2
	name.AutomaticSize = Enum.AutomaticSize.X; name.Size = UDim2.new(0, 0, 1, 0)
	price.AutomaticSize = Enum.AutomaticSize.X; price.AnchorPoint = Vector2.new(1, 0); price.Position = UDim2.new(1, 0, 0, 0); price.Size = UDim2.new(0, 0, 1, 0)
	-- the leader runs from the end of the name to the start of the price (no paper-coloured masks: they showed as boxes)
	leader.TextXAlignment = Enum.TextXAlignment.Left
	local function fitLeader()
		local k = (scale and scale.Scale and scale.Scale > 0) and scale.Scale or 1   -- the book's UIScale: TextBounds/AbsoluteSize are scaled pixels
		local x0 = 20 + name.TextBounds.X / k + 6
		local w = row.AbsoluteSize.X / k - x0 - price.TextBounds.X / k - 8
		leader.Position = UDim2.new(0, x0, 0, 4); leader.Size = UDim2.new(0, math.max(w, 0), 1, 0)
	end
	name:GetPropertyChangedSignal("TextBounds"):Connect(fitLeader)
	price:GetPropertyChangedSignal("TextBounds"):Connect(fitLeader)
	row:GetPropertyChangedSignal("AbsoluteSize"):Connect(fitLeader)
	task.defer(fitLeader)
	rows[c.id] = { marker = marker, name = name, price = price }
	row.MouseButton1Click:Connect(function() selected = c.id; renderList(); renderDetail() end)
	row.MouseEnter:Connect(function() name.TextColor3 = RED end)
	row.MouseLeave:Connect(function() name.TextColor3 = INK end)
end

action.MouseEnter:Connect(function() action.BackgroundTransparency = 0.1 end)
action.MouseLeave:Connect(function() action.BackgroundTransparency = 0.4 end)
action.MouseButton1Click:Connect(function()
	if busy then return end
	busy = true
	local c = VehicleCatalog.Get(selected)
	if not owned[c.id] then
		note.Text = "Drawing up the papers…"
		GameEvents.BuyCar:FireServer(c.id)
		task.wait(0.7); refresh()
		note.Text = owned[c.id] and "Signed and paid. It's yours." or "The bank declined."
	elseif spawnedId == c.id then
		GameEvents.DespawnCar:FireServer()
		task.wait(0.5); refresh()
		note.Text = "Returned to the garage."
	else
		GameEvents.SpawnCar:FireServer(c.id)
		task.wait(0.6); refresh()
		note.Text = spawnedId == c.id and "Brought round to the bays out front." or "No bay is free right now."
	end
	renderList(); renderDetail()
	busy = false
end)

-- ============ OPEN / CLOSE ============
local function open()
	refresh()
	note.Text = ""
	renderList(); renderDetail()
	gui.Enabled = true
	book.Position = UDim2.new(0.5, 0, 0.53, 0)
	overlay.BackgroundTransparency = 1
	TweenService:Create(book, TweenInfo.new(0.35, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { Position = UDim2.fromScale(0.5, 0.5) }):Play()
	TweenService:Create(overlay, TweenInfo.new(0.3), { BackgroundTransparency = 0.35 }):Play()
end
local function close()
	TweenService:Create(book, TweenInfo.new(0.2, Enum.EasingStyle.Quint, Enum.EasingDirection.In), { Position = UDim2.new(0.5, 0, 0.53, 0) }):Play()
	TweenService:Create(overlay, TweenInfo.new(0.2), { BackgroundTransparency = 1 }):Play()
	task.wait(0.2)
	gui.Enabled = false
end
closeBtn.MouseButton1Click:Connect(close)
xDisc.MouseButton1Click:Connect(close)
game:GetService("UserInputService").InputBegan:Connect(function(i) if gui.Enabled and i.KeyCode == Enum.KeyCode.Escape then close() end end)
overlay.MouseButton1Click:Connect(close)
ProximityPromptService.PromptTriggered:Connect(function(prompt)
	if prompt.Name == "DealershipPrompt" then open() end
end)
GameEvents.UpdateStats.OnClientEvent:Connect(function(_rol, _points, _rank, d)
	if d then dollars = d; if gui.Enabled then renderList(); renderDetail() end end
end)

-- the car on the plate turns slowly while the book is open
game:GetService("RunService").RenderStepped:Connect(function(dt)
	if not shotState.model or not shot:IsDescendantOf(game) or not shot.Visible then return end
	-- the car stands still on the plate: a moving model makes the ViewportFrame redraw the whole car every frame
	do return end
end)
