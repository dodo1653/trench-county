-- WeaponCatalog: guns + healing items. Shared by WeaponService (server, authoritative) and CombatClient.
-- Prices are in $ (the in-game dollar wallet).
-- hold: "rifle" (stock to the shoulder, left hand on the foregrip) / "pistol" (two-handed, arms out).
-- ads: field of view while aiming down sights. recoil = { up (deg), side (deg), recover per second }.
local Catalog = {}

Catalog.Items = {
	{ id = "glock17", name = "Glock 17", kind = "gun", class = "Pistol", hold = "pistol", price = 1500,
	  damage = 24, rpm = 420, auto = false, mag = 17, reload = 1.5, range = 280, spread = 0.9, pellets = 1, ads = 55,
	  recoil = { up = 1.6, side = 0.5, recover = 9 } },
	{ id = "mp5", name = "MP5", kind = "gun", class = "SMG", hold = "rifle", price = 9000,
	  damage = 18, rpm = 800, auto = true, mag = 30, reload = 2.0, range = 260, spread = 1.4, pellets = 1, ads = 50,
	  recoil = { up = 0.65, side = 0.35, recover = 10 } },
	{ id = "akm", name = "AKM", kind = "gun", class = "Rifle", hold = "rifle", price = 18000,
	  damage = 31, rpm = 600, auto = true, mag = 30, reload = 2.4, range = 420, spread = 1.1, pellets = 1, ads = 48,
	  recoil = { up = 1.25, side = 0.6, recover = 7 } },
	{ id = "m4a1", name = "M4A1", kind = "gun", class = "Rifle", hold = "rifle", price = 24000,
	  damage = 27, rpm = 750, auto = true, mag = 30, reload = 2.1, range = 440, spread = 0.8, pellets = 1, ads = 42,
	  recoil = { up = 0.85, side = 0.4, recover = 9 } },
	{ id = "m60", name = "M60", kind = "gun", class = "LMG", hold = "rifle", price = 60000,
	  damage = 34, rpm = 550, auto = true, mag = 100, reload = 4.6, range = 480, spread = 1.6, pellets = 1, ads = 50,
	  recoil = { up = 1.1, side = 0.8, recover = 6 }, heavy = true },
	{ id = "bandage", name = "Bandage", kind = "heal", price = 120, heal = 25, useTime = 3.0, stack = 10 },
	{ id = "medkit", name = "Med Kit", kind = "heal", price = 650, heal = 100, useTime = 6.0, stack = 3 },
}

-- old ids (pre-2026-10-17 saves): mapped to the closest new gun; the rest are refunded at their old price
Catalog.Legacy = {
	compact9 = { to = "glock17" }, smg9 = { to = "mp5" }, carbine = { to = "m4a1" },
	revolver44 = { refund = 3500 }, pump12 = { refund = 6000 }, gold50 = { refund = 75000 },
}

-- Audio ids are filled in once our own sounds are uploaded (left empty = silent, never a borrowed sound)
Catalog.Sounds = {   -- regions of our own synthesized sound sheet (ReplicatedStorage.SoundBank)
	shot = { glock17 = "guns:glock17", mp5 = "guns:mp5", akm = "guns:akm", m4a1 = "guns:m4a1", m60 = "guns:m60" },
	reload = "guns:reload_rifle", reloadPistol = "guns:reload_pistol", empty = "guns:dry", equip = "guns:equip_rifle", equipPistol = "guns:equip_pistol", equipItem = "guns:equip_item",
	heal = "guns:bandage", medkit = "guns:medkit",
	-- each gun its own real reload and equip (2026-10-19, user: the shared reload was "irrelevant to the gun")
	reloadByOff = { akm = "guns:reload_akm", m4a1 = "guns:reload_m4", mp5 = "guns:reload_mp5", m60 = "guns:reload_m60", glock17 = "guns:reload_glock" },
	equipByOff = { akm = "guns:equip_akm", m4a1 = "guns:equip_m4", mp5 = "guns:equip_mp5", m60 = "guns:equip_m60", glock17 = "guns:equip_pistol" },
}

Catalog.KILL_POINTS = 100

local byId = {}
for i, w in ipairs(Catalog.Items) do w.order = i; byId[w.id] = w end
Catalog.ById = byId
function Catalog.Get(id) return byId[id] end

return Catalog
