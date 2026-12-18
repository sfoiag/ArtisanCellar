--!strict
-- Evenimente atmosferice la 5-8 minute, timp de 2 minute:
-- Briza (maturare +25%), Umiditate / Curent Rece / Spori (sanse de mutatie).
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Types = require(Shared.Types)
local EnvironmentConfig = require(Shared.Config.EnvironmentConfig)
local MutationsConfig = require(Shared.Config.MutationsConfig)
local ItemsConfig = require(Shared.Config.ItemsConfig)
local MonetizationConfig = require(Shared.Config.MonetizationConfig)
local UpgradesPlusConfig = require(Shared.Config.UpgradesPlusConfig)
local DecorConfig = require(Shared.Config.DecorConfig)
local Remotes = require(Shared.Remotes)

local Services = script.Parent
local DataService = require(Services.DataService)
local AgingService = require(Services.AgingService)
local CellarService = require(Services.CellarService)

type EnvironmentEventDef = Types.EnvironmentEventDef

local EnvironmentService = {}

local rng = Random.new()
local current: EnvironmentEventDef? = nil
local endsAt = 0
local forceNext: string? = nil
local wakeSignal = Instance.new("BindableEvent")

function EnvironmentService.getCurrent(): EnvironmentEventDef?
	return current
end

local function pickWeighted(): EnvironmentEventDef
	local total = 0
	for _, e in EnvironmentConfig.List do
		total += e.pondere
	end
	local r = rng:NextNumber() * total
	for _, e in EnvironmentConfig.List do
		r -= e.pondere
		if r <= 0 then
			return e
		end
	end
	return EnvironmentConfig.List[1]
end

-- Briza chemata cu Robux merge in paralel cu evenimentele obisnuite (nu opreste unul rar)
local BREEZE = MonetizationConfig.Breeze
local breezeUntil = 0
local breezeOn = false

local function breezeActive(): boolean
	return breezeUntil > workspace:GetServerTimeNow()
end

-- Ce se vede pe ecran: evenimentul curent sau, in lipsa lui, briza chemata
local function shown(): (string?, number)
	if breezeActive() and (not current or current.id == BREEZE.eveniment) then
		return BREEZE.eveniment, math.max(endsAt, breezeUntil)
	end
	return if current then current.id else nil, endsAt
end

local function broadcast()
	local id, ends = shown()
	workspace:SetAttribute("Environment", id)
	Remotes.event("EnvironmentChanged"):FireAllClients(id, ends)
end

-- Momentul de la care s-ar adauga o noua briza (dupa cea in curs, naturala sau chemata)
local function breezeBase(): number
	local base = math.max(workspace:GetServerTimeNow(), breezeUntil)
	return if current and current.id == BREEZE.eveniment then math.max(base, endsAt) else base
end

function EnvironmentService.canSummonBreeze(): boolean
	return breezeBase() + BREEZE.durata - workspace:GetServerTimeNow() <= BREEZE.maxim + 1
end

function EnvironmentService.summonBreeze(): boolean
	if not EnvironmentService.canSummonBreeze() then
		return false
	end
	breezeUntil = breezeBase() + BREEZE.durata
	breezeOn = true
	workspace:SetAttribute("BreezeUntil", breezeUntil)
	broadcast()
	return true
end

-- Cine a avut produse in joc in evenimentul curent si daca a primit ceva
local took: { [Player]: boolean } = {}

-- La finalul evenimentului, cei fara noroc primesc un mic bonus pentru data viitoare
function EnvironmentService.settleLuck()
	for player, got in took do
		if not got and DataService.get(player) then
			local luck = 0
			DataService.mutate(player, function(d)
				d.norocMutatie = math.min(MutationsConfig.Luck.Max, d.norocMutatie + MutationsConfig.Luck.PerEvent)
				luck = d.norocMutatie
			end)
			Remotes.event("Notify"):FireClient(player, "n_luck", { n = math.floor(luck * 100 + 0.5) }, "event")
		end
	end
	table.clear(took)
end

function EnvironmentService.chanceFor(mutId: string, luck: number): number
	local base = MutationsConfig.ById[mutId].sansaPeTick
	return if MutationsConfig.Luck.Excluded[mutId] then base else base * (1 + luck)
end

-- Fantana si clopoteii: inmultesc sansa doar in evenimentul lor (norocul ramane plafonat separat)
function EnvironmentService.microclimateBoost(data: Types.PlayerData, eventId: string): number
	local boost = 1
	for _, def in UpgradesPlusConfig.Microclimate do
		if def.eveniment == eventId and def.multiplicatorSansa and table.find(data.microclimateItems, def.id) then
			boost *= def.multiplicatorSansa
		end
	end
	return boost
end

-- Ruleaza sansele de mutatie pentru toate produsele de pe rafturi
function EnvironmentService.mutationTick(ev: EnvironmentEventDef)
	local mutId = ev.mutatie
	if not mutId then
		return
	end
	local mut = MutationsConfig.ById[mutId]
	if not mut then
		return
	end
	for player, data in DataService.getAll() do
		local gained = {}
		local chance = EnvironmentService.chanceFor(mutId, data.norocMutatie) * EnvironmentService.microclimateBoost(data, ev.id)
		for _, p in data.plasate do
			if not p.blocat and #p.mutatii < MutationsConfig.MaxMutatii and not table.find(p.mutatii, mutId) then
				took[player] = took[player] or false
				if rng:NextNumber() < chance then
					table.insert(p.mutatii, mutId)
					AgingService.refreshModel(player, p)
					table.insert(gained, p)
				end
			end
		end
		if #gained > 0 then
			took[player] = true
			DataService.mutate(player, function(d)
				d.norocMutatie = 0
				d.statistici.mutatiiGasite[mutId] = true
			end)
			Remotes.event("Notify"):FireClient(player, "n_mutation", { mut = mutId, n = #gained, mult = mut.multiplicator }, "rare")
		end
	end
end

local function runEvent(ev: EnvironmentEventDef)
	current = ev
	endsAt = workspace:GetServerTimeNow() + EnvironmentConfig.Duration
	if ev.id == BREEZE.eveniment and breezeActive() then
		breezeUntil += EnvironmentConfig.Duration -- timpul platit nu se pierde sub briza naturala
		workspace:SetAttribute("BreezeUntil", breezeUntil)
	end
	broadcast()
	while workspace:GetServerTimeNow() < endsAt and current == ev do
		task.wait(MutationsConfig.TickInterval)
		if current == ev then
			EnvironmentService.mutationTick(ev)
		end
	end
	EnvironmentService.settleLuck()
	current = nil
	endsAt = 0
	broadcast()
end

-- Declanseaza un eveniment imediat (folosit la testare)
function EnvironmentService.trigger(id: string)
	if not EnvironmentConfig.ById[id] then
		return
	end
	forceNext = id
	current = nil -- opreste evenimentul curent
	wakeSignal:Fire()
end

function EnvironmentService.Init()
	AgingService.addSpeedBonus(function()
		local natural = if current then current.multiplicatorViteza - 1 else 0
		return if breezeActive() then math.max(natural, EnvironmentConfig.ById[BREEZE.eveniment].multiplicatorViteza - 1) else natural
	end)
end

function EnvironmentService.Start()
	DataService.onLoaded(function(player: Player)
		local id, ends = shown()
		if id then
			Remotes.event("EnvironmentChanged"):FireClient(player, id, ends)
		end
	end)
	task.spawn(function()
		while true do
			task.wait(0.5)
			if breezeOn and not breezeActive() then
				breezeOn = false
				broadcast()
			end
		end
	end)

	-- Comenzi de test (doar in Studio, din panoul 🛠️ sau din chat cand locul e publicat): /event Briza|Umiditate|CurentRece|Spori, /bani 5000, /gata,
	-- /tot (toate imbunatatirile), /tema DefaultStone|EnchantedForest|WhiteMarble|VolcanicObsidian
	if RunService:IsStudio() then
		-- chatul nou (TextChatService) nu trimite mai departe mesajele cu "/": fiecare comanda e un TextChatCommand
		local function run(p: Player, msg: string)
			do
				local id = msg:match("^/event%s+(%w+)")
				if id then
					EnvironmentService.trigger(id)
				end
				local amount = msg:match("^/bani%s+(%d+)")
				if amount then
					DataService.mutate(p, function(d)
						d.bani += tonumber(amount) or 0
					end)
				end
				local theme = msg:match("^/tema%s+(%w+)")
				if msg == "/tot" or (theme and UpgradesPlusConfig.ThemesById[theme]) then
					DataService.mutate(p, function(d)
						if theme then
							d.cellarTheme = theme
							return
						end
						d.microclimateItems = { "Hearth", "MossFountain", "CopperChimes" }
						d.spiritsHired = { "SootDuster", "LanternGuard" }
						d.activeTraps = { "ButterFloor", "BeeHive" }
						d.unlockedFloors = { basement = true, upperGallery = true }
						d.ownedDecor = {}
						for _, def in DecorConfig.List do
							table.insert(d.ownedDecor, def.id)
						end
					end)
					CellarService.refreshUpgrades(p)
					CellarService.refreshFloors(p)
					CellarService.rebuildShelves(p)
				end
				if msg == "/gata" then
					local data = DataService.get(p)
					if data then
						for _, pl in data.plasate do
							local def = ItemsConfig.ById[pl.itemId]
							if def then
								pl.progres = math.max(pl.progres, def.timpMaturare - 0.5)
							end
						end
					end
				end
			end
		end
		-- panoul de test (DevPanel); in jocul publicat nu se conecteaza deloc
		Remotes.event("DevCommand").OnServerEvent:Connect(function(p: Player, text: any)
			if type(text) == "string" and #text <= 40 then
				run(p, text)
			end
		end)
		local TextChatService = game:GetService("TextChatService")
		for _, alias in { "/bani", "/tot", "/gata", "/event", "/tema" } do
			local command = Instance.new("TextChatCommand")
			command.Name = "Test" .. string.sub(alias, 2)
			command.PrimaryAlias = alias
			command.Triggered:Connect(function(source: TextSource, text: string)
				local p = Players:GetPlayerByUserId(source.UserId)
				if p then
					run(p, text)
				end
			end)
			command.Parent = TextChatService
		end
	end

	task.spawn(function()
		while true do
			if not forceNext then
				local waitFor = rng:NextInteger(EnvironmentConfig.IntervalMin, EnvironmentConfig.IntervalMax)
				local woke = false
				local conn = wakeSignal.Event:Connect(function()
					woke = true
				end)
				local t = 0
				while t < waitFor and not woke do
					t += task.wait(1)
				end
				conn:Disconnect()
			end
			local ev: EnvironmentEventDef
			if forceNext then
				ev = EnvironmentConfig.ById[forceNext]
				forceNext = nil
			else
				ev = pickWeighted()
			end
			runEvent(ev)
		end
	end)
end

return EnvironmentService
