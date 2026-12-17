--!strict
-- Obiectele 3D ale imbunatatirilor (UpgradesPlusConfig): vatra, fantana, clopotei, gnom, stup, unt
-- si piedestalul de muzeu. Ambianta (fum, stropi, scantei) sta in ParticleEmitter-e;
-- nicio lumina dinamica noua. Aceeasi regula anti z-fighting ca in CellarBuilder.
local CellarBuilder = require(script.Parent.CellarBuilder)

local P, V, ball, C = CellarBuilder.P, CellarBuilder.V, CellarBuilder.ball, CellarBuilder.Colors
local h = Color3.fromHex
local M = Enum.Material

local Props = {}

local TEX = "rbxasset://textures/particles/"
local GLOW = TEX .. "explosion01_implosion_main.dds"
local SMOKE = TEX .. "smoke_main.dds"
local SPARK = TEX .. "sparkles_main.dds"
local FIRE = TEX .. "fire_main.dds"

-- Locuri in pivnita (spatiu local, origine = centrul podelei)
Props.Spots = {
	Hearth = CFrame.new(12, 0, -34.6),
	MossFountain = CFrame.new(-12, 0, -34.6),
	CopperChimes = CFrame.new(12.8, 0, 35),
	LanternGuard = CFrame.lookAt(Vector3.new(8.3, 0, 33.6), Vector3.new(0, 0, 31)),
	BeeHive = CFrame.lookAt(Vector3.new(-9.6, 0, 34.6), Vector3.new(0, 0, 28)),
	ButterFloor = CFrame.new(0, 0, 32.6),
	Showcase = CFrame.new(0, 0, 12),
	Showcase2 = CFrame.new(0, 0, -12),
} :: { [string]: CFrame }
Props.BUTTER_RADIUS = 2.9

local function seq(...: { number }): NumberSequence
	local k = {}
	for _, p in { ... } do
		table.insert(k, NumberSequenceKeypoint.new(p[1], p[2], p[3] or 0))
	end
	return NumberSequence.new(k)
end

-- Emitator de ambianta. BaseRate = ritmul normal; clientul il creste in timpul evenimentului potrivit
local function emit(parent: Instance, name: string, props: { [string]: any }): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Name = name
	for k, v in props do
		(e :: any)[k] = v
	end
	e:SetAttribute("BaseRate", e.Rate)
	e.Parent = parent
	return e
end

local function hidden(parent: Instance, name: string, size: Vector3, cf: CFrame): Part
	local p = P(parent, name, size, cf, C.gold, M.SmoothPlastic)
	p.Transparency = 1
	p.CastShadow = false
	return p
end

------------------------------------------------------------------
-- Microclimat
------------------------------------------------------------------
local function hearth(m: Model, o: CFrame)
	V(m, "StoneBase", o, 0, 0.35, 4, h("6E635B"), M.Slate, true)
	V(m, "StoneStep", o, 0.35, 0.3, 3.2, h("83776C"), M.Slate, true)
	for i = 0, 2 do
		local a = i * math.pi * 2 / 3
		P(m, "Leg", Vector3.new(0.22, 1.5, 0.22), o * CFrame.Angles(0, a, 0) * CFrame.new(0, 1.35, 1.05) * CFrame.Angles(math.rad(-14), 0, 0), C.brassDark, M.Metal)
	end
	V(m, "BowlFoot", o, 1.75, 0.3, 1.5, h("8A4B2A"), M.Metal, true)
	V(m, "Bowl", o, 2.0, 0.75, 2.7, h("A05A32"), M.Metal, true)
	V(m, "Rim", o, 2.68, 0.16, 2.95, C.brass, M.Metal)
	V(m, "Ash", o, 2.7, 0.18, 2.5, C.soot, M.Slate)
	local bed = V(m, "EmberBed", o, 2.8, 0.14, 2.1, h("FF6A24"), M.CrackedLava)
	bed.CastShadow = false
	local rng = Random.new(11)
	for i = 1, 14 do
		local a, r = i * 2.4, 0.2 + (i % 4) * 0.25
		local s = rng:NextNumber(0.3, 0.5)
		local hot = i % 3 == 0
		local coal = P(m, "Coal", Vector3.new(s, s * 0.7, s * 0.9), o * CFrame.new(math.cos(a) * r, 2.98 + rng:NextNumber(0, 0.12), math.sin(a) * r) * CFrame.Angles(rng:NextNumber(0, 3), rng:NextNumber(0, 3), 0), if hot then h("FF8A3C") else h("2A1D18"), if hot then M.Neon else M.Slate)
		coal.CastShadow = false
	end
	local src = hidden(m, "Source", Vector3.new(1.7, 0.3, 1.7), o * CFrame.new(0, 3.1, 0))
	emit(src, "Glow", {
		Texture = GLOW,
		Color = ColorSequence.new(h("FF7A2E")),
		LightEmission = 1,
		LightInfluence = 0,
		Size = seq({ 0, 3.6 }, { 1, 3.9 }),
		Transparency = seq({ 0, 1 }, { 0.3, 0.8 }, { 0.7, 0.8 }, { 1, 1 }),
		Lifetime = NumberRange.new(3),
		Rate = 1.4,
		Speed = NumberRange.new(0),
		LockedToPart = true,
		ZOffset = 0.4,
	})
	emit(src, "Flames", {
		Texture = FIRE,
		Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, h("FFD27A")), ColorSequenceKeypoint.new(0.5, h("FF7A2E")), ColorSequenceKeypoint.new(1, h("8E2A12")) }),
		LightEmission = 0.8,
		LightInfluence = 0,
		Size = seq({ 0, 0.75 }, { 1, 0.1 }),
		Transparency = seq({ 0, 0.35 }, { 1, 1 }),
		Lifetime = NumberRange.new(0.5, 0.9),
		Rate = 16,
		Speed = NumberRange.new(0.7, 1.4),
		Shape = Enum.ParticleEmitterShape.Box,
	})
	-- fumul pleaca in culoarea jarului, apoi devine gri-cald
	emit(src, "Smoke", {
		Texture = SMOKE,
		Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, h("C8693A")), ColorSequenceKeypoint.new(0.18, h("7D6A5E")), ColorSequenceKeypoint.new(1, h("5E5650")) }),
		LightInfluence = 0.6,
		Size = seq({ 0, 0.7 }, { 1, 3.2 }),
		Transparency = seq({ 0, 1 }, { 0.15, 0.8 }, { 1, 1 }),
		Lifetime = NumberRange.new(4, 6),
		Rate = 2,
		Speed = NumberRange.new(0.9, 1.4),
		SpreadAngle = Vector2.new(8, 8),
		Rotation = NumberRange.new(0, 360),
		RotSpeed = NumberRange.new(-14, 14),
	})
	emit(src, "Sparks", {
		Texture = GLOW,
		Color = ColorSequence.new(h("FFD98A"), h("FF5A1E")),
		LightEmission = 1,
		LightInfluence = 0,
		Brightness = 3,
		Size = seq({ 0, 0.13, 0.05 }, { 1, 0 }),
		Transparency = NumberSequence.new(0),
		Lifetime = NumberRange.new(1.4, 2.8),
		Rate = 7,
		Speed = NumberRange.new(1.4, 3),
		SpreadAngle = Vector2.new(22, 22),
		Acceleration = Vector3.new(0.3, 0.7, 0.2),
		Drag = 0.5,
		Shape = Enum.ParticleEmitterShape.Box,
	})
end

local function fountain(m: Model, o: CFrame)
	local stone, stoneDark = h("A7AFA2"), h("868F84")
	local water = h("4C9F9B")
	V(m, "Base", o, 0, 0.4, 5, stoneDark, M.Slate, true)
	V(m, "Basin", o, 0.4, 1.1, 4.4, stone, M.Cobblestone, true)
	V(m, "BasinRim", o, 1.4, 0.22, 4.7, stoneDark, M.Slate, true)
	local low = V(m, "Water", o, 1.5, 0.16, 3.9, water, M.SmoothPlastic)
	V(m, "Column", o, 1.6, 1.7, 0.9, stone, M.Cobblestone, true)
	V(m, "Bowl", o, 3.2, 0.45, 2.3, stoneDark, M.Slate, true)
	V(m, "BowlRim", o, 3.6, 0.14, 2.5, stone, M.Slate)
	local high = V(m, "WaterTop", o, 3.66, 0.12, 2.1, water, M.SmoothPlastic)
	V(m, "Spout", o, 3.7, 0.7, 0.4, stone, M.Slate)
	for _, w in { low, high } do
		w.Transparency = 0.2
		w.Reflectance = 0.06
		w.CastShadow = false
	end
	-- muschi in ciorchini pe margini
	local rng = Random.new(3)
	for i = 1, 26 do
		local a = rng:NextNumber(0, math.pi * 2)
		local ring = i % 3
		local r, y = 2.25, 1.55
		if ring == 1 then
			r, y = 2.35, 0.4
		elseif ring == 2 then
			r, y = 1.15, 3.7
		end
		local s = rng:NextNumber(0.3, 0.75)
		ball(m, "Moss", Vector3.one * s, o * CFrame.new(math.cos(a) * r, y, math.sin(a) * r), h("5E8F42"):Lerp(h("9CC25C"), rng:NextNumber()), M.Grass)
	end
	for i = 1, 5 do
		local a = i * 1.25 + 0.4
		local f = o * CFrame.new(math.cos(a) * 2.45, 0.4, math.sin(a) * 2.45)
		V(m, "Stem", f, 0, 0.5, 0.14, C.cream, M.SmoothPlastic)
		V(m, "Cap", f, 0.46, 0.14, 0.5, h("C4573F"), M.SmoothPlastic)
		V(m, "CapTop", f, 0.58, 0.1, 0.3, h("D46A4E"), M.SmoothPlastic)
	end
	-- patru suvite de apa
	for i = 0, 3 do
		local lip = hidden(m, "Lip", Vector3.new(0.2, 0.2, 0.2), o * CFrame.Angles(0, i * math.pi / 2 + 0.5, 0) * CFrame.new(0, 3.72, -1.2))
		emit(lip, "Stream", {
			Texture = GLOW,
			Color = ColorSequence.new(h("DDF7F2"), h("8CCFCB")),
			LightEmission = 0.3,
			LightInfluence = 0.5,
			Size = seq({ 0, 0.22 }, { 1, 0.16 }),
			Squash = NumberSequence.new(1.4),
			Transparency = seq({ 0, 0.25 }, { 0.85, 0.4 }, { 1, 1 }),
			Orientation = Enum.ParticleOrientation.VelocityParallel,
			Rotation = NumberRange.new(-90),
			EmissionDirection = Enum.NormalId.Front,
			Lifetime = NumberRange.new(0.52),
			Rate = 26,
			Speed = NumberRange.new(1.1, 1.3),
			Acceleration = Vector3.new(0, -15, 0),
		})
	end
	local pool = hidden(m, "Source", Vector3.new(3.4, 0.2, 3.4), o * CFrame.new(0, 1.75, 0))
	emit(pool, "Splash", {
		Texture = GLOW,
		Color = ColorSequence.new(h("E8FBF7")),
		LightEmission = 0.3,
		LightInfluence = 0.5,
		Size = seq({ 0, 0.1 }, { 1, 0.04 }),
		Transparency = seq({ 0, 0.2 }, { 1, 1 }),
		Lifetime = NumberRange.new(0.35, 0.6),
		Rate = 18,
		Speed = NumberRange.new(1.8, 3),
		SpreadAngle = Vector2.new(28, 28),
		Acceleration = Vector3.new(0, -12, 0),
		Shape = Enum.ParticleEmitterShape.Box,
	})
	emit(pool, "Ripples", {
		Texture = TEX .. "explosion01_shockwave_main.dds",
		Color = ColorSequence.new(h("E8FBF7")),
		LightEmission = 0.2,
		LightInfluence = 0.6,
		Size = seq({ 0, 0.2 }, { 1, 1.5 }),
		Transparency = seq({ 0, 0.5 }, { 1, 1 }),
		Lifetime = NumberRange.new(1.2),
		Rate = 4,
		Speed = NumberRange.new(0.001),
		Orientation = Enum.ParticleOrientation.VelocityPerpendicular,
		Shape = Enum.ParticleEmitterShape.Box,
	})
	emit(pool, "Mist", {
		Texture = SMOKE,
		Color = ColorSequence.new(h("CFE6DC")),
		LightInfluence = 0.8,
		Size = seq({ 0, 1.2 }, { 1, 4 }),
		Transparency = seq({ 0, 1 }, { 0.3, 0.88 }, { 1, 1 }),
		Lifetime = NumberRange.new(4, 6),
		Rate = 2.5,
		Speed = NumberRange.new(0.2, 0.5),
		SpreadAngle = Vector2.new(70, 70),
		Rotation = NumberRange.new(0, 360),
		RotSpeed = NumberRange.new(-8, 8),
		Shape = Enum.ParticleEmitterShape.Box,
	})
end

local function chimes(m: Model, o: CFrame)
	local copper = h("C9794A")
	for _, sx in { -1, 1 } do
		local b = o * CFrame.new(sx * 1.9, 0, 0)
		V(m, "PostFoot", b, 0, 0.25, 1, C.walnutDark, M.Wood, true)
		V(m, "Post", b, 0.25, 6.6, 0.26, C.walnut, M.Wood, true)
		ball(m, "Finial", Vector3.one * 0.42, b * CFrame.new(0, 7, 0), copper, M.Metal)
	end
	P(m, "Bar", Vector3.new(4.4, 0.28, 0.28), o * CFrame.new(0, 6.45, 0), C.walnutDark, M.Wood)
	for i = 1, 7 do
		local at = o * CFrame.new(-1.35 + (i - 1) * 0.45, 0, 0)
		local len = 3.5 - (i - 1) * 0.34
		local tube = Instance.new("Model")
		tube.Name = "Chime"
		tube.PrimaryPart = hidden(tube, "Pivot", Vector3.one * 0.1, at * CFrame.new(0, 6.31, 0))
		V(tube, "Cord", at, 5.85, 0.46, 0.05, C.cream, M.Fabric)
		V(tube, "TubeCap", at, 5.75, 0.14, 0.34, C.brassDark, M.Metal)
		V(tube, "Tube", at, 5.78 - len, len, 0.27, copper:Lerp(h("E8A66E"), i / 9), M.Metal).Reflectance = 0.12
		tube:AddTag("Chime")
		tube.Parent = m
	end
	local src = hidden(m, "Source", Vector3.new(3.2, 2.6, 0.5), o * CFrame.new(0, 4.4, 0))
	emit(src, "Glints", {
		Texture = SPARK,
		Color = ColorSequence.new(h("FFE0A8"), h("FF9E5C")),
		LightEmission = 1,
		LightInfluence = 0,
		Brightness = 2,
		Size = seq({ 0, 0 }, { 0.4, 0.6, 0.2 }, { 1, 0 }),
		Lifetime = NumberRange.new(0.4, 0.7),
		Rate = 1.6,
		Speed = NumberRange.new(0),
		RotSpeed = NumberRange.new(-60, 60),
		ZOffset = 0.5,
		Shape = Enum.ParticleEmitterShape.Box,
	})
end

------------------------------------------------------------------
-- Paza si capcane
------------------------------------------------------------------
-- Gnomul: PrimaryPart la podea, fata spre -Z (clientul il face sa sara la hot)
local function gnome(m: Model, o: CFrame)
	m.PrimaryPart = hidden(m, "Pivot", Vector3.one * 0.1, o)
	local coat, hat, skin = h("3E5A44"), h("9C2F2A"), h("E8B894")
	for _, sx in { -1, 1 } do
		local shoulder, hand = (o * CFrame.new(sx * 0.62, 1.72, 0)).Position, (o * CFrame.new(sx * 0.95, 1.25, -0.35)).Position
		P(m, "Boot", Vector3.new(0.5, 0.35, 0.8), o * CFrame.new(sx * 0.33, 0.18, -0.1), h("3A2417"), M.Leather)
		ball(m, "Hand", Vector3.one * 0.34, CFrame.new(hand), skin, M.SmoothPlastic)
		P(m, "Sleeve", Vector3.new(0.36, 0.36, 0.8), CFrame.lookAt(shoulder, hand) * CFrame.new(0, 0, -0.25), coat, M.Fabric)
		ball(m, "Eye", Vector3.one * 0.13, o * CFrame.new(sx * 0.2, 2.42, -0.5), C.soot, M.SmoothPlastic)
		ball(m, "Brow", Vector3.one * 0.2, o * CFrame.new(sx * 0.21, 2.56, -0.46), C.cream, M.Fabric)
	end
	V(m, "Skirt", o, 0.3, 0.65, 1.6, coat, M.Fabric)
	V(m, "Belt", o, 0.92, 0.2, 1.5, h("3A2417"), M.Leather)
	P(m, "Buckle", Vector3.new(0.32, 0.26, 0.08), o * CFrame.new(0, 1.02, -0.76), C.brass, M.Metal)
	V(m, "Torso", o, 1.1, 0.85, 1.35, coat, M.Fabric)
	ball(m, "Head", Vector3.one * 1.1, o * CFrame.new(0, 2.35, 0), skin, M.SmoothPlastic)
	ball(m, "Nose", Vector3.one * 0.32, o * CFrame.new(0, 2.27, -0.58), h("DE9478"), M.SmoothPlastic)
	for i, spec in { { 0, 1.95, 0.85 }, { -0.28, 2.02, 0.6 }, { 0.28, 2.02, 0.6 }, { 0, 1.6, 0.65 }, { 0, 1.32, 0.42 } } do
		ball(m, "Beard" .. i, Vector3.one * spec[3], o * CFrame.new(spec[1], spec[2], -0.36), C.cream, M.Fabric)
	end
	local y, d = 2.62, 1.4
	V(m, "HatBrim", o, 2.55, 0.14, 1.6, h("7A221F"), M.Fabric)
	for i = 1, 8 do
		V(m, "Hat", o * CFrame.new(0, 0, (i * i) * 0.008), y, 0.26, d, hat, M.Fabric)
		y += 0.22
		d -= 0.165
	end
	ball(m, "HatBell", Vector3.one * 0.22, o * CFrame.new(0, y + 0.08, 0.52), C.brass, M.Metal)
	-- felinarul
	local l = o * CFrame.new(-0.95, 0, -0.55)
	V(m, "LanternRing", l, 1.05, 0.22, 0.1, C.brassDark, M.Metal)
	V(m, "LanternCap", l, 0.95, 0.12, 0.5, C.brass, M.Metal)
	local core = V(m, "LanternCore", l, 0.5, 0.46, 0.3, C.flame, M.Neon)
	core.CastShadow = false
	V(m, "LanternBase", l, 0.4, 0.12, 0.5, C.brass, M.Metal)
	emit(core, "Glow", {
		Texture = GLOW,
		Color = ColorSequence.new(h("FFB45E")),
		LightEmission = 1,
		LightInfluence = 0,
		Size = seq({ 0, 1.7 }, { 1, 1.8 }),
		Transparency = seq({ 0, 1 }, { 0.3, 0.75 }, { 0.7, 0.75 }, { 1, 1 }),
		Lifetime = NumberRange.new(3),
		Rate = 1.4,
		Speed = NumberRange.new(0),
		LockedToPart = true,
	})
	-- matura mica
	local b = o * CFrame.new(0.95, 0, -0.35)
	V(m, "BroomStick", b, 0.7, 2.5, 0.1, C.walnutLight, M.Wood)
	V(m, "BroomTie", b, 0.62, 0.16, 0.3, C.velvet, M.Fabric)
	for i = 1, 7 do
		local c, s = math.cos(i * 0.9), math.sin(i * 0.9)
		P(m, "Twig", Vector3.new(0.08, 0.68, 0.08), b * CFrame.new(c * 0.1, 0.35, s * 0.1) * CFrame.Angles(-s * 0.2, 0, c * 0.2), h("B08A4E"), M.Wood)
	end
end

local function hive(m: Model, o: CFrame)
	for i = 0, 2 do
		P(m, "Leg", Vector3.new(0.22, 2.2, 0.22), o * CFrame.Angles(0, i * math.pi * 2 / 3, 0) * CFrame.new(0, 1.05, 0.75) * CFrame.Angles(math.rad(-10), 0, 0), C.walnutDark, M.Wood)
	end
	V(m, "Stand", o, 2.1, 0.2, 2.6, C.walnut, M.Wood, true)
	local straw, strawDark = h("D9AE5F"), h("BE9148")
	local y = 2.28
	for i, d in { 1.95, 2.15, 2.2, 2.1, 1.85, 1.45, 0.9 } do
		V(m, "Coil", o, y, 0.36, d, if i % 2 == 0 then strawDark else straw, M.Fabric, i == 3)
		y += 0.3
	end
	V(m, "Knot", o, y, 0.28, 0.3, strawDark, M.Fabric)
	ball(m, "Door", Vector3.one * 0.55, o * CFrame.new(0, 2.72, -0.92), C.soot, M.SmoothPlastic)
	V(m, "HoneyDrip", o * CFrame.new(0.5, 0, -0.9), 2.35, 0.5, 0.16, h("F0A52A"), M.SmoothPlastic).Reflectance = 0.1
	V(m, "HoneyDrip", o * CFrame.new(0.72, 0, -0.74), 2.5, 0.4, 0.13, h("F0A52A"), M.SmoothPlastic).Reflectance = 0.1
	hidden(m, "Source", Vector3.one * 0.4, o * CFrame.new(0, 2.9, -1.2))
end

local function butter(m: Model, o: CFrame)
	-- baltoace turtite, fiecare mai sus cu 0.02
	for i, s in { { 0, 0, 4.6 }, { 1.6, 0.5, 2.8 }, { -1.7, -0.4, 3 }, { 0.6, -1.5, 2.4 }, { -0.8, 1.5, 2.3 }, { 2.5, -0.6, 1.1 }, { -2.6, 1, 1 } } do
		local p = V(m, "Puddle", o * CFrame.new(s[1], 0, s[2]), 0, 0.05 + i * 0.02, s[3], h("F6D873"):Lerp(h("FFE9A0"), i / 9), M.SmoothPlastic)
		p.Reflectance = 0.14
		p.CastShadow = false
	end
	P(m, "ButterStick", Vector3.new(0.9, 0.5, 0.5), o * CFrame.new(-1.5, 0.42, -0.5) * CFrame.Angles(0.1, 0.7, 0.06), h("FBE38A"), M.SmoothPlastic)
	local src = hidden(m, "Source", Vector3.new(4.6, 0.1, 3.4), o * CFrame.new(0, 0.25, 0))
	emit(src, "Glints", {
		Texture = SPARK,
		Color = ColorSequence.new(h("FFF6CF")),
		LightEmission = 0.9,
		LightInfluence = 0,
		Brightness = 2,
		Size = seq({ 0, 0 }, { 0.5, 0.5, 0.2 }, { 1, 0 }),
		Lifetime = NumberRange.new(0.5, 0.8),
		Rate = 3,
		Speed = NumberRange.new(0),
		Shape = Enum.ParticleEmitterShape.Box,
		ZOffset = 0.3,
	})
end

local BUILDERS: { [string]: (Model, CFrame) -> () } = {
	Hearth = hearth,
	MossFountain = fountain,
	CopperChimes = chimes,
	LanternGuard = gnome,
	BeeHive = hive,
	ButterFloor = butter,
}

function Props.has(id: string): boolean
	return BUILDERS[id] ~= nil
end

local function finish(m: Model, parent: Instance)
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.CanQuery = false
		end
	end
	m.Parent = parent
end

function Props.build(id: string, parent: Instance, origin: CFrame): Model
	local m = Instance.new("Model")
	m.Name = id
	BUILDERS[id](m, origin * Props.Spots[id])
	finish(m, parent)
	return m
end

------------------------------------------------------------------
-- Piedestalul de muzeu
------------------------------------------------------------------
local TOP = 3.1
Props.SHOWCASE_FIT = 1.5 -- produsul expus incape in cupola

function Props.buildShowcase(parent: Instance, origin: CFrame, name: string?): BasePart
	local m = Instance.new("Model")
	m.Name = name or "Showcase"
	local o = origin * Props.Spots[m.Name]
	local stone, stoneDark, gold = h("B9AFA0"), h("8D8376"), h("D9AE4E")
	V(m, "Step", o, 0, 0.45, 4.6, stoneDark, M.Slate, true)
	V(m, "StepTrim", o, 0.4, 0.12, 4.2, gold, M.Metal)
	V(m, "Foot", o, 0.45, 0.47, 3.7, stone, M.Marble, true)
	V(m, "Column", o, 0.9, 1.5, 2.5, stone, M.Marble, true)
	V(m, "BandLow", o, 0.9, 0.16, 2.75, gold, M.Metal)
	V(m, "BandHigh", o, 2.22, 0.16, 2.75, gold, M.Metal)
	for i = 0, 11 do
		local a = i * math.pi / 6
		V(m, "Flute", o * CFrame.new(math.cos(a) * 1.25, 0, math.sin(a) * 1.25), 1.05, 1.18, 0.2, gold, M.Metal)
	end
	V(m, "Cap", o, 2.36, 0.5, 3.3, stone, M.Marble, true)
	V(m, "CapTrim", o, 2.82, 0.16, 3.5, gold, M.Metal)
	V(m, "Velvet", o, 2.9, TOP - 2.9, 2.8, C.velvet, M.Fabric)
	-- nu Glass: materialul Glass ascunde particulele si sticla borcanelor din spatele lui
	local dome = ball(m, "Dome", Vector3.one * 3.1, o * CFrame.new(0, TOP + 0.35, 0), h("F4F1EA"), M.SmoothPlastic)
	dome.Transparency = 0.88
	dome.Reflectance = 0.12
	dome.CastShadow = false
	ball(m, "DomeKnob", Vector3.one * 0.26, o * CFrame.new(0, TOP + 1.98, 0), gold, M.Metal)
	local spot = hidden(m, "Spot", Vector3.one * 0.4, o * CFrame.new(0, TOP, 0))
	finish(m, parent)
	return spot
end

-- Raza de lumina si praful din jurul produsului expus
function Props.showcaseLight(parent: Instance, spot: CFrame): BasePart
	local src = hidden(parent, "LightSource", Vector3.new(2, 2.2, 2), spot * CFrame.new(0, 1, 0))
	src.CanQuery = false
	local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
	a0.Position = Vector3.new(0, 7.2, 0)
	a1.Position = Vector3.new(0, -1, 0)
	a0.Parent = src
	a1.Parent = src
	local beam = Instance.new("Beam")
	beam.Attachment0 = a0
	beam.Attachment1 = a1
	beam.FaceCamera = true
	beam.Width0 = 0.5
	beam.Width1 = 2.6
	beam.Segments = 12
	beam.Color = ColorSequence.new(h("FFE3A8"))
	beam.LightEmission = 1
	beam.LightInfluence = 0
	beam.Transparency = seq({ 0, 1 }, { 0.2, 0.9 }, { 0.7, 0.86 }, { 1, 1 })
	beam.Parent = src
	emit(src, "Dust", {
		Texture = GLOW,
		Color = ColorSequence.new(h("FFE7B0")),
		LightEmission = 1,
		LightInfluence = 0,
		Size = seq({ 0, 0 }, { 0.3, 0.08, 0.03 }, { 1, 0 }),
		Lifetime = NumberRange.new(2.5, 4),
		Rate = 7,
		Speed = NumberRange.new(0.1, 0.3),
		SpreadAngle = Vector2.new(180, 180),
		Acceleration = Vector3.new(0, -0.06, 0),
		Shape = Enum.ParticleEmitterShape.Box,
	})
	emit(src, "Glints", {
		Texture = SPARK,
		Color = ColorSequence.new(h("FFEFC2")),
		LightEmission = 1,
		LightInfluence = 0,
		Brightness = 2,
		Size = seq({ 0, 0 }, { 0.5, 0.55, 0.15 }, { 1, 0 }),
		Lifetime = NumberRange.new(0.5, 0.8),
		Rate = 1.2,
		Speed = NumberRange.new(0),
		Shape = Enum.ParticleEmitterShape.Box,
		ZOffset = 1,
	})
	return src
end

------------------------------------------------------------------
-- Decorul temelor exclusive (refacut doar cand se schimba tema)
------------------------------------------------------------------
local function ceiling(x: number): number
	return CellarBuilder.WALL_H + CellarBuilder.VAULT_B * math.sqrt(1 - (x / CellarBuilder.HALF_W) ^ 2)
end

-- Steaguri care atarna de nervurile boltii
local function royalManor(m: Model, o: CFrame)
	local gold, navy = h("E0B04A"), h("243463")
	for _, z in CellarBuilder.PILASTERS do
		for _, sx in { -1, 1 } do
			local x = sx * 7.2
			local top = ceiling(x) - 2
			local cf = o * CFrame.new(x, top, z)
			for _, dx in { -1.05, 1.05 } do
				V(m, "BannerCord", cf * CFrame.new(dx, 0, 0), 0, ceiling(x + dx) - top - 0.3, 0.05, gold, M.Fabric)
			end
			local rod = P(m, "BannerRod", Vector3.new(2.9, 0.14, 0.14), cf, gold, M.Metal)
			rod.Shape = Enum.PartType.Cylinder
			for _, dx in { -1.5, 1.5 } do
				ball(m, "BannerKnob", Vector3.one * 0.26, cf * CFrame.new(dx, 0, 0), gold, M.Metal)
			end
			P(m, "BannerTrim", Vector3.new(2.4, 3.3, 0.06), cf * CFrame.new(0, -1.65, 0), gold, M.Fabric)
			P(m, "BannerTip", Vector3.new(1.697, 1.697, 0.05), cf * CFrame.new(0, -3.3, 0) * CFrame.Angles(0, 0, math.rad(45)), gold, M.Fabric)
			P(m, "BannerCloth", Vector3.new(2.1, 3.2, 0.1), cf * CFrame.new(0, -1.6, 0), navy, M.Fabric)
			P(m, "BannerClothTip", Vector3.new(1.485, 1.485, 0.08), cf * CFrame.new(0, -3.2, 0) * CFrame.Angles(0, 0, math.rad(45)), navy, M.Fabric)
			-- blazon: romb auriu cu piatra rosie, pe ambele fete
			P(m, "Crest", Vector3.new(0.85, 0.85, 0.14), cf * CFrame.new(0, -1.9, 0) * CFrame.Angles(0, 0, math.rad(45)), gold, M.Metal)
			ball(m, "CrestGem", Vector3.new(0.42, 0.42, 0.26), cf * CFrame.new(0, -1.9, 0), h("A3202F"), M.SmoothPlastic)
		end
	end
	-- coroana deasupra tabloului de la semineu
	CellarBuilder.crown(m, o * CFrame.new(0, 12.2, -CellarBuilder.HALF_L + 0.95), 1.3)
end

-- Cer instelat, luna, felinare albastre, clopotei si licurici
local function nightGarden(m: Model, o: CFrame)
	local rng = Random.new(11)
	local brass, paper = h("6E86A0"), h("6FB4FF")
	for _ = 1, 90 do
		local x, z = rng:NextNumber(-13.5, 13.5), rng:NextNumber(-38, 38)
		local clear = math.abs(x) > 0.8
		for _, rib in CellarBuilder.PILASTERS do
			clear = clear and math.abs(z - rib) > 0.9
		end
		if clear then
			ball(m, "Star", Vector3.one * rng:NextNumber(0.1, 0.24), o * CFrame.new(x, ceiling(x) - 0.12, z), if rng:NextNumber() < 0.3 then h("FFE9B0") else h("D6E6FF"), M.Neon).CastShadow = false
		end
	end
	-- semiluna pe peretele din spate, deasupra semineului
	local back = -CellarBuilder.HALF_L
	local function disc(name: string, size: number, x: number, out: number, color: Color3, material: Enum.Material)
		local p = P(m, name, Vector3.new(0.08, size, size), o * CFrame.new(x, 13.7, back + out) * CFrame.Angles(0, math.rad(90), 0), color, material)
		p.Shape = Enum.PartType.Cylinder
		p.CastShadow = false
	end
	disc("Moon", 3, 0, 0.08, h("FFF2C4"), M.Neon)
	disc("MoonShade", 2.7, 0.75, 0.14, h("35506A"), M.Cobblestone)
	for _, z in { -23, 0, 23 } do
		for _, sx in { -1, 1 } do
			local x = sx * 7.5
			local cf = o * CFrame.new(x, 9.2, z)
			V(m, "LanternCord", cf, 1.55, ceiling(x) - 10.75, 0.06, brass, M.Metal)
			V(m, "LanternCap", cf, 1.35, 0.2, 0.8, brass, M.Metal)
			V(m, "LanternFoot", cf, -0.15, 0.2, 0.8, brass, M.Metal)
			local shade = ball(m, "LanternPaper", Vector3.new(1.5, 1.6, 1.5), cf * CFrame.new(0, 0.7, 0), paper, M.SmoothPlastic)
			shade.Transparency = 0.45
			shade.CastShadow = false
			local core = ball(m, "LanternCore", Vector3.one * 0.7, cf * CFrame.new(0, 0.7, 0), h("BFE0FF"), M.Neon)
			core.CastShadow = false
			local light = Instance.new("PointLight")
			light.Color = h("7FB9FF")
			light.Range = 16
			light.Brightness = 1
			light.Shadows = false
			light.Parent = core
		end
	end
	-- clopotei luminosi la baza pilastrilor
	for _, z in CellarBuilder.PILASTERS do
		for _, sx in { -1, 1 } do
			local bed = o * CFrame.new(sx * (CellarBuilder.HALF_W - 1.75), 0, z)
			ball(m, "Moss", Vector3.new(1.3, 0.5, 1.7), bed, h("4C7A4A"), M.Grass)
			for i = 1, 4 do
				local hgt = rng:NextNumber(0.7, 1.5)
				local stem = bed * CFrame.new(rng:NextNumber(-0.35, 0.35), 0.1, -0.75 + i * 0.3) * CFrame.Angles(rng:NextNumber(-0.18, 0.18), 0, rng:NextNumber(-0.18, 0.18))
				V(m, "Stem", stem, 0, hgt, 0.06, h("5E9457"), M.Grass)
				ball(m, "Bloom", Vector3.new(0.3, 0.34, 0.3), stem * CFrame.new(0, hgt + 0.05, 0), if i % 2 == 0 then h("8FC4FF") else h("C3A6FF"), M.Neon).CastShadow = false
			end
		end
	end
	local air = hidden(m, "Fireflies", Vector3.new(27, 8, 72), o * CFrame.new(0, 5.2, 0))
	air.CanQuery = false
	emit(air, "Fireflies", {
		Texture = GLOW,
		Color = ColorSequence.new(h("F2FF9A"), h("C8FF6E")),
		LightEmission = 1,
		LightInfluence = 0,
		Brightness = 3,
		Size = seq({ 0, 0.16 }, { 0.5, 0.26, 0.06 }, { 1, 0.14 }),
		Transparency = seq({ 0, 1 }, { 0.15, 0.1 }, { 0.35, 0.8 }, { 0.55, 0.05 }, { 0.75, 0.75 }, { 0.88, 0.1 }, { 1, 1 }),
		Lifetime = NumberRange.new(6, 10),
		Rate = 14,
		Speed = NumberRange.new(0.3, 0.8),
		SpreadAngle = Vector2.new(180, 180),
		Acceleration = Vector3.new(0, 0.03, 0),
		Shape = Enum.ParticleEmitterShape.Box,
	})
end

local THEMES: { [string]: (Model, CFrame) -> () } = { RoyalManor = royalManor, NightGarden = nightGarden }

function Props.themeProps(cellar: Model, origin: CFrame, themeId: string)
	local old = cellar:FindFirstChild("ThemeProps")
	if old and old:GetAttribute("Theme") == themeId then
		return
	elseif old then
		old:Destroy()
	end
	local build = THEMES[themeId]
	if build then
		local m = Instance.new("Model")
		m.Name = "ThemeProps"
		m:SetAttribute("Theme", themeId)
		build(m, origin)
		finish(m, cellar)
	end
end

return Props
