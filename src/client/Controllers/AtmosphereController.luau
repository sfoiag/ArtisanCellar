--!strict
-- Detalii animate doar pe client, fara a atinge luminile (luminile raman statice,
-- ca sa nu mai apara aprinderi/stingeri): pendulul ceasului.
local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")

local AtmosphereController = {}

type Pend = { model: Model, base: CFrame }
local pendulums: { [Instance]: Pend } = {}

local function add(inst: Instance)
	if inst:IsA("Model") and inst.PrimaryPart then
		pendulums[inst] = { model = inst, base = inst:GetPivot() }
	end
end

function AtmosphereController.Start()
	for _, m in CollectionService:GetTagged("Pendulum") do
		add(m)
	end
	CollectionService:GetInstanceAddedSignal("Pendulum"):Connect(add)
	CollectionService:GetInstanceRemovedSignal("Pendulum"):Connect(function(m: Instance)
		pendulums[m] = nil
	end)
	RunService.RenderStepped:Connect(function()
		local a = math.sin(os.clock() * math.pi) * math.rad(9)
		local cam = workspace.CurrentCamera
		local camPos = if cam then cam.CFrame.Position else Vector3.zero
		for m, p in pendulums do
			if m.Parent == nil then
				pendulums[m] = nil
			elseif (p.base.Position - camPos).Magnitude < 60 then
				p.model:PivotTo(p.base * CFrame.Angles(0, 0, a))
			end
		end
	end)
end

return AtmosphereController
