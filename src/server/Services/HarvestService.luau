--!strict
-- Recoltare la 100% maturare, cu unealta echipata:
--   1. clientul cere recoltarea, serverul valideaza si porneste mini-jocul (zona aurie aleasa de server)
--   2. clientul trimite momentul in care a oprit acul; serverul decide daca a nimerit
--   3. serverul calculeaza valoarea si dropurile rare
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Types = require(Shared.Types)
local GameConfig = require(Shared.Config.GameConfig)
local ItemsConfig = require(Shared.Config.ItemsConfig)
local ToolsConfig = require(Shared.Config.ToolsConfig)
local MutationsConfig = require(Shared.Config.MutationsConfig)
local DropsConfig = require(Shared.Config.DropsConfig)
local Remotes = require(Shared.Remotes)
local Valuation = require(Shared.Modules.Valuation)
local Slice = require(Shared.Modules.Slice)
local SliceConfig = require(Shared.Config.SliceConfig)
local OnboardingConfig = require(Shared.Config.OnboardingConfig)

local Services = script.Parent
local DataService = require(Services.DataService)
local CellarService = require(Services.CellarService)
local AgingService = require(Services.AgingService)

type HarvestResult = Types.HarvestResult
type PlayerData = Types.PlayerData
type PlacedItem = Types.PlacedItem
type Drop = { tip: string, valoare: number?, itemId: string? }
type Session = { uid: string, start: number, goldStart: number, goldSize: number }

local HarvestService = {}

local rng = Random.new()
local lastHarvest: { [Player]: number } = {}
local sessions: { [Player]: Session } = {}
local HARVEST_COOLDOWN = 0.25
local SHATTER_DELAY = 0.45

local function rollDrops(data: PlayerData, value: number, toolId: string, luck: number): { Drop }
	local tool = ToolsConfig.ById[toolId]
	local bonus = (if tool then tool.bonusDrop else 1) * luck
	local drops: { Drop } = {}
	for _, d in DropsConfig.List do
		local chance = math.min(DropsConfig.MaxDropChance, d.sansa * bonus)
		if rng:NextNumber() < chance then
			if d.id == "RetetaPierduta" then
				local locked = {}
				for _, item in ItemsConfig.List do
					if not data.reteteDeblocate[item.id] then
						table.insert(locked, item.id)
					end
				end
				if #locked > 0 then
					local pick = locked[rng:NextInteger(1, #locked)]
					data.reteteDeblocate[pick] = true
					table.insert(drops, { tip = d.id :: string, itemId = pick })
				else
					-- toate retetele stiute: devine un miez de chihlimbar
					local bani = value * 2
					data.bani += bani
					data.statistici.baniTotal += bani
					table.insert(drops, { tip = "MiezChihlimbar", valoare = bani })
				end
			elseif d.id == "FragmentUnealta" then
				data.fragmenteUnelte += 1
				table.insert(drops, { tip = d.id :: string, valoare = 1 })
			else
				local bani = math.floor(value * d.multiplicatorValoare)
				data.bani += bani
				data.statistici.baniTotal += bani
				table.insert(drops, { tip = d.id :: string, valoare = bani })
			end
		end
	end
	return drops
end

-- Darul primului minut: bani si prima reteta, garantate
local function heirloomDrops(data: PlayerData): { Drop }
	local recipe = OnboardingConfig.RecipeReward
	data.reteteDeblocate[recipe] = true
	data.bani += OnboardingConfig.BonusMoney
	data.statistici.baniTotal += OnboardingConfig.BonusMoney
	data.hookFacut = true
	return {
		{ tip = "RetetaPierduta", itemId = recipe },
		{ tip = "DarulMaestrului", valoare = OnboardingConfig.BonusMoney },
	}
end

local function announce(player: Player, result: HarvestResult)
	local mult = Valuation.mutationMultiplier(result.mutatii)
	if mult >= GameConfig.AnnounceMultiplier then
		local best, bestMult = "", 0
		for _, id in result.mutatii do
			local def = MutationsConfig.ById[id]
			if def and def.multiplicator > bestMult then
				best, bestMult = id, def.multiplicator
			end
		end
		Remotes.event("GlobalAnnounce"):FireAllClients("ann_mutation", { name = player.DisplayName, item = result.itemId, mut = best, mult = mult })
	end
	for _, d in result.drops do
		if d.tip == "RetetaPierduta" then
			Remotes.event("GlobalAnnounce"):FireAllClients("ann_recipe", { name = player.DisplayName, item = d.itemId })
		end
	end
end

local function finish(player: Player, uid: string, perfect: boolean)
	sessions[player] = nil
	local data = DataService.get(player)
	if not data then
		return
	end
	local p, idx = AgingService.findPlaced(data, uid)
	if not p or not idx then
		return
	end
	local model = AgingService.getModel(player, uid)
	local isHeirloom = p.itemId == OnboardingConfig.ItemId

	-- scoate din date imediat (fara dubla recoltare), modelul dispare dupa animatie
	table.remove(data.plasate, idx)
	if isHeirloom and not table.find(p.mutatii, OnboardingConfig.Mutation) then
		table.insert(p.mutatii, OnboardingConfig.Mutation)
		AgingService.refreshModel(player, p)
	end

	local toolId = if data.unelte[data.uneltaEchipata] then data.uneltaEchipata else ToolsConfig.Default
	local base = Valuation.value(p.itemId, p.mutatii, p.marimeMultiplicator, toolId)
	local value = math.floor(base * (p.valoareMul or 1) * (if perfect then SliceConfig.ValueBonus else 1) + 0.5)
	local result: HarvestResult
	DataService.mutate(player, function(d)
		table.insert(d.inventarProduseFinite, {
			uid = HttpService:GenerateGUID(false),
			itemId = p.itemId,
			mutatii = p.mutatii,
			marimeMultiplicator = p.marimeMultiplicator,
			valoare = value,
			timestamp = os.time(),
		})
		d.statistici.recoltari += 1
		if #p.mutatii == 0 then
			d.norocMutatie = math.min(MutationsConfig.Luck.Max, d.norocMutatie + MutationsConfig.Luck.PerHarvest)
		end
		for _, id in p.mutatii do
			d.statistici.mutatiiGasite[id] = true
		end
		local drops = if isHeirloom then heirloomDrops(d) else rollDrops(d, value, toolId, if perfect then SliceConfig.LuckBonus else 1)
		result = {
			uid = uid,
			itemId = p.itemId,
			valoare = value,
			mutatii = p.mutatii,
			marimeMultiplicator = p.marimeMultiplicator,
			drops = drops,
			perfect = perfect,
		}
	end)

	task.delay(if isHeirloom then OnboardingConfig.MutationReveal else 0, function()
		if player.Parent then
			Remotes.event("HarvestResult"):FireClient(player, result)
		end
		Remotes.event("HarvestFX"):FireAllClients(player.UserId, uid, perfect)
		announce(player, result)
		task.wait(SHATTER_DELAY + (if perfect then SliceConfig.Hitstop else 0))
		if model then
			model:Destroy()
		end
		AgingService.forgetModel(player, uid)
	end)
end

local function startSlice(player: Player, p: PlacedItem)
	local size = if p.itemId == OnboardingConfig.ItemId then SliceConfig.FirstGoldenZone else SliceConfig.GoldenZone
	-- aliniata la segmentele desenate, ca ce vezi sa fie exact ce se verifica
	local n = SliceConfig.Segments
	local span = math.floor(size * n + 0.5)
	local first = rng:NextInteger(math.floor(n * 0.2), n - span - 1)
	local s: Session = { uid = p.uid, start = os.clock(), goldStart = first / n, goldSize = span / n }
	sessions[player] = s
	Remotes.event("SliceStart"):FireClient(player, p.uid, s.goldStart, s.goldSize)
	-- fara raspuns: recoltare normala
	task.delay(SliceConfig.LeadIn + SliceConfig.Duration + SliceConfig.LatencyGrace, function()
		if sessions[player] == s then
			finish(player, s.uid, false)
		end
	end)
end

local function onSliceStop(player: Player, uid: any, t: any)
	local s = sessions[player]
	if not s or uid ~= s.uid then
		return
	end
	local perfect = false
	if type(t) == "number" and t >= 0 and t <= SliceConfig.Duration then
		-- timpul raportat trebuie sa se potriveasca cu ceasul serverului
		local elapsed = os.clock() - s.start - SliceConfig.LeadIn
		if t <= elapsed + 0.05 and elapsed - t <= SliceConfig.LatencyGrace then
			perfect = Slice.inZone(Slice.position(t), s.goldStart, s.goldSize)
		end
	end
	finish(player, s.uid, perfect)
end

local function onHarvest(player: Player, uid: any)
	if type(uid) ~= "string" then
		return
	end
	local now = os.clock()
	if sessions[player] or (lastHarvest[player] and now - lastHarvest[player] < HARVEST_COOLDOWN) then
		return
	end
	lastHarvest[player] = now

	local data = DataService.get(player)
	local c = CellarService.get(player)
	if not data or not c then
		return
	end
	local p = AgingService.findPlaced(data, uid)
	if not p then
		return
	end
	local def = ItemsConfig.ById[p.itemId]
	if not def or p.progres < def.timpMaturare then
		Remotes.event("Notify"):FireClient(player, "n_not_ready", nil, "info")
		return
	end
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not hrp or not CellarService.isInside(c, hrp.Position) then
		return
	end
	local slotPos = CellarService.slotCFrame(c, p.raftIndex, p.slotIndex).Position
	if (hrp.Position - slotPos).Magnitude > GameConfig.MaxInteractDistance then
		Remotes.event("Notify"):FireClient(player, "n_get_closer", nil, "info")
		return
	end

	startSlice(player, p)
end

local function onEquip(player: Player, toolId: any)
	if type(toolId) ~= "string" then
		return
	end
	local data = DataService.get(player)
	if not data or not data.unelte[toolId] then
		return
	end
	DataService.mutate(player, function(d)
		d.uneltaEchipata = toolId
	end)
end

function HarvestService.Start()
	Remotes.event("Harvest").OnServerEvent:Connect(onHarvest)
	Remotes.event("SliceStop").OnServerEvent:Connect(onSliceStop)
	Remotes.event("EquipTool").OnServerEvent:Connect(onEquip)
	Players.PlayerRemoving:Connect(function(p: Player)
		lastHarvest[p] = nil
		sessions[p] = nil
	end)
end

return HarvestService
