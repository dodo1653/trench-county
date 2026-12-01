-- JobClient (StarterPlayerScripts, 2026-10-19): the starter jobs' client side (server: JobService).
--   * shows only the job prompt you need right now (the server's prompts are shared; each client hides the rest)
--   * the shift card: a small printed slip on the right, the same family as the cash ledger and the fuel ticket.
--     Barista: the order ticket and its steps (done steps struck through). Sweeper: pieces this round, next pay.
--     "Clock out" (or the x) ends the shift.
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local CS = game:GetService("CollectionService")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local player = Players.LocalPlayer
local GameEvents = RS:WaitForChild("GameEvents")
local Update = GameEvents:WaitForChild("JobUpdate")
local Action = GameEvents:WaitForChild("JobAction")

local STOCK = Color3.fromRGB(226, 218, 200)
local STOCK_DK = Color3.fromRGB(206, 196, 174)
local INK = Color3.fromRGB(38, 32, 28)
local INK_SOFT = Color3.fromRGB(104, 94, 82)
local RED = Color3.fromRGB(132, 36, 28)
local F_HEAD = Font.fromEnum(Enum.Font.Antique)
local F_BODY = Font.fromEnum(Enum.Font.Garamond)
local F_ITAL = Font.new("rbxasset://fonts/families/Guru.json", Enum.FontWeight.Regular, Enum.FontStyle.Italic)
local F_BODY_B = Font.new("rbxasset://fonts/families/Merriweather.json", Enum.FontWeight.Bold)

local state = { job = nil }

-- ---------------------------------------------------------------- prompts: only the one you need
local function wanted(pr)
	local job, step = pr:GetAttribute("Job"), pr:GetAttribute("Step")
	if step == "clock" then
		pr.ActionText = (state.job == job) and "Clock out" or (job == "barista" and "Work the counter" or "Sweep the streets")
		return state.job == nil or state.job == job
	end
	if state.job ~= job then return false end
	if job == "sweeper" then
		if step == "empty" then return player:GetAttribute("JobStep") == "empty" end
		-- sweeping needs the broom in your hands and room in the bag
		local char = player.Character
		local broom = false
		if char then for _, t in ipairs(char:GetChildren()) do if t:IsA("Tool") and t:GetAttribute("JobItem") == "broom" then broom = true end end end
		return step == "sweep" and broom and player:GetAttribute("JobStep") == "sweep"
	end
	local o = state.order
	if not o or o.step ~= step then return false end
	if step == "serve" then return pr:GetAttribute("Dest") == o.destIndex end
	return true
end
local function refreshPrompts()
	for _, pr in ipairs(CS:GetTagged("JobPrompt")) do
		if pr:IsA("ProximityPrompt") then pr.Enabled = wanted(pr) end
	end
end
CS:GetInstanceAddedSignal("JobPrompt"):Connect(function(pr) if pr:IsA("ProximityPrompt") then pr.Enabled = wanted(pr) end end)

-- ---------------------------------------------------------------- the shift card
local function new(class, props, parent)
	local o = Instance.new(class)
	for k, v in pairs(props) do o[k] = v end
	o.Parent = parent
	return o
end
local function money(n)
	local s = tostring(math.floor(n or 0)):reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", "")
	return "$" .. s
end
local function text(parent, str, font, size, color, pos, sz, xa)
	return new("TextLabel", { BackgroundTransparency = 1, Text = str, FontFace = font, TextSize = size, TextColor3 = color, Position = pos, Size = sz,
		TextXAlignment = xa or Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, RichText = true }, parent)
end
local gui = new("ScreenGui", { Name = "JobCard", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 28, Enabled = false }, player:WaitForChild("PlayerGui"))
local W = 290
local card = new("Frame", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -24, 0, 168), Size = UDim2.fromOffset(W, 214),
	BackgroundColor3 = STOCK, BorderSizePixel = 0 }, gui)
local scale = new("UIScale", {}, card)
local function rescale()
	local vp = workspace.CurrentCamera.ViewportSize
	scale.Scale = math.clamp(math.min(vp.X / 1500, vp.Y / 860) * 1.15, 0.75, 1.15)
end
rescale(); workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(rescale)
new("UIGradient", { Rotation = 90, Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, STOCK), ColorSequenceKeypoint.new(0.7, STOCK), ColorSequenceKeypoint.new(1, STOCK_DK) }) }, card)
for i, inset in ipairs({ 6, 9 }) do
	local f = new("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(inset, inset), Size = UDim2.new(1, -inset * 2, 1, -inset * 2) }, card)
	new("UIStroke", { Color = INK, Thickness = i == 1 and 1.2 or 0.6, Transparency = 0.1 }, f)
end
local head = text(card, "", F_HEAD, 13, INK_SOFT, UDim2.fromOffset(18, 14), UDim2.fromOffset(220, 16))
local sub = text(card, "", F_ITAL, 15, INK, UDim2.fromOffset(18, 30), UDim2.new(1, -60, 0, 18))
local closeX = new("TextButton", { Text = "\u{00D7}", FontFace = F_BODY, TextSize = 24, TextColor3 = INK, BackgroundTransparency = 1, AutoButtonColor = false,
	AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 8), Size = UDim2.fromOffset(24, 24) }, card)
closeX.MouseEnter:Connect(function() closeX.TextColor3 = RED end)
closeX.MouseLeave:Connect(function() closeX.TextColor3 = INK end)
new("Frame", { BackgroundColor3 = INK, BorderSizePixel = 0, Position = UDim2.fromOffset(18, 54), Size = UDim2.new(1, -36, 0, 1), BackgroundTransparency = 0.3 }, card)
local big = text(card, "", F_BODY_B, 18, INK, UDim2.fromOffset(18, 62), UDim2.new(1, -36, 0, 24))
local lines = {}
for i = 1, 4 do lines[i] = text(card, "", F_BODY, 16, INK, UDim2.fromOffset(18, 88 + (i - 1) * 21), UDim2.new(1, -36, 0, 20)) end
local barBack = new("Frame", { BackgroundColor3 = INK, BackgroundTransparency = 0.82, BorderSizePixel = 0, Position = UDim2.fromOffset(18, 140), Size = UDim2.new(1, -36, 0, 4), Visible = false }, card)
local barFill = new("Frame", { BackgroundColor3 = INK, BorderSizePixel = 0, Size = UDim2.fromScale(0, 1) }, barBack)
new("Frame", { BackgroundColor3 = INK, BorderSizePixel = 0, Position = UDim2.new(0, 18, 1, -40), Size = UDim2.new(1, -36, 0, 1), BackgroundTransparency = 0.3 }, card)
local paid = text(card, "", F_BODY, 15, INK, UDim2.new(0, 18, 1, -34), UDim2.fromOffset(170, 20))
local out = new("TextButton", { Text = "Clock out", FontFace = F_ITAL, TextSize = 15, TextColor3 = RED, BackgroundTransparency = 1, AutoButtonColor = false,
	AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -18, 1, -34), Size = UDim2.fromOffset(90, 20), TextXAlignment = Enum.TextXAlignment.Right }, card)
new("Frame", { BackgroundColor3 = RED, BorderSizePixel = 0, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 1, -1), Size = UDim2.new(0, 64, 0, 1) }, out)
local function quit() task.spawn(function() Action:InvokeServer("quit") end) end
out.MouseButton1Click:Connect(quit)
closeX.MouseButton1Click:Connect(quit)

local STEPS = {
	{ id = "grind", label = "Grind the beans" },
	{ id = "shot", label = "Pull the shot" },
	{ id = "milk", label = "Steam the milk", milk = true },
	{ id = "serve", label = "" },
}
local ORDER = { grind = 1, shot = 2, milk = 3, serve = 4 }
local waitUntil, roundUntil = nil, nil

local function render()
	local st = state
	if not st.job then gui.Enabled = false; return end
	gui.Enabled = true
	paid.Text = "Paid this shift  <b>" .. money(st.earned) .. "</b>"
	for _, l in ipairs(lines) do l.Text = "" end
	barBack.Visible = false
	if st.job == "barista" then
		head.Text = "TRENCH CAFE"
		sub.Text = "Barista on shift"
		local o = st.order
		if not o or o.step == "wait" then
			big.Text = "Waiting for a ticket"
			waitUntil = o and o.wait and (os.clock() + o.wait) or nil
			lines[1].Text = '<font color="#685e52"><i>The till prints the next order soon.</i></font>'
			lines[2].Text = '<font color="#685e52">' .. tostring(st.orders or 0) .. " served this shift</font>"
		else
			waitUntil = nil
			big.Text = "No. " .. o.no .. "   " .. o.drink
			local cur = ORDER[o.step] or 1
			local n = 0
			for i, s in ipairs(STEPS) do
				if not s.milk or o.milk then
					n += 1
					local label = s.id == "serve" and (o.takeaway and "Put it out for takeaway" or ("Serve it at " .. o.dest)) or s.label
					if i < cur then lines[n].Text = '<font color="#685e52"><s>' .. label .. "</s></font>"
					elseif i == cur then lines[n].Text = "<b>\u{2022}  " .. label .. "</b>"
					else lines[n].Text = '<font color="#685e52">' .. label .. "</font>" end
				end
			end
		end
	else
		head.Text = "MAIN STREET"
		sub.Text = "Street sweeper on shift"
		local full = (st.bag or 0) >= (st.bagSize or 5)
		big.Text = full and "Bag full" or string.format("Bag   %d / %d", st.bag or 0, st.bagSize or 5)
		roundUntil = nil
		barBack.Visible = true
		barFill.Size = UDim2.fromScale(math.clamp((st.bag or 0) / (st.bagSize or 5), 0, 1), 1)
		lines[1].Text = full and "<b>\u{2022}  Tip it into the green cart: $25</b>"
			or '<font color="#685e52"><i>Litter turns up on the pavements around the cafe.</i></font>'
		lines[3].Text = (not st.hasBroom) and '<font color="#842418">You dropped your broom. Pick it up to sweep.</font>'
			or string.format('<font color="#685e52">%d bags tipped in this shift</font>', st.bags or 0)
	end
end

RunService.Heartbeat:Connect(function()
	if not gui.Enabled then return end
	if state.job == "barista" and waitUntil then
		local left = math.max(0, waitUntil - os.clock())
		lines[3].Text = string.format('<font color="#685e52">Next ticket in about %ds</font>', math.ceil(left))
	end
end)

-- (the floating "wanted" tags were replaced by real signs in JobService: chalkboards and an enamel plate on the cart)
local function refreshTags() end

Update.OnClientEvent:Connect(function(st)
	local was = state.job
	state = st or { job = nil }
	render()
	refreshPrompts()
	refreshTags()
	if state.job and not was then
		card.Position = UDim2.new(1, 320, 0, 168)
		TweenService:Create(card, TweenInfo.new(0.35, Enum.EasingStyle.Quint), { Position = UDim2.new(1, -24, 0, 168) }):Play()
	end
end)
refreshPrompts()
local function watchChar(char)
	char.ChildAdded:Connect(function(c) if c:IsA("Tool") then refreshPrompts() end end)
	char.ChildRemoved:Connect(function(c) if c:IsA("Tool") then refreshPrompts() end end)
end
if player.Character then watchChar(player.Character) end
player.CharacterAdded:Connect(watchChar)
player:GetAttributeChangedSignal("JobStep"):Connect(refreshPrompts)
task.spawn(function() pcall(function() Action:InvokeServer("state") end) end)
