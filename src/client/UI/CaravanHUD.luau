--!strict
-- Banner dreapta-jos (pe telefon dreapta-sus, jos e butonul de saritura): cat mai e pana soseste Caravana (ceas global). Ultimele secunde pulseaza
-- si ticaie; la 00:00 suna clopotelul si explodeaza confetti aurii.
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Theme = require(Shared.Theme)
local Locale = require(Shared.Locale)
local Spring = require(Shared.Modules.Spring)
local CaravanConfig = require(Shared.Config.CaravanConfig)

local C = require(script.Parent.Components)
local Windows = require(script.Parent.Windows)
local SoundController = require(script.Parent.Parent.Controllers.SoundController)
local VFX = require(script.Parent.Parent.Controllers.VFX)

local CaravanHUD = {}

local gui: ScreenGui
local banner: Frame
local timer: TextLabel
local title: TextLabel
local BASE = UDim2.fromScale(0.19, 0.07)
local CORNER = UDim2.fromScale(0.895, 0.93)
local CORNER_TOUCH = UDim2.fromScale(0.895, 0.045)
local CONFETTI = { Theme.Auriu, Theme.Felinar, Theme.Cupru, Theme.Pergament }

local function burst()
	local up = if banner.Position.Y.Scale > 0.5 then -1 else 1 -- spre interiorul ecranului
	for i = 1, 30 do
		local p = Instance.new("Frame")
		p.AnchorPoint = Vector2.new(0.5, 0.5)
		p.Size = UDim2.fromScale(0.008, 0.008)
		p.Position = banner.Position
		p.BackgroundColor3 = CONFETTI[i % #CONFETTI + 1]
		p.BorderSizePixel = 0
		p.Parent = gui
		C.aspect(p, 1)
		C.corner(p, if i % 2 == 0 then 0.5 else 0.15)
		local a = math.random() * math.pi * 2
		local r = 0.08 + math.random() * 0.14
		Spring.animate(p, "Position", banner.Position + UDim2.fromScale(math.cos(a) * r, up * (0.05 + math.abs(math.sin(a)) * r)), 0.9, 1.6)
		Spring.animate(p, "Rotation", math.random(-260, 260), 1, 1)
		task.delay(0.7 + math.random() * 0.4, function()
			Spring.animate(p, "BackgroundTransparency", 1, 1, 2, function()
				p:Destroy()
			end)
		end)
	end
end

local function pulse(k: number)
	banner.Size = UDim2.fromScale(BASE.X.Scale * k, BASE.Y.Scale * k)
	Spring.animate(banner, "Size", BASE, 0.35, 3.5)
end

local function arrived()
	SoundController.play("Bell")
	task.delay(0.22, SoundController.play, "Bell", 1.26)
	task.delay(0.44, SoundController.play, "Bell", 1.5)
	pulse(1.3)
	burst()
	local wide = UDim2.fromScale(BASE.X.Scale * 1.7, BASE.Y.Scale * 2.4)
	C.ring(gui, banner.Position, BASE, wide, Theme.Auriu, 0.3, 1)
	task.delay(0.16, C.ring, gui, banner.Position, BASE, wide, Theme.Felinar, 0.3, 1)
	-- in piateta: praf la roti si o fantana de scantei deasupra Caravanei
	local village = workspace:FindFirstChild("Village")
	local caravan = village and village:FindFirstChild("Caravan") :: Model?
	local cam = workspace.CurrentCamera
	if caravan and cam and (caravan:GetPivot().Position - cam.CFrame.Position).Magnitude < 160 then
		VFX.arrival(CFrame.new(0, 0.12, 0))
	end
	title.Text = Locale.t("caravan_here")
	task.delay(6, function()
		title.Text = Locale.t("caravan_title")
	end)
end

-- Folosit si la verificari: reda sosirea imediat
CaravanHUD.arrived = arrived

function CaravanHUD.Init()
	gui = Instance.new("ScreenGui")
	gui.Name = "CaravanHUD"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 2
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	banner = C.parchment(gui, "Caravan", BASE, CORNER, 4.6)
	local function place()
		banner.Position = if UserInputService.PreferredInput == Enum.PreferredInput.Touch then CORNER_TOUCH else CORNER
	end
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(place)
	place()
	title = C.label(banner, Locale.t("caravan_title"), UDim2.fromScale(0.56, 0.5), UDim2.fromScale(0.05, 0.25), Theme.Cerneala, Theme.Font)
	title.TextXAlignment = Enum.TextXAlignment.Left
	timer = C.label(banner, "5:00", UDim2.fromScale(0.3, 0.68), UDim2.fromScale(0.65, 0.16), Theme.Cupru, Theme.Font)
	local click = Instance.new("TextButton")
	click.BackgroundTransparency = 1
	click.Text = ""
	click.Size = UDim2.fromScale(1, 1)
	click.ZIndex = 6
	click.Parent = banner
	click.Activated:Connect(function()
		Windows.open("Magazin")
	end)
end

function CaravanHUD.Start()
	ProximityPromptService.PromptTriggered:Connect(function(prompt: ProximityPrompt)
		if prompt.Name == "CaravanPrompt" then
			Windows.open("Magazin")
		end
	end)
	local interval = CaravanConfig.Interval
	local lastLeft = -1
	while true do
		local left = interval - math.floor(workspace:GetServerTimeNow() % interval)
		if left ~= lastLeft then
			if lastLeft ~= -1 and left > lastLeft + 1 then
				arrived()
			elseif left <= CaravanConfig.Warning then
				SoundController.play("Tick", if left <= 5 then 1.35 else 1)
				pulse(if left <= 5 then 1.14 else 1.07)
			end
			timer.Text = string.format("%d:%02d", left // 60, left % 60)
			timer.TextColor3 = if left <= CaravanConfig.Warning then Color3.fromHex("C8860A") else Theme.Cupru
			lastLeft = left
		end
		task.wait(0.1)
	end
end

return CaravanHUD
