-- LuxuryClient v3 (2026-10-19): the AUREUM catalogue + the Greys accessories wardrobe.
-- One card: a list of pieces (3D thumbnails) and a large turning piece on a printed plate with the price and one stamped
-- button (Buy $X / Wear / Take off / Carry / Leave at home). Opened by the AUREUM prompts (GameEvents.LuxuryOpen) or
-- Greys' mirror / the Accessories link (_G.TCWardrobe()), which shows only what you own. Server: LuxuryService.
-- Restyled 2026-10-19 (user: the dark rounded panel read as generic): the printed card family of the gunsmith, the
-- garage and the Greys order card: heavy stock, ink rules, serif type, a jeweller's price list with dotted leaders.
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local UIS = game:GetService("UserInputService")
local player = Players.LocalPlayer
local GameEvents = RS:WaitForChild("GameEvents")
local Catalog = require(RS:WaitForChild("LuxuryCatalog"))
local Meshes = RS:WaitForChild("LuxuryMeshes")
local SoundBank = require(RS:WaitForChild("SoundBank"))
local Action = GameEvents:WaitForChild("LuxuryAction")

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
	local s = tostring(math.floor(n or 0))
	return "$" .. s:reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", "")
end
local function new(class, props, parent) local o = Instance.new(class); for k, v in pairs(props) do o[k] = v end; o.Parent = parent; return o end
local function tween(o, t, props, style, dir) local tw = TweenService:Create(o, TweenInfo.new(t, style or Enum.EasingStyle.Quint, dir or Enum.EasingDirection.Out), props); tw:Play(); return tw end
local function label(parent, text, font, size, color, pos, sz, align)
	return new("TextLabel", { BackgroundTransparency = 1, Text = text, FontFace = font, TextSize = size, TextColor3 = color, Position = pos, Size = sz,
		TextXAlignment = align or Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd }, parent)
end
local function rule(parent, x, y, w, alpha)
	return new("Frame", { BackgroundColor3 = INK, BorderSizePixel = 0, Position = UDim2.fromOffset(x, y), Size = w, BackgroundTransparency = alpha or 0.3 }, parent)
end

-- a 3D render of an item in a ViewportFrame; returns a function that turns it (radians)
local function render(vp, itemId)
	vp:ClearAllChildren()
	local it = Catalog.byId[itemId]
	if not it then return function() end end
	local model = new("Model", {}, vp)
	for _, pn in ipairs(it.parts) do
		local tpl = Meshes:FindFirstChild(pn)
		if tpl then
			local p = tpl:Clone()
			p.Anchored = true
			p.CFrame = p:GetAttribute("Local") or CFrame.new()
			p.Parent = model
		end
	end
	local cf, size = model:GetBoundingBox()
	local centre = cf.Position
	local base = {}
	for _, p in ipairs(model:GetChildren()) do base[p] = CFrame.new(centre):ToObjectSpace(p.CFrame) end
	local cam = new("Camera", { FieldOfView = 28 }, vp)
	vp.CurrentCamera = cam
	local dist = size.Magnitude / (2 * math.tan(math.rad(14))) * 0.95
	cam.CFrame = CFrame.lookAt(centre + Vector3.new(0, size.Y * 0.18, -dist), centre)
	-- face the camera with the piece's front: chains are modelled facing -Z (the camera side); a case's broad
	-- face looks along +X (it hangs beside the leg), so it turns a quarter round (user: front profile, not side)
	local face = it.kind == "case" and math.pi / 2 or 0
	return function(a)
		local rot = CFrame.new(centre) * CFrame.Angles(0, a + face, 0)
		for p, rel in pairs(base) do p.CFrame = rot * rel end
	end
end

-- ---------------------------------------------------------------- the card
local gui = new("ScreenGui", { Name = "Aureum", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 45, Enabled = false }, player:WaitForChild("PlayerGui"))
local dim = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 1, BorderSizePixel = 0, Active = false }, gui)   -- clicks pass through (right-drag still turns the camera)
local panel = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.52), Size = UDim2.fromOffset(780, 470), BackgroundColor3 = STOCK, BorderSizePixel = 0 }, gui)
new("UIGradient", { Rotation = 90, Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, STOCK), ColorSequenceKeypoint.new(0.78, STOCK), ColorSequenceKeypoint.new(1, STOCK_DK) }) }, panel)
for i, inset in ipairs({ 8, 11 }) do
	local f = new("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(inset, inset), Size = UDim2.new(1, -inset * 2, 1, -inset * 2) }, panel)
	new("UIStroke", { Color = INK, Thickness = i == 1 and 1.4 or 0.7, Transparency = 0.1 }, f)
end
local scale = new("UIScale", {}, panel)
local title = label(panel, "AUREUM", F_HEAD, 24, INK, UDim2.fromOffset(26, 20), UDim2.fromOffset(300, 26))
local subtitle = label(panel, "", F_ITAL, 15, INK_SOFT, UDim2.fromOffset(26, 46), UDim2.fromOffset(420, 18))
local cash = label(panel, "", F_BODY, 15, INK_SOFT, UDim2.new(1, -280, 0, 26), UDim2.fromOffset(220, 18), Enum.TextXAlignment.Right)
local close = new("TextButton", { Name = "CloseX", Text = "\u{00D7}", FontFace = F_BODY, TextSize = 30, TextColor3 = INK, BackgroundTransparency = 1, AutoButtonColor = false,
	AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -18, 0, 14), Size = UDim2.fromOffset(30, 30) }, panel)
close.MouseEnter:Connect(function() close.TextColor3 = RED end)
close.MouseLeave:Connect(function() close.TextColor3 = INK end)
rule(panel, 26, 72, UDim2.new(1, -52, 0, 1))

-- left: the price list
local list = new("ScrollingFrame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(20, 80), Size = UDim2.fromOffset(300, 366), CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y,
	ScrollBarThickness = 3, ScrollBarImageColor3 = INK_SOFT, BorderSizePixel = 0 }, panel)
new("UIListLayout", { Padding = UDim.new(0, 2), SortOrder = Enum.SortOrder.LayoutOrder }, list)
new("UIPadding", { PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 8) }, list)
rule(panel, 330, 84, UDim2.new(0, 1, 0, 356), 0.6)

-- right: the piece on a printed plate, its particulars and one stamped button
local stage = new("Frame", { Position = UDim2.fromOffset(346, 84), Size = UDim2.fromOffset(408, 248), BackgroundColor3 = PLATE, BorderSizePixel = 0 }, panel)
new("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(192, 186, 172)) }, stage)
new("UIStroke", { Color = INK, Thickness = 1, Transparency = 0.15 }, stage)
local bigVP = new("ViewportFrame", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Ambient = Color3.fromRGB(150, 140, 128), LightColor = Color3.fromRGB(255, 240, 220), LightDirection = Vector3.new(-0.6, -1, 0.8) }, stage)
local name = label(panel, "", F_BODY_B, 22, INK, UDim2.fromOffset(346, 342), UDim2.fromOffset(408, 28))
local blurb = label(panel, "", F_ITAL, 15, INK_SOFT, UDim2.fromOffset(346, 370), UDim2.fromOffset(408, 18))
local price = label(panel, "", F_BODY_B, 17, RED, UDim2.fromOffset(346, 404), UDim2.fromOffset(170, 26))
local actionBtn = new("TextButton", { Text = "", FontFace = F_HEAD, TextSize = 17, AutoButtonColor = false, BackgroundTransparency = 1, TextColor3 = RED,
	Position = UDim2.new(1, -250, 0, 396), Size = UDim2.fromOffset(224, 42) }, panel)
local actStroke = new("UIStroke", { Color = RED, Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, actionBtn)
local actInner = new("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(4, 4), Size = UDim2.new(1, -8, 1, -8) }, actionBtn)
local actInnerStroke = new("UIStroke", { Color = RED, Thickness = 0.8, Transparency = 0.35 }, actInner)
actionBtn.MouseEnter:Connect(function() actStroke.Thickness = 3 end)
actionBtn.MouseLeave:Connect(function() actStroke.Thickness = 2 end)
local actScale = new("UIScale", {}, actionBtn)
local status = label(panel, "", F_ITAL, 14, RED, UDim2.new(1, -426, 0, 440), UDim2.fromOffset(400, 16), Enum.TextXAlignment.Right)
local empty = label(panel, "", F_ITAL, 16, INK_SOFT, UDim2.fromOffset(30, 96), UDim2.fromOffset(280, 80))
empty.TextWrapped = true; empty.TextYAlignment = Enum.TextYAlignment.Top

local function inkButton(color)
	actionBtn.TextColor3 = color; actStroke.Color = color; actInnerStroke.Color = color
end

local st = { owned = {} }
local mode, selected = "shop", nil
local spin, spinFn = 0, nil
local rows = {}

local function isOn(it) return (it.kind == "chain" and st.chain or st.case) == it.id end
local function refreshDetail()
	local it = selected and Catalog.byId[selected]
	if not it then name.Text = ""; blurb.Text = ""; price.Text = ""; actionBtn.Visible = false; bigVP:ClearAllChildren(); spinFn = nil; return end
	name.Text = it.name; blurb.Text = it.blurb or ""
	actionBtn.Visible = true
	if not st.owned[it.id] then
		price.Text = money(it.price)
		actionBtn.Text = "BUY   " .. money(it.price); inkButton(RED)
	else
		price.Text = isOn(it) and "Wearing" or "In your wardrobe"
		if isOn(it) then actionBtn.Text = it.kind == "chain" and "TAKE OFF" or "LEAVE AT HOME"; inkButton(INK)
		else actionBtn.Text = it.kind == "chain" and "WEAR" or "CARRY IT"; inkButton(RED) end
	end
	cash.Text = "Wallet  " .. money(st.dollars or 0)
end
local function select(id)
	selected = id
	for rid, r in pairs(rows) do
		local on = rid == id
		r.frame.BackgroundTransparency = on and 0.55 or 1
		r.mark.Visible = on
		r.name.TextColor3 = on and RED or INK
	end
	spinFn = id and render(bigVP, id) or nil
	spin = 0
	if spinFn then spinFn(spin) end   -- shown still, straight from the front (user: no turning pieces, front profile)
	refreshDetail()
end
local function buildList()
	for _, r in pairs(rows) do r.frame:Destroy() end
	rows = {}
	for _, ch in ipairs(list:GetChildren()) do if ch:IsA("TextLabel") then ch:Destroy() end end
	local order = 0
	local any = false
	for _, kind in ipairs({ "chain", "case" }) do
		order += 1
		local header = label(list, kind == "chain" and "Chains" or "Cases", F_HEAD, 15, INK_SOFT, UDim2.new(), UDim2.new(1, 0, 0, 26))
		header.LayoutOrder = order
		local count = 0
		for _, it in ipairs(Catalog.items) do
			if it.kind == kind and (mode == "shop" or st.owned[it.id]) then
				count += 1; any = true; order += 1
				local f = new("TextButton", { Text = "", AutoButtonColor = false, BackgroundColor3 = STOCK_DK, BackgroundTransparency = 1, BorderSizePixel = 0,
					Size = UDim2.new(1, 0, 0, 54), LayoutOrder = order }, list)
				local mark = new("Frame", { BackgroundColor3 = RED, BorderSizePixel = 0, Position = UDim2.fromOffset(0, 8), Size = UDim2.fromOffset(3, 38), Visible = false }, f)
				new("Frame", { BackgroundColor3 = INK, BackgroundTransparency = 0.75, BorderSizePixel = 0, AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, 1) }, f)
				local vp = new("ViewportFrame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(8, 4), Size = UDim2.fromOffset(58, 46), Ambient = Color3.fromRGB(150, 140, 128), LightColor = Color3.fromRGB(255, 240, 220) }, f)
				render(vp, it.id)(0)
				local nm = label(f, it.name, F_BODY, 18, INK, UDim2.fromOffset(74, 8), UDim2.new(1, -82, 0, 20))
				local sub = st.owned[it.id] and (isOn(it) and "On" or "Owned") or money(it.price)
				label(f, sub, st.owned[it.id] and F_ITAL or F_BODY_B, 14, st.owned[it.id] and INK_SOFT or RED, UDim2.fromOffset(74, 29), UDim2.new(1, -82, 0, 16))
				f.MouseButton1Click:Connect(function() SoundBank.play("casino", "card_flip", SoundService, 0.25); select(it.id) end)
				f.MouseEnter:Connect(function() if selected ~= it.id then f.BackgroundTransparency = 0.75 end end)
				f.MouseLeave:Connect(function() if selected ~= it.id then f.BackgroundTransparency = 1 end end)
				rows[it.id] = { frame = f, mark = mark, name = nm }
			end
		end
		if count == 0 then header:Destroy() end
	end
	empty.Text = (not any) and "You don't own any accessories yet. AUREUM in the new town sells chains and cases." or ""
	if selected and not rows[selected] then selected = nil end
end

local function refresh(keepSel)
	local res = Action:InvokeServer("state")
	if res and res.ok then st = res end
	buildList()
	if keepSel and selected then select(selected) else
		local first
		for _, it in ipairs(Catalog.items) do if rows[it.id] then first = it.id; break end end
		select(first)
	end
end

local function fitScale()
	local vp = workspace.CurrentCamera.ViewportSize
	return math.clamp(math.min(vp.X / 900, vp.Y / 580), 0.55, 1.15)
end
local function open(itemId, m)
	gui:SetAttribute("HideAt", nil)
	mode = m or "shop"
	title.Text = mode == "shop" and "AUREUM" or "GREYS"
	subtitle.Text = mode == "shop" and "Jeweller and leather goods" or "Accessories: put on or take off what you own"
	status.Text = ""
	gui.Enabled = true
	refresh(false)
	if itemId and rows[itemId] then select(itemId) end
	dim.BackgroundTransparency = 1; tween(dim, 0.3, { BackgroundTransparency = 0.6 })
	panel.Position = UDim2.fromScale(0.5, 0.56); scale.Scale = fitScale() * 0.96
	tween(panel, 0.35, { Position = UDim2.fromScale(0.5, 0.52) }); tween(scale, 0.35, { Scale = fitScale() })
end
local function hide()
	if not gui.Enabled then return end
	tween(dim, 0.2, { BackgroundTransparency = 1 })
	tween(panel, 0.2, { Position = UDim2.fromScale(0.5, 0.56) }, Enum.EasingStyle.Quint, Enum.EasingDirection.In).Completed:Connect(function(state) if state == Enum.PlaybackState.Completed then gui.Enabled = false end end)
	local hideAt = os.clock(); gui:SetAttribute("HideAt", hideAt)
	task.delay(0.3, function() if gui:GetAttribute("HideAt") == hideAt then gui.Enabled = false end end)   -- closed even if a tween is interrupted
end
close.MouseButton1Click:Connect(hide)
UIS.InputBegan:Connect(function(input) if gui.Enabled and input.KeyCode == Enum.KeyCode.Escape then hide() end end)
workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(function() if gui.Enabled then scale.Scale = fitScale() end end)

local busy = false
actionBtn.MouseButton1Down:Connect(function() tween(actScale, 0.08, { Scale = 0.96 }) end)
actionBtn.MouseButton1Up:Connect(function() tween(actScale, 0.2, { Scale = 1 }, Enum.EasingStyle.Back) end)
actionBtn.MouseButton1Click:Connect(function()
	local it = selected and Catalog.byId[selected]
	if not it or busy then return end
	busy = true
	status.Text = ""
	local res = Action:InvokeServer(st.owned[it.id] and "toggle" or "buy", it.id)
	busy = false
	if not res or not res.ok then status.Text = res and res.err or "Try again"; return end
	st = res
	buildList(); select(it.id)
	if mode ~= "shop" then SoundBank.play("casino", "glint", SoundService, 0.3) end
end)

GameEvents:WaitForChild("LuxuryOpen").OnClientEvent:Connect(function(itemId, m) open(itemId, m) end)
_G.TCWardrobe = function() if gui.Enabled then hide() else open(nil, "wardrobe") end end

-- AUREUM prompts read as "View" (the counter's as "Browse")
local function label3d(prompt)
	local it = Catalog.byId[prompt:GetAttribute("ItemId") or ""]
	prompt.ActionText = it and "View" or "Browse"
	prompt.ObjectText = it and it.name or "AUREUM"
end
for _, p in ipairs(CollectionService:GetTagged("LuxPrompt")) do label3d(p) end
CollectionService:GetInstanceAddedSignal("LuxPrompt"):Connect(label3d)
