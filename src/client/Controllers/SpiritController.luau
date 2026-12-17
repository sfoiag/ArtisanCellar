--!strict
-- Spiridusul de funingine, albinele si gnomul de paza (doar vizual). Drumul spiridusului e calculat
-- din ceasul serverului, deci toti jucatorii il vad in acelasi loc. Capcanele le decide serverul.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared.Remotes)
local SoundController = require(script.Parent.SoundController)
local VFX = require(script.Parent.VFX)

local SpiritController = {}

local h = Color3.fromHex
local RANGE = 80
local TRAVEL, DUST = 3.2, 4 -- secunde de zbor / de sters praful la fiecare raft
local ROWS = { 22.8, 7.6, -7.6, -22.8 }

local function piece(parent: Instance, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material
	p.Shape = shape or Enum.PartType.Block
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Parent = parent
	return p
end

------------------------------------------------------------------
-- Spiridusul: ghem pufos negru, ochi mari, pamatuf de praf
------------------------------------------------------------------
type Duster = { model: Model, trail: Trail, dust: ParticleEmitter, hidden: boolean }
local dusters: { [Model]: Duster } = {}

local function buildDuster(): Duster
	local m = Instance.new("Model")
	m.Name = "SootDuster"
	local o = CFrame.new()
	local body = piece(m, Vector3.one * 0.95, o, h("1B1719"), Enum.Material.Fabric, Enum.PartType.Ball)
	m.PrimaryPart = body
	-- blana: fire subtiri raspandite uniform pe sfera
	local n = 110
	for i = 1, n do
		local y = 1 - (i - 0.5) / n * 2
		local r, a = math.sqrt(1 - y * y), i * 2.39996
		local dir = Vector3.new(math.cos(a) * r, y, math.sin(a) * r)
		if dir.Z > -0.8 then
			piece(m, Vector3.new(0.1, 0.1, 0.2 + (i % 3) * 0.04), CFrame.lookAt(dir * 0.47, dir * 2) * CFrame.Angles(0.5, 0, 0), h("1B1719"):Lerp(h("3A3136"), (i % 4) / 4), Enum.Material.Fabric)
		end
	end
	for _, sx in { -1, 1 } do
		piece(m, Vector3.one * 0.34, CFrame.new(sx * 0.19, 0.1, -0.4), h("FFFDF6"), Enum.Material.SmoothPlastic, Enum.PartType.Ball)
		piece(m, Vector3.one * 0.15, CFrame.new(sx * 0.17, 0.1, -0.53), h("120E10"), Enum.Material.SmoothPlastic, Enum.PartType.Ball)
	end
	-- pamatuful
	local stick = CFrame.new(0.62, 0.05, -0.35) * CFrame.Angles(math.rad(-50), 0, math.rad(-14))
	piece(m, Vector3.new(0.07, 0.8, 0.07), stick, h("8A5A3A"), Enum.Material.Wood)
	for i = 1, 9 do
		local a = i * 2.4
		piece(m, Vector3.one * (0.2 + (i % 3) * 0.04), stick * CFrame.new(math.cos(a) * 0.12, 0.45 + i * 0.02, math.sin(a) * 0.12), h("F3E3BF"):Lerp(h("E0A952"), (i % 3) / 3), Enum.Material.Fabric, Enum.PartType.Ball)
	end
	local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
	a0.Position = Vector3.new(0, 0.28, 0.3)
	a1.Position = Vector3.new(0, -0.28, 0.3)
	a0.Parent = body
	a1.Parent = body
	local trail = Instance.new("Trail")
	trail.Attachment0 = a0
	trail.Attachment1 = a1
	trail.FaceCamera = true
	trail.Color = ColorSequence.new(h("FFD777"), h("E08A2E"))
	trail.LightEmission = 1
	trail.LightInfluence = 0
	trail.Transparency = VFX.seq({ 0, 0.55 }, { 1, 1 })
	trail.WidthScale = VFX.seq({ 0, 1 }, { 1, 0 })
	trail.Lifetime = 1.1
	trail.Parent = body
	local dust = VFX.emitter(body, {
		Texture = VFX.SPARK,
		Color = ColorSequence.new(h("FFEFB8"), h("F0A52A")),
		LightEmission = 1,
		Brightness = 1.6,
		Size = VFX.seq({ 0, 0.24, 0.1 }, { 1, 0 }),
		Lifetime = NumberRange.new(1, 2),
		Speed = NumberRange.new(0.1, 0.5),
		SpreadAngle = Vector2.new(180, 180),
		Acceleration = Vector3.new(0, -0.7, 0),
		RotSpeed = NumberRange.new(-90, 90),
		Rate = 11,
	})
	return { model = m, trail = trail, dust = dust, hidden = true }
end

-- Locul din fata raftului i (ocol: stanga de la intrare spre semineu, dreapta inapoi)
local function stops(cellar: Model): { number }
	local folder = cellar:FindFirstChild("Shelves")
	local left, right = {}, {}
	for i = 1, 8 do
		if folder and folder:FindFirstChild("Shelf" .. i) then
			if i % 2 == 1 then
				table.insert(left, i)
			else
				table.insert(right, 1, i)
			end
		end
	end
	for _, i in right do
		table.insert(left, i)
	end
	return left
end

local function stopAt(i: number): (Vector3, Vector3)
	local side = if i % 2 == 1 then -1 else 1
	return Vector3.new(side * 10.6, 5.1, ROWS[math.ceil(i / 2)]), Vector3.new(side, 0, 0)
end

local function dusterCFrame(route: { number }, t: number): (CFrame, boolean)
	local cycle = TRAVEL + DUST
	local k = math.floor(t / cycle) % #route
	local s = t % cycle
	local from, fromDir = stopAt(route[k + 1])
	local to = stopAt(route[(k + 1) % #route + 1])
	local bob = Vector3.new(0, math.sin(t * 2.1) * 0.22, 0)
	if s < DUST then
		-- sterge praful de-a lungul raftului
		local sweep = math.sin(s / DUST * math.pi * 2) * 3.4
		local pos = from + Vector3.new(0, math.sin(s * 5) * 0.15, sweep) + bob
		return CFrame.lookAlong(pos, fromDir) * CFrame.Angles(0, 0, math.sin(s * 9) * 0.16), true
	end
	local a = (s - DUST) / TRAVEL
	local e = a * a * (3 - 2 * a)
	local flat = (to - from) * Vector3.new(1, 0, 1)
	local pos = from:Lerp(to, e) + Vector3.new(0, math.sin(a * math.pi) * 0.9, 0) + bob
	local travel = if flat.Magnitude > 0.1 then flat.Unit else fromDir
	-- se intoarce lin dinspre raft spre drum si inapoi
	local w = math.sin(a * math.pi)
	local _, toDir = stopAt(route[(k + 1) % #route + 1])
	local face = (if a < 0.5 then fromDir else toDir):Lerp(travel, math.clamp(w * 1.6, 0, 0.98))
	return CFrame.lookAlong(pos, if face.Magnitude > 0.05 then face.Unit else travel), false
end

local function stepDusters(eye: Vector3)
	local folder = workspace:FindFirstChild("Cellars")
	local now = workspace:GetServerTimeNow() % 100000
	for c, d in dusters do
		if c.Parent == nil then
			d.model:Destroy()
			dusters[c] = nil
		end
	end
	for _, inst in if folder then folder:GetChildren() else {} do
		local c = inst :: Model
		local origin = c:GetAttribute("Origin")
		local hired = string.find((c:GetAttribute("Spirits") :: string?) or "", "SootDuster", 1, true) ~= nil
		local d = dusters[c]
		local near = hired and typeof(origin) == "CFrame" and (origin.Position - eye).Magnitude < RANGE
		local route = if near then stops(c) else {}
		if #route == 0 then
			if d and not d.hidden then
				d.hidden = true
				d.model.Parent = nil
			end
			continue
		end
		if not d then
			d = buildDuster()
			dusters[c] = d
		end
		local cf, dusting = dusterCFrame(route, now)
		d.model:PivotTo((origin :: CFrame) * cf)
		if d.hidden then
			d.hidden = false
			d.trail:Clear()
			d.model.Parent = workspace
		end
		d.dust.Rate = if dusting then 18 else 9
	end
end

------------------------------------------------------------------
-- Albine
------------------------------------------------------------------
type Bee = { model: Model, seed: number, speed: number, r: number }
type Swarm = { bees: { Bee }, center: () -> Vector3?, from: Vector3, start: number, stop: number, hum: ParticleEmitter? }
local swarms: { Swarm } = {}
local idle: { [Instance]: Swarm } = {}

local function rounded(parent: Instance, size: Vector3, cf: CFrame, color: Color3): Part
	local p = piece(parent, size, cf, color, Enum.Material.SmoothPlastic)
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = p
	return p
end

local function buildBee(scale: number): Model
	local m = Instance.new("Model")
	m.Name = "Bee"
	local s = scale
	m.PrimaryPart = rounded(m, Vector3.new(0.26, 0.25, 0.42) * s, CFrame.new(), h("F6BE34"))
	for _, z in { -0.02, 0.1 } do
		rounded(m, Vector3.new(0.275, 0.265, 0.07) * s, CFrame.new(0, 0, z * s), h("2A1C12"))
	end
	rounded(m, Vector3.new(0.2, 0.2, 0.18) * s, CFrame.new(0, 0.02 * s, -0.2 * s), h("2A1C12"))
	for _, sx in { -1, 1 } do
		local w = rounded(m, Vector3.new(0.3, 0.03, 0.17) * s, CFrame.new(sx * 0.2 * s, 0.15 * s, 0) * CFrame.Angles(0, sx * 0.3, sx * 0.5), h("F4F8FF"))
		w.Transparency = 0.35
	end
	return m
end

local function newSwarm(count: number, scale: number, radius: number, from: Vector3, life: number, center: () -> Vector3?): Swarm
	local s: Swarm = { bees = {}, center = center, from = from, start = os.clock(), stop = os.clock() + life }
	for i = 1, count do
		local b = buildBee(scale * (0.85 + math.random() * 0.3))
		b:PivotTo(CFrame.new(from))
		b.Parent = workspace
		table.insert(s.bees, { model = b, seed = i * 1.7, speed = 2.6 + math.random() * 2.4, r = radius * (0.65 + math.random() * 0.5) })
	end
	return s
end

local function freeSwarm(s: Swarm)
	for _, b in s.bees do
		b.model:Destroy()
	end
end

-- false = roiul s-a terminat
local function stepSwarm(s: Swarm, now: number, calm: number): boolean
	local c = s.center()
	if not c or now > s.stop then
		return false
	end
	local arrive = math.clamp((now - s.start) / 0.6, 0, 1)
	local leave = math.clamp((s.stop - now) / 0.5, 0, 1)
	local w = math.min(arrive, leave)
	w = w * w * (3 - 2 * w)
	for _, b in s.bees do
		local a = now * b.speed * calm + b.seed
		local offset = Vector3.new(math.cos(a) * b.r, math.sin(a * 1.31 + b.seed) * b.r * 0.7 + 0.4, math.sin(a * 0.93 + b.seed) * b.r)
		local goal = s.from:Lerp(c + offset, w)
		local old = b.model:GetPivot().Position
		local move = goal - old
		if move.Magnitude > 0.001 then
			local flat = move * Vector3.new(1, 0.3, 1)
			b.model:PivotTo(if flat.Magnitude > 0.001 then CFrame.lookAlong(goal, flat.Unit) else CFrame.new(goal))
		end
	end
	return true
end

local function upgrade(ownerId: number, name: string): Model?
	local cellars = workspace:FindFirstChild("Cellars")
	local c = cellars and cellars:FindFirstChild("Cellar_" .. ownerId)
	local folder = c and c:FindFirstChild("Upgrades")
	return if folder then folder:FindFirstChild(name) :: Model? else nil
end

local function bees(ownerId: number, root: BasePart, seconds: number)
	local hive = upgrade(ownerId, "BeeHive")
	local source = hive and hive:FindFirstChild("Source") :: BasePart?
	local from = if source then source.Position else root.Position + Vector3.new(0, 6, 0)
	table.insert(
		swarms,
		newSwarm(16, 1.25, 2.1, from, seconds + 0.5, function(): Vector3?
			return if root:IsDescendantOf(workspace) then root.Position else nil
		end)
	)
	VFX.burst(from, 1, VFX.Gold, 0.5)
	-- praf de polen in jurul hotului, cat tine roiul
	local pollen = VFX.emitter(root, {
		Texture = VFX.GLOW,
		Color = ColorSequence.new(h("FFE27A"), h("E8A12C")),
		LightEmission = 0.6,
		Size = VFX.seq({ 0, 0.16, 0.06 }, { 1, 0 }),
		Lifetime = NumberRange.new(0.4, 0.8),
		Speed = NumberRange.new(3, 7),
		SpreadAngle = Vector2.new(180, 180),
		Drag = 4,
		Rate = 34,
	})
	for i = 0, 9 do
		task.delay(i * seconds / 10, function()
			if root:IsDescendantOf(workspace) then
				SoundController.playAt("Broom", root.Position, 2.3 + i * 0.06)
			end
		end)
	end
	task.delay(seconds, function()
		pollen.Enabled = false
		task.wait(1)
		pollen:Destroy()
	end)
end

------------------------------------------------------------------
-- Gnomul sare la hot, loveste si se intoarce la post
------------------------------------------------------------------
local guarding: { [Model]: boolean } = {}

local function guard(ownerId: number, root: BasePart, seconds: number)
	local gnome = upgrade(ownerId, "LanternGuard")
	if not gnome or guarding[gnome] then
		VFX.burst(root.Position, 2.4, VFX.Ember, 1.2)
		return
	end
	guarding[gnome] = true
	local base = gnome:GetPivot()
	-- hotul poate fi la alt etaj: gnomul sare la nivelul lui
	local floorY = if math.abs(root.Position.Y - base.Position.Y) > 7 then root.Position.Y - 2.9 else base.Position.Y
	local function ground(v: Vector3): Vector3
		return Vector3.new(v.X, floorY, v.Z)
	end
	local toThief = (root.Position - base.Position) * Vector3.new(1, 0, 1)
	local dir = if toThief.Magnitude > 0.1 then toThief.Unit else base.LookVector
	local post = CFrame.lookAlong(base.Position, dir)
	local hit = CFrame.lookAlong(ground(root.Position) - dir * 2.4, dir)
	local function hop(a: CFrame, b: CFrame, time: number, height: number, lean: number)
		local t = 0
		while t < time and gnome.Parent do
			t += RunService.Heartbeat:Wait()
			local k = math.clamp(t / time, 0, 1)
			gnome:PivotTo(a:Lerp(b, k) * CFrame.new(0, math.sin(k * math.pi) * height, 0) * CFrame.Angles(-math.sin(k * math.pi) * lean, 0, 0))
		end
	end
	SoundController.playAt("Broom", base.Position, 1.2)
	hop(post, hit, seconds, 3.5, 0.5)
	local at = root.Position
	VFX.burst(at, 2.4, VFX.Ember, 1.3)
	SoundController.playAt("Whack", at, 1.1)
	-- rasucirea loviturii
	local t = 0
	while t < 0.35 and gnome.Parent do
		t += RunService.Heartbeat:Wait()
		gnome:PivotTo(hit * CFrame.Angles(0, math.clamp(t / 0.35, 0, 1) * math.pi * 2, 0))
	end
	task.wait(0.5)
	hop(hit, base, 0.6, 3, -0.3)
	if gnome.Parent then
		gnome:PivotTo(base)
	end
	guarding[gnome] = nil
end

local function onTrap(id: string, ownerId: number, char: Model?, seconds: number)
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local cam = workspace.CurrentCamera
	if not root or not cam or (root.Position - cam.CFrame.Position).Magnitude > 150 then
		return
	end
	if id == "ButterFloor" then
		VFX.splash(root.Position - Vector3.new(0, 2.6, 0), VFX.Butter)
		SoundController.playAt("Pop", root.Position, 0.7)
	elseif id == "BeeHive" then
		bees(ownerId, root, seconds)
	elseif id == "LanternGuard" then
		guard(ownerId, root, seconds)
	end
end

------------------------------------------------------------------
-- cateva albine dau mereu tarcoale stupului
local function stepIdle(eye: Vector3, now: number)
	local cellars = workspace:FindFirstChild("Cellars")
	for _, c in if cellars then cellars:GetChildren() else {} do
		local folder = c:FindFirstChild("Upgrades")
		local hive = folder and folder:FindFirstChild("BeeHive")
		local source = hive and hive:FindFirstChild("Source") :: BasePart?
		if hive and source and not idle[hive] and (source.Position - eye).Magnitude < 50 then
			local at = source.Position
			idle[hive] = newSwarm(4, 0.9, 1.1, at, math.huge, function(): Vector3?
				return if hive.Parent then at else nil
			end)
		end
	end
	for hive, s in idle do
		if (s.from - eye).Magnitude > 60 or not stepSwarm(s, now, 0.4) then
			freeSwarm(s)
			idle[hive] = nil
		end
	end
end

-- Model static pentru ferestre
function SpiritController.model(): Model
	local d = buildDuster()
	d.trail:Destroy()
	d.dust:Destroy()
	return d.model
end

function SpiritController.Start()
	Remotes.event("TrapFX").OnClientEvent:Connect(onTrap)
	RunService.RenderStepped:Connect(function()
		local cam = workspace.CurrentCamera
		if not cam or not Players.LocalPlayer then
			return
		end
		local eye, now = cam.CFrame.Position, os.clock()
		stepDusters(eye)
		stepIdle(eye, now)
		for i = #swarms, 1, -1 do
			if not stepSwarm(swarms[i], now, 1) then
				freeSwarm(swarms[i])
				table.remove(swarms, i)
			end
		end
	end)
end

return SpiritController
