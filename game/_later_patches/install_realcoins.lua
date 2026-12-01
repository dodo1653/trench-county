-- Studio (Edit mode) installer for the live pump.fun feed (2026-10-22). Run through MCP execute_luau with REALCOINS_SRC
-- replaced by the contents of RealCoins.server.lua and RELAY_URL by the relay's public URL.
-- Patches ServerScriptService.Server (each anchor once; reports any it can't find) and creates ServerScriptService.RealCoins.
local SES = game:GetService("ScriptEditorService")
local server = game.ServerScriptService.Server
local src = server.Source
local report = {}
local function patch(name, old, new, all)
	local i = src:find(old, 1, true)
	if not i then table.insert(report, "MISSING " .. name); return end
	if src:find(new, 1, true) then table.insert(report, "already " .. name); return end
	repeat
		src = src:sub(1, i - 1) .. new .. src:sub(i + #old)
		i = all and src:find(old, i + #new, true) or nil
	until not i
	table.insert(report, "ok " .. name)
end
patch("persist", "    local t = tokens[symbol]\n    if not t then return end\n    local payload = serializeToken(t)",
	"    local t = tokens[symbol]\n    if not t or t.real then return end   -- live pump.fun coins (RealCoins) are never saved\n    local payload = serializeToken(t)")
patch("export", "_G.RBXRolUsd = function() return rolUsdPrice end\n",
	"_G.RBXRolUsd = function() return rolUsdPrice end\n-- ServerScriptService.RealCoins (live pump.fun launches) works on the same market through this (2026-10-22)\n_G.RBXMarketApi = { tokens = tokens, newToken = newToken, tokenPrice = tokenPrice, tokenSnapshot = tokenSnapshot, recordPriceTick = recordPriceTick, recordCandlePoint = recordCandlePoint, knownTokenSymbols = knownTokenSymbols, playerData = playerData, candleHistory = CANDLE_HISTORY, candle1mHistory = CANDLE_1M_HISTORY }\n")
patch("frontrun", "        if BotHooks.frontRun then", "        if BotHooks.frontRun and not token.real then")
patch("graduate", 'if token.phase == "curve" and BondingCurve.canGraduate(token.realSol) then',
	'if token.phase == "curve" and not token.real and BondingCurve.canGraduate(token.realSol) then', true)
patch("bots1", "        if (now - t.launchedAt) > SNIPER_WINDOW then", "        if not t.real and (now - t.launchedAt) > SNIPER_WINDOW then")
patch("bots2", "            if now - (t.launchedAt or 0) > SNIPER_WINDOW then", "            if not t.real and now - (t.launchedAt or 0) > SNIPER_WINDOW then")
patch("snapshot", "        recentTrades = token.recentTrades or {},\n    }\nend\n\nlocal function fullMarketSnapshot",
	"        recentTrades = token.recentTrades or {},\n        live = token.real ~= nil,   -- a live pump.fun coin (RealCoins)\n    }\nend\n\nlocal function fullMarketSnapshot")
SES:UpdateSourceAsync(server, function() return src end)

local rc = game.ServerScriptService:FindFirstChild("RealCoins") or Instance.new("Script")
rc.Name = "RealCoins"
rc.Parent = game.ServerScriptService
SES:UpdateSourceAsync(rc, function() return [==[REALCOINS_SRC]==] end)
rc:SetAttribute("RelayUrl", "RELAY_URL")
if rc:GetAttribute("RealNames") == nil then rc:SetAttribute("RealNames", true) end
if rc:GetAttribute("MaxCoins") == nil then rc:SetAttribute("MaxCoins", 36) end
return table.concat(report, "\n")
