--!strict
-- Client UI & controller-ready interaction script for Egg Runner (Roblox)
-- Visual-first, minimal-text UI with custom Gold Coin currency icon (in-game Coins, NOT Robux):
--  * Custom gleaming Gold Coin icon shown in HUD, Boss rewards, Egg prices, Trail Shop & victory toasts
--  * Egg Inspection Modal: 3x2 picture grid showing ONLY each animal's picture & drop % (no speed shown)
--  * Automatic Nearby Boss Card with vehicle icon, difficulty, speed, recommended speed, coin reward & [X]/[Y]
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
local AnimalIcons = require(SharedFolder:WaitForChild("AnimalIcons"))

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
	hasExtraPetSlot = false,
}

local selectedBossId: number? = nil
local nearbyBossId: number? = nil
local isCurrentlyRacing = false
local activeTab = "inventory"
local inspectedEggId: string? = nil
local lastHatchedKey: string? = nil
local lastOpenedEggId: string? = nil
local panelOpen = false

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

local function getMaxEquipped(): number
	return GameConfig.GetMaxEquipped(currentState.hasExtraPetSlot)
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
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = inst
end

-- Custom Gold Coin Currency Icon (in-game Coins, NOT Robux)
local coinGradientSeq = ColorSequence.new({
	ColorSequenceKeypoint.new(0.0, Color3.fromRGB(254, 240, 138)),
	ColorSequenceKeypoint.new(0.5, Color3.fromRGB(250, 204, 21)),
	ColorSequenceKeypoint.new(1.0, Color3.fromRGB(202, 138, 4)),
})

local function createCoinIcon(parent: Instance, sizePx: number, zIndex: number?): Frame
	local z = zIndex or 2
	local coin = Instance.new("Frame")
	coin.Name = "CoinIcon"
	coin.Size = UDim2.fromOffset(sizePx, sizePx)
	coin.BackgroundColor3 = Color3.new(1, 1, 1)
	coin.ZIndex = z
	coin.Parent = parent

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1, 0)
	corner.Parent = coin

	local grad = Instance.new("UIGradient")
	grad.Rotation = 45
	grad.Color = coinGradientSeq
	grad.Parent = coin

	local rim = Instance.new("UIStroke")
	rim.Color = Color3.fromRGB(146, 64, 14)
	rim.Thickness = math.max(1.2, sizePx * 0.08)
	rim.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	rim.Parent = coin

	local inner = Instance.new("Frame")
	inner.Size = UDim2.fromScale(0.74, 0.74)
	inner.AnchorPoint = Vector2.new(0.5, 0.5)
	inner.Position = UDim2.fromScale(0.5, 0.5)
	inner.BackgroundColor3 = Color3.fromRGB(234, 179, 8)
	inner.ZIndex = z + 1
	inner.Parent = coin

	local innerCorner = Instance.new("UICorner")
	innerCorner.CornerRadius = UDim.new(1, 0)
	innerCorner.Parent = inner

	local innerRim = Instance.new("UIStroke")
	innerRim.Color = Color3.fromRGB(254, 249, 195)
	innerRim.Thickness = 1
	innerRim.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	innerRim.Parent = inner

	local glint = Instance.new("Frame")
	glint.Size = UDim2.fromScale(0.24, 0.24)
	glint.Position = UDim2.fromScale(0.16, 0.14)
	glint.BackgroundColor3 = Color3.new(1, 1, 1)
	glint.BackgroundTransparency = 0.25
	glint.ZIndex = z + 2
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
	mark.ZIndex = z + 2
	mark.Parent = inner

	return coin
end

-- Build a horizontal [Gold Coin Icon] + [Amount] badge (optional prefix like "Open ")
local function createCoinBadge(parent: Instance, amountText: string, iconSize: number, fontSize: number, zIndex: number?, prefixText: string?): (Frame, TextLabel, Frame)
	local z = zIndex or 2
	local holder = Instance.new("Frame")
	holder.Name = "CoinBadge"
	holder.Size = UDim2.fromOffset(0, iconSize + 6)
	holder.AutomaticSize = Enum.AutomaticSize.X
	holder.BackgroundTransparency = 1
	holder.ZIndex = z
	holder.Parent = parent

	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, 5)
	layout.Parent = holder

	if prefixText and prefixText ~= "" then
		local pre = Instance.new("TextLabel")
		pre.LayoutOrder = 1
		pre.Size = UDim2.fromOffset(0, iconSize + 4)
		pre.AutomaticSize = Enum.AutomaticSize.X
		pre.BackgroundTransparency = 1
		pre.Font = Enum.Font.GothamBold
		pre.TextSize = fontSize
		pre.TextColor3 = Color3.new(1, 1, 1)
		pre.Text = prefixText
		pre.ZIndex = z + 1
		pre.Parent = holder
	end

	local icon = createCoinIcon(holder, iconSize, z + 1)
	icon.LayoutOrder = 2

	local lbl = Instance.new("TextLabel")
	lbl.Name = "AmountLabel"
	lbl.LayoutOrder = 3
	lbl.Size = UDim2.fromOffset(0, iconSize + 4)
	lbl.AutomaticSize = Enum.AutomaticSize.X
	lbl.BackgroundTransparency = 1
	lbl.Font = Enum.Font.GothamBold
	lbl.TextSize = fontSize
	lbl.TextColor3 = Color3.fromRGB(254, 240, 138)
	lbl.Text = amountText
	lbl.ZIndex = z + 1
	lbl.Parent = holder

	return holder, lbl, icon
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

local prismaticGradientSeq = ColorSequence.new({
	ColorSequenceKeypoint.new(0.0, Color3.fromRGB(249, 115, 22)),
	ColorSequenceKeypoint.new(0.33, Color3.fromRGB(56, 189, 248)),
	ColorSequenceKeypoint.new(0.67, Color3.fromRGB(168, 85, 247)),
	ColorSequenceKeypoint.new(1.0, Color3.fromRGB(250, 204, 21)),
})

local function applySwatchColor(inst: GuiObject, color: Color3, isBlackAndWhite: boolean?, isPrismatic: boolean?)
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
	elseif isPrismatic then
		inst.BackgroundColor3 = Color3.new(1, 1, 1)
		local g = Instance.new("UIGradient")
		g.Name = "BWGradient"
		g.Color = prismaticGradientSeq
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

-- Coin-style circular medallion helper for Speed (⚡) and Luck (🍀) matching createCoinIcon
local function createCircleBadgeIcon(
	symbol: string,
	gradTop: Color3,
	gradMid: Color3,
	gradBot: Color3,
	outerRimCol: Color3,
	innerFillCol: Color3,
	innerRimCol: Color3
): (Instance, number, number?) -> Frame
	local gradSeq = ColorSequence.new({
		ColorSequenceKeypoint.new(0.0, gradTop),
		ColorSequenceKeypoint.new(0.5, gradMid),
		ColorSequenceKeypoint.new(1.0, gradBot),
	})
	return function(parent: Instance, sizePx: number, zIndex: number?): Frame
		local z = zIndex or 4
		local badge = Instance.new("Frame")
		badge.Name = "StatCircleIcon"
		badge.Size = UDim2.fromOffset(sizePx, sizePx)
		badge.BackgroundColor3 = Color3.new(1, 1, 1)
		badge.ZIndex = z
		badge.Parent = parent

		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(1, 0)
		corner.Parent = badge

		local grad = Instance.new("UIGradient")
		grad.Rotation = 45
		grad.Color = gradSeq
		grad.Parent = badge

		local rim = Instance.new("UIStroke")
		rim.Color = outerRimCol
		rim.Thickness = math.max(1.2, sizePx * 0.08)
		rim.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		rim.Parent = badge

		local inner = Instance.new("Frame")
		inner.Size = UDim2.fromScale(0.74, 0.74)
		inner.AnchorPoint = Vector2.new(0.5, 0.5)
		inner.Position = UDim2.fromScale(0.5, 0.5)
		inner.BackgroundColor3 = innerFillCol
		inner.ZIndex = z + 1
		inner.Parent = badge

		local innerCorner = Instance.new("UICorner")
		innerCorner.CornerRadius = UDim.new(1, 0)
		innerCorner.Parent = inner

		local innerRim = Instance.new("UIStroke")
		innerRim.Color = innerRimCol
		innerRim.Thickness = 1
		innerRim.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		innerRim.Parent = inner

		local glint = Instance.new("Frame")
		glint.Size = UDim2.fromScale(0.24, 0.24)
		glint.Position = UDim2.fromScale(0.16, 0.14)
		glint.BackgroundColor3 = Color3.new(1, 1, 1)
		glint.BackgroundTransparency = 0.25
		glint.ZIndex = z + 2
		glint.Parent = badge

		local glintCorner = Instance.new("UICorner")
		glintCorner.CornerRadius = UDim.new(1, 0)
		glintCorner.Parent = glint

		local mark = Instance.new("TextLabel")
		mark.Size = UDim2.fromScale(0.84, 0.84)
		mark.AnchorPoint = Vector2.new(0.5, 0.5)
		mark.Position = UDim2.fromScale(0.5, 0.5)
		mark.BackgroundTransparency = 1
		mark.Font = Enum.Font.GothamBlack
		mark.Text = symbol
		mark.TextScaled = true
		mark.TextColor3 = Color3.new(1, 1, 1)
		mark.TextStrokeColor3 = outerRimCol
		mark.TextStrokeTransparency = 0.2
		mark.ZIndex = z + 2
		mark.Parent = inner

		return badge
	end
end

-- Bannerless Top Attributes Row: Coins (Left), Speed (Middle), Luck (Right) with generous spacing
local topStatsRow = Instance.new("Frame")
topStatsRow.Name = "TopStatsRow"
topStatsRow.AnchorPoint = Vector2.new(0.5, 0)
topStatsRow.Size = UDim2.fromOffset(0, 44)
topStatsRow.AutomaticSize = Enum.AutomaticSize.X
topStatsRow.Position = UDim2.new(0.5, 0, 0, 14)
topStatsRow.BackgroundTransparency = 1
topStatsRow.Parent = screenGui

local topStatsLayout = Instance.new("UIListLayout")
topStatsLayout.FillDirection = Enum.FillDirection.Horizontal
topStatsLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
topStatsLayout.VerticalAlignment = Enum.VerticalAlignment.Center
topStatsLayout.SortOrder = Enum.SortOrder.LayoutOrder
topStatsLayout.Padding = UDim.new(0, 52)
topStatsLayout.Parent = topStatsRow

local function createTopAttribute(order: number, iconFn: (Instance, number, number?) -> GuiObject, initialText: string, textColor: Color3): TextLabel
	local slot = Instance.new("Frame")
	slot.LayoutOrder = order
	slot.Size = UDim2.fromOffset(0, 42)
	slot.AutomaticSize = Enum.AutomaticSize.X
	slot.BackgroundTransparency = 1
	slot.Parent = topStatsRow

	local sl = Instance.new("UIListLayout")
	sl.FillDirection = Enum.FillDirection.Horizontal
	sl.VerticalAlignment = Enum.VerticalAlignment.Center
	sl.SortOrder = Enum.SortOrder.LayoutOrder
	sl.Padding = UDim.new(0, 10)
	sl.Parent = slot

	local icon = iconFn(slot, 36, 4)
	icon.LayoutOrder = 1

	local lbl = Instance.new("TextLabel")
	lbl.LayoutOrder = 2
	lbl.Size = UDim2.fromOffset(0, 38)
	lbl.AutomaticSize = Enum.AutomaticSize.X
	lbl.BackgroundTransparency = 1
	lbl.TextXAlignment = Enum.TextXAlignment.Left
	lbl.Font = Enum.Font.GothamBlack
	lbl.TextSize = 22
	lbl.TextColor3 = textColor
	lbl.TextStrokeColor3 = Color3.fromRGB(15, 23, 42)
	lbl.TextStrokeTransparency = 0.12
	lbl.Text = initialText
	lbl.ZIndex = 5
	lbl.Parent = slot

	return lbl
end

local createSpeedCircleIcon = createCircleBadgeIcon(
	"⚡",
	Color3.fromRGB(186, 230, 253),
	Color3.fromRGB(56, 189, 248),
	Color3.fromRGB(3, 105, 161),
	Color3.fromRGB(12, 74, 110),
	Color3.fromRGB(2, 132, 199),
	Color3.fromRGB(224, 242, 254)
)

local createLuckCircleIcon = createCircleBadgeIcon(
	"🍀",
	Color3.fromRGB(187, 247, 208),
	Color3.fromRGB(34, 197, 94),
	Color3.fromRGB(21, 128, 61),
	Color3.fromRGB(20, 83, 45),
	Color3.fromRGB(22, 163, 74),
	Color3.fromRGB(220, 252, 231)
)

local hudCoinsLbl = createTopAttribute(1, createCoinIcon, "0", Color3.fromRGB(254, 240, 138))
local hudSpeedLbl = createTopAttribute(2, createSpeedCircleIcon, "15", Color3.fromRGB(125, 211, 252))
local hudLuckLbl = createTopAttribute(3, createLuckCircleIcon, "+0%", Color3.fromRGB(134, 239, 172))

-- Custom crisp illustrated Paw Print icon (layered main pad + 4 fanned toe beans)
local function createPawIcon(parent: Instance, sizePx: number, zIndex: number?): Frame
	local z = zIndex or 12
	local root = Instance.new("Frame")
	root.Name = "PawIcon"
	root.Size = UDim2.fromOffset(sizePx, sizePx)
	root.BackgroundTransparency = 1
	root.ZIndex = z
	root.Parent = parent

	local function addPad(x: number, y: number, w: number, h: number, rot: number, outerCol: Color3, innerCol: Color3?, zOff: number)
		local p = Instance.new("Frame")
		p.AnchorPoint = Vector2.new(0.5, 0.5)
		p.Position = UDim2.fromScale(x, y)
		p.Size = UDim2.fromScale(w, h)
		p.BackgroundColor3 = outerCol
		p.BorderSizePixel = 0
		p.Rotation = rot
		p.ZIndex = z + zOff
		p.Parent = root
		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(0.5, 0)
		c.Parent = p
		local st = Instance.new("UIStroke")
		st.Color = Color3.fromRGB(30, 41, 59)
		st.Thickness = 1.4
		st.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		st.Parent = p

		if innerCol then
			local inner = Instance.new("Frame")
			inner.AnchorPoint = Vector2.new(0.5, 0.5)
			inner.Position = UDim2.fromScale(0.5, 0.52)
			inner.Size = UDim2.fromScale(0.64, 0.64)
			inner.BackgroundColor3 = innerCol
			inner.BorderSizePixel = 0
			inner.ZIndex = z + zOff + 1
			inner.Parent = p
			local ic = Instance.new("UICorner")
			ic.CornerRadius = UDim.new(0.5, 0)
			ic.Parent = inner
		end
	end

	local cream = Color3.fromRGB(255, 247, 237)
	local pink = Color3.fromRGB(244, 114, 182)
	local deepPink = Color3.fromRGB(236, 72, 153)

	-- 4 fanned toe beans arcing across the top
	addPad(0.18, 0.42, 0.23, 0.29, -30, cream, pink, 1)
	addPad(0.39, 0.23, 0.24, 0.31, -10, cream, pink, 1)
	addPad(0.61, 0.23, 0.24, 0.31, 10, cream, pink, 1)
	addPad(0.82, 0.42, 0.23, 0.29, 30, cream, pink, 1)

	-- Sculpted heart/bean central metacarpal pad (base + two rounded bottom lobes + glossy pink cushion)
	addPad(0.38, 0.72, 0.36, 0.34, -14, cream, nil, 2)
	addPad(0.62, 0.72, 0.36, 0.34, 14, cream, nil, 2)

	local padMain = Instance.new("Frame")
	padMain.AnchorPoint = Vector2.new(0.5, 0.5)
	padMain.Position = UDim2.fromScale(0.5, 0.65)
	padMain.Size = UDim2.fromScale(0.52, 0.42)
	padMain.BackgroundColor3 = cream
	padMain.BorderSizePixel = 0
	padMain.ZIndex = z + 3
	padMain.Parent = root
	local pmc = Instance.new("UICorner")
	pmc.CornerRadius = UDim.new(0.5, 0)
	pmc.Parent = padMain

	local cushion = Instance.new("Frame")
	cushion.AnchorPoint = Vector2.new(0.5, 0.5)
	cushion.Position = UDim2.fromScale(0.5, 0.68)
	cushion.Size = UDim2.fromScale(0.42, 0.3)
	cushion.BackgroundColor3 = deepPink
	cushion.BorderSizePixel = 0
	cushion.ZIndex = z + 4
	cushion.Parent = root
	local cc = Instance.new("UICorner")
	cc.CornerRadius = UDim.new(0.5, 0)
	cc.Parent = cushion

	local glint = Instance.new("Frame")
	glint.AnchorPoint = Vector2.new(0.5, 0.5)
	glint.Position = UDim2.fromScale(0.36, 0.34)
	glint.Size = UDim2.fromScale(0.24, 0.28)
	glint.BackgroundColor3 = Color3.fromRGB(253, 242, 248)
	glint.BackgroundTransparency = 0.25
	glint.BorderSizePixel = 0
	glint.ZIndex = z + 5
	glint.Parent = cushion
	local gc = Instance.new("UICorner")
	gc.CornerRadius = UDim.new(1, 0)
	gc.Parent = glint

	return root
end

-- Left-Side Inventory Button (doubled height 96px, lower than middle-left, custom Paw picture + text)
local inventoryBtn = Instance.new("TextButton")
inventoryBtn.Name = "InventoryButton"
inventoryBtn.AnchorPoint = Vector2.new(0, 0.5)
inventoryBtn.Size = UDim2.fromOffset(108, 96)
inventoryBtn.Position = UDim2.new(0, 18, 0.58, 0)
inventoryBtn.BackgroundColor3 = Color3.new(1, 1, 1)
inventoryBtn.Text = ""
inventoryBtn.AutoButtonColor = true
inventoryBtn.ZIndex = 10
inventoryBtn.Parent = screenGui
addCorner(inventoryBtn, 16)
addStroke(inventoryBtn, Color3.fromRGB(147, 197, 253), 2)

local invBtnGrad = Instance.new("UIGradient")
invBtnGrad.Rotation = 90
invBtnGrad.Color = ColorSequence.new({
	ColorSequenceKeypoint.new(0.0, Color3.fromRGB(59, 130, 246)),
	ColorSequenceKeypoint.new(1.0, Color3.fromRGB(29, 78, 216)),
})
invBtnGrad.Parent = inventoryBtn

local pawBadge = Instance.new("Frame")
pawBadge.AnchorPoint = Vector2.new(0.5, 0)
pawBadge.Size = UDim2.fromOffset(58, 58)
pawBadge.Position = UDim2.new(0.5, 0, 0, 8)
pawBadge.BackgroundColor3 = Color3.fromRGB(30, 58, 138)
pawBadge.BackgroundTransparency = 0.25
pawBadge.ZIndex = 11
pawBadge.Parent = inventoryBtn
addCorner(pawBadge, 29)

local pawArt = createPawIcon(pawBadge, 48, 12)
pawArt.AnchorPoint = Vector2.new(0.5, 0.5)
pawArt.Position = UDim2.fromScale(0.5, 0.5)

local invBtnLabel = Instance.new("TextLabel")
invBtnLabel.Size = UDim2.new(1, -8, 0, 22)
invBtnLabel.Position = UDim2.new(0, 4, 1, -26)
invBtnLabel.BackgroundTransparency = 1
invBtnLabel.Font = Enum.Font.GothamBlack
invBtnLabel.TextSize = 15
invBtnLabel.TextColor3 = Color3.new(1, 1, 1)
invBtnLabel.Text = "Inventory"
invBtnLabel.ZIndex = 12
invBtnLabel.Parent = inventoryBtn

-- Custom crisp Golden Ticket / Secret Key icon for the Enter Code button
local function createCodeIcon(parent: Instance, sizePx: number, zIndex: number?): Frame
	local z = zIndex or 12
	local root = Instance.new("Frame")
	root.Name = "CodeIcon"
	root.Size = UDim2.fromOffset(sizePx, sizePx)
	root.BackgroundTransparency = 1
	root.ZIndex = z
	root.Parent = parent

	-- Tilted golden gift/ticket card
	local ticket = Instance.new("Frame")
	ticket.AnchorPoint = Vector2.new(0.5, 0.5)
	ticket.Position = UDim2.fromScale(0.5, 0.5)
	ticket.Size = UDim2.fromScale(0.84, 0.58)
	ticket.Rotation = -14
	ticket.BackgroundColor3 = Color3.new(1, 1, 1)
	ticket.BorderSizePixel = 0
	ticket.ZIndex = z + 1
	ticket.Parent = root
	local tc = Instance.new("UICorner")
	tc.CornerRadius = UDim.new(0.22, 0)
	tc.Parent = ticket
	local tg = Instance.new("UIGradient")
	tg.Rotation = 45
	tg.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0.0, Color3.fromRGB(254, 240, 138)),
		ColorSequenceKeypoint.new(0.5, Color3.fromRGB(250, 204, 21)),
		ColorSequenceKeypoint.new(1.0, Color3.fromRGB(217, 119, 6)),
	})
	tg.Parent = ticket
	local ts = Instance.new("UIStroke")
	ts.Color = Color3.fromRGB(30, 41, 59)
	ts.Thickness = 1.8
	ts.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	ts.Parent = ticket

	-- Decorative inner border on ticket
	local inner = Instance.new("Frame")
	inner.AnchorPoint = Vector2.new(0.5, 0.5)
	inner.Position = UDim2.fromScale(0.5, 0.5)
	inner.Size = UDim2.fromScale(0.82, 0.72)
	inner.BackgroundColor3 = Color3.fromRGB(234, 179, 8)
	inner.BorderSizePixel = 0
	inner.ZIndex = z + 2
	inner.Parent = ticket
	local ic = Instance.new("UICorner")
	ic.CornerRadius = UDim.new(0.18, 0)
	ic.Parent = inner
	local is = Instance.new("UIStroke")
	is.Color = Color3.fromRGB(254, 249, 195)
	is.Thickness = 1
	is.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	is.Parent = inner

	-- Crisp star / key glyph inside ticket
	local star = Instance.new("TextLabel")
	star.Size = UDim2.fromScale(0.9, 0.9)
	star.AnchorPoint = Vector2.new(0.5, 0.5)
	star.Position = UDim2.fromScale(0.5, 0.5)
	star.BackgroundTransparency = 1
	star.Font = Enum.Font.GothamBlack
	star.TextScaled = true
	star.Text = "★"
	star.TextColor3 = Color3.fromRGB(254, 249, 195)
	star.TextStrokeColor3 = Color3.fromRGB(120, 53, 15)
	star.TextStrokeTransparency = 0.15
	star.ZIndex = z + 3
	star.Parent = inner

	return root
end

-- Right-Side "Enter Code" Button (exact opposite mirror of Inventory button)
local codeBtn = Instance.new("TextButton")
codeBtn.Name = "EnterCodeButton"
codeBtn.AnchorPoint = Vector2.new(1, 0.5)
codeBtn.Size = UDim2.fromOffset(108, 96)
codeBtn.Position = UDim2.new(1, -18, 0.58, 0)
codeBtn.BackgroundColor3 = Color3.new(1, 1, 1)
codeBtn.Text = ""
codeBtn.AutoButtonColor = true
codeBtn.ZIndex = 10
codeBtn.Parent = screenGui
addCorner(codeBtn, 16)
addStroke(codeBtn, Color3.fromRGB(196, 181, 253), 2)

local codeBtnGrad = Instance.new("UIGradient")
codeBtnGrad.Rotation = 90
codeBtnGrad.Color = ColorSequence.new({
	ColorSequenceKeypoint.new(0.0, Color3.fromRGB(139, 92, 246)),
	ColorSequenceKeypoint.new(1.0, Color3.fromRGB(91, 33, 182)),
})
codeBtnGrad.Parent = codeBtn

local codeBadge = Instance.new("Frame")
codeBadge.AnchorPoint = Vector2.new(0.5, 0)
codeBadge.Size = UDim2.fromOffset(58, 58)
codeBadge.Position = UDim2.new(0.5, 0, 0, 8)
codeBadge.BackgroundColor3 = Color3.fromRGB(76, 29, 149)
codeBadge.BackgroundTransparency = 0.25
codeBadge.ZIndex = 11
codeBadge.Parent = codeBtn
addCorner(codeBadge, 29)

local codeArt = createCodeIcon(codeBadge, 48, 12)
codeArt.AnchorPoint = Vector2.new(0.5, 0.5)
codeArt.Position = UDim2.fromScale(0.5, 0.5)

local codeBtnLabel = Instance.new("TextLabel")
codeBtnLabel.Size = UDim2.new(1, -8, 0, 22)
codeBtnLabel.Position = UDim2.new(0, 4, 1, -26)
codeBtnLabel.BackgroundTransparency = 1
codeBtnLabel.Font = Enum.Font.GothamBlack
codeBtnLabel.TextSize = 14
codeBtnLabel.TextColor3 = Color3.new(1, 1, 1)
codeBtnLabel.Text = "Enter Code"
codeBtnLabel.ZIndex = 12
codeBtnLabel.Parent = codeBtn

-- Right-Side "Dragon Shop" Button (directly above Enter Code, Robux-only Dragons)
local robuxShopBtn = Instance.new("TextButton")
robuxShopBtn.Name = "RobuxDragonShopButton"
robuxShopBtn.AnchorPoint = Vector2.new(1, 0.5)
robuxShopBtn.Size = UDim2.fromOffset(108, 96)
robuxShopBtn.Position = UDim2.new(1, -18, 0.58, -108)
robuxShopBtn.BackgroundColor3 = Color3.new(1, 1, 1)
robuxShopBtn.Text = ""
robuxShopBtn.AutoButtonColor = true
robuxShopBtn.ZIndex = 10
robuxShopBtn.Parent = screenGui
addCorner(robuxShopBtn, 16)
addStroke(robuxShopBtn, Color3.fromRGB(253, 224, 71), 2)

local robuxShopGrad = Instance.new("UIGradient")
robuxShopGrad.Rotation = 90
robuxShopGrad.Color = ColorSequence.new({
	ColorSequenceKeypoint.new(0.0, Color3.fromRGB(22, 163, 74)),
	ColorSequenceKeypoint.new(1.0, Color3.fromRGB(21, 128, 61)),
})
robuxShopGrad.Parent = robuxShopBtn

local robuxBadge = Instance.new("Frame")
robuxBadge.AnchorPoint = Vector2.new(0.5, 0)
robuxBadge.Size = UDim2.fromOffset(58, 58)
robuxBadge.Position = UDim2.new(0.5, 0, 0, 8)
robuxBadge.BackgroundColor3 = Color3.fromRGB(20, 83, 45)
robuxBadge.BackgroundTransparency = 0.15
robuxBadge.ZIndex = 11
robuxBadge.Parent = robuxShopBtn
addCorner(robuxBadge, 29)
addStroke(robuxBadge, Color3.fromRGB(250, 204, 21), 1.5)

local robuxDragonArt = AnimalIcons.CreatePortrait(robuxBadge, "Ultra Elemental Dragon", 50, 12)
robuxDragonArt.AnchorPoint = Vector2.new(0.5, 0.5)
robuxDragonArt.Position = UDim2.fromScale(0.5, 0.5)

local robuxCornerPill = Instance.new("TextLabel")
robuxCornerPill.Size = UDim2.fromOffset(24, 24)
robuxCornerPill.Position = UDim2.new(1, -26, 0, 4)
robuxCornerPill.BackgroundColor3 = Color3.fromRGB(15, 23, 42)
robuxCornerPill.Font = Enum.Font.GothamBlack
robuxCornerPill.TextSize = 14
robuxCornerPill.TextColor3 = Color3.fromRGB(250, 204, 21)
robuxCornerPill.Text = "\u{E002}"
robuxCornerPill.ZIndex = 14
robuxCornerPill.Parent = robuxShopBtn
addCorner(robuxCornerPill, 12)
addStroke(robuxCornerPill, Color3.fromRGB(250, 204, 21), 1.2)

local robuxShopLabel = Instance.new("TextLabel")
robuxShopLabel.Size = UDim2.new(1, -8, 0, 22)
robuxShopLabel.Position = UDim2.new(0, 4, 1, -26)
robuxShopLabel.BackgroundTransparency = 1
robuxShopLabel.Font = Enum.Font.GothamBlack
robuxShopLabel.TextSize = 13
robuxShopLabel.TextColor3 = Color3.new(1, 1, 1)
robuxShopLabel.Text = "Dragon Shop"
robuxShopLabel.ZIndex = 12
robuxShopLabel.Parent = robuxShopBtn

-- Compact Enter Code Modal (small text box + Redeem button)
local codeModal = Instance.new("Frame")
codeModal.Name = "EnterCodeModal"
codeModal.Size = UDim2.fromOffset(348, 174)
codeModal.Position = UDim2.new(0.5, -174, 0.5, -87)
codeModal.BackgroundColor3 = Color3.fromRGB(15, 23, 42)
codeModal.Visible = false
codeModal.ZIndex = 24
codeModal.Parent = screenGui
addCorner(codeModal, 14)
addStroke(codeModal, Color3.fromRGB(167, 139, 250), 2)

local codeModalTitle = Instance.new("TextLabel")
codeModalTitle.Size = UDim2.new(1, -56, 0, 32)
codeModalTitle.Position = UDim2.fromOffset(16, 12)
codeModalTitle.BackgroundTransparency = 1
codeModalTitle.TextXAlignment = Enum.TextXAlignment.Left
codeModalTitle.Font = Enum.Font.GothamBold
codeModalTitle.TextSize = 18
codeModalTitle.TextColor3 = Color3.new(1, 1, 1)
codeModalTitle.Text = "Enter Code"
codeModalTitle.ZIndex = 25
codeModalTitle.Parent = codeModal

local codeCloseBtn = Instance.new("TextButton")
codeCloseBtn.Size = UDim2.fromOffset(30, 30)
codeCloseBtn.Position = UDim2.new(1, -42, 0, 12)
codeCloseBtn.BackgroundColor3 = Color3.fromRGB(30, 41, 59)
codeCloseBtn.TextColor3 = Color3.new(1, 1, 1)
codeCloseBtn.Font = Enum.Font.GothamBold
codeCloseBtn.TextSize = 14
codeCloseBtn.Text = "X"
codeCloseBtn.ZIndex = 25
codeCloseBtn.Parent = codeModal
addCorner(codeCloseBtn, 8)

local codeInput = Instance.new("TextBox")
codeInput.Size = UDim2.new(1, -32, 0, 42)
codeInput.Position = UDim2.fromOffset(16, 56)
codeInput.BackgroundColor3 = Color3.fromRGB(30, 41, 59)
codeInput.TextColor3 = Color3.new(1, 1, 1)
codeInput.PlaceholderColor3 = Color3.fromRGB(148, 163, 184)
codeInput.PlaceholderText = "Type secret code..."
codeInput.Text = ""
codeInput.ClearTextOnFocus = false
codeInput.Font = Enum.Font.GothamBold
codeInput.TextSize = 16
codeInput.ZIndex = 25
codeInput.Parent = codeModal
addCorner(codeInput, 9)
addStroke(codeInput, Color3.fromRGB(71, 85, 105), 1.5)

local codeRedeemBtn = Instance.new("TextButton")
codeRedeemBtn.Size = UDim2.new(1, -32, 0, 40)
codeRedeemBtn.Position = UDim2.new(0, 16, 1, -54)
codeRedeemBtn.BackgroundColor3 = Color3.fromRGB(34, 197, 94)
codeRedeemBtn.TextColor3 = Color3.new(1, 1, 1)
codeRedeemBtn.Font = Enum.Font.GothamBold
codeRedeemBtn.TextSize = 15
codeRedeemBtn.Text = "Redeem"
codeRedeemBtn.ZIndex = 25
codeRedeemBtn.Parent = codeModal
addCorner(codeRedeemBtn, 9)

-- Compact Race / Result Toast Banner (with optional Gold Coin Icon)
local raceBanner = Instance.new("Frame")
raceBanner.Size = UDim2.new(0, 420, 0, 42)
raceBanner.Position = UDim2.new(0.5, -210, 0, 70)
raceBanner.BackgroundColor3 = Color3.fromRGB(15, 23, 42)
raceBanner.Visible = false
raceBanner.ZIndex = 15
raceBanner.Parent = screenGui
addCorner(raceBanner, 10)
local raceBannerStroke = Instance.new("UIStroke")
raceBannerStroke.Color = Color3.fromRGB(250, 204, 21)
raceBannerStroke.Thickness = 1.5
raceBannerStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
raceBannerStroke.Parent = raceBanner

local bannerLayout = Instance.new("UIListLayout")
bannerLayout.FillDirection = Enum.FillDirection.Horizontal
bannerLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
bannerLayout.VerticalAlignment = Enum.VerticalAlignment.Center
bannerLayout.SortOrder = Enum.SortOrder.LayoutOrder
bannerLayout.Padding = UDim.new(0, 8)
bannerLayout.Parent = raceBanner

local raceBannerCoinIcon = createCoinIcon(raceBanner, 22, 16)
raceBannerCoinIcon.LayoutOrder = 1
raceBannerCoinIcon.Visible = false

local raceBannerLabel = Instance.new("TextLabel")
raceBannerLabel.LayoutOrder = 2
raceBannerLabel.Size = UDim2.fromOffset(0, 32)
raceBannerLabel.AutomaticSize = Enum.AutomaticSize.X
raceBannerLabel.BackgroundTransparency = 1
raceBannerLabel.TextColor3 = Color3.fromRGB(250, 204, 21)
raceBannerLabel.Font = Enum.Font.GothamBold
raceBannerLabel.TextSize = 16
raceBannerLabel.ZIndex = 16
raceBannerLabel.Parent = raceBanner

-- Proximity Nearby Boss Card (shows Boss icon, speed, recommended speed & Gold Coin win reward!)
local nearbyCard = Instance.new("Frame")
nearbyCard.Size = UDim2.new(0, 460, 0, 118)
nearbyCard.Position = UDim2.new(0.5, -230, 1, -136)
nearbyCard.BackgroundColor3 = Color3.fromRGB(15, 23, 42)
nearbyCard.Visible = false
nearbyCard.ZIndex = 12
nearbyCard.Parent = screenGui
addCorner(nearbyCard, 14)
local nearbyStroke = Instance.new("UIStroke")
nearbyStroke.Color = Color3.fromRGB(34, 197, 94)
nearbyStroke.Thickness = 2
nearbyStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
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
nearbyTitle.Size = UDim2.new(1, -196, 0, 26)
nearbyTitle.Position = UDim2.fromOffset(78, 10)
nearbyTitle.BackgroundTransparency = 1
nearbyTitle.TextXAlignment = Enum.TextXAlignment.Left
nearbyTitle.Font = Enum.Font.GothamBold
nearbyTitle.TextSize = 16
nearbyTitle.TextColor3 = Color3.new(1, 1, 1)
nearbyTitle.ZIndex = 13
nearbyTitle.Parent = nearbyCard

local nearbyDiffBadge = Instance.new("TextLabel")
nearbyDiffBadge.Size = UDim2.fromOffset(102, 24)
nearbyDiffBadge.Position = UDim2.new(1, -114, 0, 10)
nearbyDiffBadge.BackgroundColor3 = Color3.fromRGB(51, 65, 85)
nearbyDiffBadge.TextColor3 = Color3.new(1, 1, 1)
nearbyDiffBadge.Font = Enum.Font.GothamBold
nearbyDiffBadge.TextSize = 12
nearbyDiffBadge.ZIndex = 13
nearbyDiffBadge.Parent = nearbyCard
addCorner(nearbyDiffBadge, 6)

local nearbyStatsRow = Instance.new("Frame")
nearbyStatsRow.Size = UDim2.new(1, -90, 0, 26)
nearbyStatsRow.Position = UDim2.fromOffset(78, 39)
nearbyStatsRow.BackgroundTransparency = 1
nearbyStatsRow.ZIndex = 13
nearbyStatsRow.Parent = nearbyCard

local nearbyStatsLayout = Instance.new("UIListLayout")
nearbyStatsLayout.FillDirection = Enum.FillDirection.Horizontal
nearbyStatsLayout.VerticalAlignment = Enum.VerticalAlignment.Center
nearbyStatsLayout.SortOrder = Enum.SortOrder.LayoutOrder
nearbyStatsLayout.Padding = UDim.new(0, 12)
nearbyStatsLayout.Parent = nearbyStatsRow

local nearbyInfo = Instance.new("TextLabel")
nearbyInfo.LayoutOrder = 1
nearbyInfo.Size = UDim2.fromOffset(0, 24)
nearbyInfo.AutomaticSize = Enum.AutomaticSize.X
nearbyInfo.BackgroundTransparency = 1
nearbyInfo.TextXAlignment = Enum.TextXAlignment.Left
nearbyInfo.Font = Enum.Font.GothamBold
nearbyInfo.TextSize = 14
nearbyInfo.TextColor3 = Color3.fromRGB(203, 213, 225)
nearbyInfo.ZIndex = 13
nearbyInfo.Parent = nearbyStatsRow

local nearbyRewardBadge, nearbyRewardLbl = createCoinBadge(nearbyStatsRow, "+10", 18, 14, 13)
nearbyRewardBadge.LayoutOrder = 2

local nearbyBestBtn = Instance.new("TextButton")
nearbyBestBtn.Size = UDim2.new(0.44, 0, 0, 34)
nearbyBestBtn.Position = UDim2.new(0, 12, 1, -42)
nearbyBestBtn.BackgroundColor3 = Color3.fromRGB(51, 65, 85)
nearbyBestBtn.TextColor3 = Color3.new(1, 1, 1)
nearbyBestBtn.Font = Enum.Font.GothamBold
nearbyBestBtn.TextSize = 13
nearbyBestBtn.Text = "⚡ Equip Best [Y]"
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

-- Inventory / Contextual Shop Frame (replaces old multi-tab Menu)
local mainFrame = Instance.new("Frame")
mainFrame.Size = UDim2.new(0, 560, 0, 444)
mainFrame.Position = UDim2.new(0.5, -280, 0.5, -222)
mainFrame.BackgroundColor3 = Color3.fromRGB(15, 23, 42)
mainFrame.Visible = false
mainFrame.ZIndex = 14
mainFrame.Parent = screenGui
addCorner(mainFrame, 14)
addStroke(mainFrame, Color3.fromRGB(51, 65, 85), 1.5)

local panelHeader = Instance.new("Frame")
panelHeader.Size = UDim2.new(1, -24, 0, 38)
panelHeader.Position = UDim2.fromOffset(12, 12)
panelHeader.BackgroundTransparency = 1
panelHeader.Parent = mainFrame

local panelTitleLbl = Instance.new("TextLabel")
panelTitleLbl.Size = UDim2.new(1, -44, 1, 0)
panelTitleLbl.Position = UDim2.fromOffset(4, 0)
panelTitleLbl.BackgroundTransparency = 1
panelTitleLbl.TextXAlignment = Enum.TextXAlignment.Left
panelTitleLbl.Font = Enum.Font.GothamBold
panelTitleLbl.TextSize = 19
panelTitleLbl.TextColor3 = Color3.new(1, 1, 1)
panelTitleLbl.Text = "🐾 Inventory"
panelTitleLbl.Parent = panelHeader

local panelCloseBtn = Instance.new("TextButton")
panelCloseBtn.Size = UDim2.fromOffset(34, 34)
panelCloseBtn.Position = UDim2.new(1, -34, 0.5, -17)
panelCloseBtn.BackgroundColor3 = Color3.fromRGB(30, 41, 59)
panelCloseBtn.TextColor3 = Color3.new(1, 1, 1)
panelCloseBtn.Font = Enum.Font.GothamBold
panelCloseBtn.TextSize = 15
panelCloseBtn.Text = "X"
panelCloseBtn.Parent = panelHeader
addCorner(panelCloseBtn, 8)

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
contentLayout.SortOrder = Enum.SortOrder.LayoutOrder
contentLayout.Padding = UDim.new(0, 8)
contentLayout.Parent = contentScroll

-- Egg Inspection Modal (3x2 Picture Grid: Speed + Animal Name + Picture + Drop %)
local inspectModal = Instance.new("Frame")
inspectModal.Size = UDim2.new(0, 420, 0, 438)
inspectModal.Position = UDim2.new(0.5, -210, 0.5, -219)
inspectModal.BackgroundColor3 = Color3.fromRGB(15, 23, 42)
inspectModal.Visible = false
inspectModal.ZIndex = 20
inspectModal.Parent = screenGui
addCorner(inspectModal, 16)
local inspectStroke = Instance.new("UIStroke")
inspectStroke.Color = Color3.fromRGB(96, 165, 250)
inspectStroke.Thickness = 2
inspectStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
inspectStroke.Parent = inspectModal

local inspectEggBadge = Instance.new("Frame")
inspectEggBadge.Size = UDim2.fromOffset(28, 34)
inspectEggBadge.Position = UDim2.fromOffset(16, 13)
inspectEggBadge.BackgroundColor3 = Color3.new(1, 1, 1)
inspectEggBadge.ZIndex = 21
inspectEggBadge.Parent = inspectModal
addCorner(inspectEggBadge, 14)

local inspectHeaderRow = Instance.new("Frame")
inspectHeaderRow.Size = UDim2.new(1, -108, 0, 36)
inspectHeaderRow.Position = UDim2.fromOffset(54, 12)
inspectHeaderRow.BackgroundTransparency = 1
inspectHeaderRow.ZIndex = 21
inspectHeaderRow.Parent = inspectModal

local inspectHeaderLayout = Instance.new("UIListLayout")
inspectHeaderLayout.FillDirection = Enum.FillDirection.Horizontal
inspectHeaderLayout.VerticalAlignment = Enum.VerticalAlignment.Center
inspectHeaderLayout.SortOrder = Enum.SortOrder.LayoutOrder
inspectHeaderLayout.Padding = UDim.new(0, 10)
inspectHeaderLayout.Parent = inspectHeaderRow

local inspectTitle = Instance.new("TextLabel")
inspectTitle.LayoutOrder = 1
inspectTitle.Size = UDim2.fromOffset(0, 34)
inspectTitle.AutomaticSize = Enum.AutomaticSize.X
inspectTitle.BackgroundTransparency = 1
inspectTitle.TextXAlignment = Enum.TextXAlignment.Left
inspectTitle.Font = Enum.Font.GothamBold
inspectTitle.TextSize = 18
inspectTitle.TextColor3 = Color3.new(1, 1, 1)
inspectTitle.ZIndex = 21
inspectTitle.Parent = inspectHeaderRow

local inspectPriceBadge, inspectPriceLbl = createCoinBadge(inspectHeaderRow, "100", 20, 16, 21)
inspectPriceBadge.LayoutOrder = 2

local inspectFreeTag = Instance.new("TextLabel")
inspectFreeTag.LayoutOrder = 3
inspectFreeTag.Size = UDim2.fromOffset(0, 28)
inspectFreeTag.AutomaticSize = Enum.AutomaticSize.X
inspectFreeTag.BackgroundTransparency = 1
inspectFreeTag.Font = Enum.Font.GothamBold
inspectFreeTag.TextSize = 15
inspectFreeTag.TextColor3 = Color3.fromRGB(74, 222, 128)
inspectFreeTag.Text = "🎁 FREE"
inspectFreeTag.Visible = false
inspectFreeTag.ZIndex = 21
inspectFreeTag.Parent = inspectHeaderRow

local inspectClose = Instance.new("TextButton")
inspectClose.Size = UDim2.fromOffset(32, 32)
inspectClose.Position = UDim2.new(1, -44, 0, 14)
inspectClose.BackgroundColor3 = Color3.fromRGB(30, 41, 59)
inspectClose.TextColor3 = Color3.new(1, 1, 1)
inspectClose.Font = Enum.Font.GothamBold
inspectClose.TextSize = 14
inspectClose.Text = "X"
inspectClose.ZIndex = 21
inspectClose.Parent = inspectModal
addCorner(inspectClose, 8)

-- 3x2 Picture Grid for the 6 animals inside the egg
local inspectGrid = Instance.new("Frame")
inspectGrid.Size = UDim2.new(1, -32, 0, 298)
inspectGrid.Position = UDim2.fromOffset(16, 60)
inspectGrid.BackgroundTransparency = 1
inspectGrid.ZIndex = 21
inspectGrid.Parent = inspectModal

local inspectGridLayout = Instance.new("UIGridLayout")
inspectGridLayout.CellSize = UDim2.fromOffset(122, 142)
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
inspectOpenBtn.Text = ""
inspectOpenBtn.ZIndex = 21
inspectOpenBtn.Parent = inspectModal
addCorner(inspectOpenBtn, 10)

local inspectOpenRow = Instance.new("Frame")
inspectOpenRow.Size = UDim2.fromScale(1, 1)
inspectOpenRow.BackgroundTransparency = 1
inspectOpenRow.ZIndex = 22
inspectOpenRow.Parent = inspectOpenBtn

local inspectOpenLayout = Instance.new("UIListLayout")
inspectOpenLayout.FillDirection = Enum.FillDirection.Horizontal
inspectOpenLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
inspectOpenLayout.VerticalAlignment = Enum.VerticalAlignment.Center
inspectOpenLayout.SortOrder = Enum.SortOrder.LayoutOrder
inspectOpenLayout.Padding = UDim.new(0, 8)
inspectOpenLayout.Parent = inspectOpenRow

local inspectOpenTxt = Instance.new("TextLabel")
inspectOpenTxt.LayoutOrder = 1
inspectOpenTxt.Size = UDim2.fromOffset(0, 32)
inspectOpenTxt.AutomaticSize = Enum.AutomaticSize.X
inspectOpenTxt.BackgroundTransparency = 1
inspectOpenTxt.Font = Enum.Font.GothamBold
inspectOpenTxt.TextSize = 16
inspectOpenTxt.TextColor3 = Color3.new(1, 1, 1)
inspectOpenTxt.Text = "🥚 Open"
inspectOpenTxt.ZIndex = 22
inspectOpenTxt.Parent = inspectOpenRow

local inspectOpenCoinBadge, inspectOpenCoinLbl = createCoinBadge(inspectOpenRow, "100", 20, 16, 22)
inspectOpenCoinBadge.LayoutOrder = 2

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

local hatchPortraitHost = Instance.new("Frame")
hatchPortraitHost.Size = UDim2.fromOffset(74, 74)
hatchPortraitHost.Position = UDim2.new(0.5, -37, 0, 14)
hatchPortraitHost.BackgroundTransparency = 1
hatchPortraitHost.ZIndex = 31
hatchPortraitHost.Parent = hatchModal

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
hatchEquipBtn.Text = "+ Equip"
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
hatchCloseBtn.Text = "X"
hatchCloseBtn.ZIndex = 31
hatchCloseBtn.Parent = hatchModal
addCorner(hatchCloseBtn, 8)

local renderContent: () -> ()
local toastSeq = 0

local function showResultToast(msg: string, color: Color3, showCoin: boolean?)
	toastSeq += 1
	local mySeq = toastSeq
	raceBannerCoinIcon.Visible = (showCoin == true)
	raceBannerLabel.Text = msg
	raceBannerLabel.TextColor3 = color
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
	hudCoinsLbl.Text = formatNumber(currentState.coins or 0)
	hudSpeedLbl.Text = formatNumber(getPlayerSpeed())
	hudLuckLbl.Text = string.format("+%d%%", getLuckBonus())
end

local function updateNearbyCard()
	if isCurrentlyRacing or mainFrame.Visible or inspectModal.Visible or hatchModal.Visible or codeModal.Visible or not nearbyBossId then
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
	nearbyInfo.Text = string.format("⚡ %d   🎯 Rec %d+", boss.speed, boss.recommendedSpeed)
	nearbyRewardLbl.Text = "+" .. formatNumber(boss.reward)
	nearbyCard.Visible = true
end

-- Step 1 Egg Inspection Modal: Speed + Animal Name + Picture + Drop %
local function openInspectModal(eggId: string)
	local egg = GameConfig.FindEgg(eggId)
	if not egg then
		return
	end
	codeModal.Visible = false
	inspectedEggId = eggId
	local isFree = (egg.id == "common" and (currentState.freeCommonEggs or 0) > 0)
	local luck = getLuckBonus()
	local chances = GameConfig.GetEffectiveChances(egg, luck)
	local shortName = string.gsub(egg.name, " Egg$", "")

	inspectStroke.Color = egg.isBlackAndWhite and Color3.fromRGB(248, 250, 252) or egg.color
	applySwatchColor(inspectEggBadge, egg.color, egg.isBlackAndWhite)
	inspectTitle.Text = shortName

	if isFree then
		inspectPriceBadge.Visible = false
		inspectFreeTag.Visible = true
		inspectOpenTxt.Text = "🥚 Open  (FREE)"
		inspectOpenCoinBadge.Visible = false
		inspectOpenBtn.BackgroundColor3 = Color3.fromRGB(34, 197, 94)
	else
		inspectPriceBadge.Visible = true
		inspectPriceLbl.Text = formatNumber(egg.price)
		inspectFreeTag.Visible = false
		inspectOpenTxt.Text = "🥚 Open"
		inspectOpenCoinBadge.Visible = true
		inspectOpenCoinLbl.Text = formatNumber(egg.price)
		inspectOpenBtn.BackgroundColor3 = Color3.fromRGB(37, 99, 235)
	end

	clearChildrenKeepLayout(inspectGrid)
	for i, animal in ipairs(egg.animals) do
		local card = Instance.new("Frame")
		card.BackgroundColor3 = Color3.fromRGB(30, 41, 59)
		card.LayoutOrder = i
		card.ZIndex = 22
		card.Parent = inspectGrid
		addCorner(card, 12)
		addStroke(card, i == 6 and Color3.fromRGB(250, 204, 21) or Color3.fromRGB(51, 65, 85), i == 6 and 2 or 1)

		-- Speed bonus on top of the pet name
		local spdLbl = Instance.new("TextLabel")
		spdLbl.Size = UDim2.new(1, -8, 0, 17)
		spdLbl.Position = UDim2.fromOffset(4, 5)
		spdLbl.BackgroundTransparency = 1
		spdLbl.Font = Enum.Font.GothamBold
		spdLbl.TextSize = 12
		spdLbl.TextColor3 = Color3.fromRGB(125, 211, 252)
		spdLbl.Text = "⚡ +" .. formatNumber(animal.speed)
		spdLbl.ZIndex = 23
		spdLbl.Parent = card

		-- Animal name below speed, on top of its picture/icon
		local nameLbl = Instance.new("TextLabel")
		nameLbl.Size = UDim2.new(1, -8, 0, 18)
		nameLbl.Position = UDim2.fromOffset(4, 22)
		nameLbl.BackgroundTransparency = 1
		nameLbl.Font = Enum.Font.GothamBold
		nameLbl.TextSize = 13
		nameLbl.TextTruncate = Enum.TextTruncate.AtEnd
		nameLbl.TextColor3 = i == 6 and Color3.fromRGB(250, 204, 21) or Color3.fromRGB(248, 250, 252)
		nameLbl.Text = animal.name
		nameLbl.ZIndex = 23
		nameLbl.Parent = card

		-- Distinct, name-accurate illustrated animal portrait
		local pic = AnimalIcons.CreatePortrait(card, animal.name, 52, 23)
		pic.Position = UDim2.new(0.5, -26, 0, 42)

		-- Drop percentage
		local boosted = (luck > 0 and chances[i] > animal.chance + 0.0001)
		local pctLbl = Instance.new("TextLabel")
		pctLbl.Size = UDim2.new(1, -8, 0, 20)
		pctLbl.Position = UDim2.fromOffset(4, boosted and 98 or 108)
		pctLbl.BackgroundTransparency = 1
		pctLbl.Font = Enum.Font.GothamBold
		pctLbl.TextSize = 15
		pctLbl.TextColor3 = i == 6 and Color3.fromRGB(250, 204, 21) or Color3.fromRGB(203, 213, 225)
		pctLbl.Text = tostring(animal.chance) .. "%"
		pctLbl.ZIndex = 23
		pctLbl.Parent = card

		if boosted then
			local luckLbl = Instance.new("TextLabel")
			luckLbl.Size = UDim2.new(1, -8, 0, 17)
			luckLbl.Position = UDim2.fromOffset(4, 119)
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

	if activeTab == "inventory" then
		panelTitleLbl.Text = "🐾 Inventory"
	elseif activeTab == "trails" then
		panelTitleLbl.Text = "✨ Trail Shop"
	elseif activeTab == "robux_shop" then
		panelTitleLbl.Text = "\u{E002} Robux Dragons"
	elseif activeTab == "race" then
		panelTitleLbl.Text = "🏁 Boss Race"
	else
		panelTitleLbl.Text = "🥚 Eggs"
	end

	clearChildrenKeepLayout(contentScroll)

	if activeTab == "race" then
		local playerSpeed = getPlayerSpeed()
		local chosenBoss = selectedBossId and GameConfig.FindBoss(selectedBossId) or nil

		if chosenBoss then
			local detailCard = Instance.new("Frame")
			detailCard.LayoutOrder = 1
			detailCard.Size = UDim2.new(1, 0, 0, 118)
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
			headerLbl.Position = UDim2.fromOffset(76, 10)
			headerLbl.BackgroundTransparency = 1
			headerLbl.TextXAlignment = Enum.TextXAlignment.Left
			headerLbl.Font = Enum.Font.GothamBold
			headerLbl.TextSize = 16
			headerLbl.TextColor3 = Color3.new(1, 1, 1)
			headerLbl.Text = chosenBoss.title
			headerLbl.Parent = detailCard

			local diffBadge = Instance.new("TextLabel")
			diffBadge.Size = UDim2.fromOffset(102, 24)
			diffBadge.Position = UDim2.new(1, -114, 0, 10)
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
			local detailStatsRow = Instance.new("Frame")
			detailStatsRow.Size = UDim2.new(1, -90, 0, 26)
			detailStatsRow.Position = UDim2.fromOffset(76, 38)
			detailStatsRow.BackgroundTransparency = 1
			detailStatsRow.Parent = detailCard

			local detailStatsLayout = Instance.new("UIListLayout")
			detailStatsLayout.FillDirection = Enum.FillDirection.Horizontal
			detailStatsLayout.VerticalAlignment = Enum.VerticalAlignment.Center
			detailStatsLayout.SortOrder = Enum.SortOrder.LayoutOrder
			detailStatsLayout.Padding = UDim.new(0, 14)
			detailStatsLayout.Parent = detailStatsRow

			local statsInfo = Instance.new("TextLabel")
			statsInfo.LayoutOrder = 1
			statsInfo.Size = UDim2.fromOffset(0, 24)
			statsInfo.AutomaticSize = Enum.AutomaticSize.X
			statsInfo.BackgroundTransparency = 1
			statsInfo.TextXAlignment = Enum.TextXAlignment.Left
			statsInfo.Font = Enum.Font.GothamBold
			statsInfo.TextSize = 14
			statsInfo.TextColor3 = ready and Color3.fromRGB(74, 222, 128) or Color3.fromRGB(251, 191, 36)
			statsInfo.Text = string.format("⚡ %d   🎯 Rec %d+", chosenBoss.speed, chosenBoss.recommendedSpeed)
			statsInfo.Parent = detailStatsRow

			local detailCoinBadge = createCoinBadge(detailStatsRow, "+" .. formatNumber(chosenBoss.reward), 18, 14, 3)
			detailCoinBadge.LayoutOrder = 2

			local bestBtn = Instance.new("TextButton")
			bestBtn.Size = UDim2.new(0.45, 0, 0, 34)
			bestBtn.Position = UDim2.new(0, 12, 1, -42)
			bestBtn.BackgroundColor3 = Color3.fromRGB(51, 65, 85)
			bestBtn.TextColor3 = Color3.new(1, 1, 1)
			bestBtn.Font = Enum.Font.GothamBold
			bestBtn.TextSize = 13
			bestBtn.Text = "⚡ Equip Best"
			bestBtn.Parent = detailCard
			addCorner(bestBtn, 8)
			bestBtn.MouseButton1Click:Connect(function()
				ActionRF:InvokeServer("EquipBest")
				showResultToast("⚡ Best pets equipped!", Color3.fromRGB(147, 197, 253), false)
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

		for bIdx, boss in ipairs(GameConfig.BOSSES) do
			local isSelected = (boss.id == selectedBossId)
			local beaten = currentState.beatenBosses and currentState.beatenBosses[tostring(boss.id)]

			local card = Instance.new("TextButton")
			card.LayoutOrder = bIdx + 1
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
			leftLbl.Size = UDim2.new(0.32, 0, 1, 0)
			leftLbl.Position = UDim2.fromOffset(52, 0)
			leftLbl.BackgroundTransparency = 1
			leftLbl.TextXAlignment = Enum.TextXAlignment.Left
			leftLbl.Font = Enum.Font.GothamBold
			leftLbl.TextSize = 14
			leftLbl.TextColor3 = Color3.new(1, 1, 1)
			leftLbl.Text = boss.difficulty .. (beaten and " ✅" or "")
			leftLbl.Parent = card

			local rightRow = Instance.new("Frame")
			rightRow.Size = UDim2.new(0.58, -12, 1, 0)
			rightRow.Position = UDim2.new(0.42, 0, 0, 0)
			rightRow.BackgroundTransparency = 1
			rightRow.Parent = card

			local rightLayout = Instance.new("UIListLayout")
			rightLayout.FillDirection = Enum.FillDirection.Horizontal
			rightLayout.HorizontalAlignment = Enum.HorizontalAlignment.Right
			rightLayout.VerticalAlignment = Enum.VerticalAlignment.Center
			rightLayout.SortOrder = Enum.SortOrder.LayoutOrder
			rightLayout.Padding = UDim.new(0, 12)
			rightLayout.Parent = rightRow

			local spdLbl = Instance.new("TextLabel")
			spdLbl.LayoutOrder = 1
			spdLbl.Size = UDim2.fromOffset(0, 24)
			spdLbl.AutomaticSize = Enum.AutomaticSize.X
			spdLbl.BackgroundTransparency = 1
			spdLbl.Font = Enum.Font.GothamBold
			spdLbl.TextSize = 12
			spdLbl.TextColor3 = Color3.fromRGB(203, 213, 225)
			spdLbl.Text = string.format("⚡ %d   🎯 %d+", boss.speed, boss.recommendedSpeed)
			spdLbl.Parent = rightRow

			local rowCoinBadge = createCoinBadge(rightRow, "+" .. formatNumber(boss.reward), 17, 13, 3)
			rowCoinBadge.LayoutOrder = 2

			card.MouseButton1Click:Connect(function()
				selectedBossId = boss.id
				renderContent()
			end)
		end

	elseif activeTab == "eggs" then
		for eIdx, egg in ipairs(GameConfig.EGGS) do
			local isFree = (egg.id == "common" and (currentState.freeCommonEggs or 0) > 0)
			local shortName = string.gsub(egg.name, " Egg$", "")

			local row = Instance.new("Frame")
			row.LayoutOrder = eIdx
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
			nameLbl.Size = UDim2.new(0, 112, 1, 0)
			nameLbl.Position = UDim2.fromOffset(48, 0)
			nameLbl.BackgroundTransparency = 1
			nameLbl.TextXAlignment = Enum.TextXAlignment.Left
			nameLbl.Font = Enum.Font.GothamBold
			nameLbl.TextSize = 14
			nameLbl.TextColor3 = Color3.new(1, 1, 1)
			nameLbl.Text = shortName
			nameLbl.Parent = row

			-- Visual row of 6 distinct illustrated animal portraits inside the egg
			local previewRow = Instance.new("Frame")
			previewRow.Size = UDim2.new(1, -286, 1, 0)
			previewRow.Position = UDim2.fromOffset(158, 0)
			previewRow.BackgroundTransparency = 1
			previewRow.Parent = row

			local previewLayout = Instance.new("UIListLayout")
			previewLayout.FillDirection = Enum.FillDirection.Horizontal
			previewLayout.VerticalAlignment = Enum.VerticalAlignment.Center
			previewLayout.SortOrder = Enum.SortOrder.LayoutOrder
			previewLayout.Padding = UDim.new(0, 4)
			previewLayout.Parent = previewRow

			for aIdx, a in ipairs(egg.animals) do
				local mini = AnimalIcons.CreatePortrait(previewRow, a.name, 26, 3)
				mini.LayoutOrder = aIdx
			end

			local viewBtn = Instance.new("TextButton")
			viewBtn.Size = UDim2.fromOffset(116, 36)
			viewBtn.Position = UDim2.new(1, -126, 0.5, -18)
			viewBtn.BackgroundColor3 = isFree and Color3.fromRGB(34, 197, 94) or Color3.fromRGB(37, 99, 235)
			viewBtn.TextColor3 = Color3.new(1, 1, 1)
			viewBtn.Font = Enum.Font.GothamBold
			viewBtn.TextSize = 13
			viewBtn.Text = isFree and "🎁 FREE" or ""
			viewBtn.Parent = row
			addCorner(viewBtn, 8)
			if not isFree then
				local btnInner = Instance.new("Frame")
				btnInner.Size = UDim2.fromScale(1, 1)
				btnInner.BackgroundTransparency = 1
				btnInner.Parent = viewBtn
				local bLayout = Instance.new("UIListLayout")
				bLayout.FillDirection = Enum.FillDirection.Horizontal
				bLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
				bLayout.VerticalAlignment = Enum.VerticalAlignment.Center
				bLayout.Parent = btnInner
				createCoinBadge(btnInner, formatNumber(egg.price), 18, 14, 3)
			end
			viewBtn.MouseButton1Click:Connect(function()
				openInspectModal(egg.id)
			end)
		end

	elseif activeTab == "trails" then
		if currentState.equippedTrailId then
			local uneqBtn = Instance.new("TextButton")
			uneqBtn.LayoutOrder = 1
			uneqBtn.Size = UDim2.new(1, 0, 0, 34)
			uneqBtn.BackgroundColor3 = Color3.fromRGB(51, 65, 85)
			uneqBtn.TextColor3 = Color3.new(1, 1, 1)
			uneqBtn.Font = Enum.Font.GothamBold
			uneqBtn.TextSize = 13
			uneqBtn.Text = "Unequip Trail"
			uneqBtn.Parent = contentScroll
			addCorner(uneqBtn, 8)
			uneqBtn.MouseButton1Click:Connect(function()
				ActionRF:InvokeServer("EquipTrail", "")
			end)
		end

		for tIdx, trail in ipairs(GameConfig.TRAILS) do
			local owned = hasTrail(trail.id)
			local equipped = (currentState.equippedTrailId == trail.id)

			local row = Instance.new("Frame")
			row.LayoutOrder = tIdx + 1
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
			lbl.Size = UDim2.new(1, -214, 1, 0)
			lbl.Position = UDim2.fromOffset(86, 0)
			lbl.BackgroundTransparency = 1
			lbl.TextXAlignment = Enum.TextXAlignment.Left
			lbl.Font = Enum.Font.GothamBold
			lbl.TextSize = 14
			lbl.TextColor3 = Color3.new(1, 1, 1)
			lbl.Text = string.format("%s   🍀 +%d%%", trail.rarity, trail.luckBonus)
			lbl.Parent = row

			local btn = Instance.new("TextButton")
			btn.Size = UDim2.fromOffset(116, 34)
			btn.Position = UDim2.new(1, -126, 0.5, -17)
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
				btn.Text = ""
				local btnInner = Instance.new("Frame")
				btnInner.Size = UDim2.fromScale(1, 1)
				btnInner.BackgroundTransparency = 1
				btnInner.Parent = btn
				local bLayout = Instance.new("UIListLayout")
				bLayout.FillDirection = Enum.FillDirection.Horizontal
				bLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
				bLayout.VerticalAlignment = Enum.VerticalAlignment.Center
				bLayout.Parent = btnInner
				createCoinBadge(btnInner, formatNumber(trail.price), 17, 13, 3)

				btn.MouseButton1Click:Connect(function()
					local res = ActionRF:InvokeServer("BuyTrail", trail.id)
					if res and not res.ok then
						showResultToast("Not enough coins!", Color3.fromRGB(248, 113, 113), true)
					end
				end)
			end
		end

	elseif activeTab == "inventory" then
		local totalEq = getTotalEquipped()
		local maxEq = getMaxEquipped()
		local atMax = (totalEq >= maxEq)
		local hasExtra = (currentState.hasExtraPetSlot == true)

		local capBar = Instance.new("Frame")
		capBar.LayoutOrder = 1
		capBar.Size = UDim2.new(1, 0, 0, 42)
		capBar.BackgroundColor3 = Color3.fromRGB(30, 41, 59)
		capBar.Parent = contentScroll
		addCorner(capBar, 8)
		addStroke(capBar, atMax and Color3.fromRGB(250, 204, 21) or Color3.fromRGB(51, 65, 85), 1.5)

		local capLbl = Instance.new("TextLabel")
		capLbl.Size = UDim2.new(0.48, 0, 1, 0)
		capLbl.Position = UDim2.fromOffset(12, 0)
		capLbl.BackgroundTransparency = 1
		capLbl.TextXAlignment = Enum.TextXAlignment.Left
		capLbl.Font = Enum.Font.GothamBold
		capLbl.TextSize = 14
		capLbl.TextColor3 = atMax and Color3.fromRGB(250, 204, 21) or Color3.fromRGB(248, 250, 252)
		capLbl.Text = string.format(
			"🐾 Equipped: %d / %d%s",
			totalEq,
			maxEq,
			atMax and " (MAX)" or ""
		)
		capLbl.Parent = capBar

		if hasExtra then
			local unlockedBadge = Instance.new("TextLabel")
			unlockedBadge.Size = UDim2.fromOffset(156, 28)
			unlockedBadge.Position = UDim2.new(1, -164, 0.5, -14)
			unlockedBadge.BackgroundColor3 = Color3.fromRGB(202, 138, 4)
			unlockedBadge.TextColor3 = Color3.new(1, 1, 1)
			unlockedBadge.Font = Enum.Font.GothamBold
			unlockedBadge.TextSize = 12
			unlockedBadge.Text = "⭐ 10 Slots Active"
			unlockedBadge.Parent = capBar
			addCorner(unlockedBadge, 7)
		else
			local robuxBtn = Instance.new("TextButton")
			robuxBtn.Size = UDim2.fromOffset(224, 30)
			robuxBtn.Position = UDim2.new(1, -232, 0.5, -15)
			robuxBtn.BackgroundColor3 = Color3.fromRGB(22, 163, 74)
			robuxBtn.TextColor3 = Color3.new(1, 1, 1)
			robuxBtn.Font = Enum.Font.GothamBold
			robuxBtn.TextSize = 13
			robuxBtn.Text = string.format("+10th Pet Slot  \u{E002} %d", GameConfig.EXTRA_SLOT_ROBUX_PRICE)
			robuxBtn.Parent = capBar
			addCorner(robuxBtn, 7)
			addStroke(robuxBtn, Color3.fromRGB(134, 239, 172), 1)
			robuxBtn.MouseButton1Click:Connect(function()
				local res = ActionRF:InvokeServer("BuyExtraPetSlot")
				if res and res.unlocked then
					showResultToast("⭐ 10 Pet Slots unlocked!", Color3.fromRGB(74, 222, 128), false)
				elseif res and not res.ok and res.message then
					showResultToast(res.message, Color3.fromRGB(248, 113, 113), false)
				end
			end)
		end

		local topRow = Instance.new("Frame")
		topRow.LayoutOrder = 2
		topRow.Size = UDim2.new(1, 0, 0, 40)
		topRow.BackgroundTransparency = 1
		topRow.Parent = contentScroll

		local bestBtn = Instance.new("TextButton")
		bestBtn.Size = UDim2.new(0.56, 0, 1, 0)
		bestBtn.BackgroundColor3 = Color3.fromRGB(34, 197, 94)
		bestBtn.TextColor3 = Color3.new(1, 1, 1)
		bestBtn.Font = Enum.Font.GothamBold
		bestBtn.TextSize = 14
		bestBtn.Text = "⚡ Equip Best"
		bestBtn.Parent = topRow
		addCorner(bestBtn, 8)
		bestBtn.MouseButton1Click:Connect(function()
			ActionRF:InvokeServer("EquipBest")
			showResultToast("⚡ Best pets equipped!", Color3.fromRGB(147, 197, 253), false)
		end)

		local clearBtn = Instance.new("TextButton")
		clearBtn.Size = UDim2.new(0.41, 0, 1, 0)
		clearBtn.Position = UDim2.new(0.59, 0, 0, 0)
		clearBtn.BackgroundColor3 = Color3.fromRGB(51, 65, 85)
		clearBtn.TextColor3 = Color3.new(1, 1, 1)
		clearBtn.Font = Enum.Font.GothamBold
		clearBtn.TextSize = 13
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
			empty.LayoutOrder = 3
			empty.Size = UDim2.new(1, 0, 0, 64)
			empty.BackgroundTransparency = 1
			empty.Font = Enum.Font.GothamBold
			empty.TextSize = 18
			empty.TextColor3 = Color3.fromRGB(148, 163, 184)
			empty.Text = "🥚  ->  🐾"
			empty.Parent = contentScroll
		else
			for pIdx, item in ipairs(ownedList) do
				local row = Instance.new("Frame")
				row.LayoutOrder = pIdx + 2
				row.Size = UDim2.new(1, 0, 0, 50)
				row.BackgroundColor3 = Color3.fromRGB(30, 41, 59)
				row.Parent = contentScroll
				addCorner(row, 10)

				local pic = Instance.new("Frame")
				pic.Size = UDim2.fromOffset(38, 38)
				pic.Position = UDim2.fromOffset(8, 6)
				pic.Parent = row
				addCorner(pic, 8)
				applySwatchColor(pic, item.meta.eggColor, item.meta.eggId == "secret", item.meta.isPrismatic == true)
				if item.meta.eggId == "secret" then
					addStroke(pic, Color3.fromRGB(248, 250, 252), 1)
				elseif item.meta.robuxOnly then
					addStroke(pic, item.meta.accent or Color3.fromRGB(250, 204, 21), 1.5)
				end
				local portrait = AnimalIcons.CreatePortrait(pic, item.meta.name, 32, 3)
				portrait.AnchorPoint = Vector2.new(0.5, 0.5)
				portrait.Position = UDim2.fromScale(0.5, 0.5)

				local lbl = Instance.new("TextLabel")
				lbl.Size = UDim2.new(1, -210, 1, 0)
				lbl.Position = UDim2.fromOffset(54, 0)
				lbl.BackgroundTransparency = 1
				lbl.TextXAlignment = Enum.TextXAlignment.Left
				lbl.TextTruncate = Enum.TextTruncate.AtEnd
				lbl.Font = Enum.Font.GothamBold
				lbl.TextSize = 13
				lbl.TextColor3 = item.meta.isPrismatic and Color3.fromRGB(254, 240, 138) or Color3.new(1, 1, 1)
				lbl.Text = string.format("%s  ⚡+%s  🐾%d/%d", item.meta.name, formatComma(item.meta.speed), item.eq, item.owned)
				lbl.Parent = row

				local delBtn = Instance.new("TextButton")
				delBtn.Size = UDim2.fromOffset(44, 32)
				delBtn.Position = UDim2.new(1, -146, 0.5, -16)
				delBtn.BackgroundColor3 = Color3.fromRGB(185, 28, 28)
				delBtn.TextColor3 = Color3.new(1, 1, 1)
				delBtn.Font = Enum.Font.GothamBold
				delBtn.TextSize = 12
				delBtn.Text = "Del"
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
				minusBtn.Text = "-"
				minusBtn.Parent = row
				addCorner(minusBtn, 7)
				minusBtn.MouseButton1Click:Connect(function()
					ActionRF:InvokeServer("UnequipCompanion", item.meta.key)
				end)

				local canEquipMore = (not atMax) and (item.eq < item.owned)
				local eqBtn = Instance.new("TextButton")
				eqBtn.Size = UDim2.fromOffset(42, 32)
				eqBtn.Position = UDim2.new(1, -50, 0.5, -16)
				eqBtn.BackgroundColor3 = canEquipMore and Color3.fromRGB(37, 99, 235) or Color3.fromRGB(51, 65, 85)
				eqBtn.TextColor3 = canEquipMore and Color3.new(1, 1, 1) or Color3.fromRGB(148, 163, 184)
				eqBtn.Font = Enum.Font.GothamBold
				eqBtn.TextSize = 18
				eqBtn.Text = "+"
				eqBtn.Parent = row
				addCorner(eqBtn, 7)
				eqBtn.MouseButton1Click:Connect(function()
					local res = ActionRF:InvokeServer("EquipCompanion", item.meta.key)
					if res and not res.ok then
						showResultToast(string.format("🐾 Max %d/%d pets equipped!", maxEq, maxEq), Color3.fromRGB(250, 204, 21), false)
					end
				end)
			end
		end

	elseif activeTab == "robux_shop" then
		for dIdx, pet in ipairs(GameConfig.ROBUX_PETS) do
			local ownedCnt = (currentState.inventory and currentState.inventory[pet.key]) or 0
			local isUltra = (pet.isPrismatic == true)

			local card = Instance.new("Frame")
			card.LayoutOrder = dIdx
			card.Size = UDim2.new(1, 0, 0, 68)
			card.BackgroundColor3 = isUltra and Color3.fromRGB(32, 28, 52) or Color3.fromRGB(30, 41, 59)
			card.Parent = contentScroll
			addCorner(card, 12)
			addStroke(card, isUltra and Color3.fromRGB(250, 204, 21) or pet.eggColor, isUltra and 2 or 1.5)

			local pic = Instance.new("Frame")
			pic.Size = UDim2.fromOffset(52, 52)
			pic.Position = UDim2.fromOffset(8, 8)
			pic.Parent = card
			addCorner(pic, 10)
			applySwatchColor(pic, pet.eggColor, false, isUltra)
			addStroke(pic, pet.accent or Color3.fromRGB(250, 204, 21), 1.5)

			local portrait = AnimalIcons.CreatePortrait(pic, pet.name, 46, 3)
			portrait.AnchorPoint = Vector2.new(0.5, 0.5)
			portrait.Position = UDim2.fromScale(0.5, 0.5)

			local nameLbl = Instance.new("TextLabel")
			nameLbl.Size = UDim2.new(1, -214, 0, 24)
			nameLbl.Position = UDim2.fromOffset(70, 9)
			nameLbl.BackgroundTransparency = 1
			nameLbl.TextXAlignment = Enum.TextXAlignment.Left
			nameLbl.TextTruncate = Enum.TextTruncate.AtEnd
			nameLbl.Font = Enum.Font.GothamBlack
			nameLbl.TextSize = 15
			nameLbl.TextColor3 = isUltra and Color3.fromRGB(254, 240, 138) or Color3.new(1, 1, 1)
			nameLbl.Text = pet.name .. (ownedCnt > 0 and string.format("  (x%d)", ownedCnt) or "")
			nameLbl.Parent = card

			local spdLbl = Instance.new("TextLabel")
			spdLbl.Size = UDim2.new(1, -214, 0, 22)
			spdLbl.Position = UDim2.fromOffset(70, 35)
			spdLbl.BackgroundTransparency = 1
			spdLbl.TextXAlignment = Enum.TextXAlignment.Left
			spdLbl.Font = Enum.Font.GothamBold
			spdLbl.TextSize = 14
			spdLbl.TextColor3 = Color3.fromRGB(125, 211, 252)
			spdLbl.Text = string.format("⚡ +%s Speed", formatComma(pet.speed))
			spdLbl.Parent = card

			local buyBtn = Instance.new("TextButton")
			buyBtn.Size = UDim2.fromOffset(128, 42)
			buyBtn.Position = UDim2.new(1, -138, 0.5, -21)
			buyBtn.BackgroundColor3 = Color3.fromRGB(22, 163, 74)
			buyBtn.TextColor3 = Color3.new(1, 1, 1)
			buyBtn.Font = Enum.Font.GothamBlack
			buyBtn.TextSize = 15
			buyBtn.Text = string.format("\u{E002} %s", formatComma(pet.robuxPrice))
			buyBtn.Parent = card
			addCorner(buyBtn, 9)
			addStroke(buyBtn, isUltra and Color3.fromRGB(250, 204, 21) or Color3.fromRGB(134, 239, 172), 1.5)
			buyBtn.MouseButton1Click:Connect(function()
				local res = ActionRF:InvokeServer("BuyRobuxPet", pet.id)
				if res and res.unlocked and res.animal then
					lastHatchedKey = res.key
					lastOpenedEggId = nil
					clearChildrenKeepLayout(hatchPortraitHost)
					AnimalIcons.CreatePortrait(hatchPortraitHost, res.animal.name, 74, 31)
					hatchTitle.Text = res.animal.name .. " ✨"
					hatchSub.Text = string.format("\u{E002} DRAGON   ⚡ +%s", formatComma(res.animal.speed))
					hatchAgainBtn.Visible = false
					hatchModal.Visible = true
					updateNearbyCard()
				elseif res and not res.ok and res.message then
					showResultToast(res.message, Color3.fromRGB(248, 113, 113), false)
				end
			end)
		end
	end
end

local function closeMainPanel()
	panelOpen = false
	mainFrame.Visible = false
	GuiService.SelectedObject = nil
	updateNearbyCard()
end

local function openPanelView(viewId: string)
	activeTab = viewId
	panelOpen = true
	mainFrame.Visible = true
	inspectModal.Visible = false
	hatchModal.Visible = false
	codeModal.Visible = false
	renderContent()
end

inventoryBtn.MouseButton1Click:Connect(function()
	if isCurrentlyRacing then
		return
	end
	if panelOpen and activeTab == "inventory" then
		closeMainPanel()
	else
		openPanelView("inventory")
	end
end)

robuxShopBtn.MouseButton1Click:Connect(function()
	if isCurrentlyRacing then
		return
	end
	if panelOpen and activeTab == "robux_shop" then
		closeMainPanel()
	else
		openPanelView("robux_shop")
	end
end)

local function submitSecretCode()
	local res = ActionRF:InvokeServer("RedeemCode", codeInput.Text)
	if res and res.ok and res.animal then
		codeModal.Visible = false
		codeInput.Text = ""
		lastHatchedKey = res.key
		lastOpenedEggId = nil
		clearChildrenKeepLayout(hatchPortraitHost)
		AnimalIcons.CreatePortrait(hatchPortraitHost, res.animal.name, 74, 31)
		hatchTitle.Text = res.animal.name .. " ✨"
		hatchSub.Text = string.format("⭐ EXCLUSIVE   ⚡ +%s", formatNumber(res.animal.speed))
		hatchAgainBtn.Visible = false
		hatchModal.Visible = true
		updateNearbyCard()
		if UserInputService.GamepadEnabled then
			GuiService.SelectedObject = hatchEquipBtn
		end
	elseif res and res.message then
		showResultToast(res.message, Color3.fromRGB(248, 113, 113), false)
	end
end

codeBtn.MouseButton1Click:Connect(function()
	if isCurrentlyRacing then
		return
	end
	if codeModal.Visible then
		codeModal.Visible = false
		GuiService.SelectedObject = nil
		updateNearbyCard()
	else
		panelOpen = false
		mainFrame.Visible = false
		inspectModal.Visible = false
		hatchModal.Visible = false
		codeModal.Visible = true
		updateNearbyCard()
		codeInput:CaptureFocus()
	end
end)

codeCloseBtn.MouseButton1Click:Connect(function()
	codeModal.Visible = false
	GuiService.SelectedObject = nil
	updateNearbyCard()
end)

codeRedeemBtn.MouseButton1Click:Connect(submitSecretCode)

codeInput.FocusLost:Connect(function(enterPressed)
	if enterPressed and codeModal.Visible then
		submitSecretCode()
	end
end)

panelCloseBtn.MouseButton1Click:Connect(function()
	closeMainPanel()
end)

nearbyBestBtn.MouseButton1Click:Connect(function()
	ActionRF:InvokeServer("EquipBest")
	showResultToast("⚡ Best pets equipped!", Color3.fromRGB(147, 197, 253), false)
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
		clearChildrenKeepLayout(hatchPortraitHost)
		AnimalIcons.CreatePortrait(hatchPortraitHost, res.animal.name, 74, 31)
		hatchTitle.Text = res.animal.name .. (res.isNew and " ✨" or "")
		hatchSub.Text = string.format("🎯 %s%%   ⚡ +%d", tostring(res.animal.chance), res.animal.speed)
		hatchAgainBtn.Visible = true
		hatchModal.Visible = true
		if UserInputService.GamepadEnabled then
			GuiService.SelectedObject = hatchEquipBtn
		end
	elseif res and res.message then
		showResultToast("Not enough coins!", Color3.fromRGB(248, 113, 113), true)
	end
end)

hatchEquipBtn.MouseButton1Click:Connect(function()
	if lastHatchedKey then
		local res = ActionRF:InvokeServer("EquipCompanion", lastHatchedKey)
		if res and not res.ok then
			local maxEq = getMaxEquipped()
			showResultToast(string.format("🐾 Max %d/%d pets equipped!", maxEq, maxEq), Color3.fromRGB(250, 204, 21), false)
		end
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

-- Gamepad / Controller Shortcuts (ButtonX = Race near boss, ButtonY = Equip Best, ButtonB = Close)
UserInputService.InputBegan:Connect(function(input, gameProcessed)
	if input.UserInputType ~= Enum.UserInputType.Gamepad1 then
		return
	end

	if input.KeyCode == Enum.KeyCode.ButtonB then
		if hatchModal.Visible then
			hatchModal.Visible = false
			GuiService.SelectedObject = nil
			updateNearbyCard()
		elseif codeModal.Visible then
			codeModal.Visible = false
			GuiService.SelectedObject = nil
			updateNearbyCard()
		elseif inspectModal.Visible then
			inspectModal.Visible = false
			inspectedEggId = nil
			GuiService.SelectedObject = nil
			updateNearbyCard()
		elseif mainFrame.Visible then
			closeMainPanel()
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
		showResultToast("⚡ Best pets equipped!", Color3.fromRGB(147, 197, 253), false)
	end
end)

-- Remote Listeners
local hasInitialSync = false

StateSyncRE.OnClientEvent:Connect(function(newState)
	local prevState = currentState
	local hadExtra = (prevState and prevState.hasExtraPetSlot == true)
	local prevInv = (prevState and prevState.inventory) or {}
	currentState = newState
	if hasInitialSync and newState then
		if not hadExtra and newState.hasExtraPetSlot == true then
			showResultToast("⭐ 10th Pet Slot unlocked!", Color3.fromRGB(74, 222, 128), false)
		end
		local newInv = newState.inventory or {}
		for _, pet in ipairs(GameConfig.ROBUX_PETS) do
			if (newInv[pet.key] or 0) > (prevInv[pet.key] or 0) then
				lastHatchedKey = pet.key
				lastOpenedEggId = nil
				clearChildrenKeepLayout(hatchPortraitHost)
				AnimalIcons.CreatePortrait(hatchPortraitHost, pet.name, 74, 31)
				hatchTitle.Text = pet.name .. " ✨"
				hatchSub.Text = string.format("\u{E002} DRAGON   ⚡ +%s", formatComma(pet.speed))
				hatchAgainBtn.Visible = false
				hatchModal.Visible = true
				showResultToast(
					string.format("✨ Unlocked %s! (⚡ +%s)", pet.name, formatComma(pet.speed)),
					Color3.fromRGB(250, 204, 21),
					false
				)
				break
			end
		end
	end
	hasInitialSync = true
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
	openPanelView("race")
end)

OpenTabRE.OnClientEvent:Connect(function(tabId: string)
	openPanelView(tabId)
end)

-- Authentic full-body running animation during Boss Races
local activeSprintTrack: AnimationTrack? = nil
local activeSprintAnimObj: Animation? = nil

local function stopRaceSprintAnim()
	if activeSprintTrack then
		pcall(function()
			activeSprintTrack:Stop(0.1)
			activeSprintTrack:Destroy()
		end)
		activeSprintTrack = nil
	end
	if activeSprintAnimObj then
		activeSprintAnimObj:Destroy()
		activeSprintAnimObj = nil
	end
end

local function startRaceSprintAnim()
	stopRaceSprintAnim()
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not character or not humanoid then
		return
	end
	local animator = humanoid:FindFirstChildOfClass("Animator")
	if not animator then
		animator = Instance.new("Animator")
		animator.Parent = humanoid
	end

	-- Exit Freefall if the player jumped right before starting the race
	pcall(function()
		humanoid:ChangeState(Enum.HumanoidStateType.Running)
	end)

	-- Find the player's own run animation ID from Animate (supports custom animation packs)
	local runAnimId = if humanoid.RigType == Enum.HumanoidRigType.R15
		then "rbxassetid://913376220"
		else "rbxassetid://180426354"

	local animScript = character:FindFirstChild("Animate")
	if animScript then
		local runFolder = animScript:FindFirstChild("run")
		if runFolder then
			local runAnim = runFolder:FindFirstChildOfClass("Animation")
			if runAnim and runAnim.AnimationId ~= "" then
				runAnimId = runAnim.AnimationId
			end
		end
	end

	local anim = Instance.new("Animation")
	anim.Name = "EggRunnerRaceSprint"
	anim.AnimationId = runAnimId
	anim.Parent = humanoid
	activeSprintAnimObj = anim

	local ok, track = pcall(function()
		return animator:LoadAnimation(anim)
	end)
	if ok and track then
		track.Priority = Enum.AnimationPriority.Action4
		track.Looped = true
		track:Play(0.05, 1, 2.2)
		activeSprintTrack = track
	end
end

player.CharacterAdded:Connect(function()
	stopRaceSprintAnim()
end)

RaceStateRE.OnClientEvent:Connect(function(info)
	if info and info.racing then
		isCurrentlyRacing = true
		mainFrame.Visible = false
		nearbyCard.Visible = false
		inspectModal.Visible = false
		hatchModal.Visible = false
		codeModal.Visible = false
		raceBanner.Visible = false
		inventoryBtn.Visible = false
		codeBtn.Visible = false
		robuxShopBtn.Visible = false
		GuiService.SelectedObject = nil
		startRaceSprintAnim()
	else
		isCurrentlyRacing = false
		stopRaceSprintAnim()
		inventoryBtn.Visible = true
		codeBtn.Visible = true
		robuxShopBtn.Visible = true
		mainFrame.Visible = panelOpen
		updateNearbyCard()
		local res = info and info.result
		if res and res.ok then
			if res.won then
				showResultToast(string.format("🏆 +%s Coins!", formatNumber(res.reward)), Color3.fromRGB(74, 222, 128), true)
			else
				showResultToast(string.format("%s Too fast! Try ⚡ Equip Best", tostring(res.bossIcon or "💨")), Color3.fromRGB(248, 113, 113), false)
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
	hasInitialSync = true
end
renderContent()
