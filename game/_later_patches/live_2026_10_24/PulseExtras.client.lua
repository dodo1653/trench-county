-- PulseExtras (2026-10-20, user): additions to the Pulse terminal, in its own palette, no emoji.
--   * every Pulse row shows its dev: a small Roblox headshot and "by <name>" (Client calls _G.bloxfunOnCard)
--   * coins with a linked post (or a launch tweet) get an X button on the row; hovering it shows the post as an
--     embed like the X cards on Axiom / Padre: the dev's avatar, display name, verified tick, @handle, the X mark,
--     how long ago, the Roblox join date, friend count and the post text
--   * a "Creator fees" tab: what your coins have earned you (0.5 % of everyone else's buys and sells), shown in $ at
--     the live ROL price, claimed as ROL per coin or all at once (server: PulseSocial, GameEvents.CreatorFees)
--   * the Launch form gets "link a post": pick one of your posts from the phone's Tweet app (GameEvents.LinkPost)
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UIS = game:GetService("UserInputService")
local player = Players.LocalPlayer
local pg = player:WaitForChild("PlayerGui")
local events = RS:WaitForChild("GameEvents")

local term = pg:WaitForChild("PulseTerminal", 60)
local win = term and term:WaitForChild("Terminal", 30)
if not win then return end

local NAVY = Color3.fromRGB(11, 18, 32)
local PANEL = Color3.fromRGB(14, 23, 40)
local CARD = Color3.fromRGB(16, 25, 44)
local LINE = Color3.fromRGB(30, 42, 68)
local TEXT = Color3.fromRGB(226, 232, 242)
local DIM = Color3.fromRGB(118, 128, 150)
local FAINT = Color3.fromRGB(70, 80, 102)
local BLUE = Color3.fromRGB(86, 122, 226)
local TEAL = Color3.fromRGB(78, 216, 190)
local RED = Color3.fromRGB(242, 109, 126)
local GOLD = Color3.fromRGB(255, 201, 51)
local BS = "rbxasset://fonts/families/BuilderSans.json"
local BOLD = Font.new(BS, Enum.FontWeight.Bold)
local SEMI = Font.new(BS, Enum.FontWeight.SemiBold)
local MED = Font.new(BS, Enum.FontWeight.Medium)
local MONO = Enum.Font.RobotoMono

local function corner(p, r) local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, r); c.Parent = p; return c end
local function stroke(p, col, t) local s = Instance.new("UIStroke"); s.Color = col; s.Transparency = t or 0; s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border; s.Parent = p; return s end
local function label(parent, text, font, size, color, z)
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1; l.Text = text
	if typeof(font) == "Font" then l.FontFace = font else l.Font = font end
	l.TextSize = size; l.TextColor3 = color; l.TextXAlignment = Enum.TextXAlignment.Left; l.ZIndex = z or 1; l.Parent = parent
	return l
end
local function headshot(uid) return ("rbxthumb://type=AvatarHeadShot&id=%d&w=150&h=150"):format(math.max(1, tonumber(uid) or 1)) end
local function money(n)
	n = n or 0
	local neg = n < 0; n = math.abs(n)
	local whole = math.floor(n)
	local cents = math.floor((n - whole) * 100 + 0.5)
	if cents >= 100 then whole += 1; cents -= 100 end
	local s = tostring(whole):reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", "")
	return (neg and "-$" or "$") .. s .. string.format(".%02d", cents)
end
local function compact(n)
	n = n or 0
	if n >= 1e6 then return string.format("$%.2fM", n / 1e6) elseif n >= 1e3 then return string.format("$%.1fK", n / 1e3) end
	return string.format("$%.0f", n)
end
local function ago(t)
	local d = math.max(0, os.time() - (t or os.time()))
	if d < 60 then return d .. "s" elseif d < 3600 then return math.floor(d / 60) .. "m" elseif d < 86400 then return math.floor(d / 3600) .. "h" end
	return math.floor(d / 86400) .. "d"
end
local MONTHS = { "Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec" }
local function joined(t)
	if not t then return nil end
	local d = os.date("!*t", t)
	return ("Joined %s %d"):format(MONTHS[d.month], d.year)
end

local rolUsd = 110
events:WaitForChild("RolPriceUpdate").OnClientEvent:Connect(function(p) if type(p) == "number" and p > 0 then rolUsd = p end end)

---------------------------------------------------------------- the post embed (hover card)
local embed = Instance.new("Frame")
embed.Name = "PostEmbed"; embed.Size = UDim2.fromOffset(390, 0); embed.AutomaticSize = Enum.AutomaticSize.Y
embed.BackgroundColor3 = NAVY; embed.BorderSizePixel = 0; embed.ZIndex = 300; embed.Visible = false
-- 2026-10-21 (user: the card showed far off to the right and too big): its own layer above the terminal, placed in
-- plain screen pixels next to the X button, at a modest scale
local embedGui = Instance.new("ScreenGui")
embedGui.Name = "PostEmbedLayer"; embedGui.ResetOnSpawn = false; embedGui.IgnoreGuiInset = true; embedGui.DisplayOrder = 80
embedGui.Parent = player:WaitForChild("PlayerGui")
embed.Parent = embedGui
local embedScale = Instance.new("UIScale"); embedScale.Parent = embed
corner(embed, 12); stroke(embed, LINE, 0)
do
	local p = Instance.new("UIPadding"); p.PaddingLeft = UDim.new(0, 16); p.PaddingRight = UDim.new(0, 16); p.PaddingTop = UDim.new(0, 14); p.PaddingBottom = UDim.new(0, 16); p.Parent = embed
	local l = Instance.new("UIListLayout"); l.SortOrder = Enum.SortOrder.LayoutOrder; l.Padding = UDim.new(0, 10); l.Parent = embed
end
local eTop = Instance.new("Frame"); eTop.Size = UDim2.new(1, 0, 0, 52); eTop.BackgroundTransparency = 1; eTop.LayoutOrder = 1; eTop.ZIndex = 301; eTop.Parent = embed
local eAv = Instance.new("ImageLabel"); eAv.Size = UDim2.fromOffset(52, 52); eAv.BackgroundColor3 = CARD; eAv.ZIndex = 302; eAv.Parent = eTop
corner(eAv, 26)
local eNameRow = Instance.new("Frame"); eNameRow.Position = UDim2.fromOffset(64, 3); eNameRow.Size = UDim2.new(1, -124, 0, 24)
eNameRow.BackgroundTransparency = 1; eNameRow.ZIndex = 302; eNameRow.Parent = eTop
do local l = Instance.new("UIListLayout"); l.FillDirection = Enum.FillDirection.Horizontal; l.VerticalAlignment = Enum.VerticalAlignment.Center; l.Padding = UDim.new(0, 6); l.SortOrder = Enum.SortOrder.LayoutOrder; l.Parent = eNameRow end
local eName = label(eNameRow, "", BOLD, 19, TEXT, 302); eName.Size = UDim2.new(0, 0, 1, 0)
eName.AutomaticSize = Enum.AutomaticSize.X; eName.TextTruncate = Enum.TextTruncate.AtEnd; eName.LayoutOrder = 1
do local c = Instance.new("UISizeConstraint"); c.MaxSize = Vector2.new(220, 24); c.Parent = eName end
local eTick = Instance.new("Frame"); eTick.Size = UDim2.fromOffset(17, 17); eTick.BackgroundColor3 = Color3.fromRGB(29, 155, 240); eTick.ZIndex = 303; eTick.LayoutOrder = 2; eTick.Parent = eNameRow
corner(eTick, 8)
do local t = label(eTick, "\u{2713}", BOLD, 11, Color3.new(1, 1, 1), 304); t.Size = UDim2.fromScale(1, 1); t.TextXAlignment = Enum.TextXAlignment.Center end
local eHandle = label(eTop, "", MED, 15, DIM, 302); eHandle.Position = UDim2.fromOffset(64, 29); eHandle.Size = UDim2.new(1, -124, 0, 18)
local eX = label(eTop, "X", Enum.Font.GothamBlack, 24, TEXT, 302); eX.AnchorPoint = Vector2.new(1, 0); eX.Position = UDim2.new(1, 0, 0, 0); eX.Size = UDim2.fromOffset(24, 22)
eX.TextXAlignment = Enum.TextXAlignment.Right
local eAge = label(eTop, "", MED, 14, RED, 302); eAge.AnchorPoint = Vector2.new(1, 0); eAge.Position = UDim2.new(1, 0, 0, 30); eAge.Size = UDim2.fromOffset(50, 16)
eAge.TextXAlignment = Enum.TextXAlignment.Right
local eMeta = Instance.new("Frame"); eMeta.Size = UDim2.new(1, 0, 0, 20); eMeta.BackgroundTransparency = 1; eMeta.LayoutOrder = 2; eMeta.ZIndex = 301; eMeta.Parent = embed
local eJoin = label(eMeta, "", MED, 15, DIM, 302); eJoin.Size = UDim2.new(0.6, 0, 1, 0)
local eFriends = label(eMeta, "", MED, 15, DIM, 302); eFriends.AnchorPoint = Vector2.new(1, 0); eFriends.Position = UDim2.new(1, 0, 0, 0); eFriends.Size = UDim2.new(0.4, 0, 1, 0)
eFriends.TextXAlignment = Enum.TextXAlignment.Right; eFriends.RichText = true
local eBody = label(embed, "", MED, 18, TEXT, 302); eBody.Size = UDim2.new(1, 0, 0, 0); eBody.AutomaticSize = Enum.AutomaticSize.Y
eBody.TextWrapped = true; eBody.LayoutOrder = 3; eBody.TextYAlignment = Enum.TextYAlignment.Top; eBody.LineHeight = 1.1
local eFoot = label(embed, "", MED, 13, FAINT, 302); eFoot.Size = UDim2.new(1, 0, 0, 16); eFoot.LayoutOrder = 4

local hoverToken = 0
local overEmbed = false
embed.MouseEnter:Connect(function() overEmbed = true end)
embed.MouseLeave:Connect(function() overEmbed = false; embed.Visible = false end)

local function designScale()
	return math.max(0.01, win.AbsoluteSize.X / 1998)
end
local function showEmbed(anchor, snap, onPage)
	if not onPage then   -- 2026-10-22: the coin page sits over the Pulse rows; hovering it reached an X button behind
		local t = pg:FindFirstChild("PulseTerminal")
		local cd = t and t:FindFirstChild("CoinDetail", true)
		if cd and cd.Visible then embed.Visible = false; return end
	end
	local post = snap.post
	local info = snap.devInfo or {}
	local uid = (post and post.author) or snap.launcher
	-- a post from X (a real pump.fun coin's linked post, RealCoins) has no Roblox avatar: the author's initial on a
	-- colour from their handle, likes / replies instead of the Roblox join date and friends (2026-10-24)
	local isX = post ~= nil and post.x == true
	eAv.Image = isX and "" or headshot(uid)
	do
		local ini = eAv:FindFirstChild("Initial")
		if not ini then
			ini = label(eAv, "", BOLD, 24, Color3.new(1, 1, 1), 303); ini.Name = "Initial"
			ini.Size = UDim2.fromScale(1, 1); ini.TextXAlignment = Enum.TextXAlignment.Center
		end
		ini.Visible = isX
		if isX then
			local key, h = tostring(post.handle or post.display or "x"), 0
			for i = 1, #key do h = (h * 31 + string.byte(key, i)) % 997 end
			eAv.BackgroundColor3 = Color3.fromHSV((h % 360) / 360, 0.42, 0.58)
			ini.Text = string.upper(tostring(post.display or "?"):match(utf8.charpattern) or "?")
		else
			eAv.BackgroundColor3 = CARD
		end
	end
	eName.Text = (post and post.display) or info.display or snap.launcherName or "?"
	eHandle.Text = "@" .. ((post and post.handle) or snap.launcherName or "?")
	if isX and (post.handle or "") == "" then eHandle.Text = "on X" end
	local verified = (post and post.verified) or info.verified
	eTick.Visible = verified == true
	eAge.Text = ago((post and post.time) or snap.launchedAt)
	local j = joined((post and post.joined) or info.joined)
	eJoin.Text = j or ""
	local f = (post and post.friends) or info.friends
	eFriends.Text = f and ('<font color="#e2e8f2"><b>%d</b></font> friends'):format(f) or ""
	eMeta.Visible = (j ~= nil) or (f ~= nil)
	if isX then
		local function k(n) n = tonumber(n) or 0; if n >= 1e6 then return string.format("%.1fM", n / 1e6) elseif n >= 1e3 then return string.format("%.1fK", n / 1e3) end return tostring(n) end
		eJoin.Text = (tonumber(post.replies) or 0) > 0 and (k(post.replies) .. " replies") or ""
		eFriends.Text = ('<font color="#e2e8f2"><b>%s</b></font> likes'):format(k(post.likes))
		eMeta.Visible = true
	end
	eBody.Text = (post and post.text) or snap.tweet or ""
	eFoot.Text = post and ("Linked to $" .. (snap.symbol or "")) or ("Launch post for $" .. (snap.symbol or ""))
	if isX then eFoot.Text = "Linked to $" .. (snap.symbol or "") .. " on pump.fun" end
	if isX and post.kind then   -- a link X shows nothing for (deleted / private post, a profile, a community): no age, no counts
		eAge.Text = ""
		eMeta.Visible = false
		if (post.handle or "") == "" then eHandle.Text = "on X" end
	end
	-- right beside the X button, in screen pixels, kept on screen
	local vp = workspace.CurrentCamera.ViewportSize
	local sc = math.clamp(vp.Y / 1080 * 0.78, 0.55, 0.85)
	embedScale.Scale = sc
	local inset = game:GetService("GuiService"):GetGuiInset()
	local ap, as = anchor.AbsolutePosition, anchor.AbsoluteSize
	local ay = ap.Y + ((term and term.IgnoreGuiInset) and 0 or inset.Y)
	local w = 390 * sc
	local x = ap.X + as.X + 8
	if x + w > vp.X - 8 then x = ap.X - w - 8 end
	embed.Position = UDim2.fromOffset(x, ay - 6)
	embed.Visible = true
	task.defer(function()
		local h = embed.AbsoluteSize.Y
		embed.Position = UDim2.fromOffset(math.clamp(x, 8, vp.X - w - 8), math.clamp(ay - 6, 8, math.max(8, vp.Y - h - 8)))
	end)
end

---------------------------------------------------------------- Pulse rows: the dev and the X button
local snaps = {}
_G.bloxfunOnCard = function(card, snap)
	if type(snap) ~= "table" then return end
	snaps[card] = snap
	-- dev line (line 3, after the risk chips)
	local dev = card:FindFirstChild("Dev")
	if not dev then
		dev = Instance.new("Frame"); dev.Name = "Dev"; dev.BackgroundTransparency = 1
		dev.ClipsDescendants = true; dev.Parent = card
		local av = Instance.new("ImageLabel"); av.Name = "Av"; av.Size = UDim2.fromOffset(15, 15); av.Position = UDim2.fromOffset(0, 0)
		av.BackgroundColor3 = CARD; av.Parent = dev
		corner(av, 8)
		local t = Instance.new("TextLabel"); t.Name = "Who"; t.BackgroundTransparency = 1; t.Position = UDim2.fromOffset(20, 0); t.Size = UDim2.new(1, -20, 1, 0)
		t.RichText = true; t.Font = MONO; t.TextSize = 11; t.TextColor3 = DIM; t.TextXAlignment = Enum.TextXAlignment.Left; t.TextTruncate = Enum.TextTruncate.AtEnd
		t.Parent = dev
	end
	-- after the DEV / T10 chips; SNP and TX are gone, so the name has the room up to the quick-buy button
	dev.Position = UDim2.new(0, 214, 0, 58); dev.Size = UDim2.new(1, -330, 0, 16)
	if snap.launcher and snap.launcher > 0 then
		dev.Av.Image = headshot(snap.launcher)
		dev.Av.Visible = true
	else
		dev.Av.Visible = false
	end
	local me = snap.launcher == player.UserId
	dev.Who.Text = ('<font color="#465066">by</font> <font color="%s">%s</font>'):format(me and "#ffc933" or "#8a94aa", snap.launcherName or "?")
	-- the X button in the head row
	local head = card:FindFirstChild("Head")
	if not head then return end
	local has = snap.post ~= nil or (snap.tweet or "") ~= ""
	local x = head:FindFirstChild("XPost")
	if has and not x then
		x = Instance.new("TextButton"); x.Name = "XPost"; x.LayoutOrder = 6; x.Size = UDim2.fromOffset(18, 18)
		x.BackgroundColor3 = Color3.fromRGB(20, 27, 44); x.AutoButtonColor = false; x.Text = "X"; x.Font = Enum.Font.GothamBlack
		x.TextSize = 11; x.TextColor3 = Color3.fromRGB(200, 208, 222); x.ZIndex = 5; x.Parent = head
		corner(x, 4); stroke(x, LINE, 0.2)
		x.MouseEnter:Connect(function()
			hoverToken += 1
			x.TextColor3 = Color3.new(1, 1, 1)
			local s = snaps[card]
			if s then showEmbed(x, s) end
		end)
		x.MouseLeave:Connect(function()
			x.TextColor3 = Color3.fromRGB(200, 208, 222)
			local tok = hoverToken
			task.delay(0.18, function() if tok == hoverToken and not overEmbed then embed.Visible = false end end)
		end)
		x.MouseButton1Click:Connect(function()   -- click pins it open (touch screens have no hover)
			local s = snaps[card]
			if s then showEmbed(x, s) end
		end)
	elseif x then
		x.Visible = has
	end
end
term:GetPropertyChangedSignal("Enabled"):Connect(function() if not term.Enabled then embed.Visible = false end end)

---------------------------------------------------------------- the "Creator fees" tab
local tabBar = win:WaitForChild("TabBar", 30)
local proto = tabBar and tabBar:WaitForChild("Tab_royalties", 30)
local CreatorFees = events:WaitForChild("CreatorFees", 30)
if proto and CreatorFees then
	local TAB_DIM, TAB_BG = proto.TextColor3, proto.BackgroundColor3
	local tab = proto:Clone()
	tab.Name = "Tab_fees"; tab.Text = "Creator fees"; tab.LayoutOrder = (proto.LayoutOrder or 4) + 1
	tab.Parent = tabBar

	local panel = Instance.new("Frame")
	panel.Name = "CreatorFeesPanel"; panel.Position = UDim2.new(0, 12, 0, 142); panel.Size = UDim2.new(1, -24, 1, -154)
	panel.BackgroundColor3 = NAVY; panel.BorderSizePixel = 0; panel.ZIndex = 6; panel.Visible = false; panel.Parent = win
	corner(panel, 10)

	-- left: what you have to claim
	local left = Instance.new("Frame"); left.Size = UDim2.new(0, 420, 1, -8); left.Position = UDim2.fromOffset(4, 4)
	left.BackgroundColor3 = PANEL; left.ZIndex = 7; left.Parent = panel
	corner(left, 10); stroke(left, LINE, 0)
	do
		local bar = Instance.new("Frame"); bar.Size = UDim2.fromOffset(3, 28); bar.Position = UDim2.fromOffset(20, 22); bar.BackgroundColor3 = TEAL; bar.BorderSizePixel = 0; bar.ZIndex = 8; bar.Parent = left
		local t = label(left, "CREATOR FEES", BOLD, 15, TEXT, 8); t.Position = UDim2.fromOffset(32, 20); t.Size = UDim2.new(1, -52, 0, 18)
		local s = label(left, "Your coins pay you on every trade", MED, 12, DIM, 8); s.Position = UDim2.fromOffset(32, 38); s.Size = UDim2.new(1, -52, 0, 14)
		local d = label(left, "Each time another trader buys or sells a coin you launched, 0.5% of that trade is yours. It adds up here in $ at the live ROL price, and you claim it as ROL.",
			MED, 13, DIM, 8)
		d.Position = UDim2.fromOffset(20, 70); d.Size = UDim2.new(1, -40, 0, 54); d.TextWrapped = true; d.TextYAlignment = Enum.TextYAlignment.Top
	end
	local box = Instance.new("Frame"); box.Size = UDim2.new(1, -40, 0, 190); box.Position = UDim2.fromOffset(20, 140)
	box.BackgroundColor3 = NAVY; box.ZIndex = 8; box.Parent = left
	corner(box, 10); stroke(box, LINE, 0)
	local uLbl = label(box, "UNCLAIMED", BOLD, 11, DIM, 9); uLbl.Position = UDim2.fromOffset(18, 16); uLbl.Size = UDim2.new(1, -36, 0, 14)
	local uUsd = label(box, "$0.00", BOLD, 40, TEAL, 9); uUsd.Position = UDim2.fromOffset(18, 34); uUsd.Size = UDim2.new(1, -36, 0, 46)
	uUsd.TextScaled = false; uUsd.TextTruncate = Enum.TextTruncate.AtEnd
	local uRol = label(box, "0 ROL", MONO, 13, DIM, 9); uRol.Position = UDim2.fromOffset(18, 82); uRol.Size = UDim2.new(1, -36, 0, 16)
	local claimAll = Instance.new("TextButton")
	claimAll.Size = UDim2.new(1, -36, 0, 44); claimAll.Position = UDim2.fromOffset(18, 124); claimAll.BackgroundColor3 = BLUE
	claimAll.AutoButtonColor = false; claimAll.Text = "Claim all"; claimAll.FontFace = BOLD; claimAll.TextSize = 15
	claimAll.TextColor3 = Color3.fromRGB(240, 244, 252); claimAll.ZIndex = 9; claimAll.Parent = box
	corner(claimAll, 8)
	local stats = Instance.new("Frame"); stats.Size = UDim2.new(1, -40, 0, 120); stats.Position = UDim2.fromOffset(20, 346)
	stats.BackgroundTransparency = 1; stats.ZIndex = 8; stats.Parent = left
	local statRows = {}
	for i, key in ipairs({ "Lifetime earned", "Claimed so far", "Coins launched" }) do
		local k = label(stats, key, MED, 13, DIM, 8); k.Position = UDim2.fromOffset(0, (i - 1) * 30); k.Size = UDim2.new(0.6, 0, 0, 20)
		local v = label(stats, "-", MONO, 14, TEXT, 8); v.AnchorPoint = Vector2.new(1, 0); v.Position = UDim2.new(1, 0, 0, (i - 1) * 30); v.Size = UDim2.new(0.4, 0, 0, 20)
		v.TextXAlignment = Enum.TextXAlignment.Right
		local rule = Instance.new("Frame"); rule.Size = UDim2.new(1, 0, 0, 1); rule.Position = UDim2.fromOffset(0, (i - 1) * 30 + 25)
		rule.BackgroundColor3 = LINE; rule.BorderSizePixel = 0; rule.ZIndex = 8; rule.Parent = stats
		statRows[key] = v
	end
	local status = label(left, "", MED, 12, DIM, 8); status.AnchorPoint = Vector2.new(0, 1); status.Position = UDim2.new(0, 20, 1, -16); status.Size = UDim2.new(1, -40, 0, 30)
	status.TextWrapped = true

	-- right: your coins
	local right = Instance.new("Frame"); right.Size = UDim2.new(1, -436, 1, -8); right.Position = UDim2.fromOffset(432, 4)
	right.BackgroundColor3 = PANEL; right.ZIndex = 7; right.Parent = panel
	corner(right, 10); stroke(right, LINE, 0)
	local COLS = { { "COIN", 0, 0.34 }, { "MARKET CAP", 0.34, 0.13 }, { "24H VOLUME", 0.47, 0.13 }, { "UNCLAIMED", 0.60, 0.16 }, { "LIFETIME", 0.76, 0.12 } }
	local headRow = Instance.new("Frame"); headRow.Size = UDim2.new(1, -40, 0, 40); headRow.Position = UDim2.fromOffset(20, 8); headRow.BackgroundTransparency = 1; headRow.ZIndex = 8; headRow.Parent = right
	for i, c in ipairs(COLS) do
		local l = label(headRow, c[1], BOLD, 11, FAINT, 8); l.Position = UDim2.fromScale(c[2], 0); l.Size = UDim2.new(c[3], 0, 1, 0)
		if i > 1 then l.TextXAlignment = Enum.TextXAlignment.Right end
	end
	do local rule = Instance.new("Frame"); rule.Size = UDim2.new(1, -40, 0, 1); rule.Position = UDim2.fromOffset(20, 48); rule.BackgroundColor3 = LINE; rule.BorderSizePixel = 0; rule.ZIndex = 8; rule.Parent = right end
	local list = Instance.new("ScrollingFrame")
	list.Size = UDim2.new(1, -40, 1, -60); list.Position = UDim2.fromOffset(20, 52); list.BackgroundTransparency = 1; list.BorderSizePixel = 0
	list.ScrollBarThickness = 3; list.ScrollBarImageColor3 = LINE; list.CanvasSize = UDim2.new(); list.AutomaticCanvasSize = Enum.AutomaticSize.Y; list.ZIndex = 8; list.Parent = right
	do local l = Instance.new("UIListLayout"); l.SortOrder = Enum.SortOrder.LayoutOrder; l.Parent = list end
	local empty = label(right, "You haven't launched a coin yet. Hit Launch, and every trade on it pays you.", MED, 14, DIM, 8)
	empty.AnchorPoint = Vector2.new(0.5, 0.5); empty.Position = UDim2.fromScale(0.5, 0.5); empty.Size = UDim2.new(1, -80, 0, 40)
	empty.TextXAlignment = Enum.TextXAlignment.Center; empty.TextWrapped = true; empty.Visible = false

	local CoinHead
	pcall(function() CoinHead = require(RS:WaitForChild("CoinHead", 10)) end)

	local busy = false
	local refresh
	local function claim(symbol, btn)
		if busy then return end
		busy = true
		if btn then btn.Text = "..." end
		local ok, res = pcall(function() return CreatorFees:InvokeServer("claim", symbol) end)
		busy = false
		if ok and res and res.ok then
			status.TextColor3 = TEAL
			status.Text = string.format("Claimed %s (%.4f ROL).", money(res.usd), res.rol)
		else
			status.TextColor3 = DIM
			status.Text = (ok and res and res.err == "nothing") and "Nothing to claim yet." or "Claim failed. Try again."
		end
		task.delay(0.6, function() refresh() end)
	end
	local function row(r, i)
		local f = Instance.new("Frame"); f.Size = UDim2.new(1, 0, 0, 62); f.BackgroundTransparency = 1; f.LayoutOrder = i; f.ZIndex = 8; f.Parent = list
		local rule = Instance.new("Frame"); rule.Size = UDim2.new(1, 0, 0, 1); rule.Position = UDim2.new(0, 0, 1, -1); rule.BackgroundColor3 = LINE; rule.BackgroundTransparency = 0.4; rule.BorderSizePixel = 0; rule.ZIndex = 8; rule.Parent = f
		local icon = Instance.new("Frame"); icon.Size = UDim2.fromOffset(40, 40); icon.Position = UDim2.fromOffset(0, 11); icon.BackgroundColor3 = CARD; icon.ClipsDescendants = true; icon.ZIndex = 9; icon.Parent = f
		corner(icon, 9)
		if CoinHead then pcall(CoinHead.render, icon, r.iconSeed, r.iconHue, r.iconHue2) end
		for _, d in ipairs(icon:GetDescendants()) do if d:IsA("GuiObject") then d.ZIndex = 10 end end
		local t = label(f, "$" .. (r.symbol or ""):gsub("[\u{200B}\u{2060}]", ""), MONO, 15, TEXT, 9); t.Position = UDim2.fromOffset(52, 13); t.Size = UDim2.new(0.34, -52, 0, 18)
		t.TextTruncate = Enum.TextTruncate.AtEnd
		local n = label(f, (r.name or "") .. (r.phase == "migrated" and "  \u{00B7}  graduated" or ""), MED, 12, DIM, 9); n.Position = UDim2.fromOffset(52, 33); n.Size = UDim2.new(0.34, -52, 0, 16)
		n.TextTruncate = Enum.TextTruncate.AtEnd
		local function val(x, w, text, col)
			local l = label(f, text, MONO, 14, col or TEXT, 9); l.Position = UDim2.fromScale(x, 0); l.Size = UDim2.new(w, 0, 1, 0); l.TextXAlignment = Enum.TextXAlignment.Right
			return l
		end
		val(0.34, 0.13, compact((r.marketCap or 0) * rolUsd))
		val(0.47, 0.13, compact((r.volume24h or 0) * rolUsd))
		local u = val(0.60, 0.16, money((r.unclaimed or 0) * rolUsd), (r.unclaimed or 0) > 0 and TEAL or DIM)
		u.RichText = true
		u.Text = ('%s<font size="11" color="#465066"> / %.4f ROL</font>'):format(money((r.unclaimed or 0) * rolUsd), r.unclaimed or 0)
		val(0.76, 0.12, money((r.lifetime or 0) * rolUsd), DIM)
		local b = Instance.new("TextButton"); b.AnchorPoint = Vector2.new(1, 0.5); b.Position = UDim2.new(1, 0, 0.5, 0); b.Size = UDim2.fromOffset(78, 30)
		b.BackgroundColor3 = (r.unclaimed or 0) > 0 and BLUE or CARD; b.AutoButtonColor = false; b.Text = "Claim"; b.FontFace = SEMI; b.TextSize = 13
		b.TextColor3 = (r.unclaimed or 0) > 0 and Color3.fromRGB(240, 244, 252) or FAINT; b.ZIndex = 9; b.Parent = f
		corner(b, 6)
		b.MouseButton1Click:Connect(function() if (r.unclaimed or 0) > 0 then claim(r.symbol, b) end end)
	end
	refresh = function()
		if not panel.Visible then return end
		local ok, res = pcall(function() return CreatorFees:InvokeServer("get") end)
		if not ok or not res or not res.ok then return end
		rolUsd = res.rolUsd or rolUsd
		uUsd.Text = money((res.unclaimed or 0) * rolUsd)
		uRol.Text = string.format("%.4f ROL", res.unclaimed or 0)
		statRows["Lifetime earned"].Text = money((res.lifetime or 0) * rolUsd)
		statRows["Claimed so far"].Text = string.format("%.4f ROL", res.claimed or 0)
		statRows["Coins launched"].Text = tostring(#(res.rows or {}))
		claimAll.BackgroundColor3 = (res.unclaimed or 0) > 0 and BLUE or CARD
		claimAll.TextColor3 = (res.unclaimed or 0) > 0 and Color3.fromRGB(240, 244, 252) or FAINT
		for _, c in ipairs(list:GetChildren()) do if c:IsA("Frame") then c:Destroy() end end
		for i, r in ipairs(res.rows or {}) do row(r, i) end
		empty.Visible = #(res.rows or {}) == 0
	end
	claimAll.MouseButton1Click:Connect(function() claim(nil, claimAll); claimAll.Text = "Claim all" end)

	local function show(on)
		panel.Visible = on
		if on then
			status.Text = ""
			tab.TextColor3 = BLUE; tab.BackgroundColor3 = Color3.fromRGB(28, 36, 50)
			for _, b in ipairs(tabBar:GetChildren()) do
				if b:IsA("TextButton") and b ~= tab and b.Name ~= "Tab_chat" then b.TextColor3 = TAB_DIM; b.BackgroundColor3 = TAB_BG end
			end
			task.spawn(refresh)
		else
			tab.TextColor3 = TAB_DIM; tab.BackgroundColor3 = TAB_BG
		end
	end
	tab.MouseButton1Click:Connect(function() show(true) end)
	tab.MouseEnter:Connect(function() if not panel.Visible then tab.TextColor3 = TEXT end end)
	tab.MouseLeave:Connect(function() if not panel.Visible then tab.TextColor3 = TAB_DIM end end)
	local function hookTab(b)
		if b:IsA("TextButton") and b ~= tab and b.Name ~= "Tab_chat" then
			b.MouseButton1Click:Connect(function() if panel.Visible then show(false) end end)
		end
	end
	for _, b in ipairs(tabBar:GetChildren()) do hookTab(b) end
	tabBar.ChildAdded:Connect(hookTab)
	term:GetPropertyChangedSignal("Enabled"):Connect(function() if not term.Enabled and panel.Visible then show(false) end end)
	task.spawn(function() while true do task.wait(10); if panel.Visible then pcall(refresh) end end end)
end

---------------------------------------------------------------- the Launch form: link a post
task.spawn(function()
	local LinkPost = events:WaitForChild("LinkPost", 30)
	local GetTweets = events:WaitForChild("PhoneGetTweets", 30)
	if not LinkPost or not GetTweets then return end
	local tweetLabel
	local t0 = os.clock()
	while not tweetLabel and os.clock() - t0 < 60 do
		for _, d in ipairs(term:GetDescendants()) do
			if d:IsA("TextLabel") and d.Text == "in-game tweet (optional)" then tweetLabel = d break end
		end
		if not tweetLabel then task.wait(1) end
	end
	if not tweetLabel then return end
	local wrapRef = tweetLabel.Parent
	local body = wrapRef.Parent
	local refBox = wrapRef:FindFirstChildWhichIsA("TextBox")
	local modal = body:FindFirstAncestorWhichIsA("Frame")
	while modal and modal.Parent ~= win and modal.Parent and modal.Parent:IsA("GuiObject") and modal.Parent.Parent ~= term do modal = modal.Parent end
	local Z = (refBox and refBox.ZIndex) or 12
	local INPUT = refBox and refBox.BackgroundColor3 or CARD
	local LIME = Color3.fromRGB(182, 245, 105)

	local field = Instance.new("Frame")
	field.Name = "LinkPostField"; field.BackgroundTransparency = 1; field.Size = UDim2.new(1, 0, 0, 0); field.AutomaticSize = Enum.AutomaticSize.Y
	field.LayoutOrder = (wrapRef.LayoutOrder or 6) + 1; field.ZIndex = Z - 1; field.Parent = body
	do local l = Instance.new("UIListLayout"); l.SortOrder = Enum.SortOrder.LayoutOrder; l.Padding = UDim.new(0, 6); l.Parent = field end
	local cap = tweetLabel:Clone(); cap.Text = "link a post (optional)"; cap.LayoutOrder = 1; cap.Parent = field
	local pick = Instance.new("TextButton")
	pick.Name = "PostPicker"; pick.LayoutOrder = 2; pick.Size = UDim2.new(1, 0, 0, 44); pick.BackgroundColor3 = INPUT; pick.AutoButtonColor = false
	pick.Text = ""; pick.ZIndex = Z; pick.Parent = field
	corner(pick, 10)
	local pickStroke = stroke(pick, Color3.fromRGB(60, 72, 96), 0.4)
	local pickX = label(pick, "X", Enum.Font.GothamBlack, 13, DIM, Z + 1); pickX.Position = UDim2.fromOffset(14, 0); pickX.Size = UDim2.new(0, 16, 1, 0)
	local pickT = label(pick, "No post linked", MED, 15, DIM, Z + 1); pickT.Position = UDim2.fromOffset(36, 0); pickT.Size = UDim2.new(1, -70, 1, 0)
	pickT.TextTruncate = Enum.TextTruncate.AtEnd
	local chev = label(pick, "\u{203A}", BOLD, 20, DIM, Z + 1); chev.AnchorPoint = Vector2.new(1, 0.5); chev.Position = UDim2.new(1, -14, 0.5, 0); chev.Size = UDim2.fromOffset(16, 16)
	chev.TextXAlignment = Enum.TextXAlignment.Center; chev.Rotation = 90
	local menu = Instance.new("Frame")
	menu.LayoutOrder = 3; menu.Size = UDim2.new(1, 0, 0, 0); menu.AutomaticSize = Enum.AutomaticSize.Y; menu.BackgroundColor3 = INPUT
	menu.Visible = false; menu.ZIndex = Z; menu.Parent = field
	corner(menu, 10); stroke(menu, Color3.fromRGB(60, 72, 96), 0.4)
	do
		local l = Instance.new("UIListLayout"); l.SortOrder = Enum.SortOrder.LayoutOrder; l.Padding = UDim.new(0, 2); l.Parent = menu
		local p = Instance.new("UIPadding"); p.PaddingTop = UDim.new(0, 6); p.PaddingBottom = UDim.new(0, 6); p.Parent = menu
	end
	local hint = label(field, "Write posts in your phone's Tweet app (B). The one you link shows on your coin's row.", MED, 12, FAINT, Z)
	hint.LayoutOrder = 4; hint.Size = UDim2.new(1, 0, 0, 0); hint.AutomaticSize = Enum.AutomaticSize.Y; hint.TextWrapped = true

	local function setPicked(tw)
		if tw then
			pickT.Text = tw.text; pickT.TextColor3 = TEXT; pickX.TextColor3 = TEXT; pickStroke.Color = LIME
			LinkPost:FireServer(tw.index)
		else
			pickT.Text = "No post linked"; pickT.TextColor3 = DIM; pickX.TextColor3 = DIM; pickStroke.Color = Color3.fromRGB(60, 72, 96)
			LinkPost:FireServer(nil)
		end
	end
	local function option(text, sub, order, onPick)
		local o = Instance.new("TextButton")
		o.LayoutOrder = order; o.Size = UDim2.new(1, 0, 0, sub and 50 or 36); o.BackgroundColor3 = INPUT; o.BackgroundTransparency = 1
		o.AutoButtonColor = false; o.Text = ""; o.ZIndex = Z + 1; o.Parent = menu
		local t = label(o, text, MED, 14, TEXT, Z + 2); t.Position = UDim2.fromOffset(14, sub and 6 or 0); t.Size = UDim2.new(1, -28, 0, sub and 20 or 36)
		t.TextTruncate = Enum.TextTruncate.AtEnd
		if sub then local s = label(o, sub, MED, 12, DIM, Z + 2); s.Position = UDim2.fromOffset(14, 27); s.Size = UDim2.new(1, -28, 0, 16) end
		o.MouseEnter:Connect(function() o.BackgroundTransparency = 0.6; o.BackgroundColor3 = Color3.fromRGB(40, 48, 64) end)
		o.MouseLeave:Connect(function() o.BackgroundTransparency = 1 end)
		o.MouseButton1Click:Connect(function() menu.Visible = false; onPick() end)
	end
	local function openMenu()
		for _, c in ipairs(menu:GetChildren()) do if c:IsA("TextButton") or c:IsA("TextLabel") then c:Destroy() end end
		local ok, list = pcall(function() return GetTweets:InvokeServer() end)
		local mine = {}
		if ok and type(list) == "table" then
			for _, tw in pairs(list) do if type(tw) == "table" and tw.author == player.UserId then table.insert(mine, tw) end end
		end
		table.sort(mine, function(a, b) return (a.time or 0) > (b.time or 0) end)
		option("No post", nil, 0, function() setPicked(nil) end)
		for i, tw in ipairs(mine) do
			if i > 6 then break end
			option(tw.text, ago(tw.time) .. " ago", i, function() setPicked(tw) end)
		end
		if #mine == 0 then
			local e = label(menu, "You haven't posted yet. Open your phone (B), Tweet, and post first.", MED, 13, DIM, Z + 1)
			e.LayoutOrder = 99; e.Size = UDim2.new(1, -28, 0, 36); e.Position = UDim2.fromOffset(14, 0); e.TextWrapped = true
			local p = Instance.new("UIPadding"); p.PaddingLeft = UDim.new(0, 14); p.Parent = e
		end
		menu.Visible = true
	end
	pick.MouseButton1Click:Connect(function() if menu.Visible then menu.Visible = false else openMenu() end end)
	-- a fresh form starts with nothing linked
	if modal then
		modal:GetPropertyChangedSignal("Visible"):Connect(function()
			if modal.Visible then setPicked(nil); menu.Visible = false end
		end)
	end
end)

---------------------------------------------------------------- the coin page: the same X button, on the ticker line (2026-10-24, user)
-- Hovering it shows the same post card as on the Pulse rows (click pins it, for touch). It sits at the end of the header's
-- first line (IdRow1: $TICKER and the name), right after the last thing on that line.
do
	local GE = game:GetService("ReplicatedStorage"):WaitForChild("GameEvents")
	local bySym = {}
	local function note(m)
		if type(m) ~= "table" then return end
		for sym, s in pairs(m) do if type(s) == "table" then bySym[s.symbol or sym] = s end end
	end
	task.spawn(function()
		local ok, m = pcall(function() return GE:WaitForChild("GetMarketData", 20):InvokeServer() end)
		if ok then note(m) end
	end)
	GE:WaitForChild("MarketUpdate").OnClientEvent:Connect(note)
	local function shown(o)
		while o and o:IsA("GuiObject") do
			if not o.Visible then return false end
			o = o.Parent
		end
		return o ~= nil
	end
	local btn, curSym
	local function current() return curSym and bySym[curSym] end
	task.spawn(function()
		while true do
			task.wait(0.25)
			local row = term.Enabled and term:FindFirstChild("IdRow1", true)
			local header = row and row.Parent
			local icon = header and header:FindFirstChild("Icon")
			curSym = icon and icon:GetAttribute("RenderedSymbol") or nil
			local snap = current()
			local has = row ~= nil and shown(row) and snap ~= nil and (snap.post ~= nil or (snap.tweet or "") ~= "")
			if has and not btn then
				btn = Instance.new("TextButton"); btn.Name = "XPostPage"; btn.Size = UDim2.fromOffset(22, 22)
				btn.BackgroundColor3 = Color3.fromRGB(20, 27, 44); btn.AutoButtonColor = false; btn.Text = "X"; btn.Font = Enum.Font.GothamBlack
				btn.TextSize = 12; btn.TextColor3 = Color3.fromRGB(200, 208, 222); btn.ZIndex = 13; btn.LayoutOrder = 999
				corner(btn, 5); stroke(btn, LINE, 0.2)
				btn.MouseEnter:Connect(function()
					hoverToken += 1
					btn.TextColor3 = Color3.new(1, 1, 1)
					local s = current()
					if s then showEmbed(btn, s, true) end
				end)
				btn.MouseLeave:Connect(function()
					btn.TextColor3 = Color3.fromRGB(200, 208, 222)
					local tok = hoverToken
					task.delay(0.18, function() if tok == hoverToken and not overEmbed then embed.Visible = false end end)
				end)
				btn.MouseButton1Click:Connect(function()
					local s = current()
					if s then showEmbed(btn, s, true) end
				end)
			end
			if btn then
				if has and btn.Parent ~= row then btn.Parent = row end
				btn.Visible = has
				if has and not row:FindFirstChildOfClass("UIListLayout") then
					-- no list layout on the row: place it after the rightmost visible item, in the row's own units
					local sc = row.AbsoluteSize.Y > 0 and row.AbsoluteSize.Y / math.max(1, row.Size.Y.Offset) or 1
					local right = 0
					for _, c in ipairs(row:GetChildren()) do
						if c ~= btn and c:IsA("GuiObject") and c.Visible then
							local w = c:IsA("TextLabel") and c.TextBounds.X or c.AbsoluteSize.X
							right = math.max(right, (c.AbsolutePosition.X - row.AbsolutePosition.X + w) / sc)
						end
					end
					btn.Position = UDim2.new(0, math.floor(right + 8), 0.5, -11)
				end
			end
		end
	end)
end
