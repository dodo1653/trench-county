-- CoinHead: the website's Roblox-head coin icons (rbxfun-repo/js/art.js head()), rendered in game from
-- layered images (rbxfun-assets/ui/heads: build.mjs + Edge screenshots). Each coin's existing iconSeed /
-- iconHue pick a tile colour, skin, face and hair deterministically, so a coin always looks the same.
--   CoinHead.render(frame, seed, hue1, hue2)  -- fills `frame` (children are named Identicon*)
local CoinHead = {}

local IMG = {
	head_base = 113238213567427, head_top = 123879700378262,
	face_smile = 72677974384208, face_grin = 133731029139974, face_smug = 80769571922234, face_wow = 124836229542290,
	face_oof = 73743187834367, face_shades = 105654009301397, face_money = 132118471492775,
	hair_spiky = 70512331806739, hair_cap = 115669482245649, hair_bacon = 109608024963646, hair_tophat = 71931567599408,
	hair_tophat_band = 121698924291468, hair_crown = 93818167653197,
}
local function hex(h) return Color3.fromRGB(tonumber(h:sub(2, 3), 16), tonumber(h:sub(4, 5), 16), tonumber(h:sub(6, 7), 16)) end
local BGS = { "#3d8bff", "#ff5a52", "#ff9f43", "#19a64b", "#8e67ff", "#ffc933", "#0e2155", "#4b505e", "#e8392f", "#13a8a8" }
local SKINS = { "#ffd9b8", "#f5cd30", "#c68b59", "#8a5a3c", "#e3e6ec", "#4ed8be", "#ffb3c7", "#9ad0ff" }
local FACES = { "smile", "grin", "smug", "wow", "oof", "shades", "money", "smile" }
local HAIRS = { "none", "spiky", "cap", "bacon", "tophat", "none", "spiky", "cap", "bacon", "crown" }
local HAIR_COLS = { "#1b1e27", "#8a4b2a", "#7a4cff", "#e8392f", "#3d8bff" }

-- 2026-10-21 (user): an optional picked image instead of the generated head. A pick is stored in the coin's normal
-- iconSeed, in a reserved range at the top: PICK_BASE + glyph * 16 + background, so the server, saves and every
-- renderer stay as they were. Glyphs: 64 game-icons.net silhouettes (CC BY 3.0, rbxfun-assets/CREDITS.md) in one
-- 8 x 8 sheet of 128 px cells (ui/out/coin_glyphs.png); backgrounds: the head tiles' colours.
CoinHead.PICK_BASE = 2147479552        -- 2^31 - 4096
CoinHead.GLYPH_SHEET = "rbxassetid://132034499852046"
CoinHead.GLYPHS = 64
CoinHead.BGS = BGS
-- 2026-10-24 (user): the official coin ($TC, Trench County) shows its logo
-- everywhere a coin head is drawn. One reserved seed past the picker's glyphs; RealCoins gives it to the home coin.
CoinHead.HOME_SEED = CoinHead.PICK_BASE + 4000
CoinHead.HOME_IMAGE = "rbxassetid://126685974473101"   -- the official coin image (thumbs/final/tc_coin_official.png, user 2026-10-24)
function CoinHead.bgColor(i) return hex(BGS[(i % #BGS) + 1]) end
function CoinHead.pickSeed(glyph, bg) return CoinHead.PICK_BASE + (glyph % 256) * 16 + (bg % 16) end
function CoinHead.decodePick(seed)
	seed = tonumber(seed)
	if seed and seed >= CoinHead.PICK_BASE and seed < CoinHead.PICK_BASE + 4096 then
		local v = math.floor(seed - CoinHead.PICK_BASE)
		return math.floor(v / 16) % CoinHead.GLYPHS, v % 16
	end
end
function CoinHead.glyph(parent, g, z)
	local im = Instance.new("ImageLabel")
	im.Name = "IdenticonGlyph"; im.BackgroundTransparency = 1
	im.AnchorPoint = Vector2.new(0.5, 0.5); im.Position = UDim2.fromScale(0.5, 0.52); im.Size = UDim2.fromScale(0.7, 0.7)
	im.Image = CoinHead.GLYPH_SHEET; im.ImageRectSize = Vector2.new(128, 128)
	im.ImageRectOffset = Vector2.new((g % 8) * 128, math.floor(g / 8) * 128)
	im.ImageColor3 = Color3.fromRGB(252, 250, 244); im.ScaleType = Enum.ScaleType.Fit; im.ZIndex = z or 1
	im.Parent = parent
	return im
end

function CoinHead.look(seed, hue1, hue2)
	seed = math.floor(tonumber(seed) or 1)
	local rng = Random.new(seed)
	local h1 = math.floor(((tonumber(hue1) or 0) % 360) / 36) + 1
	local look = {
		bg = BGS[((h1 - 1) % #BGS) + 1],
		skin = SKINS[rng:NextInteger(1, #SKINS)],
		face = FACES[rng:NextInteger(1, #FACES)],
		hair = HAIRS[rng:NextInteger(1, #HAIRS)],
		hairColor = HAIR_COLS[((math.floor((tonumber(hue2) or 0) / 72)) % #HAIR_COLS) + 1],
	}
	return look
end

function CoinHead.render(parent, seed, hue1, hue2)
	if not parent then return end
	for _, child in ipairs(parent:GetChildren()) do
		if child.Name:sub(1, 9) == "Identicon" then child:Destroy() end
	end
	local z = parent.ZIndex or 1
	if tonumber(seed) == CoinHead.HOME_SEED then
		local im = Instance.new("ImageLabel")
		im.Name = "IdenticonHome"; im.Size = UDim2.fromScale(1, 1); im.BorderSizePixel = 0; im.ZIndex = z
		im.BackgroundColor3 = Color3.fromRGB(28, 30, 36); im.Image = CoinHead.HOME_IMAGE; im.ScaleType = Enum.ScaleType.Crop
		local corner = Instance.new("UICorner"); corner.CornerRadius = UDim.new(0.23, 0); corner.Parent = im
		im.Parent = parent
		return { home = true }
	end
	local pg, pbg = CoinHead.decodePick(seed)
	if pg then
		local tile = Instance.new("Frame")
		tile.Name = "IdenticonBG"; tile.Size = UDim2.fromScale(1, 1); tile.BorderSizePixel = 0; tile.ZIndex = z
		tile.BackgroundColor3 = CoinHead.bgColor(pbg); tile.Parent = parent
		local corner = Instance.new("UICorner"); corner.CornerRadius = UDim.new(0.23, 0); corner.Parent = tile
		local gr = Instance.new("UIGradient"); gr.Rotation = 90
		gr.Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(205, 205, 210)); gr.Parent = tile
		CoinHead.glyph(parent, pg, z + 1)
		return { picked = pg, bg = pbg }
	end
	local look = CoinHead.look(seed, hue1, hue2)
	local tile = Instance.new("Frame")
	tile.Name = "IdenticonBG"
	tile.Size = UDim2.fromScale(1, 1)
	tile.BackgroundColor3 = hex(look.bg)
	tile.BorderSizePixel = 0
	tile.ZIndex = z
	tile.Parent = parent
	local corner = Instance.new("UICorner"); corner.CornerRadius = UDim.new(0.23, 0); corner.Parent = tile
	local n = 0
	local function layer(key, tint)
		n += 1
		local im = Instance.new("ImageLabel")
		im.Name = "IdenticonL" .. n
		im.BackgroundTransparency = 1
		im.Size = UDim2.fromScale(1, 1)
		im.Image = "rbxassetid://" .. IMG[key]
		im.ImageColor3 = tint or Color3.new(1, 1, 1)
		im.ScaleType = Enum.ScaleType.Fit
		im.ZIndex = z + n
		im.Parent = parent
	end
	layer("head_base", hex(look.skin))
	layer("head_top")
	layer("face_" .. look.face)
	if look.hair == "crown" then layer("hair_crown")
	elseif look.hair ~= "none" then
		layer("hair_" .. look.hair, hex(look.hairColor))
		if look.hair == "tophat" then layer("hair_tophat_band") end
	end
	return look
end

return CoinHead
