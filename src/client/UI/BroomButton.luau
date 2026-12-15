--!strict
-- Butonul de matura apare doar cand ai un vizitator in propria pivnita (sau tasta F).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared.Remotes)
local Locale = require(Shared.Locale)
local C = require(script.Parent.Components)
local CellarController = require(script.Parent.Parent.Controllers.CellarController)
local SoundController = require(script.Parent.Parent.Controllers.SoundController)

local BroomButton = {}
local button: TextButton

local function swing()
	if button.Visible then
		SoundController.play("Broom")
		Remotes.event("BroomSwing"):FireServer()
	end
end

function BroomButton.Init()
	local gui = Instance.new("ScreenGui")
	gui.Name = "Broom"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 4
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	button = C.button(gui, "🧹 " .. Locale.t("btn_broom") .. " [F]", UDim2.fromScale(0.15, 0.085), UDim2.fromScale(0.9, 0.55), swing, Color3.fromHex("9C4A3A"))
	button.Visible = false
end

function BroomButton.Start()
	UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
		if not processed and input.KeyCode == Enum.KeyCode.F then
			swing()
		end
	end)
	while true do
		button.Visible = CellarController.intruder() ~= nil
		task.wait(0.25)
	end
end

return BroomButton
