-- ============ PHONE PEEK ON NEW MESSAGES (2026-10-23, user) ============
-- A message while the phone is put away: the phone slides a third of the way up from the bottom edge at its usual spot
-- (its drag offset kept), showing the top of the screen with the Dynamic Island open on the message, then drops back
-- after a few seconds. Click it to open that conversation. Another message while it is up keeps it up. Opening the
-- phone the normal way meanwhile simply takes over (togglePhone tweens it from wherever it is).
;(function()
    local peekToken, peeking, lastKey = 0, false, nil
    local peekMsg = nil
    local hit = Instance.new("TextButton")
    hit.Name = "PeekHit"
    hit.Text = ""
    hit.BackgroundTransparency = 1
    hit.Size = UDim2.fromScale(1, 1)
    hit.ZIndex = 50
    hit.Visible = false
    hit.Parent = phoneShell
    local function closedPos()
        return UDim2.new(1, SHELL_W + 60, 1, -PHONE_BOTTOM + (phoneShell:GetAttribute("DragY") or 0))
    end
    local function peekX()
        local p = (_G.bloxfunPhoneOpenPos and _G.bloxfunPhoneOpenPos()) or UDim2.new(1, -PHONE_RIGHT, 1, -PHONE_BOTTOM)
        return p.X
    end
    local function drop(token)
        if peekToken ~= token or isPhoneOpen then return end
        local h = phoneShell.AbsoluteSize.Y
        local tw = TweenService:Create(phoneShell, TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
            { Position = UDim2.new(peekX(), UDim.new(1, h + 24)) })
        tw:Play()
        tw.Completed:Wait()
        if peekToken ~= token or isPhoneOpen then return end
        peeking = false
        hit.Visible = false
        phoneShell.Position = closedPos()
    end
    local function peek(msg)
        if isPhoneOpen then return end
        local pg = player:FindFirstChild("PlayerGui")
        local welcome = pg and pg:FindFirstChild("Welcome")
        if welcome and welcome.Enabled then return end
        peekToken += 1
        local token = peekToken
        peekMsg = msg
        local h = phoneShell.AbsoluteSize.Y
        if not peeking then
            phoneShell.Position = UDim2.new(peekX(), UDim.new(1, h + 24))   -- straight under its spot, then up
        end
        peeking = true
        hit.Visible = true
        TweenService:Create(phoneShell, TweenInfo.new(0.42, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
            { Position = UDim2.new(peekX(), UDim.new(1, math.floor(h * 0.62))) }):Play()
        local title, text = msg.fromName or "Message", msg.text or ""
        task.delay(0.3, function()
            if peekToken == token and not isPhoneOpen then dynamicIsland:show("messages", title, text, colorFromName(title)) end
        end)
        task.delay(2.6, function()   -- the island folds itself after 2.5 s: keep it open while the phone is up
            if peekToken == token and not isPhoneOpen then dynamicIsland:show("messages", title, text, colorFromName(title)) end
        end)
        task.delay(4.8, function() drop(token) end)
    end
    hit.MouseButton1Click:Connect(function()
        local msg = peekMsg
        peekToken += 1
        peeking = false
        hit.Visible = false
        if not isPhoneOpen then togglePhone() end
        task.delay(0.45, function()
            if not isPhoneOpen then return end
            showApp("messages")
            if msg and msg.from and openThread then task.defer(function() pcall(openThread, msg.from, msg.fromName) end) end
        end)
    end)
    phoneGui:GetAttributeChangedSignal("Open"):Connect(function()
        if phoneGui:GetAttribute("Open") then peekToken += 1; peeking = false; hit.Visible = false end
    end)
    GameEvents.PhoneMessage.OnClientEvent:Connect(function(msg)
        if type(msg) ~= "table" or msg.from == localPlayerId then return end
        local key = tostring(msg.id or "") .. "|" .. tostring(msg.time) .. "|" .. tostring(msg.from) .. "|" .. tostring(msg.text)
        if key == lastKey then return end
        lastKey = key
        peek(msg)
    end)
end)()
