--!strict
-- Viata imbunatatirilor din pivnite (client): clopoteii se leagana, fantana si clopoteii se
-- "trezesc" in evenimentul lor, produsul expus se roteste, platoul servit scanteiaza pe masa.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local UpgradesPlusConfig = require(Shared.Config.UpgradesPlusConfig)
local MutationVisuals = require(script.Parent.MutationVisuals)
local SoundController = require(script.Parent.SoundController)
local CellarController = require(script.Parent.CellarController)
local VFX = require(script.Parent.VFX)

local UpgradeFX = {}

local RANGE = 90
local EVENT_BOOST = 2.5 -- de cate ori mai multe particule in evenimentul potrivit

type Moving = { base: CFrame, phase: number }
local chimes: { [Model]: Moving } = {}
local shown: { [Model]: Moving } = {}

local function track(tag: string, into: { [Model]: Moving }, added: ((Model) -> ())?)
	local function add(inst: Instance)
		if not inst:IsA("Model") then
			return
		end
		-- piesele pot ajunge dupa model
		for _ = 1, 50 do
			if inst.PrimaryPart then
				break
			end
			task.wait(0.1)
		end
		if inst.PrimaryPart and inst:IsDescendantOf(workspace) then
			local base = inst:GetPivot()
			into[inst] = { base = base, phase = base.Position.X * 1.1 + base.Position.Z * 1.1 }
			if added then
				added(inst)
			end
		end
	end
	CollectionService:GetInstanceAddedSignal(tag):Connect(add)
	CollectionService:GetInstanceRemovedSignal(tag):Connect(function(inst: Instance)
		into[inst :: Model] = nil
	end)
	for _, inst in CollectionService:GetTagged(tag) do
		task.spawn(add, inst)
	end
end

------------------------------------------------------------------
-- Evenimentul potrivit trezeste obiectul
------------------------------------------------------------------
local function setAwake(model: Instance, on: boolean)
	for _, d in model:GetDescendants() do
		local base = d:GetAttribute("BaseRate")
		if d:IsA("ParticleEmitter") and type(base) == "number" then
			d.Rate = if on then base * EVENT_BOOST else base
		end
	end
end

local function matches(id: string): boolean
	local def = UpgradesPlusConfig.MicroclimateById[id]
	return def ~= nil and def.eveniment ~= nil and def.eveniment == workspace:GetAttribute("Environment")
end

local function onEvent()
	local cellars = workspace:FindFirstChild("Cellars")
	for _, c in if cellars then cellars:GetChildren() else {} do
		local folder = c:FindFirstChild("Upgrades")
		for _, m in if folder then folder:GetChildren() else {} do
			if not UpgradesPlusConfig.MicroclimateById[m.Name] then
				continue
			end
			local on = matches(m.Name)
			setAwake(m, on)
			local source = m:FindFirstChild("Source") :: BasePart?
			local me = CellarController.rootPosition(game:GetService("Players").LocalPlayer)
			if on and source and me and (me - source.Position).Magnitude < RANGE then
				VFX.burst(source.Position, 1.6, VFX.palette(if m.Name == "MossFountain" then Color3.fromHex("8CCFCB") else Color3.fromHex("FFB070")), 0.6)
				if m.Name == "CopperChimes" then
					for i, pitch in { 1.5, 1.9, 1.7, 2.25 } do
						task.delay(i * 0.28, SoundController.playAt, "Bell", source.Position, pitch)
					end
				end
			end
		end
	end
end

------------------------------------------------------------------
-- Platoul servit
------------------------------------------------------------------
local function watchCellar(c: Instance)
	c.ChildAdded:Connect(function(child: Instance)
		if child.Name ~= "BoardDisplay" or not child:IsA("Model") then
			return
		end
		task.wait(0.15)
		local pos = child:GetPivot().Position + Vector3.new(0, 0.5, 0)
		local me = CellarController.rootPosition(game:GetService("Players").LocalPlayer)
		if me and (me - pos).Magnitude < RANGE then
			VFX.gather(pos, 1.8, 0.14, VFX.Gold)
			task.wait(0.14)
			VFX.burst(pos, 1.7, VFX.Gold)
		end
	end)
end

function UpgradeFX.Start()
	track("Chime", chimes)
	track("ShowcaseItem", shown, MutationVisuals.attach)

	RunService.RenderStepped:Connect(function()
		local cam = workspace.CurrentCamera
		if not cam then
			return
		end
		local eye = cam.CFrame.Position
		local t = os.clock()
		local strong = matches("CopperChimes")
		for m, s in chimes do
			if (s.base.Position - eye).Magnitude < RANGE then
				local a = math.sin(t * (if strong then 3.4 else 1.5) + s.phase) * math.rad(if strong then 7 else 2.5)
				m:PivotTo(s.base * CFrame.Angles(a, 0, a * 0.25))
			end
		end
		for m, s in shown do
			if (s.base.Position - eye).Magnitude < RANGE then
				m:PivotTo(s.base * CFrame.Angles(0, t * 0.45, 0))
			end
		end
	end)

	workspace:GetAttributeChangedSignal("Environment"):Connect(onEvent)
	local cellars = workspace:WaitForChild("Cellars")
	cellars.ChildAdded:Connect(watchCellar)
	for _, c in cellars:GetChildren() do
		watchCellar(c)
	end
end

return UpgradeFX
