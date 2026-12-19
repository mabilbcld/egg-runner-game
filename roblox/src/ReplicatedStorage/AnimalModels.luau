--!strict
-- Full-body articulated 3D animal companion builder & animator for all 42 animals in Egg Runner.
-- Every animal is a real 3D Model with body, head, species-specific anatomy (ears, antlers, horns,
-- wings, shell, mane, trunk, tusks, beak, spots/stripes, tail) and Motor6D joints animated smoothly
-- on Heartbeat according to its natural gait (quadruped, hop, fly, strut, slither, snail, spider, biped).

local AnimalModels = {}

export type JointEntry = {
	motor: Motor6D,
	baseC0: CFrame,
}

export type AnimalRig = {
	model: Model,
	root: BasePart,
	gait: string,
	yOffset: number,
	joints: { [string]: JointEntry },
}

local function makePart(
	model: Model,
	name: string,
	size: Vector3,
	color: Color3,
	material: Enum.Material?,
	shape: Enum.PartType?
): Part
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
	p.CanQuery = false
	p.CanTouch = false
	p.Massless = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = model
	return p
end

local function weld(parentPart: BasePart, childPart: BasePart, offset: CFrame)
	childPart.CFrame = parentPart.CFrame * offset
	local w = Instance.new("WeldConstraint")
	w.Part0 = parentPart
	w.Part1 = childPart
	w.Parent = childPart
end

local function joint(
	joints: { [string]: JointEntry },
	key: string,
	part0: BasePart,
	part1: BasePart,
	c0: CFrame,
	c1: CFrame?
): Motor6D
	local m = Instance.new("Motor6D")
	m.Name = key .. "_Motor"
	m.Part0 = part0
	m.Part1 = part1
	m.C0 = c0
	m.C1 = c1 or CFrame.identity
	m.Parent = part0
	joints[key] = { motor = m, baseC0 = c0 }
	return m
end

local function addEyes(model: Model, head: BasePart, spreadX: number, y: number, z: number, size: number, irisCol: Color3?)
	local col = irisCol or Color3.fromRGB(15, 23, 42)
	for _, side in ipairs({ -1, 1 }) do
		local eye = makePart(model, "Eye", Vector3.new(size, size, size * 0.65), col, Enum.Material.SmoothPlastic, Enum.PartType.Ball)
		weld(head, eye, CFrame.new(side * spreadX, y, z))
		local glint = makePart(model, "EyeGlint", Vector3.new(size * 0.36, size * 0.36, size * 0.36), Color3.new(1, 1, 1), Enum.Material.Neon, Enum.PartType.Ball)
		weld(eye, glint, CFrame.new(-side * size * 0.14, size * 0.18, -size * 0.25))
	end
end

type QuadSpec = {
	bodySize: Vector3,
	bodyCol: Color3,
	bellyCol: Color3?,
	headSize: Vector3,
	headCol: Color3?,
	headOffset: Vector3,
	snoutSize: Vector3?,
	snoutCol: Color3?,
	noseCol: Color3?,
	legW: number,
	legH: number,
	legCol: Color3?,
	pawCol: Color3?,
	tailLen: number,
	tailW: number,
	tailCol: Color3?,
	tailTipCol: Color3?,
	tailPitch: number?,
	earStyle: string?, -- "pointed" | "floppy" | "round" | "tall" | "tufted" | "elephant" | "none"
	earCol: Color3?,
	innerEarCol: Color3?,
	eyeCol: Color3?,
	stripes: Color3?,
	spots: Color3?,
	maneCol: Color3?,
	hornStyle: string?, -- "antlers" | "moose" | "gazelle" | "sable" | "goat" | "rhino" | "tusks" | "mammoth"
	hornCol: Color3?,
	trunk: boolean?,
	redNose: boolean?,
	shellCol: Color3?,
	shellRimCol: Color3?,
	beardCol: Color3?,
	sprawl: boolean?,
	flankStripe: Color3?,
	dorsalScutes: Color3?,
	slopedBack: boolean?,
	woolly: boolean?,
	tearMarks: boolean?,
}

local function buildQuadruped(model: Model, root: BasePart, joints: { [string]: JointEntry }, spec: QuadSpec): number
	local bs = spec.bodySize
	local legH = spec.legH
	local legW = spec.legW
	local bodyCol = spec.bodyCol
	local headCol = spec.headCol or bodyCol
	local legCol = spec.legCol or bodyCol
	local tailCol = spec.tailCol or bodyCol

	local body = makePart(model, "Body", bs, bodyCol)
	joint(joints, "body", root, body, CFrame.new(0, 0, 0))

	if spec.bellyCol then
		local belly = makePart(model, "Belly", Vector3.new(bs.X * 0.76, bs.Y * 0.32, bs.Z * 0.84), spec.bellyCol)
		weld(body, belly, CFrame.new(0, -bs.Y * 0.36, 0))
	end

	if spec.woolly then
		for _, pos in ipairs({
			Vector3.new(0, bs.Y * 0.35, -bs.Z * 0.22),
			Vector3.new(0, bs.Y * 0.38, bs.Z * 0.16),
			Vector3.new(-bs.X * 0.35, bs.Y * 0.12, 0),
			Vector3.new(bs.X * 0.35, bs.Y * 0.12, 0),
			Vector3.new(0, bs.Y * 0.12, bs.Z * 0.38),
		}) do
			local puff = makePart(model, "Wool", Vector3.new(bs.X * 0.62, bs.Y * 0.62, bs.Z * 0.45), bodyCol, Enum.Material.Fabric, Enum.PartType.Ball)
			weld(body, puff, CFrame.new(pos))
		end
	end

	if spec.shellCol then
		local dome = makePart(model, "ShellDome", Vector3.new(bs.X * 1.18, bs.Y * 1.15, bs.Z * 1.1), spec.shellCol, Enum.Material.SmoothPlastic, Enum.PartType.Ball)
		weld(body, dome, CFrame.new(0, bs.Y * 0.32, 0))
		local rim = makePart(model, "ShellRim", Vector3.new(bs.X * 1.24, bs.Y * 0.28, bs.Z * 1.16), spec.shellRimCol or Color3.fromRGB(120, 82, 34))
		weld(body, rim, CFrame.new(0, -bs.Y * 0.05, 0))
		-- Hex-style shell plates
		for _, pz in ipairs({ -bs.Z * 0.22, 0.0, bs.Z * 0.22 }) do
			local plate = makePart(model, "ShellPlate", Vector3.new(bs.X * 0.52, bs.Y * 0.24, bs.Z * 0.24), spec.shellRimCol or Color3.fromRGB(161, 118, 48))
			weld(body, plate, CFrame.new(0, bs.Y * 0.82, pz))
		end
	end

	if spec.stripes then
		for idx = -2, 2 do
			local st = makePart(model, "Stripe_" .. tostring(idx), Vector3.new(bs.X + 0.05, bs.Y * 0.72, bs.Z * 0.09), spec.stripes)
			weld(body, st, CFrame.new(0, bs.Y * 0.12, idx * bs.Z * 0.16))
		end
	end

	if spec.spots then
		for _, sp in ipairs({
			Vector3.new(-bs.X * 0.51, bs.Y * 0.14, -bs.Z * 0.22),
			Vector3.new(bs.X * 0.51, bs.Y * 0.18, -bs.Z * 0.16),
			Vector3.new(-bs.X * 0.51, -bs.Y * 0.04, bs.Z * 0.08),
			Vector3.new(bs.X * 0.51, -bs.Y * 0.02, bs.Z * 0.14),
			Vector3.new(-bs.X * 0.51, bs.Y * 0.18, bs.Z * 0.28),
			Vector3.new(bs.X * 0.51, bs.Y * 0.12, bs.Z * 0.30),
			Vector3.new(0, bs.Y * 0.51, -bs.Z * 0.05),
			Vector3.new(0, bs.Y * 0.51, bs.Z * 0.22),
		}) do
			local dot = makePart(model, "Spot", Vector3.new(0.14, 0.2, 0.2), spec.spots, Enum.Material.SmoothPlastic, Enum.PartType.Ball)
			weld(body, dot, CFrame.new(sp))
		end
	end

	if spec.flankStripe then
		for _, side in ipairs({ -1, 1 }) do
			local fs = makePart(model, "FlankStripe", Vector3.new(0.08, bs.Y * 0.22, bs.Z * 0.78), spec.flankStripe)
			weld(body, fs, CFrame.new(side * (bs.X * 0.49), -bs.Y * 0.12, 0))
		end
	end

	if spec.dorsalScutes then
		for idx = -3, 3 do
			local sc = makePart(model, "Scute", Vector3.new(bs.X * 0.36, 0.18, bs.Z * 0.1), spec.dorsalScutes)
			weld(body, sc, CFrame.new(0, bs.Y * 0.54, idx * bs.Z * 0.12))
		end
	end

	if spec.slopedBack then
		local hump = makePart(model, "ShoulderHump", Vector3.new(bs.X * 0.96, bs.Y * 0.44, bs.Z * 0.46), bodyCol)
		weld(body, hump, CFrame.new(0, bs.Y * 0.46, -bs.Z * 0.24))
	end

	-- Neck & Head
	local hs = spec.headSize
	local head = makePart(model, "Head", hs, headCol)
	joint(joints, "head", body, head, CFrame.new(spec.headOffset))

	if spec.maneCol then
		if spec.earStyle == "round" then
			-- Full lion mane around head & chest
			local mane = makePart(model, "LionMane", Vector3.new(hs.X * 1.48, hs.Y * 1.46, hs.Z * 0.85), spec.maneCol, Enum.Material.Fabric, Enum.PartType.Ball)
			weld(head, mane, CFrame.new(0, -0.02, hs.Z * 0.22))
		else
			-- Horse / Hyena / Boar neck/dorsal mane ridge
			local ridge = makePart(model, "ManeRidge", Vector3.new(0.22, bs.Y * 0.45, bs.Z * 0.56), spec.maneCol, Enum.Material.Fabric)
			weld(body, ridge, CFrame.new(0, bs.Y * 0.55, -bs.Z * 0.18))
		end
	end

	-- Snout & Nose
	if spec.snoutSize then
		local ss = spec.snoutSize
		local snout = makePart(model, "Snout", ss, spec.snoutCol or headCol)
		weld(head, snout, CFrame.new(0, -hs.Y * 0.16, -hs.Z * 0.5 - ss.Z * 0.35))
		local noseCol = spec.redNose and Color3.fromRGB(239, 68, 68) or (spec.noseCol or Color3.fromRGB(24, 24, 27))
		local noseMat = spec.redNose and Enum.Material.Neon or Enum.Material.SmoothPlastic
		local nose = makePart(model, "Nose", Vector3.new(ss.X * 0.48, ss.Y * 0.42, 0.16), noseCol, noseMat, Enum.PartType.Ball)
		weld(snout, nose, CFrame.new(0, ss.Y * 0.14, -ss.Z * 0.5))
	end

	if spec.beardCol then
		local beard = makePart(model, "Goatee", Vector3.new(0.24, 0.44, 0.22), spec.beardCol, Enum.Material.Fabric)
		weld(head, beard, CFrame.new(0, -hs.Y * 0.62, -hs.Z * 0.38))
	end

	if spec.tearMarks then
		for _, side in ipairs({ -1, 1 }) do
			local tm = makePart(model, "TearMark", Vector3.new(0.08, 0.34, 0.08), Color3.fromRGB(17, 17, 20))
			weld(head, tm, CFrame.new(side * hs.X * 0.2, -hs.Y * 0.12, -hs.Z * 0.51))
		end
	end

	-- Eyes
	addEyes(model, head, hs.X * 0.28, hs.Y * 0.14, -hs.Z * 0.49, math.clamp(hs.X * 0.2, 0.14, 0.28), spec.eyeCol)

	-- Trunk (Elephant / Mammoth)
	if spec.trunk then
		local trunk = makePart(model, "Trunk", Vector3.new(hs.X * 0.32, hs.Y * 1.18, hs.Z * 0.32), headCol)
		joint(joints, "trunk", head, trunk, CFrame.new(0, -hs.Y * 0.24, -hs.Z * 0.52) * CFrame.Angles(math.rad(-16), 0, 0), CFrame.new(0, hs.Y * 0.45, 0))
	end

	-- Ears
	local earStyle = spec.earStyle or "pointed"
	local earCol = spec.earCol or headCol
	if earStyle == "pointed" or earStyle == "tufted" then
		for _, side in ipairs({ -1, 1 }) do
			local ear = makePart(model, "Ear", Vector3.new(hs.X * 0.26, hs.Y * 0.44, hs.Z * 0.2), earCol)
			weld(head, ear, CFrame.new(side * hs.X * 0.34, hs.Y * 0.56, hs.Z * 0.06) * CFrame.Angles(0, 0, side * math.rad(-14)))
			if spec.innerEarCol then
				local ie = makePart(model, "InnerEar", Vector3.new(hs.X * 0.14, hs.Y * 0.26, 0.06), spec.innerEarCol)
				weld(ear, ie, CFrame.new(0, -0.02, -hs.Z * 0.1))
			end
			if earStyle == "tufted" then
				local tuft = makePart(model, "EarTuft", Vector3.new(0.12, 0.26, 0.12), Color3.fromRGB(17, 17, 20))
				weld(ear, tuft, CFrame.new(0, hs.Y * 0.3, 0))
			end
		end
	elseif earStyle == "floppy" then
		for _, side in ipairs({ -1, 1 }) do
			local ear = makePart(model, "FloppyEar", Vector3.new(hs.X * 0.22, hs.Y * 0.62, hs.Z * 0.34), earCol)
			weld(head, ear, CFrame.new(side * (hs.X * 0.52), -hs.Y * 0.02, hs.Z * 0.04) * CFrame.Angles(0, 0, side * math.rad(14)))
		end
	elseif earStyle == "round" then
		for _, side in ipairs({ -1, 1 }) do
			local ear = makePart(model, "RoundEar", Vector3.new(hs.X * 0.32, hs.Y * 0.32, hs.Z * 0.2), earCol, Enum.Material.SmoothPlastic, Enum.PartType.Ball)
			weld(head, ear, CFrame.new(side * hs.X * 0.42, hs.Y * 0.46, hs.Z * 0.05))
		end
	elseif earStyle == "elephant" then
		for _, side in ipairs({ -1, 1 }) do
			local ear = makePart(model, "ElephantEar", Vector3.new(hs.X * 0.85, hs.Y * 1.05, 0.16), earCol)
			local key = side < 0 and "wingL" or "wingR"
			joint(joints, key, head, ear, CFrame.new(side * hs.X * 0.52, hs.Y * 0.05, hs.Z * 0.2), CFrame.new(-side * hs.X * 0.38, 0, 0))
		end
	end

	-- Horns / Antlers / Tusks
	local hornCol = spec.hornCol or Color3.fromRGB(245, 240, 220)
	if spec.hornStyle == "antlers" then
		for _, side in ipairs({ -1, 1 }) do
			local stem = makePart(model, "AntlerStem", Vector3.new(0.11, 0.95, 0.11), hornCol)
			weld(head, stem, CFrame.new(side * hs.X * 0.32, hs.Y * 0.78, hs.Z * 0.04) * CFrame.Angles(math.rad(-14), 0, side * math.rad(-26)))
			local tine1 = makePart(model, "AntlerTine1", Vector3.new(0.09, 0.44, 0.09), hornCol)
			weld(stem, tine1, CFrame.new(side * 0.12, 0.05, -0.14) * CFrame.Angles(math.rad(42), 0, side * math.rad(-20)))
			local tine2 = makePart(model, "AntlerTine2", Vector3.new(0.09, 0.42, 0.09), hornCol)
			weld(stem, tine2, CFrame.new(-side * 0.1, 0.28, 0.05) * CFrame.Angles(0, 0, side * math.rad(34)))
		end
	elseif spec.hornStyle == "moose" then
		for _, side in ipairs({ -1, 1 }) do
			local palm = makePart(model, "MoosePalm", Vector3.new(1.05, 0.18, 0.72), hornCol)
			weld(head, palm, CFrame.new(side * (hs.X * 0.68 + 0.35), hs.Y * 0.72, 0) * CFrame.Angles(0, 0, side * math.rad(-22)))
			for p = -1, 1 do
				local prong = makePart(model, "MooseProng", Vector3.new(0.12, 0.34, 0.12), hornCol)
				weld(palm, prong, CFrame.new(side * 0.32, 0.22, p * 0.24))
			end
		end
	elseif spec.hornStyle == "gazelle" then
		for _, side in ipairs({ -1, 1 }) do
			local h1 = makePart(model, "GazelleHorn", Vector3.new(0.1, 0.92, 0.1), hornCol)
			weld(head, h1, CFrame.new(side * hs.X * 0.24, hs.Y * 0.82, hs.Z * 0.12) * CFrame.Angles(math.rad(-22), 0, side * math.rad(-12)))
		end
	elseif spec.hornStyle == "sable" then
		for _, side in ipairs({ -1, 1 }) do
			local h1 = makePart(model, "SableHorn1", Vector3.new(0.12, 1.05, 0.12), hornCol)
			weld(head, h1, CFrame.new(side * hs.X * 0.22, hs.Y * 0.78, hs.Z * 0.15) * CFrame.Angles(math.rad(-34), 0, side * math.rad(-10)))
			local h2 = makePart(model, "SableHorn2", Vector3.new(0.1, 0.72, 0.1), hornCol)
			weld(h1, h2, CFrame.new(0, 0.66, 0.28) * CFrame.Angles(math.rad(-42), 0, 0))
		end
	elseif spec.hornStyle == "goat" then
		for _, side in ipairs({ -1, 1 }) do
			local h = makePart(model, "GoatHorn", Vector3.new(0.12, 0.65, 0.12), hornCol)
			weld(head, h, CFrame.new(side * hs.X * 0.24, hs.Y * 0.66, hs.Z * 0.16) * CFrame.Angles(math.rad(-38), 0, side * math.rad(-14)))
		end
	elseif spec.hornStyle == "rhino" then
		local bigHorn = makePart(model, "RhinoHorn1", Vector3.new(0.24, 0.82, 0.24), hornCol)
		weld(head, bigHorn, CFrame.new(0, hs.Y * 0.28, -hs.Z * 0.78) * CFrame.Angles(math.rad(28), 0, 0))
		local smallHorn = makePart(model, "RhinoHorn2", Vector3.new(0.2, 0.44, 0.2), hornCol)
		weld(head, smallHorn, CFrame.new(0, hs.Y * 0.36, -hs.Z * 0.46) * CFrame.Angles(math.rad(16), 0, 0))
	elseif spec.hornStyle == "tusks" then
		for _, side in ipairs({ -1, 1 }) do
			local tusk = makePart(model, "Tusk", Vector3.new(0.14, 0.55, 0.14), hornCol)
			weld(head, tusk, CFrame.new(side * hs.X * 0.34, -hs.Y * 0.28, -hs.Z * 0.56) * CFrame.Angles(math.rad(55), 0, side * math.rad(-16)))
		end
	elseif spec.hornStyle == "mammoth" then
		for _, side in ipairs({ -1, 1 }) do
			local t1 = makePart(model, "MammothTusk1", Vector3.new(0.18, 0.88, 0.18), hornCol)
			weld(head, t1, CFrame.new(side * hs.X * 0.38, -hs.Y * 0.35, -hs.Z * 0.62) * CFrame.Angles(math.rad(68), 0, side * math.rad(-18)))
			local t2 = makePart(model, "MammothTusk2", Vector3.new(0.15, 0.78, 0.15), hornCol)
			weld(t1, t2, CFrame.new(side * 0.12, 0.62, -0.22) * CFrame.Angles(math.rad(-62), 0, side * math.rad(16)))
		end
	end

	-- 4 Articulated Legs
	local legX = bs.X * (spec.sprawl and 0.62 or 0.36)
	local legZF = -bs.Z * 0.34
	local legZB = bs.Z * 0.34
	local legDefs = {
		{ key = "legFL", x = -legX, z = legZF },
		{ key = "legFR", x = legX,  z = legZF },
		{ key = "legBL", x = -legX, z = legZB },
		{ key = "legBR", x = legX,  z = legZB },
	}
	for _, ld in ipairs(legDefs) do
		local leg = makePart(model, ld.key, Vector3.new(legW, legH, legW), legCol)
		local roll = spec.sprawl and (ld.x < 0 and math.rad(36) or math.rad(-36)) or 0
		joint(
			joints,
			ld.key,
			body,
			leg,
			CFrame.new(ld.x, -bs.Y * 0.36, ld.z) * CFrame.Angles(0, 0, roll),
			CFrame.new(0, legH * 0.44, 0)
		)
		if spec.pawCol then
			local paw = makePart(model, ld.key .. "_Paw", Vector3.new(legW * 1.12, legH * 0.22, legW * 1.24), spec.pawCol)
			weld(leg, paw, CFrame.new(0, -legH * 0.42, -legW * 0.1))
		end
	end

	-- Articulated Tail
	if spec.tailLen > 0 then
		local tail = makePart(model, "Tail", Vector3.new(spec.tailW, spec.tailW, spec.tailLen), tailCol)
		local pitch = math.rad(spec.tailPitch or 24)
		joint(
			joints,
			"tail",
			body,
			tail,
			CFrame.new(0, bs.Y * 0.22, bs.Z * 0.48) * CFrame.Angles(pitch, 0, 0),
			CFrame.new(0, 0, -spec.tailLen * 0.45)
		)
		if spec.tailTipCol then
			local tip = makePart(model, "TailTip", Vector3.new(spec.tailW * 1.45, spec.tailW * 1.45, spec.tailW * 1.65), spec.tailTipCol, Enum.Material.SmoothPlastic, Enum.PartType.Ball)
			weld(tail, tip, CFrame.new(0, 0, spec.tailLen * 0.5))
		end
	end

	return -2.2 + bs.Y * 0.36 + legH * 0.9
end

type BirdSpec = {
	bodySize: Vector3,
	bodyCol: Color3,
	bellyCol: Color3?,
	headCol: Color3,
	neckCol: Color3?,
	wingCol: Color3,
	wingSpan: number,
	wingBarCol: Color3?,
	beakCol: Color3,
	beakLen: number,
	tailCol: Color3,
	combCol: Color3?,
	crestCol: Color3?,
	gait: string, -- "fly" | "strut"
	eyeCol: Color3?,
}

local function buildBird(model: Model, root: BasePart, joints: { [string]: JointEntry }, spec: BirdSpec): number
	local bs = spec.bodySize
	local body = makePart(model, "Body", bs, spec.bodyCol, Enum.Material.SmoothPlastic, Enum.PartType.Ball)
	joint(joints, "body", root, body, CFrame.new(0, 0, 0))

	if spec.bellyCol then
		local belly = makePart(model, "Belly", Vector3.new(bs.X * 0.78, bs.Y * 0.6, bs.Z * 0.76), spec.bellyCol, Enum.Material.SmoothPlastic, Enum.PartType.Ball)
		weld(body, belly, CFrame.new(0, -bs.Y * 0.22, -bs.Z * 0.05))
	end

	local headSize = Vector3.new(bs.X * 0.72, bs.Y * 0.72, bs.X * 0.74)
	local head = makePart(model, "Head", headSize, spec.headCol, Enum.Material.SmoothPlastic, Enum.PartType.Ball)
	joint(joints, "head", body, head, CFrame.new(0, bs.Y * 0.42, -bs.Z * 0.44))

	if spec.neckCol then
		local neck = makePart(model, "NeckRing", Vector3.new(headSize.X * 0.96, 0.24, headSize.Z * 0.96), spec.neckCol, Enum.Material.SmoothPlastic, Enum.PartType.Ball)
		weld(head, neck, CFrame.new(0, -headSize.Y * 0.36, 0.08))
	end

	-- Beak
	local beak = makePart(model, "Beak", Vector3.new(0.22, 0.18, spec.beakLen), spec.beakCol)
	weld(head, beak, CFrame.new(0, -0.02, -headSize.Z * 0.48 - spec.beakLen * 0.42))

	-- Eyes
	addEyes(model, head, headSize.X * 0.36, headSize.Y * 0.12, -headSize.Z * 0.32, 0.16, spec.eyeCol)

	if spec.combCol then
		local comb = makePart(model, "Comb", Vector3.new(0.14, 0.38, 0.44), spec.combCol)
		weld(head, comb, CFrame.new(0, headSize.Y * 0.56, -0.04))
		local wattle = makePart(model, "Wattle", Vector3.new(0.18, 0.26, 0.14), spec.combCol, Enum.Material.SmoothPlastic, Enum.PartType.Ball)
		weld(head, wattle, CFrame.new(0, -headSize.Y * 0.36, -headSize.Z * 0.45))
	end

	if spec.crestCol then
		local crest = makePart(model, "Crest", Vector3.new(0.24, 0.26, 0.48), spec.crestCol)
		weld(head, crest, CFrame.new(0, headSize.Y * 0.44, 0.08) * CFrame.Angles(math.rad(-18), 0, 0))
	end

	-- Articulated Flapping Wings
	for _, side in ipairs({ -1, 1 }) do
		local wing = makePart(model, side < 0 and "WingL" or "WingR", Vector3.new(spec.wingSpan, 0.16, bs.Z * 0.68), spec.wingCol)
		joint(
			joints,
			side < 0 and "wingL" or "wingR",
			body,
			wing,
			CFrame.new(side * bs.X * 0.42, bs.Y * 0.1, -bs.Z * 0.04),
			CFrame.new(-side * spec.wingSpan * 0.48, 0, 0)
		)
		if spec.wingBarCol then
			local bar = makePart(model, "WingBar", Vector3.new(spec.wingSpan * 0.78, 0.18, 0.16), spec.wingBarCol)
			weld(wing, bar, CFrame.new(0, 0.01, 0.1))
		end
	end

	-- Tail fan
	local tail = makePart(model, "TailFan", Vector3.new(bs.X * 0.62, 0.14, bs.Z * 0.62), spec.tailCol)
	joint(joints, "tail", body, tail, CFrame.new(0, bs.Y * 0.14, bs.Z * 0.44) * CFrame.Angles(math.rad(22), 0, 0), CFrame.new(0, 0, -bs.Z * 0.28))

	-- Legs
	local legH = spec.gait == "strut" and 0.62 or 0.38
	for _, side in ipairs({ -1, 1 }) do
		local key = side < 0 and "legBL" or "legBR"
		local leg = makePart(model, key, Vector3.new(0.14, legH, 0.14), Color3.fromRGB(234, 179, 8))
		joint(joints, key, body, leg, CFrame.new(side * bs.X * 0.24, -bs.Y * 0.42, 0.04), CFrame.new(0, legH * 0.45, 0))
		local foot = makePart(model, key .. "_Foot", Vector3.new(0.24, 0.08, 0.32), Color3.fromRGB(234, 179, 8))
		weld(leg, foot, CFrame.new(0, -legH * 0.48, -0.08))
	end

	return spec.gait == "fly" and 0.75 or (-2.2 + bs.Y * 0.42 + legH * 0.9)
end

local function buildHopper(model: Model, root: BasePart, joints: { [string]: JointEntry }, isKangaroo: boolean): number
	local bodyCol = isKangaroo and Color3.fromRGB(194, 120, 62) or Color3.fromRGB(248, 250, 252)
	local bellyCol = isKangaroo and Color3.fromRGB(245, 222, 185) or Color3.fromRGB(255, 241, 242)
	local innerEar = isKangaroo and Color3.fromRGB(235, 185, 145) or Color3.fromRGB(249, 168, 212)

	local bs = isKangaroo and Vector3.new(1.15, 1.45, 1.15) or Vector3.new(1.05, 0.95, 1.32)
	local body = makePart(model, "Body", bs, bodyCol, Enum.Material.SmoothPlastic, Enum.PartType.Ball)
	joint(joints, "body", root, body, CFrame.new(0, 0, 0) * CFrame.Angles(isKangaroo and math.rad(16) or 0, 0, 0))

	local belly = makePart(model, "Belly", Vector3.new(bs.X * 0.72, bs.Y * 0.65, bs.Z * 0.5), bellyCol, Enum.Material.SmoothPlastic, Enum.PartType.Ball)
	weld(body, belly, CFrame.new(0, -bs.Y * 0.08, -bs.Z * 0.32))

	local hs = isKangaroo and Vector3.new(0.76, 0.74, 0.92) or Vector3.new(0.84, 0.76, 0.86)
	local head = makePart(model, "Head", hs, bodyCol, Enum.Material.SmoothPlastic, Enum.PartType.Ball)
	joint(joints, "head", body, head, CFrame.new(0, bs.Y * 0.56, -bs.Z * 0.34))

	local nose = makePart(model, "Nose", Vector3.new(0.2, 0.16, 0.16), isKangaroo and Color3.fromRGB(30, 20, 15) or Color3.fromRGB(244, 114, 182), Enum.Material.SmoothPlastic, Enum.PartType.Ball)
	weld(head, nose, CFrame.new(0, -0.06, -hs.Z * 0.5))
	addEyes(model, head, hs.X * 0.28, hs.Y * 0.12, -hs.Z * 0.44, 0.16)

	-- Tall upright ears
	local earH = isKangaroo and 0.68 or 0.92
	for _, side in ipairs({ -1, 1 }) do
		local ear = makePart(model, "TallEar", Vector3.new(0.24, earH, 0.16), bodyCol)
		weld(head, ear, CFrame.new(side * hs.X * 0.28, hs.Y * 0.5 + earH * 0.38, 0.05) * CFrame.Angles(math.rad(-10), 0, side * math.rad(-10)))
		local ie = makePart(model, "InnerEar", Vector3.new(0.13, earH * 0.72, 0.06), innerEar)
		weld(ear, ie, CFrame.new(0, 0, -0.07))
	end

	-- Small front paws
	for _, side in ipairs({ -1, 1 }) do
		local key = side < 0 and "legFL" or "legFR"
		local arm = makePart(model, key, Vector3.new(0.22, 0.55, 0.24), bodyCol)
		joint(joints, key, body, arm, CFrame.new(side * bs.X * 0.4, 0.02, -bs.Z * 0.35) * CFrame.Angles(math.rad(35), 0, 0), CFrame.new(0, 0.2, 0))
	end

	-- Powerful hind legs
	local legH = isKangaroo and 1.1 or 0.68
	for _, side in ipairs({ -1, 1 }) do
		local key = side < 0 and "legBL" or "legBR"
		local leg = makePart(model, key, Vector3.new(0.32, legH, 0.38), bodyCol)
		joint(joints, key, body, leg, CFrame.new(side * bs.X * 0.42, -bs.Y * 0.32, bs.Z * 0.15), CFrame.new(0, legH * 0.4, 0))
		local foot = makePart(model, key .. "_Foot", Vector3.new(0.3, 0.16, isKangaroo and 0.85 or 0.58), bodyCol)
		weld(leg, foot, CFrame.new(0, -legH * 0.46, -0.22))
	end

	-- Tail (long balancing tail for kangaroo, fluffy cotton puff for rabbit)
	if isKangaroo then
		local tail = makePart(model, "Tail", Vector3.new(0.32, 0.32, 1.75), bodyCol)
		joint(joints, "tail", body, tail, CFrame.new(0, -bs.Y * 0.3, bs.Z * 0.45) * CFrame.Angles(math.rad(-16), 0, 0), CFrame.new(0, 0, -0.82))
	else
		local tail = makePart(model, "CottonTail", Vector3.new(0.42, 0.42, 0.42), Color3.new(1, 1, 1), Enum.Material.Fabric, Enum.PartType.Ball)
		joint(joints, "tail", body, tail, CFrame.new(0, -0.05, bs.Z * 0.54))
	end

	return -2.2 + bs.Y * 0.32 + legH * 0.85
end

local function buildSnail(model: Model, root: BasePart, joints: { [string]: JointEntry }): number
	local foot = makePart(model, "Body", Vector3.new(0.75, 0.38, 1.95), Color3.fromRGB(224, 186, 134))
	joint(joints, "body", root, foot, CFrame.new(0, 0, 0))

	local shell = makePart(model, "Shell", Vector3.new(1.15, 1.15, 1.18), Color3.fromRGB(168, 108, 56), Enum.Material.SmoothPlastic, Enum.PartType.Ball)
	weld(foot, shell, CFrame.new(0, 0.62, 0.22))
	local spiral = makePart(model, "Spiral", Vector3.new(1.22, 0.64, 0.64), Color3.fromRGB(109, 64, 30), Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
	weld(shell, spiral, CFrame.new(0, 0, 0))

	local head = makePart(model, "Head", Vector3.new(0.56, 0.44, 0.54), Color3.fromRGB(234, 198, 148), Enum.Material.SmoothPlastic, Enum.PartType.Ball)
	joint(joints, "head", foot, head, CFrame.new(0, 0.24, -0.86))

	for _, side in ipairs({ -1, 1 }) do
		local key = side < 0 and "stalkL" or "stalkR"
		local stalk = makePart(model, key, Vector3.new(0.08, 0.46, 0.08), Color3.fromRGB(224, 186, 134))
		joint(joints, key, head, stalk, CFrame.new(side * 0.16, 0.2, -0.14) * CFrame.Angles(math.rad(16), 0, side * math.rad(-14)), CFrame.new(0, -0.2, 0))
		local tip = makePart(model, key .. "_Eye", Vector3.new(0.14, 0.14, 0.14), Color3.fromRGB(15, 23, 42), Enum.Material.SmoothPlastic, Enum.PartType.Ball)
		weld(stalk, tip, CFrame.new(0, 0.24, 0))
	end

	return -2.2 + 0.22
end

local function buildAnaconda(model: Model, root: BasePart, joints: { [string]: JointEntry }): number
	local snakeCol = Color3.fromRGB(63, 122, 54)
	local blotchCol = Color3.fromRGB(34, 62, 28)

	local head = makePart(model, "Head", Vector3.new(0.68, 0.42, 0.88), snakeCol)
	joint(joints, "body", root, head, CFrame.new(0, 0, -0.85))
	addEyes(model, head, 0.24, 0.1, -0.32, 0.15, Color3.fromRGB(250, 204, 21))
	local tongue = makePart(model, "Tongue", Vector3.new(0.08, 0.04, 0.42), Color3.fromRGB(239, 68, 68))
	weld(head, tongue, CFrame.new(0, -0.06, -0.62))

	local prev: BasePart = head
	for s = 1, 6 do
		local w = math.max(0.22, 0.56 - s * 0.055)
		local seg = makePart(model, "Seg_" .. tostring(s), Vector3.new(w, w * 0.82, 0.62), snakeCol)
		joint(joints, "seg" .. tostring(s), prev, seg, CFrame.new(0, 0, s == 1 and 0.46 or 0.34), CFrame.new(0, 0, -0.28))
		local spot = makePart(model, "Blotch", Vector3.new(w * 0.7, 0.08, 0.32), blotchCol)
		weld(seg, spot, CFrame.new(0, w * 0.42, 0))
		prev = seg
	end

	return -2.2 + 0.26
end

local function buildSpider(model: Model, root: BasePart, joints: { [string]: JointEntry }): number
	local black = Color3.fromRGB(20, 20, 26)
	local crimson = Color3.fromRGB(220, 38, 38)

	local body = makePart(model, "Cephalothorax", Vector3.new(0.86, 0.58, 0.86), black, Enum.Material.SmoothPlastic, Enum.PartType.Ball)
	joint(joints, "body", root, body, CFrame.new(0, 0, -0.25))

	local abd = makePart(model, "Abdomen", Vector3.new(1.22, 1.02, 1.32), black, Enum.Material.SmoothPlastic, Enum.PartType.Ball)
	weld(body, abd, CFrame.new(0, 0.14, 0.92))
	local mark = makePart(model, "Hourglass", Vector3.new(0.32, 0.14, 0.48), crimson, Enum.Material.Neon)
	weld(abd, mark, CFrame.new(0, 0.48, 0))

	-- 4 glowing red eyes
	addEyes(model, body, 0.16, 0.12, -0.4, 0.13, crimson)
	addEyes(model, body, 0.32, 0.04, -0.34, 0.09, crimson)

	-- 8 articulated spider legs
	for _, side in ipairs({ -1, 1 }) do
		for idx = 1, 4 do
			local zOff = -0.32 + (idx - 1) * 0.28
			local yaw = side * math.rad((2.5 - idx) * 18)
			local key = (side < 0 and "spL" or "spR") .. tostring(idx)
			local upper = makePart(model, key, Vector3.new(0.92, 0.12, 0.12), black)
			joint(
				joints,
				key,
				body,
				upper,
				CFrame.new(side * 0.38, 0.02, zOff) * CFrame.Angles(0, yaw, side * math.rad(28)),
				CFrame.new(-side * 0.44, 0, 0)
			)
			local lower = makePart(model, key .. "_Low", Vector3.new(0.11, 0.85, 0.11), black)
			weld(upper, lower, CFrame.new(side * 0.44, -0.4, 0) * CFrame.Angles(0, 0, side * math.rad(-14)))
		end
	end

	return -2.2 + 0.65
end

local function buildTRex(model: Model, root: BasePart, joints: { [string]: JointEntry }): number
	local green = Color3.fromRGB(45, 134, 68)
	local darkGreen = Color3.fromRGB(27, 88, 44)
	local belly = Color3.fromRGB(163, 214, 128)

	local body = makePart(model, "Body", Vector3.new(1.35, 1.32, 2.05), green)
	joint(joints, "body", root, body, CFrame.new(0, 0, 0) * CFrame.Angles(math.rad(14), 0, 0))
	local bPanel = makePart(model, "Belly", Vector3.new(1.05, 0.36, 1.65), belly)
	weld(body, bPanel, CFrame.new(0, -0.58, 0))

	local head = makePart(model, "Head", Vector3.new(1.02, 0.88, 1.48), green)
	joint(joints, "head", body, head, CFrame.new(0, 0.86, -1.32))
	addEyes(model, head, 0.44, 0.18, -0.25, 0.2, Color3.fromRGB(250, 204, 21))

	local jaw = makePart(model, "Jaw", Vector3.new(0.86, 0.3, 1.24), darkGreen)
	joint(joints, "jaw", head, jaw, CFrame.new(0, -0.46, -0.08), CFrame.new(0, 0.1, 0.3))
	-- White teeth
	for t = -2, 2 do
		local tooth = makePart(model, "Tooth", Vector3.new(0.1, 0.16, 0.1), Color3.new(1, 1, 1))
		weld(head, tooth, CFrame.new(t * 0.18, -0.42, -0.68))
	end

	-- Tiny T-Rex arms
	for _, side in ipairs({ -1, 1 }) do
		local arm = makePart(model, "TinyArm", Vector3.new(0.18, 0.48, 0.18), green)
		weld(body, arm, CFrame.new(side * 0.68, -0.12, -0.78) * CFrame.Angles(math.rad(48), 0, 0))
	end

	-- 2 Massive stomping hind legs
	for _, side in ipairs({ -1, 1 }) do
		local key = side < 0 and "legBL" or "legBR"
		local leg = makePart(model, key, Vector3.new(0.46, 1.38, 0.56), darkGreen)
		joint(joints, key, body, leg, CFrame.new(side * 0.66, -0.48, 0.15), CFrame.new(0, 0.6, 0))
		local foot = makePart(model, key .. "_Foot", Vector3.new(0.52, 0.2, 0.78), darkGreen)
		weld(leg, foot, CFrame.new(0, -0.68, -0.18))
	end

	-- Heavy balancing tail
	local tail = makePart(model, "Tail", Vector3.new(0.66, 0.64, 2.25), green)
	joint(joints, "tail", body, tail, CFrame.new(0, 0.12, 1.05) * CFrame.Angles(math.rad(-8), 0, 0), CFrame.new(0, 0, -1.05))

	return -2.2 + 1.65
end

local function buildMythicWinged(model: Model, root: BasePart, joints: { [string]: JointEntry }, isDragon: boolean): number
	local bodyCol = isDragon and Color3.fromRGB(185, 28, 28) or Color3.fromRGB(217, 155, 58)
	local chestCol = isDragon and Color3.fromRGB(30, 30, 36) or Color3.fromRGB(248, 250, 252)
	local wingCol = isDragon and Color3.fromRGB(127, 29, 29) or Color3.fromRGB(234, 179, 8)
	local wingTrim = isDragon and Color3.fromRGB(17, 17, 20) or Color3.fromRGB(254, 240, 138)
	local headCol = isDragon and Color3.fromRGB(185, 28, 28) or Color3.fromRGB(248, 250, 252)

	local bs = isDragon and Vector3.new(1.38, 1.12, 2.25) or Vector3.new(1.22, 1.02, 1.95)
	local body = makePart(model, "Body", bs, bodyCol)
	joint(joints, "body", root, body, CFrame.new(0, 0, 0))

	local chest = makePart(model, "Chest", Vector3.new(bs.X * 1.04, bs.Y * 0.96, bs.Z * 0.48), chestCol)
	weld(body, chest, CFrame.new(0, 0.04, -bs.Z * 0.28))

	local hs = isDragon and Vector3.new(0.95, 0.82, 1.38) or Vector3.new(0.84, 0.82, 0.92)
	local head = makePart(model, "Head", hs, headCol)
	joint(joints, "head", body, head, CFrame.new(0, bs.Y * 0.56, -bs.Z * 0.56))

	addEyes(model, head, hs.X * 0.34, hs.Y * 0.14, -hs.Z * 0.42, 0.2, Color3.fromRGB(250, 204, 21))

	if isDragon then
		-- Swept dragon horns + spine spikes
		for _, side in ipairs({ -1, 1 }) do
			local horn = makePart(model, "DragonHorn", Vector3.new(0.16, 0.82, 0.16), Color3.fromRGB(245, 235, 210))
			weld(head, horn, CFrame.new(side * 0.34, 0.54, 0.34) * CFrame.Angles(math.rad(-44), 0, side * math.rad(-18)))
		end
		for idx = -2, 2 do
			local sp = makePart(model, "SpineSpike", Vector3.new(0.16, 0.36, 0.22), Color3.fromRGB(250, 204, 21))
			weld(body, sp, CFrame.new(0, bs.Y * 0.62, idx * 0.38))
		end
	else
		-- Griffin hooked golden eagle beak + feathered ears
		local beak = makePart(model, "EagleBeak", Vector3.new(0.32, 0.28, 0.56), Color3.fromRGB(245, 158, 11))
		weld(head, beak, CFrame.new(0, -0.06, -hs.Z * 0.68))
		local tip = makePart(model, "BeakHook", Vector3.new(0.24, 0.22, 0.2), Color3.fromRGB(217, 119, 6))
		weld(beak, tip, CFrame.new(0, -0.14, -0.22))
		for _, side in ipairs({ -1, 1 }) do
			local ear = makePart(model, "GriffinEar", Vector3.new(0.16, 0.36, 0.24), Color3.fromRGB(234, 179, 8))
			weld(head, ear, CFrame.new(side * 0.34, 0.42, 0.18) * CFrame.Angles(math.rad(-25), 0, side * math.rad(-16)))
		end
	end

	-- Huge articulated flapping wings
	local span = isDragon and 2.55 or 2.15
	for _, side in ipairs({ -1, 1 }) do
		local wing = makePart(model, side < 0 and "WingL" or "WingR", Vector3.new(span, 0.18, 1.35), wingCol)
		joint(
			joints,
			side < 0 and "wingL" or "wingR",
			body,
			wing,
			CFrame.new(side * bs.X * 0.48, bs.Y * 0.32, -0.12),
			CFrame.new(-side * span * 0.48, 0, 0)
		)
		local bone = makePart(model, "WingEdge", Vector3.new(span, 0.22, 0.22), wingTrim)
		weld(wing, bone, CFrame.new(0, 0.04, -0.58))
	end

	-- 4 clawed legs
	local legH = 0.85
	for _, ld in ipairs({
		{ key = "legFL", x = -bs.X * 0.38, z = -bs.Z * 0.32 },
		{ key = "legFR", x = bs.X * 0.38,  z = -bs.Z * 0.32 },
		{ key = "legBL", x = -bs.X * 0.38, z = bs.Z * 0.34 },
		{ key = "legBR", x = bs.X * 0.38,  z = bs.Z * 0.34 },
	}) do
		local leg = makePart(model, ld.key, Vector3.new(0.28, legH, 0.28), bodyCol)
		joint(joints, ld.key, body, leg, CFrame.new(ld.x, -bs.Y * 0.36, ld.z), CFrame.new(0, legH * 0.44, 0))
	end

	-- Long tail (flame-tipped for Dragon, lion-tufted for Griffin)
	local tail = makePart(model, "Tail", Vector3.new(0.28, 0.28, isDragon and 2.1 or 1.45), bodyCol)
	joint(joints, "tail", body, tail, CFrame.new(0, 0.1, bs.Z * 0.5) * CFrame.Angles(math.rad(14), 0, 0), CFrame.new(0, 0, -(isDragon and 1.0 or 0.68)))
	if isDragon then
		local flame = makePart(model, "DragonFlame", Vector3.new(0.45, 0.45, 0.55), Color3.fromRGB(251, 146, 60), Enum.Material.Neon, Enum.PartType.Ball)
		weld(tail, flame, CFrame.new(0, 0, 1.08))
	else
		local tuft = makePart(model, "TailTuft", Vector3.new(0.38, 0.38, 0.46), Color3.fromRGB(146, 64, 14), Enum.Material.Fabric, Enum.PartType.Ball)
		weld(tail, tuft, CFrame.new(0, 0, 0.75))
	end

	return 0.95
end

-- Build any of the 42 named animals as an articulated 3D Model
function AnimalModels.Build(animalName: string, spawnCFrame: CFrame, parent: Instance): AnimalRig
	local model = Instance.new("Model")
	model.Name = "Pet_" .. animalName
	model.Parent = parent

	local root = Instance.new("Part")
	root.Name = "Root"
	root.Size = Vector3.new(1, 1, 1)
	root.Transparency = 1
	root.Anchored = true
	root.CanCollide = false
	root.CanQuery = false
	root.CanTouch = false
	root.CFrame = spawnCFrame
	root.Parent = model
	model.PrimaryPart = root

	local joints: { [string]: JointEntry } = {}
	local gait = "quadruped"
	local yOffset = -1.2

	if animalName == "Snail" then
		gait = "snail"
		yOffset = buildSnail(model, root, joints)
	elseif animalName == "Chicken" then
		gait = "strut"
		yOffset = buildBird(model, root, joints, {
			bodySize = Vector3.new(1.05, 0.95, 1.32),
			bodyCol = Color3.fromRGB(248, 250, 252),
			headCol = Color3.fromRGB(248, 250, 252),
			wingCol = Color3.fromRGB(241, 245, 249),
			wingSpan = 0.72,
			beakCol = Color3.fromRGB(245, 158, 11),
			beakLen = 0.34,
			tailCol = Color3.fromRGB(241, 245, 249),
			combCol = Color3.fromRGB(220, 38, 38),
			gait = "strut",
		})
	elseif animalName == "Cat" then
		yOffset = buildQuadruped(model, root, joints, {
			bodySize = Vector3.new(0.88, 0.78, 1.55),
			bodyCol = Color3.fromRGB(249, 148, 56),
			bellyCol = Color3.fromRGB(255, 243, 224),
			headSize = Vector3.new(0.82, 0.74, 0.78),
			headOffset = Vector3.new(0, 0.42, -0.92),
			snoutSize = Vector3.new(0.36, 0.24, 0.22),
			snoutCol = Color3.fromRGB(255, 243, 224),
			noseCol = Color3.fromRGB(244, 114, 182),
			legW = 0.22, legH = 0.72,
			pawCol = Color3.fromRGB(255, 250, 245),
			tailLen = 1.15, tailW = 0.16, tailPitch = 42,
			earStyle = "pointed", innerEarCol = Color3.fromRGB(249, 168, 212),
			eyeCol = Color3.fromRGB(34, 197, 94),
			stripes = Color3.fromRGB(194, 88, 22),
		})
	elseif animalName == "Dog" then
		yOffset = buildQuadruped(model, root, joints, {
			bodySize = Vector3.new(0.98, 0.88, 1.72),
			bodyCol = Color3.fromRGB(217, 155, 76),
			bellyCol = Color3.fromRGB(248, 224, 180),
			headSize = Vector3.new(0.86, 0.8, 0.86),
			headOffset = Vector3.new(0, 0.48, -1.0),
			snoutSize = Vector3.new(0.46, 0.34, 0.44),
			snoutCol = Color3.fromRGB(238, 194, 130),
			noseCol = Color3.fromRGB(20, 20, 24),
			legW = 0.25, legH = 0.82,
			tailLen = 0.95, tailW = 0.2, tailPitch = 36,
			earStyle = "floppy", earCol = Color3.fromRGB(168, 108, 46),
		})
	elseif animalName == "Rabbit" then
		gait = "hop"
		yOffset = buildHopper(model, root, joints, false)
	elseif animalName == "Horse" then
		yOffset = buildQuadruped(model, root, joints, {
			bodySize = Vector3.new(1.18, 1.12, 2.25),
			bodyCol = Color3.fromRGB(146, 82, 42),
			headSize = Vector3.new(0.68, 0.78, 1.24),
			headOffset = Vector3.new(0, 1.05, -1.32),
			snoutSize = Vector3.new(0.52, 0.44, 0.48),
			snoutCol = Color3.fromRGB(122, 66, 32),
			legW = 0.26, legH = 1.32,
			pawCol = Color3.fromRGB(24, 24, 27),
			tailLen = 1.25, tailW = 0.24, tailCol = Color3.fromRGB(48, 28, 16), tailPitch = -28,
			earStyle = "pointed",
			maneCol = Color3.fromRGB(48, 28, 16),
		})
	elseif animalName == "Rooster" then
		gait = "strut"
		yOffset = buildBird(model, root, joints, {
			bodySize = Vector3.new(1.12, 1.02, 1.42),
			bodyCol = Color3.fromRGB(180, 68, 24),
			bellyCol = Color3.fromRGB(30, 41, 59),
			headCol = Color3.fromRGB(217, 119, 6),
			neckCol = Color3.fromRGB(250, 204, 21),
			wingCol = Color3.fromRGB(154, 52, 18),
			wingSpan = 0.82,
			beakCol = Color3.fromRGB(250, 204, 21),
			beakLen = 0.36,
			tailCol = Color3.fromRGB(15, 118, 110),
			combCol = Color3.fromRGB(239, 68, 68),
			gait = "strut",
		})
	elseif animalName == "Tortoise" then
		yOffset = buildQuadruped(model, root, joints, {
			bodySize = Vector3.new(1.32, 0.72, 1.56),
			bodyCol = Color3.fromRGB(101, 134, 68),
			headSize = Vector3.new(0.56, 0.5, 0.66),
			headOffset = Vector3.new(0, 0.08, -1.04),
			legW = 0.3, legH = 0.44,
			tailLen = 0.28, tailW = 0.16, tailPitch = -10,
			earStyle = "none",
			shellCol = Color3.fromRGB(113, 82, 42),
			shellRimCol = Color3.fromRGB(180, 138, 62),
		})
	elseif animalName == "Pigeon" then
		gait = "fly"
		yOffset = buildBird(model, root, joints, {
			bodySize = Vector3.new(0.92, 0.84, 1.24),
			bodyCol = Color3.fromRGB(148, 163, 184),
			headCol = Color3.fromRGB(100, 116, 139),
			neckCol = Color3.fromRGB(16, 185, 129),
			wingCol = Color3.fromRGB(100, 116, 139),
			wingBarCol = Color3.fromRGB(30, 41, 59),
			wingSpan = 1.35,
			beakCol = Color3.fromRGB(251, 146, 60),
			beakLen = 0.32,
			tailCol = Color3.fromRGB(71, 85, 105),
			gait = "fly",
		})
	elseif animalName == "Wild Cat" then
		yOffset = buildQuadruped(model, root, joints, {
			bodySize = Vector3.new(0.94, 0.82, 1.66),
			bodyCol = Color3.fromRGB(168, 136, 98),
			bellyCol = Color3.fromRGB(224, 206, 180),
			headSize = Vector3.new(0.84, 0.74, 0.82),
			headOffset = Vector3.new(0, 0.44, -0.96),
			snoutSize = Vector3.new(0.38, 0.26, 0.24),
			snoutCol = Color3.fromRGB(224, 206, 180),
			legW = 0.23, legH = 0.78,
			tailLen = 1.15, tailW = 0.2, tailTipCol = Color3.fromRGB(30, 24, 20), tailPitch = 30,
			earStyle = "pointed", innerEarCol = Color3.fromRGB(196, 154, 132),
			eyeCol = Color3.fromRGB(234, 179, 8),
			stripes = Color3.fromRGB(78, 60, 42),
		})
	elseif animalName == "Lynx" then
		yOffset = buildQuadruped(model, root, joints, {
			bodySize = Vector3.new(1.02, 0.9, 1.68),
			bodyCol = Color3.fromRGB(196, 166, 130),
			bellyCol = Color3.fromRGB(245, 236, 224),
			headSize = Vector3.new(0.88, 0.78, 0.82),
			headOffset = Vector3.new(0, 0.48, -0.96),
			snoutSize = Vector3.new(0.38, 0.26, 0.24),
			snoutCol = Color3.fromRGB(245, 236, 224),
			legW = 0.27, legH = 0.88,
			tailLen = 0.42, tailW = 0.22, tailTipCol = Color3.fromRGB(17, 17, 20), tailPitch = 12,
			earStyle = "tufted", innerEarCol = Color3.fromRGB(230, 186, 172),
			eyeCol = Color3.fromRGB(250, 204, 21),
			spots = Color3.fromRGB(115, 86, 58),
		})
	elseif animalName == "Jaguar" then
		yOffset = buildQuadruped(model, root, joints, {
			bodySize = Vector3.new(1.12, 0.96, 1.98),
			bodyCol = Color3.fromRGB(224, 158, 48),
			bellyCol = Color3.fromRGB(252, 234, 192),
			headSize = Vector3.new(0.94, 0.82, 0.92),
			headOffset = Vector3.new(0, 0.48, -1.14),
			snoutSize = Vector3.new(0.46, 0.32, 0.32),
			snoutCol = Color3.fromRGB(246, 214, 156),
			legW = 0.28, legH = 0.92,
			tailLen = 1.25, tailW = 0.2, tailTipCol = Color3.fromRGB(24, 20, 16), tailPitch = 18,
			earStyle = "round",
			eyeCol = Color3.fromRGB(250, 204, 21),
			spots = Color3.fromRGB(36, 24, 14),
		})
	elseif animalName == "Sparrow" then
		gait = "fly"
		yOffset = buildBird(model, root, joints, {
			bodySize = Vector3.new(0.76, 0.72, 1.02),
			bodyCol = Color3.fromRGB(146, 102, 64),
			bellyCol = Color3.fromRGB(245, 232, 210),
			headCol = Color3.fromRGB(120, 68, 36),
			neckCol = Color3.fromRGB(30, 24, 20),
			wingCol = Color3.fromRGB(108, 72, 42),
			wingSpan = 1.15,
			beakCol = Color3.fromRGB(180, 140, 68),
			beakLen = 0.26,
			tailCol = Color3.fromRGB(92, 60, 34),
			gait = "fly",
		})
	elseif animalName == "Woodpecker" then
		gait = "fly"
		yOffset = buildBird(model, root, joints, {
			bodySize = Vector3.new(0.84, 0.8, 1.18),
			bodyCol = Color3.fromRGB(24, 24, 27),
			bellyCol = Color3.fromRGB(248, 250, 252),
			headCol = Color3.fromRGB(24, 24, 27),
			wingCol = Color3.fromRGB(17, 17, 20),
			wingBarCol = Color3.fromRGB(248, 250, 252),
			wingSpan = 1.32,
			beakCol = Color3.fromRGB(148, 163, 184),
			beakLen = 0.56,
			tailCol = Color3.fromRGB(17, 17, 20),
			crestCol = Color3.fromRGB(239, 68, 68),
			gait = "fly",
		})
	elseif animalName == "Crow" then
		gait = "fly"
		yOffset = buildBird(model, root, joints, {
			bodySize = Vector3.new(0.94, 0.86, 1.34),
			bodyCol = Color3.fromRGB(20, 22, 28),
			headCol = Color3.fromRGB(17, 17, 22),
			wingCol = Color3.fromRGB(28, 30, 38),
			wingSpan = 1.65,
			beakCol = Color3.fromRGB(51, 55, 65),
			beakLen = 0.46,
			tailCol = Color3.fromRGB(17, 17, 22),
			gait = "fly",
			eyeCol = Color3.fromRGB(148, 163, 184),
		})
	elseif animalName == "Hyena" then
		yOffset = buildQuadruped(model, root, joints, {
			bodySize = Vector3.new(1.04, 0.94, 1.82),
			bodyCol = Color3.fromRGB(194, 162, 114),
			headSize = Vector3.new(0.88, 0.82, 0.94),
			headOffset = Vector3.new(0, 0.62, -1.04),
			snoutSize = Vector3.new(0.46, 0.36, 0.42),
			snoutCol = Color3.fromRGB(58, 46, 36),
			legW = 0.26, legH = 0.94,
			tailLen = 0.72, tailW = 0.2, tailTipCol = Color3.fromRGB(36, 28, 20), tailPitch = -18,
			earStyle = "round", earCol = Color3.fromRGB(115, 92, 64),
			spots = Color3.fromRGB(68, 52, 36),
			maneCol = Color3.fromRGB(84, 64, 44),
			slopedBack = true,
		})
	elseif animalName == "Wolf" then
		yOffset = buildQuadruped(model, root, joints, {
			bodySize = Vector3.new(1.02, 0.94, 1.92),
			bodyCol = Color3.fromRGB(130, 142, 158),
			bellyCol = Color3.fromRGB(226, 232, 240),
			headSize = Vector3.new(0.84, 0.8, 0.94),
			headOffset = Vector3.new(0, 0.56, -1.1),
			snoutSize = Vector3.new(0.42, 0.32, 0.52),
			snoutCol = Color3.fromRGB(203, 213, 225),
			legW = 0.24, legH = 0.98,
			tailLen = 1.15, tailW = 0.28, tailTipCol = Color3.fromRGB(51, 65, 85), tailPitch = 14,
			earStyle = "pointed", innerEarCol = Color3.fromRGB(203, 213, 225),
			eyeCol = Color3.fromRGB(250, 204, 21),
		})
	elseif animalName == "Tiger" then
		yOffset = buildQuadruped(model, root, joints, {
			bodySize = Vector3.new(1.18, 1.04, 2.15),
			bodyCol = Color3.fromRGB(245, 130, 32),
			bellyCol = Color3.fromRGB(248, 250, 252),
			headSize = Vector3.new(0.98, 0.88, 0.96),
			headOffset = Vector3.new(0, 0.52, -1.22),
			snoutSize = Vector3.new(0.48, 0.34, 0.34),
			snoutCol = Color3.fromRGB(248, 250, 252),
			legW = 0.3, legH = 0.98,
			pawCol = Color3.fromRGB(248, 250, 252),
			tailLen = 1.38, tailW = 0.2, tailTipCol = Color3.fromRGB(17, 17, 20), tailPitch = 16,
			earStyle = "round",
			eyeCol = Color3.fromRGB(250, 204, 21),
			stripes = Color3.fromRGB(20, 20, 24),
		})
	elseif animalName == "Gecko" then
		yOffset = buildQuadruped(model, root, joints, {
			bodySize = Vector3.new(0.76, 0.44, 1.56),
			bodyCol = Color3.fromRGB(74, 222, 128),
			bellyCol = Color3.fromRGB(220, 252, 231),
			headSize = Vector3.new(0.72, 0.46, 0.72),
			headOffset = Vector3.new(0, 0.08, -0.96),
			legW = 0.18, legH = 0.48,
			tailLen = 1.32, tailW = 0.24, tailPitch = 6,
			earStyle = "none",
			eyeCol = Color3.fromRGB(250, 204, 21),
			spots = Color3.fromRGB(249, 115, 22),
			sprawl = true,
		})
	elseif animalName == "Crocodile" then
		yOffset = buildQuadruped(model, root, joints, {
			bodySize = Vector3.new(1.16, 0.56, 2.35),
			bodyCol = Color3.fromRGB(34, 108, 56),
			bellyCol = Color3.fromRGB(163, 204, 134),
			headSize = Vector3.new(0.88, 0.46, 0.88),
			headOffset = Vector3.new(0, 0.08, -1.42),
			snoutSize = Vector3.new(0.64, 0.32, 1.05),
			snoutCol = Color3.fromRGB(28, 92, 46),
			legW = 0.24, legH = 0.46,
			tailLen = 1.85, tailW = 0.42, tailPitch = 0,
			earStyle = "none",
			eyeCol = Color3.fromRGB(250, 204, 21),
			dorsalScutes = Color3.fromRGB(20, 68, 34),
			sprawl = true,
		})
	elseif animalName == "Rhino" then
		yOffset = buildQuadruped(model, root, joints, {
			bodySize = Vector3.new(1.52, 1.32, 2.45),
			bodyCol = Color3.fromRGB(118, 126, 138),
			headSize = Vector3.new(0.98, 0.92, 1.28),
			headOffset = Vector3.new(0, 0.28, -1.52),
			legW = 0.42, legH = 0.92,
			tailLen = 0.65, tailW = 0.16, tailPitch = -35,
			earStyle = "pointed",
			hornStyle = "rhino", hornCol = Color3.fromRGB(236, 228, 210),
		})
	elseif animalName == "Kangaroo" then
		gait = "hop"
		yOffset = buildHopper(model, root, joints, true)
	elseif animalName == "Anaconda" then
		gait = "slither"
		yOffset = buildAnaconda(model, root, joints)
	elseif animalName == "Cheetah" then
		yOffset = buildQuadruped(model, root, joints, {
			bodySize = Vector3.new(0.88, 0.84, 2.02),
			bodyCol = Color3.fromRGB(245, 196, 82),
			bellyCol = Color3.fromRGB(254, 243, 210),
			headSize = Vector3.new(0.76, 0.72, 0.78),
			headOffset = Vector3.new(0, 0.56, -1.16),
			snoutSize = Vector3.new(0.36, 0.26, 0.28),
			snoutCol = Color3.fromRGB(254, 243, 210),
			legW = 0.21, legH = 1.12,
			tailLen = 1.45, tailW = 0.16, tailTipCol = Color3.fromRGB(248, 250, 252), tailPitch = 14,
			earStyle = "round",
			spots = Color3.fromRGB(24, 20, 16),
			tearMarks = true,
		})
	elseif animalName == "Spider" then
		gait = "spider"
		yOffset = buildSpider(model, root, joints)
	elseif animalName == "Wild Boar" then
		yOffset = buildQuadruped(model, root, joints, {
			bodySize = Vector3.new(1.16, 0.98, 1.78),
			bodyCol = Color3.fromRGB(98, 70, 50),
			headSize = Vector3.new(0.86, 0.78, 0.94),
			headOffset = Vector3.new(0, 0.14, -1.12),
			snoutSize = Vector3.new(0.46, 0.36, 0.42),
			snoutCol = Color3.fromRGB(218, 148, 142),
			legW = 0.26, legH = 0.68,
			pawCol = Color3.fromRGB(28, 24, 22),
			tailLen = 0.48, tailW = 0.14, tailPitch = 28,
			earStyle = "pointed",
			maneCol = Color3.fromRGB(54, 38, 28),
			hornStyle = "tusks",
			slopedBack = true,
		})
	elseif animalName == "Bear" then
		yOffset = buildQuadruped(model, root, joints, {
			bodySize = Vector3.new(1.42, 1.28, 2.15),
			bodyCol = Color3.fromRGB(112, 68, 38),
			headSize = Vector3.new(0.98, 0.92, 0.96),
			headOffset = Vector3.new(0, 0.46, -1.26),
			snoutSize = Vector3.new(0.5, 0.4, 0.44),
			snoutCol = Color3.fromRGB(168, 122, 82),
			legW = 0.38, legH = 0.96,
			pawCol = Color3.fromRGB(52, 34, 22),
			tailLen = 0.26, tailW = 0.28, tailPitch = -10,
			earStyle = "round",
			slopedBack = true,
		})
	elseif animalName == "Elephant" then
		yOffset = buildQuadruped(model, root, joints, {
			bodySize = Vector3.new(1.68, 1.52, 2.48),
			bodyCol = Color3.fromRGB(142, 150, 162),
			headSize = Vector3.new(1.18, 1.15, 1.12),
			headOffset = Vector3.new(0, 0.46, -1.52),
			legW = 0.46, legH = 1.12,
			tailLen = 0.82, tailW = 0.14, tailTipCol = Color3.fromRGB(51, 65, 85), tailPitch = -42,
			earStyle = "elephant", earCol = Color3.fromRGB(130, 138, 150),
			hornStyle = "tusks",
			trunk = true,
		})
	elseif animalName == "Mammoth" then
		yOffset = buildQuadruped(model, root, joints, {
			bodySize = Vector3.new(1.76, 1.62, 2.58),
			bodyCol = Color3.fromRGB(122, 72, 42),
			headSize = Vector3.new(1.22, 1.28, 1.16),
			headOffset = Vector3.new(0, 0.56, -1.56),
			legW = 0.48, legH = 1.16,
			tailLen = 0.72, tailW = 0.18, tailPitch = -38,
			earStyle = "round",
			hornStyle = "mammoth",
			trunk = true,
			slopedBack = true,
		})
	elseif animalName == "Eagle" then
		gait = "fly"
		yOffset = buildBird(model, root, joints, {
			bodySize = Vector3.new(1.06, 0.94, 1.56),
			bodyCol = Color3.fromRGB(88, 52, 28),
			headCol = Color3.fromRGB(248, 250, 252),
			wingCol = Color3.fromRGB(72, 42, 22),
			wingSpan = 2.25,
			beakCol = Color3.fromRGB(245, 158, 11),
			beakLen = 0.48,
			tailCol = Color3.fromRGB(248, 250, 252),
			gait = "fly",
			eyeCol = Color3.fromRGB(250, 204, 21),
		})
	elseif animalName == "Sheep" then
		yOffset = buildQuadruped(model, root, joints, {
			bodySize = Vector3.new(1.16, 1.02, 1.68),
			bodyCol = Color3.fromRGB(248, 250, 252),
			headSize = Vector3.new(0.68, 0.68, 0.78),
			headCol = Color3.fromRGB(36, 38, 44),
			headOffset = Vector3.new(0, 0.36, -1.04),
			legW = 0.22, legH = 0.76, legCol = Color3.fromRGB(36, 38, 44),
			tailLen = 0.32, tailW = 0.28, tailPitch = -14,
			earStyle = "floppy", earCol = Color3.fromRGB(36, 38, 44),
			woolly = true,
		})
	elseif animalName == "Fox" then
		yOffset = buildQuadruped(model, root, joints, {
			bodySize = Vector3.new(0.86, 0.78, 1.64),
			bodyCol = Color3.fromRGB(234, 88, 12),
			bellyCol = Color3.fromRGB(248, 250, 252),
			headSize = Vector3.new(0.76, 0.72, 0.86),
			headOffset = Vector3.new(0, 0.44, -0.98),
			snoutSize = Vector3.new(0.34, 0.26, 0.48),
			snoutCol = Color3.fromRGB(248, 250, 252),
			legW = 0.2, legH = 0.78, legCol = Color3.fromRGB(30, 24, 20),
			tailLen = 1.28, tailW = 0.34, tailTipCol = Color3.fromRGB(248, 250, 252), tailPitch = 16,
			earStyle = "pointed", earCol = Color3.fromRGB(30, 24, 20), innerEarCol = Color3.fromRGB(248, 250, 252),
		})
	elseif animalName == "Deer" then
		yOffset = buildQuadruped(model, root, joints, {
			bodySize = Vector3.new(0.98, 0.96, 1.92),
			bodyCol = Color3.fromRGB(168, 108, 62),
			bellyCol = Color3.fromRGB(245, 232, 210),
			headSize = Vector3.new(0.66, 0.68, 0.92),
			headOffset = Vector3.new(0, 0.94, -1.12),
			snoutSize = Vector3.new(0.38, 0.3, 0.34),
			snoutCol = Color3.fromRGB(224, 194, 162),
			legW = 0.2, legH = 1.24,
			pawCol = Color3.fromRGB(30, 24, 20),
			tailLen = 0.34, tailW = 0.22, tailCol = Color3.fromRGB(248, 250, 252), tailPitch = 22,
			earStyle = "pointed",
			hornStyle = "antlers", hornCol = Color3.fromRGB(214, 194, 162),
		})
	elseif animalName == "Gazelle" then
		yOffset = buildQuadruped(model, root, joints, {
			bodySize = Vector3.new(0.84, 0.86, 1.78),
			bodyCol = Color3.fromRGB(214, 166, 106),
			bellyCol = Color3.fromRGB(248, 250, 252),
			headSize = Vector3.new(0.58, 0.62, 0.84),
			headOffset = Vector3.new(0, 0.92, -1.04),
			legW = 0.17, legH = 1.22,
			pawCol = Color3.fromRGB(24, 24, 27),
			tailLen = 0.42, tailW = 0.14, tailCol = Color3.fromRGB(24, 24, 27), tailPitch = -12,
			earStyle = "pointed",
			flankStripe = Color3.fromRGB(24, 24, 27),
			hornStyle = "gazelle", hornCol = Color3.fromRGB(58, 52, 46),
		})
	elseif animalName == "Lion" then
		yOffset = buildQuadruped(model, root, joints, {
			bodySize = Vector3.new(1.18, 1.06, 2.15),
			bodyCol = Color3.fromRGB(217, 164, 72),
			bellyCol = Color3.fromRGB(245, 220, 164),
			headSize = Vector3.new(0.96, 0.9, 0.96),
			headOffset = Vector3.new(0, 0.56, -1.24),
			snoutSize = Vector3.new(0.48, 0.36, 0.36),
			snoutCol = Color3.fromRGB(238, 206, 146),
			legW = 0.3, legH = 1.0,
			tailLen = 1.38, tailW = 0.18, tailTipCol = Color3.fromRGB(108, 54, 18), tailPitch = 16,
			earStyle = "round",
			maneCol = Color3.fromRGB(132, 68, 22),
			eyeCol = Color3.fromRGB(250, 204, 21),
		})
	elseif animalName == "T-Rex" then
		gait = "biped"
		yOffset = buildTRex(model, root, joints)
	elseif animalName == "Goat" then
		yOffset = buildQuadruped(model, root, joints, {
			bodySize = Vector3.new(0.94, 0.88, 1.66),
			bodyCol = Color3.fromRGB(238, 236, 228),
			headSize = Vector3.new(0.66, 0.68, 0.86),
			headOffset = Vector3.new(0, 0.66, -1.0),
			legW = 0.22, legH = 0.94,
			pawCol = Color3.fromRGB(36, 36, 40),
			tailLen = 0.32, tailW = 0.18, tailPitch = 38,
			earStyle = "floppy",
			beardCol = Color3.fromRGB(220, 218, 210),
			hornStyle = "goat", hornCol = Color3.fromRGB(98, 92, 84),
		})
	elseif animalName == "Moose" then
		yOffset = buildQuadruped(model, root, joints, {
			bodySize = Vector3.new(1.32, 1.24, 2.35),
			bodyCol = Color3.fromRGB(82, 54, 36),
			headSize = Vector3.new(0.78, 0.82, 1.18),
			headOffset = Vector3.new(0, 0.96, -1.42),
			snoutSize = Vector3.new(0.62, 0.52, 0.56),
			snoutCol = Color3.fromRGB(68, 44, 28),
			legW = 0.28, legH = 1.38, legCol = Color3.fromRGB(115, 96, 80),
			tailLen = 0.28, tailW = 0.2, tailPitch = -14,
			earStyle = "pointed",
			beardCol = Color3.fromRGB(68, 44, 28),
			hornStyle = "moose", hornCol = Color3.fromRGB(224, 206, 174),
			slopedBack = true,
		})
	elseif animalName == "Reindeer" then
		yOffset = buildQuadruped(model, root, joints, {
			bodySize = Vector3.new(1.06, 1.02, 2.02),
			bodyCol = Color3.fromRGB(142, 118, 98),
			bellyCol = Color3.fromRGB(238, 236, 230),
			headSize = Vector3.new(0.7, 0.72, 0.96),
			headOffset = Vector3.new(0, 0.92, -1.2),
			snoutSize = Vector3.new(0.42, 0.34, 0.4),
			snoutCol = Color3.fromRGB(186, 168, 150),
			legW = 0.22, legH = 1.22,
			pawCol = Color3.fromRGB(36, 32, 28),
			tailLen = 0.32, tailW = 0.22, tailCol = Color3.fromRGB(248, 250, 252), tailPitch = 18,
			earStyle = "pointed",
			hornStyle = "antlers", hornCol = Color3.fromRGB(214, 198, 172),
			redNose = true,
		})
	elseif animalName == "Antelope" then
		yOffset = buildQuadruped(model, root, joints, {
			bodySize = Vector3.new(0.96, 0.96, 1.94),
			bodyCol = Color3.fromRGB(48, 38, 34),
			bellyCol = Color3.fromRGB(248, 250, 252),
			headSize = Vector3.new(0.64, 0.68, 0.92),
			headOffset = Vector3.new(0, 0.96, -1.12),
			snoutSize = Vector3.new(0.38, 0.3, 0.38),
			snoutCol = Color3.fromRGB(248, 250, 252),
			legW = 0.2, legH = 1.26,
			tailLen = 0.56, tailW = 0.16, tailTipCol = Color3.fromRGB(17, 17, 20), tailPitch = -22,
			earStyle = "pointed",
			maneCol = Color3.fromRGB(24, 20, 18),
			hornStyle = "sable", hornCol = Color3.fromRGB(82, 76, 70),
		})
	elseif animalName == "Griffin" then
		gait = "fly"
		yOffset = buildMythicWinged(model, root, joints, false)
	elseif animalName == "Dragon" then
		gait = "fly"
		yOffset = buildMythicWinged(model, root, joints, true)
	else
		-- Safe fallback quadruped
		yOffset = buildQuadruped(model, root, joints, {
			bodySize = Vector3.new(0.95, 0.85, 1.6),
			bodyCol = Color3.fromRGB(148, 163, 184),
			headSize = Vector3.new(0.8, 0.75, 0.8),
			headOffset = Vector3.new(0, 0.45, -0.95),
			legW = 0.24, legH = 0.8,
			tailLen = 0.9, tailW = 0.18,
		})
	end

	return {
		model = model,
		root = root,
		gait = gait,
		yOffset = yOffset,
		joints = joints,
	}
end

-- Animate an articulated 3D animal companion smoothly each Heartbeat
function AnimalModels.Animate(rig: AnimalRig, t: number, phase: number, isMoving: boolean)
	local j = rig.joints
	local rate = isMoving and 13.5 or 3.2
	local amp = isMoving and 1.0 or 0.16
	local s = math.sin(t * rate + phase)
	local c = math.cos(t * rate + phase)

	if rig.gait == "quadruped" then
		if j.body then
			local bob = isMoving and math.abs(s) * 0.22 or math.sin(t * 2.6 + phase) * 0.04
			local pitch = isMoving and c * math.rad(6) or 0
			j.body.motor.C0 = j.body.baseC0 * CFrame.new(0, bob, 0) * CFrame.Angles(pitch, 0, 0)
		end
		local stride = math.rad(38) * amp
		if j.legFL then j.legFL.motor.C0 = j.legFL.baseC0 * CFrame.Angles(s * stride, 0, 0) end
		if j.legBR then j.legBR.motor.C0 = j.legBR.baseC0 * CFrame.Angles(s * stride, 0, 0) end
		if j.legFR then j.legFR.motor.C0 = j.legFR.baseC0 * CFrame.Angles(-s * stride, 0, 0) end
		if j.legBL then j.legBL.motor.C0 = j.legBL.baseC0 * CFrame.Angles(-s * stride, 0, 0) end
		if j.head then
			j.head.motor.C0 = j.head.baseC0 * CFrame.Angles(math.sin(t * (isMoving and 13.5 or 2.4) + phase) * math.rad(isMoving and 5 or 3), 0, 0)
		end
		if j.tail then
			j.tail.motor.C0 = j.tail.baseC0 * CFrame.Angles(0, math.sin(t * (isMoving and 11 or 4.5) + phase) * math.rad(24), 0)
		end
		if j.trunk then
			j.trunk.motor.C0 = j.trunk.baseC0 * CFrame.Angles(math.sin(t * 4.5 + phase) * math.rad(16), 0, 0)
		end
		if j.wingL and j.wingR then
			local flap = math.sin(t * 4.2 + phase) * math.rad(14)
			j.wingL.motor.C0 = j.wingL.baseC0 * CFrame.Angles(0, flap, 0)
			j.wingR.motor.C0 = j.wingR.baseC0 * CFrame.Angles(0, -flap, 0)
		end

	elseif rig.gait == "hop" then
		local hopCycle = math.max(0, math.sin(t * (isMoving and 9.5 or 2.5) + phase))
		if j.body then
			local lift = isMoving and (hopCycle * 0.95) or (math.sin(t * 2.5 + phase) * 0.05)
			local tilt = isMoving and ((hopCycle - 0.35) * math.rad(20)) or 0
			j.body.motor.C0 = j.body.baseC0 * CFrame.new(0, lift, 0) * CFrame.Angles(tilt, 0, 0)
		end
		local kick = isMoving and (hopCycle * math.rad(46) - math.rad(16)) or 0
		if j.legBL then j.legBL.motor.C0 = j.legBL.baseC0 * CFrame.Angles(-kick, 0, 0) end
		if j.legBR then j.legBR.motor.C0 = j.legBR.baseC0 * CFrame.Angles(-kick, 0, 0) end
		if j.legFL then j.legFL.motor.C0 = j.legFL.baseC0 * CFrame.Angles(kick * 0.45, 0, 0) end
		if j.legFR then j.legFR.motor.C0 = j.legFR.baseC0 * CFrame.Angles(kick * 0.45, 0, 0) end
		if j.tail then
			j.tail.motor.C0 = j.tail.baseC0 * CFrame.Angles(math.sin(t * 9.5 + phase) * math.rad(10 * amp), 0, 0)
		end

	elseif rig.gait == "fly" then
		local flapRate = isMoving and 15.0 or 8.5
		local flap = math.sin(t * flapRate + phase) * math.rad(isMoving and 44 or 28)
		if j.body then
			j.body.motor.C0 = j.body.baseC0 * CFrame.new(0, math.cos(t * flapRate + phase) * 0.24, 0) * CFrame.Angles(isMoving and math.rad(-10) or 0, 0, 0)
		end
		if j.wingL then j.wingL.motor.C0 = j.wingL.baseC0 * CFrame.Angles(0, 0, -flap) end
		if j.wingR then j.wingR.motor.C0 = j.wingR.baseC0 * CFrame.Angles(0, 0, flap) end
		if j.tail then
			j.tail.motor.C0 = j.tail.baseC0 * CFrame.Angles(math.sin(t * flapRate + phase) * math.rad(12), math.sin(t * 4 + phase) * math.rad(10), 0)
		end
		if j.legBL then j.legBL.motor.C0 = j.legBL.baseC0 * CFrame.Angles(isMoving and math.rad(-32) or 0, 0, 0) end
		if j.legBR then j.legBR.motor.C0 = j.legBR.baseC0 * CFrame.Angles(isMoving and math.rad(-32) or 0, 0, 0) end

	elseif rig.gait == "strut" then
		local stride = math.rad(36) * amp
		if j.body then
			j.body.motor.C0 = j.body.baseC0 * CFrame.new(0, math.abs(s) * 0.18 * amp, 0) * CFrame.Angles(0, 0, s * math.rad(7) * amp)
		end
		if j.legBL then j.legBL.motor.C0 = j.legBL.baseC0 * CFrame.Angles(s * stride, 0, 0) end
		if j.legBR then j.legBR.motor.C0 = j.legBR.baseC0 * CFrame.Angles(-s * stride, 0, 0) end
		local flap = math.abs(s) * math.rad(isMoving and 36 or 6)
		if j.wingL then j.wingL.motor.C0 = j.wingL.baseC0 * CFrame.Angles(0, 0, -flap) end
		if j.wingR then j.wingR.motor.C0 = j.wingR.baseC0 * CFrame.Angles(0, 0, flap) end
		if j.head then
			j.head.motor.C0 = j.head.baseC0 * CFrame.Angles(math.sin(t * (isMoving and 14 or 3) + phase) * math.rad(12), 0, 0)
		end

	elseif rig.gait == "slither" then
		local wRate = isMoving and 11.5 or 3.5
		local wAmp = isMoving and math.rad(24) or math.rad(8)
		if j.body then
			j.body.motor.C0 = j.body.baseC0 * CFrame.new(math.sin(t * wRate + phase) * (isMoving and 0.22 or 0.05), 0, 0)
		end
		for idx = 1, 6 do
			local seg = j["seg" .. tostring(idx)]
			if seg then
				seg.motor.C0 = seg.baseC0 * CFrame.Angles(0, math.sin(t * wRate + phase - idx * 0.75) * wAmp, 0)
			end
		end

	elseif rig.gait == "snail" then
		if j.body then
			j.body.motor.C0 = j.body.baseC0 * CFrame.new(0, math.sin(t * 4.5 + phase) * 0.04, 0) * CFrame.Angles(0, 0, math.sin(t * 3.5 + phase) * math.rad(5))
		end
		local sway = math.sin(t * 4.2 + phase) * math.rad(14)
		if j.stalkL then j.stalkL.motor.C0 = j.stalkL.baseC0 * CFrame.Angles(sway, 0, 0) end
		if j.stalkR then j.stalkR.motor.C0 = j.stalkR.baseC0 * CFrame.Angles(-sway, 0, 0) end

	elseif rig.gait == "spider" then
		local scRate = isMoving and 18.0 or 3.5
		local scAmp = isMoving and math.rad(26) or math.rad(5)
		if j.body then
			j.body.motor.C0 = j.body.baseC0 * CFrame.new(0, math.abs(math.sin(t * scRate + phase)) * (isMoving and 0.12 or 0.02), 0)
		end
		for idx = 1, 4 do
			local dir = (idx % 2 == 0) and 1 or -1
			local a = math.sin(t * scRate + phase) * scAmp * dir
			local l = j["spL" .. tostring(idx)]
			local r = j["spR" .. tostring(idx)]
			if l then l.motor.C0 = l.baseC0 * CFrame.Angles(0, a, math.abs(a) * 0.35) end
			if r then r.motor.C0 = r.baseC0 * CFrame.Angles(0, a, -math.abs(a) * 0.35) end
		end

	elseif rig.gait == "biped" then
		local stride = math.rad(42) * amp
		if j.body then
			j.body.motor.C0 = j.body.baseC0 * CFrame.new(0, math.abs(s) * 0.28 * amp, 0) * CFrame.Angles(c * math.rad(7) * amp, 0, 0)
		end
		if j.legBL then j.legBL.motor.C0 = j.legBL.baseC0 * CFrame.Angles(s * stride, 0, 0) end
		if j.legBR then j.legBR.motor.C0 = j.legBR.baseC0 * CFrame.Angles(-s * stride, 0, 0) end
		if j.tail then
			j.tail.motor.C0 = j.tail.baseC0 * CFrame.Angles(0, math.sin(t * (isMoving and 8 or 3) + phase) * math.rad(16), 0)
		end
		if j.jaw then
			j.jaw.motor.C0 = j.jaw.baseC0 * CFrame.Angles(math.abs(math.sin(t * 3.5 + phase)) * math.rad(isMoving and 22 or 8), 0, 0)
		end
	end
end

return AnimalModels
