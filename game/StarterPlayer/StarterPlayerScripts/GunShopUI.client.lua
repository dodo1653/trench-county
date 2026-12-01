-- GunShopUI: Liberty Arms' price card. A gunsmith's printed card on heavy stock, popping up in the middle of the screen
-- (no full-screen dim): the stock list on the left with dotted leaders to the prices, the selected piece turning in a
-- small window, its particulars as engraved bars, and one stamped button. Opened by the shop's display prompts
-- (GameEvents.WeaponShopOpen); buying goes through GameEvents.WeaponShop ("state" | "buy" id). Server: WeaponService.
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local player = Players.LocalPlayer
local GameEvents = RS:WaitForChild("GameEvents")
local Shop = GameEvents:WaitForChild("WeaponShop")
local OpenEv = GameEvents:WaitForChild("WeaponShopOpen")
local Catalog = require(RS:WaitForChild("WeaponCatalog"))
local Previews = RS:WaitForChild("Previews"):WaitForChild("Guns")

local STOCK = Color3.fromRGB(226, 218, 200)       -- card stock
local STOCK_DK = Color3.fromRGB(206, 196, 174)
local INK = Color3.fromRGB(38, 32, 28)
local INK_SOFT = Color3.fromRGB(104, 94, 82)
local RED = Color3.fromRGB(132, 36, 28)           -- red ink
local F_HEAD = Font.fromEnum(Enum.Font.Antique)
local F_BODY = Font.fromEnum(Enum.Font.Garamond)
local F_BODY_B = Font.new("rbxasset://fonts/families/Merriweather.json", Enum.FontWeight.Bold)

local items = {}
for _, it in ipairs(Catalog.Items or Catalog.items) do table.insert(items, it) end
table.sort(items, function(a, b) return (a.order or 0) < (b.order or 0) end)

local function new(class, props, parent)
	local o = Instance.new(class)
	for k, v in pairs(props) do o[k] = v end
	o.Parent = parent
	return o
end
local function text(parent, str, font, size, color, pos, sz, xa)
	return new("TextLabel", { BackgroundTransparency = 1, Text = str, FontFace = font, TextSize = size, TextColor3 = color, Position = pos, Size = sz,
		TextXAlignment = xa or Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd }, parent)
end
local function rule(parent, y, inset, thick)
	return new("Frame", { BackgroundColor3 = INK, BorderSizePixel = 0, Position = UDim2.new(0, inset, 0, y), Size = UDim2.new(1, -inset * 2, 0, thick or 1),
		BackgroundTransparency = 0.15 }, parent)
end
local function money(n)
	local s = tostring(math.floor(n)):reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", "")
	return "$" .. s
end

local gui = new("ScreenGui", { Name = "LibertyArms", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 40, Enabled = false }, player:WaitForChild("PlayerGui"))
local card = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, 0), Size = UDim2.fromOffset(600, 400),
	BackgroundColor3 = STOCK, BorderSizePixel = 0 }, gui)
local scale = new("UIScale", {}, card)
local function rescale()
	local vp = workspace.CurrentCamera.ViewportSize
	scale.Scale = math.clamp(math.min(vp.X / 1500, vp.Y / 860), 0.6, 1.1)
end
rescale(); workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(rescale)
-- aged stock: a soft darkening toward the edges, a faint shadow under the card
new("UIGradient", { Rotation = 90, Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, STOCK), ColorSequenceKeypoint.new(0.7, STOCK), ColorSequenceKeypoint.new(1, STOCK_DK) }) }, card)
-- double ruled border, like a printed card
for i, inset in ipairs({ 10, 14 }) do
	local f = new("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(inset, inset), Size = UDim2.new(1, -inset * 2, 1, -inset * 2) }, card)
	new("UIStroke", { Color = INK, Thickness = i == 1 and 1.5 or 0.8, Transparency = 0.1 }, f)
end

text(card, "LIBERTY ARMS", F_HEAD, 30, INK, UDim2.fromOffset(30, 22), UDim2.fromOffset(330, 34))
text(card, "Gunsmiths  ·  Est. 1889  ·  Price List", F_BODY, 15, INK_SOFT, UDim2.fromOffset(32, 56), UDim2.fromOffset(330, 18))
local cash = text(card, "", F_BODY_B, 14, INK, UDim2.new(1, -300, 0, 30), UDim2.fromOffset(236, 18), Enum.TextXAlignment.Right)
local close = new("TextButton", { Text = "×", FontFace = F_BODY, TextSize = 28, TextColor3 = INK, BackgroundTransparency = 1,
	Position = UDim2.new(1, -54, 0, 20), Size = UDim2.fromOffset(28, 28) }, card)
rule(card, 82, 28, 1)

-- left: the price list
local list = new("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(28, 92), Size = UDim2.fromOffset(240, 286) }, card)
new("UIListLayout", { Padding = UDim.new(0, 2), SortOrder = Enum.SortOrder.LayoutOrder }, list)
-- right: the selected piece
local right = new("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(286, 92), Size = UDim2.fromOffset(286, 286) }, card)
new("Frame", { BackgroundColor3 = INK, BorderSizePixel = 0, BackgroundTransparency = 0.6, Position = UDim2.fromOffset(-10, 4), Size = UDim2.new(0, 1, 1, -8) }, right)
local window = new("ViewportFrame", { BackgroundColor3 = Color3.fromRGB(214, 205, 186), BorderSizePixel = 0, Size = UDim2.fromOffset(286, 112),
	Ambient = Color3.fromRGB(150, 142, 130), LightColor = Color3.fromRGB(255, 244, 226), LightDirection = Vector3.new(-0.5, -1, -0.6) }, right)
new("UIStroke", { Color = INK, Thickness = 1, Transparency = 0.3 }, window)
local vcam = new("Camera", { FieldOfView = 20 }, window)
window.CurrentCamera = vcam
local title = text(right, "", F_HEAD, 22, INK, UDim2.fromOffset(0, 118), UDim2.new(1, 0, 0, 26))
local cls = text(right, "", F_BODY, 14, RED, UDim2.fromOffset(0, 142), UDim2.new(1, 0, 0, 16))
local stats = new("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 164), Size = UDim2.new(1, 0, 0, 82) }, right)
local STATS = { { "Damage", "damage", 10, 40 }, { "Rate", "rpm", 300, 900 }, { "Range", "range", 200, 500 }, { "Steadiness", "spread", 2, 0.5 } }
local bars = {}
for i, st in ipairs(STATS) do
	local y = (i - 1) * 19
	text(stats, st[1], F_BODY, 14, INK, UDim2.fromOffset(0, y), UDim2.fromOffset(84, 17))
	local segs = {}
	for k = 1, 12 do
		segs[k] = new("Frame", { BorderSizePixel = 0, BackgroundColor3 = INK, Position = UDim2.fromOffset(88 + (k - 1) * 12, y + 4), Size = UDim2.fromOffset(9, 9) }, stats)
	end
	local val = text(stats, "", F_BODY, 13, INK_SOFT, UDim2.fromOffset(236, y), UDim2.fromOffset(50, 17), Enum.TextXAlignment.Right)
	bars[i] = { segs = segs, val = val }
end
local magLine = text(right, "", F_BODY, 14, INK_SOFT, UDim2.fromOffset(0, 244), UDim2.new(1, 0, 0, 16))
local btn = new("TextButton", { AutoButtonColor = false, BackgroundTransparency = 1, Text = "", FontFace = F_HEAD, TextSize = 18, TextColor3 = RED,
	Position = UDim2.fromOffset(0, 262), Size = UDim2.new(1, 0, 0, 30) }, right)
local stamp = new("UIStroke", { Color = RED, Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, btn)
local note = text(card, "", F_BODY, 13, RED, UDim2.fromOffset(32, 374), UDim2.fromOffset(300, 16))

local st = { dollars = 0, owned = {}, carried = nil, consumables = {} }
local selected, rows, spin, gunModel, base = nil, {}, 0, nil, {}

local function render(id)
	for _, c in ipairs(window:GetChildren()) do if c:IsA("Model") then c:Destroy() end end
	gunModel, base = nil, {}
	local tpl = Previews:FindFirstChild(id)
	if not tpl then return end
	local m = tpl:Clone(); m.Parent = window
	local cf, size = m:GetBoundingBox()
	-- the gun's own frame: long axis X, so the camera looks along its Z for a clean side view
	for _, p in ipairs(m:GetChildren()) do base[p] = cf:ToObjectSpace(p.CFrame) end
	gunModel = { model = m, cf = cf, size = size }
	local dist = math.max(size.X, size.Y * 2.5) / (2 * math.tan(math.rad(10))) * 1.08
	vcam.CFrame = CFrame.lookAt(cf.Position + cf.ZVector * dist + cf.YVector * dist * 0.08, cf.Position, cf.YVector)
	spin = 0
end

local function refresh()
	cash.Text = "Cash in hand  " .. money(st.dollars or 0)
	for id, r in pairs(rows) do
		local it = Catalog.Get(id)
		local owned = it.kind == "gun" and st.owned[id]
		r.price.Text = owned and (st.carried == id and "carried" or "owned") or money(it.price)
		r.price.TextColor3 = owned and RED or INK
		r.name.FontFace = id == selected and F_BODY_B or F_BODY
	end
	local it = selected and Catalog.Get(selected)
	if not it then return end
	title.Text = it.name
	if it.kind == "gun" then
		cls.Text = (it.class or "") .. (it.auto and "  ·  automatic" or "  ·  semi-automatic")
		stats.Visible = true
		for i, s in ipairs(STATS) do
			local v = it[s[2]] or 0
			local f = math.clamp((v - s[3]) / (s[4] - s[3]), 0.05, 1)
			local n = math.max(1, math.floor(f * 12 + 0.5))
			for k, seg in ipairs(bars[i].segs) do seg.BackgroundTransparency = k <= n and 0.1 or 0.82 end
			bars[i].val.Text = s[2] == "rpm" and (v .. " rpm") or s[2] == "range" and (v .. " ft") or s[2] == "spread" and "" or tostring(v)
		end
		magLine.Text = string.format("Magazine %d  ·  Reload %.1f s", it.mag or 0, it.reload or 0)
		local owned = st.owned[it.id]
		btn.Text = owned and (st.carried == it.id and "CARRYING" or "CARRY THIS ONE") or ("PURCHASE  " .. money(it.price))
	else
		cls.Text = it.kind == "heal" and "Field dressing" or ""
		stats.Visible = false
		local have = st.consumables[it.id] or 0
		magLine.Text = string.format("Restores %d health  ·  %d s to apply  ·  you carry %d / %d", it.heal or 0, it.useTime or 0, have, it.stack or 0)
		btn.Text = have >= (it.stack or 99) and "FULLY STOCKED" or ("PURCHASE  " .. money(it.price))
	end
end

local function select(id)
	selected = id
	gui:SetAttribute("Selected", id)
	note.Text = ""
	render(id)
	refresh()
end

for i, it in ipairs(items) do
	local row = new("TextButton", { AutoButtonColor = false, BackgroundTransparency = 1, Text = "", LayoutOrder = i, Size = UDim2.new(1, 0, 0, 30) }, list)
	local name = text(row, it.name, F_BODY, 17, INK, UDim2.fromOffset(0, 6), UDim2.fromOffset(150, 20))
	name.TextTruncate = Enum.TextTruncate.None
	local price = text(row, "", F_BODY, 16, INK, UDim2.new(1, -86, 0, 6), UDim2.fromOffset(86, 20), Enum.TextXAlignment.Right)
	-- dotted leader from the end of the name to the price column
	local lead = text(row, string.rep(".  ", 30), F_BODY, 14, INK_SOFT, UDim2.fromOffset(0, 8), UDim2.new(1, -90, 0, 18))
	lead.TextTruncate = Enum.TextTruncate.None
	lead.ClipsDescendants = true
	local function fit()
		local w = name.TextBounds.X + 8
		lead.Position = UDim2.fromOffset(w, 8); lead.Size = UDim2.new(1, -90 - w, 0, 18)
	end
	name:GetPropertyChangedSignal("TextBounds"):Connect(fit); fit()
	rows[it.id] = { name = name, price = price }
	if i == 5 then new("Frame", { BackgroundTransparency = 1, LayoutOrder = 5, Size = UDim2.new(1, 0, 0, 2) }, list) end
	row.MouseButton1Click:Connect(function() select(it.id) end)
end

local busy = false
btn.MouseButton1Click:Connect(function()
	if busy or not selected then return end
	busy = true
	local res = Shop:InvokeServer("buy", selected)
	busy = false
	if res and res.ok then st = res; refresh()
	elseif res then note.Text = res.err or "" end
	if res and res.err then note.Text = res.err end
end)
btn.MouseEnter:Connect(function() stamp.Thickness = 3 end)
btn.MouseLeave:Connect(function() stamp.Thickness = 2 end)

local openAt
local function hide()
	if not gui.Enabled then return end
	-- (the slide-out tween was never played, so the card never closed: fixed 2026-10-19)
	local t = TweenService:Create(card, TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Position = UDim2.new(0.5, 0, 0.54, 0) })
	t.Completed:Connect(function(state) if state == Enum.PlaybackState.Completed then gui.Enabled = false end end)
	t:Play()
	local hideAt = os.clock(); gui:SetAttribute("HideAt", hideAt)
	task.delay(0.3, function() if gui:GetAttribute("HideAt") == hideAt then gui.Enabled = false end end)   -- belt and braces: closed even if the tween is interrupted
end
local function open(id)
	gui:SetAttribute("HideAt", nil)
	local res = Shop:InvokeServer("state")
	if res and res.ok then st = res end
	gui.Enabled = true
	card.Position = UDim2.new(0.5, 0, 0.54, 0)   -- pops up in the middle of the screen
	TweenService:Create(card, TweenInfo.new(0.32, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { Position = UDim2.new(0.5, 0, 0.5, 0) }):Play()
	local hrp = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	openAt = hrp and hrp.Position
	select(id or selected or items[1].id)
end
close.MouseButton1Click:Connect(hide)
UIS.InputBegan:Connect(function(input, processed)
	if gui.Enabled and input.KeyCode == Enum.KeyCode.Escape then hide() end
end)
OpenEv.OnClientEvent:Connect(function(id) open(id) end)

RunService.RenderStepped:Connect(function(dt)
	if not gui.Enabled then return end
	-- walk away and the card goes back in the drawer
	local hrp = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if openAt and hrp and (hrp.Position - openAt).Magnitude > 16 then hide() end
	if gunModel then
		spin += dt * 0.35
		local rot = gunModel.cf * CFrame.Angles(0, math.sin(spin) * 0.5, 0)
		for p, rel in pairs(base) do p.CFrame = rot * rel end
	end
end)
