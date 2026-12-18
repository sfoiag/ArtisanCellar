--!strict
-- Panou de test, doar in Roblox Studio (in jocul publicat nu apare, iar serverul ignora cererile).
-- Inlocuieste comenzile din chat: intr-un loc nepublicat chatul Roblox nu porneste.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Theme = require(Shared.Theme)
local Remotes = require(Shared.Remotes)
local Locale = require(Shared.Locale)
local EnvironmentConfig = require(Shared.Config.EnvironmentConfig)
local Players = game:GetService("Players")
local C = require(script.Parent.Components)
local Windows = require(script.Parent.Windows)

local DevPanel = {}

local function send(text: string)
	Remotes.event("DevCommand"):FireServer(text)
end

local function render()
	local actions: { { string } } = {
		{ "+5.000 💰", "/bani 5000" },
		{ "+100.000 💰", "/bani 100000" },
		{ "+1.000.000 💰", "/bani 1000000" },
		{ "+100.000.000 💰", "/bani 100000000" },
		{ Locale.t("dev_all"), "/tot" },
		{ Locale.t("dev_ready"), "/gata" },
	}
	for _, e in EnvironmentConfig.List do
		table.insert(actions, { "🌦️ " .. Locale.name(e), "/event " .. e.id })
	end
	local at = Windows.grid(#actions, 2, Windows.bodyHeight() / 5)
	for i, a in actions do
		local f = Windows.card(at(i))
		Windows.smallButton(f, a[1], UDim2.fromScale(0.9, 0.7), UDim2.fromScale(0.05, 0.15), function()
			send(a[2])
		end, if i <= 4 then Theme.Salvie else Theme.Cupru)
	end
end

function DevPanel.Init()
	if RunService:IsStudio() then
		Windows.register("Dev", { title = "dev_title", render = render })
	end
end

function DevPanel.Start()
	if RunService:IsStudio() then
		-- buton separat (bara laterala e plina), la marginea din stanga
		local gui = Instance.new("ScreenGui")
		gui.Name = "DevGui"
		gui.ResetOnSpawn = false
		gui.DisplayOrder = 5
		gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
		local b = C.button(gui, "🛠️ " .. Locale.t("dev_title"), UDim2.fromOffset(96, 34), UDim2.new(0, 8, 0.33, 0), function()
			Windows.open("Dev")
		end, Theme.Cupru)
		b.AnchorPoint = Vector2.new(0, 0.5)
	end
end

return DevPanel
