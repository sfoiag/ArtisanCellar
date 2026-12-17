--!strict
-- Satul de deasupra pivnitelor: pajiste, piateta de piatra cu Caravana, felinare, copaci
-- si dealuri inierbate in care sunt sapate pivnitele (8 in jurul pietei, restul in spate).
-- Luminile sunt fixe; se leagana doar corpul felinarelor, fara lumina pe el.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ProductBuilder = require(Shared.Modules.ProductBuilder)
local CellarSpace = require(Shared.Modules.CellarSpace)
local CellarBuilder = require(script.Parent.CellarBuilder)
local AtmosphereService = require(script.Parent.Parent.Services.AtmosphereService)

local P, V, ball = CellarBuilder.P, CellarBuilder.V, CellarBuilder.ball
local C = CellarBuilder.Colors
local h = Color3.fromHex

local Village = {}

export type Plot = { origin: CFrame, model: Model, boards: Model, plugs: { [string]: BasePart }, lawn: BasePart? }
local lawns: { [number]: BasePart } = {}

Village.MAIN_PLOTS = 8
local INNER_R = 108 -- distanta de la centru la mijlocul pivnitei
local OUTER_R = 222
local PLAZA_R = 24
local HILL_A, HILL_B = 23, 20 -- semiaxele dealului (latime, inaltime)
local FRONT = CellarBuilder.HALF_L + 2 -- z-ul fatadei
local BACK_X, BACK_HALF, BACK_TOP = CellarSpace.STAIR_DOOR.upperGallery, 2.2, 7.4 -- golurile scarilor din spate

local GRASS = { h("6E9B4B"), h("79A653"), h("648F45") }
local STONE = { h("9C9486"), h("A89F8F"), h("8E8779") }
local PETALS = { h("F5D36B"), h("F2F0E6"), h("E58FA6"), h("B79BE0") }

-- elipsoid adevarat (Part.Shape = Ball ar ramane sfera)
local function blob(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material): Part
	local p = P(parent, name, size, cf, color, material, false)
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = p
	return p
end

function Village.plotCFrame(index: number): CFrame
	local angle, r
	if index <= Village.MAIN_PLOTS then
		angle, r = math.rad((index - 1) * 45), INNER_R
	else
		angle, r = math.rad((index - Village.MAIN_PLOTS - 1) * 22.5 + 11.25), OUTER_R
	end
	local pos = Vector3.new(math.sin(angle) * r, 0, math.cos(angle) * r)
	return CFrame.lookAt(pos, pos * 2) -- usa (+Z) spre piata
end

local function arc(n: number, fn: (x: number, y: number, len: number, phi: number, nx: number, ny: number, i: number) -> ())
	for i = 0, n - 1 do
		local t0, t1 = math.pi * i / n, math.pi * (i + 1) / n
		local x0, y0 = math.cos(t0) * HILL_A, math.sin(t0) * HILL_B
		local x1, y1 = math.cos(t1) * HILL_A, math.sin(t1) * HILL_B
		local dx, dy = x1 - x0, y1 - y0
		local len = math.sqrt(dx * dx + dy * dy)
		fn((x0 + x1) / 2, (y0 + y1) / 2, len, math.atan2(dy, dx), dy / len, -dx / len, i + 1)
	end
end

local function halfWidth(y: number): number
	return HILL_A * math.sqrt(math.max(0, 1 - (y / HILL_B) ^ 2))
end

------------------------------------------------------------------
-- Un deal cu fatada de piatra
------------------------------------------------------------------
function Village.buildPlot(parent: Instance, index: number): Plot
	local o = Village.plotCFrame(index)
	local rng = Random.new(index * 31)
	local m = Instance.new("Model")
	m.Name = "Hill" .. index

	arc(16, function(x, y, len, phi, nx, ny, i)
		P(m, "Grass", Vector3.new(len + 0.4, 1.5, 85.2), o * CFrame.new(x + nx * 0.75, y + ny * 0.75, 0.4) * CFrame.Angles(0, 0, phi), GRASS[i % #GRASS + 1], Enum.Material.Grass, true)
		P(m, "Rim", Vector3.new(len + 0.3, 2, 1.3), o * CFrame.new(x - nx * 0.6, y - ny * 0.6, FRONT) * CFrame.Angles(0, 0, phi), STONE[i % #STONE + 1], Enum.Material.Cobblestone, true)
	end)

	-- fatada (gol de usa 6.4 x 8.6) si spatele
	for i, row in { { 0, 3 }, { 3, 6 }, { 6, 9 } } do
		local hw = halfWidth((row[1] + row[2]) / 2)
		for _, sx in { -1, 1 } do
			P(m, "Facade", Vector3.new(hw - 3.2, 3, 1), o * CFrame.new(sx * (3.2 + (hw - 3.2) / 2), row[1] + 1.5, FRONT - 0.5), STONE[i], Enum.Material.Cobblestone, true)
		end
		-- spatele dealului, cu doua goluri pentru usile scarilor
		for _, span in { { -hw, -BACK_X - BACK_HALF }, { -BACK_X + BACK_HALF, BACK_X - BACK_HALF }, { BACK_X + BACK_HALF, hw } } do
			P(m, "BackFill", Vector3.new(span[2] - span[1], 3, 1), o * CFrame.new((span[1] + span[2]) / 2, row[1] + 1.5, -FRONT + 0.5), GRASS[i], Enum.Material.Grass, true)
		end
		local top = row[1] + 3
		if top > BACK_TOP then
			for _, sx in { -1, 1 } do
				P(m, "BackFill", Vector3.new(BACK_HALF * 2, top - BACK_TOP, 1), o * CFrame.new(sx * BACK_X, (top + BACK_TOP) / 2, -FRONT + 0.5), GRASS[i], Enum.Material.Grass, true)
			end
		end
	end
	-- dopurile de iarba stau in goluri cat timp etajul nu e cumparat
	local plugs: { [string]: BasePart } = {}
	for id, x in CellarSpace.STAIR_DOOR do
		plugs[id] = P(m, "BackPlug", Vector3.new(BACK_HALF * 2, BACK_TOP, 1), o * CFrame.new(x, BACK_TOP / 2, -FRONT + 0.5), GRASS[1], Enum.Material.Grass, true)
	end
	for i, y in { 9, 10.5, 12, 13.5, 15, 16.5, 18 } do
		local hw = halfWidth(y + 0.75)
		P(m, "Facade", Vector3.new(hw * 2, 1.5, 1), o * CFrame.new(0, y + 0.75, FRONT - 0.5), STONE[i % #STONE + 1], Enum.Material.Cobblestone, true)
		P(m, "BackFill", Vector3.new(hw * 2, 1.5, 1), o * CFrame.new(0, y + 0.75, -FRONT + 0.5), GRASS[i % #GRASS + 1], Enum.Material.Grass, true)
	end
	-- cadrul usii din stejar
	P(m, "DoorBeam", Vector3.new(8.2, 0.9, 1.6), o * CFrame.new(0, 9.05, FRONT - 0.4), C.walnutDark, Enum.Material.Wood, true)
	for _, sx in { -1, 1 } do
		P(m, "DoorPost", Vector3.new(0.6, 8.6, 0.5), o * CFrame.new(sx * 3.5, 4.3, FRONT + 0.1), C.walnutDark, Enum.Material.Wood, true)
		-- ferestre rotunde luminate cald
		local w = o * CFrame.new(sx * 11.5, 6.2, FRONT) * CFrame.Angles(0, math.rad(90), 0)
		local frame = P(m, "WindowFrame", Vector3.new(0.4, 4.4, 4.4), w, C.walnut, Enum.Material.Wood)
		frame.Shape = Enum.PartType.Cylinder
		local pane = P(m, "WindowPane", Vector3.new(0.5, 3.6, 3.6), w, h("F4B860"), Enum.Material.Neon)
		pane.Shape = Enum.PartType.Cylinder
		pane.CastShadow = false
		P(m, "WindowBar", Vector3.new(0.62, 3.6, 0.2), w, C.walnutDark, Enum.Material.Wood)
		P(m, "WindowBar", Vector3.new(0.66, 0.2, 3.6), w, C.walnutDark, Enum.Material.Wood)
		-- jardiniera cu flori
		P(m, "Planter", Vector3.new(4.2, 0.8, 1), o * CFrame.new(sx * 11.5, 3.4, FRONT + 0.5), C.walnutLight, Enum.Material.WoodPlanks)
		for k = -2, 2 do
			ball(m, "Flower", Vector3.one * 0.7, o * CFrame.new(sx * 11.5 + k * 0.8, 4.1 + (k % 2) * 0.15, FRONT + 0.5), PETALS[(k + index) % #PETALS + 1], Enum.Material.SmoothPlastic)
		end
		-- tufe la baza
		for _, x in { 6.8, 16.5, 19 } do
			local s = rng:NextNumber(1.8, 2.8)
			blob(m, "Bush", Vector3.new(s * 1.3, s, s), o * CFrame.new(sx * x, s * 0.35, FRONT + 1.2), GRASS[rng:NextInteger(1, 3)], Enum.Material.LeafyGrass)
		end
	end
	-- muschi pe piatra
	for _ = 1, 7 do
		local s = rng:NextNumber(1, 2.4)
		local x = rng:NextNumber(5, 17) * (if rng:NextNumber() < 0.5 then -1 else 1)
		blob(m, "Moss", Vector3.new(s, s * 0.7, 0.35), o * CFrame.new(x, rng:NextNumber(0.5, 9), FRONT), h("586F55"), Enum.Material.Grass)
	end
	-- flori pe deal
	for _ = 1, 16 do
		local t = rng:NextNumber(0.15, 0.85) * math.pi
		ball(m, "Flower", Vector3.one * rng:NextNumber(0.4, 0.7), o * CFrame.new(math.cos(t) * (HILL_A + 1.6), math.sin(t) * (HILL_B + 1.6), rng:NextNumber(-38, 40)), PETALS[rng:NextInteger(1, #PETALS)], Enum.Material.SmoothPlastic)
	end
	-- cos de fum deasupra semineului
	local chimney = o * CFrame.new(0, 0, -36)
	P(m, "Chimney", Vector3.new(2.6, 5, 2.6), chimney * CFrame.new(0, 23, 0), STONE[1], Enum.Material.Cobblestone)
	local cap = P(m, "ChimneyCap", Vector3.new(3.1, 0.5, 3.1), chimney * CFrame.new(0, 25.6, 0), STONE[3], Enum.Material.Slate)
	local smoke = Instance.new("ParticleEmitter")
	smoke.Name = "Smoke"
	smoke.Texture = "rbxasset://textures/particles/smoke_main.dds"
	smoke.Color = ColorSequence.new(h("F3EDE2"))
	smoke.Size = NumberSequence.new(1.2, 4)
	smoke.Transparency = NumberSequence.new(0.7, 1)
	smoke.Lifetime = NumberRange.new(4, 6)
	smoke.Rate = 2
	smoke.Speed = NumberRange.new(1.5, 2.5)
	smoke.Enabled = false
	smoke.Parent = cap

	-- scanduri peste intrare cat timp pivnita e libera
	local boards = Instance.new("Model")
	boards.Name = "Boards"
	P(boards, "Cover", Vector3.new(6.4, 8.6, 0.4), o * CFrame.new(0, 4.3, FRONT - 0.5), C.walnutLight, Enum.Material.WoodPlanks, true)
	for _, a in { 32, -32 } do
		P(boards, "Plank", Vector3.new(7, 0.8, 0.25), o * CFrame.new(0, 4.3, FRONT + (if a > 0 then -0.15 else 0.12)) * CFrame.Angles(0, 0, math.rad(a)), C.walnut, Enum.Material.Wood)
	end
	local sign = P(boards, "Sign", Vector3.new(5, 1.2, 0.2), o * CFrame.new(0, 11, FRONT + 0.2), C.walnutDark, Enum.Material.Wood)
	CellarBuilder.localize(CellarBuilder.surfaceText(sign, Enum.NormalId.Back, 40, C.gold, Enum.Font.Garamond), "Text", "plot_free")
	boards.Parent = m

	m.Parent = parent
	return { origin = o, model = m, boards = boards, plugs = plugs, lawn = lawns[index] }
end

-- Galeria sta pe culme (cosul de fum urca deasupra acoperisului), Crama are nevoie de groapa din spate
function Village.setFloors(plot: Plot, upper: boolean, basement: boolean)
	plot.plugs.upperGallery.Parent = if upper then nil else plot.model
	plot.plugs.basement.Parent = if basement then nil else plot.model
	if plot.lawn then
		plot.lawn.Parent = if basement then nil else plot.model
	end
	for _, p in plot.model:GetChildren() do
		if p:IsA("BasePart") and (p.Name == "Chimney" or p.Name == "ChimneyCap") then
			local base = (p:GetAttribute("Base") or p.CFrame) :: CFrame
			p:SetAttribute("Base", base)
			p.CFrame = base + Vector3.new(0, if upper then 18 else 0, 0)
		end
	end
end

-- Pajistea: un disc pana in spatele primului inel, apoi bucati drepte care ocolesc gropile scarilor.
-- Bucatile vecine se suprapun putin, la inaltimi usor diferite (fara z-fighting).
local function meadow(f: Instance)
	local disc = P(f, "Meadow", Vector3.new(4, 299, 299), CFrame.new(0, -2.15, 0) * CFrame.Angles(0, 0, math.rad(90)), GRASS[1], Enum.Material.Grass, true)
	disc.Shape = Enum.PartType.Cylinder
	local function ring(first: number, count: number, r: number, inner: number, outer: number, drop: number)
		local tan = math.tan(math.pi / count)
		local hole0, hole1 = r + FRONT, r + FRONT + 5.7
		for i = 1, count do
			local o = Village.plotCFrame(first + i - 1) * CFrame.new(0, 0, r) -- centrul satului, cu -Z spre exterior
			local y = -2.15 - drop - (i % 2) * 0.02
			local function slab(x0: number, x1: number, z0: number, z1: number): BasePart
				return P(f, "Meadow", Vector3.new(x1 - x0, 4, z1 - z0), o * CFrame.new((x0 + x1) / 2, y, -(z0 + z1) / 2), GRASS[1], Enum.Material.Grass, true)
			end
			local w = hole1 * tan + 1
			slab(-w, w, inner, hole0)
			slab(-w, -18, hole0, hole1)
			slab(18, w, hole0, hole1)
			slab(1.5, 18, hole0, hole1)
			lawns[first + i - 1] = slab(-18, 1.5, hole0, hole1)
			slab(-outer * tan - 1, outer * tan + 1, hole1, outer)
		end
	end
	ring(1, Village.MAIN_PLOTS, INNER_R, 137, 172, 0.02)
	ring(Village.MAIN_PLOTS + 1, 16, OUTER_R, 165, 340, 0.06)
end

function Village.setVacant(plot: Plot, vacant: boolean)
	plot.boards.Parent = if vacant then plot.model else nil
	local smoke = plot.model:FindFirstChild("Smoke", true) :: ParticleEmitter?
	if smoke then
		smoke.Enabled = not vacant
	end
end

------------------------------------------------------------------
-- Piateta
------------------------------------------------------------------
local function lampPost(parent: Instance, cf: CFrame)
	V(parent, "LampBase", cf, 0, 0.6, 1.1, STONE[3], Enum.Material.Slate, true)
	V(parent, "LampPost", cf, 0.6, 8, 0.4, C.walnutDark, Enum.Material.Wood, true)
	P(parent, "LampArm", Vector3.new(0.25, 0.25, 2.4), cf * CFrame.new(0, 8.3, -1), C.walnutDark, Enum.Material.Wood)
	-- corpul felinarului se leagana pe client (tag), lumina sta pe stalp
	local hang = Instance.new("Model")
	hang.Name = "Lantern"
	local pivotCF = cf * CFrame.new(0, 8.15, -2)
	local pivot = P(hang, "Pivot", Vector3.new(0.1, 0.1, 0.1), pivotCF, C.brass, Enum.Material.Metal)
	pivot.Transparency = 1
	hang.PrimaryPart = pivot
	V(hang, "Chain", pivotCF, -0.9, 0.9, 0.08, C.brassDark, Enum.Material.Metal)
	P(hang, "Cap", Vector3.new(0.9, 0.15, 0.9), pivotCF * CFrame.new(0, -0.95, 0), C.brassDark, Enum.Material.Metal)
	local glass = P(hang, "Glass", Vector3.new(0.7, 0.95, 0.7), pivotCF * CFrame.new(0, -1.5, 0), h("FFE7B8"), Enum.Material.Glass)
	glass.Transparency = 0.55
	glass.CastShadow = false
	local core = ball(hang, "Core", Vector3.one * 0.42, pivotCF * CFrame.new(0, -1.55, 0), h("FFB76B"), Enum.Material.Neon)
	core.CastShadow = false
	P(hang, "Bottom", Vector3.new(0.8, 0.12, 0.8), pivotCF * CFrame.new(0, -2.04, 0), C.brassDark, Enum.Material.Metal)
	CollectionService:AddTag(hang, "SwayLantern")
	hang.Parent = parent
	local lightPart = P(parent, "LampLight", Vector3.one * 0.2, pivotCF * CFrame.new(0, -1.5, 0), C.flame, Enum.Material.SmoothPlastic)
	lightPart.Transparency = 1
	lightPart.CastShadow = false
	local light = Instance.new("PointLight")
	light.Color = h("FFB76B")
	light.Range = 16
	light.Brightness = 0.9
	light.Shadows = false
	light.Parent = lightPart
end

local function tree(parent: Instance, pos: Vector3, s: number, rng: Random)
	local cf = CFrame.new(pos) * CFrame.Angles(0, rng:NextNumber(0, 6), 0)
	V(parent, "Trunk", cf, -0.3, 8 * s, 1.5 * s, h("6B4A33"), Enum.Material.Wood, true)
	for i = 1, 4 do
		local a = i * 1.7
		local d = rng:NextNumber(6, 8.5) * s
		blob(parent, "Leaves", Vector3.new(d, d * 0.85, d), cf * CFrame.new(math.cos(a) * 2.2 * s, (8 + i * 1.1) * s, math.sin(a) * 2.2 * s), GRASS[i % 3 + 1]:Lerp(h("8FBF5A"), rng:NextNumber(0, 0.5)), Enum.Material.LeafyGrass)
	end
end

local function caravan(parent: Instance, cf: CFrame)
	local m = Instance.new("Model")
	m.Name = "Caravan"
	P(m, "Bed", Vector3.new(11, 0.6, 5.4), cf * CFrame.new(0, 2.5, 0), C.walnutLight, Enum.Material.WoodPlanks, true)
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			local wcf = cf * CFrame.new(sx * 3.6, 1.7, sz * 3) * CFrame.Angles(0, math.rad(90), 0)
			P(m, "Wheel", Vector3.new(0.4, 3.4, 3.4), wcf, C.walnutDark, Enum.Material.Wood, true).Shape = Enum.PartType.Cylinder
			P(m, "WheelRing", Vector3.new(0.5, 2.5, 2.5), wcf, C.walnutLight, Enum.Material.Wood).Shape = Enum.PartType.Cylinder
			P(m, "Hub", Vector3.new(0.7, 0.8, 0.8), wcf, C.brass, Enum.Material.Metal).Shape = Enum.PartType.Cylinder
		end
		P(m, "EndWall", Vector3.new(0.3, 4, 5), cf * CFrame.new(sx * 5.2, 4.8, 0), C.walnut, Enum.Material.WoodPlanks, true)
		P(m, "Post", Vector3.new(0.3, 5.2, 0.3), cf * CFrame.new(sx * 5.2, 5.4, 2.6), C.walnutDark, Enum.Material.Wood)
		P(m, "Post", Vector3.new(0.3, 5.2, 0.3), cf * CFrame.new(sx * 5.2, 5.4, -2.6), C.walnutDark, Enum.Material.Wood)
	end
	P(m, "BackWall", Vector3.new(10.1, 5, 0.3), cf * CFrame.new(0, 5.3, -2.35), C.walnut, Enum.Material.WoodPlanks, true)
	local counter = P(m, "Counter", Vector3.new(10.1, 0.3, 2), cf * CFrame.new(0, 4.4, 2.2), C.walnutDark, Enum.Material.Wood, true)
	P(m, "CounterFront", Vector3.new(10.1, 1.4, 0.3), cf * CFrame.new(0, 3.5, 2.5), C.walnut, Enum.Material.WoodPlanks, true)
	-- coviltir in dungi
	local n = 9
	for i = 0, n - 1 do
		local t0, t1 = math.pi * i / n, math.pi * (i + 1) / n
		local x0, y0, x1, y1 = math.cos(t0) * 3.6, math.sin(t0) * 2.4, math.cos(t1) * 3.6, math.sin(t1) * 2.4
		local len = math.sqrt((x1 - x0) ^ 2 + (y1 - y0) ^ 2)
		P(m, "Canopy", Vector3.new(12, 0.25, len + 0.12), cf * CFrame.new(0, 8 + (y0 + y1) / 2, (x0 + x1) / 2) * CFrame.Angles(-math.atan2(y1 - y0, x1 - x0), 0, 0), if i % 2 == 0 then h("B8433A") else C.cream, Enum.Material.Fabric)
	end
	-- marfa la vedere
	for i, id in { "StrawberryJam", "Honey", "Cheddar", "MapleSyrup", "TruffleWheel" } do
		local prod = ProductBuilder.build(id, cf * CFrame.new(-4 + (i - 1) * 2, 4.55, 2.1) * CFrame.Angles(0, math.pi, 0), 0.75)
		for _, d in prod:GetDescendants() do
			if d:IsA("BasePart") then
				d.CanQuery = false
			end
		end
		prod.Parent = m
	end
	for _, spec in { { 7.4, 1.6, 1.8 }, { 7.6, -0.6, 1.4 }, { -7.6, 1.2, 2 }, { -7.2, -1.6, 1.5 } } do
		P(m, "Crate", Vector3.one * spec[3], cf * CFrame.new(spec[1], spec[3] / 2, spec[2]) * CFrame.Angles(0, spec[2], 0), C.walnutLight, Enum.Material.WoodPlanks, true)
	end
	local sign = P(m, "Sign", Vector3.new(6, 1.4, 0.25), cf * CFrame.new(0, 8.1, 3.9), C.walnutDark, Enum.Material.Wood)
	P(m, "SignTrim", Vector3.new(6.3, 1.7, 0.12), cf * CFrame.new(0, 8.1, 3.8), C.brass, Enum.Material.Metal)
	CellarBuilder.localize(CellarBuilder.surfaceText(sign, Enum.NormalId.Back, 40, C.gold, Enum.Font.Garamond), "Text", "caravan_sign")
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "CaravanPrompt"
	prompt.MaxActivationDistance = 12
	prompt.RequiresLineOfSight = false
	CellarBuilder.localize(prompt, "ActionText", "prompt_shop")
	CellarBuilder.localize(prompt, "ObjectText", "caravan_sign")
	prompt.Parent = counter
	m.Parent = parent
end

function Village.buildVillage(): Folder
	local f = Instance.new("Folder")
	f.Name = "Village"
	local up = CFrame.Angles(0, 0, math.rad(90))
	meadow(f)
	local plaza = P(f, "Plaza", Vector3.new(1, PLAZA_R * 2, PLAZA_R * 2), CFrame.new(0, -0.38, 0) * up, STONE[2], Enum.Material.Cobblestone, true)
	plaza.Shape = Enum.PartType.Cylinder
	local pathLen = INNER_R - FRONT - PLAZA_R + 2.5
	for i = 1, Village.MAIN_PLOTS do
		local o = Village.plotCFrame(i)
		P(f, "Path", Vector3.new(6, 0.4, pathLen), o * CFrame.new(0, -0.18, FRONT - 1 + pathLen / 2), STONE[i % 3 + 1], Enum.Material.Cobblestone, true)
		lampPost(f, CFrame.Angles(0, math.rad((i - 1) * 45 + 22.5), 0) * CFrame.new(0, -0.1, PLAZA_R + 3))
	end
	caravan(f, CFrame.new(0, 0.12, 0))

	local rng = Random.new(7)
	for i = 0, 7 do
		local a = math.rad(i * 45 + 22.5)
		for _, spec in { { 118, 0, 1.3 }, { 140, 0.07, 1.6 }, { 142, -0.08, 1.4 } } do
			local r, ang = spec[1], a + spec[2]
			tree(f, Vector3.new(math.sin(ang) * r, -0.15, math.cos(ang) * r), spec[3], rng)
		end
		-- banca de lemn langa felinar
		local bench = CFrame.Angles(0, a + 0.22, 0) * CFrame.new(0, -0.15, PLAZA_R + 2.5)
		P(f, "BenchSeat", Vector3.new(4, 0.25, 1.3), bench * CFrame.new(0, 1.4, 0), C.walnutLight, Enum.Material.WoodPlanks, true)
		P(f, "BenchBack", Vector3.new(4, 1, 0.2), bench * CFrame.new(0, 2.3, 0.65), C.walnutLight, Enum.Material.WoodPlanks, true)
		for _, sx in { -1, 1 } do
			P(f, "BenchLeg", Vector3.new(0.3, 1.28, 1.1), bench * CFrame.new(sx * 1.6, 0.64, 0), C.walnutDark, Enum.Material.Wood)
		end
	end
	for i = 1, 14 do
		local a = i / 14 * math.pi * 2
		blob(f, "FarHill", Vector3.new(170, rng:NextNumber(60, 100), 170), CFrame.new(math.sin(a) * 345, -6, math.cos(a) * 345), GRASS[i % 3 + 1]:Lerp(h("7FA0A8"), 0.35), Enum.Material.Grass).CastShadow = false
	end
	-- flori de camp intre poteci
	for _ = 1, 70 do
		local a, r = rng:NextNumber(0, math.pi * 2), rng:NextNumber(PLAZA_R + 5, 62)
		local near = math.abs(((math.deg(a) + 22.5) % 45) - 22.5)
		if near * r > 260 then
			ball(f, "Flower", Vector3.one * rng:NextNumber(0.35, 0.6), CFrame.new(math.sin(a) * r, 0.1, math.cos(a) * r), PETALS[rng:NextInteger(1, #PETALS)], Enum.Material.SmoothPlastic)
		end
	end
	AtmosphereService.createDust(f, CFrame.new(0, 7, 0), Vector3.new(110, 12, 110), 14)

	local clouds = Instance.new("Clouds")
	clouds.Cover = 0.55
	clouds.Density = 0.5
	clouds.Color = h("FFF1DC")
	clouds.Parent = workspace.Terrain

	f.Parent = workspace
	return f
end

return Village
