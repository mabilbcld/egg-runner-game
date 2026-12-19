--!strict
-- Client UI & controller-ready interaction script for Egg Runner (Roblox)
-- Visual-first, minimal-text UI with suggestive icons:
--  * Egg Inspection Modal: 3x2 picture grid showing ONLY each animal's picture & drop % (no speed shown)
--  * Automatic Nearby Boss Card with vehicle icon, difficulty, speed & Controller [X] / [Y] actions
--  * Full Gamepad / Controller support: ButtonX (Race), ButtonY (Equip Best), ButtonA (Confirm),
--    ButtonB (Close), L1/R1 (Switch tabs)

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")
local Workspace = game:GetService("Workspace")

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
local nearbyBossId: number? = nil
local isCurrentlyRacing = false
local activeTab = "race"
local inspectedEggId: string? = nil
local lastHatchedKey: string? = nil
local lastOpenedEggId: string? = nil
local panelOpen = false

local tabOrder = { "race", "eggs", "trails", "inventory" }

local function formatNumber(n: number): string
	if n >= 1000000 then
		return string.format("%.2fM", n / 1000000)
	elseif n >= 10000 then
		return string.format("%.1fK", n / 1000)
	elseif n >= 1000 and n % 1000 == 0 then
		return tostring(math.floor(n / 1000)) .. "K"
	end
	return tostring(math.floor(n))
end

local function formatPct(val: number): string
	if val >= 1 then
		return string.format("%.1f%%", val)
	elseif val >= 0.1 then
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

local bwGradientSeq = ColorSequence.new({
	ColorSequenceKeypoint.new(0.0, Color3.fromRGB(17, 17, 20)),
	ColorSequenceKeypoint.new(0.24, Color3.fromRGB(17, 17, 20)),
	ColorSequenceKeypoint.new(0.26, Color3.fromRGB(248, 250, 252)),
	ColorSequenceKeypoint.new(0.50, Color3.fromRGB(248, 250, 252)),
	ColorSequenceKeypoint.new(0.52, Color3.fromRGB(17, 17, 20)),
	ColorSequenceKeypoint.new(0.76, Color3.fromRGB(17, 17, 20)),
	ColorSequenceKeypoint.new(0.78, Color3.fromRGB(248, 250, 252)),
	ColorSequenceKeypoint.new(1.0, Color3.fromRGB(248, 250, 252)),
})

local function applySwatchColor(inst: GuiObject, color: Color3, isBlackAndWhite: boolean?)
	local existing = inst:FindFirstChild("BWGradient")
	if existing then
		existing:Destroy()
	end
	if isBlackAndWhite then
		inst.BackgroundColor3 = Color3.new(1, 1, 1)
		local g = Instance.new("UIGradient")
		g.Name = "BWGradient"
		g.Color = bwGradientSeq
		g.Rotation = 45
		g.Parent = inst
	else
		inst.BackgroundColor3 = color
	end
end

-- Build ScreenGui
local screenGui = Instance.new("ScreenGui")
screenGui.Name = "EggRunnerUI"
screenGui.ResetOnSpawn = false
screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
screenGui.Parent = playerGui

-- Compact Icon-First Top HUD Bar
local topBar = Instance.new("Frame")
topBar.Size = UDim2.new(0, 560, 0, 48)
topBar.Position = UDim2.new(0.5, -280, 0, 12)
topBar.BackgroundColor3 = Color3.fromRGB(15, 23, 42)
topBar.Parent = screenGui
addCorner(topBar, 12)
addStroke(topBar, Color3.fromRGB(51, 65, 85), 1)

local statsLabel = Instance.new("TextLabel")
statsLabel.Size = UDim2.new(1, -110, 1, 0)
statsLabel.Position = UDim2.fromOffset(14, 0)
statsLabel.BackgroundTransparency = 1
statsLabel.TextXAlignment = Enum.TextXAlignment.Left
statsLabel.Font = Enum.Font.GothamBold
statsLabel.TextSize = 15
statsLabel.TextColor3 = Color3.fromRGB(248, 250, 252)
statsLabel.Text = "🪙 0   ⚡ 15   🐾 0/9   🍀 +0%"
statsLabel.Parent = topBar

local toggleBtn = Instance.new("TextButton")
toggleBtn.Size = UDim2.new(0, 88, 0, 32)
toggleBtn.Position = UDim2.new(1, -98, 0.5, -16)
toggleBtn.BackgroundColor3 = Color3.fromRGB(37, 99, 235)
toggleBtn.TextColor3 = Color3.new(1, 1, 1)
toggleBtn.Font = Enum.Font.GothamBold
toggleBtn.TextSize = 14
toggleBtn.Text = "☰ Menu"
toggleBtn.Parent = topBar
addCorner(toggleBtn, 8)

-- Compact Race / Result Toast Banner
local raceBanner = Instance.new("TextLabel")
raceBanner.Size = UDim2.new(0, 420, 0, 40)
raceBanner.Position = UDim2.new(0.5, -210, 0, 68)
raceBanner.BackgroundColor3 = Color3.fromRGB(15, 23, 42)
raceBanner.TextColor3 = Color3.fromRGB(250, 204, 21)
raceBanner.Font = Enum.Font.GothamBold
raceBanner.TextSize = 16
raceBanner.Visible = false
raceBanner.Parent = screenGui
addCorner(raceBanner, 10)
local raceBannerStroke = Instance.new("UIStroke")
raceBannerStroke.Color = Color3.fromRGB(250, 204, 21)
raceBannerStroke.Thickness = 1.5
raceBannerStroke.Parent = raceBanner

-- Proximity Nearby Boss Card (visual icon-first card when standing near a Boss!)
local nearbyCard = Instance.new("Frame")
nearbyCard.Size = UDim2.new(0, 440, 0, 114)
nearbyCard.Position = UDim2.new(0.5, -220, 1, -132)
nearbyCard.BackgroundColor3 = Color3.fromRGB(15, 23, 42)
nearbyCard.Visible = false
nearbyCard.ZIndex = 12
nearbyCard.Parent = screenGui
addCorner(nearbyCard, 14)
local nearbyStroke = Instance.new("UIStroke")
nearbyStroke.Color = Color3.fromRGB(34, 197, 94)
nearbyStroke.Thickness = 2
nearbyStroke.Parent = nearbyCard

local nearbyIconBox = Instance.new("TextLabel")
nearbyIconBox.Size = UDim2.fromOffset(56, 56)
nearbyIconBox.Position = UDim2.fromOffset(12, 10)
nearbyIconBox.BackgroundColor3 = Color3.fromRGB(30, 41, 59)
nearbyIconBox.Font = Enum.Font.GothamBold
nearbyIconBox.TextSize = 32
nearbyIconBox.TextColor3 = Color3.new(1, 1, 1)
nearbyIconBox.ZIndex = 13
nearbyIconBox.Parent = nearbyCard
addCorner(nearbyIconBox, 12)

local nearbyTitle = Instance.new("TextLabel")
nearbyTitle.Size = UDim2.new(1, -190, 0, 26)
nearbyTitle.Position = UDim2.fromOffset(78, 12)
nearbyTitle.BackgroundTransparency = 1
nearbyTitle.TextXAlignment = Enum.TextXAlignment.Left
nearbyTitle.Font = Enum.Font.GothamBold
nearbyTitle.TextSize = 16
nearbyTitle.TextColor3 = Color3.new(1, 1, 1)
nearbyTitle.ZIndex = 13
nearbyTitle.Parent = nearbyCard

local nearbyDiffBadge = Instance.new("TextLabel")
nearbyDiffBadge.Size = UDim2.fromOffset(102, 24)
nearbyDiffBadge.Position = UDim2.new(1, -114, 0, 12)
nearbyDiffBadge.BackgroundColor3 = Color3.fromRGB(51, 65, 85)
nearbyDiffBadge.TextColor3 = Color3.new(1, 1, 1)
nearbyDiffBadge.Font = Enum.Font.GothamBold
nearbyDiffBadge.TextSize = 12
nearbyDiffBadge.ZIndex = 13
nearbyDiffBadge.Parent = nearbyCard
addCorner(nearbyDiffBadge, 6)

local nearbyInfo = Instance.new("TextLabel")
nearbyInfo.Size = UDim2.new(1, -92, 0, 24)
nearbyInfo.Position = UDim2.fromOffset(78, 40)
nearbyInfo.BackgroundTransparency = 1
nearbyInfo.TextXAlignment = Enum.TextXAlignment.Left
nearbyInfo.Font = Enum.Font.GothamBold
nearbyInfo.TextSize = 14
nearbyInfo.TextColor3 = Color3.fromRGB(203, 213, 225)
nearbyInfo.ZIndex = 13
nearbyInfo.Parent = nearbyCard

local nearbyBestBtn = Instance.new("TextButton")
nearbyBestBtn.Size = UDim2.new(0.44, 0, 0, 34)
nearbyBestBtn.Position = UDim2.new(0, 12, 1, -42)
nearbyBestBtn.BackgroundColor3 = Color3.fromRGB(51, 65, 85)
nearbyBestBtn.TextColor3 = Color3.new(1, 1, 1)
nearbyBestBtn.Font = Enum.Font.GothamBold
nearbyBestBtn.TextSize = 13
nearbyBestBtn.Text = "⚡ Best [Y]"
nearbyBestBtn.ZIndex = 13
nearbyBestBtn.Parent = nearbyCard
addCorner(nearbyBestBtn, 8)

local nearbyRaceBtn = Instance.new("TextButton")
nearbyRaceBtn.Size = UDim2.new(0.49, 0, 0, 34)
nearbyRaceBtn.Position = UDim2.new(0.48, 0, 1, -42)
nearbyRaceBtn.BackgroundColor3 = Color3.fromRGB(34, 197, 94)
nearbyRaceBtn.TextColor3 = Color3.new(1, 1, 1)
nearbyRaceBtn.Font = Enum.Font.GothamBold
nearbyRaceBtn.TextSize = 14
nearbyRaceBtn.Text = "🏁 Race [X/E]"
nearbyRaceBtn.ZIndex = 13
nearbyRaceBtn.Parent = nearbyCard
addCorner(nearbyRaceBtn, 8)

-- Main Menu Frame
local mainFrame = Instance.new("Frame")
mainFrame.Size = UDim2.new(0, 560, 0, 440)
mainFrame.Position = UDim2.new(0.5, -280, 0, 68)
mainFrame.BackgroundColor3 = Color3.fromRGB(15, 23, 42)
mainFrame.Visible = false
mainFrame.Parent = screenGui
addCorner(mainFrame, 14)
addStroke(mainFrame, Color3.fromRGB(51, 65, 85), 1)

-- Icon-First Tab Bar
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
	{ id = "race",      label = "🏁 Race" },
	{ id = "eggs",      label = "🥚 Eggs" },
	{ id = "trails",    label = "✨ Trails" },
	{ id = "inventory", label = "🐾 Squad" },
}

-- Scrolling Content Area
local contentScroll = Instance.new("ScrollingFrame")
contentScroll.Size = UDim2.new(1, -24, 1, -68)
contentScroll.Position = UDim2.fromOffset(12, 58)
contentScroll.BackgroundTransparency = 1
contentScroll.BorderSizePixel = 0
contentScroll.ScrollBarThickness = 6
contentScroll.CanvasSize = UDim2.fromOffset(0, 0)
contentScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
contentScroll.Parent = mainFrame

local contentLayout = Instance.new("UIListLayout")
contentLayout.Padding = UDim.new(0, 8)
contentLayout.Parent = contentScroll

-- Egg Inspection Modal (3x2 Picture Grid: Animal Picture + Drop % ONLY — NO speed shown!)
local inspectModal = Instance.new("Frame")
inspectModal.Size = UDim2.new(0, 420, 0, 372)
inspectModal.Position = UDim2.new(0.5, -210, 0.5, -186)
inspectModal.BackgroundColor3 = Color3.fromRGB(15, 23, 42)
inspectModal.Visible = false
inspectModal.ZIndex = 20
inspectModal.Parent = screenGui
addCorner(inspectModal, 16)
local inspectStroke = Instance.new("UIStroke")
inspectStroke.Color = Color3.fromRGB(96, 165, 250)
inspectStroke.Thickness = 2
inspectStroke.Parent = inspectModal

local inspectEggBadge = Instance.new("Frame")
inspectEggBadge.Size = UDim2.fromOffset(28, 34)
inspectEggBadge.Position = UDim2.fromOffset(16, 13)
inspectEggBadge.BackgroundColor3 = Color3.new(1, 1, 1)
inspectEggBadge.ZIndex = 21
inspectEggBadge.Parent = inspectModal
addCorner(inspectEggBadge, 14)

local inspectTitle = Instance.new("TextLabel")
inspectTitle.Size = UDim2.new(1, -104, 0, 36)
inspectTitle.Position = UDim2.fromOffset(54, 12)
inspectTitle.BackgroundTransparency = 1
inspectTitle.TextXAlignment = Enum.TextXAlignment.Left
inspectTitle.Font = Enum.Font.GothamBold
inspectTitle.TextSize = 17
inspectTitle.TextColor3 = Color3.new(1, 1, 1)
inspectTitle.ZIndex = 21
inspectTitle.Parent = inspectModal

local inspectClose = Instance.new("TextButton")
inspectClose.Size = UDim2.fromOffset(32, 32)
inspectClose.Position = UDim2.new(1, -44, 0, 14)
inspectClose.BackgroundColor3 = Color3.fromRGB(30, 41, 59)
inspectClose.TextColor3 = Color3.new(1, 1, 1)
inspectClose.Font = Enum.Font.GothamBold
inspectClose.TextSize = 14
inspectClose.Text = "✕"
inspectClose.ZIndex = 21
inspectClose.Parent = inspectModal
addCorner(inspectClose, 8)

-- 3x2 Picture Grid for the 6 animals inside the egg
local inspectGrid = Instance.new("Frame")
inspectGrid.Size = UDim2.new(1, -32, 0, 236)
inspectGrid.Position = UDim2.fromOffset(16, 60)
inspectGrid.BackgroundTransparency = 1
inspectGrid.ZIndex = 21
inspectGrid.Parent = inspectModal

local inspectGridLayout = Instance.new("UIGridLayout")
inspectGridLayout.CellSize = UDim2.fromOffset(122, 112)
inspectGridLayout.CellPadding = UDim2.fromOffset(11, 11)
inspectGridLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
inspectGridLayout.VerticalAlignment = Enum.VerticalAlignment.Center
inspectGridLayout.SortOrder = Enum.SortOrder.LayoutOrder
inspectGridLayout.Parent = inspectGrid

local inspectOpenBtn = Instance.new("TextButton")
inspectOpenBtn.Size = UDim2.new(1, -32, 0, 46)
inspectOpenBtn.Position = UDim2.new(0, 16, 1, -60)
inspectOpenBtn.BackgroundColor3 = Color3.fromRGB(37, 99, 235)
inspectOpenBtn.TextColor3 = Color3.new(1, 1, 1)
inspectOpenBtn.Font = Enum.Font.GothamBold
inspectOpenBtn.TextSize = 16
inspectOpenBtn.Text = "🥚 Open"
inspectOpenBtn.ZIndex = 21
inspectOpenBtn.Parent = inspectModal
addCorner(inspectOpenBtn, 10)

-- Compact Visual Hatch Result Modal
local hatchModal = Instance.new("Frame")
hatchModal.Size = UDim2.new(0, 340, 0, 236)
hatchModal.Position = UDim2.new(0.5, -170, 0.5, -118)
hatchModal.BackgroundColor3 = Color3.fromRGB(15, 23, 42)
hatchModal.Visible = false
hatchModal.ZIndex = 30
hatchModal.Parent = screenGui
addCorner(hatchModal, 16)
addStroke(hatchModal, Color3.fromRGB(34, 197, 94), 2)

local hatchEmoji = Instance.new("TextLabel")
hatchEmoji.Size = UDim2.new(1, 0, 0, 72)
hatchEmoji.Position = UDim2.fromOffset(0, 14)
hatchEmoji.BackgroundTransparency = 1
hatchEmoji.Font = Enum.Font.GothamBold
hatchEmoji.TextSize = 56
hatchEmoji.TextColor3 = Color3.new(1, 1, 1)
hatchEmoji.ZIndex = 31
hatchEmoji.Parent = hatchModal

local hatchTitle = Instance.new("TextLabel")
hatchTitle.Size = UDim2.new(1, -24, 0, 28)
hatchTitle.Position = UDim2.fromOffset(12, 92)
hatchTitle.BackgroundTransparency = 1
hatchTitle.Font = Enum.Font.GothamBold
hatchTitle.TextSize = 18
hatchTitle.TextColor3 = Color3.new(1, 1, 1)
hatchTitle.ZIndex = 31
hatchTitle.Parent = hatchModal

local hatchSub = Instance.new("TextLabel")
hatchSub.Size = UDim2.new(1, -24, 0, 28)
hatchSub.Position = UDim2.fromOffset(12, 124)
hatchSub.BackgroundTransparency = 1
hatchSub.Font = Enum.Font.GothamBold
hatchSub.TextSize = 15
hatchSub.TextColor3 = Color3.fromRGB(74, 222, 128)
hatchSub.ZIndex = 31
hatchSub.Parent = hatchModal

local hatchEquipBtn = Instance.new("TextButton")
hatchEquipBtn.Size = UDim2.new(0.30, 0, 0, 38)
hatchEquipBtn.Position = UDim2.new(0.04, 0, 1, -52)
hatchEquipBtn.BackgroundColor3 = Color3.fromRGB(34, 197, 94)
hatchEquipBtn.TextColor3 = Color3.new(1, 1, 1)
hatchEquipBtn.Font = Enum.Font.GothamBold
hatchEquipBtn.TextSize = 13
hatchEquipBtn.Text = "➕ Equip"
hatchEquipBtn.ZIndex = 31
hatchEquipBtn.Parent = hatchModal
addCorner(hatchEquipBtn, 8)

local hatchAgainBtn = Instance.new("TextButton")
hatchAgainBtn.Size = UDim2.new(0.32, 0, 0, 38)
hatchAgainBtn.Position = UDim2.new(0.36, 0, 1, -52)
hatchAgainBtn.BackgroundColor3 = Color3.fromRGB(37, 99, 235)
hatchAgainBtn.TextColor3 = Color3.new(1, 1, 1)
hatchAgainBtn.Font = Enum.Font.GothamBold
hatchAgainBtn.TextSize = 13
hatchAgainBtn.Text = "🥚 Again"
hatchAgainBtn.ZIndex = 31
hatchAgainBtn.Parent = hatchModal
addCorner(hatchAgainBtn, 8)

local hatchCloseBtn = Instance.new("TextButton")
hatchCloseBtn.Size = UDim2.new(0.24, 0, 0, 38)
hatchCloseBtn.Position = UDim2.new(0.71, 0, 1, -52)
hatchCloseBtn.BackgroundColor3 = Color3.fromRGB(51, 65, 85)
hatchCloseBtn.TextColor3 = Color3.new(1, 1, 1)
hatchCloseBtn.Font = Enum.Font.GothamBold
hatchCloseBtn.TextSize = 14
hatchCloseBtn.Text = "✕"
hatchCloseBtn.ZIndex = 31
hatchCloseBtn.Parent = hatchModal
addCorner(hatchCloseBtn, 8)

local renderContent: () -> ()
local toastSeq = 0

local function showResultToast(msg: string, color: Color3)
	toastSeq += 1
	local mySeq = toastSeq
	raceBanner.Text = msg
	raceBanner.TextColor3 = color
	raceBannerStroke.Color = color
	raceBanner.Visible = true
	task.delay(3.8, function()
		if toastSeq == mySeq and not isCurrentlyRacing then
			raceBanner.Visible = false
		end
	end)
end

local function clearChildrenKeepLayout(container: Instance)
	for _, child in ipairs(container:GetChildren()) do
		if not child:IsA("UIListLayout") and not child:IsA("UIGridLayout") then
			child:Destroy()
		end
	end
end

local function updateTopStats()
	local freeTxt = (currentState.freeCommonEggs or 0) > 0 and "   🎁 🥚" or ""
	statsLabel.Text = string.format(
		"🪙 %s   ⚡ %s   🐾 %d/%d   🍀 +%d%%%s",
		formatNumber(currentState.coins or 0),
		formatNumber(getPlayerSpeed()),
		getTotalEquipped(),
		GameConfig.MAX_EQUIPPED,
		getLuckBonus(),
		freeTxt
	)
end

local function updateNearbyCard()
	if isCurrentlyRacing or mainFrame.Visible or inspectModal.Visible or hatchModal.Visible or not nearbyBossId then
		nearbyCard.Visible = false
		return
	end
	local boss = GameConfig.FindBoss(nearbyBossId)
	if not boss then
		nearbyCard.Visible = false
		return
	end
	local playerSpeed = getPlayerSpeed()
	local ready = playerSpeed >= boss.recommendedSpeed

	nearbyStroke.Color = boss.isBlackAndWhite and Color3.fromRGB(248, 250, 252) or boss.platformColor
	nearbyIconBox.Text = boss.icon or "🏁"
	applySwatchColor(nearbyIconBox, boss.platformColor, boss.isBlackAndWhite)
	nearbyTitle.Text = boss.title
	nearbyDiffBadge.Text = boss.difficulty
	nearbyDiffBadge.BackgroundColor3 = boss.platformColor
	nearbyDiffBadge.TextColor3 = (boss.id == 1 or boss.id == 5) and Color3.fromRGB(15, 23, 42) or Color3.new(1, 1, 1)

	nearbyInfo.TextColor3 = ready and Color3.fromRGB(74, 222, 128) or Color3.fromRGB(251, 191, 36)
	nearbyInfo.Text = string.format("⚡ %d   🎯 Rec %d+   🪙 +%s", boss.speed, boss.recommendedSpeed, formatNumber(boss.reward))
	nearbyCard.Visible = true
end

-- Step 1 Egg Inspection Modal: Animal Picture + Drop % ONLY (no speed shown when picking!)
local function openInspectModal(eggId: string)
	local egg = GameConfig.FindEgg(eggId)
	if not egg then
		return
	end
	inspectedEggId = eggId
	local isFree = (egg.id == "common" and (currentState.freeCommonEggs or 0) > 0)
	local luck = getLuckBonus()
	local chances = GameConfig.GetEffectiveChances(egg, luck)
	local shortName = string.gsub(egg.name, " Egg$", "")

	inspectStroke.Color = egg.isBlackAndWhite and Color3.fromRGB(248, 250, 252) or egg.color
	applySwatchColor(inspectEggBadge, egg.color, egg.isBlackAndWhite)
	inspectTitle.Text = shortName .. (isFree and "  🎁 FREE" or ("  🪙 " .. formatNumber(egg.price)))
	inspectOpenBtn.Text = isFree and "🥚 Open  (FREE)" or ("🥚 Open  (🪙 " .. formatNumber(egg.price) .. ")")

	clearChildrenKeepLayout(inspectGrid)
	for i, animal in ipairs(egg.animals) do
		local card = Instance.new("Frame")
		card.BackgroundColor3 = Color3.fromRGB(30, 41, 59)
		card.LayoutOrder = i
		card.ZIndex = 22
		card.Parent = inspectGrid
		addCorner(card, 12)
		addStroke(card, i == 6 and Color3.fromRGB(250, 204, 21) or Color3.fromRGB(51, 65, 85), i == 6 and 2 or 1)

		-- Big suggestive animal picture
		local pic = Instance.new("TextLabel")
		pic.Size = UDim2.new(1, 0, 0, 58)
		pic.Position = UDim2.fromOffset(0, 8)
		pic.BackgroundTransparency = 1
		pic.Font = Enum.Font.GothamBold
		pic.TextSize = 44
		pic.Text = animal.emoji
		pic.TextColor3 = Color3.new(1, 1, 1)
		pic.ZIndex = 23
		pic.Parent = card

		-- Drop percentage ONLY (no speed displayed!)
		local boosted = (luck > 0 and chances[i] > animal.chance + 0.0001)
		local pctLbl = Instance.new("TextLabel")
		pctLbl.Size = UDim2.new(1, -8, 0, 24)
		pctLbl.Position = UDim2.fromOffset(4, boosted and 66 or 74)
		pctLbl.BackgroundTransparency = 1
		pctLbl.Font = Enum.Font.GothamBold
		pctLbl.TextSize = 16
		pctLbl.TextColor3 = i == 6 and Color3.fromRGB(250, 204, 21) or Color3.fromRGB(241, 245, 249)
		pctLbl.Text = tostring(animal.chance) .. "%"
		pctLbl.ZIndex = 23
		pctLbl.Parent = card

		if boosted then
			local luckLbl = Instance.new("TextLabel")
			luckLbl.Size = UDim2.new(1, -8, 0, 18)
			luckLbl.Position = UDim2.fromOffset(4, 90)
			luckLbl.BackgroundTransparency = 1
			luckLbl.Font = Enum.Font.GothamBold
			luckLbl.TextSize = 11
			luckLbl.TextColor3 = Color3.fromRGB(74, 222, 128)
			luckLbl.Text = "🍀 " .. formatPct(chances[i])
			luckLbl.ZIndex = 23
			luckLbl.Parent = card
		end
	end

	inspectModal.Visible = true
	updateNearbyCard()
	if UserInputService.GamepadEnabled then
		GuiService.SelectedObject = inspectOpenBtn
	end
end

local function launchRace(bossId: number)
	if isCurrentlyRacing then
		return
	end
	ActionRF:InvokeServer("StartRace", bossId)
end

renderContent = function()
	updateTopStats()
	updateNearbyCard()

	for id, btn in pairs(tabButtons) do
		btn.BackgroundColor3 = (id == activeTab) and Color3.fromRGB(37, 99, 235) or Color3.fromRGB(30, 41, 59)
	end

	clearChildrenKeepLayout(contentScroll)

	if activeTab == "race" then
		local playerSpeed = getPlayerSpeed()
		local chosenBoss = selectedBossId and GameConfig.FindBoss(selectedBossId) or nil

		if chosenBoss then
			local detailCard = Instance.new("Frame")
			detailCard.Size = UDim2.new(1, 0, 0, 114)
			detailCard.BackgroundColor3 = Color3.fromRGB(30, 41, 59)
			detailCard.Parent = contentScroll
			addCorner(detailCard, 12)
			addStroke(detailCard, chosenBoss.isBlackAndWhite and Color3.fromRGB(248, 250, 252) or chosenBoss.platformColor, 2)

			local iconBadge = Instance.new("TextLabel")
			iconBadge.Size = UDim2.fromOffset(54, 54)
			iconBadge.Position = UDim2.fromOffset(12, 10)
			iconBadge.Font = Enum.Font.GothamBold
			iconBadge.TextSize = 30
			iconBadge.Text = chosenBoss.icon or "🏁"
			iconBadge.TextColor3 = Color3.new(1, 1, 1)
			iconBadge.Parent = detailCard
			addCorner(iconBadge, 10)
			applySwatchColor(iconBadge, chosenBoss.platformColor, chosenBoss.isBlackAndWhite)
			if chosenBoss.isBlackAndWhite then
				addStroke(iconBadge, Color3.fromRGB(248, 250, 252), 1)
			end

			local headerLbl = Instance.new("TextLabel")
			headerLbl.Size = UDim2.new(1, -195, 0, 26)
			headerLbl.Position = UDim2.fromOffset(76, 12)
			headerLbl.BackgroundTransparency = 1
			headerLbl.TextXAlignment = Enum.TextXAlignment.Left
			headerLbl.Font = Enum.Font.GothamBold
			headerLbl.TextSize = 16
			headerLbl.TextColor3 = Color3.new(1, 1, 1)
			headerLbl.Text = chosenBoss.title
			headerLbl.Parent = detailCard

			local diffBadge = Instance.new("TextLabel")
			diffBadge.Size = UDim2.fromOffset(102, 24)
			diffBadge.Position = UDim2.new(1, -114, 0, 12)
			diffBadge.BackgroundColor3 = chosenBoss.platformColor
			diffBadge.TextColor3 = (chosenBoss.id == 1 or chosenBoss.id == 5) and Color3.fromRGB(15, 23, 42) or Color3.new(1, 1, 1)
			diffBadge.Font = Enum.Font.GothamBold
			diffBadge.TextSize = 12
			diffBadge.Text = chosenBoss.difficulty
			diffBadge.Parent = detailCard
			addCorner(diffBadge, 6)
			if chosenBoss.isBlackAndWhite then
				addStroke(diffBadge, Color3.fromRGB(248, 250, 252), 1)
			end

			local ready = playerSpeed >= chosenBoss.recommendedSpeed
			local statsInfo = Instance.new("TextLabel")
			statsInfo.Size = UDim2.new(1, -90, 0, 22)
			statsInfo.Position = UDim2.fromOffset(76, 40)
			statsInfo.BackgroundTransparency = 1
			statsInfo.TextXAlignment = Enum.TextXAlignment.Left
			statsInfo.Font = Enum.Font.GothamBold
			statsInfo.TextSize = 14
			statsInfo.TextColor3 = ready and Color3.fromRGB(74, 222, 128) or Color3.fromRGB(251, 191, 36)
			statsInfo.Text = string.format("⚡ %d   🎯 Rec %d+   🪙 +%s", chosenBoss.speed, chosenBoss.recommendedSpeed, formatNumber(chosenBoss.reward))
			statsInfo.Parent = detailCard

			local bestBtn = Instance.new("TextButton")
			bestBtn.Size = UDim2.new(0.45, 0, 0, 34)
			bestBtn.Position = UDim2.new(0, 12, 1, -42)
			bestBtn.BackgroundColor3 = Color3.fromRGB(51, 65, 85)
			bestBtn.TextColor3 = Color3.new(1, 1, 1)
			bestBtn.Font = Enum.Font.GothamBold
			bestBtn.TextSize = 13
			bestBtn.Text = "⚡ Best"
			bestBtn.Parent = detailCard
			addCorner(bestBtn, 8)
			bestBtn.MouseButton1Click:Connect(function()
				ActionRF:InvokeServer("EquipBest")
				showResultToast("⚡ Best squad equipped!", Color3.fromRGB(147, 197, 253))
			end)

			local raceBtn = Instance.new("TextButton")
			raceBtn.Size = UDim2.new(0.49, 0, 0, 34)
			raceBtn.Position = UDim2.new(0.49, 0, 1, -42)
			raceBtn.BackgroundColor3 = Color3.fromRGB(34, 197, 94)
			raceBtn.TextColor3 = Color3.new(1, 1, 1)
			raceBtn.Font = Enum.Font.GothamBold
			raceBtn.TextSize = 15
			raceBtn.Text = "🏁 Race"
			raceBtn.Parent = detailCard
			addCorner(raceBtn, 8)
			raceBtn.MouseButton1Click:Connect(function()
				launchRace(chosenBoss.id)
			end)

			if mainFrame.Visible and UserInputService.GamepadEnabled then
				GuiService.SelectedObject = raceBtn
			end
		end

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
				addStroke(card, boss.isBlackAndWhite and Color3.fromRGB(248, 250, 252) or boss.platformColor, 2)
			end

			local swatch = Instance.new("TextLabel")
			swatch.Size = UDim2.fromOffset(36, 36)
			swatch.Position = UDim2.fromOffset(8, 6)
			swatch.Font = Enum.Font.GothamBold
			swatch.TextSize = 20
			swatch.Text = boss.icon or "🏁"
			swatch.TextColor3 = Color3.new(1, 1, 1)
			swatch.Parent = card
			addCorner(swatch, 8)
			applySwatchColor(swatch, boss.platformColor, boss.isBlackAndWhite)
			if boss.isBlackAndWhite then
				addStroke(swatch, Color3.fromRGB(248, 250, 252), 1)
			end

			local leftLbl = Instance.new("TextLabel")
			leftLbl.Size = UDim2.new(0.36, 0, 1, 0)
			leftLbl.Position = UDim2.fromOffset(52, 0)
			leftLbl.BackgroundTransparency = 1
			leftLbl.TextXAlignment = Enum.TextXAlignment.Left
			leftLbl.Font = Enum.Font.GothamBold
			leftLbl.TextSize = 14
			leftLbl.TextColor3 = Color3.new(1, 1, 1)
			leftLbl.Text = boss.difficulty .. (beaten and " ✅" or "")
			leftLbl.Parent = card

			local rightLbl = Instance.new("TextLabel")
			rightLbl.Size = UDim2.new(0.56, -12, 1, 0)
			rightLbl.Position = UDim2.new(0.44, 0, 0, 0)
			rightLbl.BackgroundTransparency = 1
			rightLbl.TextXAlignment = Enum.TextXAlignment.Right
			rightLbl.Font = Enum.Font.GothamBold
			rightLbl.TextSize = 12
			rightLbl.TextColor3 = Color3.fromRGB(203, 213, 225)
			rightLbl.Text = string.format("⚡ %d   🎯 %d+   🪙 +%s", boss.speed, boss.recommendedSpeed, formatNumber(boss.reward))
			rightLbl.Parent = card

			card.MouseButton1Click:Connect(function()
				selectedBossId = boss.id
				renderContent()
			end)
		end

	elseif activeTab == "eggs" then
		for _, egg in ipairs(GameConfig.EGGS) do
			local isFree = (egg.id == "common" and (currentState.freeCommonEggs or 0) > 0)
			local shortName = string.gsub(egg.name, " Egg$", "")

			local row = Instance.new("Frame")
			row.Size = UDim2.new(1, 0, 0, 54)
			row.BackgroundColor3 = Color3.fromRGB(30, 41, 59)
			row.Parent = contentScroll
			addCorner(row, 10)

			local swatch = Instance.new("Frame")
			swatch.Size = UDim2.fromOffset(26, 34)
			swatch.Position = UDim2.fromOffset(12, 10)
			swatch.Parent = row
			addCorner(swatch, 13)
			applySwatchColor(swatch, egg.color, egg.isBlackAndWhite)
			addStroke(swatch, egg.accent, 1.5)

			local nameLbl = Instance.new("TextLabel")
			nameLbl.Size = UDim2.new(0, 120, 1, 0)
			nameLbl.Position = UDim2.fromOffset(48, 0)
			nameLbl.BackgroundTransparency = 1
			nameLbl.TextXAlignment = Enum.TextXAlignment.Left
			nameLbl.Font = Enum.Font.GothamBold
			nameLbl.TextSize = 14
			nameLbl.TextColor3 = Color3.new(1, 1, 1)
			nameLbl.Text = shortName
			nameLbl.Parent = row

			-- Visual row of animal pictures inside the egg
			local previewStr = ""
			for _, a in ipairs(egg.animals) do
				previewStr ..= a.emoji .. " "
			end
			local previewLbl = Instance.new("TextLabel")
			previewLbl.Size = UDim2.new(1, -280, 1, 0)
			previewLbl.Position = UDim2.fromOffset(162, 0)
			previewLbl.BackgroundTransparency = 1
			previewLbl.TextXAlignment = Enum.TextXAlignment.Left
			previewLbl.Font = Enum.Font.Gotham
			previewLbl.TextSize = 16
			previewLbl.Text = previewStr
			previewLbl.Parent = row

			local viewBtn = Instance.new("TextButton")
			viewBtn.Size = UDim2.fromOffset(108, 36)
			viewBtn.Position = UDim2.new(1, -118, 0.5, -18)
			viewBtn.BackgroundColor3 = isFree and Color3.fromRGB(34, 197, 94) or Color3.fromRGB(37, 99, 235)
			viewBtn.TextColor3 = Color3.new(1, 1, 1)
			viewBtn.Font = Enum.Font.GothamBold
			viewBtn.TextSize = 13
			viewBtn.Text = isFree and "🎁 FREE" or ("🪙 " .. formatNumber(egg.price))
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
			uneqBtn.TextSize = 13
			uneqBtn.Text = "✕ Off"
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
			swatch.Size = UDim2.fromOffset(64, 22)
			swatch.Position = UDim2.fromOffset(12, 14)
			swatch.BackgroundColor3 = Color3.new(1, 1, 1)
			swatch.Parent = row
			addCorner(swatch, 11)
			local grad = Instance.new("UIGradient")
			grad.Color = trail.colorSequence
			grad.Parent = swatch

			local lbl = Instance.new("TextLabel")
			lbl.Size = UDim2.new(1, -206, 1, 0)
			lbl.Position = UDim2.fromOffset(86, 0)
			lbl.BackgroundTransparency = 1
			lbl.TextXAlignment = Enum.TextXAlignment.Left
			lbl.Font = Enum.Font.GothamBold
			lbl.TextSize = 14
			lbl.TextColor3 = Color3.new(1, 1, 1)
			lbl.Text = string.format("%s   🍀 +%d%%", trail.rarity, trail.luckBonus)
			lbl.Parent = row

			local btn = Instance.new("TextButton")
			btn.Size = UDim2.fromOffset(108, 34)
			btn.Position = UDim2.new(1, -118, 0.5, -17)
			btn.Font = Enum.Font.GothamBold
			btn.TextSize = 13
			btn.TextColor3 = Color3.new(1, 1, 1)
			btn.Parent = row
			addCorner(btn, 8)

			if equipped then
				btn.BackgroundColor3 = Color3.fromRGB(22, 163, 74)
				btn.Text = "✅"
			elseif owned then
				btn.BackgroundColor3 = Color3.fromRGB(37, 99, 235)
				btn.Text = "✨ Equip"
				btn.MouseButton1Click:Connect(function()
					ActionRF:InvokeServer("EquipTrail", trail.id)
				end)
			else
				btn.BackgroundColor3 = Color3.fromRGB(51, 65, 85)
				btn.Text = "🪙 " .. formatNumber(trail.price)
				btn.MouseButton1Click:Connect(function()
					local res = ActionRF:InvokeServer("BuyTrail", trail.id)
					if res and not res.ok then
						showResultToast("🪙 Not enough coins!", Color3.fromRGB(248, 113, 113))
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
		bestBtn.TextSize = 13
		bestBtn.Text = "⚡ Best"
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
		clearBtn.TextSize = 13
		clearBtn.Text = "✕ Clear"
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
			empty.Size = UDim2.new(1, 0, 0, 64)
			empty.BackgroundTransparency = 1
			empty.Font = Enum.Font.GothamBold
			empty.TextSize = 20
			empty.TextColor3 = Color3.fromRGB(148, 163, 184)
			empty.Text = "🥚 ➔ 🐾"
			empty.Parent = contentScroll
		else
			for _, item in ipairs(ownedList) do
				local row = Instance.new("Frame")
				row.Size = UDim2.new(1, 0, 0, 50)
				row.BackgroundColor3 = Color3.fromRGB(30, 41, 59)
				row.Parent = contentScroll
				addCorner(row, 10)

				local pic = Instance.new("TextLabel")
				pic.Size = UDim2.fromOffset(38, 38)
				pic.Position = UDim2.fromOffset(8, 6)
				pic.Font = Enum.Font.GothamBold
				pic.TextSize = 24
				pic.Text = item.meta.emoji
				pic.TextColor3 = Color3.new(1, 1, 1)
				pic.Parent = row
				addCorner(pic, 8)
				applySwatchColor(pic, item.meta.eggColor, item.meta.eggId == "secret")
				if item.meta.eggId == "secret" then
					addStroke(pic, Color3.fromRGB(248, 250, 252), 1)
				end

				local lbl = Instance.new("TextLabel")
				lbl.Size = UDim2.new(1, -210, 1, 0)
				lbl.Position = UDim2.fromOffset(54, 0)
				lbl.BackgroundTransparency = 1
				lbl.TextXAlignment = Enum.TextXAlignment.Left
				lbl.Font = Enum.Font.GothamBold
				lbl.TextSize = 14
				lbl.TextColor3 = Color3.new(1, 1, 1)
				lbl.Text = string.format("⚡ +%d   🐾 %d/%d", item.meta.speed, item.eq, item.owned)
				lbl.Parent = row

				local delBtn = Instance.new("TextButton")
				delBtn.Size = UDim2.fromOffset(40, 32)
				delBtn.Position = UDim2.new(1, -142, 0.5, -16)
				delBtn.BackgroundColor3 = Color3.fromRGB(185, 28, 28)
				delBtn.TextColor3 = Color3.new(1, 1, 1)
				delBtn.Font = Enum.Font.GothamBold
				delBtn.TextSize = 16
				delBtn.Text = "🗑"
				delBtn.Parent = row
				addCorner(delBtn, 7)
				delBtn.MouseButton1Click:Connect(function()
					ActionRF:InvokeServer("DeleteCompanion", item.meta.key)
				end)

				local minusBtn = Instance.new("TextButton")
				minusBtn.Size = UDim2.fromOffset(40, 32)
				minusBtn.Position = UDim2.new(1, -96, 0.5, -16)
				minusBtn.BackgroundColor3 = Color3.fromRGB(51, 65, 85)
				minusBtn.TextColor3 = Color3.new(1, 1, 1)
				minusBtn.Font = Enum.Font.GothamBold
				minusBtn.TextSize = 18
				minusBtn.Text = "−"
				minusBtn.Parent = row
				addCorner(minusBtn, 7)
				minusBtn.MouseButton1Click:Connect(function()
					ActionRF:InvokeServer("UnequipCompanion", item.meta.key)
				end)

				local eqBtn = Instance.new("TextButton")
				eqBtn.Size = UDim2.fromOffset(42, 32)
				eqBtn.Position = UDim2.new(1, -50, 0.5, -16)
				eqBtn.BackgroundColor3 = Color3.fromRGB(37, 99, 235)
				eqBtn.TextColor3 = Color3.new(1, 1, 1)
				eqBtn.Font = Enum.Font.GothamBold
				eqBtn.TextSize = 18
				eqBtn.Text = "+"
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
	btn.Size = UDim2.new(0, 128, 1, 0)
	btn.BackgroundColor3 = Color3.fromRGB(30, 41, 59)
	btn.TextColor3 = Color3.new(1, 1, 1)
	btn.Font = Enum.Font.GothamBold
	btn.TextSize = 14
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
	toggleBtn.Text = panelOpen and "✕" or "☰ Menu"
	updateNearbyCard()
	if not panelOpen then
		GuiService.SelectedObject = nil
	end
end)

nearbyBestBtn.MouseButton1Click:Connect(function()
	ActionRF:InvokeServer("EquipBest")
	showResultToast("⚡ Best squad equipped!", Color3.fromRGB(147, 197, 253))
end)

nearbyRaceBtn.MouseButton1Click:Connect(function()
	if nearbyBossId then
		launchRace(nearbyBossId)
	end
end)

inspectClose.MouseButton1Click:Connect(function()
	inspectModal.Visible = false
	inspectedEggId = nil
	GuiService.SelectedObject = nil
	updateNearbyCard()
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
		hatchEmoji.Text = res.animal.emoji
		hatchTitle.Text = res.animal.name .. (res.isNew and " ✨" or "")
		hatchSub.Text = string.format("🎯 %s%%   ⚡ +%d", tostring(res.animal.chance), res.animal.speed)
		hatchModal.Visible = true
		if UserInputService.GamepadEnabled then
			GuiService.SelectedObject = hatchEquipBtn
		end
	elseif res and res.message then
		showResultToast("🪙 Not enough coins!", Color3.fromRGB(248, 113, 113))
	end
end)

hatchEquipBtn.MouseButton1Click:Connect(function()
	if lastHatchedKey then
		ActionRF:InvokeServer("EquipCompanion", lastHatchedKey)
	end
	hatchModal.Visible = false
	GuiService.SelectedObject = nil
	updateNearbyCard()
end)

hatchAgainBtn.MouseButton1Click:Connect(function()
	hatchModal.Visible = false
	if lastOpenedEggId then
		openInspectModal(lastOpenedEggId)
	end
end)

hatchCloseBtn.MouseButton1Click:Connect(function()
	hatchModal.Visible = false
	GuiService.SelectedObject = nil
	updateNearbyCard()
end)

-- Proximity Detector: detect when the player walks close to any Boss platform in the 3D lineup
RunService.Heartbeat:Connect(function()
	if isCurrentlyRacing then
		return
	end
	local character = player.Character
	local hrp = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not hrp then
		return
	end
	local world = Workspace:FindFirstChild("EggRunnerWorld")
	local lineup = world and world:FindFirstChild("BossLineup")
	if not lineup then
		return
	end

	local closestId: number? = nil
	local closestDist = 18.5
	for _, child in ipairs(lineup:GetChildren()) do
		if child:IsA("BasePart") then
			local bId = child:GetAttribute("BossId")
			if type(bId) == "number" then
				local dist = (hrp.Position - child.Position).Magnitude
				if dist < closestDist then
					closestDist = dist
					closestId = bId
				end
			end
		end
	end

	if closestId ~= nearbyBossId then
		nearbyBossId = closestId
		updateNearbyCard()
	end
end)

-- Gamepad / Controller Shortcuts (ButtonX = Race near boss, ButtonY = Equip Best, ButtonB = Close, L1/R1 = Switch tabs)
UserInputService.InputBegan:Connect(function(input, gameProcessed)
	if input.UserInputType ~= Enum.UserInputType.Gamepad1 then
		return
	end

	if input.KeyCode == Enum.KeyCode.ButtonB then
		if hatchModal.Visible then
			hatchModal.Visible = false
			GuiService.SelectedObject = nil
			updateNearbyCard()
		elseif inspectModal.Visible then
			inspectModal.Visible = false
			inspectedEggId = nil
			GuiService.SelectedObject = nil
			updateNearbyCard()
		elseif mainFrame.Visible then
			panelOpen = false
			mainFrame.Visible = false
			toggleBtn.Text = "☰ Menu"
			GuiService.SelectedObject = nil
			updateNearbyCard()
		end
		return
	end

	if gameProcessed then
		return
	end

	if input.KeyCode == Enum.KeyCode.ButtonX and nearbyCard.Visible and nearbyBossId then
		launchRace(nearbyBossId)
	elseif input.KeyCode == Enum.KeyCode.ButtonY and nearbyCard.Visible and nearbyBossId then
		ActionRF:InvokeServer("EquipBest")
		showResultToast("⚡ Best squad equipped!", Color3.fromRGB(147, 197, 253))
	elseif (input.KeyCode == Enum.KeyCode.ButtonL1 or input.KeyCode == Enum.KeyCode.ButtonR1) and mainFrame.Visible then
		local idx = table.find(tabOrder, activeTab) or 1
		local delta = (input.KeyCode == Enum.KeyCode.ButtonR1) and 1 or -1
		local nextIdx = ((idx - 1 + delta) % #tabOrder) + 1
		activeTab = tabOrder[nextIdx]
		renderContent()
	end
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
	toggleBtn.Text = "✕"
	renderContent()
end)

OpenTabRE.OnClientEvent:Connect(function(tabId: string)
	activeTab = tabId
	panelOpen = true
	mainFrame.Visible = true
	toggleBtn.Text = "✕"
	renderContent()
end)

RaceStateRE.OnClientEvent:Connect(function(info)
	if info and info.racing then
		isCurrentlyRacing = true
		mainFrame.Visible = false
		nearbyCard.Visible = false
		inspectModal.Visible = false
		hatchModal.Visible = false
		GuiService.SelectedObject = nil
		raceBanner.Text = string.format("🏁 🏃 vs %s  %s", tostring(info.bossIcon or "🏁"), tostring(info.difficulty or ""))
		raceBanner.TextColor3 = Color3.fromRGB(250, 204, 21)
		raceBannerStroke.Color = Color3.fromRGB(250, 204, 21)
		raceBanner.Visible = true
	else
		isCurrentlyRacing = false
		mainFrame.Visible = panelOpen
		updateNearbyCard()
		local res = info and info.result
		if res and res.ok then
			if res.won then
				showResultToast(string.format("🏆 +%s 🪙", formatNumber(res.reward)), Color3.fromRGB(74, 222, 128))
			else
				showResultToast(string.format("%s Too fast! Try ⚡ Best", tostring(res.bossIcon or "💨")), Color3.fromRGB(248, 113, 113))
			end
		else
			raceBanner.Visible = false
		end
	end
end)

-- Initial State Fetch
local initRes = ActionRF:InvokeServer("GetState")
if initRes and initRes.ok and initRes.state then
	currentState = initRes.state
end
renderContent()
