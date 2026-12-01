local function runBoot()
	-- 2026-10-21 (user: the PC is a full old desktop): a few POST lines, then the TrenchOS desktop
	-- (StarterPlayerScripts.PCDesktop, _G.TCDesktopEnter) instead of going straight into the terminal
	boot.Enabled = true
	bg.BackgroundTransparency = 0
	bg.BackgroundColor3 = Color3.fromRGB(4, 4, 6)
	mark.Visible, sub.Visible, track.Visible = false, false, false
	local old = bg:FindFirstChild("PC"); if old then old:Destroy() end
	local pc = Instance.new("Frame"); pc.Name = "PC"; pc.Size = UDim2.fromScale(1, 1); pc.BackgroundTransparency = 1; pc.Parent = bg
	local MONO = Font.new("rbxasset://fonts/families/RobotoMono.json")
	local lines = { "TRENCH BIOS v2.04   (c) Trench County Computing", "CPU: TC-86 @ 3.40 GHz  ......  OK", "Memory test: 16384 MB  ......  OK",
		"Network: Trench Cafe LAN  ......  linked", "Starting TrenchOS ..." }
	for i, t in ipairs(lines) do
		task.delay((i - 1) * 0.12, function()
			if not pc.Parent then return end
			local l = Instance.new("TextLabel"); l.BackgroundTransparency = 1; l.Text = t; l.FontFace = MONO; l.TextSize = 15
			l.TextColor3 = Color3.fromRGB(196, 200, 196); l.TextXAlignment = Enum.TextXAlignment.Left
			l.Position = UDim2.fromOffset(48, 40 + (i - 1) * 24); l.Size = UDim2.new(1, -96, 0, 22); l.Parent = pc
		end)
	end
	task.wait(0.95)
	if _G.TCDesktopEnter then _G.TCDesktopEnter() end
	local f = TweenService:Create(bg, TweenInfo.new(0.3), { BackgroundTransparency = 1 })
	for _, d in ipairs(pc:GetDescendants()) do
		if d:IsA("TextLabel") then TweenService:Create(d, TweenInfo.new(0.25), { TextTransparency = 1 }):Play() end
	end
	f:Play(); f.Completed:Wait()
	pc:Destroy()
	boot.Enabled = false
	mark.Visible, sub.Visible, track.Visible = true, true, true
end
