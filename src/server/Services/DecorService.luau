--!strict
-- Decorul pivnitei: cumparare si asezare pe locurile din DecorConfig.
-- Clientul trimite doar id-uri; pretul, felul locului, etajul si ce detine jucatorul se verifica aici.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Types = require(Shared.Types)
local DecorConfig = require(Shared.Config.DecorConfig)
local Remotes = require(Shared.Remotes)
local DecorBuilder = require(script.Parent.Parent.Cellar.DecorBuilder)
local Services = script.Parent
local DataService = require(Services.DataService)
local CellarService = require(Services.CellarService)

type PlayerData = Types.PlayerData

local DecorService = {}

local COOLDOWN = 0.25
local last: { [Player]: number } = setmetatable({}, { __mode = "k" }) :: any

local function notify(p: Player, key: string, args: { [string]: any }?, kind: string)
	Remotes.event("Notify"):FireClient(p, key, args, kind)
end

local function allowed(p: Player, id: any): PlayerData?
	if type(id) ~= "string" or not DecorConfig.ById[id] then
		return nil
	end
	local now = os.clock()
	if now - (last[p] or 0) < COOLDOWN then
		return nil
	end
	last[p] = now
	local data = DataService.get(p)
	if not data or p:GetAttribute("InTrade") then
		return nil
	end
	if not data.hookFacut then
		notify(p, "n_shop_locked", nil, "info")
		return nil
	end
	return data
end

-- Locul e bun pentru obiect si etajul lui e deschis
function DecorService.fits(data: PlayerData, id: string, slotId: string): boolean
	local def, slot = DecorConfig.ById[id], DecorConfig.SlotsById[slotId]
	return def ~= nil and slot ~= nil and def.fel == slot.fel and (slot.camp == nil or (data.unlockedFloors :: any)[slot.camp] == true)
end

local function occupant(data: PlayerData, slotId: string): number?
	for i, p in data.placedDecor do
		if p.slot == slotId then
			return i
		end
	end
	return nil
end

-- Cate bucati are jucatorul dintr-un obiect si cate sunt asezate (ownedDecor tine cate o intrare pe bucata)
function DecorService.counts(data: PlayerData, id: string): (number, number)
	local owned, placed = 0, 0
	for _, o in data.ownedDecor do
		if o == id then
			owned += 1
		end
	end
	for _, p in data.placedDecor do
		if p.id == id then
			placed += 1
		end
	end
	return owned, placed
end

-- Primul loc liber potrivit (la cumparare obiectul apare direct in pivnita)
function DecorService.freeSlot(data: PlayerData, id: string): string?
	for _, slot in DecorConfig.Slots do
		if DecorService.fits(data, id, slot.id) and not occupant(data, slot.id) then
			return slot.id
		end
	end
	return nil
end

-- Pune o bucata pe loc; ce statea acolo se intoarce in cufar
local function put(d: PlayerData, id: string, slotId: string)
	local other = occupant(d, slotId)
	if other then
		table.remove(d.placedDecor, other)
	end
	table.insert(d.placedDecor, { id = id, slot = slotId })
end

-- slotId (optional): locul ales in fereastra; altfel primul loc liber, altfel cufarul
function DecorService.buy(p: Player, id: any, slotId: any): boolean
	local data = allowed(p, id)
	if not data then
		return false
	end
	if slotId ~= nil and (type(slotId) ~= "string" or not DecorService.fits(data, id, slotId)) then
		return false
	end
	if DecorService.counts(data, id) >= DecorConfig.MaxCopies then
		notify(p, "n_decor_max", { n = DecorConfig.MaxCopies }, "info")
		return false
	end
	local def = DecorConfig.ById[id]
	if data.bani < def.pret then
		notify(p, "n_need_money", { n = math.ceil(def.pret - data.bani) }, "error")
		return false
	end
	local slot: string? = slotId or DecorService.freeSlot(data, id)
	DataService.mutate(p, function(d)
		d.bani -= def.pret
		table.insert(d.ownedDecor, id)
		if slot then
			put(d, id, slot)
		end
	end)
	CellarService.refreshDecor(p, nil, slot)
	notify(p, if slot then "n_decor_bought" else "n_decor_stored", { decor = id }, "rare")
	return true
end

-- slotId = nil: bucata de pe fromSlot intra in cufar. Altfel: muta bucata de pe fromSlot pe slotId,
-- sau, fara fromSlot, scoate o bucata din cufar.
function DecorService.place(p: Player, id: any, slotId: any, fromSlot: any): boolean
	local data = allowed(p, id)
	if not data then
		return false
	end
	if slotId ~= nil and (type(slotId) ~= "string" or not DecorService.fits(data, id, slotId)) then
		return false
	end
	local from = if type(fromSlot) == "string" then occupant(data, fromSlot) else nil
	if from and data.placedDecor[from].id ~= id then
		return false
	end
	if not from then
		local owned, placed = DecorService.counts(data, id)
		if slotId == nil or owned - placed < 1 then
			return false
		end
	end
	DataService.mutate(p, function(d)
		if fromSlot and from then
			table.remove(d.placedDecor, occupant(d, fromSlot) :: number)
		end
		if slotId then
			put(d, id, slotId)
		end
	end)
	CellarService.refreshDecor(p, nil, slotId)
	return true
end

-- Date vechi sau stricate: doar obiecte cunoscute, cel mult MaxCopies din fiecare, un obiect pe loc
-- si niciodata mai multe bucati asezate decat are jucatorul
function DecorService.sanitize(data: PlayerData)
	local owned: { string } = {}
	local have: { [string]: number } = {}
	for _, id in data.ownedDecor do
		if type(id) == "string" and DecorConfig.ById[id] and (have[id] or 0) < DecorConfig.MaxCopies then
			have[id] = (have[id] or 0) + 1
			table.insert(owned, id)
		end
	end
	data.ownedDecor = owned
	local placed: { Types.DecorPlacement } = {}
	local usedSlot, used = {}, {}
	for _, pl in data.placedDecor do
		if type(pl) == "table" and type(pl.id) == "string" and type(pl.slot) == "string" and have[pl.id] and DecorConfig.SlotsById[pl.slot] and DecorConfig.ById[pl.id].fel == DecorConfig.SlotsById[pl.slot].fel and not usedSlot[pl.slot] and (used[pl.id] or 0) < have[pl.id] then
			usedSlot[pl.slot] = true
			used[pl.id] = (used[pl.id] or 0) + 1
			table.insert(placed, { id = pl.id, slot = pl.slot })
		end
	end
	data.placedDecor = placed
end

-- Copii pentru previzualizarea din fereastra "Pivnita mea"
function DecorService.Init()
	local folder = Instance.new("Folder")
	folder.Name = "DecorModels"
	for _, def in DecorConfig.List do
		local m = DecorBuilder.buildOne(def.id, folder, CFrame.new(), nil)
		for _, d in m:GetDescendants() do
			if d:IsA("ParticleEmitter") or d:IsA("Light") then
				d:Destroy()
			else
				for _, tag in CollectionService:GetTags(d) do
					CollectionService:RemoveTag(d, tag)
				end
			end
		end
	end
	folder.Parent = ReplicatedStorage
	DataService.onLoaded(function(_p: Player, data: PlayerData)
		DecorService.sanitize(data)
	end)
end

function DecorService.Start()
	Remotes.event("BuyDecor").OnServerEvent:Connect(DecorService.buy)
	Remotes.event("PlaceDecor").OnServerEvent:Connect(DecorService.place)
end

return DecorService
