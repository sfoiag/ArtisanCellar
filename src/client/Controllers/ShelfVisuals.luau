--!strict
-- Vizualuri "vii" pentru produsele de pe rafturi (doar client):
-- cadere + squish & bounce elastic, respiratie organica aproape de maturare,
-- scantei calde, eticheta de pergament care apare doar cand te apropii / e gata.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Theme = require(Shared.Theme)
local Spring = require(Shared.Modules.Spring)
local ItemsConfig = require(Shared.Config.ItemsConfig)
local GameConfig = require(Shared.Config.GameConfig)
local MutationsConfig = require(Shared.Config.MutationsConfig)
local Signal = require(Shared.Modules.Signal)
local Locale = require(Shared.Locale)

local SoundController = require(script.Parent.SoundController)
local Components = require(script.Parent.Parent.UI.Components)

local player = Players.LocalPlayer

local ShelfVisuals = {
	RigAdded = Signal.new() :: Signal.Signal<any>,
	RigRemoving = Signal.new() :: Signal.Signal<any>,
}

type PartInfo = { part: BasePart, rel: CFrame, size: Vector3, axes: { Vector3 } }
export type Rig = {
	model: Model,
	root: BasePart,
	baseCF: CFrame,
	rootSize: Vector3,
	parts: { PartInfo },
	scale: Spring.Spring,
	falling: boolean,
	fallY: number,
	fallV: number,
	extraScale: number, -- pentru umflare la recoltare
	breathing: boolean,
	growth: number, -- creste cu maturarea
	sparkles: ParticleEmitter?,
	glow: PointLight?,
	billboard: BillboardGui?,
	labelSize: Spring.Spring,
	refs: { [string]: GuiObject },
	phase: number,
	dirty: boolean,
}

local rigs: { [Model]: Rig } = {}

------------------------------------------------------------------
-- Rig: transformare non-uniforma ancorata la baza
------------------------------------------------------------------
local function buildRig(model: Model): Rig?
	local root = model:FindFirstChild("Root") :: BasePart?
	if not root then
		return nil
	end
	local parts: { PartInfo } = {}
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") and d ~= root then
			local rel = root.CFrame:ToObjectSpace(d.CFrame)
			table.insert(parts, {
				part = d,
				rel = rel,
				size = d.Size,
				axes = { rel.RightVector, rel.UpVector, -rel.LookVector },
			})
		end
	end
	local rig: Rig = {
		model = model,
		root = root,
		baseCF = root.CFrame,
		rootSize = root.Size,
		parts = parts,
		scale = Spring.new(Vector3.one, 0.32, 3.2),
		falling = false,
		fallY = 0,
		fallV = 0,
		extraScale = 1,
		breathing = false,
		growth = 1,
		sparkles = nil,
		glow = nil,
		billboard = nil,
		labelSize = Spring.new(0, 0.55, 3.5),
		refs = {},
		phase = math.random() * math.pi * 2,
		dirty = false,
	}
	return rig
end

local function applyRig(rig: Rig, s: Vector3, yOff: number)
	local bottom = -rig.rootSize.Y / 2
	local rootCF = rig.baseCF * CFrame.new(0, yOff, 0)
	for _, info in rig.parts do
		local p = info.rel.Position
		local np = Vector3.new(p.X * s.X, (p.Y - bottom) * s.Y + bottom, p.Z * s.Z)
		local ax = info.axes
		local lx = math.abs(ax[1].X) * s.X + math.abs(ax[1].Y) * s.Y + math.abs(ax[1].Z) * s.Z
		local ly = math.abs(ax[2].X) * s.X + math.abs(ax[2].Y) * s.Y + math.abs(ax[2].Z) * s.Z
		local lz = math.abs(ax[3].X) * s.X + math.abs(ax[3].Y) * s.Y + math.abs(ax[3].Z) * s.Z
		info.part.Size = Vector3.new(info.size.X * lx, info.size.Y * ly, info.size.Z * lz)
		info.part.CFrame = rootCF * CFrame.new(np) * info.rel.Rotation
	end
end

------------------------------------------------------------------
-- Eticheta de pergament
------------------------------------------------------------------
local function buildLabel(rig: Rig)
	local itemId = rig.model:GetAttribute("ItemId") :: string
	local def = ItemsConfig.ById[itemId]
	if not def then
		return
	end
	-- Placuta crem cu chenar de nuc si alama (fara CanvasGroup: se randa goala in BillboardGui)
	local bb = Instance.new("BillboardGui")
	bb.Name = "ProductLabel"
	bb.Size = UDim2.fromScale(0, 0)
	bb.StudsOffsetWorldSpace = Vector3.new(0, rig.rootSize.Y / 2 + 1.1, 0)
	bb.LightInfluence = 0
	bb.AlwaysOnTop = false
	bb.MaxDistance = 45
	bb.Adornee = rig.root
	bb.ResetOnSpawn = false
	bb.Enabled = false

	local plate = Instance.new("Frame")
	plate.Name = "Plate"
	plate.Size = UDim2.fromScale(1, 1)
	plate.BackgroundColor3 = Color3.fromHex("FBF4E4")
	plate.BorderSizePixel = 0
	plate.Parent = bb
	Components.corner(plate, 0.16)
	local outer = Components.stroke(plate, Color3.fromHex("4A2E1C"), 2.5)
	outer.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	Components.gradient(plate, Color3.fromHex("FFFBF2"), Color3.fromHex("EFE2C6"))

	local inner = Instance.new("Frame")
	inner.BackgroundTransparency = 1
	inner.Size = UDim2.fromScale(0.95, 0.86)
	inner.Position = UDim2.fromScale(0.025, 0.07)
	inner.Parent = plate
	Components.corner(inner, 0.14)
	Components.stroke(inner, Color3.fromHex("B08D57"), 1.2, 0.2)

	local name = Instance.new("TextLabel")
	name.BackgroundTransparency = 1
	name.Size = UDim2.fromScale(0.9, 0.34)
	name.Position = UDim2.fromScale(0.05, 0.08)
	name.Text = Locale.name(def)
	name.Font = Enum.Font.GothamBold
	name.TextScaled = true
	name.TextColor3 = Color3.fromHex("3D2516")
	name.Parent = plate

	local mut = Instance.new("TextLabel")
	mut.BackgroundTransparency = 1
	mut.Size = UDim2.fromScale(0.9, 0.17)
	mut.Position = UDim2.fromScale(0.05, 0.42)
	mut.Text = Locale.rarity(def.raritate)
	mut.Font = Enum.Font.GothamMedium
	mut.TextScaled = true
	mut.TextColor3 = ItemsConfig.RarityColors[def.raritate]
	mut.Parent = plate

	local barBg = Instance.new("Frame")
	barBg.Size = UDim2.fromScale(0.84, 0.11)
	barBg.Position = UDim2.fromScale(0.08, 0.63)
	barBg.BackgroundColor3 = Color3.fromHex("E2D3B2")
	barBg.BorderSizePixel = 0
	barBg.Parent = plate
	Components.corner(barBg, 0.5)
	local bar = Instance.new("Frame")
	bar.Size = UDim2.fromScale(0, 1)
	bar.BackgroundColor3 = Color3.fromHex("6F8A55")
	bar.BorderSizePixel = 0
	bar.Parent = barBg
	Components.corner(bar, 0.5)

	local timeLbl = Instance.new("TextLabel")
	timeLbl.BackgroundTransparency = 1
	timeLbl.Size = UDim2.fromScale(0.9, 0.16)
	timeLbl.Position = UDim2.fromScale(0.05, 0.77)
	timeLbl.Font = Enum.Font.GothamMedium
	timeLbl.TextScaled = true
	timeLbl.RichText = true
	timeLbl.TextColor3 = Color3.fromHex("5A3A24")
	timeLbl.Parent = plate

	bb.Parent = player:WaitForChild("PlayerGui")
	rig.billboard = bb
	rig.refs = { name = name, mut = mut, bar = bar, time = timeLbl, paper = plate }
end

local function updateLabel(rig: Rig)
	local refs = rig.refs
	if not refs.bar then
		return
	end
	local itemId = rig.model:GetAttribute("ItemId") :: string
	local def = ItemsConfig.ById[itemId]
	local progress = (rig.model:GetAttribute("Progress") :: number?) or 0
	local ready = rig.model:GetAttribute("Ready") == true
	local speed = (rig.model:GetAttribute("Speed") :: number?) or 1
	local bar = refs.bar :: Frame
	Spring.animate(bar, "Size", UDim2.fromScale(progress, 1), 1, 3)
	bar.BackgroundColor3 = if ready then Color3.fromHex("D4A537") else Color3.fromHex("6F8A55")
	local t = refs.time :: TextLabel
	if ready then
		t.Text = Locale.t("label_ready")
	elseif def then
		t.Text = "⏳ " .. Components.formatTime((1 - progress) * def.timpMaturare / math.max(speed, 0.01))
	end
	local mutStr = (rig.model:GetAttribute("Mutations") :: string?) or ""
	local names = {}
	if rig.model:GetAttribute("Giant") then
		table.insert(names, Locale.t("giant_tag", { scale = rig.model:GetAttribute("Scale") }))
	end
	for id in string.gmatch(mutStr, "[^,]+") do
		local m = MutationsConfig.ById[id]
		if m then
			table.insert(names, Locale.name(m))
		end
	end
	local mutLbl = refs.mut :: TextLabel
	if #names > 0 then
		mutLbl.Text = "• " .. table.concat(names, " · ") .. " •"
		mutLbl.TextColor3 = Color3.fromHex("8A5A12")
	elseif def then
		mutLbl.Text = Locale.rarity(def.raritate)
		mutLbl.TextColor3 = ItemsConfig.RarityColors[def.raritate]
	end
end

------------------------------------------------------------------
-- Scantei calde
------------------------------------------------------------------
local function ensureSparkles(rig: Rig)
	if rig.sparkles then
		return
	end
	local e = Instance.new("ParticleEmitter")
	e.Name = "WarmSparks"
	e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	e.Color = ColorSequence.new(Theme.Felinar, Color3.fromHex("FFE7B0"))
	e.LightEmission = 1
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.05), NumberSequenceKeypoint.new(0.3, 0.22), NumberSequenceKeypoint.new(1, 0) })
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.2, 0.1), NumberSequenceKeypoint.new(1, 1) })
	e.Lifetime = NumberRange.new(1, 2)
	e.Speed = NumberRange.new(0.4, 1.2)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Acceleration = Vector3.new(0, 0.8, 0)
	e.Drag = 1.5
	e.Rate = 3
	e.Shape = Enum.ParticleEmitterShape.Box
	e.Parent = rig.root
	rig.sparkles = e
end

local function updateState(rig: Rig)
	local progress = (rig.model:GetAttribute("Progress") :: number?) or 0
	local ready = rig.model:GetAttribute("Ready") == true
	local growth = GameConfig.GrowthStart + (1 - GameConfig.GrowthStart) * progress
	if math.abs(growth - rig.growth) > 0.002 or (ready and growth ~= rig.growth) then
		rig.growth = growth
		rig.dirty = true
	end
	local wasBreathing = rig.breathing
	rig.breathing = progress >= GameConfig.SparkleThreshold
	if rig.breathing then
		ensureSparkles(rig)
		local sp = rig.sparkles :: ParticleEmitter
		sp.Rate = if ready then 9 else 3
		if ready and not wasBreathing then
			SoundController.playAt("Crystal", rig.root.Position, 0.8)
		end
	elseif rig.sparkles then
		rig.sparkles.Rate = 0
	end
	updateLabel(rig)
end

------------------------------------------------------------------
-- Ciclu de viata rig
------------------------------------------------------------------
local function startDrop(rig: Rig)
	rig.falling = true
	rig.fallY = 5
	rig.fallV = 0
	applyRig(rig, Vector3.one, rig.fallY)
end

local function onProductAdded(model: Model)
	if rigs[model] then
		return
	end
	local rig = buildRig(model)
	if not rig then
		return
	end
	rigs[model] = rig
	buildLabel(rig)
	updateState(rig)

	local placedAt = model:GetAttribute("PlacedAt") :: number?
	if placedAt and workspace:GetServerTimeNow() - placedAt < 2.5 then
		startDrop(rig)
	end

	model:GetAttributeChangedSignal("Progress"):Connect(function()
		updateState(rig)
	end)
	model:GetAttributeChangedSignal("Mutations"):Connect(function()
		updateLabel(rig)
	end)
	model:GetAttributeChangedSignal("Speed"):Connect(function()
		updateLabel(rig)
	end)
	model.AncestryChanged:Connect(function()
		if not model:IsDescendantOf(workspace) then
			ShelfVisuals.RigRemoving:Fire(rig)
			if rig.billboard then
				rig.billboard:Destroy()
			end
			rigs[model] = nil
		end
	end)
	ShelfVisuals.RigAdded:Fire(rig)
end

function ShelfVisuals.getRig(model: Model): Rig?
	return rigs[model]
end

function ShelfVisuals.getRigs(): { [Model]: Rig }
	return rigs
end

-- Impuls elastic (ex. la click pe produs care nu e gata)
function ShelfVisuals.wobble(model: Model)
	local rig = rigs[model]
	if rig then
		rig.scale:Impulse(Vector3.new(1.4, -1.6, 1.4))
		rig.dirty = true
	end
end

-- Umflare rapida +20% (inainte de spargere la recoltare)
function ShelfVisuals.inflate(model: Model, duration: number)
	local rig = rigs[model]
	if not rig then
		return
	end
	rig.scale.Frequency = 5
	rig.scale.Damping = 0.25
	rig.scale:SetTarget(Vector3.one * 1.2)
	rig.dirty = true
	task.delay(duration, function()
		rig.scale:SetTarget(Vector3.one)
		rig.scale.Frequency = 3.2
		rig.scale.Damping = 0.32
	end)
end

------------------------------------------------------------------
-- Bucla de randare
------------------------------------------------------------------
local GRAVITY = 70
local LABEL_DIST = 12

local function step(dt: number)
	local t = os.clock()
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local myPos = if hrp then hrp.Position else nil
	local cam = workspace.CurrentCamera
	local camPos = if cam then cam.CFrame.Position else Vector3.zero

	-- o singura eticheta completa (cel mai apropiat produs), ca sa nu se suprapuna
	local nearest: Model? = nil
	if myPos then
		local best = LABEL_DIST
		for model, rig in rigs do
			local d = (myPos - rig.baseCF.Position).Magnitude
			if d < best then
				best = d
				nearest = model
			end
		end
	end

	for model, rig in rigs do
		local dist = (rig.baseCF.Position - camPos).Magnitude
		if dist > 120 then
			continue
		end
		local yOff = 0
		if rig.falling then
			rig.fallV -= GRAVITY * dt
			rig.fallY += rig.fallV * dt
			if rig.fallY <= 0 then
				rig.fallY = 0
				rig.falling = false
				-- squish: X/Z +15%, Y -15%, apoi revine oscilant
				rig.scale:SetPosition(Vector3.new(1.15, 0.85, 1.15))
				rig.scale:Impulse(Vector3.new(-0.6, 1.2, -0.6))
				SoundController.playAt("Place", rig.root.Position)
			end
			yOff = rig.fallY
		end

		local s = rig.scale:Step(dt) :: Vector3
		local animating = rig.falling or not rig.scale:IsResting(0.002)
		if rig.breathing then
			local b = math.sin(t * 2.1 + rig.phase) * 0.025
			s = Vector3.new(s.X * (1 + b * 0.6), s.Y * (1 - b * 0.3 + b), s.Z * (1 + b * 0.6))
			animating = true
		end
		if animating or rig.dirty then
			applyRig(rig, s * rig.growth, yOff)
			rig.dirty = animating
		end

		-- eticheta: apare doar aproape sau cand e gata
		if rig.billboard then
			local ready = model:GetAttribute("Ready") == true
			local d = if myPos then (myPos - rig.baseCF.Position).Magnitude else math.huge
			local show = model == nearest or (ready and d >= LABEL_DIST and d < 30)
			rig.labelSize:SetTarget(if show then 1 else 0)
			local ls = math.max(0, rig.labelSize:Step(dt) :: number)
			local bb = rig.billboard
			bb.Enabled = ls > 0.03
			if bb.Enabled then
				bb.Size = UDim2.fromScale(3.2 * ls, 1.3 * ls)
			end
		end
	end
end

function ShelfVisuals.Start()
	local cellars = workspace:WaitForChild("Cellars")
	local function consider(inst: Instance)
		if inst:IsA("Model") and inst:GetAttribute("Uid") ~= nil then
			task.defer(onProductAdded, inst)
		end
	end
	for _, d in cellars:GetDescendants() do
		consider(d)
	end
	cellars.DescendantAdded:Connect(consider)
	RunService.RenderStepped:Connect(step)
end

return ShelfVisuals
