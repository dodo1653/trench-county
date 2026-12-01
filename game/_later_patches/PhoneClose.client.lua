-- PhoneClose (StarterPlayerScripts, 2026-10-19): every pop-up closes from its top right, so the phone gets a small
-- dark disc with an x on the shell's top-right corner while it is up. It calls the phone's own toggle
-- (_G.bloxfunTogglePhone, CellPhone); B / Escape and the PHONE tile still work as before.
local Players = game:GetService("Players")
local player = Players.LocalPlayer
local pg = player:WaitForChild("PlayerGui")
local phoneGui = pg:WaitForChild("CellPhone", 60)
local shell = phoneGui and phoneGui:WaitForChild("PhoneShell", 30)
if not shell then return end

local b = Instance.new("TextButton")
b.Name = "CloseX"; b.Text = ""; b.AutoButtonColor = false
b.AnchorPoint = Vector2.new(0.5, 0.5); b.Position = UDim2.new(1, -6, 0, 6); b.Size = UDim2.fromOffset(30, 30)
b.BackgroundColor3 = Color3.fromRGB(20, 20, 22); b.BorderSizePixel = 0; b.ZIndex = 50
b.Parent = shell
local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(1, 0); c.Parent = b
local st = Instance.new("UIStroke"); st.Color = Color3.fromRGB(70, 70, 76); st.Thickness = 1; st.ApplyStrokeMode = Enum.ApplyStrokeMode.Border; st.Parent = b
local bars = {}
for _, r in ipairs({ 45, -45 }) do
	local f = Instance.new("Frame"); f.AnchorPoint = Vector2.new(0.5, 0.5); f.Position = UDim2.fromScale(0.5, 0.5); f.Size = UDim2.fromOffset(13, 1.5)
	f.Rotation = r; f.BackgroundColor3 = Color3.fromRGB(200, 198, 192); f.BorderSizePixel = 0; f.ZIndex = 51; f.Parent = b
	table.insert(bars, f)
end
b.MouseEnter:Connect(function() for _, f in ipairs(bars) do f.BackgroundColor3 = Color3.new(1, 1, 1) end end)
b.MouseLeave:Connect(function() for _, f in ipairs(bars) do f.BackgroundColor3 = Color3.fromRGB(200, 198, 192) end end)
b.Activated:Connect(function()
	if phoneGui:GetAttribute("Open") and _G.bloxfunTogglePhone then _G.bloxfunTogglePhone() end
end)
local function sync() b.Visible = phoneGui:GetAttribute("Open") == true end
phoneGui:GetAttributeChangedSignal("Open"):Connect(sync)
sync()
