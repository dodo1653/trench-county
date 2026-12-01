-- SoundPreload (StarterPlayerScripts, 2026-10-19): loads the synthesized sound sheets at join, so one-shots the server
-- plays (glass shattering, bullet impacts, car damage) are heard the first time instead of arriving after they ended.
local ContentProvider = game:GetService("ContentProvider")
local Bank = require(game:GetService("ReplicatedStorage"):WaitForChild("SoundBank"))
local list = {}
for _, sheet in ipairs({ "damage", "guns", "world", "carfx2", "glass" }) do
	local id = Bank.ids[sheet]
	if id then
		local s = Instance.new("Sound")
		s.SoundId = id
		table.insert(list, s)
	end
end
task.spawn(function() pcall(function() ContentProvider:PreloadAsync(list) end) end)
