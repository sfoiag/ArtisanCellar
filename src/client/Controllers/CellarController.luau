--!strict
-- Interactiunea cu pivnitele pe client: usi care se deschid elastic, prompturi doar pentru
-- proprietar, camera dupa teleport, efectul de lovitura cu matura.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared.Remotes)
local Spring = require(Shared.Modules.Spring)
local CellarSpace = require(Shared.Modules.CellarSpace)
local SoundController = require(script.Parent.SoundController)

local player = Players.LocalPlayer
local CellarController = {}

local OPEN_DISTANCE = 7

type Door = { model: Model, cellar: Model, leaf: BasePart, base: CFrame, swing: number, spring: any, shown: number, open: boolean }
local doors: { [Instance]: Door } = {}

-- "main", "upperGallery", "basement" sau nil (afara)
function CellarController.level(c: Instance, pos: Vector3): string?
	local origin = c:GetAttribute("Origin")
	if typeof(origin) ~= "CFrame" then
		return nil
	end
	return CellarSpace.floorAt(origin:PointToObjectSpace(pos), (c:GetAttribute("Floors") :: string?) or "")
end

local function inside(c: Instance, pos: Vector3): boolean
	return CellarController.level(c, pos) ~= nil
end

-- Pivnita in care se afla un punct
function CellarController.cellarAt(pos: Vector3): Model?
	local folder = workspace:FindFirstChild("Cellars")
	if folder then
		for _, c in folder:GetChildren() do
			if inside(c, pos) then
				return c :: Model
			end
		end
	end
	return nil
end

function CellarController.rootPosition(p: Player): Vector3?
	local char = p.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	return if hrp then hrp.Position else nil
end

-- Un vizitator in pivnita mea, cat timp sunt si eu acolo
function CellarController.intruder(): Player?
	local mine = CellarController.rootPosition(player)
	local c = mine and CellarController.cellarAt(mine)
	if not c or c:GetAttribute("Owner") ~= player.UserId then
		return nil
	end
	for _, p in Players:GetPlayers() do
		local pos = if p ~= player then CellarController.rootPosition(p) else nil
		if pos and inside(c, pos) then
			return p
		end
	end
	return nil
end

local function addDoor(inst: Instance)
	local cellar = inst:FindFirstAncestorOfClass("Model")
	while cellar and cellar:GetAttribute("Origin") == nil do
		cellar = cellar:FindFirstAncestorOfClass("Model")
	end
	local leaf = inst:FindFirstChild("DoorLeaf")
	if inst:IsA("Model") and cellar and leaf and leaf:IsA("BasePart") then
		doors[inst] = {
			model = inst,
			cellar = cellar,
			leaf = leaf,
			base = inst:GetPivot(),
			swing = (inst:GetAttribute("Swing") :: number?) or 0,
			spring = Spring.new(0, 0.6, 1.6),
			shown = 0,
			open = false,
		}
	end
end

local function stepDoors(dt: number)
	local pos = CellarController.rootPosition(player)
	if not pos then
		return
	end
	for inst, d in doors do
		if inst.Parent == nil then
			doors[inst] = nil
			continue
		end
		local dist = (d.base.Position - pos).Magnitude
		if dist > 120 then
			continue
		end
		-- proprietarul si cei aflati deja inauntru pot trece si cand e incuiata
		local unlocked = d.cellar:GetAttribute("DoorOpen") == true
		local mayPass = unlocked or d.cellar:GetAttribute("Owner") == player.UserId or inside(d.cellar, pos)
		local open = unlocked or (mayPass and dist < OPEN_DISTANCE)
		-- inchisa ramane solida, ca sa opreasca si camera
		d.leaf.CanCollide = not open
		if open ~= d.open then
			d.open = open
			if dist < 40 and d.swing > 0 then
				SoundController.playAt("Door", d.base.Position)
			end
			d.spring:SetTarget(if open then d.swing else 0)
		end
		local a = d.spring:Step(dt) :: number
		if math.abs(a - d.shown) > 0.05 then
			d.shown = a
			d.model:PivotTo(d.base * CFrame.Angles(0, math.rad(a), 0))
		end
	end
end

local function ownerPrompt(inst: Instance)
	if inst:IsA("ProximityPrompt") then
		local c: Instance? = inst
		while c and c:GetAttribute("Owner") == nil do
			c = c.Parent
		end
		inst.Enabled = c ~= nil and c:GetAttribute("Owner") == player.UserId
	end
end

local function faceCamera()
	task.wait(0.08) -- dupa ce pozitia noua a ajuns la client
	local cam = workspace.CurrentCamera
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if cam and hrp then
		local look = hrp.CFrame.LookVector
		cam.CFrame = CFrame.lookAt(hrp.Position - look * 8 + Vector3.new(0, 3.5, 0), hrp.Position + Vector3.new(0, 1, 0))
	end
end

local function knocked(velocity: Vector3?)
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not hum or not hrp then
		return
	end
	if velocity then
		SoundController.play("Whack")
		hum:ChangeState(Enum.HumanoidStateType.Physics)
		hrp.AssemblyLinearVelocity = velocity
		hrp.AssemblyAngularVelocity = Vector3.new(9, 4, 9)
	else
		hum:ChangeState(Enum.HumanoidStateType.GettingUp)
	end
end

function CellarController.Start()
	CollectionService:GetInstanceAddedSignal("CellarDoor"):Connect(addDoor)
	CollectionService:GetInstanceRemovedSignal("CellarDoor"):Connect(function(m: Instance)
		doors[m] = nil
	end)
	for _, m in CollectionService:GetTagged("CellarDoor") do
		addDoor(m)
	end
	CollectionService:GetInstanceAddedSignal("OwnerPrompt"):Connect(ownerPrompt)
	for _, p in CollectionService:GetTagged("OwnerPrompt") do
		ownerPrompt(p)
	end
	-- proprietarul nu isi poate fura propriile mostre
	CollectionService:GetInstanceAddedSignal("StealPrompt"):Connect(function(d: Instance)
		if d:IsA("ProximityPrompt") then
			d.Enabled = d:GetAttribute("OwnerId") ~= player.UserId
		end
	end)
	RunService.RenderStepped:Connect(stepDoors)
	Remotes.event("CameraFace").OnClientEvent:Connect(faceCamera)
	Remotes.event("Knocked").OnClientEvent:Connect(knocked)
end

return CellarController
