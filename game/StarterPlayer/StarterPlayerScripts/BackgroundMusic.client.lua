-- BackgroundMusic — two layers on join:
--   1. Soundtrack (rbxassetid://89577400293082) is the SFX bed: always looping, loud.
--   2. PLAYLIST (QuietAmbition default, Skyline alt) is the phone music layer.
-- The phone music app controls only layer 2; the Soundtrack SFX never stops.
local TweenService = game:GetService("TweenService")

local SOUNDTRACK_NAME = "Soundtrack"
local PLAYLIST = {
	{ name = "QuietAmbition", title = "Quiet Ambition", artist = "Ambient" },
	{ name = "Skyline",       title = "Skyline",        artist = "Cinematic" },
}
local SFX_VOLUME   = 0.3   -- Soundtrack (the SFX bed; user 2026-10-19: 0.3, was 1.6 / 0.9 / 0.6)
local MUSIC_VOLUME = 0.45  -- Phone playlist (layered on top)
local FADE = 1.5

local function getSound(name)
	local s = workspace:FindFirstChild(name)
	return (s and s:IsA("Sound")) and s or nil
end

local soundtrack = getSound(SOUNDTRACK_NAME)
local state = {
	musicPlaying = true,
	musicVolume = MUSIC_VOLUME,
	current = "Quiet Ambition",
	currentArtist = "Ambient",
	currentName = "QuietAmbition",
	musicSound = nil,
}

local function fadeTo(s, target, dur)
	if not s then return end
	TweenService:Create(s, TweenInfo.new(dur or FADE), { Volume = target }):Play()
end

local function startSoundtrack()
	if not soundtrack then return end
	soundtrack.Looped = true
	soundtrack.Volume = 0
	soundtrack:Play()
	fadeTo(soundtrack, SFX_VOLUME, FADE)
end

local function playMusicEntry(entry)
	-- Stop any previous music layer track first.
	if state.musicSound and state.musicSound ~= getSound(entry.name) then
		local old = state.musicSound
		fadeTo(old, 0, 0.8)
		task.delay(0.8, function() if old then old:Stop() end end)
	end
	local s = getSound(entry.name)
	if not s then return end
	s.Looped = true
	s.Volume = 0
	s.TimePosition = 0
	s:Play()
	state.musicSound = s
	state.current = entry.title
	state.currentArtist = entry.artist
	state.currentName = entry.name
	if state.musicPlaying then fadeTo(s, state.musicVolume, FADE) end
end

_G.bloxfunMusic = {
	getCurrent = function() return state.current, state.currentArtist end,
	isPlaying = function() return state.musicPlaying end,
	playlist = PLAYLIST,
	setPlaying = function(v)
		state.musicPlaying = v
		local s = state.musicSound
		if not s then
			if v then playMusicEntry(PLAYLIST[1]) end   -- first press of play in the phone app
			return
		end
		if v then
			s:Resume()
			fadeTo(s, state.musicVolume, 0.5)
		else
			s:Pause()
		end
	end,
	toggle = function() _G.bloxfunMusic.setPlaying(not state.musicPlaying); return state.musicPlaying end,
	next = function()
		local idx
		for i, e in ipairs(PLAYLIST) do if e.name == state.currentName then idx = i; break end end
		local nextIdx = ((idx or 0) % #PLAYLIST) + 1
		state.musicPlaying = true
		playMusicEntry(PLAYLIST[nextIdx])
	end,
	playByName = function(sname)
		for _, e in ipairs(PLAYLIST) do
			if e.name == sname then
				state.musicPlaying = true
				playMusicEntry(e)
				return
			end
		end
	end,
	setVolume = function(v)
		state.musicVolume = math.clamp(v, 0, 1)
		if state.musicSound and state.musicPlaying then state.musicSound.Volume = state.musicVolume end
	end,
}

-- 2026-10-19 (user): no music in your ears. The phone playlist only plays when you press play; the "sound effects"
-- bed starts once the welcome screen (ReplicatedFirst.WelcomeScreen) is gone.
state.musicPlaying = false
-- the user's wind + rain "sound effects" bed (workspace.Soundtrack) starts once the welcome screen is gone (keep it on)
if _G.TCWelcomeDone then task.spawn(startSoundtrack) else _G.TCWelcomeDoneHook = startSoundtrack end
