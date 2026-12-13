--!strict
-- Formula de valoare (serverul e autoritar; clientul o foloseste doar pentru afisare)
local Config = script.Parent.Parent.Config
local ItemsConfig = require(Config.ItemsConfig)
local MutationsConfig = require(Config.MutationsConfig)
local ToolsConfig = require(Config.ToolsConfig)

local Valuation = {}

function Valuation.mutationMultiplier(mutatii: { string }): number
	if MutationsConfig.Cumulare == "multiplicativ" then
		local m = 1
		for _, id in mutatii do
			local def = MutationsConfig.ById[id]
			if def then
				m *= def.multiplicator
			end
		end
		return m
	end
	local m = 1
	for _, id in mutatii do
		local def = MutationsConfig.ById[id]
		if def then
			m += def.multiplicator - 1
		end
	end
	return m
end

function Valuation.value(itemId: string, mutatii: { string }, marime: number, toolId: string?): number
	local def = ItemsConfig.ById[itemId]
	if not def then
		return 0
	end
	local tool = ToolsConfig.ById[toolId or ToolsConfig.Default]
	local toolBonus = if tool then tool.bonusValoare else 1
	local sizeMul = marime ^ MutationsConfig.ExponentMarime
	return math.floor(def.valoareBaza * Valuation.mutationMultiplier(mutatii) * sizeMul * toolBonus + 0.5)
end

return Valuation
