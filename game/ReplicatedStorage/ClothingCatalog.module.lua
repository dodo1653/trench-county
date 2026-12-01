-- Greys clothing catalog: real Roblox classic clothing (works on R6 and R15), sold for in-game $.
-- Items are single pieces (shirt = jacket/top, pants = trousers). Looks pair them for the mannequins.
-- assetId is the catalog id; the server applies it with HumanoidDescription.
local Catalog = {}

Catalog.Items = {
	-- jackets / tops
	{ id = "exec_jacket",       kind = "shirt", assetId = 8448220821, name = "Executive Jacket",        price = 1800 },
	{ id = "navy_jacket",       kind = "shirt", assetId = 615086029,  name = "Midnight Navy Jacket",    price = 2000 },
	{ id = "tux_jacket",        kind = "shirt", assetId = 488531186,  name = "Dinner Jacket",           price = 3500 },
	{ id = "onyx_waistcoat",    kind = "shirt", assetId = 483681875,  name = "Onyx Three-Piece Jacket", price = 2800 },
	{ id = "royal_jacket",      kind = "shirt", assetId = 487371452,  name = "Royal Blue Jacket",       price = 2400 },
	{ id = "plaid_jacket",      kind = "shirt", assetId = 8448224612, name = "Spruce Plaid Jacket",     price = 3000 },
	{ id = "brown_jacket",      kind = "shirt", assetId = 8240769839, name = "Chocolate Jacket",        price = 2600 },
	{ id = "cobalt_jacket",     kind = "shirt", assetId = 8448199721, name = "Cobalt Jacket",           price = 2200 },
	{ id = "pinstripe_jacket",  kind = "shirt", assetId = 1287087125, name = "Pinstripe Jacket",        price = 6500 },
	{ id = "wallst_shirt",      kind = "shirt", assetId = 1280582974, name = "Wall Street Shirt & Braces", price = 9000 },
	{ id = "peacoat",           kind = "shirt", assetId = 780975615,  name = "Obsidian Peacoat",        price = 5000 },
	{ id = "protagonist_coat",  kind = "shirt", assetId = 6403202979, name = "Grey Overcoat",           price = 4000 },
	-- trousers
	{ id = "exec_trousers",      kind = "pants", assetId = 8448220913, name = "Executive Trousers",      price = 900 },
	{ id = "navy_trousers",      kind = "pants", assetId = 615086376,  name = "Midnight Navy Trousers",  price = 1000 },
	{ id = "tux_trousers",       kind = "pants", assetId = 488531519,  name = "Dress Trousers",          price = 1500 },
	{ id = "onyx_trousers",      kind = "pants", assetId = 483684411,  name = "Onyx Trousers",           price = 1200 },
	{ id = "royal_trousers",     kind = "pants", assetId = 487371411,  name = "Royal Blue Trousers",     price = 1100 },
	{ id = "plaid_trousers",     kind = "pants", assetId = 8448224791, name = "Spruce Plaid Trousers",   price = 1200 },
	{ id = "brown_trousers",     kind = "pants", assetId = 8240771057, name = "Chocolate Trousers",      price = 1100 },
	{ id = "cobalt_trousers",    kind = "pants", assetId = 8448199966, name = "Cobalt Trousers",         price = 1000 },
	{ id = "pinstripe_trousers", kind = "pants", assetId = 1287087889, name = "Pinstripe Trousers",      price = 2500 },
	{ id = "wallst_trousers",    kind = "pants", assetId = 1280584069, name = "Wall Street Trousers",    price = 3000 },
	{ id = "grey_slacks",        kind = "pants", assetId = 557835866,  name = "Grey Wool Slacks",        price = 1200 },
	{ id = "protagonist_trousers", kind = "pants", assetId = 6403209366, name = "Charcoal Trousers",     price = 1500 },
}

-- skin tones and official Roblox hair for the display mannequins
local SKIN = {
	Color3.fromRGB(234, 184, 146), Color3.fromRGB(204, 142, 105), Color3.fromRGB(160, 104, 72),
	Color3.fromRGB(120, 78, 54), Color3.fromRGB(242, 206, 176), Color3.fromRGB(90, 58, 42),
}
local HAIR = { pal = 63690008, charmer = 376548738, spiked = 376524487, manga = 398672920 }
local AVIATORS = 376526673

Catalog.Looks = {
	{ id = "executive",   name = "The Executive",       shirt = "exec_jacket",      pants = "exec_trousers",      skin = SKIN[1], hair = HAIR.charmer },
	{ id = "midnight",    name = "Midnight Navy",       shirt = "navy_jacket",      pants = "navy_trousers",      skin = SKIN[3], hair = HAIR.manga },
	{ id = "black_tie",   name = "Black Tie",           shirt = "tux_jacket",       pants = "tux_trousers",       skin = SKIN[2], hair = HAIR.pal },
	{ id = "onyx",        name = "Onyx Three-Piece",    shirt = "onyx_waistcoat",   pants = "onyx_trousers",      skin = SKIN[4], hair = HAIR.charmer },
	{ id = "royal",       name = "Royal Blue",          shirt = "royal_jacket",     pants = "royal_trousers",     skin = SKIN[5], hair = HAIR.spiked },
	{ id = "spruce",      name = "Spruce Plaid",        shirt = "plaid_jacket",     pants = "plaid_trousers",     skin = SKIN[6], hair = HAIR.manga },
	{ id = "wallstreet",  name = "Wall Street",         shirt = "wallst_shirt",     pants = "wallst_trousers",    skin = SKIN[1], hair = HAIR.charmer, extra = AVIATORS },
	{ id = "pinstripe",   name = "Pinstripe",           shirt = "pinstripe_jacket", pants = "pinstripe_trousers", skin = SKIN[2], hair = HAIR.pal },
	{ id = "peacoat",     name = "Obsidian Peacoat",    shirt = "peacoat",          pants = "grey_slacks",        skin = SKIN[3], hair = HAIR.manga, extra = AVIATORS },
	{ id = "overcoat",    name = "Grey Overcoat",       shirt = "protagonist_coat", pants = "protagonist_trousers", skin = SKIN[5], hair = HAIR.pal },
	{ id = "chocolate",   name = "Chocolate",           shirt = "brown_jacket",     pants = "brown_trousers",     skin = SKIN[4], hair = HAIR.spiked },
	{ id = "cobalt",      name = "Cobalt",              shirt = "cobalt_jacket",    pants = "cobalt_trousers",    skin = SKIN[6], hair = HAIR.charmer },
}

Catalog.LOOK_DISCOUNT = 0.10 -- buying both pieces together

-- old colour-tint items (pre-2026-10-17); equipped ones are refunded on load
Catalog.Legacy = {
	shirt_bone = 150, shirt_cream = 200, shirt_sage = 220, shirt_slate = 240, shirt_charcoal = 280, shirt_black = 320,
	pants_khaki = 180, pants_stone = 220, pants_olive = 230, pants_indigo = 240, pants_charcoal = 260, pants_black = 300,
}

local byId, lookById = {}, {}
for _, it in ipairs(Catalog.Items) do byId[it.id] = it end
for _, lk in ipairs(Catalog.Looks) do lookById[lk.id] = lk end
Catalog.ById = byId

function Catalog.GetItem(id) return byId[id] end
function Catalog.GetLook(id) return lookById[id] end

-- price to complete a look given what the player already owns (discount only when buying both)
function Catalog.LookPrice(look, owned)
	owned = owned or {}
	local s, p = byId[look.shirt], byId[look.pants]
	local need, total = 0, 0
	if not owned[look.shirt] then need += 1; total += s.price end
	if not owned[look.pants] then need += 1; total += p.price end
	if need == 2 then total = math.floor(total * (1 - Catalog.LOOK_DISCOUNT) / 10 + 0.5) * 10 end
	return total
end

return Catalog
