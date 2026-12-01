-- ============ GREYS CLOTHING UI ============
-- Real classic clothing (ClothingCatalog). Each mannequin shows one look; the panel sells the
-- jacket and trousers separately or together, and lets owners re-wear or go back to their own clothes.
;(function(...)
    local Catalog = require(ReplicatedStorage:WaitForChild("ClothingCatalog"))
    local ClothingAction = GameEvents:WaitForChild("ClothingAction")
    local RunService = game:GetService("RunService")
    local GOLD = Color3.fromRGB(198, 160, 98)
    local PAPER = Color3.fromRGB(236, 232, 224)
    local MUTED = Color3.fromRGB(146, 142, 136)
    local LINE = Color3.fromRGB(52, 50, 47)
    local CARD = Color3.fromRGB(17, 17, 19)
    local RED = Color3.fromRGB(230, 110, 110)
    local SERIF = Font.fromEnum(Enum.Font.Bodoni)
    local SANS = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Medium)
    local SANS_B = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Bold)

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

    local gui = new("ScreenGui", { Name = "GreysPurchase", ResetOnSpawn = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
        DisplayOrder = 50, Enabled = false, IgnoreGuiInset = true }, playerGui)
    local backdrop = new("TextButton", { Text = "", AutoButtonColor = false, Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0),
        BackgroundTransparency = 0.45, BorderSizePixel = 0 }, gui)
    local card = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(700, 430),
        BackgroundColor3 = CARD, BorderSizePixel = 0 }, gui)
    new("UICorner", { CornerRadius = UDim.new(0, 6) }, card)
    new("UIStroke", { Color = LINE, Thickness = 1 }, card)
    local scale = new("UIScale", {}, card)
    local function rescale()
        local vp = workspace.CurrentCamera.ViewportSize
        scale.Scale = math.clamp(math.min(vp.X / 820, vp.Y / 540), 0.55, 1.2)
    end
    rescale()
    workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(rescale)

    -- left: live preview of the mannequin
    local view = new("ViewportFrame", { Size = UDim2.new(0, 290, 1, 0), BackgroundColor3 = Color3.fromRGB(28, 27, 25), BorderSizePixel = 0,
        Ambient = Color3.fromRGB(150, 146, 140), LightColor = Color3.fromRGB(255, 236, 210), LightDirection = Vector3.new(-0.6, -1, -0.8) }, card)
    new("UICorner", { CornerRadius = UDim.new(0, 6) }, view)
    new("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(150, 150, 150)) }, view)
    local wm = new("WorldModel", {}, view)
    local vcam = new("Camera", { FieldOfView = 30 }, view)
    view.CurrentCamera = vcam

    -- right column
    local col = new("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(318, 26), Size = UDim2.new(1, -344, 1, -52) }, card)
    label(col, "G R E Y S", SANS, 12, MUTED, UDim2.fromOffset(0, 0), UDim2.new(1, -40, 0, 14))
    local closeBtn = new("TextButton", { Text = "", BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 4, 0, -6),
        Size = UDim2.fromOffset(28, 28) }, col)
    for _, r in ipairs({ 45, -45 }) do
        new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(16, 1.5),
            Rotation = r, BackgroundColor3 = MUTED, BorderSizePixel = 0 }, closeBtn)
    end
    local lookName = label(col, "", SERIF, 34, PAPER, UDim2.fromOffset(0, 22), UDim2.new(1, 0, 0, 40))
    label(col, "Made to measure. Fits every avatar.", SANS, 13, MUTED, UDim2.fromOffset(0, 64), UDim2.new(1, 0, 0, 16))

    local function button(parent, primary)
        local b = new("TextButton", { AutoButtonColor = true, BorderSizePixel = 0, FontFace = SANS_B, TextSize = 13,
            BackgroundColor3 = primary and GOLD or Color3.fromRGB(34, 33, 31), TextColor3 = primary and Color3.fromRGB(20, 17, 12) or PAPER }, parent)
        new("UICorner", { CornerRadius = UDim.new(0, 4) }, b)
        if not primary then new("UIStroke", { Color = LINE, Thickness = 1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, b) end
        return b
    end
    local rows = {}
    for i, kind in ipairs({ "shirt", "pants" }) do
        local y = 104 + (i - 1) * 58
        new("Frame", { BackgroundColor3 = LINE, BorderSizePixel = 0, Position = UDim2.fromOffset(0, y), Size = UDim2.new(1, 0, 0, 1) }, col)
        local kindLbl = label(col, kind == "shirt" and "JACKET" or "TROUSERS", SANS, 11, MUTED, UDim2.fromOffset(0, y + 10), UDim2.new(1, -120, 0, 12))
        local nameLbl = label(col, "", SANS, 16, PAPER, UDim2.fromOffset(0, y + 26), UDim2.new(1, -118, 0, 20))
        local priceLbl = label(col, "", SANS, 13, GOLD, UDim2.new(1, -220, 0, y + 8), UDim2.fromOffset(100, 16), Enum.TextXAlignment.Right)
        local btn = button(col, false)
        btn.AnchorPoint = Vector2.new(1, 0); btn.Position = UDim2.new(1, 0, 0, y + 15); btn.Size = UDim2.fromOffset(104, 32)
        rows[kind] = { kind = kindLbl, name = nameLbl, price = priceLbl, btn = btn }
    end
    new("Frame", { BackgroundColor3 = LINE, BorderSizePixel = 0, Position = UDim2.fromOffset(0, 220), Size = UDim2.new(1, 0, 0, 1) }, col)
    label(col, "COMPLETE LOOK", SANS, 11, MUTED, UDim2.fromOffset(0, 236), UDim2.new(0.5, 0, 0, 12))
    local wasLbl = label(col, "", SANS, 13, MUTED, UDim2.new(0.5, 0, 0, 234), UDim2.new(0.5, -80, 0, 16), Enum.TextXAlignment.Right)
    local strike = new("Frame", { BackgroundColor3 = MUTED, BorderSizePixel = 0, AnchorPoint = Vector2.new(1, 0.5), Size = UDim2.new(0, 0, 0, 1) }, wasLbl)
    local nowLbl = label(col, "", SANS_B, 18, GOLD, UDim2.new(1, -76, 0, 232), UDim2.fromOffset(76, 20), Enum.TextXAlignment.Right)
    local lookBtn = button(col, true)
    lookBtn.Position = UDim2.fromOffset(0, 262); lookBtn.Size = UDim2.new(1, 0, 0, 46)
    local status = label(col, "", SANS, 13, MUTED, UDim2.fromOffset(0, 318), UDim2.new(1, 0, 0, 16))
    local balance = label(col, "", SANS, 13, MUTED, UDim2.new(0, 0, 1, -16), UDim2.new(0.5, 0, 0, 16))
    local ownBtn = new("TextButton", { BackgroundTransparency = 1, Text = "Wear my own clothes", FontFace = SANS, TextSize = 13, TextColor3 = PAPER,
        AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 1, -16), Size = UDim2.fromOffset(170, 16), TextXAlignment = Enum.TextXAlignment.Right }, col)

    local current, currentPart, state, busy = nil, nil, nil, false
    local figure, spin = nil, 0

    local function setStatus(text, bad) status.Text = text or ""; status.TextColor3 = bad and RED or MUTED end
    local function render()
        if not current then return end
        local owned = (state and state.owned) or {}
        local wearing = { shirt = state and state.shirt, pants = state and state.pants }
        local dollars = state and state.dollars
        lookName.Text = current.name
        for kind, row in pairs(rows) do
            local item = Catalog.GetItem(kind == "shirt" and current.shirt or current.pants)
            row.name.Text = item.name
            if wearing[kind] == item.id then
                row.price.Text = "Owned"; row.btn.Text = "WEARING"; row.btn.Active = false; row.btn.AutoButtonColor = false; row.btn.TextColor3 = MUTED
            elseif owned[item.id] then
                row.price.Text = "Owned"; row.btn.Text = "WEAR"; row.btn.Active = true; row.btn.AutoButtonColor = true; row.btn.TextColor3 = PAPER
            else
                row.price.Text = money(item.price); row.btn.Text = "BUY"; row.btn.Active = true; row.btn.AutoButtonColor = true; row.btn.TextColor3 = PAPER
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
            nowLbl.Text = "Owned"; lookBtn.Text = "WEARING THIS LOOK"; lookBtn.AutoButtonColor = false; lookBtn.BackgroundTransparency = 0.6
        elseif price == 0 then
            nowLbl.Text = "Owned"; lookBtn.Text = "WEAR THE LOOK"; lookBtn.AutoButtonColor = true; lookBtn.BackgroundTransparency = 0
        else
            nowLbl.Text = money(price); lookBtn.Text = "BUY THE LOOK  ·  " .. money(price); lookBtn.AutoButtonColor = true; lookBtn.BackgroundTransparency = 0
        end
        balance.Text = dollars and ("Balance  " .. money(dollars)) or ""
    end

    local function run(action, arg)
        if busy then return end
        busy = true
        setStatus("…")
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
            if not current or row.btn.Text == "WEARING" then return end
            local id = kind == "shirt" and current.shirt or current.pants
            run(state and state.owned and state.owned[id] and "wear" or "buy", id)
        end)
    end
    lookBtn.MouseButton1Click:Connect(function()
        if not current or lookBtn.Text == "WEARING THIS LOOK" then return end
        run(Catalog.LookPrice(current, state and state.owned) == 0 and "wear" or "buy", current.id)
    end)
    ownBtn.MouseButton1Click:Connect(function() run("remove", "all") end)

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
            spin += dt * 0.5
            if figure then figure:PivotTo(CFrame.Angles(0, spin, 0)) end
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
    local accBtn = new("TextButton", { BackgroundTransparency = 1, Text = "Accessories", FontFace = SANS, TextSize = 13, TextColor3 = GOLD,
        AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 1, -40), Size = UDim2.fromOffset(170, 16), TextXAlignment = Enum.TextXAlignment.Right }, col)
    accBtn.MouseButton1Click:Connect(function()
        closeUI()
        if _G.TCWardrobe then task.delay(0.15, _G.TCWardrobe) end
    end)
    backdrop.MouseButton1Click:Connect(closeUI)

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

local function setupAllPromptHandlers()
    local world = game.Workspace:FindFirstChild("World")
    if not world then return end

    local cafe = world:FindFirstChild("InternetCafe")
    if cafe then
        local pcs = cafe:FindFirstChild("PCStations")
        if pcs then
            for _, station in pcs:GetChildren() do
                local interactPoint = station:FindFirstChild("InteractPoint")
                if interactPoint then
                    local prompt = interactPoint:FindFirstChildOfClass("ProximityPrompt")
                    if prompt then connectPCPrompt(prompt, station) end
                end
            end
        end
    end

    local houses = world:FindFirstChild("Houses")
    if houses then
        for _, house in houses:GetChildren() do
            local buyPoint = house:FindFirstChild("BuyPoint")
            if buyPoint then
                local prompt = buyPoint:FindFirstChildOfClass("ProximityPrompt")
                if prompt then connectHousePrompt(prompt, buyPoint) end
            end
        end
    end


    -- Bank teller
    local bank = world:FindFirstChild("Bank")
    if bank then
        local teller = bank:FindFirstChild("TellerInteract")
        if teller then
            local prompt = teller:FindFirstChildOfClass("ProximityPrompt")
            if prompt then connectBankPrompt(prompt, teller, "FULL") end
        end
    end

    -- ATMs
    local atms = world:FindFirstChild("ATMs")
    if atms then
        for _, atm in atms:GetChildren() do
            local screen = atm:FindFirstChild("Screen")
            if screen then
                local prompt = screen:FindFirstChildOfClass("ProximityPrompt")
                if prompt then connectBankPrompt(prompt, screen, "ATM") end
            end
        end
    end

    -- GREYS clothing mannequins
    local greys = world:FindFirstChild("Greys")
    if greys then
        local mans = greys:FindFirstChild("Mannequins")
        if mans then
            for _, mannequin in mans:GetChildren() do
                local ip = mannequin:FindFirstChild("InteractPart")
                if ip then
                    local prompt = ip:FindFirstChildOfClass("ProximityPrompt")
                    if prompt then connectClothingPrompt(prompt, ip) end
                end
            end
        end
    end
end

local worldFolder = game.Workspace:FindFirstChild("World")
if worldFolder then
    worldFolder.DescendantAdded:Connect(function(descendant)
        if descendant:IsA("ProximityPrompt") then
            local parent = descendant.Parent
            if parent then
                local stationParent = parent.Parent
                if stationParent and stationParent.Parent and stationParent.Parent.Name == "PCStations" then
                    connectPCPrompt(descendant, stationParent)
                elseif parent.Name == "BuyPoint" then
                    connectHousePrompt(descendant, parent)
                elseif parent.Name == "TellerInteract" then
                    connectBankPrompt(descendant, parent, "FULL")
                elseif parent:GetAttribute("Type") == "ATM" then
                    connectBankPrompt(descendant, parent, "ATM")
                elseif parent.Name == "InteractPart" and parent:GetAttribute("LookId") then
                    connectClothingPrompt(descendant, parent)
                end
            end
        end
    end)
end

-- ============ AUTO-LEAVE PC ============
local function onCharacterAdded(character)