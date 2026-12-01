-- SoundBank: RBXfun's own synthesized audio (rbxfun-assets/sound/synth.mjs), packed into three sprite sheets.
-- Each sound is a region of a sheet, played with Sound.PlaybackRegion (one-shots) or LoopRegion (loops).
-- Sheet ids are filled in once the sheets are uploaded; until then every call quietly returns nil.
local HttpService = game:GetService("HttpService")
local Debris = game:GetService("Debris")
local Bank = {}
Bank.ids = { guns = "rbxassetid://73062264950924", car = "rbxassetid://92068280057386", world = "rbxassetid://96437132639141",
	-- per-engine sheets (rbxfun-assets/sound/engines.mjs): real firing orders, exhaust pipe resonance, mufflers; plus car effects
	car_i4 = "rbxassetid://77325029470376", car_i6t = "rbxassetid://100660067499834", car_v12 = "rbxassetid://70754312885941", carfx = "rbxassetid://111108640821110" }   -- uploaded + approved 2026-10-17, granted to the universe
Bank.sheets = HttpService:JSONDecode([[{"guns":{"regions":{"glock17":{"start":0.05,"stop":1.75},"mp5":{"start":2,"stop":3.55},"akm":{"start":3.8,"stop":6.25},"m4a1":{"start":6.5,"stop":8.8},"m60":{"start":9.05,"stop":11.95},"reload_rifle":{"start":12.2,"stop":14.05},"reload_pistol":{"start":14.3,"stop":15.75},"dry":{"start":16,"stop":16.7},"equip":{"start":16.95,"stop":18.48},"bandage":{"start":18.73,"stop":19.93},"medkit":{"start":20.18,"stop":21.08},"equip_rifle":{"start":21.33,"stop":22.86},"equip_pistol":{"start":23.11,"stop":24.38},"equip_item":{"start":24.63,"stop":25.23}}},"car":{"regions":{"on_1000":{"start":0.05,"stop":1.61,"loop":true,"rpm":1000},"off_1000":{"start":1.86,"stop":3.42,"loop":true,"rpm":1000},"on_2000":{"start":3.67,"stop":5.29,"loop":true,"rpm":2000},"off_2000":{"start":5.54,"stop":7.16,"loop":true,"rpm":2000},"on_3000":{"start":7.41,"stop":9.01,"loop":true,"rpm":3000},"off_3000":{"start":9.26,"stop":10.86,"loop":true,"rpm":3000},"on_4500":{"start":11.11,"stop":12.71,"loop":true,"rpm":4500},"off_4500":{"start":12.96,"stop":14.56,"loop":true,"rpm":4500},"on_6000":{"start":14.81,"stop":16.41,"loop":true,"rpm":6000},"off_6000":{"start":16.66,"stop":18.26,"loop":true,"rpm":6000},"on_7500":{"start":18.51,"stop":20.11,"loop":true,"rpm":7500},"off_7500":{"start":20.36,"stop":21.96,"loop":true,"rpm":7500},"on_8500":{"start":22.21,"stop":23.8053,"loop":true,"rpm":8500},"off_8500":{"start":24.0553,"stop":25.6506,"loop":true,"rpm":8500},"starter":{"start":25.9006,"stop":27.5006},"horn":{"start":27.7506,"stop":28.9506},"shift":{"start":29.2006,"stop":29.9506},"skid":{"start":30.2006,"stop":32.2006,"loop":true}}},"world":{"regions":{"pump_motor":{"start":0.05,"stop":2.05,"loop":true},"pump_bell":{"start":2.3,"stop":3.8},"nozzle_take":{"start":4.05,"stop":5},"nozzle_hang":{"start":5.25,"stop":6.2},"nozzle_insert":{"start":6.45,"stop":7.4},"shutoff":{"start":7.65,"stop":8.5}}}}]])

do
	local extra = HttpService:JSONDecode([[{"car_i4":{"regions":{"on_800":{"start":0.05,"stop":3.05,"loop":true,"rpm":800},"off_800":{"start":3.25,"stop":6.25,"loop":true,"rpm":800},"on_1500":{"start":6.45,"stop":9.49,"loop":true,"rpm":1500},"off_1500":{"start":9.69,"stop":12.73,"loop":true,"rpm":1500},"on_2500":{"start":12.93,"stop":15.954,"loop":true,"rpm":2500},"off_2500":{"start":16.154,"stop":19.178,"loop":true,"rpm":2500},"on_3500":{"start":19.378,"stop":22.3951,"loop":true,"rpm":3500},"off_3500":{"start":22.5951,"stop":25.6123,"loop":true,"rpm":3500},"on_4500":{"start":25.8123,"stop":28.7989,"loop":true,"rpm":4500},"off_4500":{"start":28.9989,"stop":31.9856,"loop":true,"rpm":4500},"on_5500":{"start":32.1856,"stop":35.1965,"loop":true,"rpm":5500},"off_5500":{"start":35.3965,"stop":38.4074,"loop":true,"rpm":5500},"on_6500":{"start":38.6074,"stop":41.5982,"loop":true,"rpm":6500},"off_6500":{"start":41.7982,"stop":44.789,"loop":true,"rpm":6500},"on_7300":{"start":44.989,"stop":47.9972,"loop":true,"rpm":7300},"off_7300":{"start":48.1972,"stop":51.2054,"loop":true,"rpm":7300}}},"car_i6t":{"regions":{"on_800":{"start":0.05,"stop":3.05,"loop":true,"rpm":800},"off_800":{"start":3.25,"stop":6.25,"loop":true,"rpm":800},"on_1500":{"start":6.45,"stop":9.49,"loop":true,"rpm":1500},"off_1500":{"start":9.69,"stop":12.73,"loop":true,"rpm":1500},"on_2500":{"start":12.93,"stop":15.954,"loop":true,"rpm":2500},"off_2500":{"start":16.154,"stop":19.178,"loop":true,"rpm":2500},"on_3500":{"start":19.378,"stop":22.3951,"loop":true,"rpm":3500},"off_3500":{"start":22.5951,"stop":25.6123,"loop":true,"rpm":3500},"on_4500":{"start":25.8123,"stop":28.7989,"loop":true,"rpm":4500},"off_4500":{"start":28.9989,"stop":31.9856,"loop":true,"rpm":4500},"on_5500":{"start":32.1856,"stop":35.1965,"loop":true,"rpm":5500},"off_5500":{"start":35.3965,"stop":38.4074,"loop":true,"rpm":5500},"on_6500":{"start":38.6074,"stop":41.5982,"loop":true,"rpm":6500},"off_6500":{"start":41.7982,"stop":44.789,"loop":true,"rpm":6500},"on_7200":{"start":44.989,"stop":47.989,"loop":true,"rpm":7200},"off_7200":{"start":48.189,"stop":51.189,"loop":true,"rpm":7200}}},"car_v12":{"regions":{"on_900":{"start":0.05,"stop":3.1167,"loop":true,"rpm":900},"off_900":{"start":3.3167,"stop":6.3833,"loop":true,"rpm":900},"on_1800":{"start":6.5833,"stop":9.5833,"loop":true,"rpm":1800},"off_1800":{"start":9.7833,"stop":12.7833,"loop":true,"rpm":1800},"on_2800":{"start":12.9833,"stop":15.9833,"loop":true,"rpm":2800},"off_2800":{"start":16.1833,"stop":19.1833,"loop":true,"rpm":2800},"on_3800":{"start":19.3833,"stop":22.3833,"loop":true,"rpm":3800},"off_3800":{"start":22.5833,"stop":25.5833,"loop":true,"rpm":3800},"on_4800":{"start":25.7833,"stop":28.7833,"loop":true,"rpm":4800},"off_4800":{"start":28.9833,"stop":31.9833,"loop":true,"rpm":4800},"on_5800":{"start":32.1833,"stop":35.1833,"loop":true,"rpm":5800},"off_5800":{"start":35.3833,"stop":38.3833,"loop":true,"rpm":5800},"on_7000":{"start":38.5833,"stop":41.5833,"loop":true,"rpm":7000},"off_7000":{"start":41.7833,"stop":44.7833,"loop":true,"rpm":7000},"on_8400":{"start":44.9833,"stop":47.9833,"loop":true,"rpm":8400},"off_8400":{"start":48.1833,"stop":51.1833,"loop":true,"rpm":8400}}},"carfx":{"regions":{"pop1":{"start":0.05,"stop":0.4},"pop2":{"start":0.6,"stop":0.95},"pop3":{"start":1.15,"stop":1.5},"bov":{"start":1.7,"stop":2.6},"spool":{"start":2.8,"stop":4.6,"loop":true},"starter":{"start":4.8,"stop":6.2},"skid":{"start":6.4,"stop":9.1,"loop":true},"road":{"start":9.3,"stop":12,"loop":true},"shift":{"start":12.2,"stop":12.55},"horn":{"start":12.75,"stop":13.85}}}}]])
	for k, v in pairs(extra) do Bank.sheets[k] = v end
end

-- make(sheet, name, parent, props) -> Sound (not playing), or nil when the sheet isn't uploaded
function Bank.make(sheet, name, parent, props)
	local id = Bank.ids[sheet]
	local r = Bank.sheets[sheet] and Bank.sheets[sheet].regions[name]
	if not id or not r then return nil end
	local s = Instance.new("Sound")
	s.Name = name
	s.SoundId = id
	s.PlaybackRegionsEnabled = true
	s.PlaybackRegion = NumberRange.new(r.start, r.stop)
	if r.loop then s.Looped = true; s.LoopRegion = NumberRange.new(r.start, r.stop) end
	s.RollOffMode = Enum.RollOffMode.InverseTapered
	s.RollOffMinDistance = 8; s.RollOffMaxDistance = 160
	for k, v in pairs(props or {}) do s[k] = v end
	s.Parent = parent
	return s
end

-- play(sheet, name, parent, volume, pitch): fire-and-forget one-shot
function Bank.play(sheet, name, parent, volume, pitch)
	local s = Bank.make(sheet, name, parent, { Volume = volume or 0.6, PlaybackSpeed = pitch or 1 })
	if not s then return nil end
	s:Play()
	local r = Bank.sheets[sheet].regions[name]
	Debris:AddItem(s, (r.stop - r.start) / (pitch or 1) + 0.5)
	return s
end

-- engine loops sorted by rpm for crossfading: { {rpm=, on=name, off=name}, ... }
function Bank.engineSteps(sheet)
	sheet = (sheet and Bank.sheets[sheet]) and sheet or "car"
	local steps = {}
	for name, r in pairs(Bank.sheets[sheet].regions) do
		if r.rpm and name:sub(1, 3) == "on_" then table.insert(steps, { rpm = r.rpm, on = name, off = "off_" .. r.rpm }) end
	end
	table.sort(steps, function(a, b) return a.rpm < b.rpm end)
	return steps
end

-- casino / luxury / modern pump sheet (synth.mjs "casino"; uploaded 2026-10-17, granted)
Bank.ids.casino = "rbxassetid://86959350634543"
Bank.sheets.casino = HttpService:JSONDecode([==[{"regions":{"card_slide":{"start":0.05,"stop":0.27},"card_flip":{"start":0.52,"stop":0.64},"chip":{"start":0.89,"stop":1.07},"chip_stack":{"start":1.32,"stop":1.77},"reel_spin":{"start":2.02,"stop":3.22,"loop":true},"reel_stop":{"start":3.47,"stop":3.77},"win":{"start":4.02,"stop":7.42},"glint":{"start":7.67,"stop":10.17},"ball_roll":{"start":10.42,"stop":12.42,"loop":true},"ball_drop":{"start":12.67,"stop":13.97},"fuel_flow":{"start":14.22,"stop":16.22,"loop":true},"hose_snap":{"start":16.47,"stop":17.37}}}]==])


-- vehicle damage sheet (synth.mjs "damage"; uploaded 2026-10-18, granted)
Bank.ids.damage = "rbxassetid://105808291788904"
Bank.sheets.damage = HttpService:JSONDecode([==[{"regions":{"bullet_metal1":{"start":0.05,"stop":1.025},"bullet_metal2":{"start":1.275,"stop":2.25},"bullet_metal3":{"start":2.5,"stop":3.475},"bullet_glass":{"start":3.725,"stop":4.325},"glass_shatter":{"start":4.575,"stop":6.175},"tyre_pop":{"start":6.425,"stop":9.425},"rim_scrape":{"start":9.675,"stop":11.175,"loop":true},"explosion":{"start":11.425,"stop":19.525},"fire_loop":{"start":19.775,"stop":22.775,"loop":true}}}]==])

-- car effects v2 (engines.mjs, 2026-10-19): the carfx sheet plus the indicator relay "tick" / "tock" (appended, so the
-- other regions are where they were). Separate key until it clears moderation; then carfx can point at it too.
Bank.ids.carfx2 = "rbxassetid://72342701325441"
Bank.sheets.carfx2 = HttpService:JSONDecode([==[{"regions":{"pop1":{"start":0.05,"stop":0.4},"pop2":{"start":0.6,"stop":0.95},"pop3":{"start":1.15,"stop":1.5},"bov":{"start":1.7,"stop":2.6},"spool":{"start":2.8,"stop":4.6,"loop":true},"starter":{"start":4.8,"stop":6.2},"skid":{"start":6.4,"stop":9.1,"loop":true},"road":{"start":9.3,"stop":12,"loop":true},"shift":{"start":12.2,"stop":12.55},"horn":{"start":12.75,"stop":13.85},"tick":{"start":14.05,"stop":14.14},"tock":{"start":14.34,"stop":14.43}}}]==])
-- 2026-10-19: every replacement made today (synth v2 / v3, then the real-recording sheets guns 122591684810674,
-- damage 83361868576061, glass 115580430538625) was rejected by the user. Guns and damage are back on their original
-- sheets; the "glass" sheet points at the original damage sheet's glass regions.
Bank.ids.glass = Bank.ids.damage
Bank.sheets.glass = HttpService:JSONDecode([==[{"regions":{"shatter_big":{"start":4.575,"stop":6.175},"shatter_small":{"start":4.575,"stop":6.175},"bullet_glass":{"start":3.725,"stop":4.325}}}]==])
return Bank