--!strict
-- Viteza de maturare. Toate bonusurile se ADUNA: TimpReal = TimpBaza / (1 + suma bonusurilor).
local Shared = script.Parent.Parent
local Types = require(Shared.Types)
local UpgradesPlusConfig = require(Shared.Config.UpgradesPlusConfig)

local SpeedMath = {}

local function owned(list: { Types.UpgradeDef }, ids: { string }): number
	local sum = 0
	-- se parcurge config-ul, nu datele: un id duplicat sau necunoscut nu aduce nimic in plus
	for _, def in list do
		if def.bonusViteza and table.find(ids, def.id) then
			sum += def.bonusViteza
		end
	end
	return sum
end

-- Bonusuri permanente (Vatra, Spiridus): se aplica si cat esti offline
function SpeedMath.passiveBonus(data: Types.PlayerData): number
	return owned(UpgradesPlusConfig.Microclimate, data.microclimateItems) + owned(UpgradesPlusConfig.Spirits, data.spiritsHired)
end

-- Bonusul locului: Crama Adanca ajuta doar produsele de pe rafturile ei
function SpeedMath.shelfBonus(data: Types.PlayerData, raft: number): number
	local sum = 0
	for _, def in UpgradesPlusConfig.Floors do
		if def.bonusViteza and def.rafturi and table.find(def.rafturi, raft) and (data.unlockedFloors :: any)[def.camp] == true then
			sum += def.bonusViteza
		end
	end
	return sum
end

function SpeedMath.speed(bonusSum: number): number
	return 1 + math.max(0, bonusSum)
end

return SpeedMath
