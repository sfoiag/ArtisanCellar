--!strict
-- Panglica animata pentru tot serverul: mutatii uriase si retete pierdute (pe rand, in coada).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Theme = require(Shared.Theme)
local Remotes = require(Shared.Remotes)
local Locale = require(Shared.Locale)
local Spring = require(Shared.Modules.Spring)
local C = require(script.Parent.Components)
local SoundController = require(script.Parent.Parent.Controllers.SoundController)

local GlobalAnnouncement = {}

local Y = 0.205
local gui: ScreenGui
local queue: { string } = {}
local showing = false

-- numele jucatorilor intra intr-un text RichText
local function escape(s: string): string
	local out = string.gsub(s, "[&<>]", { ["&"] = "&amp;", ["<"] = "&lt;", [">"] = "&gt;" })
	return out
end

local function drain()
	showing = true
	while #queue > 0 do
		local text = table.remove(queue, 1) :: string
		local f = C.woodTag(gui, "Ribbon", UDim2.fromScale(0.46, 0.07), UDim2.fromScale(-0.4, Y))
		C.aspect(f, 11)
		C.label(f, text, UDim2.fromScale(0.92, 0.62), UDim2.fromScale(0.04, 0.19), Theme.Pergament, Theme.Font)
		SoundController.play("Victory")
		Spring.animate(f, "Position", UDim2.fromScale(0.5, Y), 0.6, 1.6)
		task.wait(4.5)
		Spring.animate(f, "Position", UDim2.fromScale(1.4, Y), 1, 1.6)
		task.wait(0.8)
		f:Destroy()
	end
	showing = false
end

function GlobalAnnouncement.Init()
	gui = Instance.new("ScreenGui")
	gui.Name = "GlobalAnnouncement"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 6
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	Remotes.event("GlobalAnnounce").OnClientEvent:Connect(function(key: string, args: { [string]: any })
		if type(args.name) == "string" then
			args.name = escape(args.name)
		end
		table.insert(queue, Locale.t(key, args))
		if not showing then
			task.spawn(drain)
		end
	end)
end

return GlobalAnnouncement
