-- FuelClient (2026-10-17): the refuelling panel. While your nozzle is in a car's tank, a calm card shows the car's
-- silhouette filling with fuel (amber, left to right, with a soft light running along the fuel line), rolling gallons /
-- cost counters and the tank level. Data: car attributes set by FuelService (FuelUser, FuelGallons, FuelSale, FuelPrice,
-- FuelPump, FuelState) + Fuel (0..1). Starts on GameEvents.FuelUI.
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local player = Players.LocalPlayer
local GameEvents = RS:WaitForChild("GameEvents")
local CAR_SIDE, CAR_WHEELS = "rbxassetid://135072006778370", "rbxassetid://132415666042366"
local SANS = "rbxasset://fonts/families/BuilderSans.json"
local F_BOLD = Font.new(SANS, Enum.FontWeight.Bold)
local F_MED = Font.new(SANS, Enum.FontWeight.Medium)
local F_MONO = Font.new("rbxasset://fonts/families/BuilderMono.json", Enum.FontWeight.Medium)
local F_SERIF = Font.new("rbxasset://fonts/families/Merriweather.json", Enum.FontWeight.Bold)
local BG = Color3.fromRGB(14, 16, 20)
local TEXT = Color3.fromRGB(226, 228, 232)
local MUTED = Color3.fromRGB(140, 146, 158)
local AMBER = Color3.fromRGB(214, 176, 104)

local function new(class, props, parent) local o = Instance.new(class); for k, v in pairs(props) do o[k] = v end; o.Parent = parent; return o end
local function tween(o, t, props, style, dir) local tw = TweenService:Create(o, TweenInfo.new(t, style or Enum.EasingStyle.Quint, dir or Enum.EasingDirection.Out), props); tw:Play(); return tw end
local function label(parent, text, font, size, color, pos, sz, align)
	return new("TextLabel", { BackgroundTransparency = 1, Text = text, FontFace = font, TextSize = size, TextColor3 = color, Position = pos, Size = sz, TextXAlignment = align or Enum.TextXAlignment.Left }, parent)
end

local gui = new("ScreenGui", { Name = "Fuel", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 35 }, player:WaitForChild("PlayerGui"))
local card = new("Frame", { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, 200), Size = UDim2.fromOffset(540, 150), BackgroundColor3 = BG, BackgroundTransparency = 0.05, Visible = false }, gui)
new("UICorner", { CornerRadius = UDim.new(0, 12) }, card)
new("UIStroke", { Color = Color3.new(1, 1, 1), Transparency = 0.92, Thickness = 1 }, card)

-- car silhouette: dark base, amber fill clipped to the tank level, wheels on top
local carBox = new("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(18, 30), Size = UDim2.fromOffset(250, 88) }, card)
new("ImageLabel", { BackgroundTransparency = 1, Image = CAR_SIDE, ImageColor3 = Color3.fromRGB(46, 50, 58), Size = UDim2.fromScale(1, 1) }, carBox)
local clip = new("Frame", { BackgroundTransparency = 1, ClipsDescendants = true, Size = UDim2.fromScale(0, 1) }, carBox)
local fillImg = new("ImageLabel", { BackgroundTransparency = 1, Image = CAR_SIDE, ImageColor3 = AMBER, Size = UDim2.fromOffset(250, 88) }, clip)
new("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.fromRGB(255, 236, 190), Color3.fromRGB(176, 128, 56)) }, fillImg)
-- the light on the fuel line: a narrow window onto a white copy of the silhouette, so it only shows inside the car's shape
local edge = new("Frame", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.new(0, 16, 1, 0), BackgroundTransparency = 1, ClipsDescendants = true }, clip)
local edgeImg = new("ImageLabel", { BackgroundTransparency = 1, Image = CAR_SIDE, ImageColor3 = Color3.fromRGB(255, 244, 220), Size = UDim2.fromOffset(250, 88) }, edge)
new("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.75, 0.4), NumberSequenceKeypoint.new(1, 1) }) }, edgeImg)
new("ImageLabel", { BackgroundTransparency = 1, Image = CAR_WHEELS, ImageColor3 = Color3.fromRGB(24, 26, 30), Size = UDim2.fromScale(1, 1), ZIndex = 3 }, carBox)
local pctLabel = label(card, "", F_MONO, 13, MUTED, UDim2.fromOffset(18, 122), UDim2.fromOffset(250, 16), Enum.TextXAlignment.Center)

-- right column
label(card, "MERIDIAN", F_SERIF, 13, AMBER, UDim2.fromOffset(290, 14), UDim2.fromOffset(160, 18))
local pumpLabel = label(card, "", F_MED, 12, MUTED, UDim2.fromOffset(290, 32), UDim2.fromOffset(220, 16))
local galLabel = label(card, "0.0", F_MONO, 34, TEXT, UDim2.fromOffset(290, 52), UDim2.fromOffset(110, 40), Enum.TextXAlignment.Right)
label(card, "gal", F_MED, 15, MUTED, UDim2.fromOffset(404, 66), UDim2.fromOffset(40, 20))
local saleLabel = label(card, "$0.00", F_MONO, 20, AMBER, UDim2.fromOffset(290, 94), UDim2.fromOffset(140, 24))
local priceLabel = label(card, "", F_MED, 12, MUTED, UDim2.fromOffset(430, 98), UDim2.fromOffset(96, 18), Enum.TextXAlignment.Right)
local stateLabel = label(card, "", F_MED, 13, MUTED, UDim2.fromOffset(290, 122), UDim2.fromOffset(230, 16))

local car, conn, shown = nil, nil, { gal = 0, sale = 0, fuel = 0 }
local function hide()
	if conn then conn:Disconnect(); conn = nil end
	car = nil
	tween(card, 0.3, { Position = UDim2.new(0.5, 0, 1, 200) }, Enum.EasingStyle.Quint, Enum.EasingDirection.In).Completed:Connect(function() if not car then card.Visible = false end end)
end
local function start(c)
	if not c then return end
	car = c
	shown = { gal = 0, sale = 0, fuel = c:GetAttribute("Fuel") or 0 }
	pumpLabel.Text = "Pump " .. tostring(c:GetAttribute("FuelPump") or "")
	local price = c:GetAttribute("FuelPrice") or 0
	priceLabel.Text = price > 0 and string.format("$%.2f / gal", price) or "free"
	card.Visible = true
	card.Position = UDim2.new(0.5, 0, 1, 200)
	tween(card, 0.4, { Position = UDim2.new(0.5, 0, 1, -110) })
	local t0 = os.clock()
	local endedAt
	if conn then conn:Disconnect() end
	conn = RunService.RenderStepped:Connect(function(dt)
		if not car or not car.Parent then hide() return end
		local k = math.min(1, dt * 6)
		shown.gal += ((car:GetAttribute("FuelGallons") or 0) - shown.gal) * k
		shown.sale += ((car:GetAttribute("FuelSale") or 0) - shown.sale) * k
		shown.fuel += ((car:GetAttribute("Fuel") or 0) - shown.fuel) * k
		galLabel.Text = string.format("%.2f", shown.gal)
		saleLabel.Text = string.format("$%.2f", shown.sale)
		clip.Size = UDim2.fromScale(math.clamp(shown.fuel, 0, 1), 1)
		edgeImg.Position = UDim2.fromOffset(-(250 * math.clamp(shown.fuel, 0, 1) - 16), 0)
		pctLabel.Text = string.format("Tank %d%%", math.floor(shown.fuel * 100 + 0.5))
		local state = car:GetAttribute("FuelState")
		if state == "filling" then
			local dots = string.rep(".", 1 + math.floor((os.clock() - t0) * 2.5) % 3)
			stateLabel.Text = "Filling" .. dots; stateLabel.TextColor3 = MUTED
			edgeImg.ImageTransparency = 0.15 + 0.3 * (0.5 + 0.5 * math.sin(os.clock() * 4))   -- the fuel line breathes while the pump runs
		else
			edgeImg.ImageTransparency = 1
			stateLabel.Text = state == "full" and "Tank full" or (state == "declined" and "Card declined" or "Stopped")
			stateLabel.TextColor3 = state == "full" and AMBER or MUTED
			endedAt = endedAt or os.clock()
			if os.clock() - endedAt > 2.5 then hide() end
		end
	end)
end
GameEvents:WaitForChild("FuelUI").OnClientEvent:Connect(start)
