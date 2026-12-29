--!strict
-- Authoritative server script for Egg Runner (Roblox)
-- Features:
--  * 7 standalone transportation Bosses lined up on color-coded platforms (White, Green, Blue, Purple, Yellow, Red, Grey)
--  * Upright vertical rolling wheels on all wheeled vehicles, Giant Running Boot hops cleanly with no man inside
--  * Direct ProximityPrompt on every Boss supporting Controller (ButtonX) and Keyboard (E) to launch races
--  * 7 colored 3D Eggs, Grow-a-Garden Seed-Shop-style Trail Shop with waving Human Trader Sam,
--    3D Race Track with Finish Arch, up to 9 following 3D companions, 3D Trails & DataStore persistence

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local DataStoreService = game:GetService("DataStoreService")
local GeometryService = game:GetService("GeometryService")
local MarketplaceService = game:GetService("MarketplaceService")
local Workspace = game:GetService("Workspace")

local SharedFolder = ReplicatedStorage:WaitForChild("EggRunnerShared")
local GameConfig = require(SharedFolder:WaitForChild("GameConfig"))
local AnimalIcons = require(SharedFolder:WaitForChild("AnimalIcons"))
local AnimalModels = require(SharedFolder:WaitForChild("AnimalModels"))

local DATASTORE_NAME = "EggRunnerPlayerData_v2"
local dataStore: DataStore? = nil
do
	local ok, store = pcall(function()
		return DataStoreService:GetDataStore(DATASTORE_NAME)
	end)
	if ok then
		dataStore = store
	end
end

-- Create Remotes
local Remotes = Instance.new("Folder")
Remotes.Name = "EggRunnerRemotes"
Remotes.Parent = ReplicatedStorage

local ActionRF = Instance.new("RemoteFunction")
ActionRF.Name = "Action"
ActionRF.Parent = Remotes

local StateSyncRE = Instance.new("RemoteEvent")
StateSyncRE.Name = "StateSync"
StateSyncRE.Parent = Remotes

local InspectEggPromptRE = Instance.new("RemoteEvent")
InspectEggPromptRE.Name = "InspectEggPrompt"
InspectEggPromptRE.Parent = Remotes

local SelectBossPromptRE = Instance.new("RemoteEvent")
SelectBossPromptRE.Name = "SelectBossPrompt"
SelectBossPromptRE.Parent = Remotes

local OpenTabRE = Instance.new("RemoteEvent")
OpenTabRE.Name = "OpenTab"
OpenTabRE.Parent = Remotes

local RaceStateRE = Instance.new("RemoteEvent")
RaceStateRE.Name = "RaceState"
RaceStateRE.Parent = Remotes

type PlayerState = {
	coins: number,
	freeCommonEggs: number,
	inventory: { [string]: number },
	equipped: { [string]: number },
	ownedTrails: { string },
	equippedTrailId: string?,
	beatenBosses: { [string]: boolean },
	hasExtraPetSlot: boolean,
	redeemedCodes: { [string]: boolean },
	grantedRobuxPasses: { [string]: boolean },
}

type BossRig = {
	model: Model,
	hrp: BasePart,
	groundOffset: number,
	isHovering: boolean,
	vehicleType: string,
}

type TraderRig = {
	model: Model,
	hrp: BasePart,
	rootJoint: Motor6D,
	leftShoulder: Motor6D,
	rightShoulder: Motor6D,
	baseRootC0: CFrame,
	baseLSC0: CFrame,
	baseRSC0: CFrame,
}

local playerStates: { [Player]: PlayerState } = {}
local activeRaces: { [Player]: boolean } = {}
local companionModels: { [Player]: { AnimalModels.AnimalRig } } = {}
local lastPlayerPos: { [Player]: Vector3 } = {}
local hoverBosses: { { hrp: BasePart, baseCF: CFrame, phase: number } } = {}
local showcaseDragons: { { rig: AnimalModels.AnimalRig, phase: number } } = {}
local traderRigRef: TraderRig? = nil

local TRACK_START_Z = -70
local TRACK_END_Z = -520
local TRACK_LENGTH = math.abs(TRACK_END_Z - TRACK_START_Z)

local function defaultState(): PlayerState
	return {
		coins = 0,
		freeCommonEggs = 1,
		inventory = {},
		equipped = {},
		ownedTrails = {},
		equippedTrailId = nil,
		beatenBosses = {},
		hasExtraPetSlot = false,
		redeemedCodes = {},
		grantedRobuxPasses = {},
	}
end

local function loadPlayerState(player: Player): PlayerState
	local state = defaultState()
	if not dataStore then
		return state
	end
	local ok, saved = pcall(function()
		return dataStore:GetAsync("player_" .. tostring(player.UserId))
	end)
	if ok and type(saved) == "table" then
		state.coins = type(saved.coins) == "number" and saved.coins or 0
		state.freeCommonEggs = type(saved.freeCommonEggs) == "number" and saved.freeCommonEggs or 0
		state.inventory = type(saved.inventory) == "table" and saved.inventory or {}
		state.equipped = type(saved.equipped) == "table" and saved.equipped or {}
		state.ownedTrails = type(saved.ownedTrails) == "table" and saved.ownedTrails or {}
		state.equippedTrailId = type(saved.equippedTrailId) == "string" and saved.equippedTrailId or nil
		state.beatenBosses = type(saved.beatenBosses) == "table" and saved.beatenBosses or {}
		state.hasExtraPetSlot = saved.hasExtraPetSlot == true
		state.redeemedCodes = type(saved.redeemedCodes) == "table" and saved.redeemedCodes or {}
		state.grantedRobuxPasses = type(saved.grantedRobuxPasses) == "table" and saved.grantedRobuxPasses or {}
	end
	return state
end

local function savePlayerState(player: Player)
	local state = playerStates[player]
	if not state or not dataStore then
		return
	end
	pcall(function()
		dataStore:SetAsync("player_" .. tostring(player.UserId), state)
	end)
end

local function getTotalEquipped(state: PlayerState): number
	local total = 0
	for _, count in pairs(state.equipped) do
		total += count
	end
	return total
end

local function getMaxEquipped(state: PlayerState): number
	return GameConfig.GetMaxEquipped(state.hasExtraPetSlot)
end

local function getPlayerSpeed(state: PlayerState): number
	local bonus = 0
	for key, count in pairs(state.equipped) do
		local meta = GameConfig.ANIMAL_MAP[key]
		if meta and count > 0 then
			bonus += meta.speed * count
		end
	end
	return GameConfig.BASE_HUMAN_SPEED + bonus
end

local function getLuckBonus(state: PlayerState): number
	local trail = GameConfig.FindTrail(state.equippedTrailId)
	return trail and trail.luckBonus or 0
end

local function hasOwnedTrail(state: PlayerState, trailId: string): boolean
	for _, id in ipairs(state.ownedTrails) do
		if id == trailId then
			return true
		end
	end
	return false
end

local function updateLeaderstats(player: Player)
	local state = playerStates[player]
	if not state then
		return
	end
	local ls = player:FindFirstChild("leaderstats")
	if not ls then
		return
	end
	local coinsVal = ls:FindFirstChild("Coins") :: IntValue?
	local speedVal = ls:FindFirstChild("Speed") :: IntValue?
	if coinsVal then
		coinsVal.Value = math.floor(state.coins)
	end
	if speedVal then
		speedVal.Value = math.floor(getPlayerSpeed(state))
	end
end

local function formatShort(n: number): string
	if n >= 1000000 then
		return string.format("%.1fM", n / 1000000)
	elseif n >= 1000 then
		if n % 1000 == 0 then
			return tostring(math.floor(n / 1000)) .. "K"
		end
		return string.format("%.1fK", n / 1000)
	end
	return tostring(math.floor(n))
end

local function formatComma(n: number): string
	local s = tostring(math.floor(n))
	while true do
		local nextStr, k = string.gsub(s, "^(-?%d+)(%d%d%d)", "%1,%2")
		s = nextStr
		if k == 0 then
			break
		end
	end
	return s
end

local function makeSign(parent: BasePart, text: string, offsetY: number, width: number, height: number, textColor: Color3?)
	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromOffset(width, height)
	bb.StudsOffset = Vector3.new(0, offsetY, 0)
	bb.Parent = parent

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.fromScale(1, 1)
	lbl.BackgroundTransparency = 1
	lbl.Text = text
	lbl.TextColor3 = textColor or Color3.new(1, 1, 1)
	lbl.TextStrokeTransparency = 0.25
	lbl.Font = Enum.Font.GothamBold
	lbl.TextScaled = true
	lbl.Parent = bb
end

-- Custom Gold Coin Icon (in-game Coins currency, NOT Robux)
local function createCoinIcon(parent: Instance, sizePx: number): Frame
	local coin = Instance.new("Frame")
	coin.Name = "CoinIcon"
	coin.Size = UDim2.fromOffset(sizePx, sizePx)
	coin.BackgroundColor3 = Color3.new(1, 1, 1)
	coin.Parent = parent

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1, 0)
	corner.Parent = coin

	local grad = Instance.new("UIGradient")
	grad.Rotation = 45
	grad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0.0, Color3.fromRGB(254, 240, 138)),
		ColorSequenceKeypoint.new(0.5, Color3.fromRGB(250, 204, 21)),
		ColorSequenceKeypoint.new(1.0, Color3.fromRGB(202, 138, 4)),
	})
	grad.Parent = coin

	local rim = Instance.new("UIStroke")
	rim.Color = Color3.fromRGB(146, 64, 14)
	rim.Thickness = math.max(1.5, math.floor(sizePx * 0.09))
	rim.Parent = coin

	local inner = Instance.new("Frame")
	inner.Size = UDim2.fromScale(0.74, 0.74)
	inner.AnchorPoint = Vector2.new(0.5, 0.5)
	inner.Position = UDim2.fromScale(0.5, 0.5)
	inner.BackgroundColor3 = Color3.fromRGB(234, 179, 8)
	inner.Parent = coin

	local innerCorner = Instance.new("UICorner")
	innerCorner.CornerRadius = UDim.new(1, 0)
	innerCorner.Parent = inner

	local innerRim = Instance.new("UIStroke")
	innerRim.Color = Color3.fromRGB(254, 249, 195)
	innerRim.Thickness = 1
	innerRim.Parent = inner

	local glint = Instance.new("Frame")
	glint.Size = UDim2.fromScale(0.24, 0.24)
	glint.Position = UDim2.fromScale(0.16, 0.14)
	glint.BackgroundColor3 = Color3.new(1, 1, 1)
	glint.BackgroundTransparency = 0.25
	glint.Parent = coin

	local glintCorner = Instance.new("UICorner")
	glintCorner.CornerRadius = UDim.new(1, 0)
	glintCorner.Parent = glint

	local mark = Instance.new("TextLabel")
	mark.Size = UDim2.fromScale(0.9, 0.9)
	mark.AnchorPoint = Vector2.new(0.5, 0.5)
	mark.Position = UDim2.fromScale(0.5, 0.5)
	mark.BackgroundTransparency = 1
	mark.Font = Enum.Font.GothamBlack
	mark.Text = "C"
	mark.TextScaled = true
	mark.TextColor3 = Color3.fromRGB(254, 249, 195)
	mark.TextStrokeColor3 = Color3.fromRGB(120, 53, 15)
	mark.TextStrokeTransparency = 0.15
	mark.Parent = inner

	return coin
end

-- 3D BillboardGui displaying a top header plus a centered Gold Coin icon + amount row
local function makeCurrencySign(parent: BasePart, topText: string, coinAmountText: string, offsetY: number, width: number, topHeight: number, totalHeight: number)
	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromOffset(width, totalHeight)
	bb.StudsOffset = Vector3.new(0, offsetY, 0)
	bb.Parent = parent

	local topLbl = Instance.new("TextLabel")
	topLbl.Size = UDim2.new(1, 0, 0, topHeight)
	topLbl.Position = UDim2.fromOffset(0, 0)
	topLbl.BackgroundTransparency = 1
	topLbl.Text = topText
	topLbl.TextColor3 = Color3.new(1, 1, 1)
	topLbl.TextStrokeTransparency = 0.2
	topLbl.Font = Enum.Font.GothamBold
	topLbl.TextScaled = true
	topLbl.Parent = bb

	local coinRow = Instance.new("Frame")
	coinRow.Size = UDim2.new(1, 0, 0, totalHeight - topHeight)
	coinRow.Position = UDim2.fromOffset(0, topHeight)
	coinRow.BackgroundTransparency = 1
	coinRow.Parent = bb

	local rowLayout = Instance.new("UIListLayout")
	rowLayout.FillDirection = Enum.FillDirection.Horizontal
	rowLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	rowLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	rowLayout.SortOrder = Enum.SortOrder.LayoutOrder
	rowLayout.Padding = UDim.new(0, 6)
	rowLayout.Parent = coinRow

	local icon = createCoinIcon(coinRow, 22)
	icon.LayoutOrder = 1

	local amtLbl = Instance.new("TextLabel")
	amtLbl.LayoutOrder = 2
	amtLbl.Size = UDim2.fromOffset(0, totalHeight - topHeight)
	amtLbl.AutomaticSize = Enum.AutomaticSize.X
	amtLbl.BackgroundTransparency = 1
	amtLbl.Font = Enum.Font.GothamBlack
	amtLbl.TextSize = 20
	amtLbl.Text = coinAmountText
	amtLbl.TextColor3 = Color3.fromRGB(254, 240, 138)
	amtLbl.TextStrokeColor3 = Color3.fromRGB(15, 23, 42)
	amtLbl.TextStrokeTransparency = 0.15
	amtLbl.Parent = coinRow
end

local function weldParts(parentPart: BasePart, childPart: BasePart, offset: CFrame)
	childPart.CFrame = parentPart.CFrame * offset
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = parentPart
	weld.Part1 = childPart
	weld.Parent = childPart
end

local function makeRigPart(model: Model, name: string, size: Vector3, color: Color3, material: Enum.Material?, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	if shape then
		p.Shape = shape
	end
	p.Anchored = false
	p.CanCollide = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = model
	return p
end

local function addWorldTrigger(part: BasePart, actionText: string, objectText: string, onTrigger: (Player) -> (), gamepadKey: Enum.KeyCode?)
	local cd = Instance.new("ClickDetector")
	cd.MaxActivationDistance = 52
	cd.Parent = part
	cd.MouseClick:Connect(onTrigger)

	local pp = Instance.new("ProximityPrompt")
	pp.ActionText = actionText
	pp.ObjectText = objectText
	pp.MaxActivationDistance = 16
	pp.HoldDuration = 0
	pp.RequiresLineOfSight = false
	pp.KeyboardKeyCode = Enum.KeyCode.E
	pp.GamepadKeyCode = gamepadKey or Enum.KeyCode.ButtonX
	pp.Parent = part
	pp.Triggered:Connect(onTrigger)
end

-- Build a standalone, creative 3D Boss Vehicle (no humanoid inside!)
-- All wheeled vehicles have UPRIGHT VERTICAL wheels rolling forward along -Z.
local function buildBossVehicleModel(boss: any, spawnCFrame: CFrame, parent: Instance, showTag: boolean, addTrail: boolean): BossRig
	local s = boss.scale or 1.0
	local vType = boss.vehicleType or "giant_boot"
	local isHovering = (vType == "cosmic_jet")

	local model = Instance.new("Model")
	model.Name = "BossVehicle_" .. tostring(boss.id)
	model.Parent = parent

	local hrp = Instance.new("Part")
	hrp.Name = "VehicleRoot"
	hrp.Size = Vector3.new(2 * s, 2 * s, 2 * s)
	hrp.Transparency = 1
	hrp.Anchored = true
	hrp.CanCollide = false
	hrp.CFrame = spawnCFrame
	hrp.Parent = model
	model.PrimaryPart = hrp

	local darkTire = Color3.fromRGB(24, 24, 27)
	local darkMetal = Color3.fromRGB(30, 41, 59)
	local groundOffset = 2.0 * s
	local signAnchor: BasePart = hrp
	local signHeight = 4.2 * s

	-- Roblox PartType.Cylinder has its circular faces perpendicular to the X-axis by default.
	-- Keeping rotation at identity (no 90 deg Z rotation!) aligns the axle along X so wheels stand VERTICAL & upright!
	local function addVerticalWheel(name: string, radius: number, width: number, offset: CFrame, rimColor: Color3)
		local tire = makeRigPart(model, name, Vector3.new(width, radius * 2, radius * 2), darkTire, Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
		weldParts(hrp, tire, offset)
		local rim = makeRigPart(model, name .. "_Rim", Vector3.new(width + 0.08 * s, radius * 1.15, radius * 1.15), rimColor, Enum.Material.Neon, Enum.PartType.Cylinder)
		weldParts(hrp, rim, offset)
	end

	if vType == "giant_boot" then
		-- Boss 1 (14 SPD, White): Standalone Giant Athletic Running Boot (no person inside!)
		local sole = makeRigPart(model, "BootSole", Vector3.new(3.1 * s, 0.72 * s, 6.2 * s), Color3.fromRGB(248, 250, 252))
		weldParts(hrp, sole, CFrame.new(0, -1.55 * s, -0.4 * s))
		local tread = makeRigPart(model, "BootTread", Vector3.new(3.05 * s, 0.24 * s, 6.15 * s), boss.accent)
		weldParts(hrp, tread, CFrame.new(0, -2.0 * s, -0.4 * s))
		local upper = makeRigPart(model, "BootUpper", Vector3.new(2.85 * s, 2.55 * s, 3.8 * s), Color3.fromRGB(241, 245, 249))
		weldParts(hrp, upper, CFrame.new(0, 0.05 * s, 0.65 * s))
		local toeBox = makeRigPart(model, "BootToe", Vector3.new(2.75 * s, 1.45 * s, 2.5 * s), Color3.fromRGB(226, 232, 240))
		weldParts(hrp, toeBox, CFrame.new(0, -0.52 * s, -2.15 * s))
		local toeCap = makeRigPart(model, "BootToeCap", Vector3.new(2.82 * s, 0.96 * s, 0.95 * s), boss.accent)
		weldParts(hrp, toeCap, CFrame.new(0, -0.78 * s, -3.15 * s))
		local collar = makeRigPart(model, "BootCollar", Vector3.new(3.05 * s, 0.65 * s, 3.2 * s), boss.accent, Enum.Material.Fabric)
		weldParts(hrp, collar, CFrame.new(0, 1.42 * s, 0.75 * s))
		local tongue = makeRigPart(model, "BootTongue", Vector3.new(2.1 * s, 1.15 * s, 0.4 * s), Color3.fromRGB(248, 250, 252))
		weldParts(hrp, tongue, CFrame.new(0, 1.72 * s, -0.82 * s) * CFrame.Angles(math.rad(-20), 0, 0))
		local heelTab = makeRigPart(model, "HeelTab", Vector3.new(0.72 * s, 0.85 * s, 0.28 * s), boss.accent)
		weldParts(hrp, heelTab, CFrame.new(0, 1.75 * s, 2.38 * s) * CFrame.Angles(math.rad(18), 0, 0))
		-- Sporty side wing emblems on both sides of the boot
		for _, side in ipairs({ -1, 1 }) do
			local wing = makeRigPart(model, "BootWing", Vector3.new(0.18 * s, 0.85 * s, 2.2 * s), boss.accent, Enum.Material.Neon)
			weldParts(hrp, wing, CFrame.new(side * 1.52 * s, 0.35 * s, 0.75 * s) * CFrame.Angles(math.rad(14), 0, 0))
		end
		for idx = 1, 4 do
			local lace = makeRigPart(model, "BootLace_" .. tostring(idx), Vector3.new(2.15 * s, 0.16 * s, 0.24 * s), boss.accent)
			weldParts(hrp, lace, CFrame.new(0, (1.15 - idx * 0.34) * s, (-0.75 - idx * 0.42) * s) * CFrame.Angles(math.rad(-22), 0, 0))
		end
		groundOffset = 2.12 * s
		signAnchor = collar
		signHeight = 2.6 * s

	elseif vType == "forest_scooter" then
		-- Boss 2 (140 SPD, Emerald Green): Autonomous Speed Scooter matching its Green platform
		local deepGreen = Color3.fromRGB(20, 83, 45)
		local deck = makeRigPart(model, "ScooterDeck", Vector3.new(2.4 * s, 0.4 * s, 5.6 * s), boss.color, Enum.Material.SmoothPlastic)
		weldParts(hrp, deck, CFrame.new(0, -1.2 * s, 0))
		for _, sx in ipairs({ -1.26 * s, 1.26 * s }) do
			local rail = makeRigPart(model, "LeafRail", Vector3.new(0.2 * s, 0.3 * s, 5.4 * s), boss.accent, Enum.Material.Neon)
			weldParts(hrp, rail, CFrame.new(sx, -1.16 * s, 0))
		end
		local stem = makeRigPart(model, "SteeringStem", Vector3.new(0.36 * s, 4.1 * s, 0.36 * s), deepGreen, Enum.Material.Metal)
		weldParts(hrp, stem, CFrame.new(0, 0.75 * s, -2.2 * s) * CFrame.Angles(math.rad(-14), 0, 0))
		local handle = makeRigPart(model, "Handlebar", Vector3.new(3.1 * s, 0.3 * s, 0.3 * s), deepGreen, Enum.Material.Metal)
		weldParts(hrp, handle, CFrame.new(0, 2.65 * s, -1.72 * s))
		for _, gx in ipairs({ -1.55 * s, 1.55 * s }) do
			local grip = makeRigPart(model, "Grip", Vector3.new(0.45 * s, 0.38 * s, 0.38 * s), boss.accent, Enum.Material.Neon)
			weldParts(hrp, grip, CFrame.new(gx, 2.65 * s, -1.72 * s))
		end
		local shield = makeRigPart(model, "LeafShield", Vector3.new(1.7 * s, 1.5 * s, 0.28 * s), boss.color, Enum.Material.SmoothPlastic)
		weldParts(hrp, shield, CFrame.new(0, 1.55 * s, -2.28 * s) * CFrame.Angles(math.rad(-14), 0, 0))
		local emblem = makeRigPart(model, "LeafGem", Vector3.new(0.7 * s, 0.7 * s, 0.2 * s), boss.accent, Enum.Material.Neon, Enum.PartType.Ball)
		weldParts(shield, emblem, CFrame.new(0, 0, -0.18 * s))
		-- Vertical upright wheels
		addVerticalWheel("WheelFL", 0.68 * s, 0.48 * s, CFrame.new(-1.35 * s, -1.55 * s, -2.15 * s), boss.accent)
		addVerticalWheel("WheelFR", 0.68 * s, 0.48 * s, CFrame.new(1.35 * s, -1.55 * s, -2.15 * s), boss.accent)
		addVerticalWheel("WheelRL", 0.68 * s, 0.48 * s, CFrame.new(-1.35 * s, -1.55 * s, 2.15 * s), boss.accent)
		addVerticalWheel("WheelRR", 0.68 * s, 0.48 * s, CFrame.new(1.35 * s, -1.55 * s, 2.15 * s), boss.accent)
		groundOffset = 2.24 * s
		signAnchor = handle
		signHeight = 2.5 * s

	elseif vType == "cyber_cycle" then
		-- Boss 3 (420 SPD, Cobalt Blue): Autonomous Neon Cyber-Cycle with 2 big VERTICAL wheels
		local chassis = makeRigPart(model, "CycleBody", Vector3.new(1.75 * s, 1.45 * s, 5.4 * s), boss.color, Enum.Material.Metal)
		weldParts(hrp, chassis, CFrame.new(0, -0.45 * s, 0))
		local cowl = makeRigPart(model, "AeroCowl", Vector3.new(1.65 * s, 1.25 * s, 2.5 * s), boss.color, Enum.Material.SmoothPlastic)
		weldParts(hrp, cowl, CFrame.new(0, 0.55 * s, -2.05 * s) * CFrame.Angles(math.rad(28), 0, 0))
		local screen = makeRigPart(model, "Windscreen", Vector3.new(1.45 * s, 0.95 * s, 0.24 * s), boss.accent, Enum.Material.Neon)
		screen.Transparency = 0.22
		weldParts(hrp, screen, CFrame.new(0, 1.45 * s, -2.25 * s) * CFrame.Angles(math.rad(42), 0, 0))
		local seat = makeRigPart(model, "CycleSeat", Vector3.new(1.4 * s, 0.45 * s, 2.2 * s), Color3.fromRGB(30, 58, 138), Enum.Material.SmoothPlastic)
		weldParts(hrp, seat, CFrame.new(0, 0.45 * s, 0.85 * s))
		local neonSide = makeRigPart(model, "CycleNeon", Vector3.new(1.88 * s, 0.3 * s, 4.8 * s), boss.accent, Enum.Material.Neon)
		weldParts(hrp, neonSide, CFrame.new(0, -0.35 * s, 0))
		for _, ex in ipairs({ -0.68 * s, 0.68 * s }) do
			local pipe = makeRigPart(model, "Exhaust", Vector3.new(0.34 * s, 0.34 * s, 1.65 * s), boss.accent, Enum.Material.Neon)
			weldParts(hrp, pipe, CFrame.new(ex, -0.15 * s, 2.95 * s))
		end
		-- Vertical upright motorcycle wheels
		addVerticalWheel("FrontWheel", 1.4 * s, 0.88 * s, CFrame.new(0, -0.82 * s, -2.95 * s), boss.accent)
		addVerticalWheel("RearWheel", 1.45 * s, 1.1 * s, CFrame.new(0, -0.78 * s, 2.75 * s), boss.accent)
		groundOffset = 2.24 * s
		signAnchor = screen
		signHeight = 2.8 * s

	elseif vType == "shadow_chopper" then
		-- Boss 4 (950 SPD, Royal Purple): Autonomous Armored Shadow Chopper matching its Purple platform
		local deepPurple = Color3.fromRGB(88, 28, 135)
		local frame = makeRigPart(model, "ChopperFrame", Vector3.new(2.2 * s, 1.4 * s, 5.8 * s), boss.color, Enum.Material.Metal)
		weldParts(hrp, frame, CFrame.new(0, -0.55 * s, 0))
		local reactor = makeRigPart(model, "VioletReactor", Vector3.new(2.38 * s, 0.95 * s, 2.0 * s), boss.accent, Enum.Material.Neon)
		weldParts(hrp, reactor, CFrame.new(0, -0.35 * s, -0.45 * s))
		for _, fx in ipairs({ -0.72 * s, 0.72 * s }) do
			local fork = makeRigPart(model, "ChopperFork", Vector3.new(0.3 * s, 3.8 * s, 0.3 * s), deepPurple, Enum.Material.Metal)
			weldParts(hrp, fork, CFrame.new(fx, 0.45 * s, -2.85 * s) * CFrame.Angles(math.rad(-32), 0, 0))
			local spike = makeRigPart(model, "ArmorSpike", Vector3.new(0.35 * s, 1.15 * s, 0.35 * s), boss.accent, Enum.Material.Neon)
			weldParts(hrp, spike, CFrame.new(fx * 1.65, 0.55 * s, 0.8 * s) * CFrame.Angles(math.rad(25), 0, fx < 0 and math.rad(22) or math.rad(-22)))
			local pipe = makeRigPart(model, "PlasmaPipe", Vector3.new(0.45 * s, 0.45 * s, 2.3 * s), boss.accent, Enum.Material.Neon)
			weldParts(hrp, pipe, CFrame.new(fx * 1.65, -0.05 * s, 2.9 * s) * CFrame.Angles(math.rad(16), 0, 0))
		end
		local bars = makeRigPart(model, "ChopperBars", Vector3.new(3.8 * s, 0.32 * s, 0.32 * s), deepPurple, Enum.Material.Metal)
		weldParts(hrp, bars, CFrame.new(0, 2.05 * s, -1.85 * s))
		local headlight = makeRigPart(model, "SkullHeadlight", Vector3.new(1.05 * s, 1.05 * s, 0.65 * s), boss.accent, Enum.Material.Neon, Enum.PartType.Ball)
		weldParts(hrp, headlight, CFrame.new(0, 1.15 * s, -2.75 * s))
		-- Vertical upright chopper tires
		addVerticalWheel("ChopperFront", 1.35 * s, 0.88 * s, CFrame.new(0, -0.88 * s, -3.9 * s), boss.accent)
		addVerticalWheel("ChopperRear", 1.48 * s, 1.95 * s, CFrame.new(0, -0.75 * s, 2.9 * s), boss.accent)
		groundOffset = 2.25 * s
		signAnchor = bars
		signHeight = 2.6 * s

	elseif vType == "solar_chariot" then
		-- Boss 5 (1,900 SPD, Solar Gold): Autonomous Golden Solar War-Chariot with 2 giant VERTICAL wheels
		local deck = makeRigPart(model, "ChariotDeck", Vector3.new(4.3 * s, 0.48 * s, 4.8 * s), boss.color, Enum.Material.Metal)
		weldParts(hrp, deck, CFrame.new(0, -1.35 * s, 0))
		local carpet = makeRigPart(model, "RoyalCarpet", Vector3.new(3.7 * s, 0.14 * s, 4.2 * s), Color3.fromRGB(161, 98, 7), Enum.Material.Fabric)
		weldParts(hrp, carpet, CFrame.new(0, -1.08 * s, 0))
		local prow = makeRigPart(model, "ChariotProw", Vector3.new(4.3 * s, 2.85 * s, 0.52 * s), boss.color, Enum.Material.Metal)
		weldParts(hrp, prow, CFrame.new(0, 0.25 * s, -2.35 * s) * CFrame.Angles(math.rad(-14), 0, 0))
		local sunDisk = makeRigPart(model, "SunEmblem", Vector3.new(1.75 * s, 1.75 * s, 0.34 * s), boss.accent, Enum.Material.Neon, Enum.PartType.Ball)
		weldParts(prow, sunDisk, CFrame.new(0, 0.25 * s, -0.28 * s))
		-- Glowing Golden Sun Crest rising above the prow
		local crest = makeRigPart(model, "SunCrest", Vector3.new(2.2 * s, 1.3 * s, 0.28 * s), boss.accent, Enum.Material.Neon)
		weldParts(prow, crest, CFrame.new(0, 1.85 * s, 0))
		for _, sx in ipairs({ -2.1 * s, 2.1 * s }) do
			local wall = makeRigPart(model, "ChariotWall", Vector3.new(0.38 * s, 2.25 * s, 4.6 * s), boss.color, Enum.Material.Metal)
			weldParts(hrp, wall, CFrame.new(sx, -0.05 * s, 0))
			local trim = makeRigPart(model, "GoldTrim", Vector3.new(0.46 * s, 0.26 * s, 4.7 * s), boss.accent, Enum.Material.Neon)
			weldParts(hrp, trim, CFrame.new(sx, 1.1 * s, 0))
			local boost = makeRigPart(model, "SolarJet", Vector3.new(0.9 * s, 0.9 * s, 1.75 * s), boss.accent, Enum.Material.Neon)
			weldParts(hrp, boost, CFrame.new(sx * 0.55, -1.0 * s, 2.85 * s))
		end
		-- Giant vertical golden chariot wheels
		addVerticalWheel("ChariotWheelL", 1.9 * s, 0.52 * s, CFrame.new(-2.7 * s, -0.18 * s, 0.2 * s), boss.accent)
		addVerticalWheel("ChariotWheelR", 1.9 * s, 0.52 * s, CFrame.new(2.7 * s, -0.18 * s, 0.2 * s), boss.accent)
		groundOffset = 2.1 * s
		signAnchor = crest
		signHeight = 2.5 * s

	elseif vType == "magma_hypercar" then
		-- Boss 6 (3,600 SPD, Crimson Red): Autonomous Magma Formula Hyper-Dragster matching its Red platform
		local deepRed = Color3.fromRGB(127, 29, 29)
		local body = makeRigPart(model, "HyperChassis", Vector3.new(3.9 * s, 1.4 * s, 7.8 * s), boss.color, Enum.Material.Metal)
		weldParts(hrp, body, CFrame.new(0, -0.6 * s, 0))
		local canopy = makeRigPart(model, "AeroCanopy", Vector3.new(2.1 * s, 0.95 * s, 3.1 * s), boss.accent, Enum.Material.Neon)
		canopy.Transparency = 0.25
		weldParts(hrp, canopy, CFrame.new(0, 0.45 * s, -0.35 * s))
		local hood = makeRigPart(model, "HyperNose", Vector3.new(2.4 * s, 0.92 * s, 3.3 * s), boss.color, Enum.Material.SmoothPlastic)
		weldParts(hrp, hood, CFrame.new(0, -0.4 * s, -4.3 * s) * CFrame.Angles(math.rad(-10), 0, 0))
		local frontWing = makeRigPart(model, "FrontWing", Vector3.new(5.0 * s, 0.28 * s, 1.2 * s), boss.accent, Enum.Material.Neon)
		weldParts(hrp, frontWing, CFrame.new(0, -1.05 * s, -5.7 * s))
		for _, sx in ipairs({ -2.05 * s, 2.05 * s }) do
			local pod = makeRigPart(model, "SideIntake", Vector3.new(0.88 * s, 1.1 * s, 4.3 * s), deepRed, Enum.Material.Metal)
			weldParts(hrp, pod, CFrame.new(sx, -0.5 * s, 0.2 * s))
			local vent = makeRigPart(model, "MagmaVent", Vector3.new(0.95 * s, 0.36 * s, 3.7 * s), boss.accent, Enum.Material.Neon)
			weldParts(hrp, vent, CFrame.new(sx, -0.3 * s, 0.2 * s))
			local strut = makeRigPart(model, "WingStrut", Vector3.new(0.28 * s, 2.25 * s, 0.82 * s), deepRed, Enum.Material.Metal)
			weldParts(hrp, strut, CFrame.new(sx * 0.72, 0.9 * s, 3.55 * s))
			local burner = makeRigPart(model, "Afterburner", Vector3.new(0.9 * s, 0.9 * s, 1.75 * s), boss.accent, Enum.Material.Neon)
			weldParts(hrp, burner, CFrame.new(sx * 0.45, -0.45 * s, 4.35 * s))
		end
		local rearWing = makeRigPart(model, "RearSpoiler", Vector3.new(5.4 * s, 0.34 * s, 1.5 * s), boss.accent, Enum.Material.Neon)
		weldParts(hrp, rearWing, CFrame.new(0, 2.0 * s, 3.75 * s) * CFrame.Angles(math.rad(14), 0, 0))
		-- 4 vertical upright Formula racing slicks
		addVerticalWheel("HyperFL", 1.08 * s, 0.92 * s, CFrame.new(-2.45 * s, -0.88 * s, -3.45 * s), boss.accent)
		addVerticalWheel("HyperFR", 1.08 * s, 0.92 * s, CFrame.new(2.45 * s, -0.88 * s, -3.45 * s), boss.accent)
		addVerticalWheel("HyperRL", 1.35 * s, 1.38 * s, CFrame.new(-2.65 * s, -0.62 * s, 2.75 * s), boss.accent)
		addVerticalWheel("HyperRR", 1.35 * s, 1.38 * s, CFrame.new(2.65 * s, -0.62 * s, 2.75 * s), boss.accent)
		groundOffset = 2.0 * s
		signAnchor = rearWing
		signHeight = 2.6 * s

	elseif vType == "cosmic_jet" then
		-- Boss 7 (7,500 SPD, Black & White): Autonomous Hovering Black & White Warp-Jet Starship
		local jetBlack = Color3.fromRGB(17, 17, 20)
		local jetWhite = Color3.fromRGB(248, 250, 252)
		local hull = makeRigPart(model, "JetFuselage", Vector3.new(2.85 * s, 1.55 * s, 8.8 * s), jetBlack, Enum.Material.SmoothPlastic)
		weldParts(hrp, hull, CFrame.new(0, 0, 0))
		-- Crisp white racing stripe down the black fuselage
		local stripe = makeRigPart(model, "JetStripe", Vector3.new(1.1 * s, 1.62 * s, 8.6 * s), jetWhite, Enum.Material.SmoothPlastic)
		weldParts(hrp, stripe, CFrame.new(0, 0.02 * s, 0))
		local canopy = makeRigPart(model, "JetCanopy", Vector3.new(1.75 * s, 0.95 * s, 3.6 * s), jetWhite, Enum.Material.Neon)
		canopy.Transparency = 0.15
		weldParts(hrp, canopy, CFrame.new(0, 0.95 * s, -1.1 * s))
		local nose = makeRigPart(model, "JetNose", Vector3.new(1.55 * s, 0.98 * s, 3.4 * s), jetWhite, Enum.Material.SmoothPlastic)
		weldParts(hrp, nose, CFrame.new(0, -0.1 * s, -5.4 * s))
		local noseTip = makeRigPart(model, "NoseTip", Vector3.new(0.75 * s, 0.75 * s, 1.45 * s), jetBlack, Enum.Material.SmoothPlastic)
		weldParts(hrp, noseTip, CFrame.new(0, -0.1 * s, -7.2 * s))
		for _, side in ipairs({ -1, 1 }) do
			local delta = makeRigPart(model, "DeltaWing", Vector3.new(4.5 * s, 0.36 * s, 3.9 * s), jetBlack, Enum.Material.SmoothPlastic)
			weldParts(hrp, delta, CFrame.new(side * 3.25 * s, -0.05 * s, 1.15 * s) * CFrame.Angles(0, side * math.rad(-22), 0))
			local wingStripe = makeRigPart(model, "WingStripe", Vector3.new(4.4 * s, 0.42 * s, 1.1 * s), jetWhite, Enum.Material.SmoothPlastic)
			weldParts(delta, wingStripe, CFrame.new(0, 0.02 * s, 0.1 * s))
			local wingEdge = makeRigPart(model, "WingEdge", Vector3.new(4.6 * s, 0.24 * s, 0.48 * s), jetWhite, Enum.Material.Neon)
			weldParts(delta, wingEdge, CFrame.new(0, 0.08 * s, -1.78 * s))
			local fin = makeRigPart(model, "TailFin", Vector3.new(0.32 * s, 2.4 * s, 2.2 * s), jetWhite, Enum.Material.SmoothPlastic)
			weldParts(hrp, fin, CFrame.new(side * 1.8 * s, 1.45 * s, 3.3 * s) * CFrame.Angles(0, 0, side * math.rad(-18)))
			local finTrim = makeRigPart(model, "TailFinTrim", Vector3.new(0.36 * s, 2.42 * s, 0.55 * s), jetBlack, Enum.Material.SmoothPlastic)
			weldParts(fin, finTrim, CFrame.new(0, 0, -0.65 * s))
		end
		local warpRing = makeRigPart(model, "WarpRing", Vector3.new(3.5 * s, 3.5 * s, 0.68 * s), jetWhite, Enum.Material.Neon)
		warpRing.Transparency = 0.1
		weldParts(hrp, warpRing, CFrame.new(0, 0.1 * s, 4.65 * s))
		local warpCore = makeRigPart(model, "WarpCore", Vector3.new(2.05 * s, 2.05 * s, 1.35 * s), jetBlack, Enum.Material.SmoothPlastic, Enum.PartType.Ball)
		weldParts(hrp, warpCore, CFrame.new(0, 0.1 * s, 4.95 * s))
		groundOffset = 3.2 * s
		signAnchor = canopy
		signHeight = 2.8 * s
	end

	-- Optional glowing race trail when speeding down the 3D Race Track
	if addTrail and boss.id >= 2 then
		local tAtt0 = Instance.new("Attachment")
		tAtt0.Position = Vector3.new(0, 0.9 * s, 2.0 * s)
		tAtt0.Parent = hrp
		local tAtt1 = Instance.new("Attachment")
		tAtt1.Position = Vector3.new(0, -0.9 * s, 2.0 * s)
		tAtt1.Parent = hrp
		local bTrail = Instance.new("Trail")
		bTrail.Attachment0 = tAtt0
		bTrail.Attachment1 = tAtt1
		bTrail.Color = ColorSequence.new(boss.platformColor, boss.accent)
		bTrail.Lifetime = 0.65
		bTrail.LightEmission = 0.5
		bTrail.Parent = hrp
	end

	if showTag then
		makeCurrencySign(
			signAnchor,
			string.format("%s %s\n⚡ %d  |  🎯 %d+", boss.icon or "🏁", boss.difficulty, boss.speed, boss.recommendedSpeed),
			"+" .. formatShort(boss.reward),
			signHeight + 0.4,
			240,
			56,
			88
		)
	end

	return {
		model = model,
		hrp = hrp,
		groundOffset = groundOffset,
		isHovering = isHovering,
		vehicleType = vType,
	}
end

-- Build friendly Human Shopkeeper NPC for the "Grow a Garden" Seed-Shop-style Trail Shop
local function buildHumanTrader(spawnCFrame: CFrame, parent: Instance): TraderRig
	local model = Instance.new("Model")
	model.Name = "TrailTraderNPC"
	model.Parent = parent

	local hrp = Instance.new("Part")
	hrp.Name = "HumanoidRootPart"
	hrp.Size = Vector3.new(2, 2, 1)
	hrp.Transparency = 1
	hrp.Anchored = true
	hrp.CanCollide = false
	hrp.CFrame = spawnCFrame
	hrp.Parent = model
	model.PrimaryPart = hrp

	local shirtColor = Color3.fromRGB(254, 243, 199)
	local apronColor = Color3.fromRGB(22, 163, 74)
	local skinColor = Color3.fromRGB(241, 194, 155)
	local pantsColor = Color3.fromRGB(92, 64, 51)
	local hatColor = Color3.fromRGB(217, 169, 86)

	local torso = makeRigPart(model, "Torso", Vector3.new(1.95, 2.0, 1.0), shirtColor)
	torso.CFrame = hrp.CFrame
	local baseRootC0 = CFrame.new(0, 0, 0)
	local rootJoint = Instance.new("Motor6D")
	rootJoint.Part0 = hrp
	rootJoint.Part1 = torso
	rootJoint.C0 = baseRootC0
	rootJoint.Parent = hrp

	local apronFront = makeRigPart(model, "Apron", Vector3.new(1.65, 1.85, 0.16), apronColor, Enum.Material.Fabric)
	weldParts(torso, apronFront, CFrame.new(0, -0.15, -0.52))
	local pocket = makeRigPart(model, "ApronPocket", Vector3.new(0.95, 0.55, 0.12), Color3.fromRGB(21, 128, 61), Enum.Material.Fabric)
	weldParts(apronFront, pocket, CFrame.new(0, -0.32, -0.08))
	local apronStrap = makeRigPart(model, "ApronStrap", Vector3.new(1.2, 0.22, 1.06), apronColor, Enum.Material.Fabric)
	weldParts(torso, apronStrap, CFrame.new(0, 0.82, 0))

	local head = makeRigPart(model, "Head", Vector3.new(1.25, 1.25, 1.25), skinColor)
	local headMesh = Instance.new("SpecialMesh")
	headMesh.MeshType = Enum.MeshType.Head
	headMesh.Scale = Vector3.new(1.25, 1.25, 1.25)
	headMesh.Parent = head
	weldParts(torso, head, CFrame.new(0, 1.62, 0))

	for _, ex in ipairs({ -0.24, 0.24 }) do
		weldParts(head, makeRigPart(model, "Eye", Vector3.new(0.16, 0.2, 0.1), Color3.fromRGB(15, 23, 42)), CFrame.new(ex, 0.12, -0.62))
		weldParts(head, makeRigPart(model, "Blush", Vector3.new(0.18, 0.1, 0.08), Color3.fromRGB(244, 114, 182)), CFrame.new(ex * 1.45, -0.06, -0.6))
	end
	weldParts(head, makeRigPart(model, "Smile", Vector3.new(0.42, 0.09, 0.08), Color3.fromRGB(127, 29, 29)), CFrame.new(0, -0.22, -0.62))

	weldParts(head, makeRigPart(model, "HatBrim", Vector3.new(2.55, 0.16, 2.55), hatColor, Enum.Material.Fabric), CFrame.new(0, 0.56, 0))
	weldParts(head, makeRigPart(model, "HatCrown", Vector3.new(1.42, 0.72, 1.42), hatColor, Enum.Material.Fabric), CFrame.new(0, 0.94, 0))
	weldParts(head, makeRigPart(model, "HatBand", Vector3.new(1.46, 0.2, 1.46), apronColor, Enum.Material.Fabric), CFrame.new(0, 0.7, 0))

	local leftArm = makeRigPart(model, "LeftArm", Vector3.new(0.75, 1.85, 0.75), shirtColor)
	local rightArm = makeRigPart(model, "RightArm", Vector3.new(0.75, 1.85, 0.75), shirtColor)
	weldParts(leftArm, makeRigPart(model, "LeftHand", Vector3.new(0.78, 0.4, 0.78), skinColor), CFrame.new(0, -0.78, 0))
	weldParts(rightArm, makeRigPart(model, "RightHand", Vector3.new(0.78, 0.4, 0.78), skinColor), CFrame.new(0, -0.78, 0))

	local baseLSC0 = CFrame.new(-1.38, 0.7, 0)
	local leftShoulder = Instance.new("Motor6D")
	leftShoulder.Part0 = torso
	leftShoulder.Part1 = leftArm
	leftShoulder.C0 = baseLSC0
	leftShoulder.C1 = CFrame.new(0, 0.7, 0)
	leftShoulder.Parent = torso

	local baseRSC0 = CFrame.new(1.38, 0.7, 0)
	local rightShoulder = Instance.new("Motor6D")
	rightShoulder.Part0 = torso
	rightShoulder.Part1 = rightArm
	rightShoulder.C0 = baseRSC0
	rightShoulder.C1 = CFrame.new(0, 0.7, 0)
	rightShoulder.Parent = torso

	local leftLeg = makeRigPart(model, "LeftLeg", Vector3.new(0.84, 2.0, 0.84), pantsColor)
	local rightLeg = makeRigPart(model, "RightLeg", Vector3.new(0.84, 2.0, 0.84), pantsColor)
	weldParts(torso, leftLeg, CFrame.new(-0.5, -1.95, 0))
	weldParts(torso, rightLeg, CFrame.new(0.5, -1.95, 0))

	makeSign(head, "✨ Sam", 2.2, 130, 44, Color3.fromRGB(254, 240, 138))

	return {
		model = model,
		hrp = hrp,
		rootJoint = rootJoint,
		leftShoulder = leftShoulder,
		rightShoulder = rightShoulder,
		baseRootC0 = baseRootC0,
		baseLSC0 = baseLSC0,
		baseRSC0 = baseRSC0,
	}
end

-- Attach or update Roblox 3D Trail on the player's HumanoidRootPart
local function applyCharacterTrail(player: Player)
	local state = playerStates[player]
	local character = player.Character
	if not state or not character then
		return
	end
	local hrp = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not hrp then
		return
	end

	local existing = hrp:FindFirstChild("EggRunnerTrail")
	if existing then
		existing:Destroy()
	end

	local trailCfg = GameConfig.FindTrail(state.equippedTrailId)
	if not trailCfg then
		return
	end

	local att0 = hrp:FindFirstChild("TrailAttTop") :: Attachment?
	if not att0 then
		att0 = Instance.new("Attachment")
		att0.Name = "TrailAttTop"
		att0.Position = Vector3.new(0, 1.5, 0)
		att0.Parent = hrp
	end

	local att1 = hrp:FindFirstChild("TrailAttBottom") :: Attachment?
	if not att1 then
		att1 = Instance.new("Attachment")
		att1.Name = "TrailAttBottom"
		att1.Position = Vector3.new(0, -1.5, 0)
		att1.Parent = hrp
	end

	local trail = Instance.new("Trail")
	trail.Name = "EggRunnerTrail"
	trail.Attachment0 = att0
	trail.Attachment1 = att1
	trail.Color = trailCfg.colorSequence
	trail.Lifetime = 0.75
	trail.MinLength = 0.05
	trail.LightEmission = 0.35
	trail.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.05),
		NumberSequenceKeypoint.new(1, 1),
	})
	trail.Parent = hrp
end

-- Spawn up to 9 (or 10 with Extra Pet Slot) full-body articulated 3D animal companions
local function clearCompanions(player: Player)
	local rigs = companionModels[player]
	if rigs then
		for _, rig in ipairs(rigs) do
			if rig.model and rig.model.Parent then
				rig.model:Destroy()
			end
		end
	end
	companionModels[player] = {}
end

local function rebuildCompanions(player: Player)
	clearCompanions(player)
	local state = playerStates[player]
	local character = player.Character
	if not state or not character then
		return
	end
	local hrp = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not hrp then
		return
	end

	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		local spd = getPlayerSpeed(state)
		humanoid.WalkSpeed = math.clamp(16 + math.sqrt(spd) * 0.9, 16, 72)
	end

	local list = {}
	for key, count in pairs(state.equipped) do
		local meta = GameConfig.ANIMAL_MAP[key]
		if meta then
			for _ = 1, count do
				table.insert(list, meta)
			end
		end
	end
	table.sort(list, function(a, b)
		return a.speed > b.speed
	end)

	local folder = Workspace:FindFirstChild("EggRunnerCompanions")
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = "EggRunnerCompanions"
		folder.Parent = Workspace
	end

	local spawned: { AnimalModels.AnimalRig } = {}
	local maxPets = getMaxEquipped(state)
	for i, meta in ipairs(list) do
		if i > maxPets then
			break
		end
		local row = math.floor((i - 1) / 3)
		local col = if i == 10 then 0 else (((i - 1) % 3) - 1)
		local spawnCF = hrp.CFrame * CFrame.new(col * 3.8, -0.8, 4.6 + row * 3.6)
		local rig = AnimalModels.Build(meta.name, spawnCF, folder)
		rig.model.Name = player.Name .. "_Pet_" .. tostring(i) .. "_" .. meta.name
		table.insert(spawned, rig)
	end

	companionModels[player] = spawned
end

local function syncPlayer(player: Player)
	local state = playerStates[player]
	if not state then
		return
	end
	updateLeaderstats(player)
	StateSyncRE:FireClient(player, state)
end

-- Forward declaration for ProximityPrompt direct race launch
local runBossRace: (Player, number) -> any

-- Build all 7 Bosses lined up on exact color-coded platforms (White, Green, Blue, Purple, Yellow, Red, Grey)
-- Small squares near platforms are eliminated; getting close shows a Controller (ButtonX) / Keyboard (E) Race prompt!
local function buildBossLineup(world: Folder)
	local lineupFolder = Instance.new("Folder")
	lineupFolder.Name = "BossLineup"
	lineupFolder.Parent = world

	local startZ = 34
	local spacingZ = -14
	local rowX = -46

	for i, boss in ipairs(GameConfig.BOSSES) do
		local zPos = startZ + (i - 1) * spacingZ
		local pedCenter = Vector3.new(rowX, 0, zPos)
		local pedCF = CFrame.lookAt(pedCenter, Vector3.new(0, 0, zPos))

		-- Single-color Boss Platforms (1: White, 2: Green, 3: Blue, 4: Purple, 5: Yellow, 6: Red; 7: Zebra 50/50)
		local base = Instance.new("Part")
		base.Name = "BossPedestal_" .. tostring(boss.id)
		base.Size = Vector3.new(12.0, 1.6, 12.0)
		base.CFrame = pedCF * CFrame.new(0, 0.8, 0)
		base.Anchored = true
		base.Material = Enum.Material.SmoothPlastic
		base:SetAttribute("BossId", boss.id)
		base.Parent = lineupFolder

		if boss.isBlackAndWhite then
			-- Boss 7: 50% Black / 50% White Zebra Platform (6 equal-width alternating planks)
			base.Transparency = 1
			local numStripes = 6
			local stripeW = 12.0 / numStripes
			for sIdx = 1, numStripes do
				local isWhite = (sIdx % 2 == 0)
				local sx = -6.0 + stripeW * (sIdx - 0.5)
				local plank = Instance.new("Part")
				plank.Name = "Boss7ZebraPlank_" .. tostring(sIdx)
				plank.Size = Vector3.new(stripeW, 1.6, 12.0)
				plank.CFrame = pedCF * CFrame.new(sx, 0.8, 0)
				plank.Anchored = true
				plank.CanCollide = false
				plank.Color = isWhite and Color3.fromRGB(248, 250, 252) or Color3.fromRGB(17, 17, 20)
				plank.Material = Enum.Material.SmoothPlastic
				plank.TopSurface = Enum.SurfaceType.Smooth
				plank.BottomSurface = Enum.SurfaceType.Smooth
				plank.Parent = lineupFolder
			end
		else
			-- Pure single color platform for Bosses 1-6
			base.Color = boss.platformColor
			base.TopSurface = Enum.SurfaceType.Smooth
			base.BottomSurface = Enum.SurfaceType.Smooth
		end

		-- Spawn standalone transportation Boss directly on its platform
		local tempCF = pedCF * CFrame.new(0, 6, 0)
		local rig = buildBossVehicleModel(boss, tempCF, lineupFolder, true, false)
		local bossCF = pedCF * CFrame.new(0, 1.6 + rig.groundOffset, 0)
		rig.hrp.CFrame = bossCF

		if rig.isHovering then
			table.insert(hoverBosses, { hrp = rig.hrp, baseCF = bossCF, phase = i * 0.8 })
		end

		-- ProximityPrompt (Controller ButtonX / Keyboard E) starts the Race directly when close;
		-- ClickDetector opens the Boss Info Card + Race button
		local trigger = Instance.new("Part")
		trigger.Name = "BossTrigger_" .. tostring(boss.id)
		trigger.Size = Vector3.new(12, 10, 12.5)
		trigger.CFrame = pedCF * CFrame.new(0, 5.2, 0)
		trigger.Anchored = true
		trigger.CanCollide = false
		trigger.Transparency = 1
		trigger.Parent = lineupFolder

		local bossId = boss.id
		local cd = Instance.new("ClickDetector")
		cd.MaxActivationDistance = 52
		cd.Parent = trigger
		cd.MouseClick:Connect(function(player)
			SelectBossPromptRE:FireClient(player, bossId)
		end)

		local pp = Instance.new("ProximityPrompt")
		pp.ActionText = "🏁 Race"
		pp.ObjectText = string.format("%s %s · ⚡%d · 🎯%d+ · +%s Coins", boss.icon or "🏁", boss.difficulty, boss.speed, boss.recommendedSpeed, formatShort(boss.reward))
		pp.MaxActivationDistance = 19
		pp.HoldDuration = 0
		pp.RequiresLineOfSight = false
		pp.KeyboardKeyCode = Enum.KeyCode.E
		pp.GamepadKeyCode = Enum.KeyCode.ButtonX
		pp.Parent = trigger
		pp.Triggered:Connect(function(player)
			task.spawn(runBossRace, player, bossId)
		end)
	end
end

-- Cozy "Grow a Garden" Seed-Shop-style Trail Shop with waving Human Trader Sam
local function buildTrailTraderShop(world: Folder)
	local shopFolder = Instance.new("Folder")
	shopFolder.Name = "TrailTraderShop"
	shopFolder.Parent = world

	local center = Vector3.new(22, 0, 46)
	local baseCF = CFrame.lookAt(center, Vector3.new(0, 0, 42))

	local function addPart(name: string, size: Vector3, offset: CFrame, color: Color3, material: Enum.Material, canCollide: boolean?, transparency: number?): Part
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size
		p.CFrame = baseCF * offset
		p.Anchored = true
		p.CanCollide = if canCollide == nil then true else canCollide
		p.Color = color
		p.Material = material
		p.Transparency = transparency or 0
		p.Parent = shopFolder
		return p
	end

	local woodDark = Color3.fromRGB(101, 67, 33)
	local woodWarm = Color3.fromRGB(156, 102, 54)
	local woodLight = Color3.fromRGB(196, 148, 96)

	addPart("DeckFloor", Vector3.new(15, 0.7, 10), CFrame.new(0, 0.35, 0), woodWarm, Enum.Material.WoodPlanks)
	local counter = addPart("ShopCounter", Vector3.new(11.5, 3.2, 2.8), CFrame.new(0, 2.3, -2.0), woodWarm, Enum.Material.WoodPlanks)
	addPart("CounterTop", Vector3.new(12.2, 0.36, 3.4), CFrame.new(0, 4.05, -2.0), woodLight, Enum.Material.Wood)

	for _, px in ipairs({ -5.4, 5.4 }) do
		for _, pz in ipairs({ -2.8, 2.6 }) do
			addPart("StallPost", Vector3.new(0.75, 9.2, 0.75), CFrame.new(px, 5.2, pz), woodDark, Enum.Material.Wood)
		end
	end

	local stripeColors = {
		Color3.fromRGB(22, 163, 74),
		Color3.fromRGB(254, 249, 195),
		Color3.fromRGB(22, 163, 74),
		Color3.fromRGB(254, 249, 195),
		Color3.fromRGB(22, 163, 74),
		Color3.fromRGB(254, 249, 195),
		Color3.fromRGB(22, 163, 74),
	}
	for idx, col in ipairs(stripeColors) do
		local xOff = -6.0 + (idx - 1) * 2.0
		addPart(
			"AwningStripe_" .. tostring(idx),
			Vector3.new(2.02, 0.55, 8.2),
			CFrame.new(xOff, 10.1, -0.3) * CFrame.Angles(math.rad(-14), 0, 0),
			col,
			Enum.Material.Fabric
		)
	end

	-- Wooden Trail Shop signboard with "Trail Shop" painted directly ON the wood board itself
	addPart("ShopSignFrame", Vector3.new(9.8, 2.5, 0.36), CFrame.new(0, 11.4, -3.45), woodLight, Enum.Material.Wood)
	local signBoard = addPart("ShopSign", Vector3.new(9.2, 2.0, 0.5), CFrame.new(0, 11.4, -3.5), woodDark, Enum.Material.Wood)
	for _, face in ipairs({ Enum.NormalId.Front, Enum.NormalId.Back }) do
		local sg = Instance.new("SurfaceGui")
		sg.Name = "TrailShopSurface_" .. face.Name
		sg.Face = face
		sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		sg.PixelsPerStud = 50
		sg.LightInfluence = 0.25
		sg.Parent = signBoard

		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.fromScale(0.94, 0.84)
		lbl.AnchorPoint = Vector2.new(0.5, 0.5)
		lbl.Position = UDim2.fromScale(0.5, 0.5)
		lbl.BackgroundTransparency = 1
		lbl.Font = Enum.Font.GothamBlack
		lbl.Text = "Trail Shop"
		lbl.TextScaled = true
		lbl.TextColor3 = Color3.fromRGB(254, 243, 199)
		lbl.TextStrokeColor3 = Color3.fromRGB(69, 39, 14)
		lbl.TextStrokeTransparency = 0.1
		lbl.Parent = sg
	end

	local vialColors = {
		Color3.fromRGB(255, 255, 255),
		Color3.fromRGB(34, 197, 94),
		Color3.fromRGB(59, 130, 246),
		Color3.fromRGB(147, 51, 234),
		Color3.fromRGB(234, 179, 8),
		Color3.fromRGB(239, 68, 68),
	}
	for idx, col in ipairs(vialColors) do
		local vx = -4.2 + (idx - 1) * 1.65
		local vial = addPart("TrailVial_" .. tostring(idx), Vector3.new(0.65, 1.05, 0.65), CFrame.new(vx, 4.75, -2.1), col, Enum.Material.Neon)
		vial.Transparency = 0.12
		addPart("VialCork_" .. tostring(idx), Vector3.new(0.42, 0.22, 0.42), CFrame.new(vx, 5.36, -2.1), woodDark, Enum.Material.Wood)
	end

	addPart("CrateLeft", Vector3.new(2.2, 2.2, 2.2), CFrame.new(-7.0, 1.8, -0.4), woodWarm, Enum.Material.WoodPlanks)
	addPart("CrateRight", Vector3.new(2.0, 2.0, 2.0), CFrame.new(7.0, 1.7, -0.6), woodWarm, Enum.Material.WoodPlanks)
	for _, lx in ipairs({ -5.4, 5.4 }) do
		local lantern = addPart("Lantern", Vector3.new(0.8, 1.1, 0.8), CFrame.new(lx, 8.2, -3.5), Color3.fromRGB(253, 224, 71), Enum.Material.Neon, false)
		local light = Instance.new("PointLight")
		light.Color = Color3.fromRGB(254, 240, 138)
		light.Range = 20
		light.Brightness = 1.4
		light.Parent = lantern
	end

	local traderCF = baseCF * CFrame.new(0, 0.7 + 3.05, 0.6)
	traderRigRef = buildHumanTrader(traderCF, shopFolder)

	local trigger = addPart("TraderTrigger", Vector3.new(12, 8.5, 6), CFrame.new(0, 4.6, -0.8), Color3.new(1, 1, 1), Enum.Material.SmoothPlastic, false, 1)
	local openTrails = function(player: Player)
		OpenTabRE:FireClient(player, "trails")
	end
	addWorldTrigger(trigger, "Open", "Trail Shop", openTrails, Enum.KeyCode.ButtonX)
	addWorldTrigger(counter, "Open", "Trail Shop", openTrails, Enum.KeyCode.ButtonX)
end

-- Grand 3D Robux Dragon Showcase Pavilion (left of Spawn, displaying all 5 live animated Elemental Dragons)
local function buildRobuxDragonShop(world: Folder)
	local shopFolder = Instance.new("Folder")
	shopFolder.Name = "RobuxDragonShop"
	shopFolder.Parent = world

	local center = Vector3.new(-24, 0, 47)
	local baseCF = CFrame.lookAt(center, Vector3.new(-18, 0, 20))

	local function addPart(name: string, size: Vector3, offset: CFrame, color: Color3, material: Enum.Material, canCollide: boolean?, transparency: number?): Part
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size
		p.CFrame = baseCF * offset
		p.Anchored = true
		p.CanCollide = if canCollide == nil then true else canCollide
		p.Color = color
		p.Material = material
		p.Transparency = transparency or 0
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.Parent = shopFolder
		return p
	end

	local obsidian = Color3.fromRGB(17, 24, 39)
	local slateDark = Color3.fromRGB(30, 41, 59)
	local goldTrim = Color3.fromRGB(250, 204, 21)

	-- Tiered dark obsidian stage with glowing golden trim
	addPart("DragonDeck", Vector3.new(28, 0.7, 9.2), CFrame.new(0, 0.35, 0.6), obsidian, Enum.Material.SmoothPlastic)
	addPart("DeckGoldFront", Vector3.new(28.4, 0.22, 0.38), CFrame.new(0, 0.72, -4.0), goldTrim, Enum.Material.Neon, false)
	addPart("DeckGoldBack", Vector3.new(28.4, 0.22, 0.38), CFrame.new(0, 0.72, 5.2), goldTrim, Enum.Material.Neon, false)

	-- Ornate back arch pillars + "\u{E002} Dragon Shop" marquee board
	for _, px in ipairs({ -12.6, 12.6 }) do
		addPart("ArchPillar", Vector3.new(1.2, 12.5, 1.2), CFrame.new(px, 6.9, 4.4), slateDark, Enum.Material.Metal)
		addPart("PillarGlow", Vector3.new(0.35, 12.0, 0.35), CFrame.new(px, 6.9, 3.7), goldTrim, Enum.Material.Neon, false)
		local orb = addPart("PillarOrb", Vector3.new(1.8, 1.8, 1.8), CFrame.new(px, 13.7, 4.4), goldTrim, Enum.Material.Neon, false)
		orb.Shape = Enum.PartType.Ball
		local light = Instance.new("PointLight")
		light.Color = Color3.fromRGB(254, 240, 138)
		light.Range = 28
		light.Brightness = 1.5
		light.Parent = orb
	end

	addPart("SignFrame", Vector3.new(15.2, 3.0, 0.44), CFrame.new(0, 12.6, 4.4), goldTrim, Enum.Material.Neon, false)
	local signBoard = addPart("DragonShopSign", Vector3.new(14.4, 2.4, 0.65), CFrame.new(0, 12.6, 4.4), obsidian, Enum.Material.SmoothPlastic)
	for _, face in ipairs({ Enum.NormalId.Front, Enum.NormalId.Back }) do
		local sg = Instance.new("SurfaceGui")
		sg.Name = "DragonShopSurface_" .. face.Name
		sg.Face = face
		sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		sg.PixelsPerStud = 55
		sg.LightInfluence = 0.1
		sg.Parent = signBoard

		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.fromScale(0.95, 0.86)
		lbl.AnchorPoint = Vector2.new(0.5, 0.5)
		lbl.Position = UDim2.fromScale(0.5, 0.5)
		lbl.BackgroundTransparency = 1
		lbl.Font = Enum.Font.GothamBlack
		lbl.Text = "\u{E002} Dragon Shop"
		lbl.TextScaled = true
		lbl.TextColor3 = Color3.fromRGB(254, 240, 138)
		lbl.TextStrokeColor3 = Color3.fromRGB(15, 23, 42)
		lbl.TextStrokeTransparency = 0.12
		lbl.Parent = sg
	end

	local openDragonShop = function(player: Player)
		OpenTabRE:FireClient(player, "robux_shop")
	end

	-- Display all 5 live animated Robux Dragons in a heroic crescent (Ultra Elemental Dragon elevated at center!)
	local showcaseOrder = {
		{ id = "lava_dragon",            x = -10.8, z = -0.3, pedH = 1.4, phase = 0.2 },
		{ id = "ice_dragon",             x = -5.4,  z = 0.5,  pedH = 1.9, phase = 1.5 },
		{ id = "ultra_elemental_dragon", x = 0.0,   z = 1.3,  pedH = 2.8, phase = 2.7 },
		{ id = "magma_dragon",           x = 5.4,   z = 0.5,  pedH = 1.9, phase = 4.0 },
		{ id = "shadow_dragon",          x = 10.8,  z = -0.3, pedH = 1.4, phase = 5.2 },
	}

	for _, slot in ipairs(showcaseOrder) do
		local pet = GameConfig.FindRobuxPet(slot.id)
		if pet then
			local pedCol = pet.isPrismatic and goldTrim or pet.eggColor
			local ped = addPart(
				"DragonPed_" .. pet.id,
				Vector3.new(4.2, slot.pedH, 4.2),
				CFrame.new(slot.x, 0.7 + slot.pedH * 0.5, slot.z),
				slateDark,
				Enum.Material.SmoothPlastic
			)
			addPart(
				"DragonPedGlow_" .. pet.id,
				Vector3.new(4.45, 0.22, 4.45),
				CFrame.new(slot.x, 0.7 + slot.pedH + 0.08, slot.z),
				pedCol,
				Enum.Material.Neon,
				false
			)

			local hoverLift = pet.isPrismatic and 2.85 or 2.4
			local dragonCF = baseCF * CFrame.new(slot.x, 0.7 + slot.pedH + hoverLift, slot.z)
			local rig = AnimalModels.Build(pet.name, dragonCF, shopFolder)
			table.insert(showcaseDragons, { rig = rig, phase = slot.phase })

			-- Overhead Billboard showing Dragon Name, Speed, and Robux Price
			local signAnchor = addPart(
				"DragonTag_" .. pet.id,
				Vector3.new(0.4, 0.4, 0.4),
				CFrame.new(slot.x, 0.7 + slot.pedH + (pet.isPrismatic and 6.2 or 5.35), slot.z),
				Color3.new(1, 1, 1),
				Enum.Material.SmoothPlastic,
				false,
				1
			)
			local bb = Instance.new("BillboardGui")
			bb.Size = UDim2.fromOffset(180, 74)
			bb.StudsOffset = Vector3.new(0, 0.6, 0)
			bb.MaxDistance = 85
			bb.Parent = signAnchor

			local card = Instance.new("Frame")
			card.Size = UDim2.fromScale(1, 1)
			card.BackgroundColor3 = Color3.fromRGB(15, 23, 42)
			card.BackgroundTransparency = 0.12
			card.Parent = bb
			local cCorner = Instance.new("UICorner")
			cCorner.CornerRadius = UDim.new(0, 10)
			cCorner.Parent = card
			local cStroke = Instance.new("UIStroke")
			cStroke.Color = pedCol
			cStroke.Thickness = 2
			cStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
			cStroke.Parent = card

			local nameLbl = Instance.new("TextLabel")
			nameLbl.Size = UDim2.new(1, -8, 0, 22)
			nameLbl.Position = UDim2.fromOffset(4, 4)
			nameLbl.BackgroundTransparency = 1
			nameLbl.Font = Enum.Font.GothamBlack
			nameLbl.TextSize = 13
			nameLbl.TextTruncate = Enum.TextTruncate.AtEnd
			nameLbl.TextColor3 = pet.isPrismatic and Color3.fromRGB(254, 240, 138) or Color3.new(1, 1, 1)
			nameLbl.Text = pet.name
			nameLbl.Parent = card

			local spdLbl = Instance.new("TextLabel")
			spdLbl.Size = UDim2.new(1, -8, 0, 20)
			spdLbl.Position = UDim2.fromOffset(4, 26)
			spdLbl.BackgroundTransparency = 1
			spdLbl.Font = Enum.Font.GothamBold
			spdLbl.TextSize = 13
			spdLbl.TextColor3 = Color3.fromRGB(125, 211, 252)
			spdLbl.Text = "⚡ +" .. formatComma(pet.speed)
			spdLbl.Parent = card

			local priceLbl = Instance.new("TextLabel")
			priceLbl.Size = UDim2.new(1, -8, 0, 22)
			priceLbl.Position = UDim2.fromOffset(4, 47)
			priceLbl.BackgroundTransparency = 1
			priceLbl.Font = Enum.Font.GothamBlack
			priceLbl.TextSize = 14
			priceLbl.TextColor3 = Color3.fromRGB(74, 222, 128)
			priceLbl.Text = "\u{E002} " .. formatComma(pet.robuxPrice)
			priceLbl.Parent = card

			local cd = Instance.new("ClickDetector")
			cd.MaxActivationDistance = 42
			cd.Parent = ped
			cd.MouseClick:Connect(openDragonShop)
		end
	end

	local stageTrigger = addPart("DragonShopTrigger", Vector3.new(26, 9, 8.5), CFrame.new(0, 4.8, 0.2), Color3.new(1, 1, 1), Enum.Material.SmoothPlastic, false, 1)
	addWorldTrigger(stageTrigger, "Open", "\u{E002} Dragon Shop", openDragonShop, Enum.KeyCode.ButtonX)
end

-- Build a spectacular Grand Prix 3D Stadium Hyper-Track!
local function buildSpectacularTrack(world: Folder)
	local trackFolder = Instance.new("Folder")
	trackFolder.Name = "SpectacularTrack"
	trackFolder.Parent = world

	local function addTrackPart(
		name: string,
		size: Vector3,
		cf: CFrame,
		color: Color3,
		material: Enum.Material,
		canCollide: boolean?,
		transparency: number?,
		shape: Enum.PartType?
	): Part
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size
		p.CFrame = cf
		p.Anchored = true
		p.CanCollide = if canCollide == nil then true else canCollide
		p.Color = color
		p.Material = material
		p.Transparency = transparency or 0
		if shape then
			p.Shape = shape
		end
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.Parent = trackFolder
		return p
	end

	local trackStartEdge = -66
	local trackEndEdge = TRACK_END_Z - 32
	local fullLen = math.abs(trackEndEdge - trackStartEdge)
	local trackDeckMidZ = (trackStartEdge + trackEndEdge) / 2
	local trackMidZ = (TRACK_START_Z + TRACK_END_Z) / 2

	-- 1. Wide Charcoal Grand Prix Asphalt + Raised Outer Apron Deck (flush with HubPlatform at Z = -66)
	addTrackPart("RaceTrack", Vector3.new(46, 2, fullLen), CFrame.new(0, -1, trackDeckMidZ), Color3.fromRGB(28, 33, 45), Enum.Material.Asphalt, true)
	addTrackPart("StadiumApronL", Vector3.new(26, 1.8, fullLen), CFrame.new(-36, -1.1, trackDeckMidZ), Color3.fromRGB(20, 26, 38), Enum.Material.Concrete, true)
	addTrackPart("StadiumApronR", Vector3.new(26, 1.8, fullLen), CFrame.new(36, -1.1, trackDeckMidZ), Color3.fromRGB(20, 26, 38), Enum.Material.Concrete, true)

	-- 2. Glowing Lane Edge Lines (Electric Cyan for Player side, Blazing Coral for Boss side)
	addTrackPart("EdgeGlowL", Vector3.new(0.55, 0.14, fullLen - 8), CFrame.new(-22.2, 0.08, trackDeckMidZ), Color3.fromRGB(56, 189, 248), Enum.Material.Neon, false)
	addTrackPart("EdgeGlowR", Vector3.new(0.55, 0.14, fullLen - 8), CFrame.new(22.2, 0.08, trackDeckMidZ), Color3.fromRGB(251, 113, 133), Enum.Material.Neon, false)

	-- 3. Dashed Glowing Gold Centerline
	local dashZ = TRACK_START_Z - 6
	local dashIdx = 0
	while dashZ > TRACK_END_Z + 8 do
		dashIdx += 1
		addTrackPart("CenterDash_" .. tostring(dashIdx), Vector3.new(0.7, 0.14, 7.5), CFrame.new(0, 0.08, dashZ), Color3.fromRGB(250, 204, 21), Enum.Material.Neon, false)
		dashZ -= 14
	end

	-- 4. Alternating Red & White F1 Rumble-Strip Curbs + Safety Crash Barriers along both sides
	local curbZ = TRACK_START_Z
	local curbIdx = 0
	while curbZ > TRACK_END_Z - 20 do
		curbIdx += 1
		local isRed = (curbIdx % 2 == 1)
		local curbCol = isRed and Color3.fromRGB(220, 38, 38) or Color3.fromRGB(248, 250, 252)
		for _, side in ipairs({ -1, 1 }) do
			addTrackPart("Curb_" .. tostring(curbIdx), Vector3.new(2.2, 0.28, 8.0), CFrame.new(side * 24.1, 0.14, curbZ), curbCol, Enum.Material.SmoothPlastic, true)
		end
		curbZ -= 8
	end
	for _, side in ipairs({ -1, 1 }) do
		addTrackPart("SafetyWall", Vector3.new(1.2, 2.2, fullLen), CFrame.new(side * 25.8, 1.1, trackDeckMidZ), Color3.fromRGB(51, 65, 85), Enum.Material.Metal, true)
		local railCol = side < 0 and Color3.fromRGB(56, 189, 248) or Color3.fromRGB(251, 113, 133)
		addTrackPart("NeonGuardRail", Vector3.new(0.45, 0.35, fullLen), CFrame.new(side * 25.2, 2.15, trackDeckMidZ), railCol, Enum.Material.Neon, false)
	end

	-- 5. Glowing Floor Speed-Boost Chevrons (>>>) down both lanes pointing toward Finish (-Z)
	local chevZ = TRACK_START_Z - 24
	local chevIdx = 0
	while chevZ > TRACK_END_Z + 20 do
		chevIdx += 1
		for _, lane in ipairs({
			{ x = -11, col = Color3.fromRGB(56, 189, 248) },
			{ x = 11, col = Color3.fromRGB(251, 146, 60) },
		}) do
			addTrackPart(
				"ChevL_" .. tostring(chevIdx),
				Vector3.new(0.65, 0.12, 4.4),
				CFrame.new(lane.x - 1.35, 0.08, chevZ) * CFrame.Angles(0, math.rad(-38), 0),
				lane.col,
				Enum.Material.Neon,
				false
			)
			addTrackPart(
				"ChevR_" .. tostring(chevIdx),
				Vector3.new(0.65, 0.12, 4.4),
				CFrame.new(lane.x + 1.35, 0.08, chevZ) * CFrame.Angles(0, math.rad(38), 0),
				lane.col,
				Enum.Material.Neon,
				false
			)
		end
		chevZ -= 30
	end

	-- 6. Grand Start Gantry Arch with 5 Glowing F1 Start Lights + Grid Boxes
	addTrackPart("StartLine", Vector3.new(45.5, 0.16, 2.4), CFrame.new(0, 0.09, TRACK_START_Z), Color3.fromRGB(56, 189, 248), Enum.Material.Neon, false)
	for _, gx in ipairs({ -11, 11 }) do
		addTrackPart("StartBoxFront", Vector3.new(6.8, 0.14, 0.45), CFrame.new(gx, 0.09, TRACK_START_Z - 3.6), Color3.fromRGB(248, 250, 252), Enum.Material.Neon, false)
		addTrackPart("StartBoxL", Vector3.new(0.45, 0.14, 6.2), CFrame.new(gx - 3.2, 0.09, TRACK_START_Z - 0.5), Color3.fromRGB(248, 250, 252), Enum.Material.Neon, false)
		addTrackPart("StartBoxR", Vector3.new(0.45, 0.14, 6.2), CFrame.new(gx + 3.2, 0.09, TRACK_START_Z - 0.5), Color3.fromRGB(248, 250, 252), Enum.Material.Neon, false)
	end
	for _, side in ipairs({ -1, 1 }) do
		addTrackPart("StartTower", Vector3.new(2.6, 17, 2.6), CFrame.new(side * 25.5, 8.5, TRACK_START_Z), Color3.fromRGB(30, 41, 59), Enum.Material.Metal, true)
		addTrackPart("StartTowerGlow", Vector3.new(0.45, 16, 0.45), CFrame.new(side * 24.1, 8.5, TRACK_START_Z), Color3.fromRGB(56, 189, 248), Enum.Material.Neon, false)
	end
	local startBeam = addTrackPart("StartGantryBeam", Vector3.new(53.5, 3.2, 2.8), CFrame.new(0, 17.5, TRACK_START_Z), Color3.fromRGB(15, 23, 42), Enum.Material.Metal, true)
	local f1LightColors = {
		Color3.fromRGB(239, 68, 68),
		Color3.fromRGB(239, 68, 68),
		Color3.fromRGB(250, 204, 21),
		Color3.fromRGB(34, 197, 94),
		Color3.fromRGB(34, 197, 94),
	}
	for idx, lCol in ipairs(f1LightColors) do
		local lx = -9 + (idx - 1) * 4.5
		addTrackPart("StartPod_" .. tostring(idx), Vector3.new(2.2, 2.2, 3.2), CFrame.new(lx, 17.5, TRACK_START_Z), Color3.fromRGB(30, 41, 59), Enum.Material.Metal, false)
		addTrackPart("StartLamp_" .. tostring(idx), Vector3.new(1.35, 1.35, 3.45), CFrame.new(lx, 17.5, TRACK_START_Z), lCol, Enum.Material.Neon, false, 0, Enum.PartType.Ball)
	end
	makeSign(startBeam, "🏁 GO!", 3.2, 140, 50, Color3.fromRGB(74, 222, 128))

	-- 7. 9 Massive Overhead Neon Turbo-Tunnel Arches cycling through radiant stadium colors
	local archColors = {
		Color3.fromRGB(56, 189, 248),  -- Cyan
		Color3.fromRGB(99, 102, 241),  -- Indigo
		Color3.fromRGB(168, 85, 247),  -- Purple
		Color3.fromRGB(250, 204, 21),  -- Gold
		Color3.fromRGB(251, 146, 60),  -- Blaze Orange
		Color3.fromRGB(244, 63, 94),   -- Neon Crimson
		Color3.fromRGB(34, 197, 94),   -- Emerald
		Color3.fromRGB(56, 189, 248),  -- Cyan
		Color3.fromRGB(250, 204, 21),  -- Gold
	}
	for idx, aCol in ipairs(archColors) do
		local az = TRACK_START_Z - 42 - (idx - 1) * 46
		for _, side in ipairs({ -1, 1 }) do
			-- Angled futuristic stadium rib legs
			addTrackPart(
				"ArchLeg_" .. tostring(idx),
				Vector3.new(2.2, 21, 2.2),
				CFrame.new(side * 26.5, 9.5, az) * CFrame.Angles(0, 0, side * math.rad(12)),
				Color3.fromRGB(30, 41, 59),
				Enum.Material.Metal,
				true
			)
			addTrackPart(
				"ArchLegGlow_" .. tostring(idx),
				Vector3.new(0.65, 20.5, 0.8),
				CFrame.new(side * 25.3, 9.5, az) * CFrame.Angles(0, 0, side * math.rad(12)),
				aCol,
				Enum.Material.Neon,
				false
			)
		end
		-- Overhead arched crown beam + glowing neon under-strip
		local archTopBar = addTrackPart("ArchTop_" .. tostring(idx), Vector3.new(49.5, 2.2, 2.4), CFrame.new(0, 20.4, az), Color3.fromRGB(15, 23, 42), Enum.Material.Metal, false)
		addTrackPart("ArchGlow_" .. tostring(idx), Vector3.new(48.5, 0.75, 1.3), CFrame.new(0, 19.1, az), aCol, Enum.Material.Neon, false)

		-- Hidden Secret Code #3 ("i eat bugs"): text painted directly on the top surface of arch #2 (bluey-purple indigo bar), no plate
		if idx == 2 then
			local sg = Instance.new("SurfaceGui")
			sg.Name = "SecretCodeSurface"
			sg.Face = Enum.NormalId.Top
			sg.LightInfluence = 0
			sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
			sg.PixelsPerStud = 50
			sg.Parent = archTopBar

			local codeTxt = Instance.new("TextLabel")
			codeTxt.Size = UDim2.fromScale(1, 1)
			codeTxt.BackgroundTransparency = 1
			codeTxt.Font = Enum.Font.GothamBlack
			codeTxt.TextScaled = true
			codeTxt.TextColor3 = Color3.fromRGB(224, 231, 255)
			codeTxt.TextStrokeColor3 = Color3.fromRGB(15, 23, 42)
			codeTxt.TextStrokeTransparency = 0.2
			codeTxt.Text = "i eat bugs"
			codeTxt.Parent = sg
		end
		-- Glowing corner diamond accents
		for _, side in ipairs({ -1, 1 }) do
			addTrackPart(
				"ArchGem_" .. tostring(idx),
				Vector3.new(2.6, 2.6, 2.6),
				CFrame.new(side * 23.5, 20.2, az) * CFrame.Angles(0, 0, math.rad(45)),
				aCol,
				Enum.Material.Neon,
				false
			)
		end
	end

	-- 8. Tiered Stadium Grandstands with Colorful Cheering Spectators on Both Sides
	local crowdColors = {
		Color3.fromRGB(239, 68, 68),
		Color3.fromRGB(59, 130, 246),
		Color3.fromRGB(34, 197, 94),
		Color3.fromRGB(250, 204, 21),
		Color3.fromRGB(168, 85, 247),
		Color3.fromRGB(249, 115, 22),
		Color3.fromRGB(236, 72, 153),
	}
	local skinTones = {
		Color3.fromRGB(241, 194, 155),
		Color3.fromRGB(198, 134, 66),
		Color3.fromRGB(255, 219, 172),
		Color3.fromRGB(141, 85, 36),
	}
	for _, standZ in ipairs({ -150, -280, -410 }) do
		for _, side in ipairs({ -1, 1 }) do
			local baseX = side * 34.5
			local canopyCol = side < 0 and Color3.fromRGB(37, 99, 235) or Color3.fromRGB(220, 38, 38)
			-- 4 stepped bleacher tiers
			for tier = 1, 4 do
				local tx = baseX + side * (tier - 1) * 3.2
				local ty = tier * 2.1
				addTrackPart("Bleacher_" .. tostring(tier), Vector3.new(3.2, ty, 64), CFrame.new(tx, ty / 2, standZ), Color3.fromRGB(51, 65, 85), Enum.Material.Concrete, true)
				addTrackPart("SeatBench_" .. tostring(tier), Vector3.new(1.5, 0.35, 63), CFrame.new(tx - side * 0.5, ty + 0.2, standZ), canopyCol, Enum.Material.SmoothPlastic, false)

				-- Cheering spectator silhouettes seated along each row
				for sIdx = 1, 9 do
					local sz = standZ - 26 + (sIdx - 1) * 6.5
					local shirtCol = crowdColors[((tier * 5 + sIdx + (side > 0 and 3 or 0)) % #crowdColors) + 1]
					local skinCol = skinTones[((tier + sIdx) % #skinTones) + 1]
					addTrackPart("FanBody", Vector3.new(1.1, 1.5, 1.3), CFrame.new(tx - side * 0.4, ty + 1.1, sz), shirtCol, Enum.Material.SmoothPlastic, false)
					addTrackPart("FanHead", Vector3.new(0.95, 0.95, 0.95), CFrame.new(tx - side * 0.4, ty + 2.35, sz), skinCol, Enum.Material.SmoothPlastic, false, 0, Enum.PartType.Ball)
				end
			end
			-- Grandstand Roof Canopy + Support Posts
			local roofX = baseX + side * 5.2
			for _, pz in ipairs({ -30, 0, 30 }) do
				addTrackPart("StandPost", Vector3.new(0.8, 16, 0.8), CFrame.new(baseX + side * 10.5, 8, standZ + pz), Color3.fromRGB(30, 41, 59), Enum.Material.Metal, true)
			end
			addTrackPart("StandRoof", Vector3.new(16, 0.8, 66), CFrame.new(roofX, 16.5, standZ) * CFrame.Angles(0, 0, side * math.rad(-10)), canopyCol, Enum.Material.Metal, false)
			addTrackPart("StandRoofGlow", Vector3.new(0.6, 0.5, 66), CFrame.new(baseX - side * 2.2, 15.2, standZ), Color3.fromRGB(248, 250, 252), Enum.Material.Neon, false)

			-- Hidden Secret Code #2 ("spectatorbooth"): behind the last red spectator booth on the right, before the finish line
			if standZ == -410 and side == 1 then
				local boothCodePlaque = addTrackPart(
					"SecretCodeSpectatorBooth",
					Vector3.new(0.28, 2.1, 9.6),
					CFrame.new(baseX + 3 * 3.2 + 1.78, 4.2, standZ),
					Color3.fromRGB(15, 23, 42),
					Enum.Material.SmoothPlastic,
					false
				)
				local sg = Instance.new("SurfaceGui")
				sg.Face = Enum.NormalId.Right
				sg.LightInfluence = 0
				sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
				sg.PixelsPerStud = 70
				sg.Parent = boothCodePlaque

				local bg = Instance.new("Frame")
				bg.Size = UDim2.fromScale(1, 1)
				bg.BackgroundColor3 = Color3.fromRGB(15, 23, 42)
				bg.BorderSizePixel = 0
				bg.Parent = sg

				local st = Instance.new("UIStroke")
				st.Color = Color3.fromRGB(250, 204, 21)
				st.Thickness = 4
				st.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
				st.Parent = bg

				local hdr = Instance.new("TextLabel")
				hdr.Size = UDim2.new(1, -12, 0.34, 0)
				hdr.Position = UDim2.new(0, 6, 0.06, 0)
				hdr.BackgroundTransparency = 1
				hdr.Font = Enum.Font.GothamBold
				hdr.TextScaled = true
				hdr.TextColor3 = Color3.fromRGB(148, 163, 184)
				hdr.Text = "SECRET CODE"
				hdr.Parent = bg

				local lbl = Instance.new("TextLabel")
				lbl.Size = UDim2.new(1, -12, 0.56, 0)
				lbl.Position = UDim2.new(0, 6, 0.38, 0)
				lbl.BackgroundTransparency = 1
				lbl.Font = Enum.Font.GothamBlack
				lbl.TextScaled = true
				lbl.TextColor3 = Color3.fromRGB(254, 240, 138)
				lbl.TextStrokeColor3 = Color3.fromRGB(2, 6, 23)
				lbl.TextStrokeTransparency = 0.2
				lbl.Text = "spectatorbooth"
				lbl.Parent = bg
			end
		end
	end

	-- 9. Towering Stadium Floodlight Masts illuminating the race track
	for _, fz in ipairs({ -95, -175, -255, -335, -415, -495 }) do
		for _, side in ipairs({ -1, 1 }) do
			addTrackPart("LightMast", Vector3.new(1.4, 34, 1.4), CFrame.new(side * 46, 17, fz), Color3.fromRGB(71, 85, 105), Enum.Material.Metal, true)
			local headCF = CFrame.new(side * 43, 33.5, fz) * CFrame.Angles(0, 0, side * math.rad(28))
			addTrackPart("LightHousing", Vector3.new(2.0, 4.6, 8.5), headCF, Color3.fromRGB(15, 23, 42), Enum.Material.Metal, false)
			local bulb = addTrackPart("LightPanel", Vector3.new(0.45, 3.8, 7.6), headCF * CFrame.new(-side * 1.1, 0, 0), Color3.fromRGB(254, 249, 195), Enum.Material.Neon, false)
			local pl = Instance.new("PointLight")
			pl.Color = Color3.fromRGB(254, 249, 195)
			pl.Range = 55
			pl.Brightness = 1.6
			pl.Parent = bulb
		end
	end

	-- 10. Final-Stretch Flaming Stadium Braziers lining the last 60 studs before Finish!
	for _, bz in ipairs({ TRACK_END_Z + 55, TRACK_END_Z + 35, TRACK_END_Z + 15 }) do
		for _, side in ipairs({ -1, 1 }) do
			addTrackPart("TorchPillar", Vector3.new(2.2, 8.5, 2.2), CFrame.new(side * 28.2, 4.25, bz), Color3.fromRGB(202, 138, 4), Enum.Material.Metal, true)
			local bowl = addTrackPart("TorchBowl", Vector3.new(3.4, 1.4, 3.4), CFrame.new(side * 28.2, 9.1, bz), Color3.fromRGB(251, 146, 60), Enum.Material.Neon, false)
			local fire = Instance.new("Fire")
			fire.Color = Color3.fromRGB(251, 146, 60)
			fire.SecondaryColor = Color3.fromRGB(239, 68, 68)
			fire.Size = 6
			fire.Heat = 12
			fire.Parent = bowl
		end
	end

	-- 11. Grand Checkered Finish Line + Golden Trophy Monument + Celebration Sparkles!
	local numTiles = 16
	local tileW = 46 / numTiles
	for row = 0, 1 do
		for col = 0, numTiles - 1 do
			local isWhite = ((row + col) % 2 == 0)
			local tx = -23 + tileW * (col + 0.5)
			local tz = TRACK_END_Z - 1.5 + row * 3.0
			addTrackPart(
				"FinishTile",
				Vector3.new(tileW, 0.22, 3.0),
				CFrame.new(tx, 0.12, tz),
				isWhite and Color3.fromRGB(248, 250, 252) or Color3.fromRGB(15, 23, 42),
				isWhite and Enum.Material.Neon or Enum.Material.SmoothPlastic,
				false
			)
		end
	end

	for _, side in ipairs({ -1, 1 }) do
		local px = side * 24.8
		addTrackPart("FinishPillar", Vector3.new(3.4, 22, 3.4), CFrame.new(px, 11, TRACK_END_Z), Color3.fromRGB(234, 179, 8), Enum.Material.Metal, true)
		for ringY = 4, 18, 4.5 do
			addTrackPart("FinishRing", Vector3.new(4.1, 0.65, 4.1), CFrame.new(px, ringY, TRACK_END_Z), Color3.fromRGB(254, 240, 138), Enum.Material.Neon, false)
		end
		local orb = addTrackPart("FinishTrophyOrb", Vector3.new(4.6, 4.6, 4.6), CFrame.new(px, 24.4, TRACK_END_Z), Color3.fromRGB(250, 204, 21), Enum.Material.Neon, false, 0, Enum.PartType.Ball)
		local sparkle = Instance.new("ParticleEmitter")
		sparkle.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(250, 204, 21)),
			ColorSequenceKeypoint.new(0.5, Color3.fromRGB(56, 189, 248)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(244, 63, 94)),
		})
		sparkle.Rate = 28
		sparkle.Speed = NumberRange.new(8, 18)
		sparkle.Lifetime = NumberRange.new(1.0, 2.0)
		sparkle.SpreadAngle = Vector2.new(55, 55)
		sparkle.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.9), NumberSequenceKeypoint.new(1, 0) })
		sparkle.Parent = orb
	end

	local archTop = addTrackPart("FinishArchTop", Vector3.new(53, 4.0, 3.2), CFrame.new(0, 21.5, TRACK_END_Z), Color3.fromRGB(15, 23, 42), Enum.Material.Metal, true)
	-- Checkered pattern across the front of the Finish Arch
	for c = 0, 13 do
		local cx = -22.75 + c * 3.5
		for r = 0, 1 do
			local isW = ((c + r) % 2 == 0)
			addTrackPart(
				"ArchCheck",
				Vector3.new(3.4, 1.5, 0.3),
				CFrame.new(cx, 20.75 + r * 1.5, TRACK_END_Z + 1.65),
				isW and Color3.fromRGB(248, 250, 252) or Color3.fromRGB(15, 23, 42),
				isW and Enum.Material.Neon or Enum.Material.SmoothPlastic,
				false
			)
		end
	end
	addTrackPart("FinishGoldTrimTop", Vector3.new(53.4, 0.5, 3.6), CFrame.new(0, 23.75, TRACK_END_Z), Color3.fromRGB(250, 204, 21), Enum.Material.Neon, false)
	addTrackPart("FinishGoldTrimBot", Vector3.new(53.4, 0.5, 3.6), CFrame.new(0, 19.25, TRACK_END_Z), Color3.fromRGB(250, 204, 21), Enum.Material.Neon, false)
	makeSign(archTop, "🏁 FINISH", 3.6, 200, 62, Color3.fromRGB(254, 240, 138))
end

-- Build 3D World
local function buildWorld()
	local existing = Workspace:FindFirstChild("EggRunnerWorld")
	if existing then
		existing:Destroy()
	end
	table.clear(hoverBosses)
	table.clear(showcaseDragons)
	traderRigRef = nil

	local baseplate = Workspace:FindFirstChild("Baseplate")
	if baseplate and baseplate:IsA("BasePart") then
		baseplate.Position = Vector3.new(0, -16, 0)
	end

	local world = Instance.new("Folder")
	world.Name = "EggRunnerWorld"
	world.Parent = Workspace

	local hub = Instance.new("Part")
	hub.Name = "HubPlatform"
	hub.Size = Vector3.new(138, 2, 124)
	hub.Position = Vector3.new(0, -1, -4)
	hub.Anchored = true
	hub.Material = Enum.Material.SmoothPlastic
	hub.Color = Color3.fromRGB(30, 41, 59)
	hub.Parent = world

	local walkway = Instance.new("Part")
	walkway.Name = "CenterWalkway"
	walkway.Size = Vector3.new(14, 0.14, 108)
	walkway.Position = Vector3.new(0, 0.08, -10)
	walkway.Anchored = true
	walkway.CanCollide = false
	walkway.Color = Color3.fromRGB(51, 65, 85)
	walkway.Material = Enum.Material.SmoothPlastic
	walkway.Parent = world

	-- Glowing runway guide strips leading from Spawn toward the Grand Prix Race Track
	for _, wx in ipairs({ -6.8, 6.8 }) do
		local strip = Instance.new("Part")
		strip.Name = "WalkwayGlow"
		strip.Size = Vector3.new(0.35, 0.16, 108)
		strip.Position = Vector3.new(wx, 0.1, -10)
		strip.Anchored = true
		strip.CanCollide = false
		strip.Color = Color3.fromRGB(56, 189, 248)
		strip.Material = Enum.Material.Neon
		strip.Parent = world
	end

	-- Original classic Roblox SpawnLocation pad (neutral grey + default SpawnLocation decal)
	local spawnLoc = Instance.new("SpawnLocation")
	spawnLoc.Name = "SpawnLocation"
	spawnLoc.Size = Vector3.new(12, 1, 12)
	spawnLoc.Position = Vector3.new(0, 0.5, 46)
	spawnLoc.Anchored = true
	spawnLoc.Transparency = 0
	spawnLoc.Material = Enum.Material.Plastic
	spawnLoc.Color = Color3.fromRGB(163, 162, 165)
	spawnLoc.TopSurface = Enum.SurfaceType.Smooth
	spawnLoc.BottomSurface = Enum.SurfaceType.Smooth
	spawnLoc.Neutral = true
	spawnLoc.Duration = 0
	spawnLoc.Parent = world

	local spawnDecal = Instance.new("Decal")
	spawnDecal.Name = "Decal"
	spawnDecal.Face = Enum.NormalId.Top
	spawnDecal.Texture = "rbxasset://textures/SpawnLocation.png"
	spawnDecal.Parent = spawnLoc

	buildBossLineup(world)

	local eggStartZ = 34
	local eggSpacingZ = -14
	local eggRowX = 46
	for i, egg in ipairs(GameConfig.EGGS) do
		local zPos = eggStartZ + (i - 1) * eggSpacingZ
		local shortName = string.gsub(egg.name, " Egg$", "")

		local base = Instance.new("Part")
		base.Name = "Pedestal_" .. egg.id
		base.Size = Vector3.new(7.5, 2, 7.5)
		base.Position = Vector3.new(eggRowX, 1, zPos)
		base.Anchored = true
		base.Color = egg.color
		base.Material = Enum.Material.SmoothPlastic
		base.TopSurface = Enum.SurfaceType.Smooth
		base.BottomSurface = Enum.SurfaceType.Smooth
		base.Parent = world

		local eggPart = Instance.new("Part")
		eggPart.Name = "Egg_" .. egg.id
		eggPart.Size = Vector3.new(4.2, 5.5, 4.2)
		eggPart.Anchored = true
		eggPart.CanCollide = false
		eggPart.CanTouch = false
		eggPart.CFrame = CFrame.new(eggRowX, 5.0, zPos)
		eggPart.Color = egg.color
		eggPart.Material = Enum.Material.SmoothPlastic
		eggPart.Parent = world

		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Scale = Vector3.new(1, 1.3, 1)
		mesh.Parent = eggPart

		if egg.isBlackAndWhite then
			-- 50% White / 50% Black Zebra Pedestal
			base.Transparency = 1
			local pStripes = 6
			local pW = 7.5 / pStripes
			for pIdx = 1, pStripes do
				local pPart = Instance.new("Part")
				pPart.Name = "SecretPedZebra_" .. tostring(pIdx)
				pPart.Size = Vector3.new(pW, 2, 7.5)
				pPart.Position = Vector3.new(eggRowX - 3.75 + pW * (pIdx - 0.5), 1, zPos)
				pPart.Anchored = true
				pPart.CanCollide = false
				pPart.Color = (pIdx % 2 == 0) and Color3.fromRGB(248, 250, 252) or Color3.fromRGB(17, 17, 20)
				pPart.Material = Enum.Material.SmoothPlastic
				pPart.Parent = world
			end

			-- Seamless smooth 50% White / 50% Black Zebra Egg matching the exact 4.2 x 7.15 x 4.2 ovoid shape
			-- Uses complementary CSG subtraction on a smooth sphere then stretches Y by sy = (5.5 * 1.3) / 4.2
			local eggCenter = Vector3.new(eggRowX, 5.0, zPos)
			task.spawn(function()
				local ok = pcall(function()
					local tiltCF = CFrame.new(eggCenter) * CFrame.Angles(0, 0, math.rad(16))

					local function makeSphereTemplate(): Part
						local sp = Instance.new("Part")
						sp.Shape = Enum.PartType.Ball
						sp.Size = Vector3.new(4.2, 4.2, 4.2)
						sp.CFrame = CFrame.new(eggCenter)
						sp.Transparency = 1
						sp.Anchored = true
						sp.CanCollide = false
						sp.Parent = world
						return sp
					end

					local function makeSlab(uMin: number, uMax: number): Part
						local slab = Instance.new("Part")
						slab.Size = Vector3.new(10, uMax - uMin, 10)
						slab.CFrame = tiltCF * CFrame.new(0, (uMin + uMax) / 2, 0)
						slab.Anchored = true
						slab.CanCollide = false
						return slab
					end

					-- 6 symmetric equal-thickness bands covering [-2.1, +2.1] -> exact 50% Black / 50% White
					local blackCutters: { BasePart } = {
						makeSlab(-3.0, -1.4),
						makeSlab(-0.7, 0.0),
						makeSlab(0.7, 1.4),
					}
					local whiteCutters: { BasePart } = {
						makeSlab(-1.4, -0.7),
						makeSlab(0.0, 0.7),
						makeSlab(1.4, 3.0),
					}

					local opts = {
						CollisionFidelity = Enum.CollisionFidelity.Box,
						RenderFidelity = Enum.RenderFidelity.Precise,
						SplitApart = false,
					}

					local spBlack = makeSphereTemplate()
					local spWhite = makeSphereTemplate()
					local blackRes = GeometryService:SubtractAsync(spBlack, whiteCutters, opts)
					local whiteRes = GeometryService:SubtractAsync(spWhite, blackCutters, opts)

					spBlack:Destroy()
					spWhite:Destroy()
					for _, c in ipairs(blackCutters) do
						c:Destroy()
					end
					for _, c in ipairs(whiteCutters) do
						c:Destroy()
					end

					local blackPiece = blackRes and blackRes[1]
					local whitePiece = whiteRes and whiteRes[1]
					if blackPiece and whitePiece and world.Parent then
						local sy = (5.5 * 1.3) / 4.2
						local pieces = {
							{ part = blackPiece, name = "SecretEggZebra_Black", color = Color3.fromRGB(17, 17, 20) },
							{ part = whitePiece, name = "SecretEggZebra_White", color = Color3.fromRGB(248, 250, 252) },
						}
						for _, info in ipairs(pieces) do
							local p = info.part
							local origPos = p.Position
							p.Name = info.name
							p.Anchored = true
							p.CanCollide = false
							p.CanQuery = false
							p.CanTouch = false
							p.Transparency = 0
							p.UsePartColor = true
							p.Color = info.color
							p.Material = Enum.Material.SmoothPlastic
							p.Size = Vector3.new(p.Size.X, p.Size.Y * sy, p.Size.Z)
							p.CFrame = CFrame.new(
								origPos.X,
								eggCenter.Y + (origPos.Y - eggCenter.Y) * sy,
								origPos.Z
							)
							p.Parent = world
						end
						eggPart.Transparency = 1
					end
				end)
				if not ok then
					-- Fallback keeps the smooth ovoid egg visible if CSG is unavailable
					eggPart.Transparency = 0
				end
			end)
		end

		makeCurrencySign(eggPart, shortName, formatShort(egg.price), 4.7, 175, 34, 68)

		addWorldTrigger(eggPart, "🥚 Open", formatShort(egg.price) .. " Coins", function(player)
			InspectEggPromptRE:FireClient(player, egg.id)
		end, Enum.KeyCode.ButtonX)
	end

	-- Hidden Secret Code #1 ("ohnocoloco1"): tucked directly under the main platform,
	-- right at the outer edge (+X = 69), behind the Secret Zebra Egg (X = 46, Z = -50)
	local secretZ = eggStartZ + (#GameConfig.EGGS - 1) * eggSpacingZ -- -50 (aligned directly behind Secret Zebra Egg)
	local function addCodeSurface(target: BasePart, face: Enum.NormalId, showHeader: boolean)
		local sg = Instance.new("SurfaceGui")
		sg.Face = face
		sg.LightInfluence = 0
		sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		sg.PixelsPerStud = 70
		sg.Parent = target

		local bg = Instance.new("Frame")
		bg.Size = UDim2.fromScale(1, 1)
		bg.BackgroundColor3 = Color3.fromRGB(15, 23, 42)
		bg.BorderSizePixel = 0
		bg.Parent = sg

		local stroke = Instance.new("UIStroke")
		stroke.Color = Color3.fromRGB(56, 189, 248)
		stroke.Thickness = 4
		stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		stroke.Parent = bg

		if showHeader then
			local hdr = Instance.new("TextLabel")
			hdr.Size = UDim2.new(1, -12, 0.34, 0)
			hdr.Position = UDim2.new(0, 6, 0.06, 0)
			hdr.BackgroundTransparency = 1
			hdr.Font = Enum.Font.GothamBold
			hdr.TextScaled = true
			hdr.TextColor3 = Color3.fromRGB(148, 163, 184)
			hdr.Text = "SECRET CODE"
			hdr.Parent = bg
		end

		local codeLbl = Instance.new("TextLabel")
		codeLbl.Size = showHeader and UDim2.new(1, -12, 0.56, 0) or UDim2.new(1, -12, 0.84, 0)
		codeLbl.Position = showHeader and UDim2.new(0, 6, 0.38, 0) or UDim2.new(0, 6, 0.08, 0)
		codeLbl.BackgroundTransparency = 1
		codeLbl.Font = Enum.Font.GothamBlack
		codeLbl.TextScaled = true
		codeLbl.TextColor3 = Color3.fromRGB(125, 211, 252)
		codeLbl.TextStrokeColor3 = Color3.fromRGB(2, 6, 23)
		codeLbl.TextStrokeTransparency = 0.2
		codeLbl.Text = "ohnocoloco1"
		codeLbl.Parent = bg
	end

	-- Hanging edge-lip plaque right under the +X rim of HubPlatform (Y = -2 to -3.6)
	local edgePlaque = Instance.new("Part")
	edgePlaque.Name = "SecretCodeEdgePlaque_1"
	edgePlaque.Size = Vector3.new(0.32, 1.5, 6.4)
	edgePlaque.Position = Vector3.new(68.7, -2.75, secretZ)
	edgePlaque.Anchored = true
	edgePlaque.CanCollide = false
	edgePlaque.Color = Color3.fromRGB(15, 23, 42)
	edgePlaque.Material = Enum.Material.SmoothPlastic
	edgePlaque.Parent = world
	addCodeSurface(edgePlaque, Enum.NormalId.Right, true)
	addCodeSurface(edgePlaque, Enum.NormalId.Left, true)

	-- Underside plaque flat against the bottom of HubPlatform right at the edge
	local underPlaque = Instance.new("Part")
	underPlaque.Name = "SecretCodeUnderPlaque_1"
	underPlaque.Size = Vector3.new(5.6, 0.24, 2.2)
	underPlaque.Position = Vector3.new(66.1, -2.12, secretZ)
	underPlaque.Anchored = true
	underPlaque.CanCollide = false
	underPlaque.Color = Color3.fromRGB(15, 23, 42)
	underPlaque.Material = Enum.Material.SmoothPlastic
	underPlaque.Parent = world
	addCodeSurface(underPlaque, Enum.NormalId.Bottom, false)

	buildTrailTraderShop(world)
	buildRobuxDragonShop(world)
	buildSpectacularTrack(world)
end

-- 3D Running Competition against the chosen standalone Boss Vehicle
runBossRace = function(player: Player, bossId: number)
	if activeRaces[player] then
		return { ok = false, message = "Race already in progress." }
	end
	local state = playerStates[player]
	local boss = GameConfig.FindBoss(bossId)
	local character = player.Character
	local hrp = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not state or not boss or not hrp then
		return { ok = false, message = "Character not ready." }
	end

	activeRaces[player] = true
	RaceStateRE:FireClient(player, {
		racing = true,
		bossIcon = boss.icon or "🏁",
		bossName = boss.name,
		bossTitle = boss.title,
		difficulty = boss.difficulty,
	})

	local playerSpeed = getPlayerSpeed(state)
	local maxSpeed = math.max(playerSpeed, boss.speed, 1)

	local tempCF = CFrame.lookAt(Vector3.new(11, 5, TRACK_START_Z), Vector3.new(11, 5, TRACK_END_Z))
	local bossRig = buildBossVehicleModel(boss, tempCF, Workspace, false, true)
	bossRig.hrp.CFrame = CFrame.lookAt(
		Vector3.new(11, bossRig.groundOffset, TRACK_START_Z),
		Vector3.new(11, bossRig.groundOffset, TRACK_END_Z)
	)

	-- Compute exact grounded standing height for this avatar so feet stay on the Y=0 track (not floating)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local groundY = 3.0
	if humanoid then
		if humanoid.RigType == Enum.HumanoidRigType.R15 then
			groundY = humanoid.HipHeight + hrp.Size.Y * 0.5
		else
			groundY = 2.0 + hrp.Size.Y * 0.5 + humanoid.HipHeight
		end
	end

	local originalAnchored = hrp.Anchored
	local originalAutoRotate = humanoid and humanoid.AutoRotate or true
	if humanoid then
		humanoid.AutoRotate = false
	end
	hrp.Anchored = true
	hrp.AssemblyLinearVelocity = Vector3.zero
	hrp.AssemblyAngularVelocity = Vector3.zero
	hrp.CFrame = CFrame.lookAt(Vector3.new(-11, groundY, TRACK_START_Z), Vector3.new(-11, groundY, TRACK_END_Z))

	local crossTargetZ = TRACK_END_Z - 3
	local totalDist = math.abs(crossTargetZ - TRACK_START_Z)
	local duration = 4.8
	local elapsed = 0
	local humanPassed = false
	local bossPassed = false
	local finalHumanZ = TRACK_START_Z
	local finalBossZ = TRACK_START_Z

	while elapsed < duration and not humanPassed and not bossPassed do
		local dt = RunService.Heartbeat:Wait()
		if not player.Parent or not hrp.Parent then
			break
		end
		elapsed = math.min(duration, elapsed + dt)
		local t = elapsed / duration
		local ease = 1 - math.pow(1 - t, 1.35)

		local pDist = totalDist * ease * (playerSpeed / maxSpeed)
		local bDist = totalDist * ease * (boss.speed / maxSpeed)

		finalHumanZ = TRACK_START_Z - pDist
		finalBossZ = TRACK_START_Z - bDist

		local bossBob = 0
		local bossPitch = 0
		if bossRig.vehicleType == "giant_boot" then
			bossBob = math.abs(math.sin(elapsed * 11)) * 1.2
			bossPitch = math.sin(elapsed * 11) * math.rad(-12)
		elseif bossRig.isHovering then
			bossBob = math.sin(elapsed * 5) * 0.65
		else
			bossBob = math.abs(math.sin(elapsed * 24)) * 0.06
		end

		local pPos = Vector3.new(-11, groundY, finalHumanZ)
		local bPos = Vector3.new(11, bossRig.groundOffset + bossBob, finalBossZ)

		hrp.CFrame = CFrame.lookAt(pPos, pPos + Vector3.new(0, 0, -1))
		bossRig.hrp.CFrame = CFrame.lookAt(bPos, bPos + Vector3.new(0, 0, -1)) * CFrame.Angles(bossPitch, 0, 0)

		humanPassed = finalHumanZ <= crossTargetZ
		bossPassed = finalBossZ <= crossTargetZ
	end

	task.wait(0.5)
	if bossRig.model and bossRig.model.Parent then
		bossRig.model:Destroy()
	end
	if hrp.Parent then
		hrp.Anchored = originalAnchored
		if humanoid and humanoid.Parent then
			humanoid.AutoRotate = originalAutoRotate
		end
		hrp.CFrame = CFrame.lookAt(Vector3.new(0, groundY + 0.4, 42), Vector3.new(0, groundY + 0.4, 0))
	end
	activeRaces[player] = nil

	local won = humanPassed and (finalHumanZ < finalBossZ)
	if won then
		state.coins += boss.reward
		state.beatenBosses[tostring(boss.id)] = true
		syncPlayer(player)
	end

	local result = {
		ok = true,
		won = won,
		reward = won and boss.reward or 0,
		playerSpeed = playerSpeed,
		bossSpeed = boss.speed,
		bossIcon = boss.icon or "🏁",
		bossName = boss.name,
		bossTitle = boss.title,
		difficulty = boss.difficulty,
	}

	RaceStateRE:FireClient(player, { racing = false, result = result })
	return result
end

-- RemoteFunction Router
ActionRF.OnServerInvoke = function(player: Player, action: string, payload: any)
	local deadline = os.clock() + 5
	while not playerStates[player] and player.Parent and os.clock() < deadline do
		task.wait(0.05)
	end
	local state = playerStates[player]
	if not state then
		return { ok = false, message = "Loading player data..." }
	end

	if action == "GetState" then
		return { ok = true, state = state }
	end

	if action == "OpenEgg" then
		local eggId = tostring(payload)
		local egg = GameConfig.FindEgg(eggId)
		if not egg then
			return { ok = false, message = "Invalid egg." }
		end
		local isFree = (egg.id == "common" and state.freeCommonEggs > 0)
		if not isFree and state.coins < egg.price then
			return { ok = false, message = "Not enough coins! Need " .. tostring(egg.price - math.floor(state.coins)) .. " more." }
		end

		if isFree then
			state.freeCommonEggs -= 1
		else
			state.coins -= egg.price
		end

		local luck = getLuckBonus(state)
		local animal, effChance = GameConfig.RollAnimal(egg, luck)
		local key = egg.id .. ":" .. animal.name
		local isNew = (state.inventory[key] or 0) == 0
		state.inventory[key] = (state.inventory[key] or 0) + 1

		syncPlayer(player)
		return {
			ok = true,
			eggName = egg.name,
			eggId = egg.id,
			key = key,
			animal = animal,
			effectiveChance = effChance,
			isNew = isNew,
		}
	end

	if action == "EquipCompanion" then
		local key = tostring(payload)
		local owned = state.inventory[key] or 0
		local eq = state.equipped[key] or 0
		local maxEq = getMaxEquipped(state)
		if owned <= eq or getTotalEquipped(state) >= maxEq then
			return { ok = false, message = "Pets full (max " .. tostring(maxEq) .. ") or none available." }
		end
		state.equipped[key] = eq + 1
		rebuildCompanions(player)
		syncPlayer(player)
		return { ok = true }
	end

	if action == "UnequipCompanion" then
		local key = tostring(payload)
		local eq = state.equipped[key] or 0
		if eq <= 0 then
			return { ok = false }
		end
		if eq == 1 then
			state.equipped[key] = nil
		else
			state.equipped[key] = eq - 1
		end
		rebuildCompanions(player)
		syncPlayer(player)
		return { ok = true }
	end

	if action == "DeleteCompanion" then
		local key = tostring(payload)
		local owned = state.inventory[key] or 0
		if owned <= 0 then
			return { ok = false }
		end
		local nextOwned = owned - 1
		if nextOwned <= 0 then
			state.inventory[key] = nil
			state.equipped[key] = nil
		else
			state.inventory[key] = nextOwned
			if (state.equipped[key] or 0) > nextOwned then
				state.equipped[key] = nextOwned
			end
		end
		rebuildCompanions(player)
		syncPlayer(player)
		return { ok = true }
	end

	if action == "EquipBest" then
		local list = {}
		for key, count in pairs(state.inventory) do
			local meta = GameConfig.ANIMAL_MAP[key]
			if meta and count > 0 then
				table.insert(list, { key = key, owned = count, speed = meta.speed })
			end
		end
		table.sort(list, function(a, b)
			return a.speed > b.speed
		end)
		local best = {}
		local slotsLeft = getMaxEquipped(state)
		for _, item in ipairs(list) do
			if slotsLeft <= 0 then
				break
			end
			local take = math.min(item.owned, slotsLeft)
			best[item.key] = take
			slotsLeft -= take
		end
		state.equipped = best
		rebuildCompanions(player)
		syncPlayer(player)
		return { ok = true }
	end

	if action == "BuyExtraPetSlot" then
		if state.hasExtraPetSlot then
			return { ok = false, message = "Already unlocked (10 slots)!" }
		end
		local passId = GameConfig.EXTRA_SLOT_GAMEPASS_ID
		local prodId = GameConfig.EXTRA_SLOT_DEV_PRODUCT_ID

		if passId and passId > 0 then
			if not RunService:IsStudio() then
				local ok, owns = pcall(function()
					return MarketplaceService:UserOwnsGamePassAsync(player.UserId, passId)
				end)
				if ok and owns then
					state.hasExtraPetSlot = true
					savePlayerState(player)
					syncPlayer(player)
					return { ok = true, unlocked = true }
				end
			end
			local promptOk, promptErr = pcall(function()
				MarketplaceService:PromptGamePassPurchase(player, passId)
			end)
			if not promptOk then
				warn("PromptGamePassPurchase failed:", promptErr)
				return { ok = false, message = "Could not open Robux checkout. Check Game Pass ID." }
			end
			return { ok = true, prompted = true }
		elseif prodId and prodId > 0 then
			local promptOk, promptErr = pcall(function()
				MarketplaceService:PromptProductPurchase(player, prodId)
			end)
			if not promptOk then
				warn("PromptProductPurchase failed:", promptErr)
				return { ok = false, message = "Could not open Robux checkout. Check Product ID." }
			end
			return { ok = true, prompted = true }
		else
			return {
				ok = false,
				message = "Set 49 Robux Game Pass ID in GameConfig (Creator Hub)!",
			}
		end
	end

	if action == "UnequipAll" then
		state.equipped = {}
		rebuildCompanions(player)
		syncPlayer(player)
		return { ok = true }
	end

	if action == "BuyTrail" then
		local trailId = tostring(payload)
		local trail = GameConfig.FindTrail(trailId)
		if not trail then
			return { ok = false, message = "Invalid trail." }
		end
		if hasOwnedTrail(state, trail.id) then
			return { ok = false, message = "Already owned." }
		end
		if state.coins < trail.price then
			return { ok = false, message = "Need " .. tostring(trail.price - math.floor(state.coins)) .. " more coins." }
		end
		state.coins -= trail.price
		table.insert(state.ownedTrails, trail.id)
		state.equippedTrailId = trail.id
		applyCharacterTrail(player)
		syncPlayer(player)
		return { ok = true }
	end

	if action == "EquipTrail" then
		if payload == nil or payload == "" then
			state.equippedTrailId = nil
		else
			local trailId = tostring(payload)
			if not hasOwnedTrail(state, trailId) then
				return { ok = false, message = "Trail not owned." }
			end
			state.equippedTrailId = trailId
		end
		applyCharacterTrail(player)
		syncPlayer(player)
		return { ok = true }
	end

	if action == "RedeemCode" then
		local raw = tostring(payload or "")
		local trimmed = string.match(raw, "^%s*(.-)%s*$") or ""
		local codeKey = string.lower(trimmed)
		if codeKey == "" then
			return { ok = false, message = "Enter a code first!" }
		end
		local def = GameConfig.CODES[codeKey]
		if not def then
			return { ok = false, message = "Invalid code!" }
		end
		state.redeemedCodes = state.redeemedCodes or {}
		if state.redeemedCodes[codeKey] then
			return { ok = false, message = "Code already redeemed!" }
		end
		local petMeta = GameConfig.ANIMAL_MAP[def.petKey]
		if not petMeta then
			return { ok = false, message = "Reward unavailable." }
		end
		state.redeemedCodes[codeKey] = true
		state.inventory[def.petKey] = (state.inventory[def.petKey] or 0) + 1
		savePlayerState(player)
		syncPlayer(player)
		return {
			ok = true,
			key = def.petKey,
			animal = petMeta,
		}
	end

	if action == "BuyRobuxPet" then
		local pet = GameConfig.FindRobuxPet(tostring(payload))
		if not pet then
			return { ok = false, message = "Invalid Robux pet." }
		end
		local prodId = pet.devProductId
		local passId = pet.gamePassId
		if prodId and prodId > 0 then
			local promptOk, promptErr = pcall(function()
				MarketplaceService:PromptProductPurchase(player, prodId)
			end)
			if not promptOk then
				warn("PromptProductPurchase failed for " .. pet.name .. ":", promptErr)
				return { ok = false, message = "Could not open Robux checkout. Check Product ID." }
			end
			return { ok = true, prompted = true }
		elseif passId and passId > 0 then
			if not RunService:IsStudio() then
				local ok, owns = pcall(function()
					return MarketplaceService:UserOwnsGamePassAsync(player.UserId, passId)
				end)
				if ok and owns then
					state.grantedRobuxPasses = state.grantedRobuxPasses or {}
					if not state.grantedRobuxPasses[tostring(passId)] then
						state.grantedRobuxPasses[tostring(passId)] = true
						state.inventory[pet.key] = (state.inventory[pet.key] or 0) + 1
						savePlayerState(player)
						syncPlayer(player)
						return { ok = true, unlocked = true, key = pet.key, animal = pet }
					end
					return { ok = false, message = "Already unlocked " .. pet.name .. "!" }
				end
			end
			local promptOk, promptErr = pcall(function()
				MarketplaceService:PromptGamePassPurchase(player, passId)
			end)
			if not promptOk then
				warn("PromptGamePassPurchase failed for " .. pet.name .. ":", promptErr)
				return { ok = false, message = "Could not open Robux checkout. Check Game Pass ID." }
			end
			return { ok = true, prompted = true }
		else
			return {
				ok = false,
				message = string.format(
					"Set %s (\u{E002} %s) Product ID in GameConfig (Creator Hub)!",
					pet.name,
					formatComma(pet.robuxPrice)
				),
			}
		end
	end

	if action == "StartRace" then
		return runBossRace(player, tonumber(payload) or 1)
	end

	if action == "ResetData" then
		if activeRaces[player] then
			return { ok = false, message = "Wait for race to finish." }
		end
		playerStates[player] = defaultState()
		applyCharacterTrail(player)
		rebuildCompanions(player)
		syncPlayer(player)
		return { ok = true }
	end

	return { ok = false, message = "Unknown action." }
end

-- Grant 10th Pet Slot or Robux Dragon ONLY after Roblox confirms the real Game Pass purchase
MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, passId, wasPurchased)
	if not wasPurchased then
		return
	end
	local state = playerStates[player]
	if not state then
		return
	end
	if GameConfig.EXTRA_SLOT_GAMEPASS_ID > 0 and passId == GameConfig.EXTRA_SLOT_GAMEPASS_ID then
		state.hasExtraPetSlot = true
		savePlayerState(player)
		syncPlayer(player)
		return
	end
	local robuxPet = GameConfig.FindRobuxPetByPassId(passId)
	if robuxPet then
		state.grantedRobuxPasses = state.grantedRobuxPasses or {}
		state.grantedRobuxPasses[tostring(passId)] = true
		state.inventory[robuxPet.key] = (state.inventory[robuxPet.key] or 0) + 1
		savePlayerState(player)
		syncPlayer(player)
	end
end)

-- Grant 10th Pet Slot or Robux Dragon ONLY after Roblox confirms the real Developer Product purchase
MarketplaceService.ProcessReceipt = function(receiptInfo)
	local player = Players:GetPlayerByUserId(receiptInfo.PlayerId)
	if not player then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	local state = playerStates[player]
	if not state then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	if GameConfig.EXTRA_SLOT_DEV_PRODUCT_ID > 0 and receiptInfo.ProductId == GameConfig.EXTRA_SLOT_DEV_PRODUCT_ID then
		state.hasExtraPetSlot = true
		savePlayerState(player)
		syncPlayer(player)
		return Enum.ProductPurchaseDecision.PurchaseGranted
	end
	local robuxPet = GameConfig.FindRobuxPetByProductId(receiptInfo.ProductId)
	if robuxPet then
		state.inventory[robuxPet.key] = (state.inventory[robuxPet.key] or 0) + 1
		savePlayerState(player)
		syncPlayer(player)
		return Enum.ProductPurchaseDecision.PurchaseGranted
	end
	return Enum.ProductPurchaseDecision.NotProcessedYet
end

-- Heartbeat: following articulated 3D animal companions + hovering Starlight Warp-Jet + waving Trader Sam + 3D Dragon Showcase
RunService.Heartbeat:Connect(function()
	local t = os.clock()
	for player, rigs in pairs(companionModels) do
		local character = player.Character
		local hrp = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if hrp and #rigs > 0 then
			local prevPos = lastPlayerPos[player]
			local curPos = hrp.Position
			local movedDist = prevPos and (curPos - prevPos).Magnitude or 0
			lastPlayerPos[player] = curPos

			local isMoving = (activeRaces[player] == true)
				or (hrp.AssemblyLinearVelocity.Magnitude > 1.5)
				or (movedDist > 0.08)

			-- Keep companions upright facing the player's horizontal look direction
			local look = hrp.CFrame.LookVector
			local flatLook = Vector3.new(look.X, 0, look.Z)
			local baseCF = if flatLook.Magnitude > 0.01
				then CFrame.lookAt(curPos, curPos + flatLook.Unit)
				else CFrame.new(curPos)

			for i, rig in ipairs(rigs) do
				if rig.root and rig.root.Parent then
					local row = math.floor((i - 1) / 3)
					local col = if i == 10 then 0 else (((i - 1) % 3) - 1)
					local offset = Vector3.new(col * 3.8, rig.yOffset, 4.6 + row * 3.6)
					local targetCFrame = baseCF * CFrame.new(offset)
					rig.root.CFrame = rig.root.CFrame:Lerp(targetCFrame, 0.28)
					AnimalModels.Animate(rig, t, i * 0.9, isMoving)
				end
			end
		end
	end

	for _, h in ipairs(hoverBosses) do
		if h.hrp and h.hrp.Parent then
			h.hrp.CFrame = h.baseCF * CFrame.new(0, math.sin(t * 2.6 + h.phase) * 0.55, 0)
		end
	end

	for _, d in ipairs(showcaseDragons) do
		if d.rig and d.rig.root and d.rig.root.Parent then
			AnimalModels.Animate(d.rig, t, d.phase, false)
		end
	end

	if traderRigRef and traderRigRef.hrp and traderRigRef.hrp.Parent then
		local wave = math.rad(132) + math.sin(t * 4.2) * math.rad(16)
		traderRigRef.rightShoulder.C0 = traderRigRef.baseRSC0 * CFrame.Angles(0, 0, wave)
		traderRigRef.leftShoulder.C0 = traderRigRef.baseLSC0 * CFrame.Angles(math.sin(t * 2.4) * math.rad(5), 0, 0)
		traderRigRef.rootJoint.C0 = traderRigRef.baseRootC0 * CFrame.new(0, math.sin(t * 2.4) * 0.05, 0)
	end
end)

local function onPlayerAdded(player: Player)
	if playerStates[player] then
		return
	end
	local state = loadPlayerState(player)
	if RunService:IsStudio() then
		-- Creators automatically own their own Game Pass on Roblox; start at 9 slots in Studio
		-- so the 9-to-10 upgrade button and Robux checkout prompt can always be previewed & tested.
		state.hasExtraPetSlot = false
	elseif GameConfig.EXTRA_SLOT_GAMEPASS_ID <= 0 and GameConfig.EXTRA_SLOT_DEV_PRODUCT_ID <= 0 then
		state.hasExtraPetSlot = false
	elseif GameConfig.EXTRA_SLOT_GAMEPASS_ID > 0 then
		local ok, owns = pcall(function()
			return MarketplaceService:UserOwnsGamePassAsync(player.UserId, GameConfig.EXTRA_SLOT_GAMEPASS_ID)
		end)
		if ok then
			state.hasExtraPetSlot = owns == true
		end
	end
	if not RunService:IsStudio() then
		state.grantedRobuxPasses = state.grantedRobuxPasses or {}
		local grantedAny = false
		for _, pet in ipairs(GameConfig.ROBUX_PETS) do
			if pet.gamePassId and pet.gamePassId > 0 and not state.grantedRobuxPasses[tostring(pet.gamePassId)] then
				local ok, owns = pcall(function()
					return MarketplaceService:UserOwnsGamePassAsync(player.UserId, pet.gamePassId)
				end)
				if ok and owns then
					state.grantedRobuxPasses[tostring(pet.gamePassId)] = true
					state.inventory[pet.key] = (state.inventory[pet.key] or 0) + 1
					grantedAny = true
				end
			end
		end
		if grantedAny then
			playerStates[player] = state
			savePlayerState(player)
		end
	end
	playerStates[player] = state

	local ls = Instance.new("Folder")
	ls.Name = "leaderstats"
	ls.Parent = player

	local coinsVal = Instance.new("IntValue")
	coinsVal.Name = "Coins"
	coinsVal.Value = math.floor(state.coins)
	coinsVal.Parent = ls

	local speedVal = Instance.new("IntValue")
	speedVal.Name = "Speed"
	speedVal.Value = math.floor(getPlayerSpeed(state))
	speedVal.Parent = ls

	local function onCharacterAdded()
		task.wait(0.25)
		applyCharacterTrail(player)
		rebuildCompanions(player)
		syncPlayer(player)
	end

	player.CharacterAdded:Connect(onCharacterAdded)
	if player.Character then
		task.spawn(onCharacterAdded)
	end

	syncPlayer(player)
end

Players.PlayerAdded:Connect(onPlayerAdded)
for _, existingPlayer in ipairs(Players:GetPlayers()) do
	task.spawn(onPlayerAdded, existingPlayer)
end

Players.PlayerRemoving:Connect(function(player)
	savePlayerState(player)
	clearCompanions(player)
	playerStates[player] = nil
	activeRaces[player] = nil
	lastPlayerPos[player] = nil
end)

game:BindToClose(function()
	for _, player in ipairs(Players:GetPlayers()) do
		savePlayerState(player)
	end
end)

task.spawn(function()
	while true do
		task.wait(60)
		for _, player in ipairs(Players:GetPlayers()) do
			savePlayerState(player)
		end
	end
end)

buildWorld()
