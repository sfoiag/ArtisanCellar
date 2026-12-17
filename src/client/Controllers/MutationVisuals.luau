--!strict
-- Transforma vizual produsele mutate (client):
-- Mucegai Azuriu: vene/pete albastre-verzui + abur; Cristalizat: cristale crescute procedural;
-- Bioluminiscent: spirite orbitale + stralucire interioara; Gigant: aura calda.
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Spring = require(Shared.Modules.Spring)
local MutationsConfig = require(Shared.Config.MutationsConfig)

local ShelfVisuals = require(script.Parent.ShelfVisuals)
local SoundController = require(script.Parent.SoundController)
local VFX = require(script.Parent.VFX)

local MutationVisuals = {}

type Orbiter = { part: Part, phase: number, radius: number, speed: number, height: number }
type State = { folder: Folder, applied: { [string]: boolean }, orbiters: { Orbiter }, root: BasePart }
local states: { [Model]: State } = {}

local SPARK = "rbxasset://textures/particles/sparkles_main.dds"
local SMOKE = "rbxasset://textures/particles/smoke_main.dds"

local function deco(folder: Folder, shape: Enum.PartType?, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material
	if shape then
		p.Shape = shape
	end
	p.Parent = folder
	return p
end

-- Punct aleator pe suprafata "elipsoidului" produsului
local function surfacePoint(root: BasePart, rng: Random, minY: number?): (Vector3, Vector3)
	local s = root.Size
	local a = rng:NextNumber(0, math.pi * 2)
	local y = rng:NextNumber(minY or -0.4, 0.5)
	local r = math.sqrt(math.max(0.05, 1 - y * y))
	local local_ = Vector3.new(math.cos(a) * r * s.X / 2, y * s.Y, math.sin(a) * r * s.Z / 2)
	local normal = Vector3.new(math.cos(a) * r, y, math.sin(a) * r).Unit
	return root.CFrame:PointToWorldSpace(local_), root.CFrame:VectorToWorldSpace(normal)
end

-- Aura moale (neon translucid + bloom), fara PointLight: luminile dinamice multe
-- produceau aprinderi/stingeri aleatorii in Future lighting.
local function glow(st: State, color: Color3, brightness: number)
	local aura = deco(st.folder, Enum.PartType.Ball, st.root.Size * 1.18, st.root.CFrame, color, Enum.Material.Neon)
	aura.Transparency = math.clamp(0.97 - brightness * 0.02, 0.9, 0.97)
end

local function particles(st: State, props: { [string]: any })
	local e = Instance.new("ParticleEmitter")
	e.Shape = Enum.ParticleEmitterShape.Box
	for k, v in props do
		(e :: any)[k] = v
	end
	e.Parent = st.root
	st.folder.Destroying:Connect(function()
		e:Destroy()
	end)
end

-- Aura dupa raritate (1 = x5 ... 4 = x50): inel pe polita, apoi sclipiri, apoi raze care urca,
-- apoi un halou de stele. Tot emitere constante, fara palpait si fara lumini.
local function aura(st: State, color: Color3, tier: number)
	local w = math.max(st.root.Size.X, st.root.Size.Z)
	local base = Instance.new("Attachment")
	base.Position = Vector3.new(0, -st.root.Size.Y / 2 + 0.07, 0)
	base.Parent = st.root
	st.folder.Destroying:Connect(function()
		base:Destroy()
	end)
	local a = 0.78 - tier * 0.1
	VFX.emitter(base, {
		Texture = VFX.RING,
		Color = ColorSequence.new(color),
		LightEmission = 0.7,
		Brightness = 1 + tier * 0.4,
		Size = NumberSequence.new(w * (1.3 + tier * 0.12)),
		Transparency = VFX.seq({ 0, 1 }, { 0.3, a }, { 0.7, a }, { 1, 1 }),
		Lifetime = NumberRange.new(3),
		Speed = NumberRange.new(0.001),
		EmissionDirection = Enum.NormalId.Top,
		Orientation = Enum.ParticleOrientation.VelocityPerpendicular,
		LockedToPart = true,
		Rate = 1.1,
	})
	if tier >= 2 then
		particles(st, {
			Texture = SPARK,
			Color = ColorSequence.new(color:Lerp(Color3.new(1, 1, 1), 0.5)),
			LightEmission = 1,
			LightInfluence = 0,
			Brightness = 2,
			Size = VFX.seq({ 0, 0 }, { 0.5, 0.25 + tier * 0.12, 0.1 }, { 1, 0 }),
			Lifetime = NumberRange.new(0.4, 0.7),
			Rate = tier * 0.7,
			Speed = NumberRange.new(0),
			ZOffset = 0.6,
		})
	end
	if tier >= 3 then
		VFX.emitter(base, {
			Texture = VFX.GLOW,
			Color = ColorSequence.new(color:Lerp(Color3.new(1, 1, 1), 0.35), color),
			LightEmission = 1,
			Brightness = 2,
			Size = VFX.seq({ 0, 0 }, { 0.3, 0.14, 0.04 }, { 1, 0 }),
			Squash = NumberSequence.new(2.2),
			Lifetime = NumberRange.new(1, 1.7),
			Rate = (tier - 2) * 6,
			Speed = NumberRange.new(1, 2),
			SpreadAngle = Vector2.new(24, 24),
			EmissionDirection = Enum.NormalId.Top,
			Orientation = Enum.ParticleOrientation.VelocityParallel,
			Rotation = NumberRange.new(-90),
		})
	end
	if tier >= 4 then
		VFX.emitter(base, {
			Texture = VFX.VORTEX,
			Color = ColorSequence.new(Color3.fromHex("F4E3A1"), color),
			LightEmission = 1,
			Size = NumberSequence.new(w * 2),
			Transparency = VFX.seq({ 0, 1 }, { 0.3, 0.55 }, { 0.7, 0.55 }, { 1, 1 }),
			Lifetime = NumberRange.new(4),
			Speed = NumberRange.new(0.001),
			RotSpeed = NumberRange.new(26),
			EmissionDirection = Enum.NormalId.Top,
			Orientation = Enum.ParticleOrientation.VelocityPerpendicular,
			LockedToPart = true,
			Rate = 0.8,
		})
	end
end

local function growIn(p: BasePart, delay: number)
	local target = p.Size
	p.Size = target * 0.05
	task.delay(delay, function()
		if p.Parent then
			Spring.animate(p, "Size", target, 0.35, 2.5)
		end
	end)
end

local builders: { [string]: (State, Random) -> () } = {
	MucegaiAzuriu = function(st, rng)
		local def = MutationsConfig.ById.MucegaiAzuriu
		for i = 1, 14 do
			local pos, n = surfacePoint(st.root, rng)
			local sz = rng:NextNumber(0.12, 0.3)
			local vein = deco(st.folder, Enum.PartType.Ball, Vector3.new(sz, sz * 0.4, sz * rng:NextNumber(1.5, 3)), CFrame.lookAt(pos, pos + n) * CFrame.Angles(0, 0, rng:NextNumber(0, 6)), def.culoare:Lerp(Color3.fromHex("2F6E7A"), rng:NextNumber()), Enum.Material.Fabric)
			growIn(vein, i * 0.05)
		end
		particles(st, {
			Texture = SMOKE,
			Color = ColorSequence.new(def.culoare),
			Size = NumberSequence.new(0.4, 1.4),
			Transparency = NumberSequence.new(0.8, 1),
			Lifetime = NumberRange.new(2, 3),
			Rate = 3,
			Speed = NumberRange.new(0.2, 0.5),
			Acceleration = Vector3.new(0, 0.3, 0),
		})
		glow(st, def.culoare, def.stralucire)
	end,
	Cristalizat = function(st, rng)
		local def = MutationsConfig.ById.Cristalizat
		local n = rng:NextInteger(6, 10)
		for i = 1, n do
			local pos, normal = surfacePoint(st.root, rng, 0.1)
			local h = rng:NextNumber(0.4, 1.1) * math.max(1, st.root.Size.Y * 0.4)
			local w = rng:NextNumber(0.15, 0.35)
			local tilt = CFrame.Angles(rng:NextNumber(-0.3, 0.3), rng:NextNumber(0, 6.28), rng:NextNumber(-0.3, 0.3))
			local up = (normal + Vector3.new(0, 1.2, 0)).Unit
			local base = CFrame.lookAt(pos, pos + up) * CFrame.Angles(-math.pi / 2, 0, 0) * tilt
			local shard = deco(st.folder, nil, Vector3.new(w, h, w), base * CFrame.new(0, h / 2, 0), def.culoare, Enum.Material.Glass)
			shard.Transparency = 0.15
			shard.Reflectance = 0.2
			local tip = deco(st.folder, nil, Vector3.new(w * 0.7, w * 0.7, w * 0.7), base * CFrame.new(0, h, 0) * CFrame.Angles(math.rad(45), 0, math.rad(45)), Color3.fromHex("F2FBFF"), Enum.Material.Neon)
			tip.Transparency = 0.3
			growIn(shard, i * 0.08)
			growIn(tip, i * 0.08 + 0.1)
		end
		particles(st, {
			Texture = SPARK,
			Color = ColorSequence.new(def.culoare),
			LightEmission = 1,
			Size = NumberSequence.new(0.2, 0),
			Lifetime = NumberRange.new(0.6, 1.2),
			Rate = 4,
			Speed = NumberRange.new(0, 0.3),
		})
		glow(st, def.culoare, def.stralucire)
	end,
	Bioluminiscent = function(st, rng)
		local def = MutationsConfig.ById.Bioluminiscent
		for _ = 1, 5 do
			local p = deco(st.folder, Enum.PartType.Ball, Vector3.one * rng:NextNumber(0.18, 0.3), st.root.CFrame, def.culoare, Enum.Material.Neon)
			table.insert(st.orbiters, {
				part = p,
				phase = rng:NextNumber(0, math.pi * 2),
				radius = math.max(st.root.Size.X, st.root.Size.Z) * rng:NextNumber(0.7, 1.1),
				speed = rng:NextNumber(0.8, 1.6),
				height = rng:NextNumber(-0.2, 0.7) * st.root.Size.Y,
			})
		end
		particles(st, {
			Texture = SPARK,
			Color = ColorSequence.new(def.culoare, Color3.fromHex("7FFFD4")),
			LightEmission = 1,
			Size = NumberSequence.new(0.25, 0),
			Lifetime = NumberRange.new(1.5, 2.5),
			Rate = 6,
			Speed = NumberRange.new(0.2, 0.6),
			Acceleration = Vector3.new(0, 0.6, 0),
		})
		glow(st, def.culoare, def.stralucire)
	end,
	Cosmic = function(st, rng)
		local def = MutationsConfig.ById.Cosmic
		local colors = { def.culoare, Color3.fromHex("F4E3A1"), Color3.fromHex("6FC3FF") }
		for i = 1, 7 do
			local star = deco(st.folder, nil, Vector3.one * rng:NextNumber(0.14, 0.24), st.root.CFrame, colors[i % 3 + 1], Enum.Material.Neon)
			table.insert(st.orbiters, {
				part = star,
				phase = i * 0.9,
				radius = math.max(st.root.Size.X, st.root.Size.Z) * (0.65 + (i % 3) * 0.18),
				speed = 1.4 - (i % 3) * 0.35,
				height = ((i % 3) - 0.6) * 0.4 * st.root.Size.Y,
			})
		end
		particles(st, {
			Texture = SPARK,
			Color = ColorSequence.new(def.culoare, colors[2]),
			LightEmission = 1,
			Size = NumberSequence.new(0.22, 0),
			Lifetime = NumberRange.new(1, 2),
			Rate = 9,
			Speed = NumberRange.new(0.1, 0.5),
		})
		glow(st, def.culoare, def.stralucire)
	end,
	Gigant = function(st, _rng)
		local def = MutationsConfig.Gigant
		glow(st, def.culoare, 0.6)
		particles(st, {
			Texture = SPARK,
			Color = ColorSequence.new(def.culoare),
			LightEmission = 0.8,
			Size = NumberSequence.new(0.3, 0),
			Lifetime = NumberRange.new(1, 2),
			Rate = 2,
			Speed = NumberRange.new(0.3, 0.8),
		})
	end,
}

local function sync(model: Model, animateNew: boolean)
	local root = model:FindFirstChild("Root") :: BasePart?
	if not root then
		return
	end
	local st = states[model]
	if not st then
		local folder = Instance.new("Folder")
		folder.Name = "MutationFX"
		folder.Parent = model
		st = { folder = folder, applied = {}, orbiters = {}, root = root }
		states[model] = st
	end
	local state = st :: State
	local wanted: { string } = {}
	if model:GetAttribute("Giant") then
		table.insert(wanted, "Gigant")
	end
	for id in string.gmatch((model:GetAttribute("Mutations") :: string?) or "", "[^,]+") do
		table.insert(wanted, id)
	end
	local seed = 0
	for i = 1, #model.Name do
		seed += string.byte(model.Name, i) * i
	end
	for _, id in wanted do
		if not state.applied[id] and builders[id] then
			state.applied[id] = true
			builders[id](state, Random.new(seed + #id))
			local def = MutationsConfig.ById[id]
			if def then
				aura(state, def.culoare, table.find(MutationsConfig.List, def) or 1)
				if animateNew then
					VFX.burst(root.Position, 1.3, VFX.palette(def.culoare), 0.7)
				end
			end
			if animateNew and id ~= "Gigant" then
				ShelfVisuals.wobble(model)
				SoundController.playAt("Crystal", root.Position, 0.9)
			end
		end
	end
end

-- Pentru modele din afara rafturilor (produsul expus pe piedestal)
function MutationVisuals.attach(model: Model)
	sync(model, false)
end

function MutationVisuals.Start()
	ShelfVisuals.RigAdded:Connect(function(rig: any)
		local model = rig.model :: Model
		sync(model, false)
		model:GetAttributeChangedSignal("Mutations"):Connect(function()
			sync(model, true)
		end)
	end)
	for model in ShelfVisuals.getRigs() do
		sync(model, false)
	end
	ShelfVisuals.RigRemoving:Connect(function(rig: any)
		states[rig.model] = nil
	end)

	RunService.RenderStepped:Connect(function()
		local t = os.clock()
		for model, st in states do
			if model.Parent == nil then
				states[model] = nil
				continue
			end
			local c = st.root.CFrame
			for _, o in st.orbiters do
				local a = t * o.speed + o.phase
				o.part.CFrame = c * CFrame.new(math.cos(a) * o.radius, o.height + math.sin(t * 2 + o.phase) * 0.25, math.sin(a) * o.radius)
			end
		end
	end)
end

return MutationVisuals
