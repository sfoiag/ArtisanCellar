--!strict
-- Atmosfera evenimentelor (client): ceata colorata, particule in jurul camerei,
-- spirite luminoase plutitoare la Spori. Tranzitii elastice pe culori (Spring).
local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Spring = require(Shared.Modules.Spring)
local EnvironmentConfig = require(Shared.Config.EnvironmentConfig)

local ClientState = require(script.Parent.ClientState)

local EnvironmentFX = {}

local SPARK = "rbxasset://textures/particles/sparkles_main.dds"
local SMOKE = "rbxasset://textures/particles/smoke_main.dds"

local volume: Part
local emitters: { [string]: ParticleEmitter } = {}
local spirits: { { part: Part, phase: number, radius: number, speed: number, height: number } } = {}
local spiritFolder: Folder
local baseAtm: { color: Color3, density: number }? = nil
local baseTint: Color3? = nil

local function emitter(name: string, props: { [string]: any }): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Name = name
	e.Enabled = false
	e.Shape = Enum.ParticleEmitterShape.Box
	e.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	for k, v in props do
		(e :: any)[k] = v
	end
	e.Parent = volume
	emitters[name] = e
	return e
end

local function ns(a: number, b: number, c: number): NumberSequence
	return NumberSequence.new({ NumberSequenceKeypoint.new(0, a), NumberSequenceKeypoint.new(0.5, b), NumberSequenceKeypoint.new(1, c) })
end

local function buildEmitters()
	emitter("Briza", {
		Texture = SPARK,
		Color = ColorSequence.new(Color3.fromHex("FFD39A"), Color3.fromHex("FFF1C9")),
		LightEmission = 0.6,
		Size = ns(0.05, 0.14, 0.05),
		Transparency = ns(1, 0.2, 1),
		Lifetime = NumberRange.new(4, 7),
		Rate = 35,
		Speed = NumberRange.new(2, 4),
		Acceleration = Vector3.new(3, 0.4, 1),
		Drag = 0.6,
		SpreadAngle = Vector2.new(30, 30),
		RotSpeed = NumberRange.new(-90, 90),
	})
	emitter("Umiditate", {
		Texture = SMOKE,
		Color = ColorSequence.new(Color3.fromHex("6FA8A0"), Color3.fromHex("A8D4C8")),
		LightEmission = 0.1,
		LightInfluence = 0.6,
		Size = ns(3, 7, 9),
		Transparency = ns(1, 0.78, 1),
		Lifetime = NumberRange.new(6, 10),
		Rate = 9,
		Speed = NumberRange.new(0.2, 0.6),
		Acceleration = Vector3.new(0.2, -0.05, 0),
		Drag = 1,
		RotSpeed = NumberRange.new(-10, 10),
	})
	emitter("CurentRece", {
		Texture = SPARK,
		Color = ColorSequence.new(Color3.fromHex("DDF3FF"), Color3.fromHex("9FD2FF")),
		LightEmission = 1,
		Size = ns(0.08, 0.25, 0.05),
		Transparency = ns(1, 0, 1),
		Lifetime = NumberRange.new(5, 9),
		Rate = 30,
		Speed = NumberRange.new(0.3, 1),
		Acceleration = Vector3.new(-0.6, -0.4, 0),
		Drag = 1.5,
		RotSpeed = NumberRange.new(-60, 60),
		Rotation = NumberRange.new(0, 360),
	})
	emitter("Spori", {
		Texture = SPARK,
		Color = ColorSequence.new(Color3.fromHex("B8FF8A"), Color3.fromHex("7FFFD4")),
		LightEmission = 1,
		Size = ns(0.05, 0.3, 0.05),
		Transparency = ns(1, 0, 1),
		Lifetime = NumberRange.new(5, 9),
		Rate = 22,
		Speed = NumberRange.new(0.2, 0.6),
		Acceleration = Vector3.new(0, 0.35, 0),
		Drag = 2,
	})
	emitter("Eclipsa", {
		Texture = SPARK,
		Color = ColorSequence.new(Color3.fromHex("8E7BFF"), Color3.fromHex("F4E3A1")),
		LightEmission = 1,
		Size = ns(0.04, 0.22, 0.04),
		Transparency = ns(1, 0, 1),
		Lifetime = NumberRange.new(5, 9),
		Rate = 30,
		Speed = NumberRange.new(0.1, 0.4),
		Drag = 1,
	})
end

local function clearSpirits()
	for _, s in spirits do
		s.part:Destroy()
	end
	table.clear(spirits)
end

local function makeSpirits(n: number)
	clearSpirits()
	for _ = 1, n do
		local p = Instance.new("Part")
		p.Shape = Enum.PartType.Ball
		p.Size = Vector3.one * (0.25 + math.random() * 0.25)
		p.Material = Enum.Material.Neon
		p.Color = Color3.fromHex("C8FF9A")
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		p.Transparency = 0.1
		p.Parent = spiritFolder
		table.insert(spirits, {
			part = p,
			phase = math.random() * math.pi * 2,
			radius = 6 + math.random() * 12,
			speed = 0.15 + math.random() * 0.25,
			height = 2 + math.random() * 7,
		})
	end
end

local function setEvent(id: string?)
	for name, e in emitters do
		e.Enabled = name == id
	end
	local atm = Lighting:FindFirstChildOfClass("Atmosphere")
	local cc = Lighting:FindFirstChild("CozyGrade") :: ColorCorrectionEffect?
	if atm and not baseAtm then
		baseAtm = { color = atm.Color, density = atm.Density }
	end
	if cc and not baseTint then
		baseTint = cc.TintColor
	end
	local def = if id then EnvironmentConfig.ById[id] else nil
	if atm and baseAtm then
		Spring.animate(atm, "Color", if def then def.culoareCeata else baseAtm.color, 1, 0.4)
		Spring.animate(atm, "Density", if def then def.densitateCeata else baseAtm.density, 1, 0.4)
	end
	if cc and baseTint then
		local tint = if def then baseTint:Lerp(def.culoareCeata, 0.25) else baseTint
		Spring.animate(cc, "TintColor", tint, 1, 0.4)
	end
	if id == "Spori" then
		makeSpirits(14)
	else
		clearSpirits()
	end
end

function EnvironmentFX.Start()
	volume = Instance.new("Part")
	volume.Name = "EnvFXVolume"
	volume.Anchored = true
	volume.CanCollide = false
	volume.CanQuery = false
	volume.CanTouch = false
	volume.Transparency = 1
	volume.Size = Vector3.new(36, 12, 50)
	volume.Parent = workspace
	spiritFolder = Instance.new("Folder")
	spiritFolder.Name = "Spirits"
	spiritFolder.Parent = workspace
	buildEmitters()

	ClientState.EnvironmentChanged:Connect(function(id: string?)
		setEvent(id)
	end)
	setEvent(ClientState.environment)

	RunService.RenderStepped:Connect(function()
		local cam = workspace.CurrentCamera
		if not cam then
			return
		end
		local focus = cam.Focus.Position
		volume.CFrame = CFrame.new(focus + Vector3.new(0, 3, 0))
		local t = os.clock()
		for _, s in spirits do
			local a = t * s.speed + s.phase
			local pos = focus + Vector3.new(math.cos(a) * s.radius, s.height + math.sin(t * 1.3 + s.phase) * 0.8, math.sin(a) * s.radius * 1.4)
			s.part.CFrame = CFrame.new(pos)
		end
	end)
end

return EnvironmentFX
