-- RobuxShop (ServerScriptService, 2026-10-21): grants the Robux packs in ReplicatedStorage.RobuxPacks.
-- ROL packs add ROL; cash packs add the pack's ROL worth in $ at the live ROL price (Server's _G.RBXRolUsd).
-- Receipts are idempotent: each PurchaseId is kept in data.receipts (last 60) and the profile is saved before
-- Roblox is told the purchase was granted; if the player's data isn't loaded or the save fails, the credit is
-- undone and Roblox retries later (NotProcessedYet). The game's only ProcessReceipt.
local Players = game:GetService("Players")
local MPS = game:GetService("MarketplaceService")
local RS = game:GetService("ReplicatedStorage")
local Packs = require(RS:WaitForChild("RobuxPacks"))
local GE = RS:WaitForChild("GameEvents")

local result = GE:FindFirstChild("StoreResult") or Instance.new("RemoteEvent")
result.Name = "StoreResult"
result.Parent = GE

local NOT_YET = Enum.ProductPurchaseDecision.NotProcessedYet
local GRANTED = Enum.ProductPurchaseDecision.PurchaseGranted

MPS.ProcessReceipt = function(info)
	local pack, kind = Packs.find(info.ProductId)
	if not pack then
		warn("[RobuxShop] unknown product " .. tostring(info.ProductId))
		return NOT_YET
	end
	local plr = Players:GetPlayerByUserId(info.PlayerId)
	local all = _G.BloxfunPlayerData
	local data = all and all[info.PlayerId]
	if not plr or not data or data._loadFailed or not _G.RBXSavePlayer then return NOT_YET end

	data.receipts = data.receipts or {}
	data.receiptOrder = data.receiptOrder or {}
	if data.receipts[info.PurchaseId] then return GRANTED end

	local rate = (_G.RBXRolUsd and _G.RBXRolUsd()) or 110
	local gotRol, gotUsd = 0, 0
	if kind == "rol" then
		gotRol = pack.rol
		data.money = (data.money or 0) + gotRol
	else
		gotUsd = math.floor(pack.rol * rate + 0.5)
		data.dollars = (data.dollars or 0) + gotUsd
	end
	data.receipts[info.PurchaseId] = os.time()
	table.insert(data.receiptOrder, info.PurchaseId)
	while #data.receiptOrder > 60 do data.receipts[table.remove(data.receiptOrder, 1)] = nil end
	data.robuxSpent = (data.robuxSpent or 0) + (info.CurrencySpent or pack.robux)

	local ok, saved = pcall(_G.RBXSavePlayer, info.PlayerId)
	if not ok or saved ~= true then
		-- undo, Roblox will call again
		data.money = (data.money or 0) - gotRol
		data.dollars = (data.dollars or 0) - gotUsd
		data.receipts[info.PurchaseId] = nil
		table.remove(data.receiptOrder)
		data.robuxSpent = (data.robuxSpent or 0) - (info.CurrencySpent or pack.robux)
		return NOT_YET
	end

	pcall(function()
		GE.UpdateStats:FireClient(plr, data.money, data.points, _G.RBXfunRankOf and _G.RBXfunRankOf(data) or "", data.dollars)
	end)
	result:FireClient(plr, kind, gotRol, gotUsd)
	return GRANTED
end

-- Game Passes (one purchase per player): each grants its pack once, recorded in data.passesGranted[passId].
-- Granted on the in-game purchase and on every join (a pass bought on the game's store page outside the game, or a
-- grant that failed to save, is picked up then).
local function grantPass(plr, passId)
	local pack, kind = Packs.findPass(passId)
	if not pack then return end
	local all = _G.BloxfunPlayerData
	local data = all and all[plr.UserId]
	if not data or data._loadFailed or not _G.RBXSavePlayer then return false end
	data.passesGranted = data.passesGranted or {}
	local key = tostring(passId)
	if data.passesGranted[key] then return true end
	local rate = (_G.RBXRolUsd and _G.RBXRolUsd()) or 110
	local gotRol, gotUsd = 0, 0
	if kind == "rol" then gotRol = pack.rol; data.money = (data.money or 0) + gotRol
	else gotUsd = math.floor(pack.rol * rate + 0.5); data.dollars = (data.dollars or 0) + gotUsd end
	data.passesGranted[key] = os.time()
	local ok, saved = pcall(_G.RBXSavePlayer, plr.UserId)
	if not ok or saved ~= true then
		data.money = (data.money or 0) - gotRol
		data.dollars = (data.dollars or 0) - gotUsd
		data.passesGranted[key] = nil
		return false
	end
	pcall(function()
		GE.UpdateStats:FireClient(plr, data.money, data.points, _G.RBXfunRankOf and _G.RBXfunRankOf(data) or "", data.dollars)
	end)
	result:FireClient(plr, kind, gotRol, gotUsd)
	return true
end

MPS.PromptGamePassPurchaseFinished:Connect(function(plr, passId, purchased)
	if not purchased then return end
	for _ = 1, 10 do   -- the profile may still be saving / loading: retry a few times
		if grantPass(plr, passId) ~= false then return end
		task.wait(3)
	end
end)

local function checkOwned(plr)
	-- wait for the profile, then grant any owned pass not yet granted
	for _ = 1, 30 do
		local all = _G.BloxfunPlayerData
		if all and all[plr.UserId] then break end
		task.wait(1)
	end
	for _, list in ipairs({ Packs.ROL, Packs.CASH }) do
		for _, p in ipairs(list) do
			if (p.pass or 0) ~= 0 and plr.Parent then
				local ok, owns = pcall(function() return MPS:UserOwnsGamePassAsync(plr.UserId, p.pass) end)
				if ok and owns then grantPass(plr, p.pass) end
			end
		end
	end
end
Players.PlayerAdded:Connect(function(plr) task.spawn(checkOwned, plr) end)
for _, plr in ipairs(Players:GetPlayers()) do task.spawn(checkOwned, plr) end

print("[RobuxShop] ready")
