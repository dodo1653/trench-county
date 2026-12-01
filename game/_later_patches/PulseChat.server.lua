-- PulseChat (2026-10-20, user): a public chat inside the Pulse terminal, "on chain": everyone at a terminal, in every
-- server, reads the same room. Text goes through Roblox's filter for public broadcast (TextService) and respects the
-- player's chat permission; one message every 1.5 s, 200 characters at most. Messages reach other servers over
-- MessagingService (topic PulseChat); each server keeps the last 80 for anyone who opens the chat later.
-- Remotes: GameEvents.PulseChat (client -> server: text; server -> clients: message) and GameEvents.PulseChatHistory.
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local TextService = game:GetService("TextService")
local TextChatService = game:GetService("TextChatService")
local MessagingService = game:GetService("MessagingService")
local HttpService = game:GetService("HttpService")

local events = RS:WaitForChild("GameEvents")
local function remote(class, name)
	local r = events:FindFirstChild(name)
	if not r then r = Instance.new(class); r.Name = name; r.Parent = events end
	return r
end
local Chat = remote("RemoteEvent", "PulseChat")
local History = remote("RemoteFunction", "PulseChatHistory")

local TOPIC = "PulseChat"
local KEEP, MAX_LEN, GAP = 80, 200, 1.5
local log = {}
local seen = {}
local last = {}

local function push(msg)
	if seen[msg.id] then return end
	seen[msg.id] = true
	table.insert(log, msg)
	while #log > KEEP do
		local old = table.remove(log, 1)
		seen[old.id] = nil
	end
	Chat:FireAllClients(msg)
end

local function canChat(plr)
	local ok, allowed = pcall(function() return TextChatService:CanUserChatAsync(plr.UserId) end)
	return not ok or allowed ~= false
end

Chat.OnServerEvent:Connect(function(plr, text)
	if type(text) ~= "string" then return end
	text = text:gsub("[%c]", " "):gsub("^%s+", ""):gsub("%s+$", "")
	if #text == 0 then return end
	if utf8.len(text) == nil then return end
	if utf8.len(text) > MAX_LEN then text = text:sub(1, utf8.offset(text, MAX_LEN + 1) - 1) end
	local now = os.clock()
	if last[plr] and now - last[plr] < GAP then return end
	last[plr] = now
	if not canChat(plr) then
		Chat:FireClient(plr, { id = "sys" .. now, system = true, text = "Chat is turned off for your account.", t = os.time() })
		return
	end
	local ok, filtered = pcall(function()
		local res = TextService:FilterStringAsync(text, plr.UserId, Enum.TextFilterContext.PublicChat)
		return res:GetNonChatStringForBroadcastAsync()
	end)
	if not ok or type(filtered) ~= "string" or filtered == "" then return end
	local msg = {
		id = HttpService:GenerateGUID(false),
		uid = plr.UserId, name = plr.Name, display = plr.DisplayName,
		text = filtered, t = os.time(), job = game.JobId,
	}
	push(msg)
	task.spawn(function()
		pcall(function() MessagingService:PublishAsync(TOPIC, msg) end)
	end)
end)

History.OnServerInvoke = function()
	return log
end

task.spawn(function()
	pcall(function()
		MessagingService:SubscribeAsync(TOPIC, function(packet)
			local msg = packet and packet.Data
			if type(msg) ~= "table" or type(msg.id) ~= "string" or type(msg.text) ~= "string" then return end
			if msg.job == game.JobId then return end
			push(msg)
		end)
	end)
end)

Players.PlayerRemoving:Connect(function(p) last[p] = nil end)
print("[PulseChat] ready")
