--!strict
-- Shared game configuration for Egg Runner (7 Colored Eggs, 42 Animals, 10 Trails, 7 Bosses, RNG)

local GameConfig = {}

GameConfig.BASE_HUMAN_SPEED = 15
GameConfig.MAX_EQUIPPED = 9
-- Real Robux purchase config for the 10th Pet Slot (49 Robux):
-- Publish this place to Roblox, create a 49 Robux Game Pass (or Developer Product) in Creator Hub,
-- and paste its numeric ID below so Roblox charges actual Robux via MarketplaceService.
GameConfig.EXTRA_SLOT_GAMEPASS_ID = 2132116775
GameConfig.EXTRA_SLOT_DEV_PRODUCT_ID = 0
GameConfig.EXTRA_SLOT_ROBUX_PRICE = 49
GameConfig.EXTRA_SLOT_BONUS = 1

function GameConfig.GetMaxEquipped(hasExtraPetSlot: boolean?): number
	return GameConfig.MAX_EQUIPPED + (hasExtraPetSlot and GameConfig.EXTRA_SLOT_BONUS or 0)
end

-- Exact initial drop rates with companion speed strictly correlated inversely to drop chance
-- (lower drop rate = higher speed).
GameConfig.EGGS = {
	{
		id = "common",
		name = "Common Egg",
		price = 100,
		color = Color3.fromRGB(248, 250, 252), -- White
		accent = Color3.fromRGB(148, 163, 184),
		animals = {
			{ name = "Snail",   speed = 5,   chance = 41, emoji = "🐌" },
			{ name = "Chicken", speed = 12,  chance = 30, emoji = "🐔" },
			{ name = "Cat",     speed = 22,  chance = 20, emoji = "🐱" },
			{ name = "Dog",     speed = 40,  chance = 5,  emoji = "🐶" },
			{ name = "Rabbit",  speed = 60,  chance = 3,  emoji = "🐰" },
			{ name = "Horse",   speed = 95,  chance = 1,  emoji = "🐴" },
		},
	},
	{
		id = "uncommon",
		name = "Uncommon Egg",
		price = 500,
		color = Color3.fromRGB(34, 197, 94), -- Green
		accent = Color3.fromRGB(21, 128, 61),
		animals = {
			{ name = "Rooster",  speed = 35,  chance = 41, emoji = "🐓" },
			{ name = "Tortoise", speed = 55,  chance = 30, emoji = "🐢" },
			{ name = "Pigeon",   speed = 80,  chance = 20, emoji = "🕊️" },
			{ name = "Wild Cat", speed = 125, chance = 5,  emoji = "🐈" },
			{ name = "Lynx",     speed = 170, chance = 3,  emoji = "😼" },
			{ name = "Jaguar",   speed = 240, chance = 1,  emoji = "🐯" },
		},
	},
	{
		id = "rare",
		name = "Rare Egg",
		price = 2000,
		color = Color3.fromRGB(59, 130, 246), -- Blue
		accent = Color3.fromRGB(29, 78, 216),
		animals = {
			{ name = "Sparrow",    speed = 85,  chance = 41, emoji = "🐦" },
			{ name = "Woodpecker", speed = 115, chance = 30, emoji = "🦜" },
			{ name = "Crow",       speed = 155, chance = 20, emoji = "🦉" },
			{ name = "Hyena",      speed = 230, chance = 5,  emoji = "🐕" },
			{ name = "Wolf",       speed = 310, chance = 3,  emoji = "🐺" },
			{ name = "Tiger",      speed = 430, chance = 1,  emoji = "🐅" },
		},
	},
	{
		id = "epic",
		name = "Epic Egg",
		price = 8000,
		color = Color3.fromRGB(147, 51, 234), -- Purple
		accent = Color3.fromRGB(107, 33, 168),
		animals = {
			{ name = "Gecko",     speed = 180, chance = 41.5, emoji = "🦎" },
			{ name = "Crocodile", speed = 240, chance = 30,   emoji = "🐊" },
			{ name = "Rhino",     speed = 320, chance = 20,   emoji = "🦏" },
			{ name = "Kangaroo",  speed = 460, chance = 5,    emoji = "🦘" },
			{ name = "Anaconda",  speed = 620, chance = 3,    emoji = "🐍" },
			{ name = "Cheetah",   speed = 950, chance = 0.5,  emoji = "🐆" },
		},
	},
	{
		id = "legendary",
		name = "Legendary Egg",
		price = 30000,
		color = Color3.fromRGB(234, 179, 8), -- Yellow
		accent = Color3.fromRGB(161, 98, 7),
		animals = {
			{ name = "Spider",    speed = 340,  chance = 41.9, emoji = "🕷️" },
			{ name = "Wild Boar", speed = 450,  chance = 30,   emoji = "🐗" },
			{ name = "Bear",      speed = 600,  chance = 20,   emoji = "🐻" },
			{ name = "Elephant",  speed = 880,  chance = 5,    emoji = "🐘" },
			{ name = "Mammoth",   speed = 1180, chance = 3,    emoji = "🐂" },
			{ name = "Eagle",     speed = 2100, chance = 0.1,  emoji = "🦅" },
		},
	},
	{
		id = "mythic",
		name = "Mythic Egg",
		price = 120000,
		color = Color3.fromRGB(239, 68, 68), -- Red
		accent = Color3.fromRGB(153, 27, 27),
		animals = {
			{ name = "Sheep",   speed = 680,  chance = 41.95, emoji = "🐑" },
			{ name = "Fox",     speed = 900,  chance = 30,    emoji = "🦊" },
			{ name = "Deer",    speed = 1200, chance = 20,    emoji = "🦙" },
			{ name = "Gazelle", speed = 1750, chance = 5,     emoji = "🐎" },
			{ name = "Lion",    speed = 2400, chance = 3,     emoji = "🦁" },
			{ name = "T-Rex",   speed = 4500, chance = 0.05,  emoji = "🦖" },
		},
	},
	{
		id = "secret",
		name = "Secret Egg",
		price = 500000,
		color = Color3.fromRGB(17, 17, 20), -- Black & White Secret
		accent = Color3.fromRGB(248, 250, 252),
		isBlackAndWhite = true,
		animals = {
			{ name = "Goat",     speed = 1350,  chance = 41.99, emoji = "🐐" },
			{ name = "Moose",    speed = 1800,  chance = 30,    emoji = "🐃" },
			{ name = "Reindeer", speed = 2400,  chance = 20,    emoji = "🦌" },
			{ name = "Antelope", speed = 3600,  chance = 5,     emoji = "🐏" },
			{ name = "Griffin",  speed = 5200,  chance = 3,     emoji = "🦚" },
			{ name = "Dragon",   speed = 12000, chance = 0.01,  emoji = "🐉" },
		},
	},
}

GameConfig.TRAILS = {
	{
		id = "common",
		rarity = "Common",
		name = "White Trail",
		price = 150,
		luckBonus = 10,
		colorSequence = ColorSequence.new(Color3.fromRGB(255, 255, 255)),
	},
	{
		id = "uncommon",
		rarity = "Uncommon",
		name = "Green Trail",
		price = 600,
		luckBonus = 20,
		colorSequence = ColorSequence.new(Color3.fromRGB(34, 197, 94), Color3.fromRGB(134, 239, 172)),
	},
	{
		id = "rare",
		rarity = "Rare",
		name = "Blue Trail",
		price = 2500,
		luckBonus = 35,
		colorSequence = ColorSequence.new(Color3.fromRGB(59, 130, 246), Color3.fromRGB(147, 197, 253)),
	},
	{
		id = "epic",
		rarity = "Epic",
		name = "Purple Trail",
		price = 10000,
		luckBonus = 50,
		colorSequence = ColorSequence.new(Color3.fromRGB(147, 51, 234), Color3.fromRGB(216, 180, 254)),
	},
	{
		id = "legendary",
		rarity = "Legendary",
		name = "Yellow Trail",
		price = 35000,
		luckBonus = 75,
		colorSequence = ColorSequence.new(Color3.fromRGB(234, 179, 8), Color3.fromRGB(254, 240, 138)),
	},
	{
		id = "mythic",
		rarity = "Mythic",
		name = "Red Trail",
		price = 120000,
		luckBonus = 100,
		colorSequence = ColorSequence.new(Color3.fromRGB(220, 38, 38), Color3.fromRGB(252, 165, 165)),
	},
	{
		id = "secret",
		rarity = "Secret",
		name = "Zebra Trail",
		price = 400000,
		luckBonus = 140,
		colorSequence = ColorSequence.new({
			ColorSequenceKeypoint.new(0.0, Color3.fromRGB(17, 24, 39)),
			ColorSequenceKeypoint.new(0.2, Color3.fromRGB(248, 250, 252)),
			ColorSequenceKeypoint.new(0.4, Color3.fromRGB(17, 24, 39)),
			ColorSequenceKeypoint.new(0.6, Color3.fromRGB(248, 250, 252)),
			ColorSequenceKeypoint.new(0.8, Color3.fromRGB(17, 24, 39)),
			ColorSequenceKeypoint.new(1.0, Color3.fromRGB(248, 250, 252)),
		}),
	},
	{
		id = "divine",
		rarity = "Divine",
		name = "Red & Black Trail",
		price = 1000000,
		luckBonus = 200,
		colorSequence = ColorSequence.new({
			ColorSequenceKeypoint.new(0.0, Color3.fromRGB(9, 9, 11)),
			ColorSequenceKeypoint.new(0.25, Color3.fromRGB(220, 38, 38)),
			ColorSequenceKeypoint.new(0.5, Color3.fromRGB(9, 9, 11)),
			ColorSequenceKeypoint.new(0.75, Color3.fromRGB(220, 38, 38)),
			ColorSequenceKeypoint.new(1.0, Color3.fromRGB(9, 9, 11)),
		}),
	},
	{
		id = "eternal",
		rarity = "Eternal",
		name = "Rainbow Trail",
		price = 2500000,
		luckBonus = 300,
		colorSequence = ColorSequence.new({
			ColorSequenceKeypoint.new(0.0, Color3.fromRGB(239, 68, 68)),
			ColorSequenceKeypoint.new(0.2, Color3.fromRGB(234, 179, 8)),
			ColorSequenceKeypoint.new(0.4, Color3.fromRGB(34, 197, 94)),
			ColorSequenceKeypoint.new(0.6, Color3.fromRGB(59, 130, 246)),
			ColorSequenceKeypoint.new(0.8, Color3.fromRGB(147, 51, 234)),
			ColorSequenceKeypoint.new(1.0, Color3.fromRGB(236, 72, 153)),
		}),
	},
	{
		id = "elemental",
		rarity = "Elemental",
		name = "Galaxy Trail",
		price = 6000000,
		luckBonus = 500,
		colorSequence = ColorSequence.new({
			ColorSequenceKeypoint.new(0.0, Color3.fromRGB(9, 13, 31)),
			ColorSequenceKeypoint.new(0.35, Color3.fromRGB(49, 46, 129)),
			ColorSequenceKeypoint.new(0.7, Color3.fromRGB(107, 33, 168)),
			ColorSequenceKeypoint.new(1.0, Color3.fromRGB(56, 189, 248)),
		}),
	},
}

GameConfig.BOSSES = {
	{
		id = 1,
		name = "Boss 1",
		title = "Running Boot",
		difficulty = "Easy",
		icon = "👟",
		vehicle = "Giant Running Boot",
		vehicleType = "giant_boot",
		speed = 14,
		recommendedSpeed = 16,
		reward = 10,
		scale = 1.0,
		platformColor = Color3.fromRGB(248, 250, 252), -- 1st: White
		color = Color3.fromRGB(248, 250, 252),
		accent = Color3.fromRGB(239, 68, 68),
	},
	{
		id = 2,
		name = "Boss 2",
		title = "Speed Scooter",
		difficulty = "Medium",
		icon = "🛴",
		vehicle = "Woodland Speed Scooter",
		vehicleType = "forest_scooter",
		speed = 140,
		recommendedSpeed = 160,
		reward = 50,
		scale = 1.05,
		platformColor = Color3.fromRGB(34, 197, 94), -- 2nd: Green
		color = Color3.fromRGB(34, 197, 94),
		accent = Color3.fromRGB(134, 239, 172),
	},
	{
		id = 3,
		name = "Boss 3",
		title = "Cyber-Cycle",
		difficulty = "Hard",
		icon = "🏍️",
		vehicle = "Neon Cyber-Cycle",
		vehicleType = "cyber_cycle",
		speed = 420,
		recommendedSpeed = 460,
		reward = 200,
		scale = 1.1,
		platformColor = Color3.fromRGB(59, 130, 246), -- 3rd: Blue
		color = Color3.fromRGB(59, 130, 246),
		accent = Color3.fromRGB(56, 189, 248),
	},
	{
		id = 4,
		name = "Boss 4",
		title = "Shadow Chopper",
		difficulty = "Very Hard",
		icon = "⚡",
		vehicle = "Armored Shadow Chopper",
		vehicleType = "shadow_chopper",
		speed = 950,
		recommendedSpeed = 1050,
		reward = 800,
		scale = 1.16,
		platformColor = Color3.fromRGB(147, 51, 234), -- 4th: Purple
		color = Color3.fromRGB(147, 51, 234),
		accent = Color3.fromRGB(216, 180, 254),
	},
	{
		id = 5,
		name = "Boss 5",
		title = "Solar Chariot",
		difficulty = "Mega Hard",
		icon = "☀️",
		vehicle = "Golden Solar Chariot",
		vehicleType = "solar_chariot",
		speed = 1900,
		recommendedSpeed = 2100,
		reward = 3000,
		scale = 1.2,
		platformColor = Color3.fromRGB(234, 179, 8), -- 5th: Yellow
		color = Color3.fromRGB(234, 179, 8),
		accent = Color3.fromRGB(254, 240, 138),
	},
	{
		id = 6,
		name = "Boss 6",
		title = "Magma Hypercar",
		difficulty = "Expert",
		icon = "🏎️",
		vehicle = "Magma Hyper-Dragster",
		vehicleType = "magma_hypercar",
		speed = 3600,
		recommendedSpeed = 4000,
		reward = 12000,
		scale = 1.24,
		platformColor = Color3.fromRGB(220, 38, 38), -- 6th: Red
		color = Color3.fromRGB(220, 38, 38),
		accent = Color3.fromRGB(251, 146, 60),
	},
	{
		id = 7,
		name = "Boss 7",
		title = "Warp-Jet",
		difficulty = "Impossible",
		icon = "🚀",
		vehicle = "Starlight Warp-Jet",
		vehicleType = "cosmic_jet",
		speed = 7500,
		recommendedSpeed = 8200,
		reward = 50000,
		scale = 1.3,
		platformColor = Color3.fromRGB(17, 17, 20), -- 7th: Zebra (50% Black / 50% White)
		color = Color3.fromRGB(17, 17, 20),
		accent = Color3.fromRGB(248, 250, 252),
		isBlackAndWhite = true,
	},
}

-- Exclusive code-redeemable pets
GameConfig.EXCLUSIVE_PETS = {
	{
		key = "exclusive:Megalodon",
		eggId = "exclusive",
		eggName = "Exclusive",
		eggColor = Color3.fromRGB(14, 165, 233),
		name = "Megalodon",
		speed = 3800,
		chance = 0,
		emoji = "🦈",
		exclusive = true,
	},
	{
		key = "exclusive:Roblox Noob",
		eggId = "exclusive",
		eggName = "Exclusive",
		eggColor = Color3.fromRGB(245, 205, 48),
		name = "Roblox Noob",
		speed = 1425,
		chance = 0,
		emoji = "🟨",
		exclusive = true,
	},
	{
		key = "exclusive:Bug",
		eggId = "exclusive",
		eggName = "Exclusive",
		eggColor = Color3.fromRGB(132, 204, 22),
		name = "Bug",
		speed = 593,
		chance = 0,
		emoji = "🪲",
		exclusive = true,
	},
}

-- Secret redeemable codes (lowercase keys)
GameConfig.CODES = {
	["ohnocoloco1"] = {
		code = "ohnocoloco1",
		petKey = "exclusive:Megalodon",
	},
	["spectatorbooth"] = {
		code = "spectatorbooth",
		petKey = "exclusive:Roblox Noob",
	},
	["i eat bugs"] = {
		code = "i eat bugs",
		petKey = "exclusive:Bug",
	},
}

-- Robux-only Dragon Shop pets (purchasable ONLY with Robux via Developer Products or Game Passes)
-- Create a Developer Product (recommended, allows buying multiples) or Game Pass in Roblox Creator Hub
-- at the exact Robux price for each Dragon and paste its numeric ID below.
GameConfig.ROBUX_PETS = {
	{
		id = "lava_dragon",
		key = "robux:Lava Dragon",
		eggId = "robux",
		eggName = "Robux Shop",
		eggColor = Color3.fromRGB(249, 115, 22),
		accent = Color3.fromRGB(253, 224, 71),
		name = "Lava Dragon",
		speed = 13540,
		robuxPrice = 399,
		devProductId = 3756187254,
		gamePassId = 0,
		chance = 0,
		emoji = "🔥",
		robuxOnly = true,
	},
	{
		id = "ice_dragon",
		key = "robux:Ice Dragon",
		eggId = "robux",
		eggName = "Robux Shop",
		eggColor = Color3.fromRGB(56, 189, 248),
		accent = Color3.fromRGB(224, 242, 254),
		name = "Ice Dragon",
		speed = 15000,
		robuxPrice = 499,
		devProductId = 3756187978,
		gamePassId = 0,
		chance = 0,
		emoji = "❄️",
		robuxOnly = true,
	},
	{
		id = "magma_dragon",
		key = "robux:Magma Dragon",
		eggId = "robux",
		eggName = "Robux Shop",
		eggColor = Color3.fromRGB(220, 38, 38),
		accent = Color3.fromRGB(251, 146, 60),
		name = "Magma Dragon",
		speed = 18000,
		robuxPrice = 735,
		devProductId = 3756188669,
		gamePassId = 0,
		chance = 0,
		emoji = "🌋",
		robuxOnly = true,
	},
	{
		id = "shadow_dragon",
		key = "robux:Shadow Dragon",
		eggId = "robux",
		eggName = "Robux Shop",
		eggColor = Color3.fromRGB(139, 92, 246),
		accent = Color3.fromRGB(216, 180, 254),
		name = "Shadow Dragon",
		speed = 32494,
		robuxPrice = 1352,
		devProductId = 3756189037,
		gamePassId = 0,
		chance = 0,
		emoji = "🌑",
		robuxOnly = true,
	},
	{
		id = "ultra_elemental_dragon",
		key = "robux:Ultra Elemental Dragon",
		eggId = "robux",
		eggName = "Robux Shop",
		eggColor = Color3.fromRGB(250, 204, 21),
		accent = Color3.fromRGB(56, 189, 248),
		name = "Ultra Elemental Dragon",
		speed = 999998,
		robuxPrice = 19086,
		devProductId = 3756189268,
		gamePassId = 0,
		chance = 0,
		emoji = "✨",
		robuxOnly = true,
		isPrismatic = true,
	},
}

-- Flat lookup map keyed by "eggId:AnimalName"
GameConfig.ANIMAL_MAP = {}
for _, egg in ipairs(GameConfig.EGGS) do
	for _, animal in ipairs(egg.animals) do
		local key = egg.id .. ":" .. animal.name
		GameConfig.ANIMAL_MAP[key] = {
			key = key,
			eggId = egg.id,
			eggName = egg.name,
			eggColor = egg.color,
			name = animal.name,
			speed = animal.speed,
			chance = animal.chance,
			emoji = animal.emoji,
		}
	end
end
for _, pet in ipairs(GameConfig.EXCLUSIVE_PETS) do
	GameConfig.ANIMAL_MAP[pet.key] = pet
end
for _, pet in ipairs(GameConfig.ROBUX_PETS) do
	GameConfig.ANIMAL_MAP[pet.key] = pet
end

function GameConfig.FindRobuxPet(idOrKey: string?)
	if not idOrKey then
		return nil
	end
	for _, pet in ipairs(GameConfig.ROBUX_PETS) do
		if pet.id == idOrKey or pet.key == idOrKey or pet.name == idOrKey then
			return pet
		end
	end
	return nil
end

function GameConfig.FindRobuxPetByProductId(productId: number)
	if not productId or productId <= 0 then
		return nil
	end
	for _, pet in ipairs(GameConfig.ROBUX_PETS) do
		if pet.devProductId == productId then
			return pet
		end
	end
	return nil
end

function GameConfig.FindRobuxPetByPassId(passId: number)
	if not passId or passId <= 0 then
		return nil
	end
	for _, pet in ipairs(GameConfig.ROBUX_PETS) do
		if pet.gamePassId == passId then
			return pet
		end
	end
	return nil
end

function GameConfig.FindEgg(eggId: string)
	for _, egg in ipairs(GameConfig.EGGS) do
		if egg.id == eggId then
			return egg
		end
	end
	return nil
end

function GameConfig.FindTrail(trailId: string?)
	if not trailId then
		return nil
	end
	for _, trail in ipairs(GameConfig.TRAILS) do
		if trail.id == trailId then
			return trail
		end
	end
	return nil
end

function GameConfig.FindBoss(bossId: number)
	for _, boss in ipairs(GameConfig.BOSSES) do
		if boss.id == bossId then
			return boss
		end
	end
	return nil
end

function GameConfig.GetEffectiveChances(egg, luckBonus: number): { number }
	local luck = (luckBonus or 0) / 100
	local chances = {}
	if luck <= 0 then
		for i, animal in ipairs(egg.animals) do
			chances[i] = animal.chance
		end
		return chances
	end

	local boosts = { 1, 1, 1 + luck * 0.25, 1 + luck * 0.6, 1 + luck * 0.85, 1 + luck * 1.0 }
	local sum = 0
	for i, animal in ipairs(egg.animals) do
		local raw = animal.chance * (boosts[i] or 1)
		chances[i] = raw
		sum += raw
	end
	for i = 1, #chances do
		chances[i] = (chances[i] / sum) * 100
	end
	return chances
end

function GameConfig.RollAnimal(egg, luckBonus: number)
	local chances = GameConfig.GetEffectiveChances(egg, luckBonus)
	local roll = math.random() * 100
	local cumulative = 0
	for i, animal in ipairs(egg.animals) do
		cumulative += chances[i]
		if roll < cumulative then
			return animal, chances[i]
		end
	end
	local last = #egg.animals
	return egg.animals[last], chances[last]
end

return GameConfig
