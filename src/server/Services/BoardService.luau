--!strict
-- Comenzi speciale de platouri: 3 comenzi active per jucator, platite peste valoarea produselor.
-- Ultimul platou livrat ramane expus pe masa din pivnita.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Types = require(Shared.Types)
local BoardsConfig = require(Shared.Config.BoardsConfig)
local Remotes = require(Shared.Remotes)
local BoardMath = require(Shared.Modules.BoardMath)
local BoardBuilder = require(Shared.Modules.BoardBuilder)

local Services = script.Parent
local DataService = require(Services.DataService)
local CellarService = require(Services.CellarService)
local CellarBuilder = require(script.Parent.Parent.Cellar.CellarBuilder)

type PlayerData = Types.PlayerData

local BoardService = {}
local rng = Random.new()

local function notify(p: Player, key: string, args: { [string]: any }?, kind: string)
	Remotes.event("Notify"):FireClient(p, key, args, kind)
end

local function eligible(data: PlayerData, board: BoardsConfig.BoardDef): boolean
	for _, ing in board.ingrediente do
		if not data.reteteDeblocate[ing.item] then
			return false
		end
	end
	return true
end

-- O comanda noua, diferita de cele active si (daca se poate) de cea inlocuita
local function draw(data: PlayerData, avoid: string?): string?
	local options: { string } = {}
	for _, b in BoardsConfig.List do
		if b.id ~= avoid and not table.find(data.comenzi, b.id) and eligible(data, b) then
			table.insert(options, b.id)
		end
	end
	if #options == 0 then
		return if avoid and not table.find(data.comenzi, avoid) then avoid else nil
	end
	return options[rng:NextInteger(1, #options)]
end

local function fill(data: PlayerData)
	for i = #data.comenzi, 1, -1 do
		if not BoardsConfig.ById[data.comenzi[i]] then
			table.remove(data.comenzi, i)
		end
	end
	while #data.comenzi < BoardsConfig.ActiveOrders do
		local id = draw(data)
		if not id then
			break
		end
		table.insert(data.comenzi, id)
	end
end

local function replace(data: PlayerData, index: number)
	local old = table.remove(data.comenzi, index) :: string
	local id = draw(data, old)
	if id then
		table.insert(data.comenzi, index, id)
	end
end

local function display(player: Player, boardId: string)
	local c = CellarService.get(player)
	if not c or not BoardsConfig.ById[boardId] then
		return
	end
	local function put(name: string, cf: CFrame)
		local old = c.model:FindFirstChild(name)
		if old then
			old:Destroy()
		end
		local m = BoardBuilder.build(boardId, cf, 0.68)
		m.Name = name
		m.Parent = c.model
	end
	put("BoardDisplay", c.origin * CellarBuilder.BOARD_SPOT)
	-- si pe masa din Galerie, daca exista
	local spot = c.model:FindFirstChild("GalleryBoardSpot", true) :: BasePart?
	if spot then
		put("BoardDisplayGallery", spot.CFrame)
	end
end

function BoardService.refreshDisplay(player: Player)
	local data = DataService.get(player)
	if data then
		display(player, data.ultimulPlatou)
	end
end

local function validIndex(data: PlayerData, index: any): number?
	if type(index) ~= "number" or index ~= index then
		return nil
	end
	local i = math.floor(index)
	return if data.comenzi[i] then i else nil
end

local function onCraft(player: Player, index: any)
	local data = DataService.get(player)
	local i = data and validIndex(data, index)
	if not data or not i or player:GetAttribute("InTrade") then
		return
	end
	local board = BoardsConfig.ById[data.comenzi[i]]
	local chosen = BoardMath.pick(data.inventarProduseFinite, board)
	if not chosen then
		notify(player, "n_board_missing", nil, "info")
		return
	end
	local reward = BoardMath.reward(chosen, board)
	DataService.mutate(player, function(d)
		for _, p in chosen do
			local at = table.find(d.inventarProduseFinite, p)
			if at then
				table.remove(d.inventarProduseFinite, at)
			end
		end
		DataService.earn(d, reward)
		d.statistici.platouri += 1
		d.ultimulPlatou = board.id
		replace(d, i)
	end)
	display(player, board.id)
	Remotes.event("BoardCrafted"):FireClient(player, board.id, reward)
	if BoardsConfig.AnnounceRarities[board.raritate] then
		Remotes.event("GlobalAnnounce"):FireAllClients("ann_board", { name = player.DisplayName, board = board.id })
	end
end

local function onReroll(player: Player, index: any)
	local data = DataService.get(player)
	local i = data and validIndex(data, index)
	if not data or not i then
		return
	end
	local left = data.comandaSchimb + BoardsConfig.RerollCooldown - os.time()
	if left > 0 then
		notify(player, "n_board_wait", { n = math.ceil(left / 60) }, "info")
		return
	end
	DataService.mutate(player, function(d)
		d.comandaSchimb = os.time()
		replace(d, i)
	end)
end

function BoardService.Start()
	DataService.onLoaded(function(player: Player, data: PlayerData)
		DataService.mutate(player, fill)
		while player.Parent and not CellarService.get(player) do
			task.wait(0.1)
		end
		if data.ultimulPlatou ~= "" then
			display(player, data.ultimulPlatou)
		end
	end)
	Remotes.event("CraftBoard").OnServerEvent:Connect(onCraft)
	Remotes.event("RerollBoard").OnServerEvent:Connect(onReroll)
end

return BoardService
