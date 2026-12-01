-- BuildScripts.CasinoTables (2026-10-21, user: more casino games, played physically at real tables, minimal UI):
-- sets up MONARCH's new games in the existing hall.
--   * Baccarat: Roulette_1's table (the hall had two roulettes) keeps its wood, leather and felt; the wheel and the
--     number layout are hidden and a printed baccarat felt (PLAYER / BANKER / TIE) goes on top. Model renamed Baccarat_1.
--   * Sic Bo: a copy of that table turned to face the hall by the slot wall, with a glass dome and three dice on it.
--   * Red or Black: played at the bar; a shoe and a card spot on the bar top in front of the middle stools.
--   * Crash: a big screen on the west wall; everyone in the casino can bet on the running multiplier.
-- Server: ServerScriptService.CasinoTables. Client: StarterPlayerScripts.CasinoTablesClient.
-- Run: require(game.ServerStorage.BuildScripts.CasinoTables:Clone())()
return function()
	local CS = game:GetService("CollectionService")
	local M = workspace.World.Monarch
	local G = M.Games
	local old = M:FindFirstChild("NewGames"); if old then old:Destroy() end
	local folder = Instance.new("Folder"); folder.Name = "NewGames"; folder.Parent = M
	local felt = Color3.fromRGB(22, 70, 48)
	local function feltGui(part, draw)
		local g = Instance.new("SurfaceGui"); g.Face = Enum.NormalId.Top; g.PixelsPerStud = 60; g.LightInfluence = 1
		g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud; g.Parent = part
		draw(g)
		return g
	end
	local function ink(parent, text, pos, size, rot)
		local l = Instance.new("TextLabel"); l.BackgroundTransparency = 1; l.Text = text; l.TextScaled = true
		l.FontFace = Font.new("rbxasset://fonts/families/Merriweather.json", Enum.FontWeight.Bold); l.TextColor3 = Color3.fromRGB(232, 214, 160)
		l.AnchorPoint = Vector2.new(0.5, 0.5); l.Position = pos; l.Size = size; l.Rotation = rot or 0; l.Parent = parent
		return l
	end
	local function ring(parent, pos, size)
		local f = Instance.new("Frame"); f.BackgroundTransparency = 1; f.AnchorPoint = Vector2.new(0.5, 0.5); f.Position = pos; f.Size = size; f.Parent = parent
		local s = Instance.new("UIStroke"); s.Color = Color3.fromRGB(232, 214, 160); s.Thickness = 3; s.Parent = f
		local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, 14); c.Parent = f
		return f
	end
	local function overlay(model, name, draw)
		local rf = model:FindFirstChild("RouFelt") or model:FindFirstChild("BaccFelt")
		local top = Instance.new("Part"); top.Name = name; top.Anchored = true; top.CanCollide = false; top.CanQuery = false; top.CanTouch = false
		-- turned a quarter so the lettering reads upright from the stools
		top.Size = Vector3.new(rf.Size.Z - 0.2, 0.02, rf.Size.X - 0.2); top.CFrame = rf.CFrame * CFrame.new(0, rf.Size.Y / 2 + 0.012, 0) * CFrame.Angles(0, math.rad(90), 0)
		top.Color = felt; top.Material = Enum.Material.Fabric; top.Parent = model
		feltGui(top, draw)
		return top
	end

	-- ---------------------------------------------------------------- Baccarat (was Roulette_1)
	local rou = G:FindFirstChild("Roulette_1") or G:FindFirstChild("Baccarat_1")
	local proto = rou:Clone()   -- for the Sic Bo table, taken before the roulette bits are put away
	rou.Name = "Baccarat_1"; rou:SetAttribute("Game", "baccarat")
	for _, n in ipairs({ "Rotor", "RouBowl", "Layout" }) do
		local p = rou:FindFirstChild(n)
		if p then
			local list = p:GetDescendants(); table.insert(list, p)
			for _, d in ipairs(list) do
				if d:IsA("BasePart") then d.Transparency = 1; d.CanCollide = false; d.CanQuery = false end
				if d:IsA("SurfaceGui") then d.Enabled = false elseif d:IsA("Decal") or d:IsA("Texture") then d.Transparency = 1 end
			end
		end
	end
	local old1 = rou:FindFirstChild("BaccLayout"); if old1 then old1:Destroy() end
	overlay(rou, "BaccLayout", function(g)
		ink(g, "BANKER", UDim2.fromScale(0.5, 0.36), UDim2.fromScale(0.3, 0.14))
		ring(g, UDim2.fromScale(0.5, 0.36), UDim2.fromScale(0.36, 0.2))
		ink(g, "PLAYER", UDim2.fromScale(0.5, 0.64), UDim2.fromScale(0.3, 0.14))
		ring(g, UDim2.fromScale(0.5, 0.64), UDim2.fromScale(0.36, 0.2))
		ink(g, "TIE  8 : 1", UDim2.fromScale(0.5, 0.12), UDim2.fromScale(0.22, 0.09))
		ink(g, "BANKER PAYS 0.95 : 1", UDim2.fromScale(0.18, 0.5), UDim2.fromScale(0.26, 0.06), 0)
	end)
	local pr = rou:FindFirstChild("Prompt")
	local prompt = pr and pr:FindFirstChildOfClass("ProximityPrompt")
	if prompt then
		CS:RemoveTag(prompt, "CasinoGame"); CS:AddTag(prompt, "CasinoTable")
		prompt:SetAttribute("Game", "baccarat"); prompt.ActionText = "Play Baccarat"; prompt.ObjectText = "MONARCH"
	end

	-- ---------------------------------------------------------------- Sic Bo (a copy of that table by the slot wall)
	local sic = proto
	sic.Name = "SicBo_1"; sic:SetAttribute("Game", "sicbo")
	for _, n in ipairs({ "Rotor", "RouBowl", "Layout", "BaccLayout" }) do local p = sic:FindFirstChild(n); if p then p:Destroy() end end
	local rf = sic.RouFelt
	local pivot = rf.CFrame
	local target = CFrame.new(436.5, pivot.Y, 182) * (pivot - pivot.Position) * CFrame.Angles(0, math.rad(90), 0)
	for _, d in ipairs(sic:GetDescendants()) do
		if d:IsA("BasePart") then d.CFrame = target * pivot:ToObjectSpace(d.CFrame) end
	end
	sic.Parent = folder
	overlay(sic, "SicLayout", function(g)
		ink(g, "SMALL  4 - 10", UDim2.fromScale(0.26, 0.62), UDim2.fromScale(0.34, 0.12))
		ring(g, UDim2.fromScale(0.26, 0.62), UDim2.fromScale(0.4, 0.2))
		ink(g, "BIG  11 - 17", UDim2.fromScale(0.74, 0.62), UDim2.fromScale(0.34, 0.12))
		ring(g, UDim2.fromScale(0.74, 0.62), UDim2.fromScale(0.4, 0.2))
		ink(g, "ANY TRIPLE  30 : 1", UDim2.fromScale(0.5, 0.86), UDim2.fromScale(0.36, 0.09))
		ink(g, "SIC BO", UDim2.fromScale(0.2, 0.2), UDim2.fromScale(0.2, 0.11))
	end)
	-- glass dome and three dice
	local top = rf.CFrame * CFrame.new(0, rf.Size.Y / 2, 0)
	local base = Instance.new("Part"); base.Name = "DomeBase"; base.Shape = Enum.PartType.Cylinder; base.Anchored = true
	base.Size = Vector3.new(0.18, 1.7, 1.7); base.CFrame = top * CFrame.new(0, 0.09, 1.05) * CFrame.Angles(0, 0, math.rad(90))   -- far side, between the bet rings
	base.Color = Color3.fromRGB(36, 30, 24); base.Material = Enum.Material.Wood; base.Parent = sic
	local dome = Instance.new("Part"); dome.Name = "Dome"; dome.Shape = Enum.PartType.Ball; dome.Anchored = true; dome.CanCollide = false; dome.CanQuery = false
	dome.Size = Vector3.new(1.6, 1.6, 1.6); dome.CFrame = top * CFrame.new(0, 0.25, 1.05); dome.Material = Enum.Material.SmoothPlastic   -- Glass hides SurfaceGuis behind it (the pips)
	dome.Transparency = 0.82; dome.Color = Color3.fromRGB(200, 214, 220); dome.CastShadow = false; dome.Parent = sic
	for i = 1, 3 do
		local d = Instance.new("Part"); d.Name = "Die" .. i; d.Anchored = true; d.CanCollide = false; d.Size = Vector3.new(0.34, 0.34, 0.34)
		d.CFrame = top * CFrame.new((i - 2) * 0.42, 0.37, 1.05 + ((i == 2) and 0.2 or -0.1)); d.Color = Color3.fromRGB(236, 234, 226)
		d.Material = Enum.Material.SmoothPlastic; d.Parent = sic
	end
	local sp = sic:FindFirstChild("Prompt")
	local sprompt = sp and sp:FindFirstChildOfClass("ProximityPrompt")
	if sprompt then
		CS:RemoveTag(sprompt, "CasinoGame"); CS:AddTag(sprompt, "CasinoTable")
		sprompt:SetAttribute("Game", "sicbo"); sprompt.ActionText = "Play Sic Bo"; sprompt.ObjectText = "MONARCH"
	end

	-- ---------------------------------------------------------------- Red or Black at the bar
	local bar = Instance.new("Model"); bar.Name = "RedBlack_1"; bar:SetAttribute("Game", "redblack"); bar.Parent = folder
	local spot = Instance.new("Part"); spot.Name = "CardSpot"; spot.Anchored = true; spot.CanCollide = false; spot.CanQuery = false
	spot.Size = Vector3.new(2.6, 0.02, 1.4); spot.CFrame = CFrame.new(405, 5.36, 200.6) * (rf.CFrame - rf.CFrame.Position)
	spot.Color = felt; spot.Material = Enum.Material.Fabric; spot.Parent = bar
	feltGui(spot, function(g) ink(g, "RED  or  BLACK", UDim2.fromScale(0.5, 0.82), UDim2.fromScale(0.8, 0.22)) end)
	local shoe = Instance.new("Part"); shoe.Name = "Shoe"; shoe.Anchored = true; shoe.Size = Vector3.new(0.5, 0.35, 0.8)
	shoe.CFrame = spot.CFrame * CFrame.new(1.7, 0.18, 0); shoe.Color = Color3.fromRGB(24, 20, 18); shoe.Material = Enum.Material.Wood; shoe.Parent = bar
	local bp = Instance.new("Part"); bp.Name = "Prompt"; bp.Anchored = true; bp.Transparency = 1; bp.CanCollide = false; bp.CanQuery = false
	bp.Size = Vector3.new(1, 1, 1); bp.CFrame = spot.CFrame * CFrame.new(0, 1.2, -1.4); bp.Parent = bar
	local bpr = Instance.new("ProximityPrompt"); bpr.ActionText = "Play Red or Black"; bpr.ObjectText = "Bar"; bpr.MaxActivationDistance = 6
	bpr.RequiresLineOfSight = false; bpr.HoldDuration = 0; bpr:SetAttribute("Game", "redblack"); bpr.Parent = bp
	CS:AddTag(bpr, "CasinoTable")

	-- ---------------------------------------------------------------- Crash: the wall screen
	local crash = Instance.new("Model"); crash.Name = "Crash_1"; crash:SetAttribute("Game", "crash"); crash.Parent = folder
	local wallN = Vector3.new(0.995, 0, 0.1)
	local c0 = Vector3.new(391.85, 9.2, 189.5)
	local frame = Instance.new("Part"); frame.Name = "Bezel"; frame.Anchored = true; frame.Size = Vector3.new(13, 7.6, 0.3)
	frame.CFrame = CFrame.lookAt(c0 + wallN * 0.16, c0 + wallN * 2); frame.Color = Color3.fromRGB(14, 12, 10); frame.Material = Enum.Material.SmoothPlastic; frame.Parent = crash
	local screen = Instance.new("Part"); screen.Name = "Screen"; screen.Anchored = true; screen.CanCollide = false; screen.Size = Vector3.new(12.4, 7, 0.05)
	screen.CFrame = CFrame.lookAt(c0 + wallN * 0.34, c0 + wallN * 2); screen.Color = Color3.fromRGB(6, 8, 10); screen.Material = Enum.Material.SmoothPlastic; screen.Parent = crash
	local cp = Instance.new("Part"); cp.Name = "Prompt"; cp.Anchored = true; cp.Transparency = 1; cp.CanCollide = false; cp.CanQuery = false
	cp.Size = Vector3.new(1, 1, 1); cp.CFrame = CFrame.new(c0 + wallN * 4 - Vector3.new(0, 5, 0)); cp.Parent = crash
	local cpr = Instance.new("ProximityPrompt"); cpr.ActionText = "Play Crash"; cpr.ObjectText = "MONARCH"; cpr.MaxActivationDistance = 9
	cpr.RequiresLineOfSight = false; cpr.HoldDuration = 0; cpr:SetAttribute("Game", "crash"); cpr.Parent = cp
	CS:AddTag(cpr, "CasinoTable")
	-- every table and machine body is solid (they were all walk-through): the big visible pieces of each game collide as
	-- boxes; stools, seats, prompts, cards, dice and the roulette rotor stay non-solid so you can still reach the seats
	for _, g in ipairs({ G, folder }) do
		for _, m in ipairs(g:GetChildren()) do
			for _, p in ipairs(m:GetDescendants()) do
				if p:IsA("BasePart") and p.Transparency < 1 and not p:IsA("Seat") and not p:FindFirstAncestor("Stool") and not p:FindFirstAncestor("Rotor")
					and not p.Name:match("^Die") and p.Name ~= "Dome" and p.Name ~= "Prompt" then
					local s = p.Size
					local big = (s.X > 1.5 and s.Z > 1.5) or (s.X > 1.5 and s.Y > 1.5) or (s.Y > 1.5 and s.Z > 1.5)
					if big then
						if p:IsA("MeshPart") then pcall(function() p.CollisionFidelity = Enum.CollisionFidelity.Box end) end
						p.CanCollide = true
					end
				end
			end
		end
	end
	return "ok"
end
