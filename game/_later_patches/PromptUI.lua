-- PromptUI: every interaction prompt ("E" etc.) drawn in a quiet frontier style instead of Roblox's default bubble.
-- A small key disc with a thin cream ring, the action in serif type, the object name in small caps above it,
-- and a thin gold rule that fills while you hold. No boxes, no glow. All prompts are switched to Custom locally,
-- so server scripts keep creating ordinary ProximityPrompts.
local Players = game:GetService("Players")
local PPS = game:GetService("ProximityPromptService")
local UIS = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local player = Players.LocalPlayer
local gui = player:WaitForChild("PlayerGui")

local CREAM = Color3.fromRGB(236, 229, 214)
local MUTED = Color3.fromRGB(176, 168, 152)
local GOLD = Color3.fromRGB(201, 164, 98)
local SERIF = Font.fromEnum(Enum.Font.Merriweather)
local SANS = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Medium)
local SANS_B = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Bold)

local function new(class, props, parent)
	local o = Instance.new(class)
	for k, v in pairs(props) do o[k] = v end
	o.Parent = parent
	return o
end

-- every prompt in the world uses this UI (local change only)
local function claim(d)
	if d:IsA("ProximityPrompt") then d.Style = Enum.ProximityPromptStyle.Custom end
end
for _, d in ipairs(workspace:GetDescendants()) do claim(d) end
workspace.DescendantAdded:Connect(claim)

local GAMEPAD = {
	ButtonX = "X", ButtonY = "Y", ButtonA = "A", ButtonB = "B", ButtonL1 = "LB", ButtonR1 = "RB", ButtonL2 = "LT", ButtonR2 = "RT",
	DPadUp = "Up", DPadDown = "Dn", DPadLeft = "Lt", DPadRight = "Rt",
}
local function keyText(prompt, inputType)
	if inputType == Enum.ProximityPromptInputType.Gamepad then
		return GAMEPAD[prompt.GamepadKeyCode.Name] or prompt.GamepadKeyCode.Name
	elseif inputType == Enum.ProximityPromptInputType.Touch then
		return ""
	end
	local s = UIS:GetStringForKeyCode(prompt.KeyboardKeyCode)
	if s == nil or s == "" then s = prompt.KeyboardKeyCode.Name end
	return string.upper(s)
end

local function scaleFor()
	local vp = workspace.CurrentCamera.ViewportSize
	return math.clamp(vp.Y / 1080, 0.78, 1.1)
end

local function build(prompt, inputType)
	local bb = new("BillboardGui", {
		Name = "PromptUI", AlwaysOnTop = true, LightInfluence = 0, ResetOnSpawn = false, Active = true,
		Size = UDim2.fromOffset(260, 52), SizeOffset = Vector2.new(0.42, 0), ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Adornee = prompt.Parent, ClipsDescendants = false, MaxDistance = 0,
	}, gui)
	local root = new("Frame", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1) }, bb)   -- (CanvasGroups don't draw in billboards)
	local scale = new("UIScale", { Scale = scaleFor() }, root)

	-- soft dark wash behind the words (fades out to the right), no hard box
	local wash = new("Frame", { BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.45, BorderSizePixel = 0,
		Position = UDim2.fromOffset(14, 10), Size = UDim2.new(1, -14, 0, 34) }, root)
	new("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(0.55, 0.45),
		NumberSequenceKeypoint.new(1, 1) }) }, wash)

	-- key disc
	local disc = new("Frame", { BackgroundColor3 = Color3.fromRGB(14, 13, 12), BackgroundTransparency = 0.15, BorderSizePixel = 0,
		Position = UDim2.fromOffset(0, 11), Size = UDim2.fromOffset(32, 32) }, root)
	new("UICorner", { CornerRadius = UDim.new(1, 0) }, disc)
	new("UIStroke", { Color = CREAM, Thickness = 1.2, Transparency = 0.25 }, disc)
	local key = new("TextLabel", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), FontFace = SANS_B, TextSize = 14,
		TextColor3 = CREAM, Text = keyText(prompt, inputType) }, disc)
	if inputType == Enum.ProximityPromptInputType.Touch then
		new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(8, 8),
			BackgroundColor3 = CREAM, BorderSizePixel = 0 }, disc):SetAttribute("dot", true)
		local dot = disc:FindFirstChildWhichIsA("Frame"); new("UICorner", { CornerRadius = UDim.new(1, 0) }, dot)
	end

	-- words
	local obj = new("TextLabel", { BackgroundTransparency = 1, Position = UDim2.fromOffset(44, 0), Size = UDim2.new(1, -48, 0, 14),
		FontFace = SANS, TextSize = 10, TextColor3 = MUTED, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd,
		Text = string.upper(prompt.ObjectText) }, root)
	local act = new("TextLabel", { BackgroundTransparency = 1, Position = UDim2.fromOffset(44, 14), Size = UDim2.new(1, -48, 0, 26),
		FontFace = SERIF, TextSize = 16, TextColor3 = CREAM, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd,
		Text = prompt.ActionText }, root)
	new("UITextSizeConstraint", { MaxTextSize = 16 }, act)
	-- hold rule
	local track = new("Frame", { BackgroundColor3 = CREAM, BackgroundTransparency = 0.8, BorderSizePixel = 0,
		Position = UDim2.fromOffset(44, 41), Size = UDim2.new(0, 0, 0, 1), Visible = prompt.HoldDuration > 0 }, root)
	local fill = new("Frame", { BackgroundColor3 = GOLD, BorderSizePixel = 0, Size = UDim2.fromScale(0, 1) }, track)

	local function fit()
		local w = math.max(act.TextBounds.X, obj.TextBounds.X, 40)
		track.Size = UDim2.new(0, w, 0, 1)
	end
	act:GetPropertyChangedSignal("TextBounds"):Connect(fit)
	task.defer(fit)

	local conns = {}
	local function on(sig, f) table.insert(conns, sig:Connect(f)) end
	on(prompt:GetPropertyChangedSignal("ActionText"), function() act.Text = prompt.ActionText end)
	on(prompt:GetPropertyChangedSignal("ObjectText"), function() obj.Text = string.upper(prompt.ObjectText) end)
	on(workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"), function() scale.Scale = scaleFor() end)
	local holdTween
	on(prompt.PromptButtonHoldBegan, function()
		if prompt.HoldDuration <= 0 then return end
		fill.Size = UDim2.fromScale(0, 1)
		holdTween = TweenService:Create(fill, TweenInfo.new(prompt.HoldDuration, Enum.EasingStyle.Linear), { Size = UDim2.fromScale(1, 1) })
		holdTween:Play()
	end)
	on(prompt.PromptButtonHoldEnded, function()
		if holdTween then holdTween:Cancel() end
		TweenService:Create(fill, TweenInfo.new(0.15), { Size = UDim2.fromScale(0, 1) }):Play()
	end)
	on(prompt.Triggered, function()
		-- a short press: the disc ring warms to gold for a moment
		local st = disc:FindFirstChildOfClass("UIStroke")
		st.Color = GOLD
		TweenService:Create(st, TweenInfo.new(0.35), { Color = CREAM }):Play()
	end)

	-- touch: tap the disc (or the words) to use it
	if inputType == Enum.ProximityPromptInputType.Touch or prompt.ClickablePrompt then
		local btn = new("TextButton", { BackgroundTransparency = 1, Text = "", Size = UDim2.fromScale(1, 1), ZIndex = 5 }, root)
		on(btn.InputBegan, function(io)
			if io.UserInputType == Enum.UserInputType.Touch or io.UserInputType == Enum.UserInputType.MouseButton1 then prompt:InputHoldBegin() end
		end)
		on(btn.InputEnded, function(io)
			if io.UserInputType == Enum.UserInputType.Touch or io.UserInputType == Enum.UserInputType.MouseButton1 then prompt:InputHoldEnd() end
		end)
	end

	-- fade: every element tweens from invisible to its own resting transparency
	local rest = {}
	for _, d in ipairs(root:GetDescendants()) do
		if d:IsA("TextLabel") then rest[d] = { TextTransparency = d.TextTransparency }
		elseif d:IsA("Frame") then rest[d] = { BackgroundTransparency = d.BackgroundTransparency }
		elseif d:IsA("UIStroke") then rest[d] = { Transparency = d.Transparency } end
	end
	local function fade(show, t)
		local last
		for inst, props in pairs(rest) do
			local goal = {}
			for k, v in pairs(props) do goal[k] = show and v or 1 end
			if show then for k in pairs(props) do inst[k] = 1 end end
			last = TweenService:Create(inst, TweenInfo.new(t, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), goal)
			last:Play()
		end
		return last
	end
	root.Position = UDim2.fromOffset(0, 4)
	TweenService:Create(root, TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Position = UDim2.fromOffset(0, 0) }):Play()
	fade(true, 0.18)

	return function()
		for _, c in ipairs(conns) do c:Disconnect() end
		local t = fade(false, 0.12)
		if t then t.Completed:Connect(function() bb:Destroy() end) else bb:Destroy() end
	end
end

PPS.PromptShown:Connect(function(prompt, inputType)
	if prompt.Style ~= Enum.ProximityPromptStyle.Custom then return end
	local cleanup = build(prompt, inputType)
	prompt.PromptHidden:Wait()
	cleanup()
end)
