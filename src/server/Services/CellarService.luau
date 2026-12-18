--!strict
-- Pivnite per jucator (geometria e in Cellar/CellarBuilder). Aici: alocare, rafturi,
-- upgrade, teleport, vizite.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.Config.GameConfig)
local OnboardingConfig = require(Shared.Config.OnboardingConfig)
local Remotes = require(Shared.Remotes)
local Types = require(Shared.Types)
local UpgradesPlusConfig = require(Shared.Config.UpgradesPlusConfig)
local CellarSpace = require(Shared.Modules.CellarSpace)

local Services = script.Parent
local DataService = require(Services.DataService)
local AtmosphereService = require(Services.AtmosphereService)
local CellarBuilder = require(script.Parent.Parent.Cellar.CellarBuilder)
local FloorsBuilder = require(script.Parent.Parent.Cellar.FloorsBuilder)
local DecorBuilder = require(script.Parent.Parent.Cellar.DecorBuilder)
local PropsBuilder = require(script.Parent.Parent.Cellar.PropsBuilder)
local VillageBuilder = require(script.Parent.Parent.Cellar.VillageBuilder)

type PlayerData = Types.PlayerData

local CellarService = {}


local HALF_W, HALF_L = CellarBuilder.HALF_W, CellarBuilder.HALF_L

-- owner = Player sau (in previzualizare) un tabel { UserId, DisplayName }
export type Cellar = {
	owner: any,
	index: number,
	origin: CFrame,
	model: Model,
	shelves: Folder,
	slots: Folder,
	products: Folder,
}

local cellars: { [any]: Cellar } = {}
local usedIndices: { [number]: boolean } = {}
local root: Folder
local plots: { [number]: VillageBuilder.Plot } = {}
local village: Folder
-- Poate refuza o vizita (ex. cineva dat afara cu matura)
local visitGuard: (Player, any) -> boolean = function(_visitor: Player, _owner: any)
	return true
end

function CellarService.setVisitGuard(fn: (Player, any) -> boolean)
	visitGuard = fn
end

function CellarService.shelfCount(data: PlayerData): number
	return math.min(GameConfig.MaxShelves, GameConfig.StartingShelves + data.nivelPivnita - 1)
end

-- Rafturile de la parter vin pe rand; cele de la etaje, odata cu etajul
function CellarService.hasShelf(data: PlayerData, raft: number): boolean
	if raft % 1 ~= 0 or raft < 1 then
		return false
	elseif raft <= GameConfig.MaxShelves then
		return raft <= CellarService.shelfCount(data)
	end
	for _, def in UpgradesPlusConfig.Floors do
		if def.rafturi and table.find(def.rafturi, raft) then
			return (data.unlockedFloors :: any)[def.camp] == true
		end
	end
	return false
end

function CellarService.slotCFrame(c: Cellar, raftIndex: number, slotIndex: number): CFrame
	return CellarBuilder.slotCFrame(c.origin, raftIndex, slotIndex)
end

local function buildSlots(c: Cellar, raftIndex: number)
	for s = 1, GameConfig.SlotsPerShelf do
		local cf = CellarService.slotCFrame(c, raftIndex, s)
		local slot = Instance.new("Part")
		slot.Name = "Slot"
		slot.Size = Vector3.new(CellarBuilder.SLOT_SPACING - 0.3, 0.3, CellarBuilder.SHELF_DEPTH - 0.6)
		slot.CFrame = cf * CFrame.new(0, 0.16, 0)
		slot.Anchored = true
		slot.CanCollide = false
		slot.CanTouch = false
		slot.CastShadow = false
		slot.Transparency = 1
		slot.Material = Enum.Material.Neon
		slot.Color = Color3.fromHex("FFC98A")
		slot:SetAttribute("Owner", c.owner.UserId)
		slot:SetAttribute("Raft", raftIndex)
		slot:SetAttribute("Slot", s)
		slot:AddTag("CellarSlot")
		slot.Parent = c.slots
	end
end

local function buildUpgrade(c: Cellar, data: PlayerData)
	local old = c.model:FindFirstChild("UpgradeSign")
	if old then
		old:Destroy()
	end
	local count = CellarService.shelfCount(data)
	if count >= GameConfig.MaxShelves then
		return
	end
	local cost = GameConfig.ShelfUpgradeCost(data.nivelPivnita)
	local m, board = CellarBuilder.buildLockedBay(c.model, c.origin, count + 1, cost)
	local prompt = Instance.new("ProximityPrompt")
	prompt.HoldDuration = 0.6
	prompt.MaxActivationDistance = 10
	prompt.RequiresLineOfSight = false
	CellarBuilder.localize(prompt, "ActionText", "prompt_build_shelf")
	CellarBuilder.localize(prompt, "ObjectText", "prompt_cost", { cost = cost })
	prompt:AddTag("OwnerPrompt")
	prompt.Parent = board
	prompt.Triggered:Connect(function(p: Player)
		if p == c.owner then
			CellarService.upgradeShelf(p)
		end
	end)
	local _ = m
end

function CellarService.rebuildShelves(owner: any, dataOverride: PlayerData?)
	local c = cellars[owner]
	local data = dataOverride or DataService.get(owner)
	if not c or not data then
		return
	end
	c.shelves:ClearAllChildren()
	c.slots:ClearAllChildren()
	for i = 1, CellarService.shelfCount(data) do
		CellarBuilder.buildShelf(c.shelves, c.origin, i)
		buildSlots(c, i)
	end
	for _, def in UpgradesPlusConfig.Floors do
		local rafturi: { number } = def.rafturi or {}
		for _, i in rafturi do
			if CellarService.hasShelf(data, i) then
				CellarBuilder.buildShelf(c.shelves, c.origin, i)
				buildSlots(c, i)
			end
		end
	end
	buildUpgrade(c, data)
	PropsBuilder.dressShelves(c.shelves, c.origin, data.cellarTheme)
end

-- Usile sigilate sau etajele construite, dupa ce detine jucatorul
function CellarService.refreshFloors(owner: any, dataOverride: PlayerData?)
	local c = cellars[owner]
	local data = dataOverride or DataService.get(owner)
	if not c or not data then
		return
	end
	FloorsBuilder.build(c.model, c.origin, data.unlockedFloors)
	VillageBuilder.setFloors(plots[c.index], data.unlockedFloors.upperGallery, data.unlockedFloors.basement)
	local shown = c.model:GetAttribute("Theme")
	CellarBuilder.themeFloors(c.model, if type(shown) == "string" then shown else data.cellarTheme)
	CellarBuilder.tintLights(c.model, if type(shown) == "string" then shown else data.cellarTheme)
	DecorBuilder.build(c.model, c.origin, data)
end

-- Arata o tema fara sa schimbe datele (previzualizarea din "Pivnita mea")
function CellarService.showTheme(owner: any, themeId: string)
	local c = cellars[owner]
	if not c then
		return
	end
	CellarBuilder.applyTheme(c.model, themeId)
	PropsBuilder.themeProps(c.model, c.origin, themeId)
	PropsBuilder.dressShelves(c.shelves, c.origin, themeId)
end

-- Decorul asezat (DecorConfig); fresh = locul pe care obiectul tocmai a fost pus
function CellarService.refreshDecor(owner: any, dataOverride: PlayerData?, fresh: string?)
	local c = cellars[owner]
	local data = dataOverride or DataService.get(owner)
	if c and data then
		DecorBuilder.build(c.model, c.origin, data, fresh)
	end
end

-- Tema si obiectele imbunatatirilor cumparate (UpgradesPlusConfig). Se apeleaza dupa orice
-- schimbare in date sau la usa: construieste doar ce lipseste, scoate doar ce nu mai trebuie.
function CellarService.refreshUpgrades(owner: any, dataOverride: PlayerData?)
	local c = cellars[owner]
	local data = dataOverride or DataService.get(owner)
	if not c or not data then
		return
	end
	local folder: Instance = c.model:FindFirstChild("Upgrades") or Instance.new("Folder")
	folder.Name = "Upgrades"
	folder.Parent = c.model
	local want: { [string]: boolean } = {}
	for _, list in { data.microclimateItems, data.spiritsHired, data.activeTraps } :: { { string } } do
		for _, id in list do
			want[id] = PropsBuilder.has(id)
		end
	end
	-- untul e intins doar cat usa e descuiata
	want.ButterFloor = want.ButterFloor and c.model:GetAttribute("DoorOpen") == true
	for id, on in want do
		if on and not folder:FindFirstChild(id) then
			PropsBuilder.build(id, folder, c.origin)
		end
	end
	for _, m in folder:GetChildren() do
		if not want[m.Name] then
			m:Destroy()
		end
	end
	c.model:SetAttribute("Spirits", table.concat(data.spiritsHired, ",")) -- spiridusul e desenat pe client
	CellarBuilder.applyTheme(c.model, data.cellarTheme)
	PropsBuilder.themeProps(c.model, c.origin, data.cellarTheme)
	PropsBuilder.dressShelves(c.shelves, c.origin, data.cellarTheme)
end

function CellarService.upgradeShelf(player: Player)
	local data = DataService.get(player)
	if not data then
		return
	end
	if CellarService.shelfCount(data) >= GameConfig.MaxShelves then
		Remotes.event("Notify"):FireClient(player, "n_shelves_full", nil, "info")
		return
	end
	local cost = GameConfig.ShelfUpgradeCost(data.nivelPivnita)
	if data.bani < cost then
		Remotes.event("Notify"):FireClient(player, "n_need_money", { n = cost - math.floor(data.bani) }, "error")
		return
	end
	DataService.mutate(player, function(d)
		d.bani -= cost
		d.nivelPivnita += 1
	end)
	CellarService.rebuildShelves(player)
	Remotes.event("Notify"):FireClient(player, "n_new_shelf", nil, "success")
end

------------------------------------------------------------------
-- Ciclu de viata
------------------------------------------------------------------
-- LoadCharacterAsync (API nou) cu fallback pe LoadCharacter
local function loadCharacter(player: Player)
	if player.Parent == nil then
		return
	end
	local ok = pcall(function()
		player:LoadCharacterAsync()
	end)
	if not ok and player.Parent then
		(player :: any):LoadCharacter()
	end
end

local function allocIndex(): number
	local i = 1
	while usedIndices[i] do
		i += 1
	end
	usedIndices[i] = true
	return i
end

function CellarService.get(owner: any): Cellar?
	return cellars[owner]
end

function CellarService.getByUserId(userId: number): Cellar?
	for o, c in cellars do
		if o.UserId == userId then
			return c
		end
	end
	return nil
end

function CellarService.spawnCFrame(c: Cellar): CFrame
	return c.origin * CFrame.new(0, 3.5, HALF_L - 16)
end

function CellarService.isInside(c: Cellar, pos: Vector3): boolean
	return CellarSpace.floorAt(c.origin:PointToObjectSpace(pos), (c.model:GetAttribute("Floors") :: string?) or "") ~= nil
end

function CellarService.teleport(player: Player, c: Cellar)
	local char = player.Character
	if char then
		char:PivotTo(CellarService.spawnCFrame(c))
		Remotes.event("CameraFace"):FireClient(player)
	end
	player:SetAttribute("VisitingUserId", c.owner.UserId)
end

-- Construieste pivnita pentru un proprietar (Player sau proprietar de previzualizare)
function CellarService.create(owner: any, data: PlayerData): Cellar
	local index = allocIndex()
	local plot = plots[index] or VillageBuilder.buildPlot(village, index)
	plots[index] = plot
	VillageBuilder.setVacant(plot, false)
	local origin = plot.origin
	local model = Instance.new("Model")
	model.Name = "Cellar_" .. owner.UserId
	model:SetAttribute("Owner", owner.UserId)
	-- pentru client: in ce pivnita se afla cineva
	model:SetAttribute("Origin", origin)

	local shelves = Instance.new("Folder")
	shelves.Name = "Shelves"
	shelves.Parent = model
	local slots = Instance.new("Folder")
	slots.Name = "Slots"
	slots.Parent = model
	local products = Instance.new("Folder")
	products.Name = "Products"
	products.Parent = model

	local c: Cellar = {
		owner = owner,
		index = index,
		origin = origin,
		model = model,
		shelves = shelves,
		slots = slots,
		products = products,
	}
	cellars[owner] = c

	local decor = CellarBuilder.buildRoom(model, origin, owner.DisplayName)
	AtmosphereService.createDust(decor, origin * CFrame.new(0, 6, 0), Vector3.new(HALF_W * 2 - 4, 9, HALF_L * 2 - 6), 10)
	CellarBuilder.setDoorState(model, false)
	model.Parent = root
	CellarService.refreshFloors(owner, data)
	CellarService.rebuildShelves(owner, data)
	CellarService.refreshUpgrades(owner, data)
	return c
end

local function createForPlayer(player: Player, data: PlayerData)
	local c = CellarService.create(player, data)
	local function onChar(char: Model)
		char:WaitForChild("HumanoidRootPart", 10)
		player:SetAttribute("VisitingUserId", player.UserId)
		task.delay(0.1, function()
			Remotes.event("CameraFace"):FireClient(player)
		end)
		local hum = char:FindFirstChildOfClass("Humanoid")
		if hum then
			hum.Died:Connect(function()
				task.wait(Players.RespawnTime)
				task.spawn(loadCharacter, player)
			end)
		end
	end
	-- punct de spawn propriu: motorul aseaza personajul dupa CharacterAdded, deci o simpla
	-- teleportare de acolo ar fi anulata
	local pad = Instance.new("SpawnLocation")
	pad.Name = "CellarSpawn"
	pad.Anchored = true
	pad.CanCollide = false
	pad.CanQuery = false
	pad.CanTouch = false
	pad.Transparency = 1
	pad.Duration = 0
	pad.Size = Vector3.new(4, 0.2, 4)
	if data.hookFacut then
		pad.CFrame = c.origin * CFrame.new(0, 0.12, HALF_L - 16)
	else
		-- prima intrare: aproape cu fata spre Mostenirea Maestrului (nu drept, altfel
		-- personajul ar acoperi sagetile de pe podea)
		local goal = c.origin:PointToObjectSpace(CellarService.slotCFrame(c, OnboardingConfig.Raft, OnboardingConfig.Slot).Position)
		pad.CFrame = c.origin * CFrame.lookAt(Vector3.new(1, 0.12, goal.Z - 5), Vector3.new(goal.X, 0.12, goal.Z - 10))
	end
	pad.Parent = c.model
	player.RespawnLocation = pad
	player.CharacterAdded:Connect(onChar)
	-- personajul apare abia dupa ce pivnita exista (nu cade in gol)
	task.spawn(loadCharacter, player)
end

function CellarService.destroy(owner: any)
	local c = cellars[owner]
	if c then
		c.model:Destroy()
		VillageBuilder.setVacant(plots[c.index], true)
		VillageBuilder.setFloors(plots[c.index], false, false)
		usedIndices[c.index] = nil
		cellars[owner] = nil
	end
end

function CellarService.Init()
	root = Instance.new("Folder")
	root.Name = "Cellars"
	root.Parent = workspace
	village = VillageBuilder.buildVillage()
	for i = 1, VillageBuilder.MAIN_PLOTS do
		plots[i] = VillageBuilder.buildPlot(village, i)
	end

	-- spawn neutru (jucatorii sunt mutati imediat in pivnita lor)
	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "LobbySpawn"
	spawn.Anchored = true
	spawn.Size = Vector3.new(6, 1, 6)
	spawn.CFrame = CFrame.new(0, 0, 16)
	spawn.Transparency = 1
	spawn.CanCollide = false
	spawn.Duration = 0
	spawn.Parent = workspace

	Players.CharacterAutoLoads = false
end

function CellarService.Start()
	DataService.onLoaded(createForPlayer)
	Players.PlayerRemoving:Connect(function(player: Player)
		if cellars[player] then
			-- vizitatorii se intorc acasa
			for _, other in Players:GetPlayers() do
				if other ~= player and other:GetAttribute("VisitingUserId") == player.UserId then
					local home = cellars[other]
					if home then
						CellarService.teleport(other, home)
					end
				end
			end
			CellarService.destroy(player)
		end
	end)

	Remotes.event("UpgradeShelf").OnServerEvent:Connect(function(player: Player)
		CellarService.upgradeShelf(player)
	end)

	Remotes.event("VisitCellar").OnServerEvent:Connect(function(player: Player, targetUserId: any)
		if type(targetUserId) ~= "number" then
			return
		end
		local target = CellarService.getByUserId(targetUserId)
		if target and not player:GetAttribute("Whacked") and (target.owner == player or visitGuard(player, target.owner)) then
			CellarService.teleport(player, target)
		end
	end)
end

return CellarService
