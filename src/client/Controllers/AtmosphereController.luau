--!strict
-- Ambianta pe client: amesteca lin lumina de pivnita cu cea a satului la apus si anima
-- pendulul ceasului si corpul felinarelor de afara. Luminile (PointLight) raman fixe.
local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local AtmosphereConfig = require(ReplicatedStorage:WaitForChild("Shared").Config.AtmosphereConfig)
local CellarController = require(script.Parent.CellarController)

local AtmosphereController = {}

type Sway = { model: Model, base: CFrame, speed: number, angle: number, phase: number, bob: number }
local swaying: { [Instance]: Sway } = {}

-- bob = cat urca si coboara (felinarele plutitoare)
local function track(tag: string, speed: number, angle: number, bob: number?)
	local function add(inst: Instance)
		if inst:IsA("Model") and inst.PrimaryPart then
			local base = inst:GetPivot()
			swaying[inst] = { model = inst, base = base, speed = speed, angle = math.rad(angle), phase = base.Position.X * 0.37 + base.Position.Z * 0.21, bob = bob or 0 }
		end
	end
	CollectionService:GetInstanceAddedSignal(tag):Connect(add)
	CollectionService:GetInstanceRemovedSignal(tag):Connect(function(m: Instance)
		swaying[m] = nil
	end)
	for _, m in CollectionService:GetTagged(tag) do
		add(m)
	end
end

function AtmosphereController.Start()
	track("Pendulum", math.pi, 5)
	track("SwayLantern", 1.1, 5)
	track("FloatLantern", 0.9, 3, 0.4)
	-- globul de alama se invarte incet pe axa lui inclinata
	local spinning: { [Model]: CFrame } = {}
	local function addSpin(inst: Instance)
		if inst:IsA("Model") and inst.PrimaryPart then
			spinning[inst] = inst:GetPivot()
		end
	end
	CollectionService:GetInstanceAddedSignal("Spin"):Connect(addSpin)
	for _, m in CollectionService:GetTagged("Spin") do
		addSpin(m)
	end
	RunService.Heartbeat:Connect(function()
		local cam = workspace.CurrentCamera
		local t = os.clock()
		for m, base in spinning do
			if m.Parent == nil then
				spinning[m] = nil
			elseif cam and (base.Position - cam.CFrame.Position).Magnitude < 70 then
				m:PivotTo(base * CFrame.Angles(0, t * 0.35, 0))
			end
		end
	end)

	local blend = 0 -- 0 = pivnita, 1 = afara
	local applied = -1
	local a, b = AtmosphereConfig.Interior, AtmosphereConfig.Exterior
	RunService.RenderStepped:Connect(function(dt: number)
		local cam = workspace.CurrentCamera
		if not cam then
			return
		end
		local t = os.clock()
		for m, s in swaying do
			if m.Parent == nil then
				swaying[m] = nil
			elseif (s.base.Position - cam.CFrame.Position).Magnitude < 90 then
				s.model:PivotTo(s.base * CFrame.new(0, math.sin(t * s.speed * 0.8 + s.phase * 2) * s.bob, 0) * CFrame.Angles(0, 0, math.sin(t * s.speed + s.phase) * s.angle))
			end
		end

		-- dupa personaj (camera poate iesi o clipa prin usa deschisa)
		local eye = if cam.CameraType == Enum.CameraType.Scriptable then nil else CellarController.rootPosition(Players.LocalPlayer)
		local at = eye or cam.CFrame.Position
		local cellar = CellarController.cellarAt(at)
		-- galeria de sus e luminata si de ferestre
		local target = if not cellar then 1 elseif CellarController.level(cellar, at) == "upperGallery" then 0.4 else 0
		local step = dt * AtmosphereConfig.BlendSpeed
		blend += math.clamp(target - blend, -step, step)
		if blend == applied then
			return
		end
		applied = blend
		local k = blend * blend * (3 - 2 * blend)
		Lighting.Brightness = a.Brightness + (b.Brightness - a.Brightness) * k
		Lighting.Ambient = a.Ambient:Lerp(b.Ambient, k)
		Lighting.OutdoorAmbient = a.OutdoorAmbient:Lerp(b.OutdoorAmbient, k)
		Lighting.ExposureCompensation = a.ExposureCompensation + (b.ExposureCompensation - a.ExposureCompensation) * k
		local cc = Lighting:FindFirstChild("CozyGrade") :: ColorCorrectionEffect?
		if cc then
			cc.Saturation = a.Saturation + (b.Saturation - a.Saturation) * k
		end
	end)
end

return AtmosphereController
