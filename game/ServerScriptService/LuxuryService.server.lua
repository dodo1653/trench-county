-- LuxuryService v2 (2026-10-18): the new town's luxury goods (chains on the Torso, cases in the right hand).
--   * AUREUM prompts (tag "LuxPrompt", attribute ItemId; the counter's prompt has none) open the catalogue on the client
--     (GameEvents.LuxuryOpen); buying / wearing go through GameEvents.LuxuryAction ("state" | "buy" id | "toggle" id)
--   * Greys' mirror (tag LuxWardrobe) opens the same panel as a wardrobe (owned pieces only)
--   * data.ownedLuxury = { [id] = true }, data.luxChain / data.luxCase = what's on (saved); player attributes LuxOwned /
--     LuxChain / LuxCase mirror it; items are re-dressed on every spawn; the case is tucked away while the hand is busy
local Players = game:GetService("Players")
local CollectionService = game:GetService("CollectionService")
local RS = game:GetService("ReplicatedStorage")
local SS = game:GetService("ServerStorage")
local GameEvents = RS:WaitForChild("GameEvents")
local Catalog = require(RS:WaitForChild("LuxuryCatalog"))
local Kit = require(SS:WaitForChild("LuxuryKit"))
local SoundBank = require(RS:WaitForChild("SoundBank"))
local Action = GameEvents:WaitForChild("LuxuryAction")
local OpenEv = GameEvents:WaitForChild("LuxuryOpen")

local MUTED = Color3.fromRGB(150, 156, 166)
local function notify(p, t) GameEvents.Notification:FireClient(p, t, MUTED) end
local function pdata(p) local all = _G.BloxfunPlayerData; return all and all[p.UserId] end
local function pushStats(p, data)
	local rank = _G.RBXfunRankOf and _G.RBXfunRankOf(data) or "Newcomer"
	GameEvents.UpdateStats:FireClient(p, data.money, data.points, rank, data.dollars)
end

local function syncAttrs(p, data)
	local owned = {}
	for id in pairs(data.ownedLuxury or {}) do table.insert(owned, id) end
	p:SetAttribute("LuxOwned", table.concat(owned, ","))
	p:SetAttribute("LuxChain", data.luxChain)
	p:SetAttribute("LuxCase", data.luxCase)
end

-- the carried case is an equippable Tool (hotbar slot): equipping puts it in the hand, unequipping puts it away
local function caseTool(p)
	local char = p.Character
	local bp = p:FindFirstChildOfClass("Backpack")
	for _, c in ipairs({ char, bp }) do
		if c then for _, t in ipairs(c:GetChildren()) do if t:IsA("Tool") and t:GetAttribute("CaseId") then return t end end end
	end
	return nil
end
local function caseHeld(p)
	local char = p.Character
	if not char then return false end
	for _, t in ipairs(char:GetChildren()) do if t:IsA("Tool") and t:GetAttribute("CaseId") then return true end end
	return false
end
local function syncCaseTool(p, data)
	local want = (not data.caseDropped) and data.luxCase or nil
	local t = caseTool(p)
	if t and t:GetAttribute("CaseId") ~= want then t:Destroy(); t = nil end
	if want and not t then
		local it = Catalog.byId[want]
		local bp = p:FindFirstChildOfClass("Backpack")
		if it and bp then
			t = Instance.new("Tool")
			t.Name = it.name; t.RequiresHandle = false; t.CanBeDropped = false; t.ToolTip = it.name
			t:SetAttribute("CaseId", want)
			t.Equipped:Connect(function()
				local char = t.Parent
				if char and char:IsA("Model") then pcall(Kit.wear, char, want) end
			end)
			t.Unequipped:Connect(function()
				local char = p.Character
				local cur = char and char:FindFirstChild("Lux_case")
				if cur then cur:Destroy() end
			end)
			t.Parent = bp
		end
	end
end

local dropModels = {}   -- [player] = their case lying on the ground (see the end of this script)
local function dress(p)
	local data = pdata(p)
	local char = p.Character
	if not data or not char then return end
	if data.caseDropped and not dropModels[p] then data.caseDropped = nil end   -- a stale flag from a save
	syncCaseTool(p, data)
	for _, kind in ipairs({ "chain", "case" }) do
		local want = kind == "chain" and data.luxChain or (caseHeld(p) and data.luxCase or nil)
		local cur = char:FindFirstChild("Lux_" .. kind)
		if want and (not cur or cur:GetAttribute("ItemId") ~= want) then
			local ok, err = pcall(Kit.wear, char, want)
			if not ok then warn("[LuxuryService] wear failed: " .. tostring(err)) end
		elseif not want and cur then cur:Destroy() end
	end
end

-- a short, quiet burst of gold glints
local function glint(parent, count)
	if not parent then return end
	local a = Instance.new("Attachment"); a.Parent = parent
	local pe = Instance.new("ParticleEmitter")
	pe.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	pe.Color = ColorSequence.new(Color3.fromRGB(255, 226, 160), Color3.fromRGB(214, 166, 80))
	pe.LightEmission = 0.6; pe.LightInfluence = 0.4
	pe.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.18), NumberSequenceKeypoint.new(1, 0) })
	pe.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(1, 1) })
	pe.Lifetime = NumberRange.new(0.5, 0.9); pe.Speed = NumberRange.new(1.2, 2.6); pe.SpreadAngle = Vector2.new(180, 180)
	pe.Drag = 3; pe.Rate = 0; pe.Parent = a
	pe:Emit(count or 18)
	game:GetService("Debris"):AddItem(a, 1.5)
end

local function state(p, data)
	local owned = {}
	for id in pairs(data.ownedLuxury or {}) do owned[id] = true end
	return { ok = true, owned = owned, chain = data.luxChain, case = data.luxCase, dollars = data.dollars or 0 }
end

Action.OnServerInvoke = function(p, action, id)
	local data = pdata(p)
	if not data then return { ok = false, err = "Loading" } end
	data.ownedLuxury = type(data.ownedLuxury) == "table" and data.ownedLuxury or {}
	if action == "state" then return state(p, data) end
	local it = Catalog.byId[id]
	if not it then return { ok = false, err = "Unknown item" } end
	local slot = it.kind == "chain" and "luxChain" or "luxCase"
	local char = p.Character
	local limb = char and char:FindFirstChild(it.kind == "chain" and "Torso" or "Right Arm")
	if action == "buy" then
		if data.ownedLuxury[id] then return { ok = false, err = "You already own this" } end
		if (data.dollars or 0) < it.price then return { ok = false, err = "Not enough cash" } end
		data.dollars -= it.price
		data.ownedLuxury[id] = true
		data[slot] = id
		pushStats(p, data)
		notify(p, "Bought: " .. it.name)
		local shop = workspace:FindFirstChild("World") and workspace.World:FindFirstChild("Aureum")
		local display = shop and shop:FindFirstChild("Display_" .. id, true)
		local at = display and display:FindFirstChildWhichIsA("BasePart") or limb
		glint(at, 26)
		pcall(function() SoundBank.play("casino", "glint", at, 0.55) end)
	elseif action == "toggle" then
		if not data.ownedLuxury[id] then return { ok = false, err = "You don't own this yet" } end
		-- (not `x and nil or id`: that always yields id, so TAKE OFF / LEAVE AT HOME put the piece straight back on)
		if data[slot] == id then data[slot] = nil else data[slot] = id end
	else
		return { ok = false, err = "Unknown action" }
	end
	syncAttrs(p, data)
	dress(p)
	if data[slot] == id then glint(limb, 12) end
	return state(p, data)
end

-- shop prompts open the catalogue (on that piece, or at the top for the counter)
local hooked = {}   -- strong keys: a weak table drops Instance keys and the prompt gets bound twice
local function hook(prompt)
	if hooked[prompt] or not prompt:IsA("ProximityPrompt") then return end
	hooked[prompt] = true
	prompt.Triggered:Connect(function(player) OpenEv:FireClient(player, prompt:GetAttribute("ItemId"), "shop") end)
end
for _, p in ipairs(CollectionService:GetTagged("LuxPrompt")) do hook(p) end
CollectionService:GetInstanceAddedSignal("LuxPrompt"):Connect(hook)
-- Greys' mirror (tag "LuxWardrobe"): put on / take off the chains and cases you own
local function hookWardrobe(prompt)
	if hooked[prompt] or not prompt:IsA("ProximityPrompt") then return end
	hooked[prompt] = true
	prompt.Triggered:Connect(function(player) OpenEv:FireClient(player, nil, "wardrobe") end)
end
for _, p in ipairs(CollectionService:GetTagged("LuxWardrobe")) do hookWardrobe(p) end
CollectionService:GetInstanceAddedSignal("LuxWardrobe"):Connect(hookWardrobe)

local function onCharacter(p, char)
	char:WaitForChild("Right Arm", 10)
	p:WaitForChild("Backpack", 10)
	task.wait(1.5)          -- let appearance / clothing land first
	local data = pdata(p)
	if data then syncAttrs(p, data) end
	dress(p)
end
local function onPlayer(p)
	p.CharacterAdded:Connect(function(char) onCharacter(p, char) end)
	if p.Character then task.spawn(onCharacter, p, p.Character) end
	task.spawn(function()
		for _ = 1, 20 do
			local data = pdata(p)
			if data then syncAttrs(p, data); dress(p); return end
			task.wait(1)
		end
	end)
end
Players.PlayerAdded:Connect(onPlayer)
for _, p in ipairs(Players:GetPlayers()) do onPlayer(p) end

-- the case is tucked away while the right hand is busy (gun, phone, nozzle) or while seated
task.spawn(function()
	while true do
		task.wait(0.25)
		for _, p in ipairs(Players:GetPlayers()) do
			local char = p.Character
			local case = char and char:FindFirstChild("Lux_case")
			if case then
				local hum = char:FindFirstChildOfClass("Humanoid")
				local other = false
				for _, t in ipairs(char:GetChildren()) do if t:IsA("Tool") and not t:GetAttribute("CaseId") then other = true end end
				local busy = other or char:GetAttribute("PhoneOut") == true
					or char:GetAttribute("CarryingNozzle") == true or (hum and hum.SeatPart ~= nil)
				for _, part in ipairs(case:GetChildren()) do
					if part:IsA("BasePart") then
						local base = part:GetAttribute("BaseT") or part.Transparency
						part:SetAttribute("BaseT", base)
						part.Transparency = busy and 1 or base
					end
				end
			end
		end
	end
end)
-- ===================================================================== cash in the briefcase
-- Hold your case and click: it opens in front of you (everyone sees the notes inside when there's money in it) and a
-- small card lets you put cash in or take it out. The cash belongs to you (data.caseCash), counts toward your net worth,
-- and stays in the case whichever case you carry; capacity depends on the case.
local CAPACITY = { case_leather = 250000, case_alu = 1000000, case_vault = 5000000 }
local CaseCash = GameEvents:FindFirstChild("CaseCash") or Instance.new("RemoteFunction")
CaseCash.Name = "CaseCash"; CaseCash.Parent = GameEvents
local openCase = {}   -- [player] = model

local function capOf(data) return CAPACITY[data.luxCase or ""] or 0 end
local function caseState(p, data)
	return { ok = true, cash = math.floor(data.caseCash or 0), cap = capOf(data), dollars = math.floor(data.dollars or 0),
		name = data.luxCase and Catalog.byId[data.luxCase] and Catalog.byId[data.luxCase].name or "", open = openCase[p] ~= nil }
end
local function closeCase(p)
	local m = openCase[p]
	if m then m:Destroy() end
	openCase[p] = nil
	local data = pdata(p)
	if data and p.Character and caseHeld(p) then dress(p) end
end
local function showOpen(p, data)
	local char = p.Character
	local torso = char and char:FindFirstChild("Torso")
	local tpl = SS:FindFirstChild("ThumbAssets") and SS.ThumbAssets:FindFirstChild("CashCase")
	if not torso or not tpl then return end
	if openCase[p] then openCase[p]:Destroy() end
	local held = char:FindFirstChild("Lux_case"); if held then held:Destroy() end
	local m = tpl:Clone()
	m.Name = "Lux_caseOpen"
	m:ScaleTo(0.46)
	local full = (data.caseCash or 0) > 0
	for _, p2 in ipairs(m:GetDescendants()) do
		if p2:IsA("BasePart") then
			p2.Anchored = false; p2.CanCollide = false; p2.CanQuery = false; p2.CanTouch = false; p2.Massless = true
			if p2.Name == "Note" or p2.Name == "Paper" or p2.Name == "Band" then p2.Transparency = full and 0 or 1 end
		end
	end
	-- held open in front of the chest, the money facing out
	m:PivotTo(torso.CFrame * CFrame.new(0, 0.1, -1.6) * CFrame.Angles(math.rad(-55), math.rad(180), 0))
	local root = m.PrimaryPart or m:FindFirstChildWhichIsA("BasePart")
	for _, p2 in ipairs(m:GetDescendants()) do
		if p2:IsA("BasePart") then
			local w = Instance.new("WeldConstraint"); w.Part0 = torso; w.Part1 = p2; w.Parent = p2
		end
	end
	m.Parent = char
	openCase[p] = m
	glint(root, 10)
end

CaseCash.OnServerInvoke = function(p, action, amount)
	local data = pdata(p)
	if not data then return { ok = false, err = "Loading" } end
	data.caseCash = data.caseCash or 0
	if action == "state" then return caseState(p, data) end
	if not data.luxCase or not caseHeld(p) then return { ok = false, err = "Hold your case first" } end
	if action == "open" then
		if amount then showOpen(p, data) else closeCase(p) end
		return caseState(p, data)
	end
	amount = math.floor(tonumber(amount) or 0)
	if amount <= 0 then return { ok = false, err = "Enter an amount" } end
	if action == "put" then
		local room = capOf(data) - data.caseCash
		local n = math.min(amount, math.floor(data.dollars or 0), room)
		if n <= 0 then return { ok = false, err = room <= 0 and "The case is full" or "Not enough cash" } end
		data.dollars -= n; data.caseCash += n
	elseif action == "take" then
		local n = math.min(amount, data.caseCash)
		if n <= 0 then return { ok = false, err = "The case is empty" } end
		data.caseCash -= n; data.dollars += n
	else
		return { ok = false, err = "Unknown action" }
	end
	p:SetAttribute("CaseCash", data.caseCash)
	pushStats(p, data)
	pcall(function() SoundBank.play("casino", "chip_stack", p.Character and p.Character:FindFirstChild("Torso"), 0.5) end)
	if openCase[p] then showOpen(p, data) end
	return caseState(p, data)
end
-- putting the case away (or dying, leaving) closes it
Players.PlayerRemoving:Connect(function(p) openCase[p] = nil end)
task.spawn(function()
	while true do
		task.wait(0.3)
		for p, m in pairs(openCase) do
			if not m.Parent or not p.Character or not caseHeld(p) then
				if m.Parent then m:Destroy() end
				openCase[p] = nil
			end
		end
	end
end)

-- ===================================================================== dropping the case (Backspace; WeaponService lays it on the ground)
-- While a case lies on the ground it still belongs to its owner (data.luxCase / caseCash stay put; data.caseDropped flags it),
-- so a crash, a leave or a timeout never destroys money: it only changes hands when someone picks the case up.
local function moneyText(n)
	local s = tostring(math.floor(n)):reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", "")
	return "$" .. s
end
local function giveCase(p, id, cash)
	local data = pdata(p); if not data then return false, 0 end
	data.ownedLuxury = data.ownedLuxury or {}
	data.ownedLuxury[id] = true
	local total = (data.caseCash or 0) + cash
	data.luxCase = id; data.caseDropped = nil
	data.caseCash = math.min(total, capOf(data))
	local spill = total - data.caseCash
	if spill > 0 then data.dollars = (data.dollars or 0) + spill end
	p:SetAttribute("CaseCash", data.caseCash)
	syncAttrs(p, data); dress(p); pushStats(p, data)
	return true, spill
end
_G.RBXLuxCase = {
	held = function(p) local data = pdata(p); return data ~= nil and data.luxCase ~= nil and not data.caseDropped and caseHeld(p) end,
	drop = function(p)
		local data = pdata(p)
		if not data or not data.luxCase or data.caseDropped or not caseHeld(p) then return nil end
		local char = p.Character
		local held = char and char:FindFirstChild("Lux_case")
		local visual = held and held:Clone()
		if not visual then return nil end
		closeCase(p)
		dropModels[p] = true
		data.caseDropped = true
		local t = caseTool(p); if t then t:Destroy() end
		local cur = char:FindFirstChild("Lux_case"); if cur then cur:Destroy() end
		local it = Catalog.byId[data.luxCase]
		return visual, it and it.name or "Briefcase"
	end,
	placed = function(p, model) dropModels[p] = model end,
	pickup = function(taker, owner)
		local od = pdata(owner)
		if not od or not od.caseDropped or not od.luxCase then return false end
		local id, cash = od.luxCase, math.floor(od.caseCash or 0)
		local it = Catalog.byId[id]
		local name = it and it.name or "case"
		dropModels[owner] = nil
		if taker == owner then
			od.caseDropped = nil; dress(owner)
			notify(owner, "Picked up your " .. name .. ".")
			return true
		end
		if not pdata(taker) then dropModels[owner] = true; return false end
		od.ownedLuxury[id] = nil; od.luxCase = nil; od.caseCash = 0; od.caseDropped = nil
		owner:SetAttribute("CaseCash", 0)
		syncAttrs(owner, od); dress(owner); pushStats(owner, od)
		local _, spill = giveCase(taker, id, cash)
		notify(taker, "Picked up a " .. name .. (cash > 0 and (" with " .. moneyText(cash) .. " inside") or "")
			.. ((spill or 0) > 0 and (". " .. moneyText(spill) .. " didn't fit and went to your wallet") or "") .. ".")
		if owner.Parent then notify(owner, "Someone took your " .. name .. ".") end
		return true
	end,
	restore = function(owner)
		dropModels[owner] = nil
		local od = pdata(owner)
		if od and od.caseDropped then od.caseDropped = nil; dress(owner); notify(owner, "Your case was returned to you.") end
	end,
}
Players.PlayerRemoving:Connect(function(p)
	-- the owner leaves: the case goes with them (it is still theirs in the save)
	local m = dropModels[p]; dropModels[p] = nil
	if typeof(m) == "Instance" and m.Parent then m:Destroy() end
	local data = pdata(p); if data then data.caseDropped = nil end
end)

print("[LuxuryService] ready")
