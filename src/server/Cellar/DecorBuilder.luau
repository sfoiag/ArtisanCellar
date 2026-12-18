--!strict
-- Obiectele de decor (DecorConfig), construite din piese pe locurile lor.
-- Pe fiecare loc: cf = punctul de la podea, fata obiectului spre -Z local; pe perete, Z = 0 e zidul.
-- Animatiile (glob, pendul, felinare) si "caderea" la asezare sunt pe client; luminile sunt fixe.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Types = require(Shared.Types)
local DecorConfig = require(Shared.Config.DecorConfig)
local CellarBuilder = require(script.Parent.CellarBuilder)
local DecorSpot = require(Shared.Modules.DecorSpot)

type PlayerData = Types.PlayerData
type Slot = DecorConfig.DecorSlot

local B = CellarBuilder
local P, V, ball, C = B.P, B.V, B.ball, B.Colors
local h = Color3.fromHex
local M = Enum.Material
local TEX = "rbxasset://textures/particles/"

local Decor = {}

local function seq(...: { number }): NumberSequence
	local keys = {}
	for _, k in { ... } do
		table.insert(keys, NumberSequenceKeypoint.new(k[1], k[2]))
	end
	return NumberSequence.new(keys)
end

local function emitter(parent: Instance, props: { [string]: any }): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	for k, v in props do
		(e :: any)[k] = v
	end
	e.Parent = parent
	return e
end

local function hidden(m: Instance, name: string, size: Vector3, cf: CFrame): Part
	local p = P(m, name, size, cf, C.soot, M.SmoothPlastic)
	p.Transparency = 1
	p.CastShadow = false
	return p
end

local function glow(p: Part)
	p.Material = M.Neon
	p.CastShadow = false
end

local function light(parent: Instance, color: Color3, range: number, brightness: number)
	local l = Instance.new("PointLight")
	l.Color = color
	l.Range = range
	l.Brightness = brightness
	l.Shadows = false
	l.Parent = parent
end

------------------------------------------------------------------
-- Covor Persan: rosu cu chenar auriu, pe o pernuta cat sa nu atinga alt covor
------------------------------------------------------------------
local function rug(m: Model, cf: CFrame)
	local lift = 0.13
	P(m, "RugPad", Vector3.new(6.9, lift, 5.5), cf * CFrame.new(0, lift / 2, 0), h("B98A3E"), M.Fabric)
	B.rug(m, cf * CFrame.new(0, lift, 0), 7, 5.6, h("8E1B22"), h("C9A45C"), 1)
	-- franjuri aurii pe laturile scurte
	for _, s in { -1, 1 } do
		for k = -6, 6 do
			P(m, "Tassel", Vector3.new(0.12, 0.05, 0.42), cf * CFrame.new(k * 0.5, lift + 0.025, s * 3.18), h("E7CB8A"), M.Fabric)
		end
	end
end

------------------------------------------------------------------
-- Glob de alama pe trepied (globul se roteste pe client: tag "Spin")
------------------------------------------------------------------
local LAND = { h("7C9A55"), h("A89A62"), h("6E8B4A"), h("B79C6A") }
local function globe(m: Model, cf: CFrame)
	local center = cf * CFrame.new(0, 3.55, 0)
	-- trepiedul
	for i = 0, 2 do
		local a = i * math.pi * 2 / 3
		P(m, "GlobeLeg", Vector3.new(0.22, 2.5, 0.22), cf * CFrame.Angles(0, a, 0) * CFrame.new(0, 1.15, 0.72) * CFrame.Angles(math.rad(-16), 0, 0), C.walnut, M.Wood, true)
		ball(m, "GlobeFoot", Vector3.one * 0.32, cf * CFrame.Angles(0, a, 0) * CFrame.new(0, 0.12, 1.06), C.brass, M.Metal)
	end
	V(m, "GlobeHub", cf, 2.25, 0.4, 0.6, C.walnutDark, M.Wood)
	V(m, "GlobeStem", cf, 2.6, 0.55, 0.2, C.brass, M.Metal)
	-- orizontul de alama (inel plat din segmente) pe patru brate
	local n, r = 16, 1.62
	for i = 0, n - 1 do
		local a = (i + 0.5) * math.pi * 2 / n
		P(m, "Horizon", Vector3.new(0.1, 0.12, 2 * r * math.tan(math.pi / n) + 0.04), center * CFrame.Angles(0, a, 0) * CFrame.new(r, 0, 0), C.brass, M.Metal)
	end
	for i = 0, 3 do
		P(m, "HorizonArm", Vector3.new(0.12, 3.5, 0.12), cf * CFrame.Angles(0, i * math.pi / 2 + math.pi / 4, 0) * CFrame.new(0, 2.05, 1.2) * CFrame.Angles(math.rad(-20), 0, 0), C.brassDark, M.Metal)
	end
	-- globul, inclinat ca Pamantul
	local spin = Instance.new("Model")
	spin.Name = "Globe"
	local tilt = center * CFrame.Angles(0, 0, math.rad(23))
	local axis = P(spin, "Axis", Vector3.new(0.08, 3.2, 0.08), tilt, C.brass, M.Metal)
	spin.PrimaryPart = axis
	ball(spin, "Ocean", Vector3.one * 2.6, tilt, h("2E5E7E"), M.SmoothPlastic)
	local rng = Random.new(7)
	for i = 1, 26 do
		local lat = rng:NextNumber(-1.05, 1.05)
		local lon = rng:NextNumber(0, math.pi * 2)
		local size = rng:NextNumber(0.7, 1.25)
		local dir = Vector3.new(math.cos(lat) * math.cos(lon), math.sin(lat), math.cos(lat) * math.sin(lon))
		local patch = ball(spin, "Land", Vector3.new(size, size * 0.22, size * rng:NextNumber(0.6, 1.1)), tilt * CFrame.lookAt(Vector3.zero, dir) * CFrame.new(0, 0, -(1.3 - size * 0.06)) * CFrame.Angles(math.pi / 2, 0, 0), LAND[i % #LAND + 1], M.SmoothPlastic)
		patch.CastShadow = false
	end
	-- meridianul (semicerc) ramane fix
	for i = 0, 11 do
		local a = (i + 0.5) / 12 * math.pi
		P(m, "Meridian", Vector3.new(0.44, 0.1, 0.12), tilt * CFrame.Angles(0, 0, a) * CFrame.new(0, 1.43, 0) * CFrame.Angles(0, 0, 0), C.gold, M.Metal)
	end
	spin.Parent = m
	CollectionService:AddTag(spin, "Spin")
end

------------------------------------------------------------------
-- Biblioteca de retete: carti, borcane si o lumanare
------------------------------------------------------------------
local function bookcase(m: Model, cf: CFrame)
	local W, D, H = 3.8, 1.2, 7.2
	local bc = cf * CFrame.new(0, 0, -D / 2 - 0.05)
	for _, s in { -1, 1 } do
		P(m, "CaseSide", Vector3.new(0.25, H, D), bc * CFrame.new(s * (W / 2 - 0.125), H / 2, 0), C.walnutDark, M.Wood, true)
		P(m, "CaseTrim", Vector3.new(0.08, H - 0.9, 0.06), bc * CFrame.new(s * (W / 2 - 0.125), H / 2, -D / 2 - 0.03), C.brass, M.Metal)
	end
	P(m, "CaseBack", Vector3.new(W - 0.5, H - 0.4, 0.1), bc * CFrame.new(0, H / 2, D / 2 - 0.05), C.walnut, M.Wood, true)
	P(m, "CasePlinth", Vector3.new(W - 0.5, 0.45, D - 0.1), bc * CFrame.new(0, 0.225, 0.05), C.walnutDark, M.Wood, true)
	P(m, "CaseCornice", Vector3.new(W + 0.35, 0.35, D + 0.25), bc * CFrame.new(0, H + 0.175, -0.1), C.walnut, M.Wood)
	P(m, "CaseCrown", Vector3.new(W - 0.3, 0.22, D - 0.1), bc * CFrame.new(0, H + 0.46, 0), C.walnutDark, M.Wood)
	local rng = Random.new(41)
	local jars = { h("C8333A"), h("6E8F3A"), h("E8A83A"), h("D86A3A") }
	for i, y in { 0.45, 2.15, 3.85, 5.55 } do
		P(m, "CaseShelf", Vector3.new(W - 0.5, 0.12, D - 0.15), bc * CFrame.new(0, y + 0.06, 0.03), C.walnut, M.Wood)
		local shelfTop = bc * CFrame.new(0, y + 0.12, 0.05)
		if i == 2 then
			-- borcane de dulceata si muraturi
			B.books(m, shelfTop * CFrame.new(-0.85, 0, 0), 1.6, rng)
			for k = 0, 2 do
				local jar = shelfTop * CFrame.new(0.45 + k * 0.48, 0, -0.05)
				V(m, "Jar", jar, 0, 0.62, 0.38, h("EAF2EE"), M.Glass).Transparency = 0.45
				V(m, "JarFill", jar, 0.04, 0.46, 0.3, jars[k + 1], M.SmoothPlastic)
				V(m, "JarLid", jar, 0.62, 0.1, 0.4, h("C8B9A0"), M.Fabric)
			end
		elseif i == 3 then
			B.books(m, shelfTop * CFrame.new(0.55, 0, 0), 2.1, rng)
			-- lumanarea cu sfesnic de alama, aprinsa
			local cs = shelfTop * CFrame.new(-1.05, 0, -0.1)
			V(m, "CandleDish", cs, 0, 0.08, 0.6, C.brass, M.Metal)
			V(m, "CandleStick", cs, 0.08, 0.3, 0.16, C.brass, M.Metal)
			V(m, "Candle", cs, 0.38, 0.55, 0.16, C.candle, M.SmoothPlastic)
			local flame = ball(m, "Flame", Vector3.new(0.12, 0.24, 0.12), cs * CFrame.new(0, 1.06, 0), C.flame, M.Neon)
			glow(flame)
			light(flame, C.light, 9, 0.6)
			emitter(flame, {
				Name = "Glow",
				Texture = TEX .. "sparkles_main.dds",
				Color = ColorSequence.new(h("FFD79A")),
				LightEmission = 1,
				Size = seq({ 0, 0.25 }, { 1, 0 }),
				Transparency = seq({ 0, 0.5 }, { 1, 1 }),
				Lifetime = NumberRange.new(0.6, 1),
				Rate = 3,
				Speed = NumberRange.new(0.3, 0.6),
				SpreadAngle = Vector2.new(20, 20),
			})
		else
			B.books(m, shelfTop, W - 0.7, rng)
		end
	end
	-- cartea de retete deschisa, sus pe cornisa
	local top = bc * CFrame.new(0.6, H + 0.57, -0.05)
	P(m, "OpenBookL", Vector3.new(0.6, 0.06, 0.8), top * CFrame.new(-0.3, 0.03, 0) * CFrame.Angles(0, 0, math.rad(5)), C.cream, M.SmoothPlastic)
	P(m, "OpenBookR", Vector3.new(0.6, 0.06, 0.8), top * CFrame.new(0.3, 0.03, 0) * CFrame.Angles(0, 0, math.rad(-5)), C.cream, M.SmoothPlastic)
	P(m, "OpenBookCover", Vector3.new(1.3, 0.04, 0.86), top * CFrame.new(0, -0.01, 0), C.leather, M.Leather)
end

------------------------------------------------------------------
-- Masa de gustare: platou cu branzeturi, pahare cu suc, doua taburete
------------------------------------------------------------------
local function tastingTable(m: Model, cf: CFrame)
	V(m, "TableFoot", cf, 0, 0.22, 1.8, C.walnutDark, M.Wood, true)
	V(m, "TablePost", cf, 0.22, 2.3, 0.42, C.walnut, M.Wood, true)
	V(m, "TableTop", cf, 2.52, 0.22, 3.4, C.walnut, M.Wood, true)
	V(m, "TableEdge", cf, 2.56, 0.14, 3.52, C.brass, M.Metal)
	V(m, "TableCloth", cf, 2.74, 0.04, 2.3, h("F1E6CE"), M.Fabric)
	local top = cf * CFrame.new(0, 2.78, 0)
	V(m, "CheeseBoard", top * CFrame.new(-0.2, 0, 0.1), 0, 0.12, 1.5, C.walnutLight, M.Wood)
	local board = top * CFrame.new(-0.2, 0.12, 0.1)
	V(m, "Wheel", board * CFrame.new(-0.25, 0, 0.15), 0, 0.42, 0.8, h("E5B84B"), M.SmoothPlastic)
	V(m, "WheelRind", board * CFrame.new(-0.25, 0, 0.15), 0.02, 0.38, 0.84, h("B5552E"), M.SmoothPlastic)
	local wedge = Instance.new("WedgePart")
	wedge.Name = "CheeseWedge"
	wedge.Size = Vector3.new(0.35, 0.32, 0.55)
	wedge.CFrame = board * CFrame.new(0.35, 0.16, -0.2) * CFrame.Angles(0, 0.9, 0)
	wedge.Color = h("F4D98B")
	wedge.Material = M.SmoothPlastic
	wedge.Anchored = true
	wedge.CanCollide = false
	wedge.Parent = m
	for k = 0, 4 do
		ball(m, "Grape", Vector3.one * 0.17, board * CFrame.new(0.15 + (k % 3) * 0.13, 0.08 + (k // 3) * 0.1, 0.35), h("6B2E5A"), M.SmoothPlastic)
	end
	-- pahare cu suc de mere, de visine si lapte
	for i, color in { h("E8A63A"), h("9E1B32"), h("F6F1E4") } do
		local a = math.rad(120 + i * 42)
		local g = top * CFrame.new(math.cos(a) * 1.1, 0, math.sin(a) * 1.1)
		V(m, "GlassFoot", g, 0, 0.04, 0.3, h("EAF2F2"), M.Glass).Transparency = 0.4
		V(m, "GlassStem", g, 0.04, 0.22, 0.06, h("EAF2F2"), M.Glass).Transparency = 0.4
		local cup = V(m, "Glass", g, 0.26, 0.42, 0.3, h("EAF2F2"), M.Glass)
		cup.Transparency = 0.6
		cup.CastShadow = false
		V(m, "Juice", g, 0.3, 0.24, 0.24, color, M.SmoothPlastic)
	end
	-- taburete de piele
	for _, s in { -1, 1 } do
		local st = cf * CFrame.new(s * 2.45, 0, 0)
		V(m, "StoolFoot", st, 0, 0.12, 0.95, C.brassDark, M.Metal, true)
		V(m, "StoolPost", st, 0.12, 1.45, 0.18, C.brass, M.Metal, true)
		V(m, "StoolSeat", st, 1.57, 0.34, 1.2, C.leather, M.Leather, true)
	end
end

------------------------------------------------------------------
-- Candelabru mic de alama (atarna de la tavan)
------------------------------------------------------------------
local function smallChandelier(m: Model, cf: CFrame, slot: Slot)
	local top = slot.top
	local ringY = math.min(top - 3, 9.2)
	V(m, "Rose", cf, top - 0.1, 0.4, 1, C.brass, M.Metal)
	V(m, "Chain", cf, ringY + 0.5, top - ringY - 0.5, 0.1, C.brassDark, M.Metal)
	V(m, "Stem", cf, ringY - 0.45, 0.95, 0.28, C.brass, M.Metal)
	ball(m, "Finial", Vector3.one * 0.4, cf * CFrame.new(0, ringY - 0.55, 0), C.gold, M.Metal)
	local arms, r = 6, 1.15
	for i = 0, arms - 1 do
		local a = i * math.pi * 2 / arms
		local x, z = math.cos(a) * r, math.sin(a) * r
		local arm = P(m, "Arm", Vector3.new(r, 0.08, 0.08), cf * CFrame.new(x / 2, ringY, z / 2) * CFrame.Angles(0, -a, 0), C.brass, M.Metal)
		arm.Shape = Enum.PartType.Cylinder
		local tip = cf * CFrame.new(x, ringY, z)
		ball(m, "Cup", Vector3.new(0.26, 0.12, 0.26), tip, C.brass, M.Metal)
		V(m, "Candle", tip, 0.04, 0.5, 0.13, C.candle, M.SmoothPlastic)
		glow(ball(m, "Flame", Vector3.new(0.1, 0.2, 0.1), tip * CFrame.new(0, 0.65, 0), C.flame, M.Neon))
		local drop = ball(m, "Crystal", Vector3.new(0.1, 0.2, 0.1), cf * CFrame.new(math.cos(a + 0.5) * r * 0.7, ringY - 0.3, math.sin(a + 0.5) * r * 0.7), h("F4F1EA"), M.Glass)
		drop.Transparency = 0.3
		drop.Reflectance = 0.3
		drop.CastShadow = false
	end
	light(hidden(m, "LightCore", Vector3.one * 0.2, cf * CFrame.new(0, ringY + 0.6, 0)), C.light, 20, 0.85)
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") and d.Name ~= "Flame" then
			d.CastShadow = false
		end
	end
end

------------------------------------------------------------------
-- Iedera luminoasa: jardiniera, tulpini care urca, frunze si flori care lumineaza slab
------------------------------------------------------------------
local function ivy(m: Model, cf: CFrame)
	local w = cf * CFrame.new(0, 0, -0.05)
	P(m, "Planter", Vector3.new(4, 0.9, 0.9), w * CFrame.new(0, 0.45, -0.45), C.walnutLight, M.WoodPlanks, true)
	P(m, "PlanterRim", Vector3.new(4.15, 0.14, 1), w * CFrame.new(0, 0.95, -0.45), C.brassDark, M.Metal)
	P(m, "Soil", Vector3.new(3.8, 0.1, 0.7), w * CFrame.new(0, 0.93, -0.45), h("3A2A1E"), M.Ground)
	local rng = Random.new(12)
	local leaves = { h("4F7A3A"), h("5F8F45"), h("3F6630"), h("77A558") }
	local blooms = {}
	for vine = 0, 4 do
		local x = -1.6 + vine * 0.8
		local y = 0.95
		local height = rng:NextNumber(5.2, 7.2)
		while y < height do
			local dx, dy = rng:NextNumber(-0.35, 0.35), rng:NextNumber(0.5, 0.75)
			local a, b = Vector3.new(x, y, -0.12), Vector3.new(math.clamp(x + dx, -1.9, 1.9), y + dy, -0.12)
			local stem = P(m, "Vine", Vector3.new(0.07, (b - a).Magnitude + 0.04, 0.07), w * CFrame.lookAt((a + b) / 2, b) * CFrame.Angles(math.pi / 2, 0, 0), h("4A5A2A"), M.Wood)
			stem.CastShadow = false
			for _, s in { -1, 1 } do
				local leaf = P(m, "Leaf", Vector3.new(0.38, 0.05, 0.3), w * CFrame.new(b.X + s * 0.16, b.Y - 0.1, -0.2) * CFrame.Angles(math.rad(70), rng:NextNumber(-0.5, 0.5), s * rng:NextNumber(0.3, 0.8)), leaves[rng:NextInteger(1, #leaves)], M.SmoothPlastic)
				leaf.CastShadow = false
			end
			if rng:NextNumber() < 0.32 then
				table.insert(blooms, w * CFrame.new(b.X + rng:NextNumber(-0.2, 0.2), b.Y, -0.28))
			end
			x, y = b.X, b.Y
		end
	end
	-- flori care lumineaza discret (Neon slab) si licurici
	for i, at in blooms do
		local bloom = ball(m, "Bloom", Vector3.one * 0.2, at, if i % 2 == 0 then h("BFF3E6") else h("FFE9A6"), M.Neon)
		bloom.Transparency = 0.25
		bloom.CastShadow = false
	end
	local src = hidden(m, "IvyGlow", Vector3.new(3.6, 5.5, 0.4), w * CFrame.new(0, 3.9, -0.4))
	light(src, h("BFF3D6"), 9, 0.55)
	emitter(src, {
		Name = "Fireflies",
		Texture = TEX .. "sparkles_main.dds",
		Color = ColorSequence.new(h("D9FFB0"), h("FFF0A0")),
		LightEmission = 1,
		LightInfluence = 0,
		Size = seq({ 0, 0 }, { 0.2, 0.22 }, { 0.8, 0.18 }, { 1, 0 }),
		Transparency = seq({ 0, 1 }, { 0.2, 0.15 }, { 0.8, 0.3 }, { 1, 1 }),
		Lifetime = NumberRange.new(2.5, 4),
		Rate = 4,
		Speed = NumberRange.new(0.15, 0.4),
		SpreadAngle = Vector2.new(180, 180),
		Acceleration = Vector3.new(0, 0.15, 0),
		Shape = Enum.ParticleEmitterShape.Box,
	})
end

------------------------------------------------------------------
-- Felinare de hartie plutitoare (fiecare e un model "FloatLantern", leganat pe client)
------------------------------------------------------------------
local PAPER = { h("E9823A"), h("D9553A"), h("EFA040"), h("E46E3E"), h("F0B050"), h("D8613C") }
local function lanterns(m: Model, cf: CFrame, slot: Slot)
	local high = math.min(slot.top - 2, 12)
	local spots = { { 0, 0 }, { 2.2, 1.1 }, { -2, 1.5 }, { 1.5, -2.3 }, { -1.7, -1.9 }, { 3.1, -0.5 }, { -3.1, -0.2 } }
	for i, s in spots do
		local lm = Instance.new("Model")
		lm.Name = "Lantern"
		local size = if i == 1 then 1.2 else 0.85 + (i % 3) * 0.1
		local at = cf * CFrame.new(s[1], high - (i % 3) * 1.3 - (if i == 1 then 0.4 else 0.9), s[2]) * CFrame.Angles(0, i * 0.7, 0)
		local pivot = hidden(lm, "Pivot", Vector3.one * 0.1, at)
		lm.PrimaryPart = pivot
		local body = ball(lm, "Paper", Vector3.new(size, size * 1.35, size), at, PAPER[(i - 1) % #PAPER + 1], M.Fabric)
		body.Transparency = 0.2
		body.CastShadow = false
		local core = ball(lm, "Core", Vector3.new(size * 0.5, size * 0.75, size * 0.5), at, h("FF9A3C"), M.Neon)
		glow(core)
		core.Transparency = 0.35
		for _, k in { -1, 1 } do
			V(lm, "Cap", at, k * size * 0.64 - (if k < 0 then 0.12 else 0), 0.12, size * 0.42, C.walnutDark, M.Wood)
		end
		-- brau de hartie mai inchisa la mijloc
		V(lm, "Tassel", at, -size * 0.7 - 0.55, 0.45, 0.08, h("F2C35A"), M.Fabric)
		for _, d in lm:GetDescendants() do
			if d:IsA("BasePart") then
				d.CanCollide = false
			end
		end
		lm.Parent = m
		CollectionService:AddTag(lm, "FloatLantern")
	end
	local src = hidden(m, "LanternGlow", Vector3.new(5.5, 2.5, 5.5), cf * CFrame.new(0, high - 1.2, 0))
	light(src, h("FFC98A"), 18, 0.9)
	emitter(src, {
		Name = "Motes",
		Texture = TEX .. "sparkles_main.dds",
		Color = ColorSequence.new(h("FFE2A8")),
		LightEmission = 1,
		Size = seq({ 0, 0 }, { 0.2, 0.18 }, { 1, 0 }),
		Transparency = seq({ 0, 1 }, { 0.2, 0.2 }, { 1, 1 }),
		Lifetime = NumberRange.new(3, 5),
		Rate = 5,
		Speed = NumberRange.new(0.1, 0.3),
		Acceleration = Vector3.new(0, -0.25, 0),
		SpreadAngle = Vector2.new(180, 180),
		Shape = Enum.ParticleEmitterShape.Box,
	})
end

------------------------------------------------------------------
-- Soba rotunda de fonta: foc la vedere, ibric cu aburi, burlan pana in tavan
------------------------------------------------------------------
local IRON, IRON_LIGHT = h("2B2724"), h("3E3833")
local function stove(m: Model, cf: CFrame, slot: Slot)
	V(m, "StovePlinth", cf, 0, 0.3, 3.7, h("8D8376"), M.Slate, true)
	V(m, "StovePlinthTrim", cf, 0.3, 0.06, 3.5, C.brassDark, M.Metal)
	for i = 0, 2 do
		local a = i * math.pi * 2 / 3 + math.pi / 6
		P(m, "StoveLeg", Vector3.new(0.28, 0.6, 0.28), cf * CFrame.Angles(0, a, 0) * CFrame.new(0, 0.66, 0.85), IRON, M.Metal)
	end
	V(m, "StoveBase", cf, 0.9, 0.3, 2.5, IRON_LIGHT, M.Metal, true)
	V(m, "StoveBody", cf, 1.2, 2.2, 2.2, IRON, M.Metal, true)
	for _, y in { 1.35, 2.3, 3.25 } do
		V(m, "StoveBand", cf, y, 0.14, 2.28, C.brass, M.Metal)
	end
	V(m, "StoveTop", cf, 3.4, 0.22, 2.6, IRON_LIGHT, M.Metal, true)
	V(m, "StoveDome", cf, 3.62, 0.3, 1.7, IRON, M.Metal)
	-- usita cu geam: focul se vede prin ea (fata spre -Z)
	local door = cf * CFrame.new(0, 2.15, -1.1)
	P(m, "DoorFrame", Vector3.new(1.3, 1.25, 0.14), door, C.brass, M.Metal)
	local pane = P(m, "DoorGlass", Vector3.new(1.05, 1, 0.06), door * CFrame.new(0, 0, -0.06), h("FFB060"), M.Glass)
	pane.Transparency = 0.55
	pane.CastShadow = false
	ball(m, "DoorKnob", Vector3.one * 0.18, door * CFrame.new(0.5, 0, -0.14), C.gold, M.Metal)
	local fire = P(m, "FireGlow", Vector3.new(0.9, 0.8, 0.08), door * CFrame.new(0, -0.05, 0.02), h("FF8A2E"), M.Neon)
	fire.CastShadow = false
	glow(P(m, "Embers", Vector3.new(0.85, 0.12, 0.08), door * CFrame.new(0, -0.42, 0.01), h("FF4E1A"), M.Neon))
	local flames = hidden(m, "Fire", Vector3.new(0.8, 0.3, 0.1), door * CFrame.new(0, -0.3, -0.12))
	emitter(flames, {
		Name = "Flames",
		Texture = TEX .. "fire_main.dds",
		Color = ColorSequence.new(h("FFD37A"), h("FF6A22")),
		LightEmission = 0.9,
		Size = seq({ 0, 0.35 }, { 0.5, 0.3 }, { 1, 0 }),
		Transparency = seq({ 0, 0.3 }, { 1, 1 }),
		Lifetime = NumberRange.new(0.35, 0.6),
		Rate = 18,
		Speed = NumberRange.new(0.6, 1),
		SpreadAngle = Vector2.new(8, 8),
		EmissionDirection = Enum.NormalId.Top,
		Shape = Enum.ParticleEmitterShape.Box,
	})
	light(fire, h("FF9E52"), 14, 1.1)
	-- ibricul de cupru: aburul e "fumul" care se ridica incet
	local kettle = cf * CFrame.new(0.55, 3.92, 0.35)
	ball(m, "Kettle", Vector3.new(0.95, 0.72, 0.95), kettle * CFrame.new(0, 0.32, 0), h("B5653A"), M.Metal)
	V(m, "KettleLid", kettle, 0.62, 0.12, 0.42, h("9A5230"), M.Metal)
	ball(m, "KettleKnob", Vector3.one * 0.16, kettle * CFrame.new(0, 0.8, 0), C.walnutDark, M.Wood)
	local spout = P(m, "KettleSpout", Vector3.new(0.55, 0.12, 0.12), kettle * CFrame.new(-0.58, 0.48, 0) * CFrame.Angles(0, 0, math.rad(-40)), h("B5653A"), M.Metal)
	spout.Shape = Enum.PartType.Cylinder
	local arc = P(m, "KettleHandle", Vector3.new(0.08, 0.08, 0.7), kettle * CFrame.new(0, 0.95, 0), C.walnutDark, M.Wood)
	arc.CastShadow = false
	local steam = hidden(m, "Steam", Vector3.one * 0.15, kettle * CFrame.new(-0.82, 0.7, 0))
	emitter(steam, {
		Name = "Smoke",
		Texture = TEX .. "smoke_main.dds",
		Color = ColorSequence.new(h("F4EEE6")),
		LightInfluence = 0.7,
		Size = seq({ 0, 0.25 }, { 1, 1.6 }),
		Transparency = seq({ 0, 1 }, { 0.15, 0.6 }, { 1, 1 }),
		Lifetime = NumberRange.new(2.2, 3.2),
		Rate = 4,
		Speed = NumberRange.new(0.6, 1),
		RotSpeed = NumberRange.new(-30, 30),
		Rotation = NumberRange.new(0, 360),
		Acceleration = Vector3.new(0.15, 0.25, 0),
		SpreadAngle = Vector2.new(12, 12),
		EmissionDirection = Enum.NormalId.Top,
	})
	-- burlanul, cu cot de alama, pana in tavan
	local pipeTop = slot.top + 0.3
	V(m, "PipeCollar", cf * CFrame.new(-0.35, 0, -0.1), 3.84, 0.2, 0.75, C.brass, M.Metal)
	V(m, "Pipe", cf * CFrame.new(-0.35, 0, -0.1), 3.84, pipeTop - 3.84, 0.55, IRON, M.Metal)
	for y = 6, pipeTop - 1.5, 3 do
		V(m, "PipeBand", cf * CFrame.new(-0.35, 0, -0.1), y, 0.12, 0.62, C.brassDark, M.Metal)
	end
	V(m, "PipeRose", cf * CFrame.new(-0.35, 0, -0.1), pipeTop - 0.55, 0.25, 1.2, C.brass, M.Metal)
	-- cos cu lemne langa soba
	local basket = cf * CFrame.new(1.75, 0, -0.6)
	V(m, "Basket", basket, 0.3, 0.6, 0.95, h("8A6A3A"), M.Fabric)
	for k = 0, 2 do
		local log = P(m, "Log", Vector3.new(1.05, 0.26, 0.26), basket * CFrame.new(0, 0.92 + (k // 2) * 0.22, -0.18 + (k % 2) * 0.32) * CFrame.Angles(0, 0.4 + k * 0.3, 0), h("6A4A32"), M.Wood)
		log.Shape = Enum.PartType.Cylinder
	end
end

------------------------------------------------------------------
-- Ceasul cu pendul e acelasi din holul de la intrare (pendulul: tag "Pendulum")
------------------------------------------------------------------
local function clock(m: Model, cf: CFrame)
	B.grandfatherClock(m, cf * CFrame.new(0, 0, -0.68))
end

local BUILD: { [string]: (Model, CFrame, Slot) -> () } = {
	PersianRug = function(m, cf)
		rug(m, cf)
	end,
	VintageGlobe = function(m, cf)
		globe(m, cf)
	end,
	RecipeBookshelf = function(m, cf)
		bookcase(m, cf)
	end,
	TastingTable = function(m, cf)
		tastingTable(m, cf)
	end,
	Chandelier = smallChandelier,
	GlowingIvy = function(m, cf)
		ivy(m, cf)
	end,
	GrandfatherClock = function(m, cf)
		clock(m, cf)
	end,
	FloatingLanterns = lanterns,
	Fireplace = stove,
}

function Decor.has(id: string): boolean
	return BUILD[id] ~= nil
end

-- Construieste un obiect; slot poate lipsi (previzualizare): atunci tavanul e la 10
function Decor.buildOne(id: string, parent: Instance, cf: CFrame, slot: Slot?): Model
	local m = Instance.new("Model")
	m.Name = id
	local s: Slot = slot or { id = "", fel = "", cf = CFrame.new(), top = 10, zona = "" }
	BUILD[id](m, cf, s)
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.CanQuery = false
			d.CanTouch = false
		end
	end
	local root = hidden(m, "Root", Vector3.one * 0.2, cf)
	m.PrimaryPart = root
	m.Parent = parent
	return m
end

-- Cutia invizibila pe care se da clic ca sa muti obiectul (si de care se lovesc celelalte asezari)
local function hitbox(m: Model, id: string, cf: CFrame, fel: string, top: number)
	local bcf, size = DecorSpot.box(id, top, false)
	if not bcf or not size then
		return
	end
	local box = hidden(m, "DecorHitbox", size, cf * bcf)
	box.CanQuery = true
	box:SetAttribute("Fel", fel)
end

-- Decorul asezat in pivnita: construieste doar ce s-a schimbat
function Decor.build(cellar: Model, o: CFrame, data: PlayerData, fresh: string?)
	local folder: Instance = cellar:FindFirstChild("PlacedDecor") or Instance.new("Folder")
	folder.Name = "PlacedDecor"
	folder.Parent = cellar
	local floors = data.unlockedFloors :: any
	local want: { [string]: Types.DecorPlacement } = {}
	for _, p in data.placedDecor do
		local def = DecorConfig.ById[p.id]
		if not def or not table.find(data.ownedDecor, p.id) then
			continue
		end
		if p.at then
			local camp = DecorSpot.level(p.at[2])
			if camp and (camp == "main" or floors[camp]) then
				want[p.slot] = p
			end
		else
			local slot = DecorConfig.SlotsById[p.slot]
			if slot and def.fel == slot.fel and (not slot.camp or floors[slot.camp]) then
				want[p.slot] = p
			end
		end
	end
	for _, m in folder:GetChildren() do
		local p = want[m.Name]
		if not p or p.id ~= m:GetAttribute("Id") then
			m:Destroy()
		end
	end
	for key, p in want do
		if folder:FindFirstChild(key) then
			continue
		end
		local def = DecorConfig.ById[p.id]
		local cf: CFrame
		local slot: Slot
		local at = p.at
		if at then
			cf = o * CFrame.new(at[1], at[2], at[3]) * CFrame.Angles(0, math.rad(at[4]), 0)
			slot = { id = key, fel = def.fel, cf = CFrame.new(), top = at[5] or 10, zona = "" }
		else
			slot = DecorConfig.SlotsById[key]
			cf = o * slot.cf
		end
		local m = Decor.buildOne(p.id, folder, cf, slot)
		m.Name = key
		m:SetAttribute("Id", p.id)
		m:SetAttribute("Fel", def.fel)
		m:SetAttribute("Owner", cellar:GetAttribute("Owner"))
		hitbox(m, p.id, cf, def.fel, slot.top)
		if key == fresh then
			m:SetAttribute("PlacedAt", Workspace:GetServerTimeNow()) -- clientul il face sa cada elastic
		end
		CollectionService:AddTag(m, "DecorItem")
	end
end

return Decor
