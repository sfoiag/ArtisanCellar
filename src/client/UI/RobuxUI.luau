--!strict
-- Butoanele mici cu Robux din joc: "Cheama Briza" (sus), "Finalizeaza" (pe produsul selectat)
-- si fereastra cu sansele Reroll-ului, aratate inainte de plata. Nimic nu apare in primul minut.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Theme = require(Shared.Theme)
local Locale = require(Shared.Locale)
local RankMath = require(Shared.Modules.RankMath)
local CaravanConfig = require(Shared.Config.CaravanConfig)
local ItemsConfig = require(Shared.Config.ItemsConfig)
local MonetizationConfig = require(Shared.Config.MonetizationConfig)
local C = require(script.Parent.Components)
local HUD = require(script.Parent.HUD)
local Layout = require(script.Parent.Layout)
local Robux = require(script.Parent.Robux)
local Windows = require(script.Parent.Windows)
local ClientState = require(script.Parent.Parent.Controllers.ClientState)

local RobuxUI = {}

local SELECT_DIST = 14
local breeze: TextButton
local board: BillboardGui
local finish: TextButton

------------------------------------------------------------------
-- Sansele Reroll-ului
------------------------------------------------------------------
local function percent(x: number): string
	return string.format("%g", math.floor(x * 10000 + 0.5) / 100)
end

local function renderOdds()
	local d = ClientState.data
	if not d then
		return
	end
	local list: { { name: string, color: Color3, chance: number, min: number, max: number } } = {}
	for _, item in ItemsConfig.List do
		table.insert(list, {
			name = if d.reteteDeblocate[item.id] then Locale.name(item) else `{Locale.t("unknown_recipe_item")} · {Locale.rarity(item.raritate)}`,
			color = ItemsConfig.RarityColors[item.raritate],
			chance = item.sansaMagazin,
			min = item.stocMagazin.min,
			max = item.stocMagazin.max,
		})
	end
	if RankMath.recipes(d) < #ItemsConfig.List then
		local scroll = CaravanConfig.Scroll
		table.insert(list, { name = Locale.name(scroll), color = ItemsConfig.RarityColors.Epic, chance = scroll.sansaMagazin, min = 1, max = 1 })
	end
	local touch = Layout.touch()
	local cell = Windows.bodyHeight() / (if touch then 4 else 6)
	local at = Windows.grid(#list + 2, 2, cell)
	local size, pos = at(1)
	local head = Windows.card(UDim2.fromScale(0.97, size.Y.Scale), UDim2.fromScale(0.015, pos.Y.Scale))
	C.label(head, Locale.t("odds_info"), UDim2.fromScale(0.62, 0.8), UDim2.fromScale(0.02, 0.1), Theme.Cerneala, Theme.FontText).TextXAlignment = Enum.TextXAlignment.Left
	if Robux.canReroll() then
		Windows.smallButton(head, Locale.t("btn_reroll_robux", { price = Robux.price("CaravanRerollRobux") }), UDim2.fromScale(0.3, 0.7), UDim2.fromScale(0.67, 0.15), function()
			Robux.request("CaravanRerollRobux")
			Windows.open("Magazin")
		end, Theme.Salvie)
	end
	for i, it in list do
		local f = Windows.card(at(i + 2))
		local name = C.label(f, it.name, UDim2.fromScale(0.66, 0.4), UDim2.fromScale(0.04, 0.1), it.color, Theme.Font)
		name.TextXAlignment = Enum.TextXAlignment.Left
		C.label(f, if it.max == 1 then Locale.t("odds_one") else Locale.t("odds_range", { min = it.min, max = it.max }), UDim2.fromScale(0.24, 0.32), UDim2.fromScale(0.72, 0.14), Theme.Stejar, Theme.FontText)
		C.label(f, Locale.t("odds_line", { yes = percent(it.chance), no = percent(1 - it.chance) }), UDim2.fromScale(0.92, 0.32), UDim2.fromScale(0.04, 0.56), Theme.Cerneala, Theme.FontText).TextXAlignment = Enum.TextXAlignment.Left
	end
end

------------------------------------------------------------------
-- "Finalizeaza" deasupra produsului selectat
------------------------------------------------------------------
local function refreshFinish()
	local model = ClientState.selectedProduct
	local d = ClientState.data
	local root = model and model:FindFirstChild("Root") :: BasePart?
	local char = Players.LocalPlayer.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local def = model and ItemsConfig.ById[model:GetAttribute("ItemId") :: string]
	if not model or not root or not def or not d or not hrp or not model:IsDescendantOf(workspace) or model:GetAttribute("Ready") == true or (hrp.Position - root.Position).Magnitude > SELECT_DIST then
		ClientState.selectedProduct = nil
		board.Enabled = false
		return
	end
	local left = (1 - (model:GetAttribute("Progress") :: number)) * def.timpMaturare / math.max(model:GetAttribute("Speed") :: number, 0.01)
	local skip = MonetizationConfig.skipFor(left).id
	board.Enabled = d.hookFacut and Robux.enabled(skip) and not ClientState.busy
	finish.Text = Locale.t("btn_finish", { price = Robux.price(skip) })
	if board.Adornee ~= root then
		board.Adornee = root
		board.StudsOffsetWorldSpace = Vector3.new(0, root.Size.Y / 2 + 1.9, 0)
	end
end

------------------------------------------------------------------
-- "Cheama Briza"
------------------------------------------------------------------
local function refreshBreeze()
	local d = ClientState.data
	breeze.Visible = d ~= nil and d.hookFacut and Robux.enabled("SummonWarmBreeze")
	local left = ((workspace:GetAttribute("BreezeUntil") :: number?) or 0) - workspace:GetServerTimeNow()
	local price = Robux.price("SummonWarmBreeze")
	breeze.Text = "🌬️ " .. (if left > 0 then Locale.t("breeze_more", { time = C.formatTime(left), price = price }) else Locale.t("btn_breeze", { price = price }))
end

function RobuxUI.Init()
	Windows.register("Sanse", { title = "win_odds", render = renderOdds })

	breeze = C.button(HUD.getGui(), "", UDim2.fromScale(0.14, 0.05), UDim2.fromScale(0.7, 0.045), function()
		Robux.request("SummonWarmBreeze")
	end, Theme.Stejar)
	breeze.Name = "BreezeButton"
	breeze.Visible = false
	local pad = breeze:FindFirstChildOfClass("UIPadding") :: UIPadding
	pad.PaddingTop, pad.PaddingBottom = UDim.new(0.12, 0), UDim.new(0.12, 0)
	pad.PaddingLeft, pad.PaddingRight = UDim.new(0.04, 0), UDim.new(0.04, 0)
	Layout.bind(function(touch: boolean)
		C.resize(breeze, if touch then UDim2.fromScale(0.15, 0.12) else UDim2.fromScale(0.18, 0.058))
		breeze.Position = if touch then UDim2.fromScale(0.7, 0.08) else UDim2.fromScale(0.725, 0.045)
	end)

	board = Instance.new("BillboardGui")
	board.Name = "FinishButton"
	board.ResetOnSpawn = false
	board.Active = true
	board.AlwaysOnTop = true
	board.LightInfluence = 0
	board.SizeOffset = Vector2.new(0, 0.5)
	board.Enabled = false
	board.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	finish = C.button(board, "", UDim2.fromScale(0.92, 0.84), UDim2.fromScale(0.5, 0.5), function()
		local model = ClientState.selectedProduct
		if model then
			Robux.request("InstantFinishItem", model:GetAttribute("Uid") :: string)
		end
	end, Theme.Cupru)
	finish.Name = "Finish"
	Layout.bind(function(touch: boolean)
		-- marime fixa pe ecran, ca sa ramana usor de atins de la orice distanta
		board.Size = if touch then UDim2.fromOffset(150, 46) else UDim2.fromOffset(176, 40)
	end)
end

function RobuxUI.Start()
	RunService.Heartbeat:Connect(refreshFinish)
	while true do
		refreshBreeze()
		task.wait(0.5)
	end
end

return RobuxUI
