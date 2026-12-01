-- BondingCurve
-- pump.fun-faithful constant-product bonding curve math, simplified for fake-SOL units.
-- Pure functions only — no state, no side effects. Shared between server (authoritative
-- trade execution) and client (preview pricing without a round-trip).
--
-- Mechanics:
--   Each token has fixed supply TOTAL_SUPPLY. BONDING_SUPPLY sits on the curve, the rest
--   is reserved for the post-graduation LP. The curve is bootstrapped with virtual reserves
--   so the first buy has a sensible price even at realSol=0.
--
--   k = (VIRTUAL_SOL + realSol) * (VIRTUAL_TOKENS - tokensSoldOnCurve)
--   is held constant on each trade.
--
--   When realSol >= GRADUATION_TARGET_SOL the coin "graduates": LP_SEED_SOL seeds a
--   permanent LP, LISTING_FEE is burned, and the remaining 200M tokens unlock to the LP.
--   Post-graduation the coin trades against the LP using the same constant-product math
--   but on a different pool.

local BondingCurve = {}

-- Pump.fun-faithful constants. VIRTUAL_SOL=30 matches pump.fun exactly, so a
-- 1 ROL buy on a fresh coin moves the price by ~3.3% (visible candle). Graduation
-- at 85 ROL raised mirrors pump.fun's 85-SOL target; MC at graduation ~411 ROL.
BondingCurve.TOTAL_SUPPLY        = 1_000_000_000
BondingCurve.BONDING_SUPPLY      = 793_100_000
BondingCurve.LP_TOKEN_RESERVE    = 200_000_000   -- 1B - 800M effective
BondingCurve.VIRTUAL_SOL         = 30            -- spawn MC = 30/1073M * 1B = 28 fake-ROL
BondingCurve.VIRTUAL_TOKENS      = 1_073_000_000
BondingCurve.GRADUATION_TARGET   = 85     -- fake-ROL raised on curve to graduate
BondingCurve.LP_SEED_SOL         = 79     -- of the 85, this seeds the LP
BondingCurve.LISTING_FEE         = 6      -- of the 85, this is burned

-- Effective reserves for a coin on the curve
local function effectiveReserves(realSol, tokensSold)
    local x = BondingCurve.VIRTUAL_SOL + realSol
    local y = BondingCurve.VIRTUAL_TOKENS - tokensSold
    return x, y
end

-- Spot price: fake-SOL per token (small number for fresh coins, grows as curve fills)
function BondingCurve.price(realSol, tokensSold)
    local x, y = effectiveReserves(realSol, tokensSold)
    if y <= 0 then return math.huge end
    return x / y
end

-- Market cap in fake-SOL = spot price * total supply
function BondingCurve.marketCap(realSol, tokensSold)
    return BondingCurve.price(realSol, tokensSold) * BondingCurve.TOTAL_SUPPLY
end

-- How many tokens you get when spending `solIn` fake-SOL.
-- Returns tokens received (positive).
function BondingCurve.tokensOut(realSol, tokensSold, solIn)
    if solIn <= 0 then return 0 end
    local x, y = effectiveReserves(realSol, tokensSold)
    local k = x * y
    local newX = x + solIn
    local newY = k / newX
    local out = y - newY
    -- Clamp so we never sell more than what's left on the curve
    local remainingOnCurve = BondingCurve.BONDING_SUPPLY - tokensSold
    if out > remainingOnCurve then
        out = remainingOnCurve
    end
    return out
end

-- How much fake-SOL you get when selling `tokensIn` tokens back into the curve.
function BondingCurve.solOut(realSol, tokensSold, tokensIn)
    if tokensIn <= 0 then return 0 end
    local x, y = effectiveReserves(realSol, tokensSold)
    local k = x * y
    local newY = y + tokensIn
    local newX = k / newY
    local out = x - newX
    -- Clamp so we never drain virtual SOL below the bootstrap level
    if out > realSol then out = realSol end
    return out
end

-- 0..1 bonding progress toward graduation
function BondingCurve.progress(realSol)
    local p = realSol / BondingCurve.GRADUATION_TARGET
    if p < 0 then return 0 end
    if p > 1 then return 1 end
    return p
end

-- True once the coin has raised enough on its curve to graduate
function BondingCurve.canGraduate(realSol)
    return realSol >= BondingCurve.GRADUATION_TARGET
end

-- ============ POST-GRADUATION (LP pool) ============
-- After graduation we keep using constant-product math but on a new pool seeded by
-- LP_SEED_SOL fake-SOL and LP_TOKEN_RESERVE tokens. No virtual reserves on the LP.

function BondingCurve.lpPrice(lpSol, lpTokens)
    if lpTokens <= 0 then return math.huge end
    return lpSol / lpTokens
end

function BondingCurve.lpMarketCap(lpSol, lpTokens)
    return BondingCurve.lpPrice(lpSol, lpTokens) * BondingCurve.TOTAL_SUPPLY
end

function BondingCurve.lpTokensOut(lpSol, lpTokens, solIn)
    if solIn <= 0 or lpTokens <= 0 then return 0 end
    local k = lpSol * lpTokens
    local newSol = lpSol + solIn
    local newTokens = k / newSol
    return lpTokens - newTokens
end

function BondingCurve.lpSolOut(lpSol, lpTokens, tokensIn)
    if tokensIn <= 0 or lpSol <= 0 then return 0 end
    local k = lpSol * lpTokens
    local newTokens = lpTokens + tokensIn
    local newSol = k / newTokens
    return lpSol - newSol
end

return BondingCurve
