-- CursorWhenUI (StarterPlayerScripts, 2026-10-19): while any pop-up card is open, the mouse is free so its x and buttons
-- can be clicked. The gun shoulder-lock (CombatClient, also with the briefcase in hand), Ctrl lock and the cockpit
-- camera all lock the cursor to the centre every frame; this runs after them (last render step) and wins while a card
-- is up. Mouse look reads GetMouseDelta, which is zero while the cursor is free, so the view doesn't swing as you aim.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local player = Players.LocalPlayer
local pg = player:WaitForChild("PlayerGui")

local function open(name)
	local g = pg:FindFirstChild(name)
	return g and g:IsA("ScreenGui") and g.Enabled and g or nil
end
local function child(g, name)
	local c = g and g:FindFirstChild(name)
	return c and c:IsA("GuiObject") and c.Visible
end
local CHECKS = {
	function() return open("CaseCash") end,
	function() return open("HalloranGarage") end,
	function() return open("CarDealershipUI") end,
	function() return open("LibertyArms") end,
	function() return open("Aureum") end,
	function() return open("GreysPurchase") end,
	function() return open("BloxBank") end,
	function() return open("PulseTerminal") end,
	function() return open("CasinoBetBar") end,
	function() return open("TownMap") end,
	function() return child(open("BloxHud"), "ConvertModal") end,
	function() return child(open("CombatHud"), "DropCash") end,
	function()   -- the casino's game panel (the chips plaque is small and stays up inside)
		local g = open("Casino")
		if not g then return false end
		for _, f in ipairs(g:GetChildren()) do
			if f:IsA("Frame") and f.Visible and f.AbsoluteSize.X > 400 then return true end
		end
		return false
	end,
	function()
		local g = open("FuelMenu")
		local h = g and g:FindFirstChildOfClass("Frame")
		return h and h.Visible
	end,
	function() local g = pg:FindFirstChild("CellPhone"); return g and g:GetAttribute("Open") == true end,
}
local function anyOpen()
	for _, f in ipairs(CHECKS) do
		local ok, res = pcall(f)
		if ok and res then return true end
	end
	return false
end

local freed = false
RunService:BindToRenderStep("TCFreeCursorForUI", Enum.RenderPriority.Last.Value + 50, function()
	-- only undo a centre lock (guns / Ctrl lock / cockpit). Holding right-click to turn the camera uses
	-- LockCurrentPosition: that is left alone, so the camera still turns with a panel open (user, 2026-10-19)
	if anyOpen() and UIS.MouseBehavior == Enum.MouseBehavior.LockCenter and not UIS:IsMouseButtonPressed(Enum.UserInputType.MouseButton2) then
		UIS.MouseBehavior = Enum.MouseBehavior.Default
		UIS.MouseIconEnabled = true
		freed = true
	elseif freed then
		freed = false   -- hand the cursor back; the gun / Ctrl lock / cockpit scripts relock it next frame if they want it
	end
end)
