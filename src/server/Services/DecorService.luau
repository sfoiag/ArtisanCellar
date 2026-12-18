--!strict
-- Decorul pivnitei: cumparare si asezare libera (DecorSpot).
-- Clientul trimite id-ul si locul dorit; pretul, locul, etajul si ce detine jucatorul se verifica aici.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Types = require(Shared.Types)
local DecorConfig = require(Shared.Config.DecorConfig)
local DecorSpot = require(Shared.Modules.DecorSpot)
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

local function find(data: PlayerData, key: string): number?
	for i, p in data.placedDecor do
		if p.slot == key then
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

-- Cheie noua pentru o asezare libera: "F<n>"
local function newKey(data: PlayerData): string
	local n = 0
	for _, p in data.placedDecor do
		local k = tonumber(string.match(p.slot, "^F(%d+)$"))
		if k and k > n then
			n = k
		end
	end
	return "F" .. (n + 1)
end

-- Bucata noua intra in cufar; clientul porneste apoi asezarea, iar jucatorul alege locul
function DecorService.buy(p: Player, id: any): boolean
	local data = allowed(p, id)
	if not data then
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
	DataService.mutate(p, function(d)
		d.bani -= def.pret
		table.insert(d.ownedDecor, id)
	end)
	notify(p, "n_decor_pick", { decor = id }, "rare")
	return true
end

-- at = { x, y, z, rotatie } (DecorSpot) sau nil = bucata fromKey intra in cufar.
-- Cu fromKey bucata aceea se muta; fara, se scoate una din cufar.
function DecorService.place(p: Player, id: any, at: any, fromKey: any): boolean
	local data = allowed(p, id)
	if not data then
		return false
	end
	local from = if type(fromKey) == "string" then find(data, fromKey) else nil
	if fromKey ~= nil and (not from or data.placedDecor[from :: number].id ~= id) then
		return false
	end
	if at == nil then
		if not from then
			return false
		end
		DataService.mutate(p, function(d)
			table.remove(d.placedDecor, find(d, fromKey) :: number)
		end)
		CellarService.refreshDecor(p)
		return true
	end
	if not from then
		local owned, placed = DecorService.counts(data, id)
		if owned - placed < 1 then
			return false
		end
		if #data.placedDecor >= DecorConfig.MaxPlaced then
			notify(p, "n_decor_full", { n = DecorConfig.MaxPlaced }, "info")
			return false
		end
	end
	local c = CellarService.get(p)
	if not c then
		return false
	end
	local folder = c.model:FindFirstChild("PlacedDecor")
	local ignore = if from and folder then folder:FindFirstChild(fromKey) else nil
	local spot, why = DecorSpot.check(c.model, c.origin, id, at, ignore)
	if not spot then
		notify(p, why or "n_decor_bad_spot", nil, "error")
		return false
	end
	local pos = spot.cf.Position
	local key = newKey(data)
	DataService.mutate(p, function(d)
		if from then
			table.remove(d.placedDecor, find(d, fromKey) :: number)
		end
		table.insert(d.placedDecor, { id = id, slot = key, at = { pos.X, pos.Y, pos.Z, spot.rot, spot.top } })
	end)
	CellarService.refreshDecor(p, nil, key)
	return true
end

-- Vinde o bucata: din cufar (key = nil) sau una asezata (key). Primesti SellShare din pret.
-- E o restituire, nu un castig: nu intra in baniTotal / lifetimeEarned (rangul nu se cumpara asa).
function DecorService.sell(p: Player, id: any, key: any): boolean
	local data = allowed(p, id)
	if not data then
		return false
	end
	local from = if type(key) == "string" then find(data, key) else nil
	if key ~= nil and (not from or data.placedDecor[from :: number].id ~= id) then
		return false
	end
	local owned, placed = DecorService.counts(data, id)
	if owned < 1 or (not from and owned - placed < 1) then
		return false
	end
	local refund = math.floor(DecorConfig.ById[id].pret * DecorConfig.SellShare)
	DataService.mutate(p, function(d)
		if from then
			table.remove(d.placedDecor, find(d, key) :: number)
		end
		table.remove(d.ownedDecor, table.find(d.ownedDecor, id) :: number)
		d.bani += refund
	end)
	if from then
		CellarService.refreshDecor(p)
	end
	notify(p, "n_decor_sold", { decor = id, n = refund }, "info")
	return true
end

local function validAt(at: any): boolean
	if type(at) ~= "table" or #at ~= 5 then
		return false
	end
	for _, v in at do
		if type(v) ~= "number" or v ~= v or math.abs(v) > 400 then
			return false
		end
	end
	return DecorSpot.level(at[2]) ~= nil
end

-- Date vechi sau stricate: doar obiecte cunoscute, cel mult MaxCopies din fiecare, chei unice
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
	local usedKey, used = {}, {}
	for _, pl in data.placedDecor do
		if type(pl) ~= "table" or type(pl.id) ~= "string" or type(pl.slot) ~= "string" or not have[pl.id] or usedKey[pl.slot] or (used[pl.id] or 0) >= have[pl.id] then
			continue
		end
		local ok = false
		if pl.at ~= nil then
			ok = validAt(pl.at) and string.match(pl.slot, "^F%d+$") ~= nil
		else
			local slot = DecorConfig.SlotsById[pl.slot]
			ok = slot ~= nil and DecorConfig.ById[pl.id].fel == slot.fel
		end
		if ok and #placed < DecorConfig.MaxPlaced then
			usedKey[pl.slot] = true
			used[pl.id] = (used[pl.id] or 0) + 1
			table.insert(placed, { id = pl.id, slot = pl.slot, at = if pl.at then table.clone(pl.at) else nil })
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
	Remotes.event("SellDecor").OnServerEvent:Connect(DecorService.sell)
end

return DecorService
