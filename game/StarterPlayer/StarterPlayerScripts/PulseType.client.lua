-- PulseType: the Pulse terminal's type system, applied to everything the terminal builds (now and later).
-- Builder Sans for words: tickers / market caps / buttons bold, names medium, section titles extra-bold.
-- Builder Mono (Roblox's tabular mono) only for numbers, so digits line up and don't jitter as prices tick.
-- The chart keeps its Roboto axes.
local Players = game:GetService("Players")
local player = Players.LocalPlayer

local SANS = "rbxasset://fonts/families/BuilderSans.json"
local MONO = "rbxasset://fonts/families/BuilderMono.json"
local MONO_SRC = { RobotoMono = true, Inconsolata = true, SourceCodePro = true, Code = true }
local SANS_SRC = { GothamSSm = true, Gotham = true, Montserrat = true, SourceSansPro = true, Arial = true, Arimo = true, Nunito = true }
-- named roles on Pulse rows
local ROLE = { Ticker = "sansBold", QuickBuy = "sansBold", MC = "sansBold", Name = "sansMed", Flame = "sansBold" }
local FACE = {
	sansHeavy = Font.new(SANS, Enum.FontWeight.ExtraBold),
	sansBold = Font.new(SANS, Enum.FontWeight.Bold),
	sansSemi = Font.new(SANS, Enum.FontWeight.SemiBold),
	sansMed = Font.new(SANS, Enum.FontWeight.Medium),
	mono = Font.new(MONO, Enum.FontWeight.Medium),
	monoBold = Font.new(MONO, Enum.FontWeight.Bold),
}

local function famName(ff)
	return (ff.Family:match("families/([%w]+)%.json")) or ff.Family
end

local done = setmetatable({}, { __mode = "k" })
local waiting = setmetatable({}, { __mode = "k" })

local function classify(obj, fam, weight)
	local r = ROLE[obj.Name]
	if r and (MONO_SRC[fam] or SANS_SRC[fam]) then return r end
	if not (MONO_SRC[fam] or SANS_SRC[fam]) then return nil end
	local plain = obj.Text:gsub("<[^>]+>", "")
	if plain:gsub("%s", "") == "" then return "pending" end
	if plain:find("%d") then return (weight.Value >= Enum.FontWeight.Bold.Value) and "monoBold" or "mono" end
	if MONO_SRC[fam] and plain:upper() == plain and #plain >= 4 then return "sansHeavy" end
	if weight.Value >= Enum.FontWeight.Bold.Value then return "sansBold" end
	if weight.Value >= Enum.FontWeight.SemiBold.Value then return "sansSemi" end
	return "sansMed"
end

local function apply(obj)
	if done[obj] then return end
	if not (obj:IsA("TextLabel") or obj:IsA("TextButton") or obj:IsA("TextBox")) then return end
	local ff = obj.FontFace
	local role = classify(obj, famName(ff), ff.Weight)
	if not role then return end
	if role == "pending" then
		if not waiting[obj] then
			waiting[obj] = obj:GetPropertyChangedSignal("Text"):Connect(function()
				if waiting[obj] then waiting[obj]:Disconnect(); waiting[obj] = nil end
				apply(obj)
			end)
		end
		return
	end
	done[obj] = true
	obj.FontFace = FACE[role]
	if obj.TextSize <= 10 then obj.TextSize += 1 end   -- nothing on Pulse below 11
	if role == "sansHeavy" and obj.TextSize == 12 then obj.TextSize = 13 end
end

local function hook(gui)
	for _, d in ipairs(gui:GetDescendants()) do apply(d) end
	gui.DescendantAdded:Connect(apply)
end

local pg = player:WaitForChild("PlayerGui")
local function try(c) if c:IsA("ScreenGui") and c.Name == "PulseTerminal" then hook(c) end end
for _, c in ipairs(pg:GetChildren()) do try(c) end
pg.ChildAdded:Connect(try)
