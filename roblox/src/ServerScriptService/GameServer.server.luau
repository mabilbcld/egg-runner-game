--!strict
-- Authoritative server script for Egg Runner (Roblox)
-- Builds the 3D Hub, 7 colored 3D Eggs (ClickDetector + ProximityPrompt), Trail Shop booth,
-- Race Gate, 3D Race Track with Finish Arch, up to 9 following 3D companions, 3D Trails,
-- DataStore persistence, and 3D Boss Running Competitions where the human crossing the finish line wins.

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

		local bb = Instance.new("BillboardGui")
		bb.Size = UDim2.fromOffset(100, 48)
		bb.StudsOffset = Vector3.new(0, 2.2, 0)
		bb.AlwaysOnTop = false
		bb.Parent = pet

		local label = Instance.new("TextLabel")
		label.Size = UDim2.fromScale(1, 1)
		label.BackgroundTransparency = 1
		label.Text = meta.emoji .. "\n" .. meta.name
		label.TextColor3 = Color3.new(1, 1, 1)
		label.TextStrokeTransparency = 0.35
		label.Font = Enum.Font.GothamBold
		label.TextScaled = true
		label.Parent = bb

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
	lbl.TextStrokeTransparency = 0.3
	lbl.Font = Enum.Font.GothamBold
	lbl.TextScaled = true
	lbl.Parent = bb
end

-- Build 3D World: Hub + 7 Colored 3D Egg Pedestals + Trail Shop Booth + Boss Race Gate + 3D Race Track
local function buildWorld()
	local existing = Workspace:FindFirstChild("EggRunnerWorld")
	if existing then
		existing:Destroy()
	end

	-- Remove default Baseplate if present so our hub sits cleanly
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
	hub.Size = Vector3.new(136, 2, 76)
	hub.Position = Vector3.new(0, -1, 2)
	hub.Anchored = true
	hub.Material = Enum.Material.SmoothPlastic
	hub.Color = Color3.fromRGB(30, 41, 59)
	hub.Parent = world

	-- Spawn Location facing the eggs & race track (-Z)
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

		-- Use SpecialMesh sphere scaled vertically to form a true 3D egg silhouette
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Scale = Vector3.new(1, 1.3, 1)
		mesh.Parent = eggPart

		makeSign(eggPart, egg.name .. "\n" .. tostring(egg.price) .. " Coins", 4.6, 165, 58)

		-- ClickDetector: click directly on the 3D egg to inspect animals, price, and Open Egg
		local clickDetector = Instance.new("ClickDetector")
		clickDetector.MaxActivationDistance = 42
		clickDetector.Parent = eggPart
		clickDetector.MouseClick:Connect(function(player)
			InspectEggPromptRE:FireClient(player, egg.id)
		end)

		-- ProximityPrompt: press E near the egg
		local prompt = Instance.new("ProximityPrompt")
		prompt.ActionText = "View Contents & Price"
		prompt.ObjectText = egg.name
		prompt.MaxActivationDistance = 12
		prompt.HoldDuration = 0
		prompt.Parent = eggPart
		prompt.Triggered:Connect(function(player)
			InspectEggPromptRE:FireClient(player, egg.id)
		end)
	end

	-- 3D Trail Effect Shop Booth (right side of hub)
	local trailBooth = Instance.new("Part")
	trailBooth.Name = "TrailShopBooth"
	trailBooth.Size = Vector3.new(10, 6, 6)
	trailBooth.Position = Vector3.new(48, 3, 16)
	trailBooth.Anchored = true
	trailBooth.Color = Color3.fromRGB(147, 51, 234)
	trailBooth.Material = Enum.Material.SmoothPlastic
	trailBooth.Parent = world
	makeSign(trailBooth, "Trail Effect Shop\n(Click or Press E)", 4.8, 180, 56)

	local trailClick = Instance.new("ClickDetector")
	trailClick.MaxActivationDistance = 42
	trailClick.Parent = trailBooth
	trailClick.MouseClick:Connect(function(player)
		OpenTabRE:FireClient(player, "trails")
	end)

	local trailPrompt = Instance.new("ProximityPrompt")
	trailPrompt.ActionText = "Open Trail Shop"
	trailPrompt.ObjectText = "Trail Effect Shop"
	trailPrompt.MaxActivationDistance = 14
	trailPrompt.HoldDuration = 0
	trailPrompt.Parent = trailBooth
	trailPrompt.Triggered:Connect(function(player)
		OpenTabRE:FireClient(player, "trails")
	end)

	-- 3D Boss Race Gate (left side of hub / track entrance)
	local raceGate = Instance.new("Part")
	raceGate.Name = "BossRaceGate"
	raceGate.Size = Vector3.new(10, 6, 6)
	raceGate.Position = Vector3.new(-48, 3, 16)
	raceGate.Anchored = true
	raceGate.Color = Color3.fromRGB(34, 197, 94)
	raceGate.Material = Enum.Material.SmoothPlastic
	raceGate.Parent = world
	makeSign(raceGate, "Boss Races\n(Click or Press E)", 4.8, 180, 56)

	local raceClick = Instance.new("ClickDetector")
	raceClick.MaxActivationDistance = 42
	raceClick.Parent = raceGate
	raceClick.MouseClick:Connect(function(player)
		OpenTabRE:FireClient(player, "race")
	end)

	local racePrompt = Instance.new("ProximityPrompt")
	racePrompt.ActionText = "Choose Boss to Race"
	racePrompt.ObjectText = "Boss Race Arena"
	racePrompt.MaxActivationDistance = 14
	racePrompt.HoldDuration = 0
	racePrompt.Parent = raceGate
	racePrompt.Triggered:Connect(function(player)
		OpenTabRE:FireClient(player, "race")
	end)

	-- 3D Boss Race Track extending along -Z
	local track = Instance.new("Part")
	track.Name = "RaceTrack"
	track.Size = Vector3.new(36, 2, TRACK_LENGTH + 40)
	track.Position = Vector3.new(0, -1, (TRACK_START_Z + TRACK_END_Z) / 2)
	track.Anchored = true
	track.Color = Color3.fromRGB(51, 65, 85)
	track.Material = Enum.Material.Asphalt
	track.Parent = world

	-- Center Lane Divider
	local divider = Instance.new("Part")
	divider.Name = "LaneDivider"
	divider.Size = Vector3.new(0.6, 0.15, TRACK_LENGTH)
	divider.Position = Vector3.new(0, 0.08, (TRACK_START_Z + TRACK_END_Z) / 2)
	divider.Anchored = true
	divider.Color = Color3.fromRGB(250, 204, 21)
	divider.Material = Enum.Material.Neon
	divider.Parent = world

	-- Start Line
	local startLine = Instance.new("Part")
	startLine.Name = "StartLine"
	startLine.Size = Vector3.new(36, 0.18, 2.5)
	startLine.Position = Vector3.new(0, 0.1, TRACK_START_Z)
	startLine.Anchored = true
	startLine.Color = Color3.fromRGB(59, 130, 246)
	startLine.Material = Enum.Material.Neon
	startLine.Parent = world

	-- Finish Line + Overhead Finish Arch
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

-- 3D Running Competition against a Boss
-- Player always faces forward (-Z), companions trail behind, winner is decided when the human passes TRACK_END_Z.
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
	RaceStateRE:FireClient(player, { racing = true, bossName = boss.name, difficulty = boss.difficulty })

	local playerSpeed = getPlayerSpeed(state)
	local maxSpeed = math.max(playerSpeed, boss.speed, 1)

	-- Spawn 3D Boss Runner on right lane (x = +9) facing forward (-Z)
	local bossPart = Instance.new("Part")
	bossPart.Name = "BossRunner_" .. player.Name
	bossPart.Size = Vector3.new(4, 6, 4)
	bossPart.Anchored = true
	bossPart.CanCollide = false
	bossPart.Color = boss.color
	bossPart.Material = Enum.Material.SmoothPlastic
	bossPart.CFrame = CFrame.lookAt(Vector3.new(9, 3, TRACK_START_Z), Vector3.new(9, 3, TRACK_END_Z))
	bossPart.Parent = Workspace
	makeSign(bossPart, boss.name .. " (" .. boss.difficulty .. ")\n" .. tostring(boss.speed) .. " SPD", 4.6, 175, 56)

	local originalAnchored = hrp.Anchored
	hrp.Anchored = true
	hrp.CFrame = CFrame.lookAt(Vector3.new(-9, 3.5, TRACK_START_Z), Vector3.new(-9, 3.5, TRACK_END_Z))

	local crossTargetZ = TRACK_END_Z - 3
	local totalDist = math.abs(crossTargetZ - TRACK_START_Z)
	local duration = 3.0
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

		local bobY = math.abs(math.sin(elapsed * 18)) * 0.45
		local pPos = Vector3.new(-9, 3.5 + bobY, finalHumanZ)
		local bPos = Vector3.new(9, 3 + bobY, finalBossZ)

		-- Explicitly look forward toward -Z throughout the entire race
		hrp.CFrame = CFrame.lookAt(pPos, pPos + Vector3.new(0, 0, -1))
		bossPart.CFrame = CFrame.lookAt(bPos, bPos + Vector3.new(0, 0, -1))

		humanPassed = finalHumanZ <= crossTargetZ
		bossPassed = finalBossZ <= crossTargetZ
	end

	task.wait(0.45)
	bossPart:Destroy()
	if hrp.Parent then
		hrp.Anchored = originalAnchored
		hrp.CFrame = CFrame.lookAt(Vector3.new(0, 4, 20), Vector3.new(0, 4, -8))
	end
	activeRaces[player] = nil

	-- Winner is strictly when the human runner passed the finish line ahead of the boss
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
					local col = ((i - 1) % 3) - 1 -- -1, 0, +1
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
