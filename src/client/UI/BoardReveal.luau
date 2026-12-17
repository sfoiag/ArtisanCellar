--!strict
-- Momentul livrarii unui platou: platoul se roteste pe o pagina mare, cu confetti si plata primita.
-- Tot de aici vine si previzualizarea 3D a unui platou (folosita in fereastra de comenzi).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Theme = require(Shared.Theme)
local Remotes = require(Shared.Remotes)
local Locale = require(Shared.Locale)
local Spring = require(Shared.Modules.Spring)
local BoardBuilder = require(Shared.Modules.BoardBuilder)
local BoardMath = require(Shared.Modules.BoardMath)
local BoardsConfig = require(Shared.Config.BoardsConfig)
local ItemsConfig = require(Shared.Config.ItemsConfig)
local C = require(script.Parent.Components)
local SoundController = require(script.Parent.Parent.Controllers.SoundController)

local BoardReveal = {}

local gui: ScreenGui
local CONFETTI = { Theme.Auriu, Theme.Felinar, Theme.Salvie, Theme.Cupru }

-- camera la unghiul `a` in jurul platoului
local function aim(cam: Camera, a: number, zoom: number)
	cam.CFrame = CFrame.lookAt(Vector3.new(math.sin(a) * 6.4, 4.3, -math.cos(a) * 6.4) / zoom, Vector3.new(0, 0.34, 0))
end

function BoardReveal.viewport(parent: Instance, boardId: string, size: UDim2, pos: UDim2): (ViewportFrame, Camera)
	local vp = Instance.new("ViewportFrame")
	vp.Size = size
	vp.Position = pos
	vp.BackgroundTransparency = 1
	vp.LightColor = Color3.fromHex("FFE3BC")
	vp.LightDirection = Vector3.new(0.7, -1.5, 1)
	vp.Ambient = Color3.fromHex("9A8872")
	vp.ZIndex = 5
	BoardBuilder.build(boardId, CFrame.new(), 1).Parent = vp
	local cam = Instance.new("Camera")
	cam.FieldOfView = 30
	aim(cam, 0.25, 1)
	cam.Parent = vp
	vp.CurrentCamera = cam
	vp.Parent = parent
	return vp, cam
end

local function confetti(center: UDim2)
	for i = 1, 30 do
		local p = Instance.new("Frame")
		p.AnchorPoint = Vector2.new(0.5, 0.5)
		p.Size = UDim2.fromScale(0.009, 0.009)
		p.Position = center
		p.BackgroundColor3 = CONFETTI[i % #CONFETTI + 1]
		p.BorderSizePixel = 0
		p.Parent = gui
		C.aspect(p, 1)
		C.corner(p, if i % 2 == 0 then 0.5 else 0.15)
		local a = i / 30 * math.pi * 2
		local r = 0.22 + math.random() * 0.2
		Spring.animate(p, "Position", center + UDim2.fromScale(math.cos(a) * r, math.sin(a) * r), 0.9, 1.3)
		Spring.animate(p, "Rotation", math.random(-260, 260), 1, 1)
		task.delay(0.8 + math.random() * 0.5, function()
			Spring.animate(p, "BackgroundTransparency", 1, 1, 2, function()
				p:Destroy()
			end)
		end)
	end
end

-- Raze moi in spatele paginii, in culoarea raritatii; se rotesc incet si dispar odata cu ea
local function rays(card: Frame, color: Color3)
	local wheel = Instance.new("Frame")
	wheel.Name = "Rays"
	wheel.AnchorPoint = Vector2.new(0.5, 0.5)
	wheel.Position = UDim2.fromScale(0.5, 0.56)
	wheel.Size = UDim2.fromScale(1.12, 1.12)
	wheel.BackgroundTransparency = 1
	wheel.ZIndex = 0
	wheel.Parent = gui
	C.aspect(wheel, 1)
	for i = 1, 14 do
		local a = i / 14 * 360
		local r = Instance.new("Frame")
		r.AnchorPoint = Vector2.new(0.5, 0.5)
		r.Position = UDim2.fromScale(0.5 + math.cos(math.rad(a)) * 0.25, 0.5 + math.sin(math.rad(a)) * 0.25)
		r.Size = UDim2.fromScale(0.5, if i % 2 == 0 then 0.075 else 0.035)
		r.Rotation = a
		r.BackgroundColor3 = if i % 2 == 0 then color else Theme.Felinar
		r.BorderSizePixel = 0
		r.ZIndex = 0
		r.Parent = wheel
		local g = Instance.new("UIGradient")
		g.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(0.6, 0.65), NumberSequenceKeypoint.new(1, 1) })
		g.Parent = r
	end
	local conn = RunService.RenderStepped:Connect(function(dt: number)
		wheel.Rotation += dt * 14
	end)
	wheel.Destroying:Once(function()
		conn:Disconnect()
	end)
	card.Destroying:Once(function()
		wheel:Destroy()
	end)
end

local function reveal(boardId: string, reward: number)
	local def = BoardsConfig.ById[boardId]
	if not def then
		return
	end
	for _, old in gui:GetChildren() do
		old:Destroy()
	end
	local card = C.parchment(gui, "Reveal", UDim2.fromScale(0.46, 0.58), UDim2.fromScale(0.5, 0.56), 1.25)
	C.label(card, Locale.t("board_done"), UDim2.fromScale(0.8, 0.07), UDim2.fromScale(0.1, 0.05), Theme.Cupru, Theme.Font)
	C.label(card, Locale.name(def), UDim2.fromScale(0.84, 0.11), UDim2.fromScale(0.08, 0.12), ItemsConfig.RarityColors[def.raritate], Theme.FontScris)
	local velvet = Instance.new("Frame")
	velvet.Size = UDim2.fromScale(0.86, 0.5)
	velvet.Position = UDim2.fromScale(0.07, 0.25)
	velvet.BackgroundColor3 = Color3.new(1, 1, 1)
	velvet.ZIndex = 3
	velvet.Parent = card
	C.corner(velvet, 0.06)
	C.stroke(velvet, Theme.Auriu, 2)
	C.gradient(velvet, Color3.fromHex("5C2A2A"), Color3.fromHex("2A1418"))
	local vp, cam = BoardReveal.viewport(velvet, boardId, UDim2.fromScale(1, 1), UDim2.fromScale(0, 0))
	local pay = C.label(card, "", UDim2.fromScale(0.8, 0.11), UDim2.fromScale(0.1, 0.78), Theme.Cerneala, Theme.Font)
	C.label(card, Locale.t("board_bonus", { mult = BoardMath.multiplier(def) }), UDim2.fromScale(0.8, 0.055), UDim2.fromScale(0.1, 0.895), Theme.Salvie, Theme.Font)
	rays(card, ItemsConfig.RarityColors[def.raritate])
	C.popIn(card)
	confetti(card.Position)
	SoundController.play("Victory")
	task.delay(0.35, SoundController.play, "Crystal", 1.1)

	local t0 = os.clock()
	local conn: RBXScriptConnection
	conn = RunService.RenderStepped:Connect(function()
		if not vp:IsDescendantOf(gui) then
			conn:Disconnect()
			return
		end
		local t = os.clock() - t0
		aim(cam, 0.25 + t * 0.7, 1.32)
		-- banii urca pana la suma finala
		pay.Text = `+{C.formatMoney(reward * math.clamp((t - 0.3) / 0.9, 0, 1))} 💰`
	end)
	local closed = false
	local function close()
		if closed then
			return
		end
		closed = true
		C.popOut(card, function()
			local sh = gui:FindFirstChild("Shadow")
			if sh then
				sh:Destroy()
			end
			card:Destroy()
		end)
	end
	local dismiss = Instance.new("TextButton")
	dismiss.BackgroundTransparency = 1
	dismiss.Text = ""
	dismiss.Size = UDim2.fromScale(1, 1)
	dismiss.ZIndex = 20
	dismiss.Parent = card
	dismiss.Activated:Connect(close)
	task.delay(5, function()
		if card.Parent then
			close()
		end
	end)
end

function BoardReveal.Init()
	gui = Instance.new("ScreenGui")
	gui.Name = "BoardReveal"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 9
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	Remotes.event("BoardCrafted").OnClientEvent:Connect(reveal)
end

return BoardReveal
