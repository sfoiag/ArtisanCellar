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
local Remotes = require(Shared.Remotes)

local Services = script.Parent
local DataService = require(Services.DataService)
local AgingService = require(Services.AgingService)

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

local function broadcast()
	local id = if current then current.id else nil
	workspace:SetAttribute("Environment", id)
	Remotes.event("EnvironmentChanged"):FireAllClients(id, endsAt)
end

-- Ruleaza sansele de mutatie pentru toate produsele de pe rafturi
local function mutationTick(ev: EnvironmentEventDef)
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
		for _, p in data.plasate do
			if #p.mutatii < MutationsConfig.MaxMutatii and not table.find(p.mutatii, mutId) and rng:NextNumber() < mut.sansaPeTick then
				table.insert(p.mutatii, mutId)
				AgingService.refreshModel(player, p)
				table.insert(gained, p)
			end
		end
		if #gained > 0 then
			DataService.mutate(player, function(d)
				d.statistici.mutatiiGasite[mutId] = true
			end)
			Remotes.event("Notify"):FireClient(player, `✨ {mut.nume}! ({#gained} produs{if #gained > 1 then "e" else ""}, x{mut.multiplicator})`, "rare")
		end
	end
end

local function runEvent(ev: EnvironmentEventDef)
	current = ev
	endsAt = workspace:GetServerTimeNow() + EnvironmentConfig.Duration
	broadcast()
	while workspace:GetServerTimeNow() < endsAt and current == ev do
		task.wait(MutationsConfig.TickInterval)
		if current == ev then
			mutationTick(ev)
		end
	end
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
	AgingService.setSpeedProvider(function()
		return if current then current.multiplicatorViteza else 1
	end)
end

function EnvironmentService.Start()
	DataService.onLoaded(function(player: Player)
		if current then
			Remotes.event("EnvironmentChanged"):FireClient(player, current.id, endsAt)
		end
	end)

	-- Comenzi de test (doar in Studio): /event Briza|Umiditate|CurentRece|Spori, /bani 5000
	if RunService:IsStudio() then
		local function hook(p: Player)
			p.Chatted:Connect(function(msg: string)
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
			end)
		end
		Players.PlayerAdded:Connect(hook)
		for _, p in Players:GetPlayers() do
			hook(p)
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
