--!strict
-- Primul minut: Mostenirea Maestrului asteapta pe raft la 95%; cand jucatorul ajunge langa ea
-- atinge 100%. Recompensele garantate sunt date de HarvestService.
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Types = require(Shared.Types)
local OnboardingConfig = require(Shared.Config.OnboardingConfig)
local ItemsConfig = require(Shared.Config.ItemsConfig)

local Services = script.Parent
local DataService = require(Services.DataService)
local CellarService = require(Services.CellarService)
local AgingService = require(Services.AgingService)

type PlacedItem = Types.PlacedItem
type PlayerData = Types.PlayerData

local OnboardingService = {}

local function findHeirloom(data: PlayerData): PlacedItem?
	for _, p in data.plasate do
		if p.itemId == OnboardingConfig.ItemId then
			return p
		end
	end
	return nil
end

local function begin(player: Player, data: PlayerData)
	if data.hookFacut then
		return
	end
	while player.Parent and not CellarService.get(player) do
		task.wait(0.1)
	end
	task.wait(0.2) -- dupa ce AgingService a asezat produsele salvate
	if data.hookFacut then
		return
	end
	local def = ItemsConfig.ById[OnboardingConfig.ItemId]
	local heirloom = findHeirloom(data)
	if not heirloom then
		local item: PlacedItem = {
			uid = HttpService:GenerateGUID(false),
			itemId = OnboardingConfig.ItemId,
			raftIndex = OnboardingConfig.Raft,
			slotIndex = OnboardingConfig.Slot,
			timestampPlasare = os.time(),
			progres = def.timpMaturare * OnboardingConfig.StartProgress,
			mutatii = {},
			marimeMultiplicator = 1,
			blocat = true,
		}
		DataService.mutate(player, function(d)
			table.insert(d.plasate, item)
		end)
		AgingService.spawnFor(player, item, false)
		heirloom = item
	end
	local item = heirloom :: PlacedItem
	while player.Parent and item.blocat do
		local c = CellarService.get(player)
		local char = player.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		if c and hrp then
			local slotPos = CellarService.slotCFrame(c, item.raftIndex, item.slotIndex).Position
			if (hrp.Position - slotPos).Magnitude <= OnboardingConfig.ArriveDistance then
				DataService.mutate(player, function()
					item.blocat = nil
					item.progres = def.timpMaturare
				end)
				AgingService.refreshModel(player, item)
			end
		end
		task.wait(0.15)
	end
end

function OnboardingService.Start()
	DataService.onLoaded(begin)
end

return OnboardingService
