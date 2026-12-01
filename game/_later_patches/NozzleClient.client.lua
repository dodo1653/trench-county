-- NozzleClient: arm pose while a player carries a fuel nozzle (character attribute "CarryingNozzle").
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
RunService.Stepped:Connect(function()
	for _, plr in ipairs(Players:GetPlayers()) do
		local char = plr.Character
		if char and char:GetAttribute("CarryingNozzle") then
			local torso = char:FindFirstChild("Torso")
			local rs = torso and torso:FindFirstChild("Right Shoulder")
			if rs then rs.Transform = CFrame.Angles(0, 0, math.rad(70)) end
		end
	end
end)

-- fuel cap prompts: only the player carrying a nozzle sees them (E "Insert nozzle" with the amount picked on the fuel
-- menu; the old R / T prompts stay off); while their nozzle is in the car, E is "Stop" with the running total.
do
	local Players = game:GetService("Players")
	local CS = game:GetService("CollectionService")
	local RunService = game:GetService("RunService")
	local me = Players.LocalPlayer
	local acc = 0
	local function set(pr, enabled, action, object)
		if pr.Enabled ~= enabled then pr.Enabled = enabled end
		if action and pr.ActionText ~= action then pr.ActionText = action end
		if object and pr.ObjectText ~= object then pr.ObjectText = object end
	end
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc < 0.15 then return end
		acc = 0
		local carrying = me.Character and me.Character:GetAttribute("CarryingNozzle") == true
		for _, cap in ipairs(CS:GetTagged("FuelCap")) do
			local full, p10, p5 = cap:FindFirstChild("FuelCapPrompt"), cap:FindFirstChild("FuelCapPrompt10"), cap:FindFirstChild("FuelCapPrompt5")
			if full then
				local car = cap:FindFirstAncestorOfClass("Model")
				local mine = cap:GetAttribute("NozzleUser") == me.UserId
				local price = cap:GetAttribute("Price") or 3.49
				local tank = car and car:GetAttribute("TankGallons") or 18
				local need = math.max(0, (1 - (car and car:GetAttribute("Fuel") or 0)) * tank)
				if mine then
					local filling = car and car:GetAttribute("FuelState") == "filling"
					set(full, false, filling and "Stop" or "Remove nozzle",
						string.format("%.1f gal  $%.2f", car and car:GetAttribute("FuelGallons") or 0, car and car:GetAttribute("FuelSale") or 0))
					if p10 then set(p10, false) end
					if p5 then set(p5, false) end
				elseif carrying then
					-- one prompt: the amount was picked on the fuel menu (FuelMenu keeps it in the FuelChoice attribute)
					local pick = tonumber(me:GetAttribute("FuelChoice"))
					local g = pick and math.min(pick, need) or need
					set(full, need > 0.05, "Insert nozzle", string.format("%s  %.1f gal  $%.2f", pick and (pick .. " gal") or "Fill up", g, g * price))
					if p10 then set(p10, false) end
					if p5 then set(p5, false) end
				else
					set(full, false); if p10 then set(p10, false) end; if p5 then set(p5, false) end
				end
			end
		end
	end)
end
