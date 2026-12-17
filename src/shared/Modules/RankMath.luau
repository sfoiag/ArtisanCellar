--!strict
-- Rangul unui jucator, calculat din date (acelasi calcul pe server si pe client).
local Shared = script.Parent.Parent
local Types = require(Shared.Types)
local Config = require(Shared.Config.UpgradesPlusConfig)

local RankMath = {}

function RankMath.recipes(data: Types.PlayerData): number
	local n = 0
	for _, known in data.reteteDeblocate do
		if known then
			n += 1
		end
	end
	return n
end

-- Cel mai inalt rang la care ambele conditii sunt indeplinite
function RankMath.index(data: Types.PlayerData): number
	local recipes, best = RankMath.recipes(data), 1
	for i, r in Config.Ranks do
		if data.lifetimeEarned >= r.castig and recipes >= r.retete then
			best = i
		else
			break
		end
	end
	return best
end

-- Progresul spre rangul urmator: 0..1 la bani, plus retetele care lipsesc
function RankMath.progress(data: Types.PlayerData): (Types.RankDef, Types.RankDef?, number, number)
	local i = RankMath.index(data)
	local cur, nxt = Config.Ranks[i], Config.Ranks[i + 1]
	if not nxt then
		return cur, nil, 1, 0
	end
	local frac = math.clamp((data.lifetimeEarned - cur.castig) / (nxt.castig - cur.castig), 0, 1)
	return cur, nxt, frac, math.max(0, nxt.retete - RankMath.recipes(data))
end

return RankMath
