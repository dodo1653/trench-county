-- One-time cleanup (2026-10-17): removes the M4A1 + bandages that were granted to the owner's profile
-- during combat-system testing. Runs once per profile (flag), only for the owner. Safe to delete afterwards.
local Players = game:GetService("Players")
local OWNER = 469755235
local function fix(p)
	if p.UserId ~= OWNER then return end
	for _ = 1, 30 do
		local data = _G.BloxfunPlayerData and _G.BloxfunPlayerData[p.UserId]
		if data then
			if not data.testRevert20261017 then
				if data.ownedWeapons then data.ownedWeapons.m4a1 = nil end
				if data.consumables then data.consumables.bandage = nil end
				data.testRevert20261017 = true
				for _, c in ipairs({ p:FindFirstChildOfClass("Backpack"), p.Character }) do
					if c then for _, t in ipairs(c:GetChildren()) do if t.Name == "M4A1" or t.Name == "Bandage" then t:Destroy() end end end
				end
				print("[OneTimeTestRevert] removed test grants")
			end
			return
		end
		task.wait(1)
	end
end
Players.PlayerAdded:Connect(fix)
for _, p in ipairs(Players:GetPlayers()) do task.spawn(fix, p) end
