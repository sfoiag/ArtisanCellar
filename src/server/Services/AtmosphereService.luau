--!strict
-- Lumina calda de pivnita Ghibli: ColorCorrection, Bloom, Atmosphere, praf auriu
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Theme = require(ReplicatedStorage:WaitForChild("Shared").Theme)
local AtmosphereConfig = require(ReplicatedStorage:WaitForChild("Shared").Config.AtmosphereConfig)

local AtmosphereService = {}

local function getOrCreate(className: string, name: string): Instance
	local inst = Lighting:FindFirstChild(name)
	if not inst then
		inst = Instance.new(className)
		inst.Name = name
		inst.Parent = Lighting
	end
	return inst :: Instance
end

function AtmosphereService.Init()
	-- Technology e setat din default.project.json (Future), nu e scriptabil la runtime
	-- Interior inchis: lumina vine doar din candelabre, aplice si semineu (statice).
	-- Afara (satul la apus), clientul amesteca lin spre presetul Exterior din AtmosphereConfig.
	Lighting.ClockTime = AtmosphereConfig.ClockTime
	Lighting.Brightness = 0
	Lighting.Ambient = Color3.fromHex("3B2E26")
	Lighting.OutdoorAmbient = Color3.fromHex("3B2E26")
	Lighting.EnvironmentDiffuseScale = 0.25
	Lighting.EnvironmentSpecularScale = 0.5
	Lighting.GlobalShadows = true
	Lighting.ShadowSoftness = 0.25
	Lighting.ExposureCompensation = 0.35

	local cc = getOrCreate("ColorCorrectionEffect", "CozyGrade") :: ColorCorrectionEffect
	cc.Saturation = -0.04
	cc.Contrast = 0.08
	cc.Brightness = 0.02
	cc.TintColor = Color3.fromHex("FFF8EE")

	local bloom = getOrCreate("BloomEffect", "SpiritBloom") :: BloomEffect
	bloom.Intensity = 0.4
	bloom.Threshold = 1.1
	bloom.Size = 22

	local rays = getOrCreate("SunRaysEffect", "VillageRays") :: SunRaysEffect
	rays.Intensity = 0.06
	rays.Spread = 0.7

	local atm = getOrCreate("Atmosphere", "WarmHaze") :: Atmosphere
	atm.Density = 0.18
	atm.Offset = 0
	atm.Color = Color3.fromHex("C9A27A")
	atm.Decay = Color3.fromHex("5A4232")
	atm.Glare = 0
	atm.Haze = 0.4

	local dof = getOrCreate("DepthOfFieldEffect", "SoftFocus") :: DepthOfFieldEffect
	dof.FarIntensity = 0.08
	dof.FocusDistance = 40
	dof.InFocusRadius = 50
	dof.NearIntensity = 0
end

-- Fire de praf aurii care plutesc lenes (ParticleEmitter lent, Drag 2, fade in/out)
function AtmosphereService.createDust(parent: Instance, cf: CFrame, size: Vector3, rate: number?): Part
	local p = Instance.new("Part")
	p.Name = "GoldenDust"
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Transparency = 1
	p.Size = size
	p.CFrame = cf
	p.Parent = parent

	local e = Instance.new("ParticleEmitter")
	e.Name = "Dust"
	e.Shape = Enum.ParticleEmitterShape.Box
	e.ShapeInOut = Enum.ParticleEmitterShapeInOut.Outward
	e.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	e.Rate = rate or 6
	e.Lifetime = NumberRange.new(8, 14)
	e.Speed = NumberRange.new(0.05, 0.25)
	e.Drag = 2
	e.Acceleration = Vector3.new(0, 0.04, 0)
	e.RotSpeed = NumberRange.new(-20, 20)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Color = ColorSequence.new(Theme.Felinar, Color3.fromHex("FFE2A8"))
	e.LightEmission = 0.8
	e.LightInfluence = 0.2
	e.Brightness = 2
	e.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.02),
		NumberSequenceKeypoint.new(0.5, 0.09, 0.03),
		NumberSequenceKeypoint.new(1, 0.02),
	})
	e.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.2, 0.25),
		NumberSequenceKeypoint.new(0.8, 0.35),
		NumberSequenceKeypoint.new(1, 1),
	})
	e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	e.Parent = p
	return p
end

return AtmosphereService
