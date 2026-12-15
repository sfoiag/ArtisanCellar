--!strict
-- Reguli pentru platouri, comune serverului (autoritar) si clientului (afisare).
local Shared = script.Parent.Parent
local Types = require(Shared.Types)
local BoardsConfig = require(Shared.Config.BoardsConfig)
local ItemsConfig = require(Shared.Config.ItemsConfig)

type FinishedProduct = Types.FinishedProduct

local BoardMath = {}

-- Multiplicatorul creste cu raritatea fiecarui produs folosit
function BoardMath.multiplier(board: BoardsConfig.BoardDef): number
	local m = BoardsConfig.BaseMultiplier
	for _, ing in board.ingrediente do
		local def = ItemsConfig.ById[ing.item]
		m += (BoardsConfig.RarityBonus[def.raritate] or 0) * ing.n
	end
	return math.floor(m * 100 + 0.5) / 100
end

-- Alege cele mai valoroase produse potrivite; al doilea rezultat = cate sunt din fiecare tip
function BoardMath.pick(products: { FinishedProduct }, board: BoardsConfig.BoardDef): ({ FinishedProduct }?, { [string]: number })
	local chosen: { FinishedProduct } = {}
	local have: { [string]: number } = {}
	local complete = true
	for _, ing in board.ingrediente do
		local match: { FinishedProduct } = {}
		for _, p in products do
			if p.itemId == ing.item then
				table.insert(match, p)
			end
		end
		have[ing.item] = #match
		table.sort(match, function(a: FinishedProduct, b: FinishedProduct): boolean
			return a.valoare > b.valoare
		end)
		if #match < ing.n then
			complete = false
		else
			for i = 1, ing.n do
				table.insert(chosen, match[i])
			end
		end
	end
	return if complete then chosen else nil, have
end

function BoardMath.reward(chosen: { FinishedProduct }, board: BoardsConfig.BoardDef): number
	local sum = 0
	for _, p in chosen do
		sum += p.valoare
	end
	return math.floor(sum * BoardMath.multiplier(board) + 0.5)
end

-- Plata estimata cu produse obisnuite (cat timp nu ai tot ce trebuie)
function BoardMath.baseReward(board: BoardsConfig.BoardDef): number
	local sum = 0
	for _, ing in board.ingrediente do
		sum += ItemsConfig.ById[ing.item].valoareBaza * ing.n
	end
	return math.floor(sum * BoardMath.multiplier(board) + 0.5)
end

return BoardMath
