-- RobuxStore (StarterPlayerScripts, 2026-10-21, user: ROL and $ buyable with Robux, 5 ROL = 150 R$).
-- A small smoked-glass card in the middle of the screen, in the top HUD cards' style: two tabs (ROL / Cash), four
-- packs each, the Robux price on the right. Cash packs show what they pay at the live ROL price. Opens from a quiet
-- "+" on the CASH and ROLANA cards, from TrenchOS's Wallet ("Add funds"), or `_G.TCOpenStore("rol" | "cash")`.
-- Closes with the x, Escape, or a click outside. Purchases: PromptProductPurchase (Developer Products, repeatable) or
-- PromptGamePassPurchase (the user's Game Passes, once per player; shown as Owned after); the grant is
-- server-side (RobuxShop), which answers on GameEvents.StoreResult.
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local MPS = game:GetService("MarketplaceService")
local TweenService = game:GetService("TweenService")
local UIS = game:GetService("UserInputService")
local player = Players.LocalPlayer
local pg = player:WaitForChild("PlayerGui")
local Packs = require(RS:WaitForChild("RobuxPacks"))
local GE = RS:WaitForChild("GameEvents")

local BG = Color3.fromRGB(12, 13, 16)
local ROW = Color3.fromRGB(22, 24, 28)
local ROW_HOVER = Color3.fromRGB(30, 33, 38)
local INK = Color3.fromRGB(242, 242, 238)
local DIM = Color3.fromRGB(142, 148, 154)
local FAINT = Color3.fromRGB(102, 108, 114)
local GREEN = Color3.fromRGB(150, 204, 162)
local BS = "rbxasset://fonts/families/BuilderSans.json"
local F = Font.new(BS, Enum.FontWeight.Regular)
local FM = Font.new(BS, Enum.FontWeight.SemiBold)
local FB = Font.new(BS, Enum.FontWeight.Bold)
local ROBUX_ICON = "rbxasset://textures/ui/common/robux.png"

local rate = 110
local tab = "rol"

local function new(class, props, parent)
	local o = Instance.new(class)
	for k, v in pairs(props) do o[k] = v end
	o.Parent = parent
	return o
end
local function corner(o, r) new("UICorner", { CornerRadius = UDim.new(0, r) }, o) end
local function hair(o, t) new("UIStroke", { Color = Color3.new(1, 1, 1), Transparency = t or 0.9, Thickness = 1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, o) end
local function label(parent, text, font, size, color, props)
	local l = new("TextLabel", { BackgroundTransparency = 1, Text = text, FontFace = font, TextSize = size, TextColor3 = color,
		TextXAlignment = Enum.TextXAlignment.Left }, parent)
	for k, v in pairs(props or {}) do l[k] = v end
	return l
end
local function commas(n)
	local s = tostring(math.floor(n + 0.5))
	while true do
		local k
		s, k = s:gsub("^(-?%d+)(%d%d%d)", "%1,%2")
		if k == 0 then break end
	end
	return s
end

local gui = new("ScreenGui", { Name = "TCStore", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 60, Enabled = false,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling }, pg)
-- a click outside closes (a clear catcher: no dimming, the world stays visible)
local catcher = new("TextButton", { Text = "", AutoButtonColor = false, BackgroundTransparency = 1,
	Size = UDim2.fromScale(1, 1) }, gui)
local card = new("Frame", { Name = "Card", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.fromOffset(420, 444), BackgroundColor3 = BG, BackgroundTransparency = 0.08 }, gui)
corner(card, 10); hair(card, 0.88)
local scale = new("UIScale", {}, card)
label(card, "Add funds", FB, 22, INK, { Position = UDim2.fromOffset(22, 18), Size = UDim2.fromOffset(300, 26) })
local sub = label(card, "", F, 14, DIM, { Position = UDim2.fromOffset(22, 46), Size = UDim2.fromOffset(360, 18) })
local close = new("TextButton", { Text = "\u{00D7}", FontFace = FM, TextSize = 20, TextColor3 = DIM, AutoButtonColor = false,
	BackgroundColor3 = ROW, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -16, 0, 18), Size = UDim2.fromOffset(28, 28) }, card)
corner(close, 14); hair(close, 0.9)
close:SetAttribute("BloxSfxBound", true)

-- tabs: a quiet segmented control
local seg = new("Frame", { BackgroundColor3 = ROW, Position = UDim2.fromOffset(22, 78), Size = UDim2.new(1, -44, 0, 34) }, card)
corner(seg, 8); hair(seg, 0.92)
local thumb = new("Frame", { BackgroundColor3 = Color3.fromRGB(44, 47, 54), Size = UDim2.new(0.5, -4, 1, -6), Position = UDim2.fromOffset(3, 3) }, seg)
corner(thumb, 6)
local tabBtns = {}
for i, t in ipairs({ { "rol", "ROL" }, { "cash", "Cash" } }) do
	local b = new("TextButton", { Text = t[2], FontFace = FM, TextSize = 15, TextColor3 = INK, BackgroundTransparency = 1, AutoButtonColor = false,
		Position = UDim2.new((i - 1) * 0.5, 0, 0, 0), Size = UDim2.new(0.5, 0, 1, 0), ZIndex = 2 }, seg)
	b:SetAttribute("BloxSfxBound", true)
	tabBtns[t[1]] = b
end

local list = new("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(22, 126), Size = UDim2.new(1, -44, 0, 4 * 62) }, card)
new("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, list)
local foot = label(card, "", F, 12, FAINT, { Position = UDim2.fromOffset(22, 392), Size = UDim2.new(1, -44, 0, 34), TextWrapped = true,
	TextYAlignment = Enum.TextYAlignment.Top })
foot.Text = "In-game currency only. Purchases are final. ROL follows the SOL price between $90 and $150."

local rows = {}
local owned = {}   -- Game Pass id -> true once this player owns it (a pass is bought once per player)
for i = 1, 4 do
	local r = new("TextButton", { Text = "", AutoButtonColor = false, BackgroundColor3 = ROW, Size = UDim2.new(1, 0, 0, 54), LayoutOrder = i }, list)
	corner(r, 8); hair(r, 0.93)
	r:SetAttribute("BloxSfxBound", true)
	local big = label(r, "", FB, 20, INK, { Position = UDim2.fromOffset(16, 8), Size = UDim2.new(1, -150, 0, 22) })
	local small = label(r, "", F, 13, DIM, { Position = UDim2.fromOffset(16, 30), Size = UDim2.new(1, -150, 0, 16) })
	local price = new("Frame", { BackgroundColor3 = Color3.fromRGB(236, 236, 230), AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -12, 0.5, 0), Size = UDim2.fromOffset(104, 32) }, r)
	corner(price, 16)
	local icon = new("ImageLabel", { BackgroundTransparency = 1, Image = ROBUX_ICON, ImageColor3 = Color3.fromRGB(20, 22, 26),
		Size = UDim2.fromOffset(16, 16), Position = UDim2.new(0, 14, 0.5, -8) }, price)
	local amt = label(price, "", FB, 16, Color3.fromRGB(20, 22, 26), { Position = UDim2.fromOffset(34, 0), Size = UDim2.new(1, -44, 1, 0) })
	rows[i] = { r = r, big = big, small = small, price = price, icon = icon, amt = amt }
	r.MouseEnter:Connect(function() TweenService:Create(r, TweenInfo.new(0.12), { BackgroundColor3 = ROW_HOVER }):Play() end)
	r.MouseLeave:Connect(function() TweenService:Create(r, TweenInfo.new(0.18), { BackgroundColor3 = ROW }):Play() end)
	r.MouseButton1Click:Connect(function()
		local p = (tab == "rol" and Packs.ROL or Packs.CASH)[i]
		if not p then return end
		if (p.id or 0) ~= 0 then
			if _G.TCFunnel then _G.TCFunnel("store_prompt") end; pcall(function() MPS:PromptProductPurchase(player, p.id) end)
		elseif (p.pass or 0) ~= 0 and not owned[p.pass] then
			if _G.TCFunnel then _G.TCFunnel("store_prompt") end; pcall(function() MPS:PromptGamePassPurchase(player, p.pass) end)
		end
	end)
end

local paint
local function anyLive(set) for _, p in ipairs(set) do if Packs.live(p) then return true end end return false end
local checking = {}
local function checkOwned(set)
	for _, p in ipairs(set) do
		local id = p.pass or 0
		if id ~= 0 and owned[id] == nil and not checking[id] then
			checking[id] = true
			task.spawn(function()
				local ok, has = pcall(function() return MPS:UserOwnsGamePassAsync(player.UserId, id) end)
				checking[id] = nil
				if ok then owned[id] = has; if gui.Enabled then paint() end end
			end)
		end
	end
end
paint = function()
	-- the Cash tab only shows while it has something to sell
	local cashLive = anyLive(Packs.CASH)
	if not cashLive then tab = "rol" end
	seg.Visible = cashLive
	list.Position = UDim2.fromOffset(22, cashLive and 126 or 82)
	foot.Position = UDim2.fromOffset(22, cashLive and 392 or 348)
	card.Size = UDim2.fromOffset(420, cashLive and 444 or 400)
	sub.Text = string.format("1 ROL = %d R$   \u{00B7}   ROL now $%.2f", Packs.ROBUX_PER_ROL, rate)
	TweenService:Create(thumb, TweenInfo.new(0.18, Enum.EasingStyle.Quad), { Position = tab == "rol" and UDim2.fromOffset(3, 3) or UDim2.new(0.5, 1, 0, 3) }):Play()
	tabBtns.rol.TextColor3 = tab == "rol" and INK or DIM
	tabBtns.cash.TextColor3 = tab == "cash" and INK or DIM
	local set = tab == "rol" and Packs.ROL or Packs.CASH
	for i, row in ipairs(rows) do
		local p = set[i]
		row.r.Visible = p ~= nil
		if p then
			local usd = p.rol * rate
			if tab == "rol" then
				row.big.Text = p.rol .. " ROL"
				row.small.Text = "Worth about $" .. commas(usd) .. " today"
			else
				row.big.Text = "$" .. commas(usd)
				row.small.Text = p.rol .. " ROL's worth at today's price"
			end
			local isPass = (p.id or 0) == 0 and (p.pass or 0) ~= 0
			local have = isPass and owned[p.pass] == true
			if isPass then row.small.Text = row.small.Text .. "  \u{00B7}  one per player" end
			local live = Packs.live(p) and not have
			row.amt.Text = have and "Owned" or (live and commas(p.robux) or "Soon")
			row.icon.Visible = live
			row.amt.Position = live and UDim2.fromOffset(34, 0) or UDim2.fromOffset(0, 0)
			row.amt.Size = live and UDim2.new(1, -44, 1, 0) or UDim2.fromScale(1, 1)
			row.amt.TextXAlignment = live and Enum.TextXAlignment.Left or Enum.TextXAlignment.Center
			row.price.BackgroundTransparency = live and 0 or 0.7
		end
	end
end

local function fit()
	local vp = workspace.CurrentCamera.ViewportSize
	scale.Scale = math.clamp(vp.Y / 1080 * 1.05, 0.72, 1.2)
end

local function show(on, which)
	if which then tab = which end
	if on then
		checkOwned(Packs.ROL); checkOwned(Packs.CASH)
		fit(); paint()
		gui.Enabled = true
		card.Position = UDim2.new(0.5, 0, 0.5, 12)
		TweenService:Create(card, TweenInfo.new(0.22, Enum.EasingStyle.Quad), { Position = UDim2.fromScale(0.5, 0.5) }):Play()
	else
		gui.Enabled = false
	end
end
_G.TCOpenStore = function(which) show(true, which) end
_G.TCCloseStore = function() show(false) end

close.MouseButton1Click:Connect(function() show(false) end)
catcher.MouseButton1Click:Connect(function() show(false) end)
tabBtns.rol.MouseButton1Click:Connect(function() tab = "rol"; paint() end)
tabBtns.cash.MouseButton1Click:Connect(function() tab = "cash"; paint() end)
UIS.InputBegan:Connect(function(io)
	if gui.Enabled and io.KeyCode == Enum.KeyCode.Escape then show(false) end
end)
workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(function() if gui.Enabled then fit() end end)

local rp = GE:WaitForChild("RolPriceUpdate", 30)
if rp then rp.OnClientEvent:Connect(function(v) if type(v) == "number" then rate = v; if gui.Enabled then paint() end end end) end
MPS.PromptGamePassPurchaseFinished:Connect(function(plr, passId, purchased)
	if plr == player and purchased then owned[passId] = true; if gui.Enabled then paint() end end
end)
local sr = GE:WaitForChild("StoreResult", 30)
if sr then
	sr.OnClientEvent:Connect(function(kind, rol, usd)
		local msg = kind == "rol" and string.format("+%s ROL added to your wallet", tostring(rol)) or ("+$" .. commas(usd) .. " added to your cash")
		if _G.TCToast then _G.TCToast(msg, GREEN) end
	end)
end

-- a quiet "+" at the right end of the CASH and ROLANA cards (TopHudStyle restyles them; this waits until it has)
task.spawn(function()
	local hud = pg:WaitForChild("BloxHud", 60)
	if not hud then return end
	local function plus(frame, which, labelName)
		if not frame or frame:FindFirstChild("TopUp") then return end
		local b = new("TextButton", { Name = "TopUp", Text = "+", FontFace = FM, TextSize = 16, TextColor3 = DIM, AutoButtonColor = false,
			BackgroundColor3 = Color3.fromRGB(30, 32, 37), BackgroundTransparency = 0.2, AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -9, 0.5, 0), Size = UDim2.fromOffset(20, 20), ZIndex = (frame.ZIndex or 1) + 2 }, frame)
		corner(b, 10); hair(b, 0.86)
		b:SetAttribute("BloxSfxBound", true)
		b.MouseEnter:Connect(function() b.TextColor3 = INK end)
		b.MouseLeave:Connect(function() b.TextColor3 = DIM end)
		b.MouseButton1Click:Connect(function() show(not gui.Enabled or tab ~= which, which) end)
		-- keep the figure clear of the button
		local l = frame:FindFirstChild(labelName)
		if l then l.Size = UDim2.new(1, -(l.Position.X.Offset + 34), 0, 20); l.TextTruncate = Enum.TextTruncate.AtEnd end
	end
	for _ = 1, 80 do
		local money, points = hud:FindFirstChild("MoneyFrame"), hud:FindFirstChild("PointsFrame")
		if money and points and money:FindFirstChild("Caption") and points:FindFirstChild("Caption") then
			plus(money, "rol", "MoneyLabel")   -- ROL only (user 2026-10-21: no + on CASH)
			return
		end
		task.wait(0.25)
	end
end)
