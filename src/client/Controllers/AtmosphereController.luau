--!strict
-- Felinare care se leagana lenes + palpaire calda a flacarii (doar vizual, client)
local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")

local AtmosphereController = {}

type LanternState = { model: Model, base: CFrame, phase: number, speed: number, amp: number, light: PointLight? }
local lanterns: { [Model]: LanternState } = {}

local function add(inst: Instance)
	if not inst:IsA("Model") or not inst.PrimaryPart then
		return
	end
	local flame = inst:FindFirstChild("Flame")
	lanterns[inst] = {
		model = inst,
		base = inst:GetPivot(),
		phase = math.random() * math.pi * 2,
		speed = 0.6 + math.random() * 0.4,
		amp = math.rad(2 + math.random() * 2.5),
		light = if flame then flame:FindFirstChildOfClass("PointLight") else nil,
	}
end

function AtmosphereController.Start()
	for _, m in CollectionService:GetTagged("Lantern") do
		add(m)
	end
	CollectionService:GetInstanceAddedSignal("Lantern"):Connect(add)
	CollectionService:GetInstanceRemovedSignal("Lantern"):Connect(function(m: Instance)
		lanterns[m :: Model] = nil
	end)

	local t = 0
	RunService.RenderStepped:Connect(function(dt: number)
		t += dt
		local cam = workspace.CurrentCamera
		local camPos = if cam then cam.CFrame.Position else Vector3.zero
		for m, s in lanterns do
			if m.Parent == nil then
				lanterns[m] = nil
				continue
			end
			if (s.base.Position - camPos).Magnitude > 140 then
				continue
			end
			local rx = math.sin(t * s.speed + s.phase) * s.amp
			local rz = math.sin(t * s.speed * 0.73 + s.phase * 1.7) * s.amp * 0.7
			m:PivotTo(s.base * CFrame.Angles(rx, 0, rz))
			if s.light then
				s.light.Brightness = 1.5 + math.noise(t * 2.3, s.phase) * 0.35
			end
		end
	end)
end

return AtmosphereController
