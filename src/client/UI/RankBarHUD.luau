--!strict
-- Bara de rang, sub bani: rangul de acum, cat mai e pana la urmatorul si ce lipseste.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Theme = require(Shared.Theme)
local Types = require(Shared.Types)
local Locale = require(Shared.Locale)
local Spring = require(Shared.Modules.Spring)
local RankMath = require(Shared.Modules.RankMath)
local C = require(script.Parent.Components)
local HUD = require(script.Parent.HUD)
local Layout = require(script.Parent.Layout)
local ClientState = require(script.Parent.Parent.Controllers.ClientState)

local RankBarHUD = {}

local bar: Frame
local fill: Frame
local left: TextLabel
local right: TextLabel
local shown: string? = nil

local function refresh(data: Types.PlayerData)
	local cur, nxt, frac, recipes = RankMath.progress(data)
	left.Text = Locale.name(cur)
	if not nxt then
		right.Text = "★"
	elseif frac >= 1 and recipes > 0 then
		right.Text = Locale.t("rank_recipes", { n = recipes }) -- banii ajung, mai lipsesc retete
	else
		right.Text = `{Locale.name(nxt)} · {C.shortMoney(nxt.castig)}`
	end
	Spring.animate(fill, "Size", UDim2.fromScale(math.max(0.03, frac), 1), 0.9, 1.6)
	if shown and shown ~= cur.id then
		-- rang nou: bara pulseaza
		bar.Rotation = -3
		Spring.animate(bar, "Rotation", 0, 0.3, 4)
		C.ring(HUD.getGui(), bar.Position + UDim2.fromScale(bar.Size.X.Scale / 2, bar.Size.Y.Scale / 2), bar.Size, UDim2.fromScale(bar.Size.X.Scale * 1.6, bar.Size.Y.Scale * 3), Theme.Auriu, 0.3, 1)
	end
	shown = cur.id
end

function RankBarHUD.Init()
	bar = Instance.new("Frame")
	bar.Name = "RankBar"
	bar.BackgroundColor3 = Theme.StejarInchis
	bar.ZIndex = 2
	bar.Parent = HUD.getGui()
	C.corner(bar, 0.3)
	C.stroke(bar, Theme.Auriu, 2)
	fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.Size = UDim2.fromScale(0.03, 1)
	fill.BackgroundColor3 = Color3.new(1, 1, 1)
	fill.BorderSizePixel = 0
	fill.ZIndex = 2
	fill.Parent = bar
	C.corner(fill, 0.3)
	C.gradient(fill, Color3.fromHex("DDA63A"), Color3.fromHex("A8622F"))
	left = C.label(bar, "", UDim2.fromScale(0.41, 0.66), UDim2.fromScale(0.04, 0.17), Theme.Pergament, Theme.Font)
	left.TextXAlignment = Enum.TextXAlignment.Left
	right = C.label(bar, "", UDim2.fromScale(0.44, 0.56), UDim2.fromScale(0.52, 0.22), Theme.Pergament, Theme.Font)
	right.TextXAlignment = Enum.TextXAlignment.Right
	for _, l in { left, right } do
		local s = C.stroke(l, Theme.StejarInchis, 1.2)
		s.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	end
	Layout.bind(function(touch: boolean)
		bar.Size = if touch then UDim2.fromScale(0.2, 0.07) else UDim2.fromScale(0.205, 0.042)
		bar.Position = if touch then UDim2.fromScale(0.015, 0.155) else UDim2.fromScale(0.02, 0.943)
	end)
end

function RankBarHUD.Start()
	ClientState.DataChanged:Connect(refresh)
	if ClientState.data then
		refresh(ClientState.data)
	end
end

return RankBarHUD
