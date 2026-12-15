--!strict
-- Ecran de titlu scurt: acopera primele secunde, cat motorul calculeaza luminile din pivnita.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Theme = require(Shared.Theme)
local Spring = require(Shared.Modules.Spring)
local AtmosphereConfig = require(Shared.Config.AtmosphereConfig)
local C = require(script.Parent.Components)

local LoadingScreen = {}

local gui: ScreenGui
local back: Frame
local parts: { TextLabel } = {}

function LoadingScreen.Init()
	gui = Instance.new("ScreenGui")
	gui.Name = "LoadingScreen"
	gui.IgnoreGuiInset = true
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 100
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	back = Instance.new("Frame")
	back.Size = UDim2.fromScale(1, 1)
	back.BackgroundColor3 = Color3.fromHex("24150D")
	back.BorderSizePixel = 0
	back.Active = true
	back.Parent = gui
	parts = {
		C.label(back, "Artisan Cellar", UDim2.fromScale(0.6, 0.12), UDim2.fromScale(0.2, 0.4), Theme.Felinar, Theme.Font),
		C.label(back, "~  ~  ~", UDim2.fromScale(0.2, 0.05), UDim2.fromScale(0.4, 0.54), Theme.Auriu, Theme.Font),
	}
end

function LoadingScreen.Start()
	local player = Players.LocalPlayer
	local char = player.Character or player.CharacterAdded:Wait()
	char:WaitForChild("HumanoidRootPart", 20)
	task.wait(AtmosphereConfig.LoadingTime)
	for _, l in parts do
		Spring.animate(l, "TextTransparency", 1, 1, 1.2)
	end
	Spring.animate(back, "BackgroundTransparency", 1, 1, 0.8, function()
		gui:Destroy()
	end)
	back.Active = false
end

return LoadingScreen
