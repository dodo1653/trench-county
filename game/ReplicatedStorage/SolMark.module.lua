-- SolMark
-- Constructs the Solana-style 3-bar currency glyph from rotated Frame strips.
-- Used as the fake-ROL currency mark everywhere balances/prices are displayed.
-- The default look is a polished gold-leaf finish: deep bronze edges with a
-- champagne sheen running across the mark, plus a thin bronze stroke for
-- definition. Pass a solid `color` or a custom `gradient` to override.

local SolMark = {}

-- Premium gold brand sweep. Multi-stop sequence reads as polished metal: deep
-- bronze base, mid amber, bright champagne sheen at center, polished gold,
-- deep bronze again at the trailing edge. The sheen at 0.5 is what sells the
-- "real metal" read at small sizes.
SolMark.BRAND_GRADIENT = ColorSequence.new({
    ColorSequenceKeypoint.new(0.00, Color3.fromRGB(86, 50, 12)),    -- deep bronze edge
    ColorSequenceKeypoint.new(0.22, Color3.fromRGB(178, 124, 40)),  -- warm amber
    ColorSequenceKeypoint.new(0.50, Color3.fromRGB(255, 232, 158)), -- champagne sheen
    ColorSequenceKeypoint.new(0.78, Color3.fromRGB(212, 162, 56)),  -- polished gold
    ColorSequenceKeypoint.new(1.00, Color3.fromRGB(108, 64, 18)),   -- deep bronze edge
})

-- Bronze used for the bar outline. A thin dark stroke around each gold bar
-- separates them from any background and reads like a stamped/cast metal edge.
SolMark.BRAND_STROKE = Color3.fromRGB(64, 36, 6)

-- Highlight gradient laid over the middle bar to fake a thin specular line.
-- Mostly transparent except for a narrow bright band around the center.
local HIGHLIGHT_TRANSPARENCY = NumberSequence.new({
    NumberSequenceKeypoint.new(0.00, 1),
    NumberSequenceKeypoint.new(0.42, 0.85),
    NumberSequenceKeypoint.new(0.50, 0.3),
    NumberSequenceKeypoint.new(0.58, 0.85),
    NumberSequenceKeypoint.new(1.00, 1),
})

-- Visual constants tuned to look right at a glance. The Solana logo's three bars
-- are about 16% of the height thick, slanted ~22 degrees, with ~18% gaps.
local BAR_THICKNESS_FRAC = 0.18
local BAR_GAP_FRAC = 0.16   -- gap between bars as fraction of container height
local BAR_TILT_DEG = -18    -- slight negative-slope tilt like the Solana mark
local BAR_WIDTH_OVERSHOOT = 1.06  -- bars extend slightly past container width

-- Build the 3-bar glyph and parent it to `parent`.
-- size: UDim2 (or nil for parent-fill)
-- opts: optional table { color = Color3?, gradient = ColorSequence?, rotation = number?, name = string? }
function SolMark.build(parent, size, opts)
    opts = opts or {}

    local container = Instance.new("Frame")
    container.Name = opts.name or "SolMark"
    container.BackgroundTransparency = 1
    container.BorderSizePixel = 0
    container.Size = size or UDim2.new(1, 0, 1, 0)
    container.ClipsDescendants = false

    -- Three stacked bars. yCenter values place bars at ~17%, 50%, 83% of height.
    local bars = { 0.17, 0.50, 0.83 }
    for i, yCenter in ipairs(bars) do
        local bar = Instance.new("Frame")
        bar.Name = "Bar" .. i
        bar.AnchorPoint = Vector2.new(0.5, 0.5)
        bar.Position = UDim2.new(0.5, 0, yCenter, 0)
        bar.Size = UDim2.new(BAR_WIDTH_OVERSHOOT, 0, BAR_THICKNESS_FRAC, 0)
        bar.Rotation = (opts.rotation or 0) + BAR_TILT_DEG
        bar.BorderSizePixel = 0
        bar.BackgroundColor3 = opts.color or Color3.fromRGB(255, 224, 130)
        bar.Parent = container

        local corner = Instance.new("UICorner")
        corner.CornerRadius = UDim.new(1, 0)
        corner.Parent = bar

        if not opts.color then
            -- Primary gold sweep. Slightly different rotation per bar so the
            -- sheen reads as moving across the whole mark, not each bar.
            local grad = Instance.new("UIGradient")
            grad.Color = opts.gradient or SolMark.BRAND_GRADIENT
            grad.Rotation = 16 + (i - 2) * 8
            grad.Parent = bar

            -- Thin bronze edge — reads as struck/cast metal at small sizes.
            local stroke = Instance.new("UIStroke")
            stroke.Color = SolMark.BRAND_STROKE
            stroke.Thickness = 0.6
            stroke.Transparency = 0.25
            stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
            stroke.Parent = bar

            -- Specular highlight overlay — a barely-there bright line across
            -- the center of each bar that sells the polished metal read.
            local sheen = Instance.new("Frame")
            sheen.Name = "Sheen"
            sheen.BackgroundColor3 = Color3.fromRGB(255, 246, 210)
            sheen.BorderSizePixel = 0
            sheen.AnchorPoint = Vector2.new(0.5, 0.5)
            sheen.Position = UDim2.new(0.5, 0, 0.5, 0)
            sheen.Size = UDim2.new(1, 0, 1, 0)
            sheen.ZIndex = (bar.ZIndex or 1) + 1
            sheen.Parent = bar

            local sheenCorner = Instance.new("UICorner")
            sheenCorner.CornerRadius = UDim.new(1, 0)
            sheenCorner.Parent = sheen

            local sheenGrad = Instance.new("UIGradient")
            sheenGrad.Color = ColorSequence.new(Color3.fromRGB(255, 248, 220))
            sheenGrad.Transparency = HIGHLIGHT_TRANSPARENCY
            sheenGrad.Rotation = 70 + (i - 2) * 4
            sheenGrad.Parent = sheen
        end
    end

    container.Parent = parent
    return container
end

-- Convenience: build a horizontal pairing of [mark] [number text] inside `parent`.
-- Returns the wrapper frame and the TextLabel so callers can update the number.
-- size: UDim2 of the wrapper. textProps: optional table of TextLabel overrides.
function SolMark.buildWithValue(parent, size, valueText, textProps)
    textProps = textProps or {}

    local wrapper = Instance.new("Frame")
    wrapper.Name = "SolValue"
    wrapper.BackgroundTransparency = 1
    wrapper.BorderSizePixel = 0
    wrapper.Size = size or UDim2.new(0, 100, 0, 20)

    local markSize = math.floor((textProps.TextSize or 14) * 0.9)
    SolMark.build(wrapper, UDim2.new(0, markSize, 0, markSize), {
        color = textProps.MarkColor,
        gradient = textProps.MarkGradient,
    })
    -- Re-position the mark so it sits to the left of the value.
    local mark = wrapper:FindFirstChild("SolMark")
    if mark then
        mark.AnchorPoint = Vector2.new(0, 0.5)
        mark.Position = UDim2.new(0, 0, 0.5, 0)
    end

    local label = Instance.new("TextLabel")
    label.Name = "Value"
    label.BackgroundTransparency = 1
    label.Size = UDim2.new(1, -(markSize + 6), 1, 0)
    label.Position = UDim2.new(0, markSize + 6, 0, 0)
    label.Text = valueText or "0"
    label.TextColor3 = textProps.TextColor3 or Color3.fromRGB(235, 235, 245)
    label.TextXAlignment = textProps.TextXAlignment or Enum.TextXAlignment.Left
    label.TextYAlignment = Enum.TextYAlignment.Center
    label.Font = textProps.Font or Enum.Font.GothamBold
    label.TextSize = textProps.TextSize or 14
    label.Parent = wrapper

    wrapper.Parent = parent
    return wrapper, label
end

return SolMark
