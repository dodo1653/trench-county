-- MarketFacade: animates the LED market wall on the Trench Cafe fin (World.InternetCafe...MarketFacade).
-- Pure visuals, client-side: a live candlestick chart that random-walks with the odd pump/dump. No text.
local RunService = game:GetService("RunService")
local world = workspace:WaitForChild("World")
local cafe = world:WaitForChild("InternetCafe", 30)
if not cafe then return end
local screen = cafe:WaitForChild("Shell"):WaitForChild("MarketFacade", 30)
if not screen then return end

local N = screen:GetAttribute("Candles") or 36
local UP = Color3.fromRGB(78, 216, 190)
local DOWN = Color3.fromRGB(242, 109, 126)

local gui = Instance.new("SurfaceGui")
gui.Face = Enum.NormalId.Front
gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
gui.PixelsPerStud = 24
gui.LightInfluence = 0
gui.Brightness = 1.7
gui.Parent = screen
local bg = Instance.new("Frame")
bg.Size = UDim2.fromScale(1, 1); bg.BackgroundColor3 = Color3.fromRGB(4, 8, 9); bg.BorderSizePixel = 0; bg.Parent = gui
-- faint grid
for i = 1, 5 do
	local g = Instance.new("Frame")
	g.BackgroundColor3 = Color3.fromRGB(28, 44, 46); g.BorderSizePixel = 0; g.BackgroundTransparency = 0.3
	g.Position = UDim2.fromScale(0, i / 6); g.Size = UDim2.new(1, 0, 0, 1); g.Parent = bg
end
local candles = {}
for i = 1, N do
	local wick = Instance.new("Frame"); wick.BorderSizePixel = 0; wick.AnchorPoint = Vector2.new(0.5, 0); wick.Parent = bg
	local body = Instance.new("Frame"); body.BorderSizePixel = 0; body.AnchorPoint = Vector2.new(0.5, 0); body.Parent = bg
	candles[i] = { wick = wick, body = body }
end
local last = Instance.new("Frame"); last.BorderSizePixel = 0; last.Size = UDim2.new(1, 0, 0, 2); last.BackgroundTransparency = 0.25; last.Parent = bg
local dot = Instance.new("Frame"); dot.BorderSizePixel = 0; dot.Size = UDim2.fromOffset(10, 10); dot.AnchorPoint = Vector2.new(0.5, 0.5); dot.Parent = bg
Instance.new("UICorner", dot).CornerRadius = UDim.new(1, 0)

local rng = Random.new()
local data = {}
local price = 1
local function newCandle(o)
	local drift = rng:NextNumber(-0.035, 0.04)
	if rng:NextNumber() < 0.06 then drift += rng:NextNumber(0.08, 0.2) end     -- pump
	if rng:NextNumber() < 0.04 then drift -= rng:NextNumber(0.08, 0.18) end    -- dump
	local c = math.max(0.05, o * (1 + drift))
	local hi = math.max(o, c) * (1 + rng:NextNumber(0, 0.03))
	local lo = math.min(o, c) * (1 - rng:NextNumber(0, 0.03))
	return { o = o, c = c, h = hi, l = lo }
end
for i = 1, N do data[i] = newCandle(price); price = data[i].c end

local function draw(live)
	local lo, hi = math.huge, -math.huge
	for _, d in ipairs(data) do lo = math.min(lo, d.l); hi = math.max(hi, d.h) end
	local span = math.max(hi - lo, 1e-6)
	local function y(v) return 0.92 - (v - lo) / span * 0.84 end
	for i, d in ipairs(data) do
		local up = d.c >= d.o
		local col = up and UP or DOWN
		local x = (i - 0.5) / N
		local cdl = candles[i]
		cdl.wick.BackgroundColor3 = col
		cdl.wick.Position = UDim2.fromScale(x, y(d.h)); cdl.wick.Size = UDim2.new(0, 2, y(d.l) - y(d.h), 0)
		cdl.body.BackgroundColor3 = col
		local top = y(math.max(d.o, d.c))
		cdl.body.Position = UDim2.fromScale(x, top); cdl.body.Size = UDim2.new(0.62 / N, 0, math.max(y(math.min(d.o, d.c)) - top, 0.006), 0)
	end
	local cur = data[N]
	local col = cur.c >= cur.o and UP or DOWN
	last.BackgroundColor3 = col; last.Position = UDim2.fromScale(0, y(cur.c))
	dot.BackgroundColor3 = col; dot.Position = UDim2.fromScale((N - 0.5) / N, y(cur.c))
end
draw()

-- the live candle ticks several times a second; a new candle every few seconds
local t, tick = 0, 0
RunService.Heartbeat:Connect(function(dt)
	t += dt; tick += dt
	if tick > 0.18 then
		tick = 0
		local d = data[N]
		d.c = math.max(0.05, d.c * (1 + rng:NextNumber(-0.012, 0.013)))
		d.h = math.max(d.h, d.c); d.l = math.min(d.l, d.c)
		dot.BackgroundTransparency = 0.5 + 0.5 * math.sin(t * 6)
		draw()
	end
	if t > 3.2 then
		t = 0
		table.remove(data, 1)
		table.insert(data, newCandle(data[#data].c))
		draw()
	end
end)
