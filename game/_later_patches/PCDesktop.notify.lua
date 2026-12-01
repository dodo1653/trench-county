
------------------------------------------------------------------ message notifications (2026-10-23, user)
-- A DM while you sit at a PC: a banner slides in at the top right of the TrenchOS screen (over the terminal too: its own
-- ScreenGui above both) with the sender's headshot, name and message for ~5 s; click it to open Messages on that chat.
-- The Messages tile carries a gold unread count until the app is opened.
do
	local ngui = new("ScreenGui", { Name = "TrenchOSNotify", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 46, ZIndexBehavior = Enum.ZIndexBehavior.Sibling }, pg)
	local holder = new("Frame", { BackgroundTransparency = 1, Size = UDim2.fromOffset(0, 0) }, ngui)
	local hscale = new("UIScale", {}, holder)
	local tile = grid:FindFirstChild("messages")
	local badge
	if tile then
		badge = new("TextLabel", { Name = "Unread", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -16, 0, 4), Size = UDim2.fromOffset(28, 28),
			BackgroundColor3 = Color3.fromRGB(255, 201, 51), TextColor3 = Color3.fromRGB(22, 17, 4), FontFace = FB, TextSize = 15, Text = "", Visible = false, ZIndex = 40 }, tile)
		corner(badge, 14)
	end
	local unread = 0
	local function setUnread(n) unread = n; if badge then badge.Visible = n > 0; badge.Text = n > 9 and "9+" or tostring(n) end end
	onMessagesOpen = function() setUnread(0) end
	local token, current = 0, nil
	local function hide(my)
		if my ~= token or not current then return end
		local c = current
		TweenService:Create(c, TweenInfo.new(0.28, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Position = UDim2.fromOffset(420, 0), GroupTransparency = 1 }):Play()
		task.delay(0.3, function() if c.Parent then c:Destroy() end; if current == c then current = nil end end)
	end
	local function show(m)
		token += 1
		local my = token
		if current then current:Destroy(); current = nil end
		local r = SCREEN_RECT
		hscale.Scale = r.s
		holder.Position = UDim2.fromOffset(r.x + r.w - 18 * r.s, r.y + 46 * r.s)   -- under the top bar, at the screen's right edge
		local card = new("CanvasGroup", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromOffset(420, 0), Size = UDim2.fromOffset(372, 92),
			BackgroundColor3 = Color3.fromRGB(26, 28, 34), GroupTransparency = 1 }, holder)
		corner(card, 18); stroke(card, 0.86)
		new("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(205, 208, 214)) }, card)
		local ic = new("ImageLabel", { BackgroundTransparency = 1, Image = IMG.messages, Size = UDim2.fromOffset(16, 16), Position = UDim2.fromOffset(14, 12) }, card)
		corner(ic, 4)
		label(card, "MESSAGES", FB, 11, DIM, { Position = UDim2.fromOffset(38, 9), Size = UDim2.fromOffset(160, 20) })
		label(card, "now", F, 12, FAINT, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -14, 0, 9), Size = UDim2.fromOffset(60, 20), TextXAlignment = Enum.TextXAlignment.Right })
		avatar(card, m.from, 40, { Position = UDim2.fromOffset(14, 38) })
		label(card, m.fromName or "Message", FB, 15, TEXT, { Position = UDim2.fromOffset(64, 36), Size = UDim2.new(1, -78, 0, 20), TextTruncate = Enum.TextTruncate.AtEnd })
		label(card, m.text or "", F, 14, DIM, { Position = UDim2.fromOffset(64, 56), Size = UDim2.new(1, -78, 0, 20), TextTruncate = Enum.TextTruncate.AtEnd })
		local hit = new("TextButton", { BackgroundTransparency = 1, Text = "", Size = UDim2.fromScale(1, 1), ZIndex = 20 }, card)
		hit:SetAttribute("BloxSfxBound", true)
		hit.MouseButton1Click:Connect(function()
			play("click")
			token += 1
			card:Destroy(); if current == card then current = nil end
			if msgSelect then
				openApp("messages"); msgSelect(m.from)
			else
				pendingChat = m.from; openApp("messages")
			end
		end)
		current = card
		TweenService:Create(card, TweenInfo.new(0.42, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { Position = UDim2.fromOffset(0, 0), GroupTransparency = 0 }):Play()
		play("soft")
		task.delay(5, function() hide(my) end)
	end
	local lastKey
	GE.PhoneMessage.OnClientEvent:Connect(function(m)
		if type(m) ~= "table" or m.from == player.UserId then return end
		local key = tostring(m.id or "") .. "|" .. tostring(m.time) .. "|" .. tostring(m.from) .. "|" .. tostring(m.text)
		if key == lastKey then return end
		lastKey = key
		if listeners.msgs.window then return end   -- Messages is open: the chat list already shows it
		setUnread(unread + 1)
		if atPC then show(m) end
	end)
end
