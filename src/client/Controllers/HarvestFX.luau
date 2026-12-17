--!strict
-- Spectacol la recoltare (client): umflare elastica +20%, spargere in bucati fizice
-- de ceara/lemn cu impuls radial, scantei, camera shake subtil si card de recompensa.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Types = require(Shared.Types)
local Theme = require(Shared.Theme)
local Remotes = require(Shared.Remotes)
local Spring = require(Shared.Modules.Spring)
local ItemsConfig = require(Shared.Config.ItemsConfig)
local MutationsConfig = require(Shared.Config.MutationsConfig)
local DropsConfig = require(Shared.Config.DropsConfig)
local SliceConfig = require(Shared.Config.SliceConfig)
local Locale = require(Shared.Locale)

local ShelfVisuals = require(script.Parent.ShelfVisuals)
local SoundController = require(script.Parent.SoundController)
local VFX = require(script.Parent.VFX)
local C = require(script.Parent.Parent.UI.Components)

type HarvestResult = Types.HarvestResult

local player = Players.LocalPlayer

local HarvestFX = {}

local INFLATE_TIME = 0.35
local shake = 0
local cardGui: ScreenGui

local function findProduct(ownerId: number, uid: string): Model?
	local cellars = workspace:FindFirstChild("Cellars")
	local cellar = cellars and cellars:FindFirstChild("Cellar_" .. ownerId)
	local products = cellar and cellar:FindFirstChild("Products")
	return if products then products:FindFirstChild(uid) :: Model? else nil
end

------------------------------------------------------------------
-- Camera shake subtil
------------------------------------------------------------------
local function bindShake()
	RunService:BindToRenderStep("HarvestShake", Enum.RenderPriority.Camera.Value + 1, function(dt: number)
		if shake <= 0.001 then
			return
		end
		local cam = workspace.CurrentCamera
		if not cam then
			return
		end
		local t = os.clock() * 28
		local s = shake * shake
		cam.CFrame *= CFrame.Angles(math.noise(t, 0) * 0.025 * s, math.noise(0, t) * 0.025 * s, math.noise(t, t) * 0.015 * s)
		shake = math.max(0, shake - dt * 2.2)
	end)
end

------------------------------------------------------------------
-- Spargere
------------------------------------------------------------------
local function shatter(model: Model)
	local root = model:FindFirstChild("Root") :: BasePart?
	if not root then
		return
	end
	local center = root.Position
	local colors: { Color3 } = {}
	local materials: { Enum.Material } = {}
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") and d ~= root and d.Transparency < 0.9 then
			table.insert(colors, d.Color)
			table.insert(materials, d.Material)
			d.Transparency = 1
		end
	end
	if #colors == 0 then
		colors = { Theme.Pergament }
		materials = { Enum.Material.SmoothPlastic }
	end
	local size = root.Size
	local n = math.clamp(math.floor(size.Magnitude * 5), 8, 22)
	for i = 1, n do
		local k = ((i - 1) % #colors) + 1
		local p = Instance.new("Part")
		p.Size = Vector3.new(math.random() * 0.35 + 0.15, math.random() * 0.3 + 0.12, math.random() * 0.35 + 0.15) * math.clamp(size.Magnitude / 2.2, 0.8, 2)
		local offset = Vector3.new((math.random() - 0.5) * size.X, (math.random() - 0.5) * size.Y, (math.random() - 0.5) * size.Z) * 0.6
		p.CFrame = CFrame.new(center + offset) * CFrame.Angles(math.random() * 6, math.random() * 6, math.random() * 6)
		p.Color = colors[k]
		p.Material = materials[k]
		p.CanCollide = true
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		p.Parent = workspace
		local dir = (offset + Vector3.new(0, 0.4, 0)).Unit
		p.AssemblyLinearVelocity = dir * (14 + math.random() * 10) + Vector3.new(0, 10, 0)
		p.AssemblyAngularVelocity = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 20
		task.delay(1.4 + math.random() * 0.6, function()
			if p.Parent then
				Spring.animate(p, "Size", Vector3.one * 0.01, 1, 3)
			end
		end)
		Debris:AddItem(p, 2.6)
	end

	-- explozie de scantei calde
	local att = Instance.new("Attachment")
	att.WorldPosition = center
	att.Parent = workspace.Terrain
	local e = Instance.new("ParticleEmitter")
	e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	e.Color = ColorSequence.new(Theme.Felinar, Color3.fromHex("FFF1C9"))
	e.LightEmission = 1
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.4), NumberSequenceKeypoint.new(1, 0) })
	e.Lifetime = NumberRange.new(0.6, 1.2)
	e.Speed = NumberRange.new(8, 16)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Drag = 4
	e.Rate = 0
	e.Parent = att
	e:Emit(40)

	Debris:AddItem(att, 2)
end

-- Hitstop: o clipa inghetata, alb stralucitor, inainte de spargere
local function hitstop(model: Model)
	local flash = Instance.new("Highlight")
	flash.FillColor = Color3.fromHex("FFF3C4")
	flash.FillTransparency = 0.1
	flash.OutlineColor = Color3.fromHex("FFC531")
	flash.DepthMode = Enum.HighlightDepthMode.Occluded
	flash.Parent = model
	SoundController.playAt("Crystal", model:GetPivot().Position, 1.3)
	VFX.gather(model:GetPivot().Position, 2, SliceConfig.Hitstop, VFX.Gold)
	task.wait(SliceConfig.Hitstop)
	flash:Destroy()
end

local function playFX(ownerId: number, uid: string, isMine: boolean, perfect: boolean)
	local model = findProduct(ownerId, uid)
	if not model then
		return
	end
	ShelfVisuals.inflate(model, INFLATE_TIME)
	SoundController.playAt("Pop", model:GetPivot().Position, 1.2)
	task.delay(INFLATE_TIME, function()
		if perfect then
			hitstop(model)
		end
		shatter(model)
		if perfect then
			VFX.burst(model:GetPivot().Position, 2.2, VFX.Gold, 1.4)
		end
		SoundController.playAt("Harvest", model:GetPivot().Position)
		if isMine then
			local char = player.Character
			local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
			if hrp and (hrp.Position - model:GetPivot().Position).Magnitude < 25 then
				shake = if perfect then 1.25 else 0.9
			end
		end
	end)
end

------------------------------------------------------------------
-- Card de recompensa (pergament care sare jucaus)
------------------------------------------------------------------
local DROP_NAMES: { [string]: string } = {}
local DROP_COLORS: { [string]: Color3 } = {}
for _, d in DropsConfig.List do
	DROP_NAMES[d.id] = Locale.name(d)
	DROP_COLORS[d.id] = d.culoare:Lerp(Theme.StejarInchis, 0.55) -- citibil pe pergament
end

DROP_NAMES.DarulMaestrului = Locale.t("drop_bonus")
DROP_COLORS.DarulMaestrului = Theme.Auriu:Lerp(Theme.StejarInchis, 0.4)

local function showCard(r: HarvestResult)
	local def = ItemsConfig.ById[r.itemId]
	if not def then
		return
	end
	local card = C.parchment(cardGui, "RewardCard", UDim2.fromScale(0.24, 0.34), UDim2.fromScale(0.5, 1.3), 0.78)

	C.label(card, if r.perfect then Locale.t("card_perfect", { mult = SliceConfig.ValueBonus }) else Locale.t("card_title"), UDim2.fromScale(0.8, 0.1), UDim2.fromScale(0.1, 0.04), Theme.Cupru, Theme.Font)
	local HUD = require(script.Parent.Parent.UI.HUD) :: any
	HUD.viewport(card, r.itemId, UDim2.fromScale(0.6, 0.34), UDim2.fromScale(0.2, 0.13))
	C.label(card, Locale.name(def), UDim2.fromScale(0.86, 0.1), UDim2.fromScale(0.07, 0.48), ItemsConfig.RarityColors[def.raritate], Theme.Font)

	local tags = {}
	if r.marimeMultiplicator >= MutationsConfig.Gigant.scalaMin then
		table.insert(tags, Locale.t("giant_tag", { scale = r.marimeMultiplicator }))
	end
	for _, id in r.mutatii do
		local m = MutationsConfig.ById[id]
		if m then
			table.insert(tags, `{Locale.name(m)} (x{m.multiplicator})`)
		end
	end
	C.label(card, table.concat(tags, " · "), UDim2.fromScale(0.86, 0.07), UDim2.fromScale(0.07, 0.585), Theme.Salvie, Theme.FontText)
	C.label(card, Locale.t("card_value", { value = C.formatMoney(r.valoare) }), UDim2.fromScale(0.86, 0.09), UDim2.fromScale(0.07, 0.66), Theme.Cerneala, Theme.Font)

	local y = 0.77
	for _, d in r.drops do
		local text = DROP_NAMES[d.tip] or d.tip
		if d.itemId then
			local it = ItemsConfig.ById[d.itemId]
			text ..= ": " .. (if it then Locale.name(it) else d.itemId)
		elseif d.valoare and d.tip ~= "FragmentUnealta" then
			text ..= ` +{C.formatMoney(d.valoare)} 💰`
		end
		C.label(card, "• " .. text, UDim2.fromScale(0.86, 0.065), UDim2.fromScale(0.07, y), DROP_COLORS[d.tip] or Theme.Cupru, Theme.Font)
		y += 0.07
	end
	if #r.drops > 0 then
		SoundController.play("Crystal", 1.2)
	end
	SoundController.play("Coin")

	-- sare jucaus de jos, cu rotatie elastica
	card.Rotation = -12
	Spring.animate(card, "Position", UDim2.fromScale(0.5, 0.48), 0.45, 2.2)
	Spring.animate(card, "Rotation", 0, 0.3, 2)
	local dismiss = Instance.new("TextButton")
	dismiss.BackgroundTransparency = 1
	dismiss.Text = ""
	dismiss.Size = UDim2.fromScale(1, 1)
	dismiss.ZIndex = 20
	dismiss.Parent = card
	local gone = false
	local function close()
		if gone then
			return
		end
		gone = true
		Spring.animate(card, "Position", UDim2.fromScale(0.5, 1.4), 0.8, 2.5)
		Spring.animate(card, "Rotation", 10, 0.8, 2)
		task.delay(0.8, function()
			local sh = cardGui:FindFirstChild("Shadow")
			if sh then
				sh:Destroy()
			end
			card:Destroy()
		end)
	end
	dismiss.Activated:Connect(close)
	task.delay(3.2 + #r.drops * 0.6, close)
end

function HarvestFX.Start()
	cardGui = Instance.new("ScreenGui")
	cardGui.Name = "RewardCards"
	cardGui.ResetOnSpawn = false
	cardGui.DisplayOrder = 5
	cardGui.Parent = player:WaitForChild("PlayerGui")
	bindShake()

	Remotes.event("HarvestFX").OnClientEvent:Connect(function(ownerId: number, uid: string, perfect: boolean)
		playFX(ownerId, uid, ownerId == player.UserId, perfect == true)
	end)
	Remotes.event("HarvestResult").OnClientEvent:Connect(function(r: HarvestResult)
		task.delay(INFLATE_TIME + 0.15, showCard, r)
	end)
end

return HarvestFX
