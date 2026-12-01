-- WorldMusic (ServerScriptService, 2026-10-19): music lives in places, never in your ears. Every building with something
-- to do gets its own source inside it, playing its own mood (our own tracks, sound/music/compose2.py), on a
-- shuffled loop that starts at a random point so the town doesn't play in sync.
--   style "lounge"  ceiling speakers in a nicer room: gentle top cut, fills the room
--   style "radio"   a cheap radio on a shelf: low and high ends cut, a little grit
-- Each source sits near the top of the building's InteriorVolume, is tagged WorldMusic, and
-- StarterPlayerScripts.CafeRadioClient muffles it when you're outside that building. Trench Cafe has its own radio
-- prop (ServerScriptService.CafeRadio).
local CS = game:GetService("CollectionService")

-- our own tracks (sound/music/compose2.py): SP Sunday Paper, WS Window Seat, LT Last Train Home, QP quiet piano
local SP, WS, LT, QP = 96216356339601, 99676594895861, 122352972614595, 113706932266988
local SOURCES = {
	{ building = "Monarch", style = "lounge", volume = 0.5, tracks = { WS, LT } },
	{ building = "Aureum", style = "lounge", volume = 0.4, tracks = { QP, LT } },
	{ building = "Greys", style = "lounge", volume = 0.42, tracks = { QP, LT } },
	{ building = "RBXMotors", style = "lounge", volume = 0.45, tracks = { WS, QP } },       -- VELLANO showroom
	{ building = "Bank", style = "lounge", volume = 0.3, tracks = { QP } },
	{ building = "Garage", style = "radio", volume = 0.55, tracks = { SP, WS } },
	{ building = "LibertyArms", style = "radio", volume = 0.45, tracks = { SP, LT } },
	{ building = "NewTownStation", style = "radio", volume = 0.45, tracks = { SP, WS } },
	{ building = "GasStation", style = "radio", volume = 0.45, tracks = { SP, LT } },
}

local function volumeOf(model)
	for _, v in ipairs(CS:GetTagged("InteriorVolume")) do
		if v:IsA("BasePart") and v:IsDescendantOf(model) then return v end
	end
end

local function styleIt(sound, style)
	local eq = Instance.new("EqualizerSoundEffect")
	eq.Priority = 1
	if style == "radio" then
		eq.Name = "SmallSpeaker"; eq.LowGain = -14; eq.MidGain = 1; eq.HighGain = -11
		local grit = Instance.new("DistortionSoundEffect")
		grit.Name = "Grit"; grit.Level = 0.12; grit.Priority = 2; grit.Parent = sound
	else
		eq.Name = "CeilingSpeakers"; eq.LowGain = -3; eq.MidGain = 0; eq.HighGain = -5
		local room = Instance.new("ReverbSoundEffect")
		room.Name = "Room"; room.DecayTime = 1.3; room.Density = 0.8; room.Diffusion = 0.8; room.DryLevel = -1; room.WetLevel = -14; room.Priority = 2
		room.Parent = sound
	end
	eq.Parent = sound
end

local world = workspace:WaitForChild("World")
for _, src in ipairs(SOURCES) do
	task.spawn(function()
		local building = world:WaitForChild(src.building, 30)
		local vol = building and volumeOf(building)
		if not vol then warn("[WorldMusic] no InteriorVolume in " .. src.building); return end
		local old = building:FindFirstChild("MusicSpeaker"); if old then old:Destroy() end
		local sp = Instance.new("Part")
		sp.Name = "MusicSpeaker"; sp.Size = Vector3.new(0.4, 0.4, 0.4); sp.Transparency = 1
		sp.Anchored = true; sp.CanCollide = false; sp.CanQuery = false; sp.CanTouch = false
		sp.CFrame = vol.CFrame * CFrame.new(0, vol.Size.Y / 2 - 2, 0)
		sp.Parent = building
		local s = Instance.new("Sound")
		s.Name = "Music"; s.Volume = src.volume
		s.RollOffMode = Enum.RollOffMode.InverseTapered
		local reach = math.max(vol.Size.X, vol.Size.Z)
		s.RollOffMinDistance = reach * 0.45; s.RollOffMaxDistance = reach * 2.2
		s.Parent = sp
		styleIt(s, src.style)
		CS:AddTag(s, "WorldMusic")
		local order = {}
		local first = true
		while s.Parent do
			if #order == 0 then
				for i = 1, #src.tracks do order[i] = src.tracks[i] end
				for i = #order, 2, -1 do local j = math.random(i); order[i], order[j] = order[j], order[i] end
			end
			s.SoundId = "rbxassetid://" .. table.remove(order, 1)
			if not s.IsLoaded then
				local t0 = os.clock()
				while not s.IsLoaded and os.clock() - t0 < 15 do task.wait(0.25) end
			end
			if s.IsLoaded then
				s.TimePosition = first and math.random() * s.TimeLength * 0.8 or 0
				first = false
				s:Play()
				s.Ended:Wait()
			end
			task.wait(3)
		end
	end)
end
