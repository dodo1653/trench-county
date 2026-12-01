-- LuxuryCatalog: flex items sold in the new town (AUREUM). Chains are worn on the Torso, cases carried in the right hand.
-- Meshes: ServerStorage.LuxuryMeshes (rbxfun-assets/blender/luxury.py). Ownership: playerData.ownedLuxury; worn: data.luxChain / data.luxCase.
local C = {}
C.items = {
	{ id = "chain_rope",   kind = "chain", name = "Rope Chain",        price = 12000,  parts = { "RopeGold" },                           blurb = "Twisted gold rope, hand finished." },
	{ id = "chain_cuban",  kind = "chain", name = "Cuban Link",        price = 25000,  parts = { "CubanGold" },                          blurb = "Heavy flat links in polished gold." },
	{ id = "chain_tennis", kind = "chain", name = "Iced Tennis Chain", price = 75000,  parts = { "TennisSilver", "TennisStone" },         blurb = "A single row of set stones." },
	{ id = "chain_coin",   kind = "chain", name = "Gold Coin Pendant", price = 150000, parts = { "CoinChain", "CoinGold", "CoinFace" },  blurb = "A struck gold coin on a long link chain." },
	{ id = "case_leather", kind = "case",  name = "Leather Briefcase", price = 8000,   parts = { "LeatherBody", "LeatherTrim", "CaseGrip" }, blurb = "Saddle leather with brass hardware." },
	{ id = "case_alu",     kind = "case",  name = "Aluminium Case",    price = 18000,  parts = { "AluBody", "AluTrim", "CaseGrip" },        blurb = "Ribbed aluminium, twin locks." },
	{ id = "case_vault",   kind = "case",  name = "Black Vault Case",  price = 40000,  parts = { "VaultBody", "VaultTrim", "CaseGrip" },    blurb = "Matte black with gold corners." },
}
C.byId = {}
for _, it in ipairs(C.items) do C.byId[it.id] = it end
return C
