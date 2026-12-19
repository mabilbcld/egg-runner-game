--!strict
-- Client UI & interaction controller for Egg Runner (builds ScreenGui programmatically)
-- Features boss selection with short info card (speed, difficulty, description, reward)
-- and reveals the "Race" button after selecting a boss.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local SharedFolder = ReplicatedStorage:WaitForChild("EggRunnerShared")
local GameConfig = require(SharedFolder:WaitForChild("GameConfig"))

local Remotes = ReplicatedStorage:WaitForChild("EggRunnerRemotes")
local ActionRF = Remotes:WaitForChild("Action") :: RemoteFunction
local StateSyncRE = Remotes:WaitForChild("StateSync") :: RemoteEvent
local InspectEggPromptRE = Remotes:WaitForChild("InspectEggPrompt") :: RemoteEvent
local SelectBossPromptRE = Remotes:WaitForChild("SelectBossPrompt") :: RemoteEvent
local OpenTabRE = Remotes:WaitForChild("OpenTab") :: RemoteEvent
local RaceStateRE = Remotes:WaitForChild("RaceState") :: RemoteEvent

local currentState: any = {
	coins = 0,
	freeCommonEggs = 1,
	inventory = {},
	equipped = {},
	ownedTrails = {},
	equippedTrailId = nil,
	beatenBosses = {},
}

local selectedBossId: number? = nil
local activeTab = "race"
local inspectedEggId: string? = nil
local lastHatchedKey: string? = nil
local lastOpenedEggId: string? = nil
local panelOpen = false

local function formatNumber(n: number): string
	if n >= 1000000 then
		return string.format("%.2fM", n / 1000000)
	elseif n >= 10000 then
		return string.format("%.1fK", n / 1000)
	end
	return tostring(math.floor(n))
end

local function formatPct(val: number): string
	if val >= 1 then
		return string.format("%.2f%%", val)
	end
	return string.format("%.3f%%", val)
end

local function getTotalEquipped(): number
	local total = 0
	for _, cnt in pairs(currentState.equipped or {}) do
		total += cnt
	end
	return total
end

local function getPlayerSpeed(): number
	local bonus = 0
	for key, cnt in pairs(currentState.equipped or {}) do
		local meta = GameConfig.ANIMAL_MAP[key]
		if meta and cnt > 0 then
			bonus += meta.speed * cnt
		end
	end
	return GameConfig.BASE_HUMAN_SPEED + bonus
end

local function getLuckBonus(): number
	local trail = GameConfig.FindTrail(currentState.equippedTrailId)
	return trail and trail.luckBonus or 0
end

local function hasTrail(trailId: string): boolean
	for _, id in ipairs(currentState.ownedTrails or {}) do
		if id == trailId then
			return true
		end
	end
	return false
end

local function addCorner(inst: GuiObject, radius: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius)
	c.Parent = inst
end

local function addStroke(inst: GuiObject, color: Color3, thickness: number?)
	local s = Instance.new("UIStroke")
	s.Color = color
	s.Thickness = thickness or 1
	s.Parent = inst
end

-- Build ScreenGui
local screenGui = Instance.new("ScreenGui")
screenGui.Name = "EggRunnerUI"
screenGui.ResetOnSpawn = false
screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
screenGui.Parent = playerGui

-- Top HUD Bar
local topBar = Instance.new("Frame")
topBar.Size = UDim2.new(0, 660, 0, 52)
topBar.Position = UDim2.new(0.5, -330, 0, 12)
topBar.BackgroundColor3 = Color3.fromRGB(15, 23, 42)
topBar.Parent = screenGui
addCorner(topBar, 12)
addStroke(topBar, Color3.fromRGB(51, 65, 85), 1)

local statsLabel = Instance.new("TextLabel")
statsLabel.Size = UDim2.new(1, -130, 1, 0)
statsLabel.Position = UDim2.fromOffset(14, 0)
statsLabel.BackgroundTransparency = 1
statsLabel.TextXAlignment = Enum.TextXAlignment.Left
statsLabel.Font = Enum.Font.GothamBold
statsLabel.TextSize = 13
statsLabel.TextColor3 = Color3.fromRGB(248, 250, 252)
statsLabel.Text = "Coins: 0  |  Speed: 15  |  Equipped: 0/9  |  Luck: +0%"
statsLabel.Parent = topBar

local toggleBtn = Instance.new("TextButton")
toggleBtn.Size = UDim2.new(0, 108, 0, 34)
toggleBtn.Position = UDim2.new(1, -118, 0.5, -17)
toggleBtn.BackgroundColor3 = Color3.fromRGB(37, 99, 235)
toggleBtn.TextColor3 = Color3.new(1, 1, 1)
toggleBtn.Font = Enum.Font.GothamBold
toggleBtn.TextSize = 13
toggleBtn.Text = "Open Menu"
toggleBtn.Parent = topBar
addCorner(toggleBtn, 8)

-- Live Race Banner (visible while 3D race runs)
local raceBanner = Instance.new("TextLabel")
raceBanner.Size = UDim2.new(0, 420, 0, 38)
raceBanner.Position = UDim2.new(0.5, -210, 0, 74)
raceBanner.BackgroundColor3 = Color3.fromRGB(15, 23, 42)
raceBanner.TextColor3 = Color3.fromRGB(250, 204, 21)
raceBanner.Font = Enum.Font.GothamBold
raceBanner.TextSize = 14
raceBanner.Visible = false
raceBanner.Parent = screenGui
addCorner(raceBanner, 10)
addStroke(raceBanner, Color3.fromRGB(250, 204, 21), 1)

-- Main Menu Frame
local mainFrame = Instance.new("Frame")
mainFrame.Size = UDim2.new(0, 660, 0, 460)
mainFrame.Position = UDim2.new(0.5, -330, 0, 74)
mainFrame.BackgroundColor3 = Color3.fromRGB(15, 23, 42)
mainFrame.Visible = false
mainFrame.Parent = screenGui
addCorner(mainFrame, 14)
addStroke(mainFrame, Color3.fromRGB(51, 65, 85), 1)

-- Tab Bar
local tabBar = Instance.new("Frame")
tabBar.Size = UDim2.new(1, -24, 0, 38)
tabBar.Position = UDim2.fromOffset(12, 12)
tabBar.BackgroundTransparency = 1
tabBar.Parent = mainFrame

local tabLayout = Instance.new("UIListLayout")
tabLayout.FillDirection = Enum.FillDirection.Horizontal
tabLayout.Padding = UDim.new(0, 8)
tabLayout.Parent = tabBar

local tabButtons: { [string]: TextButton } = {}
local tabDefs = {
	{ id = "race",      label = "Boss Race" },
	{ id = "eggs",      label = "Eggs (7)" },
	{ id = "trails",    label = "Trail Shop" },
	{ id = "inventory", label = "Inventory" },
}

-- Status Banner inside Main Frame
local statusLabel = Instance.new("TextLabel")
statusLabel.Size = UDim2.new(1, -24, 0, 24)
statusLabel.Position = UDim2.fromOffset(12, 54)
statusLabel.BackgroundTransparency = 1
statusLabel.TextXAlignment = Enum.TextXAlignment.Left
statusLabel.Font = Enum.Font.GothamMedium
statusLabel.TextSize = 13
statusLabel.TextColor3 = Color3.fromRGB(148, 163, 184)
statusLabel.Text = "Select a boss below to view its info and start a race, or open your Free Common Egg!"
statusLabel.Parent = mainFrame

-- Scrolling Content Area
local contentScroll = Instance.new("ScrollingFrame")
contentScroll.Size = UDim2.new(1, -24, 1, -94)
contentScroll.Position = UDim2.fromOffset(12, 82)
contentScroll.BackgroundTransparency = 1
contentScroll.BorderSizePixel = 0
contentScroll.ScrollBarThickness = 6
contentScroll.CanvasSize = UDim2.fromOffset(0, 0)
contentScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
contentScroll.Parent = mainFrame

local contentLayout = Instance.new("UIListLayout")
contentLayout.Padding = UDim.new(0, 8)
contentLayout.Parent = contentScroll

-- Egg Inspection Modal (Step 1: shows animals, exact drop rates, speed, cost + Open Egg button)
local inspectModal = Instance.new("Frame")
inspectModal.Size = UDim2.new(0, 450, 0, 410)
inspectModal.Position = UDim2.new(0.5, -225, 0.5, -205)
inspectModal.BackgroundColor3 = Color3.fromRGB(15, 23, 42)
inspectModal.Visible = false
inspectModal.ZIndex = 20
inspectModal.Parent = screenGui
addCorner(inspectModal, 14)
addStroke(inspectModal, Color3.fromRGB(96, 165, 250), 2)

local inspectTitle = Instance.new("TextLabel")
inspectTitle.Size = UDim2.new(1, -60, 0, 40)
inspectTitle.Position = UDim2.fromOffset(16, 10)
inspectTitle.BackgroundTransparency = 1
inspectTitle.TextXAlignment = Enum.TextXAlignment.Left
inspectTitle.Font = Enum.Font.GothamBold
inspectTitle.TextSize = 16
inspectTitle.TextColor3 = Color3.new(1, 1, 1)
inspectTitle.ZIndex = 21
inspectTitle.Parent = inspectModal

local inspectClose = Instance.new("TextButton")
inspectClose.Size = UDim2.fromOffset(32, 32)
inspectClose.Position = UDim2.new(1, -42, 0, 12)
inspectClose.BackgroundColor3 = Color3.fromRGB(30, 41, 59)
inspectClose.TextColor3 = Color3.new(1, 1, 1)
inspectClose.Font = Enum.Font.GothamBold
inspectClose.TextSize = 14
inspectClose.Text = "X"
inspectClose.ZIndex = 21
inspectClose.Parent = inspectModal
addCorner(inspectClose, 8)

local inspectList = Instance.new("ScrollingFrame")
inspectList.Size = UDim2.new(1, -32, 1, -124)
inspectList.Position = UDim2.fromOffset(16, 56)
inspectList.BackgroundTransparency = 1
inspectList.BorderSizePixel = 0
inspectList.ScrollBarThickness = 5
inspectList.CanvasSize = UDim2.fromOffset(0, 0)
inspectList.AutomaticCanvasSize = Enum.AutomaticSize.Y
inspectList.ZIndex = 21
inspectList.Parent = inspectModal

local inspectListLayout = Instance.new("UIListLayout")
inspectListLayout.Padding = UDim.new(0, 6)
inspectListLayout.Parent = inspectList

local inspectOpenBtn = Instance.new("TextButton")
inspectOpenBtn.Size = UDim2.new(1, -32, 0, 42)
inspectOpenBtn.Position = UDim2.new(0, 16, 1, -54)
inspectOpenBtn.BackgroundColor3 = Color3.fromRGB(37, 99, 235)
inspectOpenBtn.TextColor3 = Color3.new(1, 1, 1)
inspectOpenBtn.Font = Enum.Font.GothamBold
inspectOpenBtn.TextSize = 14
inspectOpenBtn.Text = "Open Egg"
inspectOpenBtn.ZIndex = 21
inspectOpenBtn.Parent = inspectModal
addCorner(inspectOpenBtn, 10)

-- Hatch Result Modal (Step 2: shows hatched animal)
local hatchModal = Instance.new("Frame")
hatchModal.Size = UDim2.new(0, 380, 0, 235)
hatchModal.Position = UDim2.new(0.5, -190, 0.5, -117)
hatchModal.BackgroundColor3 = Color3.fromRGB(15, 23, 42)
hatchModal.Visible = false
hatchModal.ZIndex = 30
hatchModal.Parent = screenGui
addCorner(hatchModal, 14)
addStroke(hatchModal, Color3.fromRGB(34, 197, 94), 2)

local hatchTitle = Instance.new("TextLabel")
hatchTitle.Size = UDim2.new(1, -24, 0, 36)
hatchTitle.Position = UDim2.fromOffset(12, 16)
hatchTitle.BackgroundTransparency = 1
hatchTitle.Font = Enum.Font.GothamBold
hatchTitle.TextSize = 18
hatchTitle.TextColor3 = Color3.new(1, 1, 1)
hatchTitle.ZIndex = 31
hatchTitle.Parent = hatchModal

local hatchSub = Instance.new("TextLabel")
hatchSub.Size = UDim2.new(1, -24, 0, 82)
hatchSub.Position = UDim2.fromOffset(12, 56)
hatchSub.BackgroundTransparency = 1
hatchSub.Font = Enum.Font.GothamMedium
hatchSub.TextSize = 14
hatchSub.TextWrapped = true
hatchSub.TextColor3 = Color3.fromRGB(203, 213, 225)
hatchSub.ZIndex = 31
hatchSub.Parent = hatchModal

local hatchEquipBtn = Instance.new("TextButton")
hatchEquipBtn.Size = UDim2.new(0.30, 0, 0, 38)
hatchEquipBtn.Position = UDim2.new(0.03, 0, 1, -54)
hatchEquipBtn.BackgroundColor3 = Color3.fromRGB(34, 197, 94)
hatchEquipBtn.TextColor3 = Color3.new(1, 1, 1)
hatchEquipBtn.Font = Enum.Font.GothamBold
hatchEquipBtn.TextSize = 12
hatchEquipBtn.Text = "Equip Now"
hatchEquipBtn.ZIndex = 31
hatchEquipBtn.Parent = hatchModal
addCorner(hatchEquipBtn, 8)

local hatchAgainBtn = Instance.new("TextButton")
hatchAgainBtn.Size = UDim2.new(0.32, 0, 0, 38)
hatchAgainBtn.Position = UDim2.new(0.35, 0, 1, -54)
hatchAgainBtn.BackgroundColor3 = Color3.fromRGB(37, 99, 235)
hatchAgainBtn.TextColor3 = Color3.new(1, 1, 1)
hatchAgainBtn.Font = Enum.Font.GothamBold
hatchAgainBtn.TextSize = 12
hatchAgainBtn.Text = "Open Another"
hatchAgainBtn.ZIndex = 31
hatchAgainBtn.Parent = hatchModal
addCorner(hatchAgainBtn, 8)

local hatchCloseBtn = Instance.new("TextButton")
hatchCloseBtn.Size = UDim2.new(0.28, 0, 0, 38)
hatchCloseBtn.Position = UDim2.new(0.69, 0, 1, -54)
hatchCloseBtn.BackgroundColor3 = Color3.fromRGB(51, 65, 85)
hatchCloseBtn.TextColor3 = Color3.new(1, 1, 1)
hatchCloseBtn.Font = Enum.Font.GothamBold
hatchCloseBtn.TextSize = 12
hatchCloseBtn.Text = "Close"
hatchCloseBtn.ZIndex = 31
hatchCloseBtn.Parent = hatchModal
addCorner(hatchCloseBtn, 8)

local renderContent: () -> ()

local function clearChildrenKeepLayout(container: Instance)
	for _, child in ipairs(container:GetChildren()) do
		if not child:IsA("UIListLayout") and not child:IsA("UIGridLayout") then
			child:Destroy()
		end
	end
end

local function updateTopStats()
	local freeTxt = (currentState.freeCommonEggs or 0) > 0 and "  |  FREE Common Egg!" or ""
	statsLabel.Text = string.format(
		"Coins: %s  |  Speed: %s  |  Equipped: %d/%d  |  Luck: +%d%%%s",
		formatNumber(currentState.coins or 0),
		formatNumber(getPlayerSpeed()),
		getTotalEquipped(),
		GameConfig.MAX_EQUIPPED,
		getLuckBonus(),
		freeTxt
	)
end

local function openInspectModal(eggId: string)
	local egg = GameConfig.FindEgg(eggId)
	if not egg then
		return
	end
	inspectedEggId = eggId
	local isFree = (egg.id == "common" and (currentState.freeCommonEggs or 0) > 0)
	local luck = getLuckBonus()
	local chances = GameConfig.GetEffectiveChances(egg, luck)

	inspectTitle.Text = egg.name .. (isFree and " (FREE!)" or (" — " .. formatNumber(egg.price) .. " Coins"))
	inspectOpenBtn.Text = isFree and "Open Free Egg" or ("Open Egg (" .. formatNumber(egg.price) .. " Coins)")

	clearChildrenKeepLayout(inspectList)
	for i, animal in ipairs(egg.animals) do
		local row = Instance.new("Frame")
		row.Size = UDim2.new(1, 0, 0, 40)
		row.BackgroundColor3 = Color3.fromRGB(30, 41, 59)
		row.ZIndex = 22
		row.Parent = inspectList
		addCorner(row, 8)

		local boostTxt = ""
		if luck > 0 and chances[i] > animal.chance + 0.0001 then
			boostTxt = " (-> " .. formatPct(chances[i]) .. " w/ trail)"
		end

		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.new(1, -16, 1, 0)
		lbl.Position = UDim2.fromOffset(10, 0)
		lbl.BackgroundTransparency = 1
		lbl.TextXAlignment = Enum.TextXAlignment.Left
		lbl.Font = Enum.Font.GothamMedium
		lbl.TextSize = 13
		lbl.TextColor3 = Color3.fromRGB(241, 245, 249)
		lbl.Text = string.format(
			"%s %s  |  +%d SPD  |  %s%%%s",
			animal.emoji,
			animal.name,
			animal.speed,
			tostring(animal.chance),
			boostTxt
		)
		lbl.ZIndex = 23
		lbl.Parent = row
	end

	inspectModal.Visible = true
end

renderContent = function()
	updateTopStats()
	for id, btn in pairs(tabButtons) do
		btn.BackgroundColor3 = (id == activeTab) and Color3.fromRGB(37, 99, 235) or Color3.fromRGB(30, 41, 59)
	end

	clearChildrenKeepLayout(contentScroll)

	if activeTab == "race" then
		local playerSpeed = getPlayerSpeed()
		local chosenBoss = selectedBossId and GameConfig.FindBoss(selectedBossId) or nil

		-- Selected Boss Detail Card (appears after selecting a boss, with short info + "Race" button!)
		if chosenBoss then
			local detailCard = Instance.new("Frame")
			detailCard.Size = UDim2.new(1, 0, 0, 134)
			detailCard.BackgroundColor3 = Color3.fromRGB(30, 41, 59)
			detailCard.Parent = contentScroll
			addCorner(detailCard, 12)
			addStroke(detailCard, chosenBoss.accent, 2)

			local colorBar = Instance.new("Frame")
			colorBar.Size = UDim2.new(0, 8, 1, -16)
			colorBar.Position = UDim2.fromOffset(10, 8)
			colorBar.BackgroundColor3 = chosenBoss.color
			colorBar.Parent = detailCard
			addCorner(colorBar, 4)

			local headerLbl = Instance.new("TextLabel")
			headerLbl.Size = UDim2.new(1, -180, 0, 26)
			headerLbl.Position = UDim2.fromOffset(28, 10)
			headerLbl.BackgroundTransparency = 1
			headerLbl.TextXAlignment = Enum.TextXAlignment.Left
			headerLbl.Font = Enum.Font.GothamBold
			headerLbl.TextSize = 16
			headerLbl.TextColor3 = Color3.new(1, 1, 1)
			headerLbl.Text = string.format("%s — %s", chosenBoss.name, chosenBoss.title)
			headerLbl.Parent = detailCard

			local diffBadge = Instance.new("TextLabel")
			diffBadge.Size = UDim2.fromOffset(130, 24)
			diffBadge.Position = UDim2.new(1, -142, 0, 10)
			diffBadge.BackgroundColor3 = chosenBoss.color
			diffBadge.TextColor3 = Color3.new(1, 1, 1)
			diffBadge.Font = Enum.Font.GothamBold
			diffBadge.TextSize = 12
			diffBadge.Text = "Difficulty: " .. chosenBoss.difficulty
			diffBadge.Parent = detailCard
			addCorner(diffBadge, 6)

			local descLbl = Instance.new("TextLabel")
			descLbl.Size = UDim2.new(1, -40, 0, 22)
			descLbl.Position = UDim2.fromOffset(28, 38)
			descLbl.BackgroundTransparency = 1
			descLbl.TextXAlignment = Enum.TextXAlignment.Left
			descLbl.Font = Enum.Font.Gotham
			descLbl.TextSize = 12
			descLbl.TextColor3 = Color3.fromRGB(203, 213, 225)
			descLbl.Text = string.format("Ride: %s — %s", chosenBoss.vehicle, chosenBoss.description)
			descLbl.Parent = detailCard

			local ready = playerSpeed > chosenBoss.speed
			local statsInfo = Instance.new("TextLabel")
			statsInfo.Size = UDim2.new(1, -40, 0, 20)
			statsInfo.Position = UDim2.fromOffset(28, 62)
			statsInfo.BackgroundTransparency = 1
			statsInfo.TextXAlignment = Enum.TextXAlignment.Left
			statsInfo.Font = Enum.Font.GothamBold
			statsInfo.TextSize = 12
			statsInfo.TextColor3 = ready and Color3.fromRGB(74, 222, 128) or Color3.fromRGB(251, 191, 36)
			statsInfo.Text = string.format(
				"Boss Speed: %d SPD  |  Rec Speed: %d+  |  Win Reward: +%s Coins  |  Your Speed: %d",
				chosenBoss.speed,
				chosenBoss.recommendedSpeed,
				formatNumber(chosenBoss.reward),
				playerSpeed
			)
			statsInfo.Parent = detailCard

			-- Action buttons: Equip Best for Race + "Race" button
			local bestBtn = Instance.new("TextButton")
			bestBtn.Size = UDim2.new(0.45, 0, 0, 34)
			bestBtn.Position = UDim2.new(0, 28, 1, -44)
			bestBtn.BackgroundColor3 = Color3.fromRGB(51, 65, 85)
			bestBtn.TextColor3 = Color3.new(1, 1, 1)
			bestBtn.Font = Enum.Font.GothamBold
			bestBtn.TextSize = 12
			bestBtn.Text = "Equip Best for Race"
			bestBtn.Parent = detailCard
			addCorner(bestBtn, 8)
			bestBtn.MouseButton1Click:Connect(function()
				ActionRF:InvokeServer("EquipBest")
				statusLabel.Text = "Equipped your fastest companions for the race!"
			end)

			local raceBtn = Instance.new("TextButton")
			raceBtn.Size = UDim2.new(0.46, 0, 0, 34)
			raceBtn.Position = UDim2.new(0.51, 0, 1, -44)
			raceBtn.BackgroundColor3 = Color3.fromRGB(34, 197, 94)
			raceBtn.TextColor3 = Color3.new(1, 1, 1)
			raceBtn.Font = Enum.Font.GothamBold
			raceBtn.TextSize = 14
			raceBtn.Text = "Race"
			raceBtn.Parent = detailCard
			addCorner(raceBtn, 8)
			raceBtn.MouseButton1Click:Connect(function()
				statusLabel.Text = "Racing " .. chosenBoss.name .. " (" .. chosenBoss.title .. ") on the 3D track..."
				local res = ActionRF:InvokeServer("StartRace", chosenBoss.id)
				if res and res.ok then
					if res.won then
						statusLabel.Text = string.format(
							"Victory! You crossed the finish line ahead of %s (%s) and earned +%s Coins!",
							res.bossName,
							res.difficulty,
							formatNumber(res.reward)
						)
					else
						statusLabel.Text = string.format(
							"Lost to %s (%s). No penalty — hatch & equip faster companions!",
							res.bossName,
							res.difficulty
						)
					end
				elseif res and res.message then
					statusLabel.Text = res.message
				end
			end)
		else
			local promptBox = Instance.new("Frame")
			promptBox.Size = UDim2.new(1, 0, 0, 44)
			promptBox.BackgroundColor3 = Color3.fromRGB(30, 41, 59)
			promptBox.Parent = contentScroll
			addCorner(promptBox, 10)
			addStroke(promptBox, Color3.fromRGB(59, 130, 246), 1)

			local promptLbl = Instance.new("TextLabel")
			promptLbl.Size = UDim2.new(1, -24, 1, 0)
			promptLbl.Position = UDim2.fromOffset(12, 0)
			promptLbl.BackgroundTransparency = 1
			promptLbl.TextXAlignment = Enum.TextXAlignment.Left
			promptLbl.Font = Enum.Font.GothamBold
			promptLbl.TextSize = 13
			promptLbl.TextColor3 = Color3.fromRGB(147, 197, 253)
			promptLbl.Text = "Choose a boss below to see its speed & difficulty, then click Race!"
			promptLbl.Parent = promptBox
		end

		-- Boss Selector List (each shows short info: Name, Title, Difficulty, Speed, Reward)
		for _, boss in ipairs(GameConfig.BOSSES) do
			local isSelected = (boss.id == selectedBossId)
			local beaten = currentState.beatenBosses and currentState.beatenBosses[tostring(boss.id)]

			local card = Instance.new("TextButton")
			card.Size = UDim2.new(1, 0, 0, 48)
			card.BackgroundColor3 = isSelected and Color3.fromRGB(30, 58, 138) or Color3.fromRGB(30, 41, 59)
			card.Text = ""
			card.Parent = contentScroll
			addCorner(card, 10)
			if isSelected then
				addStroke(card, boss.accent, 2)
			end

			local swatch = Instance.new("Frame")
			swatch.Size = UDim2.fromOffset(10, 32)
			swatch.Position = UDim2.fromOffset(10, 8)
			swatch.BackgroundColor3 = boss.color
			swatch.Parent = card
			addCorner(swatch, 5)

			local leftLbl = Instance.new("TextLabel")
			leftLbl.Size = UDim2.new(0.54, 0, 1, 0)
			leftLbl.Position = UDim2.fromOffset(28, 0)
			leftLbl.BackgroundTransparency = 1
			leftLbl.TextXAlignment = Enum.TextXAlignment.Left
			leftLbl.Font = Enum.Font.GothamBold
			leftLbl.TextSize = 13
			leftLbl.TextColor3 = Color3.new(1, 1, 1)
			leftLbl.Text = string.format("%s: %s (%s)%s", boss.name, boss.title, boss.difficulty, beaten and " [Beaten]" or "")
			leftLbl.Parent = card

			local rightLbl = Instance.new("TextLabel")
			rightLbl.Size = UDim2.new(0.42, -16, 1, 0)
			rightLbl.Position = UDim2.new(0.58, 0, 0, 0)
			rightLbl.BackgroundTransparency = 1
			rightLbl.TextXAlignment = Enum.TextXAlignment.Right
			rightLbl.Font = Enum.Font.GothamMedium
			rightLbl.TextSize = 12
			rightLbl.TextColor3 = Color3.fromRGB(203, 213, 225)
			rightLbl.Text = string.format("Speed: %d  |  +%s Coins", boss.speed, formatNumber(boss.reward))
			rightLbl.Parent = card

			card.MouseButton1Click:Connect(function()
				selectedBossId = boss.id
				statusLabel.Text = string.format("Selected %s (%s) — Speed: %d SPD. Click Race when ready!", boss.name, boss.difficulty, boss.speed)
				renderContent()
			end)
		end

	elseif activeTab == "eggs" then
		for _, egg in ipairs(GameConfig.EGGS) do
			local isFree = (egg.id == "common" and (currentState.freeCommonEggs or 0) > 0)
			local row = Instance.new("Frame")
			row.Size = UDim2.new(1, 0, 0, 50)
			row.BackgroundColor3 = Color3.fromRGB(30, 41, 59)
			row.Parent = contentScroll
			addCorner(row, 10)

			local swatch = Instance.new("Frame")
			swatch.Size = UDim2.fromOffset(26, 32)
			swatch.Position = UDim2.fromOffset(12, 9)
			swatch.BackgroundColor3 = egg.color
			swatch.Parent = row
			addCorner(swatch, 13)
			addStroke(swatch, egg.accent, 1)

			local lbl = Instance.new("TextLabel")
			lbl.Size = UDim2.new(1, -210, 1, 0)
			lbl.Position = UDim2.fromOffset(48, 0)
			lbl.BackgroundTransparency = 1
			lbl.TextXAlignment = Enum.TextXAlignment.Left
			lbl.Font = Enum.Font.GothamBold
			lbl.TextSize = 14
			lbl.TextColor3 = Color3.new(1, 1, 1)
			lbl.Text = egg.name .. (isFree and " — FREE x1" or (" — " .. formatNumber(egg.price) .. " Coins"))
			lbl.Parent = row

			local viewBtn = Instance.new("TextButton")
			viewBtn.Size = UDim2.fromOffset(148, 34)
			viewBtn.Position = UDim2.new(1, -158, 0.5, -17)
			viewBtn.BackgroundColor3 = Color3.fromRGB(37, 99, 235)
			viewBtn.TextColor3 = Color3.new(1, 1, 1)
			viewBtn.Font = Enum.Font.GothamBold
			viewBtn.TextSize = 12
			viewBtn.Text = "View Animals & Open"
			viewBtn.Parent = row
			addCorner(viewBtn, 8)
			viewBtn.MouseButton1Click:Connect(function()
				openInspectModal(egg.id)
			end)
		end

	elseif activeTab == "trails" then
		if currentState.equippedTrailId then
			local uneqBtn = Instance.new("TextButton")
			uneqBtn.Size = UDim2.new(1, 0, 0, 34)
			uneqBtn.BackgroundColor3 = Color3.fromRGB(51, 65, 85)
			uneqBtn.TextColor3 = Color3.new(1, 1, 1)
			uneqBtn.Font = Enum.Font.GothamBold
			uneqBtn.TextSize = 12
			uneqBtn.Text = "Unequip Current Trail"
			uneqBtn.Parent = contentScroll
			addCorner(uneqBtn, 8)
			uneqBtn.MouseButton1Click:Connect(function()
				ActionRF:InvokeServer("EquipTrail", "")
			end)
		end

		for _, trail in ipairs(GameConfig.TRAILS) do
			local owned = hasTrail(trail.id)
			local equipped = (currentState.equippedTrailId == trail.id)

			local row = Instance.new("Frame")
			row.Size = UDim2.new(1, 0, 0, 50)
			row.BackgroundColor3 = Color3.fromRGB(30, 41, 59)
			row.Parent = contentScroll
			addCorner(row, 10)

			local swatch = Instance.new("Frame")
			swatch.Size = UDim2.fromOffset(48, 18)
			swatch.Position = UDim2.fromOffset(12, 16)
			swatch.BackgroundColor3 = Color3.new(1, 1, 1)
			swatch.Parent = row
			addCorner(swatch, 9)
			local grad = Instance.new("UIGradient")
			grad.Color = trail.colorSequence
			grad.Parent = swatch

			local lbl = Instance.new("TextLabel")
			lbl.Size = UDim2.new(1, -222, 1, 0)
			lbl.Position = UDim2.fromOffset(68, 0)
			lbl.BackgroundTransparency = 1
			lbl.TextXAlignment = Enum.TextXAlignment.Left
			lbl.Font = Enum.Font.GothamMedium
			lbl.TextSize = 13
			lbl.TextColor3 = Color3.new(1, 1, 1)
			lbl.Text = string.format("[%s] %s  |  +%d%% Rare Luck", trail.rarity, trail.name, trail.luckBonus)
			lbl.Parent = row

			local btn = Instance.new("TextButton")
			btn.Size = UDim2.fromOffset(136, 32)
			btn.Position = UDim2.new(1, -146, 0.5, -16)
			btn.Font = Enum.Font.GothamBold
			btn.TextSize = 12
			btn.TextColor3 = Color3.new(1, 1, 1)
			btn.Parent = row
			addCorner(btn, 8)

			if equipped then
				btn.BackgroundColor3 = Color3.fromRGB(22, 163, 74)
				btn.Text = "Equipped"
			elseif owned then
				btn.BackgroundColor3 = Color3.fromRGB(37, 99, 235)
				btn.Text = "Equip"
				btn.MouseButton1Click:Connect(function()
					ActionRF:InvokeServer("EquipTrail", trail.id)
				end)
			else
				btn.BackgroundColor3 = Color3.fromRGB(51, 65, 85)
				btn.Text = "Buy (" .. formatNumber(trail.price) .. ")"
				btn.MouseButton1Click:Connect(function()
					local res = ActionRF:InvokeServer("BuyTrail", trail.id)
					if res and not res.ok and res.message then
						statusLabel.Text = res.message
					end
				end)
			end
		end

	elseif activeTab == "inventory" then
		local topRow = Instance.new("Frame")
		topRow.Size = UDim2.new(1, 0, 0, 36)
		topRow.BackgroundTransparency = 1
		topRow.Parent = contentScroll

		local bestBtn = Instance.new("TextButton")
		bestBtn.Size = UDim2.new(0.48, 0, 1, 0)
		bestBtn.BackgroundColor3 = Color3.fromRGB(37, 99, 235)
		bestBtn.TextColor3 = Color3.new(1, 1, 1)
		bestBtn.Font = Enum.Font.GothamBold
		bestBtn.TextSize = 12
		bestBtn.Text = "Equip Best for Race"
		bestBtn.Parent = topRow
		addCorner(bestBtn, 8)
		bestBtn.MouseButton1Click:Connect(function()
			ActionRF:InvokeServer("EquipBest")
		end)

		local clearBtn = Instance.new("TextButton")
		clearBtn.Size = UDim2.new(0.48, 0, 1, 0)
		clearBtn.Position = UDim2.new(0.52, 0, 0, 0)
		clearBtn.BackgroundColor3 = Color3.fromRGB(51, 65, 85)
		clearBtn.TextColor3 = Color3.new(1, 1, 1)
		clearBtn.Font = Enum.Font.GothamBold
		clearBtn.TextSize = 12
		clearBtn.Text = "Unequip All"
		clearBtn.Parent = topRow
		addCorner(clearBtn, 8)
		clearBtn.MouseButton1Click:Connect(function()
			ActionRF:InvokeServer("UnequipAll")
		end)

		local ownedList = {}
		for key, count in pairs(currentState.inventory or {}) do
			local meta = GameConfig.ANIMAL_MAP[key]
			if meta and count > 0 then
				table.insert(ownedList, {
					meta = meta,
					owned = count,
					eq = (currentState.equipped and currentState.equipped[key]) or 0,
				})
			end
		end
		table.sort(ownedList, function(a, b)
			return a.meta.speed > b.meta.speed
		end)

		if #ownedList == 0 then
			local empty = Instance.new("TextLabel")
			empty.Size = UDim2.new(1, 0, 0, 40)
			empty.BackgroundTransparency = 1
			empty.Font = Enum.Font.GothamMedium
			empty.TextSize = 13
			empty.TextColor3 = Color3.fromRGB(148, 163, 184)
			empty.Text = "No companions yet. Open your Free Common Egg!"
			empty.Parent = contentScroll
		else
			for _, item in ipairs(ownedList) do
				local row = Instance.new("Frame")
				row.Size = UDim2.new(1, 0, 0, 48)
				row.BackgroundColor3 = Color3.fromRGB(30, 41, 59)
				row.Parent = contentScroll
				addCorner(row, 10)

				local lbl = Instance.new("TextLabel")
				lbl.Size = UDim2.new(1, -210, 1, 0)
				lbl.Position = UDim2.fromOffset(12, 0)
				lbl.BackgroundTransparency = 1
				lbl.TextXAlignment = Enum.TextXAlignment.Left
				lbl.Font = Enum.Font.GothamMedium
				lbl.TextSize = 13
				lbl.TextColor3 = Color3.new(1, 1, 1)
				lbl.Text = string.format(
					"%s %s (+%d SPD, %s%%)  |  Eq %d/%d",
					item.meta.emoji,
					item.meta.name,
					item.meta.speed,
					tostring(item.meta.chance),
					item.eq,
					item.owned
				)
				lbl.Parent = row

				local delBtn = Instance.new("TextButton")
				delBtn.Size = UDim2.fromOffset(58, 30)
				delBtn.Position = UDim2.new(1, -196, 0.5, -15)
				delBtn.BackgroundColor3 = Color3.fromRGB(185, 28, 28)
				delBtn.TextColor3 = Color3.new(1, 1, 1)
				delBtn.Font = Enum.Font.GothamBold
				delBtn.TextSize = 11
				delBtn.Text = "Delete"
				delBtn.Parent = row
				addCorner(delBtn, 7)
				delBtn.MouseButton1Click:Connect(function()
					ActionRF:InvokeServer("DeleteCompanion", item.meta.key)
				end)

				local minusBtn = Instance.new("TextButton")
				minusBtn.Size = UDim2.fromOffset(36, 30)
				minusBtn.Position = UDim2.new(1, -132, 0.5, -15)
				minusBtn.BackgroundColor3 = Color3.fromRGB(51, 65, 85)
				minusBtn.TextColor3 = Color3.new(1, 1, 1)
				minusBtn.Font = Enum.Font.GothamBold
				minusBtn.TextSize = 14
				minusBtn.Text = "-"
				minusBtn.Parent = row
				addCorner(minusBtn, 7)
				minusBtn.MouseButton1Click:Connect(function()
					ActionRF:InvokeServer("UnequipCompanion", item.meta.key)
				end)

				local eqBtn = Instance.new("TextButton")
				eqBtn.Size = UDim2.fromOffset(80, 30)
				eqBtn.Position = UDim2.new(1, -90, 0.5, -15)
				eqBtn.BackgroundColor3 = Color3.fromRGB(37, 99, 235)
				eqBtn.TextColor3 = Color3.new(1, 1, 1)
				eqBtn.Font = Enum.Font.GothamBold
				eqBtn.TextSize = 12
				eqBtn.Text = "+ Equip"
				eqBtn.Parent = row
				addCorner(eqBtn, 7)
				eqBtn.MouseButton1Click:Connect(function()
					ActionRF:InvokeServer("EquipCompanion", item.meta.key)
				end)
			end
		end
	end
end

-- Create Tab Buttons
for _, def in ipairs(tabDefs) do
	local btn = Instance.new("TextButton")
	btn.Size = UDim2.new(0, 152, 1, 0)
	btn.BackgroundColor3 = Color3.fromRGB(30, 41, 59)
	btn.TextColor3 = Color3.new(1, 1, 1)
	btn.Font = Enum.Font.GothamBold
	btn.TextSize = 13
	btn.Text = def.label
	btn.Parent = tabBar
	addCorner(btn, 8)
	tabButtons[def.id] = btn
	btn.MouseButton1Click:Connect(function()
		activeTab = def.id
		renderContent()
	end)
end

toggleBtn.MouseButton1Click:Connect(function()
	panelOpen = not panelOpen
	mainFrame.Visible = panelOpen
	toggleBtn.Text = panelOpen and "Hide Menu" or "Show Menu"
end)

inspectClose.MouseButton1Click:Connect(function()
	inspectModal.Visible = false
	inspectedEggId = nil
end)

inspectOpenBtn.MouseButton1Click:Connect(function()
	if not inspectedEggId then
		return
	end
	local res = ActionRF:InvokeServer("OpenEgg", inspectedEggId)
	if res and res.ok then
		inspectModal.Visible = false
		lastHatchedKey = res.key
		lastOpenedEggId = res.eggId
		hatchTitle.Text = res.animal.emoji .. " " .. res.animal.name .. (res.isNew and " (NEW!)" or "")
		hatchSub.Text = string.format(
			"From %s\nDrop Rate: %s%%\nRunning Speed Bonus: +%d SPD",
			res.eggName,
			tostring(res.animal.chance),
			res.animal.speed
		)
		hatchModal.Visible = true
	elseif res and res.message then
		statusLabel.Text = res.message
	end
end)

hatchEquipBtn.MouseButton1Click:Connect(function()
	if lastHatchedKey then
		ActionRF:InvokeServer("EquipCompanion", lastHatchedKey)
	end
	hatchModal.Visible = false
end)

hatchAgainBtn.MouseButton1Click:Connect(function()
	hatchModal.Visible = false
	if lastOpenedEggId then
		openInspectModal(lastOpenedEggId)
	end
end)

hatchCloseBtn.MouseButton1Click:Connect(function()
	hatchModal.Visible = false
end)

-- Remote Listeners
StateSyncRE.OnClientEvent:Connect(function(newState)
	currentState = newState
	renderContent()
end)

InspectEggPromptRE.OnClientEvent:Connect(function(eggId: string)
	openInspectModal(eggId)
end)

SelectBossPromptRE.OnClientEvent:Connect(function(bossId: number)
	local boss = GameConfig.FindBoss(bossId)
	if not boss then
		return
	end
	selectedBossId = bossId
	activeTab = "race"
	panelOpen = true
	mainFrame.Visible = true
	toggleBtn.Text = "Hide Menu"
	statusLabel.Text = string.format("%s (%s) — %s | Speed: %d SPD. Click Race to challenge!", boss.name, boss.title, boss.difficulty, boss.speed)
	renderContent()
end)

OpenTabRE.OnClientEvent:Connect(function(tabId: string)
	activeTab = tabId
	panelOpen = true
	mainFrame.Visible = true
	toggleBtn.Text = "Hide Menu"
	if tabId == "trails" then
		statusLabel.Text = "Trader Sam: Welcome to the Trail Shop! Equip a trail to boost your rare egg luck!"
	end
	renderContent()
end)

RaceStateRE.OnClientEvent:Connect(function(info)
	if info and info.racing then
		mainFrame.Visible = false
		inspectModal.Visible = false
		hatchModal.Visible = false
		raceBanner.Text = string.format(
			"RACING %s (%s — %s) — SPRINT TO FINISH!",
			tostring(info.bossName),
			tostring(info.bossTitle or ""),
			tostring(info.difficulty)
		)
		raceBanner.Visible = true
	else
		raceBanner.Visible = false
		mainFrame.Visible = panelOpen
	end
end)

-- Initial State Fetch
local initRes = ActionRF:InvokeServer("GetState")
if initRes and initRes.ok and initRes.state then
	currentState = initRes.state
end
renderContent()
