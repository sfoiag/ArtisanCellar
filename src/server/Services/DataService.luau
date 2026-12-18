--!strict
-- Salvare jucatori: DataStore cu session locking, auto-save, BindToClose,
-- maturare offline. Daca DataStore nu e disponibil (Studio fara API access),
-- trece automat pe stocare in memorie (progresul nu se pastreaza).
local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Types = require(Shared.Types)
local GameConfig = require(Shared.Config.GameConfig)
local ToolsConfig = require(Shared.Config.ToolsConfig)
local ItemsConfig = require(Shared.Config.ItemsConfig)
local UpgradesPlusConfig = require(Shared.Config.UpgradesPlusConfig)
local SpeedMath = require(Shared.Modules.SpeedMath)
local Remotes = require(Shared.Remotes)
local Locale = require(Shared.Locale)

type PlayerData = Types.PlayerData

local DataService = {}

local profiles: { [Player]: PlayerData } = {}
local loadedCallbacks: { (Player, PlayerData) -> () } = {}
local changedCallbacks: { (Player, PlayerData) -> () } = {}
local releasing: { [Player]: boolean } = {}
local releasingCallbacks: { (Player, PlayerData) -> () } = {}
local store: DataStore? = nil
local memoryMode = false
local memoryStore: { [string]: any } = {}
local jobId = if game.JobId ~= "" then game.JobId else ("studio-" .. HttpService:GenerateGUID(false))

local function keyFor(userId: number): string
	return "Player_" .. tostring(userId)
end

local function defaultData(): PlayerData
	local retete: { [string]: boolean } = {}
	for _, id in ItemsConfig.StarterRecipes do
		retete[id] = true
	end
	return {
		versiune = GameConfig.DataVersion,
		bani = GameConfig.StartingMoney,
		inventarBaze = table.clone(GameConfig.StartingBases),
		inventarProduseFinite = {},
		unelte = { [ToolsConfig.Default] = true },
		uneltaEchipata = ToolsConfig.Default,
		fragmenteUnelte = 0,
		reteteDeblocate = retete,
		nivelPivnita = 1,
		plasate = {},
		statistici = { recoltari = 0, mutatiiGasite = {}, baniTotal = 0, platouri = 0 },
		lastLogoutTimestamp = os.time(),
		hookFacut = false,
		caravana = { ciclu = -1, cumparat = {} },
		norocMutatie = 0,
		norocCaravana = 0,
		comenzi = {},
		comandaSchimb = 0,
		ultimulPlatou = "",
		muzicaOprita = false,
		microclimateItems = {},
		spiritsHired = {},
		cellarTheme = UpgradesPlusConfig.DefaultTheme,
		unlockedThemes = { UpgradesPlusConfig.DefaultTheme },
		unlockedFloors = { basement = false, upperGallery = false },
		ownedDecor = {},
		placedDecor = {},
		showcaseItem = nil,
		showcaseItem2 = nil,
		activeTraps = {},
		shopRerollCount = 0,
		robuxReroll = 0,
		jetoane = {},
		achizitii = {},
		lifetimeEarned = 0,
	}
end

-- Completeaza campurile lipsa (date vechi) fara a suprascrie ce exista
local function reconcile(data: any, template: any)
	for k, v in template do
		if data[k] == nil then
			data[k] = if type(v) == "table" then table.clone(v) else v
		end
	end
	-- sub-structuri cu forma fixa
	for k, v in template.unlockedFloors do
		if data.unlockedFloors[k] == nil then
			data.unlockedFloors[k] = v
		end
	end
	for k, v in template.statistici do
		if data.statistici[k] == nil then
			data.statistici[k] = if type(v) == "table" then table.clone(v) else v
		end
	end
end

-- Aplica timpul petrecut offline asupra produselor de pe rafturi
local function applyOffline(data: PlayerData)
	local elapsed = math.clamp(os.time() - (data.lastLogoutTimestamp or os.time()), 0, GameConfig.MaxOfflineSeconds)
	if elapsed <= 0 then
		return
	end
	local passive = SpeedMath.passiveBonus(data)
	for _, p in data.plasate do
		local def = ItemsConfig.ById[p.itemId]
		if def and not p.blocat then
			local speed = GameConfig.OfflineSpeed * SpeedMath.speed(passive + SpeedMath.shelfBonus(data, p.raftIndex))
			p.progres = math.min(def.timpMaturare, (p.progres or 0) + elapsed * speed)
		end
	end
end

------------------------------------------------------------------
-- Acces la stocare (cu fallback in memorie)
------------------------------------------------------------------
local function update(key: string, transform: (any) -> any): (boolean, any)
	if not memoryMode and not store then
		-- server real pornit cat timp DataStore era picat: reincearca, nu da date goale
		pcall(function()
			store = DataStoreService:GetDataStore(GameConfig.DataStoreName)
		end)
		if not store then
			return false, "DataStore indisponibil"
		end
	end
	if memoryMode then
		local ok, result = pcall(transform, memoryStore[key])
		if ok and result ~= nil then
			memoryStore[key] = result
		end
		return ok, result
	end
	local s = store :: DataStore
	return pcall(function()
		return s:UpdateAsync(key, transform)
	end)
end

local function initStore()
	local ok, result = pcall(function()
		return DataStoreService:GetDataStore(GameConfig.DataStoreName)
	end)
	if not ok then
		warn("[DataService] DataStore indisponibil: ", result)
		memoryMode = RunService:IsStudio()
		return
	end
	store = result
	if not RunService:IsStudio() then
		return -- pe servere reale nu se trece niciodata pe memorie (s-ar pierde progresul)
	end
	-- Test rapid: in Studio fara "Enable Studio Access to API Services" esueaza
	local testOk, err = pcall(function()
		return (result :: DataStore):GetAsync("__probe")
	end)
	if not testOk then
		warn("[DataService] DataStore indisponibil (activeaza API Services in Studio). Memorie temporara. ", err)
		memoryMode = true
	end
end

------------------------------------------------------------------
-- Leaderstats + sync
------------------------------------------------------------------
local function ensureLeaderstats(player: Player): IntValue
	local ls: Instance? = player:FindFirstChild("leaderstats")
	if not ls then
		local f = Instance.new("Folder")
		f.Name = "leaderstats"
		f.Parent = player
		ls = f
	end
	local bani = (ls :: Instance):FindFirstChild("Coins") :: IntValue?
	if not bani then
		local v = Instance.new("IntValue")
		v.Name = "Coins"
		v.Parent = ls
		bani = v
	end
	return bani :: IntValue
end

-- Copia trimisa clientului, fara lista de cumparaturi
local function view(data: PlayerData): PlayerData
	local copy = table.clone(data)
	copy.achizitii = {}
	return copy
end

function DataService.sync(player: Player)
	local data = profiles[player]
	if not data then
		return
	end
	ensureLeaderstats(player).Value = math.floor(data.bani)
	Remotes.event("DataSync"):FireClient(player, view(data))
end

------------------------------------------------------------------
-- API public
------------------------------------------------------------------
function DataService.get(player: Player): PlayerData?
	return profiles[player]
end

function DataService.getAll(): { [Player]: PlayerData }
	return profiles
end

-- Modifica datele si trimite automat sincronizarea catre client
function DataService.mutate(player: Player, fn: (PlayerData) -> ()): boolean
	local data = profiles[player]
	if not data then
		return false
	end
	fn(data)
	DataService.sync(player)
	for _, cb in changedCallbacks do
		task.spawn(cb, player, data)
	end
	return true
end

-- Singurul loc prin care se castiga bani (schimburile doar ii muta, deci nu conteaza la rang)
function DataService.earn(data: PlayerData, amount: number)
	if amount ~= amount or amount <= 0 or amount == math.huge then
		return
	end
	data.bani += amount
	data.statistici.baniTotal += amount
	data.lifetimeEarned += amount
end

function DataService.onLoaded(cb: (Player, PlayerData) -> ())
	table.insert(loadedCallbacks, cb)
	for p, d in profiles do
		task.spawn(cb, p, d)
	end
end

-- Dupa fiecare mutate (ex: rangurile)
function DataService.onChanged(cb: (Player, PlayerData) -> ())
	table.insert(changedCallbacks, cb)
end

function DataService.onReleasing(cb: (Player, PlayerData) -> ())
	table.insert(releasingCallbacks, cb)
end

function DataService.isMemoryMode(): boolean
	return memoryMode
end

-- Salveaza; release=true elibereaza lock-ul (la iesire)
function DataService.save(player: Player, release: boolean?): boolean
	local data = profiles[player]
	if not data then
		return false
	end
	if releasing[player] and not release then
		return false -- iesirea salveaza deja: o salvare tarzie ar reface lock-ul
	end
	data.lastLogoutTimestamp = os.time()
	local lostLock = false
	local ok, err = update(keyFor(player.UserId), function(old: any)
		if old and old.lock and old.lock.job ~= jobId then
			lostLock = true
			return nil -- alta sesiune detine datele: nu suprascrie
		end
		return {
			data = data,
			lock = if release then nil else { job = jobId, t = os.time() },
		}
	end)
	if not ok then
		warn("[DataService] Eroare salvare ", player.Name, err)
		return false
	end
	if lostLock then
		warn("[DataService] Lock pierdut pentru ", player.Name)
		return false
	end
	return true
end

local function load(player: Player)
	local key = keyFor(player.UserId)
	local loaded: any = nil
	for attempt = 1, GameConfig.SessionLockRetries do
		local locked = false
		local ok, result = update(key, function(old: any)
			local now = os.time()
			if old and old.lock and old.lock.job ~= jobId and now - (old.lock.t or 0) < GameConfig.SessionLockTimeout then
				locked = true
				return nil
			end
			old = old or {}
			old.lock = { job = jobId, t = now }
			return old
		end)
		if ok and not locked then
			loaded = result
			break
		end
		if not ok then
			warn("[DataService] Eroare incarcare ", player.Name, result)
		end
		if attempt < GameConfig.SessionLockRetries then
			task.wait(GameConfig.SessionLockRetryDelay)
		end
	end

	if player.Parent ~= Players then
		-- a iesit in timpul incarcarii: elibereaza lock-ul
		update(key, function(old: any)
			if old and old.lock and old.lock.job == jobId then
				old.lock = nil
				return old
			end
			return nil
		end)
		return
	end

	if loaded == nil then
		player:Kick(Locale.t("kick_locked", nil, Locale.langOf(player)))
		return
	end

	local data: PlayerData = loaded.data or defaultData()
	if loaded.data and loaded.data.hookFacut == nil then
		data.hookFacut = true -- jucator vechi: nu mai are nevoie de primul minut ghidat
	end
	if data.lifetimeEarned == nil then
		data.lifetimeEarned = data.statistici.baniTotal -- jucator vechi: nu o ia de la zero
	end
	reconcile(data, defaultData())
	applyOffline(data)
	profiles[player] = data
	DataService.sync(player)
	for _, cb in loadedCallbacks do
		task.spawn(cb, player, data)
	end
end

local function release(player: Player)
	local data = profiles[player]
	if not data then
		return
	end
	for _, cb in releasingCallbacks do
		local ok, err = pcall(function()
			cb(player, data)
		end)
		if not ok then
			warn("[DataService] releasing cb: ", err)
		end
	end
	releasing[player] = true
	DataService.save(player, true)
	profiles[player] = nil
	releasing[player] = nil
end

function DataService.Init()
	initStore()
	Remotes.event("SetMusic").OnServerEvent:Connect(function(player: Player, on: any)
		local data = profiles[player]
		if data and type(on) == "boolean" then
			data.muzicaOprita = not on
		end
	end)
	Remotes.fn("GetInitialState").OnServerInvoke = function(player: Player)
		-- asteapta putin incarcarea
		local t = 0
		while not profiles[player] and t < 15 and player.Parent do
			t += task.wait(0.25)
		end
		local data = profiles[player]
		return if data then view(data) else nil
	end
end

function DataService.Start()
	Players.PlayerAdded:Connect(load)
	for _, p in Players:GetPlayers() do
		task.spawn(load, p)
	end
	Players.PlayerRemoving:Connect(release)

	task.spawn(function()
		while true do
			task.wait(GameConfig.AutoSaveInterval)
			for p in profiles do
				task.spawn(DataService.save, p)
			end
		end
	end)

	game:BindToClose(function()
		local pending = 0
		for p in profiles do
			pending += 1
			task.spawn(function()
				release(p)
				pending -= 1
			end)
		end
		local t = 0
		while pending > 0 and t < 25 do
			t += task.wait(0.1)
		end
		if RunService:IsStudio() then
			task.wait(1)
		end
	end)
end

return DataService
