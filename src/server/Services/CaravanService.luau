--!strict
-- Caravana: marfa noua la fiecare 5 minute, sincron pe toate serverele (ceas global, stoc din seed-ul ciclului).
-- Tot aici: vanzare produse finite, unelte (cumparare/forjare din fragmente).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Types = require(Shared.Types)
local ItemsConfig = require(Shared.Config.ItemsConfig)
local ToolsConfig = require(Shared.Config.ToolsConfig)
local CaravanConfig = require(Shared.Config.CaravanConfig)
local GameConfig = require(Shared.Config.GameConfig)
local RankMath = require(Shared.Modules.RankMath)
local Remotes = require(Shared.Remotes)

local Services = script.Parent
local DataService = require(Services.DataService)

type PlayerData = Types.PlayerData

local CaravanService = {}

-- Stocul ciclului e acelasi pentru toti (pana cand cineva isi reimprospateaza propriul stoc); cumparaturile fiecaruia se scad din el
-- (salvate in date, ca iesirea si reintrarea sa nu reumple stocul).
local globalStock: { [string]: number } = {}
local cycle = -1
local nextRestock = 0

local SCROLL = CaravanConfig.Scroll
local rng = Random.new()
local luckyPull: (Player, boolean) -> boolean
local rerollLast: { [Player]: number } = {}
game:GetService("Players").PlayerRemoving:Connect(function(p: Player)
	rerollLast[p] = nil
end)

local LUCK = CaravanConfig.Luck

-- bonus: noroc adunat la reimprospatari (doar pentru raritatile din LUCK); o tragere pe obiect, ca stocul sa ramana acelasi pentru acelasi seed
local function roll(r: Random, bonus: number?): { [string]: number }
	local stock: { [string]: number } = {}
	for _, item in ItemsConfig.List do
		local extra = if LUCK.rarities[item.raritate] then bonus or 0 else 0
		if r:NextNumber() < item.sansaMagazin + extra then
			stock[item.id] = r:NextInteger(item.stocMagazin.min, item.stocMagazin.max)
		end
	end
	if r:NextNumber() < SCROLL.sansaMagazin then
		stock[SCROLL.id] = 1
	end
	return stock
end

-- Reimprospatarile si cumparaturile conteaza doar in ciclul in care au fost facute
local function rerolls(data: PlayerData): number
	return if data.caravana.ciclu == cycle then data.shopRerollCount else 0
end

local function paidRerolls(data: PlayerData): number
	return if data.caravana.ciclu == cycle then data.robuxReroll else 0
end

local function thisCycle(d: PlayerData)
	if d.caravana.ciclu ~= cycle then
		d.caravana = { ciclu = cycle, cumparat = {} }
		d.shopRerollCount = 0
		d.robuxReroll = 0
	end
end

local function stockFor(p: Player): { [string]: number }
	local data = DataService.get(p)
	local n = if data then rerolls(data) else 0
	local paid = if data then paidRerolls(data) else 0
	-- stocul personal iese din ciclu + jucator + numarul reimprospatarii: reintrarea in joc nu-l schimba
	local seed = (cycle * 31 + p.UserId % 1000003) * 64 + n
	if paid > 0 then
		seed = seed * 128 + paid
	end
	local bonus = if data and data.caravana.ciclu == cycle then data.caravana.noroc else nil
	local stock = if n + paid > 0 then roll(Random.new(seed), bonus) else table.clone(globalStock)
	if data and RankMath.recipes(data) >= #ItemsConfig.List then
		stock[SCROLL.id] = 0
	end
	if data and data.caravana.ciclu == cycle then
		for id, bought in data.caravana.cumparat do
			if stock[id] then
				stock[id] = math.max(0, stock[id] - bought)
			end
		end
	end
	return stock
end

local function sync(p: Player)
	local data = DataService.get(p)
	if data then
		Remotes.event("ShopSync"):FireClient(p, stockFor(p), nextRestock, rerolls(data))
	end
end

local function restock(newCycle: number)
	cycle = newCycle
	nextRestock = (cycle + 1) * CaravanConfig.Interval
	globalStock = roll(Random.new(cycle))
	for p, data in DataService.getAll() do
		data.shopRerollCount = rerolls(data)
		data.robuxReroll = paidRerolls(data)
		sync(p)
	end
end

local function currentCycle(): number
	return math.floor(workspace:GetServerTimeNow() / CaravanConfig.Interval)
end

local function notify(p: Player, key: string, args: { [string]: any }?, kind: string)
	Remotes.event("Notify"):FireClient(p, key, args, kind)
end

-- Pergamentul: plateste, apoi serverul alege una dintre retetele nedescoperite
local function buyScroll(p: Player, data: PlayerData)
	local locked = {}
	for _, item in ItemsConfig.List do
		if not data.reteteDeblocate[item.id] then
			table.insert(locked, item.id)
		end
	end
	if #locked == 0 or (stockFor(p)[SCROLL.id] or 0) <= 0 then
		notify(p, "n_sold_out", nil, "error")
		return
	end
	local price = SCROLL.pret(RankMath.recipes(data))
	if data.bani < price then
		notify(p, "n_no_money", nil, "error")
		return
	end
	local pick = locked[rng:NextInteger(1, #locked)]
	DataService.mutate(p, function(d)
		thisCycle(d)
		d.caravana.cumparat[SCROLL.id] = 1
		d.bani -= price
		d.reteteDeblocate[pick] = true
	end)
	sync(p)
	notify(p, "n_scroll", { item = pick }, "rare")
	Remotes.event("GlobalAnnounce"):FireAllClients("ann_recipe", { name = p.DisplayName, item = pick })
end

-- Dupa o reimprospatare: o baza rara anuntata tuturor si norocul revine la 0; altfel norocul creste putin
function luckyPull(p: Player, coins: boolean): boolean
	local data = DataService.get(p)
	if not data then
		return false
	end
	local best: string? = nil
	for id, count in stockFor(p) do
		local def = ItemsConfig.ById[id]
		if count > 0 and def and LUCK.rarities[def.raritate] then
			best = id
		end
	end
	if best then
		DataService.mutate(p, function(d)
			d.norocCaravana = 0
		end)
		notify(p, "n_caravan_rare", { item = best }, "rare")
		Remotes.event("GlobalAnnounce"):FireAllClients("ann_caravan", { name = p.DisplayName, item = best })
		return true
	elseif coins then
		DataService.mutate(p, function(d)
			d.norocCaravana = math.min(LUCK.max, d.norocCaravana + LUCK.step)
		end)
		notify(p, "n_caravan_luck", nil, "info")
		return true
	end
	return false
end

local function onReroll(p: Player)
	local data = DataService.get(p)
	if not data or p:GetAttribute("InTrade") then
		return
	end
	if not data.hookFacut then
		notify(p, "n_shop_locked", nil, "info")
		return
	end
	local now = os.clock()
	if now - (rerollLast[p] or -math.huge) < CaravanConfig.RerollCooldown then
		return -- pauza o arata si butonul; apasarile repetate nu costa nimic
	end
	local count = rerolls(data)
	if count >= CaravanConfig.RerollMax then
		notify(p, "n_reroll_max", nil, "info")
		return
	end
	local cost = CaravanConfig.RerollCost(count)
	if data.bani < cost then
		notify(p, "n_no_money", nil, "error")
		return
	elseif cost > data.bani * CaravanConfig.RerollMaxShare then
		notify(p, "n_reroll_share", nil, "info")
		return
	end
	rerollLast[p] = now
	DataService.mutate(p, function(d)
		thisCycle(d)
		d.bani -= cost
		d.shopRerollCount += 1
		d.caravana.cumparat = {}
		d.caravana.noroc = d.norocCaravana
	end)
	sync(p)
	if not luckyPull(p, true) then
		notify(p, "n_restocked", nil, "success")
	end
end

-- Reimprospatare platita cu Robux: aceleasi sanse, iar pretul in bani nu creste
function CaravanService.paidReroll(p: Player): boolean
	local data = DataService.get(p)
	if not data or not data.hookFacut then
		return false
	end
	DataService.mutate(p, function(d)
		thisCycle(d)
		d.robuxReroll += 1
		d.caravana.cumparat = {}
		d.caravana.noroc = 0 -- cu Robux: exact sansele afisate
	end)
	sync(p)
	notify(p, "n_restocked", nil, "success")
	luckyPull(p, false)
	return true
end

local function onBuyItem(p: Player, itemId: any)
	if type(itemId) ~= "string" then
		return
	end
	local def = ItemsConfig.ById[itemId]
	local data = DataService.get(p)
	if not data then
		return
	end
	if not data.hookFacut then
		notify(p, "n_shop_locked", nil, "info")
		return
	end
	if itemId == SCROLL.id then
		buyScroll(p, data)
		return
	end
	if not def then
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
		thisCycle(d)
		d.caravana.cumparat[itemId] = (d.caravana.cumparat[itemId] or 0) + 1
		d.bani -= def.pretCumparare
		d.inventarBaze[itemId] = (d.inventarBaze[itemId] or 0) + 1
	end)
	sync(p)
end

local function sellIndex(data: any, i: number): number
	local prod = data.inventarProduseFinite[i]
	local value = math.floor(prod.valoare * GameConfig.SellMultiplier)
	table.remove(data.inventarProduseFinite, i)
	DataService.earn(data, value)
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
	DataService.onLoaded(sync)

	Remotes.event("BuyItem").OnServerEvent:Connect(onBuyItem)
	Remotes.event("RerollShop").OnServerEvent:Connect(onReroll)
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
