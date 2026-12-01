-- Studio (Edit mode) patch batch, 2026-10-22 (user): run through MCP execute_luau. Reports each anchor.
--  1. WelcomeScreen: no "Would you like to watch the intro?" question and no "Going in without it in N" countdown: the
--     intro plays on every join after "Press any key"; "Skip intro" (bottom right) stays the way out
--  2. PCDesktop Messages: bubbles size themselves (AutomaticSize + a max width) instead of measuring with SourceSans
--     while drawing BuilderSans, which clipped wrapped words; dedupe by message id
--  3. Server PhoneMessage: every message carries a unique id (two identical messages in the same second were dropped
--     as duplicates by both the PC and the phone); CellPhone dedupes by id
--  4. No exhaust pops / flames on the Goteborg 240 GL (VehicleCatalog `pops = false`, DriveClient honours it)
local SES = game:GetService("ScriptEditorService")
local report = {}
local function patchScript(inst, list)
	if not inst then table.insert(report, "NO SCRIPT"); return end
	local src = inst.Source
	for _, p in ipairs(list) do
		local name, old, new = p[1], p[2], p[3]
		local i = src:find(old, 1, true)
		if src:find(new, 1, true) then table.insert(report, inst.Name .. ": already " .. name)
		elseif not i then table.insert(report, inst.Name .. ": MISSING " .. name)
		else
			src = src:sub(1, i - 1) .. new .. src:sub(i + #old)
			table.insert(report, inst.Name .. ": ok " .. name)
		end
	end
	SES:UpdateSourceAsync(inst, function() return src end)
end
local SPS = game.StarterPlayer.StarterPlayerScripts

patchScript(game.ReplicatedFirst:FindFirstChild("WelcomeScreen"), {
	{ "intro always", [==[	if askIntro() then introCar = playStory()
	else pcall(function() game:GetService("ReplicatedStorage"):WaitForChild("GameEvents"):WaitForChild("IntroDone", 5):FireServer() end) end]==],
	[==[	introCar = playStory()   -- every join plays the intro (user 2026-10-22: no question, no countdown; "Skip intro" is the way out)]==] },
})

patchScript(SPS:FindFirstChild("PCDesktop"), {
	{ "bubbles", [==[				local size = TextService:GetTextSize(m.text or "", 15, Enum.Font.SourceSans, Vector2.new(330, 2000))
				local row = new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, size.Y + 20), LayoutOrder = k, ZIndex = thread.ZIndex + 1 }, thread)
				local bub = new("Frame", { BackgroundColor3 = mine and BLUE or CARD2, AnchorPoint = Vector2.new(mine and 1 or 0, 0),
					Position = UDim2.new(mine and 1 or 0, mine and -6 or 0, 0, 0), Size = UDim2.fromOffset(size.X + 26, size.Y + 16), ZIndex = row.ZIndex + 1 }, row)
				corner(bub, 14)
				label(bub, m.text or "", F, 15, TEXT, { TextWrapped = true, Position = UDim2.fromOffset(13, 8), Size = UDim2.new(1, -26, 1, -16) })]==],
	[==[				-- the bubble sizes itself around the text in the font it is drawn in (2026-10-22: measuring with SourceSans
				-- while drawing BuilderSans clipped wrapped words)
				local row = new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = k, ZIndex = thread.ZIndex + 1 }, thread)
				local bub = new("Frame", { BackgroundColor3 = mine and BLUE or CARD2, AnchorPoint = Vector2.new(mine and 1 or 0, 0),
					Position = UDim2.new(mine and 1 or 0, mine and -6 or 0, 0, 0), Size = UDim2.fromOffset(0, 0), AutomaticSize = Enum.AutomaticSize.XY, ZIndex = row.ZIndex + 1 }, row)
				corner(bub, 14)
				new("UIPadding", { PaddingLeft = UDim.new(0, 13), PaddingRight = UDim.new(0, 13), PaddingTop = UDim.new(0, 8), PaddingBottom = UDim.new(0, 9) }, bub)
				local tl = label(bub, m.text or "", F, 15, TEXT, { TextWrapped = true, Size = UDim2.fromOffset(0, 0), AutomaticSize = Enum.AutomaticSize.XY, LineHeight = 1.08 })
				new("UISizeConstraint", { MaxSize = Vector2.new(340, math.huge) }, tl)]==] },
	{ "dedupe", [==[for _, x in ipairs(msgs) do if x.time == m.time and x.from == m.from and x.text == m.text then return end end]==],
	[==[for _, x in ipairs(msgs) do if (m.id and x.id == m.id) or (not m.id and x.time == m.time and x.from == m.from and x.text == m.text) then return end end]==] },
})

patchScript(game.ServerScriptService:FindFirstChild("Server"), {
	{ "msg id", "        time = os.time(),\n    }\n\n    if not phoneMessages[targetUserId] then",
	"        time = os.time(),\n        id = string.format(\"%d-%d-%d\", player.UserId, math.floor(os.clock() * 1e6), math.random(1, 1e6)),   -- unique: the same text twice in one second is two messages\n    }\n\n    if not phoneMessages[targetUserId] then" },
})

patchScript(SPS:FindFirstChild("CellPhone"), {
	{ "msg key", [==[    return tostring(m.from) .. ">" .. tostring(m.to) .. ":" .. tostring(m.time) .. ":" .. tostring(m.text or "")]==],
	[==[    if m.id then return "id:" .. tostring(m.id) end   -- 2026-10-22: the server's unique id (same text twice in a second is two messages)
    return tostring(m.from) .. ">" .. tostring(m.to) .. ":" .. tostring(m.time) .. ":" .. tostring(m.text or "")]==] },
})

patchScript(game.ReplicatedStorage:FindFirstChild("VehicleCatalog"), {
	{ "240 no pops", [==[{ id = "goteborg_gl", body = "V240",]==], [==[{ id = "goteborg_gl", pops = false, body = "V240",]==] },
})
patchScript(SPS:FindFirstChild("DriveClient"), {
	{ "noPops field", [==[popMax = (item and item.sound == "i6t") and 6 or 4 }]==], [==[popMax = (item and item.sound == "i6t") and 6 or 4, noPops = item ~= nil and item.pops == false }]==] },
	{ "noPops check", [==[if on and thr < 0.08 and a.peak > 0.6 and rpm > a.popRpm and a.popsLeft == 0 then]==], [==[if on and not a.noPops and thr < 0.08 and a.peak > 0.6 and rpm > a.popRpm and a.popsLeft == 0 then]==] },
})
return table.concat(report, "\n")
