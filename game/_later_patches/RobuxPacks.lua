-- RobuxPacks (ReplicatedStorage, 2026-10-21, user: "make ROL / money buyable with Robux, 5 ROL = 150 Robux, and the
-- equivalent of that for money"). 1 ROL = 30 R$. Cash packs cost the same Robux as the ROL pack of the same size and
-- pay that ROL's worth in $ at the live ROL price when bought (ROL stays between $90 and $150).
-- `id` = the Developer Product id (Creator Hub > Monetization > Developer Products). A pack with id 0 shows as
-- "Soon" and can't be bought. RobuxShop (server) grants them; RobuxStore (client) shows them.
local P = {}

P.ROBUX_PER_ROL = 30

-- `pass` = a Game Pass id (the user's passes on the game page, 2026-10-21). A pass can be bought ONCE per player, so
-- each grants its ROL once (RobuxShop keeps data.passesGranted); a Developer Product `id`, when set, is repeatable
-- and wins over the pass.
P.ROL = {
	{ id = 0, pass = 2044436804, rol = 5,   robux = 150 },
	{ id = 0, pass = 2045510774, rol = 15,  robux = 450 },
	{ id = 0, pass = 2044964749, rol = 50,  robux = 1500 },
	{ id = 0, pass = 2046038731, rol = 150, robux = 4500 },
}

-- cash packs dropped (user 2026-10-21: "it doesn't matter whether you buy them in cash or ROL, just make it ROL");
-- the store hides its Cash tab while this is empty
P.CASH = {}

function P.findPass(passId)
	for _, p in ipairs(P.ROL) do if p.pass == passId then return p, "rol" end end
	for _, p in ipairs(P.CASH) do if p.pass == passId then return p, "cash" end end
	return nil
end

function P.live(p) return p and ((p.id or 0) ~= 0 or (p.pass or 0) ~= 0) end

function P.find(productId)
	for _, p in ipairs(P.ROL) do if p.id == productId and p.id ~= 0 then return p, "rol" end end
	for _, p in ipairs(P.CASH) do if p.id == productId and p.id ~= 0 then return p, "cash" end end
	return nil
end

return P
