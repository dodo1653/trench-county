-- CafeRadio (ServerScriptService, 2026-10-19): the old wooden radio on Trench Cafe's back counter plays our own cozy
-- tracks (sound/music/radio.py) on a loop. Music only ever comes from places like this (no music in your ears).
-- The sound is made to sound like a small cheap speaker in the room: low and high ends cut, a little grit; it rolls
-- off with distance. StarterPlayerScripts.CafeRadioClient muffles it further when you're outside the cafe.
local SS = game:GetService("ServerStorage")
local CS = game:GetService("CollectionService")

-- our own take-2 tracks (sound/music/compose2.py: real sampled instruments from GeneralUser GS, our compositions).
local TRACKS = {
	"rbxassetid://96216356339601",    -- Sunday Paper (fingerpicked guitar, upright, brushes)
	"rbxassetid://99676594895861",    -- Window Seat (Rhodes, nylon guitar, light swing)
	"rbxassetid://122352972614595",   -- Last Train Home (piano + guitar waltz)
}
local GAP = 2.5                         -- seconds of quiet between songs

local cafe = workspace:WaitForChild("World"):WaitForChild("InternetCafe")
local tpl = SS:WaitForChild("CafeAssets"):WaitForChild("Shell")
local F
for _, t in ipairs(tpl:GetChildren()) do
	local w = cafe:WaitForChild("Shell"):FindFirstChild(t.Name)
	if w and w:IsA("BasePart") and t:GetAttribute("Local") then F = w.CFrame * t:GetAttribute("Local"):Inverse(); break end
end
local function W(x, y, z) return F * Vector3.new(-x, z, y) end

-- the radio on the back counter (marble top at blender z 4.45), right end, angled a little toward the room
local Assets = SS:WaitForChild("JobAssets")
local cf = CFrame.new(W(18.9, 31.7, 4.45)) * F.Rotation * CFrame.Angles(0, math.rad(-14), 0)
local radio = Instance.new("Model"); radio.Name = "CafeRadio"
for _, t in ipairs(Assets:GetChildren()) do
	if t.Name:sub(1, 5) == "Radio" then
		local p = t:Clone(); p.CFrame = cf * t:GetAttribute("Local"); p:SetAttribute("Local", nil)
		p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false
		p.Parent = radio
	end
end
local speaker = Instance.new("Part")
speaker.Name = "Speaker"; speaker.Size = Vector3.new(0.3, 0.3, 0.3); speaker.Transparency = 1
speaker.Anchored = true; speaker.CanCollide = false; speaker.CanQuery = false; speaker.CanTouch = false
speaker.CFrame = cf * CFrame.new(0.3, 0.5, -0.45)          -- behind the cloth grille
speaker.Parent = radio
local glow = Instance.new("PointLight")
glow.Color = Color3.fromRGB(255, 196, 120); glow.Brightness = 0.6; glow.Range = 3.5; glow.Shadows = false
glow.Parent = speaker
local old = cafe:FindFirstChild("CafeRadio"); if old then old:Destroy() end
radio.Parent = cafe

local sound = Instance.new("Sound")
sound.Name = "RadioMusic"; sound.Volume = 0.55
sound.RollOffMode = Enum.RollOffMode.InverseTapered
sound.RollOffMinDistance = 7; sound.RollOffMaxDistance = 75
sound.Parent = speaker
local eq = Instance.new("EqualizerSoundEffect")
eq.Name = "SmallSpeaker"; eq.LowGain = -14; eq.MidGain = 1; eq.HighGain = -11
eq.Priority = 1
eq.Parent = sound
local grit = Instance.new("DistortionSoundEffect")
grit.Name = "Grit"; grit.Level = 0.14; grit.Priority = 2
grit.Parent = sound
CS:AddTag(sound, "WorldMusic")

-- loop through the tracks in a shuffled order
task.spawn(function()
	local order = {}
	while true do
		if #order == 0 then
			for i = 1, #TRACKS do order[i] = i end
			for i = #order, 2, -1 do local j = math.random(i); order[i], order[j] = order[j], order[i] end
		end
		sound.SoundId = TRACKS[table.remove(order, 1)]
		sound.TimePosition = 0
		if not sound.IsLoaded then sound.Loaded:Wait() end
		sound:Play()
		sound.Ended:Wait()
		task.wait(GAP)
	end
end)
