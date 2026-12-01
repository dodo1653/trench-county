local GameData = {}

-- Scaled up alongside the bonding curve rescale so a fresh player has enough
-- fake-ROL to pay the launch fee (0.5) and still make multiple meaningful trades
-- against coins whose initial MC is 2,600.
GameData.StartingMoney = 0          -- ROL balance on spawn (player swaps $ to ROL to trade)
GameData.StartingDollars = 250      -- USD balance on spawn (Pump.fun-style starter wallet)
GameData.StartingPoints = 0

GameData.Houses = {
    House_1 = {price = 15000,   name = "Crescent Cottage"},
    House_2 = {price = 40000,   name = "Brick Townhouse"},
    House_3 = {price = 120000,  name = "Hillside Modern"},
    House_4 = {price = 350000,  name = "Glass House"},
    House_5 = {price = 1500000, name = "Summit Estate"},
}

-- The live memecoin list lives on the server (Server.lua) and is built up
-- as players launch tokens on the RBXfun chain. There are no hardcoded
-- demo coins — a fresh server boots with an empty market.

-- Launch fee in fake-ROL (placeholder denomination for now)
GameData.LaunchFee = 0.5

GameData.Bank = {
    MaxTxHistory = 20,
    AntiSpamCooldown = 0.5,
    ATMMaxPerTx = 100000,   -- 2026-10-19 (user): was 1,000
    MaxAmount = 1e9,
    AutoCloseRadiusTeller = 15,
    AutoCloseRadiusATM = 8,
}

return GameData
