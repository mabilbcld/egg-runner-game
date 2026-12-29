--!strict
-- Distinct, name-accurate 2D illustrated portraits for all 42 animals in Egg Runner.
-- Built from scalable Roblox UI primitives so every animal looks unmistakably like its name
-- at any size (Egg preview, Egg inspect modal, Hatch modal, Pets tab, and 3D Companion tags).

local AnimalIcons = {}

local function part(
	parent: Instance,
	x: number,
	y: number,
	w: number,
	h: number,
	color: Color3,
	rot: number?,
	cornerScale: number?,
	z: number?
): Frame
	local f = Instance.new("Frame")
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Position = UDim2.fromScale(x, y)
	f.Size = UDim2.fromScale(w, h)
	f.BackgroundColor3 = color
	f.BorderSizePixel = 0
	if rot and rot ~= 0 then
		f.Rotation = rot
	end
	if z then
		f.ZIndex = z
	end
	f.Parent = parent
	if cornerScale and cornerScale > 0 then
		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(cornerScale, 0)
		c.Parent = f
	end
	return f
end

local function oval(parent: Instance, x: number, y: number, w: number, h: number, color: Color3, rot: number?, z: number?): Frame
	return part(parent, x, y, w, h, color, rot, 0.5, z)
end

local function eyes(parent: Instance, y: number, spread: number, size: number, z: number, irisColor: Color3?)
	local col = irisColor or Color3.fromRGB(15, 23, 42)
	for _, side in ipairs({ -1, 1 }) do
		local ex = 0.5 + side * spread
		oval(parent, ex, y, size, size, col, 0, z)
		oval(parent, ex - size * 0.18, y - size * 0.18, size * 0.34, size * 0.34, Color3.new(1, 1, 1), 0, z + 1)
	end
end

local function felineBase(
	c: Frame,
	fur: Color3,
	innerEar: Color3,
	muzzle: Color3,
	nose: Color3,
	eyeCol: Color3,
	z: number
)
	-- Pointed triangular-rounded ears
	for _, side in ipairs({ -1, 1 }) do
		part(c, 0.5 + side * 0.25, 0.26, 0.22, 0.26, fur, side * 18, 0.22, z + 1)
		part(c, 0.5 + side * 0.25, 0.27, 0.12, 0.15, innerEar, side * 18, 0.22, z + 2)
	end
	-- Head
	oval(c, 0.5, 0.54, 0.68, 0.60, fur, 0, z + 3)
	-- Muzzle & nose
	oval(c, 0.5, 0.65, 0.30, 0.20, muzzle, 0, z + 4)
	oval(c, 0.5, 0.60, 0.12, 0.08, nose, 0, z + 5)
	eyes(c, 0.49, 0.15, 0.11, z + 5, eyeCol)
end

local function birdBase(c: Frame, headCol: Color3, neckCol: Color3, beakCol: Color3, beakLen: number, z: number, eyeCol: Color3?)
	-- Rounded body/neck at bottom
	oval(c, 0.5, 0.78, 0.52, 0.38, neckCol, 0, z + 1)
	-- Head
	oval(c, 0.48, 0.46, 0.48, 0.46, headCol, 0, z + 3)
	-- Beak pointing right
	part(c, 0.66 + beakLen * 0.35, 0.50, beakLen, 0.14, beakCol, 10, 0.25, z + 4)
	-- Eye
	oval(c, 0.55, 0.42, 0.11, 0.11, eyeCol or Color3.fromRGB(15, 23, 42), 0, z + 5)
	oval(c, 0.53, 0.40, 0.038, 0.038, Color3.new(1, 1, 1), 0, z + 6)
end

local DRAWERS: { [string]: (Frame, number) -> () } = {
	-- ==================== COMMON EGG ====================
	["Snail"] = function(c, z)
		local body = Color3.fromRGB(224, 190, 140)
		local shell = Color3.fromRGB(194, 102, 46)
		local swirl = Color3.fromRGB(124, 52, 18)
		-- Soft slug body
		oval(c, 0.52, 0.76, 0.74, 0.22, body, 0, z + 2)
		oval(c, 0.23, 0.66, 0.20, 0.26, body, -15, z + 2)
		-- Eye stalks
		part(c, 0.18, 0.48, 0.05, 0.20, body, -18, 0.4, z + 1)
		part(c, 0.27, 0.48, 0.05, 0.20, body, 8, 0.4, z + 1)
		oval(c, 0.16, 0.39, 0.08, 0.08, Color3.fromRGB(15, 23, 42), 0, z + 3)
		oval(c, 0.28, 0.39, 0.08, 0.08, Color3.fromRGB(15, 23, 42), 0, z + 3)
		-- Spiral shell
		oval(c, 0.62, 0.52, 0.50, 0.48, shell, 0, z + 3)
		oval(c, 0.62, 0.52, 0.32, 0.30, swirl, 0, z + 4)
		oval(c, 0.62, 0.52, 0.18, 0.17, shell, 0, z + 5)
		oval(c, 0.62, 0.52, 0.07, 0.07, swirl, 0, z + 6)
	end,

	["Chicken"] = function(c, z)
		local white = Color3.fromRGB(248, 250, 252)
		local red = Color3.fromRGB(220, 38, 38)
		local beak = Color3.fromRGB(245, 158, 11)
		-- Small red comb
		oval(c, 0.44, 0.20, 0.12, 0.14, red, 0, z + 1)
		oval(c, 0.53, 0.22, 0.11, 0.12, red, 0, z + 1)
		-- Head & chest
		oval(c, 0.50, 0.52, 0.58, 0.56, white, 0, z + 2)
		-- Wattle & beak
		oval(c, 0.50, 0.72, 0.14, 0.16, red, 0, z + 3)
		part(c, 0.50, 0.61, 0.18, 0.14, beak, 45, 0.2, z + 4)
		eyes(c, 0.47, 0.14, 0.10, z + 5)
	end,

	["Cat"] = function(c, z)
		local fur = Color3.fromRGB(245, 158, 66)
		local stripe = Color3.fromRGB(180, 83, 9)
		felineBase(c, fur, Color3.fromRGB(251, 182, 206), Color3.fromRGB(254, 243, 199), Color3.fromRGB(244, 114, 182), Color3.fromRGB(22, 163, 74), z)
		-- Cute tabby forehead stripes & whiskers
		part(c, 0.50, 0.32, 0.06, 0.13, stripe, 0, 0.3, z + 4)
		part(c, 0.41, 0.34, 0.05, 0.10, stripe, -15, 0.3, z + 4)
		part(c, 0.59, 0.34, 0.05, 0.10, stripe, 15, 0.3, z + 4)
		for _, side in ipairs({ -1, 1 }) do
			part(c, 0.5 + side * 0.28, 0.62, 0.18, 0.03, Color3.fromRGB(254, 243, 199), side * -6, 0.5, z + 6)
			part(c, 0.5 + side * 0.28, 0.68, 0.18, 0.03, Color3.fromRGB(254, 243, 199), side * 8, 0.5, z + 6)
		end
	end,

	["Dog"] = function(c, z)
		local coat = Color3.fromRGB(217, 154, 86)
		local ear = Color3.fromRGB(146, 84, 34)
		local muzzle = Color3.fromRGB(254, 243, 199)
		-- Floppy hanging dog ears
		for _, side in ipairs({ -1, 1 }) do
			oval(c, 0.5 + side * 0.33, 0.54, 0.22, 0.44, ear, side * 14, z + 1)
		end
		oval(c, 0.50, 0.50, 0.62, 0.58, coat, 0, z + 2)
		oval(c, 0.50, 0.63, 0.34, 0.24, muzzle, 0, z + 3)
		oval(c, 0.50, 0.57, 0.15, 0.10, Color3.fromRGB(24, 24, 27), 0, z + 4)
		-- Happy pink tongue
		oval(c, 0.50, 0.72, 0.11, 0.11, Color3.fromRGB(244, 114, 182), 0, z + 4)
		eyes(c, 0.45, 0.14, 0.11, z + 5)
	end,

	["Rabbit"] = function(c, z)
		local white = Color3.fromRGB(248, 250, 252)
		local pink = Color3.fromRGB(249, 168, 212)
		-- Tall upright bunny ears
		for _, side in ipairs({ -1, 1 }) do
			oval(c, 0.5 + side * 0.15, 0.27, 0.17, 0.44, white, side * 8, z + 1)
			oval(c, 0.5 + side * 0.15, 0.28, 0.08, 0.30, pink, side * 8, z + 2)
		end
		oval(c, 0.50, 0.64, 0.60, 0.52, white, 0, z + 3)
		oval(c, 0.50, 0.68, 0.11, 0.08, pink, 0, z + 5)
		eyes(c, 0.59, 0.14, 0.10, z + 5)
	end,

	["Horse"] = function(c, z)
		local brown = Color3.fromRGB(139, 82, 42)
		local mane = Color3.fromRGB(45, 25, 14)
		local blaze = Color3.fromRGB(248, 250, 252)
		-- Dark mane tuft + upright ears
		oval(c, 0.50, 0.20, 0.22, 0.18, mane, 0, z + 1)
		for _, side in ipairs({ -1, 1 }) do
			part(c, 0.5 + side * 0.20, 0.22, 0.13, 0.22, brown, side * 12, 0.3, z + 2)
		end
		-- Long horse head & muzzle
		oval(c, 0.50, 0.46, 0.50, 0.46, brown, 0, z + 3)
		oval(c, 0.50, 0.72, 0.36, 0.34, Color3.fromRGB(168, 108, 62), 0, z + 4)
		part(c, 0.50, 0.50, 0.09, 0.36, blaze, 0, 0.4, z + 5)
		-- Nostrils
		oval(c, 0.42, 0.76, 0.06, 0.05, mane, 0, z + 5)
		oval(c, 0.58, 0.76, 0.06, 0.05, mane, 0, z + 5)
		eyes(c, 0.44, 0.15, 0.10, z + 5)
	end,

	-- ==================== UNCOMMON EGG ====================
	["Rooster"] = function(c, z)
		local headCol = Color3.fromRGB(234, 88, 12)
		local neckCol = Color3.fromRGB(15, 118, 110)
		local red = Color3.fromRGB(220, 38, 38)
		local beak = Color3.fromRGB(250, 204, 21)
		-- Tall proud 3-peak red rooster comb
		oval(c, 0.36, 0.20, 0.14, 0.20, red, -18, z + 1)
		oval(c, 0.47, 0.15, 0.15, 0.24, red, 0, z + 1)
		oval(c, 0.58, 0.20, 0.13, 0.18, red, 18, z + 1)
		birdBase(c, headCol, neckCol, beak, 0.24, z, Color3.fromRGB(15, 23, 42))
		-- Prominent red wattle
		oval(c, 0.62, 0.64, 0.14, 0.20, red, 12, z + 5)
	end,

	["Tortoise"] = function(c, z)
		local green = Color3.fromRGB(74, 155, 74)
		local shell = Color3.fromRGB(120, 82, 42)
		local scute = Color3.fromRGB(168, 124, 68)
		-- Sturdy legs & head sticking out left
		part(c, 0.34, 0.78, 0.14, 0.18, green, 0, 0.3, z + 1)
		part(c, 0.70, 0.78, 0.14, 0.18, green, 0, 0.3, z + 1)
		oval(c, 0.20, 0.62, 0.24, 0.22, green, 0, z + 2)
		oval(c, 0.16, 0.59, 0.06, 0.06, Color3.fromRGB(15, 23, 42), 0, z + 4)
		-- Domed shell with hexagonal scutes
		oval(c, 0.56, 0.56, 0.62, 0.48, shell, 0, z + 3)
		part(c, 0.56, 0.72, 0.62, 0.12, Color3.fromRGB(196, 158, 96), 0, 0.3, z + 4)
		oval(c, 0.56, 0.48, 0.22, 0.18, scute, 0, z + 4)
		oval(c, 0.40, 0.58, 0.16, 0.14, scute, 0, z + 4)
		oval(c, 0.72, 0.58, 0.16, 0.14, scute, 0, z + 4)
	end,

	["Pigeon"] = function(c, z)
		local grey = Color3.fromRGB(148, 163, 184)
		local body = Color3.fromRGB(100, 116, 139)
		birdBase(c, grey, body, Color3.fromRGB(71, 85, 105), 0.20, z, Color3.fromRGB(234, 88, 12))
		-- Signature iridescent green & purple neck bands
		part(c, 0.48, 0.66, 0.38, 0.08, Color3.fromRGB(16, 185, 129), 0, 0.4, z + 4)
		part(c, 0.48, 0.73, 0.44, 0.07, Color3.fromRGB(168, 85, 247), 0, 0.4, z + 4)
		-- White cere at beak base
		oval(c, 0.67, 0.47, 0.09, 0.07, Color3.fromRGB(248, 250, 252), 0, z + 5)
	end,

	["Wild Cat"] = function(c, z)
		local fur = Color3.fromRGB(120, 113, 108)
		local dark = Color3.fromRGB(41, 37, 36)
		felineBase(c, fur, Color3.fromRGB(168, 162, 158), Color3.fromRGB(214, 211, 209), Color3.fromRGB(68, 64, 60), Color3.fromRGB(234, 179, 8), z)
		-- Rugged wild tabby stripes
		for _, sx in ipairs({ 0.40, 0.50, 0.60 }) do
			part(c, sx, 0.34, 0.05, 0.16, dark, 0, 0.3, z + 4)
		end
		for _, side in ipairs({ -1, 1 }) do
			part(c, 0.5 + side * 0.24, 0.56, 0.16, 0.05, dark, side * -12, 0.3, z + 5)
		end
	end,

	["Lynx"] = function(c, z)
		local fur = Color3.fromRGB(196, 170, 138)
		local black = Color3.fromRGB(24, 24, 27)
		-- Signature tall black ear tufts!
		for _, side in ipairs({ -1, 1 }) do
			part(c, 0.5 + side * 0.28, 0.13, 0.07, 0.16, black, side * 14, 0.3, z + 2)
			-- Flared lynx cheek ruffs
			part(c, 0.5 + side * 0.32, 0.62, 0.22, 0.18, Color3.fromRGB(228, 212, 190), side * 28, 0.25, z + 2)
		end
		felineBase(c, fur, Color3.fromRGB(241, 212, 198), Color3.fromRGB(245, 236, 224), Color3.fromRGB(153, 84, 72), Color3.fromRGB(245, 158, 11), z)
	end,

	["Jaguar"] = function(c, z)
		local gold = Color3.fromRGB(217, 148, 42)
		local dark = Color3.fromRGB(36, 24, 14)
		felineBase(c, gold, Color3.fromRGB(168, 102, 28), Color3.fromRGB(254, 243, 199), Color3.fromRGB(69, 39, 14), Color3.fromRGB(250, 204, 21), z)
		-- Iconic Jaguar rosette rings (dark ring with warm center)
		for _, pos in ipairs({ { 0.36, 0.38 }, { 0.64, 0.38 }, { 0.28, 0.56 }, { 0.72, 0.56 } }) do
			oval(c, pos[1], pos[2], 0.12, 0.12, dark, 0, z + 4)
			oval(c, pos[1], pos[2], 0.06, 0.06, Color3.fromRGB(180, 110, 24), 0, z + 5)
		end
	end,

	-- ==================== RARE EGG ====================
	["Sparrow"] = function(c, z)
		local crown = Color3.fromRGB(146, 86, 48)
		local cheek = Color3.fromRGB(238, 224, 200)
		local bib = Color3.fromRGB(41, 37, 36)
		birdBase(c, crown, cheek, Color3.fromRGB(92, 64, 51), 0.16, z)
		-- White cheek patch & dark sparrow bib
		oval(c, 0.45, 0.52, 0.26, 0.20, cheek, 0, z + 4)
		oval(c, 0.56, 0.72, 0.22, 0.18, bib, 0, z + 3)
	end,

	["Woodpecker"] = function(c, z)
		local black = Color3.fromRGB(24, 24, 27)
		local white = Color3.fromRGB(248, 250, 252)
		local crimson = Color3.fromRGB(220, 38, 38)
		-- Bright red woodpecker crest!
		part(c, 0.34, 0.24, 0.26, 0.18, crimson, -24, 0.35, z + 4)
		oval(c, 0.46, 0.26, 0.24, 0.16, crimson, 0, z + 4)
		-- Black-and-white plumage + long sharp chiseling beak
		birdBase(c, black, black, Color3.fromRGB(148, 163, 184), 0.34, z, Color3.fromRGB(250, 204, 21))
		part(c, 0.46, 0.52, 0.32, 0.10, white, 8, 0.4, z + 4)
		part(c, 0.44, 0.76, 0.14, 0.26, white, 0, 0.4, z + 3)
	end,

	["Crow"] = function(c, z)
		local jet = Color3.fromRGB(20, 22, 28)
		local sheen = Color3.fromRGB(51, 65, 85)
		birdBase(c, jet, jet, Color3.fromRGB(71, 85, 105), 0.30, z, Color3.fromRGB(248, 250, 252))
		-- Glossy blue-black highlight on crown & black pupil
		oval(c, 0.42, 0.34, 0.22, 0.10, sheen, -12, z + 4)
		oval(c, 0.55, 0.42, 0.055, 0.055, Color3.fromRGB(15, 23, 42), 0, z + 6)
	end,

	["Hyena"] = function(c, z)
		local tan = Color3.fromRGB(184, 152, 108)
		local dark = Color3.fromRGB(54, 42, 32)
		-- Signature rounded hyena ears!
		for _, side in ipairs({ -1, 1 }) do
			oval(c, 0.5 + side * 0.27, 0.28, 0.22, 0.22, tan, 0, z + 1)
			oval(c, 0.5 + side * 0.27, 0.28, 0.12, 0.12, dark, 0, z + 2)
		end
		oval(c, 0.50, 0.54, 0.62, 0.56, tan, 0, z + 3)
		-- Dark hyena snout & spots
		oval(c, 0.50, 0.67, 0.32, 0.24, dark, 0, z + 4)
		oval(c, 0.36, 0.42, 0.08, 0.08, dark, 0, z + 4)
		oval(c, 0.64, 0.42, 0.08, 0.08, dark, 0, z + 4)
		oval(c, 0.50, 0.34, 0.07, 0.07, dark, 0, z + 4)
		eyes(c, 0.48, 0.14, 0.10, z + 5, Color3.fromRGB(245, 158, 11))
	end,

	["Wolf"] = function(c, z)
		local grey = Color3.fromRGB(100, 116, 139)
		local white = Color3.fromRGB(226, 232, 240)
		local dark = Color3.fromRGB(30, 41, 59)
		-- Tall pointed wolf ears
		for _, side in ipairs({ -1, 1 }) do
			part(c, 0.5 + side * 0.22, 0.22, 0.18, 0.28, grey, side * 12, 0.2, z + 1)
			part(c, 0.5 + side * 0.22, 0.24, 0.09, 0.16, dark, side * 12, 0.2, z + 2)
		end
		oval(c, 0.50, 0.52, 0.64, 0.56, grey, 0, z + 3)
		-- White cheek ruff & tapered wolf snout
		oval(c, 0.50, 0.64, 0.56, 0.30, white, 0, z + 4)
		oval(c, 0.50, 0.68, 0.24, 0.22, white, 0, z + 5)
		oval(c, 0.50, 0.65, 0.12, 0.08, Color3.fromRGB(15, 23, 42), 0, z + 6)
		eyes(c, 0.47, 0.14, 0.11, z + 6, Color3.fromRGB(250, 204, 21))
	end,

	["Tiger"] = function(c, z)
		local orange = Color3.fromRGB(249, 115, 22)
		local black = Color3.fromRGB(24, 24, 27)
		felineBase(c, orange, Color3.fromRGB(254, 215, 170), Color3.fromRGB(248, 250, 252), Color3.fromRGB(244, 114, 182), Color3.fromRGB(250, 204, 21), z)
		-- Bold black tiger stripes on forehead and cheeks
		part(c, 0.50, 0.30, 0.07, 0.16, black, 0, 0.3, z + 4)
		part(c, 0.39, 0.33, 0.06, 0.14, black, -18, 0.3, z + 4)
		part(c, 0.61, 0.33, 0.06, 0.14, black, 18, 0.3, z + 4)
		for _, side in ipairs({ -1, 1 }) do
			part(c, 0.5 + side * 0.27, 0.52, 0.18, 0.055, black, side * -10, 0.3, z + 5)
			part(c, 0.5 + side * 0.26, 0.61, 0.16, 0.055, black, side * 8, 0.3, z + 5)
		end
	end,

	-- ==================== EPIC EGG ====================
	["Gecko"] = function(c, z)
		local lime = Color3.fromRGB(132, 204, 22)
		local spot = Color3.fromRGB(249, 115, 22)
		-- Big gecko head & tapered snout
		oval(c, 0.50, 0.50, 0.62, 0.52, lime, 0, z + 2)
		oval(c, 0.50, 0.70, 0.36, 0.26, lime, 0, z + 2)
		oval(c, 0.50, 0.34, 0.10, 0.10, spot, 0, z + 3)
		oval(c, 0.35, 0.62, 0.08, 0.08, spot, 0, z + 3)
		oval(c, 0.65, 0.62, 0.08, 0.08, spot, 0, z + 3)
		-- Big bulging golden gecko eyes with vertical slits
		for _, side in ipairs({ -1, 1 }) do
			oval(c, 0.5 + side * 0.20, 0.44, 0.20, 0.20, Color3.fromRGB(250, 204, 21), 0, z + 4)
			part(c, 0.5 + side * 0.20, 0.44, 0.045, 0.14, Color3.fromRGB(15, 23, 42), 0, 0.4, z + 5)
		end
	end,

	["Crocodile"] = function(c, z)
		local green = Color3.fromRGB(34, 139, 64)
		local dark = Color3.fromRGB(20, 83, 45)
		-- Raised brow ridges with eyes on top
		for _, side in ipairs({ -1, 1 }) do
			oval(c, 0.5 + side * 0.17, 0.34, 0.18, 0.18, green, 0, z + 2)
			oval(c, 0.5 + side * 0.17, 0.34, 0.09, 0.09, Color3.fromRGB(250, 204, 21), 0, z + 3)
			part(c, 0.5 + side * 0.17, 0.34, 0.03, 0.08, Color3.fromRGB(15, 23, 42), 0, 0.4, z + 4)
		end
		-- Long toothy snout
		part(c, 0.50, 0.54, 0.72, 0.28, green, 0, 0.3, z + 3)
		part(c, 0.50, 0.67, 0.68, 0.14, dark, 0, 0.25, z + 3)
		-- Sharp white teeth
		for _, tx in ipairs({ 0.28, 0.42, 0.58, 0.72 }) do
			part(c, tx, 0.66, 0.07, 0.10, Color3.fromRGB(248, 250, 252), 45, 0.1, z + 4)
		end
	end,

	["Rhino"] = function(c, z)
		local grey = Color3.fromRGB(100, 116, 139)
		local ivory = Color3.fromRGB(241, 245, 249)
		-- Small rounded rhino ears
		for _, side in ipairs({ -1, 1 }) do
			oval(c, 0.5 + side * 0.26, 0.30, 0.14, 0.16, grey, side * 18, z + 1)
		end
		-- Heavy armored head
		part(c, 0.50, 0.56, 0.62, 0.54, grey, 0, 0.35, z + 2)
		-- Signature big front horn + smaller second horn!
		part(c, 0.50, 0.62, 0.16, 0.28, ivory, 0, 0.35, z + 5)
		part(c, 0.50, 0.42, 0.10, 0.14, ivory, 0, 0.35, z + 4)
		eyes(c, 0.50, 0.20, 0.09, z + 4)
	end,

	["Kangaroo"] = function(c, z)
		local rust = Color3.fromRGB(194, 112, 54)
		local cream = Color3.fromRGB(254, 243, 199)
		-- Tall oval kangaroo ears
		for _, side in ipairs({ -1, 1 }) do
			oval(c, 0.5 + side * 0.18, 0.25, 0.16, 0.38, rust, side * 16, z + 1)
			oval(c, 0.5 + side * 0.18, 0.26, 0.08, 0.24, cream, side * 16, z + 2)
		end
		-- Slender kangaroo face & long nose
		oval(c, 0.50, 0.54, 0.46, 0.48, rust, 0, z + 3)
		oval(c, 0.50, 0.72, 0.26, 0.24, cream, 0, z + 4)
		oval(c, 0.50, 0.70, 0.12, 0.09, Color3.fromRGB(41, 37, 36), 0, z + 5)
		eyes(c, 0.49, 0.13, 0.10, z + 5)
	end,

	["Anaconda"] = function(c, z)
		local olive = Color3.fromRGB(77, 124, 15)
		local blotch = Color3.fromRGB(36, 48, 16)
		local tongue = Color3.fromRGB(239, 68, 68)
		-- Coiled snake body behind head
		oval(c, 0.52, 0.72, 0.66, 0.28, olive, 0, z + 1)
		oval(c, 0.36, 0.72, 0.14, 0.10, blotch, 0, z + 2)
		oval(c, 0.64, 0.72, 0.14, 0.10, blotch, 0, z + 2)
		-- Triangular serpent head
		oval(c, 0.50, 0.42, 0.46, 0.40, olive, 0, z + 3)
		oval(c, 0.50, 0.34, 0.14, 0.10, blotch, 0, z + 4)
		-- Forked red tongue
		part(c, 0.50, 0.64, 0.045, 0.14, tongue, 0, 0.3, z + 4)
		part(c, 0.46, 0.71, 0.04, 0.08, tongue, 30, 0.3, z + 4)
		part(c, 0.54, 0.71, 0.04, 0.08, tongue, -30, 0.3, z + 4)
		eyes(c, 0.42, 0.13, 0.10, z + 5, Color3.fromRGB(250, 204, 21))
	end,

	["Cheetah"] = function(c, z)
		local paleGold = Color3.fromRGB(250, 204, 92)
		local black = Color3.fromRGB(24, 24, 27)
		felineBase(c, paleGold, Color3.fromRGB(217, 160, 56), Color3.fromRGB(254, 249, 195), black, Color3.fromRGB(180, 83, 9), z)
		-- Signature Cheetah black tear-marks from eyes to mouth!
		for _, side in ipairs({ -1, 1 }) do
			part(c, 0.5 + side * 0.11, 0.60, 0.045, 0.18, black, side * 12, 0.4, z + 6)
		end
		-- Small solid black cheetah dots
		for _, pos in ipairs({ { 0.38, 0.34 }, { 0.50, 0.30 }, { 0.62, 0.34 }, { 0.28, 0.54 }, { 0.72, 0.54 } }) do
			oval(c, pos[1], pos[2], 0.06, 0.06, black, 0, z + 4)
		end
	end,

	-- ==================== LEGENDARY EGG ====================
	["Spider"] = function(c, z)
		local black = Color3.fromRGB(24, 24, 27)
		local red = Color3.fromRGB(239, 68, 68)
		-- 8 splayed spider legs
		for _, side in ipairs({ -1, 1 }) do
			for idx, ang in ipairs({ -36, -12, 12, 36 }) do
				part(c, 0.5 + side * 0.32, 0.34 + idx * 0.09, 0.32, 0.055, black, side * ang, 0.4, z + 1)
			end
		end
		-- Abdomen + cephalothorax + red hourglass mark
		oval(c, 0.50, 0.40, 0.42, 0.38, black, 0, z + 2)
		part(c, 0.50, 0.40, 0.12, 0.14, red, 45, 0.1, z + 3)
		oval(c, 0.50, 0.66, 0.30, 0.26, Color3.fromRGB(39, 39, 42), 0, z + 3)
		-- 4 glowing red spider eyes
		for _, ex in ipairs({ 0.40, 0.47, 0.53, 0.60 }) do
			oval(c, ex, 0.68, 0.06, 0.06, red, 0, z + 4)
		end
	end,

	["Wild Boar"] = function(c, z)
		local brown = Color3.fromRGB(92, 60, 40)
		local snout = Color3.fromRGB(168, 120, 96)
		local tusk = Color3.fromRGB(248, 250, 252)
		for _, side in ipairs({ -1, 1 }) do
			part(c, 0.5 + side * 0.26, 0.28, 0.15, 0.18, brown, side * 24, 0.3, z + 1)
		end
		oval(c, 0.50, 0.52, 0.66, 0.56, brown, 0, z + 2)
		oval(c, 0.50, 0.64, 0.34, 0.24, snout, 0, z + 3)
		oval(c, 0.43, 0.64, 0.06, 0.08, Color3.fromRGB(45, 25, 14), 0, z + 4)
		oval(c, 0.57, 0.64, 0.06, 0.08, Color3.fromRGB(45, 25, 14), 0, z + 4)
		-- Two upward-curving ivory tusks!
		for _, side in ipairs({ -1, 1 }) do
			part(c, 0.5 + side * 0.22, 0.64, 0.08, 0.22, tusk, side * 22, 0.4, z + 5)
		end
		eyes(c, 0.44, 0.16, 0.09, z + 4)
	end,

	["Bear"] = function(c, z)
		local brown = Color3.fromRGB(120, 72, 36)
		local muzzle = Color3.fromRGB(214, 174, 128)
		-- Round bear ears
		for _, side in ipairs({ -1, 1 }) do
			oval(c, 0.5 + side * 0.27, 0.27, 0.22, 0.22, brown, 0, z + 1)
			oval(c, 0.5 + side * 0.27, 0.27, 0.11, 0.11, muzzle, 0, z + 2)
		end
		oval(c, 0.50, 0.54, 0.68, 0.62, brown, 0, z + 3)
		oval(c, 0.50, 0.64, 0.34, 0.26, muzzle, 0, z + 4)
		oval(c, 0.50, 0.58, 0.15, 0.10, Color3.fromRGB(24, 24, 27), 0, z + 5)
		eyes(c, 0.47, 0.15, 0.10, z + 5)
	end,

	["Elephant"] = function(c, z)
		local grey = Color3.fromRGB(148, 163, 184)
		local innerEar = Color3.fromRGB(203, 213, 225)
		local tusk = Color3.fromRGB(248, 250, 252)
		-- Huge flapping elephant ears!
		for _, side in ipairs({ -1, 1 }) do
			oval(c, 0.5 + side * 0.34, 0.48, 0.30, 0.44, grey, side * -8, z + 1)
			oval(c, 0.5 + side * 0.34, 0.48, 0.18, 0.30, innerEar, side * -8, z + 2)
		end
		oval(c, 0.50, 0.48, 0.52, 0.50, grey, 0, z + 3)
		-- Short tusks + long trunk
		for _, side in ipairs({ -1, 1 }) do
			part(c, 0.5 + side * 0.14, 0.69, 0.07, 0.18, tusk, side * -12, 0.4, z + 4)
		end
		part(c, 0.50, 0.72, 0.15, 0.32, grey, 0, 0.4, z + 5)
		eyes(c, 0.45, 0.13, 0.09, z + 5)
	end,

	["Mammoth"] = function(c, z)
		local shaggy = Color3.fromRGB(115, 62, 34)
		local crown = Color3.fromRGB(84, 42, 22)
		local tusk = Color3.fromRGB(254, 243, 199)
		-- High domed shaggy mammoth head & small ears
		oval(c, 0.50, 0.28, 0.44, 0.30, crown, 0, z + 2)
		oval(c, 0.50, 0.48, 0.54, 0.50, shaggy, 0, z + 3)
		part(c, 0.50, 0.68, 0.16, 0.32, shaggy, 0, 0.4, z + 4)
		-- GIANT sweeping upward-curving woolly mammoth tusks!
		for _, side in ipairs({ -1, 1 }) do
			part(c, 0.5 + side * 0.24, 0.74, 0.24, 0.09, tusk, side * -28, 0.4, z + 5)
			part(c, 0.5 + side * 0.35, 0.60, 0.10, 0.28, tusk, side * 14, 0.4, z + 5)
		end
		eyes(c, 0.46, 0.13, 0.09, z + 5)
	end,

	["Eagle"] = function(c, z)
		local white = Color3.fromRGB(248, 250, 252)
		local brown = Color3.fromRGB(92, 56, 28)
		local gold = Color3.fromRGB(250, 204, 21)
		birdBase(c, white, brown, gold, 0.26, z, Color3.fromRGB(245, 158, 11))
		-- Hooked eagle beak tip + fierce brow
		part(c, 0.84, 0.57, 0.10, 0.12, gold, 32, 0.3, z + 5)
		part(c, 0.55, 0.36, 0.16, 0.045, Color3.fromRGB(148, 163, 184), 14, 0.4, z + 6)
		oval(c, 0.55, 0.42, 0.05, 0.05, Color3.fromRGB(15, 23, 42), 0, z + 6)
	end,

	-- ==================== MYTHIC EGG ====================
	["Sheep"] = function(c, z)
		local wool = Color3.fromRGB(248, 250, 252)
		local face = Color3.fromRGB(51, 65, 85)
		-- Fluffy cloud of white wool puffs
		for _, pos in ipairs({
			{ 0.50, 0.24 }, { 0.32, 0.30 }, { 0.68, 0.30 },
			{ 0.22, 0.50 }, { 0.78, 0.50 },
			{ 0.32, 0.72 }, { 0.68, 0.72 }, { 0.50, 0.76 },
		}) do
			oval(c, pos[1], pos[2], 0.28, 0.28, wool, 0, z + 2)
		end
		-- Dark sheep face & droopy ears
		for _, side in ipairs({ -1, 1 }) do
			oval(c, 0.5 + side * 0.30, 0.52, 0.18, 0.11, face, side * 18, z + 3)
		end
		oval(c, 0.50, 0.54, 0.44, 0.46, face, 0, z + 4)
		oval(c, 0.50, 0.34, 0.30, 0.18, wool, 0, z + 5)
		eyes(c, 0.52, 0.11, 0.09, z + 5, Color3.fromRGB(248, 250, 252))
	end,

	["Fox"] = function(c, z)
		local orange = Color3.fromRGB(234, 88, 12)
		local white = Color3.fromRGB(248, 250, 252)
		local black = Color3.fromRGB(24, 24, 27)
		-- Large pointed black-tipped fox ears
		for _, side in ipairs({ -1, 1 }) do
			part(c, 0.5 + side * 0.24, 0.24, 0.20, 0.30, orange, side * 16, 0.2, z + 1)
			part(c, 0.5 + side * 0.26, 0.16, 0.12, 0.12, black, side * 16, 0.2, z + 2)
		end
		oval(c, 0.50, 0.52, 0.64, 0.50, orange, 0, z + 3)
		-- Crisp white fox cheeks & pointed nose
		oval(c, 0.35, 0.62, 0.32, 0.24, white, -14, z + 4)
		oval(c, 0.65, 0.62, 0.32, 0.24, white, 14, z + 4)
		oval(c, 0.50, 0.71, 0.13, 0.09, black, 0, z + 5)
		eyes(c, 0.50, 0.15, 0.10, z + 5)
	end,

	["Deer"] = function(c, z)
		local chestnut = Color3.fromRGB(180, 118, 66)
		local antler = Color3.fromRGB(214, 190, 152)
		local white = Color3.fromRGB(254, 243, 199)
		-- Slender forked V-antlers
		for _, side in ipairs({ -1, 1 }) do
			part(c, 0.5 + side * 0.14, 0.22, 0.055, 0.26, antler, side * 22, 0.4, z + 1)
			part(c, 0.5 + side * 0.24, 0.18, 0.045, 0.14, antler, side * 52, 0.4, z + 1)
			oval(c, 0.5 + side * 0.28, 0.40, 0.20, 0.12, chestnut, side * -18, z + 2)
		end
		oval(c, 0.50, 0.56, 0.50, 0.52, chestnut, 0, z + 3)
		oval(c, 0.50, 0.72, 0.26, 0.20, white, 0, z + 4)
		oval(c, 0.50, 0.69, 0.12, 0.08, Color3.fromRGB(41, 37, 36), 0, z + 5)
		eyes(c, 0.52, 0.13, 0.11, z + 5)
	end,

	["Gazelle"] = function(c, z)
		local sand = Color3.fromRGB(224, 180, 114)
		local horn = Color3.fromRGB(51, 51, 56)
		local white = Color3.fromRGB(248, 250, 252)
		-- Graceful tall lyre-shaped dark gazelle horns
		for _, side in ipairs({ -1, 1 }) do
			part(c, 0.5 + side * 0.12, 0.24, 0.055, 0.34, horn, side * 14, 0.4, z + 1)
			part(c, 0.5 + side * 0.16, 0.10, 0.045, 0.12, horn, side * -12, 0.4, z + 1)
			oval(c, 0.5 + side * 0.24, 0.44, 0.16, 0.10, sand, side * -20, z + 2)
		end
		oval(c, 0.50, 0.58, 0.42, 0.50, sand, 0, z + 3)
		-- Distinctive white-and-dark gazelle facial stripes
		for _, side in ipairs({ -1, 1 }) do
			part(c, 0.5 + side * 0.09, 0.62, 0.04, 0.24, white, 0, 0.4, z + 4)
			part(c, 0.5 + side * 0.14, 0.62, 0.035, 0.20, horn, 0, 0.4, z + 4)
		end
		oval(c, 0.50, 0.75, 0.12, 0.08, horn, 0, z + 5)
		eyes(c, 0.53, 0.12, 0.10, z + 5)
	end,

	["Lion"] = function(c, z)
		local mane = Color3.fromRGB(154, 72, 22)
		local tawny = Color3.fromRGB(234, 179, 72)
		-- Lush radial lion mane!
		for idx = 0, 7 do
			local ang = idx * (math.pi / 4)
			oval(c, 0.5 + math.cos(ang) * 0.26, 0.52 + math.sin(ang) * 0.26, 0.30, 0.30, mane, 0, z + 1)
		end
		oval(c, 0.50, 0.52, 0.54, 0.52, tawny, 0, z + 3)
		oval(c, 0.50, 0.63, 0.28, 0.20, Color3.fromRGB(254, 243, 199), 0, z + 4)
		oval(c, 0.50, 0.58, 0.14, 0.09, Color3.fromRGB(92, 46, 20), 0, z + 5)
		eyes(c, 0.47, 0.13, 0.10, z + 5)
	end,

	["T-Rex"] = function(c, z)
		local green = Color3.fromRGB(22, 163, 74)
		local dark = Color3.fromRGB(20, 83, 45)
		local tooth = Color3.fromRGB(248, 250, 252)
		-- Heavy boxy T-Rex skull & jaw facing right
		part(c, 0.48, 0.40, 0.64, 0.34, green, 0, 0.28, z + 3)
		part(c, 0.36, 0.64, 0.36, 0.34, dark, 0, 0.25, z + 2)
		part(c, 0.54, 0.66, 0.50, 0.16, green, 8, 0.28, z + 3)
		-- Jagged white T-Rex teeth
		for _, tx in ipairs({ 0.44, 0.56, 0.68 }) do
			part(c, tx, 0.58, 0.08, 0.11, tooth, 45, 0.1, z + 4)
		end
		-- Glowing fierce amber eye + nostril
		oval(c, 0.42, 0.36, 0.12, 0.12, Color3.fromRGB(250, 204, 21), 0, z + 5)
		part(c, 0.42, 0.36, 0.035, 0.09, Color3.fromRGB(15, 23, 42), 0, 0.4, z + 6)
		oval(c, 0.72, 0.36, 0.05, 0.05, dark, 0, z + 5)
	end,

	-- ==================== SECRET EGG ====================
	["Goat"] = function(c, z)
		local white = Color3.fromRGB(241, 245, 249)
		local horn = Color3.fromRGB(168, 146, 114)
		-- Backward-sweeping goat horns
		for _, side in ipairs({ -1, 1 }) do
			part(c, 0.5 + side * 0.15, 0.22, 0.09, 0.28, horn, side * 24, 0.4, z + 1)
			oval(c, 0.5 + side * 0.28, 0.44, 0.18, 0.10, white, side * 14, z + 2)
		end
		-- Elongated white goat face + goatee beard!
		oval(c, 0.50, 0.54, 0.46, 0.52, white, 0, z + 3)
		part(c, 0.50, 0.84, 0.14, 0.18, Color3.fromRGB(203, 213, 225), 0, 0.35, z + 2)
		oval(c, 0.50, 0.68, 0.12, 0.07, Color3.fromRGB(244, 114, 182), 0, z + 4)
		eyes(c, 0.49, 0.13, 0.10, z + 4, Color3.fromRGB(202, 138, 4))
	end,

	["Moose"] = function(c, z)
		local darkBrown = Color3.fromRGB(78, 48, 28)
		local snoutCol = Color3.fromRGB(108, 68, 40)
		local antler = Color3.fromRGB(214, 184, 138)
		-- Signature WIDE PALMATE (paddle-shaped) Moose antlers!
		for _, side in ipairs({ -1, 1 }) do
			part(c, 0.5 + side * 0.28, 0.25, 0.34, 0.18, antler, side * -18, 0.38, z + 1)
			part(c, 0.5 + side * 0.40, 0.15, 0.07, 0.16, antler, side * 10, 0.4, z + 1)
			part(c, 0.5 + side * 0.30, 0.12, 0.07, 0.15, antler, side * 0, 0.4, z + 1)
			part(c, 0.5 + side * 0.20, 0.14, 0.07, 0.14, antler, side * -10, 0.4, z + 1)
		end
		-- Heavy dark moose head + big bulbous snout + bell under chin
		oval(c, 0.50, 0.48, 0.46, 0.40, darkBrown, 0, z + 3)
		oval(c, 0.50, 0.70, 0.42, 0.30, snoutCol, 0, z + 4)
		oval(c, 0.50, 0.86, 0.12, 0.14, darkBrown, 0, z + 2)
		oval(c, 0.40, 0.72, 0.06, 0.05, Color3.fromRGB(36, 22, 14), 0, z + 5)
		oval(c, 0.60, 0.72, 0.06, 0.05, Color3.fromRGB(36, 22, 14), 0, z + 5)
		eyes(c, 0.47, 0.13, 0.09, z + 5)
	end,

	["Reindeer"] = function(c, z)
		local fawn = Color3.fromRGB(162, 114, 72)
		local antler = Color3.fromRGB(186, 152, 108)
		local redNose = Color3.fromRGB(239, 68, 68)
		-- Tall multi-branched Reindeer antlers curving forward
		for _, side in ipairs({ -1, 1 }) do
			part(c, 0.5 + side * 0.16, 0.22, 0.055, 0.34, antler, side * 24, 0.4, z + 1)
			part(c, 0.5 + side * 0.26, 0.20, 0.045, 0.16, antler, side * 58, 0.4, z + 1)
			part(c, 0.5 + side * 0.12, 0.14, 0.045, 0.14, antler, side * -12, 0.4, z + 1)
			oval(c, 0.5 + side * 0.26, 0.44, 0.18, 0.11, fawn, side * -14, z + 2)
		end
		-- Cozy winter scarf/collar + face + iconic glowing red nose!
		part(c, 0.50, 0.84, 0.44, 0.12, Color3.fromRGB(220, 38, 38), 0, 0.4, z + 2)
		oval(c, 0.50, 0.58, 0.48, 0.48, fawn, 0, z + 3)
		oval(c, 0.50, 0.70, 0.28, 0.20, Color3.fromRGB(245, 228, 200), 0, z + 4)
		oval(c, 0.50, 0.68, 0.14, 0.12, redNose, 0, z + 5)
		eyes(c, 0.52, 0.13, 0.10, z + 5)
	end,

	["Antelope"] = function(c, z)
		local coat = Color3.fromRGB(196, 138, 72)
		local horn = Color3.fromRGB(30, 30, 36)
		local white = Color3.fromRGB(248, 250, 252)
		-- Long dramatic backward-curved ringed Sable Antelope horns!
		for _, side in ipairs({ -1, 1 }) do
			part(c, 0.5 + side * 0.14, 0.26, 0.065, 0.34, horn, side * 20, 0.4, z + 1)
			part(c, 0.5 + side * 0.27, 0.13, 0.055, 0.24, horn, side * 56, 0.4, z + 1)
		end
		-- Sleek face with bold white eye-mask stripes
		oval(c, 0.50, 0.58, 0.44, 0.50, coat, 0, z + 3)
		oval(c, 0.50, 0.58, 0.14, 0.40, Color3.fromRGB(92, 54, 24), 0, z + 4)
		for _, side in ipairs({ -1, 1 }) do
			part(c, 0.5 + side * 0.12, 0.60, 0.05, 0.28, white, 0, 0.4, z + 4)
		end
		oval(c, 0.50, 0.76, 0.14, 0.09, horn, 0, z + 5)
		eyes(c, 0.53, 0.13, 0.10, z + 5)
	end,

	["Griffin"] = function(c, z)
		local gold = Color3.fromRGB(234, 179, 8)
		local white = Color3.fromRGB(248, 250, 252)
		local amber = Color3.fromRGB(217, 119, 6)
		-- Spread majestic golden-white Griffin wings behind head!
		for _, side in ipairs({ -1, 1 }) do
			part(c, 0.5 + side * 0.34, 0.52, 0.30, 0.22, gold, side * -28, 0.35, z + 1)
			part(c, 0.5 + side * 0.32, 0.64, 0.26, 0.16, amber, side * -12, 0.35, z + 1)
			-- Pointed lion-eagle tufted ears (classic heraldic Griffin!)
			part(c, 0.5 + side * 0.18, 0.22, 0.11, 0.22, gold, side * 20, 0.25, z + 2)
		end
		-- Golden lion ruff + snow-white eagle head
		oval(c, 0.50, 0.66, 0.46, 0.34, amber, 0, z + 2)
		oval(c, 0.50, 0.46, 0.48, 0.46, white, 0, z + 3)
		-- Fierce golden hooked eagle beak in front
		part(c, 0.50, 0.58, 0.18, 0.20, gold, 45, 0.22, z + 5)
		part(c, 0.50, 0.66, 0.10, 0.12, Color3.fromRGB(202, 138, 4), 45, 0.2, z + 5)
		eyes(c, 0.44, 0.13, 0.11, z + 5, Color3.fromRGB(245, 158, 11))
	end,

	["Dragon"] = function(c, z)
		local emerald = Color3.fromRGB(16, 185, 129)
		local darkGreen = Color3.fromRGB(6, 95, 70)
		local gold = Color3.fromRGB(250, 204, 21)
		local fire = Color3.fromRGB(239, 68, 68)
		-- Swept golden dragon horns & bat-like wing tips
		for _, side in ipairs({ -1, 1 }) do
			part(c, 0.5 + side * 0.22, 0.18, 0.10, 0.28, gold, side * 26, 0.35, z + 1)
			part(c, 0.5 + side * 0.36, 0.44, 0.24, 0.18, darkGreen, side * -24, 0.25, z + 1)
		end
		-- Armored dragon head & snout
		part(c, 0.50, 0.48, 0.52, 0.46, emerald, 0, 0.32, z + 3)
		part(c, 0.50, 0.68, 0.38, 0.28, darkGreen, 0, 0.32, z + 4)
		-- Glowing nostrils + flame ember
		oval(c, 0.41, 0.68, 0.06, 0.06, fire, 0, z + 5)
		oval(c, 0.59, 0.68, 0.06, 0.06, fire, 0, z + 5)
		-- Fierce glowing golden eyes
		eyes(c, 0.45, 0.14, 0.12, z + 5, gold)
	end,

	["Megalodon"] = function(c, z)
		local slate = Color3.fromRGB(71, 85, 105)
		local darkSlate = Color3.fromRGB(51, 65, 85)
		local belly = Color3.fromRGB(226, 232, 240)
		local mouth = Color3.fromRGB(153, 27, 27)
		local white = Color3.fromRGB(248, 250, 252)
		-- Iconic towering dorsal fin + side pectoral tips
		part(c, 0.50, 0.17, 0.20, 0.28, darkSlate, 10, 0.25, z + 1)
		part(c, 0.14, 0.56, 0.22, 0.12, darkSlate, -26, 0.3, z + 1)
		part(c, 0.86, 0.56, 0.22, 0.12, darkSlate, 26, 0.3, z + 1)
		-- Broad prehistoric shark cranium & countershaded lower jaw
		oval(c, 0.50, 0.48, 0.74, 0.58, slate, 0, z + 2)
		oval(c, 0.50, 0.68, 0.64, 0.36, belly, 0, z + 3)
		-- Open crimson megalodon jaws
		oval(c, 0.50, 0.68, 0.52, 0.28, mouth, 0, z + 4)
		-- Row of razor-sharp white megalodon teeth (top & bottom)
		for idx = -2, 2 do
			part(c, 0.50 + idx * 0.09, 0.59, 0.07, 0.10, white, 45, 0.08, z + 5)
			part(c, 0.50 + idx * 0.09, 0.76, 0.06, 0.08, white, 45, 0.08, z + 5)
		end
		-- Gill slits on cheeks
		for _, side in ipairs({ -1, 1 }) do
			part(c, 0.5 + side * 0.31, 0.56, 0.03, 0.10, darkSlate, side * 12, 0.3, z + 4)
			part(c, 0.5 + side * 0.35, 0.58, 0.03, 0.09, darkSlate, side * 12, 0.3, z + 4)
		end
		-- Fierce dark-amber predator eyes + angled brow ridge
		eyes(c, 0.44, 0.18, 0.11, z + 5, Color3.fromRGB(15, 23, 42))
		for _, side in ipairs({ -1, 1 }) do
			part(c, 0.5 + side * 0.18, 0.37, 0.16, 0.05, darkSlate, side * -18, 0.3, z + 6)
		end
	end,

	["Roblox Noob"] = function(c, z)
		local yellow = Color3.fromRGB(245, 205, 48)
		local blue = Color3.fromRGB(13, 105, 172)
		local green = Color3.fromRGB(75, 151, 75)
		local ink = Color3.fromRGB(15, 23, 42)
		-- Classic green legs peeking at bottom + bright blue torso + yellow arms
		part(c, 0.40, 0.90, 0.17, 0.18, green, 0, 0.15, z + 1)
		part(c, 0.60, 0.90, 0.17, 0.18, green, 0, 0.15, z + 1)
		part(c, 0.50, 0.72, 0.40, 0.28, blue, 0, 0.14, z + 2)
		part(c, 0.24, 0.72, 0.15, 0.28, yellow, 0, 0.18, z + 2)
		part(c, 0.76, 0.72, 0.15, 0.28, yellow, 0, 0.18, z + 2)
		-- Iconic rounded-cylinder bright yellow Roblox head
		part(c, 0.50, 0.36, 0.48, 0.46, yellow, 0, 0.26, z + 3)
		-- Classic Roblox friendly face (two crisp dark oval eyes + curved smile)
		oval(c, 0.41, 0.32, 0.07, 0.11, ink, 0, z + 4)
		oval(c, 0.59, 0.32, 0.07, 0.11, ink, 0, z + 4)
		part(c, 0.50, 0.46, 0.22, 0.05, ink, 0, 0.4, z + 4)
		part(c, 0.39, 0.43, 0.07, 0.05, ink, 38, 0.4, z + 4)
		part(c, 0.61, 0.43, 0.07, 0.05, ink, -38, 0.4, z + 4)
	end,

	["Bug"] = function(c, z)
		local shell = Color3.fromRGB(101, 163, 13)
		local shellHi = Color3.fromRGB(163, 230, 53)
		local dark = Color3.fromRGB(22, 44, 24)
		-- 6 little curved insect legs peeking out from sides
		for _, side in ipairs({ -1, 1 }) do
			part(c, 0.5 + side * 0.36, 0.46, 0.22, 0.06, dark, side * -26, 0.4, z + 1)
			part(c, 0.5 + side * 0.39, 0.60, 0.24, 0.06, dark, side * 4, 0.4, z + 1)
			part(c, 0.5 + side * 0.35, 0.74, 0.22, 0.06, dark, side * 28, 0.4, z + 1)
			-- Curved antennae at top
			part(c, 0.5 + side * 0.14, 0.16, 0.06, 0.22, dark, side * 24, 0.4, z + 1)
			oval(c, 0.5 + side * 0.19, 0.08, 0.08, 0.08, shellHi, 0, z + 2)
		end
		-- Glossy emerald-lime beetle wing-shell body + center seam + spots
		oval(c, 0.50, 0.62, 0.56, 0.58, shell, 0, z + 2)
		part(c, 0.50, 0.64, 0.04, 0.50, dark, 0, 0.3, z + 3)
		oval(c, 0.36, 0.55, 0.11, 0.14, shellHi, -14, z + 3)
		oval(c, 0.64, 0.55, 0.11, 0.14, shellHi, 14, z + 3)
		oval(c, 0.37, 0.73, 0.09, 0.09, dark, 0, z + 3)
		oval(c, 0.63, 0.73, 0.09, 0.09, dark, 0, z + 3)
		-- Dark shiny beetle head + big expressive eyes
		oval(c, 0.50, 0.32, 0.38, 0.28, dark, 0, z + 4)
		eyes(c, 0.30, 0.11, 0.10, z + 5, Color3.fromRGB(250, 204, 21))
	end,

	["Ice Dragon"] = function(c, z)
		local frost = Color3.fromRGB(56, 189, 248)
		local deepIce = Color3.fromRGB(2, 132, 199)
		local crystal = Color3.fromRGB(224, 242, 254)
		local white = Color3.fromRGB(248, 250, 252)
		-- Jagged translucent ice crystal horns & frozen wing crests
		for _, side in ipairs({ -1, 1 }) do
			part(c, 0.5 + side * 0.24, 0.17, 0.11, 0.32, crystal, side * 24, 0.18, z + 1)
			part(c, 0.5 + side * 0.36, 0.32, 0.10, 0.22, frost, side * 44, 0.18, z + 1)
			part(c, 0.5 + side * 0.38, 0.56, 0.22, 0.14, deepIce, side * -22, 0.2, z + 1)
		end
		-- Center icicle crest
		part(c, 0.50, 0.16, 0.09, 0.24, white, 0, 0.18, z + 2)
		-- Sleek crystalline ice head & frost snout
		part(c, 0.50, 0.48, 0.52, 0.44, frost, 0, 0.32, z + 3)
		part(c, 0.50, 0.68, 0.38, 0.26, deepIce, 0, 0.3, z + 4)
		oval(c, 0.50, 0.72, 0.24, 0.12, crystal, 0, z + 4)
		-- Frosty nostrils & glowing ice-white eyes
		oval(c, 0.42, 0.67, 0.055, 0.055, white, 0, z + 5)
		oval(c, 0.58, 0.67, 0.055, 0.055, white, 0, z + 5)
		eyes(c, 0.44, 0.14, 0.12, z + 5, Color3.fromRGB(186, 230, 253))
	end,

	["Lava Dragon"] = function(c, z)
		local lava = Color3.fromRGB(249, 115, 22)
		local fieryRed = Color3.fromRGB(220, 38, 38)
		local gold = Color3.fromRGB(253, 224, 71)
		local char = Color3.fromRGB(67, 20, 7)
		-- Blazing flame crown & curled fiery horns
		for _, side in ipairs({ -1, 1 }) do
			part(c, 0.5 + side * 0.24, 0.18, 0.12, 0.30, gold, side * 30, 0.35, z + 1)
			part(c, 0.5 + side * 0.36, 0.44, 0.24, 0.18, fieryRed, side * -26, 0.25, z + 1)
			oval(c, 0.5 + side * 0.14, 0.22, 0.14, 0.20, lava, side * 14, z + 2)
		end
		oval(c, 0.50, 0.18, 0.16, 0.24, gold, 0, z + 2)
		-- Molten bright orange head & fiery red snout
		part(c, 0.50, 0.50, 0.54, 0.46, lava, 0, 0.32, z + 3)
		part(c, 0.50, 0.70, 0.40, 0.28, fieryRed, 0, 0.32, z + 4)
		-- Glowing molten jaw line + smoke nostrils + yellow flame eyes
		part(c, 0.50, 0.79, 0.28, 0.06, gold, 0, 0.4, z + 5)
		oval(c, 0.41, 0.68, 0.06, 0.06, char, 0, z + 5)
		oval(c, 0.59, 0.68, 0.06, 0.06, char, 0, z + 5)
		eyes(c, 0.46, 0.14, 0.12, z + 5, gold)
	end,

	["Magma Dragon"] = function(c, z)
		local obsidian = Color3.fromRGB(30, 27, 32)
		local basalt = Color3.fromRGB(58, 48, 52)
		local magmaRed = Color3.fromRGB(239, 68, 68)
		local magmaGlow = Color3.fromRGB(251, 146, 60)
		-- Massive double volcanic obsidian horns with glowing magma tips
		for _, side in ipairs({ -1, 1 }) do
			part(c, 0.5 + side * 0.26, 0.18, 0.13, 0.34, obsidian, side * 26, 0.22, z + 1)
			part(c, 0.5 + side * 0.31, 0.10, 0.09, 0.12, magmaGlow, side * 26, 0.25, z + 2)
			part(c, 0.5 + side * 0.38, 0.46, 0.24, 0.20, basalt, side * -20, 0.22, z + 1)
		end
		-- Heavy armored obsidian skull + molten fissure veins
		part(c, 0.50, 0.49, 0.58, 0.48, obsidian, 0, 0.28, z + 3)
		part(c, 0.50, 0.69, 0.44, 0.28, basalt, 0, 0.28, z + 4)
		-- Glowing lava cracks across brow and cheeks
		part(c, 0.50, 0.34, 0.06, 0.22, magmaGlow, 0, 0.3, z + 4)
		for _, side in ipairs({ -1, 1 }) do
			part(c, 0.5 + side * 0.22, 0.58, 0.14, 0.05, magmaRed, side * -24, 0.3, z + 4)
		end
		-- Burning ember nostrils & blazing red-orange eyes
		oval(c, 0.41, 0.68, 0.065, 0.065, magmaGlow, 0, z + 5)
		oval(c, 0.59, 0.68, 0.065, 0.065, magmaGlow, 0, z + 5)
		eyes(c, 0.46, 0.15, 0.13, z + 5, magmaRed)
	end,

	["Shadow Dragon"] = function(c, z)
		local void = Color3.fromRGB(14, 14, 22)
		local darkViolet = Color3.fromRGB(88, 28, 135)
		local neonPurple = Color3.fromRGB(192, 132, 252)
		local brightViolet = Color3.fromRGB(233, 213, 255)
		-- Tall razor eclipse horns & spectral violet aura wings
		for _, side in ipairs({ -1, 1 }) do
			part(c, 0.5 + side * 0.24, 0.16, 0.10, 0.34, darkViolet, side * 22, 0.22, z + 1)
			part(c, 0.5 + side * 0.38, 0.36, 0.18, 0.12, neonPurple, side * 38, 0.25, z + 1)
			part(c, 0.5 + side * 0.36, 0.56, 0.22, 0.16, darkViolet, side * -24, 0.22, z + 1)
		end
		-- Sleek pitch-black nocturnal dragon skull + violet cheek wisps
		part(c, 0.50, 0.48, 0.52, 0.46, void, 0, 0.32, z + 3)
		part(c, 0.50, 0.69, 0.36, 0.26, void, 0, 0.32, z + 4)
		part(c, 0.50, 0.32, 0.10, 0.12, neonPurple, 45, 0.15, z + 4)
		-- Glowing amethyst nostrils & piercing neon-violet eyes
		oval(c, 0.42, 0.68, 0.055, 0.055, neonPurple, 0, z + 5)
		oval(c, 0.58, 0.68, 0.055, 0.055, neonPurple, 0, z + 5)
		eyes(c, 0.46, 0.14, 0.13, z + 5, brightViolet)
	end,

	["Ultra Elemental Dragon"] = function(c, z)
		local gold = Color3.fromRGB(250, 204, 21)
		local darkGold = Color3.fromRGB(180, 120, 12)
		local ice = Color3.fromRGB(56, 189, 248)
		local fire = Color3.fromRGB(249, 115, 22)
		local shadow = Color3.fromRGB(168, 85, 247)
		local nature = Color3.fromRGB(34, 197, 94)
		local white = Color3.fromRGB(248, 250, 252)
		-- 4 Elemental wings/plumes radiating around the crown (Fire, Ice, Shadow, Nature)
		part(c, 0.16, 0.34, 0.24, 0.15, fire, -34, 0.25, z + 1)
		part(c, 0.84, 0.34, 0.24, 0.15, ice, 34, 0.25, z + 1)
		part(c, 0.16, 0.60, 0.24, 0.15, shadow, 28, 0.25, z + 1)
		part(c, 0.84, 0.60, 0.24, 0.15, nature, -28, 0.25, z + 1)
		-- Radiant golden celestial horns & prism diamond crown
		for _, side in ipairs({ -1, 1 }) do
			part(c, 0.5 + side * 0.22, 0.16, 0.10, 0.30, gold, side * 24, 0.28, z + 2)
		end
		part(c, 0.50, 0.14, 0.14, 0.14, ice, 45, 0.12, z + 3)
		-- Regal obsidian-and-gold celestial head
		part(c, 0.50, 0.49, 0.52, 0.44, Color3.fromRGB(24, 24, 38), 0, 0.32, z + 3)
		part(c, 0.50, 0.68, 0.38, 0.26, darkGold, 0, 0.3, z + 4)
		part(c, 0.50, 0.34, 0.12, 0.12, gold, 45, 0.12, z + 4)
		-- Prismatic nostrils & radiant starburst eyes
		oval(c, 0.42, 0.68, 0.06, 0.06, fire, 0, z + 5)
		oval(c, 0.58, 0.68, 0.06, 0.06, ice, 0, z + 5)
		eyes(c, 0.46, 0.14, 0.13, z + 5, white)
	end,
}

function AnimalIcons.CreatePortrait(parent: Instance, animalName: string, sizePx: number, zIndex: number?): Frame
	local z = zIndex or 2
	local canvas = Instance.new("Frame")
	canvas.Name = "Portrait_" .. animalName
	canvas.Size = UDim2.fromOffset(sizePx, sizePx)
	canvas.BackgroundTransparency = 1
	canvas.ClipsDescendants = false
	canvas.ZIndex = z
	canvas.Parent = parent

	local drawer = DRAWERS[animalName]
	if drawer then
		drawer(canvas, z)
	else
		-- Safe fallback circle if an unknown animal name is ever added
		oval(canvas, 0.5, 0.5, 0.7, 0.7, Color3.fromRGB(148, 163, 184), 0, z + 1)
	end

	return canvas
end

return AnimalIcons
