--!strict
-- Taietura perfecta: un arc cu ac rapid si o zona aurie. Clientul trimite doar momentul opririi;
-- serverul decide rezultatul (aceeasi formula, modulul Slice).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Theme = require(Shared.Theme)
local Remotes = require(Shared.Remotes)
local Locale = require(Shared.Locale)
local Spring = require(Shared.Modules.Spring)
local Slice = require(Shared.Modules.Slice)
local SliceConfig = require(Shared.Config.SliceConfig)

local C = require(script.Parent.Components)
local ClientState = require(script.Parent.Parent.Controllers.ClientState)
local SoundController = require(script.Parent.Parent.Controllers.SoundController)

local SliceMinigame = {}

local gui: ScreenGui
local GOLD = Color3.fromHex("FFC531")

-- punct pe arc: pos 0..1 de la stanga la dreapta
local function arcPoint(pos: number, radius: number): (UDim2, number)
	local a = math.pi * (1 - pos)
	return UDim2.fromScale(0.5 + math.cos(a) * radius, 0.72 - math.sin(a) * radius), 90 - math.deg(a)
end

-- Explozie aurie exact unde s-a oprit acul: inele, dare de lumina si scantei in evantai
local function goldBurst(dial: Frame, at: UDim2)
	C.ring(dial, at, UDim2.fromScale(0.05, 0.05), UDim2.fromScale(0.55, 0.55), GOLD, 0.5, 10)
	task.delay(0.08, C.ring, dial, at, UDim2.fromScale(0.05, 0.05), UDim2.fromScale(0.9, 0.9), Color3.fromHex("FFF3CF"), 0.5, 10)
	for i = 1, 20 do
		local a = i / 20 * math.pi * 2 + math.random() * 0.2
		local long = i % 2 == 0
		local s = Instance.new("Frame")
		s.AnchorPoint = Vector2.new(0.5, 0.5)
		s.Position = at
		s.Size = UDim2.fromScale(if long then 0.11 else 0.035, if long then 0.012 else 0.035)
		s.Rotation = math.deg(a)
		s.BackgroundColor3 = if i % 3 == 0 then Color3.fromHex("FFF3CF") else GOLD
		s.BorderSizePixel = 0
		s.ZIndex = 11
		s.Parent = dial
		C.corner(s, 0.5)
		local r = (if long then 0.34 else 0.24) + math.random() * 0.1
		Spring.animate(s, "Position", at + UDim2.fromScale(math.cos(a) * r, math.sin(a) * r), 1, 2.4)
		task.delay(0.12, function()
			Spring.animate(s, "Size", UDim2.fromScale(0, 0), 1, 1.6, function()
				s:Destroy()
			end)
		end)
	end
end

local function play(uid: string, goldStart: number, goldSize: number)
	ClientState.busy = true
	local board = C.parchment(gui, "Slice", UDim2.fromScale(0.34, 0.4), UDim2.fromScale(0.5, 0.6), 1.35)
	local dial = Instance.new("Frame")
	dial.BackgroundTransparency = 1
	dial.AnchorPoint = Vector2.new(0.5, 0.5)
	dial.Position = UDim2.fromScale(0.5, 0.56)
	dial.Size = UDim2.fromScale(0.95, 0.95)
	dial.ZIndex = 3
	dial.Parent = board
	C.aspect(dial, 1)

	local n = SliceConfig.Segments
	for i = 1, n do
		local mid = (i - 0.5) / n
		local gold = mid > goldStart and mid < goldStart + goldSize
		local s = Instance.new("Frame")
		s.AnchorPoint = Vector2.new(0.5, 0.5)
		local pos, rot = arcPoint(mid, 0.42)
		s.Position = pos
		s.Rotation = rot
		s.Size = UDim2.fromScale(0.036, if gold then 0.13 else 0.085)
		s.BackgroundColor3 = if gold then GOLD else Theme.Stejar
		s.BorderSizePixel = 0
		s.ZIndex = if gold then 5 else 4
		s.Parent = dial
	end
	local needle = Instance.new("Frame")
	needle.AnchorPoint = Vector2.new(0.5, 0.5)
	needle.Size = UDim2.fromScale(0.022, 0.46)
	needle.BackgroundColor3 = Color3.fromHex("B8332A")
	needle.BorderSizePixel = 0
	needle.ZIndex = 7
	needle.Parent = dial
	C.corner(needle, 0.5)
	local hub = Instance.new("Frame")
	hub.AnchorPoint = Vector2.new(0.5, 0.5)
	hub.Position = UDim2.fromScale(0.5, 0.72)
	hub.Size = UDim2.fromScale(0.09, 0.09)
	hub.BackgroundColor3 = Theme.Auriu
	hub.ZIndex = 8
	hub.Parent = dial
	C.corner(hub, 0.5)
	C.stroke(hub, Theme.StejarInchis, 2)
	local text = C.label(board, Locale.t("slice_hint"), UDim2.fromScale(0.86, 0.14), UDim2.fromScale(0.07, 0.8), Theme.Cerneala, Theme.Font)
	text.ZIndex = 9

	local function setNeedle(pos: number)
		local p, rot = arcPoint(pos, 0.25)
		needle.Position = p
		needle.Rotation = rot
	end
	setNeedle(0)
	C.popIn(board)

	local start = os.clock() + SliceConfig.LeadIn
	local stopped = false
	local inputConn: RBXScriptConnection
	local stepConn: RBXScriptConnection

	local function stop(t: number?)
		if stopped then
			return
		end
		stopped = true
		inputConn:Disconnect()
		stepConn:Disconnect()
		Remotes.event("SliceStop"):FireServer(uid, t or -1)
		local key, color = "slice_ok", Theme.Cerneala
		if t then
			local pos = Slice.position(t)
			setNeedle(pos)
			SoundController.play("Slice")
			if Slice.inZone(pos, goldStart, goldSize) then
				key, color = "slice_perfect", Color3.fromHex("B07A0C")
				goldBurst(dial, (arcPoint(pos, 0.42)))
				SoundController.play("Crystal")
				SoundController.play("Victory", 1.15)
				board.Rotation = 5
				Spring.animate(board, "Rotation", 0, 0.2, 4)
			elseif Slice.missDistance(pos, goldStart, goldSize) <= SliceConfig.NearMiss then
				key, color = "slice_near", Theme.Cupru
				SoundController.play("Error", 1.3)
			end
		end
		text.Text = Locale.t(key)
		text.TextColor3 = color
		task.delay(0.7, function()
			C.popOut(board, function()
				local sh = gui:FindFirstChild("Shadow")
				if sh then
					sh:Destroy()
				end
				board:Destroy()
				ClientState.busy = false
			end)
		end)
	end

	inputConn = UserInputService.InputBegan:Connect(function(input: InputObject)
		local t = os.clock() - start
		if t < 0 then
			return
		end
		local kind = input.UserInputType
		if
			kind == Enum.UserInputType.MouseButton1
			or kind == Enum.UserInputType.Touch
			or input.KeyCode == Enum.KeyCode.Space
			or input.KeyCode == Enum.KeyCode.E
			or input.KeyCode == Enum.KeyCode.ButtonA
		then
			stop(math.min(t, SliceConfig.Duration))
		end
	end)
	stepConn = RunService.RenderStepped:Connect(function()
		local t = os.clock() - start
		if t >= SliceConfig.Duration then
			stop(nil)
		elseif t > 0 then
			setNeedle(Slice.position(t))
		end
	end)
end

function SliceMinigame.Init()
	gui = Instance.new("ScreenGui")
	gui.Name = "SliceMinigame"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 8
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	Remotes.event("SliceStart").OnClientEvent:Connect(play)
end

return SliceMinigame
