--!strict
-- HUD artizanal: punga cu bani, hotbar cu baze (etichete de lemn cu previzualizare 3D),
-- notificari pe pergament, banner eveniment, butoane laterale.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Theme = require(Shared.Theme)
local Spring = require(Shared.Modules.Spring)
local ItemsConfig = require(Shared.Config.ItemsConfig)
local EnvironmentConfig = require(Shared.Config.EnvironmentConfig)
local ProductBuilder = require(Shared.Modules.ProductBuilder)
local Types = require(Shared.Types)
local Locale = require(Shared.Locale)

local C = require(script.Parent.Components)
local Layout = require(script.Parent.Layout)
local ClientState = require(script.Parent.Parent.Controllers.ClientState)
local SoundController = require(script.Parent.Parent.Controllers.SoundController)
local MusicController = require(script.Parent.Parent.Controllers.MusicController)

type PlayerData = Types.PlayerData

local player = Players.LocalPlayer

local HUD = {}

local gui: ScreenGui
local moneyLabel: TextLabel
local moneyTag: Frame
local hotbar: Frame
local toastHolder: Frame
local sideBar: Frame
local envBanner: Frame
local envTitle: TextLabel
local envTimer: TextLabel
local slots: { [string]: TextButton } = {}
local sizeSetters: { [string]: (UDim2) -> () } = {}
local shownMoney = 0
local moneySpring = Spring.new(0, 1, 1.4)

------------------------------------------------------------------
-- Previzualizare 3D a unei baze intr-un ViewportFrame
------------------------------------------------------------------
function HUD.viewport(parent: Instance, itemId: string, size: UDim2, pos: UDim2): ViewportFrame
	local vp = Instance.new("ViewportFrame")
	vp.Size = size
	vp.Position = pos
	vp.BackgroundTransparency = 1
	vp.LightColor = Theme.Felinar
	vp.LightDirection = Vector3.new(-1, -1.4, -0.8)
	vp.Ambient = Color3.fromHex("8A7A68")
	vp.ZIndex = 4
	vp.Parent = parent
	local m = ProductBuilder.build(itemId, CFrame.new(), 1)
	m.Parent = vp
	local cam = Instance.new("Camera")
	local _, size3 = m:GetBoundingBox()
	local r = size3.Magnitude
	cam.FieldOfView = 30
	cam.CFrame = CFrame.lookAt(Vector3.new(r * 1.2, r * 1.1, r * 1.9), Vector3.new(0, size3.Y / 2, 0))
	cam.Parent = vp
	vp.CurrentCamera = cam
	return vp
end

------------------------------------------------------------------
-- Notificari
------------------------------------------------------------------
local KIND_COLORS: { [string]: Color3 } = {
	info = Theme.Stejar,
	success = Theme.Salvie,
	error = Color3.fromHex("9C4A3A"),
	rare = Theme.Auriu,
	event = Theme.Noapte,
	alert = Color3.fromHex("C2302A"),
}

function HUD.toast(text: string, kind: string)
	local f = C.parchment(toastHolder, "Toast", UDim2.fromScale(1, 0.22), UDim2.fromScale(0.5, 0.5), nil, true)
	f.LayoutOrder = -math.floor(os.clock() * 100)
	f.AnchorPoint = Vector2.new(0.5, 0)
	local accent = Instance.new("Frame")
	accent.Size = UDim2.fromScale(0.025, 0.7)
	accent.Position = UDim2.fromScale(0.03, 0.15)
	accent.BackgroundColor3 = KIND_COLORS[kind] or Theme.Stejar
	accent.ZIndex = 3
	accent.Parent = f
	C.corner(accent, 0.5)
	C.label(f, text, UDim2.fromScale(0.86, 0.7), UDim2.fromScale(0.08, 0.15), Theme.Cerneala, Theme.FontText)
	C.popIn(f)
	if kind == "error" then
		SoundController.play("Error")
	elseif kind == "alert" then
		SoundController.play("Bell", 1.4)
	elseif kind == "rare" then
		SoundController.play("Crystal")
	end
	task.delay(3.2, function()
		C.popOut(f, function()
			f:Destroy()
		end)
	end)
	-- maxim 4
	local toasts = {}
	for _, ch in toastHolder:GetChildren() do
		if ch:IsA("Frame") then
			table.insert(toasts, ch)
		end
	end
	if #toasts > 4 then
		table.sort(toasts, function(a, b)
			return a.LayoutOrder > b.LayoutOrder
		end)
		toasts[1]:Destroy()
	end
end

------------------------------------------------------------------
-- Hotbar
------------------------------------------------------------------
local function refreshSelection()
	for id, b in slots do
		local sel = ClientState.selectedBase == id
		local stroke = b:FindFirstChild("SelStroke") :: UIStroke?
		if stroke then
			stroke.Transparency = if sel then 0 else 1
		end
		Spring.animate(b, "Position", UDim2.fromScale(b.Position.X.Scale, if sel then 0.38 else 0.5), 0.45, 4)
	end
end

local function rebuildHotbar(data: PlayerData)
	-- ordine stabila: ordinea din config
	local wanted: { string } = {}
	for _, item in ItemsConfig.List do
		if (data.inventarBaze[item.id] or 0) > 0 then
			table.insert(wanted, item.id)
		end
	end
	-- elimina ce nu mai exista
	for id, b in slots do
		if not table.find(wanted, id) then
			b:Destroy()
			slots[id] = nil
			sizeSetters[id] = nil
		end
	end
	local n = #wanted
	local w = math.min(0.125, 1 / math.max(n, 1))
	for i, id in wanted do
		local b = slots[id]
		if not b then
			local nb = Instance.new("TextButton")
			nb.Name = id
			nb.Text = ""
			nb.AutoButtonColor = false
			nb.AnchorPoint = Vector2.new(0.5, 0.5)
			nb.BackgroundColor3 = Theme.Pergament
			nb.Size = UDim2.fromScale(0.9, 0.9)
			nb.ZIndex = 3
			nb.Parent = hotbar
			C.corner(nb, 0.18)
			C.stroke(nb, Theme.StejarInchis, 2.5)
			C.gradient(nb, Color3.fromHex("FFF7E6"), Theme.PergamentInchis)
			C.aspect(nb, 0.9)
			local sel = C.stroke(nb, Theme.Felinar, 4, 1)
			sel.Name = "SelStroke"
			HUD.viewport(nb, id, UDim2.fromScale(0.9, 0.7), UDim2.fromScale(0.05, 0.04))
			local count = C.label(nb, "", UDim2.fromScale(0.5, 0.26), UDim2.fromScale(0.48, 0.72), Theme.Cerneala, Theme.Font)
			count.Name = "Count"
			count.TextXAlignment = Enum.TextXAlignment.Right
			local key = C.label(nb, tostring(i), UDim2.fromScale(0.3, 0.24), UDim2.fromScale(0.06, 0.73), Theme.Cupru, Theme.Font)
			key.Name = "Key"
			key.TextXAlignment = Enum.TextXAlignment.Left
			nb.Position = UDim2.fromScale(0.5, 0.5)
			sizeSetters[id] = C.tactile(nb, function()
				ClientState.select(id)
			end)
			slots[id] = nb
			b = nb
		end
		local btn = b :: TextButton
		btn.Position = UDim2.fromScale(0.5 + w * (i - (n + 1) / 2), btn.Position.Y.Scale)
		local newSize = UDim2.fromScale(math.min(0.12, w * 0.9), 0.9)
		sizeSetters[id](newSize)
		local count = btn:FindFirstChild("Count") :: TextLabel
		count.Text = "x" .. tostring(data.inventarBaze[id])
		local key = btn:FindFirstChild("Key") :: TextLabel
		key.Text = tostring(i)
	end
	refreshSelection()
end

------------------------------------------------------------------
-- Bani
------------------------------------------------------------------
local function setMoney(n: number)
	if n > shownMoney + 0.5 then
		moneyTag.Rotation = -6
		Spring.animate(moneyTag, "Rotation", 0, 0.3, 4)
		SoundController.play("Coin")
	end
	moneySpring:SetTarget(n)
end

------------------------------------------------------------------
-- Butoane laterale (folosite de ferestre)
------------------------------------------------------------------
function HUD.addSideButton(text: string, icon: string, order: number, onClick: () -> ())
	local b = C.button(sideBar, "", UDim2.fromScale(1, 0.145), UDim2.fromScale(0.5, 0.5), onClick, Theme.Stejar)
	b.Name = text
	local pad = b:FindFirstChildOfClass("UIPadding") :: UIPadding
	Layout.bind(function(touch: boolean)
		if touch then
			-- doar simboluri, 3 x 2, sub bani si rang
			b.Text = icon
			b.TextXAlignment = Enum.TextXAlignment.Center
			b.Position = UDim2.fromScale(1 / 6 + ((order - 1) % 3) / 3, 0.25 + ((order - 1) // 3) * 0.5)
			C.resize(b, UDim2.fromScale(0.31, 0.465))
		else
			b.Text = icon .. " " .. text
			b.TextXAlignment = Enum.TextXAlignment.Left
			b.Position = UDim2.fromScale(0.5, 1 / 12 + (order - 1) / 6)
			C.resize(b, UDim2.fromScale(1, 0.145))
		end
		pad.PaddingTop = UDim.new(if touch then 0.14 else 0.18, 0)
		pad.PaddingBottom = pad.PaddingTop
	end)
	return b
end

function HUD.getGui(): ScreenGui
	return gui
end

------------------------------------------------------------------
-- Banner eveniment de mediu
------------------------------------------------------------------
local shownEnv: string? = nil

local function onEnvironment(id: string?)
	if id and id == shownEnv then
		return -- acelasi eveniment, prelungit: se schimba doar cronometrul
	end
	shownEnv = id
	if not id then
		C.popOut(envBanner)
		return
	end
	local def = EnvironmentConfig.ById[id]
	if not def then
		return
	end
	envTitle.Text = Locale.name(def)
	envBanner.BackgroundColor3 = Theme.Pergament
	C.popIn(envBanner)
	HUD.toast(Locale.desc(def), "event")
	SoundController.play("Event")
	task.spawn(function()
		while ClientState.environment == id and envBanner.Visible do
			envTimer.Text = C.formatTime(ClientState.environmentEndsAt - workspace:GetServerTimeNow())
			task.wait(0.5)
		end
	end)
end

function HUD.Init()
	gui = Instance.new("ScreenGui")
	gui.Name = "ArtisanHUD"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = player:WaitForChild("PlayerGui")

	-- Bani (eticheta de lemn agatata)
	moneyTag = C.woodTag(gui, "Money", UDim2.fromScale(0.155, 0.072), UDim2.fromScale(0, 0))
	moneyLabel = C.label(moneyTag, "0", UDim2.fromScale(0.62, 0.7), UDim2.fromScale(0.32, 0.15), Theme.Pergament, Theme.Font)
	moneyLabel.TextXAlignment = Enum.TextXAlignment.Left
	C.label(moneyTag, "💰", UDim2.fromScale(0.24, 0.75), UDim2.fromScale(0.05, 0.12), Theme.Felinar, Theme.Font)

	-- Muzica pornita / oprita
	local music: TextButton
	local function musicIcon()
		music.Text = if MusicController.isMuted() then "🔇" else "🎵"
	end
	music = C.button(gui, "🎵", UDim2.fromScale(0.042, 0.072), UDim2.fromScale(0, 0), function()
		MusicController.toggle()
		musicIcon()
	end, Theme.Stejar)
	C.aspect(music, 1)
	Layout.bind(function(touch: boolean)
		moneyTag.Size = if touch then UDim2.fromScale(0.145, 0.12) else UDim2.fromScale(0.155, 0.072)
		moneyTag.Position = if touch then UDim2.fromScale(0.0875, 0.08) else UDim2.fromScale(0.0975, 0.897)
		C.resize(music, if touch then UDim2.fromScale(0.05, 0.12) else UDim2.fromScale(0.042, 0.072))
		music.Position = if touch then UDim2.fromScale(0.19, 0.08) else UDim2.fromScale(0.204, 0.897)
	end)
	MusicController.onSynced(musicIcon)

	-- Hotbar
	hotbar = Instance.new("Frame")
	hotbar.Name = "Hotbar"
	hotbar.BackgroundTransparency = 1
	hotbar.AnchorPoint = Vector2.new(0.5, 1)
	hotbar.Position = UDim2.fromScale(0.5, 0.985)
	hotbar.Size = UDim2.fromScale(0.6, 0.14)
	hotbar.Parent = gui
	C.aspect(hotbar, 8)
	local hint = C.label(gui, "", UDim2.fromScale(0.4, 0.025), UDim2.fromScale(0.3, 0.825), Theme.Pergament, Theme.FontText)
	hint.ZIndex = 1
	Layout.bind(function(touch: boolean)
		hint.Text = Locale.t(if touch then "hint_place_touch" else "hint_place")
		hint.Size = UDim2.fromScale(0.4, if touch then 0.04 else 0.025)
		hint.Position = UDim2.fromScale(0.3, if touch then 0.81 else 0.825)
	end)

	-- Notificari
	toastHolder = Instance.new("Frame")
	toastHolder.Name = "Toasts"
	toastHolder.BackgroundTransparency = 1
	toastHolder.AnchorPoint = Vector2.new(0.5, 0)
	toastHolder.Position = UDim2.fromScale(0.5, 0.18)
	toastHolder.Size = UDim2.fromScale(0.3, 0.32)
	toastHolder.Parent = gui
	C.aspect(toastHolder, 2.6)
	local list = Instance.new("UIListLayout")
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Padding = UDim.new(0.02, 0)
	list.HorizontalAlignment = Enum.HorizontalAlignment.Center
	list.Parent = toastHolder

	-- Bara laterala
	sideBar = Instance.new("Frame")
	sideBar.Name = "SideBar"
	sideBar.BackgroundTransparency = 1
	sideBar.Parent = gui
	local ratio = C.aspect(sideBar, 1)
	Layout.bind(function(touch: boolean)
		sideBar.AnchorPoint = if touch then Vector2.zero else Vector2.new(0, 1)
		sideBar.Position = if touch then UDim2.fromScale(0.015, 0.245) else UDim2.fromScale(0.02, 0.845)
		sideBar.Size = if touch then UDim2.fromScale(0.2, 0.36) else UDim2.fromScale(0.14, 0.42)
		ratio.AspectRatio = if touch then 1.5 else 0.66
	end)

	-- Banner eveniment
	envBanner = C.parchment(gui, "EnvBanner", UDim2.fromScale(0.24, 0.06), UDim2.fromScale(0.5, 0.045), 5.5)
	envBanner.Visible = false
	envTitle = C.label(envBanner, "", UDim2.fromScale(0.7, 0.7), UDim2.fromScale(0.05, 0.15), Theme.Cerneala, Theme.Font)
	envTimer = C.label(envBanner, "", UDim2.fromScale(0.2, 0.6), UDim2.fromScale(0.76, 0.2), Theme.Cupru, Theme.Font)
end

function HUD.Start()
	ClientState.DataChanged:Connect(function(d: PlayerData)
		setMoney(d.bani)
		rebuildHotbar(d)
	end)
	if ClientState.data then
		setMoney(ClientState.data.bani)
		rebuildHotbar(ClientState.data)
	end
	ClientState.SelectionChanged:Connect(refreshSelection)
	ClientState.Notified:Connect(HUD.toast)
	ClientState.EnvironmentChanged:Connect(onEnvironment)
	if ClientState.environment then
		onEnvironment(ClientState.environment)
	end

	-- numere 1-9 pentru selectie rapida
	UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
		if processed or input.UserInputType ~= Enum.UserInputType.Keyboard then
			return
		end
		local n = input.KeyCode.Value - Enum.KeyCode.One.Value + 1
		if n >= 1 and n <= 9 then
			local d = ClientState.data
			if not d then
				return
			end
			local idx = 0
			for _, item in ItemsConfig.List do
				if (d.inventarBaze[item.id] or 0) > 0 then
					idx += 1
					if idx == n then
						ClientState.select(item.id)
						return
					end
				end
			end
		end
	end)

	-- animatie numar bani
	game:GetService("RunService").RenderStepped:Connect(function(dt: number)
		local v = moneySpring:Step(dt) :: number
		if math.abs(v - shownMoney) >= 0.5 or moneySpring:IsResting(0.5) then
			shownMoney = v
			moneyLabel.Text = C.formatMoney(math.floor(v + 0.5))
		end
	end)
end

return HUD
