--!strict
-- Magazin cu restock global la 5 minute, vanzare produse finite, unelte (cumparare/forjare din fragmente).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ItemsConfig = require(Shared.Config.ItemsConfig)
local ToolsConfig = require(Shared.Config.ToolsConfig)
local ShopConfig = require(Shared.Config.ShopConfig)
local GameConfig = require(Shared.Config.GameConfig)
local Remotes = require(Shared.Remotes)

local Services = script.Parent
local DataService = require(Services.DataService)

local ShopService = {}

local rng = Random.new()
-- stoc per jucator (fiecare are propriul stoc din acelasi restock, ca sa nu se "fure")
local globalStock: { [string]: number } = {}
local playerStock: { [Player]: { [string]: number } } = {}
local nextRestock = 0

local function restock()
	table.clear(globalStock)
	for _, item in ItemsConfig.List do
		if rng:NextNumber() < item.sansaMagazin then
			globalStock[item.id] = rng:NextInteger(item.stocMagazin.min, item.stocMagazin.max)
		end
	end
	nextRestock = workspace:GetServerTimeNow() + ShopConfig.RestockInterval
	table.clear(playerStock)
	for _, p in Players:GetPlayers() do
		playerStock[p] = table.clone(globalStock)
		Remotes.event("ShopSync"):FireClient(p, playerStock[p], nextRestock)
	end
end

local function stockFor(p: Player): { [string]: number }
	local s = playerStock[p]
	if not s then
		s = table.clone(globalStock)
		playerStock[p] = s
	end
	return s :: { [string]: number }
end

local function notify(p: Player, text: string, kind: string)
	Remotes.event("Notify"):FireClient(p, text, kind)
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
	if not data.reteteDeblocate[itemId] then
		notify(p, "Nu cunoști încă rețeta asta.", "error")
		return
	end
	local stock = stockFor(p)
	if (stock[itemId] or 0) <= 0 then
		notify(p, "Stoc epuizat. Revino la următoarea aprovizionare!", "error")
		return
	end
	if data.bani < def.pretCumparare then
		notify(p, "Nu ai destui bani.", "error")
		return
	end
	stock[itemId] -= 1
	DataService.mutate(p, function(d)
		d.bani -= def.pretCumparare
		d.inventarBaze[itemId] = (d.inventarBaze[itemId] or 0) + 1
	end)
	Remotes.event("ShopSync"):FireClient(p, stock, nextRestock)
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
			notify(p, `Vândut pentru {value} bani`, "success")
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
	notify(p, `Ai vândut tot pentru {total} bani!`, "success")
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
		notify(p, "Nu ai destui bani.", "error")
		return
	end
	DataService.mutate(p, function(d)
		d.bani -= def.pret
		d.unelte[toolId] = true
		d.uneltaEchipata = toolId
	end)
	notify(p, def.nume .. " e a ta!", "rare")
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
		notify(p, `Îți trebuie {def.fragmenteNecesare} fragmente.`, "error")
		return
	end
	DataService.mutate(p, function(d)
		d.fragmenteUnelte -= def.fragmenteNecesare
		d.unelte[toolId] = true
		d.uneltaEchipata = toolId
	end)
	notify(p, "Ai forjat " .. def.nume .. "!", "rare")
end

function ShopService.Start()
	restock()
	DataService.onLoaded(function(p: Player)
		Remotes.event("ShopSync"):FireClient(p, stockFor(p), nextRestock)
	end)
	Players.PlayerRemoving:Connect(function(p: Player)
		playerStock[p] = nil
	end)
	Remotes.event("BuyItem").OnServerEvent:Connect(onBuyItem)
	Remotes.event("SellProduct").OnServerEvent:Connect(onSell)
	Remotes.event("SellAll").OnServerEvent:Connect(onSellAll)
	Remotes.event("BuyTool").OnServerEvent:Connect(onBuyTool)
	Remotes.event("CraftTool").OnServerEvent:Connect(onCraftTool)
	task.spawn(function()
		while true do
			task.wait(1)
			if workspace:GetServerTimeNow() >= nextRestock then
				restock()
			end
		end
	end)
end

return ShopService
