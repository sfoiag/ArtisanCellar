--!strict
-- Ghidaj vizual in primul minut: sageti luminoase pe podea spre Mostenirea Maestrului,
-- un indicator care pulseaza deasupra ei si o raza calda de lumina (fara PointLight).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local OnboardingConfig = require(Shared.Config.OnboardingConfig)
local Locale = require(Shared.Locale)
local ClientState = require(script.Parent.ClientState)
local CellarController = require(script.Parent.CellarController)

local player = Players.LocalPlayer
local GuideController = {}

local GOLD = Color3.fromHex("FFC861")
local ARROWS = 7

local function neonPart(parent: Instance, size: Vector3, transparency: number): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = Enum.Material.Neon
	p.Color = GOLD
	p.Size = size
	p.Transparency = transparency
	p.Parent = parent
	return p
end

local function findTarget(): Model?
	local d = ClientState.data
	if not d or d.hookFacut then
		return nil
	end
	for _, p in d.plasate do
		if p.itemId == OnboardingConfig.ItemId then
			local cellars = workspace:FindFirstChild("Cellars")
			local c = cellars and cellars:FindFirstChild("Cellar_" .. player.UserId)
			local products = c and c:FindFirstChild("Products")
			return if products then products:FindFirstChild(p.uid) :: Model? else nil
		end
	end
	return nil
end

function GuideController.Start()
	-- asteapta datele; jucatorii vechi nu au nevoie de ghidaj
	local target: Model? = nil
	while not target do
		local d = ClientState.data
		if d and d.hookFacut then
			return
		end
		target = findTarget()
		task.wait(0.2)
	end
	local goal = target :: Model
	local goalPos = goal:GetPivot().Position
	local goalRoot = goal.PrimaryPart :: BasePart

	local folder = Instance.new("Folder")
	folder.Name = "Guide"
	folder.Parent = workspace
	local arrows: { { l: Part, r: Part } } = {}
	for _ = 1, ARROWS do
		table.insert(arrows, { l = neonPart(folder, Vector3.new(0.22, 0.05, 1.1), 1), r = neonPart(folder, Vector3.new(0.22, 0.05, 1.1), 1) })
	end
	local beam = neonPart(folder, Vector3.new(5, 2.4, 2.4), 0.95)
	beam.Shape = Enum.PartType.Cylinder
	beam.CFrame = CFrame.new(goalPos + Vector3.new(0, 1.9, 0)) * CFrame.Angles(0, 0, math.rad(90))

	local bb = Instance.new("BillboardGui")
	bb.Name = "GuideLabel"
	bb.Size = UDim2.fromScale(8, 1.9)
	bb.StudsOffsetWorldSpace = Vector3.new(0, 3.6, 0)
	bb.AlwaysOnTop = true
	bb.LightInfluence = 0
	bb.Adornee = goalRoot
	bb.ResetOnSpawn = false
	bb.Parent = player:WaitForChild("PlayerGui")
	local text = Instance.new("TextLabel")
	text.BackgroundTransparency = 1
	text.Size = UDim2.fromScale(1, 0.42)
	text.Font = Enum.Font.FredokaOne
	text.TextScaled = true
	text.TextColor3 = Color3.fromHex("FFF1C9")
	text.Parent = bb
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromHex("3D2516")
	stroke.Thickness = 2.5
	stroke.Parent = text
	local arrow = text:Clone()
	arrow.Text = "▼"
	arrow.TextColor3 = GOLD
	arrow.AnchorPoint = Vector2.new(0.5, 0)
	arrow.Size = UDim2.fromScale(0.4, 0.4)
	arrow.Parent = bb

	local floorY = goalPos.Y - 3
	local conn: RBXScriptConnection
	conn = RunService.RenderStepped:Connect(function()
		local d = ClientState.data
		if goal.Parent == nil or (d and d.hookFacut) then
			conn:Disconnect()
			folder:Destroy()
			bb:Destroy()
			return
		end
		local t = os.clock()
		local ready = goal:GetAttribute("Ready") == true
		text.Text = Locale.t(if ready then "guide_slice" else "guide_go")
		bb.Enabled = not ClientState.busy
		arrow.Position = UDim2.fromScale(0.5, 0.48 + math.sin(t * 5) * 0.07)
		beam.Transparency = 0.95 + math.sin(t * 2) * 0.02

		local from = CellarController.rootPosition(player)
		local flat = if from then (goalPos - from) * Vector3.new(1, 0, 1) else Vector3.zero
		local dist = flat.Magnitude
		local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		if from and hum and hum.FloorMaterial ~= Enum.Material.Air then
			floorY = from.Y - hum.HipHeight - 0.85 -- putin peste podea; nu urca la saritura
		end
		for i, a in arrows do
			-- sagetile curg de la jucator spre raft
			local k = ((i - 1) / ARROWS + t * 0.35) % 1
			local visible = dist > 8 and not ready
			local tr = if visible then 0.25 + math.abs(k - 0.5) * 1.3 else 1
			a.l.Transparency = tr
			a.r.Transparency = tr
			if visible and from then
				local dir = flat.Unit
				local pos = Vector3.new(from.X, floorY, from.Z) + dir * (3 + k * (dist - 6))
				local cf = CFrame.lookAt(pos, pos + dir)
				a.l.CFrame = cf * CFrame.new(-0.33, 0, 0) * CFrame.Angles(0, math.rad(-42), 0)
				a.r.CFrame = cf * CFrame.new(0.33, 0, 0) * CFrame.Angles(0, math.rad(42), 0)
			end
		end
	end)
end

return GuideController
