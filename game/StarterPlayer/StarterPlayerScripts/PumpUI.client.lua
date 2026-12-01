-- PumpUI (StarterPlayerScripts, 2026-10-21, user: the Harrison County pump list): take the nozzle off the pump (E),
-- put it in your car's filler (E), and THEN a short key list pops in beside the filler: plain white words with a soft
-- shadow, a white keycap after each line:
--   Fill 7.6 gal to Full for $27   [Z]
--   Fill 2.2 gal to Half for $8    [X]      (only under half a tank)
--   Refuel ($3.49/gal)             [C]      (pumps until you press C again or it's full)
--   Take Nozzle                    [F]      (back into your hand; hang it up at the pump with E)
-- While it pumps: the running total and "Stop [C]". Server: FuelService (GameEvents.FuelQuick start / stop / remove).
-- Inserting no longer starts the pump by itself, and the filler's own E prompt is off while your nozzle is in.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local CAS = game:GetService("ContextActionService")
local CS = game:GetService("CollectionService")
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local player = Players.LocalPlayer
local GameEvents = ReplicatedStorage:WaitForChild("GameEvents")
local FuelQuick = GameEvents:WaitForChild("FuelQuick", 30)

local PRICE = 3.49
local ROW_H, KEY, GAP = 24, 24, 5

local gui = Instance.new("BillboardGui")
gui.Name = "PumpList"; gui.Size = UDim2.fromOffset(290, 4 * (ROW_H + GAP))
gui.StudsOffsetWorldSpace = Vector3.new(0, 1.2, 0)
gui.AlwaysOnTop = true; gui.LightInfluence = 0; gui.ResetOnSpawn = false; gui.Enabled = false
gui.MaxDistance = 45
gui.Parent = player:WaitForChild("PlayerGui")

local list = Instance.new("Frame")
list.BackgroundTransparency = 1; list.Size = UDim2.fromScale(1, 1); list.Parent = gui

local rows = {}
for i = 1, 4 do
	local row = Instance.new("Frame")
	row.Name = "Row" .. i; row.BackgroundTransparency = 1
	row.Size = UDim2.new(1, 0, 0, ROW_H); row.Position = UDim2.fromOffset(0, (i - 1) * (ROW_H + GAP))
	row.Parent = list
	local key = Instance.new("TextLabel")
	key.Name = "Key"; key.AnchorPoint = Vector2.new(1, 0.5); key.Position = UDim2.new(1, 0, 0.5, 0); key.Size = UDim2.fromOffset(KEY, KEY)
	key.BackgroundColor3 = Color3.fromRGB(246, 246, 244)
	key.Font = Enum.Font.GothamBold; key.TextSize = 15; key.TextColor3 = Color3.fromRGB(38, 38, 40); key.Text = ""
	key.Parent = row
	local kc = Instance.new("UICorner"); kc.CornerRadius = UDim.new(0, 4); kc.Parent = key
	local ks = Instance.new("UIStroke"); ks.Color = Color3.new(0, 0, 0); ks.Transparency = 0.6; ks.ApplyStrokeMode = Enum.ApplyStrokeMode.Border; ks.Parent = key
	local label = Instance.new("TextLabel")
	label.Name = "Label"; label.BackgroundTransparency = 1; label.AnchorPoint = Vector2.new(1, 0.5)
	label.Size = UDim2.new(1, -(KEY + 8), 1, 0)
	label.Font = Enum.Font.BuilderSansMedium; label.TextSize = 16; label.TextColor3 = Color3.fromRGB(255, 255, 255)
	label.TextStrokeColor3 = Color3.new(0, 0, 0); label.TextStrokeTransparency = 0.6
	label.TextXAlignment = Enum.TextXAlignment.Right; label.Text = ""
	label.Parent = row
	rows[i] = { row = row, key = key, label = label, stroke = ks, hasKey = false, dim = false }
end

-- each row slides in from the right and fades up, one after another
local function popIn()
	for i, r in ipairs(rows) do
		if r.row.Visible then
			local base = r.hasKey and UDim2.new(1, -(KEY + 8), 0.5, 0) or UDim2.new(1, 0, 0.5, 0)
			r.label.Position = base + UDim2.fromOffset(14, 0)
			r.label.TextTransparency = 1; r.label.TextStrokeTransparency = 1
			r.key.BackgroundTransparency = 1; r.key.TextTransparency = 1; r.stroke.Transparency = 1
			local info = TweenInfo.new(0.32, Enum.EasingStyle.Quint, Enum.EasingDirection.Out, 0, false, (i - 1) * 0.06)
			TweenService:Create(r.label, info, { Position = base, TextTransparency = r.dim and 0.35 or 0, TextStrokeTransparency = 0.6 }):Play()
			if r.hasKey then
				TweenService:Create(r.key, info, { BackgroundTransparency = 0.02, TextTransparency = 0 }):Play()
				TweenService:Create(r.stroke, info, { Transparency = 0.6 }):Play()
			end
		end
	end
end

local lastSig = ""
local function setRows(items)
	local sig = {}
	for i, r in ipairs(rows) do
		local it = items[i]
		r.row.Visible = it ~= nil
		if it then
			r.hasKey = it[2] ~= nil; r.dim = it[3] == true
			r.label.Text = it[1]
			r.key.Visible = r.hasKey; r.key.Text = it[2] or ""
			table.insert(sig, (it[2] or "-") .. (it[4] or it[1]))
		end
	end
	-- stack the rows from the bottom so a short list sits low, next to the filler
	local n = #items
	for i, r in ipairs(rows) do
		r.row.Position = UDim2.new(0, 0, 1, -(n - i + 1) * (ROW_H + GAP))
	end
	local s = table.concat(sig, "|")
	if s ~= lastSig then
		lastSig = s
		popIn()
	else
		for _, r in ipairs(rows) do
			if r.row.Visible then
				r.label.Position = r.hasKey and UDim2.new(1, -(KEY + 8), 0.5, 0) or UDim2.new(1, 0, 0.5, 0)
			end
		end
	end
end

local function money(n)
	n = math.max(0, n)
	if n < 10 then return string.format("$%.2f", n) end
	return "$" .. tostring(math.floor(n + 0.5))
end

local current, actions, bound = nil, {}, false
local function onKey(_, state, input)
	if state ~= Enum.UserInputState.Begin then return Enum.ContextActionResult.Pass end
	local a = actions[input.KeyCode]
	if not a or not current or not FuelQuick then return Enum.ContextActionResult.Pass end
	FuelQuick:FireServer(a[1], current, a[2])
	return Enum.ContextActionResult.Sink
end
local function bind(on)
	if on and not bound then
		CAS:BindActionAtPriority("PumpList", onKey, false, 3000, Enum.KeyCode.Z, Enum.KeyCode.X, Enum.KeyCode.C, Enum.KeyCode.F)
		bound = true
	elseif not on and bound then
		CAS:UnbindAction("PumpList")
		bound = false
	end
end

local function myPump()
	local world = workspace:FindFirstChild("World")
	local function scan(folder)
		if not folder then return nil end
		for _, p in ipairs(folder:GetChildren()) do
			if p:GetAttribute("User") == player.UserId and p:GetAttribute("Mode") == "car" then return p end
		end
	end
	local gs = world and world:FindFirstChild("GasStation")
	local hit = scan(gs and gs:FindFirstChild("Pumps"))
	if hit then return hit end
	for _, st in ipairs(CS:GetTagged("FuelStation")) do
		hit = scan(st:FindFirstChild("Pumps"))
		if hit then return hit end
	end
end

local acc, wasShown = 0, false
RunService.Heartbeat:Connect(function(dt)
	acc += dt
	if acc < 0.1 then return end
	acc = 0
	local show = false
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local pump = hum and hum.Health > 0 and not hum.SeatPart and myPump()
	local cap
	if pump then
		for _, c in ipairs(CS:GetTagged("FuelCap")) do if c:GetAttribute("NozzleUser") == player.UserId then cap = c break end end
	end
	local car = cap and cap:FindFirstAncestorOfClass("Model")
	if pump and car then
		current = pump
		actions = {}
		local items = {}
		local stateNow = car:GetAttribute("FuelState")
		local price = cap:GetAttribute("Price") or PRICE
		if stateNow == "filling" then
			local gal, sale = car:GetAttribute("FuelGallons") or 0, car:GetAttribute("FuelSale") or 0
			local target = car:GetAttribute("FuelTarget")
			table.insert(items, { target and string.format("%.1f of %.1f gal   %s", gal, target, money(sale)) or string.format("%.1f gal   %s", gal, money(sale)), nil, false, "progress" })
			table.insert(items, { "Stop", "C" })
			actions[Enum.KeyCode.C] = { "stop" }
		else
			local tank = car:GetAttribute("TankGallons") or 18
			local fuel = car:GetAttribute("Fuel") or 0
			local need, half = (1 - fuel) * tank, (0.5 - fuel) * tank
			if need > 0.05 then
				table.insert(items, { string.format("Fill %.1f gal to Full for %s", need, money(need * price)), "Z" })
				actions[Enum.KeyCode.Z] = { "start", "full" }
				if half > 0.05 then
					table.insert(items, { string.format("Fill %.1f gal to Half for %s", half, money(half * price)), "X" })
					actions[Enum.KeyCode.X] = { "start", "half" }
				end
				table.insert(items, { string.format("Refuel  ($%.2f/gal)", price), "C" })
				actions[Enum.KeyCode.C] = { "start", "open" }
			else
				table.insert(items, { "Tank full", nil, true })
			end
		end
		table.insert(items, { "Take Nozzle", "F" })
		actions[Enum.KeyCode.F] = { "remove" }
		setRows(items)
		gui.Adornee = cap
		-- beside the filler, toward the camera's left so the car body isn't covered
		local cam = workspace.CurrentCamera
		local side = cam and cam.CFrame.RightVector or Vector3.xAxis
		gui.StudsOffsetWorldSpace = Vector3.new(0, 0.8, 0) - Vector3.new(side.X, 0, side.Z).Unit * 5
		show = true
	end
	if not show then current = nil; actions = {}; lastSig = "" end
	if show and not wasShown then lastSig = "" end
	wasShown = show
	gui.Enabled = show
	bind(show)
end)
