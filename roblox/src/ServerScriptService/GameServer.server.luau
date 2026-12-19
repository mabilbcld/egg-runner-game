--!strict
-- Authoritative server script for Egg Runner (Roblox)
-- Builds the 3D Hub, 7 colored 3D Eggs, gamy Boss Race Portal with Boss Showcase Statue,
-- Trail Shop Kiosk, 3D Race Track with Finish Arch, articulated 3D Boss Characters with
-- animated running limbs, up to 9 following 3D companions, 3D Trails, and DataStore persistence.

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
}

local playerStates: { [Player]: PlayerState } = {}
local activeRaces: { [Player]: boolean } = {}
local companionModels: { [Player]: { BasePart } } = {}

local TRACK_START_Z = -48
local TRACK_END_Z = -348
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

local function makeSign(parent: BasePart, text: string, offsetY: number, width: number, height: number)
	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromOffset(width, height)
	bb.StudsOffset = Vector3.new(0, offsetY, 0)
	bb.Parent = parent

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.fromScale(1, 1)
	lbl.BackgroundTransparency = 1
	lbl.Text = text
	lbl.TextColor3 = Color3.new(1, 1, 1)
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

local function makeRigPart(model: Model, name: string, size: Vector3, color: Color3, material: Enum.Material?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.Anchored = false
	p.CanCollide = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = model
	return p
end

-- Build a realistic, articulated 3D humanoid character rig for any Boss tier (with limbs, face, gear & stride joints)
local function buildBossCharacter(boss: any, spawnCFrame: CFrame, parent: Instance, showTag: boolean): BossRig
	local s = boss.scale or 1.0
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

	local torso = makeRigPart(model, "Torso", Vector3.new(2.0 * s, 2.0 * s, 1.05 * s), boss.color, Enum.Material.SmoothPlastic)
	torso.CFrame = hrp.CFrame
	local baseRootC0 = CFrame.new(0, 0, 0)
	local rootJoint = Instance.new("Motor6D")
	rootJoint.Name = "RootJoint"
	rootJoint.Part0 = hrp
	rootJoint.Part1 = torso
	rootJoint.C0 = baseRootC0
	rootJoint.Parent = hrp

	-- Chest stripe / armor plate
	local chestAccent = makeRigPart(model, "ChestAccent", Vector3.new(1.5 * s, 0.55 * s, 1.12 * s), boss.accent, Enum.Material.Neon)
	weldParts(torso, chestAccent, CFrame.new(0, 0.25 * s, 0))

	local belt = makeRigPart(model, "Belt", Vector3.new(2.06 * s, 0.28 * s, 1.1 * s), Color3.fromRGB(15, 23, 42), Enum.Material.Metal)
	weldParts(torso, belt, CFrame.new(0, -0.82 * s, 0))

	-- Head
	local head = makeRigPart(model, "Head", Vector3.new(1.25 * s, 1.25 * s, 1.25 * s), boss.skin, Enum.Material.SmoothPlastic)
	local headMesh = Instance.new("SpecialMesh")
	headMesh.MeshType = Enum.MeshType.Head
	headMesh.Scale = Vector3.new(1.25, 1.25, 1.25)
	headMesh.Parent = head
	weldParts(torso, head, CFrame.new(0, 1.62 * s, 0))

	-- Eyes on front face (-Z is forward!)
	local eyeColor = (boss.id >= 4) and boss.accent or Color3.fromRGB(15, 23, 42)
	local eyeMat = (boss.id >= 4) and Enum.Material.Neon or Enum.Material.SmoothPlastic
	for _, ex in ipairs({ -0.26 * s, 0.26 * s }) do
		local eye = makeRigPart(model, "Eye", Vector3.new(0.2 * s, 0.22 * s, 0.14 * s), eyeColor, eyeMat)
		weldParts(head, eye, CFrame.new(ex, 0.12 * s, -0.62 * s))
	end

	-- Articulated Arms + Gloves
	local leftArm = makeRigPart(model, "LeftArm", Vector3.new(0.8 * s, 1.9 * s, 0.8 * s), boss.color)
	local rightArm = makeRigPart(model, "RightArm", Vector3.new(0.8 * s, 1.9 * s, 0.8 * s), boss.color)

	local leftHand = makeRigPart(model, "LeftHand", Vector3.new(0.84 * s, 0.42 * s, 0.84 * s), boss.skin)
	weldParts(leftArm, leftHand, CFrame.new(0, -0.82 * s, 0))
	local rightHand = makeRigPart(model, "RightHand", Vector3.new(0.84 * s, 0.42 * s, 0.84 * s), boss.skin)
	weldParts(rightArm, rightHand, CFrame.new(0, -0.82 * s, 0))

	local baseLSC0 = CFrame.new(-1.42 * s, 0.72 * s, 0)
	local leftShoulder = Instance.new("Motor6D")
	leftShoulder.Name = "LeftShoulder"
	leftShoulder.Part0 = torso
	leftShoulder.Part1 = leftArm
	leftShoulder.C0 = baseLSC0
	leftShoulder.C1 = CFrame.new(0, 0.72 * s, 0)
	leftShoulder.Parent = torso

	local baseRSC0 = CFrame.new(1.42 * s, 0.72 * s, 0)
	local rightShoulder = Instance.new("Motor6D")
	rightShoulder.Name = "RightShoulder"
	rightShoulder.Part0 = torso
	rightShoulder.Part1 = rightArm
	rightShoulder.C0 = baseRSC0
	rightShoulder.C1 = CFrame.new(0, 0.72 * s, 0)
	rightShoulder.Parent = torso

	-- Articulated Legs + Running Boots
	local pantsColor = Color3.fromRGB(30, 41, 59)
	local leftLeg = makeRigPart(model, "LeftLeg", Vector3.new(0.88 * s, 2.0 * s, 0.88 * s), pantsColor)
	local rightLeg = makeRigPart(model, "RightLeg", Vector3.new(0.88 * s, 2.0 * s, 0.88 * s), pantsColor)

	local leftShoe = makeRigPart(model, "LeftShoe", Vector3.new(0.94 * s, 0.46 * s, 1.2 * s), boss.accent)
	weldParts(leftLeg, leftShoe, CFrame.new(0, -0.82 * s, -0.14 * s))
	local rightShoe = makeRigPart(model, "RightShoe", Vector3.new(0.94 * s, 0.46 * s, 1.2 * s), boss.accent)
	weldParts(rightLeg, rightShoe, CFrame.new(0, -0.82 * s, -0.14 * s))

	local baseLHC0 = CFrame.new(-0.5 * s, -1.0 * s, 0)
	local leftHip = Instance.new("Motor6D")
	leftHip.Name = "LeftHip"
	leftHip.Part0 = torso
	leftHip.Part1 = leftLeg
	leftHip.C0 = baseLHC0
	leftHip.C1 = CFrame.new(0, 0.95 * s, 0)
	leftHip.Parent = torso

	local baseRHC0 = CFrame.new(0.5 * s, -1.0 * s, 0)
	local rightHip = Instance.new("Motor6D")
	rightHip.Name = "RightHip"
	rightHip.Part0 = torso
	rightHip.Part1 = rightLeg
	rightHip.C0 = baseRHC0
	rightHip.C1 = CFrame.new(0, 0.95 * s, 0)
	rightHip.Parent = torso

	-- Boss-Specific Character Gear & Silhouette
	local style = boss.style
	if style == "headband" then
		local band = makeRigPart(model, "Headband", Vector3.new(1.38 * s, 0.25 * s, 1.38 * s), Color3.fromRGB(239, 68, 68))
		weldParts(head, band, CFrame.new(0, 0.36 * s, 0))
	elseif style == "visor" then
		local visor = makeRigPart(model, "Visor", Vector3.new(1.38 * s, 0.32 * s, 0.55 * s), boss.accent, Enum.Material.Neon)
		weldParts(head, visor, CFrame.new(0, 0.14 * s, -0.52 * s))
	elseif style == "helmet" then
		local dome = makeRigPart(model, "Helmet", Vector3.new(1.48 * s, 0.8 * s, 1.55 * s), boss.color, Enum.Material.Metal)
		weldParts(head, dome, CFrame.new(0, 0.35 * s, 0.05 * s))
		local visor = makeRigPart(model, "AeroVisor", Vector3.new(1.42 * s, 0.35 * s, 0.5 * s), boss.accent, Enum.Material.Neon)
		weldParts(head, visor, CFrame.new(0, 0.12 * s, -0.56 * s))
	elseif style == "pauldrons" then
		local helmet = makeRigPart(model, "BikerHelm", Vector3.new(1.46 * s, 1.32 * s, 1.48 * s), Color3.fromRGB(15, 23, 42), Enum.Material.Metal)
		weldParts(head, helmet, CFrame.new(0, 0.08 * s, 0.04 * s))
		local visor = makeRigPart(model, "NeonVisor", Vector3.new(1.34 * s, 0.32 * s, 0.25 * s), boss.accent, Enum.Material.Neon)
		weldParts(head, visor, CFrame.new(0, 0.12 * s, -0.68 * s))
		for _, sx in ipairs({ -1.55 * s, 1.55 * s }) do
			local pad = makeRigPart(model, "Pauldron", Vector3.new(1.15 * s, 0.65 * s, 1.15 * s), boss.accent, Enum.Material.Neon)
			weldParts(torso, pad, CFrame.new(sx, 0.95 * s, 0))
		end
	elseif style == "crown_cape" then
		local crownBase = makeRigPart(model, "CrownBase", Vector3.new(1.4 * s, 0.32 * s, 1.4 * s), boss.accent, Enum.Material.Neon)
		weldParts(head, crownBase, CFrame.new(0, 0.72 * s, 0))
		for _, cx in ipairs({ -0.45 * s, 0, 0.45 * s }) do
			local spike = makeRigPart(model, "CrownSpike", Vector3.new(0.24 * s, 0.46 * s, 0.24 * s), boss.accent, Enum.Material.Neon)
			weldParts(head, spike, CFrame.new(cx, 1.02 * s, -0.5 * s))
		end
		local cape = makeRigPart(model, "RoyalCape", Vector3.new(2.2 * s, 3.0 * s, 0.18 * s), Color3.fromRGB(185, 28, 28), Enum.Material.Fabric)
		weldParts(torso, cape, CFrame.new(0, -0.45 * s, 0.78 * s) * CFrame.Angles(math.rad(14), 0, 0))
	elseif style == "jetpack" then
		local helm = makeRigPart(model, "CyberHelm", Vector3.new(1.46 * s, 1.32 * s, 1.46 * s), Color3.fromRGB(24, 24, 27), Enum.Material.Metal)
		weldParts(head, helm, CFrame.new(0, 0.08 * s, 0.04 * s))
		for _, hx in ipairs({ -0.58 * s, 0.58 * s }) do
			local horn = makeRigPart(model, "Horn", Vector3.new(0.24 * s, 0.85 * s, 0.24 * s), boss.accent, Enum.Material.Neon)
			weldParts(head, horn, CFrame.new(hx, 0.85 * s, -0.1 * s) * CFrame.Angles(math.rad(-20), 0, hx < 0 and math.rad(18) or math.rad(-18)))
		end
		for _, tx in ipairs({ -0.52 * s, 0.52 * s }) do
			local pod = makeRigPart(model, "Thruster", Vector3.new(0.65 * s, 1.65 * s, 0.65 * s), Color3.fromRGB(51, 65, 85), Enum.Material.Metal)
			weldParts(torso, pod, CFrame.new(tx, 0.15 * s, 0.85 * s))
			local flame = makeRigPart(model, "Flame", Vector3.new(0.45 * s, 0.7 * s, 0.45 * s), boss.accent, Enum.Material.Neon)
			weldParts(pod, flame, CFrame.new(0, -1.05 * s, 0))
		end
	elseif style == "wings_halo" then
		local halo = makeRigPart(model, "Halo", Vector3.new(1.8 * s, 0.18 * s, 1.8 * s), boss.accent, Enum.Material.Neon)
		weldParts(head, halo, CFrame.new(0, 1.15 * s, 0))
		for _, side in ipairs({ -1, 1 }) do
			local wing = makeRigPart(model, "EnergyWing", Vector3.new(2.8 * s, 1.5 * s, 0.18 * s), boss.accent, Enum.Material.Neon)
			wing.Transparency = 0.2
			weldParts(
				torso,
				wing,
				CFrame.new(side * 1.9 * s, 0.55 * s, 0.72 * s) * CFrame.Angles(0, side * math.rad(-25), side * math.rad(16))
			)
		end
	end

	-- Add a glowing trail to Boss 3+ while racing
	if boss.id >= 3 then
		local tAtt0 = Instance.new("Attachment")
		tAtt0.Position = Vector3.new(0, 0.8 * s, 0.55 * s)
		tAtt0.Parent = torso
		local tAtt1 = Instance.new("Attachment")
		tAtt1.Position = Vector3.new(0, -0.8 * s, 0.55 * s)
		tAtt1.Parent = torso
		local bTrail = Instance.new("Trail")
		bTrail.Attachment0 = tAtt0
		bTrail.Attachment1 = tAtt1
		bTrail.Color = ColorSequence.new(boss.color, boss.accent)
		bTrail.Lifetime = 0.55
		bTrail.LightEmission = 0.45
		bTrail.Parent = torso
	end

	if showTag then
		makeSign(
			head,
			boss.name .. ": " .. boss.title .. "\n" .. boss.difficulty .. " · " .. tostring(boss.speed) .. " SPD",
			2.4 * s,
			210,
			64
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
		groundOffset = 3.05 * s,
	}
end

local function animateBossStride(rig: BossRig, phase: number)
	local swing = math.sin(phase) * math.rad(46)
	local armSwing = math.sin(phase) * math.rad(42)
	rig.leftHip.C0 = rig.baseLHC0 * CFrame.Angles(swing, 0, 0)
	rig.rightHip.C0 = rig.baseRHC0 * CFrame.Angles(-swing, 0, 0)
	rig.leftShoulder.C0 = rig.baseLSC0 * CFrame.Angles(-armSwing, 0, 0)
	rig.rightShoulder.C0 = rig.baseRSC0 * CFrame.Angles(armSwing, 0, 0)
	rig.rootJoint.C0 = rig.baseRootC0 * CFrame.Angles(math.rad(-10), 0, 0)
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

-- Helper to wire ClickDetector + ProximityPrompt on any part
local function addWorldTrigger(part: BasePart, actionText: string, objectText: string, onTrigger: (Player) -> ())
	local cd = Instance.new("ClickDetector")
	cd.MaxActivationDistance = 48
	cd.Parent = part
	cd.MouseClick:Connect(onTrigger)

	local pp = Instance.new("ProximityPrompt")
	pp.ActionText = actionText
	pp.ObjectText = objectText
	pp.MaxActivationDistance = 16
	pp.HoldDuration = 0
	pp.Parent = part
	pp.Triggered:Connect(onTrigger)
end

-- Build a "gamy" 3D Boss Race Arena Portal (stepped podium, glowing arch, energy barrier,
-- trophy pillars, runway chevrons, and a realistic 3D Champion Boss showcase rig!)
local function buildBossRacePortal(world: Folder)
	local portalFolder = Instance.new("Folder")
	portalFolder.Name = "BossRacePortal"
	portalFolder.Parent = world

	local center = Vector3.new(-44, 0, 14)
	-- Face inward toward spawn
	local baseCF = CFrame.lookAt(center, Vector3.new(0, 0, 22))

	local function addPart(name: string, size: Vector3, offset: CFrame, color: Color3, material: Enum.Material, transparency: number?, canCollide: boolean?): Part
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size
		p.CFrame = baseCF * offset
		p.Anchored = true
		p.CanCollide = if canCollide == nil then true else canCollide
		p.Color = color
		p.Material = material
		p.Transparency = transparency or 0
		p.Parent = portalFolder
		return p
	end

	-- Stepped Arena Podium (-Z faces Spawn)
	addPart("PodiumStep1", Vector3.new(18, 1.0, 11), CFrame.new(0, 0.5, 0), Color3.fromRGB(30, 41, 59), Enum.Material.Metal)
	addPart("PodiumStep2", Vector3.new(15, 1.0, 8.5), CFrame.new(0, 1.5, 0.4), Color3.fromRGB(51, 65, 85), Enum.Material.Metal)
	addPart("NeonTrim", Vector3.new(15.4, 0.25, 8.9), CFrame.new(0, 2.02, 0.4), Color3.fromRGB(34, 197, 94), Enum.Material.Neon)

	-- Twin Angled Stadium Pillars (at back edge +Z)
	for _, side in ipairs({ -1, 1 }) do
		addPart(
			"ArchPillar",
			Vector3.new(2.2, 13.5, 2.4),
			CFrame.new(side * 6.4, 8.2, 1.6) * CFrame.Angles(0, 0, side * math.rad(7)),
			Color3.fromRGB(15, 23, 42),
			Enum.Material.Metal
		)
		addPart(
			"PillarNeonStrip",
			Vector3.new(0.45, 12.2, 2.55),
			CFrame.new(side * 5.4, 8.2, 1.6) * CFrame.Angles(0, 0, side * math.rad(7)),
			Color3.fromRGB(34, 197, 94),
			Enum.Material.Neon
		)
		local orb = addPart(
			"TrophyOrb",
			Vector3.new(2.0, 2.0, 2.0),
			CFrame.new(side * 5.6, 15.6, 1.6),
			Color3.fromRGB(250, 204, 21),
			Enum.Material.Neon
		)
		orb.Shape = Enum.PartType.Ball
	end

	-- Overhead Stadium Marquee Arch
	local marquee = addPart(
		"ArenaMarquee",
		Vector3.new(15.5, 2.6, 2.8),
		CFrame.new(0, 14.8, 1.6),
		Color3.fromRGB(15, 23, 42),
		Enum.Material.Metal
	)
	addPart("MarqueeTrim", Vector3.new(15.9, 0.35, 3.0), CFrame.new(0, 16.15, 1.6), Color3.fromRGB(250, 204, 21), Enum.Material.Neon)
	makeSign(marquee, "BOSS RACE ARENA\nChoose Your Boss!", 3.2, 240, 74)

	-- Glowing Translucent Race Portal Barrier behind the showcase statue
	local portalCore = addPart(
		"PortalEnergy",
		Vector3.new(10.6, 11.4, 0.7),
		CFrame.new(0, 7.8, 1.6),
		Color3.fromRGB(34, 197, 94),
		Enum.Material.Neon,
		0.45,
		false
	)

	-- Glowing Runway Chevrons on the floor in front (-Z) leading into the portal
	for step = 1, 3 do
		addPart(
			"RunwayChevron",
			Vector3.new(4.2 - step * 0.4, 0.14, 0.6),
			CFrame.new(0, 0.12, -6.2 - step * 1.9),
			Color3.fromRGB(74, 222, 128),
			Enum.Material.Neon,
			0.1,
			false
		)
	end

	-- Realistic 3D Showcase Boss Character standing heroically in front of the glowing portal facing Spawn!
	local showcaseBoss = GameConfig.BOSSES[5] -- Golden Champion showcase statue
	local statueCF = baseCF * CFrame.new(0, 2.0 + 3.05 * showcaseBoss.scale, -1.2)
	buildBossCharacter(showcaseBoss, statueCF, portalFolder, false)

	-- Interactive invisible trigger volume covering the whole portal for effortless clicking/E-prompt
	local trigger = addPart(
		"PortalTrigger",
		Vector3.new(14, 13, 8),
		CFrame.new(0, 7, 0),
		Color3.new(1, 1, 1),
		Enum.Material.SmoothPlastic,
		1,
		false
	)
	local openRace = function(player: Player)
		OpenTabRE:FireClient(player, "race")
	end
	addWorldTrigger(trigger, "Choose Boss Race", "Boss Race Arena", openRace)
	addWorldTrigger(portalCore, "Choose Boss Race", "Boss Race Arena", openRace)
end

-- Build a styled 3D Trail Effect Shop Kiosk (right side of hub)
local function buildTrailShopKiosk(world: Folder)
	local shopFolder = Instance.new("Folder")
	shopFolder.Name = "TrailShopKiosk"
	shopFolder.Parent = world

	local center = Vector3.new(44, 0, 14)
	local baseCF = CFrame.lookAt(center, Vector3.new(0, 0, 22))

	local function addPart(name: string, size: Vector3, offset: CFrame, color: Color3, material: Enum.Material, transparency: number?): Part
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size
		p.CFrame = baseCF * offset
		p.Anchored = true
		p.Color = color
		p.Material = material
		p.Transparency = transparency or 0
		p.Parent = shopFolder
		return p
	end

	addPart("ShopFloor", Vector3.new(15, 0.8, 9), CFrame.new(0, 0.4, 0), Color3.fromRGB(30, 41, 59), Enum.Material.Metal)
	local counter = addPart("ShopCounter", Vector3.new(11, 3.2, 3.4), CFrame.new(0, 2.4, -1.2), Color3.fromRGB(51, 65, 85), Enum.Material.SmoothPlastic)
	addPart("CounterNeon", Vector3.new(11.3, 0.35, 3.6), CFrame.new(0, 4.05, -1.2), Color3.fromRGB(168, 85, 247), Enum.Material.Neon)

	for _, side in ipairs({ -1, 1 }) do
		addPart("ShopPost", Vector3.new(1.1, 9.5, 1.1), CFrame.new(side * 5.2, 5.5, 1.6), Color3.fromRGB(15, 23, 42), Enum.Material.Metal)
		addPart("PostGlow", Vector3.new(0.35, 8.6, 1.25), CFrame.new(side * 4.7, 5.5, 1.6), Color3.fromRGB(236, 72, 153), Enum.Material.Neon)
	end

	local roof = addPart("ShopCanopy", Vector3.new(13, 1.8, 5.6), CFrame.new(0, 10.6, 0.2), Color3.fromRGB(126, 34, 206), Enum.Material.SmoothPlastic)
	makeSign(roof, "TRAIL EFFECT SHOP\nBoost Rare Egg Luck!", 2.8, 220, 66)

	local openTrails = function(player: Player)
		OpenTabRE:FireClient(player, "trails")
	end
	addWorldTrigger(counter, "Open Trail Shop", "Trail Effect Shop", openTrails)
end

-- Build 3D World: Hub + 7 Colored 3D Egg Pedestals + Boss Race Portal + Trail Shop Kiosk + 3D Race Track
local function buildWorld()
	local existing = Workspace:FindFirstChild("EggRunnerWorld")
	if existing then
		existing:Destroy()
	end

	local baseplate = Workspace:FindFirstChild("Baseplate")
	if baseplate and baseplate:IsA("BasePart") then
		baseplate.Position = Vector3.new(0, -16, 0)
	end

	local world = Instance.new("Folder")
	world.Name = "EggRunnerWorld"
	world.Parent = Workspace

	-- Hub Floor
	local hub = Instance.new("Part")
	hub.Name = "HubPlatform"
	hub.Size = Vector3.new(140, 2, 78)
	hub.Position = Vector3.new(0, -1, 2)
	hub.Anchored = true
	hub.Material = Enum.Material.SmoothPlastic
	hub.Color = Color3.fromRGB(30, 41, 59)
	hub.Parent = world

	-- Spawn Location
	local spawnLoc = Instance.new("SpawnLocation")
	spawnLoc.Name = "HubSpawn"
	spawnLoc.Size = Vector3.new(12, 1, 12)
	spawnLoc.Position = Vector3.new(0, 0.5, 22)
	spawnLoc.Anchored = true
	spawnLoc.Transparency = 0.35
	spawnLoc.Color = Color3.fromRGB(59, 130, 246)
	spawnLoc.Parent = world

	-- 7 Colored 3D Egg Pedestals
	local startX = -45
	local spacing = 15
	for i, egg in ipairs(GameConfig.EGGS) do
		local xPos = startX + (i - 1) * spacing

		local base = Instance.new("Part")
		base.Name = "Pedestal_" .. egg.id
		base.Size = Vector3.new(7.5, 2, 7.5)
		base.Position = Vector3.new(xPos, 1, -8)
		base.Anchored = true
		base.Color = Color3.fromRGB(51, 65, 85)
		base.Material = Enum.Material.Metal
		base.Parent = world

		local eggPart = Instance.new("Part")
		eggPart.Name = "Egg_" .. egg.id
		eggPart.Size = Vector3.new(4.2, 5.5, 4.2)
		eggPart.Position = Vector3.new(xPos, 5.0, -8)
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

	-- Gamy Boss Race Portal & Trail Shop Kiosk
	buildBossRacePortal(world)
	buildTrailShopKiosk(world)

	-- 3D Boss Race Track extending along -Z
	local track = Instance.new("Part")
	track.Name = "RaceTrack"
	track.Size = Vector3.new(36, 2, TRACK_LENGTH + 40)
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
	startLine.Size = Vector3.new(36, 0.18, 2.5)
	startLine.Position = Vector3.new(0, 0.1, TRACK_START_Z)
	startLine.Anchored = true
	startLine.Color = Color3.fromRGB(59, 130, 246)
	startLine.Material = Enum.Material.Neon
	startLine.Parent = world

	local finishLine = Instance.new("Part")
	finishLine.Name = "FinishLine"
	finishLine.Size = Vector3.new(36, 0.22, 4)
	finishLine.Position = Vector3.new(0, 0.12, TRACK_END_Z)
	finishLine.Anchored = true
	finishLine.Color = Color3.fromRGB(248, 250, 252)
	finishLine.Material = Enum.Material.Neon
	finishLine.Parent = world

	for _, sideX in ipairs({ -17, 17 }) do
		local pillar = Instance.new("Part")
		pillar.Name = "FinishPillar"
		pillar.Size = Vector3.new(2, 16, 2)
		pillar.Position = Vector3.new(sideX, 8, TRACK_END_Z)
		pillar.Anchored = true
		pillar.Color = Color3.fromRGB(248, 250, 252)
		pillar.Material = Enum.Material.SmoothPlastic
		pillar.Parent = world
	end

	local archTop = Instance.new("Part")
	archTop.Name = "FinishArchTop"
	archTop.Size = Vector3.new(36, 3, 2.4)
	archTop.Position = Vector3.new(0, 16.5, TRACK_END_Z)
	archTop.Anchored = true
	archTop.Color = Color3.fromRGB(220, 38, 38)
	archTop.Material = Enum.Material.SmoothPlastic
	archTop.Parent = world
	makeSign(archTop, "FINISH", 3.2, 180, 56)
end

-- 3D Running Competition against an articulated 3D Boss Character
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
		difficulty = boss.difficulty,
	})

	local playerSpeed = getPlayerSpeed(state)
	local maxSpeed = math.max(playerSpeed, boss.speed, 1)

	-- Spawn realistic articulated 3D Boss Character on right lane (x = +9) facing forward (-Z)
	local bossStartCF = CFrame.lookAt(
		Vector3.new(9, 3.05 * (boss.scale or 1), TRACK_START_Z),
		Vector3.new(9, 3.05 * (boss.scale or 1), TRACK_END_Z)
	)
	local bossRig = buildBossCharacter(boss, bossStartCF, Workspace, true)

	local originalAnchored = hrp.Anchored
	hrp.Anchored = true
	hrp.CFrame = CFrame.lookAt(Vector3.new(-9, 3.5, TRACK_START_Z), Vector3.new(-9, 3.5, TRACK_END_Z))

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
		local pPos = Vector3.new(-9, 3.5 + bobY, finalHumanZ)
		local bPos = Vector3.new(9, bossRig.groundOffset + bobY, finalBossZ)

		-- Always face forward toward -Z throughout the entire race
		hrp.CFrame = CFrame.lookAt(pPos, pPos + Vector3.new(0, 0, -1))
		bossRig.hrp.CFrame = CFrame.lookAt(bPos, bPos + Vector3.new(0, 0, -1))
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
		hrp.CFrame = CFrame.lookAt(Vector3.new(0, 4, 20), Vector3.new(0, 4, -8))
	end
	activeRaces[player] = nil

	-- Winner is strictly when the human runner passes the finish line ahead of the boss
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

-- Position up to 9 companions beside/behind each human (always trailing so human crosses finish first)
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
