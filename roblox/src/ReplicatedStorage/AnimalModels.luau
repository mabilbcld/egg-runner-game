--!strict
-- Realistic, organically sculpted full-body 3D animal companions & gait animator for all 42 animals.
-- Uses smooth 3-axis ellipsoids (SpecialMesh Sphere), rounded capsules (SpecialMesh Head),
-- curved multi-segment necks/tails/trunks/horns, muscular two-segment limbs, and layered feathered/membranous
-- wings so every companion has natural, lifelike anatomy instead of boxy cubes.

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

local function basePart(model: Model, name: string, size: Vector3, color: Color3, material: Enum.Material?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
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

-- Smooth 3-axis organic ellipsoid (scales independently along X, Y, Z with zero boxy corners)
local function ellipsoid(model: Model, name: string, size: Vector3, color: Color3, material: Enum.Material?): Part
	local p = basePart(model, name, size, color, material)
	local m = Instance.new("SpecialMesh")
	m.MeshType = Enum.MeshType.Sphere
	m.Scale = Vector3.new(1, 1, 1)
	m.Parent = p
	return p
end

-- Smooth rounded vertical cylinder/capsule along Y (great for legs, hooves, curved horn/antler segments)
local function capsule(model: Model, name: string, size: Vector3, color: Color3, material: Enum.Material?): Part
	local p = basePart(model, name, size, color, material)
	local m = Instance.new("SpecialMesh")
	m.MeshType = Enum.MeshType.Head
	m.Scale = Vector3.new(1, 1, 1)
	m.Parent = p
	return p
end

-- Tapered wedge for sharp beaks, claws, spines
local function wedge(model: Model, name: string, size: Vector3, color: Color3, material: Enum.Material?): Part
	local p = basePart(model, name, size, color, material)
	local m = Instance.new("SpecialMesh")
	m.MeshType = Enum.MeshType.Wedge
	m.Scale = Vector3.new(1, 1, 1)
	m.Parent = p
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

-- Bridge two local points on a parent part with a smooth organic ellipsoid (great for necks!)
local function weldBridge(
	model: Model,
	parentPart: BasePart,
	name: string,
	pA: Vector3,
	pB: Vector3,
	widthX: number,
	heightY: number,
	color: Color3,
	material: Enum.Material?
): Part
	local delta = pB - pA
	local len = math.max(0.15, delta.Magnitude)
	local mid = (pA + pB) * 0.5
	local seg = ellipsoid(model, name, Vector3.new(widthX, heightY, len * 1.24), color, material)
	weld(parentPart, seg, CFrame.lookAt(mid, pB))
	return seg
end

local function addEyes(model: Model, head: BasePart, spreadX: number, y: number, z: number, size: number, irisCol: Color3?)
	local col = irisCol or Color3.fromRGB(15, 23, 42)
	for _, side in ipairs({ -1, 1 }) do
		local eye = ellipsoid(model, "Eye", Vector3.new(size, size * 1.05, size * 0.72), col)
		weld(head, eye, CFrame.new(side * spreadX, y, z))
		local glint = ellipsoid(model, "EyeGlint", Vector3.new(size * 0.36, size * 0.36, size * 0.36), Color3.new(1, 1, 1), Enum.Material.Neon)
		weld(eye, glint, CFrame.new(-side * size * 0.14, size * 0.18, -size * 0.28))
	end
end

-- Sculpted 2-part organic leg (muscular upper thigh/shoulder + slender lower shin + rounded paw/hoof)
local function addOrganicLeg(
	model: Model,
	body: BasePart,
	joints: { [string]: JointEntry },
	key: string,
	attachPos: Vector3,
	legW: number,
	legH: number,
	legCol: Color3,
	pawCol: Color3?,
	isHoof: boolean?,
	sprawlSign: number?,
	isHind: boolean?
)
	local upperH = legH * 0.56
	local lowerH = legH * 0.52
	local upperW = legW * (isHind and 1.38 or 1.24)
	local upperD = legW * (isHind and 1.48 or 1.26)
	local lowerW = legW * 0.84

	local upper = ellipsoid(model, key .. "_Upper", Vector3.new(upperW, upperH, upperD), legCol)
	local roll = sprawlSign and (sprawlSign * math.rad(34)) or 0
	local upperPitch = isHind and math.rad(10) or math.rad(-5)
	joint(
		joints,
		key,
		body,
		upper,
		CFrame.new(attachPos) * CFrame.Angles(upperPitch, 0, roll),
		CFrame.new(0, upperH * 0.38, 0)
	)

	local lower = capsule(model, key .. "_Shin", Vector3.new(lowerW, lowerH, lowerW * 1.05), legCol)
	local kneeRoll = sprawlSign and (-sprawlSign * math.rad(28)) or 0
	local lowerPitch = isHind and math.rad(-14) or math.rad(6)
	weld(upper, lower, CFrame.new(0, -upperH * 0.42 - lowerH * 0.34, isHind and (legW * 0.18) or 0) * CFrame.Angles(lowerPitch, 0, kneeRoll))

	local footCol = pawCol or legCol
	if isHoof then
		local hoof = capsule(model, key .. "_Hoof", Vector3.new(lowerW * 1.08, legH * 0.18, lowerW * 1.18), footCol)
		weld(lower, hoof, CFrame.new(0, -lowerH * 0.48, -lowerW * 0.08))
	else
		local paw = ellipsoid(model, key .. "_Paw", Vector3.new(lowerW * 1.26, legH * 0.18, lowerW * 1.52), footCol)
		weld(lower, paw, CFrame.new(0, -lowerH * 0.48, -lowerW * 0.24))
	end
end

-- Multi-segment smooth curved feathered/bushy/sleek tail
local function addOrganicTail(
	model: Model,
	body: BasePart,
	joints: { [string]: JointEntry },
	attachPos: Vector3,
	tailLen: number,
	tailW: number,
	tailCol: Color3,
	tailTipCol: Color3?,
	tailPitchDeg: number?,
	bushy: boolean?
)
	if tailLen <= 0 then
		return
	end
	local seg1Len = tailLen * 0.56
	local seg2Len = tailLen * 0.54
	local w1 = tailW * (bushy and 1.35 or 1.05)
	local w2 = tailW * (bushy and 1.45 or 0.72)

	local base = ellipsoid(model, "TailBase", Vector3.new(w1, w1, seg1Len), tailCol, bushy and Enum.Material.Fabric or Enum.Material.SmoothPlastic)
	local pitch = math.rad(tailPitchDeg or 20)
	joint(
		joints,
		"tail",
		body,
		base,
		CFrame.new(attachPos) * CFrame.Angles(pitch, 0, 0),
		CFrame.new(0, 0, -seg1Len * 0.42)
	)

	if tailLen > 0.45 then
		local midCurve = math.rad(bushy and 10 or -14)
		local seg2 = ellipsoid(model, "TailEnd", Vector3.new(w2, w2, seg2Len), tailCol, bushy and Enum.Material.Fabric or Enum.Material.SmoothPlastic)
		weld(base, seg2, CFrame.new(0, seg2Len * 0.08, seg1Len * 0.42 + seg2Len * 0.32) * CFrame.Angles(midCurve, 0, 0))
		if tailTipCol then
			local tip = ellipsoid(model, "TailTip", Vector3.new(w2 * 1.32, w2 * 1.32, math.max(0.28, w2 * 1.55)), tailTipCol, Enum.Material.Fabric)
			weld(seg2, tip, CFrame.new(0, 0, seg2Len * 0.46))
		end
	elseif tailTipCol then
		local tip = ellipsoid(model, "TailTip", Vector3.new(w1 * 1.15, w1 * 1.15, w1 * 1.25), tailTipCol, Enum.Material.Fabric)
		weld(base, tip, CFrame.new(0, 0, seg1Len * 0.44))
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
	hoofed: boolean?,
	tailLen: number,
	tailW: number,
	tailCol: Color3?,
	tailTipCol: Color3?,
	tailPitch: number?,
	bushyTail: boolean?,
	earStyle: string?, -- "pointed" | "floppy" | "round" | "tufted" | "elephant" | "none"
	earCol: Color3?,
	innerEarCol: Color3?,
	eyeCol: Color3?,
	stripes: Color3?,
	spots: Color3?,
	rosetteInner: Color3?,
	maneCol: Color3?,
	neckRuffCol: Color3?,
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
	faceStripes: Color3?,
	crocTeeth: boolean?,
}

local function buildQuadruped(model: Model, root: BasePart, joints: { [string]: JointEntry }, spec: QuadSpec): number
	local bs = spec.bodySize
	local legH = spec.legH
	local legW = spec.legW
	local bodyCol = spec.bodyCol
	local headCol = spec.headCol or bodyCol
	local legCol = spec.legCol or bodyCol
	local tailCol = spec.tailCol or bodyCol
	local furMat = (spec.woolly or spec.hornStyle == "mammoth") and Enum.Material.Fabric or Enum.Material.SmoothPlastic

	-- Sculpted organic torso: ribcage + muscular front chest + rounded haunches
	local body = ellipsoid(model, "Body", Vector3.new(bs.X * 0.96, bs.Y * 0.98, bs.Z * 1.06), bodyCol, furMat)
	joint(joints, "body", root, body, CFrame.new(0, 0, 0))

	local chest = ellipsoid(model, "Chest", Vector3.new(bs.X * 1.06, bs.Y * 1.04, bs.Z * 0.56), bodyCol, furMat)
	weld(body, chest, CFrame.new(0, bs.Y * 0.04, -bs.Z * 0.28))

	local rump = ellipsoid(model, "Haunches", Vector3.new(bs.X * 1.02, bs.Y * 1.0, bs.Z * 0.54), bodyCol, furMat)
	weld(body, rump, CFrame.new(0, bs.Y * 0.02, bs.Z * 0.28))

	if spec.bellyCol then
		local belly = ellipsoid(model, "Belly", Vector3.new(bs.X * 0.78, bs.Y * 0.44, bs.Z * 0.88), spec.bellyCol)
		weld(body, belly, CFrame.new(0, -bs.Y * 0.34, 0))
	end

	if spec.woolly then
		for _, pos in ipairs({
			Vector3.new(0, bs.Y * 0.34, -bs.Z * 0.28),
			Vector3.new(0, bs.Y * 0.38, 0.02),
			Vector3.new(0, bs.Y * 0.34, bs.Z * 0.28),
			Vector3.new(-bs.X * 0.38, bs.Y * 0.14, -bs.Z * 0.18),
			Vector3.new(bs.X * 0.38, bs.Y * 0.14, -bs.Z * 0.18),
			Vector3.new(-bs.X * 0.38, bs.Y * 0.14, bs.Z * 0.2),
			Vector3.new(bs.X * 0.38, bs.Y * 0.14, bs.Z * 0.2),
			Vector3.new(0, bs.Y * 0.14, bs.Z * 0.44),
		}) do
			local puff = ellipsoid(model, "WoolPuff", Vector3.new(bs.X * 0.6, bs.Y * 0.58, bs.Z * 0.44), bodyCol, Enum.Material.Fabric)
			weld(body, puff, CFrame.new(pos))
		end
	end

	if spec.shellCol then
		-- Realistic domed oval tortoise carapace with raised oval scutes and curved rim
		local dome = ellipsoid(model, "ShellDome", Vector3.new(bs.X * 1.24, bs.Y * 1.38, bs.Z * 1.18), spec.shellCol)
		weld(body, dome, CFrame.new(0, bs.Y * 0.32, 0))
		local rim = ellipsoid(model, "ShellRim", Vector3.new(bs.X * 1.32, bs.Y * 0.36, bs.Z * 1.24), spec.shellRimCol or Color3.fromRGB(161, 118, 48))
		weld(body, rim, CFrame.new(0, -bs.Y * 0.04, 0))
		for _, pz in ipairs({ -bs.Z * 0.24, 0.0, bs.Z * 0.24 }) do
			local scute = ellipsoid(model, "ShellScute", Vector3.new(bs.X * 0.54, bs.Y * 0.26, bs.Z * 0.26), spec.shellRimCol or Color3.fromRGB(180, 138, 62))
			weld(body, scute, CFrame.new(0, bs.Y * 0.92, pz))
		end
	end

	if spec.stripes then
		for idx = -2, 2 do
			local z = idx * bs.Z * 0.15
			local taper = 1 - math.abs(idx) * 0.05
			local st = ellipsoid(model, "Stripe_" .. tostring(idx), Vector3.new(bs.X * 1.04 * taper, bs.Y * 0.88 * taper, bs.Z * 0.095), spec.stripes)
			weld(body, st, CFrame.new(0, bs.Y * 0.12, z))
		end
	end

	if spec.spots then
		for _, sp in ipairs({
			Vector3.new(-bs.X * 0.47, bs.Y * 0.14, -bs.Z * 0.24),
			Vector3.new(bs.X * 0.47, bs.Y * 0.16, -bs.Z * 0.18),
			Vector3.new(-bs.X * 0.49, -bs.Y * 0.04, bs.Z * 0.02),
			Vector3.new(bs.X * 0.49, -bs.Y * 0.02, bs.Z * 0.08),
			Vector3.new(-bs.X * 0.46, bs.Y * 0.16, bs.Z * 0.26),
			Vector3.new(bs.X * 0.46, bs.Y * 0.12, bs.Z * 0.28),
			Vector3.new(-bs.X * 0.22, bs.Y * 0.46, -bs.Z * 0.08),
			Vector3.new(bs.X * 0.22, bs.Y * 0.46, bs.Z * 0.16),
		}) do
			local dot = ellipsoid(model, "Spot", Vector3.new(0.18, 0.22, 0.22), spec.spots)
			weld(body, dot, CFrame.new(sp))
			if spec.rosetteInner then
				local center = ellipsoid(model, "RosetteInner", Vector3.new(0.19, 0.11, 0.11), spec.rosetteInner)
				weld(dot, center, CFrame.identity)
			end
		end
	end

	if spec.flankStripe then
		for _, side in ipairs({ -1, 1 }) do
			local fs = ellipsoid(model, "FlankStripe", Vector3.new(0.12, bs.Y * 0.22, bs.Z * 0.78), spec.flankStripe)
			weld(body, fs, CFrame.new(side * (bs.X * 0.46), -bs.Y * 0.12, 0))
		end
	end

	if spec.dorsalScutes then
		for idx = -3, 3 do
			for _, side in ipairs({ -1, 1 }) do
				local sc = ellipsoid(model, "Scute", Vector3.new(bs.X * 0.2, 0.16, bs.Z * 0.11), spec.dorsalScutes)
				weld(body, sc, CFrame.new(side * bs.X * 0.18, bs.Y * 0.46, idx * bs.Z * 0.12))
			end
		end
	end

	if spec.slopedBack then
		local hump = ellipsoid(model, "ShoulderHump", Vector3.new(bs.X * 0.96, bs.Y * 0.62, bs.Z * 0.56), bodyCol, furMat)
		weld(body, hump, CFrame.new(0, bs.Y * 0.38, -bs.Z * 0.24))
	end

	-- Organic Curved Neck bridging chest seamlessly into head
	local hs = spec.headSize
	local neckStart = Vector3.new(0, bs.Y * 0.14, -bs.Z * 0.36)
	local neckEnd = spec.headOffset + Vector3.new(0, -hs.Y * 0.08, hs.Z * 0.26)
	local neckW = math.min(bs.X * 0.64, hs.X * 0.88)
	local neckH = math.min(bs.Y * 0.64, hs.Y * 0.92)
	local neckMid = (neckStart + neckEnd) * 0.5 + Vector3.new(0, 0.06, -0.05)
	if (neckEnd - neckStart).Magnitude > 0.35 then
		weldBridge(model, body, "NeckLower", neckStart, neckMid, neckW * 1.12, neckH * 1.12, bodyCol, furMat)
		weldBridge(model, body, "NeckUpper", neckMid, neckEnd, neckW * 0.92, neckH * 0.92, bodyCol, furMat)
	else
		weldBridge(model, body, "Neck", neckStart, neckEnd, neckW, neckH, bodyCol, furMat)
	end

	if spec.neckRuffCol then
		local ruff = ellipsoid(model, "NeckRuff", Vector3.new(neckW * 1.48, neckH * 1.38, 0.52), spec.neckRuffCol, Enum.Material.Fabric)
		weld(body, ruff, CFrame.new(neckMid + Vector3.new(0, -0.04, -0.06)))
	end

	-- Sculpted Rounded Head
	local head = ellipsoid(model, "Head", Vector3.new(hs.X * 1.06, hs.Y * 1.04, hs.Z * 1.08), headCol, furMat)
	joint(joints, "head", body, head, CFrame.new(spec.headOffset))

	-- Subtle rounded cheek/brow fullness
	local cheeks = ellipsoid(model, "Cheeks", Vector3.new(hs.X * 1.08, hs.Y * 0.56, hs.Z * 0.64), spec.bellyCol or headCol, furMat)
	weld(head, cheeks, CFrame.new(0, -hs.Y * 0.16, -hs.Z * 0.1))

	if spec.maneCol then
		if spec.earStyle == "round" then
			-- Lush layered lion mane encircling head & neck
			local maneCore = ellipsoid(model, "LionMane", Vector3.new(hs.X * 1.62, hs.Y * 1.56, hs.Z * 1.06), spec.maneCol, Enum.Material.Fabric)
			weld(head, maneCore, CFrame.new(0, -0.04, hs.Z * 0.24))
			for idx = 0, 7 do
				local ang = (idx / 8) * math.pi * 2
				local tuft = ellipsoid(model, "ManeTuft", Vector3.new(hs.X * 0.58, hs.Y * 0.58, hs.Z * 0.58), spec.maneCol, Enum.Material.Fabric)
				weld(head, tuft, CFrame.new(math.cos(ang) * hs.X * 0.58, math.sin(ang) * hs.Y * 0.56 - 0.04, hs.Z * 0.18))
			end
		else
			-- Organic crest of flowing mane tufts along neck & shoulders (Horse / Hyena / Boar / Antelope)
			for idx = 0, 4 do
				local alpha = idx / 4
				local p = neckStart:Lerp(neckEnd, alpha) + Vector3.new(0, neckH * 0.52, 0.1)
				local tuft = ellipsoid(model, "ManeCrest_" .. tostring(idx), Vector3.new(0.24, 0.36, 0.36), spec.maneCol, Enum.Material.Fabric)
				weld(body, tuft, CFrame.new(p))
			end
		end
	end

	-- Tapered Organic Snout, Lower Jaw & Glossy Nose
	if spec.snoutSize then
		local ss = spec.snoutSize
		local snout = ellipsoid(model, "Snout", Vector3.new(ss.X * 1.06, ss.Y * 1.04, ss.Z * 1.24), spec.snoutCol or headCol)
		weld(head, snout, CFrame.new(0, -hs.Y * 0.14, -hs.Z * 0.44 - ss.Z * 0.32))

		local chin = ellipsoid(model, "Jaw", Vector3.new(ss.X * 0.84, ss.Y * 0.54, ss.Z * 1.0), spec.bellyCol or spec.snoutCol or headCol)
		weld(snout, chin, CFrame.new(0, -ss.Y * 0.32, ss.Z * 0.06))

		if spec.crocTeeth then
			for _, side in ipairs({ -1, 1 }) do
				for idx = -1, 1 do
					local tooth = wedge(model, "CrocTooth", Vector3.new(0.08, 0.16, 0.08), Color3.new(1, 1, 1))
					weld(snout, tooth, CFrame.new(side * ss.X * 0.42, -ss.Y * 0.32, idx * ss.Z * 0.26) * CFrame.Angles(math.rad(180), 0, 0))
				end
			end
		end

		local noseCol = spec.redNose and Color3.fromRGB(239, 68, 68) or (spec.noseCol or Color3.fromRGB(24, 24, 27))
		local noseMat = spec.redNose and Enum.Material.Neon or Enum.Material.SmoothPlastic
		local nose = ellipsoid(model, "Nose", Vector3.new(ss.X * 0.48, ss.Y * 0.42, 0.2), noseCol, noseMat)
		weld(snout, nose, CFrame.new(0, ss.Y * 0.14, -ss.Z * 0.56))
	end

	if spec.beardCol then
		local beard = ellipsoid(model, "Goatee", Vector3.new(0.24, 0.46, 0.24), spec.beardCol, Enum.Material.Fabric)
		weld(head, beard, CFrame.new(0, -hs.Y * 0.58, -hs.Z * 0.36))
	end

	if spec.tearMarks then
		for _, side in ipairs({ -1, 1 }) do
			local tm = ellipsoid(model, "TearMark", Vector3.new(0.09, 0.36, 0.09), Color3.fromRGB(17, 17, 20))
			weld(head, tm, CFrame.new(side * hs.X * 0.2, -hs.Y * 0.1, -hs.Z * 0.48) * CFrame.Angles(0, 0, side * math.rad(12)))
		end
	end

	if spec.faceStripes then
		for _, side in ipairs({ -1, 1 }) do
			local fs = ellipsoid(model, "FaceStripe", Vector3.new(0.09, 0.14, hs.Z * 0.64), spec.faceStripes)
			weld(head, fs, CFrame.new(side * hs.X * 0.34, -hs.Y * 0.04, -hs.Z * 0.24))
		end
	end

	-- Expressive Eyes
	addEyes(model, head, hs.X * 0.3, hs.Y * 0.14, -hs.Z * 0.44, math.clamp(hs.X * 0.2, 0.14, 0.27), spec.eyeCol)

	-- Multi-segment Curving Organic Trunk (Elephant / Mammoth)
	if spec.trunk then
		local t1 = ellipsoid(model, "TrunkBase", Vector3.new(hs.X * 0.38, hs.Y * 0.64, hs.Z * 0.38), headCol, furMat)
		joint(joints, "trunk", head, t1, CFrame.new(0, -hs.Y * 0.22, -hs.Z * 0.52) * CFrame.Angles(math.rad(-14), 0, 0), CFrame.new(0, hs.Y * 0.26, 0))
		local t2 = ellipsoid(model, "TrunkMid", Vector3.new(hs.X * 0.3, hs.Y * 0.56, hs.Z * 0.3), headCol, furMat)
		weld(t1, t2, CFrame.new(0, -hs.Y * 0.44, -0.06) * CFrame.Angles(math.rad(14), 0, 0))
		local t3 = ellipsoid(model, "TrunkTip", Vector3.new(hs.X * 0.22, hs.Y * 0.36, hs.Z * 0.22), headCol, furMat)
		weld(t2, t3, CFrame.new(0, -hs.Y * 0.34, 0.06) * CFrame.Angles(math.rad(28), 0, 0))
	end

	-- Organic Sculpted Ears
	local earStyle = spec.earStyle or "pointed"
	local earCol = spec.earCol or headCol
	if earStyle == "pointed" or earStyle == "tufted" then
		for _, side in ipairs({ -1, 1 }) do
			local ear = ellipsoid(model, "Ear", Vector3.new(hs.X * 0.3, hs.Y * 0.54, hs.Z * 0.22), earCol)
			weld(head, ear, CFrame.new(side * hs.X * 0.36, hs.Y * 0.54, hs.Z * 0.06) * CFrame.Angles(math.rad(8), side * math.rad(-14), side * math.rad(-20)))
			if spec.innerEarCol then
				local ie = ellipsoid(model, "InnerEar", Vector3.new(hs.X * 0.16, hs.Y * 0.34, 0.08), spec.innerEarCol)
				weld(ear, ie, CFrame.new(0, -0.02, -hs.Z * 0.09))
			end
			if earStyle == "tufted" then
				local tuft = ellipsoid(model, "EarTuft", Vector3.new(0.1, 0.28, 0.1), Color3.fromRGB(17, 17, 20))
				weld(ear, tuft, CFrame.new(0, hs.Y * 0.32, 0))
			end
		end
	elseif earStyle == "floppy" then
		for _, side in ipairs({ -1, 1 }) do
			local ear = ellipsoid(model, "FloppyEar", Vector3.new(hs.X * 0.24, hs.Y * 0.7, hs.Z * 0.42), earCol)
			weld(head, ear, CFrame.new(side * (hs.X * 0.54), -hs.Y * 0.04, hs.Z * 0.06) * CFrame.Angles(math.rad(8), 0, side * math.rad(18)))
		end
	elseif earStyle == "round" then
		for _, side in ipairs({ -1, 1 }) do
			local ear = ellipsoid(model, "RoundEar", Vector3.new(hs.X * 0.34, hs.Y * 0.34, hs.Z * 0.2), earCol)
			weld(head, ear, CFrame.new(side * hs.X * 0.42, hs.Y * 0.46, hs.Z * 0.06))
			local ie = ellipsoid(model, "InnerRoundEar", Vector3.new(hs.X * 0.18, hs.Y * 0.18, 0.08), spec.innerEarCol or Color3.fromRGB(235, 195, 175))
			weld(ear, ie, CFrame.new(0, 0, -0.08))
		end
	elseif earStyle == "elephant" then
		for _, side in ipairs({ -1, 1 }) do
			local ear = ellipsoid(model, "ElephantEar", Vector3.new(hs.X * 0.96, hs.Y * 1.18, 0.2), earCol)
			local key = side < 0 and "wingL" or "wingR"
			joint(joints, key, head, ear, CFrame.new(side * hs.X * 0.48, hs.Y * 0.04, hs.Z * 0.2), CFrame.new(-side * hs.X * 0.42, 0, 0))
		end
	end

	-- Smooth Curved Organic Horns / Antlers / Tusks
	local hornCol = spec.hornCol or Color3.fromRGB(245, 240, 220)
	if spec.hornStyle == "antlers" then
		for _, side in ipairs({ -1, 1 }) do
			local stem1 = capsule(model, "AntlerBase", Vector3.new(0.11, 0.58, 0.11), hornCol)
			weld(head, stem1, CFrame.new(side * hs.X * 0.28, hs.Y * 0.68, hs.Z * 0.06) * CFrame.Angles(math.rad(-14), 0, side * math.rad(-26)))
			local stem2 = capsule(model, "AntlerUpper", Vector3.new(0.09, 0.56, 0.09), hornCol)
			weld(stem1, stem2, CFrame.new(side * 0.1, 0.44, -0.04) * CFrame.Angles(math.rad(16), 0, side * math.rad(-12)))
			local tine1 = capsule(model, "AntlerTine1", Vector3.new(0.08, 0.42, 0.08), hornCol)
			weld(stem1, tine1, CFrame.new(side * 0.06, 0.18, -0.14) * CFrame.Angles(math.rad(46), 0, side * math.rad(-18)))
			local tine2 = capsule(model, "AntlerTine2", Vector3.new(0.075, 0.38, 0.075), hornCol)
			weld(stem2, tine2, CFrame.new(-side * 0.08, 0.18, 0.04) * CFrame.Angles(0, 0, side * math.rad(38)))
		end
	elseif spec.hornStyle == "moose" then
		for _, side in ipairs({ -1, 1 }) do
			local brow = capsule(model, "MooseStalk", Vector3.new(0.14, 0.42, 0.14), hornCol)
			weld(head, brow, CFrame.new(side * hs.X * 0.42, hs.Y * 0.56, 0.04) * CFrame.Angles(0, 0, side * math.rad(-56)))
			local palm = ellipsoid(model, "MoosePalm", Vector3.new(1.12, 0.24, 0.86), hornCol)
			weld(brow, palm, CFrame.new(side * 0.48, 0.28, 0) * CFrame.Angles(0, 0, side * math.rad(28)))
			for p = -1, 1 do
				local prong = capsule(model, "MooseProng", Vector3.new(0.1, 0.36, 0.1), hornCol)
				weld(palm, prong, CFrame.new(side * 0.36, 0.22, p * 0.26) * CFrame.Angles(0, 0, side * math.rad(-12)))
			end
		end
	elseif spec.hornStyle == "gazelle" then
		for _, side in ipairs({ -1, 1 }) do
			local h1 = capsule(model, "GazelleH1", Vector3.new(0.1, 0.54, 0.1), hornCol)
			weld(head, h1, CFrame.new(side * hs.X * 0.22, hs.Y * 0.66, hs.Z * 0.1) * CFrame.Angles(math.rad(-26), 0, side * math.rad(-12)))
			local h2 = capsule(model, "GazelleH2", Vector3.new(0.08, 0.48, 0.08), hornCol)
			weld(h1, h2, CFrame.new(0, 0.42, 0.08) * CFrame.Angles(math.rad(18), 0, side * math.rad(8)))
		end
	elseif spec.hornStyle == "sable" then
		for _, side in ipairs({ -1, 1 }) do
			local h1 = capsule(model, "SableH1", Vector3.new(0.12, 0.68, 0.12), hornCol)
			weld(head, h1, CFrame.new(side * hs.X * 0.22, hs.Y * 0.68, hs.Z * 0.12) * CFrame.Angles(math.rad(-28), 0, side * math.rad(-10)))
			local h2 = capsule(model, "SableH2", Vector3.new(0.1, 0.66, 0.1), hornCol)
			weld(h1, h2, CFrame.new(0, 0.54, 0.18) * CFrame.Angles(math.rad(-32), 0, 0))
			local h3 = capsule(model, "SableH3", Vector3.new(0.08, 0.54, 0.08), hornCol)
			weld(h2, h3, CFrame.new(0, 0.48, 0.18) * CFrame.Angles(math.rad(-32), 0, 0))
		end
	elseif spec.hornStyle == "goat" then
		for _, side in ipairs({ -1, 1 }) do
			local h1 = capsule(model, "GoatH1", Vector3.new(0.12, 0.42, 0.12), hornCol)
			weld(head, h1, CFrame.new(side * hs.X * 0.22, hs.Y * 0.58, hs.Z * 0.12) * CFrame.Angles(math.rad(-32), 0, side * math.rad(-14)))
			local h2 = capsule(model, "GoatH2", Vector3.new(0.09, 0.36, 0.09), hornCol)
			weld(h1, h2, CFrame.new(side * 0.04, 0.32, 0.1) * CFrame.Angles(math.rad(-28), 0, side * math.rad(-10)))
		end
	elseif spec.hornStyle == "rhino" then
		local bigHorn = ellipsoid(model, "RhinoHorn1", Vector3.new(0.24, 0.88, 0.28), hornCol)
		weld(head, bigHorn, CFrame.new(0, hs.Y * 0.34, -hs.Z * 0.76) * CFrame.Angles(math.rad(22), 0, 0))
		local smallHorn = ellipsoid(model, "RhinoHorn2", Vector3.new(0.2, 0.46, 0.22), hornCol)
		weld(head, smallHorn, CFrame.new(0, hs.Y * 0.38, -hs.Z * 0.44) * CFrame.Angles(math.rad(14), 0, 0))
	elseif spec.hornStyle == "tusks" then
		for _, side in ipairs({ -1, 1 }) do
			local t1 = capsule(model, "Tusk1", Vector3.new(0.14, 0.42, 0.14), hornCol)
			weld(head, t1, CFrame.new(side * hs.X * 0.34, -hs.Y * 0.28, -hs.Z * 0.52) * CFrame.Angles(math.rad(64), 0, side * math.rad(-16)))
			local t2 = capsule(model, "Tusk2", Vector3.new(0.1, 0.32, 0.1), hornCol)
			weld(t1, t2, CFrame.new(side * 0.04, 0.28, -0.06) * CFrame.Angles(math.rad(-36), 0, 0))
		end
	elseif spec.hornStyle == "mammoth" then
		for _, side in ipairs({ -1, 1 }) do
			local t1 = capsule(model, "MamTusk1", Vector3.new(0.18, 0.72, 0.18), hornCol)
			weld(head, t1, CFrame.new(side * hs.X * 0.38, -hs.Y * 0.34, -hs.Z * 0.56) * CFrame.Angles(math.rad(72), 0, side * math.rad(-18)))
			local t2 = capsule(model, "MamTusk2", Vector3.new(0.15, 0.68, 0.15), hornCol)
			weld(t1, t2, CFrame.new(side * 0.1, 0.56, -0.14) * CFrame.Angles(math.rad(-42), 0, side * math.rad(14)))
			local t3 = capsule(model, "MamTusk3", Vector3.new(0.11, 0.54, 0.11), hornCol)
			weld(t2, t3, CFrame.new(side * 0.06, 0.5, -0.16) * CFrame.Angles(math.rad(-42), 0, side * math.rad(16)))
		end
	end

	-- 4 Sculpted 2-Segment Organic Legs
	local legX = bs.X * (spec.sprawl and 0.58 or 0.36)
	local legZF = -bs.Z * 0.33
	local legZB = bs.Z * 0.34
	addOrganicLeg(model, body, joints, "legFL", Vector3.new(-legX, -bs.Y * 0.28, legZF), legW, legH, legCol, spec.pawCol, spec.hoofed, spec.sprawl and 1 or nil, false)
	addOrganicLeg(model, body, joints, "legFR", Vector3.new(legX, -bs.Y * 0.28, legZF), legW, legH, legCol, spec.pawCol, spec.hoofed, spec.sprawl and -1 or nil, false)
	addOrganicLeg(model, body, joints, "legBL", Vector3.new(-legX, -bs.Y * 0.28, legZB), legW, legH, legCol, spec.pawCol, spec.hoofed, spec.sprawl and 1 or nil, true)
	addOrganicLeg(model, body, joints, "legBR", Vector3.new(legX, -bs.Y * 0.28, legZB), legW, legH, legCol, spec.pawCol, spec.hoofed, spec.sprawl and -1 or nil, true)

	-- Curved Multi-Segment Organic Tail
	addOrganicTail(model, body, joints, Vector3.new(0, bs.Y * 0.18, bs.Z * 0.48), spec.tailLen, spec.tailW, tailCol, spec.tailTipCol, spec.tailPitch, spec.bushyTail)

	return -2.88 + bs.Y * 0.28 + legH * 0.92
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
	hookedBeak: boolean?,
	tailCol: Color3,
	combCol: Color3?,
	crestCol: Color3?,
	gait: string, -- "fly" | "strut"
	eyeCol: Color3?,
}

local function buildBird(model: Model, root: BasePart, joints: { [string]: JointEntry }, spec: BirdSpec): number
	local bs = spec.bodySize

	-- Streamlined avian teardrop torso (plump breast + tapered tail fuselage)
	local body = ellipsoid(model, "Body", Vector3.new(bs.X * 1.04, bs.Y * 1.02, bs.Z * 1.08), spec.bodyCol)
	joint(joints, "body", root, body, CFrame.new(0, 0, 0) * CFrame.Angles(math.rad(spec.gait == "strut" and 12 or -6), 0, 0))

	local breast = ellipsoid(model, "Breast", Vector3.new(bs.X * 0.96, bs.Y * 0.88, bs.Z * 0.68), spec.bellyCol or spec.bodyCol)
	weld(body, breast, CFrame.new(0, -bs.Y * 0.1, -bs.Z * 0.2))

	local tailBase = ellipsoid(model, "RearFuselage", Vector3.new(bs.X * 0.68, bs.Y * 0.62, bs.Z * 0.62), spec.bodyCol)
	weld(body, tailBase, CFrame.new(0, bs.Y * 0.04, bs.Z * 0.36))

	-- Smooth curved avian neck + rounded head
	local headSize = Vector3.new(bs.X * 0.68, bs.Y * 0.68, bs.X * 0.74)
	local headOff = Vector3.new(0, bs.Y * 0.48, -bs.Z * 0.48)
	weldBridge(model, body, "AvianNeck", Vector3.new(0, bs.Y * 0.18, -bs.Z * 0.28), headOff, headSize.X * 0.78, headSize.Y * 0.78, spec.neckCol or spec.headCol)

	local head = ellipsoid(model, "Head", headSize, spec.headCol)
	joint(joints, "head", body, head, CFrame.new(headOff))

	-- Sculpted tapered beak (hooked for Eagle!)
	local upperBeak = wedge(model, "BeakUpper", Vector3.new(0.2, 0.16, spec.beakLen), spec.beakCol)
	weld(head, upperBeak, CFrame.new(0, 0.01, -headSize.Z * 0.44 - spec.beakLen * 0.42))
	local lowerBeak = ellipsoid(model, "BeakLower", Vector3.new(0.16, 0.1, spec.beakLen * 0.8), spec.beakCol)
	weld(head, lowerBeak, CFrame.new(0, -0.06, -headSize.Z * 0.42 - spec.beakLen * 0.32))
	if spec.hookedBeak then
		local hook = wedge(model, "BeakHook", Vector3.new(0.14, 0.18, 0.14), spec.beakCol)
		weld(upperBeak, hook, CFrame.new(0, -0.1, -spec.beakLen * 0.46) * CFrame.Angles(math.rad(165), 0, 0))
	end

	addEyes(model, head, headSize.X * 0.36, headSize.Y * 0.12, -headSize.Z * 0.3, 0.15, spec.eyeCol)

	if spec.combCol then
		for idx = -1, 1 do
			local lobe = ellipsoid(model, "CombLobe", Vector3.new(0.14, 0.32 - math.abs(idx) * 0.05, 0.2), spec.combCol)
			weld(head, lobe, CFrame.new(0, headSize.Y * 0.52, idx * 0.14 - 0.04))
		end
		local wattle = ellipsoid(model, "Wattle", Vector3.new(0.18, 0.28, 0.16), spec.combCol)
		weld(head, wattle, CFrame.new(0, -headSize.Y * 0.38, -headSize.Z * 0.42))
	end

	if spec.crestCol then
		local crest = ellipsoid(model, "Crest", Vector3.new(0.26, 0.24, 0.52), spec.crestCol)
		weld(head, crest, CFrame.new(0, headSize.Y * 0.42, 0.12) * CFrame.Angles(math.rad(-22), 0, 0))
	end

	-- Sculpted Feathered Wings (rounded covert + swept primaries fanning at tips)
	for _, side in ipairs({ -1, 1 }) do
		local wing = ellipsoid(model, side < 0 and "WingL" or "WingR", Vector3.new(spec.wingSpan * 0.82, 0.18, bs.Z * 0.66), spec.wingCol)
		joint(
			joints,
			side < 0 and "wingL" or "wingR",
			body,
			wing,
			CFrame.new(side * bs.X * 0.44, bs.Y * 0.12, -bs.Z * 0.06),
			CFrame.new(-side * spec.wingSpan * 0.36, 0, 0)
		)
		for fIdx = -1, 1 do
			local feather = ellipsoid(model, "PrimaryFeather", Vector3.new(spec.wingSpan * 0.48, 0.1, 0.22), spec.wingCol)
			weld(wing, feather, CFrame.new(side * spec.wingSpan * 0.34, 0, fIdx * 0.18 + 0.08) * CFrame.Angles(0, side * math.rad(-14 - fIdx * 10), 0))
		end
		if spec.wingBarCol then
			local bar = ellipsoid(model, "WingBar", Vector3.new(spec.wingSpan * 0.64, 0.2, 0.16), spec.wingBarCol)
			weld(wing, bar, CFrame.new(0, 0.01, 0.06))
		end
	end

	-- Fanned Feathered Tail (3 overlapping rounded tail plumes)
	local tailCenter = ellipsoid(model, "TailCenter", Vector3.new(bs.X * 0.32, 0.12, bs.Z * 0.72), spec.tailCol)
	joint(joints, "tail", body, tailCenter, CFrame.new(0, bs.Y * 0.14, bs.Z * 0.52) * CFrame.Angles(math.rad(18), 0, 0), CFrame.new(0, 0, -bs.Z * 0.32))
	for _, side in ipairs({ -1, 1 }) do
		local plume = ellipsoid(model, "TailPlume", Vector3.new(bs.X * 0.28, 0.11, bs.Z * 0.68), spec.tailCol)
		weld(tailCenter, plume, CFrame.new(side * bs.X * 0.2, 0, 0.04) * CFrame.Angles(0, side * math.rad(-18), 0))
	end

	-- Avian Drumstick + Slender Tarsus + 3-Toed Feet
	local legH = spec.gait == "strut" and 0.66 or 0.4
	for _, side in ipairs({ -1, 1 }) do
		local key = side < 0 and "legBL" or "legBR"
		local drum = ellipsoid(model, key .. "_Thigh", Vector3.new(0.24, legH * 0.5, 0.26), spec.bodyCol)
		joint(joints, key, body, drum, CFrame.new(side * bs.X * 0.24, -bs.Y * 0.36, 0.04), CFrame.new(0, legH * 0.2, 0))
		local shin = capsule(model, key .. "_Shin", Vector3.new(0.1, legH * 0.62, 0.1), Color3.fromRGB(234, 179, 8))
		weld(drum, shin, CFrame.new(0, -legH * 0.46, 0))
		for t = -1, 1 do
			local toe = ellipsoid(model, "Toe", Vector3.new(0.08, 0.07, 0.26), Color3.fromRGB(234, 179, 8))
			weld(shin, toe, CFrame.new(t * 0.07, -legH * 0.3, -0.1) * CFrame.Angles(0, t * math.rad(-20), 0))
		end
	end

	return spec.gait == "fly" and 0.72 or (-2.88 + bs.Y * 0.36 + legH * 0.88)
end

local function buildHopper(model: Model, root: BasePart, joints: { [string]: JointEntry }, isKangaroo: boolean): number
	local bodyCol = isKangaroo and Color3.fromRGB(194, 120, 62) or Color3.fromRGB(248, 250, 252)
	local bellyCol = isKangaroo and Color3.fromRGB(245, 222, 185) or Color3.fromRGB(255, 241, 242)
	local innerEar = isKangaroo and Color3.fromRGB(235, 185, 145) or Color3.fromRGB(249, 168, 212)

	-- Pear-shaped organic hopper body (full rounded haunches, slimmer shoulders)
	local bs = isKangaroo and Vector3.new(1.08, 1.48, 1.12) or Vector3.new(1.06, 0.94, 1.38)
	local body = ellipsoid(model, "Body", bs, bodyCol)
	joint(joints, "body", root, body, CFrame.new(0, 0, 0) * CFrame.Angles(isKangaroo and math.rad(18) or math.rad(8), 0, 0))

	local haunch = ellipsoid(model, "Haunch", Vector3.new(bs.X * 1.14, bs.Y * 0.72, bs.Z * 0.74), bodyCol)
	weld(body, haunch, CFrame.new(0, -bs.Y * 0.16, bs.Z * 0.18))

	local belly = ellipsoid(model, "Belly", Vector3.new(bs.X * 0.76, bs.Y * 0.72, bs.Z * 0.56), bellyCol)
	weld(body, belly, CFrame.new(0, -bs.Y * 0.06, -bs.Z * 0.28))

	local hs = isKangaroo and Vector3.new(0.74, 0.72, 0.96) or Vector3.new(0.86, 0.76, 0.88)
	local headOff = Vector3.new(0, bs.Y * 0.58, -bs.Z * 0.34)
	weldBridge(model, body, "HopperNeck", Vector3.new(0, bs.Y * 0.28, -bs.Z * 0.18), headOff, hs.X * 0.72, hs.Y * 0.72, bodyCol)

	local head = ellipsoid(model, "Head", hs, bodyCol)
	joint(joints, "head", body, head, CFrame.new(headOff))

	-- Chubby cheeks & cute snout
	local cheeks = ellipsoid(model, "Cheeks", Vector3.new(hs.X * 1.12, hs.Y * 0.54, hs.Z * 0.62), bodyCol)
	weld(head, cheeks, CFrame.new(0, -hs.Y * 0.14, -hs.Z * 0.14))
	local snout = ellipsoid(model, "Snout", Vector3.new(hs.X * 0.52, hs.Y * 0.42, hs.Z * 0.48), bodyCol)
	weld(head, snout, CFrame.new(0, -hs.Y * 0.1, -hs.Z * 0.44))
	local nose = ellipsoid(model, "Nose", Vector3.new(0.2, 0.15, 0.16), isKangaroo and Color3.fromRGB(30, 20, 15) or Color3.fromRGB(244, 114, 182))
	weld(snout, nose, CFrame.new(0, 0.04, -hs.Z * 0.24))
	addEyes(model, head, hs.X * 0.3, hs.Y * 0.12, -hs.Z * 0.4, 0.16)

	-- Sculpted Leaf-Shaped Curved Upright Ears
	local earH = isKangaroo and 0.72 or 0.98
	for _, side in ipairs({ -1, 1 }) do
		local ear = ellipsoid(model, "TallEar", Vector3.new(0.28, earH, 0.18), bodyCol)
		weld(head, ear, CFrame.new(side * hs.X * 0.28, hs.Y * 0.48 + earH * 0.36, 0.06) * CFrame.Angles(math.rad(-12), side * math.rad(-10), side * math.rad(-12)))
		local ie = ellipsoid(model, "InnerEar", Vector3.new(0.15, earH * 0.74, 0.08), innerEar)
		weld(ear, ie, CFrame.new(0, -0.02, -0.07))
	end

	-- Cute tucked front paws
	for _, side in ipairs({ -1, 1 }) do
		local key = side < 0 and "legFL" or "legFR"
		local arm = ellipsoid(model, key, Vector3.new(0.24, 0.56, 0.26), bodyCol)
		joint(joints, key, body, arm, CFrame.new(side * bs.X * 0.38, 0.04, -bs.Z * 0.34) * CFrame.Angles(math.rad(38), 0, 0), CFrame.new(0, 0.2, 0))
	end

	-- Powerful sculpted hind thighs + elongated jumping feet
	local legH = isKangaroo and 1.15 or 0.68
	for _, side in ipairs({ -1, 1 }) do
		local key = side < 0 and "legBL" or "legBR"
		local thigh = ellipsoid(model, key .. "_Thigh", Vector3.new(0.42, legH * 0.74, 0.56), bodyCol)
		joint(joints, key, body, thigh, CFrame.new(side * bs.X * 0.44, -bs.Y * 0.26, bs.Z * 0.16), CFrame.new(0, legH * 0.26, 0))
		local shin = capsule(model, key .. "_Shin", Vector3.new(0.22, legH * 0.56, 0.24), bodyCol)
		weld(thigh, shin, CFrame.new(0, -legH * 0.42, 0.06) * CFrame.Angles(math.rad(-18), 0, 0))
		local foot = ellipsoid(model, key .. "_Foot", Vector3.new(0.3, 0.18, isKangaroo and 0.92 or 0.64), bodyCol)
		weld(shin, foot, CFrame.new(0, -legH * 0.3, -0.26))
	end

	if isKangaroo then
		addOrganicTail(model, body, joints, Vector3.new(0, -bs.Y * 0.28, bs.Z * 0.44), 1.85, 0.38, bodyCol, nil, -18, false)
	else
		local tail = ellipsoid(model, "CottonTail", Vector3.new(0.48, 0.48, 0.48), Color3.new(1, 1, 1), Enum.Material.Fabric)
		joint(joints, "tail", body, tail, CFrame.new(0, -0.06, bs.Z * 0.54))
	end

	return -2.88 + bs.Y * 0.26 + legH * 0.88
end

local function buildSnail(model: Model, root: BasePart, joints: { [string]: JointEntry }): number
	local skinCol = Color3.fromRGB(228, 192, 142)
	local foot = ellipsoid(model, "Body", Vector3.new(0.76, 0.42, 2.08), skinCol)
	joint(joints, "body", root, foot, CFrame.new(0, 0, 0))
	local tailTap = ellipsoid(model, "SnailTail", Vector3.new(0.44, 0.24, 0.68), skinCol)
	weld(foot, tailTap, CFrame.new(0, -0.06, 0.92))

	-- Layered coiled organic shell
	local shell = ellipsoid(model, "ShellOuter", Vector3.new(1.12, 1.24, 1.32), Color3.fromRGB(168, 108, 56))
	weld(foot, shell, CFrame.new(0, 0.58, 0.18) * CFrame.Angles(math.rad(-10), 0, 0))
	local whorl1 = ellipsoid(model, "ShellWhorl1", Vector3.new(1.22, 0.78, 0.84), Color3.fromRGB(128, 76, 36))
	weld(shell, whorl1, CFrame.new(0, 0.04, 0.04))
	local whorl2 = ellipsoid(model, "ShellWhorl2", Vector3.new(1.28, 0.42, 0.44), Color3.fromRGB(88, 50, 22))
	weld(shell, whorl2, CFrame.new(0, 0.04, 0.04))

	local head = ellipsoid(model, "Head", Vector3.new(0.58, 0.48, 0.62), Color3.fromRGB(236, 204, 156))
	joint(joints, "head", foot, head, CFrame.new(0, 0.24, -0.88))

	for _, side in ipairs({ -1, 1 }) do
		local key = side < 0 and "stalkL" or "stalkR"
		local stalk = capsule(model, key, Vector3.new(0.08, 0.5, 0.08), skinCol)
		joint(joints, key, head, stalk, CFrame.new(side * 0.16, 0.22, -0.16) * CFrame.Angles(math.rad(18), 0, side * math.rad(-16)), CFrame.new(0, -0.22, 0))
		local tip = ellipsoid(model, key .. "_Eye", Vector3.new(0.15, 0.15, 0.15), Color3.fromRGB(15, 23, 42))
		weld(stalk, tip, CFrame.new(0, 0.26, 0))
	end

	return -2.88 + 0.22
end

local function buildAnaconda(model: Model, root: BasePart, joints: { [string]: JointEntry }): number
	local snakeCol = Color3.fromRGB(63, 122, 54)
	local bellyCol = Color3.fromRGB(186, 206, 134)
	local blotchCol = Color3.fromRGB(30, 56, 26)

	local head = ellipsoid(model, "Head", Vector3.new(0.72, 0.44, 0.98), snakeCol)
	joint(joints, "body", root, head, CFrame.new(0, 0, -0.92))
	addEyes(model, head, 0.26, 0.1, -0.28, 0.15, Color3.fromRGB(250, 204, 21))
	local tongue = ellipsoid(model, "Tongue", Vector3.new(0.07, 0.04, 0.44), Color3.fromRGB(239, 68, 68))
	weld(head, tongue, CFrame.new(0, -0.06, -0.64))

	local prev: BasePart = head
	for s = 1, 7 do
		local w = math.max(0.18, 0.62 - s * 0.062)
		local seg = ellipsoid(model, "Seg_" .. tostring(s), Vector3.new(w, w * 0.84, 0.72), snakeCol)
		joint(joints, "seg" .. tostring(s), prev, seg, CFrame.new(0, 0, s == 1 and 0.42 or 0.34), CFrame.new(0, 0, -0.28))
		local under = ellipsoid(model, "Belly", Vector3.new(w * 0.72, w * 0.42, 0.56), bellyCol)
		weld(seg, under, CFrame.new(0, -w * 0.26, 0))
		local spot = ellipsoid(model, "Saddle", Vector3.new(w * 0.66, 0.14, 0.34), blotchCol)
		weld(seg, spot, CFrame.new(0, w * 0.38, 0))
		prev = seg
	end

	return -2.88 + 0.26
end

local function buildSpider(model: Model, root: BasePart, joints: { [string]: JointEntry }): number
	local black = Color3.fromRGB(22, 22, 28)
	local crimson = Color3.fromRGB(220, 38, 38)

	local body = ellipsoid(model, "Cephalothorax", Vector3.new(0.88, 0.62, 0.92), black)
	joint(joints, "body", root, body, CFrame.new(0, 0, -0.24))

	local abd = ellipsoid(model, "Abdomen", Vector3.new(1.26, 1.06, 1.42), black)
	weld(body, abd, CFrame.new(0, 0.16, 0.94))
	local mark = ellipsoid(model, "Hourglass", Vector3.new(0.32, 0.16, 0.48), crimson, Enum.Material.Neon)
	weld(abd, mark, CFrame.new(0, 0.48, 0))

	-- Fangs + 4 glowing red spider eyes
	for _, side in ipairs({ -1, 1 }) do
		local fang = capsule(model, "Fang", Vector3.new(0.11, 0.26, 0.11), Color3.fromRGB(45, 45, 55))
		weld(body, fang, CFrame.new(side * 0.14, -0.14, -0.44) * CFrame.Angles(math.rad(20), 0, 0))
	end
	addEyes(model, body, 0.15, 0.12, -0.42, 0.13, crimson)
	addEyes(model, body, 0.31, 0.04, -0.36, 0.09, crimson)

	-- 8 smooth arched 2-segment spider legs
	for _, side in ipairs({ -1, 1 }) do
		for idx = 1, 4 do
			local zOff = -0.3 + (idx - 1) * 0.26
			local yaw = side * math.rad((2.5 - idx) * 18)
			local key = (side < 0 and "spL" or "spR") .. tostring(idx)
			local femur = ellipsoid(model, key, Vector3.new(0.96, 0.14, 0.14), black)
			joint(
				joints,
				key,
				body,
				femur,
				CFrame.new(side * 0.36, 0.04, zOff) * CFrame.Angles(0, yaw, side * math.rad(32)),
				CFrame.new(-side * 0.44, 0, 0)
			)
			local tibia = capsule(model, key .. "_Low", Vector3.new(0.11, 0.92, 0.11), black)
			weld(femur, tibia, CFrame.new(side * 0.46, -0.42, 0) * CFrame.Angles(0, 0, side * math.rad(-14)))
		end
	end

	return -2.88 + 0.68
end

local function buildTRex(model: Model, root: BasePart, joints: { [string]: JointEntry }): number
	local green = Color3.fromRGB(45, 134, 68)
	local darkGreen = Color3.fromRGB(27, 88, 44)
	local belly = Color3.fromRGB(163, 214, 128)

	local body = ellipsoid(model, "Body", Vector3.new(1.38, 1.32, 2.2), green)
	joint(joints, "body", root, body, CFrame.new(0, 0, 0) * CFrame.Angles(math.rad(14), 0, 0))
	local bPanel = ellipsoid(model, "Belly", Vector3.new(1.06, 0.56, 1.75), belly)
	weld(body, bPanel, CFrame.new(0, -0.46, -0.05))

	-- Muscular curved theropod neck
	local headOff = Vector3.new(0, 0.94, -1.42)
	weldBridge(model, body, "RexNeck", Vector3.new(0, 0.26, -0.78), headOff, 0.88, 0.92, green)

	-- Fierce sculpted T-Rex skull + snapping lower jaw + conical teeth
	local head = ellipsoid(model, "Head", Vector3.new(1.02, 0.84, 1.56), green)
	joint(joints, "head", body, head, CFrame.new(headOff))
	local snout = ellipsoid(model, "Snout", Vector3.new(0.84, 0.62, 0.96), green)
	weld(head, snout, CFrame.new(0, -0.04, -0.58))
	addEyes(model, head, 0.44, 0.18, -0.22, 0.2, Color3.fromRGB(250, 204, 21))

	local jaw = ellipsoid(model, "Jaw", Vector3.new(0.82, 0.34, 1.32), darkGreen)
	joint(joints, "jaw", head, jaw, CFrame.new(0, -0.38, -0.14), CFrame.new(0, 0.1, 0.32))
	for t = -2, 2 do
		local tooth = wedge(model, "Tooth", Vector3.new(0.1, 0.18, 0.1), Color3.new(1, 1, 1))
		weld(snout, tooth, CFrame.new(t * 0.16, -0.28, -0.32) * CFrame.Angles(math.rad(180), 0, 0))
	end

	-- Tiny T-Rex arms
	for _, side in ipairs({ -1, 1 }) do
		local arm = ellipsoid(model, "TinyArm", Vector3.new(0.2, 0.5, 0.2), green)
		weld(body, arm, CFrame.new(side * 0.64, -0.12, -0.78) * CFrame.Angles(math.rad(48), 0, 0))
	end

	-- Huge muscular thighs + angled shins + 3-toed dino feet
	for _, side in ipairs({ -1, 1 }) do
		local key = side < 0 and "legBL" or "legBR"
		local thigh = ellipsoid(model, key .. "_Thigh", Vector3.new(0.62, 1.02, 0.86), darkGreen)
		joint(joints, key, body, thigh, CFrame.new(side * 0.66, -0.36, 0.14), CFrame.new(0, 0.36, 0))
		local shin = capsule(model, key .. "_Shin", Vector3.new(0.32, 0.86, 0.36), darkGreen)
		weld(thigh, shin, CFrame.new(0, -0.74, 0.12) * CFrame.Angles(math.rad(-14), 0, 0))
		local foot = ellipsoid(model, key .. "_Foot", Vector3.new(0.56, 0.22, 0.82), darkGreen)
		weld(shin, foot, CFrame.new(0, -0.44, -0.22))
	end

	-- 2-segment heavy tapering dinosaur tail
	addOrganicTail(model, body, joints, Vector3.new(0, 0.12, 1.02), 2.45, 0.68, green, nil, -6, false)

	return -2.88 + 1.72
end

local function buildMythicWinged(model: Model, root: BasePart, joints: { [string]: JointEntry }, isDragon: boolean): number
	local bodyCol = isDragon and Color3.fromRGB(185, 28, 28) or Color3.fromRGB(217, 155, 58)
	local chestCol = isDragon and Color3.fromRGB(30, 30, 36) or Color3.fromRGB(248, 250, 252)
	local wingCol = isDragon and Color3.fromRGB(127, 29, 29) or Color3.fromRGB(234, 179, 8)
	local wingTrim = isDragon and Color3.fromRGB(24, 24, 28) or Color3.fromRGB(254, 240, 138)
	local headCol = isDragon and Color3.fromRGB(185, 28, 28) or Color3.fromRGB(248, 250, 252)

	local bs = isDragon and Vector3.new(1.36, 1.14, 2.32) or Vector3.new(1.22, 1.04, 2.02)
	local body = ellipsoid(model, "Body", bs, bodyCol)
	joint(joints, "body", root, body, CFrame.new(0, 0, 0))

	local chest = ellipsoid(model, "Chest", Vector3.new(bs.X * 1.12, bs.Y * 1.06, bs.Z * 0.56), chestCol)
	weld(body, chest, CFrame.new(0, 0.06, -bs.Z * 0.28))

	local hs = isDragon and Vector3.new(0.96, 0.82, 1.44) or Vector3.new(0.86, 0.84, 0.96)
	local headOff = Vector3.new(0, bs.Y * 0.66, -bs.Z * 0.62)
	weldBridge(model, body, "MythicNeck", Vector3.new(0, bs.Y * 0.22, -bs.Z * 0.36), headOff, hs.X * 0.84, hs.Y * 0.84, headCol)

	local head = ellipsoid(model, "Head", hs, headCol)
	joint(joints, "head", body, head, CFrame.new(headOff))
	addEyes(model, head, hs.X * 0.34, hs.Y * 0.14, -hs.Z * 0.38, 0.2, Color3.fromRGB(250, 204, 21))

	if isDragon then
		local snout = ellipsoid(model, "DragonSnout", Vector3.new(0.68, 0.52, 0.92), headCol)
		weld(head, snout, CFrame.new(0, -0.06, -0.58))
		for _, side in ipairs({ -1, 1 }) do
			local h1 = capsule(model, "DragonHorn1", Vector3.new(0.15, 0.56, 0.15), Color3.fromRGB(245, 235, 210))
			weld(head, h1, CFrame.new(side * 0.32, 0.44, 0.28) * CFrame.Angles(math.rad(-42), 0, side * math.rad(-18)))
			local h2 = capsule(model, "DragonHorn2", Vector3.new(0.11, 0.48, 0.11), Color3.fromRGB(245, 235, 210))
			weld(h1, h2, CFrame.new(side * 0.04, 0.4, 0.1) * CFrame.Angles(math.rad(-16), 0, side * math.rad(-8)))
		end
		for idx = -2, 2 do
			local sp = wedge(model, "SpineSpike", Vector3.new(0.16, 0.38, 0.28), Color3.fromRGB(250, 204, 21))
			weld(body, sp, CFrame.new(0, bs.Y * 0.56, idx * 0.4))
		end
	else
		-- Griffin hooked golden eagle beak + swept feathered ear tufts
		local beak = wedge(model, "EagleBeak", Vector3.new(0.3, 0.26, 0.56), Color3.fromRGB(245, 158, 11))
		weld(head, beak, CFrame.new(0, -0.04, -hs.Z * 0.64))
		local hook = wedge(model, "BeakHook", Vector3.new(0.22, 0.24, 0.2), Color3.fromRGB(217, 119, 6))
		weld(beak, hook, CFrame.new(0, -0.14, -0.22) * CFrame.Angles(math.rad(165), 0, 0))
		for _, side in ipairs({ -1, 1 }) do
			local ear = ellipsoid(model, "GriffinEar", Vector3.new(0.18, 0.42, 0.26), Color3.fromRGB(234, 179, 8))
			weld(head, ear, CFrame.new(side * 0.34, 0.42, 0.16) * CFrame.Angles(math.rad(-28), 0, side * math.rad(-18)))
		end
	end

	-- Huge Sculpted Articulated Wings (bat-membrane + fingers for Dragon, layered feathered wings for Griffin)
	local span = isDragon and 2.6 or 2.25
	for _, side in ipairs({ -1, 1 }) do
		local wing = ellipsoid(model, side < 0 and "WingL" or "WingR", Vector3.new(span * 0.85, 0.18, 1.32), wingCol)
		joint(
			joints,
			side < 0 and "wingL" or "wingR",
			body,
			wing,
			CFrame.new(side * bs.X * 0.46, bs.Y * 0.32, -0.12),
			CFrame.new(-side * span * 0.4, 0, 0)
		)
		local bone = capsule(model, "WingEdge", Vector3.new(0.18, span * 0.92, 0.18), wingTrim)
		weld(wing, bone, CFrame.new(0, 0.04, -0.54) * CFrame.Angles(0, 0, math.rad(90)))
		for fIdx = -1, 1 do
			local tip = ellipsoid(model, isDragon and "WingFinger" or "PrimaryFeather", Vector3.new(span * 0.5, 0.12, 0.28), isDragon and wingTrim or wingCol)
			weld(wing, tip, CFrame.new(side * span * 0.36, 0, fIdx * 0.34 + 0.12) * CFrame.Angles(0, side * math.rad(-16 - fIdx * 14), 0))
		end
	end

	-- 4 Sculpted Organic Legs (Eagle talons front / Lion paws back for Griffin)
	local legH = 0.86
	local frontPaw = isDragon and Color3.fromRGB(24, 24, 28) or Color3.fromRGB(245, 158, 11)
	addOrganicLeg(model, body, joints, "legFL", Vector3.new(-bs.X * 0.38, -bs.Y * 0.3, -bs.Z * 0.32), 0.28, legH, bodyCol, frontPaw, false, nil, false)
	addOrganicLeg(model, body, joints, "legFR", Vector3.new(bs.X * 0.38, -bs.Y * 0.3, -bs.Z * 0.32), 0.28, legH, bodyCol, frontPaw, false, nil, false)
	addOrganicLeg(model, body, joints, "legBL", Vector3.new(-bs.X * 0.38, -bs.Y * 0.3, bs.Z * 0.34), 0.28, legH, bodyCol, nil, false, nil, true)
	addOrganicLeg(model, body, joints, "legBR", Vector3.new(bs.X * 0.38, -bs.Y * 0.3, bs.Z * 0.34), 0.28, legH, bodyCol, nil, false, nil, true)

	-- Curved Multi-Segment Tail (Flame-tipped for Dragon, Tufted for Griffin)
	addOrganicTail(
		model,
		body,
		joints,
		Vector3.new(0, 0.1, bs.Z * 0.48),
		isDragon and 2.25 or 1.55,
		0.3,
		bodyCol,
		isDragon and Color3.fromRGB(251, 146, 60) or Color3.fromRGB(146, 64, 14),
		12,
		not isDragon
	)
	if isDragon then
		local tailEnd = model:FindFirstChild("TailTip") :: BasePart?
		if tailEnd then
			tailEnd.Material = Enum.Material.Neon
		end
	end

	return 0.92
end

-- Organically sculpted giant prehistoric Megalodon shark with articulated snapping jaws,
-- swept dorsal & pectoral fins, gill slits, and 2-segment crescent tail fin for swimming gait
local function buildMegalodon(model: Model, root: BasePart, joints: { [string]: JointEntry }): number
	local slate = Color3.fromRGB(71, 85, 105)
	local darkSlate = Color3.fromRGB(45, 58, 76)
	local belly = Color3.fromRGB(232, 238, 245)
	local mouthCol = Color3.fromRGB(153, 27, 27)
	local toothCol = Color3.fromRGB(248, 250, 252)

	-- Massive streamlined torpedo shark torso + bright countershaded underbelly
	local body = ellipsoid(model, "Body", Vector3.new(1.58, 1.38, 3.05), slate)
	joint(joints, "body", root, body, CFrame.new(0, 0, 0))

	local under = ellipsoid(model, "Belly", Vector3.new(1.36, 0.86, 2.65), belly)
	weld(body, under, CFrame.new(0, -0.34, -0.06))

	-- Broad conical prehistoric shark snout & upper jaw
	local snout = ellipsoid(model, "Snout", Vector3.new(1.24, 0.82, 1.48), slate)
	weld(body, snout, CFrame.new(0, 0.16, -1.52) * CFrame.Angles(math.rad(-6), 0, 0))
	local snoutTip = ellipsoid(model, "SnoutTip", Vector3.new(0.84, 0.56, 0.82), slate)
	weld(snout, snoutTip, CFrame.new(0, 0.04, -0.62))

	-- Fierce predator eyes & angled brow ridges
	addEyes(model, snout, 0.48, 0.12, -0.18, 0.2, Color3.fromRGB(15, 23, 42))

	-- Dark crimson inner mouth + upper megalodon teeth
	local mouthIn = ellipsoid(model, "MouthInterior", Vector3.new(0.92, 0.42, 0.88), mouthCol)
	weld(body, mouthIn, CFrame.new(0, -0.18, -1.36))
	for idx = -2, 2 do
		local tooth = wedge(model, "UpperTooth", Vector3.new(0.12, 0.24, 0.12), toothCol)
		weld(snout, tooth, CFrame.new(idx * 0.18, -0.34, -0.28 + math.abs(idx) * 0.1) * CFrame.Angles(math.rad(180), 0, 0))
	end

	-- Articulated snapping lower jaw with lower teeth
	local jaw = ellipsoid(model, "Jaw", Vector3.new(1.06, 0.44, 1.24), belly)
	joint(joints, "jaw", body, jaw, CFrame.new(0, -0.38, -1.16), CFrame.new(0, 0.12, 0.46))
	for idx = -2, 2 do
		local tooth = wedge(model, "LowerTooth", Vector3.new(0.1, 0.2, 0.1), toothCol)
		weld(jaw, tooth, CFrame.new(idx * 0.16, 0.22, -0.44 + math.abs(idx) * 0.08))
	end

	-- 5 Gill slits on both flanks
	for _, side in ipairs({ -1, 1 }) do
		for g = 1, 5 do
			local gill = ellipsoid(model, "Gill", Vector3.new(0.06, 0.46, 0.08), darkSlate)
			weld(body, gill, CFrame.new(side * 0.76, -0.02, -0.94 + g * 0.16) * CFrame.Angles(0, 0, side * math.rad(12)))
		end
	end

	-- Towering iconic swept dorsal fin + smaller rear dorsal fin
	local dorsal = wedge(model, "DorsalFin", Vector3.new(0.22, 1.32, 1.15), darkSlate)
	weld(body, dorsal, CFrame.new(0, 1.16, -0.08) * CFrame.Angles(math.rad(-14), 0, 0))
	local dorsal2 = wedge(model, "RearDorsal", Vector3.new(0.14, 0.46, 0.48), darkSlate)
	weld(body, dorsal2, CFrame.new(0, 0.62, 1.16) * CFrame.Angles(math.rad(-14), 0, 0))

	-- Wide articulated swept pectoral fins (left & right) + pelvic fins
	for _, side in ipairs({ -1, 1 }) do
		local pec = ellipsoid(model, side < 0 and "PecFinL" or "PecFinR", Vector3.new(1.65, 0.18, 0.92), darkSlate)
		joint(
			joints,
			side < 0 and "wingL" or "wingR",
			body,
			pec,
			CFrame.new(side * 0.68, -0.26, -0.48) * CFrame.Angles(math.rad(6), side * math.rad(-26), side * math.rad(-18)),
			CFrame.new(-side * 0.68, 0, 0)
		)
		local pelv = ellipsoid(model, "PelvicFin", Vector3.new(0.68, 0.12, 0.44), darkSlate)
		weld(body, pelv, CFrame.new(side * 0.56, -0.42, 0.82) * CFrame.Angles(0, side * math.rad(-22), side * math.rad(-24)))
	end

	-- 2-Segment muscular shark tail + giant heterocercal crescent tail fin
	local tail1 = ellipsoid(model, "TailPeduncle", Vector3.new(0.88, 0.78, 1.48), slate)
	joint(joints, "tail", body, tail1, CFrame.new(0, 0.04, 1.32), CFrame.new(0, 0, -0.64))
	local tailUnder = ellipsoid(model, "TailBelly", Vector3.new(0.72, 0.46, 1.24), belly)
	weld(tail1, tailUnder, CFrame.new(0, -0.2, 0))

	local tail2 = ellipsoid(model, "TailStem", Vector3.new(0.46, 0.48, 0.98), slate)
	joint(joints, "tail2", tail1, tail2, CFrame.new(0, 0.04, 0.68), CFrame.new(0, 0, -0.42))

	-- Swept crescent caudal fin (tall upper lobe + swept lower lobe)
	local upperLobe = wedge(model, "TailFinTop", Vector3.new(0.18, 1.48, 0.76), darkSlate)
	weld(tail2, upperLobe, CFrame.new(0, 0.66, 0.54) * CFrame.Angles(math.rad(-26), 0, 0))
	local lowerLobe = wedge(model, "TailFinBot", Vector3.new(0.16, 1.05, 0.62), darkSlate)
	weld(tail2, lowerLobe, CFrame.new(0, -0.48, 0.48) * CFrame.Angles(math.rad(152), 0, 0))

	return 0.15
end

-- Mini classic Roblox Noob companion scaled to match the other pets (~2.4 studs tall)
-- Bright yellow head & arms, bright blue torso, bright green legs, classic Roblox face & full sprint limbs
local function buildRobloxNoob(model: Model, root: BasePart, joints: { [string]: JointEntry }): number
	local yellow = Color3.fromRGB(245, 205, 48)
	local blue = Color3.fromRGB(13, 105, 172)
	local green = Color3.fromRGB(75, 151, 75)
	local ink = Color3.fromRGB(15, 23, 42)
	local s = 0.48 -- Scales classic 5-stud R6 avatar down to ~2.4 studs (same size as other pets)

	-- Bright Blue Torso
	local torso = basePart(model, "Torso", Vector3.new(2.0 * s, 2.0 * s, 1.0 * s), blue)
	joint(joints, "body", root, torso, CFrame.new(0, 0, 0))

	-- Classic Rounded-Cylinder Bright Yellow Head
	local head = capsule(model, "Head", Vector3.new(1.25 * s, 1.25 * s, 1.25 * s), yellow)
	joint(joints, "head", torso, head, CFrame.new(0, 1.62 * s, 0))

	-- Classic Roblox Friendly Smile Face (:))
	for _, side in ipairs({ -1, 1 }) do
		local eye = ellipsoid(model, "Eye", Vector3.new(0.16 * s, 0.24 * s, 0.08 * s), ink)
		weld(head, eye, CFrame.new(side * 0.22 * s, 0.14 * s, -0.61 * s))
	end
	local smileMid = ellipsoid(model, "SmileMid", Vector3.new(0.42 * s, 0.09 * s, 0.08 * s), ink)
	weld(head, smileMid, CFrame.new(0, -0.22 * s, -0.61 * s))
	for _, side in ipairs({ -1, 1 }) do
		local corner = ellipsoid(model, "SmileCorner", Vector3.new(0.16 * s, 0.09 * s, 0.08 * s), ink)
		weld(head, corner, CFrame.new(side * 0.22 * s, -0.15 * s, -0.60 * s) * CFrame.Angles(0, 0, side * math.rad(36)))
	end

	-- Articulated Yellow Arms (swinging at shoulders)
	for _, side in ipairs({ -1, 1 }) do
		local key = side < 0 and "legFL" or "legFR"
		local arm = basePart(model, side < 0 and "LeftArm" or "RightArm", Vector3.new(1.0 * s, 2.0 * s, 1.0 * s), yellow)
		joint(joints, key, torso, arm, CFrame.new(side * 1.5 * s, 0.72 * s, 0), CFrame.new(0, 0.72 * s, 0))
	end

	-- Articulated Bright Green Legs (sprinting at hips)
	for _, side in ipairs({ -1, 1 }) do
		local key = side < 0 and "legBL" or "legBR"
		local leg = basePart(model, side < 0 and "LeftLeg" or "RightLeg", Vector3.new(1.0 * s, 2.0 * s, 1.0 * s), green)
		joint(joints, key, torso, leg, CFrame.new(side * 0.5 * s, -1.0 * s, 0), CFrame.new(0, 1.0 * s, 0))
	end

	return -2.88 + 3.0 * s
end

-- Organically sculpted iridescent 3D Bug (emerald-lime beetle with domed wing covers,
-- 6 articulated insect legs, buzzing translucent wings, mandibles, and curved bobbing antennae)
local function buildBug(model: Model, root: BasePart, joints: { [string]: JointEntry }): number
	local shell = Color3.fromRGB(101, 163, 13)
	local shellHi = Color3.fromRGB(163, 230, 53)
	local dark = Color3.fromRGB(22, 44, 24)
	local wingMembrane = Color3.fromRGB(217, 249, 157)

	-- Rounded glossy beetle abdomen + dual domed elytra wing covers
	local body = ellipsoid(model, "Body", Vector3.new(1.16, 0.72, 1.48), dark)
	joint(joints, "body", root, body, CFrame.new(0, 0, 0.14))

	for _, side in ipairs({ -1, 1 }) do
		local ely = ellipsoid(model, side < 0 and "ShellL" or "ShellR", Vector3.new(0.68, 0.64, 1.44), shell)
		weld(body, ely, CFrame.new(side * 0.28, 0.18, 0.04) * CFrame.Angles(0, side * math.rad(-4), side * math.rad(-10)))
		local spot1 = ellipsoid(model, "ShellSpot", Vector3.new(0.24, 0.14, 0.28), dark)
		weld(ely, spot1, CFrame.new(side * 0.14, 0.28, -0.18))
		local spot2 = ellipsoid(model, "ShellSpot2", Vector3.new(0.2, 0.12, 0.22), dark)
		weld(ely, spot2, CFrame.new(side * 0.12, 0.24, 0.28))
		local sheen = ellipsoid(model, "ShellSheen", Vector3.new(0.22, 0.14, 0.44), shellHi)
		weld(ely, sheen, CFrame.new(side * 0.06, 0.3, -0.02))

		-- Translucent buzzing underwings peeking beneath the shell
		local wing = ellipsoid(model, side < 0 and "WingL" or "WingR", Vector3.new(1.05, 0.08, 0.62), wingMembrane)
		wing.Transparency = 0.35
		joint(
			joints,
			side < 0 and "wingL" or "wingR",
			body,
			wing,
			CFrame.new(side * 0.32, 0.22, -0.18),
			CFrame.new(-side * 0.48, 0, 0)
		)
	end

	-- Shiny pronotum thorax & rounded beetle head + mandibles + expressive golden eyes
	local thorax = ellipsoid(model, "Thorax", Vector3.new(0.92, 0.56, 0.64), Color3.fromRGB(34, 84, 34))
	weld(body, thorax, CFrame.new(0, 0.04, -0.78))

	local head = ellipsoid(model, "Head", Vector3.new(0.72, 0.52, 0.58), dark)
	joint(joints, "head", body, head, CFrame.new(0, 0.0, -1.16))
	addEyes(model, head, 0.26, 0.1, -0.22, 0.18, Color3.fromRGB(250, 204, 21))

	for _, side in ipairs({ -1, 1 }) do
		-- Cute curved mandibles
		local mand = capsule(model, "Mandible", Vector3.new(0.09, 0.28, 0.09), shellHi)
		weld(head, mand, CFrame.new(side * 0.16, -0.12, -0.34) * CFrame.Angles(math.rad(72), side * math.rad(-22), 0))
		-- Curved bobbing antennae
		local key = side < 0 and "stalkL" or "stalkR"
		local ant = capsule(model, key, Vector3.new(0.07, 0.56, 0.07), dark)
		joint(joints, key, head, ant, CFrame.new(side * 0.18, 0.22, -0.22) * CFrame.Angles(math.rad(34), 0, side * math.rad(-24)), CFrame.new(0, -0.24, 0))
		local tip = ellipsoid(model, key .. "_Tip", Vector3.new(0.14, 0.14, 0.14), shellHi)
		weld(ant, tip, CFrame.new(0, 0.28, 0))
	end

	-- 6 articulated jointed insect legs (3 pairs)
	for _, side in ipairs({ -1, 1 }) do
		for idx = 1, 3 do
			local zOff = -0.58 + (idx - 1) * 0.48
			local yaw = side * math.rad((2 - idx) * 24)
			local key = (side < 0 and "bugL" or "bugR") .. tostring(idx)
			local femur = ellipsoid(model, key, Vector3.new(0.64, 0.12, 0.12), dark)
			joint(
				joints,
				key,
				body,
				femur,
				CFrame.new(side * 0.5, -0.14, zOff) * CFrame.Angles(0, yaw, side * math.rad(18)),
				CFrame.new(-side * 0.3, 0, 0)
			)
			local tibia = capsule(model, key .. "_Low", Vector3.new(0.1, 0.58, 0.1), dark)
			weld(femur, tibia, CFrame.new(side * 0.32, -0.28, 0) * CFrame.Angles(0, 0, side * math.rad(-14)))
		end
	end

	return -2.88 + 0.58
end

-- Helper for lightweight elemental ParticleEmitters on premium Robux Dragons
local function addElementalParticles(
	parent: BasePart,
	colA: Color3,
	colB: Color3,
	rate: number,
	sizeStart: number,
	sizeEnd: number,
	speedMin: number,
	speedMax: number,
	riseAccel: number
)
	local pe = Instance.new("ParticleEmitter")
	pe.Name = "ElementalAura"
	pe.Color = ColorSequence.new(colA, colB)
	pe.LightEmission = 0.85
	pe.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, sizeStart),
		NumberSequenceKeypoint.new(1, sizeEnd),
	})
	pe.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.15),
		NumberSequenceKeypoint.new(1, 1),
	})
	pe.Lifetime = NumberRange.new(0.45, 0.85)
	pe.Rate = rate
	pe.Speed = NumberRange.new(speedMin, speedMax)
	pe.SpreadAngle = Vector2.new(45, 45)
	pe.Acceleration = Vector3.new(0, riseAccel, 0)
	pe.Parent = parent
end

-- Sculpted 3D Elemental Robux Dragons:
--   "ice"    -> Ice Dragon (crystal horns, glacier translucent wings, frost shard crest, ice mist)
--   "lava"   -> Lava Dragon (molten glowing torso, fiery flame mane, blazing wings, fireball tail)
--   "magma"  -> Magma Dragon (armored volcanic obsidian titan, glowing magma cracks, shoulder vents)
--   "shadow" -> Shadow Dragon (void-black predator, neon-violet runes, orbiting shadow shards, scythe tail)
--   "ultra"  -> Ultra Elemental Dragon (4-winged supreme monarch with 4-element wings & orbiting crystal ring!)
local function buildElementalDragon(model: Model, root: BasePart, joints: { [string]: JointEntry }, variant: string): number
	local isIce = (variant == "ice")
	local isLava = (variant == "lava")
	local isMagma = (variant == "magma")
	local isShadow = (variant == "shadow")
	local isUltra = (variant == "ultra")

	local sc = isUltra and 1.24 or (isMagma and 1.12 or (isShadow and 1.08 or 1.04))

	local bodyCol = Color3.fromRGB(56, 189, 248)
	local chestCol = Color3.fromRGB(224, 242, 254)
	local headCol = Color3.fromRGB(56, 189, 248)
	local hornCol = Color3.fromRGB(224, 242, 254)
	local spineCol = Color3.fromRGB(186, 230, 253)
	local eyeCol = Color3.fromRGB(224, 242, 254)
	local wingCol = Color3.fromRGB(125, 211, 252)
	local wingTrim = Color3.fromRGB(240, 249, 255)
	local tailTipCol = Color3.fromRGB(186, 230, 253)
	local pawCol = Color3.fromRGB(14, 116, 144)
	local bodyMat = Enum.Material.Ice
	local spineMat = Enum.Material.Neon

	if isLava then
		bodyCol = Color3.fromRGB(234, 88, 12)
		chestCol = Color3.fromRGB(253, 224, 71)
		headCol = Color3.fromRGB(249, 115, 22)
		hornCol = Color3.fromRGB(254, 240, 138)
		spineCol = Color3.fromRGB(253, 224, 71)
		eyeCol = Color3.fromRGB(254, 249, 195)
		wingCol = Color3.fromRGB(220, 38, 38)
		wingTrim = Color3.fromRGB(251, 146, 60)
		tailTipCol = Color3.fromRGB(253, 224, 71)
		pawCol = Color3.fromRGB(124, 45, 18)
		bodyMat = Enum.Material.SmoothPlastic
	elseif isMagma then
		bodyCol = Color3.fromRGB(34, 30, 36)
		chestCol = Color3.fromRGB(239, 68, 68)
		headCol = Color3.fromRGB(38, 34, 40)
		hornCol = Color3.fromRGB(24, 22, 26)
		spineCol = Color3.fromRGB(251, 146, 60)
		eyeCol = Color3.fromRGB(251, 146, 60)
		wingCol = Color3.fromRGB(48, 32, 36)
		wingTrim = Color3.fromRGB(239, 68, 68)
		tailTipCol = Color3.fromRGB(239, 68, 68)
		pawCol = Color3.fromRGB(24, 22, 26)
		bodyMat = Enum.Material.Slate
	elseif isShadow then
		bodyCol = Color3.fromRGB(14, 14, 22)
		chestCol = Color3.fromRGB(139, 92, 246)
		headCol = Color3.fromRGB(16, 16, 26)
		hornCol = Color3.fromRGB(109, 40, 217)
		spineCol = Color3.fromRGB(192, 132, 252)
		eyeCol = Color3.fromRGB(233, 213, 255)
		wingCol = Color3.fromRGB(30, 16, 52)
		wingTrim = Color3.fromRGB(168, 85, 247)
		tailTipCol = Color3.fromRGB(192, 132, 252)
		pawCol = Color3.fromRGB(88, 28, 135)
		bodyMat = Enum.Material.SmoothPlastic
	elseif isUltra then
		bodyCol = Color3.fromRGB(24, 24, 38)
		chestCol = Color3.fromRGB(250, 204, 21)
		headCol = Color3.fromRGB(28, 28, 46)
		hornCol = Color3.fromRGB(250, 204, 21)
		spineCol = Color3.fromRGB(56, 189, 248)
		eyeCol = Color3.fromRGB(255, 255, 255)
		wingCol = Color3.fromRGB(249, 115, 22)
		wingTrim = Color3.fromRGB(250, 204, 21)
		tailTipCol = Color3.fromRGB(56, 189, 248)
		pawCol = Color3.fromRGB(250, 204, 21)
		bodyMat = Enum.Material.SmoothPlastic
	end

	local bs = Vector3.new(1.38 * sc, 1.16 * sc, 2.38 * sc)
	local body = ellipsoid(model, "Body", bs, bodyCol, bodyMat)
	joint(joints, "body", root, body, CFrame.new(0, 0, 0))

	-- Radiant elemental chest plate / core
	local chestMat = (isLava or isMagma or isUltra or isShadow) and Enum.Material.Neon or Enum.Material.Ice
	local chest = ellipsoid(model, "Chest", Vector3.new(bs.X * 1.06, bs.Y * 0.96, bs.Z * 0.52), chestCol, chestMat)
	weld(body, chest, CFrame.new(0, -0.04 * sc, -bs.Z * 0.28))

	-- Variant-specific torso armor / fissures / runes
	if isLava then
		-- Glowing molten belly stripes & charred basalt shoulder armor
		for idx = -1, 1 do
			local band = ellipsoid(model, "LavaBand", Vector3.new(bs.X * 1.05, bs.Y * 0.24, 0.22 * sc), Color3.fromRGB(253, 224, 71), Enum.Material.Neon)
			weld(body, band, CFrame.new(0, -bs.Y * 0.22, idx * 0.45 * sc))
		end
	elseif isMagma then
		-- Glowing volcanic magma cracks + twin smoking volcanic shoulder vents
		for _, side in ipairs({ -1, 1 }) do
			local crack = ellipsoid(model, "MagmaCrack", Vector3.new(0.14 * sc, 0.22 * sc, bs.Z * 0.72), Color3.fromRGB(251, 146, 60), Enum.Material.Neon)
			weld(body, crack, CFrame.new(side * bs.X * 0.48, 0.08 * sc, 0) * CFrame.Angles(0, 0, side * math.rad(-14)))
			local vent = capsule(model, "VolcanoVent", Vector3.new(0.42 * sc, 0.58 * sc, 0.42 * sc), bodyCol, Enum.Material.Slate)
			weld(body, vent, CFrame.new(side * bs.X * 0.42, bs.Y * 0.48, -bs.Z * 0.2) * CFrame.Angles(math.rad(-18), 0, side * math.rad(-26)))
			local ventGlow = ellipsoid(model, "VentMagma", Vector3.new(0.3 * sc, 0.16 * sc, 0.3 * sc), Color3.fromRGB(251, 146, 60), Enum.Material.Neon)
			weld(vent, ventGlow, CFrame.new(0, 0.28 * sc, 0))
		end
	elseif isShadow then
		-- Glowing abyssal rib runes along dark void flanks
		for _, side in ipairs({ -1, 1 }) do
			for r = -1, 1 do
				local rune = ellipsoid(model, "ShadowRune", Vector3.new(0.1 * sc, 0.46 * sc, 0.14 * sc), spineCol, Enum.Material.Neon)
				weld(body, rune, CFrame.new(side * bs.X * 0.48, 0.02, r * 0.42 * sc) * CFrame.Angles(math.rad(16), 0, 0))
			end
		end
	elseif isUltra then
		-- Golden celestial collar & 4-element inlaid shoulder gems
		local collar = ellipsoid(model, "CelestialCollar", Vector3.new(bs.X * 1.18, bs.Y * 0.48, 0.56 * sc), Color3.fromRGB(250, 204, 21), Enum.Material.Metal)
		weld(body, collar, CFrame.new(0, bs.Y * 0.26, -bs.Z * 0.38))
	end

	-- Smooth sculpted curving dragon neck
	local hs = Vector3.new(0.96 * sc, 0.84 * sc, 1.44 * sc)
	local headOff = Vector3.new(0, bs.Y * 0.72, -bs.Z * 0.64)
	weldBridge(model, body, "DragonNeck", Vector3.new(0, bs.Y * 0.24, -bs.Z * 0.36), headOff, hs.X * 0.82, hs.Y * 0.82, headCol, bodyMat)

	-- Fierce Dragon Head + Articulated Snapping Jaw + Horns
	local head = ellipsoid(model, "Head", hs, headCol, bodyMat)
	joint(joints, "head", body, head, CFrame.new(headOff))
	local snout = ellipsoid(model, "DragonSnout", Vector3.new(0.68 * sc, 0.48 * sc, 0.94 * sc), headCol, bodyMat)
	weld(head, snout, CFrame.new(0, 0.02 * sc, -0.58 * sc))

	local jaw = ellipsoid(model, "DragonJaw", Vector3.new(0.58 * sc, 0.26 * sc, 0.86 * sc), isMagma and chestCol or headCol, isMagma and Enum.Material.Neon or bodyMat)
	joint(joints, "jaw", head, jaw, CFrame.new(0, -0.26 * sc, -0.36 * sc), CFrame.new(0, 0.08 * sc, 0.36 * sc))

	-- Glowing predator eyes
	addEyes(model, head, hs.X * 0.36, hs.Y * 0.14, -hs.Z * 0.36, 0.22 * sc, eyeCol)

	-- Species-specific Dragon Horns & Crown
	for _, side in ipairs({ -1, 1 }) do
		local hMat = (isIce or isUltra or isLava) and Enum.Material.Neon or Enum.Material.SmoothPlastic
		local h1 = capsule(model, "DragonHorn1", Vector3.new(0.15 * sc, 0.64 * sc, 0.15 * sc), hornCol, hMat)
		weld(head, h1, CFrame.new(side * 0.34 * sc, 0.46 * sc, 0.28 * sc) * CFrame.Angles(math.rad(-42), 0, side * math.rad(-20)))
		local h2 = capsule(model, "DragonHorn2", Vector3.new(0.11 * sc, 0.56 * sc, 0.11 * sc), isMagma and spineCol or hornCol, (isMagma or isIce or isUltra) and Enum.Material.Neon or hMat)
		weld(h1, h2, CFrame.new(side * 0.05 * sc, 0.46 * sc, 0.1 * sc) * CFrame.Angles(math.rad(-16), 0, side * math.rad(-10)))
		if isIce or isShadow then
			-- Extra jagged side crystal / eclipse cheek horns
			local cheekHorn = wedge(model, "CheekSpike", Vector3.new(0.12 * sc, 0.42 * sc, 0.2 * sc), spineCol, Enum.Material.Neon)
			weld(head, cheekHorn, CFrame.new(side * 0.48 * sc, 0.04 * sc, 0.22 * sc) * CFrame.Angles(math.rad(-58), 0, side * math.rad(-38)))
		end
	end

	if isIce then
		-- Central glacial ice crown shard
		local crown = wedge(model, "IceCrown", Vector3.new(0.16 * sc, 0.52 * sc, 0.3 * sc), Color3.fromRGB(240, 249, 255), Enum.Material.Neon)
		weld(head, crown, CFrame.new(0, 0.52 * sc, 0.04 * sc) * CFrame.Angles(math.rad(-18), 0, 0))
	elseif isUltra then
		-- Radiant diamond prism crown hovering above Ultra Elemental Dragon's brow
		local prism = ellipsoid(model, "PrismCrown", Vector3.new(0.32 * sc, 0.44 * sc, 0.32 * sc), Color3.fromRGB(56, 189, 248), Enum.Material.Neon)
		weld(head, prism, CFrame.new(0, 0.64 * sc, -0.04 * sc))
	end

	-- Dorsal Spine Crests along the back
	local ultraSpineCols = {
		Color3.fromRGB(249, 115, 22),
		Color3.fromRGB(56, 189, 248),
		Color3.fromRGB(250, 204, 21),
		Color3.fromRGB(168, 85, 247),
		Color3.fromRGB(34, 197, 94),
	}
	for idx = -2, 2 do
		local cUse = isUltra and ultraSpineCols[idx + 3] or spineCol
		local sp = wedge(model, "SpineSpike", Vector3.new(0.18 * sc, (0.46 - math.abs(idx) * 0.04) * sc, 0.32 * sc), cUse, spineMat)
		weld(body, sp, CFrame.new(0, bs.Y * 0.56, idx * 0.42 * sc))
	end

	-- Helper to build a pair of articulated elemental dragon wings
	local function addWingPair(
		leftKey: string,
		rightKey: string,
		span: number,
		attachY: number,
		attachZ: number,
		leftMemCol: Color3,
		rightMemCol: Color3,
		leftBoneCol: Color3,
		rightBoneCol: Color3,
		membraneMat: Enum.Material,
		membraneTransp: number
	)
		for _, side in ipairs({ -1, 1 }) do
			local mCol = side < 0 and leftMemCol or rightMemCol
			local bCol = side < 0 and leftBoneCol or rightBoneCol
			local key = side < 0 and leftKey or rightKey
			local wing = ellipsoid(model, key, Vector3.new(span * 0.88, 0.16 * sc, 1.38 * sc), mCol, membraneMat)
			wing.Transparency = membraneTransp
			joint(
				joints,
				key,
				body,
				wing,
				CFrame.new(side * bs.X * 0.46, attachY, attachZ),
				CFrame.new(-side * span * 0.42, 0, 0)
			)
			local bone = capsule(model, key .. "_Edge", Vector3.new(0.18 * sc, span * 0.94, 0.18 * sc), bCol, Enum.Material.Neon)
			weld(wing, bone, CFrame.new(0, 0.04 * sc, -0.56 * sc) * CFrame.Angles(0, 0, math.rad(90)))
			for fIdx = -1, 1 do
				local finger = ellipsoid(model, key .. "_Finger", Vector3.new(span * 0.54, 0.12 * sc, 0.24 * sc), bCol, Enum.Material.Neon)
				weld(wing, finger, CFrame.new(side * span * 0.36, 0, (fIdx * 0.34 + 0.12) * sc) * CFrame.Angles(0, side * math.rad(-16 - fIdx * 14), 0))
			end
		end
	end

	local mainSpan = 2.75 * sc
	if isUltra then
		-- 4 MASSIVE ELEMENTAL WINGS: Upper (Fire + Ice) and Lower (Shadow + Nature)
		addWingPair(
			"wingL", "wingR", mainSpan, bs.Y * 0.36, -0.22 * sc,
			Color3.fromRGB(249, 115, 22), Color3.fromRGB(56, 189, 248),
			Color3.fromRGB(253, 224, 71), Color3.fromRGB(224, 242, 254),
			Enum.Material.Neon, 0.14
		)
		addWingPair(
			"wingL2", "wingR2", mainSpan * 0.78, bs.Y * 0.14, 0.42 * sc,
			Color3.fromRGB(168, 85, 247), Color3.fromRGB(34, 197, 94),
			Color3.fromRGB(233, 213, 255), Color3.fromRGB(250, 204, 21),
			Enum.Material.Neon, 0.18
		)
	else
		local wMat = isIce and Enum.Material.Glass or (isLava and Enum.Material.Neon or Enum.Material.SmoothPlastic)
		local wTransp = isIce and 0.22 or (isShadow and 0.14 or 0.0)
		addWingPair("wingL", "wingR", mainSpan, bs.Y * 0.32, -0.12 * sc, wingCol, wingCol, wingTrim, wingTrim, wMat, wTransp)
	end

	-- Orbiting Elemental Ring (4 glowing elemental crystals for Ultra Elemental Dragon, 3 void shards for Shadow Dragon)
	if isUltra or isShadow then
		local ringPivot = basePart(model, "ElemRingPivot", Vector3.new(0.2, 0.2, 0.2), Color3.new(1, 1, 1))
		ringPivot.Transparency = 1
		joint(joints, "elemRing", body, ringPivot, CFrame.new(0, 0.2 * sc, 0))
		local orbColors = isUltra
			and {
				Color3.fromRGB(249, 115, 22), -- Fire
				Color3.fromRGB(56, 189, 248), -- Ice
				Color3.fromRGB(168, 85, 247), -- Shadow
				Color3.fromRGB(34, 197, 94),  -- Nature
			}
			or {
				Color3.fromRGB(168, 85, 247),
				Color3.fromRGB(109, 40, 217),
				Color3.fromRGB(216, 180, 254),
			}
		local radius = isUltra and (2.25 * sc) or (1.85 * sc)
		for idx, oCol in ipairs(orbColors) do
			local ang = ((idx - 1) / #orbColors) * math.pi * 2
			local orb = ellipsoid(model, "ElemOrb_" .. tostring(idx), Vector3.new(0.46 * sc, 0.64 * sc, 0.46 * sc), oCol, Enum.Material.Neon)
			weld(ringPivot, orb, CFrame.new(math.cos(ang) * radius, 0.25 * sc, math.sin(ang) * radius) * CFrame.Angles(0, -ang, math.rad(18)))
		end
	end

	-- 4 Sculpted Dragon Legs with Elemental Claws
	local legH = 0.88 * sc
	addOrganicLeg(model, body, joints, "legFL", Vector3.new(-bs.X * 0.38, -bs.Y * 0.3, -bs.Z * 0.32), 0.28 * sc, legH, bodyCol, pawCol, false, nil, false)
	addOrganicLeg(model, body, joints, "legFR", Vector3.new(bs.X * 0.38, -bs.Y * 0.3, -bs.Z * 0.32), 0.28 * sc, legH, bodyCol, pawCol, false, nil, false)
	addOrganicLeg(model, body, joints, "legBL", Vector3.new(-bs.X * 0.38, -bs.Y * 0.3, bs.Z * 0.34), 0.28 * sc, legH, bodyCol, pawCol, false, nil, true)
	addOrganicLeg(model, body, joints, "legBR", Vector3.new(bs.X * 0.38, -bs.Y * 0.3, bs.Z * 0.34), 0.28 * sc, legH, bodyCol, pawCol, false, nil, true)

	-- Articulated Elemental Dragon Tail + Glowing Tip / Fire / Particle Aura
	addOrganicTail(model, body, joints, Vector3.new(0, 0.1 * sc, bs.Z * 0.48), 2.4 * sc, 0.32 * sc, bodyCol, tailTipCol, 12, false)
	local tailTip = model:FindFirstChild("TailTip") :: BasePart?
	if tailTip then
		tailTip.Material = Enum.Material.Neon
		if isLava or isMagma then
			local fire = Instance.new("Fire")
			fire.Color = isLava and Color3.fromRGB(253, 224, 71) or Color3.fromRGB(251, 146, 60)
			fire.SecondaryColor = Color3.fromRGB(220, 38, 38)
			fire.Size = 2.6 * sc
			fire.Heat = 6
			fire.Parent = tailTip
		elseif isIce then
			local crystalSpike = wedge(model, "IceTailSpike", Vector3.new(0.28 * sc, 0.72 * sc, 0.42 * sc), Color3.fromRGB(224, 242, 254), Enum.Material.Neon)
			weld(tailTip, crystalSpike, CFrame.new(0, 0.1 * sc, 0.34 * sc) * CFrame.Angles(math.rad(-75), 0, 0))
		elseif isShadow then
			local scythe = wedge(model, "ShadowScythe", Vector3.new(0.18 * sc, 0.85 * sc, 0.48 * sc), Color3.fromRGB(192, 132, 252), Enum.Material.Neon)
			weld(tailTip, scythe, CFrame.new(0, 0.25 * sc, 0.36 * sc) * CFrame.Angles(math.rad(-58), 0, 0))
		end
	end

	-- Lightweight Elemental Aura Particles (ice snow, lava/magma embers, shadow wisps, prismatic sparkles)
	if isIce then
		addElementalParticles(body, Color3.fromRGB(224, 242, 254), Color3.fromRGB(56, 189, 248), 10, 0.26, 0.06, 0.6, 1.8, -1.5)
	elseif isLava then
		addElementalParticles(body, Color3.fromRGB(253, 224, 71), Color3.fromRGB(239, 68, 68), 12, 0.32, 0.08, 1.0, 2.6, 4.0)
	elseif isMagma then
		addElementalParticles(body, Color3.fromRGB(251, 146, 60), Color3.fromRGB(153, 27, 27), 12, 0.34, 0.1, 1.0, 2.8, 3.5)
	elseif isShadow then
		addElementalParticles(body, Color3.fromRGB(192, 132, 252), Color3.fromRGB(15, 10, 28), 12, 0.36, 0.12, 0.5, 1.6, 1.2)
	elseif isUltra then
		addElementalParticles(body, Color3.fromRGB(254, 240, 138), Color3.fromRGB(56, 189, 248), 16, 0.36, 0.08, 1.0, 2.6, 2.0)
	end

	return isUltra and 1.45 or 1.15
end

-- Build any of the 42 named animals (plus exclusive & Robux pets) as an articulated 3D Model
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
			wingSpan = 0.76,
			beakCol = Color3.fromRGB(245, 158, 11),
			beakLen = 0.34,
			tailCol = Color3.fromRGB(241, 245, 249),
			combCol = Color3.fromRGB(220, 38, 38),
			gait = "strut",
		})
	elseif animalName == "Cat" then
		yOffset = buildQuadruped(model, root, joints, {
			bodySize = Vector3.new(0.86, 0.78, 1.56),
			bodyCol = Color3.fromRGB(249, 148, 56),
			bellyCol = Color3.fromRGB(255, 243, 224),
			headSize = Vector3.new(0.82, 0.74, 0.78),
			headOffset = Vector3.new(0, 0.44, -0.94),
			snoutSize = Vector3.new(0.36, 0.24, 0.22),
			snoutCol = Color3.fromRGB(255, 243, 224),
			noseCol = Color3.fromRGB(244, 114, 182),
			legW = 0.21, legH = 0.74,
			pawCol = Color3.fromRGB(255, 250, 245),
			tailLen = 1.24, tailW = 0.16, tailPitch = 42,
			earStyle = "pointed", innerEarCol = Color3.fromRGB(249, 168, 212),
			eyeCol = Color3.fromRGB(34, 197, 94),
			stripes = Color3.fromRGB(194, 88, 22),
		})
	elseif animalName == "Dog" then
		yOffset = buildQuadruped(model, root, joints, {
			bodySize = Vector3.new(0.96, 0.88, 1.74),
			bodyCol = Color3.fromRGB(217, 155, 76),
			bellyCol = Color3.fromRGB(248, 224, 180),
			headSize = Vector3.new(0.86, 0.8, 0.86),
			headOffset = Vector3.new(0, 0.5, -1.04),
			snoutSize = Vector3.new(0.46, 0.34, 0.46),
			snoutCol = Color3.fromRGB(238, 194, 130),
			noseCol = Color3.fromRGB(20, 20, 24),
			legW = 0.24, legH = 0.84,
			tailLen = 1.02, tailW = 0.2, tailPitch = 36, bushyTail = true,
			earStyle = "floppy", earCol = Color3.fromRGB(168, 108, 46),
		})
	elseif animalName == "Rabbit" then
		gait = "hop"
		yOffset = buildHopper(model, root, joints, false)
	elseif animalName == "Horse" then
		yOffset = buildQuadruped(model, root, joints, {
			bodySize = Vector3.new(1.16, 1.12, 2.28),
			bodyCol = Color3.fromRGB(146, 82, 42),
			headSize = Vector3.new(0.66, 0.76, 1.16),
			headOffset = Vector3.new(0, 1.12, -1.36),
			snoutSize = Vector3.new(0.5, 0.44, 0.52),
			snoutCol = Color3.fromRGB(118, 64, 30),
			legW = 0.24, legH = 1.34,
			pawCol = Color3.fromRGB(24, 24, 27), hoofed = true,
			tailLen = 1.35, tailW = 0.24, tailCol = Color3.fromRGB(48, 28, 16), tailPitch = -32, bushyTail = true,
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
			wingSpan = 0.86,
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
			headOffset = Vector3.new(0, 0.1, -1.08),
			legW = 0.28, legH = 0.46,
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
			wingSpan = 1.45,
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
			headOffset = Vector3.new(0, 0.46, -0.98),
			snoutSize = Vector3.new(0.38, 0.26, 0.24),
			snoutCol = Color3.fromRGB(224, 206, 180),
			legW = 0.22, legH = 0.8,
			tailLen = 1.22, tailW = 0.2, tailTipCol = Color3.fromRGB(30, 24, 20), tailPitch = 28, bushyTail = true,
			earStyle = "pointed", innerEarCol = Color3.fromRGB(196, 154, 132),
			eyeCol = Color3.fromRGB(234, 179, 8),
			stripes = Color3.fromRGB(78, 60, 42),
		})
	elseif animalName == "Lynx" then
		yOffset = buildQuadruped(model, root, joints, {
			bodySize = Vector3.new(1.0, 0.9, 1.68),
			bodyCol = Color3.fromRGB(196, 166, 130),
			bellyCol = Color3.fromRGB(245, 236, 224),
			headSize = Vector3.new(0.88, 0.78, 0.82),
			headOffset = Vector3.new(0, 0.5, -0.98),
			snoutSize = Vector3.new(0.38, 0.26, 0.24),
			snoutCol = Color3.fromRGB(245, 236, 224),
			legW = 0.26, legH = 0.9,
			tailLen = 0.44, tailW = 0.22, tailTipCol = Color3.fromRGB(17, 17, 20), tailPitch = 12,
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
			headOffset = Vector3.new(0, 0.5, -1.16),
			snoutSize = Vector3.new(0.46, 0.32, 0.34),
			snoutCol = Color3.fromRGB(246, 214, 156),
			legW = 0.27, legH = 0.94,
			tailLen = 1.32, tailW = 0.2, tailTipCol = Color3.fromRGB(24, 20, 16), tailPitch = 16,
			earStyle = "round",
			eyeCol = Color3.fromRGB(250, 204, 21),
			spots = Color3.fromRGB(36, 24, 14),
			rosetteInner = Color3.fromRGB(180, 118, 32),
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
			wingSpan = 1.24,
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
			wingSpan = 1.42,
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
			wingSpan = 1.75,
			beakCol = Color3.fromRGB(51, 55, 65),
			beakLen = 0.46,
			tailCol = Color3.fromRGB(17, 17, 22),
			gait = "fly",
			eyeCol = Color3.fromRGB(148, 163, 184),
		})
	elseif animalName == "Hyena" then
		yOffset = buildQuadruped(model, root, joints, {
			bodySize = Vector3.new(1.02, 0.94, 1.82),
			bodyCol = Color3.fromRGB(194, 162, 114),
			headSize = Vector3.new(0.88, 0.82, 0.94),
			headOffset = Vector3.new(0, 0.66, -1.08),
			snoutSize = Vector3.new(0.46, 0.36, 0.44),
			snoutCol = Color3.fromRGB(58, 46, 36),
			legW = 0.25, legH = 0.96,
			tailLen = 0.78, tailW = 0.2, tailTipCol = Color3.fromRGB(36, 28, 20), tailPitch = -18, bushyTail = true,
			earStyle = "round", earCol = Color3.fromRGB(115, 92, 64),
			spots = Color3.fromRGB(68, 52, 36),
			maneCol = Color3.fromRGB(84, 64, 44),
			slopedBack = true,
		})
	elseif animalName == "Wolf" then
		yOffset = buildQuadruped(model, root, joints, {
			bodySize = Vector3.new(1.0, 0.94, 1.94),
			bodyCol = Color3.fromRGB(130, 142, 158),
			bellyCol = Color3.fromRGB(226, 232, 240),
			headSize = Vector3.new(0.84, 0.8, 0.94),
			headOffset = Vector3.new(0, 0.6, -1.14),
			snoutSize = Vector3.new(0.42, 0.32, 0.54),
			snoutCol = Color3.fromRGB(203, 213, 225),
			legW = 0.23, legH = 1.0,
			tailLen = 1.24, tailW = 0.26, tailTipCol = Color3.fromRGB(51, 65, 85), tailPitch = 14, bushyTail = true,
			earStyle = "pointed", innerEarCol = Color3.fromRGB(203, 213, 225),
			eyeCol = Color3.fromRGB(250, 204, 21),
			neckRuffCol = Color3.fromRGB(226, 232, 240),
		})
	elseif animalName == "Tiger" then
		yOffset = buildQuadruped(model, root, joints, {
			bodySize = Vector3.new(1.18, 1.04, 2.16),
			bodyCol = Color3.fromRGB(245, 130, 32),
			bellyCol = Color3.fromRGB(248, 250, 252),
			headSize = Vector3.new(0.98, 0.88, 0.96),
			headOffset = Vector3.new(0, 0.54, -1.24),
			snoutSize = Vector3.new(0.48, 0.34, 0.36),
			snoutCol = Color3.fromRGB(248, 250, 252),
			legW = 0.29, legH = 1.0,
			pawCol = Color3.fromRGB(248, 250, 252),
			tailLen = 1.44, tailW = 0.2, tailTipCol = Color3.fromRGB(17, 17, 20), tailPitch = 16,
			earStyle = "round",
			eyeCol = Color3.fromRGB(250, 204, 21),
			stripes = Color3.fromRGB(20, 20, 24),
		})
	elseif animalName == "Gecko" then
		yOffset = buildQuadruped(model, root, joints, {
			bodySize = Vector3.new(0.76, 0.44, 1.56),
			bodyCol = Color3.fromRGB(74, 222, 128),
			bellyCol = Color3.fromRGB(220, 252, 231),
			headSize = Vector3.new(0.74, 0.46, 0.74),
			headOffset = Vector3.new(0, 0.08, -0.98),
			legW = 0.17, legH = 0.48,
			tailLen = 1.4, tailW = 0.26, tailPitch = 4,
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
			headOffset = Vector3.new(0, 0.08, -1.44),
			snoutSize = Vector3.new(0.62, 0.32, 1.12),
			snoutCol = Color3.fromRGB(28, 92, 46),
			legW = 0.24, legH = 0.46,
			tailLen = 1.95, tailW = 0.44, tailPitch = 0,
			earStyle = "none",
			eyeCol = Color3.fromRGB(250, 204, 21),
			dorsalScutes = Color3.fromRGB(20, 68, 34),
			sprawl = true,
			crocTeeth = true,
		})
	elseif animalName == "Rhino" then
		yOffset = buildQuadruped(model, root, joints, {
			bodySize = Vector3.new(1.52, 1.32, 2.46),
			bodyCol = Color3.fromRGB(118, 126, 138),
			headSize = Vector3.new(0.98, 0.92, 1.28),
			headOffset = Vector3.new(0, 0.28, -1.56),
			legW = 0.4, legH = 0.94,
			tailLen = 0.68, tailW = 0.16, tailPitch = -35,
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
			bodySize = Vector3.new(0.86, 0.84, 2.04),
			bodyCol = Color3.fromRGB(245, 196, 82),
			bellyCol = Color3.fromRGB(254, 243, 210),
			headSize = Vector3.new(0.76, 0.72, 0.78),
			headOffset = Vector3.new(0, 0.6, -1.2),
			snoutSize = Vector3.new(0.36, 0.26, 0.28),
			snoutCol = Color3.fromRGB(254, 243, 210),
			legW = 0.2, legH = 1.14,
			tailLen = 1.52, tailW = 0.16, tailTipCol = Color3.fromRGB(248, 250, 252), tailPitch = 14,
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
			headOffset = Vector3.new(0, 0.14, -1.14),
			snoutSize = Vector3.new(0.46, 0.36, 0.44),
			snoutCol = Color3.fromRGB(218, 148, 142),
			legW = 0.25, legH = 0.7,
			pawCol = Color3.fromRGB(28, 24, 22), hoofed = true,
			tailLen = 0.52, tailW = 0.14, tailPitch = 28,
			earStyle = "pointed",
			maneCol = Color3.fromRGB(54, 38, 28),
			hornStyle = "tusks",
			slopedBack = true,
		})
	elseif animalName == "Bear" then
		yOffset = buildQuadruped(model, root, joints, {
			bodySize = Vector3.new(1.42, 1.28, 2.16),
			bodyCol = Color3.fromRGB(112, 68, 38),
			headSize = Vector3.new(0.98, 0.92, 0.96),
			headOffset = Vector3.new(0, 0.48, -1.28),
			snoutSize = Vector3.new(0.5, 0.4, 0.46),
			snoutCol = Color3.fromRGB(168, 122, 82),
			legW = 0.36, legH = 0.98,
			pawCol = Color3.fromRGB(52, 34, 22),
			tailLen = 0.28, tailW = 0.28, tailPitch = -10,
			earStyle = "round",
			slopedBack = true,
		})
	elseif animalName == "Elephant" then
		yOffset = buildQuadruped(model, root, joints, {
			bodySize = Vector3.new(1.68, 1.52, 2.48),
			bodyCol = Color3.fromRGB(142, 150, 162),
			headSize = Vector3.new(1.18, 1.15, 1.12),
			headOffset = Vector3.new(0, 0.48, -1.54),
			legW = 0.44, legH = 1.14,
			tailLen = 0.88, tailW = 0.14, tailTipCol = Color3.fromRGB(51, 65, 85), tailPitch = -42,
			earStyle = "elephant", earCol = Color3.fromRGB(130, 138, 150),
			hornStyle = "tusks",
			trunk = true,
		})
	elseif animalName == "Mammoth" then
		yOffset = buildQuadruped(model, root, joints, {
			bodySize = Vector3.new(1.76, 1.62, 2.58),
			bodyCol = Color3.fromRGB(122, 72, 42),
			headSize = Vector3.new(1.22, 1.28, 1.16),
			headOffset = Vector3.new(0, 0.58, -1.58),
			legW = 0.46, legH = 1.18,
			tailLen = 0.78, tailW = 0.18, tailPitch = -38,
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
			wingSpan = 2.38,
			beakCol = Color3.fromRGB(245, 158, 11),
			beakLen = 0.48,
			hookedBeak = true,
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
			headOffset = Vector3.new(0, 0.4, -1.06),
			legW = 0.21, legH = 0.78, legCol = Color3.fromRGB(36, 38, 44), hoofed = true,
			tailLen = 0.34, tailW = 0.28, tailPitch = -14,
			earStyle = "floppy", earCol = Color3.fromRGB(36, 38, 44),
			woolly = true,
		})
	elseif animalName == "Fox" then
		yOffset = buildQuadruped(model, root, joints, {
			bodySize = Vector3.new(0.84, 0.78, 1.64),
			bodyCol = Color3.fromRGB(234, 88, 12),
			bellyCol = Color3.fromRGB(248, 250, 252),
			headSize = Vector3.new(0.76, 0.72, 0.86),
			headOffset = Vector3.new(0, 0.46, -1.0),
			snoutSize = Vector3.new(0.32, 0.24, 0.5),
			snoutCol = Color3.fromRGB(248, 250, 252),
			legW = 0.19, legH = 0.8, legCol = Color3.fromRGB(30, 24, 20),
			tailLen = 1.38, tailW = 0.34, tailTipCol = Color3.fromRGB(248, 250, 252), tailPitch = 16, bushyTail = true,
			earStyle = "pointed", earCol = Color3.fromRGB(30, 24, 20), innerEarCol = Color3.fromRGB(248, 250, 252),
		})
	elseif animalName == "Deer" then
		yOffset = buildQuadruped(model, root, joints, {
			bodySize = Vector3.new(0.96, 0.96, 1.94),
			bodyCol = Color3.fromRGB(168, 108, 62),
			bellyCol = Color3.fromRGB(245, 232, 210),
			headSize = Vector3.new(0.64, 0.68, 0.92),
			headOffset = Vector3.new(0, 1.0, -1.16),
			snoutSize = Vector3.new(0.36, 0.28, 0.36),
			snoutCol = Color3.fromRGB(224, 194, 162),
			legW = 0.19, legH = 1.26,
			pawCol = Color3.fromRGB(30, 24, 20), hoofed = true,
			tailLen = 0.34, tailW = 0.22, tailCol = Color3.fromRGB(248, 250, 252), tailPitch = 22,
			earStyle = "pointed",
			hornStyle = "antlers", hornCol = Color3.fromRGB(214, 194, 162),
		})
	elseif animalName == "Gazelle" then
		yOffset = buildQuadruped(model, root, joints, {
			bodySize = Vector3.new(0.82, 0.86, 1.8),
			bodyCol = Color3.fromRGB(214, 166, 106),
			bellyCol = Color3.fromRGB(248, 250, 252),
			headSize = Vector3.new(0.56, 0.62, 0.84),
			headOffset = Vector3.new(0, 0.98, -1.08),
			snoutSize = Vector3.new(0.3, 0.24, 0.34),
			snoutCol = Color3.fromRGB(245, 232, 210),
			legW = 0.16, legH = 1.24,
			pawCol = Color3.fromRGB(24, 24, 27), hoofed = true,
			tailLen = 0.44, tailW = 0.14, tailCol = Color3.fromRGB(24, 24, 27), tailPitch = -12,
			earStyle = "pointed",
			flankStripe = Color3.fromRGB(24, 24, 27),
			hornStyle = "gazelle", hornCol = Color3.fromRGB(58, 52, 46),
		})
	elseif animalName == "Lion" then
		yOffset = buildQuadruped(model, root, joints, {
			bodySize = Vector3.new(1.18, 1.06, 2.16),
			bodyCol = Color3.fromRGB(217, 164, 72),
			bellyCol = Color3.fromRGB(245, 220, 164),
			headSize = Vector3.new(0.96, 0.9, 0.96),
			headOffset = Vector3.new(0, 0.58, -1.26),
			snoutSize = Vector3.new(0.48, 0.36, 0.38),
			snoutCol = Color3.fromRGB(238, 206, 146),
			legW = 0.29, legH = 1.02,
			tailLen = 1.44, tailW = 0.18, tailTipCol = Color3.fromRGB(108, 54, 18), tailPitch = 16,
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
			headOffset = Vector3.new(0, 0.7, -1.04),
			snoutSize = Vector3.new(0.34, 0.28, 0.36),
			snoutCol = Color3.fromRGB(232, 228, 220),
			legW = 0.21, legH = 0.96,
			pawCol = Color3.fromRGB(36, 36, 40), hoofed = true,
			tailLen = 0.34, tailW = 0.18, tailPitch = 38,
			earStyle = "floppy",
			beardCol = Color3.fromRGB(220, 218, 210),
			hornStyle = "goat", hornCol = Color3.fromRGB(98, 92, 84),
		})
	elseif animalName == "Moose" then
		yOffset = buildQuadruped(model, root, joints, {
			bodySize = Vector3.new(1.32, 1.24, 2.36),
			bodyCol = Color3.fromRGB(82, 54, 36),
			headSize = Vector3.new(0.78, 0.82, 1.18),
			headOffset = Vector3.new(0, 1.02, -1.46),
			snoutSize = Vector3.new(0.62, 0.52, 0.62),
			snoutCol = Color3.fromRGB(68, 44, 28),
			legW = 0.26, legH = 1.4, legCol = Color3.fromRGB(115, 96, 80),
			pawCol = Color3.fromRGB(30, 24, 20), hoofed = true,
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
			headOffset = Vector3.new(0, 0.98, -1.24),
			snoutSize = Vector3.new(0.42, 0.34, 0.42),
			snoutCol = Color3.fromRGB(186, 168, 150),
			legW = 0.21, legH = 1.24,
			pawCol = Color3.fromRGB(36, 32, 28), hoofed = true,
			tailLen = 0.34, tailW = 0.22, tailCol = Color3.fromRGB(248, 250, 252), tailPitch = 18,
			earStyle = "pointed",
			neckRuffCol = Color3.fromRGB(238, 236, 230),
			hornStyle = "antlers", hornCol = Color3.fromRGB(214, 198, 172),
			redNose = true,
		})
	elseif animalName == "Antelope" then
		yOffset = buildQuadruped(model, root, joints, {
			bodySize = Vector3.new(0.96, 0.96, 1.94),
			bodyCol = Color3.fromRGB(48, 38, 34),
			bellyCol = Color3.fromRGB(248, 250, 252),
			headSize = Vector3.new(0.64, 0.68, 0.92),
			headOffset = Vector3.new(0, 1.02, -1.16),
			snoutSize = Vector3.new(0.38, 0.3, 0.4),
			snoutCol = Color3.fromRGB(248, 250, 252),
			legW = 0.19, legH = 1.28,
			pawCol = Color3.fromRGB(20, 18, 16), hoofed = true,
			tailLen = 0.62, tailW = 0.16, tailTipCol = Color3.fromRGB(17, 17, 20), tailPitch = -22,
			earStyle = "pointed",
			maneCol = Color3.fromRGB(24, 20, 18),
			faceStripes = Color3.fromRGB(248, 250, 252),
			hornStyle = "sable", hornCol = Color3.fromRGB(82, 76, 70),
		})
	elseif animalName == "Griffin" then
		gait = "fly"
		yOffset = buildMythicWinged(model, root, joints, false)
	elseif animalName == "Dragon" then
		gait = "fly"
		yOffset = buildMythicWinged(model, root, joints, true)
	elseif animalName == "Megalodon" then
		gait = "swim"
		yOffset = buildMegalodon(model, root, joints)
	elseif animalName == "Roblox Noob" then
		gait = "noob"
		yOffset = buildRobloxNoob(model, root, joints)
	elseif animalName == "Bug" then
		gait = "bug"
		yOffset = buildBug(model, root, joints)
	elseif animalName == "Ice Dragon" then
		gait = "elemental_dragon"
		yOffset = buildElementalDragon(model, root, joints, "ice")
	elseif animalName == "Lava Dragon" then
		gait = "elemental_dragon"
		yOffset = buildElementalDragon(model, root, joints, "lava")
	elseif animalName == "Magma Dragon" then
		gait = "elemental_dragon"
		yOffset = buildElementalDragon(model, root, joints, "magma")
	elseif animalName == "Shadow Dragon" then
		gait = "elemental_dragon"
		yOffset = buildElementalDragon(model, root, joints, "shadow")
	elseif animalName == "Ultra Elemental Dragon" then
		gait = "elemental_dragon"
		yOffset = buildElementalDragon(model, root, joints, "ultra")
	else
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
		for idx = 1, 7 do
			local seg = j["seg" .. tostring(idx)]
			if seg then
				seg.motor.C0 = seg.baseC0 * CFrame.Angles(0, math.sin(t * wRate + phase - idx * 0.72) * wAmp, 0)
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

	elseif rig.gait == "swim" then
		local swRate = isMoving and 9.5 or 3.6
		local swAmp = isMoving and 1.0 or 0.42
		local sw = math.sin(t * swRate + phase)
		local swLag = math.sin(t * swRate + phase - 0.85)
		if j.body then
			local bob = math.sin(t * (isMoving and 4.2 or 2.2) + phase) * 0.22
			j.body.motor.C0 = j.body.baseC0
				* CFrame.new(sw * 0.14 * swAmp, bob, 0)
				* CFrame.Angles(0, sw * math.rad(8) * swAmp, sw * math.rad(5) * swAmp)
		end
		if j.tail then
			j.tail.motor.C0 = j.tail.baseC0 * CFrame.Angles(0, -sw * math.rad(22) * swAmp, 0)
		end
		if j.tail2 then
			j.tail2.motor.C0 = j.tail2.baseC0 * CFrame.Angles(0, -swLag * math.rad(30) * swAmp, 0)
		end
		if j.wingL then
			j.wingL.motor.C0 = j.wingL.baseC0 * CFrame.Angles(0, 0, math.sin(t * swRate * 0.5 + phase) * math.rad(9))
		end
		if j.wingR then
			j.wingR.motor.C0 = j.wingR.baseC0 * CFrame.Angles(0, 0, -math.sin(t * swRate * 0.5 + phase) * math.rad(9))
		end
		if j.jaw then
			local chomp = math.max(0, math.sin(t * (isMoving and 5.2 or 2.2) + phase))
			j.jaw.motor.C0 = j.jaw.baseC0 * CFrame.Angles(-chomp * math.rad(isMoving and 26 or 12), 0, 0)
		end

	elseif rig.gait == "noob" then
		local runRate = isMoving and 15.0 or 3.0
		local runS = math.sin(t * runRate + phase)
		local swing = isMoving and math.rad(50) or math.rad(6)
		if j.body then
			local bob = isMoving and (math.abs(runS) * 0.2) or (math.sin(t * 2.8 + phase) * 0.04)
			local lean = isMoving and math.rad(-10) or 0
			j.body.motor.C0 = j.body.baseC0 * CFrame.new(0, bob, 0) * CFrame.Angles(lean, 0, 0)
		end
		-- Classic opposite arm & leg running pump
		if j.legBL then j.legBL.motor.C0 = j.legBL.baseC0 * CFrame.Angles(runS * swing, 0, 0) end
		if j.legBR then j.legBR.motor.C0 = j.legBR.baseC0 * CFrame.Angles(-runS * swing, 0, 0) end
		if j.legFL then j.legFL.motor.C0 = j.legFL.baseC0 * CFrame.Angles(-runS * swing * 0.9, 0, 0) end
		if j.legFR then j.legFR.motor.C0 = j.legFR.baseC0 * CFrame.Angles(runS * swing * 0.9, 0, 0) end
		if j.head then
			j.head.motor.C0 = j.head.baseC0 * CFrame.Angles(math.sin(t * (isMoving and 15 or 2.5) + phase) * math.rad(isMoving and 6 or 3), 0, 0)
		end

	elseif rig.gait == "bug" then
		local scRate = isMoving and 20.0 or 4.0
		local scAmp = isMoving and math.rad(28) or math.rad(5)
		if j.body then
			j.body.motor.C0 = j.body.baseC0 * CFrame.new(0, math.abs(math.sin(t * scRate + phase)) * (isMoving and 0.14 or 0.03), 0)
		end
		-- 6-leg alternating tripod insect scuttle
		for idx = 1, 3 do
			local dir = (idx % 2 == 0) and 1 or -1
			local a = math.sin(t * scRate + phase) * scAmp * dir
			local l = j["bugL" .. tostring(idx)]
			local r = j["bugR" .. tostring(idx)]
			if l then l.motor.C0 = l.baseC0 * CFrame.Angles(0, a, math.abs(a) * 0.35) end
			if r then r.motor.C0 = r.baseC0 * CFrame.Angles(0, a, -math.abs(a) * 0.35) end
		end
		-- Rapid buzzing underwings while running + gentle flutter when idle
		local buzz = math.sin(t * (isMoving and 34 or 6) + phase) * math.rad(isMoving and 28 or 5)
		if j.wingL then j.wingL.motor.C0 = j.wingL.baseC0 * CFrame.Angles(0, 0, -buzz) end
		if j.wingR then j.wingR.motor.C0 = j.wingR.baseC0 * CFrame.Angles(0, 0, buzz) end
		-- Lively bobbing antennae
		local antSway = math.sin(t * 7.5 + phase) * math.rad(14)
		if j.stalkL then j.stalkL.motor.C0 = j.stalkL.baseC0 * CFrame.Angles(antSway, 0, 0) end
		if j.stalkR then j.stalkR.motor.C0 = j.stalkR.baseC0 * CFrame.Angles(-antSway, 0, 0) end

	elseif rig.gait == "elemental_dragon" then
		local flapRate = isMoving and 12.5 or 6.2
		local flapAmp = math.rad(isMoving and 46 or 28)
		local flap = math.sin(t * flapRate + phase) * flapAmp
		local flap2 = math.sin(t * flapRate + phase - 0.85) * (flapAmp * 0.82)
		if j.body then
			local hover = math.cos(t * flapRate + phase) * (isMoving and 0.34 or 0.24)
			local pitch = (isMoving and math.rad(-14) or math.rad(3)) + math.sin(t * flapRate + phase) * math.rad(5)
			local roll = math.sin(t * (isMoving and 4.4 or 2.2) + phase) * math.rad(isMoving and 7 or 3.5)
			j.body.motor.C0 = j.body.baseC0 * CFrame.new(0, hover, 0) * CFrame.Angles(pitch, 0, roll)
		end
		-- Primary elemental wing pair
		if j.wingL then j.wingL.motor.C0 = j.wingL.baseC0 * CFrame.Angles(0, 0, -flap) end
		if j.wingR then j.wingR.motor.C0 = j.wingR.baseC0 * CFrame.Angles(0, 0, flap) end
		-- Secondary lower wing pair (Ultra Elemental Dragon) with graceful phase lag
		if j.wingL2 then j.wingL2.motor.C0 = j.wingL2.baseC0 * CFrame.Angles(0, 0, -flap2) end
		if j.wingR2 then j.wingR2.motor.C0 = j.wingR2.baseC0 * CFrame.Angles(0, 0, flap2) end
		-- Proud head poise + periodic roaring/chomping jaw
		if j.head then
			j.head.motor.C0 = j.head.baseC0 * CFrame.Angles(
				math.sin(t * (isMoving and 8.0 or 3.2) + phase) * math.rad(isMoving and 7 or 4),
				math.sin(t * 2.4 + phase) * math.rad(6),
				0
			)
		end
		if j.jaw then
			local roar = math.max(0, math.sin(t * (isMoving and 4.8 or 2.1) + phase))
			j.jaw.motor.C0 = j.jaw.baseC0 * CFrame.Angles(-roar * math.rad(isMoving and 24 or 14), 0, 0)
		end
		-- Fluid sweeping dragon tail
		if j.tail then
			j.tail.motor.C0 = j.tail.baseC0 * CFrame.Angles(
				math.sin(t * flapRate + phase) * math.rad(10),
				math.sin(t * (isMoving and 7.5 or 3.6) + phase) * math.rad(18),
				0
			)
		end
		-- Continuous orbital crystal / shadow shard ring spin
		if j.elemRing then
			local spinRate = isMoving and 3.4 or 1.65
			local tilt = math.rad(10) * math.sin(t * 1.8 + phase)
			j.elemRing.motor.C0 = j.elemRing.baseC0 * CFrame.Angles(tilt, t * spinRate + phase, 0)
		end
		-- Aerodynamic tucked legs when flying fast, gently hovering when idle
		local legTuck = isMoving and math.rad(-36) or math.rad(-10)
		local legSway = math.sin(t * flapRate + phase) * math.rad(8)
		if j.legFL then j.legFL.motor.C0 = j.legFL.baseC0 * CFrame.Angles(legTuck + legSway, 0, 0) end
		if j.legFR then j.legFR.motor.C0 = j.legFR.baseC0 * CFrame.Angles(legTuck - legSway, 0, 0) end
		if j.legBL then j.legBL.motor.C0 = j.legBL.baseC0 * CFrame.Angles(legTuck - legSway, 0, 0) end
		if j.legBR then j.legBR.motor.C0 = j.legBR.baseC0 * CFrame.Angles(legTuck + legSway, 0, 0) end
	end
end

return AnimalModels
