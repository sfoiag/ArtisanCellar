--!strict
-- Trading securizat: cerere -> sesiune -> oferte -> Lock (ambii) -> Accept (ambii)
-- -> countdown anti-scam de 3s -> revalidare + schimb fara yield + salvare imediata.
-- Orice modificare a ofertelor reseteaza Lock/Accept.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Types = require(Shared.Types)
local TradeConfig = require(Shared.Config.TradeConfig)
local Remotes = require(Shared.Remotes)

local Services = script.Parent
local DataService = require(Services.DataService)

type FinishedProduct = Types.FinishedProduct
type Offer = { items: { string }, bani: number, locked: boolean, accepted: boolean }
type Trade = { id: number, a: Player, b: Player, offers: { [Player]: Offer }, countdownEnd: number?, done: boolean }

local TradeService = {}

local pending: { [Player]: { [Player]: number } } = {} -- target -> (from -> timestamp)
local trades: { [Player]: Trade } = {}
local nextId = 0

local function notify(p: Player, text: string, kind: string)
	Remotes.event("Notify"):FireClient(p, text, kind)
end

local function findProduct(p: Player, uid: string): FinishedProduct?
	local d = DataService.get(p)
	if not d then
		return nil
	end
	for _, prod in d.inventarProduseFinite do
		if prod.uid == uid then
			return prod
		end
	end
	return nil
end

local function snapshot(t: Trade, side: Player)
	local o = t.offers[side]
	local items = {}
	for _, uid in o.items do
		local prod = findProduct(side, uid)
		if prod then
			table.insert(items, prod)
		end
	end
	return { userId = side.UserId, name = side.DisplayName, items = items, bani = o.bani, locked = o.locked, accepted = o.accepted }
end

local function broadcast(t: Trade)
	local state = { id = t.id, a = snapshot(t, t.a), b = snapshot(t, t.b), countdownEnd = t.countdownEnd }
	Remotes.event("TradeUpdate"):FireClient(t.a, state)
	Remotes.event("TradeUpdate"):FireClient(t.b, state)
end

local function endTrade(t: Trade, reason: string?)
	if t.done then
		return
	end
	t.done = true
	for _, p in { t.a, t.b } do
		trades[p] = nil
		p:SetAttribute("InTrade", nil)
		if p.Parent then
			Remotes.event("TradeUpdate"):FireClient(p, nil)
			if reason then
				notify(p, reason, "info")
			end
		end
	end
end

local function resetConfirmations(t: Trade)
	for _, o in t.offers do
		o.locked = false
		o.accepted = false
	end
	t.countdownEnd = nil
end

local function other(t: Trade, p: Player): Player
	return if t.a == p then t.b else t.a
end

-- Revalideaza si executa schimbul fara niciun yield intre citire si scriere
local function execute(t: Trade)
	local da, db = DataService.get(t.a), DataService.get(t.b)
	if not da or not db then
		endTrade(t, "Schimbul a fost anulat.")
		return
	end
	local oa, ob = t.offers[t.a], t.offers[t.b]
	if da.bani < oa.bani or db.bani < ob.bani then
		endTrade(t, "Schimb anulat: bani insuficienți.")
		return
	end
	local function take(d: any, uids: { string }): { FinishedProduct }?
		local out = {}
		for _, uid in uids do
			local found = false
			for _, prod in d.inventarProduseFinite do
				if prod.uid == uid then
					table.insert(out, prod)
					found = true
					break
				end
			end
			if not found then
				return nil
			end
		end
		return out
	end
	local itemsA, itemsB = take(da, oa.items), take(db, ob.items)
	if not itemsA or not itemsB then
		endTrade(t, "Schimb anulat: produsele s-au schimbat.")
		return
	end
	local function remove(d: any, items: { FinishedProduct })
		for _, prod in items do
			local i = table.find(d.inventarProduseFinite, prod)
			if i then
				table.remove(d.inventarProduseFinite, i)
			end
		end
	end
	-- schimb atomic in memorie
	remove(da, itemsA)
	remove(db, itemsB)
	for _, prod in itemsA do
		table.insert(db.inventarProduseFinite, prod)
	end
	for _, prod in itemsB do
		table.insert(da.inventarProduseFinite, prod)
	end
	da.bani += ob.bani - oa.bani
	db.bani += oa.bani - ob.bani

	DataService.sync(t.a)
	DataService.sync(t.b)
	endTrade(t, nil)
	notify(t.a, "Schimb reușit! 🤝", "success")
	notify(t.b, "Schimb reușit! 🤝", "success")
	-- salvare imediata pentru ambii
	task.spawn(DataService.save, t.a)
	task.spawn(DataService.save, t.b)
end

local function startCountdown(t: Trade)
	t.countdownEnd = workspace:GetServerTimeNow() + TradeConfig.AcceptCountdown
	local myEnd = t.countdownEnd
	broadcast(t)
	task.delay(TradeConfig.AcceptCountdown, function()
		if t.done or t.countdownEnd ~= myEnd then
			return
		end
		if t.offers[t.a].accepted and t.offers[t.b].accepted then
			execute(t)
		end
	end)
end

local function onAction(p: Player, action: any, payload: any)
	local t = trades[p]
	if not t or t.done or type(action) ~= "string" then
		return
	end
	local mine = t.offers[p]
	if action == "addItem" and type(payload) == "string" then
		if #mine.items >= TradeConfig.MaxItemsPerSide or table.find(mine.items, payload) or not findProduct(p, payload) then
			return
		end
		table.insert(mine.items, payload)
		resetConfirmations(t)
	elseif action == "removeItem" and type(payload) == "string" then
		local i = table.find(mine.items, payload)
		if not i then
			return
		end
		table.remove(mine.items, i)
		resetConfirmations(t)
	elseif action == "setMoney" and type(payload) == "number" then
		local d = DataService.get(p)
		if not d or payload ~= payload then
			return
		end
		mine.bani = math.clamp(math.floor(payload), 0, math.min(d.bani, TradeConfig.MaxMoneyPerTrade))
		resetConfirmations(t)
	elseif action == "lock" then
		mine.locked = not mine.locked
		if not mine.locked then
			resetConfirmations(t)
		end
	elseif action == "accept" then
		if not (t.offers[t.a].locked and t.offers[t.b].locked) then
			return
		end
		mine.accepted = true
		if t.offers[other(t, p)].accepted then
			startCountdown(t)
			return
		end
	elseif action == "unaccept" then
		mine.accepted = false
		t.countdownEnd = nil
	elseif action == "cancel" then
		endTrade(t, p.DisplayName .. " a anulat schimbul.")
		return
	else
		return
	end
	broadcast(t)
end

local function onRequest(p: Player, targetUserId: any)
	if type(targetUserId) ~= "number" then
		return
	end
	local target = Players:GetPlayerByUserId(targetUserId)
	if not target or target == p or trades[p] or trades[target] then
		notify(p, "Jucătorul nu e disponibil pentru schimb.", "error")
		return
	end
	if not DataService.get(p) or not DataService.get(target) then
		return
	end
	pending[target] = pending[target] or {}
	pending[target][p] = os.clock()
	Remotes.event("TradeInvite"):FireClient(target, p.UserId, p.DisplayName)
	notify(p, "Cerere trimisă către " .. target.DisplayName, "info")
end

local function onRespond(p: Player, fromUserId: any, accept: any)
	if type(fromUserId) ~= "number" then
		return
	end
	local from = Players:GetPlayerByUserId(fromUserId)
	local reqs = pending[p]
	if not from or not reqs or not reqs[from] then
		return
	end
	local ts = reqs[from]
	reqs[from] = nil
	if os.clock() - ts > TradeConfig.RequestTimeout then
		notify(p, "Cererea a expirat.", "info")
		return
	end
	if accept ~= true then
		notify(from, p.DisplayName .. " a refuzat schimbul.", "info")
		return
	end
	if trades[p] or trades[from] then
		return
	end
	nextId += 1
	local t: Trade = {
		id = nextId,
		a = from,
		b = p,
		offers = {
			[from] = { items = {}, bani = 0, locked = false, accepted = false },
			[p] = { items = {}, bani = 0, locked = false, accepted = false },
		},
		countdownEnd = nil,
		done = false,
	}
	trades[from] = t
	trades[p] = t
	from:SetAttribute("InTrade", true)
	p:SetAttribute("InTrade", true)
	broadcast(t)
end

function TradeService.Start()
	Remotes.event("TradeRequest").OnServerEvent:Connect(onRequest)
	Remotes.event("TradeRespond").OnServerEvent:Connect(onRespond)
	Remotes.event("TradeAction").OnServerEvent:Connect(onAction)
	Players.PlayerRemoving:Connect(function(p: Player)
		local t = trades[p]
		if t then
			endTrade(t, "Celălalt jucător a plecat.")
		end
		pending[p] = nil
		for _, reqs in pending do
			reqs[p] = nil
		end
	end)
end

return TradeService
