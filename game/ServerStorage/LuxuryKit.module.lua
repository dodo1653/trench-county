-- LuxuryKit: puts luxury items on an R6 character (welded, massless, no collisions). Used by LuxuryService and the shop displays.
local SS = game:GetService("ServerStorage")
local Catalog = require(game:GetService("ReplicatedStorage"):WaitForChild("LuxuryCatalog"))
local lib = game:GetService("ReplicatedStorage"):WaitForChild("LuxuryMeshes")   -- pre-dressed templates (clients use them for catalogue previews)
local K = {}
local TEX = {
	brushed = { c = 129071540015215, n = 78829155882455, r = 94017449987286 },
	canvas = { c = 89961284995086, n = 77916950073610, r = 135094181821786 },
	paint = { c = 79810921315902, n = 72738841850652, r = 72214709716618 },
}
local METAL60 = "rbxassetid://98164137543916"
local GOLD = { 0.95, 0.66, 0.24 }
-- jewellery uses Roblox's Metal material in a solid colour: PBR gold read as olive in the game's gloom
local GOLDC, SILVERC = Color3.fromRGB(232, 182, 74), Color3.fromRGB(206, 210, 216)
K.LOOK = {
	CubanGold = { metal = GOLDC }, RopeGold = { metal = Color3.fromRGB(226, 176, 80) }, TennisSilver = { metal = SILVERC },
	TennisStone = { nil, { 0.95, 0.97, 1.0 }, stone = true }, CoinChain = { metal = GOLDC }, CoinGold = { metal = Color3.fromRGB(240, 190, 80) },
	CoinFace = { metal = Color3.fromRGB(196, 146, 56) }, LeatherBody = { "canvas", { 0.16, 0.08, 0.04 }, matte = true }, LeatherTrim = { "brushed", { 0.85, 0.65, 0.3 } },
	AluBody = { "brushed", { 0.7, 0.71, 0.73 } }, AluTrim = { "brushed", { 0.28, 0.28, 0.3 } }, VaultBody = { "paint", { 0.02, 0.02, 0.022 }, matte = true },
	VaultTrim = { "brushed", GOLD }, CaseGrip = { nil, { 0.015, 0.015, 0.016 } },
}
local function srgb(t) return Color3.new(t[1] ^ (1 / 2.2), t[2] ^ (1 / 2.2), t[3] ^ (1 / 2.2)) end
function K.part(partName)
	-- templates in LuxuryMeshes are pre-dressed in Studio (SurfaceAppearance baked in): game scripts may not write
	-- SurfaceAppearance texture maps at runtime, so this only clones
	local tpl = lib:FindFirstChild(partName)
	if not tpl then return nil end
	local p = tpl:Clone()
	p.CastShadow = false
	return p
end
-- bake(partName): Studio-only helper that dresses a template (run from the command bar after re-importing meshes)
function K.bake(partName)
	local tpl = lib:FindFirstChild(partName)
	local look = K.LOOK[partName]
	if not tpl or not look then return end
	for _, ch in ipairs(tpl:GetChildren()) do if ch:IsA("SurfaceAppearance") then ch:Destroy() end end
	if look.metal then
		tpl.Material = Enum.Material.Metal; tpl.Color = look.metal
	elseif look[1] then
		local sa = Instance.new("SurfaceAppearance")
		local t = TEX[look[1]]
		sa.ColorMap = "rbxassetid://" .. t.c; sa.NormalMap = "rbxassetid://" .. t.n; sa.RoughnessMap = "rbxassetid://" .. t.r
		if not look.matte then sa.MetalnessMap = METAL60 end
		sa.Color = srgb(look[2]); sa.Parent = tpl
		tpl.Material = look.matte and Enum.Material.Fabric or Enum.Material.Metal
	else
		tpl.Color = srgb(look[2])
		tpl.Material = look.stone and Enum.Material.Glass or Enum.Material.SmoothPlastic
		if look.stone then tpl.Transparency = 0.1; tpl.Reflectance = 0.35 end
	end
end
-- wear(char, itemId): returns the Model holding the item's parts (named "Lux_<kind>")
function K.wear(char, itemId)
	local it = Catalog.byId[itemId]
	if not it or not char then return nil end
	local limb = char:FindFirstChild(it.kind == "chain" and "Torso" or "Right Arm")
	if not limb then return nil end
	local old = char:FindFirstChild("Lux_" .. it.kind); if old then old:Destroy() end
	local m = Instance.new("Model"); m.Name = "Lux_" .. it.kind
	m:SetAttribute("ItemId", itemId)
	for _, pn in ipairs(it.parts) do
		local p = K.part(pn)
		if p then
			local c0 = p:GetAttribute("Local")
			p:SetAttribute("Local", nil)
			p.Anchored = false; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.Massless = true
			p.CFrame = limb.CFrame * c0
			local w = Instance.new("Weld"); w.Name = "LuxWeld"; w.Part0 = limb; w.Part1 = p; w.C0 = c0; w.Parent = p
			p.Parent = m
		end
	end
	m.Parent = char
	return m
end
function K.remove(char, kind)
	local m = char and char:FindFirstChild("Lux_" .. kind)
	if m then m:Destroy() end
end
-- a static display copy (anchored) at a CFrame standing in for the limb
function K.display(parent, itemId, limbCF)
	local it = Catalog.byId[itemId]
	if not it then return nil end
	local m = Instance.new("Model"); m.Name = "Display_" .. itemId
	for _, pn in ipairs(it.parts) do
		local p = K.part(pn)
		if p then
			p.Anchored = true; p.CFrame = limbCF * p:GetAttribute("Local"); p:SetAttribute("Local", nil); p.Parent = m
		end
	end
	m.Parent = parent
	return m
end
return K
