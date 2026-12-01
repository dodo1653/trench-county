-- ============ GREYS CLOTHING UI ============
-- Real classic clothing (ClothingCatalog). Each mannequin shows one look; the card sells the jacket and trousers
-- separately or together, lets owners wear them again, and takes off what you have on (one piece, the whole look, or
-- everything: back to your own clothes).
-- 2026-10-19 restyle (user: the dark rounded panel read as generic, and worn pieces couldn't be taken off): a tailor's
-- order card on heavy stock, the same printed family as the gunsmith and the garage: the look on a printed plate,
-- ink rules, dotted leaders to the prices, ink-link actions and one stamped button.
;(function(...)
    local Catalog = require(ReplicatedStorage:WaitForChild("ClothingCatalog"))
    local ClothingAction = GameEvents:WaitForChild("ClothingAction")
    local RunService = game:GetService("RunService")
    local STOCK = Color3.fromRGB(226, 218, 200)
    local STOCK_DK = Color3.fromRGB(206, 196, 174)
    local PLATE = Color3.fromRGB(214, 206, 188)
    local INK = Color3.fromRGB(38, 32, 28)
    local INK_SOFT = Color3.fromRGB(104, 94, 82)
    local RED = Color3.fromRGB(132, 36, 28)
    local F_HEAD = Font.fromEnum(Enum.Font.Antique)
    local F_BODY = Font.fromEnum(Enum.Font.Garamond)
    local F_ITAL = Font.new("rbxasset://fonts/families/Guru.json", Enum.FontWeight.Regular, Enum.FontStyle.Italic)
    local F_BODY_B = Font.new("rbxasset://fonts/families/Merriweather.json", Enum.FontWeight.Bold)

    local function money(n)
        local str = tostring(math.floor(n or 0)):reverse():gsub("(%d%d%d)", "%1,"):reverse()
        return "$" .. str:gsub("^,", "")
    end
    local function new(class, props, parent)
        local o = Instance.new(class)
        for k, v in pairs(props) do o[k] = v end
        o.Parent = parent
        return o
    end
    local function label(parent, text, font, size, color, pos, sz, xa)
        return new("TextLabel", { BackgroundTransparency = 1, Text = text, FontFace = font, TextSize = size, TextColor3 = color,
            Position = pos, Size = sz, TextXAlignment = xa or Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd }, parent)
    end
    local function rule(parent, y, alpha)
        return new("Frame", { BackgroundColor3 = INK, BorderSizePixel = 0, Position = UDim2.fromOffset(0, y), Size = UDim2.new(1, 0, 0, 1), BackgroundTransparency = alpha or 0.3 }, parent)
    end
    -- an ink link: underlines and reddens on hover
    local function link(parent, text, pos, size, xa)
        local b = new("TextButton", { AutoButtonColor = false, BackgroundTransparency = 1, Text = text, FontFace = F_HEAD, TextSize = 14, TextColor3 = INK,
            Position = pos, Size = size, TextXAlignment = xa or Enum.TextXAlignment.Right }, parent)
        local u = new("Frame", { BackgroundColor3 = RED, BorderSizePixel = 0, AnchorPoint = Vector2.new(xa == Enum.TextXAlignment.Left and 0 or 1, 0),
            Position = UDim2.new(xa == Enum.TextXAlignment.Left and 0 or 1, 0, 1, -1), Size = UDim2.new(0, 0, 0, 1) }, b)
        b.MouseEnter:Connect(function() if b.Active then b.TextColor3 = RED; u.Size = UDim2.new(0, b.TextBounds.X, 0, 1) end end)
        b.MouseLeave:Connect(function() b.TextColor3 = b.Active and INK or INK_SOFT; u.Size = UDim2.new(0, 0, 0, 1) end)
        return b
    end

    local gui = new("ScreenGui", { Name = "GreysPurchase", ResetOnSpawn = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
        DisplayOrder = 50, Enabled = false, IgnoreGuiInset = true }, playerGui)
    new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.6, BorderSizePixel = 0, Active = false }, gui)   -- clicks pass through
    local card = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(760, 450),
        BackgroundColor3 = STOCK, BorderSizePixel = 0 }, gui)
    new("UIGradient", { Rotation = 90, Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, STOCK), ColorSequenceKeypoint.new(0.75, STOCK), ColorSequenceKeypoint.new(1, STOCK_DK) }) }, card)
    for i, inset in ipairs({ 8, 11 }) do
        local f = new("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(inset, inset), Size = UDim2.new(1, -inset * 2, 1, -inset * 2) }, card)
        new("UIStroke", { Color = INK, Thickness = i == 1 and 1.4 or 0.7, Transparency = 0.1 }, f)
    end
    local scale = new("UIScale", {}, card)
    local function rescale()
        local vp = workspace.CurrentCamera.ViewportSize
        scale.Scale = math.clamp(math.min(vp.X / 880, vp.Y / 560), 0.55, 1.2)
    end
    rescale()
    workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(rescale)

    -- left: the look on a printed plate (live, turning)
    local plate = new("Frame", { Position = UDim2.fromOffset(26, 26), Size = UDim2.fromOffset(276, 398), BackgroundColor3 = PLATE, BorderSizePixel = 0 }, card)
    new("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(196, 190, 176)) }, plate)
    new("UIStroke", { Color = INK, Thickness = 1, Transparency = 0.15 }, plate)
    local view = new("ViewportFrame", { Position = UDim2.fromOffset(6, 6), Size = UDim2.new(1, -12, 1, -40), BackgroundTransparency = 1,
        Ambient = Color3.fromRGB(150, 146, 140), LightColor = Color3.fromRGB(255, 236, 210), LightDirection = Vector3.new(-0.6, -1, -0.8) }, plate)
    local wm = new("WorldModel", {}, view)
    local vcam = new("Camera", { FieldOfView = 30 }, view)
    view.CurrentCamera = vcam
    new("Frame", { BackgroundColor3 = INK, BorderSizePixel = 0, Position = UDim2.new(0, 14, 1, -32), Size = UDim2.new(1, -28, 0, 1), BackgroundTransparency = 0.4 }, plate)
    local plateCap = label(plate, "", F_ITAL, 14, INK_SOFT, UDim2.new(0, 14, 1, -28), UDim2.new(1, -28, 0, 20), Enum.TextXAlignment.Center)

    -- right: the order card
    local col = new("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(326, 26), Size = UDim2.new(1, -352, 1, -52) }, card)
    label(col, "GREYS", F_HEAD, 22, INK, UDim2.fromOffset(0, 0), UDim2.new(1, -40, 0, 24))
    label(col, "Tailors and outfitters", F_ITAL, 14, INK_SOFT, UDim2.fromOffset(0, 24), UDim2.new(1, -40, 0, 18))
    local closeBtn = new("TextButton", { Name = "CloseX", Text = "\u{00D7}", FontFace = F_BODY, TextSize = 30, TextColor3 = INK, BackgroundTransparency = 1, AutoButtonColor = false,
        AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 4, 0, -6), Size = UDim2.fromOffset(30, 30) }, col)
    closeBtn.MouseEnter:Connect(function() closeBtn.TextColor3 = RED end)
    closeBtn.MouseLeave:Connect(function() closeBtn.TextColor3 = INK end)
    rule(col, 50)
    local lookName = label(col, "", F_BODY_B, 24, INK, UDim2.fromOffset(0, 58), UDim2.new(1, 0, 0, 32))

    local rows = {}
    for i, kind in ipairs({ "shirt", "pants" }) do
        local y = 100 + (i - 1) * 62
        label(col, kind == "shirt" and "Jacket" or "Trousers", F_ITAL, 14, INK_SOFT, UDim2.fromOffset(0, y), UDim2.fromOffset(120, 16))
        local nameLbl = label(col, "", F_BODY, 19, INK, UDim2.fromOffset(0, y + 18), UDim2.new(0, 0, 0, 22))
        nameLbl.AutomaticSize = Enum.AutomaticSize.X; nameLbl.TextTruncate = Enum.TextTruncate.None
        nameLbl.BackgroundTransparency = 0; nameLbl.BackgroundColor3 = STOCK; nameLbl.BorderSizePixel = 0; nameLbl.ZIndex = 2   -- covers the leader dots
        new("UIPadding", { PaddingRight = UDim.new(0, 6) }, nameLbl)
        -- dotted leader from the name to the price
        local lead = new("TextLabel", { BackgroundTransparency = 1, Text = string.rep(".", 80), FontFace = F_BODY, TextSize = 16, TextColor3 = INK_SOFT,
            Position = UDim2.fromOffset(0, y + 20), Size = UDim2.new(1, -170, 0, 22), TextXAlignment = Enum.TextXAlignment.Right, TextTruncate = Enum.TextTruncate.None, ClipsDescendants = true }, col)
        lead.ZIndex = 0
        local priceLbl = label(col, "", F_BODY_B, 15, INK, UDim2.new(1, -168, 0, y + 20), UDim2.fromOffset(78, 20), Enum.TextXAlignment.Right)
        local btn = link(col, "", UDim2.new(1, -84, 0, y + 20), UDim2.fromOffset(84, 20))
        rule(col, y + 50, 0.75)
        rows[kind] = { name = nameLbl, lead = lead, price = priceLbl, btn = btn }
    end
    label(col, "The full look", F_ITAL, 14, INK_SOFT, UDim2.fromOffset(0, 232), UDim2.fromOffset(160, 18))
    local wasLbl = label(col, "", F_BODY, 15, INK_SOFT, UDim2.new(1, -190, 0, 232), UDim2.fromOffset(100, 18), Enum.TextXAlignment.Right)
    local strike = new("Frame", { BackgroundColor3 = INK_SOFT, BorderSizePixel = 0, AnchorPoint = Vector2.new(1, 0.5), Size = UDim2.new(0, 0, 0, 1) }, wasLbl)
    local nowLbl = label(col, "", F_BODY_B, 18, RED, UDim2.new(1, -84, 0, 230), UDim2.fromOffset(84, 22), Enum.TextXAlignment.Right)
    -- the one stamped button
    local lookBtn = new("TextButton", { AutoButtonColor = false, BackgroundTransparency = 1, Text = "", FontFace = F_HEAD, TextSize = 19, TextColor3 = RED,
        Position = UDim2.fromOffset(0, 262), Size = UDim2.new(1, 0, 0, 46) }, col)
    local lookStroke = new("UIStroke", { Color = RED, Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, lookBtn)
    local lookInner = new("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(4, 4), Size = UDim2.new(1, -8, 1, -8) }, lookBtn)
    local lookInnerStroke = new("UIStroke", { Color = RED, Thickness = 0.8, Transparency = 0.35 }, lookInner)
    lookBtn.MouseEnter:Connect(function() lookStroke.Thickness = 3 end)
    lookBtn.MouseLeave:Connect(function() lookStroke.Thickness = 2 end)
    local status = label(col, "", F_ITAL, 15, INK_SOFT, UDim2.fromOffset(0, 318), UDim2.new(1, 0, 0, 18))
    rule(col, 346, 0.5)
    local balance = label(col, "", F_BODY, 15, INK_SOFT, UDim2.new(0, 0, 1, -22), UDim2.new(0.4, 0, 0, 18))
    local ownBtn = link(col, "Wear my own clothes", UDim2.new(1, -170, 1, -22), UDim2.fromOffset(170, 18))
    local accBtn = link(col, "Accessories", UDim2.new(1, -300, 1, -22), UDim2.fromOffset(110, 18))

    local current, currentPart, state, busy = nil, nil, nil, false
    local figure, spin = nil, 0

    local function setStatus(text, bad) status.Text = text or ""; status.TextColor3 = bad and RED or INK_SOFT end
    local function setLink(b, text, active)
        b.Text = text; b.Active = active; b.TextColor3 = active and INK or INK_SOFT
    end
    local function setLook(text, color)
        lookBtn.Text = text; lookBtn.TextColor3 = color; lookStroke.Color = color; lookInnerStroke.Color = color
    end
    local function render()
        if not current then return end
        local owned = (state and state.owned) or {}
        local wearing = { shirt = state and state.shirt, pants = state and state.pants }
        local dollars = state and state.dollars
        lookName.Text = current.name
        plateCap.Text = current.name
        for kind, row in pairs(rows) do
            local item = Catalog.GetItem(kind == "shirt" and current.shirt or current.pants)
            row.name.Text = item.name
            if wearing[kind] == item.id then
                row.price.Text = "On"; setLink(row.btn, "Take off", true)
            elseif owned[item.id] then
                row.price.Text = "Owned"; setLink(row.btn, "Wear", true)
            else
                row.price.Text = money(item.price); setLink(row.btn, "Buy", true)
            end
        end
        local s, p = Catalog.GetItem(current.shirt), Catalog.GetItem(current.pants)
        local full = (owned[s.id] and 0 or s.price) + (owned[p.id] and 0 or p.price)
        local price = Catalog.LookPrice(current, owned)
        if price < full then
            wasLbl.Text = money(full)
            strike.Position = UDim2.new(1, 0, 0.5, 0)
            strike.Size = UDim2.new(0, wasLbl.TextBounds.X + 2, 0, 1)
            strike.Visible = true
        else wasLbl.Text = ""; strike.Visible = false end
        local allWorn = wearing.shirt == s.id and wearing.pants == p.id
        if allWorn then
            nowLbl.Text = "On"; setLook("TAKE OFF THE LOOK", INK)
        elseif price == 0 then
            nowLbl.Text = "Owned"; setLook("WEAR THE LOOK", RED)
        else
            nowLbl.Text = money(price); setLook("BUY THE LOOK   " .. money(price), RED)
        end
        local anyOn = wearing.shirt ~= nil or wearing.pants ~= nil
        setLink(ownBtn, "Wear my own clothes", anyOn)
        balance.Text = dollars and ("Wallet  " .. money(dollars)) or ""
    end

    local function run(action, arg)
        if busy then return end
        busy = true
        setStatus("One moment…")
        local ok, res = pcall(function() return ClothingAction:InvokeServer(action, arg) end)
        busy = false
        if ok and type(res) == "table" then
            if res.state then state = res.state end
            setStatus(res.msg or "", not res.ok)
        else
            setStatus("Couldn't reach the shop. Try again.", true)
        end
        render()
    end

    for kind, row in pairs(rows) do
        row.btn.MouseButton1Click:Connect(function()
            if not current then return end
            local id = kind == "shirt" and current.shirt or current.pants
            local wearing = state and (kind == "shirt" and state.shirt or state.pants)
            if wearing == id then run("remove", kind)                                   -- take this piece off
            else run(state and state.owned and state.owned[id] and "wear" or "buy", id) end
        end)
    end
    lookBtn.MouseButton1Click:Connect(function()
        if not current then return end
        local wearingAll = state and state.shirt == current.shirt and state.pants == current.pants
        if wearingAll then run("remove", "all"); return end                               -- take the whole look off
        run(Catalog.LookPrice(current, state and state.owned) == 0 and "wear" or "buy", current.id)
    end)
    ownBtn.MouseButton1Click:Connect(function() if ownBtn.Active then run("remove", "all") end end)

    local spinConn
    local function closeUI()
        gui.Enabled = false
        current, currentPart = nil, nil
        if spinConn then spinConn:Disconnect(); spinConn = nil end
        if figure then figure:Destroy(); figure = nil end
    end
    local function openFor(look, part)
        current, currentPart = look, part
        setStatus("")
        if figure then figure:Destroy(); figure = nil end
        local src = part.Parent and part.Parent:FindFirstChild("Figure")
        if src then
            figure = src:Clone()
            for _, d in ipairs(figure:GetDescendants()) do
                if d:IsA("Script") or d:IsA("LocalScript") then d:Destroy() elseif d:IsA("BasePart") then d.Anchored = true end
            end
            local root = figure:FindFirstChild("HumanoidRootPart")
            figure.PrimaryPart = root or figure.PrimaryPart
            figure:PivotTo(CFrame.new(0, 0, 0))
            figure.Parent = wm
            local _, size = figure:GetBoundingBox()
            vcam.CFrame = CFrame.lookAt(Vector3.new(0, -0.1, -size.Y * 2.7), Vector3.new(0, -0.35, 0))
        end
        spin = math.pi
        if spinConn then spinConn:Disconnect() end
        spinConn = RunService.RenderStepped:Connect(function(dt)
            if figure then figure:PivotTo(CFrame.Angles(0, math.pi + 0.35, 0)) end   -- still, a little turned (user: no spinning)
            local char = player.Character
            local hrp = char and char:FindFirstChild("HumanoidRootPart")
            if currentPart and hrp and (hrp.Position - currentPart.Position).Magnitude > 14 then closeUI() end
        end)
        render()
        gui.Enabled = true
        task.spawn(function()
            local ok, res = pcall(function() return ClothingAction:InvokeServer("state") end)
            if ok and type(res) == "table" and res.state and current == look then state = res.state; render() end
        end)
    end

    closeBtn.MouseButton1Click:Connect(closeUI)
    -- accessories (chains, cases) are put on and taken off here at Greys
    accBtn.MouseButton1Click:Connect(function()
        closeUI()
        if _G.TCWardrobe then task.delay(0.15, _G.TCWardrobe) end
    end)
    game:GetService("UserInputService").InputBegan:Connect(function(input)
        if gui.Enabled and input.KeyCode == Enum.KeyCode.Escape then closeUI() end
    end)

    connectClothingPrompt = function(prompt, interactPart)
        -- bind each prompt once: the startup scan and DescendantAdded both reach it
        local bound = _G.RBXfunBoundPrompts or setmetatable({}, { __mode = "k" }); _G.RBXfunBoundPrompts = bound
        if bound[prompt] then return end
        bound[prompt] = true
        prompt.Triggered:Connect(function()
            local look = Catalog.GetLook(interactPart:GetAttribute("LookId") or "")
            if look then openFor(look, interactPart) end
        end)
    end
end)()
