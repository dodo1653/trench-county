local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

-- ============ SCREEN GUI ============
local screenGui = Instance.new("ScreenGui")
screenGui.Name = "IntroScreen"
screenGui.ResetOnSpawn = false
screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
screenGui.IgnoreGuiInset = true
screenGui.DisplayOrder = 100
screenGui.Parent = playerGui

-- ============ BACKDROP ============
local backdrop = Instance.new("Frame")
backdrop.Size = UDim2.new(1, 0, 1, 0)
backdrop.BackgroundColor3 = Color3.fromRGB(10, 10, 18)
backdrop.BorderSizePixel = 0
backdrop.Parent = screenGui

local gradient = Instance.new("UIGradient")
gradient.Color = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(14, 14, 24)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(8, 8, 14)),
})
gradient.Rotation = 90
gradient.Parent = backdrop

-- ============ LOGO ============
local logo = Instance.new("TextLabel")
logo.Size = UDim2.new(0, 500, 0, 80)
logo.Position = UDim2.new(0.5, -250, 0.5, -60)
logo.BackgroundTransparency = 1
logo.Text = "RBXfun"
logo.TextColor3 = Color3.fromRGB(230, 235, 250)
logo.Font = Enum.Font.GothamBold
logo.TextSize = 72
logo.TextTransparency = 1
logo.TextStrokeColor3 = Color3.fromRGB(60, 100, 255)
logo.TextStrokeTransparency = 1
logo.Parent = backdrop

-- ============ TAGLINE ============
local tagline = Instance.new("TextLabel")
tagline.Size = UDim2.new(0, 500, 0, 30)
tagline.Position = UDim2.new(0.5, -250, 0.5, 20)
tagline.BackgroundTransparency = 1
tagline.Text = "the corner to 1000x your life"
tagline.TextColor3 = Color3.fromRGB(100, 110, 150)
tagline.Font = Enum.Font.Gotham
tagline.TextSize = 16
tagline.TextTransparency = 1
tagline.Parent = backdrop

-- ============ TAP TO CONTINUE ============
local tapLabel = Instance.new("TextLabel")
tapLabel.Size = UDim2.new(0, 300, 0, 25)
tapLabel.Position = UDim2.new(0.5, -150, 0.8, 0)
tapLabel.BackgroundTransparency = 1
tapLabel.Text = "tap anywhere to continue"
tapLabel.TextColor3 = Color3.fromRGB(70, 80, 110)
tapLabel.Font = Enum.Font.Gotham
tapLabel.TextSize = 14
tapLabel.TextTransparency = 1
tapLabel.Parent = backdrop

-- ============ ANIMATIONS ============
local dismissed = false

local function dismiss()
	if dismissed then return end
	dismissed = true

	local fadeOut = TweenInfo.new(0.8, Enum.EasingStyle.Quad, Enum.EasingDirection.InOut)
	TweenService:Create(backdrop, fadeOut, {BackgroundTransparency = 1}):Play()
	TweenService:Create(logo, fadeOut, {TextTransparency = 1}):Play()
	TweenService:Create(logo, fadeOut, {TextStrokeTransparency = 1}):Play()
	TweenService:Create(tagline, fadeOut, {TextTransparency = 1}):Play()
	TweenService:Create(tapLabel, fadeOut, {TextTransparency = 1}):Play()

	task.wait(0.9)
	screenGui:Destroy()
end

-- Dismiss on any input
UserInputService.InputBegan:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1
		or input.UserInputType == Enum.UserInputType.Touch
		or input.UserInputType == Enum.UserInputType.Keyboard then
		dismiss()
	end
end)

-- Auto-dismiss after 5 seconds
task.delay(5, dismiss)

-- Play intro sequence
task.spawn(function()
	-- Logo fades in with a subtle scale pop
	local logoIn = TweenInfo.new(1, Enum.EasingStyle.Quart, Enum.EasingDirection.Out)
	TweenService:Create(logo, logoIn, {TextTransparency = 0}):Play()
	TweenService:Create(logo, logoIn, {TextStrokeTransparency = 0.85}):Play()

	task.wait(0.6)

	-- Tagline fades in
	local tagIn = TweenInfo.new(0.8, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(tagline, tagIn, {TextTransparency = 0}):Play()

	task.wait(0.8)

	-- Tap label fades in with a pulse loop
	TweenService:Create(tapLabel, tagIn, {TextTransparency = 0}):Play()

	-- Gentle pulse on tap label
	while not dismissed do
		TweenService:Create(tapLabel, TweenInfo.new(1.5, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), {
			TextColor3 = Color3.fromRGB(100, 115, 160),
		}):Play()
		task.wait(1.5)
		if dismissed then break end
		TweenService:Create(tapLabel, TweenInfo.new(1.5, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), {
			TextColor3 = Color3.fromRGB(70, 80, 110),
		}):Play()
		task.wait(1.5)
	end
end)