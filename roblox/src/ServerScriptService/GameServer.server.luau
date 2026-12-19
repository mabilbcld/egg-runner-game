--!strict
-- Authoritative server script for Egg Runner (Roblox)
-- Builds the 3D Hub with:
--  * All 7 creative-silhouette Bosses lined up in a row so you can walk up to the one you want to race
--  * All 7 colored 3D Eggs lined up across the hub
--  * A cozy "Grow a Garden" Seed-Shop-style Trail Shop stall with an animated Human Trader NPC
--  * 3D Race Track with Finish Arch, up to 9 following 3D companions, 3D Trails & DataStore persistence

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local DataStoreService = game:GetService("DataStoreService")
local Workspace = game:GetService("Workspace")

local SharedFolder = ReplicatedStorage:WaitForChild("EggRunnerShared")
local GameConfig = require(SharedFolder:WaitForChild("GameConfig"))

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
}

type BossRig = {
	model: Model,
	hrp: BasePart,
	rootJoint: Motor6D,
	leftShoulder: Motor6D,
	rightShoulder: Motor6D,
	leftHip: Motor6D,
	rightHip: Motor6D,
	baseRootC0: CFrame,
	baseLSC0: CFrame,
	baseRSC0: CFrame,
	baseLHC0: CFrame,
	baseRHC0: CFrame,
	groundOffset: number,
	isHovering: boolean,
	vehicleType: string,
}

type IdleActor = {
	rig: BossRig,
	baseCF: CFrame,
	mode: string, -- "boss_idle" | "boss_hover" | "trader_wave"
	phaseOffset: number,
}

local playerStates: { [Player]: PlayerState } = {}
local activeRaces: { [Player]: boolean } = {}
local companionModels: { [Player]: { BasePart } } = {}
local idleActors: { IdleActor } = {}

local TRACK_START_Z = -70
local TRACK_END_Z = -370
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

local function addWorldTrigger(part: BasePart, actionText: string, objectText: string, onTrigger: (Player) -> ())
	local cd = Instance.new("ClickDetector")
	cd.MaxActivationDistance = 52
	cd.Parent = part
	cd.MouseClick:Connect(onTrigger)

	local pp = Instance.new("ProximityPrompt")
	pp.ActionText = actionText
	pp.ObjectText = objectText
	pp.MaxActivationDistance = 15
	pp.HoldDuration = 0
	pp.Parent = part
	pp.Triggered:Connect(onTrigger)
end

-- Build a creative, articulated 3D character rig with distinct silhouettes for each of the 7 Bosses
local function buildBossCharacter(boss: any, spawnCFrame: CFrame, parent: Instance, showTag: boolean, addTrail: boolean): BossRig
	local s = boss.scale or 1.0
	local style = boss.style or "jogger"
	local isBulky = (style == "shadow_knight" or style == "inferno_demon")
	local isHovering = (style == "celestial")

	local model = Instance.new("Model")
	model.Name = "BossChar_" .. tostring(boss.id)
	model.Parent = parent

	local hrp = Instance.new("Part")
	hrp.Name = "HumanoidRootPart"
	hrp.Size = Vector3.new(2 * s, 2 * s, 1 * s)
	hrp.Transparency = 1
	hrp.Anchored = true
	hrp.CanCollide = false
	hrp.CFrame = spawnCFrame
	hrp.Parent = model
	model.PrimaryPart = hrp

	local torsoWidth = isBulky and (2.45 * s) or (1.95 * s)
	local torsoDepth = isBulky and (1.3 * s) or (1.0 * s)
	local torso = makeRigPart(model, "Torso", Vector3.new(torsoWidth, 2.05 * s, torsoDepth), boss.color, isBulky and Enum.Material.Metal or Enum.Material.SmoothPlastic)
	torso.CFrame = hrp.CFrame
	local baseRootC0 = CFrame.new(0, 0, 0)
	local rootJoint = Instance.new("Motor6D")
	rootJoint.Name = "RootJoint"
	rootJoint.Part0 = hrp
	rootJoint.Part1 = torso
	rootJoint.C0 = baseRootC0
	rootJoint.Parent = hrp

	-- Belt / Waist trim
	local belt = makeRigPart(model, "Belt", Vector3.new(torsoWidth + 0.08 * s, 0.28 * s, torsoDepth + 0.08 * s), Color3.fromRGB(15, 23, 42), Enum.Material.Metal)
	weldParts(torso, belt, CFrame.new(0, -0.82 * s, 0))

	-- Head
	local head = makeRigPart(model, "Head", Vector3.new(1.22 * s, 1.22 * s, 1.22 * s), boss.skin, Enum.Material.SmoothPlastic)
	local headMesh = Instance.new("SpecialMesh")
	headMesh.MeshType = Enum.MeshType.Head
	headMesh.Scale = Vector3.new(1.25, 1.25, 1.25)
	headMesh.Parent = head
	weldParts(torso, head, CFrame.new(0, 1.62 * s, 0))

	-- Eyes (-Z is forward)
	local eyeColor = (boss.id >= 4) and boss.accent or Color3.fromRGB(15, 23, 42)
	local eyeMat = (boss.id >= 4) and Enum.Material.Neon or Enum.Material.SmoothPlastic
	for _, ex in ipairs({ -0.25 * s, 0.25 * s }) do
		local eye = makeRigPart(model, "Eye", Vector3.new(0.2 * s, 0.22 * s, 0.14 * s), eyeColor, eyeMat)
		weldParts(head, eye, CFrame.new(ex, 0.12 * s, -0.6 * s))
	end

	-- Articulated Arms
	local armW = isBulky and (0.98 * s) or (0.76 * s)
	local armOffX = torsoWidth * 0.5 + armW * 0.5 + 0.06 * s
	local leftArm = makeRigPart(model, "LeftArm", Vector3.new(armW, 1.92 * s, armW), boss.color)
	local rightArm = makeRigPart(model, "RightArm", Vector3.new(armW, 1.92 * s, armW), boss.color)

	local leftHand = makeRigPart(model, "LeftHand", Vector3.new(armW * 1.05, 0.42 * s, armW * 1.05), boss.skin)
	weldParts(leftArm, leftHand, CFrame.new(0, -0.82 * s, 0))
	local rightHand = makeRigPart(model, "RightHand", Vector3.new(armW * 1.05, 0.42 * s, armW * 1.05), boss.skin)
	weldParts(rightArm, rightHand, CFrame.new(0, -0.82 * s, 0))

	local baseLSC0 = CFrame.new(-armOffX, 0.72 * s, 0)
	local leftShoulder = Instance.new("Motor6D")
	leftShoulder.Name = "LeftShoulder"
	leftShoulder.Part0 = torso
	leftShoulder.Part1 = leftArm
	leftShoulder.C0 = baseLSC0
	leftShoulder.C1 = CFrame.new(0, 0.72 * s, 0)
	leftShoulder.Parent = torso

	local baseRSC0 = CFrame.new(armOffX, 0.72 * s, 0)
	local rightShoulder = Instance.new("Motor6D")
	rightShoulder.Name = "RightShoulder"
	rightShoulder.Part0 = torso
	rightShoulder.Part1 = rightArm
	rightShoulder.C0 = baseRSC0
	rightShoulder.C1 = CFrame.new(0, 0.72 * s, 0)
	rightShoulder.Parent = torso

	-- Articulated Legs & Boots
	local pantsColor = (style == "pharaoh") and Color3.fromRGB(248, 250, 252) or Color3.fromRGB(30, 41, 59)
	local legW = isBulky and (0.98 * s) or (0.84 * s)
	local leftLeg = makeRigPart(model, "LeftLeg", Vector3.new(legW, 2.0 * s, legW), pantsColor)
	local rightLeg = makeRigPart(model, "RightLeg", Vector3.new(legW, 2.0 * s, legW), pantsColor)

	local leftShoe = makeRigPart(model, "LeftShoe", Vector3.new(legW * 1.08, 0.46 * s, 1.24 * s), boss.accent)
	weldParts(leftLeg, leftShoe, CFrame.new(0, -0.82 * s, -0.14 * s))
	local rightShoe = makeRigPart(model, "RightShoe", Vector3.new(legW * 1.08, 0.46 * s, 1.24 * s), boss.accent)
	weldParts(rightLeg, rightShoe, CFrame.new(0, -0.82 * s, -0.14 * s))

	local baseLHC0 = CFrame.new(-0.52 * s, -1.0 * s, 0)
	local leftHip = Instance.new("Motor6D")
	leftHip.Name = "LeftHip"
	leftHip.Part0 = torso
	leftHip.Part1 = leftLeg
	leftHip.C0 = baseLHC0
	leftHip.C1 = CFrame.new(0, 0.95 * s, 0)
	leftHip.Parent = torso

	local baseRHC0 = CFrame.new(0.52 * s, -1.0 * s, 0)
	local rightHip = Instance.new("Motor6D")
	rightHip.Name = "RightHip"
	rightHip.Part0 = torso
	rightHip.Part1 = rightLeg
	rightHip.C0 = baseRHC0
	rightHip.C1 = CFrame.new(0, 0.95 * s, 0)
	rightHip.Parent = torso

	-- === CREATIVE UNIQUE SILHOUETTE PER BOSS ===
	if style == "jogger" then
		-- Boss 1: Baseball cap with front brim, headphones around neck, sporty chest stripe
		local capCrown = makeRigPart(model, "CapCrown", Vector3.new(1.36 * s, 0.56 * s, 1.38 * s), boss.accent)
		weldParts(head, capCrown, CFrame.new(0, 0.52 * s, 0.02 * s))
		local capBrim = makeRigPart(model, "CapBrim", Vector3.new(1.26 * s, 0.14 * s, 0.85 * s), boss.accent)
		weldParts(head, capBrim, CFrame.new(0, 0.34 * s, -0.82 * s) * CFrame.Angles(math.rad(-8), 0, 0))
		for _, hx in ipairs({ -0.68 * s, 0.68 * s }) do
			local earcup = makeRigPart(model, "Headphone", Vector3.new(0.32 * s, 0.5 * s, 0.48 * s), Color3.fromRGB(15, 23, 42))
			weldParts(torso, earcup, CFrame.new(hx, 0.92 * s, -0.25 * s))
		end
		local stripe = makeRigPart(model, "TrackStripe", Vector3.new(1.98 * s, 0.32 * s, 1.06 * s), Color3.fromRGB(248, 250, 252))
		weldParts(torso, stripe, CFrame.new(0, 0.3 * s, 0))

	elseif style == "ranger" then
		-- Boss 2: Pointed woodland hood, leaf mantle cloak, wooden bow & arrow quiver on back
		local hoodBack = makeRigPart(model, "Hood", Vector3.new(1.52 * s, 1.42 * s, 1.32 * s), Color3.fromRGB(21, 128, 61), Enum.Material.Fabric)
		weldParts(head, hoodBack, CFrame.new(0, 0.14 * s, 0.24 * s))
		local hoodTip = makeRigPart(model, "HoodTip", Vector3.new(0.95 * s, 0.65 * s, 1.2 * s), Color3.fromRGB(21, 128, 61), Enum.Material.Fabric)
		weldParts(head, hoodTip, CFrame.new(0, 0.72 * s, 0.78 * s) * CFrame.Angles(math.rad(-28), 0, 0))
		local mantle = makeRigPart(model, "LeafMantle", Vector3.new(2.7 * s, 0.55 * s, 1.45 * s), Color3.fromRGB(22, 163, 74), Enum.Material.Fabric)
		weldParts(torso, mantle, CFrame.new(0, 0.85 * s, 0.1 * s))
		local quiver = makeRigPart(model, "Quiver", Vector3.new(0.55 * s, 1.85 * s, 0.55 * s), Color3.fromRGB(120, 72, 36), Enum.Material.Wood)
		weldParts(torso, quiver, CFrame.new(0.45 * s, 0.25 * s, 0.76 * s) * CFrame.Angles(0, 0, math.rad(-22)))
		local bowArc = makeRigPart(model, "WoodBow", Vector3.new(0.24 * s, 3.1 * s, 0.32 * s), Color3.fromRGB(146, 94, 48), Enum.Material.Wood)
		weldParts(torso, bowArc, CFrame.new(-0.3 * s, 0.2 * s, 0.85 * s) * CFrame.Angles(0, 0, math.rad(28)))

	elseif style == "cyber_cyclist" then
		-- Boss 3: Elongated teardrop aero helmet, glowing visor, angled aero back spoiler & calf fins
		local aeroHelm = makeRigPart(model, "AeroHelmet", Vector3.new(1.38 * s, 0.9 * s, 2.4 * s), boss.color, Enum.Material.Metal)
		weldParts(head, aeroHelm, CFrame.new(0, 0.38 * s, 0.42 * s) * CFrame.Angles(math.rad(-8), 0, 0))
		local visor = makeRigPart(model, "CyanVisor", Vector3.new(1.36 * s, 0.36 * s, 0.55 * s), boss.accent, Enum.Material.Neon)
		weldParts(head, visor, CFrame.new(0, 0.14 * s, -0.58 * s))
		local spoiler = makeRigPart(model, "AeroSpoiler", Vector3.new(0.26 * s, 1.9 * s, 1.35 * s), boss.accent, Enum.Material.Neon)
		weldParts(torso, spoiler, CFrame.new(0, 0.65 * s, 1.02 * s) * CFrame.Angles(math.rad(-32), 0, 0))
		for _, leg in ipairs({ leftLeg, rightLeg }) do
			local fin = makeRigPart(model, "AnkleFin", Vector3.new(0.18 * s, 0.95 * s, 0.85 * s), boss.accent, Enum.Material.Neon)
			weldParts(leg, fin, CFrame.new(0, -0.4 * s, 0.65 * s) * CFrame.Angles(math.rad(-25), 0, 0))
		end

	elseif style == "shadow_knight" then
		-- Boss 4: Greathelm with tall curved horns, asymmetrical spiked pauldrons, giant neon violet greatsword on back
		local helm = makeRigPart(model, "GreatHelm", Vector3.new(1.52 * s, 1.46 * s, 1.52 * s), Color3.fromRGB(15, 23, 42), Enum.Material.Metal)
		weldParts(head, helm, CFrame.new(0, 0.08 * s, 0))
		local slit = makeRigPart(model, "VisorSlit", Vector3.new(1.2 * s, 0.24 * s, 0.2 * s), boss.accent, Enum.Material.Neon)
		weldParts(head, slit, CFrame.new(0, 0.14 * s, -0.74 * s))
		for _, side in ipairs({ -1, 1 }) do
			local horn = makeRigPart(model, "KnightHorn", Vector3.new(0.28 * s, 1.35 * s, 0.28 * s), boss.accent, Enum.Material.Neon)
			weldParts(head, horn, CFrame.new(side * 0.72 * s, 0.96 * s, -0.1 * s) * CFrame.Angles(math.rad(-18), 0, side * math.rad(-26)))
			local pauldron = makeRigPart(model, "SpikedPauldron", Vector3.new(1.35 * s, 0.82 * s, 1.35 * s), Color3.fromRGB(30, 27, 46), Enum.Material.Metal)
			weldParts(torso, pauldron, CFrame.new(side * 1.75 * s, 0.98 * s, 0) * CFrame.Angles(0, 0, side * math.rad(-14)))
			local spike = makeRigPart(model, "PauldronSpike", Vector3.new(0.32 * s, 0.95 * s, 0.32 * s), boss.accent, Enum.Material.Neon)
			weldParts(pauldron, spike, CFrame.new(side * 0.3 * s, 0.72 * s, 0) * CFrame.Angles(0, 0, side * math.rad(-20)))
		end
		-- Giant diagonal greatsword across back
		local blade = makeRigPart(model, "ShadowBlade", Vector3.new(0.58 * s, 4.6 * s, 0.2 * s), boss.accent, Enum.Material.Neon)
		weldParts(torso, blade, CFrame.new(0, 0.4 * s, 0.88 * s) * CFrame.Angles(0, 0, math.rad(34)))
		local guard = makeRigPart(model, "SwordGuard", Vector3.new(1.7 * s, 0.32 * s, 0.34 * s), Color3.fromRGB(15, 23, 42), Enum.Material.Metal)
		weldParts(blade, guard, CFrame.new(0, 1.55 * s, 0))

	elseif style == "pharaoh" then
		-- Boss 5: Wide golden Nemes headdress + cobra crest, wide jeweled collar, glowing sun staff in hand, royal cape
		local nemesTop = makeRigPart(model, "NemesTop", Vector3.new(2.45 * s, 1.05 * s, 1.5 * s), boss.color, Enum.Material.Metal)
		weldParts(head, nemesTop, CFrame.new(0, 0.38 * s, 0.14 * s))
		for _, side in ipairs({ -1, 1 }) do
			local flap = makeRigPart(model, "NemesFlap", Vector3.new(0.68 * s, 1.65 * s, 0.55 * s), boss.accent, Enum.Material.Neon)
			weldParts(head, flap, CFrame.new(side * 1.02 * s, -0.35 * s, -0.15 * s) * CFrame.Angles(0, 0, side * math.rad(-10)))
		end
		local crest = makeRigPart(model, "CobraCrest", Vector3.new(0.32 * s, 0.85 * s, 0.32 * s), boss.accent, Enum.Material.Neon)
		weldParts(head, crest, CFrame.new(0, 0.96 * s, -0.68 * s))
		local collar = makeRigPart(model, "GoldCollar", Vector3.new(2.55 * s, 0.46 * s, 1.38 * s), boss.accent, Enum.Material.Neon)
		weldParts(torso, collar, CFrame.new(0, 0.88 * s, 0))
		local cape = makeRigPart(model, "RoyalCape", Vector3.new(2.4 * s, 3.2 * s, 0.16 * s), Color3.fromRGB(185, 28, 28), Enum.Material.Fabric)
		weldParts(torso, cape, CFrame.new(0, -0.45 * s, 0.78 * s) * CFrame.Angles(math.rad(14), 0, 0))
		-- Sun Staff held in right hand
		local staff = makeRigPart(model, "SunStaff", Vector3.new(0.24 * s, 5.2 * s, 0.24 * s), boss.color, Enum.Material.Metal)
		weldParts(rightHand, staff, CFrame.new(0, 0.4 * s, -0.45 * s) * CFrame.Angles(math.rad(15), 0, 0))
		local sunOrb = makeRigPart(model, "SunOrb", Vector3.new(0.95 * s, 0.95 * s, 0.95 * s), boss.accent, Enum.Material.Neon, Enum.PartType.Ball)
		weldParts(staff, sunOrb, CFrame.new(0, 2.75 * s, 0))

	elseif style == "inferno_demon" then
		-- Boss 6: Hulking horned volcanic silhouette, glowing magma core, huge clawed gauntlets, twin flame thrusters
		local core = makeRigPart(model, "MagmaCore", Vector3.new(1.35 * s, 1.15 * s, 1.38 * s), boss.accent, Enum.Material.Neon)
		weldParts(torso, core, CFrame.new(0, 0.15 * s, 0))
		for _, side in ipairs({ -1, 1 }) do
			local horn1 = makeRigPart(model, "DemonHorn", Vector3.new(0.36 * s, 1.55 * s, 0.36 * s), Color3.fromRGB(24, 24, 27), Enum.Material.Metal)
			weldParts(head, horn1, CFrame.new(side * 0.82 * s, 0.72 * s, 0) * CFrame.Angles(math.rad(12), 0, side * math.rad(-42)))
			local hornTip = makeRigPart(model, "HornTip", Vector3.new(0.28 * s, 1.1 * s, 0.28 * s), boss.accent, Enum.Material.Neon)
			weldParts(horn1, hornTip, CFrame.new(side * 0.18 * s, 0.95 * s, -0.22 * s) * CFrame.Angles(math.rad(-35), 0, side * math.rad(28)))
			-- Twin volcanic back thrusters
			local pod = makeRigPart(model, "JetPod", Vector3.new(0.82 * s, 2.0 * s, 0.82 * s), Color3.fromRGB(39, 39, 42), Enum.Material.Metal)
			weldParts(torso, pod, CFrame.new(side * 0.75 * s, 0.3 * s, 1.05 * s) * CFrame.Angles(math.rad(-14), 0, side * math.rad(-8)))
			local flame = makeRigPart(model, "JetFlame", Vector3.new(0.58 * s, 1.25 * s, 0.58 * s), boss.accent, Enum.Material.Neon)
			weldParts(pod, flame, CFrame.new(0, -1.45 * s, 0))
		end
		-- Oversized clawed gauntlets
		for _, hand in ipairs({ leftHand, rightHand }) do
			local gauntlet = makeRigPart(model, "Gauntlet", Vector3.new(1.35 * s, 0.95 * s, 1.35 * s), Color3.fromRGB(39, 39, 42), Enum.Material.Metal)
			weldParts(hand, gauntlet, CFrame.new(0, -0.1 * s, 0))
			local claw = makeRigPart(model, "ClawGlow", Vector3.new(1.1 * s, 0.45 * s, 0.45 * s), boss.accent, Enum.Material.Neon)
			weldParts(gauntlet, claw, CFrame.new(0, -0.62 * s, -0.35 * s))
		end

	elseif style == "celestial" then
		-- Boss 7: Hovering Cosmic Titan with spiked crown, tilted floating halo ring, and 6 sweeping energy wings!
		local starCore = makeRigPart(model, "StarCore", Vector3.new(1.1 * s, 1.1 * s, 1.1 * s), boss.accent, Enum.Material.Neon, Enum.PartType.Ball)
		weldParts(torso, starCore, CFrame.new(0, 0.2 * s, -0.25 * s))
		-- Spiked celestial crown
		for _, angleDeg in ipairs({ -40, 0, 40 }) do
			local spike = makeRigPart(model, "CrownRay", Vector3.new(0.24 * s, 1.15 * s, 0.24 * s), Color3.fromRGB(250, 204, 21), Enum.Material.Neon)
			weldParts(head, spike, CFrame.new(math.sin(math.rad(angleDeg)) * 0.65 * s, 0.95 * s, -0.1 * s) * CFrame.Angles(0, 0, math.rad(-angleDeg * 0.6)))
		end
		-- Tilted floating halo behind head
		local halo = makeRigPart(model, "CosmicHalo", Vector3.new(3.2 * s, 0.24 * s, 3.2 * s), Color3.fromRGB(250, 204, 21), Enum.Material.Neon)
		weldParts(head, halo, CFrame.new(0, 0.9 * s, 0.75 * s) * CFrame.Angles(math.rad(68), 0, 0))
		-- Six sweeping tiered energy wings (3 pairs!)
		local wingSpecs = {
			{ y = 1.15, w = 4.2, h = 0.85, pitch = 24, yaw = -24, col = Color3.fromRGB(56, 189, 248) },
			{ y = 0.35, w = 3.5, h = 0.72, pitch = 4,  yaw = -28, col = Color3.fromRGB(168, 85, 247) },
			{ y = -0.45, w = 2.6, h = 0.62, pitch = -18, yaw = -32, col = Color3.fromRGB(250, 204, 21) },
		}
		for _, ws in ipairs(wingSpecs) do
			for _, side in ipairs({ -1, 1 }) do
				local wing = makeRigPart(model, "CelestialWing", Vector3.new(ws.w * s, ws.h * s, 0.16 * s), ws.col, Enum.Material.Neon)
				wing.Transparency = 0.18
				weldParts(
					torso,
					wing,
					CFrame.new(side * (ws.w * 0.55 + 0.7) * s, ws.y * s, 0.85 * s)
						* CFrame.Angles(0, side * math.rad(ws.yaw), side * math.rad(ws.pitch))
				)
			end
		end
	end

	-- === SPEED-MATCHED 3D VEHICLE PER BOSS (-Z is forward) ===
	local vType = boss.vehicleType or "giant_boot"
	local groundOffset = (isHovering and 4.1 or 3.05) * s
	local darkTire = Color3.fromRGB(24, 24, 27)
	local darkMetal = Color3.fromRGB(30, 41, 59)

	local function addWheel(name: string, radius: number, width: number, offset: CFrame, rimColor: Color3)
		-- Cylinder X-axis is length, so rotate 90 deg around Z to align axle with X
		local tire = makeRigPart(model, name, Vector3.new(width, radius * 2, radius * 2), darkTire, Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
		weldParts(hrp, tire, offset * CFrame.Angles(0, 0, math.rad(90)))
		local rim = makeRigPart(model, name .. "_Rim", Vector3.new(width + 0.08 * s, radius * 1.15, radius * 1.15), rimColor, Enum.Material.Neon, Enum.PartType.Cylinder)
		weldParts(hrp, rim, offset * CFrame.Angles(0, 0, math.rad(90)))
	end

	if vType == "giant_boot" then
		-- Boss 1 (14 SPD): Comical Giant Oversized Running Boot!
		local sole = makeRigPart(model, "BootSole", Vector3.new(3.2 * s, 0.72 * s, 5.8 * s), Color3.fromRGB(248, 250, 252))
		weldParts(hrp, sole, CFrame.new(0, -3.45 * s, -0.85 * s))
		local tread = makeRigPart(model, "BootTread", Vector3.new(3.15 * s, 0.24 * s, 5.75 * s), boss.accent)
		weldParts(hrp, tread, CFrame.new(0, -3.9 * s, -0.85 * s))
		local upper = makeRigPart(model, "BootUpper", Vector3.new(2.9 * s, 2.0 * s, 4.3 * s), boss.color)
		weldParts(hrp, upper, CFrame.new(0, -2.15 * s, -0.3 * s))
		local toeBox = makeRigPart(model, "BootToe", Vector3.new(2.8 * s, 1.38 * s, 2.1 * s), boss.color)
		weldParts(hrp, toeBox, CFrame.new(0, -2.46 * s, -2.7 * s))
		local toeCap = makeRigPart(model, "BootToeCap", Vector3.new(2.88 * s, 0.92 * s, 0.9 * s), Color3.fromRGB(248, 250, 252))
		weldParts(hrp, toeCap, CFrame.new(0, -2.72 * s, -3.45 * s))
		local collar = makeRigPart(model, "BootCollar", Vector3.new(3.15 * s, 0.65 * s, 3.1 * s), boss.accent, Enum.Material.Fabric)
		weldParts(hrp, collar, CFrame.new(0, -1.05 * s, 0.35 * s))
		local heelTab = makeRigPart(model, "HeelTab", Vector3.new(0.75 * s, 0.85 * s, 0.28 * s), boss.accent)
		weldParts(hrp, heelTab, CFrame.new(0, -0.7 * s, 1.9 * s) * CFrame.Angles(math.rad(18), 0, 0))
		for idx = 1, 3 do
			local lace = makeRigPart(model, "BootLace_" .. tostring(idx), Vector3.new(2.2 * s, 0.16 * s, 0.26 * s), Color3.fromRGB(248, 250, 252))
			weldParts(hrp, lace, CFrame.new(0, (-1.15 - idx * 0.28) * s, (-1.15 - idx * 0.45) * s) * CFrame.Angles(math.rad(-20), 0, 0))
		end
		groundOffset = 4.02 * s

	elseif vType == "forest_scooter" then
		-- Boss 2 (140 SPD): Carved Wooden Woodland Speed Scooter
		local wood = Color3.fromRGB(139, 90, 43)
		local deck = makeRigPart(model, "ScooterDeck", Vector3.new(2.3 * s, 0.36 * s, 5.4 * s), wood, Enum.Material.WoodPlanks)
		weldParts(hrp, deck, CFrame.new(0, -3.18 * s, -0.25 * s))
		for _, sx in ipairs({ -1.2 * s, 1.2 * s }) do
			local rail = makeRigPart(model, "LeafRail", Vector3.new(0.18 * s, 0.26 * s, 5.2 * s), boss.accent, Enum.Material.Neon)
			weldParts(hrp, rail, CFrame.new(sx, -3.15 * s, -0.25 * s))
		end
		local stem = makeRigPart(model, "SteeringStem", Vector3.new(0.32 * s, 3.85 * s, 0.32 * s), wood, Enum.Material.Wood)
		weldParts(hrp, stem, CFrame.new(0, -1.35 * s, -2.35 * s) * CFrame.Angles(math.rad(-12), 0, 0))
		local handle = makeRigPart(model, "Handlebar", Vector3.new(2.9 * s, 0.28 * s, 0.28 * s), darkMetal, Enum.Material.Metal)
		weldParts(hrp, handle, CFrame.new(0, 0.45 * s, -1.95 * s))
		for _, gx in ipairs({ -1.45 * s, 1.45 * s }) do
			local grip = makeRigPart(model, "Grip", Vector3.new(0.42 * s, 0.36 * s, 0.36 * s), boss.accent, Enum.Material.Neon)
			weldParts(hrp, grip, CFrame.new(gx, 0.45 * s, -1.95 * s))
		end
		local shield = makeRigPart(model, "WoodShield", Vector3.new(1.4 * s, 1.2 * s, 0.24 * s), boss.color, Enum.Material.Wood)
		weldParts(hrp, shield, CFrame.new(0, -0.55 * s, -2.42 * s) * CFrame.Angles(math.rad(-12), 0, 0))
		addWheel("WheelFL", 0.58 * s, 0.45 * s, CFrame.new(-1.15 * s, -3.45 * s, -2.3 * s), boss.accent)
		addWheel("WheelFR", 0.58 * s, 0.45 * s, CFrame.new(1.15 * s, -3.45 * s, -2.3 * s), boss.accent)
		addWheel("WheelRL", 0.58 * s, 0.45 * s, CFrame.new(-1.15 * s, -3.45 * s, 1.95 * s), boss.accent)
		addWheel("WheelRR", 0.58 * s, 0.45 * s, CFrame.new(1.15 * s, -3.45 * s, 1.95 * s), boss.accent)
		-- Arms reach forward to hold handlebars
		baseLSC0 = baseLSC0 * CFrame.Angles(math.rad(68), 0, 0)
		baseRSC0 = baseRSC0 * CFrame.Angles(math.rad(68), 0, 0)
		leftShoulder.C0 = baseLSC0
		rightShoulder.C0 = baseRSC0
		groundOffset = 4.04 * s

	elseif vType == "cyber_cycle" then
		-- Boss 3 (420 SPD): Sleek Glowing Neon Cyber-Cycle
		local chassis = makeRigPart(model, "CycleBody", Vector3.new(1.65 * s, 1.3 * s, 5.2 * s), boss.color, Enum.Material.Metal)
		weldParts(hrp, chassis, CFrame.new(0, -1.95 * s, -0.35 * s))
		local cowl = makeRigPart(model, "AeroCowl", Vector3.new(1.55 * s, 1.15 * s, 2.3 * s), boss.color, Enum.Material.SmoothPlastic)
		weldParts(hrp, cowl, CFrame.new(0, -0.95 * s, -2.35 * s) * CFrame.Angles(math.rad(28), 0, 0))
		local screen = makeRigPart(model, "Windscreen", Vector3.new(1.35 * s, 0.85 * s, 0.22 * s), boss.accent, Enum.Material.Neon)
		screen.Transparency = 0.25
		weldParts(hrp, screen, CFrame.new(0, -0.1 * s, -2.55 * s) * CFrame.Angles(math.rad(42), 0, 0))
		local neonSide = makeRigPart(model, "CycleNeon", Vector3.new(1.78 * s, 0.28 * s, 4.6 * s), boss.accent, Enum.Material.Neon)
		weldParts(hrp, neonSide, CFrame.new(0, -1.85 * s, -0.35 * s))
		for _, ex in ipairs({ -0.65 * s, 0.65 * s }) do
			local pipe = makeRigPart(model, "Exhaust", Vector3.new(0.32 * s, 0.32 * s, 1.5 * s), boss.accent, Enum.Material.Neon)
			weldParts(hrp, pipe, CFrame.new(ex, -1.65 * s, 2.65 * s))
		end
		addWheel("FrontWheel", 1.32 * s, 0.82 * s, CFrame.new(0, -2.25 * s, -3.15 * s), boss.accent)
		addWheel("RearWheel", 1.38 * s, 1.05 * s, CFrame.new(0, -2.2 * s, 2.55 * s), boss.accent)
		baseRootC0 = baseRootC0 * CFrame.Angles(math.rad(-22), 0, 0)
		baseLSC0 = baseLSC0 * CFrame.Angles(math.rad(72), 0, 0)
		baseRSC0 = baseRSC0 * CFrame.Angles(math.rad(72), 0, 0)
		baseLHC0 = baseLHC0 * CFrame.Angles(math.rad(42), 0, math.rad(-14))
		baseRHC0 = baseRHC0 * CFrame.Angles(math.rad(42), 0, math.rad(14))
		rootJoint.C0 = baseRootC0
		leftShoulder.C0 = baseLSC0
		rightShoulder.C0 = baseRSC0
		leftHip.C0 = baseLHC0
		rightHip.C0 = baseRHC0
		groundOffset = 3.6 * s

	elseif vType == "shadow_chopper" then
		-- Boss 4 (950 SPD): Armored Shadow Drag Chopper
		local frame = makeRigPart(model, "ChopperFrame", Vector3.new(2.1 * s, 1.3 * s, 5.8 * s), Color3.fromRGB(15, 23, 42), Enum.Material.Metal)
		weldParts(hrp, frame, CFrame.new(0, -2.0 * s, -0.2 * s))
		local reactor = makeRigPart(model, "VioletReactor", Vector3.new(2.25 * s, 0.85 * s, 1.9 * s), boss.accent, Enum.Material.Neon)
		weldParts(hrp, reactor, CFrame.new(0, -1.85 * s, -0.65 * s))
		for _, fx in ipairs({ -0.65 * s, 0.65 * s }) do
			local fork = makeRigPart(model, "ChopperFork", Vector3.new(0.28 * s, 3.6 * s, 0.28 * s), Color3.fromRGB(148, 163, 184), Enum.Material.Metal)
			weldParts(hrp, fork, CFrame.new(fx, -1.1 * s, -3.1 * s) * CFrame.Angles(math.rad(-32), 0, 0))
			local pipe = makeRigPart(model, "PlasmaPipe", Vector3.new(0.42 * s, 0.42 * s, 2.2 * s), boss.accent, Enum.Material.Neon)
			weldParts(hrp, pipe, CFrame.new(fx * 1.7, -1.55 * s, 2.75 * s) * CFrame.Angles(math.rad(16), 0, 0))
		end
		local bars = makeRigPart(model, "ChopperBars", Vector3.new(3.6 * s, 0.3 * s, 0.3 * s), Color3.fromRGB(148, 163, 184), Enum.Material.Metal)
		weldParts(hrp, bars, CFrame.new(0, 0.45 * s, -2.1 * s))
		addWheel("ChopperFront", 1.28 * s, 0.85 * s, CFrame.new(0, -2.32 * s, -4.1 * s), boss.accent)
		addWheel("ChopperRear", 1.42 * s, 1.85 * s, CFrame.new(0, -2.2 * s, 2.85 * s), boss.accent)
		baseLSC0 = baseLSC0 * CFrame.Angles(math.rad(68), 0, 0)
		baseRSC0 = baseRSC0 * CFrame.Angles(math.rad(68), 0, 0)
		baseLHC0 = baseLHC0 * CFrame.Angles(math.rad(38), 0, math.rad(-16))
		baseRHC0 = baseRHC0 * CFrame.Angles(math.rad(38), 0, math.rad(16))
		leftShoulder.C0 = baseLSC0
		rightShoulder.C0 = baseRSC0
		leftHip.C0 = baseLHC0
		rightHip.C0 = baseRHC0
		groundOffset = 3.65 * s

	elseif vType == "solar_chariot" then
		-- Boss 5 (1,900 SPD): Gilded Golden Solar Racing Chariot
		local deck = makeRigPart(model, "ChariotDeck", Vector3.new(4.2 * s, 0.45 * s, 4.6 * s), boss.color, Enum.Material.Metal)
		weldParts(hrp, deck, CFrame.new(0, -3.22 * s, -0.2 * s))
		local carpet = makeRigPart(model, "RoyalCarpet", Vector3.new(3.6 * s, 0.14 * s, 4.0 * s), Color3.fromRGB(185, 28, 28), Enum.Material.Fabric)
		weldParts(hrp, carpet, CFrame.new(0, -2.96 * s, -0.2 * s))
		local prow = makeRigPart(model, "ChariotProw", Vector3.new(4.2 * s, 2.55 * s, 0.48 * s), boss.color, Enum.Material.Metal)
		weldParts(hrp, prow, CFrame.new(0, -1.78 * s, -2.42 * s) * CFrame.Angles(math.rad(-14), 0, 0))
		local sunDisk = makeRigPart(model, "SunEmblem", Vector3.new(1.55 * s, 1.55 * s, 0.3 * s), boss.accent, Enum.Material.Neon, Enum.PartType.Ball)
		weldParts(prow, sunDisk, CFrame.new(0, 0.25 * s, -0.25 * s))
		for _, sx in ipairs({ -2.05 * s, 2.05 * s }) do
			local wall = makeRigPart(model, "ChariotWall", Vector3.new(0.36 * s, 2.1 * s, 4.4 * s), boss.color, Enum.Material.Metal)
			weldParts(hrp, wall, CFrame.new(sx, -2.0 * s, -0.2 * s))
			local trim = makeRigPart(model, "GoldTrim", Vector3.new(0.42 * s, 0.24 * s, 4.5 * s), boss.accent, Enum.Material.Neon)
			weldParts(hrp, trim, CFrame.new(sx, -0.92 * s, -0.2 * s))
			local boost = makeRigPart(model, "SolarJet", Vector3.new(0.85 * s, 0.85 * s, 1.6 * s), boss.accent, Enum.Material.Neon)
			weldParts(hrp, boost, CFrame.new(sx * 0.55, -2.9 * s, 2.65 * s))
		end
		addWheel("ChariotWheelL", 1.82 * s, 0.48 * s, CFrame.new(-2.65 * s, -2.05 * s, 0.2 * s), boss.accent)
		addWheel("ChariotWheelR", 1.82 * s, 0.48 * s, CFrame.new(2.65 * s, -2.05 * s, 0.2 * s), boss.accent)
		groundOffset = 3.88 * s

	elseif vType == "magma_hypercar" then
		-- Boss 6 (3,600 SPD): Volcanic Formula Hyper-Dragster
		local body = makeRigPart(model, "HyperChassis", Vector3.new(3.9 * s, 1.35 * s, 7.6 * s), Color3.fromRGB(24, 24, 27), Enum.Material.Metal)
		weldParts(hrp, body, CFrame.new(0, -1.95 * s, -0.2 * s))
		local hood = makeRigPart(model, "HyperNose", Vector3.new(2.4 * s, 0.9 * s, 3.2 * s), boss.color, Enum.Material.SmoothPlastic)
		weldParts(hrp, hood, CFrame.new(0, -1.75 * s, -4.4 * s) * CFrame.Angles(math.rad(-10), 0, 0))
		local frontWing = makeRigPart(model, "FrontWing", Vector3.new(4.9 * s, 0.26 * s, 1.15 * s), boss.accent, Enum.Material.Neon)
		weldParts(hrp, frontWing, CFrame.new(0, -2.42 * s, -5.75 * s))
		for _, sx in ipairs({ -2.05 * s, 2.05 * s }) do
			local pod = makeRigPart(model, "SideIntake", Vector3.new(0.85 * s, 1.05 * s, 4.2 * s), boss.color, Enum.Material.Metal)
			weldParts(hrp, pod, CFrame.new(sx, -1.85 * s, 0.1 * s))
			local vent = makeRigPart(model, "MagmaVent", Vector3.new(0.92 * s, 0.35 * s, 3.6 * s), boss.accent, Enum.Material.Neon)
			weldParts(hrp, vent, CFrame.new(sx, -1.65 * s, 0.1 * s))
			local strut = makeRigPart(model, "WingStrut", Vector3.new(0.28 * s, 2.2 * s, 0.8 * s), Color3.fromRGB(24, 24, 27), Enum.Material.Metal)
			weldParts(hrp, strut, CFrame.new(sx * 0.72, -0.45 * s, 3.45 * s))
			local burner = makeRigPart(model, "Afterburner", Vector3.new(0.88 * s, 0.88 * s, 1.65 * s), boss.accent, Enum.Material.Neon)
			weldParts(hrp, burner, CFrame.new(sx * 0.45, -1.8 * s, 4.25 * s))
		end
		local rearWing = makeRigPart(model, "RearSpoiler", Vector3.new(5.3 * s, 0.32 * s, 1.45 * s), boss.accent, Enum.Material.Neon)
		weldParts(hrp, rearWing, CFrame.new(0, 0.65 * s, 3.65 * s) * CFrame.Angles(math.rad(14), 0, 0))
		addWheel("HyperFL", 1.05 * s, 0.9 * s, CFrame.new(-2.45 * s, -2.25 * s, -3.55 * s), boss.accent)
		addWheel("HyperFR", 1.05 * s, 0.9 * s, CFrame.new(2.45 * s, -2.25 * s, -3.55 * s), boss.accent)
		addWheel("HyperRL", 1.32 * s, 1.35 * s, CFrame.new(-2.65 * s, -2.0 * s, 2.65 * s), boss.accent)
		addWheel("HyperRR", 1.32 * s, 1.35 * s, CFrame.new(2.65 * s, -2.0 * s, 2.65 * s), boss.accent)
		baseLSC0 = baseLSC0 * CFrame.Angles(math.rad(58), 0, 0)
		baseRSC0 = baseRSC0 * CFrame.Angles(math.rad(58), 0, 0)
		baseLHC0 = baseLHC0 * CFrame.Angles(math.rad(70), 0, 0)
		baseRHC0 = baseRHC0 * CFrame.Angles(math.rad(70), 0, 0)
		leftShoulder.C0 = baseLSC0
		rightShoulder.C0 = baseRSC0
		leftHip.C0 = baseLHC0
		rightHip.C0 = baseRHC0
		groundOffset = 3.34 * s

	elseif vType == "cosmic_jet" then
		-- Boss 7 (7,500 SPD): Hovering Starlight Warp-Jet Starship!
		local hull = makeRigPart(model, "JetFuselage", Vector3.new(2.8 * s, 1.45 * s, 8.6 * s), Color3.fromRGB(15, 23, 42), Enum.Material.Metal)
		weldParts(hrp, hull, CFrame.new(0, -1.75 * s, -0.3 * s))
		local nose = makeRigPart(model, "JetNose", Vector3.new(1.5 * s, 0.95 * s, 3.4 * s), Color3.fromRGB(15, 23, 42), Enum.Material.Metal)
		weldParts(hrp, nose, CFrame.new(0, -1.85 * s, -5.6 * s))
		local noseTip = makeRigPart(model, "NoseGlow", Vector3.new(0.65 * s, 0.65 * s, 1.4 * s), boss.accent, Enum.Material.Neon)
		weldParts(hrp, noseTip, CFrame.new(0, -1.85 * s, -7.4 * s))
		local canopyRim = makeRigPart(model, "CockpitRim", Vector3.new(3.0 * s, 0.32 * s, 3.6 * s), Color3.fromRGB(250, 204, 21), Enum.Material.Neon)
		weldParts(hrp, canopyRim, CFrame.new(0, -0.95 * s, -1.1 * s))
		for _, side in ipairs({ -1, 1 }) do
			local delta = makeRigPart(model, "DeltaWing", Vector3.new(4.4 * s, 0.34 * s, 3.8 * s), Color3.fromRGB(30, 27, 75), Enum.Material.Metal)
			weldParts(hrp, delta, CFrame.new(side * 3.2 * s, -1.8 * s, 0.95 * s) * CFrame.Angles(0, side * math.rad(-22), 0))
			local wingEdge = makeRigPart(model, "WingEdge", Vector3.new(4.5 * s, 0.22 * s, 0.45 * s), boss.accent, Enum.Material.Neon)
			weldParts(delta, wingEdge, CFrame.new(0, 0.08 * s, -1.75 * s))
			local fin = makeRigPart(model, "TailFin", Vector3.new(0.28 * s, 2.3 * s, 2.1 * s), Color3.fromRGB(168, 85, 247), Enum.Material.Neon)
			fin.Transparency = 0.2
			weldParts(hrp, fin, CFrame.new(side * 1.75 * s, -0.35 * s, 3.1 * s) * CFrame.Angles(0, 0, side * math.rad(-18)))
		end
		-- Giant glowing Warp-Ring Engine at the stern
		local warpRing = makeRigPart(model, "WarpRing", Vector3.new(3.4 * s, 3.4 * s, 0.65 * s), boss.accent, Enum.Material.Neon)
		warpRing.Transparency = 0.15
		weldParts(hrp, warpRing, CFrame.new(0, -1.65 * s, 4.45 * s))
		local warpCore = makeRigPart(model, "WarpCore", Vector3.new(2.0 * s, 2.0 * s, 1.3 * s), Color3.fromRGB(250, 204, 21), Enum.Material.Neon, Enum.PartType.Ball)
		weldParts(hrp, warpCore, CFrame.new(0, -1.65 * s, 4.75 * s))
		baseLHC0 = baseLHC0 * CFrame.Angles(math.rad(68), 0, 0)
		baseRHC0 = baseRHC0 * CFrame.Angles(math.rad(68), 0, 0)
		leftHip.C0 = baseLHC0
		rightHip.C0 = baseRHC0
		groundOffset = 4.65 * s
	end

	-- Optional glowing race trail (used when racing on the track)
	if addTrail and boss.id >= 2 then
		local tAtt0 = Instance.new("Attachment")
		tAtt0.Position = Vector3.new(0, 0.9 * s, 1.2 * s)
		tAtt0.Parent = torso
		local tAtt1 = Instance.new("Attachment")
		tAtt1.Position = Vector3.new(0, -1.4 * s, 1.2 * s)
		tAtt1.Parent = torso
		local bTrail = Instance.new("Trail")
		bTrail.Attachment0 = tAtt0
		bTrail.Attachment1 = tAtt1
		bTrail.Color = ColorSequence.new(boss.color, boss.accent)
		bTrail.Lifetime = 0.65
		bTrail.LightEmission = 0.5
		bTrail.Parent = torso
	end

	if showTag then
		makeSign(
			head,
			boss.name .. ": " .. boss.title .. "\n" .. boss.vehicle .. " · " .. tostring(boss.speed) .. " SPD",
			2.7 * s,
			250,
			68
		)
	end

	return {
		model = model,
		hrp = hrp,
		rootJoint = rootJoint,
		leftShoulder = leftShoulder,
		rightShoulder = rightShoulder,
		leftHip = leftHip,
		rightHip = rightHip,
		baseRootC0 = baseRootC0,
		baseLSC0 = baseLSC0,
		baseRSC0 = baseRSC0,
		baseLHC0 = baseLHC0,
		baseRHC0 = baseRHC0,
		groundOffset = groundOffset,
		isHovering = isHovering,
		vehicleType = vType,
	}
end

local function animateBossStride(rig: BossRig, phase: number)
	if rig.vehicleType == "giant_boot" then
		-- Energetic arms-pumping hop inside the giant running boot!
		local armSwing = math.sin(phase) * math.rad(36)
		rig.leftShoulder.C0 = rig.baseLSC0 * CFrame.Angles(-armSwing, 0, 0)
		rig.rightShoulder.C0 = rig.baseRSC0 * CFrame.Angles(armSwing, 0, 0)
		rig.rootJoint.C0 = rig.baseRootC0 * CFrame.Angles(math.rad(-8) + math.sin(phase) * math.rad(6), 0, 0)
	elseif rig.vehicleType == "solar_chariot" then
		-- Regal chariot stance with subtle forward lean
		rig.rootJoint.C0 = rig.baseRootC0 * CFrame.Angles(math.rad(-6), 0, math.sin(phase * 0.5) * math.rad(3))
		rig.rightShoulder.C0 = rig.baseRSC0 * CFrame.Angles(math.rad(16) + math.sin(phase * 0.6) * math.rad(6), 0, 0)
	else
		-- Seated / riding / piloting vibration & lean into high speed
		local vib = math.sin(phase * 1.4) * math.rad(2.5)
		rig.rootJoint.C0 = rig.baseRootC0 * CFrame.Angles(math.rad(-4) + vib, 0, 0)
	end
end

-- Build a friendly Human Shopkeeper NPC for the "Grow a Garden" Seed-Shop-style Trail Shop
local function buildHumanTrader(spawnCFrame: CFrame, parent: Instance): BossRig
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

	local shirtColor = Color3.fromRGB(254, 243, 199) -- warm cream shirt
	local apronColor = Color3.fromRGB(22, 163, 74)   -- Grow-a-Garden style green shopkeeper apron!
	local skinColor = Color3.fromRGB(241, 194, 155)
	local pantsColor = Color3.fromRGB(92, 64, 51)
	local hatColor = Color3.fromRGB(217, 169, 86)    -- straw sun hat

	local torso = makeRigPart(model, "Torso", Vector3.new(1.95, 2.0, 1.0), shirtColor)
	torso.CFrame = hrp.CFrame
	local baseRootC0 = CFrame.new(0, 0, 0)
	local rootJoint = Instance.new("Motor6D")
	rootJoint.Name = "RootJoint"
	rootJoint.Part0 = hrp
	rootJoint.Part1 = torso
	rootJoint.C0 = baseRootC0
	rootJoint.Parent = hrp

	-- Green Trader Apron + Front Pocket
	local apronFront = makeRigPart(model, "Apron", Vector3.new(1.65, 1.85, 0.16), apronColor, Enum.Material.Fabric)
	weldParts(torso, apronFront, CFrame.new(0, -0.15, -0.52))
	local pocket = makeRigPart(model, "ApronPocket", Vector3.new(0.95, 0.55, 0.12), Color3.fromRGB(21, 128, 61), Enum.Material.Fabric)
	weldParts(apronFront, pocket, CFrame.new(0, -0.32, -0.08))
	local apronStrap = makeRigPart(model, "ApronStrap", Vector3.new(1.2, 0.22, 1.06), apronColor, Enum.Material.Fabric)
	weldParts(torso, apronStrap, CFrame.new(0, 0.82, 0))

	-- Head with friendly eyes, rosy cheeks, smile & straw trader hat
	local head = makeRigPart(model, "Head", Vector3.new(1.25, 1.25, 1.25), skinColor)
	local headMesh = Instance.new("SpecialMesh")
	headMesh.MeshType = Enum.MeshType.Head
	headMesh.Scale = Vector3.new(1.25, 1.25, 1.25)
	headMesh.Parent = head
	weldParts(torso, head, CFrame.new(0, 1.62, 0))

	for _, ex in ipairs({ -0.24, 0.24 }) do
		local eye = makeRigPart(model, "Eye", Vector3.new(0.16, 0.2, 0.1), Color3.fromRGB(15, 23, 42))
		weldParts(head, eye, CFrame.new(ex, 0.12, -0.62))
		local blush = makeRigPart(model, "Blush", Vector3.new(0.18, 0.1, 0.08), Color3.fromRGB(244, 114, 182))
		weldParts(head, blush, CFrame.new(ex * 1.45, -0.06, -0.6))
	end
	local smile = makeRigPart(model, "Smile", Vector3.new(0.42, 0.09, 0.08), Color3.fromRGB(127, 29, 29))
	weldParts(head, smile, CFrame.new(0, -0.22, -0.62))

	-- Wide-brimmed Straw Trader Hat with green ribbon
	local hatBrim = makeRigPart(model, "HatBrim", Vector3.new(2.55, 0.16, 2.55), hatColor, Enum.Material.Fabric)
	weldParts(head, hatBrim, CFrame.new(0, 0.56, 0))
	local hatCrown = makeRigPart(model, "HatCrown", Vector3.new(1.42, 0.72, 1.42), hatColor, Enum.Material.Fabric)
	weldParts(head, hatCrown, CFrame.new(0, 0.94, 0))
	local hatBand = makeRigPart(model, "HatBand", Vector3.new(1.46, 0.2, 1.46), apronColor, Enum.Material.Fabric)
	weldParts(head, hatBand, CFrame.new(0, 0.7, 0))

	-- Arms & Legs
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
	local baseLHC0 = CFrame.new(-0.5, -1.0, 0)
	local leftHip = Instance.new("Motor6D")
	leftHip.Part0 = torso
	leftHip.Part1 = leftLeg
	leftHip.C0 = baseLHC0
	leftHip.C1 = CFrame.new(0, 0.95, 0)
	leftHip.Parent = torso
	local baseRHC0 = CFrame.new(0.5, -1.0, 0)
	local rightHip = Instance.new("Motor6D")
	rightHip.Part0 = torso
	rightHip.Part1 = rightLeg
	rightHip.C0 = baseRHC0
	rightHip.C1 = CFrame.new(0, 0.95, 0)
	rightHip.Parent = torso

	makeSign(head, "Trader Sam\nTrail Shop", 2.4, 170, 56, Color3.fromRGB(254, 240, 138))

	return {
		model = model,
		hrp = hrp,
		rootJoint = rootJoint,
		leftShoulder = leftShoulder,
		rightShoulder = rightShoulder,
		leftHip = leftHip,
		rightHip = rightHip,
		baseRootC0 = baseRootC0,
		baseLSC0 = baseLSC0,
		baseRSC0 = baseRSC0,
		baseLHC0 = baseLHC0,
		baseRHC0 = baseRHC0,
		groundOffset = 3.05,
		isHovering = false,
		vehicleType = "none",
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

-- Spawn up to 9 physical 3D companions that follow beside/behind the human
local function clearCompanions(player: Player)
	local parts = companionModels[player]
	if parts then
		for _, part in ipairs(parts) do
			if part and part.Parent then
				part:Destroy()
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

	local spawned: { BasePart } = {}
	for i, meta in ipairs(list) do
		if i > GameConfig.MAX_EQUIPPED then
			break
		end
		local pet = Instance.new("Part")
		pet.Name = player.Name .. "_Pet_" .. tostring(i)
		pet.Shape = Enum.PartType.Ball
		pet.Size = Vector3.new(2.2, 2.2, 2.2)
		pet.Color = meta.eggColor
		pet.Material = Enum.Material.SmoothPlastic
		pet.Anchored = true
		pet.CanCollide = false
		pet.CFrame = hrp.CFrame * CFrame.new(0, 0, 4)
		pet.Parent = folder

		makeSign(pet, meta.emoji .. "\n" .. meta.name, 2.2, 100, 48)
		table.insert(spawned, pet)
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

-- Build all 7 Bosses lined up in a row on the left side of the Hub so you can walk up to whichever one you want to race!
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
		-- Face inward (+X) toward the central hub promenade!
		local pedCF = CFrame.lookAt(pedCenter, Vector3.new(0, 0, zPos))

		-- Tiered Arena Challenge Pedestal sized for vehicles
		local base = Instance.new("Part")
		base.Name = "BossPedestal_" .. tostring(boss.id)
		base.Size = Vector3.new(11.5, 1.4, 12.0)
		base.CFrame = pedCF * CFrame.new(0, 0.7, 0)
		base.Anchored = true
		base.Color = Color3.fromRGB(30, 41, 59)
		base.Material = Enum.Material.Metal
		base.Parent = lineupFolder

		local topRing = Instance.new("Part")
		topRing.Name = "BossRing_" .. tostring(boss.id)
		topRing.Size = Vector3.new(11.9, 0.25, 12.4)
		topRing.CFrame = pedCF * CFrame.new(0, 1.48, 0)
		topRing.Anchored = true
		topRing.Color = boss.accent
		topRing.Material = Enum.Material.Neon
		topRing.Parent = lineupFolder

		local pad = Instance.new("Part")
		pad.Name = "ChallengePad_" .. tostring(boss.id)
		pad.Size = Vector3.new(5.5, 0.14, 3.0)
		pad.CFrame = pedCF * CFrame.new(0, 0.08, -7.8)
		pad.Anchored = true
		pad.CanCollide = false
		pad.Color = boss.color
		pad.Material = Enum.Material.Neon
		pad.Transparency = 0.25
		pad.Parent = lineupFolder

		-- Spawn Boss + Vehicle, then align accurately onto the top of the pedestal (Y = 1.6)
		local tempCF = pedCF * CFrame.new(0, 6, 0)
		local rig = buildBossCharacter(boss, tempCF, lineupFolder, true, false)
		local bossCF = pedCF * CFrame.new(0, 1.6 + rig.groundOffset, 0)
		rig.hrp.CFrame = bossCF

		table.insert(idleActors, {
			rig = rig,
			baseCF = bossCF,
			mode = (boss.style == "celestial") and "boss_hover" or "boss_idle",
			phaseOffset = i * 0.9,
		})

		local trigger = Instance.new("Part")
		trigger.Name = "BossTrigger_" .. tostring(boss.id)
		trigger.Size = Vector3.new(12, 11.5, 12.5)
		trigger.CFrame = pedCF * CFrame.new(0, 5.8, 0)
		trigger.Anchored = true
		trigger.CanCollide = false
		trigger.Transparency = 1
		trigger.Parent = lineupFolder

		local bossId = boss.id
		addWorldTrigger(
			trigger,
			"Inspect & Race",
			boss.name .. ": " .. boss.title .. " (" .. boss.vehicle .. ")",
			function(player)
				SelectBossPromptRE:FireClient(player, bossId)
			end
		)
	end
end

-- Build a cozy "Grow a Garden" Seed-Shop-style Wooden Market Stall with a Human Trader NPC for the Trail Shop!
local function buildTrailTraderShop(world: Folder)
	local shopFolder = Instance.new("Folder")
	shopFolder.Name = "TrailTraderShop"
	shopFolder.Parent = world

	local center = Vector3.new(22, 0, 46)
	-- Angle gently toward Spawn (0, 0, 46) so the Trader greets you right away!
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

	-- Cozy wooden deck floor
	addPart("DeckFloor", Vector3.new(15, 0.7, 10), CFrame.new(0, 0.35, 0), woodWarm, Enum.Material.WoodPlanks)

	-- Wooden Market Counter (front = -Z)
	local counter = addPart("ShopCounter", Vector3.new(11.5, 3.2, 2.8), CFrame.new(0, 2.3, -2.0), woodWarm, Enum.Material.WoodPlanks)
	addPart("CounterTop", Vector3.new(12.2, 0.36, 3.4), CFrame.new(0, 4.05, -2.0), woodLight, Enum.Material.Wood)

	-- 4 Wooden Corner Posts
	for _, px in ipairs({ -5.4, 5.4 }) do
		for _, pz in ipairs({ -2.8, 2.6 }) do
			addPart("StallPost", Vector3.new(0.75, 9.2, 0.75), CFrame.new(px, 5.2, pz), woodDark, Enum.Material.Wood)
		end
	end

	-- Striped Fabric Market Awning Roof (classic Grow-a-Garden Seed Shop charm: alternating green & cream stripes!)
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

	-- Hanging Wooden Signboard above the awning
	local signBoard = addPart("ShopSign", Vector3.new(9.2, 2.0, 0.45), CFrame.new(0, 11.4, -3.5), woodDark, Enum.Material.Wood)
	makeSign(signBoard, "TRAIL SHOP\nTalk to Trader Sam!", 1.8, 220, 62, Color3.fromRGB(254, 240, 138))

	-- Glowing Trail Vials displayed along the wooden counter!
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

	-- Decorative wooden crates & warm hanging lanterns on the stall sides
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

	-- Friendly Human Trader NPC standing behind the wooden counter waving at players!
	local traderCF = baseCF * CFrame.new(0, 0.7 + 3.05, 0.6)
	local traderRig = buildHumanTrader(traderCF, shopFolder)
	table.insert(idleActors, {
		rig = traderRig,
		baseCF = traderCF,
		mode = "trader_wave",
		phaseOffset = 0,
	})

	-- Interactive trigger covering the trader & counter
	local trigger = addPart("TraderTrigger", Vector3.new(12, 8.5, 6), CFrame.new(0, 4.6, -0.8), Color3.new(1, 1, 1), Enum.Material.SmoothPlastic, false, 1)
	local openTrails = function(player: Player)
		OpenTabRE:FireClient(player, "trails")
	end
	addWorldTrigger(trigger, "Talk to Trader Sam", "Trail Shop", openTrails)
	addWorldTrigger(counter, "Talk to Trader Sam", "Trail Shop", openTrails)
end

-- Build 3D World: Hub + 7 Bosses in a line + 7 Colored Eggs in a line + Human Trader Trail Shop + 3D Race Track
local function buildWorld()
	local existing = Workspace:FindFirstChild("EggRunnerWorld")
	if existing then
		existing:Destroy()
	end
	table.clear(idleActors)

	local baseplate = Workspace:FindFirstChild("Baseplate")
	if baseplate and baseplate:IsA("BasePart") then
		baseplate.Position = Vector3.new(0, -16, 0)
	end

	local world = Instance.new("Folder")
	world.Name = "EggRunnerWorld"
	world.Parent = Workspace

	-- Hub Floor (X: -69..+69, Z: -66..+58)
	local hub = Instance.new("Part")
	hub.Name = "HubPlatform"
	hub.Size = Vector3.new(138, 2, 124)
	hub.Position = Vector3.new(0, -1, -4)
	hub.Anchored = true
	hub.Material = Enum.Material.SmoothPlastic
	hub.Color = Color3.fromRGB(30, 41, 59)
	hub.Parent = world

	-- Center Walkway Runner Carpet leading toward the Race Track
	local walkway = Instance.new("Part")
	walkway.Name = "CenterWalkway"
	walkway.Size = Vector3.new(14, 0.14, 108)
	walkway.Position = Vector3.new(0, 0.08, -10)
	walkway.Anchored = true
	walkway.CanCollide = false
	walkway.Color = Color3.fromRGB(51, 65, 85)
	walkway.Material = Enum.Material.SmoothPlastic
	walkway.Parent = world

	-- Spawn Location
	local spawnLoc = Instance.new("SpawnLocation")
	spawnLoc.Name = "HubSpawn"
	spawnLoc.Size = Vector3.new(12, 1, 12)
	spawnLoc.Position = Vector3.new(0, 0.5, 46)
	spawnLoc.Anchored = true
	spawnLoc.Transparency = 0.35
	spawnLoc.Color = Color3.fromRGB(59, 130, 246)
	spawnLoc.Parent = world

	-- LEFT LINE: All 7 Creative-Silhouette Bosses & Vehicles standing in a line!
	buildBossLineup(world)

	-- RIGHT LINE: All 7 Colored 3D Egg Pedestals in a line!
	local eggStartZ = 34
	local eggSpacingZ = -14
	local eggRowX = 46
	for i, egg in ipairs(GameConfig.EGGS) do
		local zPos = eggStartZ + (i - 1) * eggSpacingZ

		local base = Instance.new("Part")
		base.Name = "Pedestal_" .. egg.id
		base.Size = Vector3.new(7.5, 2, 7.5)
		base.Position = Vector3.new(eggRowX, 1, zPos)
		base.Anchored = true
		base.Color = Color3.fromRGB(51, 65, 85)
		base.Material = Enum.Material.Metal
		base.Parent = world

		local eggPart = Instance.new("Part")
		eggPart.Name = "Egg_" .. egg.id
		eggPart.Size = Vector3.new(4.2, 5.5, 4.2)
		eggPart.Position = Vector3.new(eggRowX, 5.0, zPos)
		eggPart.Anchored = true
		eggPart.Color = egg.color
		eggPart.Material = Enum.Material.SmoothPlastic
		eggPart.Parent = world

		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Scale = Vector3.new(1, 1.3, 1)
		mesh.Parent = eggPart

		makeSign(eggPart, egg.name .. "\n" .. tostring(egg.price) .. " Coins", 4.6, 165, 58)

		addWorldTrigger(eggPart, "View Contents & Price", egg.name, function(player)
			InspectEggPromptRE:FireClient(player, egg.id)
		end)
	end

	-- Cozy "Grow a Garden" Seed-Shop-style Trail Shop with Human Trader NPC
	buildTrailTraderShop(world)

	-- 3D Boss Race Track extending straight north (-Z) from the Hub
	local track = Instance.new("Part")
	track.Name = "RaceTrack"
	track.Size = Vector3.new(44, 2, TRACK_LENGTH + 44)
	track.Position = Vector3.new(0, -1, (TRACK_START_Z + TRACK_END_Z) / 2)
	track.Anchored = true
	track.Color = Color3.fromRGB(51, 65, 85)
	track.Material = Enum.Material.Asphalt
	track.Parent = world

	local divider = Instance.new("Part")
	divider.Name = "LaneDivider"
	divider.Size = Vector3.new(0.6, 0.15, TRACK_LENGTH)
	divider.Position = Vector3.new(0, 0.08, (TRACK_START_Z + TRACK_END_Z) / 2)
	divider.Anchored = true
	divider.Color = Color3.fromRGB(250, 204, 21)
	divider.Material = Enum.Material.Neon
	divider.Parent = world

	local startLine = Instance.new("Part")
	startLine.Name = "StartLine"
	startLine.Size = Vector3.new(44, 0.18, 2.5)
	startLine.Position = Vector3.new(0, 0.1, TRACK_START_Z)
	startLine.Anchored = true
	startLine.Color = Color3.fromRGB(59, 130, 246)
	startLine.Material = Enum.Material.Neon
	startLine.Parent = world

	local finishLine = Instance.new("Part")
	finishLine.Name = "FinishLine"
	finishLine.Size = Vector3.new(44, 0.22, 4)
	finishLine.Position = Vector3.new(0, 0.12, TRACK_END_Z)
	finishLine.Anchored = true
	finishLine.Color = Color3.fromRGB(248, 250, 252)
	finishLine.Material = Enum.Material.Neon
	finishLine.Parent = world

	for _, sideX in ipairs({ -21, 21 }) do
		local pillar = Instance.new("Part")
		pillar.Name = "FinishPillar"
		pillar.Size = Vector3.new(2, 18, 2)
		pillar.Position = Vector3.new(sideX, 9, TRACK_END_Z)
		pillar.Anchored = true
		pillar.Color = Color3.fromRGB(248, 250, 252)
		pillar.Material = Enum.Material.SmoothPlastic
		pillar.Parent = world
	end

	local archTop = Instance.new("Part")
	archTop.Name = "FinishArchTop"
	archTop.Size = Vector3.new(44, 3, 2.4)
	archTop.Position = Vector3.new(0, 18.5, TRACK_END_Z)
	archTop.Anchored = true
	archTop.Color = Color3.fromRGB(220, 38, 38)
	archTop.Material = Enum.Material.SmoothPlastic
	archTop.Parent = world
	makeSign(archTop, "FINISH", 3.2, 180, 56)
end

-- 3D Running Competition against the chosen Boss & its speed-matched Vehicle
local function runBossRace(player: Player, bossId: number)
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
		bossName = boss.name,
		bossTitle = boss.title,
		vehicle = boss.vehicle,
		difficulty = boss.difficulty,
	})

	local playerSpeed = getPlayerSpeed(state)
	local maxSpeed = math.max(playerSpeed, boss.speed, 1)

	local tempCF = CFrame.lookAt(Vector3.new(11, 5, TRACK_START_Z), Vector3.new(11, 5, TRACK_END_Z))
	local bossRig = buildBossCharacter(boss, tempCF, Workspace, true, true)
	bossRig.hrp.CFrame = CFrame.lookAt(
		Vector3.new(11, bossRig.groundOffset, TRACK_START_Z),
		Vector3.new(11, bossRig.groundOffset, TRACK_END_Z)
	)

	local originalAnchored = hrp.Anchored
	hrp.Anchored = true
	hrp.CFrame = CFrame.lookAt(Vector3.new(-11, 3.5, TRACK_START_Z), Vector3.new(-11, 3.5, TRACK_END_Z))

	local crossTargetZ = TRACK_END_Z - 3
	local totalDist = math.abs(crossTargetZ - TRACK_START_Z)
	local duration = 3.2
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

		local stridePhase = elapsed * 16
		local bobY = math.abs(math.sin(stridePhase)) * 0.42
		local bossBob = 0
		local bossPitch = 0
		if bossRig.vehicleType == "giant_boot" then
			-- Giant Boot hops joyfully down the track!
			bossBob = math.abs(math.sin(elapsed * 11)) * 1.15
			bossPitch = math.sin(elapsed * 11) * math.rad(-10)
		elseif bossRig.isHovering then
			bossBob = math.sin(elapsed * 5) * 0.65
		else
			-- Wheeled/chariot vehicles stay planted with a subtle speed rumble
			bossBob = math.abs(math.sin(elapsed * 24)) * 0.08
		end

		local pPos = Vector3.new(-11, 3.5 + bobY, finalHumanZ)
		local bPos = Vector3.new(11, bossRig.groundOffset + bossBob, finalBossZ)

		hrp.CFrame = CFrame.lookAt(pPos, pPos + Vector3.new(0, 0, -1))
		bossRig.hrp.CFrame = CFrame.lookAt(bPos, bPos + Vector3.new(0, 0, -1)) * CFrame.Angles(bossPitch, 0, 0)
		animateBossStride(bossRig, stridePhase)

		humanPassed = finalHumanZ <= crossTargetZ
		bossPassed = finalBossZ <= crossTargetZ
	end

	task.wait(0.5)
	if bossRig.model and bossRig.model.Parent then
		bossRig.model:Destroy()
	end
	if hrp.Parent then
		hrp.Anchored = originalAnchored
		hrp.CFrame = CFrame.lookAt(Vector3.new(0, 4, 42), Vector3.new(0, 4, 0))
	end
	activeRaces[player] = nil

	local won = humanPassed and (finalHumanZ < finalBossZ)
	if won then
		state.coins += boss.reward
		state.beatenBosses[tostring(boss.id)] = true
		syncPlayer(player)
	end

	RaceStateRE:FireClient(player, { racing = false })

	return {
		ok = true,
		won = won,
		reward = won and boss.reward or 0,
		playerSpeed = playerSpeed,
		bossSpeed = boss.speed,
		bossName = boss.name,
		bossTitle = boss.title,
		difficulty = boss.difficulty,
	}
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
		if owned <= eq or getTotalEquipped(state) >= GameConfig.MAX_EQUIPPED then
			return { ok = false, message = "Squad full (max 9) or none available." }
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
		local slotsLeft = GameConfig.MAX_EQUIPPED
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

-- Heartbeat: update up to 9 following companions + subtle idle animations for lined-up Bosses & Human Trader Sam
RunService.Heartbeat:Connect(function()
	local t = os.clock()
	for player, parts in pairs(companionModels) do
		local character = player.Character
		local hrp = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if hrp and #parts > 0 then
			for i, pet in ipairs(parts) do
				if pet and pet.Parent then
					local row = math.floor((i - 1) / 3)
					local col = ((i - 1) % 3) - 1
					local offset = Vector3.new(col * 3.2, math.sin(t * 5 + i) * 0.45 - 0.5, 4.2 + row * 3.0)
					local targetCFrame = hrp.CFrame * CFrame.new(offset)
					pet.CFrame = pet.CFrame:Lerp(targetCFrame, 0.28)
				end
			end
		end
	end

	for _, actor in ipairs(idleActors) do
		local rig = actor.rig
		if rig.hrp and rig.hrp.Parent then
			local phase = t * 2.4 + actor.phaseOffset
			if actor.mode == "trader_wave" then
				-- Friendly wave with right arm & gentle breathing
				local wave = math.rad(132) + math.sin(t * 4.2) * math.rad(16)
				rig.rightShoulder.C0 = rig.baseRSC0 * CFrame.Angles(0, 0, wave)
				rig.leftShoulder.C0 = rig.baseLSC0 * CFrame.Angles(math.sin(phase) * math.rad(5), 0, 0)
				rig.rootJoint.C0 = rig.baseRootC0 * CFrame.new(0, math.sin(phase) * 0.05, 0)
			elseif actor.mode == "boss_hover" then
				rig.hrp.CFrame = actor.baseCF * CFrame.new(0, math.sin(t * 2.6) * 0.55, 0)
				rig.leftShoulder.C0 = rig.baseLSC0 * CFrame.Angles(0, 0, math.rad(-14) + math.sin(phase) * math.rad(5))
				rig.rightShoulder.C0 = rig.baseRSC0 * CFrame.Angles(0, 0, math.rad(14) - math.sin(phase) * math.rad(5))
			else
				-- Confident breathing idle stance on pedestal
				rig.rootJoint.C0 = rig.baseRootC0 * CFrame.new(0, math.sin(phase) * 0.06, 0)
				rig.leftShoulder.C0 = rig.baseLSC0 * CFrame.Angles(math.sin(phase) * math.rad(6), 0, math.rad(-5))
				rig.rightShoulder.C0 = rig.baseRSC0 * CFrame.Angles(-math.sin(phase) * math.rad(6), 0, math.rad(5))
			end
		end
	end
end)

local function onPlayerAdded(player: Player)
	if playerStates[player] then
		return
	end
	local state = loadPlayerState(player)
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
