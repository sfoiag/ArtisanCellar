--!strict
-- Recoltare la 100% maturare, cu unealta echipata. Serverul calculeaza valoarea
-- si face roll pentru dropuri rare (Miez de Chihlimbar/Aur, Reteta Pierduta, Fragment de Unealta).
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Types = require(Shared.Types)
local GameConfig = require(Shared.Config.GameConfig)
local ItemsConfig = require(Shared.Config.ItemsConfig)
local ToolsConfig = require(Shared.Config.ToolsConfig)
local DropsConfig = require(Shared.Config.DropsConfig)
local Remotes = require(Shared.Remotes)
local Valuation = require(Shared.Modules.Valuation)

local Services = script.Parent
local DataService = require(Services.DataService)
local CellarService = require(Services.CellarService)
local AgingService = require(Services.AgingService)

type HarvestResult = Types.HarvestResult
type PlayerData = Types.PlayerData
type Drop = { tip: string, valoare: number?, itemId: string? }

local HarvestService = {}

local rng = Random.new()
local lastHarvest: { [Player]: number } = {}
local HARVEST_COOLDOWN = 0.25
local SHATTER_DELAY = 0.45

local function rollDrops(data: PlayerData, value: number, toolId: string): { Drop }
	local tool = ToolsConfig.ById[toolId]
	local bonus = if tool then tool.bonusDrop else 1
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

local function onHarvest(player: Player, uid: any)
	if type(uid) ~= "string" then
		return
	end
	local now = os.clock()
	if lastHarvest[player] and now - lastHarvest[player] < HARVEST_COOLDOWN then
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
		Remotes.event("Notify"):FireClient(player, "Încă nu e gata. Răbdare de artizan!", "info")
		return
	end
	local model = AgingService.getModel(player, uid)
	if model and model:GetAttribute("Harvesting") then
		return
	end
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not hrp or not CellarService.isInside(c, hrp.Position) then
		return
	end
	local slotPos = CellarService.slotCFrame(c, p.raftIndex, p.slotIndex).Position
	if (hrp.Position - slotPos).Magnitude > GameConfig.MaxInteractDistance then
		Remotes.event("Notify"):FireClient(player, "Apropie-te de raft.", "info")
		return
	end

	local toolId = if data.unelte[data.uneltaEchipata] then data.uneltaEchipata else ToolsConfig.Default
	local value = Valuation.value(p.itemId, p.mutatii, p.marimeMultiplicator, toolId)
	local result: HarvestResult

	-- scoate din date imediat (fara dubla recoltare), modelul dispare dupa animatie
	local idx = table.find(data.plasate, p)
	if not idx then
		return
	end
	table.remove(data.plasate, idx)
	if model then
		model:SetAttribute("Harvesting", true)
	end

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
		local drops = rollDrops(d, value, toolId)
		result = {
			uid = uid,
			itemId = p.itemId,
			valoare = value,
			mutatii = p.mutatii,
			marimeMultiplicator = p.marimeMultiplicator,
			drops = drops,
		}
	end)

	Remotes.event("HarvestResult"):FireClient(player, result)
	Remotes.event("HarvestFX"):FireAllClients(player.UserId, uid)

	task.delay(SHATTER_DELAY, function()
		if model then
			model:Destroy()
		end
		AgingService.forgetModel(player, uid)
	end)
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
	Remotes.event("EquipTool").OnServerEvent:Connect(onEquip)
	Players.PlayerRemoving:Connect(function(p: Player)
		lastHarvest[p] = nil
	end)
end

return HarvestService
