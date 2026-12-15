--!strict
-- Caravana: marfa noua la fiecare 5 minute, sincron pe toate serverele (ceas global, stoc din seed-ul ciclului).
-- Tot aici: vanzare produse finite, unelte (cumparare/forjare din fragmente).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ItemsConfig = require(Shared.Config.ItemsConfig)
local ToolsConfig = require(Shared.Config.ToolsConfig)
local CaravanConfig = require(Shared.Config.CaravanConfig)
local GameConfig = require(Shared.Config.GameConfig)
local Remotes = require(Shared.Remotes)

local Services = script.Parent
local DataService = require(Services.DataService)

local CaravanService = {}

-- Stocul ciclului e acelasi pentru toti; cumparaturile fiecaruia se scad din el
-- (salvate in date, ca iesirea si reintrarea sa nu reumple stocul).
local globalStock: { [string]: number } = {}
local cycle = -1
local nextRestock = 0

local function stockFor(p: Player): { [string]: number }
	local stock = table.clone(globalStock)
	local data = DataService.get(p)
	if data and data.caravana.ciclu == cycle then
		for id, n in data.caravana.cumparat do
			if stock[id] then
				stock[id] = math.max(0, stock[id] - n)
			end
		end
	end
	return stock
end

local function restock(newCycle: number)
	cycle = newCycle
	nextRestock = (cycle + 1) * CaravanConfig.Interval
	table.clear(globalStock)
	local rng = Random.new(cycle)
	for _, item in ItemsConfig.List do
		if rng:NextNumber() < item.sansaMagazin then
			globalStock[item.id] = rng:NextInteger(item.stocMagazin.min, item.stocMagazin.max)
		end
	end
	for p in DataService.getAll() do
		Remotes.event("ShopSync"):FireClient(p, stockFor(p), nextRestock)
	end
end

local function currentCycle(): number
	return math.floor(workspace:GetServerTimeNow() / CaravanConfig.Interval)
end

local function notify(p: Player, key: string, args: { [string]: any }?, kind: string)
	Remotes.event("Notify"):FireClient(p, key, args, kind)
end

local function onBuyItem(p: Player, itemId: any)
	if type(itemId) ~= "string" then
		return
	end
	local def = ItemsConfig.ById[itemId]
	local data = DataService.get(p)
	if not def or not data then
		return
	end
	if not data.hookFacut then
		notify(p, "n_shop_locked", nil, "info")
		return
	end
	if not data.reteteDeblocate[itemId] then
		notify(p, "n_unknown_recipe", nil, "error")
		return
	end
	local stock = stockFor(p)
	if (stock[itemId] or 0) <= 0 then
		notify(p, "n_sold_out", nil, "error")
		return
	end
	if data.bani < def.pretCumparare then
		notify(p, "n_no_money", nil, "error")
		return
	end
	DataService.mutate(p, function(d)
		if d.caravana.ciclu ~= cycle then
			d.caravana = { ciclu = cycle, cumparat = {} }
		end
		d.caravana.cumparat[itemId] = (d.caravana.cumparat[itemId] or 0) + 1
		d.bani -= def.pretCumparare
		d.inventarBaze[itemId] = (d.inventarBaze[itemId] or 0) + 1
	end)
	Remotes.event("ShopSync"):FireClient(p, stockFor(p), nextRestock)
end

local function sellIndex(data: any, i: number): number
	local prod = data.inventarProduseFinite[i]
	local value = math.floor(prod.valoare * GameConfig.SellMultiplier)
	table.remove(data.inventarProduseFinite, i)
	data.bani += value
	data.statistici.baniTotal += value
	return value
end

local function onSell(p: Player, uid: any)
	if type(uid) ~= "string" then
		return
	end
	local data = DataService.get(p)
	if not data or p:GetAttribute("InTrade") then
		return
	end
	for i, prod in data.inventarProduseFinite do
		if prod.uid == uid then
			local value = 0
			DataService.mutate(p, function(d)
				value = sellIndex(d, i)
			end)
			notify(p, "n_sold", { n = value }, "success")
			return
		end
	end
end

local function onSellAll(p: Player)
	local data = DataService.get(p)
	if not data or #data.inventarProduseFinite == 0 or p:GetAttribute("InTrade") then
		return
	end
	local total = 0
	DataService.mutate(p, function(d)
		for i = #d.inventarProduseFinite, 1, -1 do
			total += sellIndex(d, i)
		end
	end)
	notify(p, "n_sold_all", { n = total }, "success")
end

local function onBuyTool(p: Player, toolId: any)
	if type(toolId) ~= "string" then
		return
	end
	local def = ToolsConfig.ById[toolId]
	local data = DataService.get(p)
	if not def or not data or data.unelte[toolId] then
		return
	end
	if data.bani < def.pret then
		notify(p, "n_no_money", nil, "error")
		return
	end
	DataService.mutate(p, function(d)
		d.bani -= def.pret
		d.unelte[toolId] = true
		d.uneltaEchipata = toolId
	end)
	notify(p, "n_tool_bought", { tool = toolId }, "rare")
end

local function onCraftTool(p: Player, toolId: any)
	if type(toolId) ~= "string" then
		return
	end
	local def = ToolsConfig.ById[toolId]
	local data = DataService.get(p)
	if not def or not data or data.unelte[toolId] or def.fragmenteNecesare <= 0 then
		return
	end
	if data.fragmenteUnelte < def.fragmenteNecesare then
		notify(p, "n_need_fragments", { n = def.fragmenteNecesare }, "error")
		return
	end
	DataService.mutate(p, function(d)
		d.fragmenteUnelte -= def.fragmenteNecesare
		d.unelte[toolId] = true
		d.uneltaEchipata = toolId
	end)
	notify(p, "n_tool_forged", { tool = toolId }, "rare")
end

function CaravanService.Start()
	restock(currentCycle())
	DataService.onLoaded(function(p: Player)
		Remotes.event("ShopSync"):FireClient(p, stockFor(p), nextRestock)
	end)

	Remotes.event("BuyItem").OnServerEvent:Connect(onBuyItem)
	Remotes.event("SellProduct").OnServerEvent:Connect(onSell)
	Remotes.event("SellAll").OnServerEvent:Connect(onSellAll)
	Remotes.event("BuyTool").OnServerEvent:Connect(onBuyTool)
	Remotes.event("CraftTool").OnServerEvent:Connect(onCraftTool)
	task.spawn(function()
		while true do
			task.wait(0.25)
			local now = currentCycle()
			if now ~= cycle then
				restock(now)
			end
		end
	end)
end

return CaravanService
