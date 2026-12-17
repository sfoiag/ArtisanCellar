--!strict
-- Plasare (validata pe server), maturare in timp real, modele 3D pe rafturi.
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Types = require(Shared.Types)
local GameConfig = require(Shared.Config.GameConfig)
local ItemsConfig = require(Shared.Config.ItemsConfig)
local MutationsConfig = require(Shared.Config.MutationsConfig)
local Remotes = require(Shared.Remotes)
local ProductBuilder = require(Shared.Modules.ProductBuilder)
local SpeedMath = require(Shared.Modules.SpeedMath)

local Services = script.Parent
local DataService = require(Services.DataService)
local CellarService = require(Services.CellarService)

type PlacedItem = Types.PlacedItem
type PlayerData = Types.PlayerData

local AgingService = {}

local models: { [Player]: { [string]: Model } } = {}
local rng = Random.new()
-- Bonusuri de moment (usa, eveniment), ca fractii: 0.35 = +35%. Toate se aduna.
local speedBonuses: { (Player) -> number } = {}

function AgingService.addSpeedBonus(fn: (Player) -> number)
	table.insert(speedBonuses, fn)
end

-- raft: pentru bonusul locului (Crama Adanca); fara el, viteza generala
function AgingService.getSpeed(player: Player, raft: number?): number
	local data = DataService.get(player)
	local sum = if data then SpeedMath.passiveBonus(data) else 0
	for _, fn in speedBonuses do
		sum += fn(player)
	end
	if data and raft then
		sum += SpeedMath.shelfBonus(data, raft)
	end
	return SpeedMath.speed(sum)
end

------------------------------------------------------------------
-- Modele
------------------------------------------------------------------
local function applyAttributes(model: Model, p: PlacedItem)
	local def = ItemsConfig.ById[p.itemId]
	local progress = if def then math.clamp(p.progres / def.timpMaturare, 0, 1) else 1
	-- Progress ultimul: eticheta de pe client se redeseneaza la schimbarea lui
	model:SetAttribute("Mutations", table.concat(p.mutatii, ","))
	model:SetAttribute("Ready", progress >= 1)
	model:SetAttribute("Progress", math.floor(progress * 1000) / 1000)
end

local function spawnModel(player: Player, p: PlacedItem, fresh: boolean)
	local c = CellarService.get(player)
	if not c then
		return
	end
	local baseCF = CellarService.slotCFrame(c, p.raftIndex, p.slotIndex)
	local model = ProductBuilder.build(p.itemId, baseCF, p.marimeMultiplicator)
	model.Name = p.uid
	model:SetAttribute("Uid", p.uid)
	model:SetAttribute("Owner", player.UserId)
	model:SetAttribute("Raft", p.raftIndex)
	model:SetAttribute("Slot", p.slotIndex)
	model:SetAttribute("Scale", p.marimeMultiplicator)
	model:SetAttribute("Giant", p.marimeMultiplicator >= MutationsConfig.Gigant.scalaMin)
	model:SetAttribute("Speed", AgingService.getSpeed(player, p.raftIndex))
	if fresh then
		model:SetAttribute("PlacedAt", workspace:GetServerTimeNow())
	end
	applyAttributes(model, p)
	model.Parent = c.products
	models[player] = models[player] or {}
	models[player][p.uid] = model
end

-- Folosit de previzualizarea din Studio (proprietar fals)
function AgingService.spawnFor(owner: any, p: PlacedItem, fresh: boolean)
	spawnModel(owner :: Player, p, fresh)
end

function AgingService.getModel(player: Player, uid: string): Model?
	local m = models[player]
	return if m then m[uid] else nil
end

function AgingService.forgetModel(player: Player, uid: string)
	local m = models[player]
	if m then
		m[uid] = nil
	end
end

function AgingService.refreshModel(player: Player, p: PlacedItem)
	local m = AgingService.getModel(player, p.uid)
	if m then
		applyAttributes(m, p)
	end
end

function AgingService.findPlaced(data: PlayerData, uid: string): (PlacedItem?, number?)
	for i, p in data.plasate do
		if p.uid == uid then
			return p, i
		end
	end
	return nil, nil
end

-- Cat mai are produsul pana e gata, la viteza de acum (nil = nu se matureaza)
function AgingService.secondsLeft(player: Player, uid: string): number?
	local data = DataService.get(player)
	local p = data and AgingService.findPlaced(data, uid)
	local def = p and ItemsConfig.ById[p.itemId]
	if not p or not def or p.blocat or p.progres >= def.timpMaturare then
		return nil
	end
	return (def.timpMaturare - p.progres) / AgingService.getSpeed(player, p.raftIndex)
end

-- Duce timerul la 100%, fara alt efect (mutatiile raman cele de pana acum)
function AgingService.finish(player: Player, uid: string): boolean
	local data = DataService.get(player)
	local p = data and AgingService.findPlaced(data, uid)
	if not p or not AgingService.secondsLeft(player, uid) then
		return false
	end
	p.progres = ItemsConfig.ById[p.itemId].timpMaturare
	AgingService.refreshModel(player, p)
	return true
end

-- Scoate produsul de pe raft (folosit la recoltare). Nu sincronizeaza.
function AgingService.removePlaced(player: Player, data: PlayerData, uid: string): PlacedItem?
	local p, i = AgingService.findPlaced(data, uid)
	if not p or not i then
		return nil
	end
	table.remove(data.plasate, i)
	local m = models[player]
	if m and m[uid] then
		m[uid]:Destroy()
		m[uid] = nil
	end
	return p
end

------------------------------------------------------------------
-- Plasare
------------------------------------------------------------------
local function slotTaken(data: PlayerData, raft: number, slot: number): boolean
	for _, p in data.plasate do
		if p.raftIndex == raft and p.slotIndex == slot then
			return true
		end
	end
	return false
end

local function rollSize(): number
	local g = MutationsConfig.Gigant
	if rng:NextNumber() < g.sansa then
		return math.floor(rng:NextNumber(g.scalaMin, g.scalaMax) * 100) / 100
	end
	return math.floor(rng:NextNumber(MutationsConfig.MarimeNormalaMin, MutationsConfig.MarimeNormalaMax) * 100) / 100
end

local function onPlace(player: Player, itemId: any, raft: any, slot: any)
	if type(itemId) ~= "string" or type(raft) ~= "number" or type(slot) ~= "number" then
		return
	end
	if raft ~= raft or slot ~= slot then
		return -- NaN ar trece de verificarile de interval si ar strica salvarea
	end
	raft, slot = math.floor(raft), math.floor(slot)
	local data = DataService.get(player)
	local c = CellarService.get(player)
	local def = ItemsConfig.ById[itemId]
	if not data or not c or not def then
		return
	end
	if not CellarService.hasShelf(data, raft) or slot < 1 or slot > GameConfig.SlotsPerShelf then
		return
	end
	if (data.inventarBaze[itemId] or 0) < 1 then
		Remotes.event("Notify"):FireClient(player, "n_no_base", { item = itemId }, "error")
		return
	end
	if slotTaken(data, raft, slot) then
		return
	end
	-- trebuie sa fii in propria pivnita si aproape de raft
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not hrp or not CellarService.isInside(c, hrp.Position) then
		return
	end
	local slotPos = CellarService.slotCFrame(c, raft, slot).Position
	if (hrp.Position - slotPos).Magnitude > GameConfig.MaxInteractDistance then
		Remotes.event("Notify"):FireClient(player, "n_get_closer", nil, "info")
		return
	end

	local placed: PlacedItem = {
		uid = HttpService:GenerateGUID(false),
		itemId = itemId,
		raftIndex = raft,
		slotIndex = slot,
		timestampPlasare = os.time(),
		progres = 0,
		mutatii = {},
		marimeMultiplicator = rollSize(),
	}
	DataService.mutate(player, function(d)
		d.inventarBaze[itemId] -= 1
		if d.inventarBaze[itemId] <= 0 then
			d.inventarBaze[itemId] = nil
		end
		table.insert(d.plasate, placed)
	end)
	spawnModel(player, placed, true)
	Remotes.event("ItemPlaced"):FireAllClients(player.UserId, placed)
	if placed.marimeMultiplicator >= MutationsConfig.Gigant.scalaMin then
		Remotes.event("Notify"):FireClient(player, "n_giant", { mut = MutationsConfig.Gigant.id, scale = placed.marimeMultiplicator }, "rare")
	end
end

------------------------------------------------------------------
-- Tick de maturare
------------------------------------------------------------------
local function tick(dt: number)
	for player, data in DataService.getAll() do
		for _, p in data.plasate do
			local speed = AgingService.getSpeed(player, p.raftIndex)
			local def = ItemsConfig.ById[p.itemId]
			if def and not p.blocat and p.progres < def.timpMaturare then
				p.progres = math.min(def.timpMaturare, p.progres + dt * speed)
				AgingService.refreshModel(player, p)
			end
			local m = AgingService.getModel(player, p.uid)
			if m and m:GetAttribute("Speed") ~= speed then
				m:SetAttribute("Speed", speed)
			end
		end
	end
end

function AgingService.Start()
	DataService.onLoaded(function(player: Player, data: PlayerData)
		-- asteapta pivnita
		local t = 0
		while not CellarService.get(player) and t < 10 do
			t += task.wait(0.1)
		end
		-- elimina produse invalide (ex. raft inexistent)
		local valid = {}
		for _, p in data.plasate do
			if ItemsConfig.ById[p.itemId] and CellarService.hasShelf(data, p.raftIndex) then
				table.insert(valid, p)
			elseif ItemsConfig.ById[p.itemId] then
				-- raft disparut: produsul revine in inventar
				data.inventarBaze[p.itemId] = (data.inventarBaze[p.itemId] or 0) + 1
			end
		end
		data.plasate = valid
		for _, p in data.plasate do
			spawnModel(player, p, false)
		end
	end)
	Players.PlayerRemoving:Connect(function(player: Player)
		models[player] = nil
	end)

	Remotes.event("PlaceItem").OnServerEvent:Connect(onPlace)

	task.spawn(function()
		local interval = GameConfig.AgingTickInterval
		while true do
			local dt = task.wait(interval)
			tick(dt)
		end
	end)
end

return AgingService
